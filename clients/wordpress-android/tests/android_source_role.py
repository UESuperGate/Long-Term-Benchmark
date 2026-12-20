"""Fixed original-source roles, preventing flavor/commit/version substitution."""
import re
import hashlib
import subprocess
REFERENCES={'23.6':('08547658c58afeb4f0db8da183c8ef9928ed6b41','1382'),
            '23.7':('3dbc6929c7a74a12af63a616a22b0674010d122d','1385')}
VARIANTS={'jetpackWasabiDebug':('jetpackWasabi','com.jetpack.android.beta'),
          'wordpressVanillaDebug':('wordpressVanilla','org.wordpress.android')}

def original_android_role(build,require_vanilla=False):
    assert build.get('passed') is True,'A completed original build receipt is required'
    version=build['sourceTag'];assert version in REFERENCES,'Unknown source role'
    commit,code=REFERENCES[version];assert build['sourceCommit']==commit,'Source tag/commit relabeling rejected'
    variant=build['variant'];assert variant in VARIANTS,'Unknown original product variant'
    flavor,package=VARIANTS[variant];assert build['applicationId']==package,'Variant/package relabeling rejected'
    if require_vanilla:assert variant=='wordpressVanillaDebug','Wasabi does not satisfy a formal Vanilla role'
    return {'sourceTag':version,'sourceCommit':commit,'flavor':flavor,'variant':variant,'package':package,'versionName':version,'versionCode':code}

def verify_apk_badging(role,text):
    line=next((line for line in text.splitlines() if line.startswith('package: ')),None)
    assert line,'Actual APK package/version metadata is missing'
    fields=dict(re.findall(r"([A-Za-z]+)='([^']*)'",line))
    assert fields.get('name')==role['package'],'APK package differs from source role'
    assert fields.get('versionName')==role['versionName'],'APK versionName differs from frozen source role'
    assert fields.get('versionCode')==role['versionCode'],'APK versionCode differs from frozen source role'
    assert re.search(r"^sdkVersion:'24'\s*$",text,re.M),'Original minSdk mismatch'
    assert re.search(r"^targetSdkVersion:'33'\s*$",text,re.M),'Original targetSdk mismatch'
    return {'package':fields['name'],'versionName':fields['versionName'],'versionCode':fields['versionCode'],'minimumSdk':24,'targetSdk':33}


def inspect_original_apk(role,apk,sdk,out):
    """Read the frozen APK itself; a source receipt cannot establish APK identity."""
    candidates=[sdk/'build-tools'/version/'aapt2.exe' for version in ('36.0.0','35.0.0','34.0.0','33.0.1')]
    tool=next((path for path in candidates if path.is_file()),None)
    assert tool is not None,'A cached aapt2 is required; do not download or infer APK metadata'
    result=subprocess.run([str(tool),'dump','badging',str(apk)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=30)
    (out/'apk-badging.txt').write_text(result.stdout,encoding='utf8')
    assert result.returncode==0,'Actual APK badging failed'
    metadata=verify_apk_badging(role,result.stdout)
    metadata['toolSha256']=hashlib.sha256(tool.read_bytes()).hexdigest()
    metadata['apkSha256']=hashlib.sha256(apk.read_bytes()).hexdigest()
    return metadata
