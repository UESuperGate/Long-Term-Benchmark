"""Remove only this session's passed libsignal probe copies from the emulator."""
from pathlib import Path
import argparse, hashlib, json, subprocess, sys
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/'scripts'))
from ltb_filelock import flock, lock_path, LOCK_EX
from ltb_paths import hdc_bin
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
a = p.parse_args(); out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
names = ['libsignal-01030-device-20261216-v2', 'libsignal-01022-device-20261216-v1']
paths = []
for name in names:
    source = ROOT/'audits/native_dependency_migration_20261210'/name
    report = json.loads((source/'report.json').read_text(encoding='utf8'))
    assert report['passed'] and report['kind'] == 'libsignal-native-ffi'
    prefix = '/data/local/tmp/ltb-libsignal-' + hashlib.sha256(str(source.resolve()).encode()).hexdigest()[:12]
    paths.extend([prefix, prefix+'.so'])
def device(*args):
    return subprocess.check_output([str(hdc_bin()), '-t', a.serial, *args], text=True, encoding='utf8', errors='replace', timeout=90)
result = {'agentResult': False, 'passed': False, 'paths': paths}
try:
    with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        result['before'] = device('shell', 'df', '-k', '/data')
        for path in paths:
            assert path.startswith('/data/local/tmp/ltb-libsignal-') and '/' not in path[len('/data/local/tmp/'):]
            device('shell', 'rm', '-f', path)
            assert device('shell', 'ls', path).strip().endswith('No such file or directory') or 'No such file' in device('shell', 'ls', path)
        result['after'] = device('shell', 'df', '-k', '/data')
        result['passed'] = True
finally:
    (out/'report.json').write_text(json.dumps(result, indent=2), encoding='utf8')
print(json.dumps(result))
