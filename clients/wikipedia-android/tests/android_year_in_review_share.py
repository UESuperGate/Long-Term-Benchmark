"""Verify the pinned Android share UI against a controlled 2025 feed configuration."""
from __future__ import annotations

import argparse
from contextlib import closing
import hashlib
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
from urllib.parse import parse_qs, urlsplit
import xml.etree.ElementTree as ET

from PIL import Image, ImageStat

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from serve_mw_readinglists_router import Router
from year_in_review_geo_device import EDITOR_METRIC_PATH, EditorRewardHandler

PACKAGE = 'org.wikipedia.integration'
BROWSER_FIXTURE = 'org.wikipedia.benchbrowser'
BROWSER_ROLE = 'android.app.role.BROWSER'
COMMIT = '6a085362ecf74ff69a3abf689038ba2882976c07'
PORT = 18765
CONFIG_PATH = '/api/rest_v1/feed/configuration'
DONATION_PATH = '/yir-donation'
PREFS = f'shared_prefs/{PACKAGE}_preferences.xml'
YEAR = {'year': 2025, 'activeStartDate': '2025-01-01T00:00:00', 'activeEndDate': '2027-12-31T23:59:59',
        'dataStartDate': '2025-01-01T00:00:00', 'dataEndDate': '2025-12-31T23:59:59',
        'hideCountryCodes': [], 'hideDonateCountryCodes': []}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial', required=True)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--build-report', required=True, type=Path)
    parser.add_argument('--library', required=True, type=Path)
    account = parser.add_mutually_exclusive_group()
    account.add_argument('--authenticated', action='store_true', help='Use the isolated MediaWiki account to exercise the personalized deck')
    account.add_argument('--guest-feed', action='store_true', help='Check public statistics from the shared annual feed without logging in')
    parser.add_argument('--block-guest-donation', action='store_true', help='Include the fixture country in the annual donation exclusion list')
    parser.add_argument('--guest-donation-handoff', action='store_true',
                        help='Open the loopback donation page through the native Android controls')
    parser.add_argument('--browser-fixture', type=Path,
                        help='Temporarily use the loopback-only browser role holder on the test emulator')
    parser.add_argument('--editor-reward', action='store_true',
                        help='Verify the signed-in reward using controlled monthly edit metrics')
    parser.add_argument('--controlled-geocoder', action='store_true',
                        help='If the device returns no country, supply France to the persisted model it computed')
    args = parser.parse_args()
    if args.controlled_geocoder and not args.authenticated:
        parser.error('--controlled-geocoder requires the personalized deck')
    if args.block_guest_donation and not args.guest_feed:
        parser.error('--block-guest-donation requires --guest-feed')
    if args.guest_donation_handoff and (not args.guest_feed or args.block_guest_donation):
        parser.error('--guest-donation-handoff requires an eligible guest feed')
    if args.browser_fixture and not args.guest_donation_handoff:
        parser.error('--browser-fixture requires --guest-donation-handoff')
    if args.editor_reward and not args.authenticated:
        parser.error('--editor-reward requires --authenticated')
    credentials = ROOT / '_sources/integration-services/private'
    username = (credentials / 'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip() if args.authenticated else ''
    password = (credentials / 'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip() if args.authenticated else ''
    build = json.loads(args.build_report.read_bytes())
    assert build['passed'] and build['androidCommit'] == COMMIT and build['variant'] == 'prodDebug'
    assert build['reversePort'] == 80 and build['hostPort'] == PORT and build['loopbackAuthority'] == 'localhost'
    if args.guest_donation_handoff:
        assert build.get('donationDestinationOverlay') == 'http://localhost' + DONATION_PATH
    apk = Path(build['artifact']['path'])
    with apk.open('rb') as handle:
        apk_sha = hashlib.file_digest(handle, 'sha256').hexdigest()
    assert apk_sha == build['artifact']['sha256']
    history = json.loads(args.library.read_bytes())['history']
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    (out / 'build-receipt.json').write_bytes(args.build_report.read_bytes())
    (out / 'history-fixture.json').write_bytes(args.library.read_bytes())
    config = json.dumps({'commonv1': {'yir': [YEAR]}, 'androidv1': {}}).encode('utf8')
    if args.guest_feed:
        feed = json.loads(Path(__file__).with_name('year_in_review_guest_feed.json').read_bytes())
        if args.block_guest_donation:
            next(row for row in feed['commonv1']['yir'] if row['year'] == 2025)['hideDonateCountryCodes'] = ['FR']
        config = json.dumps(feed).encode('utf8')
    configuration_enabled = not args.authenticated
    (out / 'feed-configuration.json').write_bytes(config)
    report = {'passed': False, 'platform': 'android', 'agentResult': False, 'androidCommit': COMMIT,
              'variant': 'prodDebug', 'apkSha256': apk_sha, 'package': PACKAGE, 'steps': [], 'configurationReads': 0,
              'sharedSlides': {}, 'controlledGeocoder': False}
    if args.browser_fixture:
        with args.browser_fixture.open('rb') as handle:
            report['browserFixtureSha256'] = hashlib.file_digest(handle, 'sha256').hexdigest()
    adb = str(android_sdk() / 'platform-tools' / 'adb.exe')
    remote_layout = '/data/local/tmp/ltb-wikipedia-yir-share.xml'
    donation_requests = []

    class FeedConfiguration(EditorRewardHandler):
        # Review does not use ReadingLists. Leave requests to the private wiki's normal response.
        protocol_version = Router.protocol_version
        rl_port = PORT

        def log_message(self, *_):
            pass

        def do_GET(self):
            url = urlsplit(self.path)
            if args.editor_reward and (url.path == EDITOR_METRIC_PATH or
                                       url.path == '/w/api.php' and parse_qs(url.query).get('meta') == ['userinfo|globaluserinfo']):
                EditorRewardHandler.do_GET(self)
                return
            if args.guest_donation_handoff and url.path == DONATION_PATH:
                content = b'<!doctype html><title>Wikipedia test donation</title><h1>Wikipedia test donation</h1>'
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(content)))
                self.end_headers()
                self.wfile.write(content)
                donation_requests.append(parse_qs(url.query))
                return
            if url.path != CONFIG_PATH:
                if args.authenticated:
                    Router.do_GET(self)
                else:
                    self.send_error(404)
                return
            if configuration_enabled:
                report['configurationReads'] += 1
            payload = config if configuration_enabled else b'{"commonv1":{"yir":[]},"androidv1":{}}'
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            if args.guest_feed:
                self.send_header('Set-Cookie', 'GeoIP=FR:IDF:Paris:48.86:2.34:v4; Path=/')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Content-Length', str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def do_POST(self):
            if args.authenticated:
                super().do_POST()
            else:
                self.send_error(404)

    def redact(raw):
        for value in (username,password):
            if value:
                raw=raw.replace(value,'[redacted]')
        return re.sub(r'(app_install_id=)[^&\s"<>]*', r'\1[redacted]', raw)

    def command(*values, data=None, binary=False):
        if values[0] in ('shell', 'exec-out'):
            values = (values[0], shlex.join(values[1:]))
        result = subprocess.run([adb, '-s', args.serial, *values], input=data, capture_output=True, timeout=80)
        if result.returncode:
            raise RuntimeError(redact((result.stdout + result.stderr).decode('utf8', errors='replace').strip()))
        return result.stdout if binary else result.stdout.decode('utf8', errors='replace')

    def dump(name):
        command('shell', 'rm', '-f', remote_layout)
        command('shell', 'uiautomator', 'dump', remote_layout)
        raw = command('shell', 'cat', remote_layout)
        (out / (name + '.xml')).write_text(redact(raw), encoding='utf8')
        return ET.fromstring(raw).iter('node')

    def wait(name, pick, *, dismiss=False):
        deadline = time.monotonic() + 75
        while time.monotonic() < deadline:
            try:
                nodes = list(dump(name))
            except (RuntimeError, ET.ParseError):
                time.sleep(1)
                continue
            if dismiss:
                overlay = next((node for node in nodes if node.get('resource-id', '').rsplit('/', 1)[-1] in (
                    'fragment_onboarding_skip_button', 'view_announcement_action_negative', 'permission_allow_button', 'closeButton') or
                    node.get('text') in ('No thanks', 'Got it')), None)
                if overlay is not None:
                    tap(overlay, 'dismiss-welcome-overlay')
                    continue
            result = next((node for node in nodes if pick(node)), None)
            if result is not None:
                return result
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + name)

    def tap(node, name):
        left, top, right, bottom = map(int, re.findall(r'\d+', node.get('bounds', '')))
        assert right > left and bottom > top
        command('shell', 'input', 'tap', str((left + right) // 2), str((top + bottom) // 2))
        report['steps'].append({'name': name, 'bounds': [left, top, right, bottom], 'realUi': True})

    def resource(name):
        return lambda node: (node.get('resource-id') or '').endswith(':id/' + name)

    def login_to_private_site():
        tap(wait('login-more', resource('nav_tab_more')), 'login-more')
        tap(wait('login-entry', resource('main_drawer_login_button')), 'login-entry')
        alternative = resource('create_account_login_button')
        username_field = resource('login_username_text')
        entry = wait('login-form-or-register', lambda node: username_field(node) or alternative(node))
        if alternative(entry):
            tap(entry, 'existing-account')
        for field,label,value in ((username_field,'enter-login-name',username),
                                  (resource('login_password_input'),'enter-login-password',password)):
            parent = wait(label, field)
            editable = next((node for node in parent.iter('node') if node.get('class') == 'android.widget.EditText'), parent)
            tap(editable,label)
            command('shell', 'input', 'text', value.replace(' ', '%s'))
        tap(wait('login-submit', resource('login_button')), 'login-submit')
        tap(wait('authenticated-home', resource('nav_tab_more'), dismiss=True), 'authenticated-more')
        wait('authenticated-drawer-account', lambda n: n.get('text') == username or n.get('content-desc') == username)
        report['authenticatedNativeAccount'] = True
        command('shell', 'input', 'keyevent', '4')

    def read_private(path):
        return command('exec-out', 'run-as', PACKAGE, 'cat', path, binary=True)

    def write_private(path, body):
        command('shell', 'run-as', PACKAGE, 'sh', '-c', 'cat > ' + shlex.quote(path), data=body, binary=True)
        assert read_private(path) == body

    def prefs():
        return ET.fromstring(read_private(PREFS))

    def set_pref(tree, name, kind, value):
        current = tree.find(f"*[@name='{name}']")
        if current is not None:
            tree.remove(current)
        node = ET.SubElement(tree, kind, {'name': name})
        if kind == 'string':
            node.text = value
        else:
            node.set('value', value)

    def seed_history():
        with tempfile.TemporaryDirectory(prefix='ltb-android-yir-') as temporary:
            db = Path(temporary) / 'wikipedia.db'
            db.write_bytes(read_private('databases/wikipedia.db'))
            try:
                wal = read_private('databases/wikipedia.db-wal')
            except RuntimeError:
                wal = b''
            if wal:
                db.with_name('wikipedia.db-wal').write_bytes(wal)
            with closing(sqlite3.connect(db)) as connection:
                connection.execute('PRAGMA wal_checkpoint(TRUNCATE)')
                for visit in history:
                    page = visit['page']
                    title = page['title'].replace(' ', '_')
                    point = page['coordinates'][0]
                    connection.execute(
                        'INSERT INTO HistoryEntry (authority,lang,apiTitle,displayTitle,namespace,timestamp,source,prevId) '
                        'VALUES (?,?,?,?,?,?,?,-1)',
                        ('localhost', 'en', title, page['title'], '', visit['visited'], visit['source']),
                    )
                    connection.execute(
                        'INSERT OR REPLACE INTO PageImage (lang,namespace,apiTitle,imageName,description,timeSpentSec,geoLat,geoLon) '
                        'VALUES (?,?,?,NULL,?,?,?,?)',
                        ('en', '', title, page['description'], visit['timeSpentSec'], point['lat'], point['lon']),
                    )
                connection.commit()
                connection.execute('PRAGMA wal_checkpoint(TRUNCATE)')
            remote = f'/data/local/tmp/ltb-android-yir-{os.getpid()}.db'
            try:
                command('push', str(db), remote)
                command('shell', 'run-as', PACKAGE, 'rm', '-f', 'databases/wikipedia.db-wal', 'databases/wikipedia.db-shm')
                command('shell', 'sh', '-c', f'cat {shlex.quote(remote)} | run-as {PACKAGE} tee databases/wikipedia.db >/dev/null')
                restored = read_private('databases/wikipedia.db')
                expected = db.read_bytes()
                assert restored == expected, f'Android database staging changed bytes: {len(restored)} of {len(expected)}'
            finally:
                command('shell', 'rm', '-f', remote)

    def launch_and_open_review():
        command('shell', 'am', 'start', '-W', '-n', PACKAGE + '/org.wikipedia.main.MainActivity')
        more = resource('nav_tab_more')

        def is_review(node):
            return node.get('text') == 'Get started' or node.get('content-desc') == 'Navigate Right'

        entry = wait('review-or-more-tab', lambda node: more(node) or is_review(node), dismiss=True)
        if more(entry):
            tap(entry, 'more-tab')
            tap(wait('review-entry', resource('main_drawer_year_in_review_container')), 'review-entry')
            entry = wait('review-start', is_review)
        if entry.get('text') == 'Get started':
            tap(entry, 'review-start')
        deck = wait('review-deck-or-personalization', lambda node: node.get('content-desc') == 'Navigate Right' or
                    node.get('text') == 'Continue without logging in')
        if deck.get('text') == 'Continue without logging in':
            assert not args.authenticated, 'The personalized review did not retain the isolated account'
            tap(deck, 'continue-without-account')
            wait('review-deck', lambda node: node.get('content-desc') == 'Navigate Right')

    def read_model():
        node = prefs().find("string[@name='yirModelData']")
        assert node is not None and node.text
        return json.loads(node.text)

    def share_slide(label):
        tap(wait('share-' + label, lambda node: node.get('content-desc') == 'Share Icon'), 'share-' + label)
        wait('share-sheet-' + label, lambda node: node.get('package') in ('android', 'com.android.intentresolver') and
             (node.get('text') in ('Share via', 'Sharing image') or 'chooser' in node.get('resource-id', '')))
        path = out / ('shared-' + label + '.jpg')
        path.write_bytes(read_private('cache/share/yir_2025.jpg'))
        with Image.open(path) as picture:
            assert picture.format == 'JPEG' and min(picture.size) > 100
            assert max(ImageStat.Stat(picture.convert('RGB')).stddev) > 5
            report['sharedSlides'][label] = {'size': list(picture.size), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
        command('shell', 'input', 'keyevent', '4')
        wait('return-from-share-' + label, lambda node: node.get('content-desc') == 'Navigate Right')

    def check_donation_handoff(nodes, label, headline, campaign):
        pid = command('shell', 'pidof', PACKAGE).strip()
        assert pid.isdigit()
        previous = len(donation_requests)
        tap(next(node for node in nodes if node.get('text') == 'Donate'), 'open-donation-' + label)
        deadline = time.monotonic() + 55
        browser = False
        opened_dialog = False
        while time.monotonic() < deadline:
            activities = command('shell', 'dumpsys', 'activity', 'activities')
            resumed = [line for line in activities.splitlines() if 'resumedactivity' in line.lower()]
            browser = any((BROWSER_FIXTURE + '/' in line if args.browser_fixture else
                           PACKAGE not in line and ('chrome' in line.lower() or 'browser' in line.lower()))
                          for line in resumed)
            if any('org.chromium.chrome.browser.firstrun.FirstRunActivity' in line for line in resumed):
                report['browserFirstRun'] = True
                raise AssertionError('Chrome stopped at its first-run screen before loading the local donation page')
            if browser and len(donation_requests) > previous:
                break
            if not opened_dialog:
                try:
                    option = next((node for node in dump('donate-options-' + label)
                                   if resource('donateOtherButton')(node)), None)
                except (RuntimeError, ET.ParseError):
                    option = None
                if option is not None:
                    tap(option, 'other-payment-' + label)
                    opened_dialog = True
            time.sleep(.5)
        else:
            raise AssertionError('The Android browser did not reach the controlled donation page: ' + label)
        query = donation_requests[previous]
        assert query['wmf_medium'] == ['WikipediaApp'] and query['wmf_campaign'] == ['Android']
        assert query['wmf_source'][0].startswith(campaign), query['wmf_source']
        # Keep the exported evidence scoped to the campaign. The frozen version
        # also supplies a local installation identifier to the test endpoint.
        report.setdefault('donationHandoffs', {})[label] = {
            'query': {key: query[key] for key in ('wmf_medium', 'wmf_campaign', 'wmf_source', 'uselang')},
            'openedPaymentOptions': opened_dialog, 'browserForeground': browser,
        }
        command('shell', 'input', 'keyevent', '4')
        wait('return-donation-' + label, lambda node: node.get('text') == headline)
        assert command('shell', 'pidof', PACKAGE).strip() == pid
        report['donationHandoffs'][label]['restoredHeadline'] = headline

    lock = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    mapped = installed = False
    previous_browsers = []
    fixture_installed = False
    role_change_attempted = False
    with lock.open('a+') as lease:
        flock(lease, LOCK_EX)
        try:
            assert 'package:' + PACKAGE not in command('shell', 'pm', 'list', 'packages', PACKAGE).splitlines()
            if args.browser_fixture:
                assert args.serial.startswith('emulator-'), 'Browser fixture is limited to the test emulator'
                assert 'package:' + BROWSER_FIXTURE not in command('shell', 'pm', 'list', 'packages', BROWSER_FIXTURE).splitlines()
                previous_browsers = command('shell', 'cmd', 'role', 'get-role-holders', BROWSER_ROLE).split()
                assert len(previous_browsers) <= 1 and all(re.fullmatch(r'[a-zA-Z0-9_.]+', p) for p in previous_browsers)
                assert 'Success' in command('install', str(args.browser_fixture))
                fixture_installed = True
                role_change_attempted = True
                command('shell', 'cmd', 'role', 'add-role-holder', BROWSER_ROLE, BROWSER_FIXTURE)
                assert command('shell', 'cmd', 'role', 'get-role-holders', BROWSER_ROLE).split() == [BROWSER_FIXTURE]
                report['browserFixtureRoleHolder'] = BROWSER_FIXTURE
            with ThreadingHTTPServer(('127.0.0.1', 0), FeedConfiguration) as server:
                server.editor = username
                server.editor_reads = []
                worker = threading.Thread(target=server.serve_forever, daemon=True)
                worker.start()
                try:
                    command('reverse', '--no-rebind', 'tcp:80', f'tcp:{server.server_port}')
                    mapped = True
                    assert 'Success' in command('install', str(apk))
                    installed = True
                    command('shell', 'am', 'start', '-W', '-n', PACKAGE + '/org.wikipedia.main.MainActivity')
                    wait('home', resource('nav_tab_more'), dismiss=True)
                    if args.authenticated:
                        login_to_private_site()
                        configuration_enabled = True
                    command('shell', 'am', 'force-stop', PACKAGE)
                    settings = prefs()
                    for key in ('showDeveloperSettings', 'isYearInReviewEnabled'):
                        set_pref(settings, key, 'boolean', 'true')
                    if args.editor_reward:
                        set_pref(settings, 'RESTBaseUriFormat', 'string', 'http://localhost/api/rest_v1/')
                    write_private(PREFS, ET.tostring(settings, encoding='utf8'))
                    seed_history()
                    launch_and_open_review()
                    assert report['configurationReads'] > 0
                    model = read_model()
                    baseline = model['2025']
                    assert baseline['localReadingArticlesCount'] == 6 and baseline['totalReadingTimeMinutes'] == 9, baseline
                    assert len(baseline['largestClusterArticles']) >= 2 and abs(baseline['largestClusterLocation']['first'] - 48.86) < .03
                    (out / 'computed-model.json').write_text(json.dumps(model, indent=2), encoding='utf8')
                    if not args.editor_reward:
                        share_slide('standard')
                    if not baseline['largestClusterCountryName'] and args.controlled_geocoder:
                        command('shell', 'am', 'force-stop', PACKAGE)
                        settings = prefs()
                        model = read_model()
                        model['2025']['largestClusterCountryName'] = 'France'
                        set_pref(settings, 'yirModelData', 'string', json.dumps(model))
                        write_private(PREFS, ET.tostring(settings, encoding='utf8'))
                        report['controlledGeocoder'] = True
                        launch_and_open_review()
                    guest_text = set()
                    for index in range(12):
                        slide_path = f'review-slide-{index}'
                        wait(slide_path, lambda node: node.get('package') == PACKAGE)
                        nodes = list(ET.parse(out / (slide_path + '.xml')).iter('node'))
                        if args.editor_reward and any(node.get('text') == 'New app icon unlocked for your home screen' for node in nodes):
                            assert baseline['userEditsCount'] == 9 and baseline['isCustomIconUnlocked'] is True
                            assert server.editor_reads == ['private MediaWiki verified the active account', EDITOR_METRIC_PATH]
                            report['editorReward'] = {'visible': True, 'serviceReads': list(server.editor_reads), 'monthlyEdits': [3, 6]}
                            break
                        if args.guest_feed:
                            slide_text = {node.get('text', '') for node in nodes}
                            if 'Share highlights' in slide_text:
                                report['guestSummaryDonationVisible'] = 'Donate' in slide_text
                                guest_text.update(slide_text - {'Donate'})
                                report['guestReachedHighlights'] = True
                                break
                            guest_text.update(slide_text)
                            if args.guest_donation_handoff and index == 0:
                                check_donation_handoff(nodes, 'toolbar', 'We spent 120 hours reading',
                                                       'enFR_appmenu_yir_lo_en_collhours')
                            reward = 'Unlock your contributor reward for next year!'
                            if args.guest_donation_handoff and reward in slide_text:
                                check_donation_handoff(nodes, 'reward', reward,
                                                       'enFR_appmenu_yir_lo_en_nondonoricon')
                        if not args.editor_reward and any(node.get('text', '').startswith('Articles you read are closest to ') for node in nodes):
                            share_slide('geo')
                            break
                        next_control = next((node for node in nodes if node.get('content-desc') == 'Navigate Right' and
                                             node.get('enabled') == 'true'), None)
                        if next_control is None:
                            break
                        tap(next_control, 'advance-slide')
                        time.sleep(.6)
                    if args.editor_reward:
                        assert report.get('editorReward'), 'The unlocked editor reward did not render'
                    elif args.authenticated:
                        assert 'geo' in report['sharedSlides'], 'Geographic slide was unavailable on the Android reference'
                    else:
                        assert 'geo' not in report['sharedSlides'], 'The signed-out deck exposed a geographic slide'
                        report['signedOutDeckExcludesGeography'] = True
                    if args.guest_feed:
                        assert report.get('guestReachedHighlights'), 'The anonymous deck did not reach highlights'
                        text = '\n'.join(sorted(guest_text))
                        expected = {'readingHours': 120, 'readingYears': 3, 'savedArticles': 42,
                                    'globalEdits': 96, 'englishEdits': 82, 'englishBytesAdded': 217}
                        assert all(re.search(rf'\b{value}\b', text) for value in expected.values()), text
                        assert 'Controlled public article' in text, text
                        forbidden = {'999', '777', baseline['largestClusterCountryName'], *baseline['largestClusterArticles']}
                        assert not any(item and re.search(rf'\b{re.escape(item)}\b', text) for item in forbidden), text
                        has_reward = 'Unlock your contributor reward for next year!' in guest_text
                        has_donate = 'Donate' in guest_text
                        assert has_reward == has_donate == (not args.block_guest_donation), text
                        report['guestDeck'] = {'publicMetrics': expected, 'publicArticle': 'Controlled public article',
                                               'privateReadingDetailsHidden': True, 'rewardVisible': has_reward,
                                               'donationVisible': has_donate, 'donationBlocked': args.block_guest_donation,
                                               'geoIpFixtureCountry': 'FR'}
                    if args.guest_donation_handoff:
                        assert set(report['donationHandoffs']) == {'toolbar', 'reward'}
                    report['passed'] = True
                finally:
                    server.shutdown()
                    worker.join()
        except Exception as error:
            report['error'] = str(error)
            raise
        finally:
            cleanup = []
            if role_change_attempted:
                try:
                    if previous_browsers:
                        command('shell', 'cmd', 'role', 'add-role-holder', BROWSER_ROLE, previous_browsers[0])
                    else:
                        command('shell', 'cmd', 'role', 'remove-role-holder', BROWSER_ROLE, BROWSER_FIXTURE)
                    assert command('shell', 'cmd', 'role', 'get-role-holders', BROWSER_ROLE).split() == previous_browsers
                    report['browserRoleRestored'] = True
                except (AssertionError, RuntimeError, subprocess.TimeoutExpired) as error:
                    cleanup.append(str(error) or 'Previous browser role could not be verified')
            operations = ((mapped, 'reverseRemoved', ('reverse', '--remove', 'tcp:80')),
                          (installed, 'uninstalled', ('uninstall', PACKAGE)),
                          (installed, 'layoutRemoved', ('shell', 'rm', '-f', remote_layout)),
                          (fixture_installed, 'browserFixtureUninstalled', ('uninstall', BROWSER_FIXTURE)))
            for active, field, operation in operations:
                if active:
                    try:
                        command(*operation)
                        report[field] = True
                    except (RuntimeError, subprocess.TimeoutExpired) as error:
                        cleanup.append(str(error))
            if cleanup:
                report['passed'] = False
                report['cleanupErrors'] = cleanup
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
        if cleanup:
            raise RuntimeError('Device cleanup failed')


if __name__ == '__main__':
    main()
