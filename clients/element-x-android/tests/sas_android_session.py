"""Drive the original Android SAS requester in an isolated Android session."""
from __future__ import annotations

import hashlib
import json
import re
import shlex
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path

from ltb_paths import android_sdk


class AndroidSasRequester:
    package = 'io.element.android.x.debug'

    def __init__(self, root, output, serial, password, isolated_device=False):
        self.adb = str(android_sdk() / 'platform-tools' / 'adb.exe')
        self.output = output
        self.serial = serial
        self.password = password
        self.user = None
        self.original_user = None
        self.forwards = []
        self.isolated_device = isolated_device
        self.direct_install = False
        self.source_receipt = root / 'audits/native_dependency_migration_20261210/elementx-android-v1/report.json'

    def command(self, *args):
        if args[0] == 'shell':
            args = ('shell', shlex.join(str(value) for value in args[1:]))
        result = subprocess.run([self.adb, '-s', self.serial, *args], capture_output=True,
                                encoding='utf-8', errors='replace', timeout=120)
        if result.returncode:
            raise RuntimeError((result.stderr or result.stdout).replace(self.password, '[redacted]'))
        return result.stdout

    def start(self):
        receipt = json.loads(self.source_receipt.read_text(encoding='utf-8'))
        artifact = next(row for row in receipt['artifacts'] if 'x86_64' in row['path'])
        apk = Path(artifact['path'])
        assert hashlib.sha256(apk.read_bytes()).hexdigest() == artifact['sha256']
        self.original_user = self.command('shell', 'am', 'get-current-user').strip()
        packages = self.command('shell', 'pm', 'list', 'packages', '--user', self.original_user, self.package)
        path = ''
        if 'package:' + self.package in packages.splitlines():
            path = self.command('shell', 'pm', 'path', '--user', self.original_user, self.package).strip()
            installed = self.command('shell', 'sha256sum', path.removeprefix('package:')).split()[0]
            if installed != artifact['sha256']:
                raise RuntimeError('The existing Element X APK differs from the pinned Android build')
        if self.isolated_device:
            if path:
                raise RuntimeError('The dedicated test emulator already contains an Element X installation')
            assert 'Success' in self.command('install', str(apk))
            self.direct_install = True
        else:
            self.prepare_temporary_user(path, apk)

        existing = self.command('reverse', '--list')
        for port in ('tcp:18769', 'tcp:18770'):
            if port + ' ' + port not in existing:
                self.command('reverse', port, port)
                self.forwards.append(port)

        active_user = self.user or self.original_user
        self.command('shell', 'input', 'keyevent', '224')
        self.command('shell', 'wm', 'dismiss-keyguard')
        launch_deadline = time.monotonic() + 90
        while time.monotonic() < launch_deadline:
            try:
                resolved = self.command('shell', 'cmd', 'package', 'resolve-activity', '--brief', '--user', active_user,
                                        '-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.LAUNCHER',
                                        '-p', self.package).strip().splitlines()[-1]
                if resolved.startswith(self.package + '/'):
                    self.command('shell', 'am', 'start', '-W', '--user', active_user, '-n', resolved)
                    self.command('shell', 'wm', 'dismiss-keyguard')
                    return artifact
            except (RuntimeError, IndexError):
                pass
            time.sleep(2)
        raise RuntimeError('Element X launcher was not ready in the isolated Android test session')

    def prepare_temporary_user(self, path, apk):
        label = 'LTB SAS ' + str(int(time.time()))
        response = self.command('shell', 'pm', 'create-user', '--ephemeral', label)
        found = re.search(r'created user id (\d+)', response)
        if not found:
            raise RuntimeError('Could not create an isolated Android test user')
        self.user = found.group(1)
        if path.startswith('package:'):
            result = self.command('shell', 'cmd', 'package', 'install-existing', '--user', self.user, self.package)
            assert 'installed' in result.lower(), result
        else:
            assert 'Success' in self.command('install', '--user', self.user, str(apk))
        self.command('shell', 'am', 'switch-user', self.user)
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            if self.command('shell', 'am', 'get-current-user').strip() == self.user:
                break
            time.sleep(1)
        else:
            raise RuntimeError('The isolated Android test user did not start')

    def close(self):
        errors = []
        if self.direct_install:
            try:
                self.command('uninstall', self.package)
            except RuntimeError as error:
                errors.append(str(error))
        if self.user is not None:
            try:
                self.command('shell', 'am', 'force-stop', '--user', self.user, self.package)
                self.command('shell', 'am', 'switch-user', self.original_user)
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    if self.command('shell', 'am', 'get-current-user').strip() == self.original_user:
                        break
                    time.sleep(1)
                else:
                    raise RuntimeError('The original Android user did not resume')
                details = self.command('shell', 'pm', 'list', 'users')
                target = r'UserInfo\{' + self.user + r':LTB SAS '
                if re.search(target, details):
                    self.command('shell', 'am', 'stop-user', '-w', '-f', self.user)
                details = self.command('shell', 'pm', 'list', 'users')
                if re.search(target, details):
                    result = self.command('shell', 'pm', 'remove-user', self.user)
                    assert 'Success' in result, result
            except Exception as error:
                errors.append(str(error))
        for port in reversed(self.forwards):
            try:
                self.command('reverse', '--remove', port)
            except Exception as error:
                errors.append(str(error))
        return errors

    def dump(self, name):
        path = '/data/local/tmp/ltb-element-x-sas-android.xml'
        self.command('shell', 'uiautomator', 'dump', path)
        raw = self.command('shell', 'cat', path)
        tree = ET.fromstring(raw)
        (self.output / ('android-'+name+'.xml')).write_text(raw.replace(self.password, '[redacted]'), encoding='utf-8')
        return tree

    def wait(self, value, name, timeout=90):
        deadline = time.monotonic() + timeout
        dismissed_system_dialog = False
        while time.monotonic() < deadline:
            try:
                tree = self.dump(name)
            except (RuntimeError, ET.ParseError):
                time.sleep(1)
                continue
            for row in tree.iter('node'):
                if value in (row.get('text'), row.get('content-desc'), row.get('resource-id')) and row.get('enabled') == 'true':
                    return tree, row
            if self.isolated_device and not dismissed_system_dialog and any(
                row.get('resource-id') == 'android:id/alertTitle' and row.get('text') == "System UI isn't responding"
                for row in tree.iter('node')
            ):
                wait_button = next((row for row in tree.iter('node') if row.get('resource-id') == 'android:id/aerr_wait'), None)
                if wait_button is not None:
                    left, top, right, bottom = map(int, re.findall(r'\d+', wait_button.get('bounds', '')))
                    self.command('shell', 'input', 'tap', (left + right) // 2, (top + bottom) // 2)
                    dismissed_system_dialog = True
            time.sleep(1)
        raise AssertionError('Android control did not appear: ' + value)

    def tap(self, value, name, text=None):
        tree, row = self.wait(value, name)
        parents = {child: parent for parent in tree.iter() for child in parent}
        while row in parents and row.get('clickable') != 'true' and text is None:
            row = parents[row]
        left, top, right, bottom = map(int, re.findall(r'\d+', row.get('bounds')))
        assert right > left and bottom > top
        self.command('shell', 'input', 'tap', (left+right)//2, (top+bottom)//2)
        if text is not None:
            self.command('shell', 'input', 'text', text)
            self.command('shell', 'input', 'keyevent', '4')

    def request(self, user):
        self.tap('Sign in manually', 'manual-sign-in')
        self.tap('Change account provider', 'change-provider')
        self.tap('Other', 'custom-provider')
        self.tap('change_server-server', 'input-provider', 'http://127.0.0.1:18769')
        self.tap('127.0.0.1:18769', 'selected-provider')
        self.tap('Continue', 'continue-provider')
        self.tap('login-email_username', 'username', user)
        self.tap('login-password', 'password', self.password)
        self.tap('Continue', 'sign-in')
        self.tap('Use another device', 'request-sas')

    def read_emoji(self, labels):
        expected = [re.sub(r'[^\w]+', '', name.casefold()) for name in labels]
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            tree = self.dump('compare-emoji')
            actual = [re.sub(r'[^\w]+', '', row.get('text', '').casefold()) for row in tree.iter('node')]
            matched = [name for name in actual if name in expected]
            if matched == expected:
                return
            time.sleep(1)
        raise AssertionError('The Android SAS descriptions did not match the seven ordered Harmony descriptions')
