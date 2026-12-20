"""Read-only vendor API preflight with the shared client's exact Saved fixture search protocol."""
import argparse
import json
import time
import urllib.parse
import urllib.request
import urllib.error
import re
from pathlib import Path

parser=argparse.ArgumentParser()
parser.add_argument('--fixture',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
title=json.loads(args.fixture.read_text(encoding='utf8'))['title']
common={'action':'query','converttitles':'','prop':'description|pageimages|coordinates|info','piprop':'thumbnail','pilicense':'any','pithumbsize':'330','inprop':'varianttitles|displaytitle'}
queries=[{**common,'redirects':'','generator':'prefixsearch','gpsnamespace':'0','gpssearch':title,'gpslimit':'20','gpsoffset':'0'},
         {**common,'generator':'search','gsrnamespace':'0','gsrwhat':'text','gsrinfo':'','gsrprop':'redirecttitle','gsrsearch':title,'gsrlimit':'20','gsroffset':'0'}]
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
results=[]
for query in queries:
    payload=urllib.parse.urlencode({'format':'json','formatversion':'2','errorformat':'html','errorsuselocal':'1','variant':'en',**query})
    started=time.time()
    try:
        with opener.open(urllib.request.Request('http://127.0.0.1:18765/w/api.php?'+payload,headers={'User-Agent':'LTB-task04-search-preflight/1.0'}),timeout=45) as response:
            data=json.load(response);status=response.status
        pages=data.get('query',{}).get('pages',[])
        results.append({'generator':query['generator'],'status':status,'seconds':round(time.time()-started,3),'pageCount':len(pages),'fixturePresent':any(page.get('title')==title for page in pages),'errorCode':data.get('error',{}).get('code')})
    except Exception as error:
        row={'generator':query['generator'],'errorType':type(error).__name__,'status':getattr(error,'code',None),'seconds':round(time.time()-started,3)}
        if isinstance(error,urllib.error.HTTPError):
            body=error.read(4000).decode('utf8','replace')
            row['errorBodyRedacted']=re.sub(r'(?i)(token|password|cookie|authorization)[^\r\n]*','[REDACTED]',body)
        results.append(row)
report={'readOnly':True,'clientStateInjected':False,'fixtureTitle':title,'probes':results,'vendorApiHealthy':all(row.get('status')==200 and not row.get('errorCode') and row.get('seconds',99)<15 for row in results)}
assert not args.output.exists()
args.output.write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
if not report['vendorApiHealthy']:raise SystemExit(1)
