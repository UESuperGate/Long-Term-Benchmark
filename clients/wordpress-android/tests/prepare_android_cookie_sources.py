"""Archive complete pinned Android cookie sources; no build, device or product edit."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import urllib.request

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
out=args.output.resolve()
assert out.parent==ROOT/'_sources' and out.name.startswith('wordpress-parallel-cookie-')
out.mkdir(exist_ok=False)
base='https://android.googlesource.com/platform/libcore/+'
tag='refs/tags/android-17.0.0_r1'
report={'prepared':False,'built':False,'nativePassed':False,'agentResult':False,'files':[],
        'boundary':'Complete original Android cookie dependency sources for future source conversion, anchored separately to existing real Android reference vectors. No inferred CookieJar parity or canonical product change.'}
try:
    with urllib.request.urlopen(base+'/'+tag+'?format=JSON',timeout=30) as response:
        revision=json.loads(response.read().decode().split('\n',1)[1])
    (out/'revision.json').write_text(json.dumps(revision,indent=2)+'\n',encoding='utf-8')
    commit=revision['commit'];report['commit']=commit
    report['tag']=tag
    paths=['ojluni/src/main/java/java/net/'+name+'.java' for name in ('HttpCookie','CookieManager','CookiePolicy','CookieStore','InMemoryCookieStore')]
    paths+=['luni/src/main/java/libcore/net/http/HttpDate.java']
    for name in paths:
        url=base+'/'+commit+'/'+name+'?format=TEXT'
        with urllib.request.urlopen(url,timeout=30) as response:
            raw=base64.b64decode(response.read(),validate=False)
        assert b'Copyright' in raw and b'package ' in raw
        target=out/name;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
        report['files'].append({'path':name,'url':url,'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw)})
    report['prepared']=True
except BaseException as error:
    report['error']=str(error)
    raise
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'prepared':report['prepared'],'files':len(report['files']),'commit':report.get('commit')}))
