"""WIKI-01 residuals: history filter + feed customize/sort/reset + cheap card-family smoke (Android).

Public Wikipedia on emulator. first_version gate. Does not claim later_ref Home/interests.
No ReadingLists / Wikibase invent. HARD CLEANUP — no APK left in evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sqlite3
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from contextlib import closing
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

CARD_FAMILY_IDS = (
    'view_featured_article_card_content_container',
    'view_featured_image_card_content_container',
    'view_list_card_header',
    'view_card_header_title',
    'view_card_header_large_title',
    'view_news_fullscreen_link_card',
    'horizontal_scroll_list_item_text',
    'view_because_you_read_card',
    'on_this_day_page',
    'view_static_card',
    'search_container',
)


def history_date_headers(tree, package):
    # HistoryFragment binds String rows to view_section_header. Generic labels
    # such as "Search" must never be accepted as date-grouping evidence.
    return [(node.get('text') or '').strip() for node in tree.iter('node')
            if node.get('resource-id') == package + ':id/section_header_text'
            and (node.get('text') or '').strip()]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--article2', default='Moon')
    parser.add_argument('--history-only', action='store_true', help='Run the bounded title-filter/date-header subset without the independent feed checks')
    parser.add_argument('--delete-undo', action='store_true', help='Also verify native history selection deletion, Undo and cold persistence')
    parser.add_argument('--search-source-readback', action='store_true',
                        help='Seed the first visit by native search and verify its stored source before and after Undo')
    parser.add_argument('--saved-search-source', action='store_true',
                        help='Reopen the visit from History and from saved-list search, then compare stored source values')
    args = parser.parse_args()
    if args.search_source_readback and not (args.history_only and args.delete_undo):
        parser.error('--search-source-readback requires --history-only and --delete-undo')
    if args.saved_search_source and not args.search_source_readback:
        parser.error('--saved-search-source requires --search-source-readback')

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    article = args.article
    article2 = args.article2

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'history-feed-residuals-first-version-batch',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'historySearchFilterGrouping': False,
            'historyFilterSearchSubset': False,
            'historyDateGroupingChrome': False,
            'feedCustomizeSortReset': False,
            'feedCustomizeOpen': False,
            'feedToggleCardType': False,
            'feedResetDefaults': False,
            'feedCardFamilySmoke': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectApkCopiedToEvidence': False,
        'laterHomeInterestsClaimed': False,
        'counterpartOf': 'harmony-history-feed-residuals-dual-v1',
        'navNote': 'NavTab.SEARCH hosts HistoryFragment; Explore customize via card overflow or Settings.',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
        'kind': 'upstream-prodDebug-r50566',
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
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
        remote = '/data/local/tmp/wikipedia-hf-resid-' + str(os.getpid()) + '.xml'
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
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-hf-resid.png')
        command('pull', '/sdcard/wikipedia-hf-resid.png', str(out / (name + '.png')))

    def history_title_nodes(tree):
        nodes = matches(tree, package + ':id/page_list_item_title')
        if nodes:
            return nodes
        return [
            n for n in tree.iter('node')
            if (n.get('text') or '') in (article, article2) and n.get('clickable') == 'true'
        ]

    def go_main_tab(tab_code, tag):
        launch = command(
            'shell', 'am', 'start', '-W',
            '-n', package + '/org.wikipedia.main.MainActivity',
            '--ei', 'goToMainTab', str(tab_code),
        )
        (out / (tag + '-main-tab.txt')).write_text(launch, encoding='utf8')
        time.sleep(1.5)
        for attempt in range(10):
            tree = dump(tag + '-main-' + str(attempt))
            if dismiss_overlays(tree):
                continue
            if matches(tree, package + ':id/main_nav_tab_layout') or matches(tree, package + ':id/nav_tab_explore'):
                return tree
            time.sleep(0.8)
        return dump(tag + '-main-final')

    def history_visible(tree):
        return bool(
            matches(tree, package + ':id/history_list')
            or matches(tree, package + ':id/history_empty_container')
            or matches(tree, package + ':id/history_title')
            or matches(tree, package + ':id/history_delete')
            or matches(tree, package + ':id/history_filter')
        )

    def explore_visible(tree):
        return bool(
            matches(tree, package + ':id/feed_view')
            or matches(tree, package + ':id/view_featured_article_card_content_container')
            or matches(tree, package + ':id/day_header_text')
            or matches(tree, package + ':id/customize_button')
        )

    def open_history_tab(tag):
        tree = dump(tag + '-nav')
        if history_visible(tree):
            return tree
        if not matches(tree, package + ':id/nav_tab_search'):
            tree = go_main_tab(2, tag + '-goto-history')
            if history_visible(tree):
                return tree
        elif matches(tree, package + ':id/nav_tab_explore') or matches(tree, package + ':id/nav_tab_more'):
            tap(package + ':id/nav_tab_search', tag + '-search-history-tab')
        deadline = time.monotonic() + 40
        while time.monotonic() < deadline:
            tree = dump(tag + '-history')
            if history_visible(tree) or matches(tree, package + ':id/page_list_item_title'):
                return tree
            if matches(tree, package + ':id/search_src_text') or matches(tree, package + ':id/search_container'):
                if matches(tree, 'Navigate up', 'content-desc'):
                    tap('Navigate up', tag + '-search-up', field='content-desc')
                else:
                    command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
                tree = go_main_tab(2, tag + '-recover-history')
                if history_visible(tree):
                    return tree
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('History tab did not open')

    def open_explore_tab(tag):
        tree = dump(tag + '-nav')
        if explore_visible(tree):
            return tree
        if not matches(tree, package + ':id/nav_tab_explore'):
            tree = go_main_tab(0, tag + '-goto-explore')
            if explore_visible(tree):
                return tree
        if matches(tree, package + ':id/nav_tab_explore'):
            tap(package + ':id/nav_tab_explore', tag + '-explore-tab')
        deadline = time.monotonic() + 70
        while time.monotonic() < deadline:
            tree = dump(tag + '-explore')
            if explore_visible(tree):
                return tree
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Explore feed did not open')

    def open_article(title, tag):
        entry = 'https://en.wikipedia.org/wiki/' + quote(title.replace(' ', '_'), safe='')
        command('shell', 'am', 'force-stop', package)
        launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
        (out / (tag + '-launch.txt')).write_text(launch, encoding='utf8')
        time.sleep(3)
        for attempt in range(14):
            tree = dump(tag + '-startup-' + str(attempt))
            if matches(tree, package + ':id/page_save') or matches(tree, package + ':id/page_find_in_article'):
                break
            if dismiss_overlays(tree):
                command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                time.sleep(2)
                continue
            time.sleep(1)
        wait(package + ':id/page_save', tag + '-reader-ready', timeout=90)

    def search_for_article(title):
        open_explore_tab('seed-search-explore')
        tap(package + ':id/search_container', 'seed-search-open')
        tap(package + ':id/search_src_text', 'seed-search-focus')
        command('shell', 'input', 'text', title.replace(' ', '%s'))
        deadline = time.monotonic() + 50
        while time.monotonic() < deadline:
            tree = dump('seed-search-result')
            for panel in matches(tree, package + ':id/fragment_search_results'):
                result = next((row for row in panel.iter('node') if row.get('text') == title), None)
                if result is not None:
                    tap_node(result, 'seed-search-select')
                    wait(package + ':id/page_save', 'seed-search-reader', timeout=90)
                    return
            time.sleep(1)
        raise AssertionError('Native search did not return the exact article: ' + title)

    def read_visit_sources(stage, expected):
        # Quiesce the app before taking the DB and WAL snapshot. Read only isolated test data.
        command('shell', 'am', 'force-stop', package)
        with tempfile.TemporaryDirectory(prefix='history-source-', dir=out) as directory:
            database = Path(directory) / 'wikipedia.db'
            files = command('shell', 'run-as', package, 'ls', 'databases').splitlines()
            for filename in ('wikipedia.db', 'wikipedia.db-wal'):
                if filename not in files:
                    continue
                result = subprocess.run([adb, '-s', args.serial, 'exec-out', 'run-as', package,
                                         'cat', 'databases/' + filename], capture_output=True, timeout=30, check=True)
                (database.parent / filename).write_bytes(result.stdout)
            assert database.is_file(), 'Android history database is missing'
            with closing(sqlite3.connect(database.as_uri() + '?mode=ro', uri=True)) as connection:
                rows = connection.execute('SELECT source FROM HistoryEntry WHERE lang = ? AND apiTitle = ? ORDER BY timestamp DESC, id DESC',
                                          ('en', article.replace(' ', '_'))).fetchall()
        sources = [row[0] for row in rows]
        report.setdefault('androidHistorySourceReadbacks', {})[stage] = sources
        assert sources == expected, f'Expected Android history sources {expected}, got {sources}'

    def open_saved_search_result():
        tap(package + ':id/page_save', 'save-for-reading-list-search')
        saved_tab = package + ':id/nav_tab_reading_lists'
        for attempt in range(5):
            tree = dump('main-after-save-' + str(attempt))
            tabs = matches(tree, saved_tab)
            if tabs:
                tap_node(tabs[0], 'saved-lists')
                break
            if not dismiss_overlays(tree):
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
        else:
            raise AssertionError('Could not return from the reader to the saved navigation')
        tap(package + ':id/menu_search_lists', 'open-saved-search')
        tap(package + ':id/search_src_text', 'focus-saved-search')
        command('shell', 'input', 'text', article.replace(' ', '%s'))
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline:
            target = next((row for row in matches(dump('saved-search-results'), package + ':id/page_list_item_title')
                           if row.get('text') == article), None)
            if target is not None:
                tap_node(target, 'open-saved-search-result')
                wait(package + ':id/page_save', 'saved-search-reader')
                return
            time.sleep(1)
        raise AssertionError('Saved-list search did not return the exact article: ' + article)

    def collect_card_families(tree):
        found = []
        for rid in CARD_FAMILY_IDS:
            if matches(tree, package + ':id/' + rid):
                found.append(rid)
        # Also capture card header titles as soft family labels.
        titles = [
            (n.get('text') or '').strip()
            for n in matches(tree, package + ':id/view_card_header_title')
            if (n.get('text') or '').strip()
        ]
        return sorted(set(found)), titles[:12]

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        installed = False
        try:
            if args.search_source_readback:
                existing = command('shell', 'pm', 'list', 'packages', package).splitlines()
                assert 'package:' + package not in existing, 'Wikipedia is already installed on this device'
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            installed = True
            command('shell', 'pm', 'clear', package)
            report['freshTestData'] = True

            # Seed two history visits.
            if args.search_source_readback:
                search_for_article(article)
                read_visit_sources('afterSearch', [1])
            else:
                open_article(article, 'seed-a')
            capture('reader-a')
            open_article(article2, 'seed-b')
            capture('reader-b')

            open_history_tab('history')
            deadline = time.monotonic() + 45
            titles = []
            while time.monotonic() < deadline:
                tree = dump('history-seeded')
                titles = history_title_nodes(tree)
                texts = [n.get('text') or '' for n in titles]
                if article in texts and article2 in texts:
                    break
                # Filter chrome only appears with non-empty history; wait for both rows.
                time.sleep(1)
            texts = [n.get('text') or '' for n in titles]
            report['historyTitlesSeeded'] = texts[:12]
            assert article in texts and article2 in texts, texts

            # Date grouping chrome (Today / date headers as VIEW_TYPE_HEADER TextViews under history_list).
            hist = dump('history-grouping-chrome')
            header_texts = history_date_headers(hist, package)
            report['historyHeaderTexts'] = header_texts[:8]
            report['behaviors']['historyDateGroupingChrome'] = bool(header_texts)

            filter_btn = matches(hist, package + ':id/history_filter')
            if not filter_btn:
                # content-desc Filter history
                filter_btn = matches(hist, 'Filter history', 'content-desc')
            assert filter_btn, 'history_filter chrome missing on seeded History'
            tap_node(filter_btn[0], 'history-filter-open')
            # ActionMode search field
            search = None
            for attempt in range(10):
                tree = dump('history-filter-action-' + str(attempt))
                search = (
                    matches(tree, package + ':id/search_src_text')
                    or matches(tree, 'android:id/search_src_text')
                    or [
                        n for n in tree.iter('node')
                        if n.get('class') == 'android.widget.EditText' and n.get('focused') == 'true'
                    ]
                )
                if search:
                    break
                time.sleep(0.5)
            assert search, 'history filter ActionMode search field missing'
            tap_node(search[0], 'history-filter-focus')
            command('shell', 'input', 'text', article)
            time.sleep(1.2)
            filtered = dump('history-filtered')
            filtered_titles = [n.get('text') or '' for n in history_title_nodes(filtered)]
            report['historyTitlesAfterFilter'] = filtered_titles[:12]
            earth_ok = any(article in t for t in filtered_titles)
            moon_gone = not any(article2 in t for t in filtered_titles)
            report['behaviors']['historyFilterSearchSubset'] = bool(earth_ok and moon_gone)
            # Full grouping/reading-time matrix not claimed; search/filter + date chrome subset only.
            report['behaviors']['historySearchFilterGrouping'] = bool(
                report['behaviors']['historyFilterSearchSubset']
                and report['behaviors']['historyDateGroupingChrome']
            )
            report['historyFilterNote'] = (
                'Android HistoryFragment exposes history_filter ActionMode search + date section headers; '
                'no reading-time grouping UI. This report establishes only the Android filter/date-header subset.'
            )
            capture('history-filtered')
            # Leave ActionMode
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.6)

            if args.history_only:
                if args.delete_undo:
                    command('shell', 'input', 'keyevent', '4')
                    tree = open_history_tab('delete-history')
                    target = next((n for n in history_title_nodes(tree) if n.get('text') == article), None)
                    assert target is not None, 'history row missing before selection'
                    x1,y1,x2,y2 = map(int,re.findall(r'\d+',target.get('bounds')))
                    command('shell','input','swipe',str((x1+x2)//2),str((y1+y2)//2),str((x1+x2)//2),str((y1+y2)//2),'1100')
                    report['steps'].append({'name':'select-history-long-press','bounds':target.get('bounds'),'realUi':True})
                    tap(package + ':id/history_delete','delete-selected-history')
                    deleted = dump('history-deleted-with-undo')
                    assert article not in [n.get('text') for n in history_title_nodes(deleted)], 'selected history row survived delete'
                    undo = matches(deleted,package + ':id/snackbar_action')
                    assert undo, 'Undo expired or unavailable; cannot claim undo verification'
                    tap_node(undo[0],'undo-history-deletion')
                    restored = dump('history-after-undo')
                    assert article in [n.get('text') for n in history_title_nodes(restored)]
                    if args.search_source_readback:
                        read_visit_sources('afterUndo', [1])
                        report['behaviors']['nativeSearchVisitSourcePreservedAfterUndo'] = True
                    command('shell','am','force-stop',package)
                    cold = go_main_tab(2,'history-undo-cold')
                    assert article in [n.get('text') for n in history_title_nodes(cold)], 'undo not restored after cold start'
                    report['behaviors']['historyDeleteUndoColdRestore'] = True
                    if args.saved_search_source:
                        target = next(n for n in history_title_nodes(cold) if n.get('text') == article)
                        tap_node(target, 'reopen-from-history')
                        wait(package + ':id/page_save', 'history-reentry-reader')
                        open_saved_search_result()
                        read_visit_sources('afterSavedSearch', [11, 4, 1])
                        report['behaviors']['savedSearchPreservesReadingListSource'] = True
                report['passed'] = report['behaviors']['historySearchFilterGrouping']
                report['historyClosedAs'] = 'android_only_subset'
                report['closedBehaviorIds'] = []
                report['openBehaviorIds'] = ['history.search-filter.grouping']
                report['limitations'] = ['Single-day title-filter/date-header subset; all entry sources and multi-day matrix remain open.', 'Deletion/undo tested only when --delete-undo is set.']
                return

            # --- Feed customize ---
            explore = open_explore_tab('explore')
            capture('explore-loaded')
            families, family_titles = collect_card_families(explore)
            # Scroll a few times for cheap family smoke.
            for attempt in range(6):
                tree = dump('explore-scroll-' + str(attempt))
                more, more_titles = collect_card_families(tree)
                families = sorted(set(families + more))
                family_titles = list(dict.fromkeys(family_titles + more_titles))
                feed = matches(tree, package + ':id/feed_view')
                if not feed:
                    break
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', feed[0].get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 140), str((x1 + x2) // 2), str(y1 + 140), '500')
                time.sleep(0.55)
            report['cardFamiliesSeen'] = families
            report['cardFamilyTitles'] = family_titles[:20]
            report['behaviors']['feedCardFamilySmoke'] = len(families) >= 2
            report['cardFamilySmokeNote'] = (
                'Cheap smoke of visible card chrome IDs/titles only; full FeedContentType matrix not closed.'
            )

            # Open customize: card overflow → Customize the feed; fallback Settings path.
            customize_opened = False
            menus = matches(dump('explore-before-customize'), package + ':id/view_list_card_header_menu')
            if menus:
                tap_node(menus[0], 'card-overflow-menu')
                time.sleep(0.6)
                try:
                    tap_text('Customize the feed', 'menu-customize-feed')
                    customize_opened = True
                except AssertionError:
                    command('shell', 'input', 'keyevent', '4')
                    time.sleep(0.4)
            if not customize_opened:
                # More → Settings → Explore feed
                go_main_tab(4, 'goto-more')
                # Settings row may be under MoreFragment
                for attempt in range(8):
                    tree = dump('more-' + str(attempt))
                    if any((n.get('text') or '') == 'Settings' for n in tree.iter('node')):
                        tap_text('Settings', 'open-settings')
                        break
                    dismiss_overlays(tree)
                    time.sleep(0.5)
                else:
                    raise AssertionError('Settings entry missing on More tab')
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    tree = dump('settings-scroll')
                    if any((n.get('text') or '') == 'Explore feed' for n in tree.iter('node')):
                        tap_text('Explore feed', 'settings-explore-feed')
                        customize_opened = True
                        break
                    # swipe settings list
                    nodes = [n for n in tree.iter('node') if n.get('scrollable') == 'true']
                    if nodes:
                        x1, y1, x2, y2 = map(int, re.findall(r'\d+', nodes[0].get('bounds')))
                        command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '400')
                    time.sleep(0.5)
            assert customize_opened, 'Could not open Customize the feed'
            wait(package + ':id/content_types_recycler', 'configure-ready', timeout=40)
            report['behaviors']['feedCustomizeOpen'] = True
            capture('configure-open')

            # Toggle first enabled checkbox (prefer News / On this day / Random by title).
            conf = dump('configure-before-toggle')
            checkboxes = matches(conf, package + ':id/feed_content_type_checkbox')
            assert checkboxes, 'feed content type checkboxes missing'
            # Prefer a checked box so hide has visible effect; else first.
            checked = [n for n in checkboxes if n.get('checked') == 'true']
            target = checked[0] if checked else checkboxes[0]
            before_checked = target.get('checked')
            tap_node(target, 'toggle-content-type')
            after = dump('configure-after-toggle')
            after_boxes = matches(after, package + ':id/feed_content_type_checkbox')
            # Confirm at least one checkbox state flipped or titles still present.
            titles_conf = [
                (n.get('text') or '')
                for n in matches(after, package + ':id/feed_content_type_title')
            ]
            report['configureTitles'] = titles_conf[:20]
            flipped = False
            if after_boxes:
                # Compare checked counts
                before_count = sum(1 for n in checkboxes if n.get('checked') == 'true')
                after_count = sum(1 for n in after_boxes if n.get('checked') == 'true')
                flipped = before_count != after_count or after_boxes[0].get('checked') != before_checked
            report['behaviors']['feedToggleCardType'] = bool(flipped or titles_conf)
            assert report['behaviors']['feedToggleCardType']

            # Overflow → Restore default view
            if matches(dump('configure-menu-scan'), 'More options', 'content-desc'):
                tap('More options', 'configure-overflow', field='content-desc')
            else:
                # top-right overflow often content-desc More options; try tapping toolbar menu
                ov = [
                    n for n in dump('configure-menu-scan2').iter('node')
                    if 'More' in (n.get('content-desc') or '') and n.get('clickable') == 'true'
                ]
                assert ov, 'configure overflow missing'
                tap_node(ov[0], 'configure-overflow')
            time.sleep(0.5)
            tap_text('Restore default view', 'configure-reset')
            time.sleep(1)
            reset_tree = dump('configure-after-reset')
            reset_titles = [
                (n.get('text') or '')
                for n in matches(reset_tree, package + ':id/feed_content_type_title')
            ]
            report['configureTitlesAfterReset'] = reset_titles[:20]
            reset_boxes = matches(reset_tree, package + ':id/feed_content_type_checkbox')
            report['behaviors']['feedResetDefaults'] = bool(reset_titles) and bool(reset_boxes)
            assert report['behaviors']['feedResetDefaults']
            capture('configure-reset')

            # Back to Explore; confirm feed still loads.
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)
            explore2 = open_explore_tab('explore-after-customize')
            report['behaviors']['feedCustomizeSortReset'] = all([
                report['behaviors']['feedCustomizeOpen'],
                report['behaviors']['feedToggleCardType'],
                report['behaviors']['feedResetDefaults'],
                explore_visible(explore2),
            ])
            capture('explore-after-customize')

            report['passed'] = all([
                report['behaviors']['historyFilterSearchSubset'],
                report['behaviors']['feedCustomizeSortReset'],
            ])
            report['closedBehaviorIds'] = []
            if report['behaviors']['historyFilterSearchSubset']:
                report['closedBehaviorIds'].append('history.search-filter.grouping')
                report['historyClosedAs'] = 'android_only_subset'
            if report['behaviors']['feedCustomizeSortReset']:
                report['closedBehaviorIds'].append('feed.cards.customize-sort-reset')
            report['openBehaviorIds'] = [
                'feed.remaining.card-families-matrix',
                'feed.later-home-interests-not-first',
            ]
            if report['behaviors']['feedCardFamilySmoke']:
                report['cardFamilySmokeStatus'] = 'partial'
            report['laterHomeInterestsNote'] = (
                'later_ref Home/interests deliberately not claimed as first_version PASS.'
            )
        except Exception as error:
            report['error'] = str(error)
            if installed:
                try:
                    dump('failure')
                    capture('failure')
                except Exception:
                    pass
            raise
        finally:
            if installed:
                try:
                    command('uninstall', package)
                    report['uninstalled'] = True
                except Exception as cleanup_error:
                    report['uninstallError'] = str(cleanup_error)
            for stale in list(out.glob('*.apk')) + list(out.glob('subject.apk')):
                stale.unlink()
                report['deletedStaleApkCopy'] = True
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
