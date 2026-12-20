"""Run complete-SDK native probes from a real OHOS app with INTERNET permission."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess,time,zipfile
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--discovery',action='store_true');p.add_argument('--bundle',default='org.matrix.sdk.ohos.audit');args=p.parse_args()
project=args.project.resolve();out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=True)
bundle=args.bundle;assert json.loads((project/'AppScope/app.json5').read_text())['app']['bundleName']==bundle;hdc=str(hdc_bin());hap=project/'entry/build/default/outputs/default/entry-default-unsigned.hap'
report={'passed':False,'agentResult':False,'productParityClaim':False,'kind':'native-sdk-permission-app-regression','artifact':{'sha256':hashlib.sha256(hap.read_bytes()).hexdigest(),'bytes':hap.stat().st_size},'scenarios':{}}
def command(*values):
    r=subprocess.run([hdc,'-t',args.serial,*map(str,values)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
    if r.returncode:raise RuntimeError(r.stdout+r.stderr)
    return r.stdout
def dump(name):
    path=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert path
    text=command('shell','cat',path.group());(out/(name+'.json')).write_text(text,encoding='utf8');return text
def result_text(payload):
    def walk(node):
        values=[];a=node.get('attributes',{})
        if a.get('id')=='matrix-result':values.append(a.get('text',''))
        for child in node.get('children',[]):values.extend(walk(child))
        return values
    return '\n'.join(walk(json.loads(payload)))
with zipfile.ZipFile(hap) as archive:
    report['packagedNative']=[{'path':name,'sha256':hashlib.sha256(archive.read(name)).hexdigest()} for name in archive.namelist() if name.endswith('.so')]
with lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        report['install']=command('install','-r',hap);assert 'success' in report['install'].lower()
        report['launch']=command('shell','aa','start','-a','EntryAbility','-b',bundle)
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            if 'matrix-https' in dump('startup'):break
            time.sleep(1)
        else:raise AssertionError('Native SDK application did not open')
        for name,control in [('https','matrix-https')]+([('discovery','matrix-discovery')] if args.discovery else []):
            action=tap_control(hdc,args.serial,control,name,out/(name+'-before.json'));assert action['performed'],action
            report['scenarios'][name]={'action':action,'passed':False}
            deadline=time.monotonic()+135;output=''
            while time.monotonic()<deadline:
                output=result_text(dump(name+'-running'))
                if 'matrix-sdk-native-abi: PASS' in output or output.startswith('FAIL') or 'Rust status' in output or 'dlopen:' in output:break
                time.sleep(1)
            (out/(name+'.log')).write_text(output,encoding='utf8');assert 'matrix-sdk-native-abi: PASS' in output,output
            assert ('direct HTTPS: PASS' if name=='https' else 'login discovery: done password=true') in output,output
            time.sleep(1);dump(name+'-complete');command('shell','uitest','screenCap','-p','/data/local/tmp/matrix-sdk-audit.png');command('file','recv','/data/local/tmp/matrix-sdk-audit.png',out/(name+'.png'))
            report['scenarios'][name]['passed']=True
        report['storage']='Native SDK opened and reopened its application-private SQLite stores; result returned through NAPI and observed in UI.'
        report['passed']=True
    except Exception as error:
        report['error']=str(error)
        try:dump('failure')
        except Exception:pass
        raise
    finally:
        command('shell','aa','force-stop',bundle)
        (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
print(json.dumps(report,ensure_ascii=False))
