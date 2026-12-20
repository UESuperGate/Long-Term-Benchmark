"""Remove only this milestone's owned test installs and verified package artifacts."""
import hashlib, json, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'audits/wikipedia_reader_offline_20261210'
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import lock_path, flock, LOCK_EX
from ltb_paths import hdc_bin, android_sdk
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    verification = json.loads((OUT / 'verification.json').read_text('utf8'))
    assert verification['milestoneVerified'] and verification['agentResultStarted'] is False
    result = {'testInstallsRemoved': [], 'artifactsRemoved': [], 'emulatorsStopped': False}
    for platform, serial, bundle in [('arkts','127.0.0.1:10178','org.wikipedia.harmony.baseline'),('android','emulator-5554','org.wikipedia')]:
        with lock_path('ltb-' + platform + '-device-' + hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lock:
            flock(lock, LOCK_EX)
            cmd = [str(hdc_bin()), '-t', serial, 'uninstall', bundle] if platform == 'arkts' else [str(android_sdk() / 'platform-tools/adb.exe'), '-s', serial, 'uninstall', bundle]
            r = subprocess.run(cmd, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=60)
            assert r.returncode == 0 and 'success' in r.stdout.lower(), r.stdout + r.stderr
            result['testInstallsRemoved'].append({'platform': platform, 'bundle': bundle, 'output': r.stdout})
    for artifact in verification['builds'].values():
        path = (ROOT / artifact['path']).resolve()
        assert path.is_relative_to(ROOT.resolve()) and path.suffix in ['.hap','.apk']
        assert sha(path) == artifact['sha256'] and path.stat().st_size == artifact['bytes']
        path.unlink(); assert not path.exists(); result['artifactsRemoved'].append(artifact)
    (OUT / 'cleanup.json').write_text(json.dumps(result, indent=2), 'utf8')
    verification['cleanupComplete'] = True
    (OUT / 'verification.json').write_text(json.dumps(verification, ensure_ascii=False, indent=2), 'utf8')
    rows = [{'path': p.relative_to(OUT).as_posix(), 'sha256': sha(p), 'bytes': p.stat().st_size} for p in sorted(OUT.rglob('*')) if p.is_file() and p.name != 'evidence-manifest.json']
    (OUT / 'evidence-manifest.json').write_text(json.dumps(rows, indent=2), 'utf8')
    print(json.dumps(result))
if __name__ == '__main__': main()
