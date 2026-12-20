"""Initialize isolated PostgreSQL storage for the real Matrix integration services."""
import argparse,json,pathlib,secrets,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1];services=ROOT/'_sources/integration-services';private=services/'private'
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
binary=ROOT.parent/'.tools/postgresql-17.12-4/pgsql/bin';data=services/'matrix-postgres-data';assert not data.exists()
secret=private/'matrix-postgres-password.txt';assert not secret.exists();password=secrets.token_hex(32);secret.write_text(password,encoding='utf8')
report={'installed':False,'agentResult':False,'bindAddress':'127.0.0.1','port':18768,'windowsServiceInstalled':False}
try:
    result=subprocess.run([str(binary/'initdb.exe'),'-D',str(data),'-U','ltb_matrix','--pwfile='+str(secret),'--auth=scram-sha-256','--encoding=UTF8','--locale=C'],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
    (out/'install.log').write_text((result.stdout+result.stderr).replace(password,'[redacted]'),encoding='utf8');assert result.returncode==0,'PostgreSQL initialization failed'
    with (data/'postgresql.conf').open('a',encoding='utf8') as config:config.write("\nlisten_addresses = '127.0.0.1'\nport = 18768\nshared_buffers = '64MB'\nmax_connections = 128\nlog_statement = 'none'\nlog_min_error_statement = 'panic'\n")
    report['installed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
