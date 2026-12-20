"""WIKI Batch 4C HarmonyOS verification:
1) `main.intent.external-article`: cold external URL launch (`aa start -U https://en.wikipedia.org/wiki/Earth`)
2) P1 UI smoke reachability: More -> Activity (`activity-tab-title`) + More -> Suggested edits (`suggested-edits-title`)

Public Wikipedia. Fresh installs latest entry-default-unsigned.hap and uninstalls cleanly.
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

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:5555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    project = args.project.resolve()
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_path = project / '.benchmark-build-receipt.json'
    receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
    artifact_hash = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert any(item['sha256'] == artifact_hash for item in receipt['artifacts']), artifact_hash

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'external-article-intent-and-p1-smoke',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'externalArticleIntentOpensEarth': False,
            'p1ActivityTabReachable': False,
            'p1SuggestedEditsReachable': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'publicWikipedia': True,
        'subjectHapCopiedToEvidence': False,
        'artifact': {
            'sha256': artifact_hash,
            'bytes': hap.stat().st_size,
            'kind': 'production-gated-first-version',
            'rebuildPath': 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        },
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf-8')

    def command(*values, timeout=60):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        for _ in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                payload = command('shell', 'cat', remote.group())
                (out / (name + '.json')).write_text(payload, encoding='utf-8')
                return payload
            time.sleep(1)
        raise RuntimeError('UI hierarchy unavailable')

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def tap(control, name):
        result = tap_control(
            binary, args.serial, control, name, out / (name + '-before.json'),
            action_type='click',
        )
        report['steps'].append(result)
        if not result['performed']:
            raise AssertionError(f'Control {control} not operated: {result}')
        time.sleep(0.5)

    def wait_for(control, name, timeout=70):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            rows = attributes(payload)
            if any(r.get('id') == control and r.get('visible') == 'true' for r in rows) or control in payload:
                return payload
            for text in ('同意', 'Allow', '允许', 'OK', '确定'):
                hit = next((r for r in rows if r.get('text') == text and r.get('visible') == 'true'), None)
                if hit:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                    time.sleep(0.8)
                    break
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
                tap('onboarding-skip', 'skip-onboarding')
                continue
            time.sleep(0.9)
        raise AssertionError('Timed out waiting for ' + control)

    def reveal_id(control, name, attempts=18):
        for attempt in range(attempts):
            rows = attributes(dump(name + '-' + str(attempt)))
            hit = next((r for r in rows if r.get('id') == control and r.get('visible') == 'true'), None)
            if hit:
                bounds = list(map(int, re.findall(r'-?\d+', hit.get('bounds', ''))))
                if len(bounds) == 4 and bounds[3] > bounds[1] and bounds[2] > bounds[0]:
                    return hit
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            if not scrolls:
                time.sleep(0.3)
                continue
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[-1]['bounds']))
            cx = (x1 + x2) // 2
            sy1, sy2 = (y2 - 160, y1 + 160) if attempt < attempts // 2 else (y1 + 160, y2 - 160)
            command('shell', 'uitest', 'uiInput', 'swipe', str(cx), str(sy1), str(cx), str(sy2), '600')
            time.sleep(0.45)
        return None

    lease = lock_path('ltb-harmony-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            command('install', '-r', str(hap), timeout=120)

            # 1. External article intent: cold launch directly via URL
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'hilog', '-r')
            command(
                'shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility',
                '-U', 'https://en.wikipedia.org/wiki/Earth',
            )
            time.sleep(2.5)
            wait_for('article-web', 'earth-reader', timeout=90)
            pid = command('shell', 'pidof', bundle).strip().split()[0]
            deadline = time.monotonic() + 50
            completed = []
            while time.monotonic() < deadline:
                log = command('shell', 'hilog', '-x')
                completed = [
                    line for line in log.splitlines()
                    if re.search(r'\s' + re.escape(pid) + r'\s', line)
                    and 'OnPageEnd httpStatusCode:200 url:data:text/html' in line
                ]
                if completed:
                    break
                time.sleep(1)
            assert completed, 'External URL Earth article never finished rendering'
            # Confirm Earth text/heading appears in a11y or article header
            a11y_deadline = time.monotonic() + 40
            earth_seen = False
            while time.monotonic() < a11y_deadline:
                payload = dump('earth-a11y')
                rows = attributes(payload)
                if any('Earth' in (r.get('text') or '') and r.get('visible') == 'true' for r in rows):
                    earth_seen = True
                    break
                time.sleep(1)
            assert earth_seen, 'Expected Earth text in external-article reader view'
            report['behaviors']['externalArticleIntentOpensEarth'] = True

            # 2. P1 Smoke: More -> ActivityTab -> Back -> SuggestedEdits -> Back
            tap('nav-more', 'open-more-for-p1')
            assert reveal_id('more-activity-tab', 'reveal-activity-tab'), 'more-activity-tab not found'
            tap('more-activity-tab', 'open-activity-tab')
            wait_for('activity-tab-title', 'activity-tab-screen', timeout=20)
            report['behaviors']['p1ActivityTabReachable'] = True
            tap('activity-tab-back', 'back-from-activity-tab')

            assert reveal_id('more-suggested-edits', 'reveal-suggested-edits'), 'more-suggested-edits not found'
            tap('more-suggested-edits', 'open-suggested-edits')
            wait_for('suggested-edits-title', 'suggested-edits-screen', timeout=20)
            report['behaviors']['p1SuggestedEditsReachable'] = True
            tap('suggested-edits-next', 'next-suggested-edit')
            tap('suggested-edits-back', 'back-from-suggested-edits')

            report['passed'] = True
            report['verdict'] = 'PASS'
        except Exception as error:
            report['error'] = str(error)
            report['passed'] = False
            report['verdict'] = 'FAIL'
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                command('uninstall', bundle)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = str(cleanup_error)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors']}, indent=2))


if __name__ == '__main__':
    main()
