"""Normally stop the owned idle Harmony AVD, then restore its existing data.

Only run after all device owners confirm their runs ended and packages cleaned.
Uses the installed emulator's documented -stop/-start/-bootmode snapshot only.
No reset, wipe, forced process termination, camera or package changes.
Create <evidence>/RESUME for early restoration; otherwise wait the bounded pause.
"""
from pathlib import Path
import argparse
import datetime
import hashlib
import json
import os
import re
import subprocess
import time
import psutil
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paired_leases import PairedDeviceLeases
from ltb_paths import hdc_bin


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--expected-pid',type=int,required=True)
    parser.add_argument('--expected-created',type=float,required=True)
    parser.add_argument('--max-pause-seconds',type=int,default=1800)
    args=parser.parse_args()
    assert 60<=args.max_pause_seconds<=3600
    out=args.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
    (out/'executed-script.py').write_bytes(Path(__file__).read_bytes())
    serial='127.0.0.1:15555';avd='LTB_API23'
    root=Path(__file__).resolve().parents[2]
    instances=(root/'harmony_devices').resolve();device=instances/avd
    executable=Path('D:/Envs/Huawei/EmulatorRuntime/Emulator.exe').resolve()
    report=dict(passed=False,agentResult=False,kind='owned-idle-Harmony-normal-stop-and-restore',
      serial=serial,avd=avd,expectedPid=args.expected_pid,packagesModified=False,
      resetOrWipeRequested=False,stopped=False,restored=False,deviceLeaseHeld=False,
      quickBootRestoreConfirmed=False)
    def phase(value):
        report.update(phase=value,timeUtc=datetime.datetime.now(datetime.timezone.utc).isoformat())
        (out/'status.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    def hdc(*values,timeout=30):
        result=subprocess.run([str(hdc_bin()),'-t',serial,*values],capture_output=True,text=True,
          encoding='utf8',errors='replace',timeout=timeout)
        assert result.returncode==0 and '[Fail]' not in result.stdout, 'Owned device command failed'
        return result.stdout
    def online():
        try:return 'ltb-owned-harmony-online' in hdc('shell','echo ltb-owned-harmony-online',timeout=10)
        except (AssertionError,subprocess.TimeoutExpired):return False
    def packages():
        lines=[value.strip() for value in hdc('shell','bm dump -a').splitlines() if value.strip()]
        assert lines and re.fullmatch(r'ID: \d+:',lines[0]), 'Cannot verify the complete package list'
        found=set()
        for value in lines:
            if re.fullmatch(r'ID: \d+:',value):continue
            assert re.fullmatch(r'[A-Za-z0-9_]+(?:\.[A-Za-z0-9_-]+)+',value)
            found.add(value)
        assert 'com.ohos.permissionmanager' in found
        return found
    def snapshots():
        result=[]
        for name in ('ram.bin','ram.img'):
            path=device/name
            if path.is_file():
                stat=path.stat();result.append(dict(name=name,bytes=stat.st_size,modifiedNs=stat.st_mtime_ns))
        return result
    def same_vm(process):
        if Path(process.exe()).resolve()!=executable:return False
        argv=process.cmdline()
        return ('-start' in argv and argv[argv.index('-start')+1]==avd and
          '-instancePath' in argv and Path(argv[argv.index('-instancePath')+1]).resolve()==instances and
          '-hdcPort' in argv and argv[argv.index('-hdcPort')+1]=='15555')
    def hidden():
        startup=subprocess.STARTUPINFO();startup.dwFlags|=subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow=0
        return dict(startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW)
    stop_requested=False;before=None;source_arguments=None;executable_sha=None
    device_lock=lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16])
    with device_lock.open('a+') as lease:
        phase('waiting-for-idle-device-reservation');flock(lease,LOCK_EX);report['deviceLeaseHeld']=True
        try:
            process=psutil.Process(args.expected_pid)
            assert abs(process.create_time()-args.expected_created)<0.001 and same_vm(process), 'Owned VM identity differs'
            assert device.resolve().is_relative_to(instances) and device.is_dir()
            source_arguments=process.cmdline()
            assert all(value.lower() not in ('-reset','-delete','-wipe-data') for value in source_arguments)
            with executable.open('rb') as stream:executable_sha=hashlib.file_digest(stream,'sha256').hexdigest()
            before=packages();report['packagesBeforeCount']=len(before)
            (out/'packages-before.json').write_text(json.dumps(sorted(before),indent=2),encoding='utf8')
            report['snapshotBeforeStop']=snapshots()
            report['executableSha256']=executable_sha
            phase('normally-stopping-only-the-owned-idle-AVD')
            stop_requested=True
            result=subprocess.run([str(executable),'-stop',avd],capture_output=True,text=True,
              encoding='utf8',errors='replace',timeout=180,**hidden())
            (out/'stop.log').write_text(result.stdout+result.stderr,encoding='utf8')
            assert result.returncode==0,'Official normal-stop command failed'
            process.wait(timeout=180)
            assert not online(),'Owned device remains online after normal stop'
            report['stopped']=True
            report['snapshotAfterStop']=snapshots()
            report['snapshotFilesChangedAtStop']=report['snapshotBeforeStop']!=report['snapshotAfterStop']
            phase('paused-for-builds')
            print('Owned Harmony AVD normally stopped; create '+str(out/'RESUME')+' to restore',flush=True)
            deadline=time.monotonic()+args.max_pause_seconds
            while time.monotonic()<deadline and not (out/'RESUME').exists():time.sleep(1)
        except BaseException as error:
            report['error']=type(error).__name__+': '+str(error)
        finally:
            if stop_requested:
                try:
                    if not online():
                        phase('waiting-for-build-reservations-before-restore')
                        build_locks=[lock_path('long-term-benchmark-android-full-build.lock'),
                          lock_path('long-term-benchmark-full-build.lock')]
                        with PairedDeviceLeases(build_locks):
                            with executable.open('rb') as stream:
                                assert hashlib.file_digest(stream,'sha256').hexdigest()==executable_sha,'Emulator changed while paused'
                            launch=list(source_arguments)
                            lower_launch=[value.lower() for value in launch]
                            if '-bootmode' in lower_launch:
                                assert lower_launch.count('-bootmode')==1
                                assert launch[lower_launch.index('-bootmode')+1]=='snapshot'
                            else:
                                launch.extend(['-bootmode','snapshot'])
                            report['restoreCommand']=launch
                            phase('restoring-the-same-AVD-with-existing-data')
                            with (out/'restore.log').open('w',encoding='utf8') as log:
                                child=subprocess.Popen(launch,stdout=log,stderr=subprocess.STDOUT,**hidden())
                            report['restoreLauncherPid']=child.pid
                            deadline=time.monotonic()+300
                            after=None
                            while time.monotonic()<deadline:
                                # TCP HDC targets are not automatically rediscovered
                                # after a VM restart. Reconnect only our owned endpoint.
                                if not online():
                                    reconnect=subprocess.run([str(hdc_bin()),'tconn',serial],
                                      capture_output=True,text=True,encoding='utf8',errors='replace',timeout=15)
                                    with (out/'hdc-reconnect.log').open('a',encoding='utf8') as log:
                                        log.write(reconnect.stdout+reconnect.stderr)
                                if online():
                                    try:
                                        after=packages()
                                        if before==after:break
                                    except (AssertionError,subprocess.TimeoutExpired):pass
                                time.sleep(2)
                            else:raise TimeoutError('The same AVD did not restore its complete package list')
                    else:
                        after=packages()
                    assert after==before, 'Installed package set differs after normal restart'
                    matches=[]
                    for candidate in psutil.process_iter(['pid']):
                        try:
                            if same_vm(candidate):matches.append(candidate.pid)
                        except (psutil.NoSuchProcess,psutil.AccessDenied,ValueError):pass
                    assert len(matches)==1,'Cannot uniquely verify the restored owned VM'
                    report.update(restored=True,restoredVmPid=matches[0],packagesAfterCount=len(after),packageSetPreserved=True)
                    (out/'packages-after.json').write_text(json.dumps(sorted(after),indent=2),encoding='utf8')
                except BaseException as error:
                    report['restoreError']=type(error).__name__+': '+str(error)
            report['deviceLeaseHeld']=False
            report['passed']=bool(report['stopped'] and report['restored'] and not report.get('error'))
            phase('finished')
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({name:report.get(name) for name in ['passed','stopped','restored','error','restoreError','packageSetPreserved']}))
    return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
