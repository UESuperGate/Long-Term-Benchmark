"""Cross-project HarmonyOS emulator smoke verification for P0+P1 HAP builds:
Installs, cold-launches, verifies live ArkUI hierarchy + key controls, and uninstalls cleanly
for wordpress-android, element-x-android, and signal-android on LTB_API23.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

PROJECTS = [
    {
        'projectId': 'wordpress-android',
        'bundle': 'org.wordpress.harmony.baseline',
        'hap': 'clients/wordpress-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        'expectedIds': ['site-address', 'username', 'password', 'login'],
    },
    {
        'projectId': 'element-x-android',
        'bundle': 'io.element.x.harmony.baseline',
        'hap': 'clients/element-x-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        'expectedTextOrIds': ['welcome', 'continue', 'sign', 'Element', 'server'],
    },
    {
        'projectId': 'signal-android',
        'bundle': 'org.thoughtcrime.securesms.harmony.baseline',
        'hap': 'clients/signal-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        'expectedIds': ['signal-brand', 'signal-p0p1-summary'],
    },
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:5555')
    parser.add_argument('--evidence', type=Path, required=True)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin())

    def command(*values, timeout=90):
        res = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        if res.returncode or '[Fail]' in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name):
        for _ in range(5):
            resp = command('shell', 'uitest', 'dumpLayout')
            m = re.search(r'/data/\S+\.json', resp)
            if m:
                payload = command('shell', 'cat', m.group())
                (out / (name + '.json')).write_text(payload, encoding='utf-8')
                return payload
            time.sleep(1)
        raise RuntimeError('dumpLayout failed for ' + name)

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    report = {
        'schemaVersion': 1,
        'kind': 'harmony-p0p1-cross-project-smoke',
        'serial': args.serial,
        'results': {},
        'passed': False,
    }

    lease = lock_path('ltb-harmony-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            for item in PROJECTS:
                proj = item['projectId']
                bundle = item['bundle']
                hap = ROOT / item['hap']
                sha = hashlib.sha256(hap.read_bytes()).hexdigest()
                entry = {
                    'projectId': proj,
                    'bundle': bundle,
                    'hapSha256': sha,
                    'hapBytes': hap.stat().st_size,
                    'launched': False,
                    'uiVerified': False,
                    'uninstalled': False,
                }
                try:
                    try:
                        command('uninstall', bundle)
                    except Exception:
                        pass
                    command('install', '-r', str(hap), timeout=120)
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                    entry['launched'] = True
                    deadline = time.monotonic() + 35
                    verified = False
                    while time.monotonic() < deadline:
                        payload = dump(proj + '-launch')
                        rows = attributes(payload)
                        ids = {r.get('id') for r in rows if r.get('visible') == 'true' and r.get('id')}
                        texts = ' '.join((r.get('text') or '') for r in rows if r.get('visible') == 'true').lower()
                        if 'expectedIds' in item:
                            if any(eid in ids for eid in item['expectedIds']):
                                verified = True
                                entry['matchedIds'] = [eid for eid in item['expectedIds'] if eid in ids]
                                break
                        else:
                            if any(tok.lower() in texts or tok.lower() in ' '.join(ids).lower() for tok in item['expectedTextOrIds']):
                                verified = True
                                entry['nodeCount'] = len(rows)
                                break
                        time.sleep(1.0)
                    assert verified, f'{proj} launch UI not verified'
                    entry['uiVerified'] = True
                finally:
                    try:
                        command('shell', 'aa', 'force-stop', bundle)
                    except Exception:
                        pass
                    try:
                        command('uninstall', bundle)
                        entry['uninstalled'] = True
                    except Exception:
                        pass
                    report['results'][proj] = entry

            report['passed'] = all(r['uiVerified'] and r['uninstalled'] for r in report['results'].values())
        finally:
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps(report, indent=2))
    if not report['passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
