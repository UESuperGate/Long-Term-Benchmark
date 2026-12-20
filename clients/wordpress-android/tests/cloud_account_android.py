"""Calibrate original frozen Jetpack cloud authentication/statistics through real UI."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from cloud_account_harmony import scenario
from cloud_account_fixture import cloud_account_fixture
from android_cloud_fixture import ACCOUNT, ACCOUNT_SETTINGS
from build_resource_limited_hap import available_mib
from android_source_role import original_android_role,inspect_original_apk

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-report', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--insights', action='store_true', help='Calibrate actual managed all-time/today cards and engagement totals')
    parser.add_argument('--min-available-mib', type=int, default=2048)
    parser.add_argument('--popular', action='store_true', help='Calibrate actual source popular day/hour and fractional percentages')
    parser.add_argument('--latest-post', action='store_true', help='Calibrate the real latest-post title/count card')
    args = parser.parse_args()
    if args.latest_post and not args.insights:
        parser.error('--latest-post requires --insights')
    if args.popular and not args.insights:
        parser.error('--popular requires --insights')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    build = json.loads(args.build_report.read_text(encoding='utf-8'))
    assert build['passed'] and build['sourceTag'] in ('23.6', '23.7') and build['controlledCloud']['loopbackPort'] == 18779
    legacy = build['sourceTag'] == '23.6'
    package = build['applicationId']
    role=original_android_role(build)
    flavor,expected_package=role['flavor'],role['package']
    assert package == expected_package, 'Variant and application identity must agree'
    artifact = build['artifacts'][0]
    apk = Path(artifact['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == artifact['sha256']
    frozen_apk=out/'subject.apk'
    shutil.copyfile(apk,frozen_apk)
    assert hashlib.sha256(apk.read_bytes()).hexdigest()==artifact['sha256']
    assert hashlib.sha256(frozen_apk.read_bytes()).hexdigest()==artifact['sha256']
    (out / 'build-report.json').write_bytes(args.build_report.read_bytes())
    report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
              'evidenceLevel': 'original-' + build['sourceTag'] + '-complete-android-ui-controlled-cloud-service',
              'sourceTag': build['sourceTag'], 'sourceCommit': build['sourceCommit'],
              'variant': build['variant'],
              'package': package, 'artifact': artifact, 'steps': [], 'service': {},
              'phase': 'waiting-for-device-lease', 'installedConfirmed': False,
              'uninstalled': False, 'absenceVerified': False, 'cleanupErrors': []}
    sources = [Path(__file__), Path(__file__).with_name('cloud_account_fixture.py'),
               Path(__file__).with_name('cloud_account_harmony.py'), Path(__file__).with_name('android_cloud_fixture.py'),
               Path(__file__).with_name('build_resource_limited_hap.py')]
    sources.append(Path(__file__).with_name('android_source_role.py'))
    report['testSourceHashes'] = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}
    for p in sources:
        shutil.copyfile(p, out / p.name)
    report['actualApkMetadata']=inspect_original_apk(role,frozen_apk,android_sdk(),out)
    inputs = scenario()
    if legacy:
        inputs['authProtocol'] = 'fluxc-2.53.0'
    # Native Stats prefetches several granularities on its Insights entry.
    # Keep the external outage until the target Days error is actually observed.
    inputs['statsFailures'] = []
    inputs['statsStatus'] = 503
    if args.insights:
        inputs['statsStatus'] = 200
        inputs['accounts'][0]['insights'] = {'701': {
            'allTime': {'date': '2026-12-16', 'stats': {'visitors': 1234, 'views': 4321, 'posts': 73,
                        'views_best_day': '2026-11-30', 'views_best_day_total': 77}},
            'summary': {'likes': 42, 'comments': 31, 'followers': 12}}}
    if args.popular:
        inputs['accounts'][0]['insights']['701']['popular'] = {'highest_day_of_week': 2, 'highest_hour': 14, 'highest_day_percent': 24.5, 'highest_hour_percent': 13.25}
    if args.latest_post:
        inputs['accounts'][0]['latestPosts'] = {'701': {
            'posts': {'found': 1, 'posts': [{'ID': 91, 'title': 'A &amp; <b>story</b>', 'URL': 'https://paid.example/blog/a',
                        'date': '2026-12-15T13:00:00Z', 'like_count': 3, 'discussion': {'comment_count': 2}, 'featured_image': ''}]},
            'statistics': {'91': {'views': 49, 'date': '2026-12-16', 'highest_month': 0, 'highest_day_average': 0,
                        'highest_week_average': 0, 'weeks': [], 'years': {}, 'averages': {},
                        'fields': ['period', 'views'], 'data': [['2026-12-15', '17'], ['2026-12-16', '32']]}}}}
    # The immutable upstream APK has its example OAuth application credentials.
    # Verify the known example digest; do not publish or substitute credentials.
    artifact_project = apk.parents[6]
    assert apk.parent == artifact_project / 'WordPress/build/outputs/apk' / flavor / 'debug', 'Artifact must retain its exact selected variant layout'
    config = artifact_project / 'WordPress/build/generated/source/buildConfig' / flavor / 'debug/org/wordpress/android/BuildConfig.java'
    config_text = config.read_text()
    for field, key in [('OAUTH_APP_ID', 'clientId'), ('OAUTH_APP_SECRET', 'clientSecret')]:
        value = re.search(r'\b' + field + r'\s*=\s*"([^"]*)"', config_text)[1]
        assert hashlib.sha256(value.encode()).hexdigest() == '576473d6a73d7f55ed882786af3060c6979bb16fe59962549cce647efe8f9f3f', 'Only pinned upstream example client configuration is allowed'
        inputs[key] = value
    report['clientConfigurationBoundary'] = 'Same stateful service/account/OTP/period inputs; the existing original APK retains its pinned example OAuth application configuration'
    account = inputs['accounts'][0]
    account['profile'] = {**ACCOUNT, 'primary_blog': 701, 'primary_blog_url': account['sites'][0]['URL']}
    account['settings'] = {**ACCOUNT_SETTINGS, 'primary_site_ID': 701}
    for item in account['sites']:
        item.update(visible=True, jetpack=False, jetpack_connection=False,
                    capabilities={'manage_options': True, 'publish_posts': True, 'view_stats': True}, options={'gmt_offset': 0},
                    plan={'is_free': False})
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    remote = '/data/local/tmp/wp-cloud-' + hashlib.sha256(str(out).encode()).hexdigest()[:12] + '.xml'
    remote_hash = None
    attempted = False
    absent_before = False
    mapped = False
    lease = None
    launch_epoch = 0
    owned_pids = set()
    last_crash_check = 0.0

    def save():
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')

    def command(*values, timeout=45):
        actual = ['shell', shlex.join(values[1:])] if values[0] == 'shell' else list(values)
        result = subprocess.run([adb, '-s', args.serial, *actual], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    def screen(name):
        nonlocal remote_hash
        command('shell', 'uiautomator', 'dump', remote)
        raw = command('shell', 'cat', remote)
        remote_hash = command('shell', 'sha256sum', remote).split()[0]
        (out / (name + '.xml')).write_text(raw, encoding='utf-8')
        tree = ET.fromstring(raw)
        for node in tree.iter('node'):
            if node.get('package') == 'android' and any(term in node.get('text', '').lower() for term in ("isn't responding", 'keeps stopping')):
                raise AssertionError('OS reported an application failure: ' + node.get('text', ''))
        return tree

    def labels(node):
        return (node.get('text'), node.get('content-desc'), node.get('resource-id', '').rsplit(':id/', 1)[-1])

    def check_owned_crash():
        nonlocal last_crash_check
        if not owned_pids or time.monotonic() - last_crash_check < 4:
            return
        last_crash_check = time.monotonic()
        for pid in owned_pids:
            text = command('logcat', '-d', '-b', 'crash', '--pid=' + str(pid), '-v', 'epoch', '-t', '160', timeout=10)
            recent = '\n'.join(line for line in text.splitlines() if re.match(r'^\s*(\d+)\.', line) and int(re.match(r'^\s*(\d+)\.', line)[1]) >= launch_epoch)
            if 'Process: ' + package + ', PID: ' + str(pid) in recent:
                for secret in (account['password'], inputs['clientSecret']):
                    recent = recent.replace(secret, '[redacted]')
                recent = re.sub(r'ltb-cloud-[A-Za-z0-9_-]+', '[issued test token]', recent)
                (out / 'owned-crash.txt').write_text(recent, encoding='utf-8')
                raise AssertionError('The original app crashed; see owned-crash.txt')

    def capture(name):
        image = subprocess.run([adb, '-s', args.serial, 'exec-out', 'screencap', '-p'], capture_output=True, timeout=20)
        assert image.returncode == 0 and image.stdout.startswith(b'\x89PNG\r\n\x1a\n')
        (out / (name + '.png')).write_bytes(image.stdout)
        report.setdefault('nativeScreenshots', []).append({'file': name + '.png', 'sha256': hashlib.sha256(image.stdout).hexdigest()})

    def wait(*names, name, editable=False, password=False, timeout=40, scroll=False, allow_disabled=False, contains=False):
        deadline = time.monotonic() + timeout
        scroll_count = 0
        while time.monotonic() < deadline:
            check_owned_crash()
            tree = screen(name)
            for node in tree.iter('node'):
                if node.get('package') != package or (node.get('enabled') != 'true' and not allow_disabled):
                    continue
                if editable and (node.get('class') != 'android.widget.EditText' or (node.get('password') == 'true') != password):
                    continue
                if any(value in labels(node) or (contains and any(value in label for label in labels(node))) or (value == '*' and editable) for value in names):
                    bounds = list(map(int, re.findall(r'\d+', node.get('bounds', ''))))
                    if len(bounds) == 4 and bounds[2] > bounds[0] and bounds[3] > bounds[1]:
                        return node
            if scroll:
                container = next((node for node in tree.iter('node') if node.get('package') == package and node.get('scrollable') == 'true'), None)
                if container is not None:
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', container.get('bounds', '')))
                    upward = (scroll_count // 5) % 2 == 0
                    command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 150 if upward else y1 + 150), str((x1 + x2) // 2), str(y1 + 150 if upward else y2 - 150), '450')
                    scroll_count += 1
            time.sleep(.5)
        raise AssertionError('Native control missing: ' + repr(names))

    def tap(*names, name, text=None, password=False, scroll=False):
        node = wait(*names, name=name + '-before', editable=text is not None, password=password, scroll=scroll)
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        assert x2 > x1 and y2 > y1, 'The native control is outside the visible viewport'
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        if text is not None:
            command('shell', 'input', 'keycombination', '113', '29')
            command('shell', 'input', 'keyevent', '67')
            command('shell', 'input', 'text', text.replace(' ', '%s'))
            ime = command('shell', 'dumpsys', 'input_method')
            if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
                command('shell', 'input', 'keyevent', '4')
        report['steps'].append({'name': name, 'selectors': names, 'realUI': True})
        save()

    def tap_card_row(*names, name):
        # Original management labels are visually disabled when NOT_ADDED, but
        # their enabled row container is the actual user-clickable toggle.
        wait(*names, name=name + '-find', allow_disabled=True, scroll=True)
        tree = screen(name + '-before')
        parent = {child: node for node in tree.iter() for child in node}
        target = next(node for node in tree.iter('node') if any(value in labels(node) for value in names))
        while target.get('clickable') != 'true' or target.get('enabled') != 'true':
            target = parent[target]
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', target.get('bounds', '')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'selectors': names, 'realUI': True, 'target': 'enabled clickable management row'})
        save()

    try:
        save()
        lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+')
        flock(lease, LOCK_EX)
        report['phase'] = 'native-ui'
        absent_before = 'package:' + package not in command('shell', 'pm', 'list', 'packages', package).splitlines()
        assert absent_before, 'Preexisting package preserved; isolated round refused'
        report['availableMiBBeforeInstall'] = available_mib()
        report['minimumAvailableMiBForUi'] = args.min_available_mib
        assert report['availableMiBBeforeInstall'] >= args.min_available_mib, 'Native UI resource window is not available; no installation attempted'
        screen('before-install')
        with cloud_account_fixture(inputs, report['service'], port=18779) as service:
            command('reverse', '--no-rebind', 'tcp:18779', 'tcp:18779')
            mapped = True
            attempted = True
            assert hashlib.sha256(frozen_apk.read_bytes()).hexdigest()==artifact['sha256'],'Copied APK changed before installation'
            assert all(hashlib.sha256(p.read_bytes()).hexdigest()==report['testSourceHashes'][p.name] for p in sources),'Startup driver inputs changed before installation'
            install = command('install', str(frozen_apk), timeout=180)
            report['installedConfirmed'] = 'Success' in install
            assert report['installedConfirmed'], install
            launch = command('shell', 'cmd', 'package', 'resolve-activity', '--brief', '-c', 'android.intent.category.LAUNCHER', package).strip().splitlines()[-1]
            assert launch.startswith(package + '/')
            launch_epoch = int(command('shell', 'date', '+%s').strip())
            report['launch'] = command('shell', 'am', 'start', '-W', '-n', launch)
            owned_pids.update(int(value) for value in command('shell', 'pidof', package).split())
            report['ownedLaunchedPids'] = sorted(owned_pids)
            tap('Continue with WordPress.com', 'Log in or sign up with WordPress.com', 'Log in with WordPress.com', name='choose-cloud-account')
            tap('input', '*', name='username', text=account['email'])
            tap('login_continue_button', 'Continue', name='discover-account')
            tap('input', '*', name='password', text=account['password'], password=True)
            tap('bottom_button', 'Continue', 'Log in', name='submit-password')
            wait('input', 'two_step_code', 'verification_code', '*', name='required-native-otp', editable=True)
            assert report['service']['challenges'] >= 1 and report['service']['issuedTokens'] == 0
            tap('input', 'two_step_code', 'verification_code', '*', name='enter-native-otp', text=account['otp'])
            tap('bottom_button', 'Verify', 'Log in', 'Continue', name='verify-native-otp')
            destination = wait('Fixture Site', 'nav_sites', 'Get started', 'nav_me', name='authenticated-home', timeout=75)
            if 'Get started' in labels(destination):
                tap('Get started', name='dismiss-welcome')
            elif 'Fixture Site' in labels(destination):
                tap('Fixture Site', name='choose-login-epilogue-site')
            assert report['service']['issuedTokens'] == 1 and report['service']['accountReads'] > 0
            report['originalPasswordAndTwoFactorUiPassed'] = True
            # Native statistics navigation and its independent request evidence.
            home = wait('nav_sites', 'My Site', 'My Sites', 'Stats', name='original-site-home')
            if 'Stats' not in labels(home):
                tap('nav_sites', 'My Site', 'My Sites', name='open-my-sites')
            tap('Stats', 'Stats and insights', 'my_site_view_stats', name='open-original-statistics')
            if args.insights:
                wait('12', name='original-remote-followers', scroll=True)
                capture('original-insights-followers')
                if build['variant'] == 'jetpackWasabiDebug':
                    tap('add_new_stats_card', 'Add new stats card', name='manage-original-insight-cards', scroll=True)
                    tap_card_row('All-time', name='add-original-all-time-card')
                    tap_card_row("Today's Stats", 'Today’s Stats', name='add-original-today-card')
                    tap('save_insights', 'Save', name='save-original-managed-cards')
                else:
                    report['wordpressDefaultCardsPreserved'] = True
                    report['wordpressVariantBoundary'] = 'Actual WordPress default All-time/Today cards are read directly; no Jetpack card-management navigation or source preference seeding. Variant-specific entry gates still require first native calibration.'
                wait('4,321', '4321', name='original-remote-all-time-views', scroll=True)
                wait('73', name='original-remote-post-total', scroll=True)
                capture('original-insights-all-time')
                wait('Today', "Today's Stats", 'Today\u2019s Stats', name='original-today-card-title', scroll=True)
                wait('64', name='original-remote-today', scroll=True)
                capture('original-insights-today')
                if args.popular:
                    report['systemTime12or24'] = command('shell', 'settings', 'get', 'system', 'time_12_24').strip()
                    wait('Wednesday', name='original-popular-weekday', scroll=True)
                    hour = wait('2:00 PM', '2:00\u202fPM', '14:00', name='original-popular-hour', scroll=True)
                    report['originalPopularHourRendered'] = hour.get('text')
                    wait('25% of views', name='original-popular-day-rounded-fraction', scroll=True)
                    wait('13% of views', name='original-popular-hour-rounded-fraction', scroll=True)
                    capture('original-popular-time')
                    assert any(row['kind'] == 'popular' and row['status'] == 200 for row in report['service']['insightRequests'])
                    report['originalPopularUiPassed'] = True
                if args.latest_post:
                    wait('A & story', name='original-source-latest-title', scroll=True, contains=build['variant']=='wordpressVanillaDebug')
                    wait('49', name='original-latest-views', scroll=True)
                    tree = screen('original-latest-bounded-card')
                    parents = {child: parent for parent in tree.iter() for child in parent}
                    grouped = None
                    for title in tree.iter('node'):
                        if title.get('package') != package or not any(label == 'A & story' or (build['variant']=='wordpressVanillaDebug' and 'A & story' in label) for label in labels(title)):
                            continue
                        current = title
                        for _ in range(8):
                            current = parents.get(current)
                            if current is None:
                                break
                            texts = set(value for child in current.iter('node') for value in labels(child))
                            bounds = list(map(int, re.findall(r'\d+', current.get('bounds', ''))))
                            if {'49', '3', '2'} <= texts and any(value == 'A & story' or (build['variant']=='wordpressVanillaDebug' and 'A & story' in value) for value in texts) and len(bounds) == 4 and 0 < bounds[3] - bounds[1] < 1800:
                                grouped = {'bounds': current.get('bounds'), 'title': 'A & story', 'views': 49, 'likes': 3, 'comments': 2}
                                break
                        if grouped:
                            break
                    assert grouped is not None, 'Latest title and49/3/2 must share a bounded original card'
                    report['originalLatestBoundedCard'] = grouped
                    capture('original-latest-post-card')
                    assert any(row['postId'] == '91' and row['status'] == 200 for row in report['service'].get('latestPostRequests', []))
                    report['originalLatestPostUiPassed'] = True
                    report['latestPostBoundary'] = 'Original positive read/title/count card only; no claim of original detail fault/retry/cold/empty/actions or literal date-label parity'
                assert any(row['kind'] == 'allTime' and row['status'] == 200 for row in report['service']['insightRequests'])
                assert any(row['kind'] == 'summary' and row['status'] == 200 for row in report['service']['insightRequests'])
                assert any(row['quantity'] == 1 and row['unit'] == 'day' and row['status'] == 200 for row in report['service']['statsRequests'])
                report['originalInsightsUiPassed'] = True
                report['insightsVariantBoundary'] = 'jetpackWasabiDebug enables all-time/today through actual Add card/Save; wordpressVanillaDebug retains its own source defaults and is never relabeled as Jetpack'
            else:
                tap('Days', 'DAYS', name='select-original-days-statistics')
                failure = wait('Try again', 'Retry', "Couldn't load stats", 'Error loading stats', 'Data not loaded',
                     'There was a problem loading your data, refresh your page to try again.', name='statistics-error')
                assert any(row['status'] == 503 and row['unit'] == 'day' for row in report['service']['statsRequests'])
                service['setStatsStatus'](200)
                if any(text in labels(failure) for text in ('Try again', 'Retry')):
                    tap('Try again', 'Retry', name='statistics-retry')
                else:
                    command('shell', 'input', 'swipe', '30', '600', '30', '1750', '600')
                    report['steps'].append({'name': 'statistics-pull-refresh', 'realUI': True})
                wait('64', name='statistics-remote-views')
                assert any(row['status'] == 200 and row['unit'] == 'day' for row in report['service']['statsRequests'])
                report['failureRecoveryBoundary'] = 'External503 persists across original Insights prefetch until a real Days error is observed; service recovers before the actual native Retry/pull gesture'
                report['originalStatsUiPassed'] = True
            report['passed'] = True
    except BaseException as error:
        report['error'] = str(error)
        if report['installedConfirmed']:
            try:
                pid = command('shell', 'pidof', package).strip().split()[0]
                text = command('logcat', '-d', '--pid=' + pid, '-v', 'threadtime', '-t', '600', timeout=15)
                for secret in (account['password'], inputs['clientSecret']):
                    text = text.replace(secret, '[redacted]')
                text = re.sub(r'ltb-cloud-[A-Za-z0-9_-]+', '[issued test token]', text)
                (out / 'own-process-log.txt').write_text(text, encoding='utf-8')
            except BaseException as diagnostic_error:
                report['ownProcessDiagnosticError'] = str(diagnostic_error)
        for name, values in [('app-exit-info', ('shell', 'dumpsys', 'activity', 'exit-info', package)),
                             ('lifecycle-events', ('logcat', '-d', '-b', 'events', '-v', 'epoch', '-t', '240'))]:
            try:
                (out / (name + '.txt')).write_text(command(*values, timeout=15), encoding='utf-8')
            except BaseException:
                pass
    finally:
        if lease is not None and absent_before:
            if attempted:
                try:
                    packages = command('shell', 'pm', 'list', 'packages').splitlines()
                    if 'package:' + package in packages:
                        assert command('uninstall', package).strip() == 'Success'
                        report['uninstalled'] = True
                except BaseException as error:
                    report['cleanupErrors'].append('uninstall: ' + str(error))
            for key, text in [('absenceVerified', 'pm list packages'),
                              ('processAbsenceVerified', 'pidof ' + shlex.quote(package) + ' || true')]:
                try:
                    value = command('shell', 'sh', '-c', text)
                    report[key] = ('package:' + package not in value.splitlines()) if key == 'absenceVerified' else not value.strip()
                except BaseException as error:
                    report['cleanupErrors'].append(key + ': ' + str(error))
            try:
                tree = screen('cleanup-ui')
                report['ownedANRDialogAbsent'] = not any(package in ' '.join(str(v) for v in node.attrib.values()) and 'responding' in node.get('text', '') for node in tree.iter('node'))
            except BaseException as error:
                report['cleanupErrors'].append('cleanup UI: ' + str(error))
            if remote_hash is not None:
                try:
                    assert command('shell', 'sha256sum', remote).split()[0] == remote_hash
                    command('shell', 'rm', remote)
                    report['temporaryUiDumpRemoved'] = 'ABSENT' in command('shell', 'sh', '-c', 'test ! -e ' + shlex.quote(remote) + ' && echo ABSENT')
                    assert report['temporaryUiDumpRemoved']
                except BaseException as error:
                    report['cleanupErrors'].append('UI dump: ' + str(error))
            if mapped:
                try:
                    command('reverse', '--remove', 'tcp:18779')
                    report['reverseRemoved'] = True
                    remaining = command('reverse', '--list').splitlines()
                    report['reverseAbsenceVerified'] = not any(line.split()[-2:] == ['tcp:18779', 'tcp:18779'] for line in remaining)
                    assert report['reverseAbsenceVerified'], 'Owned reverse mapping remains'
                except BaseException as error:
                    report['cleanupErrors'].append('reverse: ' + str(error))
        if attempted and not all(report.get(k) for k in ('uninstalled', 'absenceVerified', 'processAbsenceVerified', 'ownedANRDialogAbsent')):
            report['passed'] = False
        if report['cleanupErrors']:
            report['passed'] = False
        report['credentialStorageRemovedWithOwnedPackage'] = bool(report['uninstalled'] and report['absenceVerified'])
        report['sourceInputsUnchanged'] = all(hashlib.sha256(p.read_bytes()).hexdigest() == report['testSourceHashes'][p.name] for p in sources)
        if not report['sourceInputsUnchanged']:
            report['passed'] = False
        report['phase'] = 'finished'
        save()
        if lease is not None:
            lease.close()
    print(json.dumps({key: report.get(key) for key in ('passed', 'uninstalled', 'absenceVerified', 'error')}))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
