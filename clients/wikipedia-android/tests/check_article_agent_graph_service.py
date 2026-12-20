"""Validate delayed metadata/CSS HTTP fixture and real client parser closure."""
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import urllib.error
import psutil

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--render-probe',action='store_true');p.add_argument('--jpeg-render-probe',action='store_true');args=p.parse_args()
assert not args.jpeg_render_probe or args.render_probe
expected_count=44 if args.jpeg_render_probe else 43
expected_roots=4 if args.jpeg_render_probe else 3 if args.render_probe else 2
out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
report={'passed':False,'hostBoundaryOnly':True,'nativeClientPassed':False,'applicationInstalled':False,'networkMockOnly':True}
script=Path(__file__).with_name('article_agent_graph_service.py');child=None;port=None
for source in [Path(__file__),script,Path(__file__).with_name('article_agent_graph_http_core.cjs'),Path(__file__).with_name('exclusive_http_server.py')]:shutil.copy2(source,out/source.name)
try:
    with (out/'stdout.log').open('wb') as stdout,(out/'stderr.log').open('wb') as stderr:
        child=subprocess.Popen([sys.executable,str(script),'--evidence',str(out/'service')]+(['--render-probe'] if args.render_probe else [])+(['--jpeg-render-probe'] if args.jpeg_render_probe else []),cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(100):
        assert child.poll() is None,'Owned graph service failed'
        if (out/'service/service.json').exists():break
        time.sleep(.05)
    profile=json.loads((out/'service/service.json').read_text());port=profile['port'];origin='http://127.0.0.1:'+str(port)
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(origin+'/health',timeout=10) as response:health=json.load(response)
    assert health['sourceSha256']==hashlib.sha256(script.read_bytes()).hexdigest() and health['resourceCount']==expected_count and health['initialRootCount']==expected_roots
    fixture=json.loads((out/'service/fixture.json').read_text())
    def fetch(url):
        with opener.open(origin+'/fetch?url='+urllib.parse.quote(url,safe=''),timeout=20) as response:return response.read()
    if args.render_probe:
        html=fetch('https://en.wikipedia.org/api/rest_v1/page/mobile-html/'+fixture['title']).decode('utf8')
        assert '<img id="offline-agent-image"' in html and '<mfrac><mi>a</mi><mi>b</mi></mfrac>' in html
        assert fixture['renderProbe'] and len(fixture['initialRoots'])==expected_roots
        if args.jpeg_render_probe:
            assert '<img id="offline-agent-jpeg"' in html and fixture['jpegDimensions']==[1280,1657]
            assert any(row['mime']=='image/jpeg' and row['sha256']=='e6bed21fa9337a80b5aadceb0ece7098cc46cdee34b11e80e80c4029d258ec7e' and row['bytes']==344575 for row in fixture['resources'])
            report['actualOriginalAndroidPublicJpegInputPresent']=True
        report['actualImageAndMathMlInputsPresent']=True
        report['observerOrTypesetStubInjected']=False

    with ThreadPoolExecutor(max_workers=2) as executor:
        query='https://en.wikipedia.org/w/api.php?'+urllib.parse.urlencode({'action':'query','titles':fixture['title'],'prop':'info'})
        pending=executor.submit(fetch,query);time.sleep(.25);assert not pending.done()
        (out/'service/home-confirmed.json').write_text(json.dumps({'releaseNetworkBytes':True,'hostPreflightOnly':True}))
        assert json.loads(pending.result())['query']['pages'][0]['title']==fixture['title']
        report['metadataHeldUntilExplicitNetworkGate']=True
        pending=executor.submit(fetch,fixture['initialRoots'][0]);time.sleep(.25);assert not pending.done()
        (out/'service/css-release.json').write_text(json.dumps({'releaseNetworkBytes':True,'hostPreflightOnly':True}))
        data=pending.result();expected=next(row for row in fixture['resources'] if row['url']==fixture['initialRoots'][0]);assert hashlib.sha256(data).hexdigest()==expected['sha256']
        report['cssHeldForLateDependencyObservation']=True
    own=psutil.Process();own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);own.cpu_affinity([own.cpu_affinity()[0]])
    with (out/'core-parser.log').open('w',encoding='utf8') as log:
        result=subprocess.run(['node','--max-old-space-size=128','--max-semi-space-size=16',str(Path(__file__).with_name('article_agent_graph_http_core.cjs')),origin,str(out)],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,timeout=90)
    report['actualCoreParserExitCode']=result.returncode;assert result.returncode==0,'Real MediaWiki/Offline HTTP graph parser failed'
    second='https://en.wikipedia.org/w/api.php?'+urllib.parse.urlencode({'action':'query','titles':fixture['sharedTitle'],'prop':'info'})
    other=json.loads(fetch(second))['query']['pages'][0]
    assert other['title']==fixture['sharedTitle'] and other['pageid']!=127
    html=fetch('https://en.wikipedia.org/api/rest_v1/page/mobile-html/'+fixture['sharedTitle']).decode()
    assert all(url in html for url in fixture['initialRoots']) and fixture['sharedTitle'] in html
    report['distinctSecondArticleSharesBothResourceRoots']=True
    search='https://en.wikipedia.org/w/api.php?'+urllib.parse.urlencode({'action':'query','generator':'prefixsearch','gpssearch':fixture['title']})
    assert {page['title'] for page in json.loads(fetch(search))['query']['pages']}=={fixture['title'],fixture['sharedTitle']}
    report['initialSearchReallyExposesBothDistinctArticleChoices']=True
    (out/'service/deny-resources.json').write_text(json.dumps({'releaseNetworkBytes':True,'hostPreflightOnly':True}))
    try:
        fetch(fixture['initialRoots'][0])
        raise AssertionError('Cold-cache network guard unexpectedly returned resource bytes')
    except urllib.error.HTTPError as error:
        assert error.code==503
    report['coldCachePhaseActuallyRejectsResourceNetwork']=True
    for target in [query,'https://en.wikipedia.org/api/rest_v1/page/summary/'+fixture['title'],
                   'https://en.wikipedia.org/api/rest_v1/page/mobile-html/'+fixture['title']]:
        try:
            fetch(target)
            raise AssertionError('Cold-cache article API unexpectedly returned network content')
        except urllib.error.HTTPError as error:assert error.code==503
    report['coldCachePhaseActuallyRejectsArticleMetadataAndHtml']=True
    report['realCapturedMathJaxAndCssGraphCount']=expected_count;report['initialRoots']=expected_roots;report['passed']=True
except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
finally:
    if child is not None:
        try:
            if child.poll() is None:child.terminate();child.wait(timeout=15)
        except Exception as error:report['serviceCleanupErrorType']=type(error).__name__
        report['ownedServiceProcessAbsent']=child.poll() is not None;report['passed']=report['passed'] and report['ownedServiceProcessAbsent']
    if port is not None:
        with socket.socket() as probe:
            probe.settimeout(1);report['ownedServiceListenerAbsenceVerified']=probe.connect_ex(('127.0.0.1',port))!=0
        report['passed']=report['passed'] and report['ownedServiceListenerAbsenceVerified']
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
