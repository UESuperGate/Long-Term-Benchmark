"""Run production cloud login/statistics against the shared stateful service boundary."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from cloud_account_fixture import cloud_account_fixture

ROOT = Path(__file__).resolve().parents[3]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--legacy', action='store_true')
parser.add_argument('--insights', action='store_true')
parser.add_argument('--latest-post-fault', action='store_true')
args = parser.parse_args()
if args.latest_post_fault and not args.insights:
    parser.error('--latest-post-fault requires --insights')
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
scenario = {'clientId': 'public-fixture-client', 'clientSecret': 'public-fixture-secret',
            'statsFailures': [503], 'accounts': [
                {'id': 7101, 'username': 'fixture-owner', 'password': 'fixture-password', 'otp': '123456',
                 'sites': [{'ID': 701, 'name': 'Fixture Site', 'URL': 'https://paid.example/blog/'}],
                 'statistics': {'701': {'day': [['2026-12-15', 32, 8, 1, 0, 0, 2],
                                               ['2026-12-16', 64, 16, 2, 0, 1, 3]]}}},
                {'id': 7102, 'username': 'other-fixture-owner', 'password': 'other-fixture-password',
                 'sites': [{'ID': 702, 'name': 'Other Site'}], 'statistics': {}}]}
report = {'passed': False, 'agentResult': False, 'nativeClientPassed': False, 'fullClientParity': False,
          'evidenceLevel': 'actual-production-client-pipeline-host-runtime-and-real-loopback-service',
          'storageBoundary': 'Host protocol uses an ephemeral issued test-token file; native AES-GCM/Asset assembly has separate proof.',
          'ephemeralTokenRemoved': False, 'serviceStopped': False, 'service': {}}
if args.legacy:
    scenario['authProtocol'] = 'fluxc-2.53.0'
    report['authProtocol'] = scenario['authProtocol']
if args.insights:
    scenario['accounts'][0]['insights'] = {'701': {
        'allTime': {'date': '2026-12-16', 'stats': {'visitors': 1234, 'views': 4321, 'posts': 73,
                    'views_best_day': '2026-11-30', 'views_best_day_total': 77}},
        'summary': {'likes': 42, 'comments': 31, 'followers': 12},
        'popular': {'highest_day_of_week': 2, 'highest_hour': 14, 'highest_day_percent': 24.5, 'highest_hour_percent': 13.25}}}
    scenario['insightFailures'] = {'701:summary': [503]}
    scenario['accounts'][0]['latestPosts'] = {'701': {
        'posts': {'found': 1, 'posts': [{'ID': 91, 'title': 'A &amp; <b>story</b>', 'URL': 'https://paid.example/blog/a',
                    'date': '2026-12-15T13:00:00Z', 'like_count': 3, 'discussion': {'comment_count': 2}}]},
        'statistics': {'91': {'views': 49, 'fields': ['period', 'views'], 'data': [['2026-12-15', '17'], ['2026-12-16', '32']]}}}}

if args.latest_post_fault:
    scenario['latestPostFailures'] = {'701:91': [503]}
try:
    with cloud_account_fixture(scenario, report['service']) as service:
        configuration = {**{k: scenario[k] for k in ('clientId', 'clientSecret')}, 'insights': args.insights, 'latestPostFault': args.latest_post_fault, 'authProtocol': scenario.get('authProtocol', 'fluxc-2.55.1'), 'origin': service['origin'],
                         **{k: scenario['accounts'][0][k] for k in ('username', 'password', 'otp')}}
        (out / 'public-fixture-configuration.json').write_text(json.dumps(configuration))
        for phase in ('prime', 'expired'):
            if phase == 'expired':
                service['revoke']()
            result = subprocess.run(['node', str(Path(__file__).with_suffix('.cjs')),
                                     phase, str(out / 'public-fixture-configuration.json'), str(out)],
                                    capture_output=True, text=True, encoding='utf-8', timeout=60)
            (out / (phase + '.log')).write_text(result.stdout + result.stderr, encoding='utf-8')
            assert result.returncode == 0, 'Client protocol phase failed: ' + phase
        assert report['service']['issuedTokens'] == 1 and report['service']['revokedTokens'] == 1
        assert report['service']['rejectedCredentials'] == 1 and report['service']['invalidOTP'] == 1
        assert report['service']['smsResends'] == 1
        assert [row['status'] for row in report['service']['statsRequests']] == ([503, 200, 200, 200] if args.insights else [503, 200, 200])
        if args.insights:
            assert [(row['kind'], row['status']) for row in report['service']['insightRequests']] == [('allTime', 200), ('summary', 503), ('summary', 200), ('popular', 200)]
    report['serviceStopped'] = True
    report['passed'] = True
except BaseException as error:
    report['error'] = str(error)
    raise
finally:
    report['serviceStopped'] = report['service'].get('serverStopped', False)
    token = out / 'ephemeral-issued-token.json'
    if token.exists():
        token.unlink()
    temporary = out / 'ephemeral-issued-token.json.tmp'
    if temporary.exists():
        temporary.unlink()
    report['ephemeralTokenRemoved'] = not token.exists() and not temporary.exists()
    if not report['ephemeralTokenRemoved']:
        report['passed'] = False
    paths = [Path(__file__), Path(__file__).with_suffix('.cjs'), Path(__file__).with_name('cloud_account_fixture.py'), Path(__file__).with_name('rcp_test_boundary.cjs')]
    production = ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets'
    production_files = [production / name for name in ['core/CloudAuthentication.ts', 'core/CloudRest.ts', 'core/StatsVisits.ts', 'core/StatsPeriod.ts', 'core/StatsInsights.ts', 'core/StatsLatestPost.ts', 'platform/WordPressHttp.ets', 'platform/RcpHttp.ets', 'core/HttpRedirect.ts', 'platform/CloudAccount.ets', 'platform/SecureCredentials.ets']]
    report['productionSourceHashes'] = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in production_files}
    report['testSourceHashes'] = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    for p in paths:
        shutil.copyfile(p, out / p.name)
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({'passed': report['passed'], 'serviceStopped': report['serviceStopped'],
                  'ephemeralTokenRemoved': report['ephemeralTokenRemoved']}))
