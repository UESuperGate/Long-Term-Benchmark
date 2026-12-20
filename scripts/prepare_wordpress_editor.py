"""Install pinned upstream Gutenberg build dependencies in the source workspace."""
import hashlib,json,os,pathlib,subprocess,sys,urllib.request,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
out=ROOT/'audits/native_dependency_migration_20261210/wordpress-editor-dependencies-v1';out.mkdir(exist_ok=False)
source=ROOT/'_sources/wordpress-gutenberg-mobile-v11070/gutenberg'
expected='1c3a1ac5b7add6ed335787e9770dc59b0c9d8d6b';actual=subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip();assert actual==expected
version='v16.20.2';name='node-'+version+'-win-x64';tools=ROOT.parent/'.tools';target=tools/name
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
def fetch(url):
    with opener.open(url,timeout=120) as response:return response.read()
manifest=fetch('https://nodejs.org/dist/'+version+'/SHASUMS256.txt');(out/'SHASUMS256.txt').write_bytes(manifest)
digest=next(line.split()[0] for line in manifest.decode().splitlines() if line.split()[-1]==name+'.zip')
archive=tools/(name+'.zip')
if not archive.exists():archive.write_bytes(fetch('https://nodejs.org/dist/'+version+'/'+name+'.zip'))
assert hashlib.sha256(archive.read_bytes()).hexdigest()==digest
if not target.exists():
    with zipfile.ZipFile(archive) as package:
        for entry in package.infolist():assert (tools/entry.filename).resolve().is_relative_to(target.resolve())
        package.extractall(tools)
node=target/'node.exe';npm=target/'node_modules/npm/bin/npm-cli.js';lock=source/'package-lock.json';lock_hash=hashlib.sha256(lock.read_bytes()).hexdigest()
env=os.environ.copy();env['PATH']=str(target)+os.pathsep+env['PATH'];env['HTTP_PROXY']='';env['HTTPS_PROXY']='';env['ALL_PROXY']='';env['HUSKY']='0'
command=[str(node),str(npm),'ci','--ignore-scripts','--no-audit','--no-fund','--cache',str(tools/'npm-gutenberg-cache')]
report={'passed':False,'agentResult':False,'editorParityClaim':False,'gutenbergCommit':actual,'nodeArchiveSha256':digest,'lockSha256':lock_hash,'command':command,'lifecycleScriptsExecuted':False}
print('Installing exact upstream editor dependencies',flush=True)
try:
    with (out/'npm-ci.log').open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
    report['exitCode']=result.returncode;assert result.returncode==0,'See npm-ci.log';assert hashlib.sha256(lock.read_bytes()).hexdigest()==lock_hash
    report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
