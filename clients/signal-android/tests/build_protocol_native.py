"""Serialize and observe the real, source-frozen Signal OHOS bridge build."""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess, sys, time
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path

def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--sdk-version',choices=['0.69.1','0.102.2','0.103.0'],required=True)
    args=parser.parse_args();project=args.project.resolve();out=args.evidence.resolve()
    assert project.is_relative_to(ROOT/'work') and project.is_dir()
    assert not (project/'.benchmark-build-receipt.json').exists(), 'Completed candidates remain frozen; use a fresh project'
    assert out.is_relative_to(ROOT/'audits') and not out.exists()
    out.mkdir(parents=True);shutil.copy2(__file__,out/'executed-build.py')
    builder=ROOT/'clients/signal-android/prepare_harmony.py';shutil.copy2(builder,out/'executed-prepare.py')
    sources=[project/'entry/src/main/cpp/signal_probe_bridge.cpp',project/'entry/src/main/cpp/profile_name_icu.c',
             *sorted((project/'entry/src/main/cpp').glob('*.h'))]
    before={str(p.relative_to(project)):digest(p) for p in sources}
    report=dict(passed=False,agentResult=False,deviceExecuted=False,hapBuilt=False,buildStarted=False,
                sdkVersion=args.sdk_version,requiredAvailableMiB=2048,sourceHashes=before,observations=[],ownedProcessesAbsent=False)
    command=[sys.executable,str(builder),'--project',str(project),'--evidence',str(out/'native'),
             '--sdk-version',args.sdk_version,'--architectures','x86_64','aarch64']
    child=None;owned={};lease=None
    try:
        lease=lock_path('long-term-benchmark-full-build.lock').open('a+')
        flock(lease,LOCK_EX)
        report['availableBeforeMiB']=psutil.virtual_memory().available//1048576
        assert report['availableBeforeMiB']>=2048,'Resource deferred before native bridge compilation'
        current=psutil.Process()
        if os.name=='nt':current.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
        current.cpu_affinity([15])
        assert all(digest(project/name)==sha for name,sha in before.items()),'Frozen native input changed while waiting'
        with (out/'build.stdout').open('w',encoding='utf8') as stdout,(out/'build.stderr').open('w',encoding='utf8') as stderr:
            child=subprocess.Popen(command,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
            process=psutil.Process(child.pid);owned[process.pid]=process.create_time();deadline=time.monotonic()+300
            report['buildStarted']=True
            while child.poll() is None:
                try:processes=[process,*process.children(recursive=True)]
                except psutil.Error:processes=[]
                for running in processes:
                    try:
                        owned[running.pid]=running.create_time()
                        report['observations'].append(dict(pid=running.pid,name=running.name(),rssMiB=running.memory_info().rss//1048576,cpuAffinity=running.cpu_affinity()))
                    except psutil.Error:pass
                if time.monotonic()>deadline:raise TimeoutError('Native bridge build exceeded 300 seconds')
                time.sleep(.1)
            report['exitCode']=child.returncode
            assert child.returncode==0,'Native bridge compilation failed; see preserved build logs'
        assert all(digest(project/name)==sha for name,sha in before.items()),'Frozen native input changed during build'
        binding=project/'native-source-binding.json';value=json.loads(binding.read_text(encoding='utf8'))
        assert value['libsignalTag']=='v'+args.sdk_version
        assert set(value['libraries'])=={'x86_64','arm64-v8a'}
        for abi,libraries in value['libraries'].items():
            for name,field in [('libsignal_ffi.so','libsignal_ffi_sha256'),('libsignalprobe.so','libsignalprobe_sha256'),
                               ('libsignal_profile_name.so','libsignal_profile_name_sha256')]:
                assert digest(project/'entry/libs'/abi/name)==libraries[field]
        report.update(passed=True,nativeBindingSha256=digest(binding),libraries=value['libraries'])
    except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
    finally:
        # Only processes observed as descendants of our Popen and still having
        # the same creation time can be terminated. Never sweep other builders.
        if child is not None and child.poll() is None:
            for pid,created in reversed(list(owned.items())):
                try:
                    process=psutil.Process(pid)
                    if process.create_time()==created:process.terminate()
                except psutil.Error:pass
            try:child.wait(15)
            except subprocess.TimeoutExpired:child.kill();child.wait(15)
        remaining=[]
        for pid,created in owned.items():
            try:
                if psutil.Process(pid).create_time()==created:remaining.append(pid)
            except psutil.Error:pass
        if lease is not None:lease.close()
        report['ownedProcessesAbsent']=not remaining
        if remaining:report.update(passed=False,remainingOwnedPids=remaining)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','buildStarted','ownedProcessesAbsent','error']}))
    return 0 if report['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
