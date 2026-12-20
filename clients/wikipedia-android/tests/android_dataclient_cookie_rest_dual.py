"""WIKI-01 Android dual smoke: dataclient cookie jar + REST/mobile-html.

Uses org.wikipedia.integration local-service APK (62178bde…; localhost:80 → 18765).
1) Login → username in More drawer (cookie jar / action API path visible)
2) Open Main Page → page_save reader chrome (REST/mobile-html load if reachable)

Honest PARTIAL OK. Does NOT invent dual_pass for interceptor / service-matrix.
HARD CLEANUP: uninstall + reverse remove; no subject.* in evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

EXPECTED_APK_PREFIX = '62178bde2ebe'
DEFAULT_ARTICLE = 'Main Page'


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--build-report', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='')
    args = parser.parse_args()
    article = args.article.strip() or DEFAULT_ARTICLE
    host_rest = 'http://127.0.0.1:18765/api/rest_v1/page/mobile-html/' + article.replace(' ', '_')

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wikipedia.integration'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    redactions = [password]

    build = json.loads(args.build_report.read_text(encoding='utf8'))
    apk = pathlib.Path(build['artifact']['path'])
    assert apk.is_file(), apk
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest == build['artifact']['sha256'], digest
    assert digest.startswith(EXPECTED_APK_PREFIX), digest

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
        'feature': 'dataclient-cookie-rest-dual-smoke-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'hostRestReachable': False,
            'cookieAuthVisible': False,
            'restMobileHtmlArticleLoad': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'articleTitle': article,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'harmony-dataclient-cookie-rest-dual-smoke-v1',
        'inventedInterceptorDualPass': False,
        'inventedServiceMatrixDualPass': False,
        'hostContractRefs': [
            'audits/wikipedia_full_migration_20261210/dataclient-action-api-host-contract-v1/report.json',
            'audits/wikipedia_full_migration_20261210/dataclient-rest-mobile-html-host-v1/report.json',
        ],
        'terminalBookkeepingRef': 'audits/wikipedia_full_migration_20261210/dataclient-terminal-bookkeeping-20261214/report.json',
        'artifact': {
            'sha256': digest,
            'bytes': build['artifact']['bytes'],
            'path': str(apk),
            'kind': 'android-local-service-integration',
            'productionBaselineSha256Prefix': build.get('productionBaselineSha256Prefix', 'c286ec73a08b'),
            'reuseMatchedExpected': digest.startswith(EXPECTED_APK_PREFIX),
        },
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(args.build_report, out / 'build-receipt.json')

    def safe(text: str) -> str:
        for secret in redactions:
            text = text.replace(secret, '[redacted]')
        return text

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-dataclient-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(safe(raw), encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1)

    def found(tree, value, require_enabled=True):
        hits = [
            n for n in tree.iter('node')
            if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')]
        ]
        if require_enabled:
            hits = [n for n in hits if n.get('enabled') == 'true']
        return hits

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = found(tree, value)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name, text=None):
        if text is not None:
            editable = {'android.widget.EditText', 'android.widget.AutoCompleteTextView', 'android.widget.MultiAutoCompleteTextView'}
            if node.get('class') in editable:
                inputs = [node]
            else:
                inputs = [n for n in node.iter('node') if n.get('class') in editable]
            assert len(inputs) == 1, (node.get('resource-id'), node.get('class'), len(inputs))
            node = inputs[0]
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        time.sleep(0.4)
        if text is not None:
            command('shell', 'input', 'keycombination', '113', '29')
            command('shell', 'input', 'keyevent', '67')
            command('shell', 'input', 'text', text.replace(' ', '%s'))
            ime = command('shell', 'dumpsys', 'input_method')
            if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
                command('shell', 'input', 'keyevent', '4')
        report['steps'].append({
            'name': name,
            'selector': node.get('resource-id') or node.get('text'),
            'bounds': node.get('bounds'),
            'realUi': True,
            'input': text is not None,
        })
        time.sleep(0.7)

    def tap(value, name, text=None):
        nodes = wait(value, name + '-before')
        assert len(nodes) >= 1, (value, len(nodes))
        tap_node(nodes[0], name, text)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-dataclient.png')
        command('pull', '/sdcard/wiki-dataclient.png', str(out / (name + '.png')))

    def dismiss_overlays(tree=None, name='overlay'):
        tree = tree if tree is not None else dump(name)
        changed = False
        for value in (
            'com.android.permissioncontroller:id/permission_allow_button',
            package + ':id/closeButton',
            package + ':id/fragment_onboarding_skip_button',
            package + ':id/view_announcement_action_negative',
            'Got it',
            'Skip',
            'CLOSE',
            'Close',
        ):
            hits = found(tree, value)
            if hits:
                tap_node(hits[0], name + '-' + re.sub(r'\W+', '-', value)[-40:])
                changed = True
                time.sleep(0.8)
                tree = dump(name + '-after')
        return changed, tree

    def start(clear_data=False):
        command('shell', 'am', 'force-stop', package)
        if clear_data:
            command('shell', 'pm', 'clear', package)
        time.sleep(1)
        result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        assert 'Error:' not in result
        time.sleep(3)
        for _ in range(8):
            changed, _ = dismiss_overlays(name='startup-overlay')
            if not changed:
                break
            time.sleep(0.5)

    def open_login_form():
        wait(package + ':id/nav_tab_more', 'home-ready')
        tap(package + ':id/nav_tab_more', 'more-login')
        tree = dump('more')
        if found(tree, package + ':id/main_drawer_login_button'):
            tap(package + ':id/main_drawer_login_button', 'login-entry')
        elif found(tree, 'Log in / join Wikipedia'):
            tap('Log in / join Wikipedia', 'login-entry')
        else:
            raise AssertionError('Login entry missing in More drawer')
        time.sleep(1)
        if found(dump('account-entry'), package + ':id/create_account_login_button'):
            tap(package + ':id/create_account_login_button', 'existing-account')
        wait(package + ':id/login_username_text', 'login-form')

    def open_article(title: str):
        tree = dump('home-for-search')
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding-again')
            time.sleep(1)
            tree = dump('home-after-skip')
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-introduction-again')
            tree = dump('home-for-search-2')
        if found(tree, package + ':id/nav_tab_search'):
            tap(package + ':id/nav_tab_search', 'search-tab')
        elif found(tree, package + ':id/search_card'):
            tap(package + ':id/search_card', 'open-search-card-home')
        else:
            tap(package + ':id/nav_tab_explore', 'explore-for-search')
            tap(package + ':id/search_card', 'open-search-card')
        tree = dump('search-tab')
        if found(tree, package + ':id/search_card') and not found(tree, package + ':id/search_src_text'):
            tap(package + ':id/search_card', 'open-search')
        wait(package + ':id/search_src_text', 'search-ready')
        tap(package + ':id/search_src_text', 'search-title', title)
        deadline = time.monotonic() + 60
        matches = []
        while time.monotonic() < deadline and not matches:
            tree = dump('search-results')
            matches = [
                n for n in tree.iter('node')
                if n.get('text') == title and n.get('resource-id') != package + ':id/search_src_text' and n.get('enabled') == 'true'
            ]
            if not matches:
                time.sleep(1)
        assert matches, 'Article title not visible in search'
        tap_node(matches[0], 'open-article')
        deadline = time.monotonic() + 120
        loaded = False
        while time.monotonic() < deadline:
            tree = dump('reader-ready')
            blob = ET.tostring(tree, encoding='unicode')
            if 'Webpage not available' in blob or 'net::ERR_' in blob:
                time.sleep(1)
                continue
            # Successful PCS/reader: page actions present and enabled after HTML paints
            if found(tree, package + ':id/page_save') or found(tree, package + ':id/page_contents'):
                loaded = True
                break
            if found(tree, package + ':id/page_fragment', require_enabled=False) and found(tree, package + ':id/page_toolbar', require_enabled=False):
                # Toolbar alone is not enough if WebView error chrome is up; already gated above
                if article.split()[0] in blob or 'Section' in blob or 'Lead' in blob or 'pcs' in blob.lower():
                    loaded = True
                    break
            time.sleep(1)
        assert loaded, 'REST/mobile-html article did not render in reader'
        capture('reader')

    def host_rest_probe():
        request = urllib.request.Request(host_rest, headers={'User-Agent': 'ltb-dataclient-cookie-rest-android/1.0'})
        with urllib.request.urlopen(request, timeout=60) as response:
            body = response.read()
            ctype = response.headers.get('Content-Type', '')
            status = response.status
        markers = {
            'pcs-edit-section': b'pcs-edit-section' in body or b'data-mw-section-id' in body,
            'mw-parser-output': b'mw-parser-output' in body,
            'doctype': body.lstrip().startswith(b'<!DOCTYPE') or body.lstrip().startswith(b'<html'),
        }
        probe = {
            'url': host_rest,
            'status': status,
            'contentType': ctype,
            'byteLength': len(body),
            'markers': markers,
        }
        (out / 'host-rest-probe.json').write_text(json.dumps(probe, indent=2), encoding='utf8')
        report['hostRestProbe'] = probe
        assert status == 200, probe
        assert 'Mobile-HTML' in ctype or 'text/html' in ctype, ctype
        report['behaviors']['hostRestReachable'] = True
        report['steps'].append({'name': 'host-rest-probe', 'realUi': False, 'status': status})

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            host_rest_probe()
            command('reverse', 'tcp:' + str(build.get('reversePort', 80)), 'tcp:18765')
            report['reverse'] = 'tcp:' + str(build.get('reversePort', 80)) + ' -> 18765'
            try:
                command('uninstall', package)
                report['freshUninstall'] = True
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            start(clear_data=True)

            open_login_form()
            tap(package + ':id/login_username_text', 'login-username', username)
            tap(package + ':id/login_password_input', 'login-password', password)
            tap(package + ':id/login_button', 'login-submit')
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                tree = dump('post-login')
                dismiss_overlays(tree, name='post-login-overlay')
                tree = dump('post-login-2')
                if found(tree, package + ':id/nav_tab_more'):
                    break
                time.sleep(1)
            tap(package + ':id/nav_tab_more', 'auth-more')
            identity = dump('auth-identity')
            assert found(identity, username), 'Username missing from account chrome after login'
            report['behaviors']['cookieAuthVisible'] = True
            report['cookieAuthChrome'] = username
            report['steps'].append({
                'name': 'cookie-auth-visible',
                'realUi': True,
                'observable': username,
                'implies': 'SharedPreferenceCookieManager + ServiceFactory action API session attached',
            })
            capture('authenticated')
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)

            start(clear_data=False)
            open_article(article)
            report['behaviors']['restMobileHtmlArticleLoad'] = True
            report['steps'].append({
                'name': 'rest-mobile-html-article',
                'realUi': True,
                'title': article,
                'observable': 'page_save|page_contents without WebView error',
                'implies': 'RestService mobile-html/PCS reader load',
            })

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'cookieAuthVisible', 'restMobileHtmlArticleLoad'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
                capture('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = safe(str(cleanup_error))
            try:
                command('reverse', '--remove', 'tcp:80')
                report['reverseRemoved'] = True
            except Exception:
                pass
            for stale in list(out.glob('subject.*')) + list(out.glob('*.hap')) + list(out.glob('*.apk')):
                try:
                    stale.unlink()
                    report['subjectArtifactDeleted'] = True
                except Exception:
                    pass
            report['subjectHapPresent'] = (out / 'subject.hap').exists()

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report['artifact']['sha256'][:12],
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'subjectHapPresent': report.get('subjectHapPresent'),
        'agentResult': False,
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
