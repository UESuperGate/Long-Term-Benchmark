"""Preflight an independent cold test's external fixture, without a device."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import time
import urllib.request
import urllib.error
from prepare_account_readinglist_fixture import seed_three_languages
from task04_gateway_host import GatewaySession

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args()
    out=args.evidence.resolve()
    assert out.is_relative_to(ROOT/'audits')
    out.mkdir(exist_ok=False)
    sources=[]
    for name in ['check_readinglist_cold_fixture.py','prepare_account_readinglist_fixture.py',
                 'harmony_readinglist_cold_ui.py','task04_gateway_host.py',
                 'task04_service_gateway.py','task04_readinglist_accounts.py']:
        source=Path(__file__).with_name(name)
        shutil.copy2(source,out/name)
        sources.append({'path':str(source.relative_to(ROOT)),'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    report={'passed':False,'hostOnly':True,'nativeClientPassed':False,
            'applicationInstalled':False,'canonicalCaseVerdict':False,'sources':sources}
    gateway=None
    started=time.monotonic()
    try:
        gateway=GatewaySession(out/'gateway',readinglists_contract='account-v1',readinglists_network_gate=True,api_network_gate=True).start()
        fixture=seed_three_languages('http://127.0.0.1:'+str(gateway.port),out/'external-fixture')
        report['externalRealAuthenticatedFixturePassed']=fixture['passed']
        assert fixture['membershipCount']==4 and fixture['distinctArticleCount']==3
        marker=out/'gateway/readinglists-unavailable.json'
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
        url='http://127.0.0.1:'+str(gateway.port)+'/api/rest_v1/data/lists/'
        def status():
            try:
                with opener.open(url,timeout=15) as response:return response.status
            except urllib.error.HTTPError as error:return error.code
        assert status()==401
        marker.write_text('{"externalNetworkUnavailable":true}',encoding='utf8')
        assert status()==503
        marker.unlink()
        assert status()==401
        report.update(passed=True,realFixtureMemberships=4,realFixtureDistinctArticles=3,
                      networkGateTransitions=[401,503,401],noClientPersistenceInjected=True)
        api_url='http://127.0.0.1:'+str(gateway.port)+'/w/api.php?action=query&format=json&formatversion=2&meta=siteinfo'
        with opener.open(api_url,timeout=30) as response:assert response.status==200 and json.load(response)['query']['general']
        api_marker=out/'gateway/api-unavailable.json';api_marker.write_text('{"externalNetworkUnavailable":true}',encoding='utf8')
        try:
            with opener.open(api_url,timeout=10) as response:raise AssertionError('API gate did not reject the actual HTTP request')
        except urllib.error.HTTPError as error:assert error.code==503
        api_marker.unlink()
        with opener.open(api_url,timeout=30) as response:assert response.status==200 and json.load(response)['query']['general']
        report['apiNetworkGateTransitions']=[200,503,200]
        with opener.open('http://127.0.0.1:'+str(gateway.port)+'/w/api.php?action=query&format=json&formatversion=2&meta=userinfo',timeout=30) as response:
            user=json.load(response)['query']['userinfo'];assert response.status==200 and (user.get('id',0)==0 or 'anon' in user)
        journal=[json.loads(line) for line in (out/'gateway/requests.jsonl').read_text(encoding='utf8').splitlines()]
        assert {row['anonymous'] for row in journal if row.get('route')=='actual-account-userinfo'}=={False,True}
        assert all('Cookie' not in row and 'cookie' not in row and 'token' not in row for row in journal)
        report['actualPermanentAndAnonymousUserinfoObserved']=True
    except BaseException as error:
        report.update(passed=False,errorType=type(error).__name__)
    finally:
        if gateway is not None:
            report['gatewayCleanup']=gateway.stop()
            report['passed']=report['passed'] and report['gatewayCleanup']['passed']
        report['durationSeconds']=round(time.monotonic()-started,3)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','durationSeconds','errorType','networkGateTransitions']}))
    raise SystemExit(0 if report['passed'] else 1)


if __name__=='__main__':main()
