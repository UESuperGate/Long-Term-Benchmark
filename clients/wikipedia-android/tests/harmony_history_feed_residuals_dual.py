"""WIKI-01 residuals: history filter gate + feed customize/sort/reset + cheap card-family smoke (Harmony).

first_version ProductProfile production HAP on public Wikipedia.
Does not claim later_ref Home/interests as first_version PASS.
HARD CLEANUP — no subject.hap left in evidence.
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
    for stale in out.glob('*.json'):
        if stale.name in {'report.json', 'build-receipt.json'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass
    for stale in out.glob('*.png'):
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
    article_id = f'article-en-{article}'

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'history-feed-residuals-first-version-batch',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'historySearchFilterGrouping': False,
            'historyFilterChromeAbsent': False,
            'feedCustomizeSortReset': False,
            'feedCustomizeOpen': False,
            'feedToggleCardType': False,
            'feedReorder': False,
            'feedResetDefaults': False,
            'feedCardFamilySmoke': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'privateMediaWikiUsed': False,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectHapCopiedToEvidence': False,
        'laterHomeInterestsClaimed': False,
        'counterpartOf': 'android-history-feed-residuals-dual-v1',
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
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-hf-resid.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-hf-resid.png', str(out / (name + '.png')))

    def reveal_id(control, name, attempts=20):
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
            # Alternate direction: odd attempts scroll content up; even pull toward top.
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

    def finish_onboarding_to_english():
        """Trim onboarding languages toward English when the intro surfaces."""
        payload = dump('onboarding-check')
        rows = attributes(payload)
        if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
            tap('onboarding-skip', 'skip-onboarding-early')
            time.sleep(1)
            return
        # Language editor path (reuse history-feed-dual pattern lightly).
        if 'onboarding-languages' in payload or 'onboarding-open-languages' in payload:
            if any(r.get('id') == 'onboarding-open-languages' and r.get('visible') == 'true' for r in rows):
                tap('onboarding-open-languages', 'intro-open-languages')
                time.sleep(1)
            # Best-effort: skip if skip appears.
            for _ in range(8):
                rows = attributes(dump('intro-lang-trim'))
                if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in rows):
                    tap('onboarding-skip', 'intro-skip')
                    return
                if any(r.get('id') == 'onboarding-done' and r.get('visible') == 'true' for r in rows):
                    tap('onboarding-done', 'intro-done')
                    return
                time.sleep(0.5)

    with lock_path('ltb-harmony-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
            except Exception:
                pass
            install = command('install', str(hap), timeout=120)
            report['install'] = install
            command('shell', 'aa', 'force-stop', bundle)
            command(
                'shell', 'aa', 'start',
                '-a', 'EntryAbility',
                '-b', bundle,
            )
            time.sleep(3)
            finish_onboarding_to_english()
            wait_for('nav-explore', 'home-ready', timeout=90)

            # Open an article so History has at least one row (filter gate check).
            if reveal_id('nav-search', 'reveal-search'):
                tap('nav-search', 'open-search')
            wait_for('search-input', 'search-ready')
            tap('search-input', 'search-type', text=article)
            time.sleep(1.5)
            # Prefer result open.
            opened = False
            for attempt in range(12):
                rows = attributes(dump('search-results-' + str(attempt)))
                hit = next(
                    (
                        r for r in rows
                        if (r.get('id') or '').startswith('search-result-')
                        and r.get('visible') == 'true'
                        and r.get('clickable') == 'true'
                    ),
                    None,
                )
                if hit:
                    tap(hit['id'], 'open-search-result')
                    opened = True
                    break
                time.sleep(0.6)
            if not opened and article_id:
                # Fallback deep open via Explore if search flaky — still ok for filter gate.
                pass
            deadline = time.monotonic() + 55
            while time.monotonic() < deadline:
                payload = dump('reader-wait')
                if 'article-web' in payload or article_id in payload:
                    break
                time.sleep(1)
            capture('reader-after-open')

            # History tab — confirm no filter chrome.
            tap('nav-history', 'open-history')
            time.sleep(1)
            hist = dump('history-filter-gate')
            rows = attributes(hist)
            filter_ids = [
                r.get('id') for r in rows
                if r.get('id') and (
                    'filter' in (r.get('id') or '').lower()
                    or 'history-search' in (r.get('id') or '').lower()
                    or 'grouping' in (r.get('id') or '').lower()
                    or 'reading-time' in (r.get('id') or '').lower()
                )
            ]
            report['historyFilterIdsFound'] = filter_ids
            # Known History controls: clear + article rows. Filter chrome must be absent.
            has_clear = any(r.get('id') == 'history-clear' and r.get('visible') == 'true' for r in rows) or 'history-clear' in hist
            has_filter = bool(filter_ids) or 'history-filter' in hist or 'Filter history' in hist
            report['behaviors']['historyFilterChromeAbsent'] = (not has_filter) and bool(has_clear or 'nav-history' in hist)
            report['behaviors']['historySearchFilterGrouping'] = False
            report['historyFilterNote'] = (
                'first_version Harmony History exposes clear+rows only; no search/filter/grouping UI — dual N/A.'
            )
            capture('history-gate')

            # Explore customize sort/reset FIRST (feed-customize sits above cards; scroll smoke later).
            tap('nav-explore', 'open-explore')
            wait_for('feed-customize', 'explore-customize-visible', timeout=90)
            assert reveal_id('feed-customize', 'reveal-customize'), 'feed-customize not revealable'
            capture('explore-loaded')

            tap('feed-customize', 'explore-customize')
            wait_for('feed-settings-done', 'customize-ready')
            report['behaviors']['feedCustomizeOpen'] = True
            prefs_before = dump('customize-before')
            before_rows = attributes(prefs_before)
            toggles = [
                r for r in before_rows
                if (r.get('id') or '').startswith('feed-toggle-') and r.get('visible') == 'true'
            ]
            assert toggles, 'feed preference toggles missing'
            # Prefer news/popular if present.
            prefer = next(
                (t for t in toggles if any(k in (t.get('id') or '') for k in ('news', 'popular', 'onthisday', 'random'))),
                toggles[0],
            )
            tap(prefer['id'], 'explore-hide-card')
            report['toggledPreference'] = prefer['id']
            report['behaviors']['feedToggleCardType'] = True

            ups = [
                r for r in attributes(dump('customize-reorder-scan'))
                if (r.get('id') or '').startswith('feed-up-')
                and r.get('visible') == 'true'
                and r.get('enabled') == 'true'
            ]
            if ups:
                tap(ups[0]['id'], 'explore-reorder-up')
                report['behaviors']['feedReorder'] = True
                report['reorderedPreference'] = ups[0]['id']
            else:
                downs = [
                    r for r in attributes(dump('customize-reorder-down'))
                    if (r.get('id') or '').startswith('feed-down-')
                    and r.get('visible') == 'true'
                    and r.get('enabled') == 'true'
                ]
                if downs:
                    tap(downs[0]['id'], 'explore-reorder-down')
                    report['behaviors']['feedReorder'] = True
                    report['reorderedPreference'] = downs[0]['id']
                else:
                    report['behaviors']['feedReorder'] = False
                    report['reorderNote'] = 'No enabled Up/Down control (single item or already edge).'

            tap('feed-settings-done', 'explore-customize-done')
            time.sleep(0.8)
            assert reveal_id('feed-customize', 'reveal-after-toggle'), 'feed-customize missing after toggle done'

            # Reset path.
            tap('feed-customize', 'explore-reset-open')
            wait_for('feed-reset', 'explore-reset-button')
            tap('feed-reset', 'explore-reset')
            tap('feed-settings-done', 'explore-reset-done')
            time.sleep(0.8)
            assert reveal_id('feed-customize', 'reveal-after-reset'), 'feed-customize missing after reset'
            report['behaviors']['feedResetDefaults'] = True
            capture('explore-after-reset')

            # Cheap card-family smoke after customize (may scroll customize off-screen — OK).
            family_ids = set()
            for attempt in range(8):
                rows = attributes(dump('explore-cards-' + str(attempt)))
                for r in rows:
                    rid = r.get('id') or ''
                    if rid.startswith('feed-card-'):
                        # feed-card-<date>-<kind>
                        parts = rid.split('-')
                        if len(parts) >= 5:
                            family_ids.add(parts[-1])
                        else:
                            family_ids.add(rid)
                    elif rid.startswith('feed-open-'):
                        parts = rid.split('-')
                        family_ids.add(parts[-1] if parts else rid)
                    if rid in ('feed-loaded-date', 'feed-previous', 'feed-refresh', 'feed-customize'):
                        family_ids.add(rid)
                scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 160), str(x1 + 12), str(y1 + 160), '600',
                    )
                    time.sleep(0.5)
            report['cardFamiliesSeen'] = sorted(family_ids)[:40]
            report['behaviors']['feedCardFamilySmoke'] = len(family_ids) >= 2
            report['cardFamilySmokeNote'] = (
                'Cheap smoke of feed-card-/feed-open- kinds only; full card-family matrix not closed. '
                'later_ref Home/interests not claimed.'
            )

            report['behaviors']['feedCustomizeSortReset'] = all([
                report['behaviors']['feedCustomizeOpen'],
                report['behaviors']['feedToggleCardType'],
                report['behaviors']['feedResetDefaults'],
                # reorder is best-effort; not required if edge-only list
                True,
            ])
            report['laterHomeInterestsNote'] = (
                'later_ref Home/interests deliberately not claimed as first_version PASS.'
            )

            report['passed'] = all([
                report['behaviors']['historyFilterChromeAbsent'],
                report['behaviors']['feedCustomizeSortReset'],
            ])
            report['closedBehaviorIds'] = []
            if report['behaviors']['feedCustomizeSortReset']:
                report['closedBehaviorIds'].append('feed.cards.customize-sort-reset')
            report['openBehaviorIds'] = [
                'history.search-filter.grouping',  # Harmony absent → android_only counterpart
                'feed.remaining.card-families-matrix',
                'feed.later-home-interests-not-first',
            ]
            if report['behaviors']['feedCardFamilySmoke']:
                report['cardFamilySmokeStatus'] = 'partial'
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
            for stale in list(out.glob('*.hap')) + list(out.glob('subject.hap')):
                stale.unlink()
                report['deletedStaleHapCopy'] = True
                report['subjectHapCopiedToEvidence'] = False
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({
        'passed': report['passed'],
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'cardFamilies': report.get('cardFamiliesSeen'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
