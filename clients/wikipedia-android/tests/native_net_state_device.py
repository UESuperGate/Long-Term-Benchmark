"""Read native NetConn capabilities without installing or starting an application."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import psutil

ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import flock,lock_path,LOCK_EX
from ltb_paths import hdc_bin
parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=Path(__file__).with_name('native_net_state.c');shutil.copy2(source,out/source.name)
sdk=Path('D:/Envs/Huawei/Sdk/default/openharmony/native');binary=out/'net-state';serial='127.0.0.1:15555'
remote='/data/local/tmp/ltb-wiki-netcaps-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]
assert re.fullmatch(r'/data/local/tmp/ltb-wiki-netcaps-[a-f0-9]{16}',remote)
report={'readOnlySystemQuery':True,'applicationInstalled':False,'workSchedulerInvoked':False,
        'groupOrNetworkOrPolicyChanged':False,'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
attempted=False;started=time.monotonic()
def command(*parts):
    result=subprocess.run([str(hdc_bin()),'-t',serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=25)
    assert result.returncode==0 and '[Fail]' not in result.stdout,'HDC operation failed'
    return result.stdout
try:
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lease:
        flock(build_lease,LOCK_EX)
        own=psutil.Process();own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);own.cpu_affinity([own.cpu_affinity()[0]])
        compile_command=[str(sdk/'llvm/bin/clang.exe'),'--target=x86_64-linux-ohos','--sysroot='+str(sdk/'sysroot'),'-O1','-g0','-fPIC','-pie','-Wl,--dynamic-linker=/lib/ld-musl-x86_64.so.1',str(source),'-lnet_connection','-o',str(binary)]
        with (out/'build.log').open('w',encoding='utf8') as log:result=subprocess.run(compile_command,stdout=log,stderr=subprocess.STDOUT)
        assert result.returncode==0,'Native query compilation failed; see build.log'
    with lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        try:
            presence=command('shell',"if [ -e '"+remote+"' ]; then echo PRESENT; else echo ABSENT; fi")
            assert presence.strip()=='ABSENT','Preserving an existing remote artifact'
            attempted=True;command('file','send',str(binary),remote)
            command('shell','chmod','700',remote) # only this round's confirmed-new query executable
            result=subprocess.run([str(hdc_bin()),'-t',serial,'shell',remote+'; echo LTB_NATIVE_RC:$?'],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=25)
            raw=result.stdout+result.stderr
            safe=re.sub(r'(?im)^.*(?:token|password|cookie|authorization).*$','[REDACTED]',raw)
            (out/'native-output-redacted.txt').write_text(safe,encoding='utf8')
            report['nativeShellExitMarker']=next((line for line in raw.splitlines() if line.startswith('LTB_NATIVE_RC:')),None)
            assert report['nativeShellExitMarker']=='LTB_NATIVE_RC:0','Native query did not exit successfully'
            payloads=[line for line in raw.splitlines() if line.startswith('{') and line.endswith('}')]
            assert len(payloads)==1,'Native query JSON was missing or ambiguous'
            measurement=json.loads(payloads[0])
            report['measurement']=measurement
            report['querySucceeded']=all(measurement[name]==0 for name in ['hasDefaultReturnCode','defaultReturnCode','meteredReturnCode','capabilitiesReturnCode'])
        finally:
            if attempted:
                try:command('shell','rm','-f',remote)
                finally:
                    report['remoteArtifactAbsenceVerified']=command('shell',"if [ -e '"+remote+"' ]; then echo PRESENT; else echo ABSENT; fi").strip()=='ABSENT'
except Exception as error:report['errorType']=type(error).__name__;report['error']=str(error)
finally:
    report['seconds']=round(time.monotonic()-started,3)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
if report.get('error') or not report.get('remoteArtifactAbsenceVerified'):raise SystemExit(1)
