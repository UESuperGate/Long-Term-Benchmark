"""Create private test users with the vendor's shared-secret registration utility."""
import json,pathlib,subprocess,urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[1];private=ROOT/'_sources/integration-services/private';out=ROOT/'audits/native_dependency_migration_20261210/matrix-account-install-v1';out.mkdir(exist_ok=False)
op=urllib.request.build_opener(urllib.request.ProxyHandler({}));report={'passed':False,'agentResult':False,'users':[]}
try:
    for name in ['alice','bob']:
        result=subprocess.run([str(ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'),'-config',str(private/'matrix-dendrite.yaml'),'-url','http://127.0.0.1:18769','-username',name,'-passwordfile',str(private/('matrix-'+name+'-password.txt'))],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
        # Vendor CLI prints an access token; never put its output in public reports.
        (private/('matrix-register-'+name+'.log')).write_text(result.stdout+result.stderr,encoding='utf8');assert result.returncode==0,'Vendor registration failed; private log retained'
        report['users'].append('@'+name+':127.0.0.1:18769')
    for name,path in [('versions','/_matrix/client/versions'),('discovery','/.well-known/matrix/client'),('loginFlows','/_matrix/client/v3/login')]:
        with op.open('http://127.0.0.1:18769'+path,timeout=20) as response:report[name]=json.load(response)
    report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print('Created two private Matrix accounts; tokens retained only in private storage.')
