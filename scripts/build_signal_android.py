"""Build an exact accepted Signal Android role on Windows without changing its source."""
from pathlib import Path
import argparse, hashlib, json, os, re, shutil, subprocess, sys, time, tomllib
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
from ltb_filelock import flock, lock_path, LOCK_EX
from ltb_paths import android_sdk
from signal_fixture_verification import reviewed_overlay, temporary_reviewed_overlay

ROLES = {
    'sig03_base': ('v8.22.2', 'e3a7a9c8764bf5961bbbb54f5d72d1056dd3974e'),
    'sig03_final': ('v8.23.0', '64fa9f50a38fecb088135fd0200c331fe0686bd3'),
    'sig06_base': ('v8.26.4', '15e5d644924352fa03900969ad6de0e648e5e2d0'),
    'sig06_final': ('v8.28.0', 'c6e21632f6abb16f1e8ccc303201b68d5d700353'),
    'task07_base': ('v8.28.4', 'd0b314d2d7197c38737c6189d1f6c294e76e247e'),
    'task07_final': ('v8.30.0', 'd8d36376f480eb4669efe8bfee94b2c196a9f7bd'),
    'sig08_base': ('v8.30.3', '9a8f9ba79a3218ba2bddab1dabe7d23bae4cbc66'),
    'sig09_base': ('v8.31.2', '142bdc57c92215917074dea02500b2bc04d2c072'),
    'sig08_09_final': ('v8.34.0', '6932f89caf00082b66e2dfb0ba37809b7ead988c'),
}

def main():
    if os.name=='nt':
        import psutil
        build_process=psutil.Process()
        build_process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
        build_process.cpu_affinity(build_process.cpu_affinity()[:1])
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--role', choices=ROLES, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--reuse-project', action='store_true', help='Resume the same verified exact checkout and build cache')
    parser.add_argument('--heap-gb', type=int, choices=range(2, 7), default=3)
    parser.add_argument('--workers', type=int, choices=(1, 2), default=1)
    parser.add_argument('--controlled-resources', type=Path, help='Loopback-only resource overlay with raw/whisper.store')
    parser.add_argument('--controlled-output', type=Path, help='Separate output directory outside the frozen checkout')
    parser.add_argument('--controlled-native-report', type=Path, help='Explicit same-version fixture JNI Maven package receipt')
    parser.add_argument('--reuse-controlled-cache-report', type=Path, help='Reuse a verified same-source fixture output cache and its recent build timestamp')
    parser.add_argument('--controlled-port', type=int, default=18784, help='Android loopback TLS port; Harmony uses separate HTTP 18783')
    parser.add_argument('--prepare-only', action='store_true', help='Verify sources and freeze build inputs without requesting the build lease')
    args = parser.parse_args()
    if bool(args.controlled_resources) != bool(args.controlled_output):
        parser.error('Use --controlled-resources and --controlled-output together')
    if args.controlled_native_report and not args.controlled_resources:
        parser.error('A controlled native SDK requires the isolated TLS resources and output directory')
    if args.reuse_controlled_cache_report and not (args.controlled_resources and args.reuse_project):
        parser.error('A reviewed controlled cache requires the same checkout and controlled output')
    if not 1024 <= args.controlled_port <= 65535:
        parser.error('--controlled-port must be a nonprivileged loopback port')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
    shutil.copyfile(__file__,out/'executed-build-script.py')
    shutil.copyfile(ROOT/'scripts/signal_fixture_verification.py',out/'executed-verification-helper.py')
    project = args.project.resolve()
    assert project.is_relative_to(ROOT/'work') and (args.reuse_project or not project.exists())
    ref, commit = ROLES[args.role]
    repository = ROOT/'_sources/full_client_inventory/signal-android.git'
    report = {'passed': False, 'agentResult': False, 'fullClientParity': False, 'role': args.role,
              'buildStarted': False,
              'androidRef': ref, 'androidCommit': commit, 'variant': 'playProdDebug',
              'controlledServiceOverlay': False, 'project': str(project)}
    def run(command, log, **options):
        with (out/log).open('w', encoding='utf8') as stream:
            result = subprocess.run([str(value) for value in command], stdout=stream, stderr=subprocess.STDOUT, **options)
        if result.returncode: raise RuntimeError(f'{log} exited {result.returncode}')
    try:
        assert subprocess.check_output(['git','--no-lazy-fetch','-C',str(repository),'rev-parse',commit+'^{commit}'], text=True).strip() == commit
        # An independent local clone retains the real Git metadata used by the
        # upstream build for version/hash/time; the inventory repository is read-only.
        if not args.reuse_project:
            run(['git','clone','--shared','--no-checkout',repository,project], 'clone.log')
        # The inventory intentionally keeps large blobs lazy. Hydrate those
        # objects into this independent clone from the official upstream.
        if not args.reuse_project:
            run(['git','-C',project,'remote','set-url','origin','https://github.com/signalapp/Signal-Android.git'], 'origin.log')
            run(['git','-C',project,'config','remote.origin.promisor','true'], 'promisor.log')
            run(['git','-C',project,'config','remote.origin.partialclonefilter','blob:limit=262144'], 'filter.log')
            checkout_env = os.environ.copy()
            # The frozen .gitattributes applies LFS only to screenshot-test golden
            # PNGs, never application code/assets. Those are not APK build inputs.
            checkout_env['GIT_LFS_SKIP_SMUDGE'] = '1'
            run(['git','-c','http.proxy=','-c','http.sslBackend=openssl','-C',project,'checkout','--detach',commit],
                'checkout.log', env=checkout_env)
        report['unmaterializedLfsScope'] = 'Only upstream screenshotTest reference PNGs; .gitattributes has no runtime LFS paths'
        assert subprocess.check_output(['git','-C',str(project),'rev-parse','HEAD'],text=True).strip() == commit
        assert not subprocess.check_output(['git','-C',str(project),'diff','--name-only','HEAD','--'],text=True).strip()
        settings = (project/'settings.gradle.kts').read_text(encoding='utf8')
        rename = re.search(r'project\(":app"\)\.name\s*=\s*"([A-Za-z0-9_-]+)"', settings)
        module = rename[1] if rename else 'app'
        versions = tomllib.loads((project/'gradle/libs.versions.toml').read_text(encoding='utf8'))['versions']
        report['versions'] = {key: versions[key] for key in ['compileSdk','ndk','javaVersion','libsignal-client']}
        EXPECTED_LIBSIGNAL = {
            'sig03_base': '0.99.2',
            'sig03_final': '0.100.0',
            'sig06_base': '0.101.1',
            'sig06_final': '0.102.2',
            'task07_base': '0.102.2',
            'task07_final': '0.103.0',
            'sig08_base': '0.103.0',
            'sig09_base': '0.105.0',
            'sig08_09_final': '0.105.4',
        }
        assert versions['libsignal-client'] == EXPECTED_LIBSIGNAL[args.role], (
            f"Unexpected libsignal-client {versions['libsignal-client']} for {args.role}"
        )
        java = ROOT.parent/'.tools/temurin21/jdk-21.0.13.1+2'
        sdk = android_sdk()
        ndk = ROOT/'work/signal-android-build-tools/sdk/ndk'/versions['ndk']
        assert (java/'bin/java.exe').is_file() and (ndk/'source.properties').is_file()
        (project/'local.properties').write_text('sdk.dir='+sdk.as_posix()+'\n',encoding='utf8')
        init = out/'sdk-location.init.gradle'
        init.write_text('allprojects { p ->\n' +
                       ''.join("p.plugins.withId('"+plugin+"') { p.extensions.getByName('android').ndkPath = '"+ndk.as_posix()+"' }\n"
                               for plugin in ['com.android.application','com.android.library']) + '}\n', encoding='utf8')
        environment = os.environ.copy()
        environment.update(JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk),
                           GRADLE_USER_HOME=str(ROOT.parent/'.tools/gradle-cache'))
        environment['PATH'] = str(java/'bin')+os.pathsep+environment.get('PATH','')
        command = [project/'gradlew.bat', '--no-daemon', '--max-workers='+str(args.workers), '--no-configuration-cache',
                   '-Dorg.gradle.jvmargs=-Xmx'+str(args.heap_gb)+'g -Xms128m -XX:MaxMetaspaceSize=768m -Dcom.android.tools.r8.deterministicdebugging=true -XX:+UnlockExperimentalVMOptions -XX:hashCode=3',
                   '-Pkotlin.compiler.execution.strategy=in-process', '-Dorg.gradle.java.installations.auto-download=false',
                   '-Dorg.gradle.java.installations.paths='+str(java), '--init-script', init, ':'+module+':assemblePlayProdDebug']
        apk_root=project/'app/build/outputs/apk'
        if args.controlled_resources:
            resources=args.controlled_resources.resolve()
            trust=resources/'raw/whisper.store'
            assert trust.is_file()
            assert sorted(p.relative_to(resources).as_posix() for p in resources.rglob('*') if p.is_file())==['raw/whisper.store'], 'Only the explicitly reviewed trust-store resource may overlay the client'
            output=args.controlled_output.resolve()
            assert output.is_relative_to(ROOT/'work') and not output.is_relative_to(project)
            output.mkdir(parents=True,exist_ok=True)
            ownership=output/'controlled-source-binding.json'
            binding=dict(androidCommit=commit,origin='https://127.0.0.1:'+str(args.controlled_port),trustStoreSha256=hashlib.sha256(trust.read_bytes()).hexdigest())
            native_overlay=None
            if args.controlled_native_report:
                native=json.loads(args.controlled_native_report.read_text(encoding='utf8'))
                assert native['passed'] and native['packagedOnly'] and not native['fullClientParity']
                expected_entries={'jni/x86_64/libsignal_jni.so'}
                if native.get('testingJniPatched'):
                    assert native['nativeBuild'].get('includeTesting') and native['nativeBuild'].get('testingArtifact')
                    expected_entries.add('jni/x86_64/libsignal_jni_testing.so')
                assert set(native['modifiedEntries'])==expected_entries
                native_binding=native['nativeBuild']['binding']
                assert native_binding['sdkVersion']==report['versions']['libsignal-client']
                assert native_binding['origin']==binding['origin']
                native_aar=Path(native['repository'])/'org/signal/libsignal-android'/native_binding['sdkVersion']/('libsignal-android-'+native_binding['sdkVersion']+'.aar')
                with native_aar.open('rb') as stream:
                    assert hashlib.file_digest(stream,'sha256').hexdigest()==native['fixtureAarSha256']
                native_overlay=out/'controlled-native.init.gradle'
                shutil.copyfile(native['initScript'],native_overlay)
                binding['nativeFixtureAarSha256']=native['fixtureAarSha256']
                binding['nativeSourceCommit']=native_binding['sourceCommit']
                report['controlledNativeSdk']=native
            timestamp=int(time.time()*1000)
            previous=None
            if args.reuse_controlled_cache_report:
                previous=json.loads(args.reuse_controlled_cache_report.read_text(encoding='utf8'))
                assert previous['passed'] and previous['androidCommit']==commit and Path(previous['project']).resolve()==project
                assert '-PltbSignalControlledBuildDirectory='+str(output) in previous['command']
                for field in ('androidCommit','origin','trustStoreSha256'):
                    assert previous['controlledService'][field]==binding[field]
                assert previous['controlledOverlaySha256']==hashlib.sha256((ROOT/'clients/signal-android/tests/android_controlled_registration.init.gradle').read_bytes()).hexdigest()
                old_artifact=previous['artifact']
                with Path(old_artifact['path']).open('rb') as stream:
                    assert hashlib.file_digest(stream,'sha256').hexdigest()==old_artifact['sha256']
                previous_timestamp=previous['fixtureBuildTimestamp']
                assert 0<=timestamp-previous_timestamp<7*24*60*60*1000, 'Fixture timestamp is no longer recent'
                timestamp=previous_timestamp
                report['controlledCacheReuse']=dict(previousReport=str(args.reuse_controlled_cache_report.resolve()),
                    previousArtifactSha256=old_artifact['sha256'],sourceAndTrustVerified=True,buildTimestampReused=True,
                    newApkAndBothNativeIdentitiesStillRequired=True)
            if ownership.exists():
                old_binding=json.loads(ownership.read_text(encoding='utf8'))
                if old_binding!=binding:
                    assert previous and old_binding==previous['controlledService']
                    (out/'previous-cache-source-binding.json').write_text(json.dumps(old_binding,indent=2),encoding='utf8')
                    ownership.write_text(json.dumps(binding,indent=2),encoding='utf8')
            else:ownership.write_text(json.dumps(binding,indent=2),encoding='utf8')
            overlay=out/'controlled-service.init.gradle'
            shutil.copyfile(ROOT/'clients/signal-android/tests/android_controlled_registration.init.gradle',overlay)
            command[-1:-1]=['--init-script',overlay,'-PltbSignalControlledOrigin='+binding['origin'],
                '-PltbSignalControlledResources='+str(resources),'-PltbSignalControlledBuildDirectory='+str(output),
                '-PltbSignalFixtureBuildTimestamp='+str(timestamp)]
            if native_overlay:
                command[-1:-1]=['--init-script',native_overlay]
            report.update(controlledServiceOverlay=True,controlledService=binding,
                controlledOverlaySha256=hashlib.sha256(overlay.read_bytes()).hexdigest(),fixtureBuildTimestamp=timestamp)
            apk_root=output/'outputs/apk'
        report.update(command=[str(value) for value in command], sdk=str(sdk), ndk=str(ndk), javaHome=str(java),
                      toolingOverlaySha256=hashlib.sha256(init.read_bytes()).hexdigest(),
                      adaptations=['NDK location only; same source-pinned version', 'Bounded workers and JVM memory'])
        if args.controlled_resources:
            report['adaptations'].append('Loopback-only service URLs, isolated test CA resource and current fixture build timestamp; production client logic unchanged')
        (out/'preparation.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        if args.prepare_only:
            report.update(sourcePrepared=True,buildStarted=False)
            print(json.dumps(report))
            return 0
        with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
            flock(lock, LOCK_EX)
            from webrtc_clang_memory_guard import available_mib
            while (available_mib() or 8192)<args.heap_gb*1024:
                (out/'memory-wait.json').write_text(json.dumps({'phase':'waiting-for-memory','minimumMiB':args.heap_gb*1024,'agentResult':False}),encoding='utf8')
                time.sleep(5)
            if (out/'memory-wait.json').exists():(out/'memory-wait.json').unlink()
            report['buildStarted']=True
            if args.controlled_native_report:
                cache=ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1/org.signal/libsignal-android'
                verification,original,adapted=reviewed_overlay(project,native,cache)
                report['reviewedFixtureChecksumRegistration']=True
                report['dependencyVerificationDisabled']=False
                with temporary_reviewed_overlay(verification,original,adapted,out) as verification_record:
                    report['verificationOverlay']=verification_record
                    run(command, 'build.log', cwd=project, env=environment)
            else:
                run(command, 'build.log', cwd=project, env=environment)
        assert not subprocess.check_output(['git','-C',str(project),'diff','--name-only','HEAD','--'],text=True).strip()
        files = list(apk_root.rglob('*x86_64*.apk'))
        assert len(files) == 1, 'Expected one original x86_64 playProdDebug APK'
        destination = out/files[0].name; shutil.copy2(files[0],destination)
        if args.controlled_native_report:
            artifacts=[native['nativeBuild']['artifact']]
            if native.get('testingJniPatched'):artifacts.append(native['nativeBuild']['testingArtifact'])
            verified=[]
            for artifact in artifacts:
                library=Path(artifact['path'])
                with library.open('rb') as stream:
                    assert hashlib.file_digest(stream,'sha256').hexdigest()==artifact['sha256']
                stripped=out/('expected-stripped-'+library.name)
                run([ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin/llvm-strip.exe',
                     '--strip-unneeded','-o',stripped,library], 'native-strip-'+library.name+'.log')
                with stripped.open('rb') as stream:stripped_sha=hashlib.file_digest(stream,'sha256').hexdigest()
                with ZipFile(destination) as packaged:
                    with packaged.open('lib/x86_64/'+library.name) as stream:
                        packaged_sha=hashlib.file_digest(stream,'sha256').hexdigest()
                assert packaged_sha in (artifact['sha256'],stripped_sha), \
                    'The APK did not package the exact controlled JNI: '+library.name
                verified.append(dict(name=library.name,inputSha256=artifact['sha256'],strippedSha256=stripped_sha,packagedSha256=packaged_sha))
            report['packagedNativeLibraries']=verified
            report['packagedNativeSdkSha256']=verified[0]['packagedSha256']
            report['packagedNativeSdkVerified']=True
            report['packagedTestingNativeSdkVerified']=native.get('testingJniPatched',False)
        with destination.open('rb') as stream:artifact_sha=hashlib.file_digest(stream,'sha256').hexdigest()
        report.update(passed=True, artifact={'path': str(destination), 'sha256': artifact_sha,
                                            'bytes': destination.stat().st_size}, trackedSourceChanges=[])
    except Exception as error:
        report['error'] = str(error)
    finally:
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))
    return 0 if report['passed'] else 1

if __name__ == '__main__':
    raise SystemExit(main())
