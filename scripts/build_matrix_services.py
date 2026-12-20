"""Build real upstream Matrix homeserver and legacy sliding-sync proxy on Windows."""
import argparse,hashlib,json,os,pathlib,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1];TOOLS=ROOT.parent/'.tools'
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
go=pathlib.Path(json.loads((TOOLS/'go-matrix-service-tools.json').read_text())['directory'])/'go/bin/go.exe'
env=dict(os.environ);env.update(GOCACHE=str(TOOLS/'matrix-go-cache'),GOMODCACHE=str(TOOLS/'matrix-go-modules'),GOTOOLCHAIN='local',GOMAXPROCS='2',CGO_ENABLED='1',CC=str(TOOLS/'llvm-mingw-20250305-msvcrt-x86_64/bin/clang.exe'))
env['PATH']=str(TOOLS/'llvm-mingw-20250305-msvcrt-x86_64/bin')+os.pathsep+str(go.parent)+os.pathsep+env['PATH']
for key in list(env):
    if key.lower() in ['http_proxy','https_proxy','all_proxy']:del env[key]
report={'passed':False,'agentResult':False,'platform':'windows','vendorSources':[],'artifacts':[]}
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
try:
    for name,packages in [('dendrite-v0.15.2',['dendrite','generate-config','generate-keys','create-account']),('sliding-sync-v0.99.19',['syncv3'])]:
        source=ROOT/'_sources/integration-services'/name;identity=subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip();assert not subprocess.check_output(['git','-C',str(source),'diff','--name-only'],text=True).strip()
        report['vendorSources'].append({'directory':str(source),'commit':identity,'packages':packages})
        for package in packages:
            target=out/(package+'.exe');command=[str(go),'build','-p','2','-trimpath','-o',str(target),'./cmd/'+package]
            with (out/(package+'.log')).open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
            assert result.returncode==0,'Build failed: '+package
            report['artifacts'].append({'path':str(target),'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'bytes':target.stat().st_size});print('Built '+package,flush=True)
    report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
