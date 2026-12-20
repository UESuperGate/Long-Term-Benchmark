"""WIKI-01 Harmony dual: search language zero-result fallback + hybrid first_version gate.

Reuses production HAP 10baa1c62580…. Serial hdc 127.0.0.1:15555.
Behaviors:
  - search.language.zero-result-fallback (ki empty → en fallback chip + persist)
  - search.hybrid.first-version-gated (NEGATIVE entry only — search-hybrid* absent)
Do NOT claim later_ref / r50574 hybrid product dual.
HARD CLEANUP: no subject.hap / *.hap in evidence; uninstall after run.
NO invent dual_pass.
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

EXPECTED_HAP_PREFIX = '10baa1c62580'
DEFAULT_HAP = (
    ROOT / 'clients/wikipedia-android/harmony'
    / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
)
HYBRID_NEGATIVE_IDS = (
    'search-hybrid',
    'search-hybrid-status',
    'search-hybrid-retry',
    'search-hybrid-optout',
)
PRIOR = [
    'audits/wikipedia_full_migration_20261210/search-hybrid-prep-20261215/README.md',
    'audits/wikipedia_full_migration_20261210/harmony-search-language-v4/report.json',
    'audits/wikipedia_full_migration_20261210/harmony-version-gate-r50566-v1/report.json',
]
QUERY = 'History of the New York Jets'


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--hap', type=Path, default=DEFAULT_HAP)
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    parser.add_argument('--query', default=QUERY)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for stale in list(out.glob('*.json')) + list(out.glob('*.png')) + list(out.glob('*.hap')):
        if stale.name in {'report.json', 'build-receipt.json', 'README.md', 'test-source.py', 'ui-helper.py'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    binary = str(hdc_bin())
    bundle = args.bundle
    hap = args.hap.resolve()
    receipt_path = ROOT / 'clients/wikipedia-android/harmony/.benchmark-build-receipt.json'
    remote_files = f'/data/app/el2/100/base/{bundle}/haps/entry/files/library.json'
    query = args.query

    report: dict = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'search-language-hybrid-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'search.language.zero-result-fallback': False,
            'search.hybrid.first-version-gated': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'subjectHapCopiedToEvidence': False,
        'priorEvidenceLinked': PRIOR,
        'counterpartOf': 'android-search-language-hybrid-dual-v1',
        'hybridGateMode': 'negative_entry_only',
        'outOfScope': [
            'later_ref hybrid product dual',
            'r50574 lexical+semantic merge / retry / opt-out',
            'native fr/el hybrid matrix',
            'live wmcloud semantic DNS',
            'search.prefix.open-article',
            'search.widget.cold-launch',
        ],
        'inventedDualPass': False,
        'query': query,
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    helper = (ROOT / 'scripts/ltb_arkts_ui.py').read_bytes()
    (out / 'ui-helper.py').write_bytes(helper)
    report['uiHelperSha256'] = hashlib.sha256(helper).hexdigest()

    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_HAP_PREFIX), digest
    if receipt_path.exists():
        receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
        (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf-8')
        assert any(item.get('sha256') == digest for item in receipt.get('artifacts', [])), digest
    report['artifact'] = {
        'sha256': digest,
        'bytes': hap.stat().st_size,
        'kind': 'production-gated-first-version',
        'path': str(hap),
        'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedExpected': True,
        'productionRebuildReason': f'reuse first_version HAP ({EXPECTED_HAP_PREFIX}…)',
    }

    def command(*values, timeout=90):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in (result.stdout or ''):
            raise RuntimeError((result.stdout or '') + (result.stderr or ''))
        return result.stdout

    def soft(*values, timeout=45):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        return result.stdout + result.stderr

    def dump(name):
        for _ in range(5):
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

    def visible_ids(payload):
        return {
            r.get('id') for r in attributes(payload)
            if r.get('visible') == 'true' and r.get('id')
        }

    def tap(control, name, text=None):
        result = tap_control(
            binary, args.serial, control, name, out / (name + '-before.json'),
            action_type='inputText' if text is not None else 'click',
            text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None,
        )
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def wait_for(control, name, timeout=100):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if 'onboarding-skip' in payload and control != 'onboarding-skip':
                tap('onboarding-skip', 'skip-onboarding')
                continue
            if control in payload:
                return payload
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)

    def reveal(control, name):
        for attempt in range(16):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            if not scrolls:
                raise AssertionError('No scroll for ' + control)
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600',
            )
        raise AssertionError('Could not reveal ' + control)

    def click_text(value, name):
        payload = dump(name + '-before')
        rows = attributes(payload)
        matches = [
            row for row in rows
            if row.get('text') == value and row.get('visible') == 'true' and row.get('clickable') == 'true'
        ]
        assert matches, (value, matches)
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', matches[0]['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'step': name, 'realUi': True, 'text': value, 'bounds': matches[0]['bounds']})
        time.sleep(0.5)

    def capture(name):
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-search-lang-hybrid.png')
        command('file', 'recv', '/data/local/tmp/wiki-search-lang-hybrid.png', str(out / (name + '.png')))

    def read_languages():
        state = json.loads(command('shell', 'cat', remote_files))
        return state.get('settings', {}).get('appLanguages') or []

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with open(lease, 'a+', encoding='utf-8') as lock:
        flock(lock, LOCK_EX)
        try:
            soft('uninstall', bundle)
            install = command('install', str(hap), timeout=180)
            report['install'] = install
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            time.sleep(3)
            wait_for('home-search', 'home-ready', timeout=90)
            if 'onboarding-skip' in dump('onboarding-check'):
                tap('onboarding-skip', 'skip-onboarding')
                wait_for('home-search', 'home-after-skip', timeout=60)

            # --- Configure preferred langs: ki + en (trim locale-suggested zh* extras) ---
            def scroll_settings(tag, want_id='settings-add-language', attempts=24):
                for attempt in range(attempts):
                    rows = attributes(dump(tag + '-' + str(attempt)))
                    hit = next((r for r in rows if r.get('id') == want_id and r.get('visible') == 'true'), None)
                    if hit:
                        return hit
                    anchors = [
                        r for r in rows
                        if r.get('visible') == 'true'
                        and (
                            (r.get('id') or '').startswith('language-')
                            or r.get('id') in ('settings-language', 'save-settings')
                        )
                    ]
                    anchor = anchors[-1] if anchors else next(
                        (r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None
                    )
                    if not anchor:
                        time.sleep(0.3)
                        continue
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', anchor['bounds']))
                    cx = (x1 + x2) // 2
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(cx), str(y2 - 20), str(cx), str(max(180, y1 - 700)), '700',
                    )
                    time.sleep(0.35)
                return None

            def dismiss_ime(tag):
                rows = attributes(dump('ime-' + tag))
                if any(r.get('id') == 'KeyboardCanvas' and r.get('visible') == 'true' for r in rows):
                    soft('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                    time.sleep(0.35)

            click_text('More', 'more-settings')
            tap('settings', 'settings')
            wait_for('settings-language', 'settings-ready', timeout=40)
            assert scroll_settings('reveal-preferred'), 'settings-add-language not reachable'
            # Trim system-suggested zh* / other extras; keep en (and ki if already present).
            for i in range(16):
                rows = attributes(dump('trim-' + str(i)))
                keep = {'language-remove-en', 'language-remove-ki'}
                extra = next(
                    (
                        r for r in rows
                        if (r.get('id') or '').startswith('language-remove-')
                        and r.get('id') not in keep
                        and r.get('visible') == 'true'
                        and r.get('enabled') != 'false'
                    ),
                    None,
                )
                if extra is None:
                    if scroll_settings('trim-scroll-' + str(i), want_id='settings-add-language') is None:
                        break
                    rows = attributes(dump('trim-rescan-' + str(i)))
                    extra = next(
                        (
                            r for r in rows
                            if (r.get('id') or '').startswith('language-remove-')
                            and r.get('id') not in keep
                            and r.get('visible') == 'true'
                            and r.get('enabled') != 'false'
                        ),
                        None,
                    )
                if extra is None:
                    break
                removes = [
                    r for r in rows
                    if (r.get('id') or '').startswith('language-remove-') and r.get('visible') == 'true'
                ]
                if len(removes) <= 1:
                    break
                tap(extra['id'], 'trim-' + extra['id'])
                time.sleep(0.3)
            assert scroll_settings('reveal-add-after-trim'), 'settings-add-language missing after trim'
            if 'language-remove-ki' not in dump('lang-ki-check'):
                tap('settings-add-language', 'add-ki-code', text='ki')
                dismiss_ime('after-add-ki')
                assert scroll_settings('reveal-language-add', want_id='language-add') or 'language-add' in dump('add-btn-check'), 'language-add missing'
                tap('language-add', 'language-add-ki')
            if 'language-remove-ki' not in dump('ki-added-probe'):
                scroll_settings('reveal-ki-row', want_id='language-remove-ki')
            wait_for('language-remove-ki', 'ki-added', timeout=30)
            # Promote ki to primary content language (best-effort move-up).
            for i in range(8):
                rows = attributes(dump('ki-up-vis-' + str(i)))
                up = next(
                    (
                        r for r in rows
                        if r.get('id') == 'language-up-ki'
                        and r.get('visible') == 'true'
                        and r.get('enabled') != 'false'
                    ),
                    None,
                )
                if not up:
                    # Try scrolling preferred list into view once.
                    if i == 0:
                        scroll_settings('reveal-ki-up', want_id='language-up-ki')
                        continue
                    break
                tap('language-up-ki', 'move-ki-up-' + str(i))
            # Ensure settings-language field is reachable (may sit above preferred list).
            for _ in range(6):
                if 'settings-language' in dump('primary-field-check'):
                    break
                rows = attributes(dump('primary-scroll-up'))
                scroll = next((r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                if not scroll:
                    break
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command(
                    'shell', 'uitest', 'uiInput', 'swipe',
                    str((x1 + x2) // 2), str(y1 + 80), str((x1 + x2) // 2), str(y2 - 80), '600',
                )
            tap('settings-language', 'primary-language', text='ki')
            dismiss_ime('after-primary-ki')
            reveal('save-settings', 'save-visible')
            tap('save-settings', 'save-settings')
            wait_for('Settings saved', 'saved')
            configured = read_languages()
            report['configuredLanguages'] = configured
            assert configured and configured[0] == 'ki' and 'en' in configured, configured
            # Prefer exact ['ki','en'] but accept if en is present with ki primary after trim.
            if configured != ['ki', 'en']:
                report['languageTrimNote'] = 'non-exact preferred list after trim; ki primary + en present'

            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'restart-home', timeout=90)
            persisted = read_languages()
            report['persistedLanguagesAfterRestart'] = persisted
            assert persisted and persisted[0] == 'ki' and 'en' in persisted, persisted

            # --- Language zero-result fallback ---
            tap('home-search', 'open-search')
            tap('search-input', 'query', text=query)
            tap('search-submit', 'submit')
            fallback_payload = wait_for('search-fallback-en', 'fallback', timeout=90)
            rows = attributes(fallback_payload)
            english = next(r for r in rows if r.get('id') == 'search-fallback-en')
            en_text = english.get('text') or ''
            report['fallbackChipText'] = en_text
            assert 'result' in en_text.lower(), english
            # Primary ki should show zero or fallback chips present
            ki_chip = next((r for r in rows if r.get('id') == 'search-fallback-ki'), None)
            report['kiChipText'] = (ki_chip or {}).get('text')
            capture('fallback')
            tap('search-fallback-en', 'switch-language')
            wait_for(f'article-en-{query}', 'english-results', timeout=90)
            report['behaviors']['search.language.zero-result-fallback'] = True
            report['languageFallback'] = {
                'preferredPersisted': True,
                'fallbackChip': en_text,
                'switchedToEnResults': True,
            }

            # --- Hybrid negative gate (first_version) ---
            # Stay on / return to search surface and assert hybrid entries absent.
            ids_now = visible_ids(dump('hybrid-gate-scan'))
            # Navigate back to fresh search if needed
            if 'search-input' not in ids_now and 'home-search' in ids_now:
                tap('home-search', 'reopen-search-for-hybrid')
                wait_for('search-input', 'search-ready-hybrid')
                ids_now = visible_ids(dump('hybrid-gate-search'))
            elif 'search-input' not in ids_now:
                # article open — back toward search
                for i in range(4):
                    if 'search-input' in visible_ids(dump(f'hybrid-back-{i}')):
                        break
                    if 'home-search' in visible_ids(dump(f'hybrid-home-check-{i}')):
                        tap('home-search', f'reopen-from-home-{i}')
                        break
                    soft('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                    time.sleep(0.6)
                wait_for('search-input', 'search-ready-hybrid-2', timeout=40)
                ids_now = visible_ids(dump('hybrid-gate-final'))

            present_hybrid = sorted(i for i in HYBRID_NEGATIVE_IDS if i in ids_now)
            # Also scan full dump text for hybrid ids even if not visible=true
            full = dump('hybrid-gate-full')
            present_any = [i for i in HYBRID_NEGATIVE_IDS if i in full]
            report['hybridNegativeObservation'] = {
                'visibleHybridIds': present_hybrid,
                'anyHybridIdsInTree': present_any,
                'searchSurfaceReady': 'search-input' in ids_now or 'search-submit' in ids_now,
                'profile': 'first_version',
            }
            negative_ok = not present_hybrid and not present_any
            report['behaviors']['search.hybrid.first-version-gated'] = negative_ok
            assert negative_ok, report['hybridNegativeObservation']

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            report['passed'] = len(closed) == 2
            report['verdict'] = 'PASS' if report['passed'] else 'PARTIAL'

            soft('uninstall', bundle)
            report['cleanupUninstalled'] = True
            hap_copies = [p.name for p in out.glob('*.hap')]
            report['cleanup'] = {
                'subjectHapPresent': (out / 'subject.hap').exists(),
                'hapCopiesInEvidence': hap_copies,
            }
            assert not report['cleanup']['subjectHapPresent']
            assert not hap_copies, hap_copies

            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
            (out / 'README.md').write_text(
                '\n'.join([
                    '# harmony-search-language-hybrid-dual-v1',
                    '',
                    'WIKI-01 first_version dual (Harmony) for `app/search` language-fallback + hybrid negative gate.',
                    '',
                    '| Field | Value |',
                    '|---|---|',
                    f'| Verdict | **{report["verdict"]}** |',
                    f'| HAP sha256 | `{digest[:12]}…` |',
                    f'| Serial | `{args.serial}` |',
                    '| Counterpart | `android-search-language-hybrid-dual-v1` |',
                    '| agentResult | false |',
                    '| Invented dual_pass | **no** |',
                    '| Hybrid mode | **negative_entry_only** |',
                    '| HAP / `subject.hap` copy | **absent** (HARD CLEANUP) |',
                    '',
                    '## Behaviors',
                    '',
                    f'- `search.language.zero-result-fallback`: {report["behaviors"]["search.language.zero-result-fallback"]}',
                    f'- `search.hybrid.first-version-gated`: {report["behaviors"]["search.hybrid.first-version-gated"]}',
                    '',
                    'Out of scope: later_ref / r50574 hybrid product dual.',
                    '',
                ]),
                encoding='utf-8',
            )
            print(json.dumps({
                'verdict': report['verdict'],
                'passed': report['passed'],
                'behaviors': report['behaviors'],
                'artifact': digest[:12],
                'cleanupUninstalled': report.get('cleanupUninstalled'),
            }, indent=2))
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
            soft('uninstall', bundle)
            report['cleanupUninstalled'] = True
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
            raise


if __name__ == '__main__':
    main()
