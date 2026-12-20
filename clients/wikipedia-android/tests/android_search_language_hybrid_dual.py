"""WIKI-01 Android dual: search language zero-result fallback + hybrid first_version gate.

Reuses prodDebug APK c286ec73a08b…. Serial emulator-5554.
Behaviors:
  - search.language.zero-result-fallback (ki empty → en NoSearchResults chip + switch)
  - search.hybrid.first-version-gated (NEGATIVE — no hybrid/semantic search entry on 50566)
Do NOT claim later_ref / r50574 hybrid product dual.
HARD CLEANUP: no APK copy in evidence; uninstall after run.
NO invent dual_pass.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

EXPECTED_APK_PREFIX = 'c286ec73a08b'
PRIOR = [
    'audits/wikipedia_full_migration_20261210/search-hybrid-prep-20261215/README.md',
    'audits/wikipedia_full_migration_20261210/harmony-search-language-v4/report.json',
    'audits/wikipedia_full_migration_20261210/harmony-version-gate-r50566-v1/report.json',
]
QUERY = 'History of the New York Jets'
HYBRID_MARKERS = (
    'hybrid search',
    'semantic search',
    'search-hybrid',
    'turn off hybrid',
    'retry hybrid',
)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument(
        '--apk',
        type=Path,
        default=ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk',
    )
    parser.add_argument('--query', default=QUERY)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for stale in list(out.glob('*.xml')) + list(out.glob('*.png')) + list(out.glob('*.apk')) + list(out.glob('*.json')):
        if stale.name in {'report.json', 'README.md', 'test-source.py', 'prefs.json', 'prefs-patched.json'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    package = 'org.wikipedia'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = args.apk.resolve()
    query = args.query

    report: dict = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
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
        'subjectApkCopiedToEvidence': False,
        'priorEvidenceLinked': PRIOR,
        'counterpartOf': 'harmony-search-language-hybrid-dual-v1',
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
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_APK_PREFIX), digest
    report['artifact'] = {
        'sha256': digest,
        'bytes': apk.stat().st_size,
        'kind': 'first_version-baseline-prodDebug',
        'path': str(apk),
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedExpected': True,
        'productionRebuildReason': f'reuse baseline-50566 first_version APK ({EXPECTED_APK_PREFIX}…)',
    }

    def command(*values, timeout=90):
        if values and values[0] == 'shell':
            argv = [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        else:
            argv = [adb, '-s', args.serial, *values]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values, timeout=45):
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    def dump(name):
        remote = '/data/local/tmp/ltb-search-lang-hybrid-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                soft('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                text = command('shell', 'cat', remote)
                tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1.5)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

    def found(tree, value, field='resource-id'):
        return bool(matches(tree, value, field))

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({
            'name': name,
            'id': node.get('resource-id'),
            'text': node.get('text'),
            'contentDesc': node.get('content-desc'),
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.7)

    def tap(value, name, field='resource-id'):
        nodes = wait(value, name + '-before', field)
        tap_node(nodes[0], name)

    def dismiss_overlays(tree):
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            tap_node(matches(tree, package + ':id/fragment_onboarding_skip_button')[0], 'skip-onboarding')
            return True
        if matches(tree, package + ':id/closeButton'):
            tap_node(matches(tree, package + ':id/closeButton')[0], 'dismiss-promo-close')
            return True
        tips = [n for n in tree.iter('node') if n.get('resource-id') == package + ':id/buttonView' and n.get('text') == 'Got it']
        if tips:
            tap_node(tips[0], 'dismiss-tip')
            return True
        closes = [n for n in tree.iter('node') if (n.get('content-desc') or '') == 'Close' and n.get('clickable') == 'true']
        if closes:
            tap_node(closes[0], 'dismiss-promo-desc')
            return True
        allow = [
            n for n in tree.iter('node')
            if (n.get('text') or '') in ('Allow', 'While using the app', 'ONLY THIS TIME') and n.get('clickable') == 'true'
        ]
        if allow:
            tap_node(allow[0], 'permission-allow')
            return True
        return False

    def wait(value, name, field='resource-id', timeout=70):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            nodes = matches(tree, value, field)
            if nodes:
                return nodes
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/ltb-search-lang-hybrid.png')
        command('pull', '/sdcard/ltb-search-lang-hybrid.png', str(out / (name + '.png')))

    def read_prefs(tag='prefs'):
        raw = command('shell', 'run-as', package, 'cat', f'shared_prefs/{package}_preferences.xml')
        (out / (tag + '-raw.xml')).write_text(raw, encoding='utf8')
        root = ET.fromstring(raw)
        prefs = {}
        for child in root:
            key = child.get('name')
            if child.tag == 'string':
                prefs[key] = child.text or ''
            elif child.tag == 'int':
                prefs[key] = int(child.get('value'))
            elif child.tag == 'boolean':
                prefs[key] = child.get('value') == 'true'
            elif child.tag == 'long':
                prefs[key] = int(child.get('value'))
        (out / (tag + '.json')).write_text(json.dumps(prefs, indent=2), encoding='utf8')
        return prefs

    def patch_language_app(value='ki,en'):
        """Set preferred Wikipedia languages via shared_prefs (first_version twin of Harmony ki+en)."""
        prefs_path = f'/data/data/{package}/shared_prefs/{package}_preferences.xml'
        # Ensure prefs exist by launching once first.
        raw = command('shell', 'run-as', package, 'cat', f'shared_prefs/{package}_preferences.xml')
        if '<string name="languageApp"' in raw:
            patched = re.sub(
                r'<string name="languageApp">[^<]*</string>',
                f'<string name="languageApp">{value}</string>',
                raw,
                count=1,
            )
        else:
            patched = raw.replace(
                '</map>',
                f'    <string name="languageApp">{value}</string>\n</map>',
            )
        local = out / 'prefs-patched.xml'
        local.write_text(patched, encoding='utf8')
        # Push via run-as writable path
        remote_tmp = '/data/local/tmp/ltb-lang-prefs.xml'
        command('push', str(local), remote_tmp)
        command('shell', 'run-as', package, 'cp', remote_tmp, f'shared_prefs/{package}_preferences.xml')
        report['languageAppPatched'] = value
        report['developerSettingsVia'] = 'shared_prefs-patch'
        return value

    def open_search():
        tree = dump('home-for-search')
        dismiss_overlays(tree)
        tree = dump('home-for-search-2')
        if found(tree, package + ':id/nav_tab_search'):
            tap(package + ':id/nav_tab_search', 'search-tab')
        elif found(tree, package + ':id/search_card'):
            tap(package + ':id/search_card', 'open-search-card-home')
        else:
            tap(package + ':id/nav_tab_explore', 'explore-for-search')
            wait(package + ':id/search_card', 'search-card-wait', timeout=40)
            tap(package + ':id/search_card', 'open-search-card')
        tree = dump('search-tab')
        if found(tree, package + ':id/search_card') and not found(tree, package + ':id/search_src_text'):
            tap(package + ':id/search_card', 'open-search')
        wait(package + ':id/search_src_text', 'search-ready')

    def type_query(text):
        tap(package + ':id/search_src_text', 'focus-search')
        # Clear then type; spaces → %s for adb input text
        command('shell', 'input', 'keyevent', 'KEYCODE_MOVE_END')
        for _ in range(40):
            command('shell', 'input', 'keyevent', '67')  # DEL
        encoded = text.replace(' ', '%s')
        command('shell', 'input', 'text', encoded)
        time.sleep(1.5)

    def tree_blob(tree):
        return ET.tostring(tree, encoding='unicode').lower()

    def find_lang_chip_nodes(tree):
        """NoSearchResults renders count text + lang code buttons (EN/KI) without stable resource-ids."""
        texts = []
        for n in tree.iter('node'):
            t = (n.get('text') or '').strip()
            if t:
                texts.append((t, n))
        return texts

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            soft('uninstall', package)
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', f'{package}/org.wikipedia.main.MainActivity')
            time.sleep(3)
            tree = dump('01-launch')
            dismiss_overlays(tree)
            wait(package + ':id/nav_tab_more', 'home-ready', timeout=60)

            # Warm prefs then patch languageApp=ki,en
            tap(package + ':id/nav_tab_more', 'more-warm')
            time.sleep(0.5)
            soft('shell', 'input', 'keyevent', '4')
            time.sleep(0.5)
            patch_language_app('ki,en')
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', f'{package}/org.wikipedia.main.MainActivity')
            time.sleep(2)
            dismiss_overlays(dump('after-lang-patch'))
            prefs = read_prefs('prefs')
            lang_app = prefs.get('languageApp') or ''
            report['languageAppAfterPatch'] = lang_app
            assert 'ki' in lang_app and 'en' in lang_app, lang_app

            # --- Language zero-result fallback ---
            open_search()
            type_query(query)
            # Wait for zero-result / language chips (EN count)
            deadline = time.monotonic() + 90
            fallback_seen = False
            en_chip = None
            sample_texts = []
            while time.monotonic() < deadline:
                tree = dump('fallback-wait')
                blob = tree_blob(tree)
                sample_texts = [t for t, _ in find_lang_chip_nodes(tree)][:40]
                # Look for EN lang code chip or "N results" with EN nearby
                en_nodes = [
                    n for n in tree.iter('node')
                    if (n.get('text') or '').strip().upper() == 'EN' and n.get('enabled') == 'true'
                ]
                count_nodes = [
                    n for n in tree.iter('node')
                    if re.search(r'\d+\s+results?', (n.get('text') or ''), re.I)
                ]
                zero_nodes = [
                    n for n in tree.iter('node')
                    if re.search(r'no results|0 results', (n.get('text') or ''), re.I)
                ]
                if en_nodes and (count_nodes or zero_nodes or 'results' in blob):
                    en_chip = en_nodes[0]
                    fallback_seen = True
                    report['fallbackUi'] = {
                        'enChipBounds': en_chip.get('bounds'),
                        'countTexts': [(n.get('text') or '') for n in count_nodes][:8],
                        'zeroTexts': [(n.get('text') or '') for n in zero_nodes][:8],
                        'sampleTexts': sample_texts[:25],
                    }
                    break
                # Also accept direct English result titles if wiki returned via auto-switch
                title_hits = [
                    n for n in tree.iter('node')
                    if (n.get('text') or '') == query and n.get('resource-id') != package + ':id/search_src_text'
                ]
                if title_hits:
                    report['fallbackUi'] = {
                        'directEnTitleHit': True,
                        'sampleTexts': sample_texts[:25],
                    }
                    # Not the NoSearchResults path — mark partial for language unless chips also seen
                    fallback_seen = False
                    report['directTitleWithoutChip'] = True
                    break
                time.sleep(1.2)

            capture('fallback')
            if fallback_seen and en_chip is not None:
                # Tap EN chip (or associated results row). Prefer clicking a results count with EN.
                tap_node(en_chip, 'tap-en-chip')
                time.sleep(1.5)
                # After switch, expect English results including query title
                switched = False
                deadline = time.monotonic() + 60
                while time.monotonic() < deadline:
                    tree = dump('after-en-switch')
                    hits = [
                        n for n in tree.iter('node')
                        if query.lower() in (n.get('text') or '').lower()
                        and n.get('resource-id') != package + ':id/search_src_text'
                    ]
                    if hits:
                        switched = True
                        break
                    # Sometimes chip tap needs the results row instead
                    count_clickable = [
                        n for n in tree.iter('node')
                        if re.search(r'\d+\s+results?', (n.get('text') or ''), re.I)
                        and n.get('clickable') == 'true'
                    ]
                    if count_clickable and not report.get('retriedCountTap'):
                        tap_node(count_clickable[0], 'tap-results-count')
                        report['retriedCountTap'] = True
                    time.sleep(1)
                report['languageFallback'] = {
                    'preferredPatched': lang_app,
                    'fallbackChipSeen': True,
                    'switchedToEnResults': switched,
                }
                report['behaviors']['search.language.zero-result-fallback'] = bool(switched)
            else:
                report['languageFallback'] = {
                    'preferredPatched': lang_app,
                    'fallbackChipSeen': False,
                    'sampleTexts': sample_texts[:25],
                    'note': 'NoSearchResults EN chip not observed; leave harmony_only unless twin proven',
                }
                report['behaviors']['search.language.zero-result-fallback'] = False

            # --- Hybrid negative gate ---
            # Ensure we are on search surface
            tree = dump('hybrid-gate-scan')
            if not found(tree, package + ':id/search_src_text'):
                soft('shell', 'input', 'keyevent', '4')
                time.sleep(0.5)
                open_search()
                type_query('Earth')  # any query to open results chrome
                time.sleep(2)
                tree = dump('hybrid-gate-search')

            blob = tree_blob(tree)
            hybrid_hits = [m for m in HYBRID_MARKERS if m in blob]
            # Also scan content-desc / text nodes for semantic/hybrid wording
            semantic_nodes = [
                n for n in tree.iter('node')
                if re.search(r'hybrid|semantic search', ((n.get('text') or '') + ' ' + (n.get('content-desc') or '')), re.I)
            ]
            report['hybridNegativeObservation'] = {
                'markerHits': hybrid_hits,
                'semanticNodeTexts': [
                    ((n.get('text') or '') + '|' + (n.get('content-desc') or '')) for n in semantic_nodes
                ][:12],
                'searchSurfaceReady': found(tree, package + ':id/search_src_text'),
                'profile': 'first_version',
                'androidTwin': 'SemanticSearchAbTest stub only — no HybridSearch UI entry',
            }
            negative_ok = not hybrid_hits and not semantic_nodes
            report['behaviors']['search.hybrid.first-version-gated'] = negative_ok
            capture('hybrid-gate')

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            # Honest PARTIAL if only one side closed; PASS only if both True
            if len(closed) == 2:
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif len(closed) == 1:
                report['passed'] = False
                report['verdict'] = 'PARTIAL'
            else:
                report['passed'] = False
                report['verdict'] = 'FAIL'

            soft('uninstall', package)
            report['cleanupUninstalled'] = True
            apk_copies = [p.name for p in out.glob('*.apk')]
            report['cleanup'] = {
                'subjectApkPresent': any(out.glob('*.apk')),
                'apkCopiesInEvidence': apk_copies,
            }
            assert not apk_copies, apk_copies

            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
            (out / 'README.md').write_text(
                '\n'.join([
                    '# android-search-language-hybrid-dual-v1',
                    '',
                    'WIKI-01 first_version dual (Android) for `app/search` language-fallback + hybrid negative gate.',
                    '',
                    '| Field | Value |',
                    '|---|---|',
                    f'| Verdict | **{report["verdict"]}** |',
                    f'| APK sha256 | `{digest[:12]}…` |',
                    f'| Serial | `{args.serial}` |',
                    '| Counterpart | `harmony-search-language-hybrid-dual-v1` |',
                    '| agentResult | false |',
                    '| Invented dual_pass | **no** |',
                    '| Hybrid mode | **negative_entry_only** |',
                    '| APK copy in evidence | **absent** (HARD CLEANUP) |',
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
            soft('uninstall', package)
            report['cleanupUninstalled'] = True
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
            raise


if __name__ == '__main__':
    main()
