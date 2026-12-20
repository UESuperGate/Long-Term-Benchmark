"""Stage the real shared client against a pinned, source-bound libsignal release."""
from pathlib import Path
import argparse, hashlib, json, shutil

ROOT = Path(__file__).resolve().parents[3]

def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
p = argparse.ArgumentParser()
p.add_argument('--project', type=Path, required=True)
p.add_argument('--sdk-version', choices=['0.69.1', '0.102.2', '0.103.0'], required=True)
p.add_argument('--bundle', choices=['org.thoughtcrime.securesms.harmony.baseline', 'org.thoughtcrime.securesms.harmony.recipient'],
               default='org.thoughtcrime.securesms.harmony.baseline')
p.add_argument('--native-from', type=Path, help='Reuse a verified identical C++ build instead of compiling it again')
a = p.parse_args()
target = a.project.resolve()
assert target.is_relative_to(ROOT/'work') and not target.exists()
source = ROOT/'clients/signal-android/harmony'
shutil.copytree(source, target, ignore=shutil.ignore_patterns('build', '.hvigor', 'libs', '.benchmark-build-receipt.json'))
sdk_config=target/'hvigor/hvigor-config.json5'
configuration=json.loads(sdk_config.read_text(encoding='utf8'))
configuration['nodeOptions']={'maxOldSpaceSize':768,'maxSemiSpaceSize':16}
configuration['execution']={'parallel':False,'daemon':False}
sdk_config.write_text(json.dumps(configuration,indent=2),encoding='utf8')
version, code, portable = {'0.69.1': ('7.40.2', 7402, False), '0.102.2': ('8.28.4', 8284, False),
                           '0.103.0': ('8.30.0', 8300, True)}[a.sdk_version]
profile = target/'entry/src/main/ets/platform/RegistrationProfile.ets'
text = profile.read_text(encoding='utf8')
original = "CONTROLLED_REGISTRATION_ORIGIN: string = '';"
assert text.count(original) == 1
profile.write_text(text.replace(original, "CONTROLLED_REGISTRATION_ORIGIN: string = 'http://127.0.0.1:18783';"), encoding='utf8')
waveform = target/'entry/src/main/ets/platform/WaveformProfile.ets'
waveform.write_text(f'export const PORTABLE_WAVEFORMS_ENABLED: boolean = {str(portable).lower()};\n'
                    f'export const WAVEFORM_GENERATOR_VERSION: number = {code};\n', encoding='utf8')
manifest = target/'AppScope/app.json5'
app = json.loads(manifest.read_text(encoding='utf8'))
app['app'].update(bundleName=a.bundle, versionCode=code, versionName=version+'-harmony-integration')
manifest.write_text(json.dumps(app, indent=2), encoding='utf8')
binding = {'agentResult': False, 'fullClientParity': False, 'fullApplicationVersionBound': False,
           'versionScope': 'native SDK, waveform profile and shared development client only', 'androidVersion': version,
           'sdkVersion': a.sdk_version, 'mockBoundary': 'external registration, key distribution and ciphertext transport only',
           'sourceFiles': [{'path': str(path.relative_to(source)), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
                           for path in sorted((source/'entry/src/main').rglob('*')) if path.is_file()]}
if a.native_from:
    previous = a.native_from.resolve()
    assert (previous.is_relative_to(ROOT/'work') or previous == source) and previous != target
    native = json.loads((previous/'native-source-binding.json').read_text(encoding='utf8'))
    assert native['libsignalTag'] == 'v' + a.sdk_version
    for item in native['nativeSources']:
        candidate = target/'entry/src/main/cpp'/Path(item['path']).name
        assert digest(candidate) == item['sha256'], candidate
    reused_profiles=[]
    for field in ['protocolProfile','backupProfile']:
        profile=native.get(field)
        if profile is None:
            assert a.sdk_version=='0.69.1', 'A modern SDK reuse requires its source-bound protocol and backup profiles'
            continue
        profile_path=Path(profile['path'])
        assert not profile_path.is_absolute() and '..' not in profile_path.parts
        assert digest(previous/profile_path)==profile['sha256']
        shutil.copy2(previous/profile_path,target/profile_path)
        reused_profiles.append(profile)
    for abi, libraries in native['libraries'].items():
        destination = target/'entry/libs'/abi
        destination.mkdir(parents=True)
        for filename, field in [('libsignal_ffi.so', 'libsignal_ffi_sha256'), ('libsignalprobe.so', 'libsignalprobe_sha256')]:
            artifact = previous/'entry/libs'/abi/filename
            assert digest(artifact) == libraries[field]
            shutil.copy2(artifact, destination/filename)
    shutil.copy2(previous/'native-source-binding.json', target/'native-source-binding.json')
    binding['nativeReuse'] = {'from': str(previous.relative_to(ROOT)), 'verifiedIdenticalSourcesAndArtifacts': True,
                            'verifiedReleaseProfiles':reused_profiles}
declared_overrides={
    'entry/src/main/ets/platform/RegistrationProfile.ets',
    'entry/src/main/ets/platform/WaveformProfile.ets',
    'entry/src/main/ets/platform/ProtocolProfile.ets',
    'entry/src/main/ets/platform/BackupProfile.ets',
}
subject_sources=[];integration_overrides=[]
for original in sorted((source/'entry/src/main').rglob('*')):
    if not original.is_file():continue
    relative=original.relative_to(source).as_posix()
    actual=digest(target/relative);canonical=digest(original)
    subject_sources.append({'path':relative,'sha256':actual})
    if actual!=canonical:
        assert relative in declared_overrides, 'Unexpected business source change: '+relative
        integration_overrides.append({'path':relative,'canonicalSha256':canonical,'subjectSha256':actual})
binding['subjectSourceFiles']=subject_sources
binding['declaredIntegrationOverrides']=integration_overrides
binding['unexpectedBusinessSourceChanges']=[]
(target/'integration-source-binding.json').write_text(json.dumps(binding, indent=2), encoding='utf8')
print(json.dumps({'project': str(target), 'sdkVersion': a.sdk_version, 'androidVersion': version}))
