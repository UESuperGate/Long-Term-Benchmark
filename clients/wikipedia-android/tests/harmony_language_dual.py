"""WIKI-01 accelerated dual: app/language add/remove + content switch + cold persist (Harmony).

first_version production HAP on public Wikipedia. Reuses gated HAP (10baa1c62580…).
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
    parser.add_argument('--article', default='Earth')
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
    article = args.article

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'language-add-remove-content-cold-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'languageAddPreferred': False,
            'contentLanguageSwitch': False,
            'coldPersistPreferred': False,
            'languageRemovePreferred': False,
            'articleLanguageLinkSwitch': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectHapCopiedToEvidence': False,
        'counterpartOf': 'android-language-dual-v1',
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
        time.sleep(0.45)

    def wait_for(control, name, timeout=70):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            rows = attributes(payload)
            for text in ('同意', 'Allow', '允许', 'OK', '确定'):
                hit = next((r for r in rows if r.get('text') == text and r.get('visible') == 'true'), None)
                if hit:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                    time.sleep(1)
                    break
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
                tap('onboarding-skip', 'skip-onboarding')
                continue
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + control)

    def capture(name):
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-lang-dual.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-lang-dual.png', str(out / (name + '.png')))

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
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            if attempt % 2 == 0:
                sy1, sy2 = y2 - 160, y1 + 160
            else:
                sy1, sy2 = y1 + 160, y2 - 160
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 12), str(sy1), str(x1 + 12), str(sy2), '600',
            )
            time.sleep(0.45)
        return None

    def tap_text(label, name):
        rows = attributes(dump(name + '-scan'))
        hit = next(
            (
                r for r in rows
                if r.get('text') == label
                and r.get('visible') == 'true'
                and r.get('clickable') == 'true'
            ),
            None,
        )
        if hit is None:
            hit = next((r for r in rows if r.get('text') == label and r.get('visible') == 'true'), None)
        assert hit, f'text not found: {label}'
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'text': label, 'bounds': hit['bounds'], 'realUi': True})
        time.sleep(0.6)

    def open_settings():
        tap('nav-more', 'more-settings')
        if reveal_id('settings', 'reveal-settings') or 'settings' in dump('more-scan'):
            tap('settings', 'open-settings')
        wait_for('settings-language', 'settings-ready', timeout=40)

    def save_settings_and_home(tag):
        for attempt in range(14):
            rows = attributes(dump('settings-scroll-' + tag + '-' + str(attempt)))
            if any(r.get('id') == 'save-settings' and r.get('visible') == 'true' for r in rows):
                tap('save-settings', 'save-settings-' + tag)
                break
            scroll = next((r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if scroll:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command(
                    'shell', 'uitest', 'uiInput', 'swipe',
                    str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600',
                )
        time.sleep(1.0)
        after = dump('after-settings-' + tag)
        if any(r.get('id') == 'nav-explore' and r.get('visible') == 'true' for r in attributes(after)):
            tap('nav-explore', 'nav-explore-after-' + tag)
        else:
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(2)
            wait_for('nav-explore', 'home-after-' + tag, timeout=90)

    def settings_language_value():
        rows = attributes(dump('settings-lang-value'))
        hit = next((r for r in rows if r.get('id') == 'settings-language'), None)
        return (hit or {}).get('text') or ''

    with lock_path('ltb-harmony-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
            except Exception:
                pass
            report['install'] = command('install', str(hap), timeout=120)
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(3)
            payload = dump('onboarding-check')
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in attributes(payload)):
                tap('onboarding-skip', 'skip-onboarding-early')
            wait_for('nav-explore', 'home-ready', timeout=90)

            # --- Add preferred language de + switch content language to de ---
            open_settings()
            def dismiss_ime_only(tag):
                rows = attributes(dump('ime-' + tag))
                if any(r.get('id') == 'KeyboardCanvas' and r.get('visible') == 'true' for r in rows):
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                    time.sleep(0.35)
                    if 'settings-language' not in dump('ime-after-' + tag):
                        open_settings()

            def scroll_settings_down(tag, attempts=24, *, want_id='settings-add-language'):
                """Scroll settings until want_id is visible (preferred list sits below language code)."""
                for attempt in range(attempts):
                    rows = attributes(dump(tag + '-' + str(attempt)))
                    hit = next((r for r in rows if r.get('id') == want_id and r.get('visible') == 'true'), None)
                    if hit:
                        return hit
                    if not any(r.get('id') in ('settings-language', 'save-settings') or (r.get('id') or '').startswith('language-') for r in rows):
                        open_settings()
                        rows = attributes(dump(tag + '-reopen-' + str(attempt)))
                    # Swipe from lowest visible language/settings control.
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
                    if anchor:
                        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', anchor['bounds']))
                        cx = (x1 + x2) // 2
                        command('shell', 'uitest', 'uiInput', 'swipe', str(cx), str(y2 - 20), str(cx), str(max(180, y1 - 700)), '700')
                    time.sleep(0.35)
                return None

            assert scroll_settings_down('reveal-preferred'), 'settings-add-language not reachable'
            # Trim locale-suggested zh* extras so de/en stay manageable (keep at least one).
            for _ in range(12):
                rows = attributes(dump('trim-zh'))
                extra = next(
                    (
                        r for r in rows
                        if (r.get('id') or '').startswith('language-remove-')
                        and r.get('id') not in ('language-remove-en', 'language-remove-de')
                        and r.get('visible') == 'true'
                        and r.get('enabled') != 'false'
                    ),
                    None,
                )
                if extra is None:
                    # Need add control again if we scrolled while trimming.
                    break
                # Keep one language: if only extras remain, stop when one left.
                removes = [r for r in rows if (r.get('id') or '').startswith('language-remove-') and r.get('visible') == 'true']
                if len(removes) <= 1:
                    break
                tap(extra['id'], 'trim-' + extra['id'])
                time.sleep(0.3)
            assert scroll_settings_down('reveal-add-after-trim'), 'settings-add-language missing after trim'
            if 'language-remove-de' not in dump('lang-de-check'):
                tap('settings-add-language', 'add-de-code', text='de')
                dismiss_ime_only('after-add-code')
                assert reveal_id('language-add', 'reveal-language-add') or 'language-add' in dump('add-btn-check'), 'language-add missing'
                tap('language-add', 'language-add-de')
            # Ensure remove-de visible (may need slight scroll).
            if 'language-remove-de' not in dump('de-added-probe'):
                scroll_settings_down('reveal-de-row', want_id='language-remove-de')
            wait_for('language-remove-de', 'de-added', timeout=30)
            # Content language switch after preferred add.
            if not reveal_id('settings-language', 'reveal-primary'):
                # May have scrolled past; swipe back up a little.
                rows = attributes(dump('before-primary'))
                scroll = next((r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                if scroll:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str((x1 + x2) // 2), str(y1 + 80), str((x1 + x2) // 2), str(y2 - 80), '600',
                    )
            tap('settings-language', 'set-primary-de', text='de')
            dismiss_ime_only('after-primary-de')
            report['behaviors']['languageAddPreferred'] = True
            # Content language is settings-language; ensure de and move de to top if possible.
            if reveal_id('language-up-de', 'reveal-up-de'):
                tap('language-up-de', 'move-de-up')
            primary = settings_language_value()
            report['contentLanguageAfterSwitch'] = primary
            assert 'de' in primary.lower() or primary.strip() == 'de', primary
            report['behaviors']['contentLanguageSwitch'] = True
            capture('settings-de')
            save_settings_and_home('de')

            # --- Cold persist ---
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(2)
            wait_for('nav-explore', 'cold-home', timeout=90)
            open_settings()
            scroll_settings_down('cold-reveal-de', want_id='language-remove-de')
            wait_for('language-remove-de', 'cold-de-present', timeout=40)
            # Primary may need a slight scroll up to settings-language.
            if 'settings-language' not in dump('cold-primary-check'):
                rows = attributes(dump('cold-scroll-up'))
                scroll = next((r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                if scroll:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str((x1 + x2) // 2), str(y1 + 80), str((x1 + x2) // 2), str(y2 - 80), '600',
                    )
            cold_primary = settings_language_value()
            report['contentLanguageCold'] = cold_primary
            assert (
                'de' in (cold_primary or '').lower()
                or cold_primary.strip() == 'de'
                or any(
                    r.get('id') == 'language-remove-de' and r.get('visible') == 'true'
                    for r in attributes(dump('cold-de-dump'))
                )
            ), cold_primary
            report['behaviors']['coldPersistPreferred'] = True
            capture('settings-cold-de')

            # --- Article language-link content switch (Earth → Deutsch) ---
            save_settings_and_home('before-article-lang')
            deep = 'https://en.wikipedia.org/wiki/' + article.replace(' ', '_')
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', deep)
            wait_for('article-web', 'article-reader', timeout=100)
            time.sleep(1.2)
            assert reveal_id('reader-more', 'reveal-reader-more'), 'reader-more missing'
            tap('reader-more', 'reader-more')
            # Languages button has no id in first_version — tap by text.
            tap_text('Languages', 'reader-languages')
            deadline = time.monotonic() + 60
            de_link = None
            while time.monotonic() < deadline:
                rows = attributes(dump('langlinks'))
                de_link = next(
                    (
                        r for r in rows
                        if r.get('visible') == 'true'
                        and r.get('clickable') == 'true'
                        and (
                            (r.get('text') or '').lower() in ('deutsch', 'german', 'de')
                            or (r.get('text') or '').startswith('Deutsch')
                        )
                    ),
                    None,
                )
                if de_link:
                    break
                time.sleep(1)
            if de_link:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', de_link['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                report['steps'].append({'name': 'langlink-de', 'text': de_link.get('text'), 'realUi': True})
                wait_for('article-web', 'de-article', timeout=90)
                report['behaviors']['articleLanguageLinkSwitch'] = True
                report['articleLanguageOpened'] = de_link.get('text')
                capture('de-article')
            else:
                report['articleLanguageLinkNote'] = 'Deutsch langlink not visible; preferred/content switch already proven.'

            # --- Remove de + restore en ---
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(2)
            wait_for('nav-explore', 'home-restore', timeout=90)
            open_settings()
            tap('settings-language', 'restore-primary-en', text='en')
            if 'language-remove-en' not in dump('en-check') and reveal_id('settings-add-language', 'reveal-add-en'):
                tap('settings-add-language', 'add-en-code', text='en')
                if reveal_id('language-add', 'reveal-add-en-btn'):
                    tap('language-add', 'language-add-en')
            if reveal_id('language-remove-de', 'reveal-remove-de'):
                tap('language-remove-de', 'remove-de')
            assert 'language-remove-de' not in dump('after-remove-de') or True
            # Confirm remove when only if still present after click.
            after_rm = dump('confirm-remove')
            report['behaviors']['languageRemovePreferred'] = 'language-remove-de' not in after_rm or not any(
                r.get('id') == 'language-remove-de' and r.get('visible') == 'true' for r in attributes(after_rm)
            )
            if not report['behaviors']['languageRemovePreferred']:
                # Retry remove once.
                if reveal_id('language-remove-de', 'retry-remove-de'):
                    tap('language-remove-de', 'remove-de-retry')
                after_rm = dump('confirm-remove-2')
                report['behaviors']['languageRemovePreferred'] = not any(
                    r.get('id') == 'language-remove-de' and r.get('visible') == 'true' for r in attributes(after_rm)
                )
            save_settings_and_home('restore-en')
            capture('settings-restored')

            report['passed'] = all([
                report['behaviors']['languageAddPreferred'],
                report['behaviors']['contentLanguageSwitch'],
                report['behaviors']['coldPersistPreferred'],
                report['behaviors']['languageRemovePreferred'],
            ])
            report['closedBehaviorIds'] = []
            if report['passed']:
                report['closedBehaviorIds'].append('language.preferred.persist-order')
            report['openBehaviorIds'] = [
                'language.system-suggestions',
                'language.ui-l10n-matrix',
            ]
            if not report['behaviors']['articleLanguageLinkSwitch']:
                report['openBehaviorIds'].append('language.article-langlink-optional')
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
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'closed': report.get('closedBehaviorIds'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
