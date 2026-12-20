"""Validate the external config failure/recovery boundary, without a device."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import time
import urllib.request
import urllib.error
from task04_gateway_host import GatewaySession

ROOT=Path(__file__).resolve().parents[3]


def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    report={'passed':False,'hostOnly':True,'externalConfigurationFixtureOnly':True,'completeVendorConfigurationClaimed':False,
            'nativeClientPassed':False,'applicationInstalled':False,'sdkLockTaken':False,'productionClockModified':False,
            'clientCacheOrPreferencesModified':False,'canonicalCaseVerdict':False,'sources':[]}
    for name in ['check_readinglist_policy_gateway.py','harmony_readinglist_cold_ui.py','task04_service_gateway.py','task04_gateway_host.py']:
        source=Path(__file__).with_name(name);shutil.copy2(source,out/name);report['sources'].append({'path':source.relative_to(ROOT).as_posix(),'sha256':sha(source)})
    for role,project in [('base','wikipedia-android-task04-base-20261216-v3'),('final','wikipedia-android-task04-final-20261216-v5')]:
        for name in ['recurring/RecurringTask.kt','settings/RemoteConfigRefreshTask.kt']:
            source=ROOT/'_sources'/project/'app/src/main/java/org/wikipedia'/name;text=source.read_text(encoding='utf8')
            if name.startswith('recurring'):
                assert text.index('run(lastRunDate)')<text.index('Prefs.setLastRunTime(name, absoluteTime)') and 'finally' not in text
            else:assert 'TimeUnit.HOURS.toMillis(6)' in text and 'getConfiguration()' in text
            target=out/'original'/role/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
            report['sources'].append({'role':role,'path':source.relative_to(ROOT).as_posix(),'sha256':sha(source)})
    policy=ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets/core/RemoteConfiguration.ts'
    frozen=ROOT/'_sources/wikipedia-readinglists-project-origin-20261217-v5/entry/src/main/ets/core/RemoteConfiguration.ts'
    assert sha(policy)==sha(frozen);report['policySourceMatchesFrozenOrigin5']=True;report['policySourceSha256']=sha(policy)
    gateway=None;started=time.monotonic()
    try:
        gateway=GatewaySession(out/'gateway',readinglists_contract='account-v1',readinglist_policy_gate=True).start()
        url='http://127.0.0.1:'+str(gateway.port)+'/api/rest_v1/feed/configuration'
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
        try:
            with opener.open(url,timeout=10):raise AssertionError('The initial configuration boundary did not fail')
        except urllib.error.HTTPError as error:assert error.code==503
        (out/'gateway/policy-kill-enabled.json').write_text('{"externalConfigurationRecovered":true}',encoding='utf8')
        with opener.open(url,timeout=10) as response:
            payload=response.read();assert response.status==200
        value=json.loads(payload);assert value=={'androidv1':{'disableReadingListSync':True,'hybridSearchEnabled':False}}
        journal=[json.loads(line) for line in (out/'gateway/requests.jsonl').read_text(encoding='utf8').splitlines()]
        policies=[row for row in journal if row.get('route')=='controlled-readinglist-policy'];assert [row['status'] for row in policies]==[503,200]
        assert policies[-1]['bodySha256']==hashlib.sha256(payload).hexdigest()
        (out/'public-config-response.json').write_bytes(payload)
        report.update(passed=True,httpConfigurationTransitions=[503,200],recoveredPayloadSha256=policies[-1]['bodySha256'],
                      originalFailureDoesNotAdvanceTaskTimestamp=True,noClientStateWritten=True)
    except BaseException as error:report.update(passed=False,errorType=type(error).__name__)
    finally:
        if gateway is not None:
            report['gatewayCleanup']=gateway.stop();report['passed']=report['passed'] and report['gatewayCleanup']['passed']
        report['durationSeconds']=round(time.monotonic()-started,3);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','durationSeconds','httpConfigurationTransitions','errorType']}))
    raise SystemExit(0 if report['passed'] else 1)


if __name__=='__main__':main()
