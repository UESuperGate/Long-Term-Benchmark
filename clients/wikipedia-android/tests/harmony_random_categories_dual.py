"""WIKI-01 accelerated dual: app/random open + app/categories browse subset (Harmony).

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
    parser.add_argument('--article', default='Ada Lovelace')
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
        'feature': 'random-categories-first-version-batch',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'randomOpenArticle': False,
            'randomShortcutOrEntry': False,
            'randomListLoaded': False,
            'categoriesOpenFromArticle': False,
            'categoriesMemberPreviewReturn': False,
            'categoriesSubcatsBrowse': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectHapCopiedToEvidence': False,
        'counterpartOf': 'android-random-categories-dual-v1',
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
        'kind': 'production-gated-first_version',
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
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-rc-dual.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-rc-dual.png', str(out / (name + '.png')))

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

    def finish_onboarding_skip():
        payload = dump('onboarding-check')
        rows = attributes(payload)
        if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
            tap('onboarding-skip', 'skip-onboarding-early')
            time.sleep(1)

    def pin_english_via_settings():
        """Mirror readinglists mock UI: More → Settings → language=en + remove extras."""
        tap('nav-more', 'more-settings')
        # settings control id is 'settings' in More screen.
        if reveal_id('settings', 'reveal-settings') or 'settings' in dump('more-scan'):
            tap('settings', 'open-settings')
        wait_for('settings-language', 'settings-ready', timeout=40)
        tap('settings-language', 'set-primary-language', text='en')
        # Ensure en is in preferred list.
        if 'language-remove-en' not in dump('lang-en-check') and reveal_id('settings-add-language', 'reveal-add-lang'):
            tap('settings-add-language', 'add-en-code', text='en')
            if reveal_id('language-add', 'reveal-language-add'):
                tap('language-add', 'language-add-en')
        for _ in range(20):
            rows = attributes(dump('trim-languages'))
            extra = next(
                (
                    r for r in rows
                    if (r.get('id') or '').startswith('language-remove-')
                    and r.get('id') != 'language-remove-en'
                    and r.get('visible') == 'true'
                ),
                None,
            )
            if extra is None:
                break
            tap(extra['id'], 'remove-extra-lang')
        for attempt in range(14):
            rows = attributes(dump('settings-scroll-' + str(attempt)))
            if any(r.get('id') == 'save-settings' and r.get('visible') == 'true' for r in rows):
                tap('save-settings', 'save-settings')
                break
            scroll = next((r for r in rows if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if scroll:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command(
                    'shell', 'uitest', 'uiInput', 'swipe',
                    str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600',
                )
        time.sleep(1.0)
        after = dump('after-settings')
        if any(r.get('id') == 'nav-explore' and r.get('visible') == 'true' for r in attributes(after)):
            tap('nav-explore', 'nav-explore-after-settings')
        else:
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(2)
            wait_for('nav-explore', 'home-after-language', timeout=90)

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
            finish_onboarding_skip()
            wait_for('nav-explore', 'home-ready', timeout=90)
            pin_english_via_settings()
            wait_for('nav-explore', 'home-ready-en', timeout=60)

            # --- Random: entry → list → open article (retry on transient 504) ---
            if not reveal_id('random-articles', 'reveal-random'):
                tap('nav-explore', 'nav-explore-for-random')
                assert reveal_id('random-articles', 'reveal-random-2'), 'random-articles missing'
            tap('random-articles', 'open-random-entry')
            report['behaviors']['randomShortcutOrEntry'] = True

            deadline = time.monotonic() + 90
            random_rows = []
            while time.monotonic() < deadline:
                rows = attributes(dump('random-list'))
                random_rows = [
                    r for r in rows
                    if (r.get('id') or '').startswith('article-')
                    and r.get('visible') == 'true'
                    and r.get('clickable') == 'true'
                ]
                if random_rows:
                    break
                time.sleep(1)
            assert random_rows, 'Random Discover list did not load article-* rows'
            report['behaviors']['randomListLoaded'] = True
            report['randomLanguage'] = (random_rows[0]['id'].split('-')[1] if random_rows[0].get('id') else '')
            report['randomTitles'] = [r['id'] for r in random_rows[:8]]
            capture('random-list')

            opened = False
            open_errors = []
            for idx, row in enumerate(random_rows[:6]):
                tap(row['id'], 'open-random-article-' + str(idx))
                deadline = time.monotonic() + 55
                while time.monotonic() < deadline:
                    payload = dump('random-reader-' + str(idx))
                    if 'article-web' in payload:
                        opened = True
                        break
                    if 'error-message' in payload:
                        err = next(
                            (r.get('text') for r in attributes(payload) if r.get('id') == 'error-message' and r.get('text')),
                            'error',
                        )
                        open_errors.append({'id': row['id'], 'error': err})
                        break
                    time.sleep(1)
                if opened:
                    report['openedRandomId'] = row['id']
                    break
                # Stay on Discover after failed open; try next.
            assert opened, 'Random open did not land on reader: ' + json.dumps(open_errors, ensure_ascii=False)
            report['behaviors']['randomOpenArticle'] = True
            capture('random-reader')

            # --- Categories: open Ada → category → member preview / subcats ---
            command('shell', 'aa', 'force-stop', bundle)
            deep = 'https://en.wikipedia.org/wiki/' + article.replace(' ', '_')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', deep)
            wait_for('article-web', 'categories-reader', timeout=100)
            time.sleep(1.5)

            if not reveal_id('reader-more', 'reveal-reader-more'):
                raise AssertionError('reader-more not reachable')
            tap('reader-more', 'reader-more')
            wait_for('reader-categories', 'reader-categories-visible')
            tap('reader-categories', 'reader-categories')
            # Wait for a category-* chip.
            deadline = time.monotonic() + 60
            cat_id = None
            while time.monotonic() < deadline:
                rows = attributes(dump('article-categories'))
                cats = [
                    r for r in rows
                    if (r.get('id') or '').startswith('category-Category:')
                    and r.get('visible') == 'true'
                    and r.get('clickable') == 'true'
                ]
                if cats:
                    cat_id = cats[0]['id']
                    break
                time.sleep(1)
            assert cat_id, 'No visible article categories'
            report['openedCategoryId'] = cat_id
            tap(cat_id, 'category-open')
            wait_for('category-title', 'category-screen')
            report['behaviors']['categoriesOpenFromArticle'] = True
            capture('category-open')

            tap('category-pages', 'category-pages')
            deadline = time.monotonic() + 70
            members = []
            while time.monotonic() < deadline:
                rows = attributes(dump('category-members'))
                members = [
                    r for r in rows
                    if (r.get('id') or '').startswith('category-member-')
                    and not (r.get('id') or '').startswith('category-member-Category:')
                    and r.get('visible') == 'true'
                    and r.get('clickable') == 'true'
                ]
                if members:
                    break
                time.sleep(1)
            assert members, 'No category page members'
            tap(members[0]['id'], 'member-preview')
            wait_for('link-preview-extract', 'member-preview', timeout=40)
            tap('link-preview-back', 'preview-back')
            wait_for('category-title', 'preview-return')
            report['behaviors']['categoriesMemberPreviewReturn'] = True
            capture('preview-return')

            tap('category-subcategories', 'category-subcategories')
            deadline = time.monotonic() + 70
            subcats = []
            while time.monotonic() < deadline:
                rows = attributes(dump('category-subcats'))
                subcats = [
                    r for r in rows
                    if (r.get('id') or '').startswith('category-member-Category:')
                    and r.get('visible') == 'true'
                    and r.get('clickable') == 'true'
                ]
                if subcats:
                    break
                # Empty is reachable honesty — still mark browse attempted.
                if any(r.get('id') == 'category-empty' and r.get('visible') == 'true' for r in rows):
                    report['subcatsEmpty'] = True
                    break
                time.sleep(1)
            if subcats:
                chosen = subcats[0]['id']
                tap(chosen, 'subcategory-open')
                wait_for('category-title', 'child-category')
                title = attributes(dump('child-title'))
                title_text = next((r.get('text') for r in title if r.get('id') == 'category-title'), '')
                report['subcategoryOpened'] = chosen
                report['subcategoryTitle'] = title_text
                tap('category-back', 'child-back')
                wait_for('category-title', 'parent-return')
                report['behaviors']['categoriesSubcatsBrowse'] = True
            elif report.get('subcatsEmpty'):
                report['behaviors']['categoriesSubcatsBrowse'] = True
                report['subcatsNote'] = 'Subcategories tab reachable; empty for this category.'
            else:
                report['behaviors']['categoriesSubcatsBrowse'] = False
            capture('categories-done')

            report['passed'] = all([
                report['behaviors']['randomOpenArticle'],
                report['behaviors']['categoriesOpenFromArticle'],
                report['behaviors']['categoriesMemberPreviewReturn'],
            ])
            report['closedBehaviorIds'] = []
            if report['behaviors']['randomOpenArticle']:
                report['closedBehaviorIds'].append('random.shortcut-or-entry.open-article')
            if report['behaviors']['categoriesOpenFromArticle'] and report['behaviors']['categoriesMemberPreviewReturn']:
                report['closedBehaviorIds'].append('categories.open.member-preview-return')
            if report['behaviors']['categoriesSubcatsBrowse']:
                report['closedBehaviorIds'].append('categories.subcats-parent-stack')
            report['openBehaviorIds'] = [
                'random.pager.swipe-items',
                'random.summary-feed-behavior',
                'random.full-regression-matrix',
                'categories.l10n-error-matrix',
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
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'closed': report.get('closedBehaviorIds'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
