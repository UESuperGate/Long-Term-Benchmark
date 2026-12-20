"""Verify real private vendor POST/cookie/session lifecycle without content writes."""
import argparse
import http.cookiejar
import json
import re
import urllib.parse
import urllib.request
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser();parser.add_argument('--origin',required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
assert re.fullmatch(r'http://127\.0\.0\.1:\d+',args.origin) and not args.output.exists()
private=ROOT/'_sources/integration-services/private'
username=(private/'mediawiki-batchb-username.txt').read_text().strip()
password=(private/'mediawiki-batchb-password.txt').read_text().strip()
jar=http.cookiejar.CookieJar();opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(jar))
def call(parameters,post=False):
    encoded=urllib.parse.urlencode({'format':'json','formatversion':'2',**parameters});url=args.origin+'/w/api.php'
    request=urllib.request.Request(url if post else url+'?'+encoded,data=encoded.encode() if post else None,headers={'User-Agent':'LTB-private-vendor-session-probe/1.0','Content-Type':'application/x-www-form-urlencoded'})
    with opener.open(request,timeout=45) as response:return json.load(response)
report={'realVendor':True,'contentModified':False,'credentialOrCookieValuesStored':False,'loginPassed':False,'authenticatedUserMatchesPrivateFixture':False,'logoutVerified':False}
try:
    token=call({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
    result=call({'action':'clientlogin','username':username,'password':password,'logintoken':token,'loginreturnurl':'http://127.0.0.1:18765/w/'},True)
    report['loginStatus']=result.get('clientlogin',{}).get('status');report['loginPassed']=report['loginStatus']=='PASS'
    if report['loginPassed']:
        user=call({'action':'query','meta':'userinfo'})['query']['userinfo'];report['authenticatedUserMatchesPrivateFixture']=user.get('name')==username and 'anon' not in user
except Exception as error:report['errorType']=type(error).__name__
finally:
    if report['loginPassed']:
        try:
            csrf=call({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken'];call({'action':'logout','token':csrf},True)
            user=call({'action':'query','meta':'userinfo'})['query']['userinfo'];report['logoutVerified']='anon' in user or user.get('id')==0
        except Exception as error:report['logoutErrorType']=type(error).__name__
    jar.clear();report['passed']=all(report[key] for key in ['loginPassed','authenticatedUserMatchesPrivateFixture','logoutVerified'])
    args.output.write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
if not report['passed']:raise SystemExit(1)
