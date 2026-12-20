"""Actual original-SDK certificate oracle; never rewrites client state or crypto."""
from pathlib import Path
import argparse, base64, hashlib, json, re, shutil, subprocess, sys, time
import psutil

ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from signal_backend_mock import signal_public_bytes

TARGET='org.thoughtcrime.securesms'
OBSERVER='org.longterm.signal.sendercertref830'
TARGET_SHA='ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc'
OBSERVER_SHA='dbb09328f5a6d78dcd6324db7740eb1ba34e13b9fc6bcdceeda2486b9f1ac83f'


def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()


def packages(command):
    rows=command('shell','pm','list','packages').splitlines()
    assert 'package:android' in rows and all(row.startswith('package:') for row in rows)
    return {row.removeprefix('package:') for row in rows}


def installed_identity(command,package,expected):
    paths=command('shell','pm','path',package).splitlines()
    assert len(paths)==1 and paths[0].startswith('package:/data/app/')
    path=paths[0][8:]
    assert re.fullmatch(r'/[A-Za-z0-9_./~+=-]+',path)
    assert command('shell','sha256sum',path).split()[0]==expected


def issue_for_installed_target(command,out,account,number,identity,*,registered_account_bound):
    """Caller owns the Android lease and keeps its original APK until its finally."""
    out=Path(out).resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(parents=True,exist_ok=False)
    shutil.copy2(__file__,out/'executed-oracle.py')
    build=ROOT/'audits/native_dependency_migration_20261210/android-sender-certificate-reference-prepare-20261217-v1/report.json'
    metadata=json.loads(build.read_text());shutil.copy2(build,out/'observer-build-reference.json')
    assert metadata['passed'] and metadata['sameCertificateVerified'] and metadata['targetApkSha256']==TARGET_SHA
    assert metadata['originalCertificateSha256']=='3ec6690a93236768c2ba592594927c0c482c62ef18a28bb6de84ab276ec1300f'
    observer=Path(metadata['artifact']['path']);assert digest(observer)==OBSERVER_SHA
    frozen=out/'observer.apk';shutil.copy2(observer,frozen);assert digest(frozen)==OBSERVER_SHA
    assert re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',account)
    assert re.fullmatch(r'\+[1-9][0-9]{7,14}',number)
    expected_identity=signal_public_bytes(identity,33,5)
    before=packages(command);assert TARGET in before and OBSERVER not in before
    (out/'packages-before.json').write_text(json.dumps(sorted(before),indent=2),encoding='utf8')
    installed_identity(command,TARGET,TARGET_SHA)
    report=dict(passed=False,agentResult=False,cryptoImplementationCopied=False,parentOwnsTarget=True,
                registeredAccountBound=registered_account_bound,originalApkSha256=TARGET_SHA,observerApkSha256=OBSERVER_SHA,
                sealedSenderInteropPassed=False,productionTrustRootChanged=False,helperAbsenceVerified=False)
    attempted=False;result=None
    try:
        assert psutil.virtual_memory().available>=2048*1048576,'Resource deferred before oracle installation'
        attempted=True
        (out/'ownership.json').write_text(json.dumps({'observerInstallAttempted':True,'preexistingObserver':False,'package':OBSERVER,'apkSha256':OBSERVER_SHA}),encoding='utf8')
        assert 'Success' in command('install',str(frozen))
        installed_identity(command,OBSERVER,OBSERVER_SHA)
        command('shell','am','force-stop',TARGET)
        expiry=int(time.time()*1000)+2*86400000
        output=command('shell','am','instrument','-w','-e','mode','issue','-e','account',account,
                       '-e','number',number,'-e','identity',base64.b64encode(expected_identity).decode(),
                       '-e','expirationMs',str(expiry),OBSERVER+'/.SenderCertificateReference')
        (out/'instrumentation.stdout').write_text(output,encoding='utf8')
        payload=command('shell','run-as',TARGET,'cat','files/sender-certificate-reference-result.json')
        (out/'native-result.json').write_text(payload,encoding='utf8');result=json.loads(payload)
        assert 'INSTRUMENTATION_CODE: -1' in output
        assert result['passed'] and result['mode']=='issue' and result['cryptoImplementation']=='frozen-target-apk-reflection-only'
        assert all(result[key] for key in ['privateBorrowCleared','serverChainValidated','validChainsValidated','wrongRootRejected','expiredRejected','tamperRejected'])
        assert result['account']==account and result['number']==number and result['expirationMs']==expiry
        assert signal_public_bytes(result['identityPublicKey'],33,5)==expected_identity
        assert len(base64.b64decode(result['rootPublicKey'],validate=True))==33
        for key in ['serverCertificate','senderCertificate','senderCertificateAciOnly']:
            assert 40<=len(base64.b64decode(result[key],validate=True))<4096
        report.update(passed=True,nativeCertificateSigningExecuted=True,wrongRootTamperExpiryRejected=True,
                      resultSha256=hashlib.sha256(payload.encode()).hexdigest(),identifiedTransportOnly=True)
    except BaseException as error:
        report.update(errorType=type(error).__name__,error=str(error))
    finally:
        if attempted:
            try:command('shell','am','force-stop',OBSERVER)
            except BaseException as error:report['helperForceStopError']=type(error).__name__
            try:report['helperUninstallAcknowledged']='Success' in command('uninstall',OBSERVER)
            except BaseException as error:report['helperUninstallError']=type(error).__name__
            try:report['helperAbsenceVerified']=OBSERVER not in packages(command)
            except BaseException as error:report['helperAbsenceError']=type(error).__name__
        report['passed']=bool(report['passed'] and report['helperAbsenceVerified'])
        report['observerInstallAttempted']=attempted
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    if not report['passed']:raise AssertionError('Original native certificate oracle failed: '+str(report.get('errorType','cleanup')))
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(parents=True,exist_ok=False)
    adb=Path('D:/Envs/Android/Sdk/platform-tools/adb.exe');serial='emulator-5554'
    def command(*values):
        result=subprocess.run([str(adb),'-s',serial,*values],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
        assert result.returncode==0,'Android certificate command failed';return result.stdout
    report=dict(passed=False,agentResult=False,standalonePublicInputOracle=True,registeredAccountBound=False)
    attempted=False
    with lock_path('ltb-android-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        try:
            assert TARGET not in packages(command) and OBSERVER not in packages(command)
            apk=ROOT/'audits/native_dependency_migration_20261210/signal-android-8300-controlled-both-native-build-20261217-v1/Signal-Android-play-prod-x86_64-debug-8.30.0.apk'
            assert digest(apk)==TARGET_SHA and psutil.virtual_memory().available>=2048*1048576
            attempted=True;assert 'Success' in command('install',str(apk))
            # Public X25519 basepoint input; actual registered account binding is
            # separately required in the paired-device runner.
            identity=base64.b64encode(bytes([5,9])+bytes(31)).decode()
            result=issue_for_installed_target(command,out/'oracle','659aa5f4-a28d-fcc1-1ea1-b997537a3d95','+12025550134',identity,registered_account_bound=False)
            report.update(passed=True,nativeCertificateSigningExecuted=True,wrongRootTamperExpiryRejected=True)
        except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
        finally:
            if attempted:
                try:command('shell','am','force-stop',TARGET)
                except BaseException as error:report['forceStopError']=type(error).__name__
                try:report['uninstallAcknowledged']='Success' in command('uninstall',TARGET)
                except BaseException as error:report['uninstallError']=type(error).__name__
                try:report['absenceVerified']=TARGET not in packages(command) and OBSERVER not in packages(command)
                except BaseException as error:report['absenceError']=type(error).__name__
            report['passed']=bool(report['passed'] and report.get('absenceVerified'))
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','nativeCertificateSigningExecuted','absenceVerified','errorType','error']}))
    return 0 if report['passed'] else 1


if __name__=='__main__':raise SystemExit(main())
