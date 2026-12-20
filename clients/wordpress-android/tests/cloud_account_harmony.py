"""Drive the real cloud account/statistics UI; freeze before the shared device lease."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from build_runtime_arkts import source_manifest
from cloud_account_fixture import cloud_account_fixture
from build_resource_limited_hap import available_mib
from reader_harmony_scenario import configure_reader, run_reader, ReaderScenarioCompleted
from reader_feed_fixture import configure_reader_feed
from reader_feed_harmony_scenario import run_reader_feed


def scenario():
    return {'clientId': 'public-fixture-client', 'clientSecret': 'public-fixture-secret',
            'statsFailures': [503], 'accounts': [
                {'id': 7101, 'username': 'fixture-owner', 'password': 'fixture-password',
                 'otp': '123456', 'email': 'fixture-owner@example.test', 'displayName': 'Fixture Owner',
                 'sites': [{'ID': 701, 'name': 'Fixture Site', 'URL': 'https://paid.example/blog/'},
                           {'ID': 703, 'name': 'Second Site', 'URL': 'https://second.example/'}],
                 'statistics': {str(site): {
                     'day': [['2026-12-15', 32 * multiple, 20, 1, 0, 0, 2],
                             ['2026-12-16', 64 * multiple, 16, 2, 0, 1, 3]],
                     'week': [['2026W12W07', 100 * multiple, 50, 2, 0, 0, 3],
                              ['2026W12W14', 200 * multiple, 75, 3, 0, 1, 4]],
                     'month': [['2026-11', 300 * multiple, 100, 3, 0, 0, 4],
                               ['2026-12', 400 * multiple, 125, 4, 0, 1, 5]],
                     'year': [['2025-01-01', 500 * multiple, 150, 4, 0, 0, 5],
                              ['2026-01-01', 600 * multiple, 175, 5, 0, 1, 6]]}
                     for site, multiple in [(701, 1), (703, 2)]}},
                {'id': 7102, 'username': 'other-owner', 'password': 'other-password',
                 'sites': [{'ID': 702, 'name': 'Other Site', 'URL': 'https://other.example/'}],
                 'statistics': {}}]}


def main(private_media=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--legacy', action='store_true')
    parser.add_argument('--min-available-mib', type=int, default=2048)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument('--empty', action='store_true', help='Verify real empty visits, forced refresh and cold cached empty state')
    modes.add_argument('--insights', action='store_true', help='Verify independent all-time/summary/today APIs and native block retry/cache')
    parser.add_argument('--calendar-popular', action='store_true', help='Require current calendar labels and independent popular-time card')
    parser.add_argument('--system-format', action='store_true', help='Verify the new locale/system-clock presentation instead of frozen hardcoded24h')
    parser.add_argument('--latest-post', action='store_true', help='Verify actual two-step latest post, source title text, retry/cache and empty response')
    parser.add_argument('--latest-actions', action='store_true', help='New ordinary WordPress chart/share candidate; requires --latest-post')
    parser.add_argument('--reader', action='store_true', help='Actual Reader full page, media, OS cache, comments and cold restore')
    parser.add_argument('--reader-feed',action='store_true',help='Actual guest/main feed, menu, local Saved/Undo/cold store, RSS, Discover and gap pagination')
    parser.add_argument('--reader-preload',action='store_true',help='Require actual online-save Web preloading and cold cached public media during the complete feed round')
    parser.add_argument('--reader-private-media',action='store_true',help='Requires the owned real TLS/CONNECT service assembly')
    args = parser.parse_args()
    if args.reader_preload and not args.reader_feed:parser.error('--reader-preload requires --reader-feed')
    if args.reader_private_media and (not args.reader or private_media is None):
        parser.error('Private media must be run through the explicit owned TLS service assembly')
    if args.reader_feed and (args.reader or args.latest_post or args.insights or args.empty):
        parser.error('--reader-feed is an independent declared main-feed round')
    if args.reader and (not args.latest_post or args.latest_actions):
        parser.error('--reader requires --latest-post and excludes --latest-actions')
    if args.latest_actions and not args.latest_post:
        parser.error('--latest-actions requires --latest-post')
    if args.latest_post and not (args.insights and args.calendar_popular and args.system_format):
        parser.error('--latest-post requires --insights --calendar-popular --system-format')
    if args.system_format and not args.calendar_popular:
        parser.error('--system-format requires --calendar-popular')
    if args.calendar_popular and not args.insights:
        parser.error('--calendar-popular requires --insights')
    project = args.project.resolve()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    bundle = json.loads(re.sub(r'//[^\n]*', '', (project / 'AppScope/app.json5').read_text()))['app']['bundleName']
    expected_bundle = 'org.wordpress.harmony.integration.cloud' + ('236' if args.legacy else '237') + ('latestactionsv1' if args.latest_actions else 'latestv1' if args.latest_post else 'insightsv1' if args.insights else 'v1')
    if args.reader_feed:
        assert re.fullmatch(r'org\.wordpress\.harmony\.integration\.cloud'+('236' if args.legacy else '237')+r'readerfeedv[1-9][0-9]*',bundle),'Independent full-feed package required'
    elif args.reader:
        suffix=r'readerprivatev[1-9][0-9]*' if args.reader_private_media else r'readeruiv[1-9][0-9]*'
        assert re.fullmatch(r'org\.wordpress\.harmony\.integration\.cloud'+('236' if args.legacy else '237')+suffix,bundle), 'Independent Reader package required'
    else:
        assert bundle == expected_bundle, 'Only this round-owned test package is allowed'
    report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
              'evidenceLevel': 'complete-harmony-product-ui-controlled-cloud-service',
              'package': bundle, 'phase': 'freezing', 'steps': [], 'service': {},
              'installedConfirmed': False, 'uninstalled': False, 'absenceVerified': False,
              'cleanupErrors': [], 'credentialInputsStaged': False}
    report['sourceTag'] = '23.6' if args.legacy else '23.7'
    app_strings = json.loads((project / 'AppScope/resources/base/element/string.json').read_text(encoding='utf-8'))
    app_label = next(row['value'] for row in app_strings['string'] if row['name'] == 'app_name')
    report['controlledOsLabel'] = app_label
    report['scenario'] = 'latest-post' if args.latest_post else 'insights' if args.insights else 'empty-visits' if args.empty else 'visits-and-auth'
    if args.reader:
        report['scenario']='reader-full-page'
        assert app_label=='WordPress Reader reference'
    if args.reader_feed:
        report['scenario']='main-reader-feed-guest-auth-saved-rss-discover-gap'
        assert app_label=='WordPress Reader reference'
    latest_views = 549 if args.latest_actions else 49
    latest_published = '2026-11-01' if args.latest_actions else '2026-12-15'
    inputs_to_freeze=['cloud_account_harmony.py','cloud_account_fixture.py','build_resource_limited_hap.py','reader_harmony_scenario.py']
    if args.reader_feed:inputs_to_freeze+=['reader_feed_fixture.py','reader_feed_harmony_scenario.py']
    if args.reader_private_media:inputs_to_freeze+=['reader_private_media_fixture.py','reader_private_harmony.py']
    for filename in inputs_to_freeze:
        source = Path(__file__).with_name(filename)
        shutil.copyfile(source, out / filename)
        report.setdefault('testInputHashes', {})[filename] = hashlib.sha256(source.read_bytes()).hexdigest()
    dump_path = '/data/local/tmp/wp-cloud-' + hashlib.sha256(str(out).encode()).hexdigest()[:12] + '.json'
    dump_digest = None
    attempted = False
    reverse_mapping_attempted = False
    reverse_mapping_preexisting = False
    media_mapping_attempted=False
    media_mapping_preexisting=False
    report['reverseMapping'] = {'port': 18788, 'createdByRun': False, 'preexisting': False}
    initially_absent = False
    lock = None

    def save():
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')

    def command(*values):
        command_args = [str(hdc_bin()), '-t', args.serial]
        command_args += ['shell', shlex.join(values[1:])] if values[0] == 'shell' else list(values)
        result = subprocess.run(command_args, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=60)
        assert result.returncode == 0 and '[Fail]' not in result.stdout, result.stdout + result.stderr
        return result.stdout

    def flatten(node):
        yield node.get('attributes', {})
        for child in node.get('children', []):
            yield from flatten(child)

    def dump(name):
        nonlocal dump_digest
        command('shell', 'uitest', 'dumpLayout', '-p', dump_path)
        target = out / (name + '.json')
        command('file', 'recv', dump_path, str(target))
        dump_digest = hashlib.sha256(target.read_bytes()).hexdigest()
        return list(flatten(json.loads(target.read_text(encoding='utf-8'))))

    def wait(identifier, name, expected=None, timeout=35):
        deadline = time.monotonic() + timeout
        scroll_count = 0
        while time.monotonic() < deadline:
            tree = dump(name)
            target = next((row for row in tree if row.get('id') == identifier), None)
            if target and target.get('visible') == 'true' and target.get('enabled') != 'false':
                if expected is None or target.get('text') == expected:
                    return target
            scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if scroll:
                bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '')))) if target else []
                if len(bounds) == 4:
                    x1, y1, x2, y2 = bounds
                    # Offscreen ArkUI children may be absent from the dump entirely.
                    # Search both directions when geometry is unavailable; never tap hidden nodes.
                    if len(original) == 4:
                        up = original[1] >= y1
                    elif identifier in {'cloud-insights-days', 'cloud-insights-weeks', 'cloud-insights-months', 'cloud-insights-years',
                                         'cloud-stats-insights', 'cloud-stats-days', 'cloud-stats-weeks', 'cloud-stats-months', 'cloud-stats-years'}:
                        up = False  # Granularity controls are at the page top.
                    elif identifier in {'cloud-insights-my-sites', 'cloud-insights-refresh', 'cloud-stats-my-sites', 'cloud-stats-refresh'}:
                        up = True
                    else:
                        up = (scroll_count // 2) % 2 == 0
                    center_x = (x1 + x2) // 2
                    if (args.reader or args.reader_feed) and identifier.startswith('cloud-reader-'):
                        # Drag the existing outer Scroll's padded edge, outside
                        # article/iframe Web content which has its own gestures.
                        center_x=x1+max(2,min(8,(x2-x1)//20))
                    command('shell', 'uitest', 'uiInput', 'swipe', str(center_x), str(y2 - 140 if up else y1 + 140), str(center_x), str(y1 + 140 if up else y2 - 140), '900')
                    scroll_count += 1
            time.sleep(.5)
        raise AssertionError('Timed out: ' + identifier + (' = ' + expected if expected else ''))

    def tap(identifier, name, text=None):
        row = wait(identifier, name + '-before')
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', row['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        if text is not None:
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2072', '2017')
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2055')
            command('shell', 'uitest', 'uiInput', 'text', text)
            time.sleep(.4)
            keyboard = dump(name + '-keyboard')
            if any(r.get('id') == 'KeyboardCanvas' and r.get('visible') == 'true' for r in keyboard):
                command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
        report['steps'].append({'name': name, 'id': identifier, 'realUI': True, 'input': text is not None})
        save()
        time.sleep(.4)

    def start():
        command('shell', 'aa', 'force-stop', bundle)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')

    def sign_in(prefix, wrong=False):
        tap('cloud-username', prefix + '-username', 'fixture-owner')
        tap('cloud-password', prefix + '-password', 'incorrect-password' if wrong else 'fixture-password')
        tap('cloud-sign-in', prefix + '-submit')

    def verify(prefix):
        wait('cloud-two-factor-title', prefix + '-challenge')
        tap('cloud-otp', prefix + '-code', '123456')
        tap('cloud-verify', prefix + '-verify')
        wait('cloud-sites-title', prefix + '-sites')

    def chart_heights(name):
        heights = []
        for period in ('2026-12-15', '2026-12-16'):
            row = wait('cloud-stats-bar-' + period, name + '-' + period)
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', row['bounds']))
            heights.append(y2 - y1)
        return heights

    try:
        receipt_path = project / '.benchmark-build-receipt.json'
        receipt_raw = receipt_path.read_bytes()
        receipt = json.loads(receipt_raw)
        assert receipt['passed'] and source_manifest(project) == receipt['sources']
        source_before = source_manifest(project)
        artifact = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
        digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
        assert any(row['sha256'] == digest for row in receipt['artifacts'])
        shutil.copyfile(artifact, out / 'subject.hap')
        assert hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest() == digest
        assert hashlib.sha256(artifact.read_bytes()).hexdigest() == digest
        assert receipt_path.read_bytes() == receipt_raw and source_manifest(project) == source_before
        (out / 'build-receipt.json').write_bytes(receipt_raw)
        report['frozenPackage'] = {'readOnly': True, 'buildBypass': False, 'beforeAfterVerified': True,
                                   'artifactSha256': digest, 'sourceCount': len(source_before)}
        profile = (project / 'entry/src/main/ets/core/ProductProfile.ts').read_text()
        assert 'TEST_APPLICATION_PASSWORD_INPUT:boolean=false' in profile.replace(' ', '')
        if args.reader_private_media:
            assert json.dumps(private_media['caPem']) in profile
            assert json.dumps(private_media['origin']) in profile and json.dumps(private_media['proxyOrigin']) in profile
            report['privateMediaNetwork']={'origin':private_media['origin'],'proxyPort':private_media['proxyPort'],
                'caSha256':hashlib.sha256(private_media['caPem'].encode('ascii')).hexdigest(),'systemTrustChanged':False,'deviceDnsChanged':False}
            report['mediaReverseMapping']={'port':private_media['proxyPort'],'createdByRun':False,'preexisting':False}
        if args.legacy:
            assert "='fluxc-2.53.0'" in profile.replace(' ', '')
        if args.latest_actions:
            assert re.search(r"CLOUD_STATS_VARIANT[^;\n]*=\s*'wordpress'", profile), 'Ordinary WordPress chart requires its exact product profile'
            assert app_label == 'WordPress Cloud reference', 'Use a unique controlled OS label for independent ANR attribution'
        report['phase'] = 'waiting-for-device-lease'
        save()
        lock = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+')
        flock(lock, LOCK_EX)
        report['phase'] = 'native-ui'
        save()
        initially_absent = re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', command('shell', 'bm', 'dump', '-a')) is None
        assert initially_absent, 'Preexisting package is preserved; isolated run refused'
        report['availableMiBBeforeInstall'] = available_mib()
        report['minimumAvailableMiBForUi'] = args.min_available_mib
        assert report['availableMiBBeforeInstall'] >= args.min_available_mib, 'Native UI resource window is not available; no installation attempted'
        system_format_expectations = None
        if args.system_format:
            locale_value = command('shell', 'param', 'get', 'persist.global.locale').strip()
            clock_value = command('shell', 'param', 'get', 'persist.global.is24Hour').strip()
            assert re.fullmatch(r'[A-Za-z]{2,3}(?:[-_][A-Za-z0-9]{1,8})*', locale_value), 'Could not bind OS locale parameter'
            formatting_source = project / 'entry/src/main/ets/core/StatsFormatting.ts'
            script = """const fs=require('fs'),ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const out={};new Function('exports',ts.transpileModule(fs.readFileSync(process.argv[1],'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out);
const locale=process.argv[2],clock=process.argv[3],preferences=clock==='true'||clock==='24'?[true]:clock==='false'||clock==='12'?[false]:[true,false];
console.log(JSON.stringify({day:out.statsPopularDay(2,locale)+' \u00b7 '+out.statsPopularPercent(24.5,locale)+' of views',hours:preferences.map(value=>out.statsPopularHour(14,locale,value)+' \u00b7 '+out.statsPopularPercent(13.25,locale)+' of views')}));"""
            expected = subprocess.run(['node', '--max-old-space-size=128', '-e', script, str(formatting_source), locale_value, clock_value], capture_output=True, text=True, encoding='utf-8', timeout=20)
            assert expected.returncode == 0, 'OS integration expected-value generation failed'
            system_format_expectations = json.loads(expected.stdout)
            report['systemFormatting'] = {'localeParameter': locale_value, 'clockParameter': clock_value,
                'frozenProductionFormatterSha256': hashlib.sha256(formatting_source.read_bytes()).hexdigest(),
                'expectedFromSameProductionFormatter': True, 'independentSourceLocaleParityPassed': False,
                'boundary': 'OS parameter and wiring integration using host Intl; this is not an independent Android/JVM source locale oracle. No OS setting is changed.',
                'expectations': system_format_expectations}
            save()
        inputs = scenario()
        if args.legacy:
            inputs['authProtocol'] = 'fluxc-2.53.0'
        if args.empty:
            inputs['statsFailures'] = []
            inputs['accounts'][0]['statistics']['701']['day'] = []
        if args.insights:
            inputs['statsFailures'] = []
            inputs['accounts'][0]['insights'] = {'701': {
                'allTime': {'date': '2026-12-16', 'stats': {'visitors': 1234, 'views': 4321, 'posts': 73,
                            'views_best_day': '2026-11-30', 'views_best_day_total': 77}},
                'summary': {'likes': 42, 'comments': 31, 'followers': 12}}}
            inputs['insightFailures'] = {'701:summary': [503]}
            if args.calendar_popular:
                inputs['accounts'][0]['insights']['701']['popular'] = {'highest_day_of_week': 2, 'highest_hour': 14, 'highest_day_percent': 24.5, 'highest_hour_percent': 13.25}
        if args.latest_post:
            inputs['accounts'][0]['latestPosts'] = {'701': {
                'posts': {'found': 1, 'posts': [{'ID': 91, 'title': 'A &amp; <b>story</b>', 'URL': 'https://paid.example/blog/a',
                            'date': latest_published + 'T13:00:00Z', 'like_count': 3, 'discussion': {'comment_count': 2}}]},
                'statistics': {'91': {'views': 49, 'fields': ['period', 'views'], 'data': [['2026-12-15', '17'], ['2026-12-16', '32']]}}}}
            inputs['latestPostFailures'] = {'701:91': [503]}
            if args.latest_actions:
                statistics = inputs['accounts'][0]['latestPosts']['701']['statistics']['91']
                statistics['views'] = latest_views
                statistics['data'] = [[(datetime.date(2026, 11, 12) + datetime.timedelta(days=index)).isoformat(),
                                       100 if index < 5 else 17 if index == 5 else 32 if index == 34 else 0]
                                      for index in range(35)]
        if args.reader:
            configure_reader(inputs,private_media if args.reader_private_media else None)
        if args.reader_feed:configure_reader_feed(inputs,preload=args.reader_preload)
        with cloud_account_fixture(inputs, report['service'], port=18788) as service:
            if args.reader_private_media:private_media['onCloudService'](service)
            reverse_pattern = r'^' + re.escape(args.serial) + r'\s+tcp:18788\s+tcp:18788\s+\[Reverse\]'
            mappings = command('fport', 'ls')
            reverse_mapping_preexisting = re.search(reverse_pattern, mappings, re.M) is not None
            report['reverseMapping']['preexisting'] = reverse_mapping_preexisting
            if not reverse_mapping_preexisting:
                assert not re.search(r'tcp:18788\s+tcp:18788\b', mappings), 'Preexisting incompatible port mapping preserved'
                reverse_mapping_attempted = True
                command('rport', 'tcp:18788', 'tcp:18788')
                assert re.search(reverse_pattern, command('fport', 'ls'), re.M), 'Reverse mapping was not created'
                report['reverseMapping']['createdByRun'] = True
            if args.reader_private_media:
                port=str(private_media['proxyPort'])
                media_pattern=r'^'+re.escape(args.serial)+r'\s+tcp:'+port+r'\s+tcp:'+port+r'\s+\[Reverse\]'
                mappings=command('fport','ls')
                media_mapping_preexisting=re.search(media_pattern,mappings,re.M) is not None
                report['mediaReverseMapping']['preexisting']=media_mapping_preexisting
                if not media_mapping_preexisting:
                    assert not re.search(r'tcp:'+port+r'\s+tcp:'+port+r'\b',mappings), 'Preexisting incompatible media mapping preserved'
                    media_mapping_attempted=True;command('rport','tcp:'+port,'tcp:'+port)
                    assert re.search(media_pattern,command('fport','ls'),re.M)
                    report['mediaReverseMapping']['createdByRun']=True
            attempted = True
            installed = command('install', str(out / 'subject.hap'))
            report['installedConfirmed'] = 'install bundle successfully' in installed.lower()
            assert report['installedConfirmed'], installed
            save()
            start()
            if args.reader_feed:
                wait('guest-reader','main-reader-first-launch')
                run_reader_feed(report,service,tap,wait,start,command,dump,sign_in,verify,bundle,out,preload=args.reader_preload)
            wait('cloud-account-entry', 'first-launch')
            tap('cloud-account-entry', 'open-cloud-login')
            if args.insights:
                sign_in('insights')
                verify('insights')
                tap('cloud-site-stats-701', 'open-insights')
                wait('cloud-insights-today-views', 'real-today-count', 'Views: 64')
                wait('cloud-insights-all-time-views', 'real-all-time-count', 'Views: 4321')
                wait('cloud-insights-all-time-posts', 'real-remote-post-total', 'Posts: 73')
                wait('cloud-insights-summary-error', 'independent-summary-error', "Couldn't load engagement.")
                tree = dump('summary-error-keeps-other-blocks')
                assert not any(row.get('id') == 'cloud-insights-summary-likes' for row in tree)
                tap('cloud-insights-summary-retry', 'retry-only-summary')
                wait('cloud-insights-summary-likes', 'remote-likes', 'Likes: 42')
                wait('cloud-insights-summary-comments', 'remote-comments', 'Comments: 31')
                wait('cloud-insights-summary-followers', 'remote-followers', 'Followers: 12')
                assert [row['kind'] for row in report['service']['insightRequests']].count('allTime') == 1
                assert [row['status'] for row in report['service']['insightRequests'] if row['kind'] == 'summary'] == [503, 200]
                assert len(report['service']['statsRequests']) == 1 and report['service']['statsRequests'][0]['quantity'] == 1
                if args.latest_post:
                    wait('cloud-insights-latest-error', 'independent-latest-detail-failure', "Couldn't load latest-post statistics.")
                    assert not any(row.get('id') == 'cloud-insights-latest-views' for row in dump('latest-no-partial-post-data'))
                    tap('cloud-insights-latest-retry', 'retry-real-latest-two-step-read')
                    wait('cloud-insights-latest-post-title', 'source-html-title-plain-text', 'A & story')
                    wait('cloud-insights-latest-views', 'latest-real-views', 'Views: ' + str(latest_views))
                    wait('cloud-insights-latest-date', 'latest-real-published-date', 'Published ' + latest_published)
                    wait('cloud-insights-latest-engagement', 'latest-real-engagement', 'Likes: 3 \u00b7 Comments: 2')
                    if args.reader:
                        run_reader(report,service,tap,wait,start,command,bundle,out,private_media if args.reader_private_media else None)
                    assert [(row['postId'], row['status']) for row in report['service']['latestPostRequests']] == [(None, 200), ('91', 503), (None, 200), ('91', 200)]
                    report['nativeLatestPostReadPassed'] = True
                    if args.latest_actions:
                        heights = []
                        for index in (0, 29):
                            row = wait('cloud-insights-latest-bar-' + str(index), 'latest-final30-bar-' + str(index))
                            coordinates = list(map(int, re.findall(r'-?\d+', row.get('origBounds') or row['bounds'])))
                            assert len(coordinates) == 4
                            heights.append(coordinates[3] - coordinates[1])
                        assert heights[1] > 0 and abs(heights[0] / heights[1] - 17 / 32) < .06, 'Actual native chart geometry differs from final30 values'
                        tap('cloud-insights-latest-bar-0', 'select-first-of-final30-not-first-of35')
                        wait('cloud-insights-latest-selected-day', 'selected-final30-source-point', '17 views on 2026-11-17')
                        assert not any(row.get('id') == 'cloud-insights-latest-bar-30' for row in dump('latest-only30-native-bars'))
                        report['nativeOrdinaryWordPressLatestChartPassed'] = True
                        report['nativeLatestChartBarHeights'] = heights
                if args.calendar_popular:
                    expected_day = system_format_expectations['day'] if args.system_format else 'Wednesday \u00b7 25% of views'
                    day_row = wait('cloud-insights-popular-day', 'popular-weekday', expected_day)
                    report['nativePopularWeekdayRendered'] = day_row['text']
                    if args.system_format:
                        hour_row = wait('cloud-insights-popular-hour', 'popular-hour-system-format')
                        assert hour_row.get('text') in system_format_expectations['hours'], 'Popular hour does not match bound OS formatter inputs'
                        report['nativePopularHourRendered'] = hour_row['text']
                        report['systemFormatBoundary'] = report['systemFormatting']['boundary']
                    else:
                        wait('cloud-insights-popular-hour', 'popular-hour', '14:00 \u00b7 13% of views')
                    for gran, count, label in [('weeks', 200, '2026-12-14 \u2013 2026-12-20'), ('months', 400, '2026-12'), ('years', 600, '2026')]:
                        tap('cloud-insights-' + gran if gran == 'weeks' else 'cloud-stats-' + gran, 'calendar-' + gran)
                        wait('cloud-stats-views', 'calendar-count-' + gran, 'Views: ' + str(count))
                        wait('cloud-stats-selected-period', 'calendar-label-' + gran, label)
                    tap('cloud-stats-days', 'calendar-back-to-days')
                    report['nativeCalendarPeriodsPassed'] = True
                else:
                    tap('cloud-insights-days', 'insights-to-day-overview')
                wait('cloud-stats-views', 'day-overview-latest', 'Views: 64')
                tap('cloud-stats-period-2026-12-15', 'select-historical-day')
                wait('cloud-stats-views', 'historical-day-count', 'Views: 32')
                tap('cloud-stats-date', 'change-overview-anchor', '2026-12-01')
                tap('cloud-stats-apply-date', 'load-historical-empty-period')
                wait('cloud-stats-empty', 'historical-empty-period', 'No statistics are available for this period.')
                tap('cloud-stats-insights', 'return-to-today-insights')
                wait('cloud-insights-today-views', 'today-not-selected-historical-day', 'Views: 64')
                assert len([row for row in report['service']['statsRequests'] if row['quantity'] == 1]) == 1
                before = (len(report['service']['statsRequests']), len(report['service']['insightRequests']), len(report['service'].get('latestPostRequests', [])))
                start()
                wait('cloud-sites-title', 'cold-insights-account')
                tap('cloud-site-stats-701', 'cold-insights-site')
                wait('cloud-insights-all-time-views', 'cold-all-time', 'Views: 4321')
                wait('cloud-insights-summary-likes', 'cold-summary', 'Likes: 42')
                wait('cloud-insights-today-views', 'cold-today', 'Views: 64')
                assert before == (len(report['service']['statsRequests']), len(report['service']['insightRequests']), len(report['service'].get('latestPostRequests', [])))
                if args.calendar_popular:
                    wait('cloud-insights-popular-day', 'cold-popular-weekday', system_format_expectations['day'] if args.system_format else 'Wednesday \u00b7 25% of views')
                    report['nativePopularTimesPassed'] = True
                if args.latest_post:
                    wait('cloud-insights-latest-post-title', 'cold-source-title', 'A & story')
                    wait('cloud-insights-latest-views', 'cold-latest-real-views', 'Views: ' + str(latest_views))
                    assert len(report['service']['latestPostRequests']) == before[2]
                    report['nativeLatestPostColdCachePassed'] = True
                    if args.latest_actions:
                        service['setLatestPostNoEngagement'](7101, 701)
                        tap('cloud-insights-refresh', 'refresh-after-external-zero-engagement')
                        wait('cloud-insights-latest-no-engagement', 'source-no-engagement-share-branch', 'This post has no views, likes or comments yet.')
                        assert len(report['service']['latestPostRequests']) == before[2] + 2
                        report['nativeLatestNoEngagementPassed'] = True
                        tap('cloud-insights-latest-share', 'request-native-sharing-chooser')
                        dump('native-share-chooser-observation')
                        command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                        wait('cloud-insights-latest-no-engagement', 'return-after-share-cancel', 'This post has no views, likes or comments yet.')
                        report['nativeShareChooserRequestedAndReturned'] = True
                        report['nativeShareSheetPassed'] = False
                        report['shareObservationBoundary'] = 'Real product Share tap invokes actual native SDK; OS chooser dump retained and Back returns. This alone does not independently validate chooser appearance or raw payload; host adapter mapping is separate. No recipient selected/message sent.'
                        before = (len(report['service']['statsRequests']), len(report['service']['insightRequests']), len(report['service']['latestPostRequests']))
                    service['setLatestPostEmpty'](7101, 701)
                    tap('cloud-insights-refresh', 'refresh-after-external-latest-post-empty')
                    wait('cloud-insights-latest-empty', 'source-no-published-posts', 'No published posts yet.')
                    assert len(report['service']['latestPostRequests']) == before[2] + 1
                    assert report['service']['latestPostRequests'][-1]['postId'] is None
                    report['nativeLatestPostEmptyPassed'] = True
                    report['latestPostEmptyBoundary'] = 'Real forced empty list, no detail request/no invented post; no claim of durable negative caching or post/share/detail actions'
                tap('cloud-insights-my-sites', 'insights-back-to-sites')
                tap('cloud-sign-out', 'insights-sign-out')
                wait('cloud-login-title', 'insights-signed-out')
                report['nativeInsightsPassed'] = True
                report['passed'] = True
            elif args.empty:
                sign_in('empty-data')
                verify('empty-data')
                tap('cloud-site-stats-701', 'open-empty-statistics')
                wait('cloud-stats-empty', 'empty-period-state', 'No statistics are available for this period.')
                tree = dump('empty-no-fabricated-values')
                assert not any(row.get('id') == 'cloud-stats-views' or row.get('id', '').startswith('cloud-stats-bar-') for row in tree)
                assert not any(row.get('id') == 'cloud-error' for row in tree)
                assert len(report['service']['statsRequests']) == 1
                tap('cloud-stats-refresh', 'force-empty-refresh')
                wait('cloud-stats-empty', 'empty-after-forced-refresh', 'No statistics are available for this period.')
                assert len(report['service']['statsRequests']) == 2
                start()
                wait('cloud-sites-title', 'cold-empty-account')
                tap('cloud-site-stats-701', 'cold-empty-statistics')
                wait('cloud-stats-empty', 'cold-empty-cache', 'No statistics are available for this period.')
                assert len(report['service']['statsRequests']) == 2, 'Fresh empty cache must survive cold reopen'
                tap('cloud-stats-my-sites', 'empty-back-to-sites')
                tap('cloud-sign-out', 'empty-sign-out')
                wait('cloud-login-title', 'empty-signed-out')
                report['nativeEmptyVisitsPassed'] = True
                report['passed'] = True
            else:
                sign_in('rejected', wrong=True)
                wait('cloud-error', 'wrong-password', 'Check your username and password.')
                sign_in('accepted')
                wait('cloud-two-factor-title', 'two-factor-required')
                tap('cloud-otp', 'wrong-otp', '000000')
                tap('cloud-verify', 'reject-otp')
                wait('cloud-error', 'invalid-otp', "That verification code wasn't accepted.")
                tap('cloud-resend-sms', 'resend-sms')
                wait('cloud-two-factor-title', 'sms-still-needs-code')
                verify('first')
                tap('cloud-site-stats-701', 'open-statistics')
                wait('cloud-error', 'injected-503', "Couldn't load statistics. Try again.")
                tap('cloud-stats-refresh', 'explicit-retry')
                wait('cloud-stats-views', 'day-remote-count', 'Views: 64')
                tap('cloud-stats-period-2026-12-15', 'select-previous-period')
                wait('cloud-stats-views', 'previous-day-count', 'Views: 32')
                views_heights = chart_heights('views-bars')
                assert views_heights[0] < views_heights[1], 'Actual views bars must reflect 32 versus 64'
                tap('cloud-stats-metric-visitors', 'change-chart-metric')
                wait('cloud-stats-metric-label', 'visitor-chart', 'Showing visitors')
                visitor_heights = chart_heights('visitors-bars')
                assert visitor_heights[0] > visitor_heights[1], 'Actual visitor bars must reflect 20 versus 16'
                report['nativeChartGeometry'] = {'viewsHeights': views_heights, 'visitorsHeights': visitor_heights}
                for granularity, value in [('weeks', 200), ('months', 400), ('years', 600)]:
                    tap('cloud-stats-' + granularity, 'select-' + granularity)
                    wait('cloud-stats-views', granularity + '-count', 'Views: ' + str(value))
                tap('cloud-stats-my-sites', 'back-to-sites')
                tap('cloud-site-stats-703', 'second-site-statistics')
                wait('cloud-stats-views', 'second-site-year-isolation', 'Views: 1200')
                tap('cloud-stats-days', 'second-site-days')
                wait('cloud-stats-views', 'second-site-isolation', 'Views: 128')
                issued = report['service']['issuedTokens']
                start()
                wait('cloud-sites-title', 'cold-restored-account')
                assert report['service']['issuedTokens'] == issued, 'Cold restore must use the stored issued token'
                service['revoke']()
                tap('cloud-sites-refresh', 'independent-server-revocation')
                wait('cloud-login-title', 'expired-session-sign-in')
                sign_in('new-session')
                verify('new-session')
                tap('cloud-sign-out', 'explicit-sign-out')
                wait('cloud-login-title', 'signed-out')
                start()
                wait('cloud-account-entry', 'cold-no-account')
                tap('cloud-account-entry', 'cold-login-after-logout')
                wait('cloud-login-title', 'cold-signed-out')
                assert report['service']['rejectedCredentials'] == 1
                assert report['service']['invalidOTP'] == 1 and report['service']['smsResends'] == 1
                assert [row['status'] for row in report['service']['statsRequests']][:2] == [503, 200]
                report['passed'] = True
    except ReaderScenarioCompleted:
        report['passed'] = True
    except BaseException as error:
        report['error'] = str(error)
        if report['installedConfirmed']:
            try:
                dump('failure')
            except BaseException as capture_error:
                report['failureCaptureError'] = str(capture_error)
    finally:
        if lock is not None and initially_absent:
            if attempted and not report['installedConfirmed']:
                try:
                    present = re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', command('shell', 'bm', 'dump', '-a')) is not None
                    if present:
                        report['installedConfirmed'] = True
                        report['installationConfirmedByPresenceAfterAttempt'] = True
                    else:
                        report['uninstallSkippedNotInstalled'] = True
                except BaseException as error:
                    report['cleanupErrors'].append('installation confirmation: ' + str(error))
            if attempted and report['installedConfirmed']:
                if args.reader_feed:
                    # Capture only this controlled run's projected diagnostics
                    # before uninstall removes its sandbox. Missing/failed
                    # diagnostics never prevent the mandatory uninstall below.
                    diagnostics={}
                    for name in ('reader-feed-sql.json','reader-feed-sql.json.tmp','reader-cache-cleanup.json'):
                        path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/'+name
                        record={'path':path}
                        for operation in ('stat','cat'):
                            try:
                                raw=command('shell',operation,path)
                                (out/('before-uninstall-'+name+'.'+operation+'.txt')).write_text(raw,encoding='utf8')
                                record[operation+'Captured']=True
                            except BaseException as diagnostic_error:
                                record[operation+'Error']=str(diagnostic_error)
                        diagnostics[name]=record
                    report['readerFeedBeforeUninstallDiagnostics']=diagnostics
                try:
                    command('shell', 'aa', 'force-stop', bundle)
                except BaseException as error:
                    report['cleanupErrors'].append('force-stop: ' + str(error))
                try:
                    result = command('uninstall', bundle)
                    report['uninstalled'] = 'success' in result.lower()
                except BaseException as error:
                    report['cleanupErrors'].append('uninstall: ' + str(error))
            for key, values in [('absenceVerified', ('bm', 'dump', '-a')),
                                ('processAbsenceVerified', ('ps', '-A'))]:
                try:
                    report[key] = re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', command('shell', *values)) is None
                except BaseException as error:
                    report['cleanupErrors'].append(key + ': ' + str(error))
            try:
                cleanup_ui = dump('cleanup-ui')
                evidence = ' '.join(str(row.get('text', '')) + ' ' + str(row.get('bundleName', '')) for row in cleanup_ui)
                markers = ('not responding', 'isn\u2019t responding', "isn't responding", '无响应')
                anr = any(word in evidence.lower() for word in markers)
                attributed = bundle in evidence or (app_label != 'WordPress' and app_label in evidence)
                assert not (anr and 'WordPress' in evidence and not attributed), 'Ambiguous WordPress ANR ownership; preserve dialog for inspection'
                if anr and attributed:
                    close = next((row for row in cleanup_ui if row.get('visible') == 'true' and row.get('text') in ('Close app', 'Close', '关闭应用', '关闭')), None)
                    assert close is not None, 'Owned ANR dialog has no verified close control'
                    bounds = list(map(int, re.findall(r'-?\d+', close.get('bounds', ''))))
                    assert len(bounds) == 4
                    command('shell', 'uitest', 'uiInput', 'click', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
                    report['ownedANRDialogDismissed'] = True
                    cleanup_ui = dump('cleanup-ui-after-owned-dialog-close')
                    evidence = ' '.join(str(row.get('text', '')) + ' ' + str(row.get('bundleName', '')) for row in cleanup_ui)
                    anr = any(word in evidence.lower() for word in markers)
                    attributed = bundle in evidence or (app_label != 'WordPress' and app_label in evidence)
                report['ownedANRDialogAbsent'] = not (anr and attributed)
                assert report['ownedANRDialogAbsent'], 'Owned test-package ANR dialog remains'
                report['credentialStorageCleanup'] = {'externalInputsCreated': False,
                    'ownedApplicationStorageRemovedByVerifiedUninstall': bool(report['uninstalled'] and report['absenceVerified']),
                    'assetIsolation': 'cloud-account purpose in the round-owned bundle; no original bundle data touched'}
            except BaseException as error:
                report['cleanupErrors'].append('owned UI/credential cleanup: ' + str(error))
            if dump_digest is not None:
                try:
                    remote = command('shell', 'sha256sum', dump_path).split()[0]
                    assert remote == dump_digest, 'UI dump ownership hash changed'
                    command('shell', 'rm', dump_path)
                    report['temporaryUiDumpRemoved'] = 'ABSENT' in command('shell', 'sh', '-c', 'test ! -e ' + shlex.quote(dump_path) + ' && echo ABSENT')
                    assert report['temporaryUiDumpRemoved']
                except BaseException as error:
                    report['cleanupErrors'].append('UI dump: ' + str(error))
        if lock is not None and (reverse_mapping_attempted or reverse_mapping_preexisting):
            try:
                reverse_pattern = r'^' + re.escape(args.serial) + r'\s+tcp:18788\s+tcp:18788\s+\[Reverse\]'
                present = re.search(reverse_pattern, command('fport', 'ls'), re.M) is not None
                if reverse_mapping_preexisting:
                    report['reverseMapping']['preexistingPreserved'] = present
                    assert present, 'Preexisting reverse mapping changed'
                else:
                    report['reverseMapping']['createdByRun'] = present or report['reverseMapping']['createdByRun']
                    if present:
                        command('fport', 'rm', 'tcp:18788', 'tcp:18788')
                        report['reverseMapping']['removed'] = True
                    report['reverseMapping']['absenceVerified'] = re.search(reverse_pattern, command('fport', 'ls'), re.M) is None
                    assert report['reverseMapping']['absenceVerified'], 'Owned reverse mapping remains'
            except BaseException as error:
                report['cleanupErrors'].append('reverse mapping: ' + str(error))
        if lock is not None and (media_mapping_attempted or media_mapping_preexisting):
            try:
                port=str(private_media['proxyPort'])
                media_pattern=r'^'+re.escape(args.serial)+r'\s+tcp:'+port+r'\s+tcp:'+port+r'\s+\[Reverse\]'
                present=re.search(media_pattern,command('fport','ls'),re.M) is not None
                if media_mapping_preexisting:
                    report['mediaReverseMapping']['preexistingPreserved']=present
                    assert present, 'Preexisting media mapping changed'
                else:
                    if present:command('fport','rm','tcp:'+port,'tcp:'+port)
                    report['mediaReverseMapping']['removed']=present
                    report['mediaReverseMapping']['absenceVerified']=re.search(media_pattern,command('fport','ls'),re.M) is None
                    assert report['mediaReverseMapping']['absenceVerified'], 'Owned media mapping remains'
            except BaseException as error:report['cleanupErrors'].append('media reverse mapping: '+str(error))
        if attempted and not all(report.get(key) for key in ('uninstalled', 'absenceVerified', 'processAbsenceVerified')):
            report['passed'] = False
        if report['cleanupErrors']:
            report['passed'] = False
        report['phase'] = 'finished'
        shutil.copyfile(__file__, out / 'test-source.py')
        report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
        report['testInputsUnchanged'] = all(hashlib.sha256(Path(__file__).with_name(filename).read_bytes()).hexdigest() == digest for filename, digest in report['testInputHashes'].items())
        if not report['testInputsUnchanged']:
            report['passed'] = False
        save()
        if lock is not None:
            lock.close()
    print(json.dumps({key: report.get(key) for key in ('passed', 'uninstalled', 'absenceVerified', 'error')}))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
