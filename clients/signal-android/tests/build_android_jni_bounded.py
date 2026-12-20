"""Bound real Signal Android JNI or application builds; no device operations."""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess, sys, time
import psutil

ROOT=Path(__file__).resolve().parents[3]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--application-role',choices=['task07_base','task07_final'])
    parser.add_argument('--native-fixture-report',type=Path)
    parser.add_argument('--controlled-output',type=Path)
    args=parser.parse_args();out=args.evidence.resolve();project=args.project.resolve()
    assert project.is_relative_to(ROOT/'work') and out.is_relative_to(ROOT/'audits') and not out.exists()
    if args.application_role:
        assert args.native_fixture_report and args.controlled_output
        assert args.controlled_output.resolve().is_relative_to(ROOT/'work')
    out.mkdir();shutil.copy2(__file__,out/'executed-launcher.py')
    report=dict(passed=False,agentResult=False,deviceOperationsStarted=False,requiredAvailableMiB=4096,
        cargoJobs=1,cmakeJobs=1,cpuCount=1,applicationRole=args.application_role,observations=[])
    child=None;known={};started=time.monotonic()
    try:
        owner=psutil.Process();owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);owner.cpu_affinity([0])
        report['availableBeforeMiB']=psutil.virtual_memory().available//1048576
        assert report['availableBeforeMiB']>=4096,'Resource deferred before build'
        env=dict(os.environ);env['CMAKE_BUILD_PARALLEL_LEVEL']='1'
        result_directory=out/('application-build' if args.application_role else 'native-build')
        if args.application_role:
            command=[sys.executable,str(ROOT/'scripts/build_signal_android.py'),'--role',args.application_role,
                '--project',str(project),'--evidence',str(result_directory),'--reuse-project','--heap-gb','4','--workers','1',
                '--controlled-resources',str(ROOT/'work/signal-android-local-tls-20261215/resources'),
                '--controlled-output',str(args.controlled_output.resolve()),
                '--controlled-native-report',str(args.native_fixture_report.resolve())]
        else:
            command=[sys.executable,str(ROOT/'scripts/build_signal_android_native_fixture.py'),
                '--project',str(project),'--evidence',str(result_directory),'--include-testing']
        report['command']=command
        with (out/'launcher.stdout').open('w',encoding='utf8') as stdout,(out/'launcher.stderr').open('w',encoding='utf8') as stderr:
            child=subprocess.Popen(command,cwd=ROOT,env=env,stdout=stdout,stderr=stderr,
                creationflags=subprocess.CREATE_NO_WINDOW)
            observed=psutil.Process(child.pid);known[(observed.pid,observed.create_time())]=observed
            while child.poll() is None:
                rows=[]
                try:processes=[observed]+observed.children(recursive=True)
                except psutil.Error:processes=[]
                for process in processes:
                    try:
                        known[(process.pid,process.create_time())]=process
                        rows.append(dict(pid=process.pid,name=process.name(),rssMiB=process.memory_info().rss//1048576,
                            affinity=process.cpu_affinity(),heapArguments=[value for value in process.cmdline()
                                if value.startswith(('-Xmx','-XX:MaxMetaspaceSize='))]))
                    except psutil.Error:pass
                report['observations'].append(dict(seconds=round(time.monotonic()-started,1),
                    availableMiB=psutil.virtual_memory().available//1048576,processes=rows))
                (out/'progress.json').write_text(json.dumps(dict(phase='building-original-Android-application' if args.application_role else 'building-real-Android-JNI',
                    elapsedSeconds=round(time.monotonic()-started,1),timeUtc=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()))),encoding='utf8')
                assert time.monotonic()-started<2700,'Bounded build exceeded 45 minutes'
                time.sleep(2)
        result=json.loads((result_directory/'report.json').read_text(encoding='utf8'))
        version=result['controlledNativeSdk']['nativeBuild']['binding']['sdkVersion'] if args.application_role else result['binding']['sdkVersion']
        report.update(exitCode=child.returncode,sdkVersion=version,
            nativeReportSha256=hashlib.sha256((result_directory/'report.json').read_bytes()).hexdigest())
        report['resourceLimitsObservedMatch']=bool(report['observations']) and all(
            len(row['affinity'])==1 for sample in report['observations'] for row in sample['processes'])
        report['passed']=child.returncode==0 and result['passed'] and report['resourceLimitsObservedMatch']
    except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
    finally:
        alive=[process for process in known.values() if process.is_running()]
        for process in reversed(alive):
            try:process.terminate()
            except psutil.NoSuchProcess:pass
        _,remaining=psutil.wait_procs(alive,timeout=10)
        for process in remaining:
            try:process.kill()
            except psutil.NoSuchProcess:pass
        psutil.wait_procs(remaining,timeout=10)
        report['ownedProcessesAbsent']=all(not process.is_running() for process in known.values())
        report['seconds']=round(time.monotonic()-started,3)
        report['passed']=bool(report['passed'] and report['ownedProcessesAbsent'])
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','sdkVersion','error','ownedProcessesAbsent','seconds']}))
    return 0 if report['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
