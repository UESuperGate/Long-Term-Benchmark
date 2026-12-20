"""Close only an ANR dialog attributed to this run's isolated Wikipedia Android package."""
import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import flock,lock_path,LOCK_EX


def close_owned_anr(command,out,package='org.wikipedia.integration'):
    state=command('shell','dumpsys','activity','lastanr')
    last_owner=bool(re.search(r'ANR in '+re.escape(package)+r'(?:\s|\(|$)',state))
    windows=command('shell','dumpsys','window','windows')
    owner_lines=[line for line in windows.splitlines() if re.search(r'Application Not Responding: '+re.escape(package)+r'(?:[}\s#])',line)]
    owner=last_owner or bool(owner_lines)
    safe_lines=[line for line in state.splitlines()[:45] if any(key in line for key in ['ANR in ','PID:','Reason:','Subject:','ErrorId:','Frozen:','Time:'])]
    (out/'anr-owner.json').write_text(json.dumps({'package':package,'lastAnrMatchesOwnedPackage':last_owner,'ownershipVerified':owner,'windowOwnerEvidence':owner_lines,'metadata':safe_lines},indent=2),encoding='utf8')
    if not owner_lines:
        result={'lastAnrMatchesOwnedPackage':last_owner,'ownershipVerified':last_owner,'ownAnrDialogPresent':False,'closed':False,'dialogAbsenceVerified':True,'packageAbsent':'package:'+package not in command('shell','pm','list','packages',package).splitlines()}
        (out/'anr-cleanup.json').write_text(json.dumps(result,indent=2),encoding='utf8')
        return result
    def tree(name):
        remote='/sdcard/ltb-wikipedia-anr-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.xml'
        command('shell','rm','-f',remote)
        command('shell','uiautomator','dump',remote)
        raw=command('shell','cat',remote)
        (out/(name+'.xml')).write_text(raw,encoding='utf8')
        command('shell','rm','-f',remote)
        return ET.fromstring(raw)
    before=tree('anr-before')
    title=next((n.get('text','') for n in before.iter('node') if "isn't responding" in n.get('text','')), '')
    own_dialog='org.wikipedia.WikipediaApp' in title or 'Wikipedia' in title
    result={'lastAnrMatchesOwnedPackage':last_owner,'ownershipVerified':owner,'ownAnrDialogPresent':own_dialog,'closed':False,'dialogAbsenceVerified':False}
    if own_dialog:
        assert owner,'ANR title alone does not establish package ownership; no button clicked'
        close=[n for n in before.iter('node') if n.get('resource-id')=='android:id/aerr_close']
        assert len(close)==1,'No unique owned ANR close button'
        bounds=list(map(int,re.findall(r'\d+',close[0].get('bounds',''))));assert len(bounds)==4
        command('shell','input','tap',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
        result['closed']=True;time.sleep(1)
    after=tree('anr-after')
    result['dialogAbsenceVerified']=not any("isn't responding" in n.get('text','') and ('Wikipedia' in n.get('text','')) for n in after.iter('node'))
    result['packageAbsent']='package:'+package not in command('shell','pm','list','packages',package).splitlines()
    (out/'anr-cleanup.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    return result


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--serial',default='emulator-5554');args=parser.parse_args()
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    def command(*parts):
        result=subprocess.run([str(android_sdk()/'platform-tools/adb.exe'),'-s',args.serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=45)
        assert result.returncode==0,result.stdout+result.stderr
        return result.stdout
    with lock_path('ltb-android-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        result=close_owned_anr(command,out)
    print(json.dumps(result))
    assert result['dialogAbsenceVerified']
