"""Build two new conversation candidates without changing frozen member evidence."""
from pathlib import Path
import hashlib,json,os,psutil,subprocess,sys
ROOT=Path(__file__).resolve().parents[3]
TESTS=Path(__file__).resolve().parent
OUT=ROOT/'audits/elementx_modern_20261216/conversation-build-batch-v2'
OUT.mkdir(parents=True,exist_ok=False)
own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
report={'passed':False,'devicePass':False,'completeTaskPass':False,'packageInstallationAttempted':False,'versions':[]}
def run(script,args,destination):
 with destination.open('w',encoding='utf8') as stream:
  result=subprocess.run([sys.executable,str(TESTS/script),*map(str,args)],cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT)
 assert result.returncode==0,(script,result.returncode)
try:
 assert psutil.virtual_memory().available//1048576>=2816
 # Pin and archive the exact current ABI checks before any native build.
 for role,version in [('final','26.08.19'),('base','26.05.6')]:
  run('modern_adapter_contract.py',['--sdk-version',version],OUT/(role+'-signature.json'))
  value=json.loads((OUT/(role+'-signature.json')).read_text(encoding='utf8'));assert value['passed']
  report['versions'].append({'role':role,'sdkVersion':version,'explicitCalls':value['explicitCalls'],'asyncCalls':value['asyncCalls']})
 run('audit_modern_profile_route.py',['--evidence',OUT/'route-preflight'],OUT/'route.log')
 for role,version,sdk_report in [('final','26.08.19','matrix-sdk-260819-x86-20261216-v3'),('base','26.05.6','matrix-sdk-26056-x86-20261216-v6')]:
  assert psutil.virtual_memory().available//1048576>=2048
  project=ROOT/('work/elementx-modern-product-'+role+'-conversation-20261217-v1')
  native=ROOT/('audits/elementx_modern_20261216/'+role+'-product-conversation-native-prepare-v1')
  if project.exists():
   assert role=='final' and json.loads((native/'report.json').read_text(encoding='utf8'))['passed']
   assert not (project/'.benchmark-build-receipt.json').exists(), 'Never resume a frozen candidate'
  else:
   run('prepare_product_link_candidate.py',['--source-project',ROOT/('work/elementx-modern-product-'+role+'-members-20261217-v1'),'--project',project,'--build-report',ROOT/('audits/native_dependency_migration_20261210/'+sdk_report+'/report.json'),'--evidence',native],OUT/(role+'-prepare.log'))
  assert psutil.virtual_memory().available//1048576>=2816
  build=ROOT/('audits/elementx_modern_20261216/'+role+'-product-conversation-arkts-'+('v2' if role=='final' else 'v1'))
  run('build_modern_component.py',['--project',project,'--evidence',build,'--min-free-mib','2816','--node-mib','768','--java-mib','512'],OUT/(role+'-build.log'))
  value=json.loads((build/'report.json').read_text(encoding='utf8'));assert value['passed']
  row=next(row for row in report['versions'] if row['role']==role)
  row.update(project=str(project),hapSha256=value['artifactSha256'],sourceFiles=value['sourceFiles'],availableMiBBeforeBuild=value['availableMiBBeforeBuild'])
 report['passed']=True
except BaseException as error:
 report['errorType']=type(error).__name__;report['errorSummary']=str(error)
finally:
 (OUT/'runner.py').write_bytes(Path(__file__).read_bytes())
 (OUT/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
 print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
