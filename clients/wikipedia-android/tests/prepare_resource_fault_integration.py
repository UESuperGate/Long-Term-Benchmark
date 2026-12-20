"""Isolate transport routing; leave queue, lifecycle, clock and WorkScheduler intact."""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser();parser.add_argument('--output',type=Path,required=True);parser.add_argument('--bundle',required=True);parser.add_argument('--port',type=int,required=True)
parser.add_argument('--profile',choices=['first_version','task04_final'],default='task04_final');args=parser.parse_args()
assert 1024<args.port<65536
subprocess.run([sys.executable,str(Path(__file__).with_name('prepare_local_integration.py')),'--output',str(args.output),'--bundle',args.bundle,'--public-service','--profile',args.profile],check=True,cwd=ROOT)
project=args.output.resolve();target=project/'entry/src/main/ets/core/ResourceTransportOriginConfig.ts';raw=target.read_bytes();text=raw.decode('utf8')
changes=[]
for old,new in [("export const RESOURCE_TRANSPORT_ORIGIN_OVERRIDE:string='';",f"export const RESOURCE_TRANSPORT_ORIGIN_OVERRIDE:string='http://127.0.0.1:{args.port}';")]:
    assert text.count(old)==1,(old,text.count(old));text=text.replace(old,new);changes.append({'old':old,'new':new})
target.write_text(text,encoding='utf8')
binding=json.loads((project/'integration-source-binding.json').read_text())
binding.update({'networkMockOnly':True,'mockPassOnly':True,'productionCodeIdentical':False,'fixtureArticleConstructed':True,'resourceBytesCapturedFromRealWikimedia':True,'queueClockSchedulerUnmodified':True})
binding['changes'].append({'file':target.relative_to(project).as_posix(),'kind':'HTTP-transport-boundary-routing-only','before':hashlib.sha256(raw).hexdigest(),'after':hashlib.sha256(target.read_bytes()).hexdigest(),'replacements':changes})
(project/'integration-source-binding.json').write_text(json.dumps(binding,indent=2),encoding='utf8')
print(json.dumps({'project':str(project),'networkMockOnly':True,'queueClockSchedulerUnmodified':True}))
