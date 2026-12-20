"""Package a real fixture JNI into an isolated same-version Maven repository.

Only explicitly built x86_64 production/testing JNI entries can change.
This is explicitly a test network configuration adapter, never an upstream APK.
"""
from pathlib import Path
import argparse, copy, hashlib, json, shutil
import subprocess
from zipfile import ZipFile
from signal_fixture_verification import artifact_checksum

ROOT=Path(__file__).resolve().parents[1]
JNI='jni/x86_64/libsignal_jni.so'
TESTING_JNI='jni/x86_64/libsignal_jni_testing.so'


def digest_file(path,algorithm='sha256'):
    with path.open('rb') as stream:return hashlib.file_digest(stream,algorithm).hexdigest()


def rewrite_aar(original, library, output, testing_library=None):
    before={};after={}
    replacements={JNI:library}
    if testing_library is not None: replacements[TESTING_JNI]=testing_library
    with ZipFile(original) as source:
        names=source.namelist()
        assert len(names)==len(set(names)) and all(names.count(name)==1 for name in replacements), 'Ambiguous native library entries'
        with ZipFile(output,'w') as target:
            for info in source.infolist():
                with source.open(info) as entry:
                    before[info.filename]=hashlib.file_digest(entry,'sha256').hexdigest()
                with target.open(copy.copy(info),'w') as destination:
                    if info.filename in replacements:
                        with replacements[info.filename].open('rb') as entry:shutil.copyfileobj(entry,destination,1024*1024)
                    else:
                        with source.open(info) as entry:shutil.copyfileobj(entry,destination,1024*1024)
    with ZipFile(output) as result:
        for info in result.infolist():
            with result.open(info) as entry:after[info.filename]=hashlib.file_digest(entry,'sha256').hexdigest()
    assert before.keys()==after.keys()
    assert all(after[name]==digest_file(path) for name,path in replacements.items())
    assert all(after[name]==value for name,value in before.items() if name not in replacements)
    return [dict(path=name,beforeSha256=before[name],afterSha256=after[name],changed=before[name]!=after[name]) for name in before]


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--native-build-report',type=Path,required=True)
    p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--android-project',type=Path,help='Verified exact local checkout containing the original committed verification metadata')
    a=p.parse_args();build=json.loads(a.native_build_report.read_text())
    assert build['passed'] and build['buildStarted'] and build['kind']=='controlled-Android-JNI'
    binding=build['binding'];library=Path(build['artifact']['path'])
    assert digest_file(library)==build['artifact']['sha256']
    with library.open('rb') as stream:assert stream.read(4)==b'\x7fELF'
    testing_library=None
    if build.get('includeTesting'):
        testing=build['testingArtifact'];testing_library=Path(testing['path'])
        assert testing_library.name=='libsignal_jni_testing.so' and digest_file(testing_library)==testing['sha256']
        with testing_library.open('rb') as stream:assert stream.read(4)==b'\x7fELF'
    version=binding['sdkVersion'];cache=ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1/org.signal/libsignal-android'/version
    android_commit={
        '0.99.2':'e3a7a9c8764bf5961bbbb54f5d72d1056dd3974e',
        '0.100.0':'64fa9f50a38fecb088135fd0200c331fe0686bd3',
        '0.101.1':'15e5d644924352fa03900969ad6de0e648e5e2d0',
        '0.102.2':'c6e21632f6abb16f1e8ccc303201b68d5d700353',
        '0.103.0':'d8d36376f480eb4669efe8bfee94b2c196a9f7bd',
        '0.105.0':'c7e7cc5186dda16f4aafdbb4f3d1ef477586d100',
        '0.105.4':'3f913a5186f73fbca29c298f7437cb5beb4d5eb6',
    }[version]
    android_source=(a.android_project.resolve() if a.android_project else ROOT/'_sources/full_client_inventory/signal-android.git')
    if a.android_project:
        assert android_source.is_relative_to(ROOT/'work')
        assert subprocess.check_output(['git','-C',str(android_source),'rev-parse','HEAD'],text=True).strip()==android_commit
    verification=subprocess.check_output(['git','--no-lazy-fetch','-C',str(android_source),'show',android_commit+':gradle/verification-metadata.xml'])
    def only(suffix):
        files=list(cache.rglob('*'+suffix))
        if suffix in ('.aar','.module'):
            expected=artifact_checksum(verification,version,'libsignal-android-'+version+suffix)
            files=[path for path in files if digest_file(path)==expected]
        assert files and len({digest_file(path) for path in files})==1, 'Original pinned artifact absent or ambiguous: '+suffix
        return files[0]
    original=only('.aar');pom=only('.pom');module=only('.module')
    metadata=json.loads(module.read_text())
    assert metadata['component']==dict(group='org.signal',module='libsignal-android',version=version,
                                       attributes={'org.gradle.status':'release'})
    original_sha=digest_file(original)
    published=[file for variant in metadata['variants'] for file in variant.get('files',[]) if file['name'].endswith('.aar')]
    assert published and all(file['sha256']==original_sha for file in published)
    out=a.evidence.resolve();assert out.is_relative_to(ROOT/'audits') and not out.exists();out.mkdir(parents=True)
    shutil.copyfile(__file__,out/'executed-script.py')
    repo=out/'repository';coordinate=repo/'org/signal/libsignal-android'/version;coordinate.mkdir(parents=True)
    target=coordinate/original.name
    entries=rewrite_aar(original,library,target,testing_library)
    checksums={algorithm:digest_file(target,algorithm) for algorithm in ['sha512','sha256','sha1','md5']}
    for file in published:
        file.update(checksums,size=target.stat().st_size)
    shutil.copyfile(pom,coordinate/pom.name)
    (coordinate/module.name).write_text(json.dumps(metadata,indent=2))
    for file in list(coordinate.iterdir()):
        for algorithm in ['sha256','sha1']:
            (coordinate/(file.name+'.'+algorithm)).write_text(digest_file(file,algorithm))
    (out/'aar-entry-binding.json').write_text(json.dumps(entries,indent=2))
    init=out/'native-fixture.init.gradle'
    init.write_text('''// Isolated test fixture. Resolve ONLY this exact SDK module locally.
gradle.settingsEvaluated { settings ->
    def fixtureRepository = settings.dependencyResolutionManagement.repositories.maven {
        name = "LtbControlledNativeSignal"
        url = new File(__REPOSITORY__).toURI()
        metadataSources { gradleMetadata(); mavenPom() }
    }
    settings.dependencyResolutionManagement.repositories.exclusiveContent {
        forRepositories(fixtureRepository)
        filter { includeVersion("org.signal", "libsignal-android", __VERSION__) }
    }
}
'''.replace('__REPOSITORY__',json.dumps(repo.as_posix())).replace('__VERSION__',json.dumps(version)))
    report=dict(passed=True,packagedOnly=True,nativeBuild=build,repository=str(repo),initScript=str(init),
        upstreamAarSha256=original_sha,fixtureAarSha256=checksums['sha256'],
        modifiedEntries=[entry['path'] for entry in entries if entry['changed']],
        originalPomUnchanged=True,classesJarUnchanged=True,remainingAbisUnchanged=True,
        testingJniPatched=testing_library is not None,
        gradleResolutionPass=False,apkBuilt=False,nativeTlsPass=False,
        fullClientParity=False,fullApplicationVersionBound=False,agentResult=False)
    (out/'report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report))


if __name__=='__main__':main()
