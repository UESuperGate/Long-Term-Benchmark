"""Prepare official Dendrite and sliding-sync configs for a private loopback service."""
import argparse,hashlib,json,os,pathlib,secrets,subprocess,yaml
ROOT=pathlib.Path(__file__).resolve().parents[1];services=ROOT/'_sources/integration-services';private=services/'private';binary=ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1';pg=ROOT.parent/'.tools/postgresql-17.12-4/pgsql/bin'
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
data=services/'matrix-runtime';data.mkdir(exist_ok=False);password=(private/'matrix-postgres-password.txt').read_text().strip();registration=secrets.token_hex(32);proxy=secrets.token_hex(32)
env=dict(os.environ);env.update(PGPASSWORD=password,PGHOST='127.0.0.1',PGPORT='18768',PGUSER='ltb_matrix')
for database in ['dendrite','syncv3']:
    r=subprocess.run([str(pg/'createdb.exe'),database],env=env,capture_output=True,text=True,encoding='utf8',errors='replace');assert r.returncode==0,r.stderr.replace(password,'[redacted]')
generated=subprocess.check_output([str(binary/'generate-config.exe'),'-dir',str(data),'-db','postgresql://placeholder/dendrite','-server','127.0.0.1:18769'],text=True,encoding='utf8');config=yaml.safe_load(generated)
config['global']['database'].update(connection_string='postgresql://ltb_matrix:'+password+'@127.0.0.1:18768/dendrite?sslmode=disable',max_open_conns=64,max_idle_conns=8)
key=private/'matrix-signing.pem';subprocess.run([str(binary/'generate-keys.exe'),'-private-key',str(key)],check=True,capture_output=True)
config['global'].update(private_key=str(key),disable_federation=True,well_known_client_name='http://127.0.0.1:18769',well_known_sliding_sync_proxy='http://127.0.0.1:18770')
config['global']['cache']['max_size_estimated']='64mb';config['client_api'].update(registration_disabled=True,registration_shared_secret=registration);config['client_api']['rate_limiting']['enabled']=False
config['federation_api']['key_perspectives']=[];config['logging']=[{'type':'file','level':'warn','params':{'path':str(private/'matrix-logs')}}]
settings=private/'matrix-dendrite.yaml';settings.write_text(yaml.safe_dump(config,sort_keys=False),encoding='utf8')
proxy_env={'SYNCV3_SERVER':'http://127.0.0.1:18769','SYNCV3_DB':'postgresql://ltb_matrix:'+password+'@127.0.0.1:18768/syncv3?sslmode=disable','SYNCV3_SECRET':proxy,'SYNCV3_BINDADDR':'127.0.0.1:18770','SYNCV3_LOG_LEVEL':'warn','SYNCV3_MAX_DB_CONN':'12'}
(private/'matrix-sliding-sync-env.json').write_text(json.dumps(proxy_env),encoding='utf8')
for name in ['alice','bob']:(private/('matrix-'+name+'-password.txt')).write_text(secrets.token_hex(24),encoding='utf8')
(out/'report.json').write_text(json.dumps({'configured':True,'agentResult':False,'vendorCodeUnchanged':True,'homeserver':'http://127.0.0.1:18769','slidingSync':'http://127.0.0.1:18770','federationEnabled':False,'openRegistration':False,'privateConfigurationSha256':hashlib.sha256(settings.read_bytes()).hexdigest()},indent=2),encoding='utf8')
print('Configured real Matrix services; credentials remain in private files.')
