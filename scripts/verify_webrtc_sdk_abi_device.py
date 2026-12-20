"""Run the tiny ABI preflight on OHOS; no application installation or media."""
from pathlib import Path
import argparse,hashlib,json,shlex,subprocess
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-report',type=Path,required=True)
    p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--serial',default='127.0.0.1:15555')
    a=p.parse_args();build=json.loads(a.build_report.read_text());assert build['passed']
    binary=a.build_report.parent/'abi-check'
    assert hashlib.sha256(binary.read_bytes()).hexdigest()==build['binarySha256']
    out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    (out/'executed-script.py').write_bytes(Path(__file__).read_bytes())
    report=dict(passed=False,agentResult=False,fullClientParity=False,build=build,
                androidInstalledByThisRun=False,harmonyInstalledByThisRun=False)
    def device(*values):
        args=['shell',shlex.join(map(str,values[1:]))] if values[0]=='shell' else list(map(str,values))
        r=subprocess.run([hdc_bin(),'-t',a.serial,*args],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
        assert not r.returncode and '[Fail]' not in r.stdout,'Device command failed: '+r.stdout+r.stderr
        return r.stdout
    remote='/data/local/tmp/ltb-webrtc-cpp-abi-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]
    try:
        with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lease:
            flock(lease,LOCK_EX)
            assert device('shell','sh','-c',f'test ! -e {remote} && echo unused').strip()=='unused'
            try:
                device('file','send',binary,remote);device('shell','chmod','700',remote)
                text=device('shell',remote)
                (out/'execution.txt').write_text(text,encoding='utf8')
                assert 'OHOS C++ ABI __n1: ohos-runtime!' in text
                report['passed']=True
            finally:
                errors=[]
                try:device('shell','rm','-f',remote)
                except Exception as error:errors.append(str(error))
                try:report['remoteArtifactsAbsent']=device('shell','sh','-c',f'test ! -e {remote} && echo absent').strip()=='absent'
                except Exception as error:errors.append(str(error));report['remoteArtifactsAbsent']=False
                report['cleanupErrors']=errors
                if errors or not report['remoteArtifactsAbsent']:
                    report['passed']=False
                    raise RuntimeError('Native ABI preflight cleanup failed')
    except BaseException as error:report.update(passed=False,error=str(error));raise
    finally:(out/'report.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(dict(passed=report['passed'],remoteArtifactsAbsent=report['remoteArtifactsAbsent'])))


if __name__=='__main__':main()
