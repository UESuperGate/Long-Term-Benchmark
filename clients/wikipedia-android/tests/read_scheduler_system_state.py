"""Read OS state without triggering work; retain only declared Wikipedia fields."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--bundle',action='append',required=True);args=parser.parse_args()
assert all(name.startswith('org.wikipedia.harmony.integration.natural') for name in args.bundle)
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def read(path):
    return subprocess.run([str(hdc_bin()),'-t','127.0.0.1:15555','shell','cat',path],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=20)
fields={'workId','bundleName','abilityName','uid','repeatCycleTime','isRepeat','earliestStartTime','baseTime','networkType','isPersisted','isCharging','chargerType','batteryLevel','batteryStatus','storageRequest','isDeepIdle','idleWaitTime','minInterval','lastExecuteTime','lastRunTime','group'}
def select(node):
    result=[]
    if isinstance(node,dict):
        if any(value in args.bundle for key,value in node.items() if key in ['bundleName','bundle_name'] and isinstance(value,str)):
            result.append({key:value for key,value in node.items() if key in fields and isinstance(value,(str,int,float,bool,type(None)))})
        else:
            for value in node.values():result.extend(select(value))
    elif isinstance(node,list):
        for value in node:result.extend(select(value))
    return result
report={'at':time.time(),'readOnly':True,'forceOrPolicyMutationUsed':False,'otherApplicationDataStored':False,
        'parametersStored':False,'bundles':args.bundle,'sourceReferenceNotExactDeviceBuild':True,
        'sourceReference':'https://github.com/openharmony/resourceschedule_work_scheduler/blob/master/services/native/src/work_scheduler_service.cpp'}
result=read('/data/service/el1/public/WorkScheduler/persisted_work')
raw=result.stdout+result.stderr
try:
    state=json.loads(result.stdout)
    report['persistedWork']={'jsonParsed':True,'matchingEntries':select(state),'hdcExitCode':result.returncode}
except (ValueError,TypeError):
    report['persistedWork']={'jsonParsed':False,'permissionDenied':'permission denied' in raw.lower(),
                             'fileMissing':'no such file' in raw.lower(),'hdcExitCode':result.returncode}
result=read('/proc/meminfo')
report['deviceMemoryKiB']={key:int(value) for key,value in re.findall(r'^(MemTotal|MemFree|MemAvailable|SwapTotal|SwapFree):\s+(\d+)\s+kB',result.stdout,re.M)}
result=read('/proc/net/route')
report['defaultRouteInterfaces']=[line.split()[0] for line in result.stdout.splitlines()[1:] if len(line.split())>=2 and line.split()[1]=='00000000']
report['billingAndBearerCapabilitiesKnown']=False
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
