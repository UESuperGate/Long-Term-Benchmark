"""Save/temporarily stop the owned idle test AVD, then restore it under its lease.

Only use after all Android owners confirm their runs ended. Harmony is untouched.
Create <evidence>/RESUME to restore early. Otherwise restore after the bounded
pause, waiting for any full build to end before allocating emulator memory.
"""
from pathlib import Path
import argparse,datetime,hashlib,json,os,re,subprocess,sys,time
import psutil
from ltb_filelock import LOCK_EX,LOCK_NB,flock,lock_path
from ltb_paths import android_sdk


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--serial',default='emulator-5554')
    p.add_argument('--expected-pid',type=int,required=True)
    p.add_argument('--avd',required=True)
    p.add_argument('--max-pause-seconds',type=int,default=1800)
    p.add_argument('--cold-start',action='store_true',help='Preserve userdata and packages without restoring a RAM snapshot')
    a=p.parse_args();assert a.serial=='emulator-5554' and 60<=a.max_pause_seconds<=3600
    out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
    (out/'executed-script.py').write_bytes(Path(__file__).read_bytes())
    sdk=android_sdk().resolve();adb=sdk/'platform-tools/adb.exe'
    snapshot='ltb_migration_'+hashlib.sha256(str(out).encode()).hexdigest()[:12]
    report=dict(passed=False,agentResult=False,kind='owned-idle-Android-resource-maintenance',
                avd=a.avd,serial=a.serial,expectedPid=a.expected_pid,snapshot=snapshot,
                applicationsModified=False,harmonyTouched=False,androidLeaseHeld=False,
                stopped=False,restored=False)
    def phase(value):
        report.update(phase=value,timeUtc=datetime.datetime.now(datetime.timezone.utc).isoformat())
        (out/'status.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    def command(*args,timeout=60):
        r=subprocess.run([str(adb),'-s',a.serial,*args],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
        assert r.returncode==0 and 'KO:' not in r.stdout,'AVD command failed: '+r.stdout+r.stderr
        return r.stdout
    def online():
        r=subprocess.run([str(adb),'-s',a.serial,'get-state'],capture_output=True,text=True,timeout=10)
        return r.returncode==0 and r.stdout.strip()=='device'
    def packages():
        rows=command('shell','pm','list','packages').splitlines()
        assert 'package:android' in rows and all(row.startswith('package:') for row in rows)
        return set(rows)
    kill_requested=False
    before_packages=None
    with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        phase('waiting-for-idle-Android-reservation');flock(lease,LOCK_EX)
        report['androidLeaseHeld']=True
        try:
            process=psutil.Process(a.expected_pid);argv=process.cmdline()
            assert Path(process.exe()).resolve().is_relative_to(sdk/'emulator')
            assert 'qemu-system-x86_64' in process.name().lower()
            assert argv[argv.index('-avd')+1]==a.avd
            assert a.avd in command('emu','avd','name').splitlines()
            before_packages=packages()
            (out/'packages-before.json').write_text(json.dumps(sorted(before_packages),indent=2),encoding='utf8')
            report['coldStart']=a.cold_start
            report['snapshotSaved']=False
            if not a.cold_start:
                phase('saving-current-AVD-snapshot')
                saved=command('emu','avd','snapshot','save',snapshot,timeout=120)
                assert 'OK' in saved
                assert snapshot in command('emu','avd','snapshot','list')
                report['snapshotSaved']=True
            phase('stopping-only-the-owned-idle-AVD')
            kill_requested=True;command('emu','kill')
            process.wait(timeout=90)
            assert not psutil.pid_exists(a.expected_pid)
            report['stopped']=True;phase('paused-for-builds')
            print('Owned Android AVD saved and paused; create '+str(out/'RESUME')+' to restore',flush=True)
            deadline=time.monotonic()+a.max_pause_seconds
            while time.monotonic()<deadline and not (out/'RESUME').exists():time.sleep(1)
        except BaseException as error:
            report['error']=type(error).__name__+': '+str(error)
        finally:
            if kill_requested:
                try:
                    if not online():
                        phase('waiting-for-full-build-reservation-before-restore')
                        with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as build:
                            flock(build,LOCK_EX)
                            phase('restoring-the-saved-AVD')
                            launch=[str(sdk/'emulator/emulator.exe'),'-avd',a.avd,'-port','5554',
                                    '-snapshot',snapshot,'-no-window','-no-audio','-no-boot-anim','-no-snapshot-save']
                            if a.cold_start:
                                launch=[str(sdk/'emulator/emulator.exe'),'-avd',a.avd,'-port','5554',
                                        '-no-snapshot-load','-no-snapshot-save','-no-window','-no-audio','-no-boot-anim']
                            with (out/'restore.log').open('w',encoding='utf8') as log:
                                child=subprocess.Popen(launch,stdout=log,stderr=subprocess.STDOUT,
                                    creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
                            report['restoreLauncherPid']=child.pid
                            deadline=time.monotonic()+240
                            while time.monotonic()<deadline:
                                if online():
                                    ready=command('shell','getprop','sys.boot_completed',timeout=15).strip()
                                    if ready=='1':break
                                time.sleep(2)
                            else:raise TimeoutError('Saved Android AVD did not become ready')
                    assert a.avd in command('emu','avd','name').splitlines()
                    assert 'package:android' in command('shell','pm','list','packages','android')
                    after_packages=packages()
                    (out/'packages-after.json').write_text(json.dumps(sorted(after_packages),indent=2),encoding='utf8')
                    assert after_packages==before_packages,'Installed package set differs after snapshot restore'
                    report['packageSetPreserved']=True
                    report['restored']=True
                except BaseException as error:report['restoreError']=type(error).__name__+': '+str(error)
            report['passed']=bool((a.cold_start or report.get('snapshotSaved')) and report['stopped'] and report['restored'] and not report.get('error'))
            report['androidLeaseHeld']=False
            phase('finished')
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report));return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
