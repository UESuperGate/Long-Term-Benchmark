"""Anonymous vendor health probes; never persist token/cookie response values."""
import argparse
import json
import time
import urllib.error
import urllib.parse
import urllib.request
import re
from pathlib import Path

parser=argparse.ArgumentParser();parser.add_argument('--fixture',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);parser.add_argument('--origin',default='http://127.0.0.1:18765');args=parser.parse_args()
assert re.fullmatch(r'http://127\.0\.0\.1:\d+',args.origin)
assert not args.output.exists()
title=json.loads(args.fixture.read_text(encoding='utf8'))['title']
common={'action':'query','converttitles':'','prop':'description|pageimages|coordinates|info','piprop':'thumbnail','pilicense':'any','pithumbsize':'330','inprop':'varianttitles|displaytitle'}
queries=[('siteinfo',{'action':'query','meta':'siteinfo','siprop':'general'}),
         ('exact_prefix',{**common,'redirects':'','generator':'prefixsearch','gpsnamespace':'0','gpssearch':title,'gpslimit':'20','gpsoffset':'0'}),
         ('exact_fulltext',{**common,'generator':'search','gsrnamespace':'0','gsrwhat':'text','gsrinfo':'','gsrprop':'redirecttitle','gsrsearch':title,'gsrlimit':'20','gsroffset':'0'}),
         ('login_token',{'action':'query','meta':'tokens','type':'login'})]
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
probes=[]
for name,query in queries:
    parameters=urllib.parse.urlencode({'format':'json','formatversion':'2','errorformat':'html','errorsuselocal':'1','variant':'en',**query})
    started=time.monotonic();row={'name':name,'passed':False}
    try:
        request=urllib.request.Request(args.origin+'/w/api.php?'+parameters,headers={'User-Agent':'LTB-MediaWiki-Anonymous-Health/1.0'})
        with opener.open(request,timeout=45) as response:status=response.status;data=json.load(response)
        row['status']=status
        if name=='siteinfo':row['passed']=status==200 and bool(data.get('query',{}).get('general'))
        elif name=='login_token':row['passed']=status==200 and bool(data.get('query',{}).get('tokens',{}).get('logintoken'))
        else:
            pages=data.get('query',{}).get('pages',[]);row['fixturePresent']=any(page.get('title')==title for page in pages);row['passed']=status==200 and row['fixturePresent']
        row['apiErrorCode']=data.get('error',{}).get('code')
    except Exception as error:row.update({'status':getattr(error,'code',None),'errorType':type(error).__name__})
    row['seconds']=round(time.monotonic()-started,3);probes.append(row)
report={'readOnly':True,'tokenOrCookieValuesStored':False,'clientStateInjected':False,'probes':probes,'passed':all(row['passed'] for row in probes)}
args.output.write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps(report))
if not report['passed']:raise SystemExit(1)
