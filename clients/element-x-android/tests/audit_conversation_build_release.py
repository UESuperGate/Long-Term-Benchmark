"""Verify frozen conversation builds and identify any remaining owned builders."""
from pathlib import Path
import hashlib,json,psutil
ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'audits/elementx_modern_20261216/conversation-two-version-build-release-v1'
OUT.mkdir(parents=True,exist_ok=False)
roots=[];report={'passed':False,'devicePass':False,'completeTaskPass':False,'packageInstallationAttempted':False,'processesTerminated':False,'candidates':[]}
try:
 for role,version in [('final','v2'),('base','v1')]:
  project=ROOT/('work/elementx-modern-product-'+role+'-conversation-20261217-v1');roots.append(project.resolve())
  build=ROOT/('audits/elementx_modern_20261216/'+role+'-product-conversation-arkts-'+version);record=json.loads((build/'report.json').read_text(encoding='utf8'));assert record['passed']
  proof=ROOT/('audits/elementx_modern_20261216/'+role+'-conversation-candidate-native-runtime-v1/report.json');runtime=json.loads(proof.read_text(encoding='utf8'))
  assert runtime['passed'] and all(row['hapSha256']==record['artifactSha256'] and row['allAllocatedSectionsAndProgramHeadersIdentical'] and row['dynamicSymbolsAndStringsIdentical'] for row in runtime['members'])
  observation=json.loads((ROOT/('audits/elementx_modern_20261216/conversation-build-batch-v2/'+role+'-resource-observation.json')).read_text(encoding='utf8'))
  assert any(row['childHvigor'] and row['explicitMaxOldSpace768Observed'] and row['cpuAffinity']==[2] for row in observation['processes'])
  report['candidates'].append({'role':role,'hapSha256':record['artifactSha256'],'sourceFiles':record['sourceFiles'],'buildReportSha256':hashlib.sha256((build/'report.json').read_bytes()).hexdigest(),'runtimeProofReportSha256':hashlib.sha256(proof.read_bytes()).hexdigest(),'actualChildHvigor768AndCpu2Observed':True,'typingSourceSha256':hashlib.sha256((project/'entry/src/main/cpp/matrix_typing_modern.inc').read_bytes()).hexdigest()})
 residual=[];denied=[]
 for process in psutil.process_iter(['pid','name']):
  if process.info['name'].lower() not in ['node.exe','java.exe','clang.exe','clang++.exe','g++.exe','cc1plus.exe','ld.exe','ld.lld.exe']:continue
  try:cwd=Path(process.cwd()).resolve();argv=process.cmdline()
  except psutil.NoSuchProcess:continue
  except psutil.AccessDenied:denied.append(process.pid);continue
  normalized=' '.join(argv).replace('\\','/').casefold()
  if any(cwd.is_relative_to(root) or str(root).replace('\\','/').casefold() in normalized for root in roots):residual.append({'pid':process.pid,'name':process.name()})
 report.update(ownedMatchingBuildProcesses=residual,uninspectableRelevantProcesses=denied,availableMiBAfterBuilds=psutil.virtual_memory().available//1048576)
 assert not residual and not denied;report['passed']=True
finally:
 (OUT/'runner.py').write_bytes(Path(__file__).read_bytes());(OUT/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
