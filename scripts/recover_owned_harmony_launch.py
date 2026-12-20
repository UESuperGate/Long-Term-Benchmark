"""Recover an owned launch rejected before QEMU startup; preserve all guest data."""
from pathlib import Path
import argparse, datetime, hashlib, json, re, shutil, subprocess, time
import psutil
from ltb_filelock import lock_path
from ltb_paired_leases import PairedDeviceLeases
from ltb_paths import hdc_bin


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--maintenance',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args()
    source=args.maintenance.resolve();out=args.evidence.resolve()
    root=Path(__file__).resolve().parents[1]
    assert source.is_relative_to(root/'audits') and out.is_relative_to(root/'audits') and not out.exists()
    previous=json.loads((source/'report.json').read_text(encoding='utf8'))
    assert previous['stopped'] and not previous['restored'] and previous.get('restoreError')
    expected=set(json.loads((source/'packages-before.json').read_text(encoding='utf8')))
    launch=previous['restoreCommand'];exe=Path(launch[0]).resolve()
    assert exe==Path('D:/Envs/Huawei/EmulatorRuntime/Emulator.exe').resolve()
    assert launch[launch.index('-start')+1]=='LTB_API23'
    assert launch[launch.index('-bootmode')+1]=='snapshot'
    assert launch[launch.index('-hdcPort')+1]=='15555'
    instance=Path(launch[launch.index('-instancePath')+1]).resolve()/'LTB_API23'
    assert instance.is_relative_to(root.parent/'harmony_devices')
    with exe.open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==previous['executableSha256']
    assert shutil.disk_usage(instance).free>=15*1024**3, 'Retain at least 15 GiB before retrying this launch'
    out.mkdir();shutil.copyfile(__file__,out/'executed-script.py')
    report=dict(passed=False,agentResult=False,resetOrWipeRequested=False,packagesModified=False,
        previousMaintenance=str(source),packagesBeforeCount=len(expected),sourceLaunchArguments=launch)
    serial='127.0.0.1:15555'
    def save(phase):
        report.update(phase=phase,timeUtc=datetime.datetime.now(datetime.timezone.utc).isoformat())
        (out/'status.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    def hdc(*values):
        result=subprocess.run([str(hdc_bin()),'-t',serial,*values],capture_output=True,text=True,
            encoding='utf8',errors='replace',timeout=15)
        assert result.returncode==0 and '[Fail]' not in result.stdout
        return result.stdout
    hidden={}
    if hasattr(subprocess,'STARTUPINFO'):
        startup=subprocess.STARTUPINFO();startup.dwFlags|=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=0
        hidden=dict(startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW)
    locks=[lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]),
        lock_path('long-term-benchmark-full-build.lock'),lock_path('long-term-benchmark-android-full-build.lock')]
    try:
        save('waiting-for-original-device-and-build-reservations')
        with PairedDeviceLeases(locks):
            pid=previous['restoreLauncherPid']
            if psutil.pid_exists(pid):
                process=psutil.Process(pid)
                assert Path(process.exe()).resolve()==exe and process.cmdline()==launch
                created=process.create_time()
                log=(instance/'Log/Emulator.log').read_text(encoding='utf8',errors='replace')
                assert 'No enough space to start Emulator' in log[-8000:]
                assert (instance/'Log/qemu.log').stat().st_mtime<created, 'A guest may have started; preserve it'
                report['failedBeforeGuestStartVerified']=True
                save('normally-stopping-only-failed-owned-launcher')
                stopped=subprocess.run([str(exe),'-stop','LTB_API23'],capture_output=True,text=True,
                    encoding='utf8',errors='replace',timeout=60,**hidden)
                (out/'failed-launcher-normal-stop.log').write_text(stopped.stdout+stopped.stderr,encoding='utf8')
                try:process.wait(timeout=10)
                except psutil.TimeoutExpired:
                    assert process.create_time()==created and Path(process.exe()).resolve()==exe and process.cmdline()==launch
                    assert not process.net_connections(kind='tcp')
                    assert all(child.name().lower()=='conhost.exe' for child in process.children(recursive=True))
                    assert (instance/'Log/qemu.log').stat().st_mtime<created
                    # Only the failed pre-guest controller remains in its disk
                    # error dialog. No VM or application is terminated here.
                    process.terminate();process.wait(timeout=15)
                    report['failedPreGuestControllerTerminated']=True
            save('retrying-same-avd-after-owned-cache-cleanup')
            with (out/'restore.log').open('w',encoding='utf8') as log:
                child=subprocess.Popen(launch,stdout=log,stderr=subprocess.STDOUT,**hidden)
            report['restoreLauncherPid']=child.pid
            deadline=time.monotonic()+300
            while time.monotonic()<deadline:
                subprocess.run([str(hdc_bin()),'tconn',serial],capture_output=True,timeout=15)
                try:
                    raw=[line.strip() for line in hdc('shell','bm','dump','-a').splitlines() if line.strip()]
                    assert raw and re.fullmatch(r'ID: \d+:',raw[0])
                    packages=set()
                    for line in raw:
                        if re.fullmatch(r'ID: \d+:',line):continue
                        assert re.fullmatch(r'[A-Za-z0-9_]+(?:\.[A-Za-z0-9_-]+)+',line)
                        packages.add(line)
                    assert 'com.ohos.permissionmanager' in packages
                    if packages==expected:
                        (out/'packages-after.json').write_text(json.dumps(sorted(packages),indent=2),encoding='utf8')
                        report.update(passed=True,restored=True,packageSetPreserved=True,packagesAfterCount=len(packages))
                        break
                except (AssertionError,subprocess.TimeoutExpired):pass
                time.sleep(2)
            else:raise TimeoutError('The preserved AVD did not restore its complete package set')
    except Exception as error:report['error']=type(error).__name__+': '+str(error)
    finally:
        save('finished');(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','restored','packageSetPreserved','error']}))
    return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
