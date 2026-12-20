"""Remove this milestone's test installs and recorded APK/HAP, retaining evidence."""
from __future__ import annotations
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'audits/wikipedia_shared_baseline_20261210'
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk, hdc_bin

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path, data): path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def main():
    verification = json.loads((OUT / 'verification.json').read_text(encoding='utf-8'))
    assert verification['milestoneVerified'] and not verification['agentResultStarted']
    files = [('android', ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'),
             ('harmony', ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap')]
    for platform, path in files:
        assert path.resolve().is_relative_to(ROOT.resolve()), 'Artifact path escapes workspace'
        assert sha(path) == verification['builds'][platform]['sha256'], 'Refuse to delete an unrecorded artifact'
    cleanup = {'scope': 'only apps installed by this milestone and their recorded APK/HAP', 'devices': [], 'artifacts': []}
    for platform, serial, package, executable, selector in [
        ('android', 'emulator-5554', 'org.wikipedia', str(android_sdk() / 'platform-tools/adb.exe'), '-s'),
        ('harmony', '127.0.0.1:10178', 'org.wikipedia.harmony.baseline', str(hdc_bin()), '-t')]:
        kind = 'arkts' if platform == 'harmony' else 'android'
        with lock_path('ltb-' + kind + '-device-' + hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lock:
            flock(lock, LOCK_EX)
            result = subprocess.run([executable, selector, serial, 'uninstall', package], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=60)
            output = result.stdout + result.stderr
            assert result.returncode == 0 and ('uninstall bundle successfully' in output if platform == 'harmony' else 'Success' in output), output
            cleanup['devices'].append({'platform': platform, 'serial': serial, 'package': package, 'uninstalled': True, 'output': output.strip()})
    for platform, path in files:
        cleanup['artifacts'].append({'platform': platform, 'path': path.relative_to(ROOT).as_posix(), 'sha256': sha(path), 'bytes': path.stat().st_size, 'removed': True})
        path.unlink()
        assert not path.exists()
    assert not [p for p in OUT.rglob('*') if p.suffix in ('.apk', '.hap', '.abc', '.dex', '.so', '.jar')]
    write(OUT / 'cleanup.json', cleanup)
    verification.update({'testApplicationsRemoved': True, 'artifactsRetained': False, 'cleanupEvidence': 'cleanup.json'})
    write(OUT / 'verification.json', verification)
    write(OUT / 'evidence-manifest.json', [{'path': p.relative_to(OUT).as_posix(), 'sha256': sha(p), 'bytes': p.stat().st_size} for p in sorted(OUT.rglob('*')) if p.is_file() and p.name != 'evidence-manifest.json'])
    print(json.dumps(cleanup, ensure_ascii=False, indent=2))

if __name__ == '__main__': main()
