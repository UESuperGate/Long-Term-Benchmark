"""Check the native review against a dated library seeded in an isolated HAP."""
from __future__ import annotations

import argparse
import hashlib
from http.client import HTTPConnection
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import subprocess
import sys
from threading import Thread
import time
from urllib.parse import parse_qs, urlsplit

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from serve_mw_readinglists_router import Router

BUNDLE = 'org.wikipedia.harmony.yirfixture'
MEDIAWIKI_PORT = 18765
GUEST_FEED_PORT = 18768
FEED_PATH = '/api/rest_v1/feed/configuration'
DONATION_PATH = '/yir-donation'
DONATION_HOST = 'https://donate.wikimedia.org/'
DONATION_FIXTURE = f'http://127.0.0.1:{GUEST_FEED_PORT}{DONATION_PATH}'
EDITOR_METRIC_PATH = '/api/rest_v1/metrics/edits/v3/per_editor/142/all_page_types/monthly/20250101/20251231'
GUEST_FEED = Path(__file__).with_name('year_in_review_guest_feed.json')
FIXTURE_OVERLAY = {
    'AppScope/app.json5',
    'entry/src/main/ets/entryability/EntryAbility.ets',
    'entry/src/main/resources/base/profile/shortcuts_config.json',
}


class GuestFeedHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == DONATION_PATH and self.server.donation_requests is not None:
            content = b'<!doctype html><title>Wikipedia test donation</title><h1>Wikipedia test donation</h1>'
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Content-Length', str(len(content)))
            self.end_headers()
            self.wfile.write(content)
            self.server.donation_requests.append(parse_qs(url.query))
            return
        if url.path != FEED_PATH:
            self.send_error(404)
            return
        content = self.server.feed
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Set-Cookie', 'GeoIP=FR:IDF:Paris:48.86:2.34:v4; Path=/')
        self.send_header('Content-Length', str(len(content)))
        self.end_headers()
        self.wfile.write(content)
        self.server.feed_reads.append(self.path)

    def log_message(self, format, *args):
        pass


class EditorRewardHandler(Router):
    protocol_version = 'HTTP/1.0'
    rl_port = MEDIAWIKI_PORT

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == FEED_PATH:
            self.json_response(json.loads(GUEST_FEED.read_bytes()))
        elif url.path == '/w/api.php' and parse_qs(url.query).get('meta') == ['userinfo|globaluserinfo']:
            upstream = HTTPConnection('127.0.0.1', MEDIAWIKI_PORT, timeout=15)
            try:
                upstream.request('GET', '/w/api.php?action=query&meta=userinfo&format=json&formatversion=2',
                                 headers={'Cookie': self.headers.get('Cookie', '')})
                response = upstream.getresponse()
                user = json.loads(response.read()).get('query', {}).get('userinfo', {})
            finally:
                upstream.close()
            if response.status != 200 or not user.get('id') or user.get('name') != self.server.editor:
                self.send_error(403)
                return
            self.server.editor_reads.append('private MediaWiki verified the active account')
            self.json_response({'query': {'userinfo': user, 'globaluserinfo': {'id': 142}}})
        elif url.path == EDITOR_METRIC_PATH:
            self.server.editor_reads.append(url.path)
            self.json_response({'items': [{'edit_count': 3}, {'edit_count': 6}]})
        else:
            super().do_GET()

    def json_response(self, value):
        payload = json.dumps(value).encode('utf8')
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, format, *args):
        pass


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--controlled-geocoder', action='store_true', help='Require the fixture country and native map rendering')
    account = parser.add_mutually_exclusive_group()
    account.add_argument('--authenticated', action='store_true', help='Use the isolated MediaWiki account for personalized slides')
    account.add_argument('--guest-feed', action='store_true', help='Check public statistics from a controlled annual feed without logging in')
    parser.add_argument('--block-guest-donation', action='store_true', help='Include the fixture country in the annual donation exclusion list')
    parser.add_argument('--guest-donation-handoff', action='store_true',
                        help='Open the loopback donation page from the toolbar and reward button')
    parser.add_argument('--editor-reward', action='store_true',
                        help='Verify the signed-in reward using controlled monthly edit metrics')
    parser.add_argument('--share', action='store_true', help='Check the native share panel and the actual JPEG for two slides')
    args = parser.parse_args()
    if args.block_guest_donation and not args.guest_feed:
        parser.error('--block-guest-donation requires --guest-feed')
    if args.guest_donation_handoff and (not args.guest_feed or args.block_guest_donation):
        parser.error('--guest-donation-handoff requires an eligible guest feed')
    if args.editor_reward and not args.authenticated:
        parser.error('--editor-reward requires --authenticated')
    project = args.project.resolve()
    product = ROOT / 'clients/wikipedia-android/harmony'
    output = args.evidence.resolve()
    output.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    credentials = ROOT / '_sources/integration-services/private'
    username = (credentials / 'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip() if args.authenticated else ''
    password = (credentials / 'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip() if args.authenticated else ''
    report = {'passed': False, 'platform': 'harmony', 'agentResult': False, 'bundle': BUNDLE, 'steps': [],
              'scope': 'Native review with dated article history seeded in an isolated app; system geocoder unchanged'}
    overlay = FIXTURE_OVERLAY.copy()
    if args.controlled_geocoder or args.authenticated or args.guest_feed:
        overlay.add('entry/src/main/ets/app/Runtime.ets')
    if args.controlled_geocoder:
        report['scope'] = 'Native review map with dated app history and a fixed reverse-geocoding service response'
    if args.guest_feed:
        report['scope'] = 'Native signed-out review reads the controlled feed while withholding seeded private history'
    if args.guest_donation_handoff:
        report['scope'] = 'Native eligible guest donation controls hand off to the browser and preserve review position on return'
    if args.editor_reward:
        report['scope'] = 'Native signed-in editor reward after the annual edit service returns positive monthly counts'
    (output / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def redact(text):
        for value in (username, password):
            if value:
                text = text.replace(value, '[redacted]')
        return text

    def hdc(*values):
        process = subprocess.run([binary, '-t', target, *values], capture_output=True, text=True,
                                 encoding='utf8', errors='replace', timeout=50)
        if process.returncode or '[Fail]' in process.stdout:
            raise RuntimeError(redact(process.stdout + process.stderr))
        return process.stdout

    def rows(name):
        remote = re.search(r'/data/\S+\.json', hdc('shell', 'uitest', 'dumpLayout'))
        assert remote, 'No native layout received'
        raw = hdc('shell', 'cat', remote.group())
        (output / (name + '.json')).write_text(redact(raw), encoding='utf8')

        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)

        return [row for row in walk(json.loads(raw)) if row.get('visible') == 'true']

    def wait(control, name, text=None):
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            found = rows(name)
            if any((not control or row.get('id') == control) and (text is None or row.get('text') == text) for row in found):
                return found
            time.sleep(1)
        raise AssertionError('Native control unavailable: ' + control)

    def tap(control, name, value=None):
        before = output / (name + '-before.json')
        options = {} if value is None else dict(action_type='inputText', text_value=value, replace_text=True, hide_keyboard=True)
        result = tap_control(binary, target, control, name, before, **options)
        for path in (before, before.with_name(before.stem + '-after.json')):
            if path.is_file():
                path.write_text(redact(path.read_text(encoding='utf8')), encoding='utf8')
        report['steps'].append(json.loads(redact(json.dumps(result))))
        assert result['performed'], 'Native input failed: ' + control

    def map_port(port, host_port=None, *, allow_existing=False):
        nonlocal mapped
        tcp = f'tcp:{port}'
        host_tcp = f'tcp:{host_port or port}'
        existing = next((parts for line in hdc('fport', 'ls').splitlines()
                         if (parts := line.split())[:2] == [target, tcp] and parts[-1] == '[Reverse]'), None)
        if existing is not None:
            assert allow_existing and existing[2] == host_tcp, f'The isolated device port is already mapped: {tcp}'
            return
        hdc('rport', tcp, host_tcp)
        mapped = (tcp, host_tcp)

    def login():
        if not args.editor_reward:
            map_port(MEDIAWIKI_PORT, allow_existing=True)
        wait('nav-more', 'home-ready-for-login')
        tap('nav-more', 'more-for-login')
        tap('account', 'open-account')
        tap('login-username', 'enter-account-name', username)
        tap('login-password', 'enter-account-password', password)
        tap('login-submit', 'submit-account-login')
        wait('', 'signed-in', text='Logged in as ' + username)
        report['authenticatedNativeAccount'] = True

    def open_review():
        wait('nav-more', 'home')
        tap('nav-more', 'more')
        for attempt in range(12):
            visible = rows('more-' + str(attempt))
            if any(row.get('id') == 'year-in-review' for row in visible):
                break
            scroll = next(row for row in visible if row.get('type') == 'Scroll')
            left, top, right, bottom = map(int, re.findall(r'\d+', scroll['bounds']))
            x = str((left + right) // 2)
            hdc('shell', 'uitest', 'uiInput', 'swipe', x, str(bottom - 100), x, str(top + 100), '500')
        tap('year-in-review', 'open-review')
        headline = 'We spent 120 hours reading' if args.guest_feed else 'Your 2025 Wikipedia year'
        return wait('yir-headline', 'review-loaded', text=headline)

    def check_donation_handoff(control, label, headline, indicator, campaign):
        expected = {'wmf_medium': ['WikipediaApp'], 'wmf_campaign': ['Android'],
                    'wmf_source': [campaign], 'uselang': ['en']}
        app_pid = hdc('shell', 'pidof', BUNDLE).strip()
        assert app_pid.isdigit()
        prior = len(server.donation_requests)
        tap(control, 'open-donation-' + label)
        deadline = time.monotonic() + 35
        while time.monotonic() < deadline:
            if len(server.donation_requests) > prior:
                missions = hdc('shell', 'aa', 'dump', '-l')
                (output / ('browser-' + label + '-missions.txt')).write_text(missions, encoding='utf8')
                if any('bundle name [com.huawei.hmos.browser]' in mission and 'state #FOREGROUND' in mission
                       for mission in missions.split('Mission ID #')):
                    break
            time.sleep(0.5)
        else:
            raise AssertionError('The browser did not load the controlled donation page: ' + label)
        assert server.donation_requests[prior] == expected, server.donation_requests[prior]
        # Huawei Browser keeps its own mission after Back. Bring the existing app mission
        # forward, as when switching back to Wikipedia, and require the same process.
        hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', BUNDLE)
        restored = wait('yir-headline', 'return-donation-' + label, text=headline)
        assert any(row.get('id') == 'yir-indicator' and row.get('text') == indicator for row in restored)
        assert hdc('shell', 'pidof', BUNDLE).strip() == app_pid, 'Wikipedia restarted after opening the browser'
        report.setdefault('donationHandoffs', {})[label] = {
            'nativeControl': control, 'browser': 'com.huawei.hmos.browser', 'query': expected,
            'returnedIndicator': indicator, 'sameWikipediaProcess': True,
            'returnMethod': 'bring existing app mission to foreground',
            'controlledDestination': DONATION_FIXTURE,
        }

    def check_guest_deck(visible, model):
        expected_headlines = [
            'We spent 120 hours reading', "English Wikipedia's most read articles",
            '42 saved articles', '96 edits', '217 bytes added', '2025 Wikipedia highlights',
        ]
        if not args.block_guest_donation:
            expected_headlines.insert(-1, 'Unlock your contributor reward for next year!')
        private_text = {model['largestClusterCountryName'], *model['largestClusterArticles'],
                        *(page['displayTitle'] for page in model['mapPages'])} - {''}
        visible_text = set()
        for index, headline in enumerate(expected_headlines, start=1):
            if index > 1:
                tap('yir-next', 'guest-next-' + str(index))
                visible = wait('yir-headline', 'guest-slide-' + str(index), text=headline)
            indicator = f'Slide {index}/{len(expected_headlines)}'
            assert any(row.get('id') == 'yir-indicator' and row.get('text') == indicator
                       for row in visible)
            assert not any(row.get('id') in ('yir-map', 'yir-geo-info') for row in visible)
            has_toolbar = any(row.get('id') == 'yir-donate-toolbar' and row.get('type') == 'Button' for row in visible)
            assert has_toolbar == (not args.block_guest_donation and index < len(expected_headlines) - 1)
            assert any(row.get('id') == 'yir-reward-donate' and row.get('type') == 'Button' for row in visible) == (
                not args.block_guest_donation and index == len(expected_headlines) - 1)
            visible_text.update(row.get('text', '') for row in visible)
            if args.guest_donation_handoff and index == 1:
                check_donation_handoff('yir-donate-toolbar', 'toolbar', headline, indicator,
                                       'enFR_appmenu_yir_lo_en_collhours_Android')
            if args.guest_donation_handoff and index == len(expected_headlines) - 1:
                check_donation_handoff('yir-reward-donate', 'reward', headline, indicator,
                                       'enFR_appmenu_yir_lo_en_nondonoricon_Android')
        assert any('Controlled public article' in item for item in visible_text)
        hidden = private_text | {'Your 2025 Wikipedia year', '9 minutes', '6 articles', '999 hours', '777 hours'}
        assert not any(value in item for value in hidden for item in visible_text)
        report['guestDeck'] = {'headlines': expected_headlines, 'privateReadingDetailsHidden': True,
                               'feedReads': list(server.feed_reads), 'donationBlocked': args.block_guest_donation,
                               'geoIpFixtureCountry': 'FR', 'summaryDonationVisible': has_toolbar}
        assert report['guestDeck']['feedReads'] == [FEED_PATH]

    def share_slide(label, map_bounds=None):
        from PIL import Image, ImageChops, ImageStat

        directory = f'/data/app/el2/100/base/{BUNDLE}/haps/entry/cache/shared-images'

        def shared_files():
            listing = hdc('shell', 'ls', directory)
            return {name for name in listing.split() if re.fullmatch(r'image-\d+-\d+\.jpg', name)}

        previous = shared_files() if label == 'geo' else set()
        tap('yir-share', 'share-' + label)
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            panel = rows('share-panel-' + label)
            if any(row.get('id') in ('share_card', 'slot_label') for row in panel):
                break
            time.sleep(1)
        else:
            raise AssertionError('Native share panel missing for ' + label)
        created = shared_files() - previous
        assert len(created) == 1, created
        captured = output / ('shared-' + label + '.jpg')
        hdc('file', 'recv', directory + '/' + created.pop(), str(captured))
        with Image.open(captured) as bitmap:
            assert bitmap.format == 'JPEG' and min(bitmap.size) > 100
            picture = bitmap.convert('RGB')
            assert max(ImageStat.Stat(picture).stddev) > 5, 'Shared slide is blank'
            item = {'sha256': hashlib.sha256(captured.read_bytes()).hexdigest(), 'size': list(bitmap.size)}
            if map_bounds is not None:
                left, top, right, bottom = map_bounds
                map_height = round(bitmap.width * (bottom - top) / (right - left))
                assert 0 < map_height < bitmap.height
                with Image.open(output / 'review-map.png') as screen:
                    reference = screen.convert('RGB').crop((left, top, right, bottom)).resize((48, 28))
                shared = picture.crop((0, 0, bitmap.width, map_height)).resize((48, 28))
                center = (9, 5, 39, 23)
                shared_center = shared.crop(center)
                reference_center = reference.crop(center)
                difference = ImageStat.Stat(ImageChops.difference(shared_center, reference_center))
                item['mapMeanPixelDifference'] = sum(difference.mean) / 3
                assert max(ImageStat.Stat(shared_center).stddev) > 5, 'Shared map lost the rendered tiles'
                assert item['mapMeanPixelDifference'] < 35, 'Shared map differs from the rendered slide'
        hdc('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
        wait('yir-headline', 'after-share-' + label)
        report.setdefault('sharedSlides', {})[label] = item

    target = args.serial
    installed = False
    mapped = None
    server = None
    with lock_path('ltb-arkts-device-' + hashlib.sha256(target.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
                flock(build_lock, LOCK_EX)
                receipts = [json.loads((path / '.benchmark-build-receipt.json').read_bytes()) for path in (product, project)]
                variants = [{row['path']: row['sha256'] for row in receipt['sources']} for receipt in receipts]
                assert variants[0].keys() == variants[1].keys()
                assert {path for path in variants[0] if variants[0][path] != variants[1][path]} == overlay
                for path, manifest in zip((product, project), variants):
                    for file, digest in manifest.items():
                        assert hashlib.sha256((path / file).read_bytes()).hexdigest() == digest, file
                if args.guest_donation_handoff:
                    dispatch = f"uri: url.replace('{DONATION_HOST}', '{DONATION_FIXTURE}')"
                    assert dispatch in (project / 'entry/src/main/ets/app/Runtime.ets').read_text(encoding='utf8')
                captured = output / 'subject.hap'
                artifact = receipts[1]['artifacts'][0]
                captured.write_bytes((project / artifact['path']).read_bytes())
                assert hashlib.sha256(captured.read_bytes()).hexdigest() == artifact['sha256']
                report['artifact'] = {'sha256': artifact['sha256'], 'sourceOverlay': sorted(overlay)}
                (output / 'build-receipt.json').write_text(json.dumps(receipts[1], indent=2), encoding='utf8')
                assert BUNDLE not in hdc('shell', 'bm', 'dump', '-a')
                hdc('install', str(captured))
                installed = True
            if args.guest_feed:
                server = ThreadingHTTPServer(('127.0.0.1', 0), GuestFeedHandler)
                server.feed_reads = []
                server.donation_requests = [] if args.guest_donation_handoff else None
                feed = json.loads(GUEST_FEED.read_bytes())
                if args.block_guest_donation:
                    next(row for row in feed['commonv1']['yir'] if row['year'] == 2025)['hideDonateCountryCodes'] = ['FR']
                server.feed = json.dumps(feed).encode('utf8')
                Thread(target=server.serve_forever, daemon=True).start()
                map_port(GUEST_FEED_PORT, server.server_port)
                (output / 'guest-feed.json').write_bytes(server.feed)
            if args.editor_reward:
                server = ThreadingHTTPServer(('127.0.0.1', 0), EditorRewardHandler)
                server.editor = username
                server.editor_reads = []
                Thread(target=server.serve_forever, daemon=True).start()
                map_port(GUEST_FEED_PORT, server.server_port)
            hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', BUNDLE)
            if args.authenticated:
                login()
            visible = open_review()
            if args.share:
                share_slide('standard')
            assert not any(row.get('id') == 'yir-seed-geo' for row in visible)
            model_path = f'/data/app/el2/100/base/{BUNDLE}/haps/entry/files/year-in-review.json'
            raw = hdc('shell', 'cat', model_path)
            (output / 'persisted-review.json').write_text(raw, encoding='utf8')
            model = json.loads(raw)
            assert model['year'] == 2025 and model['localReadingArticlesCount'] == 6
            assert model['totalReadingTimeMinutes'] == 9
            assert model['largestClusterArticles'] == ['Notre-Dame de Paris', 'Eiffel Tower']
            assert [page['displayTitle'] for page in model['mapPages']] == [
                'Notre-Dame de Paris', 'Eiffel Tower', 'Louvre', 'Arc de Triomphe', 'Statue of Liberty',
            ]
            assert abs(model['largestClusterLocation']['lat'] - 48.86145) < 0.0001
            assert abs(model['largestClusterLocation']['lon'] - 2.31925) < 0.0001
            country = model['largestClusterCountryName']
            report['country'] = country
            report['controlledGeocoder'] = args.controlled_geocoder
            if args.controlled_geocoder:
                assert country == 'France'
            if args.guest_feed:
                check_guest_deck(visible, model)
            if country and args.authenticated:
                for index in range(9):
                    if any(row.get('id') == 'yir-map' or (row.get('id') == 'yir-headline' and
                                                          country in row.get('text', '')) for row in visible):
                        break
                    indicator = next(row['text'] for row in visible if row.get('id') == 'yir-indicator')
                    current, total = map(int, re.search(r'(\d+)/(\d+)', indicator).groups())
                    assert current < total, 'The personalized review did not contain a geographic slide'
                    tap('yir-next', 'review-next-' + str(index))
                    visible = wait('yir-indicator', 'review-slide-' + str(index), text=f'Slide {current + 1}/{total}')
                else:
                    raise AssertionError('Geocoded cluster did not appear in the native slides')
                wait('yir-geo-info', 'review-map-information')
                report['nativeGeoSlide'] = True
                deadline = time.monotonic() + 75
                while time.monotonic() < deadline:
                    visible = rows('review-map')
                    if any(row.get('id') == 'yir-map' for row in visible) and not any(
                            row.get('id') == 'yir-map-status' for row in visible):
                        break
                    time.sleep(1)
                else:
                    raise AssertionError('Native map did not finish rendering article markers')
                remote = '/data/local/tmp/ltb-yir-review-map.png'
                hdc('shell', 'uitest', 'screenCap', '-p', remote)
                hdc('file', 'recv', remote, str(output / 'review-map.png'))
                hdc('shell', 'rm', '-f', remote)
                assert (output / 'review-map.png').stat().st_size > 2048
                report['nativeMapReady'] = True
                if args.share:
                    map_row = next(row for row in visible if row.get('id') == 'yir-map')
                    share_slide('geo', tuple(map(int, re.findall(r'\d+', map_row['bounds']))))
            if args.share and args.authenticated:
                assert country, 'Geocoding unavailable for the geographic share check'
            if args.editor_reward:
                assert model['isCustomIconUnlocked'] is True
                visible = rows('editor-before-reward')
                for index in range(12):
                    if any(row.get('id') == 'yir-headline' and row.get('text') == 'Custom app icon unlocked' for row in visible):
                        break
                    current, total = map(int, re.search(r'(\d+)/(\d+)', next(
                        row['text'] for row in visible if row.get('id') == 'yir-indicator')).groups())
                    assert current < total, 'The unlocked editor reward is missing from the deck'
                    tap('yir-next', f'editor-next-{index}')
                    visible = wait('yir-indicator', f'editor-slide-{index}', text=f'Slide {current + 1}/{total}')
                else:
                    raise AssertionError('The native editor reward slide did not render')
                assert server.editor_reads == ['private MediaWiki verified the active account', EDITOR_METRIC_PATH]
                report['editorReward'] = {'visible': True, 'serviceReads': list(server.editor_reads), 'monthlyEdits': [3, 6]}
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            raise
        finally:
            try:
                try:
                    if installed:
                        hdc('uninstall', BUNDLE)
                        report['uninstalled'] = BUNDLE not in hdc('shell', 'bm', 'dump', '-a')
                        assert report['uninstalled']
                finally:
                    try:
                        if mapped:
                            hdc('fport', 'rm', *mapped)
                            assert not any(line.split() == [target, *mapped, '[Reverse]']
                                           for line in hdc('fport', 'ls').splitlines())
                            report['reverseRemoved'] = True
                    finally:
                        if server:
                            server.shutdown()
                            server.server_close()
            except Exception:
                report['passed'] = False
                raise
            finally:
                (output / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps(report, ensure_ascii=False))


if __name__ == '__main__':
    main()
