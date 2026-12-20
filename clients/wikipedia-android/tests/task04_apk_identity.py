"""Read package and instrumentation identities from the actual compiled APK."""
import hashlib
from pathlib import Path
import re
import subprocess


def apk_identity(apk, sdk):
    candidates = sorted(Path(sdk).glob('build-tools/*/aapt.exe'))
    assert candidates, 'Android APK inspection tool is unavailable'
    result = subprocess.run([str(candidates[-1]), 'dump', 'xmltree', str(apk), 'AndroidManifest.xml'],
        capture_output=True, text=True, encoding='utf8', errors='replace', timeout=30)
    assert result.returncode == 0, 'Actual APK manifest could not be inspected'
    package = re.search(r'^\s*A: package="([A-Za-z0-9_.]+)"', result.stdout, re.M)
    assert package, 'Actual APK package was not declared'
    identity = {'package': package.group(1), 'source': 'compiled-apk-binary-manifest/aapt-xmltree'}
    instrumentation = re.search(r'(?ms)^\s*E: instrumentation[^\n]*\n(.*?)(?=^\s*E:|\Z)', result.stdout)
    if instrumentation:
        block = instrumentation.group(1)
        name = re.search(r'android:name\([^)]*\)="([A-Za-z0-9_.$]+)"', block)
        target = re.search(r'android:targetPackage\([^)]*\)="([A-Za-z0-9_.]+)"', block)
        assert name and target, 'Actual APK instrumentation target was not declared'
        identity.update(runner=name.group(1), targetPackage=target.group(1))
    with Path(apk).open('rb') as stream:
        identity['apkSha256'] = hashlib.file_digest(stream, 'sha256').hexdigest()
    return identity
