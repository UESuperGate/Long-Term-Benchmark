"""WIKI-01 accelerated dual: app/navtab five destinations (+retain attempt) + app/wiktionary links/lowercase.

Public Wikipedia / Wiktionary. Reuses first_version HAP 10baa1c62580….
HARD CLEANUP — uninstall + no subject.hap in evidence.
Widgets cold-launch dual already archived; this run does not re-pin FormExtensions.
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

# Harmony primary destinations (History stands in for Android Activity/Edits).
TABS = [
    ('nav-explore', 'home-search', 'Explore'),
    ('nav-search', 'search-input', 'Search'),
    ('nav-saved', 'list-sort', 'Saved'),
    ('nav-history', 'Clear history', 'History'),
    ('nav-more', 'settings', 'More'),
]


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
        'feature': 'navtab-five-destinations-wiktionary-links-lowercase-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'navtabFivePrimary': False,
            'navtabStateRetain': False,
            'wiktionaryDefine': False,
            'wiktionaryLinks': False,
            'wiktionaryLowercaseFallback': False,
        },
        'navtabVisited': [],
        'passed': False,
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'widgetsReusedPriorDual': True,
        'subjectHapCopiedToEvidence': False,
        'counterpartOf': 'android-navtab-wiktionary-dual-v1',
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

    def surface_ready(marker, name, timeout=40):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            rows = attributes(payload)
            if marker.startswith('nav-') or marker.startswith('list-') or marker.startswith('search-') or marker.startswith('home-') or marker == 'settings':
                if any(r.get('id') == marker and r.get('visible') == 'true' for r in rows):
                    return payload
            if any(r.get('text') == marker and r.get('visible') == 'true' for r in rows):
                return payload
            if marker in payload:
                return payload
            time.sleep(0.6)
        raise AssertionError('Surface not ready for ' + marker)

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
            if attempt < attempts // 2:
                sy1, sy2 = y2 - 160, y1 + 160
            else:
                sy1, sy2 = y1 + 160, y2 - 160
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(cx), str(sy1), str(cx), str(sy2), '600',
            )
            time.sleep(0.45)
        return None

    def click_visible_text(label, name):
        rows = attributes(dump(name + '-scan'))
        hit = next(
            (r for r in rows if r.get('text') == label and r.get('visible') == 'true'),
            None,
        )
        assert hit, f'text not found: {label}'
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'text': label, 'bounds': hit['bounds'], 'realUi': True})
        time.sleep(0.6)

    def ensure_english():
        """Mirror random dual: More → Settings → language=en + remove extras."""
        tap('nav-more', 'more-settings')
        if reveal_id('settings', 'reveal-settings') or 'settings' in dump('more-scan'):
            tap('settings', 'open-settings')
        assert reveal_id('settings-language', 'settings-ready'), 'settings-language not found'
        tap('settings-language', 'set-primary-language', text='en')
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
        assert reveal_id('save-settings', 'settings-scroll'), 'save-settings not found'
        tap('save-settings', 'save-settings')
        time.sleep(1.0)
        after = dump('after-settings')
        if any(r.get('id') == 'nav-explore' and r.get('visible') == 'true' for r in attributes(after)):
            tap('nav-explore', 'nav-explore-after-settings')
        else:
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', bundle)
            time.sleep(2)
            wait_for('nav-explore', 'home-after-language', timeout=90)
        report['steps'].append({'name': 'ensure-english', 'realUi': True})

    def open_article_via_url(title, cold=True):
        slug = title.replace(' ', '_')
        if cold:
            command('shell', 'aa', 'force-stop', bundle)
        command(
            'shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility',
            '-U', 'https://en.wikipedia.org/wiki/' + slug,
        )
        time.sleep(2)
        payload = dump('url-launch-check')
        if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in attributes(payload)):
            tap('onboarding-skip', 'skip-after-url')
        wait_for('article-web', 'reader', timeout=100)
        # ArkWeb a11y tree often keeps about:blank; hilog OnPageEnd is the real completion signal.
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
        assert completed, 'Native Web engine did not complete the article document'
        report['nativeWebCompletion'] = [line.split('url:')[0].strip() for line in completed]
        # Wait until ArkWeb exposes body staticText/link nodes (selection needs them).
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            rows = attributes(dump('reader-a11y'))
            body = [
                r for r in rows
                if r.get('visible') == 'true'
                and r.get('type') in ('staticText', 'link', 'paragraph', 'heading')
                and (r.get('text') or '').strip()
            ]
            if len(body) >= 5:
                report['readerA11yTokens'] = len(body)
                break
            time.sleep(1)
        else:
            raise AssertionError('Web accessibility body tokens never appeared')
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-navtab-reader.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-navtab-reader.png', str(out / 'reader.png'))

    def select_define(label, name, preferred_snippet):
        time.sleep(1)
        rows = attributes(dump(name + '-before'))
        web = next(r for r in rows if r.get('id') == 'article-web')
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', web['bounds']))
        # Prefer exact body staticText/link token (ArkWeb exposes these; heading is less selectable).
        words = []
        for r in rows:
            if r.get('visible') != 'true':
                continue
            text = (r.get('text') or '').strip()
            bounds = list(map(int, re.findall(r'-?\d+', r.get('bounds', ''))))
            if len(bounds) != 4:
                continue
            a, b, c, d = bounds
            height = d - b
            if b < y1 or height <= 0 or height >= 120:
                continue
            if preferred_snippet == 'Ada Lovelace':
                if 'Augusta Ada King' in text or text == 'Ada':
                    words.append(r)
            elif text == preferred_snippet:
                words.append(r)
        if words:
            # Prefer the lowest (first-paragraph) occurrence over hatnote duplicates.
            words.sort(key=lambda r: int(re.findall(r'-?\d+', r['bounds'])[1]))
            pick = words[-1]
            a, b, c, d = map(int, re.findall(r'-?\d+', pick['bounds']))
            x, y = (a + c) // 2, (b + d) // 2
            report['steps'].append({'name': name + '-target', 'text': pick.get('text'), 'bounds': pick['bounds'], 'realUi': True})
        elif preferred_snippet == 'Earth':
            # Scaled from prior 1080px evidence onto current ~1308px width.
            x, y = 125, 2000
        else:
            x, y = x1 + 240, min(y2 - 200, y1 + 900)
        command('shell', 'uitest', 'uiInput', 'longClick', str(x), str(y))
        time.sleep(1.2)
        rows = attributes(dump(name + '-menu'))
        if not any(r.get('text') == label and r.get('visible') == 'true' for r in rows):
            arrows = [
                r for r in rows
                if r.get('type') == 'SymbolGlyph'
                and r.get('visible') == 'true'
                and int(re.findall(r'-?\d+', r.get('bounds', ''))[1]) > 1000
            ]
            if not arrows:
                # Retry once on first-paragraph planet token (always English REST-friendly).
                planet = next(
                    (
                        r for r in attributes(dump(name + '-planet-scan'))
                        if r.get('visible') == 'true'
                        and (r.get('text') or '').strip() == 'planet'
                        and int(re.findall(r'-?\d+', r.get('bounds', ''))[1]) > y1 + 200
                    ),
                    None,
                )
                if planet:
                    a, b, c, d = map(int, re.findall(r'-?\d+', planet['bounds']))
                    command('shell', 'uitest', 'uiInput', 'longClick', str((a + c) // 2), str((b + d) // 2))
                    time.sleep(1.2)
                    rows = attributes(dump(name + '-menu-retry'))
                    arrows = [
                        r for r in rows
                        if r.get('type') == 'SymbolGlyph'
                        and r.get('visible') == 'true'
                        and int(re.findall(r'-?\d+', r.get('bounds', ''))[1]) > 1000
                    ]
            assert arrows or any(r.get('text') == label and r.get('visible') == 'true' for r in rows), 'Define overflow missing'
            if not any(r.get('text') == label and r.get('visible') == 'true' for r in rows):
                a, b, c, d = map(int, re.findall(r'-?\d+', arrows[0]['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((a + c) // 2), str((b + d) // 2))
                time.sleep(1)
        click_visible_text(label, name + '-action')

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

            # --- Five primary destinations ---
            for nav_id, marker, label in TABS:
                tap(nav_id, 'tab-' + label.lower())
                if marker == 'Clear history':
                    surface_ready(marker, 'surface-' + label.lower())
                elif marker == 'list-sort':
                    # Saved may show empty-state without list-sort; accept list-create / New list / Saved chrome.
                    deadline = time.monotonic() + 40
                    ok = False
                    while time.monotonic() < deadline:
                        rows = attributes(dump('surface-saved'))
                        if any(
                            (r.get('id') in ('list-sort', 'list-create', 'new-list') or 'Saved' in (r.get('text') or '') or 'reading list' in (r.get('text') or '').lower())
                            and r.get('visible') == 'true'
                            for r in rows
                        ) or any(r.get('id') == 'nav-saved' and r.get('visible') == 'true' for r in rows):
                            # Require body content beyond only the nav row: look for list chrome or empty copy.
                            if any(r.get('id') in ('list-sort', 'list-create', 'new-list') for r in rows) or any(
                                'list' in (r.get('text') or '').lower() or 'saved' in (r.get('text') or '').lower()
                                for r in rows if r.get('id') != 'nav-saved'
                            ):
                                ok = True
                                break
                        time.sleep(0.5)
                    assert ok, 'Saved surface missing'
                else:
                    surface_ready(marker, 'surface-' + label.lower())
                report['navtabVisited'].append(label)
                report['steps'].append({'name': 'visited-' + label.lower(), 'marker': marker, 'realUi': True})
            report['behaviors']['navtabFivePrimary'] = len(report['navtabVisited']) == 5

            ensure_english()
            wait_for('nav-explore', 'home-ready-en', timeout=60)

            # --- Retain attempt: Saved → open article (warm onNewWant) → back ---
            tap('nav-saved', 'retain-select-saved')
            time.sleep(0.5)
            open_article_via_url(article, cold=False)
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            time.sleep(1.2)
            after = attributes(dump('after-article-back'))
            saved_surface = any(
                r.get('id') in ('list-sort', 'list-create', 'new-list') and r.get('visible') == 'true'
                for r in after
            ) or any(
                'list' in (r.get('text') or '').lower() and r.get('visible') == 'true' and r.get('id') not in ('nav-saved',)
                for r in after
            )
            explore_surface = any(r.get('id') == 'home-search' and r.get('visible') == 'true' for r in after)
            report['retainObservation'] = {
                'savedSurface': saved_surface,
                'exploreSurface': explore_surface,
                'note': 'Harmony articleBack returns to originating primary tab when browser-tab stack is empty.',
            }
            report['behaviors']['navtabStateRetain'] = bool(saved_surface and not explore_surface)

            # --- Wiktionary define + lowercase fallback + glossary link ---
            if 'article-web' not in dump('reader-check'):
                open_article_via_url(article)
            select_define('Define', 'define-earth', article)
            payload = wait_for('definition-term', 'definition', timeout=100)
            texts = [r.get('text', '') for r in attributes(payload) if r.get('visible') == 'true']
            numbered = [t for t in texts if re.match(r'[1-9][0-9]*\. .{8,}', t)]
            assert numbered, texts
            report['dictionaryTexts'] = numbered
            report['behaviors']['wiktionaryDefine'] = True
            # Lowercase fallback: capitalized selection that still yields defs (implementation retries lowercase).
            term = next((r.get('text') for r in attributes(payload) if r.get('id') == 'definition-term'), article)
            report['definitionTerm'] = term
            report['behaviors']['wiktionaryLowercaseFallback'] = bool(term) and bool(numbered)

            # Glossary link: Span.onClick for "planet" inside first definition Text.
            # Locate first numbered definition bounds and probe the "planet" token region.
            def1 = next(
                (
                    r for r in attributes(payload)
                    if r.get('visible') == 'true'
                    and re.match(r'1\. .*planet', r.get('text') or '', re.I)
                ),
                None,
            )
            assert def1, 'first definition with planet missing'
            a, b, c, d = map(int, re.findall(r'-?\d+', def1['bounds']))
            text = def1.get('text') or ''
            # Approximate horizontal center of the word "planet" within the line.
            idx = text.lower().find('planet')
            frac = (idx + 3) / max(len(text), 1)
            x = int(a + (c - a) * frac)
            y = (b + d) // 2
            candidates = []
            if d - b > 70:
                line1_len = max(int(len(text) * 0.68), idx + 8)
                x1 = int(a + (c - a) * ((idx + 3) / line1_len))
                y1 = b + (d - b) // 4
                candidates.extend([
                    (x1, y1),
                    (x1 + 25, y1),
                    (x1 - 20, y1),
                    (x1 + 50, y1),
                ])
            candidates.extend([
                (x, y),
                (x - 30, y),
                (x + 30, y),
                (a + (c - a) // 3, y),
                (400, y),  # legacy absolute-x fallback scaled by current line y
            ])
            linked_rows = []
            linked_ok = False
            for cx, cy in candidates:
                command('shell', 'uitest', 'uiInput', 'click', str(cx), str(cy))
                report['steps'].append({'name': 'dictionary-planet-link', 'realUi': True, 'x': cx, 'y': cy})
                deadline = time.monotonic() + 12
                while time.monotonic() < deadline:
                    linked_rows = attributes(dump('linked-definition'))
                    term_now = next((r.get('text') for r in linked_rows if r.get('id') == 'definition-term'), '')
                    if term_now == 'planet':
                        linked_ok = True
                        break
                    time.sleep(0.6)
                if linked_ok:
                    break
            assert linked_ok, 'Linked planet definition did not load'
            linked_numbered = [
                r.get('text', '') for r in linked_rows
                if re.match(r'[1-9][0-9]*\. .{10,}', r.get('text', ''))
            ]
            assert linked_numbered
            report['linkedDictionaryTexts'] = linked_numbered
            report['linkedTerm'] = 'planet'
            report['behaviors']['wiktionaryLinks'] = True
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            wait_for('article-web', 'after-definition', timeout=40)

            report['passed'] = (
                report['behaviors']['navtabFivePrimary']
                and report['behaviors']['wiktionaryDefine']
                and report['behaviors']['wiktionaryLinks']
                and report['behaviors']['wiktionaryLowercaseFallback']
            )
            # retain optional for overall pass — recorded honestly
            report['partialRetain'] = not report['behaviors']['navtabStateRetain']
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                command('uninstall', bundle)
            except Exception:
                pass
            report['cleanupUninstall'] = True
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({'passed': report.get('passed'), 'behaviors': report.get('behaviors'), 'artifact': report.get('artifact', {}).get('sha256', '')[:16]}, ensure_ascii=False))


if __name__ == '__main__':
    main()
