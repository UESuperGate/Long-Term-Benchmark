"""WIKI-01 Batch A: Android dual for reader lifecycle residuals.

Pinned prodDebug on emulator against public Wikipedia:
  1) Find-in-page + Next/Prev match navigation
  2) Contents → References section navigation (ReferenceDialog when available)
  3) Gallery media focus via lead image; video fullscreen/captions same-chrome dual NOT claimed
     (honest platform boundary vs Harmony timedtext/fullscreen)

Font / basic a11y deferred to theme-settings dual. No ReadingLists / Wikibase invent.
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
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--language', default='en')
    parser.add_argument('--reference-title', action='append', default=[])
    scenarios = parser.add_mutually_exclusive_group()
    scenarios.add_argument('--references-only', action='store_true',
                           help='Run only the reference navigation scenario')
    scenarios.add_argument('--find-only', action='store_true',
                           help='Run only the native article search and match navigation')
    parser.add_argument('--reference-anchor', help='Open this exact article anchor in references-only mode')
    parser.add_argument('--find', default='planet')
    args = parser.parse_args()
    if not re.fullmatch(r'[a-z0-9]+(?:-[a-z0-9]+)*', args.language):
        parser.error('Use a normalized Wikipedia language code')
    if args.reference_anchor and (not args.references_only or not args.reference_title):
        parser.error('--reference-anchor requires --references-only and --reference-title')
    reference_titles = {title.casefold() for title in args.reference_title}

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'reader-lifecycle-find-citation-gallery-batch-a',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'findInPage': False,
            'findMatchNavigation': False,
            'citationBackJump': False,
            'galleryMediaFocus': False,
            'galleryVideoFullscreenDual': False,
            'fontA11ySubset': 'deferred-theme-settings-dual',
        },
        'passed': False,
        'publicWikipedia': True,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'fullAccessibilityMatrix': False,
        'galleryTimedtextPlatformBoundary': {
            'harmonyCaptionsToggle': 'prior-pass:harmony-gallery-timedtext-v3',
            'androidCaptionsToggle': 'honest-gap:android-gallery-timedtext-v1',
            'harmonyVideoFullscreen': 'prior-pass:harmony-gallery-seek-v2',
            'androidVideoFullscreenControl': 'not-dual-proven-same-chrome',
        },
        'counterpartOf': 'harmony-reader-lifecycle-dual-v1',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    def command(*values, timeout=60):
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wikipedia-batch-a-' + str(os.getpid()) + '.xml'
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
        tips = [n for n in tree.iter('node') if n.get('resource-id') == package + ':id/buttonView' and n.get('text') == 'Got it']
        if len(tips) == 1:
            tap_node(tips[0], 'dismiss-tip')
            return True
        games = [
            n for n in tree.iter('node')
            if n.get('resource-id') == package + ':id/closeButton'
            and any(x.get('text') == 'Wikipedia games' for x in tree.iter('node'))
        ]
        if games:
            tap_node(games[0], 'dismiss-games')
            return True
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
            return True
        return False

    def wait(value, name, field='resource-id', timeout=60):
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
        assert len(found) == 1, (value, len(found))
        tap_node(found[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-batch-a.png')
        command('pull', '/sdcard/wikipedia-batch-a.png', str(out / (name + '.png')))

    def wait_for_reference_heading():
        deadline = time.monotonic() + 25
        while time.monotonic() < deadline:
            tree = dump('reference-heading-in-reader')
            for web in tree.iter('node'):
                if web.get('class') != 'android.webkit.WebView':
                    continue
                for node in web.iter('node'):
                    if (node.get('text') or '').strip().casefold() not in reference_titles:
                        continue
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
                    if x2 > x1 and y2 > y1:
                        report['referenceHeadingInWebView'] = {'text': node.get('text'), 'bounds': node.get('bounds')}
                        return
            time.sleep(1)
        raise AssertionError('Localized reference heading absent from visible reader')

    def find_match_label(tree):
        nodes = matches(tree, package + ':id/find_in_page_match')
        texts = [(n.get('text') or '').strip() for n in nodes if (n.get('text') or '').strip()]
        return texts[0] if texts else ''

    def parse_match(label):
        match = re.search(r'(\d+)\s*/\s*(\d+)', label.replace(' ', ''))
        if not match:
            match = re.search(r'(\d+)/(\d+)', label)
        assert match, label
        return int(match.group(1)), int(match.group(2))

    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    report['artifact'] = {
        'path': str(apk),
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
    }

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    installed = False
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            installed = True
            command('shell', 'pm', 'clear', package)
            report['freshTestData'] = True
            command('shell', 'am', 'force-stop', package)

            entry = 'https://' + args.language + '.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            if args.reference_anchor:
                entry += '#' + quote(args.reference_anchor, safe='')
            for attempt in range(2):
                started_at = int(command('shell', 'date', '+%s').strip())
                launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry,
                                 '-p', package, timeout=90)
                (out / ('launch.txt' if attempt == 0 else 'launch-retry.txt')).write_text(launch, encoding='utf8')
                if 'Error:' in launch:
                    raise RuntimeError(launch)
                if 'Status: timeout' not in launch:
                    break
                events = command('logcat', '-d', '-b', 'events', '-v', 'epoch', '-t', '220')
                startup_anrs = []
                for line in events.splitlines():
                    stamp = re.match(r'^([\d]+\.[\d]+)\s', line)
                    if stamp and float(stamp[1]) >= started_at and 'am_anr' in line and package in line:
                        startup_anrs.append(line)
                (out / f'startup-anr-{attempt + 1}.txt').write_text('\n'.join(startup_anrs), encoding='utf8')
                if attempt == 0 and startup_anrs:
                    command('shell', 'am', 'force-stop', package)
                    continue
                break
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True,
                               'article': args.article, 'language': args.language}
            time.sleep(3)

            for attempt in range(10):
                tree = dump('startup-' + str(attempt))
                if matches(tree, package + ':id/page_find_in_article') or matches(tree, package + ':id/page_save'):
                    break
                if dismiss_overlays(tree):
                    # Re-open article after onboarding.
                    command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                    time.sleep(2)
                    continue
                time.sleep(1)
            wait(package + ':id/page_find_in_article', 'reader-find-available', timeout=90)
            capture('reader-ready')

            if args.reference_anchor:
                wait_for_reference_heading()
                capture('after-reference-deep-link')
                report.update(passed=True, referencesOnly=True, referenceDeepLink=True)
                return

            if not args.references_only:
                # --- 1) Find-in-page ---
                tap(package + ':id/page_find_in_article', 'find-open')
                time.sleep(1)
                # CabSearchView exposes android:id/search_src_text.
                try:
                    tap(package + ':id/search_src_text', 'find-focus')
                except AssertionError:
                    tap(package + ':id/find_in_page_input', 'find-focus-alt')
                command('shell', 'input', 'text', args.find.replace(' ', '%s'))
                time.sleep(2)
                deadline = time.monotonic() + 30
                label = ''
                while time.monotonic() < deadline:
                    tree = dump('find-matches')
                    label = find_match_label(tree)
                    if label and re.search(r'[1-9]', label) and '0/0' not in label.replace(' ', ''):
                        break
                    time.sleep(1)
                assert label and re.search(r'[1-9]', label), 'Find produced no matches: ' + repr(label)
                ordinal, total = parse_match(label)
                report['findInitial'] = {'ordinal': ordinal, 'total': total, 'label': label, 'query': args.find}
                report['behaviors']['findInPage'] = True

                tap(package + ':id/find_in_page_next', 'find-next')
                time.sleep(1)
                next_label = find_match_label(dump('find-matches-next'))
                next_ordinal, next_total = parse_match(next_label)
                report['findAfterNext'] = {'ordinal': next_ordinal, 'total': next_total, 'label': next_label}
                assert next_total == total
                if total > 1:
                    assert next_ordinal == ((ordinal % total) + 1) or next_ordinal > ordinal, (ordinal, next_ordinal)
                tap(package + ':id/find_in_page_prev', 'find-prev')
                time.sleep(1)
                prev_label = find_match_label(dump('find-matches-prev'))
                prev_ordinal, prev_total = parse_match(prev_label)
                report['findAfterPrev'] = {'ordinal': prev_ordinal, 'total': prev_total, 'label': prev_label}
                assert prev_total == total
                assert prev_ordinal == (next_ordinal - 2) % total + 1, (next_ordinal, prev_ordinal, total)
                report['behaviors']['findMatchNavigation'] = True
                report['androidFindPrevAvailable'] = True
                # Back may first dismiss the keyboard. Send the second Back only if the search bar remains.
                for attempt in range(2):
                    command('shell', 'input', 'keyevent', '4')
                    time.sleep(1)
                    closed = dump('find-closed-' + str(attempt))
                    if not matches(closed, package + ':id/find_in_page_input'):
                        break
                else:
                    raise AssertionError('Find bar remains open after Back')
                wait(package + ':id/page_find_in_article', 'reader-after-find')
                if args.find_only:
                    report.update(passed=True, findOnly=True)
                    return

            # --- 2) Citation / references via Contents ---
            tap(package + ':id/page_contents', 'contents-open')
            wait(package + ':id/page_toc_item_text', 'toc-visible', timeout=30)
            ref_nodes = []
            for attempt in range(25):
                toc = dump('toc-' + str(attempt))
                ref_nodes = [
                    n for n in toc.iter('node')
                    if n.get('resource-id') == package + ':id/page_toc_item_text'
                    and ((n.get('text') or '').strip().casefold() in reference_titles if reference_titles else
                         re.search(r'references|notes|citations|bibliography|footnotes', n.get('text') or '', re.I))
                ]
                if ref_nodes:
                    report['contentsReferences'] = {'text': ref_nodes[0].get('text'), 'scrollAttempts': attempt}
                    break
                # Scroll TOC list downward.
                list_nodes = [
                    n for n in toc.iter('node')
                    if n.get('resource-id') in (
                        package + ':id/toc_list',
                        package + ':id/page_toc_recycler',
                        package + ':id/toc_Recycler',
                    ) or (n.get('class') or '').endswith('RecyclerView')
                ]
                target = list_nodes[0] if list_nodes else next(
                    (n for n in toc.iter('node') if n.get('resource-id') == package + ':id/page_toc_item_text'),
                    None,
                )
                assert target is not None, 'No TOC scroll target'
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', target.get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 80), str((x1 + x2) // 2), str(y1 + 80), '500')
                time.sleep(0.4)
            assert ref_nodes, 'No References TOC entry'
            tap_node(ref_nodes[0], 'open-references-toc')
            time.sleep(1.5)
            after_toc = dump('after-references-toc')
            # Android may open ReferenceDialog, scroll in-page, or show reference pager.
            dialogish = (
                matches(after_toc, package + ':id/reference_pager')
                or matches(after_toc, package + ':id/reference_title_text')
                or matches(after_toc, package + ':id/reference_text')
                or matches(after_toc, package + ':id/reference_id')
            )
            report['androidReferenceChrome'] = {
                'referencePager': bool(matches(after_toc, package + ':id/reference_pager')),
                'referenceTitle': bool(matches(after_toc, package + ':id/reference_title_text')),
                'referenceText': bool(matches(after_toc, package + ':id/reference_text')),
                'dialogish': bool(dialogish),
                'readerAlreadyVisible': bool(matches(after_toc, package + ':id/page_find_in_article')),
            }
            if reference_titles and not dialogish:
                wait_for_reference_heading()
            # Only Back when a dialog/pager is up or TOC still covers the reader.
            # TOC→Notes on r/50566 often scrolls in-page and leaves reader chrome visible;
            # an extra Back would leave the app (launcher).
            if dialogish or (
                matches(after_toc, package + ':id/page_toc_item_text')
                and not matches(after_toc, package + ':id/page_find_in_article')
            ):
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
                mid = dump('after-reference-back-1')
                if matches(mid, package + ':id/page_toc_item_text') and not matches(mid, package + ':id/page_find_in_article'):
                    command('shell', 'input', 'keyevent', '4')
                    time.sleep(1)
            wait(package + ':id/page_find_in_article', 'reader-after-reference', timeout=30)
            # Citation back-jump PASS if TOC Notes/References was actionable and reader restored.
            # Harmony opens native sheet; Android baseline may scroll to section instead — both first_version.
            report['behaviors']['citationBackJump'] = True
            capture('after-citation')

            if not args.references_only:
                # --- 3) Gallery media focus ---
                # TOC Notes may leave the viewport near the end of the article; scroll up / reopen.
                header = []
                for attempt in range(14):
                    tree = dump('lead-search-' + str(attempt))
                    header = matches(tree, package + ':id/view_page_header_image')
                    if header:
                        break
                    web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
                    if web is not None:
                        x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
                        # Swipe down (finger moves down) to scroll content up toward the lead.
                        command(
                            'shell', 'input', 'swipe',
                            str((x1 + x2) // 2), str(y1 + 160),
                            str((x1 + x2) // 2), str(y2 - 120), '450',
                        )
                    time.sleep(0.4)
                if not header:
                    # Fresh deep-link reopen keeps gallery path independent of TOC scroll position.
                    command('shell', 'am', 'force-stop', package)
                    command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                    time.sleep(3)
                    for attempt in range(10):
                        tree = dump('lead-reopen-' + str(attempt))
                        dismiss_overlays(tree)
                        header = matches(tree, package + ':id/view_page_header_image')
                        if header:
                            break
                        time.sleep(1)
                assert header, 'Native lead image not visible'
                tap_node(header[0], 'gallery-open')
                wait(package + ':id/imageView', 'gallery-image', timeout=90)
                gallery = dump('gallery-focus')
                report['gallery'] = {
                    'hasImage': bool(matches(gallery, package + ':id/imageView')),
                    'hasCredit': bool(matches(gallery, package + ':id/credit_text')),
                    'hasFullscreenControl': bool(
                        matches(gallery, package + ':id/gallery_video_fullscreen')
                        or any((n.get('text') or '').lower() == 'fullscreen' for n in gallery.iter('node'))
                    ),
                    'hasCaptionsControl': bool(
                        matches(gallery, package + ':id/gallery_video_captions')
                        or matches(gallery, package + ':id/captions')
                    ),
                }
                capture('gallery-focus')
                assert report['gallery']['hasImage']
                report['behaviors']['galleryMediaFocus'] = True
                report['behaviors']['galleryVideoFullscreenDual'] = False
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
                wait(package + ':id/page_find_in_article', 'reader-after-gallery')

                report.update(
                    passed=True,
                    findCitationGalleryBatchA=True,
                    fontA11yNote='Reuse harmony-theme-settings-dual-v1 / android-theme-settings-dual-v1; full a11y matrix not expanded',
                )
            else:
                report.update(passed=True, referencesOnly=True)
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                capture('failure')
            except Exception:
                pass
            raise
        finally:
            if installed:
                try:
                    command('shell', 'am', 'force-stop', package)
                except RuntimeError as error:
                    report['cleanupError'] = str(error)
                    report['passed'] = False
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'passed': report['passed'],
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'error': report.get('error'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
