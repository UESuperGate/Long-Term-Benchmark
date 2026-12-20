"""Read-only isolate native search headers from simultaneous vendor CGI requests."""
import argparse
import concurrent.futures
import json
import time
import urllib.parse
import urllib.request
from pathlib import Path

parser=argparse.ArgumentParser();parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
assert not args.output.exists()
query=urllib.parse.urlencode({'format':'json','formatversion':'2','errorformat':'html','errorsuselocal':'1','variant':'en','action':'query','converttitles':'','prop':'description|pageimages|coordinates|info','piprop':'thumbnail','pilicense':'any','pithumbsize':'330','inprop':'varianttitles|displaytitle','redirects':'','generator':'prefixsearch','gpsnamespace':'0','gpssearch':'Task04Smoke1797414187','gpslimit':'20','gpsoffset':'0'})
def probe(index):
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));started=time.monotonic()
    row={'index':index,'passed':False}
    try:
        request=urllib.request.Request('http://127.0.0.1:18765/w/api.php?'+query,headers={'User-Agent':'WikipediaHarmonyBaseline/0.2 (Long-Term-Benchmark; source r/50566)','Accept':'application/json','Content-Type':'application/x-www-form-urlencoded; charset=UTF-8'})
        with opener.open(request,timeout=45) as response:data=json.load(response);row['status']=response.status
        row['passed']=row['status']==200 and any(page['title']=='Task04Smoke1797414187' for page in data.get('query',{}).get('pages',[]))
    except Exception as error:row.update({'status':getattr(error,'code',None),'errorType':type(error).__name__})
    row['seconds']=round(time.monotonic()-started,3)
    return row
single=probe('single-native-headers')
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
    parallel=list(executor.map(probe,[1,2]))
report={'readOnly':True,'clientOrClockChanged':False,'single':single,'simultaneousPair':parallel}
args.output.write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps(report))
