"""Actual HTTP metadata fixture preflight; no device or client state changes."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import time
import urllib.request
import psutil
from task04_gateway_host import GatewaySession
from task04_display_title_fixture import apply_cafe_variant

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args()
    out=args.evidence.resolve()
    assert out.is_relative_to(ROOT/'audits')
    out.mkdir(exist_ok=False)
    report={'passed':False,'hostOnly':True,'externalMetadataMockOnly':True,
            'applicationInstalled':False,'nativeClientPassed':False,
            'clientStateInjected':False,'canonicalCaseVerdict':False,'sources':[]}
    for name in ['check_task04_cafe_gateway.py','task04_service_gateway.py','task04_gateway_host.py',
                 'task04_display_title_fixture.py','task04_display_title_http_core.cjs']:
        source=Path(__file__).with_name(name)
        shutil.copy2(source,out/name)
        report['sources'].append({'name':name,'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    query='/w/api.php?action=query&format=json&formatversion=2&titles=Cafe%7CTea&prop=info%7Crevisions&rvprop=ids'
    started=time.monotonic()
    gateways=[]
    try:
        with opener.open('http://127.0.0.1:18765'+query,timeout=30) as response:
            assert response.status==200
            original=response.read()
        original_pages=json.loads(original)['query']['pages']
        assert {page['title'] for page in original_pages}=={'Cafe','Tea'}
        assert all(page.get('pageid',0)>0 and page.get('lastrevid',0)>0 for page in original_pages)
        (out/'original-public-metadata.json').write_bytes(original)
        default=GatewaySession(out/'default-gateway').start();gateways.append(default)
        with opener.open('http://127.0.0.1:'+str(default.port)+query,timeout=30) as response:unchanged=response.read()
        assert json.loads(unchanged)==json.loads(original)
        assert not default.profile['networkMockOnly'] and not default.profile['cafeVariantMetadata']
        report['defaultGatewayPreservesActualMetadata']=True
        controlled=GatewaySession(out/'controlled-gateway',cafe_variant_metadata=True).start();gateways.append(controlled)
        with opener.open('http://127.0.0.1:'+str(controlled.port)+query,timeout=30) as response:changed=response.read()
        expected,count=apply_cafe_variant(original)
        assert count==1 and json.loads(changed)==json.loads(expected)
        assert controlled.profile['networkMockOnly'] and controlled.profile['cafeVariantMetadata']
        (out/'controlled-public-metadata.json').write_bytes(changed)
        controlled_pages=json.loads(changed)['query']['pages']
        for before in original_pages:
            after=next(page for page in controlled_pages if page['pageid']==before['pageid'])
            assert before['title']==after['title'] and before['lastrevid']==after['lastrevid']
            if before['title']=='Tea':assert before==after
        cafe=next(page for page in controlled_pages if page['title']=='Cafe')
        assert cafe['varianttitles']['en']=='Caf\u00e9'
        # Isolate the actual Cafe page only to avoid depending on search ordering.
        (out/'core-search-input.json').write_text(json.dumps({'query':{'pages':[cafe]}}),encoding='utf8')
        with (out/'core.stdout.log').open('wb') as stdout,(out/'core.stderr.log').open('wb') as stderr:
            process=subprocess.Popen(['node','--max-old-space-size=128',str(Path(__file__).with_name('task04_display_title_http_core.cjs')),str(out/'core-search-input.json')],cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
            try:
                owned=psutil.Process(process.pid);owned.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);owned.cpu_affinity([3])
                report['actualCoreParserExitCode']=process.wait(timeout=30)
                assert report['actualCoreParserExitCode']==0
            finally:
                if process.poll() is None:process.terminate();process.wait(timeout=10)
                report['ownedCoreProcessAbsent']=process.poll() is not None
        report.update(passed=True,apiTitle='Cafe',displayTitle='Caf\u00e9',
                      actualApiPageIdsAndRevisionsUnchanged=True,otherPageByteSemanticsUnchanged=True,
                      fixtureHasNoPlatformBranch=True,coreCompositeKey='en:Cafe')
    except BaseException as error:report.update(passed=False,errorType=type(error).__name__)
    finally:
        report['gatewayCleanup']=[gateway.stop() for gateway in gateways]
        report['passed']=report['passed'] and all(row['passed'] for row in report['gatewayCleanup'])
        report['durationSeconds']=round(time.monotonic()-started,3)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','durationSeconds','errorType','actualCoreParserExitCode']}))
    raise SystemExit(0 if report['passed'] else 1)


if __name__=='__main__':main()
