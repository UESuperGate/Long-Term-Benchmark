"""Local HTTP account contract preflight; no installed client or native verdict."""
import argparse
import hashlib
import http.cookiejar
import json
from pathlib import Path
import shutil
import urllib.error
import urllib.parse
import urllib.request
from task04_gateway_host import GatewaySession

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);args=p.parse_args()
out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_gateway_host.py'),out/'gateway-host-source.py')
gateway=GatewaySession(out/'service',readinglists_contract='account-v1')
jar=http.cookiejar.CookieJar()
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(jar))
report={'passed':False,'nativeClientPassed':False,'networkMockOnly':True,'readingListsContract':'account-v1',
        'mediaWikiConfigOrExistingContentRewritten':False,'checks':{}}
logged_in=False
def request(path,method='GET',payload=None):
    body=None if payload is None else json.dumps(payload).encode()
    req=urllib.request.Request(origin+path,data=body,method=method,
        headers={'Host':'localhost','Content-Type':'application/json','User-Agent':'LTB-ReadingLists-Gateway-Preflight/1.0'})
    try:
        with opener.open(req,timeout=35) as r:return r.status,r.read(),r.headers
    except urllib.error.HTTPError as e:return e.code,e.read(),e.headers
def api(params):
    body=urllib.parse.urlencode({'format':'json','formatversion':2,**params}).encode()
    req=urllib.request.Request(origin+'/w/api.php',data=body,
        headers={'Host':'localhost','Content-Type':'application/x-www-form-urlencoded'})
    with opener.open(req,timeout=35) as r:return json.load(r)
try:
    gateway.start();origin='http://127.0.0.1:'+str(gateway.port)
    report['gatewayPort']=gateway.port
    assert gateway.profile['networkMockOnly'] and gateway.profile['readingListsSources']
    status,_,headers=request('/api/rest_v1/data/lists/')
    assert status==401 and headers['X-ReadingLists-Mock']=='account-v1'
    report['checks']['anonymousRestRejected']=True
    private=ROOT/'_sources/integration-services/private'
    token=api({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
    login=api({'action':'clientlogin','username':(private/'mediawiki-batchb-username.txt').read_text().strip(),
        'password':(private/'mediawiki-batchb-password.txt').read_text().strip(),'logintoken':token,'loginreturnurl':'http://localhost/w/'})
    assert login.get('clientlogin',{}).get('status')=='PASS'
    logged_in=True
    csrf=api({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
    query='?'+urllib.parse.urlencode({'csrf_token':csrf})
    assert request('/api/rest_v1/data/lists/setup','POST',{})[0]==400
    assert request('/api/rest_v1/data/lists/setup'+query,'POST',{})[0]==200
    status,raw,_=request('/api/rest_v1/data/lists/'+query,'POST',{'name':'People','description':'HTTP fixture'})
    assert status==200;list_id=json.loads(raw)['id']
    assert request('/api/rest_v1/data/lists/'+str(list_id)+query,'PUT',{'name':'People revised','description':'HTTP fixture'})[0]==200
    status,raw,_=request('/api/rest_v1/data/lists/'+str(list_id)+'/entries'+query,'POST',{'project':'https://en.wikipedia.org','title':'Ada_Lovelace'})
    assert status==200;entry_id=json.loads(raw)['id']
    status,raw,_=request('/api/rest_v1/data/lists/'+str(list_id)+'/entries')
    assert status==200 and any(row['id']==entry_id for row in json.loads(raw)['entries'])
    report['checks']['realSessionAndCsrfDrivePostPutAndIndependentReadback']=True
    assert request('/api/rest_v1/data/lists/'+str(list_id)+'/entries/'+str(entry_id)+query,'DELETE')[0]==200
    assert request('/api/rest_v1/data/lists/'+str(list_id)+query,'DELETE')[0]==200
    report['checks']['deleteUsesAuthenticatedSameContract']=True
    state=json.loads((out/'service/readinglists-state.json').read_text())
    assert len(state['owners'])==1 and all(owner.isdigit() for owner in state['owners'])
    report['checks']['persistentStateOwnedByActualAccount']=True
    report['passed']=all(report['checks'].values())
except BaseException as error:report['errorType']=type(error).__name__
finally:
    if logged_in:
        try:
            csrf=api({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
            api({'action':'logout','token':csrf})
            report['ownSessionLogoutVerified']=api({'action':'query','meta':'userinfo'})['query']['userinfo'].get('id',0)==0
            report['loggedOutRestDenied']=request('/api/rest_v1/data/lists/')[0]==401
        except BaseException as error:report['logoutErrorType']=type(error).__name__
        report['passed']=report['passed'] and report.get('ownSessionLogoutVerified',False) and report.get('loggedOutRestDenied',False)
    cleanup=gateway.stop();report['gatewayCleanup']=cleanup
    report['passed']=report['passed'] and cleanup['passed']
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
