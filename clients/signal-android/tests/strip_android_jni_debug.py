"""Remove only JNI debugging sections, proving the retained ELF runtime image."""
from pathlib import Path
import argparse,hashlib,json,shutil,subprocess,sys,time
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'clients/element-x-android/tests'))
from elf_runtime_image import runtime_image,digest

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--native-build-report',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();original=args.native_build_report.resolve();out=args.evidence.resolve()
    assert original.is_relative_to(ROOT/'audits') and out.is_relative_to(ROOT/'audits') and not out.exists()
    built=json.loads(original.read_text(encoding='utf8'))
    assert built['passed'] and built['buildStarted'] and built['kind']=='controlled-Android-JNI'
    out.mkdir();shutil.copy2(__file__,out/'executed-stripper.py')
    shutil.copy2(ROOT/'clients/element-x-android/tests/elf_runtime_image.py',out/'executed-elf-runtime-image.py')
    owner=psutil.Process();owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);owner.cpu_affinity([0])
    tool=ROOT/'work/signal-android-build-tools/sdk/ndk/28.0.13004108/toolchains/llvm/prebuilt/windows-x86_64/bin/llvm-strip.exe'
    report=dict(passed=False,agentResult=False,deviceOperationsStarted=False,rawBuildReportSha256=digest(original),
        stripToolSha256=digest(tool),debugOnly=True,observations=[],artifacts=[],nativeExecutionProved=False)
    derived=json.loads(json.dumps(built));child=None
    try:
        report['toolVersion']=subprocess.check_output([str(tool),'--version'],text=True,encoding='utf8').strip()
        for key in ['artifact','testingArtifact']:
            if key not in built:continue
            entry=built[key];before=Path(entry['path']);assert digest(before)==entry['sha256']
            after=out/before.name;start=time.monotonic()
            with (out/(key+'.stdout')).open('w',encoding='utf8') as stdout,(out/(key+'.stderr')).open('w',encoding='utf8') as stderr:
                child=subprocess.Popen([str(tool),'--strip-debug','-o',str(after),str(before)],stdout=stdout,stderr=stderr,
                    creationflags=subprocess.CREATE_NO_WINDOW)
                process=psutil.Process(child.pid)
                while child.poll() is None:
                    try:report['observations'].append(dict(pid=child.pid,affinity=process.cpu_affinity(),rssMiB=process.memory_info().rss//1048576))
                    except psutil.Error:pass
                    assert time.monotonic()-start<120,'Bounded debug stripping timeout'
                    time.sleep(.05)
            assert child.returncode==0 and after.is_file()
            raw=runtime_image(before);stripped=runtime_image(after);assert raw==stripped,'ELF runtime image changed'
            (out/(key+'-runtime-image.json')).write_text(json.dumps(raw,indent=2),encoding='utf8')
            derived[key]=dict(path=str(after),sha256=digest(after),bytes=after.stat().st_size)
            report['artifacts'].append(dict(kind=key,before=entry,after=derived[key],runtimeImageEqual=True,
                programHeadersAndAllAllocatedSectionsEqual=True,allPtLoadGapsProved=False))
        assert report['observations'] and all(len(row['affinity'])==1 for row in report['observations'])
        report['passed']=True
        derived['profile']=built['profile']+'; only non-allocated debug sections stripped with runtime identity verification'
        derived['derivedFromRawBuildReportSha256']=digest(original)
        derived['postBuildDebugStripRuntimeIdentityVerified']=True
        (out/'native-build-report.json').write_text(json.dumps(derived,indent=2),encoding='utf8')
    except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
    finally:
        if child is not None and child.poll() is None:child.terminate();child.wait(10)
        report['ownedProcessesAbsent']=child is None or child.poll() is not None
        report['passed']=bool(report['passed'] and report['ownedProcessesAbsent'])
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','error','ownedProcessesAbsent','artifacts']}))
    return 0 if report['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
