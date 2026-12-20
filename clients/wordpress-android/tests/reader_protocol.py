"""Run source-bound Reader post/actions through real production modules and TCP."""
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
parser.add_argument('--full-reader',action='store_true',help='Actual post/cache/comment HTTP workflows; OS cache seam stays host-only')
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
scenario = {'clientId': 'public-fixture-client', 'clientSecret': 'public-fixture-secret',
            'readerFailures': {'701:91:read': [503], '701:91:like': [503], '701:unfollow': [403]},
            'accounts': [{'id': 7101, 'username': 'fixture-owner', 'password': 'fixture-password',
                          'sites': [{'ID': 701, 'name': 'Fixture Site', 'URL': 'https://paid.example/'}],
                          'statistics': {}, 'readerPosts': {'701:91': {
                              'ID': 91, 'site_ID': 701, 'title': 'A &amp;amp; <b>story</b>',
                              'content': '<p>Full body</p><iframe src="https://video.example/embed/91"></iframe>',
                              'URL': 'https://paid.example/a', 'site_URL': 'https://paid.example/',
                              'site_name': 'Fixture Site', 'like_count': 3, 'i_like': False, 'is_following': False,
                              'discussion': {'comment_count': 2, 'comments_open': True},
                              'meta': {'data': {'site': {'ID': 701, 'name': 'Fixture Site', 'URL': 'https://paid.example/', 'is_private': False}}}
                          }}}]}
if args.full_reader:
    scenario['accounts'][0]['latestPosts']={'701':{'posts':{'found':1,'posts':[{'ID':91,'title':'Source latest','URL':'https://paid.example/a','date':'2026-12-15T00:00:00Z','like_count':3,'discussion':{'comment_count':2}}]}}}
    scenario['accounts'][0]['insights']={'701':{'summary':{'likes':42,'comments':31}}}
    scenario['readerFailures'].update({'701:91:comments':[503],'701:91:comment':[503],'701:91:commentLike':[503]})
    scenario['accounts'][0]['readerComments']={'701:91':[
        {'ID':1,'post':{'ID':91},'parent':{'ID':0},'status':'approved','content':'<p>First comment</p><script>remove()</script>','date':'2026-12-15T00:00:00Z','author':{'name':'Ann &amp; Bob'},'meta':{'data':{'likes':{'found':1,'i_like':False}}}},
        {'ID':2,'post':{'ID':91},'parent':{'ID':1},'status':'approved','content':'<p>Reply comment</p>','date':'2026-12-16T00:00:00Z','author':{'name':'Second'},'meta':{'data':{'likes':{'found':0,'i_like':False}}}}
    ]}
service = {}
report = {'passed': False, 'agentResult': False, 'nativeClientPassed': False,
          'formalFourWayPassed': False, 'service': service, 'sourceHashes': {},
          'boundary': 'Actual production auth/WordPressHttp/CloudRest/ReaderPost/ReaderActions over independent loopback TCP. Node substitutes OS HTTP and token storage only; no Reader UI/title/media/SQL cache/full-task claim.'}
try:
    with cloud_account_fixture(scenario, service, port=0) as fixture:
        result = subprocess.run(['node', '--max-old-space-size=128', str(Path(__file__).with_suffix('.cjs')), fixture['origin'], str(out), 'full' if args.full_reader else 'base'], capture_output=True, text=True, encoding='utf-8', timeout=45)
        (out / 'protocol.log').write_text(result.stdout + result.stderr, encoding='utf-8')
        assert result.returncode == 0, 'Reader production protocol failed; retained log'
        protocol = json.loads((out / 'protocol-report.json').read_text(encoding='utf-8'))
        assert protocol['passed'] and protocol['tokenStorageCleared'] and len(protocol['steps']) == (14 if args.full_reader else 8)
        writes = [row for row in service['readerRequests'] if row['method'] == 'POST']
        expected=[('like',503),('like',200),('follow',200),('unfollow',403),('unfollowByUrl',200),('unlike',200)]
        if args.full_reader:expected += [('comment',503),('comment',200),('commentLike',503),('commentLike',200)]
        assert [(row['action'],row['status']) for row in writes]==expected
        report['passed'] = True
        report['steps'] = protocol['steps']
        report['tokenStorageCleared'] = protocol['tokenStorageCleared']
finally:
    files = [Path(__file__), Path(__file__).with_suffix('.cjs'), Path(__file__).with_name('cloud_account_fixture.py'), Path(__file__).with_name('rcp_test_boundary.cjs')]
    files += [ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets' / name for name in
              ['core/ReaderPost.ts', 'core/ReaderActions.ts', 'core/ReaderComments.ts', 'core/ReaderStorage.ts', 'core/CloudAuthentication.ts', 'core/CloudRest.ts', 'core/SiteRest.ts', 'core/HttpRedirect.ts', 'platform/WordPressHttp.ets', 'platform/RcpHttp.ets', 'platform/CloudAccount.ets']]
    for source in files:
        report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
        destination = out / 'source-snapshots' / source.relative_to(ROOT)
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
    for version in ('236', '237'):
        for filename in ('ReaderPostActions.java', 'ReaderBlogActions.java'):
            source = ROOT / ('_sources/wordpress-cloud-fixture-' + version + '-20261216/WordPress/src/main/java/org/wordpress/android/ui/reader/actions/' + filename)
            report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
            shutil.copyfile(source, out / (version + '-' + filename))
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'serverStopped': service.get('serverStopped'), 'activeTokensAfterCleanup': service.get('activeTokensAfterCleanup')}))
