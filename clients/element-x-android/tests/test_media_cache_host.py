"""Bounded single-CPU host execution of the actual MediaCache source."""
from pathlib import Path
import argparse,hashlib,json,psutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/harmony/entry/src/main/ets/platform/MediaCache.ts';runner=Path(__file__).with_name('media_cache_host.cjs');(out/'MediaCache.ts').write_bytes(source.read_bytes());(out/'runner.cjs').write_bytes(runner.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'syntheticPlatform':True,'sdkPass':False,'devicePass':False,'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);report['availableMiBBeforeHost']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeHost']>=2048
 with (out/'host.log').open('w',encoding='utf8') as stream:result=subprocess.run(['C:/Program Files/Huawei/DevEco Studio/tools/node/node.exe','--max-old-space-size=128',str(runner),str(source),str(out)],cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT)
 report['exitCode']=result.returncode
 if (out/'result.json').exists():report.update(json.loads((out/'result.json').read_text(encoding='utf8')))
 assert result.returncode==0 and report['passed']
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
