"""Real MediaWiki session/token bridge preflight; ReadingLists remains a mock."""
import argparse
import http.cookiejar
import json
from pathlib import Path
import shutil
import urllib.parse
import urllib.request
from task04_readinglist_accounts import MediaWikiIdentity,ReadingListAccounts

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);args=p.parse_args()
out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_readinglist_accounts.py'),out/'account-source.py')
jar=http.cookiejar.CookieJar()
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(jar))
report={'passed':False,'nativeClientPassed':False,'readingListsMockOnly':True,'realMediaWikiAuthentication':False,
        'productionClientChanged':False,'mediaWikiConfigChanged':False,'checks':{}}
logged_in=False;old_cookie=None
def api(params):
    encoded=urllib.parse.urlencode({'format':'json','formatversion':2,**params}).encode()
    request=urllib.request.Request('http://127.0.0.1:18765/w/api.php',data=encoded,
        headers={'Host':'localhost','Content-Type':'application/x-www-form-urlencoded',
                 'User-Agent':'LTB-ReadingLists-Real-Authentication-Preflight/1.0'})
    with opener.open(request,timeout=30) as response:return json.load(response)
try:
    verifier=MediaWikiIdentity()
    assert verifier.owner('not-an-authenticated-cookie=x') is None
    report['checks']['unrelatedNonemptyCookieRejected']=True
    private=ROOT/'_sources/integration-services/private'
    username=(private/'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password=(private/'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    token=api({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
    result=api({'action':'clientlogin','username':username,'password':password,'logintoken':token,'loginreturnurl':'http://localhost/w/'})
    assert result.get('clientlogin',{}).get('status')=='PASS','Real MediaWiki login failed'
    logged_in=True
    user=api({'action':'query','meta':'userinfo'})['query']['userinfo']
    old_cookie='; '.join(cookie.name+'='+cookie.value for cookie in jar)
    owner=verifier.owner(old_cookie)
    assert owner==str(user['id']) and user['id']>0
    report['checks']['realCookieResolvesActualOwner']=True
    csrf=api({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
    assert verifier.csrf(old_cookie,csrf)
    assert not verifier.csrf(old_cookie,'arbitrary-nonempty-invalid-token')
    report['checks']['realCsrfValidatedRatherThanNonemptyOnly']=True
    accounts=ReadingListAccounts(out/'mock-state.json')
    path='/api/rest_v1/data/lists/'
    assert accounts.handle('POST',path+'setup',{'csrf_token':[csrf]}, {},old_cookie)[0]==200
    status,payload=accounts.handle('GET',path,{}, {},old_cookie)
    assert status==200 and len(payload['lists'])==1
    report['checks']['authenticatedReadingListsSetupUsesOwnerStore']=True
    before=(out/'mock-state.json').read_bytes()
    assert accounts.handle('POST',path,{'csrf_token':['invalid']},{'name':'Rejected'},old_cookie)[0]==400
    assert (out/'mock-state.json').read_bytes()==before
    report['checks']['badRealTokenCannotMutateMockState']=True
    report['realMediaWikiAuthentication']=True
    report['passed']=all(report['checks'].values())
except BaseException as error:
    # Exception detail can contain external response data; retain only its type.
    report['errorType']=type(error).__name__
finally:
    if logged_in:
        try:
            csrf=api({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
            api({'action':'logout','token':csrf})
            report['ownRealSessionLogoutVerified']=api({'action':'query','meta':'userinfo'})['query']['userinfo'].get('id',0)==0
            report['capturedOwnCookieRevoked']=verifier.owner(old_cookie) is None
        except BaseException as error:report['logoutErrorType']=type(error).__name__
        report['passed']=report['passed'] and report.get('ownRealSessionLogoutVerified',False) and report.get('capturedOwnCookieRevoked',False)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
