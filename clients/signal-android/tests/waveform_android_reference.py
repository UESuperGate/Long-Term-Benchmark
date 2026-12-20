"""Run the frozen upstream waveform generator, with file transport adapters only."""
import argparse, hashlib, json, pathlib, re, subprocess, sys, time, xml.etree.ElementTree as ET
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"scripts"))
from ltb_filelock import lock_path, flock, LOCK_EX
p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--profile', choices=['7402','8284','8300'], required=True)
p.add_argument('--serial', default='emulator-5554')
a = p.parse_args()
commits = {'7402':'556bcda58ae65abbba75bf899a43666ba6d9d427',
           '8284':'d0b314d2d7197c38737c6189d1f6c294e76e247e',
           '8300':'d8d36376f480eb4669efe8bfee94b2c196a9f7bd'}
project=a.project.resolve(); out=a.evidence.resolve(); out.mkdir(parents=True,exist_ok=False)
source_path='app/src/main/java/org/thoughtcrime/securesms/audio/AudioWaveFormGenerator.'+('kt' if a.profile=='8300' else 'java')
original=subprocess.run(['git','--no-lazy-fetch','-C',str(ROOT/'_sources/full_client_inventory/signal-android.git'),
                         'show',commits[a.profile]+':'+source_path],capture_output=True,check=True).stdout
assert (project/source_path).read_bytes()==original, 'Upstream generator was modified'
apk=project/'app/build/outputs/apk/debug/app-debug.apk'
tools=pathlib.Path('D:/Envs/Android/Sdk')
badging=subprocess.run([str(tools/'build-tools/36.0.0/aapt2.exe'),'dump','badging',str(apk)],capture_output=True,text=True,check=True).stdout
bundle=re.search(r"package: name='([^']+)'",badging)[1]
assert bundle.startswith('org.signal.waveform.reference')
report={'passed':False,'agentResult':False,'kind':'frozen-android-waveform-component',
        'androidCommit':commits[a.profile],'sourceSha256':hashlib.sha256(original).hexdigest(),
        'apkSha256':hashlib.sha256(apk.read_bytes()).hexdigest(),
        'fixtureSha256':hashlib.sha256((project/'app/src/main/assets/waveform.m4a').read_bytes()).hexdigest(),
        'fullApplication':False}
def adb(*args):
    r=subprocess.run([str(tools/'platform-tools/adb.exe'),'-s',a.serial,*args],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
    if r.returncode: raise RuntimeError(r.stdout+r.stderr)
    return r.stdout
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lease:
    flock(lease,LOCK_EX)
    installed=False
    try:
        assert bundle not in adb('shell','pm','list','packages',bundle)
        assert 'Success' in adb('install',str(apk));installed=True
        adb('shell','am','start','-n',bundle+'/org.signal.waveform.reference.MainActivity')
        for _ in range(30):
            adb('shell','uiautomator','dump','/sdcard/signal-waveform-reference.xml')
            xml=adb('shell','cat','/sdcard/signal-waveform-reference.xml')
            (out/'layout.xml').write_text(xml,encoding='utf8')
            values=[n.get('text','') for n in ET.fromstring(xml).iter('node')]
            error=next((v for v in values if v.startswith('ERROR')),None)
            if error: raise AssertionError(error)
            text=next((v for v in values if v.startswith('{')),None)
            if text: break
            time.sleep(1)
        else: raise AssertionError('No Android waveform output')
        result=json.loads(text)
        assert len(result['bars'])==(100 if a.profile=='8300' else 46)
        report['decoded']=result;report['passed']=True
    except Exception as e:
        report['error']=str(e);raise
    finally:
        if installed: adb('uninstall',bundle)
        (out/'report.json').write_text(json.dumps(report,indent=2))
        (out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
print('PASS upstream waveform '+a.profile)
