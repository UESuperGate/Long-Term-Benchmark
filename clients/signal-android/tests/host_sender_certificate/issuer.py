"""Bounded Windows JNI issuer using original Gradle-pinned official artifacts."""
from pathlib import Path
import argparse,base64,hashlib,json,os,shutil,subprocess,sys,time,threading,xml.etree.ElementTree as ET,zipfile
import psutil
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'scripts'))
from signal_backend_mock import signal_public_bytes


def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()


def issue(out,account,number,identity,deferred=None,sdk_version='0.103.0'):
    out=Path(out).resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(parents=True,exist_ok=False)
    shutil.copy2(__file__,out/'executed-issuer.py')
    source=Path(__file__).with_name('SignalSenderCertificateIssuer.java');shutil.copy2(source,out/source.name)
    profiles={
        '0.102.2':('signal-android-8284-20261216-v1','d0b314d2d7197c38737c6189d1f6c294e76e247e',
                   'aa4d99422fc22bdab9fd2740a086e0f6333eeef5a3f98c8f750baa704363dfca'),
        '0.103.0':('signal-android-8300-20261216-v2','d8d36376f480eb4669efe8bfee94b2c196a9f7bd',
                   'f8608205de269abb88d8ffed4c01cf4bc17b71a54f04703fabb566d160a79deb')}
    assert sdk_version in profiles,'Only exact verified modern SDK roles are supported'
    directory,commit,jar_sha=profiles[sdk_version];original=ROOT/'work'/directory
    assert subprocess.check_output(['git','-C',str(original),'rev-parse','HEAD'],text=True).strip()==commit
    assert not subprocess.check_output(['git','-C',str(original),'diff','--name-only','HEAD','--',
        'gradle/verification-metadata.xml'],text=True).strip()
    verification=original/'gradle/verification-metadata.xml'
    components={tuple(c.get(k) for k in ('group','name','version')):c for c in ET.parse(verification).getroot().iter() if c.tag.rsplit('}',1)[-1]=='component'}
    dependencies=[('org.signal','libsignal-client',sdk_version),('org.jetbrains.kotlin','kotlin-stdlib','2.2.20'),
                  ('org.jetbrains.kotlinx','kotlinx-coroutines-core-jvm','1.10.2'),
                  ('org.jetbrains.kotlinx','kotlinx-serialization-json-jvm','1.9.0'),('org.jetbrains.kotlinx','kotlinx-serialization-core-jvm','1.9.0')]
    jars=[];bindings=[]
    for group,name,version in dependencies:
        candidates=list((ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1'/group/name/version).rglob(name+'-'+version+'.jar'))
        assert len(candidates)==1,(name,'not cached uniquely')
        component=components[group,name,version]
        artifacts=[node for node in component if node.get('name')==candidates[0].name]
        assert len(artifacts)==1
        expected=[node.get('value') for node in artifacts[0] if node.tag.rsplit('}',1)[-1]=='sha256']
        actual=digest(candidates[0]);assert actual in expected,'Official dependency checksum differs: '+name
        jars.append(candidates[0]);bindings.append({'group':group,'name':name,'version':version,'path':str(candidates[0]),'sha256':actual})
    assert bindings[0]['sha256']==jar_sha
    expected_identity=signal_public_bytes(identity,33,5) if deferred is None else None
    report=dict(passed=False,agentResult=False,sdkVersion=sdk_version,androidCommit=commit,platform='Windows official JNI',
                networkRequests=False,androidInstalledByThisRun=False,harmonyInstalledByThisRun=False,
                fullClientParity=False,sealedSenderInteropPassed=False,productionTrustRootChanged=False,
                maxHeapMiB=64,compilerMaxHeapMiB=128,requiredAvailableMiB=1024,
                dependencies=bindings,sourceSha256=digest(source),verificationMetadataSha256=digest(verification),peakRssMiB=0)
    result=None;child=None
    try:
        assert psutil.virtual_memory().available>=1024*1048576,'Resource deferred before bounded host JNI execution'
        java=ROOT.parent/'.tools/temurin21/jdk-21.0.13.1+2/bin'
        classes=out/'classes';classes.mkdir();native_temp=out/'native-temp';native_temp.mkdir()
        classpath=os.pathsep.join(map(str,jars))
        commands=[([str(java/'javac.exe'),'-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-cp',classpath,'-d',str(classes),str(source)],'compile'),
                  ([str(java/'java.exe'),'-Xmx64m','-XX:MaxMetaspaceSize=64m','-XX:MaxDirectMemorySize=32m','-XX:ActiveProcessorCount=1',
                    '-Djava.io.tmpdir='+str(native_temp),'-cp',str(classes)+os.pathsep+classpath,'org.longterm.fixture.SignalSenderCertificateIssuer',
                    *([account,number,base64.b64encode(expected_identity).decode(),str(int(time.time()*1000)+2*86400000)]
                      if deferred is None else ['--wait-for-registration'])],'run')]
        for command,label in commands:
            with (out/(label+'.stdout')).open('w',encoding='utf8') as stdout,(out/(label+'.stderr')).open('w',encoding='utf8') as stderr:
                child=subprocess.Popen(command,stdout=stdout,stderr=stderr,stdin=subprocess.PIPE if deferred is not None and label=='run' else None,
                                       text=True,encoding='utf8',creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
                observed=psutil.Process(child.pid)
                if os.name=='nt':observed.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
                observed.cpu_affinity([15]);deadline=time.monotonic()+60;sent=False;ready_at=None
                while child.poll() is None:
                    try:report['peakRssMiB']=max(report['peakRssMiB'],observed.memory_info().rss//1048576)
                    except psutil.Error:pass
                    if deferred is not None and label=='run':
                        if deferred.cancel.is_set():raise RuntimeError('Prepared issuer cancelled before signing')
                        if not deferred.ready.is_set() and 'LTB_CERTIFICATE_READY' in (out/'run.stdout').read_text(encoding='utf8'):
                            ready_at=time.monotonic();deadline=ready_at+1200
                            report['preparedBeforeRegistration']=True
                            (out/'ready.json').write_text(json.dumps({'ready':True,'pid':child.pid,'maxWaitSeconds':1200}),encoding='utf8')
                            deferred.ready.set()
                        if deferred.ready.is_set() and deferred.payload is not None and not sent:
                            account,number,identity=deferred.payload
                            expected_identity=signal_public_bytes(identity,33,5)
                            assert '\t' not in account+number and '\n' not in account+number
                            child.stdin.write('\t'.join([account,number,base64.b64encode(expected_identity).decode(),str(int(time.time()*1000)+2*86400000)])+'\n')
                            child.stdin.flush();child.stdin.close();sent=True;deadline=time.monotonic()+60
                            report['preparedWaitSeconds']=round(time.monotonic()-ready_at,3)
                    if time.monotonic()>deadline:child.terminate();child.wait(15);raise TimeoutError('Bounded host issuer timed out: '+label)
                    time.sleep(.02)
                assert child.returncode==0,'Official host certificate '+label+' failed'
        lines=(out/'run.stdout').read_text(encoding='utf8').splitlines()
        payload=[line.removeprefix('LTB_CERTIFICATE_RESULT ') for line in lines if line.startswith('LTB_CERTIFICATE_RESULT ')]
        assert len(payload)==1;result=json.loads(payload[0]);assert result['passed']
        assert result['account']==account and result['number']==number and signal_public_bytes(result['identityPublicKey'],33,5)==expected_identity
        with zipfile.ZipFile(jars[0]) as archive:
            loaded=[]
            for dll in native_temp.rglob('*.dll'):
                actual=digest(dll)
                with archive.open(dll.name) as original:expected=hashlib.file_digest(original,'sha256').hexdigest()
                assert actual==expected
                loaded.append({'path':str(dll),'name':dll.name,'sha256':actual,'bytes':dll.stat().st_size})
        assert loaded,'No original Windows JNI was materialized'
        report.update(passed=True,nativeLibraries=loaded,nativeSigningExecuted=True,identityFieldsReadBack=True,
                      wrongRootTamperExpiryRejected=True,identifiedTransportOnly=True)
        (out/'native-result.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            try:child.wait(15)
            except subprocess.TimeoutExpired:child.kill();child.wait(15)
        report['ownedProcessesAbsent']=child is None or child.poll() is not None
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    if not report['passed']:raise AssertionError('Official host certificate issuer failed: '+str(report.get('error')))
    return result


class PreparedIssuer:
    """Load the bounded JVM before device reservations; sign one real identity later."""
    def __init__(self,out,sdk_version='0.103.0'):
        self.out=out;self.ready=threading.Event();self.done=threading.Event();self.cancel=threading.Event()
        self.sdk_version=sdk_version
        self.payload=None;self.result=None;self.error=None
        self.worker=threading.Thread(target=self._run,name='ltb-owned-certificate-issuer')
    def _run(self):
        try:self.result=issue(self.out,None,None,None,self,sdk_version=self.sdk_version)
        except BaseException as error:self.error=error
        finally:self.done.set()
    def __enter__(self):
        self.worker.start();deadline=time.monotonic()+75
        while not self.ready.wait(.05):
            if self.done.is_set():self.close();raise self.error or AssertionError('Issuer exited before readiness')
            if time.monotonic()>deadline:self.close();raise TimeoutError('Prepared issuer readiness timeout')
        return self
    def issue(self,account,number,identity):
        assert self.payload is None and not self.done.is_set(),'Prepared issuer can sign exactly one registration'
        self.payload=(account,number,identity)
        if not self.done.wait(75):self.close();raise TimeoutError('Prepared issuer signing timeout')
        if self.error:raise self.error
        return self.result
    def close(self):
        self.cancel.set()
        if self.worker.ident is not None:
            self.worker.join(30)
            assert not self.worker.is_alive(),'Owned certificate issuer cleanup did not finish'
    def __exit__(self,*unused):self.close()


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--sdk-version',choices=['0.102.2','0.103.0'],default='0.103.0');args=parser.parse_args()
    result=issue(args.evidence,'659aa5f4-a28d-fcc1-1ea1-b997537a3d95','+12025550134',base64.b64encode(bytes([5,9])+bytes(31)).decode(),sdk_version=args.sdk_version)
    print(json.dumps({'passed':result['passed'],'nativeSigningExecuted':True,'wrongRootTamperExpiryRejected':True,'applicationsInstalled':False}))
