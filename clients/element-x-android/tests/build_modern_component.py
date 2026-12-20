"""Build one source-bound modern component under the canonical ArkTS lock."""
from pathlib import Path
import argparse,ctypes,hashlib,json,os,subprocess,sys,time,psutil
ROOT=Path(__file__).resolve().parents[3]
from freeze_component import freeze
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--min-free-mib',type=int,default=2560);p.add_argument('--delay-seconds',type=int,default=0);p.add_argument('--node-mib',type=int,default=768);p.add_argument('--java-mib',type=int,default=512);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve()
report={'passed':False,'kind':'modern-elementx-component-arkts-build','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'devicePass':False,'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
(out/'build-source.py').write_bytes(Path(__file__).read_bytes())
try:
 if os.name=='nt':
  from ctypes import wintypes
  kernel=ctypes.windll.kernel32;kernel.GetCurrentProcess.restype=wintypes.HANDLE;kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD];assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000)
 own_process=psutil.Process();allowed_processors=own_process.cpu_affinity();own_process.cpu_affinity([2 if 2 in allowed_processors else allowed_processors[-1]]);report['inheritedProcessorAffinity']=own_process.cpu_affinity()
 if a.delay_seconds:time.sleep(max(0,min(a.delay_seconds,60)))
 while psutil.virtual_memory().available//1048576<a.min_free_mib:
  print(json.dumps({'phase':'waiting-memory-before-build-lock','availableMiB':psutil.virtual_memory().available//1048576,'requiredMiB':a.min_free_mib}),flush=True);time.sleep(10)
 report['minimumAvailableMiB']=a.min_free_mib;report['availableMiBBeforeBuild']=psutil.virtual_memory().available//1048576
 # Set the candidate-local Hvigor limit: its launcher overrides NODE_OPTIONS.
 # No global SDK file is changed. This happens only in a new build invocation.
 configuration=project/'hvigor/hvigor-config.json5';configuration_value=json.loads(configuration.read_text(encoding='utf8'))
 configuration_value.setdefault('nodeOptions',{})['maxOldSpaceSize']=a.node_mib
 configuration_value.setdefault('execution',{})['parallel']=False
 configuration.write_text(json.dumps(configuration_value,indent=2)+'\n',encoding='utf8')
 report['candidateHvigorConfigSha256']=hashlib.sha256(configuration.read_bytes()).hexdigest()
 report['configuredNodeMaxOldSpaceMiB']=a.node_mib;report['configuredJavaMaxHeapMiB']=a.java_mib;report['parallelExecution']=False
 env=os.environ.copy();env['NODE_OPTIONS']='--max-old-space-size='+str(a.node_mib);env['JAVA_TOOL_OPTIONS']='-Xmx'+str(a.java_mib)+'m -XX:ActiveProcessorCount=1'
 with (out/'build.log').open('w',encoding='utf8') as stream:
  result=subprocess.run([sys.executable,str(ROOT/'scripts/build_runtime_arkts.py'),'--project',str(project),'--record-sources'],env=env,stdout=stream,stderr=subprocess.STDOUT)
 report['exitCode']=result.returncode
 if result.returncode==0:
  report['artifactSha256'],receipt=freeze(project,out);report['sourceFiles']=len(receipt['sources']);report['passed']=True
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
