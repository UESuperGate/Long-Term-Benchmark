"""WIKI-01 accelerated dual: app/onboarding skip + complete first-run (Harmony).

Prefer uninstall+fresh install. first_version HAP (10baa1c62580…).
Honest PARTIAL if already-seen state blocks intro.
HARD CLEANUP — uninstall + no subject.hap in evidence.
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
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for stale in list(out.glob('*.json')) + list(out.glob('*.png')) + list(out.glob('*.hap')):
        if stale.name in {'report.json', 'build-receipt.json', 'test-source.py', 'ui-helper.py', 'README.md'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    project = args.project.resolve()
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_path = project / '.benchmark-build-receipt.json'

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'onboarding-skip-complete-first-run-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'freshInstallShowedOnboarding': False,
            'skipFirstRunToHome': False,
            'skipColdNoOnboarding': False,
            'completeFirstRunToHome': False,
            'completeColdNoOnboarding': False,
        },
        'passed': False,
        'partial': False,
        'publicWikipedia': True,
        'subjectHapCopiedToEvidence': False,
        'counterpartOf': 'android-onboarding-dual-v1',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    helper = (ROOT / 'scripts/ltb_arkts_ui.py').read_bytes()
    (out / 'ui-helper.py').write_bytes(helper)
    report['uiHelperSha256'] = hashlib.sha256(helper).hexdigest()

    receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
    artifact_hash = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert any(item['sha256'] == artifact_hash for item in receipt['artifacts']), artifact_hash
    report['artifact'] = {
        'sha256': artifact_hash,
        'bytes': hap.stat().st_size,
        'kind': 'production-gated-first-version',
        'rebuildPath': 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        'reuseMatchedBaseline': artifact_hash.startswith('10baa1c62580'),
    }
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
        for attempt in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                break
            (out / (name + '-dump-warning-' + str(attempt) + '.txt')).write_text(response, encoding='utf8')
            time.sleep(1)
        if not remote:
            raise RuntimeError('UI hierarchy unavailable after five attempts')
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def tap(control, name, text=None):
        result = tap_control(
            binary, args.serial, control, name, out / (name + '-before.json'),
            action_type='inputText' if text is not None else 'click',
            text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None,
        )
        report['steps'].append(result)
        if not result['performed']:
            raise AssertionError(f'Visible control {control} was not operated: {result}')
        time.sleep(0.5)

    def capture(name):
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-onboard-dual.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-onboard-dual.png', str(out / (name + '.png')))

    def has_onboarding(payload=None):
        rows = attributes(payload or dump('onboarding-probe'))
        return any(
            r.get('visible') == 'true'
            and (r.get('id') or '') in (
                'onboarding-skip', 'onboarding-next', 'onboarding-done',
                'onboarding-title-0', 'onboarding-page',
            )
            for r in rows
        )

    def has_home(payload=None):
        rows = attributes(payload or dump('home-probe'))
        return any(
            r.get('visible') == 'true'
            and (r.get('id') or '') in ('nav-explore', 'home-search', 'nav-more')
            for r in rows
        )

    def dismiss_permissions():
        rows = attributes(dump('perm-check'))
        for text in ('同意', 'Allow', '允许', 'OK', '确定'):
            hit = next((r for r in rows if r.get('text') == text and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(1)
                return True
        return False

    def fresh_install_and_start(tag):
        try:
            command('uninstall', bundle)
        except Exception:
            pass
        report['install_' + tag] = command('install', str(hap), timeout=120)
        command('shell', 'aa', 'force-stop', bundle)
        command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
        time.sleep(3)
        dismiss_permissions()
        payload = dump(tag + '-first-screen')
        return payload

    def wait_home(name, timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            dismiss_permissions()
            if has_home(payload) and not has_onboarding(payload):
                return payload
            if has_home(payload):
                return payload
            time.sleep(1)
        raise AssertionError('Home not reached: ' + name)

    with lock_path('ltb-harmony-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            # --- Path A: Skip ---
            payload = fresh_install_and_start('skip')
            showed = has_onboarding(payload)
            report['behaviors']['freshInstallShowedOnboarding'] = showed
            if not showed:
                report['partial'] = True
                report['alreadySeenNote'] = (
                    'Fresh install did not surface onboarding chrome; treating as already-seen / PARTIAL.'
                )
                capture('skip-already-seen')
            else:
                capture('skip-onboarding-shown')
                tap('onboarding-skip', 'skip-first-run')
                wait_home('skip-home')
                report['behaviors']['skipFirstRunToHome'] = True
                capture('skip-home')
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
                time.sleep(2)
                cold = dump('skip-cold')
                report['behaviors']['skipColdNoOnboarding'] = has_home(cold) and not has_onboarding(cold)
                capture('skip-cold')

            # --- Path B: Complete (Next×3 + Get started) ---
            payload = fresh_install_and_start('complete')
            showed_b = has_onboarding(payload)
            if not showed_b:
                report['partial'] = True
                report['completeAlreadySeenNote'] = 'Complete-path fresh install lacked onboarding chrome.'
                capture('complete-already-seen')
            else:
                report['behaviors']['freshInstallShowedOnboarding'] = True
                capture('complete-onboarding-shown')
                for i in range(3):
                    # Next may need reveal if pager didn't advance via button yet.
                    if any(r.get('id') == 'onboarding-next' and r.get('visible') == 'true' for r in attributes(dump('before-next-' + str(i)))):
                        tap('onboarding-next', 'next-page-' + str(i))
                    time.sleep(0.6)
                # Last page: Get started
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    rows = attributes(dump('before-done'))
                    if any(r.get('id') == 'onboarding-done' and r.get('visible') == 'true' for r in rows):
                        tap('onboarding-done', 'complete-get-started')
                        break
                    if any(r.get('id') == 'onboarding-next' and r.get('visible') == 'true' for r in rows):
                        tap('onboarding-next', 'next-toward-done')
                        continue
                    time.sleep(0.5)
                else:
                    raise AssertionError('onboarding-done not reached')
                wait_home('complete-home')
                report['behaviors']['completeFirstRunToHome'] = True
                capture('complete-home')
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
                time.sleep(2)
                cold = dump('complete-cold')
                report['behaviors']['completeColdNoOnboarding'] = has_home(cold) and not has_onboarding(cold)
                capture('complete-cold')

            skip_ok = report['behaviors']['skipFirstRunToHome'] and report['behaviors']['skipColdNoOnboarding']
            complete_ok = report['behaviors']['completeFirstRunToHome'] and report['behaviors']['completeColdNoOnboarding']
            if skip_ok and complete_ok:
                report['passed'] = True
            elif skip_ok or complete_ok:
                report['passed'] = False
                report['partial'] = True
            elif report['partial']:
                report['passed'] = False
            else:
                report['passed'] = False

            report['closedBehaviorIds'] = []
            if complete_ok:
                report['closedBehaviorIds'].append('onboarding.pages.four-and-complete-persist')
            if skip_ok:
                report['closedBehaviorIds'].append('onboarding.skip-first-run-persist')
            report['openBehaviorIds'] = [
                'onboarding.l10n-a11y-matrix',
            ]
            # Reaffirm prior incomplete cold-resume / language-policy not re-proven here.
            report['notReprovenHere'] = [
                'onboarding.incomplete.cold-resume',
                'onboarding.language-and-policy',
            ]
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                capture('failure')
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
                report['uninstalled'] = True
            except Exception as cleanup_error:
                report['uninstallError'] = str(cleanup_error)
            for stale in list(out.glob('*.hap')):
                stale.unlink()
                report['deletedStaleHapCopy'] = True
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({
        'passed': report['passed'],
        'partial': report.get('partial'),
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'closed': report.get('closedBehaviorIds'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
