"""Fetch only the exact SDK artifacts pinned by the original Android checkout."""
from pathlib import Path
import argparse,hashlib,json,os,shutil,subprocess,time,urllib.error,urllib.request
import xml.etree.ElementTree as ET
import psutil
from signal_fixture_verification import artifact_checksum

ROOT=Path(__file__).resolve().parents[1]

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--android-project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();source=args.android_project.resolve();out=args.evidence.resolve()
    assert source.is_relative_to(ROOT/'work') and out.is_relative_to(ROOT/'audits') and not out.exists()
    commit='d0b314d2d7197c38737c6189d1f6c294e76e247e';version='0.102.2'
    assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==commit
    assert not subprocess.check_output(['git','-C',str(source),'diff','--name-only','HEAD','--',
        'settings.gradle.kts','gradle/verification-metadata.xml'],text=True).strip()
    verification=(source/'gradle/verification-metadata.xml').read_bytes()
    settings=(source/'settings.gradle.kts').read_text(encoding='utf8')
    assert 'mavenCentral()' in settings and 'https://build-artifacts.signal.org/libraries/maven/' in settings
    out.mkdir();shutil.copy2(__file__,out/'executed-fetcher.py')
    owner=psutil.Process();owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);owner.cpu_affinity([14])
    report=dict(passed=False,agentResult=False,deviceOperationsStarted=False,androidCommit=commit,sdkVersion=version,
        verificationSha256=hashlib.sha256(verification).hexdigest(),artifacts=[],errors=[],
        dependencyTransferSocketTimeoutSeconds=90,dependencyTransferDeadlineSeconds=1200,
        nativeBenchmarkTimeoutsChanged=False)
    def save():
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    save()
    cache=ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1/org.signal'
    for module,suffix in [('libsignal-android','aar'),('libsignal-client','jar')]:
        for extension in ['module',suffix,'pom']:
            name=module+'-'+version+'.'+extension
            expected=artifact_checksum(verification,version,name,module=module) if extension!='pom' else None
            existing=[p for p in (cache/module/version).rglob(name)
                if expected is not None and hashlib.sha256(p.read_bytes()).hexdigest()==expected]
            if existing:
                report['artifacts'].append(dict(name=name,source='existing-verified-cache',sha256=expected,pinned=True));save();continue
            temporary=out/(name+'.partial');downloaded=False
            for origin in ['https://build-artifacts.signal.org/libraries/maven/','https://repo.maven.apache.org/maven2/']:
                url=origin+'org/signal/'+module+'/'+version+'/'+name
                try:
                    digest=hashlib.sha256();sha1=hashlib.sha1();size=0;deadline=time.monotonic()+1200
                    report['currentDownload']=dict(name=name,origin=origin,bytes=0);save()
                    with urllib.request.urlopen(url,timeout=90) as response,temporary.open('wb') as target:
                        assert response.status==200
                        while True:
                            chunk=response.read(1024*1024)
                            if not chunk:break
                            size+=len(chunk);assert size<=256*1024*1024 and time.monotonic()<deadline
                            target.write(chunk);digest.update(chunk);sha1.update(chunk)
                            report['currentDownload']['bytes']=size
                            if size%(8*1024*1024)==0:save()
                    if expected is not None:assert digest.hexdigest()==expected,'Original pinned checksum mismatch'
                    else:
                        pom=ET.parse(temporary).getroot();ns={'p':'http://maven.apache.org/POM/4.0.0'}
                        for field,value in [('groupId','org.signal'),('artifactId',module),('version',version)]:
                            assert pom.findtext('p:'+field,namespaces=ns)==value,'Unexpected original POM coordinate'
                    destination=cache/module/version/sha1.hexdigest()/name
                    destination.parent.mkdir(parents=True,exist_ok=True)
                    assert not destination.exists() or hashlib.sha256(destination.read_bytes()).hexdigest()==digest.hexdigest()
                    if not destination.exists():shutil.copyfile(temporary,destination)
                    assert hashlib.sha256(destination.read_bytes()).hexdigest()==digest.hexdigest()
                    report['artifacts'].append(dict(name=name,url=url,bytes=size,sha256=digest.hexdigest(),
                        pinned=expected is not None,pomCoordinateVerified=extension=='pom'))
                    temporary.unlink();downloaded=True;break
                except Exception as error:
                    report['errors'].append(dict(name=name,origin=origin,errorType=type(error).__name__,
                        httpStatus=error.code if isinstance(error,urllib.error.HTTPError) else None,
                        originalChecksumMismatch=isinstance(error,AssertionError)))
                    if temporary.exists():temporary.unlink()
                    save()
            if not downloaded:report['errors'].append(dict(name=name,unresolved=True))
            save()
    report['passed']=len(report['artifacts'])==6
    report['external429Observed']=any(row.get('httpStatus')==429 for row in report['errors'])
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(dict(passed=report['passed'],verifiedArtifacts=len(report['artifacts']),
        external429Observed=report['external429Observed'])))
    return 0 if report['passed'] else 1

if __name__=='__main__':raise SystemExit(main())
