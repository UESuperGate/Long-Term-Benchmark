"""Execute the product's actual pure ArkTS URL predicates on the JS host."""
from pathlib import Path
import argparse,hashlib,json,re,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/harmony/entry/src/main/ets/platform/HomeserverAddress.ets'
text=source.read_text(encoding='utf8');shutil.copy2(source,out/source.name)
javascript=text.replace('export function','function').replace(':string', '').replace(':boolean','')
cases=[
 ('isPermittedHomeserver','https://matrix.org',True),
 ('isPermittedHomeserver','https://example.org:8448',True),
 ('isPermittedHomeserver','https://user@example.org',False),
 ('isPermittedHomeserver','http://127.0.0.1:18788',True),
 ('isPermittedHomeserver','http://127.0.0.1:1',True),
 ('isPermittedHomeserver','http://127.0.0.1:65535',True),
 ('isPermittedHomeserver','http://127.0.0.1:0',False),
 ('isPermittedHomeserver','http://127.0.0.1:65536',False),
 ('isPermittedHomeserver','http://127.0.0.1:18788/a',False),
 ('isPermittedHomeserver','http://localhost:18788',False),
 ('isPermittedHomeserver','http://127.0.0.1.evil:18788',False),
 ('isPermittedHomeserver','http://user@127.0.0.1:18788',False),
 ('isLoopbackBrowserAddress','http://127.0.0.1:18788/oauth/authorize?state=public-fixture',True),
 ('isLoopbackBrowserAddress','http://127.0.0.1:80/a',True),
 ('isLoopbackBrowserAddress','http://127.0.0.1:18788',False),
 ('isLoopbackBrowserAddress','http://127.0.0.1:18788/a#fragment',False),
 ('isLoopbackBrowserAddress','http://127.0.0.1:18788/a\n',False),
 ('isLoopbackBrowserAddress','http://127.0.0.1:18788@evil/a',False),
 ('isLoopbackBrowserAddress','http://127.0.0.1:0/a',False),
 ('isLoopbackBrowserAddress','http://localhost:18788/a',False),
 ('isLoopbackBrowserAddress','file:///oauth/authorize',False),
]
for name,value,expected in cases:
 javascript+='\nif('+name+'('+json.dumps(value)+')!=='+str(expected).lower()+')throw new Error('+json.dumps(name+' boundary failed')+');'
program=out/'policy-test.js';program.write_text(javascript,encoding='utf8')
node=shutil.which('node');assert node
subprocess.run([node,'--max-old-space-size=32',str(program)],check=True)
report={'passed':True,'kind':'actual-product-arkts-loopback-policy','checks':len(cases),'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'certificateVerifierDisabled':False,'devicePass':False,'completeTaskPass':False}
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
