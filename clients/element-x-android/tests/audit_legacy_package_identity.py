"""Read only historical test-package identity under the shared device lease."""
from pathlib import Path
import argparse,hashlib,json,re,secrets,shlex,subprocess,sys
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
private=ROOT/'work/elementx-historical-package-cleanup-private'/secrets.token_hex(8);private.mkdir(parents=True);(private/'.gitignore').write_text('*\n')
targets=['io.element.x.harmony.baseline','io.element.x.harmony.integration','org.matrix.sdk.ohos.audit'];hdc=str(hdc_bin())
def command(*args):
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(value)) for value in args[1:]))
 result=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90);assert result.returncode==0;return result.stdout
def strings(value):
 if isinstance(value,dict):
  for item in value.values():yield from strings(item)
 elif isinstance(value,list):
  for item in value:yield from strings(item)
 elif isinstance(value,str):yield value
report={'passed':False,'readOnly':True,'kind':'historical-owned-package-identity','packages':[],'devicePackagesChanged':False}
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 inventory=command('shell','bm','dump','-a');(private/'packages-before.txt').write_text(inventory,encoding='utf8');report['inventorySha256']=hashlib.sha256(inventory.encode()).hexdigest()
 for bundle in targets:
  row={'bundle':bundle,'installed':bool(re.search(r'^\s*'+re.escape(bundle)+r'\s*$',inventory,re.M)),'hapFingerprints':[]};report['packages'].append(row)
  if not row['installed']:continue
  raw=command('shell','bm','dump','-n',bundle);(private/(bundle+'.json')).write_text(raw,encoding='utf8')
  try:
   offset=raw.index('{');info,_=json.JSONDecoder().raw_decode(raw[offset:]);row['bundleInfoSha256']=hashlib.sha256(raw.encode()).hexdigest()
   row['versionCode']=info.get('versionCode');row['versionName']=info.get('versionName')
   candidates={value for value in strings(info) if value.startswith('/data/app/') and value.endswith('.hap')}
   folder='/data/app/el1/bundle/public/'+bundle
   listing=command('shell','find',folder,'-maxdepth','2','-type','f','-name','*.hap');(private/(bundle+'-code-files.txt')).write_text(listing,encoding='utf8')
   candidates.update(line.strip() for line in listing.splitlines() if line.startswith(folder+'/') and line.strip().endswith('.hap'))
   for path in sorted(candidates):
    value=command('shell','sha256sum',path);match=re.match(r'^([a-f0-9]{64})\s+',value.strip())
    if match:row['hapFingerprints'].append({'path':path,'sha256':match[1]})
  except BaseException as error:row['identityErrorType']=type(error).__name__
 report['passed']=True
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
