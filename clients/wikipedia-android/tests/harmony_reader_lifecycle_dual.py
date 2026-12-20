"""WIKI-01 Batch A: reader lifecycle residuals (Harmony primary).

first_version ProductProfile production HAP on public Wikipedia:
  1) Find-in-page + forward and backward match navigation
  2) Citation / References sheet back-jump (TOC References → native sheet → Back)
  3) Gallery media focus (lead image open); video fullscreen / timedtext remain
     Harmony-proven / Android-frozen platform boundary (documented, not re-invented)
  4) Font / basic a11y: deferred to theme-settings dual (already PASS); not expanded

No ReadingLists / Wikibase invent. No later_ref as first_version PASS.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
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
    parser.add_argument('--find', default='planet')
    parser.add_argument('--find-only', action='store_true', help='Run only the native article search and match navigation')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    project = args.project.resolve()
    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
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
        'privateMediaWikiUsed': False,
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
    }
    test_source = Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(test_source)
    report['testSourceSha256'] = hashlib.sha256(test_source).hexdigest()

    source_hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    hap = out / 'subject.hap'
    receipt_path = project / '.benchmark-build-receipt.json'
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        shutil.copyfile(source_hap, hap)
        receipt = receipt_path.read_bytes()
        artifact_hash = hashlib.sha256(hap.read_bytes()).hexdigest()
        assert any(item['sha256'] == artifact_hash for item in json.loads(receipt)['artifacts'])
        report['artifact'] = {
            'sha256': artifact_hash,
            'bytes': hap.stat().st_size,
            'kind': 'production-gated-first_version',
        }
        (out / 'build-receipt.json').write_bytes(receipt)
        restore = out / 'restore.hap'
        shutil.copyfile(source_hap, restore)

    helper = (ROOT / 'scripts/ltb_arkts_ui.py').read_bytes()
    (out / 'ui-helper.py').write_bytes(helper)
    report['uiHelperSha256'] = hashlib.sha256(helper).hexdigest()

    def command(*values, timeout=45):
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
        time.sleep(0.4)

    def wait_for(control, name, timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            if 'error-message' in payload:
                raise AssertionError('Application reported an error; see ' + name)
            # Dismiss common system overlays.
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

    def reveal(control, name):
        for attempt in range(20):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                bounds = list(map(int, re.findall(r'-?\d+', matches[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[3] > bounds[1] and bounds[2] > bounds[0]:
                    return matches[0]
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            if not scrolls:
                time.sleep(0.5)
                continue
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            target = next((row for row in rows if row.get('id') == control), None)
            target_bounds = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '')))) if target else []
            upward = not (len(target_bounds) == 4 and target_bounds[1] < y1) if target else attempt < 10
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 12), str(y2 - 120 if upward else y1 + 120),
                str(x1 + 12), str(y1 + 120 if upward else y2 - 120), '600',
            )
        raise AssertionError('Could not reveal ' + control)

    def find_count_text(name):
        rows = attributes(dump(name))
        labels = [r for r in rows if r.get('id') == 'reader-find-count' and r.get('visible') == 'true']
        assert labels, 'reader-find-count missing'
        text = labels[0].get('text') or ''
        match = re.search(r'(\d+)\s*/\s*(\d+)', text)
        assert match, text
        return int(match.group(1)), int(match.group(2)), text

    def verify_reader(name):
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
        report['nativeWebCompletion'] = [line.split('url:')[0].strip() for line in completed[-3:]]
        dump(name + '-rendered')
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-batch-a.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-batch-a.png', str(out / (name + '.png')))
        assert (out / (name + '.png')).is_file()

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            report['install'] = command('install', '-r', str(hap))
            command('shell', 'aa', 'force-stop', bundle)
            entry = 'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True, 'article': args.article}
            wait_for('article-web', 'reader', timeout=100)
            if 'onboarding-skip' in dump('onboarding-check'):
                tap('onboarding-skip', 'skip-onboarding')
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
                wait_for('article-web', 'reader-after-onboarding', timeout=100)
            verify_reader('reader-ready')

            # --- 1) Find-in-page + match navigation ---
            tap('reader-find', 'find-open')
            wait_for('reader-find-input', 'find-chrome')
            tap('reader-find-input', 'find-query', args.find)
            deadline = time.monotonic() + 30
            ordinal, total, label = 0, 0, ''
            while time.monotonic() < deadline:
                try:
                    ordinal, total, label = find_count_text('find-matches')
                    if total >= 1 and ordinal >= 1:
                        break
                except AssertionError:
                    pass
                time.sleep(0.8)
            assert total >= 1 and ordinal >= 1, (ordinal, total, label)
            report['findInitial'] = {'ordinal': ordinal, 'total': total, 'label': label, 'query': args.find}
            report['behaviors']['findInPage'] = True

            # Let searchAllAsync settle before match navigation.
            time.sleep(1.5)
            ordinal, total, label = find_count_text('find-matches-settled')
            report['findSettled'] = {'ordinal': ordinal, 'total': total, 'label': label}
            assert total >= 1

            next_ordinal, next_total, next_label = ordinal, total, label
            for attempt in range(4):
                tap('reader-find-next', 'find-next-' + str(attempt))
                deadline = time.monotonic() + 8
                while time.monotonic() < deadline:
                    time.sleep(0.6)
                    next_ordinal, next_total, next_label = find_count_text('find-matches-next-' + str(attempt))
                    if next_total == total and (total == 1 or next_ordinal != ordinal):
                        break
                if total == 1 or next_ordinal != ordinal:
                    break
            report['findAfterNext'] = {'ordinal': next_ordinal, 'total': next_total, 'label': next_label}
            assert next_total == total, (total, next_total)
            if total > 1:
                assert next_ordinal != ordinal, (ordinal, next_ordinal, 'Next did not advance active match')
            tap('reader-find-previous', 'find-previous')
            expected_previous = (next_ordinal - 2) % total + 1
            deadline = time.monotonic() + 10
            previous_ordinal, previous_total, previous_label = find_count_text('find-matches-previous')
            while (previous_ordinal, previous_total) != (expected_previous, total) and time.monotonic() < deadline:
                time.sleep(0.6)
                previous_ordinal, previous_total, previous_label = find_count_text('find-matches-previous')
            assert (previous_ordinal, previous_total) == (expected_previous, total)
            report['findAfterPrevious'] = {'ordinal': previous_ordinal, 'total': previous_total, 'label': previous_label}
            report['behaviors']['findMatchNavigation'] = True
            tap('reader-find', 'find-close')
            time.sleep(0.5)
            closed = attributes(dump('find-closed'))
            assert not any(r.get('id') == 'reader-find-input' and r.get('visible') == 'true' for r in closed)
            wait_for('article-web', 'reader-after-find')
            if args.find_only:
                report.update(passed=True, findOnly=True)
                return

            # --- 2) Citation / reference back-jump ---
            tap('reader-contents', 'contents-open')
            wait_for('reader-introduction', 'contents-visible')
            ref_control = None
            ref_text = ''
            for attempt in range(30):
                contents_rows = attributes(dump('contents-rows-' + str(attempt)))
                for row in contents_rows:
                    rid = row.get('id') or ''
                    text = row.get('text') or ''
                    if rid.startswith('reader-section-') and re.search(
                        r'references|notes|citations|bibliography|footnotes', text, re.I
                    ):
                        ref_control = rid
                        ref_text = text
                        report['contentsReferences'] = {'id': rid, 'text': text, 'scrollAttempts': attempt}
                        break
                if ref_control:
                    break
                scrolls = [row for row in contents_rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                assert scrolls, 'No scroll container on Contents'
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                command(
                    'shell', 'uitest', 'uiInput', 'swipe',
                    str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600',
                )
                time.sleep(0.4)
            assert ref_control, 'No References/Notes TOC entry on article'
            # Ensure the control is on-screen before tap.
            for _ in range(8):
                rows = attributes(dump('contents-ref-visible'))
                hit = next((r for r in rows if r.get('id') == ref_control and r.get('visible') == 'true'), None)
                if hit:
                    bounds = list(map(int, re.findall(r'-?\d+', hit.get('bounds', ''))))
                    if len(bounds) == 4 and bounds[3] > bounds[1]:
                        break
                scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600',
                    )
            tap(ref_control, 'open-references')
            wait_for('reference-sheet-back', 'reference-sheet')
            wait_for('reference-sheet-title', 'reference-title')
            sheet_rows = attributes(dump('reference-sheet'))
            title = next((r.get('text') for r in sheet_rows if r.get('id') == 'reference-sheet-title'), '')
            count = next((r.get('text') for r in sheet_rows if r.get('id') == 'reference-sheet-count'), '')
            report['referenceSheet'] = {'title': title, 'countText': count}
            assert title in ('References', 'Reference'), title
            assert count and re.search(r'[1-9]\d*\s+citations', count or ''), count
            # List mode is enough for first_version sheet parity; item Columns nest
            # copyable Text children that can swallow taps, so skip forced detail.
            assert any(r.get('id') == 'reference-item-0' and r.get('visible') == 'true' for r in sheet_rows)
            report['referenceListVisible'] = True
            tap('reference-sheet-back', 'reference-back')
            wait_for('article-web', 'reader-after-reference')
            report['behaviors']['citationBackJump'] = True

            # --- 3) Gallery media focus (lead image) ---
            # Scroll toward lead if needed.
            for attempt in range(6):
                rows = attributes(dump('lead-search-' + str(attempt)))
                if any(r.get('id') == 'reader-lead-image' and r.get('visible') == 'true' for r in rows):
                    break
                tap('reader-contents', 'lead-contents-' + str(attempt))
                wait_for('reader-introduction', 'lead-contents-visible-' + str(attempt))
                tap('reader-introduction', 'lead-introduction-' + str(attempt))
                wait_for('article-web', 'lead-reader-' + str(attempt))
                time.sleep(0.5)
            reveal('reader-lead-image', 'lead-reveal')
            tap('reader-lead-image', 'gallery-open')
            wait_for('gallery-image', 'gallery-image', timeout=90)
            gallery_rows = attributes(dump('gallery-focus'))
            assert any(r.get('id') == 'gallery-image' and r.get('visible') == 'true' for r in gallery_rows)
            title_nodes = [r for r in gallery_rows if r.get('id') == 'gallery-title' and r.get('visible') == 'true']
            report['gallery'] = {
                'title': title_nodes[0].get('text') if title_nodes else '',
                'hasImage': True,
                'hasFullscreenControl': any(r.get('id') == 'gallery-video-fullscreen' for r in gallery_rows),
                'hasCaptionsControl': any(r.get('id') == 'gallery-video-captions' for r in gallery_rows),
            }
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-batch-a-gallery.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-batch-a-gallery.png', str(out / 'gallery-focus.png'))
            # Return via system Back.
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            wait_for('article-web', 'reader-after-gallery')
            report['behaviors']['galleryMediaFocus'] = True
            # Video fullscreen chrome not claimed dual here (image lead path).
            report['behaviors']['galleryVideoFullscreenDual'] = False

            report.update(
                passed=True,
                findCitationGalleryBatchA=True,
                fontA11yNote='Reuse harmony-theme-settings-dual-v1 / android-theme-settings-dual-v1; full a11y matrix not expanded',
            )
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-batch-a-fail.png')
                command('file', 'recv', '/data/local/tmp/wikipedia-batch-a-fail.png', str(out / 'failure.png'))
            except Exception:
                pass
            raise
        finally:
            command('shell', 'aa', 'force-stop', bundle)
            try:
                command('install', '-r', str(restore))
                report['productionPackageRestored'] = True
            finally:
                (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'passed': report['passed'],
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'error': report.get('error'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
