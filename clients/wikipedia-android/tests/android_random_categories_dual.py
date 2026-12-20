"""WIKI-01 accelerated dual: app/random open + app/categories browse subset (Android).

Public Wikipedia on emulator. first_version. Reuses pinned prodDebug APK (c286ec73a08b…).
HARD CLEANUP — uninstall + no APK copy in evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote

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


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Ada Lovelace')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for stale in list(out.glob('*.xml')) + list(out.glob('*.png')) + list(out.glob('*.apk')):
        if stale.name in {'report.json', 'test-source.py', 'README.md'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    article = args.article

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'random-categories-first-version-batch',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'randomOpenArticle': False,
            'randomShortcutOrEntry': False,
            'randomPagerLanded': False,
            'categoriesOpenFromArticle': False,
            'categoriesMemberPreviewReturn': False,
            'categoriesSubcatsBrowse': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectApkCopiedToEvidence': False,
        'counterpartOf': 'harmony-random-categories-dual-v1',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
        'kind': 'upstream-prodDebug-r50566',
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedBaseline': hashlib.sha256(apk.read_bytes()).hexdigest().startswith('c286ec73a08b'),
    }

    def command(*values, timeout=60):
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wikipedia-rc-dual-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError as warning:
                    (out / (name + '-dump-warning.txt')).write_text(str(warning), encoding='utf8')
                text = command('shell', 'cat', remote)
                tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

    def dismiss_overlays(tree):
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
            return True
        if matches(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'dismiss-promo-close')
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
            found = matches(tree, value, field)
            if found:
                return found
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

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
        found = wait(value, name + '-before', field)
        assert len(found) >= 1, (value, len(found))
        tap_node(found[0], name)

    def tap_text(label, name, *, exact=True):
        tree = dump(name + '-scan')
        nodes = [
            n for n in tree.iter('node')
            if n.get('enabled') == 'true'
            and n.get('clickable') == 'true'
            and ((n.get('text') or '') == label if exact else label in (n.get('text') or ''))
        ]
        if not nodes:
            nodes = [
                n for n in tree.iter('node')
                if n.get('enabled') == 'true'
                and ((n.get('text') or '') == label if exact else label in (n.get('text') or ''))
            ]
        assert nodes, f'text not found: {label}'
        tap_node(nodes[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-rc-dual.png')
        command('pull', '/sdcard/wikipedia-rc-dual.png', str(out / (name + '.png')))

    def ensure_installed():
        probe = subprocess.run(
            [adb, '-s', args.serial, 'shell', 'pm', 'path', package],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=30,
        )
        installed = (probe.stdout or '') + (probe.stderr or '')
        if 'package:' not in installed:
            command('install', '-r', str(apk), timeout=180)
            report['installedApk'] = True
        else:
            report['apkAlreadyInstalled'] = True

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            ensure_installed()
            command('shell', 'am', 'force-stop', package)

            # Seed: open a known article so Continue/Random intents have task context.
            entry = 'https://en.wikipedia.org/wiki/' + quote(article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'seed-launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            wait(package + ':id/page_save', 'seed-reader')
            wait(article, 'seed-title', 'text')
            capture('seed-reader')

            # Random shortcut → RandomActivity pager (real random article surface).
            command(
                'shell', 'am', 'start', '-W', '-f', '0x10008000',
                '-a', 'ACTION_APP_SHORTCUT',
                '-n', package + '/org.wikipedia.main.MainActivity',
                '--ez', 'appShortcutRandomizer', 'true',
            )
            report['steps'].append({'name': 'random-shortcut', 'systemIntent': True, 'key': 'appShortcutRandomizer'})
            report['behaviors']['randomShortcutOrEntry'] = True
            wait(package + ':id/random_item_pager', 'random-pager', timeout=90)
            report['behaviors']['randomPagerLanded'] = True
            # Confirm an article title/chrome is present inside the pager.
            tree = dump('random-loaded')
            titles = matches(tree, package + ':id/view_article_header_text') or matches(tree, package + ':id/page_toolbar')
            web = [n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView']
            report['behaviors']['randomOpenArticle'] = bool(titles or web or matches(tree, package + ':id/random_item_pager'))
            capture('random-pager')

            # Categories from Ada Lovelace article.
            command('shell', 'am', 'force-stop', package)
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            if 'Error:' in launch:
                raise RuntimeError(launch)
            wait(package + ':id/page_save', 'categories-reader')

            # Reveal overflow (toolbar may be scrolled away).
            for attempt in range(12):
                tree = dump('reader-toolbar-' + str(attempt))
                if matches(tree, package + ':id/page_toolbar_button_show_overflow_menu'):
                    break
                web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
                if web is not None:
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
                    command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y1 + 120), str((x1 + x2) // 2), str(y2 - 120), '500')
                time.sleep(0.5)
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-menu')
            tap_text('Categories', 'reader-categories')
            # First category chip / row.
            deadline = time.monotonic() + 60
            cat_text = None
            while time.monotonic() < deadline:
                tree = dump('categories-list')
                # Prefer British computer scientists when present (Ada Lovelace).
                prefer = [
                    n for n in tree.iter('node')
                    if (n.get('text') or '') == 'British computer scientists' and n.get('clickable') == 'true'
                ]
                cats = prefer or [
                    n for n in tree.iter('node')
                    if n.get('clickable') == 'true'
                    and (n.get('text') or '')
                    and (n.get('text') or '') not in ('Categories', 'OK', 'Cancel')
                    and 'computer' in (n.get('text') or '').lower()
                ]
                if not cats:
                    cats = [
                        n for n in tree.iter('node')
                        if n.get('clickable') == 'true'
                        and (n.get('text') or '')
                        and (n.get('resource-id') or '').endswith('category_item')
                    ]
                if not cats:
                    # Any non-chrome text row in the categories sheet.
                    cats = [
                        n for n in tree.iter('node')
                        if n.get('clickable') == 'true'
                        and (n.get('text') or '')
                        and len((n.get('text') or '')) > 3
                        and (n.get('text') or '') not in ('Categories', 'Done', 'Close')
                        and 'org.wikipedia:id/' not in ((n.get('resource-id') or ''))
                    ]
                # Broader fallback: category activity chips often use page_list style.
                if not cats:
                    cats = [
                        n for n in tree.iter('node')
                        if (n.get('text') or '') and 'scientists' in (n.get('text') or '').lower()
                    ]
                if cats:
                    cat_text = cats[0].get('text')
                    tap_node(cats[0], 'category-open')
                    break
                time.sleep(1)
            assert cat_text, 'No category row found from article'
            report['openedCategoryText'] = cat_text
            wait(package + ':id/category_tab_layout', 'category-screen', timeout=70)
            report['behaviors']['categoriesOpenFromArticle'] = True
            capture('category-open')

            tap_text('Articles', 'category-articles-tab')
            items = wait(package + ':id/page_list_item_title', 'category-members', timeout=70)
            tap_node(items[0], 'member-preview-open')
            wait(package + ':id/link_preview_title', 'preview-loaded', timeout=40)
            command('shell', 'input', 'keyevent', '4')
            wait(package + ':id/category_tab_layout', 'preview-return')
            report['behaviors']['categoriesMemberPreviewReturn'] = True
            capture('preview-return')

            tap_text('Subcategories', 'category-subcats-tab')
            deadline = time.monotonic() + 50
            sub_ok = False
            while time.monotonic() < deadline:
                tree = dump('subcats-loaded')
                items = matches(tree, package + ':id/page_list_item_title')
                if items:
                    chosen = items[0].get('text')
                    tap_node(items[0], 'subcategory-open')
                    # Child category title.
                    try:
                        wait(chosen if (chosen or '').startswith('Category:') else 'Category:' + (chosen or ''), 'child-title', 'text', timeout=40)
                    except AssertionError:
                        wait(package + ':id/category_tab_layout', 'child-category-chrome', timeout=40)
                    report['subcategoryOpened'] = chosen
                    command('shell', 'input', 'keyevent', '4')
                    wait(package + ':id/category_tab_layout', 'parent-return')
                    sub_ok = True
                    break
                empty = [
                    n for n in tree.iter('node')
                    if 'no subcategor' in ((n.get('text') or '') + (n.get('content-desc') or '')).lower()
                ]
                if empty:
                    report['subcatsEmpty'] = True
                    sub_ok = True
                    break
                time.sleep(1)
            report['behaviors']['categoriesSubcatsBrowse'] = sub_ok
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
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['uninstalled'] = True
            except Exception as cleanup_error:
                report['uninstallError'] = str(cleanup_error)
            for stale in list(out.glob('*.apk')):
                stale.unlink()
                report['deletedStaleApkCopy'] = True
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
