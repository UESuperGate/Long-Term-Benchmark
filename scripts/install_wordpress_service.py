"""Initialize isolated MariaDB files; never installs a global Windows service."""
import argparse,json,os,pathlib,secrets,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1];services=ROOT/'_sources/integration-services';private=services/'private';private.mkdir(exist_ok=True)
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
binary=ROOT.parent/'.tools/mariadb-11.8.10/bin';data=services/'mariadb-data';assert not data.exists();password=secrets.token_hex(32)
(private/'mariadb-root-password.txt').write_text(password,encoding='utf8')
report={'installed':False,'agentResult':False,'port':18766,'bindAddress':'127.0.0.1','windowsServiceInstalled':False}
try:
 r=subprocess.run([str(binary/'mariadb-install-db.exe'),'--datadir='+str(data),'--password='+password,'--port=18766'],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
 (out/'install.log').write_text((r.stdout+r.stderr).replace(password,'[redacted]'),encoding='utf8');assert r.returncode==0,'Database initialization failed; see log'
 config='[mysqld]\nbasedir='+str(binary.parent).replace('\\','/')+'\ndatadir='+str(data).replace('\\','/')+'\nport=18766\nbind-address=127.0.0.1\ninnodb_buffer_pool_size=128M\nmax_connections=30\nskip-name-resolve\ncharacter-set-server=utf8mb4\ncollation-server=utf8mb4_unicode_ci\n'
 (data/'my.ini').write_text(config,encoding='utf8')
 (private/'mariadb-root-client.ini').write_text('[client]\nuser=root\npassword='+password+'\nhost=127.0.0.1\nport=18766\nprotocol=tcp\n',encoding='utf8')
 report['installed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
