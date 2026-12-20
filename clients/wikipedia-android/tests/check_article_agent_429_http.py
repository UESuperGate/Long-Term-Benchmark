"""Pure HTTP fixture preflight; does not execute the client or its Retry UI."""
import hashlib
import json
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT=Path(__file__).resolve().parents[3]
out=ROOT/'audits/wikipedia_full_migration_20261210/article-agent-controlled429-http-preflight-20261217-v1'
out.mkdir(exist_ok=False)
script=Path(__file__).with_name('article_agent_graph_service.py')
for path in [Path(__file__),script,Path(__file__).with_name('exclusive_http_server.py')]:shutil.copy2(path,out/path.name)
report={'passed':False,'scope':'external_http_fixture_only','nativeExecuted':False,'userRetryExecuted':False,'queueOrSdkCallbackInjected':False}
child=None;port=None;started=time.monotonic()
try:
    with (out/'service.stdout.log').open('wb') as stdout,(out/'service.stderr.log').open('wb') as stderr:
        child=subprocess.Popen([sys.executable,str(script),'--evidence',str(out/'service'),'--render-probe','--controlled-429-user-retry'],cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(100):
        assert child.poll() is None
        if (out/'service/service.json').exists():break
        time.sleep(.03)
    profile=json.loads((out/'service/service.json').read_text());port=profile['port'];assert profile['exclusiveBind']
    fixture=json.loads((out/'service/fixture.json').read_text());assert fixture['resourceCount']==43 and len(fixture['initialRoots'])==3
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    url='http://127.0.0.1:'+str(port)+'/fetch?url='+urllib.parse.quote(fixture['controlled429Url'],safe='')
    for _ in range(2):
        try:opener.open(url,timeout=5);raise AssertionError('Expected real HTTP429')
        except urllib.error.HTTPError as error:assert error.code==429;error.read()
    report['repeatRealHttp429UntilExternalRestoration']=True
    # Changes only this external fixture's response. No app file or clock is touched.
    (out/'service/429-resource-restored.json').write_text(json.dumps({'externalResourceRestoredOnly':True}))
    with opener.open(url,timeout=5) as response:data=response.read();assert response.status==200
    row=next(item for item in fixture['resources'] if item['url']==fixture['controlled429Url'])
    assert hashlib.sha256(data).hexdigest()==row['sha256'] and len(data)==row['bytes']
    report['restoredExactOriginalNestedCssBytes']=True
    logs=[json.loads(line) for line in (out/'service/requests.jsonl').read_text().splitlines()]
    assert len([line for line in logs if line['phase']=='controlled-resource-429'])==2
    report['passed']=True
except Exception as error:
    report['error']=str(error)
finally:
    if child is not None:
        if child.poll() is None:child.terminate()
        try:child.wait(timeout=10)
        except subprocess.TimeoutExpired:child.kill();child.wait(timeout=5)
        report['ownServiceProcessAbsent']=child.poll() is not None
    if port:
        with socket.socket() as probe:report['ownListenerAbsent']=probe.connect_ex(('127.0.0.1',port))!=0
    report['elapsedSeconds']=round(time.monotonic()-started,3)
    report['passed']=report['passed'] and report.get('ownServiceProcessAbsent',False) and report.get('ownListenerAbsent',False)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
