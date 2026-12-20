"""Prepare a normal-permission external peer; never mutate a frozen subject."""
from pathlib import Path
import argparse,hashlib,json,shutil,subprocess,sys
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--source-project',type=Path,required=True);p.add_argument('--project',type=Path,required=True);p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
source=a.source_project.resolve();project=a.project.resolve();out=a.evidence.resolve()
assert source.is_relative_to(ROOT/'work') and project.is_relative_to(ROOT/'work') and not project.exists()
out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'devicePass':False,'completeTaskPass':False,'agentResult':False,'kind':'normal-permission-real-sdk-external-peer-preparation'}
try:
 shutil.copytree(source,project,ignore=shutil.ignore_patterns('build','.hvigor','node_modules','.benchmark-build-receipt.json'))
 cmd=[sys.executable,str(ROOT/'clients/element-x-android/prepare_harmony.py'),'--build-report',str(a.build_report.resolve()),'--project',str(project),'--evidence',str(out/'native'),'--qr-codec-report',str(ROOT/'audits/elementx_modern_20261216/qr-binary-codec-x86-build-v2/report.json'),'--refresh-shared-ui','--root-certificate',str(ROOT/'work/elementx-oauth-rooms18886-runtime-private/revocation-tls/root.pem'),'--root-origin','http://127.0.0.1:18886','--allow-loopback-root-binding']
 with (out/'prepare.log').open('w',encoding='utf8') as stream:
  result=subprocess.run(cmd,stdout=stream,stderr=subprocess.STDOUT)
 assert result.returncode==0,'Actual peer native compilation failed'
 bundle='io.element.x.harmony.modern.externalpeer'
 app=project/'AppScope/app.json5';data=json.loads(app.read_text());data['app']['bundleName']=bundle;app.write_text(json.dumps(data,indent=2)+'\n',encoding='utf8')
 module=project/'entry/src/main/module.json5';data=json.loads(module.read_text());data['module']['requestPermissions']=[{'name':'ohos.permission.INTERNET'}];data['module']['abilities'][0]['skills']=data['module']['abilities'][0]['skills'][:1];module.write_text(json.dumps(data,indent=2)+'\n',encoding='utf8')
 template=ROOT/'clients/element-x-android/tests/fixtures/ExternalSdkPeer.ets';shutil.copy2(template,project/'entry/src/main/ets/pages/Index.ets')
 report.update(passed=True,bundle=bundle,peerSourceSha256=hashlib.sha256(template.read_bytes()).hexdigest(),sdkArtifactSha256=json.loads(a.build_report.read_text())['artifact']['sha256'],permissions=['ohos.permission.INTERNET'])
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
