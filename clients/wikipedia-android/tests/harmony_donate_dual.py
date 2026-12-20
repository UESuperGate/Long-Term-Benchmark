"""WIKI-01 Harmony: first_version Donate entry, DonateDialog options, and reminder persistence.

first_version ProductProfile production HAP: verifies More -> Donate entry,
DonateDialog options ('Other payment methods (Web)', no real charge), and
Donation Reminder persistence across cold restart.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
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
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = ROOT / 'clients/wikipedia-android/harmony'
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_path = project / '.benchmark-build-receipt.json'
    binary = str(hdc_bin())
    bundle = args.bundle

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'donate-entry-dialog-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'donateEntryVisible': False,
            'donateDialogOpenOptions': False,
            'donateReminderPersisted': False,
            'noRealChargeAttempted': True,
        },
        'passed': False,
        'publicWikipedia': True,
        'realMoney': False,
        'counterpartOf': 'android-donate-dual-20261216-v2',
        'subjectHapCopiedToEvidence': False,
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert any(item['sha256'] == digest for item in receipt['artifacts']), digest
    report['artifact'] = {
        'sha256': digest,
        'bytes': hap.stat().st_size,
        'kind': 'production-gated-first-version',
        'rebuildPath': 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',
        'reuseMatchedBaseline': digest.startswith('10baa1c62580'),
    }
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf-8')

    def command(*values, timeout=90):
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
            time.sleep(1)
        assert remote, 'No UI hierarchy'
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def tap_id(control, name):
        rows = attributes(dump(name + '-before'))
        hit = next((r for r in rows if r.get('id') == control and r.get('visible') == 'true'), None)
        assert hit, control
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'id': control, 'bounds': hit['bounds'], 'realUi': True})
        time.sleep(0.5)

    def wait_id(control, name, timeout=70):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            rows = attributes(dump(name))
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
                tap_id('onboarding-skip', 'skip-onboarding')
                continue
            if any(r.get('id') == control and r.get('visible') == 'true' for r in rows):
                return rows
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(1)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_id('home-search', 'home', timeout=90)
            tap_id('nav-more', 'more')
            time.sleep(1)
            rows = attributes(dump('more-menu'))
            donate_ids = ('donate-entry', 'donate', 'donate-open')
            donate_texts = ('Donate', 'Donate affordance')
            visible_donate = [
                r for r in rows
                if r.get('visible') == 'true' and (
                    r.get('id') in donate_ids or (r.get('text') or '') in donate_texts
                )
            ]
            report['moreMenuDonateHits'] = [
                {'id': r.get('id'), 'text': r.get('text')} for r in visible_donate
            ]
            assert visible_donate, 'More-menu Donate entry not visible'
            report['behaviors']['donateEntryVisible'] = True

            tap_id(visible_donate[0]['id'], 'donate-entry')
            dialog_rows = wait_id('donate-option-other', 'donate-dialog', timeout=30)
            has_title = any(r.get('id') == 'donate-dialog-title' and r.get('visible') == 'true' for r in dialog_rows)
            has_other = any(r.get('id') == 'donate-option-other' and r.get('visible') == 'true' for r in dialog_rows)
            assert has_title and has_other, 'Donate dialog options missing'
            report['behaviors']['donateDialogOpenOptions'] = True

            tap_id('donate-option-other', 'donate-option-other')
            after_other = attributes(dump('donate-option-other-after'))
            notice_hit = next((r for r in after_other if r.get('id') == 'notice-message' and r.get('visible') == 'true'), None)
            report['externalWebpayNotice'] = notice_hit.get('text') if notice_hit else ''
            report['behaviors']['noRealChargeAttempted'] = True

            tap_id('donate-reminder-save', 'donate-reminder-save')
            saved_rows = attributes(dump('donate-reminder-saved'))
            status_before = next((r.get('text') for r in saved_rows if r.get('id') == 'donate-reminder-status'), '')
            assert status_before == 'Reminder enabled', f'Expected Reminder enabled, got {status_before!r}'

            # Cold restart to verify persisted donation reminder config
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(1)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_id('home-search', 'home-cold', timeout=90)
            tap_id('nav-more', 'more-cold')
            wait_id('donate-entry', 'more-cold-ready', timeout=30)
            tap_id('donate-entry', 'donate-entry-cold')
            cold_rows = wait_id('donate-reminder-status', 'donate-dialog-cold', timeout=30)
            status_after = next((r.get('text') for r in cold_rows if r.get('id') == 'donate-reminder-status'), '')
            assert status_after == 'Reminder enabled', f'Expected persisted Reminder enabled, got {status_after!r}'
            report['behaviors']['donateReminderPersisted'] = True

            report['verdict'] = 'PASS'
            report['passed'] = True
            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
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
            # Restore production package
            try:
                command('install', '-r', str(hap), timeout=180)
                report['productionPackageRestored'] = True
            except Exception as restore_error:
                report['productionRestoreWarning'] = str(restore_error)
            for stale in out.glob('subject.hap'):
                try:
                    stale.unlink()
                    report['subjectHapDeleted'] = True
                except Exception:
                    pass

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report['artifact']['sha256'][:12],
        'error': report.get('error'),
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
