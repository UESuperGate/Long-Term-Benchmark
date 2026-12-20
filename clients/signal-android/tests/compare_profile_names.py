"""Join two completed native runs; never converts host doubles to OS evidence."""
from pathlib import Path
import argparse,hashlib,json,shutil
ROOT=Path(__file__).resolve().parents[3]
def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--android-evidence',type=Path,required=True)
    parser.add_argument('--harmony-evidence',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();android=args.android_evidence.resolve();harmony=args.harmony_evidence.resolve();out=args.evidence.resolve()
    assert all(p.is_relative_to(ROOT/'audits') for p in [android,harmony,out]) and not out.exists()
    out.mkdir(parents=True);shutil.copy2(__file__,out/'executed-compare.py')
    report=dict(passed=False,agentResult=False,fullProfileUiPassed=False,fullUnicodeDomainParity=False,
                avatarTransportUiPassed=False,comparisons=[],bindings={})
    try:
        ar=json.loads((android/'report.json').read_text(encoding='utf8'))
        hr=json.loads((harmony/'report.json').read_text(encoding='utf8'))
        assert ar['passed'] and ar['originalClassesOnly'] and not ar['cryptoImplementationCopied']
        assert ar['applicationInstalled'] and len(ar['packageCleanup'])==2
        assert all(row['attemptedInstall'] and not row['preservedPreexisting'] and row['absenceVerified'] for row in ar['packageCleanup'].values())
        assert 'ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc' in ar['frozenSha256'].values()
        assert hr['passed'] and hr['kind']=='actual-product-NAPI-profilename-validation-component'
        assert hr['absenceVerified'] and hr['uninstalled'] and hr['ownedUiDumpsCleaned']
        av=json.loads((android/'native-result.json').read_text(encoding='utf8'))
        hv=json.loads((harmony/'native-result.json').read_text(encoding='utf8'))
        assert av['passed'] and av['cryptoImplementation']=='frozen-target-apk-reflection-only'
        assert hv['passed'] and hv['checks'] and all(hv['checks'].values())
        original=av['profileNames'];migrated=hv['profileNames'];assert len(original)==len(migrated)==49
        # Bind the independently executed inputs and SO to the actual frozen
        # HAP receipt; matching counts alone cannot establish a differential.
        receipt_path=harmony/'frozen-harmony/build-receipt.json'
        assert digest(receipt_path)==hr['receiptSha256']
        receipt=json.loads(receipt_path.read_text(encoding='utf8'));assert receipt['passed']
        sources={row['path']:row['sha256'] for row in receipt['sources']}
        inputs=[{'given':row['givenInput'],'family':row['familyInput']} for row in original]
        expected_inputs=hashlib.sha256(json.dumps(inputs).encode('utf8')).hexdigest()
        assert sources['entry/src/main/resources/rawfile/profile-name-inputs.json']==expected_inputs
        native=ROOT/'audits/native_dependency_migration_20261210/signal-profile-name-native-build-20261217-v1'
        native_report=json.loads((native/'report.json').read_text(encoding='utf8'))
        assert native_report['passed'] and digest(native/'profile_name_icu.c')==native_report['sourceSha256']
        for artifact in native_report['artifacts']:
            assert sources['entry/libs/'+artifact['abi']+'/libsignal_profile_name.so']==artifact['sha256']
        report['bindings']['publicInputsSha256']=expected_inputs
        report['bindings']['nativeBuildReportSha256']=digest(native/'report.json')
        report['bindings']['harmonyFrozenReceiptSha256']=digest(receipt_path)
        fields=['givenName','familyName','joinedName','serializedName','isCJKV']
        for index,(left,right) in enumerate(zip(original,migrated)):
            different=[field for field in fields if left[field]!=right[field]]
            report['comparisons'].append(dict(index=index,equal=not different,differentFields=different))
        report['androidIcuVersion']=av['originalIcuVersion'];report['harmonyIcuVersion']=hv['icuVersion']
        report['platformUnicodeVersionsDiffer']=av['originalIcuVersion']!=hv['icuVersion']
        avatars=av['harmonyAvatarsDecryptedByOriginal'];assert len(avatars)==5
        assert [row['plainBytes'] for row in avatars]==[0,1,16,17,1025]
        assert all(row['allFiveChunkReadsMatch'] and row['cipherBytes']==row['plainBytes']+28 for row in avatars)
        report['originalAndroidDecryptedFiveHarmonyAvatars']=True
        report['originalAndroidAvatarReadChunkSizes']=[1,7,16,17,64]
        for label,directory in [('android',android),('harmony',harmony)]:
            report['bindings'][label]={name:digest(directory/name) for name in ['report.json','native-result.json']}
        report['equalCount']=sum(row['equal'] for row in report['comparisons'])
        report['passed']=report['equalCount']==49
    except BaseException as error:report.update(passed=False,errorType=type(error).__name__,error=str(error))
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','equalCount','androidIcuVersion','harmonyIcuVersion','originalAndroidDecryptedFiveHarmonyAvatars','error']}))
    return 0 if report['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
