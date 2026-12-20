"""Prepare real profile crypto/OS Asset components; no build or device operations."""
from pathlib import Path
import argparse,base64,hashlib,json,re,shutil
ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--sdk-version',choices=['0.69.1','0.102.2','0.103.0'],required=True)
    parser.add_argument('--native-from',type=Path,help='Reuse only source-identical, hash-verified native libraries for this exact SDK')
    parser.add_argument('--android-reference-result',type=Path,help='Frozen successful original 8.30 ProfileCipher instrumentation result')
    parser.add_argument('--sender-certificate-result',type=Path,help='Actual same-version official JNI public certificates for metadata parsing')
    args=parser.parse_args()
    project=args.project.resolve();out=args.evidence.resolve()
    assert project.is_relative_to(ROOT/'work') and not project.exists() and not out.exists()
    source=ROOT/'clients/signal-android/harmony'
    shutil.copytree(source,project,ignore=shutil.ignore_patterns('build','.hvigor','.git','.benchmark-build-receipt.json','native-source-binding.json','oh_modules','libs'))
    out.mkdir(parents=True);shutil.copyfile(__file__,out/'executed-script.py')
    code=args.sdk_version.replace('.','')
    app=project/'AppScope/app.json5';text=app.read_text(encoding='utf8')
    text,count=re.subn(r'("bundleName"\s*:\s*")[^"]+',lambda match:match[1]+'org.signal.harmony.integration.profile.v'+code,text,count=1)
    assert count==1;app.write_text(text,encoding='utf8')
    page=ROOT/'clients/signal-android/tests/profile_validation_probe.ets.template'
    (project/'entry/src/main/ets/pages/Index.ets').write_bytes(page.read_bytes())
    sender_reference=None
    if args.sender_certificate_result:
        assert args.sdk_version=='0.103.0'
        reference=args.sender_certificate_result.resolve()
        assert reference.is_relative_to(ROOT/'audits')
        value=json.loads(reference.read_text(encoding='utf8'))
        issuer=json.loads((reference.parent/'report.json').read_text(encoding='utf8'))
        assert issuer['passed'] and issuer['sdkVersion']=='0.103.0' and issuer['ownedProcessesAbsent']
        assert value['passed'] and value['cryptoImplementation']=='official-same-version-sdk-Windows-JNI'
        assert all(value[key] for key in ['serverChainValidated','validChainsValidated','wrongRootRejected','expiredRejected','tamperRejected'])
        assert isinstance(value['expirationMs'],int) and 0<value['expirationMs']<=2**53-1
        for field in ['senderCertificate','senderCertificateAciOnly']:
            assert 0<len(base64.b64decode(value[field],validate=True))<=4096
        raw=project/'entry/src/main/resources/rawfile';raw.mkdir(parents=True,exist_ok=True)
        shutil.copy2(reference,raw/'sender-certificate-reference.json')
        target=project/'entry/src/main/ets/pages/Index.ets';text=target.read_text(encoding='utf8')
        marker='const HAS_SENDER_CERTIFICATE_REFERENCE: boolean = false;';assert text.count(marker)==1
        target.write_text(text.replace(marker,'const HAS_SENDER_CERTIFICATE_REFERENCE: boolean = true;'),encoding='utf8')
        sender_reference={'resultSha256':hashlib.sha256(reference.read_bytes()).hexdigest(),
                          'issuerReportSha256':hashlib.sha256((reference.parent/'report.json').read_bytes()).hexdigest(),
                          'metadataOnly':True,'productionTrustRootChanged':False}
    android_reference=None
    if args.android_reference_result:
        assert args.sdk_version=='0.103.0', 'The supplied original APK is version-bound to 8.30 / SDK0.103'
        reference=args.android_reference_result.resolve()
        assert reference.is_relative_to(ROOT/'audits')
        device=json.loads((reference.parent/'report.json').read_text(encoding='utf8'))
        build=json.loads((reference.parent/'observer-build-reference.json').read_text(encoding='utf8'))
        value=json.loads(reference.read_text(encoding='utf8'))
        assert device['passed'] and device['harmonyFiveFieldsDecryptedByOriginalTarget'] and device['originalAndroidAvatarStreamVectorsProduced']
        assert all(row['absenceVerified'] for row in device['packageCleanup'].values())
        assert build['passed'] and build['targetApkSha256']=='ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc'
        assert value['passed'] and value['schemaVersion']==2 and value['cryptoImplementation']=='frozen-target-apk-reflection-only'
        raw=project/'entry/src/main/resources/rawfile';raw.mkdir(parents=True,exist_ok=True)
        shutil.copy2(reference,raw/'android-profile-reference.json')
        target_page=project/'entry/src/main/ets/pages/Index.ets'
        text=target_page.read_text(encoding='utf8');marker='const HAS_ANDROID_PROFILE_REFERENCE: boolean = false;'
        assert text.count(marker)==1
        target_page.write_text(text.replace(marker,'const HAS_ANDROID_PROFILE_REFERENCE: boolean = true;'),encoding='utf8')
        android_reference={'path':str(reference.relative_to(ROOT)),'resultSha256':hashlib.sha256(reference.read_bytes()).hexdigest(),
                          'deviceReportSha256':hashlib.sha256((reference.parent/'report.json').read_bytes()).hexdigest(),
                          'observerBuildSha256':hashlib.sha256((reference.parent/'observer-build-reference.json').read_bytes()).hexdigest(),
                          'targetApkSha256':build['targetApkSha256']}
    (project/'entry/src/main/ets/entryability/EntryAbility.ets').write_text("import UIAbility from '@ohos.app.ability.UIAbility';\nimport window from '@ohos.window';\nexport default class EntryAbility extends UIAbility {onWindowStageCreate(stage:window.WindowStage):void{stage.loadContent('pages/Index');}}\n",encoding='utf8')
    module=project/'entry/src/main/module.json5';value=json.loads(module.read_text(encoding='utf8'))
    value['module']['requestPermissions']=[]
    module.write_text(json.dumps(value,indent=2),encoding='utf8')
    config=project/'hvigor/hvigor-config.json5';value=json.loads(config.read_text(encoding='utf8'))
    value['nodeOptions']={'maxOldSpaceSize':768,'maxSemiSpaceSize':16};value['execution']={'parallel':False,'daemon':False}
    config.write_text(json.dumps(value,indent=2),encoding='utf8')
    native_reuse=None
    if args.native_from:
        previous=args.native_from.resolve()
        assert previous.is_relative_to(ROOT/'work') and previous!=project
        native=json.loads((previous/'native-source-binding.json').read_text(encoding='utf8'))
        assert native['libsignalTag']=='v'+args.sdk_version
        expected_android={'0.69.1':'7.40.2','0.102.2':'8.28.4','0.103.0':'8.30.0'}[args.sdk_version]
        profile_binding=native.get('protocolProfile')
        assert isinstance(profile_binding,dict) and profile_binding.get('androidVersion')==expected_android, \
            'Native reference predates explicit Android release binding; prepare a fresh native binding before reuse'
        def digest(path):
            with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
        for item in native['nativeSources']:
            assert digest(project/'entry/src/main/cpp'/Path(item['path']).name)==item['sha256']
        for field in ['protocolProfile','backupProfile']:
            profile=native.get(field)
            if profile is None:
                assert args.sdk_version=='0.69.1'
                continue
            relative=Path(profile['path'])
            assert not relative.is_absolute() and '..' not in relative.parts
            assert digest(previous/relative)==profile['sha256']
            shutil.copy2(previous/relative,project/relative)
        for abi,libraries in native['libraries'].items():
            assert abi in ['arm64-v8a','x86_64']
            destination=project/'entry/libs'/abi;destination.mkdir(parents=True)
            for filename,field in [('libsignal_ffi.so','libsignal_ffi_sha256'),('libsignalprobe.so','libsignalprobe_sha256'),
                                   ('libsignal_profile_name.so','libsignal_profile_name_sha256')]:
                artifact=previous/'entry/libs'/abi/filename
                assert digest(artifact)==libraries[field]
                shutil.copy2(artifact,destination/filename)
                assert digest(destination/filename)==libraries[field]
        shutil.copy2(previous/'native-source-binding.json',project/'native-source-binding.json')
        native_reuse={'from':str(previous.relative_to(ROOT)),'verifiedIdenticalSourcesAndArtifacts':True}
    report={'prepared':True,'sdkVersion':args.sdk_version,'nativeBuildStarted':False,'hapBuilt':False,'deviceOperationsStarted':False,
      'publicTestKeyOnly':True,'networkRequests':False,'microphoneOrCameraRequested':False,'productUiProof':False,'agentResult':False,
      'project':str(project),'templateSha256':hashlib.sha256(page.read_bytes()).hexdigest(),'nativeReuse':native_reuse,'androidReference':android_reference,'senderCertificateReference':sender_reference}
    source_files=[{'path':path.relative_to(project).as_posix(),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
                  for path in sorted((project/'entry/src/main').rglob('*')) if path.is_file()]
    (out/'subject-source-files.json').write_text(json.dumps(source_files,indent=2),encoding='utf8')
    report['subjectSourceCount']=len(source_files)
    report['subjectSourceManifestSha256']=hashlib.sha256((out/'subject-source-files.json').read_bytes()).hexdigest()
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps(report))


if __name__=='__main__':main()
