"""Check both frozen member builds and absence of their host build processes."""
from pathlib import Path
import argparse,hashlib,json,psutil
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'kind':'two-version-members-frozen-build-release','sdkExecutionClaim':False,'devicePass':False,'completeTaskPass':False,'packageInstallAttempted':False,'processesTerminated':False,'candidates':[]}
roots=[]
try:
 for name in ['final','base']:
  project=ROOT/('work/elementx-modern-product-'+name+'-members-20261217-v1');roots.append(project.resolve());build=ROOT/('audits/elementx_modern_20261216/'+name+'-product-members-arkts-v1');record=json.loads((build/'report.json').read_text());assert record['passed']
  proof=ROOT/('audits/elementx_modern_20261216/'+name+'-members-candidate-native-runtime-v1/report.json');runtime=json.loads(proof.read_text());assert runtime['passed'] and all(row['hapSha256']==record['artifactSha256'] and row['allAllocatedSectionsAndProgramHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical'] for row in runtime['members'])
  source=project/'entry/src/main/cpp/matrix_members_modern.inc';report['candidates'].append({'role':name,'hapSha256':record['artifactSha256'],'buildReportSha256':hashlib.sha256((build/'report.json').read_bytes()).hexdigest(),'runtimeReportSha256':hashlib.sha256(proof.read_bytes()).hexdigest(),'memberSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'availableMiBBeforeBuild':record['availableMiBBeforeBuild'],'nodeConfiguredMiB':record['configuredNodeMaxOldSpaceMiB'],'javaConfiguredMiB':record['configuredJavaMaxHeapMiB'],'sourceFiles':record['sourceFiles']})
 assert len({row['memberSourceSha256'] for row in report['candidates']})==1
 relevant={'node.exe','java.exe','clang.exe','clang++.exe','g++.exe','cc1plus.exe','ld.exe','ld.lld.exe'};residual=[];denied=[]
 for process in psutil.process_iter(['pid','name']):
  if process.info['name'].lower() not in relevant:continue
  try:cwd=Path(process.cwd()).resolve();argv=process.cmdline()
  except psutil.NoSuchProcess:continue
  except psutil.AccessDenied:denied.append(process.pid);continue
  normalized=' '.join(argv).replace('\\','/').casefold()
  if any(cwd.is_relative_to(root) or str(root).replace('\\','/').casefold() in normalized for root in roots):residual.append({'pid':process.pid,'name':process.name()})
 report.update(ownedMatchingBuildProcesses=residual,uninspectableRelevantProcesses=denied,availableMiBAfterBuilds=psutil.virtual_memory().available//1048576)
 assert not residual and not denied;report['passed']=True
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
