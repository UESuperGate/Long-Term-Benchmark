"""Build and archive the pinned production Gutenberg browser bundle."""
import argparse,hashlib,json,os,pathlib,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/wordpress-android/editor';vendor=ROOT/'_sources/wordpress-gutenberg-mobile-v11070/gutenberg';node=ROOT.parent/'.tools/node-v16.20.2-win-x64/node.exe'
assets=ROOT/'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/block-editor'
digest=lambda file:hashlib.sha256(file.read_bytes()).hexdigest()
report={'passed':False,'agentResult':False,'fullClientParity':False,'gutenbergCommit':'1c3a1ac5b7add6ed335787e9770dc59b0c9d8d6b','adaptation':'Web platform shell around the core sources pinned by Gutenberg Mobile v1.107.0; mobile-only extensions require separate migration.'}
try:
 with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
  flock(lock,LOCK_EX)
  actual=subprocess.check_output(['git','rev-parse','HEAD'],cwd=vendor,text=True).strip();assert actual==report['gutenbergCommit']
  deps=json.loads((ROOT/'audits/native_dependency_migration_20261210/wordpress-editor-dependencies-v1/report.json').read_text());assert deps['passed'] and digest(vendor/'package-lock.json')==deps['lockSha256']
  report['dependencyLockSha256']=deps['lockSha256'];report['nodeVersion']=subprocess.check_output([str(node),'--version'],text=True).strip()
  command=[str(node),'--max-old-space-size=2048',str(vendor/'node_modules/webpack/bin/webpack.js'),'--config',str(source/'webpack.config.cjs')]
  env=os.environ.copy();env['NODE_ENV']='production';env['PATH']=str(node.parent)+os.pathsep+env['PATH']
  with (out/'build.log').open('w',encoding='utf8') as log:r=subprocess.run(command,cwd=ROOT,env=env,stdout=log,stderr=subprocess.STDOUT)
  report['exitCode']=r.returncode;assert r.returncode==0,'See build.log'
  shutil.copyfile(source/'index.html',assets/'index.html')
  shutil.copyfile(source/'classic-host.js',assets/'classic-host.js')
  classic=ROOT/'_sources/wordpress-classic-tinymce-4.9.11';classic_report=json.loads((ROOT/'audits/native_dependency_migration_20261210/wordpress-classic-dependency-v1/report.json').read_text())
  assert classic_report['passed'];report['classicDependency']={k:classic_report[k] for k in ['version','integrity','sha256','license','scope']}
  for item in classic_report['files']:
   relative=pathlib.Path(item['path']);original=classic/relative
   assert digest(original)==item['sha256']
   if relative.parts[0] in ['plugins','themes','skins'] or relative.as_posix() in ['tinymce.min.js','license.txt']:
    destination=assets/'tinymce'/relative;destination.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(original,destination)
  mime={'.js':'application/javascript','.html':'text/html','.css':'text/css','.woff':'font/woff','.woff2':'font/woff2','.ttf':'font/ttf','.eot':'application/vnd.ms-fontobject','.svg':'image/svg+xml','.png':'image/png','.gif':'image/gif','.json':'application/json'}
  manifest={file.relative_to(assets).as_posix():mime.get(file.suffix,'application/octet-stream') for file in assets.rglob('*') if file.is_file() and file.name!='asset-manifest.json'}
  (assets/'asset-manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')

  report['sources']=[];report['artifacts']=[]
  for file in source.rglob('*'):
   if file.is_file():
    relative=file.relative_to(source);target=out/'sources'/relative;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(file,target);report['sources'].append({'path':str(file.relative_to(ROOT)),'sha256':digest(file)})
  for file in assets.rglob('*'):
   if file.is_file():
    relative=file.relative_to(assets);target=out/'artifacts'/relative;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(file,target);report['artifacts'].append({'path':str(relative),'sha256':digest(file),'bytes':file.stat().st_size})
  shutil.copyfile(__file__,out/'build-source.py');report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({'passed':report['passed'],'artifacts':len(report['artifacts']),'fullClientParity':False}))
