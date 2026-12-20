"""Prepare a new source-bound product without changing a frozen workspace."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess,sys,time
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--source-project',type=Path,required=True);p.add_argument('--project',type=Path,required=True);p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--minimum-mib',type=int,default=2048);a=p.parse_args()
source=a.source_project.resolve();project=a.project.resolve();out=a.evidence.resolve();assert source.is_relative_to(ROOT/'work') and project.is_relative_to(ROOT/'work') and not project.exists();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'kind':'modern-full-product-native-candidate','devicePass':False,'completeTaskPass':False,'agentResult':False}
try:
 own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 while psutil.virtual_memory().available//1048576<a.minimum_mib:time.sleep(10)
 report['availableMiBBeforePrepare']=psutil.virtual_memory().available//1048576;report['processorAffinity']=own.cpu_affinity()
 shutil.copytree(source,project,ignore=shutil.ignore_patterns('build','.hvigor','node_modules','.benchmark-build-receipt.json'))
 cmd=[sys.executable,str(ROOT/'clients/element-x-android/prepare_harmony.py'),'--build-report',str(a.build_report.resolve()),'--project',str(project),'--evidence',str(out/'native'),'--qr-codec-report',str(ROOT/'audits/elementx_modern_20261216/qr-binary-codec-x86-build-v2/report.json'),'--modern-link-ui','--refresh-shared-ui','--root-certificate',str(ROOT/'work/elementx-oauth-rooms18886-runtime-private/revocation-tls/root.pem'),'--root-origin','http://127.0.0.1:18886','--allow-loopback-root-binding']
 with (out/'prepare.log').open('w',encoding='utf8') as stream:result=subprocess.run(cmd,stdout=stream,stderr=subprocess.STDOUT)
 report['exitCode']=result.returncode;assert result.returncode==0
 report['passed']=True;report['prepareReportSha256']=hashlib.sha256((out/'native/report.json').read_bytes()).hexdigest()
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
