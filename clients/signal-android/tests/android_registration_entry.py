"""Verify pinned Android registration on the native screen or with an isolated service."""
from __future__ import annotations

import argparse
import base64
from contextlib import nullcontext
import hashlib
import json
import re
import shlex
import ssl
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[3]
EXECUTED_SOURCE = Path(__file__).read_bytes()
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from ltb_http_server import ExclusiveThreadingHTTPServer as ThreadingHTTPServer
from ltb_paired_leases import PairedDeviceLeases
from signal_backend_mock import SignalMockStore, STUB_VERIFY_CODE, make_handler
from host_sender_certificate.issuer import PreparedIssuer


CONTROLLED_PORT = 18784
CONTROLLED_NUMBER = '+12025550131'


def file_sha256(path: Path) -> str:
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def uninstall_owned_android_test_package(command, package):
    """Call only after the preexisting-package guard and this run's install."""
    result = {'absenceVerified': False, 'uninstalled': False}
    try: command('shell', 'am', 'force-stop', package)
    except Exception as error: result['forceStopCleanupError'] = type(error).__name__
    # A failed stop or package query must never prevent the uninstall attempt.
    try:
        if 'Success' not in command('uninstall', package):
            result['uninstallResponseError'] = 'No Success acknowledgement'
    except Exception as error: result['uninstallResponseError'] = type(error).__name__
    try:
        packages = command('shell', 'pm', 'list', 'packages').splitlines()
        assert 'package:android' in packages and all(row.startswith('package:') for row in packages), \
            'Package Manager did not return a complete package-list response'
        result['absenceVerified'] = 'package:' + package not in packages
        result['uninstalled'] = result['absenceVerified']
        assert result['absenceVerified'], 'Android test package remains installed'
    except Exception as error: result['cleanupError'] = str(error)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--controlled-port', type=int, default=CONTROLLED_PORT,
                        help='Loopback TLS port bound into this isolated APK and native SDK')
    parser.add_argument('--tls-certificate', type=Path)
    parser.add_argument('--tls-private-key', type=Path)
    parser.add_argument('--trust-store', type=Path)
    parser.add_argument('--websocket', action='store_true', help='After registration, verify authenticated native WebSocket connection')
    parser.add_argument('--sender-certificate-oracle', action='store_true', help='Issue real local-service certificates with the checksum-pinned official same-version Windows JNI; identified transport only')
    parser.add_argument('--harmony-sender-project', type=Path, help='Exercise native delivery from an isolated Harmony build')
    parser.add_argument('--harmony-reply', action='store_true', help='Reply from Android and verify native Harmony receipt')
    parser.add_argument('--harmony-attachment', action='store_true', help='Send a native Android file reply and preview it in Harmony')
    parser.add_argument('--harmony-attachment-cache', action='store_true', help='Read the received attachment without a second download after restart')
    parser.add_argument('--conversation-media', action='store_true', help='Also play and cold-restore the actual attachment inside Chats')
    parser.add_argument('--conversation-compose', action='store_true', help='Return a native file and caption from ordinary Chats after a draft restart')
    parser.add_argument('--conversation-text', action='store_true', help='Verify ordinary Harmony Chats receipt, text send to original Android, cold history and pin/archive')
    parser.add_argument('--deny-recording-permission', action='store_true', help='Deny the native microphone dialog after ordinary file sending; never record ambient audio')
    parser.add_argument('--server-delivery-receipts', action='store_true', help='After actual recipient acknowledgement, verify ordinary chat delivery status and cold persistence')
    parser.add_argument('--harmony-return-attachment', action='store_true', help='Save the attachment on Harmony and return it from the native document picker')
    parser.add_argument('--verify-returned-file-bytes', action='store_true', help='Use Android native Save to read the exact bytes of the returned attachment')
    attachment = parser.add_mutually_exclusive_group()
    attachment.add_argument('--large-attachment-bytes', type=int, help='Exercise multiple upload ranges with a synthetic document of this size')
    attachment.add_argument('--image-preview-file', type=Path, help='Send a PNG through the original Android picker and verify the Harmony preview')
    attachment.add_argument('--audio-preview-file', type=Path, help='Send a synthetic M4A through the original Android picker and verify Harmony playback')
    parser.add_argument('--harmony-serial', default='127.0.0.1:15555')
    parser.add_argument('--android-version', choices=['7.40.2','8.28.4','8.30.0'], default='7.40.2')
    parser.add_argument('--android-build-report', type=Path, help='Exact source/commit/APK receipt; required for modern versions')
    parser.add_argument('--allow-cross-version-interop', action='store_true', help='Explicit compatibility experiment; never matching-version calibration')
    args = parser.parse_args()
    if args.conversation_text and (not args.harmony_reply or args.harmony_attachment):
        parser.error('--conversation-text requires the live bidirectional text-only run')
    if args.server_delivery_receipts and not args.conversation_compose:
        parser.error('--server-delivery-receipts requires --conversation-compose')
    if not 1024 <= args.controlled_port <= 65535:
        parser.error('--controlled-port must be a nonprivileged loopback port')
    controlled_port = args.controlled_port
    releases = {
        '7.40.2': ('556bcda58ae65abbba75bf899a43666ba6d9d427','v0.69.1'),
        '8.28.4': ('d0b314d2d7197c38737c6189d1f6c294e76e247e','v0.102.2'),
        '8.30.0': ('d8d36376f480eb4669efe8bfee94b2c196a9f7bd','v0.103.0'),
    }
    android_commit, expected_sdk = releases[args.android_version]
    if args.android_version != '7.40.2' and not args.android_build_report:
        parser.error('Modern Android runs require their exact --android-build-report')
    if args.android_build_report:
        receipt = json.loads(args.android_build_report.read_text(encoding='utf8'))
        assert receipt['passed'] and receipt['androidCommit'] == android_commit
        assert receipt['artifact']['sha256'] == file_sha256(args.apk)
    harmony_sdk = None
    if args.harmony_sender_project:
        binding = json.loads((args.harmony_sender_project/'native-source-binding.json').read_text(encoding='utf8'))
        harmony_sdk = binding['libsignalTag']
        if harmony_sdk != expected_sdk and not args.allow_cross_version_interop:
            parser.error('Android/Harmony SDK versions differ; use matching source versions or explicitly request a cross-version experiment')
    fixtures = (args.tls_certificate, args.tls_private_key, args.trust_store)
    if any(fixtures) and not all(fixtures):
        parser.error('Specify the certificate, key and packaged trust store together for local registration')
    controlled = all(fixtures)
    if args.sender_certificate_oracle and not (controlled and args.websocket and args.android_version in ('8.28.4','8.30.0')):
        parser.error('--sender-certificate-oracle requires an exact modern controlled native WebSocket run')
    if args.websocket and not controlled:
        parser.error('--websocket requires the controlled HTTPS fixture')
    if args.harmony_sender_project and not args.websocket:
        parser.error('--harmony-sender-project requires --websocket')
    if args.harmony_reply and not args.harmony_sender_project:
        parser.error('--harmony-reply requires --harmony-sender-project')
    if args.harmony_attachment and not args.harmony_reply:
        parser.error('--harmony-attachment requires --harmony-reply')
    if args.harmony_attachment_cache and not args.harmony_attachment:
        parser.error('--harmony-attachment-cache requires --harmony-attachment')
    if args.harmony_return_attachment and not args.harmony_attachment_cache:
        parser.error('--harmony-return-attachment requires --harmony-attachment-cache')
    if args.verify_returned_file_bytes and not args.harmony_return_attachment:
        parser.error('--verify-returned-file-bytes requires --harmony-return-attachment')
    if args.large_attachment_bytes is not None and (not args.verify_returned_file_bytes or
            not 1024 * 1024 < args.large_attachment_bytes <= 16 * 1024 * 1024):
        parser.error('--large-attachment-bytes requires byte verification and a size above 1 MiB and at most 16 MiB')
    png = args.image_preview_file.read_bytes() if args.image_preview_file else None
    audio = args.audio_preview_file.read_bytes() if args.audio_preview_file else None
    if args.conversation_media and (audio is None or not args.harmony_attachment_cache):
        parser.error('--conversation-media requires the audio fixture and attachment cold-cache flow')
    if args.conversation_compose and not args.harmony_return_attachment:
        parser.error('--conversation-compose requires --harmony-return-attachment')
    if args.deny_recording_permission and not args.conversation_compose:
        parser.error('--deny-recording-permission requires --conversation-compose')
    if png is not None and (not args.harmony_attachment or args.harmony_return_attachment or
                            not png.startswith(b'\x89PNG\r\n\x1a\n') or len(png) > 12 * 1024 * 1024):
        parser.error('--image-preview-file requires a supported PNG and an inbound attachment run')
    if audio is not None and (not args.harmony_attachment or args.harmony_return_attachment or
                              len(audio) < 12 or audio[4:8] != b'ftyp' or len(audio) > 16 * 1024 * 1024):
        parser.error('--audio-preview-file requires a supported M4A and an inbound attachment run')
    if controlled:
        with ZipFile(args.apk) as apk:
            trust = [name for name in apk.namelist() if name.startswith('res/raw') and name.endswith('/whisper.store')]
            if len(trust) != 1 or apk.read(trust[0]) != args.trust_store.read_bytes():
                raise RuntimeError('The APK does not contain the isolated Signal trust store')
            if not any(f'https://127.0.0.1:{controlled_port}'.encode() in apk.read(name)
                       for name in apk.namelist() if re.fullmatch(r'classes\d*\.dex', name)):
                raise RuntimeError('The APK does not contain the isolated registration origin')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (out / 'executed-script.py').write_bytes(EXECUTED_SOURCE)
    package = 'org.thoughtcrime.securesms'
    adb = str(android_sdk() / 'platform-tools' / 'adb.exe')
    report = {'passed': False, 'platform': 'android', 'agentResult': False, 'checks': {},
              'androidRef': 'v'+args.android_version, 'androidCommit': android_commit,
              'harmonySdkTag': harmony_sdk, 'matchingVersionPair': harmony_sdk in (None, expected_sdk),
              'crossVersionCompatibilityExperiment': args.allow_cross_version_interop,
              'variant': 'playProdDebug', 'apkSha256': file_sha256(args.apk)}
    report['ordinaryConversationTextRequested']=args.conversation_text

    def phase(value):
        (out / 'progress.json').write_text(json.dumps({'phase': value,
            'timeUtc': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}), encoding='utf8')

    def dismiss_optional_phone_hint(nodes):
        if args.android_version == '7.40.2' or report.get('optionalPhoneHintDismissed'):
            return False
        if not any(row.get('package') == 'com.google.android.gms' for row in nodes):
            return False
        # Only cancel an optional phone-number hint launched by this fresh
        # Signal registration. Never choose a device number or Google account.
        activities = command('shell', 'dumpsys', 'activity', 'activities')
        components = re.findall(r'(?:topResumedActivity|mResumedActivity)=ActivityRecord\{[^\n]*? (com\.google\.android\.gms/[^\s}]+)', activities)
        report['registrationGoogleForegroundComponents'] = sorted(set(components))
        for component in components:
            if component != 'com.google.android.gms/.auth.api.credentials.assistedsignin.ui.PhoneNumberHintActivity':
                continue
            # GMS routes this internally, so its launchedFromPackage can be
            # GMS. Require the exact observed hint component and our fresh
            # Signal activity still in the stack, not a generic GMS screen.
            if re.search(re.escape(package) + r'/[^\s}]+', activities):
                command('shell', 'input', 'keyevent', '4')
                report['optionalPhoneHintDismissed'] = True
                return True
        return False

    def command(*values):
        if values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run([adb, '-s', args.serial, *values], capture_output=True,
                                encoding='utf-8', errors='replace', timeout=120)
        if result.returncode:
            raise RuntimeError(result.stderr or result.stdout)
        return result.stdout

    def tap(row):
        left, top, right, bottom = map(int, re.findall(r'\d+', row.get('bounds', '')))
        assert right > left and bottom > top
        command('shell', 'input', 'tap', str((left+right)//2), str((top+bottom)//2))

    def ui_nodes():
        errors = []
        for _ in range(3):
            try:
                command('shell', 'rm', '-f', path)
                command('shell', 'uiautomator', 'dump', path)
                rows = list(ET.fromstring(command('shell', 'cat', path)).iter('node'))
                report['freshUiDumpCount'] = report.get('freshUiDumpCount', 0) + 1
                return rows
            except (RuntimeError, ET.ParseError, subprocess.TimeoutExpired) as error:
                errors.append(str(error))
                report['freshUiDumpRetryCount'] = report.get('freshUiDumpRetryCount', 0) + 1
                time.sleep(0.5)
        (out/'fresh-ui-query-failures.json').write_text(json.dumps(errors,indent=2),encoding='utf8')
        raise RuntimeError('Fresh Android UI unavailable after three attempts: '+errors[-1])

    def wait_control(find, name):
        deadline = time.monotonic() + 65
        while time.monotonic() < deadline:
            try:
                rows = ui_nodes()
            except (RuntimeError, ET.ParseError):
                time.sleep(1)
                continue
            permission = next((row for row in rows if row.get('resource-id','').endswith(':id/permission_deny_button')
                               and row.get('package') == 'com.android.permissioncontroller'),None)
            if permission is not None:
                tap(permission)
                continue
            if name == 'country_code' and not any(by_id('country_code')(row) for row in rows):
                welcome = next((row for row in rows if by_id('welcome_continue_button')(row) and row.get('enabled') == 'true'),None)
                if welcome is not None:
                    tap(welcome)
                    continue
            match = next((row for row in rows if row.get('enabled') == 'true' and find(row)), None)
            if match is not None:
                return match
            time.sleep(1)
        raise AssertionError('The Android registration control did not appear: ' + name)

    def by_id(identifier):
        return lambda row: row.get('resource-id') == package + ':id/' + identifier

    def wait_for_harmony_text(text):
        deadline = time.monotonic() + 90
        opened = False
        while time.monotonic() < deadline:
            try:
                rows = [row for row in ui_nodes() if row.get('package') == package]
            except (RuntimeError, ET.ParseError):
                time.sleep(1)
                continue
            if any(row.get('text') == text and not by_id('conversation_list_item_summary')(row) for row in rows):
                return
            if any(row.get('text') == 'Turn on Notifications?' for row in rows):
                later = next((row for row in rows if row.get('text') == 'Not now'), None)
                if later is not None:
                    tap(later)
                    continue
            if not opened:
                requests = [row for row in rows if by_id('conversation_list_item_summary')(row)
                            and row.get('text') in ('Message Request', text)]
                if len(requests) == 1:
                    tap(requests[0])
                    opened = True
                    report['checks']['androidOpenedHarmonyMessageRequest'] = True
                    continue
            time.sleep(1)
        raise AssertionError('Android did not display the decrypted Harmony test message')

    def type_number(identifier, text):
        container = wait_control(by_id(identifier), identifier)
        input_row = next(row for row in container.iter('node') if row.get('class') == 'android.widget.EditText')
        tap(input_row)
        command('shell', 'input', 'keycombination', '113', '29')
        command('shell', 'input', 'keyevent', '67')
        command('shell', 'input', 'text', text)

    def register_on_fixture(store):
        modern_ui = args.android_version != '7.40.2'
        if modern_ui:
            # Modern registration is Compose: country selection is a button,
            # and both phone/OTP fields are real native accessibility EditTexts.
            # Do not rewrite production semantics to expose old resource IDs.
            rows = [row for row in ui_nodes() if row.get('package') == package]
            assert any(row.get('text', '').strip() == '+1' for row in rows), \
                'The modern native country picker must select the reserved +1 country before registration'
            fields = [row for row in rows if row.get('class') == 'android.widget.EditText' and row.get('enabled') == 'true']
            assert len(fields) == 1, 'The modern phone input is not uniquely identified'
            for attempt in range(3):
                current = wait_control(lambda row: row.get('package') == package and
                    row.get('class') == 'android.widget.EditText', 'modern national phone input')
                tap(current)
                command('shell', 'input', 'keycombination', '113', '29')
                command('shell', 'input', 'keyevent', '67')
                # Compose formats the phone and updates the cursor after each
                # change. Human-paced key events avoid racing that real state
                # update; verify the displayed value before ever continuing.
                for digit in CONTROLLED_NUMBER[2:]:
                    command('shell', 'input', 'text', digit)
                    time.sleep(0.12)
                entered = [row for row in ui_nodes() if row.get('package') == package and
                    row.get('class') == 'android.widget.EditText']
                if len(entered) == 1 and re.sub(r'\D', '', entered[0].get('text', '')) == CONTROLLED_NUMBER[2:]:
                    report['checks']['androidDisplayedExactReservedNationalNumber'] = True
                    report['phoneEntryAttempts'] = attempt + 1
                    break
            else:
                raise AssertionError('Native formatted phone input did not retain the exact reserved number')
            command('shell', 'input', 'keyevent', '4')
            tap(wait_control(lambda row: row.get('package') == package and row.get('text', '').lower() == 'next',
                             'modern phone registration next'))
        else:
            type_number('country_code', '1')
            type_number('number', CONTROLLED_NUMBER[2:])
            tap(wait_control(by_id('button'), 'phone registration continue'))
        deadline = time.monotonic() + 60
        confirmed = False
        while time.monotonic() < deadline:
            with store.lock:
                issued = next((x for x in store.sessions.values() if x['number'] == CONTROLLED_NUMBER), None)
                if issued is not None and issued.get('codeRequested'):
                    report['checks']['androidRequestedLocalVerificationCode'] = True
                    break
            if not confirmed:
                rows = [node for node in ui_nodes() if node.get('package') == package]
                number = next((node for node in rows if (modern_ui or node.get('resource-id') == 'android:id/message') and
                               re.sub(r'\D', '', node.get('text', '')) == CONTROLLED_NUMBER[1:]), None)
                if number is not None and re.sub(r'\D', '', number.get('text', '')) == CONTROLLED_NUMBER[1:]:
                    dialog = [node for node in rows if (modern_ui or node.get('resource-id') == 'android:id/button1') and
                              node.get('text', '').lower() in ('ok', 'yes', 'correct', 'confirm')]
                    if len(dialog) == 1:
                        tap(dialog[0])
                        confirmed = True
                        report['checks']['androidConfirmedReservedPhoneNumber'] = True
            time.sleep(1)
        else:
            raise AssertionError('Android did not request a verification code from the isolated Signal service')

        if modern_ui:
            wait_control(lambda row: row.get('package') == package and row.get('text', '').strip().lower() == 'verification code',
                         'modern verification code screen')
            code = wait_control(lambda row: row.get('package') == package and row.get('class') == 'android.widget.EditText',
                                'modern verification code input')
            tap(code)
            command('shell', 'input', 'text', STUB_VERIFY_CODE)
            report['checks']['androidUsedActualComposeVerificationField'] = True
        else:
            for digit in STUB_VERIFY_CODE:
                key = wait_control(by_id('numeric_keyboard_' + digit), 'verification keypad digit ' + digit)
                tap(key)
        deadline = time.monotonic() + 75
        while time.monotonic() < deadline:
            with store.lock:
                if store.accounts:
                    account = next(iter(store.accounts.values()))
                    if account.get('number') == CONTROLLED_NUMBER and store.registration_bundles:
                        report['checks']['androidSubmittedRealAciAndPniRegistrationKeys'] = True
                        return account['uuid']
            rejected = report.get('registrationServiceRejections', [])
            if rejected and rejected[-1]['status'] in (400, 401, 403, 409, 422):
                raise AssertionError('The isolated service rejected the native registration: ' + rejected[-1]['reason'])
            time.sleep(1)
        raise AssertionError('Android did not submit atomic registration keys to the isolated Signal service')

    def finish_modern_registration_choices():
        # The new source completes registration after its explicit PIN choice;
        # chat networking is not expected to start before that choice. Only our
        # newly created, disposable fixture account takes the original opt-out.
        wait_control(lambda row: row.get('package') == package and row.get('text') == 'Create your PIN',
                     'modern PIN creation choice')
        tap(wait_control(lambda row: row.get('package') == package and row.get('content-desc') == 'Open menu',
                         'modern PIN overflow menu'))
        tap(wait_control(lambda row: row.get('package') == package and row.get('text') == 'Disable PIN',
                         'modern PIN opt-out menu item'))
        wait_control(lambda row: row.get('package') == package and row.get('text') == 'Warning',
                     'modern PIN opt-out warning')
        tap(wait_control(lambda row: row.get('package') == package and row.get('text') == 'Disable PIN',
                         'modern PIN opt-out confirmation'))
        report['checks']['androidUsedActualComposePinOptOut'] = True

    def finish_modern_profile_setup():
        wait_control(lambda row: row.get('package') == package and row.get('text') == 'Set up your profile',
                     'original modern profile setup')
        tap(wait_control(by_id('given_name'), 'original modern profile given name'))
        command('shell', 'input', 'text', 'AndroidFixture')
        command('shell', 'input', 'keyevent', '4')
        tap(wait_control(lambda row: by_id('button')(row) and row.get('text') == 'Next',
                         'original modern profile next'))
        report['checks']['androidSubmittedOriginalModernProfileName'] = True

    installed = False
    server = None
    service_requests: list[dict[str, str | int]] = []
    attachment_puts: list[dict[str, str | None]] = []
    authenticated_socket = threading.Event()
    reversed_port = False
    staged_document = None
    port = f'tcp:{controlled_port}'
    path = '/data/local/tmp/ltb-signal-registration-entry.xml'
    frozen_harmony = None
    if args.harmony_sender_project:
        from frozen_harmony_package import freeze
        frozen_harmony = freeze(args.harmony_sender_project, out/'frozen-harmony')
        report['harmonyFrozenBeforeDeviceLease'] = True
    device_lock = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    device_leases = [device_lock]
    if args.harmony_sender_project:
        device_leases.append(lock_path('ltb-arkts-device-' + hashlib.sha256(args.harmony_serial.encode()).hexdigest()[:16]))
    phase('waiting-for-device-reservation')
    with (PreparedIssuer(out/'sender-certificate-oracle',sdk_version=expected_sdk.removeprefix('v')) if args.sender_certificate_oracle else nullcontext(None)) as certificate_issuer, \
         PairedDeviceLeases(device_leases) as reserved_devices:
        report['bothDevicesReservedBeforeAndroidInstall'] = bool(args.harmony_sender_project)
        try:
            before_packages = command('shell', 'pm', 'list', 'packages').splitlines()
            assert 'package:android' in before_packages and all(row.startswith('package:') for row in before_packages), \
                'Cannot verify complete Android installation list before this run'
            (out / 'packages-before.txt').write_text('\n'.join(sorted(before_packages)) + '\n', encoding='utf8')
            if 'package:' + package in before_packages:
                raise RuntimeError('Signal is already installed on the Android test device')
            if args.harmony_sender_project:
                from ltb_paths import hdc_bin
                marker='ltb-dual-harmony-preflight'
                probe=subprocess.run([str(hdc_bin()),'-t',args.harmony_serial,'shell','echo',marker],
                    capture_output=True,text=True,timeout=15)
                assert probe.returncode==0 and marker in probe.stdout, 'Reserved Harmony device is offline before Android installation'
                report['harmonyOnlineBeforeAndroidInstall']=True
            if controlled:
                assert port not in command('reverse', '--list'), 'The fixture port is already forwarded on this device'
                # Modern RegistrationRepository.generatePreKeyId uses positive
                # signed Int32, unlike the earlier Medium.MAX_VALUE generator.
                store = SignalMockStore(registration_prekey_id_limit=
                    0x7FFFFFFF if args.android_version != '7.40.2' else 0xFFFFFF)
                store.server_delivery_receipts = args.server_delivery_receipts
                if certificate_issuer is not None:
                    def issue_registered_certificates(account, number, identity):
                        assert number == CONTROLLED_NUMBER, 'Only the owned Android registration can use this issuer'
                        return certificate_issuer.issue(account, number, identity)
                    store.sender_certificate_provider = issue_registered_certificates
                if args.harmony_attachment:
                    store.attachment_origin = f'https://127.0.0.1:{controlled_port}'
                context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
                context.load_cert_chain(args.tls_certificate, args.tls_private_key)
                class RegistrationHandler(make_handler(store, websocket=args.websocket)):
                    def _send(self, code, body):
                        if self.path == '/v1/registration' and code >= 400:
                            report.setdefault('registrationServiceRejections', []).append({
                                'status': code, 'reason': body.get('error', 'unspecified')})
                        super()._send(code, body)

                    def do_PUT(self):
                        if self.path.startswith('/attachment-upload/') and len(attachment_puts) < 100:
                            attachment_puts.append({'range': self.headers.get('Content-Range'),
                                                    'length': self.headers.get('Content-Length')})
                        super().do_PUT()

                    def log_request(self, code='-', size='-'):
                        path = self.path.split('?', 1)[0]
                        path = re.sub(r'(/verification/session/)[^/]+', r'\1[session]', path)
                        path = re.sub(r'(/attachment-(?:upload|start)/).*', r'\1[capability]', path)
                        if len(service_requests) < 100:
                            service_requests.append({'method': self.command, 'path': path, 'status': code})
                        if code == 101 and path.rstrip('/') == '/v1/websocket' and self.headers.get('Authorization'):
                            authenticated_socket.set()

                if args.android_version != '7.40.2':
                    from signal_http2_fixture import SignalFixtureHTTPServer
                    context.minimum_version = ssl.TLSVersion.TLSv1_3
                    context.set_alpn_protocols(['h2', 'http/1.1'])
                    server = SignalFixtureHTTPServer(('127.0.0.1', controlled_port), RegistrationHandler,
                        store=store, on_h2_activity=authenticated_socket.set)
                    report['controlledHttp2TransportEnabled'] = True
                    report['fixtureProtocolSourceSha256'] = {
                        name: hashlib.sha256((ROOT/'scripts'/name).read_bytes()).hexdigest()
                        for name in ['signal_http2_fixture.py', 'signal_backend_mock.py', 'signal_websocket_fixture.py', 'ltb_http_server.py']}
                else:
                    server = ThreadingHTTPServer(('127.0.0.1', controlled_port), RegistrationHandler)
                server.socket = context.wrap_socket(server.socket, server_side=True)
                threading.Thread(target=server.serve_forever, daemon=True).start()
                command('reverse', port, port)
                reversed_port = True
                report['controlledService'] = True
                command('shell', 'input', 'keyevent', '224')
                command('shell', 'wm', 'dismiss-keyguard')
            installed = True
            phase('installing-owned-Android-package')
            assert 'Success' in command('install', str(args.apk.resolve()))
            activity = command('shell', 'cmd', 'package', 'resolve-activity', '--brief',
                               '-c', 'android.intent.category.LAUNCHER', package).strip().splitlines()[-1]
            assert activity.startswith(package + '/')
            command('shell', 'am', 'force-stop', package)
            started = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.MAIN',
                              '-c', 'android.intent.category.LAUNCHER', '-f', '0x10200000', '-n', activity)
            (out/'launcher-start.txt').write_text(started, encoding='utf8')
            assert 'Status: ok' in started, 'The original launcher activity did not start successfully'
            report['launchedWithOriginalLauncherIntentFlags'] = True
            try:
                initial_pid = command('shell', 'pidof', package).strip()
                if re.fullmatch(r'\d+', initial_pid):
                    report['ownPidAtStartup'] = initial_pid
                    private = ROOT/'work/signal-device-diagnostics'/out.name
                    private.mkdir(parents=True, exist_ok=True)
                    startup_log = command('logcat', '-d', '--pid='+initial_pid, '-b', 'main', '-b', 'crash', '-t', '1000')
                    (private/'android-own-startup.log').write_text(startup_log, encoding='utf8')
                    report['privateStartupLogSha256'] = hashlib.sha256(startup_log.encode('utf8')).hexdigest()
            except RuntimeError as error:
                report['startupDiagnosticError'] = type(error).__name__
            report['checks']['androidLaunch'] = True
            phase('waiting-for-native-registration-screen')
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                try:
                    nodes = ui_nodes()
                except (RuntimeError, ET.ParseError):
                    time.sleep(1)
                    continue
                own = [row for row in nodes if row.get('package') == package]
                if dismiss_optional_phone_hint(nodes):
                    continue
                phone = [row for row in own if 'enter your phone number' in row.get('text', '').lower()
                         or row.get('text', '').lower() == 'phone number']
                if phone and any(row.get('class') == 'android.widget.EditText' for row in own):
                    report['checks']['nativePhoneNumberScreenReached'] = True
                    report['checks']['phoneFieldVisible'] = True
                    (out / 'screen-controls.json').write_text(json.dumps([
                        {'resourceId': row.get('resource-id'), 'class': row.get('class')}
                        for row in own if row.get('resource-id') or row.get('class') == 'android.widget.EditText'
                    ], indent=2), encoding='utf-8')
                    if controlled:
                        phase('registering-on-isolated-service')
                        aci = register_on_fixture(store)
                        if args.android_version != '7.40.2':
                            phase('completing-original-modern-registration-choice')
                            finish_modern_registration_choices()
                            phase('completing-original-modern-profile-setup')
                            finish_modern_profile_setup()
                    if args.websocket:
                        phase('waiting-for-authenticated-native-message-socket')
                        assert authenticated_socket.wait(timeout=60), 'Android did not open the authenticated Signal WebSocket'
                        report['checks']['androidOpenedAuthenticatedMessageSocket'] = True
                        if args.android_version != '7.40.2':
                            report['checks']['androidSentAuthenticatedNativeWebSocketActivity'] = True
                    if args.sender_certificate_oracle:
                        report['senderCertificateScope']='identified transport; actual local signatures; production sealed-sender trust roots unchanged'
                        report['senderCertificateOracleRestartedOriginalApp']=False
                        phase('waiting-for-original-client-to-fetch-its-real-sender-certificate')
                        deadline=time.monotonic()+60
                        while time.monotonic()<deadline:
                            with store.lock:
                                fetched=any(row.get('status')==200 for row in store.sender_certificate_requests)
                            if fetched:break
                            time.sleep(.25)
                        else:raise AssertionError('Original SDK did not fetch its real local-service sender certificate')
                        assert certificate_issuer.done.is_set() and certificate_issuer.result['account']==aci
                        report['checks']['officialSameVersionSdkIssuedRealCertificatesForRegisteredIdentity']=True
                        report['checks']['originalAndroidFetchedRealSenderCertificate']=True
                    if args.harmony_sender_project:
                        from local_identity_device import ANDROID_REPLY_TEXT, ANDROID_ATTACHMENT_TEXT, TEST_TEXT, ORDINARY_FILE_CAPTION, ORDINARY_TEXT, main as send_from_harmony
                        marker = ANDROID_ATTACHMENT_TEXT.encode()
                        fixture = audio if audio is not None else png if png is not None else marker
                        if args.large_attachment_bytes is not None:
                            fixture = (marker * ((args.large_attachment_bytes + len(marker) - 1) // len(marker)))[:args.large_attachment_bytes]

                        if args.android_version == '7.40.2':
                            profile_name = 'Android%sFixture'
                            tap(wait_control(by_id('given_name'), 'native profile name'))
                            command('shell', 'input', 'text', profile_name)
                            command('shell', 'input', 'keyevent', '4')
                            tap(wait_control(by_id('finish_button'), 'native profile save'))
                            deadline = time.monotonic() + 45
                            while time.monotonic() < deadline:
                                with store.lock:
                                    if aci in store.encrypted_profiles:
                                        report['checks']['androidSavedEncryptedFixtureProfile'] = True
                                        break
                                time.sleep(1)
                            else:
                                raise AssertionError('Android onboarding did not save the fixture profile')

                            wait_control(by_id('edit_kbs_pin_input'), 'native PIN onboarding for the new test account')
                            menu = wait_control(lambda row: row.get('package') == package and
                                                row.get('content-desc') == 'More options', 'native PIN menu')
                            tap(menu)
                            skip = wait_control(lambda row: row.get('package') == package and row.get('text') == 'Disable PIN',
                                                'decline an optional PIN for this test account')
                            tap(skip)
                            confirm = wait_control(lambda row: row.get('package') == package and
                                                   row.get('resource-id') == 'android:id/button1' and
                                                   row.get('text') == 'Disable PIN', 'confirm test account PIN choice')
                            tap(confirm)
                            report['checks']['androidUsedNativePinOptOutForTemporaryAccount'] = True

                        def confirm_forward():
                            report['checks']['harmonySubmittedCiphertextToAndroidAccount'] = True
                            deadline = time.monotonic() + 30
                            while time.monotonic() < deadline:
                                with store.lock:
                                    if not store.inbox.get(aci):
                                        report['checks']['androidAcknowledgedHarmonyCiphertext'] = True
                                        break
                                time.sleep(1)
                            else:
                                raise AssertionError('Android did not acknowledge the encrypted envelope')
                            wait_for_harmony_text(TEST_TEXT)
                            report['checks']['androidDisplayedDecryptedHarmonyMessage'] = True

                        def reply_to_harmony(harmony_account):
                            nonlocal staged_document
                            confirm_forward()
                            tap(wait_control(by_id('message_request_accept'), 'accept the controlled message request'))
                            confirm_request = wait_control(lambda row: row.get('package') == package and
                                                           row.get('resource-id') == 'android:id/button1' and
                                                           row.get('text') == 'Accept', 'confirm the native message request')
                            tap(confirm_request)
                            report['checks']['androidAcceptedHarmonyMessageRequest'] = True
                            # Accept may return to the conversation list. A
                            # matching preview there is not the open composer.
                            wait_for_harmony_text(TEST_TEXT)
                            if args.harmony_attachment:
                                extension = '.m4a' if audio is not None else '.png' if png is not None else '.txt'
                                local = out / ('ltb-signal-native-attachment' + extension)
                                local.write_bytes(fixture)
                                filename = out.name + extension
                                remote = '/sdcard/Download/' + filename
                                if filename in command('shell', 'ls', '-1', '/sdcard/Download').splitlines():
                                    raise RuntimeError('The attachment test filename is already in use')
                                staged_document = remote
                                command('push', str(local), remote)
                                tap(wait_control(lambda row: by_id('attach_button')(row) or by_id('inline_attachment_button')(row),
                                                 'native attachment chooser'))
                                tap(wait_control(lambda row: row.get('package') == package and
                                                            (row.get('text') == 'File' or row.get('content-desc') == 'File'),
                                                 'open the original file attachment picker'))
                                def document(row):
                                    return row.get('text') == filename
                                controls = ui_nodes()
                                if not any(document(row) for row in controls):
                                    menu = next((row for row in controls if row.get('content-desc') == 'Show roots'), None)
                                    if menu is not None:
                                        tap(menu)
                                    tap(wait_control(lambda row: row.get('text') == 'Downloads', 'Downloads document provider'))
                                tap(wait_control(document, 'select only the generated test document'))
                                report['checks']['androidSelectedDocumentUsingNativePicker'] = True
                            else:
                                tap(wait_control(by_id('embedded_text_editor'), 'native Signal composer'))
                                command('shell', 'input', 'text', ANDROID_REPLY_TEXT.replace(' ', '%s'))
                            with store.lock:
                                before = set(store.received_envelopes)
                            if args.harmony_attachment:
                                send = wait_control(lambda row: by_id('send_button')(row) or
                                                    (by_id('send')(row) and row.get('content-desc') == 'Send Media'),
                                                    'native Signal document preview send button')
                            else:
                                send = wait_control(by_id('send_button'), 'native Signal send button')
                            tap(send)
                            deadline = time.monotonic() + 45
                            while time.monotonic() < deadline:
                                with store.lock:
                                    complete = [upload for upload in store.attachment_uploads.values()
                                                if upload.total == len(upload.data)]
                                    transmitted = any(key[:2] == (aci, harmony_account) and key not in before
                                                      for key in store.received_envelopes)
                                    if transmitted and (complete or not args.harmony_attachment):
                                        report['checks']['androidSubmittedEncryptedEnvelopeToHarmony'] = True
                                        if args.harmony_attachment:
                                            assert len(complete) == 1 and marker not in complete[0].data
                                            report['checks']['androidUploadedOpaqueAttachmentBytes'] = True
                                            report['attachmentTransfer'] = {
                                                'ciphertextSha256': hashlib.sha256(complete[0].data).hexdigest(),
                                                'ciphertextBytes': len(complete[0].data),
                                                'fixturePlaintextSha256': hashlib.sha256(fixture).hexdigest(),
                                            }
                                        return
                                time.sleep(1)
                            raise AssertionError('Android did not submit the native encrypted reply')

                        def android_received_return_document(name, harmony_account):
                            deadline = time.monotonic() + 80
                            while time.monotonic() < deadline:
                                with store.lock:
                                    downloads = list(store.attachment_downloads)
                                    delivered = not store.inbox.get(aci) and any(
                                        key[:2] == (harmony_account, aci) and key not in forward_envelopes
                                        for key in store.received_envelopes
                                    )
                                    if len(downloads) == 2 and delivered:
                                        upload = store.attachment_uploads[downloads[-1]]
                                        returned = upload.data
                                        digest = hashlib.sha256(returned).hexdigest()
                                        assert digest != report['attachmentTransfer']['ciphertextSha256']
                                        assert marker not in returned
                                        report['returnedAttachment'] = {'ciphertextSha256': digest, 'ciphertextBytes': len(returned),
                                                                        'committedChunkSizes': list(upload.committed_chunk_sizes)}
                                        if args.large_attachment_bytes is not None:
                                            expected_chunks = [min(1024 * 1024, len(returned) - offset)
                                                               for offset in range(0, len(returned), 1024 * 1024)]
                                            assert len(expected_chunks) > 1 and upload.committed_chunk_sizes == expected_chunks
                                            report['checks']['harmonyNativeUploadCommittedBoundedRanges'] = True
                                        break
                                time.sleep(1)
                            else:
                                raise AssertionError('Android did not download the encrypted Harmony attachment')
                            deadline = time.monotonic() + 40
                            matching_documents = []
                            while time.monotonic() < deadline:
                                nodes = ui_nodes()
                                matches = [row for row in nodes if by_id('file_name')(row) and row.get('text') == name]
                                if len(matches) >= 2:
                                    report['checks']['androidDisplayedReturnedNativeFile'] = True
                                    matching_documents = matches
                                    break
                                time.sleep(1)
                            if not matching_documents:
                                raise AssertionError('Android did not display the returned document in the original conversation')
                            if args.conversation_compose:
                                assert any(ORDINARY_FILE_CAPTION in row.get('text','') for row in nodes), 'Android did not decrypt the real file caption'
                                report['checks']['androidDecryptedOrdinaryConversationFileCaption'] = True
                            if not args.verify_returned_file_bytes:
                                return

                            # In the isolated LTR conversation, the inbound and outbound document bubbles occupy opposite edges.
                            bounds = sorted(tuple(map(int, re.findall(r'\d+', row.get('bounds', '')))) for row in matching_documents)
                            assert len(bounds) == 2 and all(len(rect) == 4 for rect in bounds) and bounds[0][0] < bounds[1][0], bounds
                            assert staged_document == '/sdcard/Download/' + name
                            command('shell', 'rm', '-f', staged_document)
                            assert name not in command('shell', 'ls', '-1', '/sdcard/Download').splitlines()
                            left, top, right, bottom = bounds[0]
                            x, y = str((left + right) // 2), str((top + bottom) // 2)
                            command('shell', 'input', 'swipe', x, y, x, y, '900')
                            wait_control(by_id('conversation_reaction_scrubber'), 'the original Android message options')
                            # The original context menu is a non-focusable popup, outside the active UI hierarchy.
                            screenshot = out / 'android-returned-file-menu.png'
                            raw = subprocess.run([adb, '-s', args.serial, 'exec-out', 'screencap', '-p'],
                                                 capture_output=True, timeout=20, check=True).stdout
                            screenshot.write_bytes(raw)
                            ocr = subprocess.run(['powershell.exe', '-NoProfile', '-File',
                                                  str(Path(__file__).with_name('find_screenshot_word.ps1')),
                                                  '-ImagePath', str(screenshot), '-Word', 'Save'],
                                                 capture_output=True, text=True, timeout=20, check=True)
                            coordinates = json.loads(ocr.stdout)
                            assert len(coordinates) == 1, 'The Android message menu must show exactly one Save action'
                            target = coordinates[0]
                            report['androidNativeSaveAction'] = {'screenshot': screenshot.name, **target}
                            command('shell', 'input', 'tap', str(target['x']), str(target['y']))
                            tap(wait_control(lambda row: row.get('package') == package and row.get('resource-id') == 'android:id/button1'
                                             and row.get('text') == 'Save', 'confirm saving the returned document'))
                            deadline = time.monotonic() + 30
                            while time.monotonic() < deadline:
                                if name in command('shell', 'ls', '-1', '/sdcard/Download').splitlines():
                                    saved = out / 'android-received-return.txt'
                                    command('pull', staged_document, str(saved))
                                    if saved.read_bytes() == fixture:
                                        report['returnedAttachment']['nativeExportSha256'] = hashlib.sha256(saved.read_bytes()).hexdigest()
                                        report['checks']['androidExportedReturnedAttachmentWithExactBytes'] = True
                                        return
                                time.sleep(1)
                            raise AssertionError('Android system export did not reproduce the original attachment bytes')

                        forward_envelopes = set()
                        def capture_forward_and_reply(harmony_account):
                            with store.lock:
                                forward_envelopes.update(key for key in store.received_envelopes if key[:2] == (harmony_account, aci))
                            reply_to_harmony(harmony_account)

                        def verify_ordinary_conversation(harmony_account):
                            wait_for_harmony_text(ORDINARY_TEXT)
                            with store.lock:
                                frames=[value for key,value in store.received_envelopes.items()
                                        if key not in forward_envelopes and key[:2]==(harmony_account,aci)]
                                assert len(frames)==1 and len(frames[0]['messages'])==1
                                message=frames[0]['messages'][0]
                                assert message['type']==1 and ORDINARY_TEXT.encode() not in base64.b64decode(message['content'],validate=True)
                            deadline=time.monotonic()+30
                            while time.monotonic()<deadline:
                                with store.lock:
                                    if not store.inbox.get(aci):break
                                time.sleep(1)
                            else:raise AssertionError('Original Android did not acknowledge the ordinary Chats ciphertext')
                            report['checks']['originalAndroidDecryptedAndAcknowledgedOrdinaryHarmonyChatsText']=True

                        harmony_evidence = out / 'harmony-sender'
                        report['harmonySenderReport'] = 'harmony-sender/report.json'
                        sender_arguments = [
                            '--evidence', str(harmony_evidence), '--serial', args.harmony_serial,
                            '--registration-project', str(args.harmony_sender_project),
                            '--one-time-prekeys', '--upload-prekeys', '--claim-prekeys', '--outgoing-session',
                        ]
                        if args.conversation_media: sender_arguments.append('--conversation-media')
                        if args.conversation_compose: sender_arguments.append('--conversation-compose')
                        if args.conversation_text: sender_arguments.append('--conversation-text')
                        if args.deny_recording_permission: sender_arguments.append('--deny-recording-permission')
                        if args.server_delivery_receipts: sender_arguments.append('--expect-server-delivery-receipts')
                        phase('running-real-harmony-registration-and-conversation-ui')
                        sender_result = send_from_harmony(sender_arguments, shared_store=store, android_recipient=aci,
                            reply_from_android=capture_forward_and_reply if args.harmony_reply else None,
                            file_reply=args.harmony_attachment, verify_attachment_cache=args.harmony_attachment_cache,
                        return_attachment=android_received_return_document if args.harmony_return_attachment else None,
                        attachment_fixture=fixture if args.large_attachment_bytes is not None or png is not None or audio is not None else None,
                        preview_image=png is not None, preview_audio=audio is not None, frozen_sender=frozen_harmony,
                        held_device_leases=reserved_devices,
                        verify_android_conversation=verify_ordinary_conversation if args.conversation_text else None)
                        assert sender_result == 0, 'The controlled Harmony message flow did not complete'
                        if not args.harmony_reply:
                            confirm_forward()
                        elif args.harmony_attachment:
                            check = ('harmonyPlayedAuthenticatedAndroidAudio' if audio is not None else
                                     'harmonyPreviewedAuthenticatedAndroidAttachment' if args.large_attachment_bytes is None
                                     else 'harmonyExportedAuthenticatedAndroidAttachment')
                            report['checks'][check] = True
                        else:
                            report['checks']['harmonyDisplayedDecryptedAndroidReplyAfterRestart'] = True
                    report['passed'] = True
                    break
                for row in nodes:
                    if row.get('text', '').lower() in ('continue', 'get started', 'not now') and row in own:
                        tap(row)
                        break
                    if row.get('resource-id', '').endswith(':id/permission_deny_button'):
                        tap(row)
                        break
                time.sleep(1)
            if not report['passed']:
                raise AssertionError('The native registration phone-number screen was not reached')
        except Exception as error:
            report['error'] = str(error)
            if installed and controlled:
                try:
                    failed_rows = list(ui_nodes())
                    report['failureForegroundPackages'] = sorted({row.get('package', '') for row in failed_rows if row.get('package')})
                    try: owned_pids = command('shell', 'pidof', package).strip().split()
                    except RuntimeError: owned_pids = []
                    report['failureProcessPresent'] = bool(owned_pids)
                    if report.get('ownPidAtStartup'):
                        report['ownInitialProcessStillPresent'] = report['ownPidAtStartup'] in owned_pids
                    metadata = command('shell', 'dumpsys', 'package', package)
                    uid = re.search(r'\buserId=(\d+)\b', metadata)
                    if uid or (len(owned_pids) == 1 and owned_pids[0].isdigit()):
                        private = ROOT/'work/signal-device-diagnostics'/out.name
                        private.mkdir(parents=True, exist_ok=True)
                        own_filter = '--uid='+uid[1] if uid else '--pid='+owned_pids[0]
                        logs = command('logcat', '-d', own_filter, '-b', 'main', '-b', 'crash', '-t', '1000')
                        target = private/'android-own-failure.log'
                        target.write_text(logs, encoding='utf8')
                        report['privateFailureLogSha256'] = hashlib.sha256(target.read_bytes()).hexdigest()
                        report['privateFailureLogFilter'] = 'uid' if uid else 'exact-package-pid'
                    controls = [
                        {field: row.get(field, '') for field in ('resource-id', 'class', 'text', 'content-desc')}
                        for row in failed_rows if row.get('package') in (package, 'android', 'com.android.launcher3',
                          'com.google.android.apps.nexuslauncher', 'com.google.android.permissioncontroller', 'com.android.permissioncontroller')
                    ]
                    (out / 'failed-screen-controls.json').write_text(json.dumps(controls, indent=2), encoding='utf-8')
                except (RuntimeError, ET.ParseError, subprocess.TimeoutExpired):
                    pass
        finally:
            if staged_document:
                try:
                    command('shell', 'rm', '-f', staged_document)
                    report['fixtureDocumentCleaned'] = True
                except Exception as error:
                    report['fixtureDocumentCleanupError'] = str(error)
            if installed:
                try:
                    cleanup_rows = list(ui_nodes())
                except Exception as error:
                    report['ownAnrPrecheckError'] = type(error).__name__
                    cleanup_rows = []
                try:
                    own_anr = any(row.get('package') == 'android' and
                                  row.get('resource-id') == 'android:id/alertTitle' and
                                  row.get('text') in ("Signal isn't responding", 'Signal is not responding')
                                  for row in cleanup_rows)
                    if own_anr:
                        close = [row for row in cleanup_rows if row.get('package') == 'android' and
                                 row.get('resource-id') == 'android:id/aerr_close']
                        assert len(close) == 1, 'No uniquely owned Signal ANR close button'
                        tap(close[0])
                        report['ownAnrClosedThroughSystemDialog'] = True
                except Exception as error:
                    report['ownAnrCloseError'] = type(error).__name__
                report.update(uninstall_owned_android_test_package(command, package))
                try:
                    cleanup_rows = list(ui_nodes())
                    report['ownAnrDialogAbsent'] = not any(row.get('package') == 'android' and
                      row.get('resource-id') == 'android:id/alertTitle' and
                      row.get('text') in ("Signal isn't responding", 'Signal is not responding') for row in cleanup_rows)
                    assert report['ownAnrDialogAbsent'], 'The owned Signal ANR dialog remains visible'
                except Exception as error:
                    report['cleanupError'] = str(error)
                try:
                    command('shell', 'rm', '-f', path)
                except Exception as error:
                    report['uiDumpCleanupError'] = str(error)
            if reversed_port:
                try:
                    command('reverse', '--remove', port)
                except Exception as error:
                    report['forwardCleanupError'] = str(error)
            if server:
                server.shutdown()
                server.server_close()
                report['serviceRequests'] = service_requests
                if args.sender_certificate_oracle:
                    report['senderCertificateServiceRequests']=list(store.sender_certificate_requests)
                if hasattr(server, 'h2_observations'):
                    report['http2TransportObservations'] = server.h2_observations
                if args.harmony_attachment:
                    report['attachmentPutRequests'] = attachment_puts
            clean = (report.get('uninstalled') and report.get('ownAnrDialogAbsent') and not report.get('cleanupError')
                     and not report.get('uiDumpCleanupError') and not report.get('forwardCleanupError')
                     and not report.get('fixtureDocumentCleanupError'))
            if args.sender_certificate_oracle:
                oracle=out/'sender-certificate-oracle'
                owned=oracle/'ownership.json'
                if owned.exists():
                    from android_sender_certificate_reference.oracle import OBSERVER,packages as complete_packages
                    try:
                        report['senderCertificateObserverAbsenceVerified']=OBSERVER not in complete_packages(command)
                        clean=bool(clean and report['senderCertificateObserverAbsenceVerified'])
                    except Exception as error:
                        report['senderCertificateObserverCleanupError']=type(error).__name__
                        clean=False
            report['cleanupCompleted'] = bool(clean)
            if not clean:
                report['passed'] = False
            report['executedScriptSha256'] = hashlib.sha256(EXECUTED_SOURCE).hexdigest()
            phase('finished')
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    if args.sender_certificate_oracle:
        issuer_report=json.loads((out/'sender-certificate-oracle/report.json').read_text(encoding='utf8'))
        report['senderCertificateIssuerOwnedProcessesAbsent']=issuer_report.get('ownedProcessesAbsent') is True
        report['cleanupCompleted']=bool(report['cleanupCompleted'] and report['senderCertificateIssuerOwnedProcessesAbsent'])
        if not report['cleanupCompleted']:report['passed']=False
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(json.dumps(report))
    return 0 if report['passed'] and report['cleanupCompleted'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
