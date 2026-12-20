"""Compile the pinned Gutenberg package sources with bounded host concurrency."""
import hashlib,json,os,pathlib,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1];source=ROOT/'_sources/wordpress-gutenberg-mobile-v11070/gutenberg'
out=ROOT/'audits/native_dependency_migration_20261210/wordpress-editor-packages-v1';out.mkdir(exist_ok=False)
dependencies=json.loads((ROOT/'audits/native_dependency_migration_20261210/wordpress-editor-dependencies-v1/report.json').read_text());assert dependencies['passed']
node=ROOT.parent/'.tools/node-v16.20.2-win-x64/node.exe'
preload=out/'limit-workers.cjs';preload.write_text("const os=require('os');const cpus=os.cpus();os.cpus=()=>cpus.slice(0,2);\n",encoding='utf8')
env=os.environ.copy();env['PATH']=str(node.parent)+os.pathsep+env['PATH'];env['NODE_ENV']='production';env['BABEL_ENV']='production';env['HUSKY']='0'
command=[str(node),'--max-old-space-size=2048','--require',str(preload),str(source/'bin/packages/build.js')]
report={'passed':False,'agentResult':False,'editorParityClaim':False,'sourceCommit':dependencies['gutenbergCommit'],'dependencyLockSha256':dependencies['lockSha256'],'command':command,'adaptation':'Limit package worker farm to two host CPUs; vendor source files are unchanged.'}
try:
    with (out/'build.log').open('w',encoding='utf8') as log:r=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
    report['exitCode']=r.returncode;assert r.returncode==0,'See build.log'
    artifacts=[]
    for package in ['block-editor','block-library','blocks','components','element','format-library']:
        file=source/'packages'/package/'build-module/index.js';assert file.exists();artifacts.append({'package':package,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    report['packages']=artifacts;report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
