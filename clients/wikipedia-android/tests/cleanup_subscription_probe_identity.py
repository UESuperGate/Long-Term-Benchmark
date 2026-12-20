"""Repair the ended v2 runner's test-package identity mistake, with ownership proof."""
from datetime import datetime, timedelta, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import lock_path,flock,LOCK_EX
from task04_apk_identity import apk_identity

failed=ROOT/'audits/wikipedia_full_migration_20261210/android-task04-article-subscription-20261217-v2'
out=ROOT/'audits/wikipedia_full_migration_20261210/android-subscription-owned-cleanup-20261217-v1'
out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'cleanup-source.py')
shutil.copy2(Path(__file__).with_name('task04_apk_identity.py'),out/'apk-identity-source.py')
build=json.loads((failed/'subscription-probe-build-reference.json').read_text())
identity=apk_identity(build['artifact']['path'],android_sdk())
assert identity['apkSha256']==build['artifact']['sha256']
assert identity['package']=='org.wikipedia.test' and identity['targetPackage']=='org.wikipedia.integration'
report={'passed':False,'endedRound':str(failed),'compiledManifest':identity,'historicalAcceptanceChanged':False}
adb=str(android_sdk()/'platform-tools/adb.exe'); serial='emulator-5554'
def command(*parts):
    r=subprocess.run([adb,'-s',serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=45)
    assert r.returncode==0, 'Owned cleanup command failed'
    return r.stdout
def packages():
    return sorted(command('shell','pm','list','packages').splitlines())
try:
    with lock_path('ltb-android-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        before=packages(); (out/'packages-before.txt').write_text('\n'.join(before),encoding='utf8')
        package=identity['package']
        assert 'package:'+package in before
        dump=command('shell','dumpsys','package',package)
        times={key:re.search(r'\b'+key+r'=(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})',dump).group(1)
               for key in ['firstInstallTime','lastUpdateTime']}
        offset=command('shell','date','+%z').strip()
        assert re.fullmatch(r'[+-]\d{4}',offset)
        zone=timezone(timedelta(minutes=(int(offset[1:3])*60+int(offset[3:]))*(1 if offset[0]=='+' else -1)))
        epochs={key:datetime.strptime(value,'%Y-%m-%d %H:%M:%S').replace(tzinfo=zone).timestamp()
                for key,value in times.items()}
        started=(failed/'test-source.py').stat().st_ctime
        ended=(failed/'report.json').stat().st_mtime
        report.update(installTimes=times,deviceTimezoneOffset=offset,roundStartedEpoch=started,
                      roundEndedEpoch=ended,installEpochs=epochs)
        # Equal first/update timestamps within this ended invocation prove a new
        # install here, rather than replacing a package that predates the round.
        assert times['firstInstallTime']==times['lastUpdateTime']
        assert started-10 <= epochs['firstInstallTime'] <= ended+10
        paths=command('shell','pm','path',package).splitlines()
        base=[p.removeprefix('package:') for p in paths if p.endswith('/base.apk')]
        assert len(base)==1 and re.fullmatch(r'/data/app/[A-Za-z0-9_./=+~-]+/base\.apk',base[0])
        digest=command('shell','sha256sum',base[0]).split()[0]
        report['installedBaseApkSha256']=digest
        assert digest==identity['apkSha256']
        report['newInstallInEndedRoundProven']=True
        try: report['uninstallOutput']=command('uninstall',package)
        except Exception as error: report['uninstallErrorType']=type(error).__name__
        after=packages(); (out/'packages-after.txt').write_text('\n'.join(after),encoding='utf8')
        report['absenceVerified']='package:'+package not in after
        report['uninstalled']=report['absenceVerified']
        report['otherEnumeratedPackagesUnchanged']=[p for p in before if p!='package:'+package]==after
        report['productionPackageAbsent']='package:'+identity['targetPackage'] not in after
        report['passed']=all(report.get(k) for k in ['newInstallInEndedRoundProven','absenceVerified',
                                                   'otherEnumeratedPackagesUnchanged','productionPackageAbsent'])
except BaseException as error:
    report.update(errorType=type(error).__name__,error=str(error))
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
