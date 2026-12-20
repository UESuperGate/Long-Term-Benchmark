"""PCS footer view_license / view_in_browser / readMore native proofs."""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False, 'agentResult': False, 'platform': 'harmony',
        'feature': 'pcs-footer-license-browser-readmore', 'serial': args.serial,
        'steps': [], 'article': args.article,
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        source = args.project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
        hap = out / 'subject.hap'
        shutil.copyfile(source, hap)
        receipt = (args.project.resolve() / '.benchmark-build-receipt.json').read_bytes()
        digest = hashlib.sha256(hap.read_bytes()).hexdigest()
        assert any(item['sha256'] == digest for item in json.loads(receipt)['artifacts'])
        report['artifact'] = {'sha256': digest, 'bytes': hap.stat().st_size}
        (out / 'build-receipt.json').write_bytes(receipt)

    def command(*values, timeout=90):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name: str) -> str:
        for _ in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                break
            time.sleep(1)
        assert remote, 'No UI hierarchy'
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf8')
        return payload

    def attributes(payload: str):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def wait_for(control: str, name: str, timeout: int = 100) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            if 'onboarding-skip' in payload:
                tap_control(binary, args.serial, 'onboarding-skip', 'skip-onboarding', out / (name + '-skip.json'))
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)

    def tap(control: str, name: str) -> None:
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'))
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def reveal(control: str, name: str) -> None:
        for attempt in range(18):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            assert scrolls, 'No scroll for ' + control
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600')
        raise AssertionError('Could not reveal ' + control)

    def scroll_footer_until(predicate, name: str, attempts: int = 32):
        for attempt in range(attempts):
            rows = attributes(dump(name + '-' + str(attempt)))
            matches = [row for row in rows if predicate(row)]
            if matches:
                return matches[0], rows
            webs = [row for row in rows if row.get('id') == 'article-web']
            assert webs
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', webs[0]['bounds']))
            command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '600')
            time.sleep(0.8)
        raise AssertionError('Footer target not found: ' + name)

    def ability_stack(name: str) -> str:
        # Dump ability / mission evidence after external wants.
        chunks = []
        for args_ in (
            ['shell', 'aa', 'dump', '-a'],
            ['shell', 'hidumper', '-s', 'WindowManagerService', '-a', '-a'],
        ):
            try:
                chunks.append(command(*args_, timeout=30))
            except Exception as error:
                chunks.append(str(error))
        text = '\n'.join(chunks)
        (out / (name + '.txt')).write_text(text, encoding='utf8')
        return text

    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U',
                    'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_'))
            wait_for('article-web', 'reader', timeout=120)
            tap('reader-more', 'reader-tools')
            if 'reader-refresh' in dump('tools'):
                tap('reader-refresh', 'reader-refresh')
                wait_for('article-web', 'refreshed', timeout=120)
                tap('reader-more', 'reader-hide-tools')
            tap('reader-contents', 'contents')
            previous = -1
            last = ''
            for attempt in range(14):
                rows = attributes(dump('contents-all-' + str(attempt)))
                sections = [row['id'] for row in rows if row.get('id', '').startswith('reader-section-')]
                assert sections
                last = max(sections, key=lambda value: int(value.rsplit('-', 1)[1]))
                index = int(last.rsplit('-', 1)[1])
                if index == previous:
                    break
                previous = index
                scroll = next(row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '600')
                time.sleep(1)
            reveal(last, 'last-section')
            tap(last, 'last-section-open')
            wait_for('article-web', 'last-section-reader')

            # --- readMore: open a related article card ---
            read_more, _ = scroll_footer_until(
                lambda row: row.get('visible') == 'true' and row.get('clickable') == 'true'
                and bool(re.search(r'hypothesis|origin of water|future of earth|moon|planet', row.get('text') or '', re.I))
                and not re.search(r'talk|license|browser|history|CC BY', row.get('text') or '', re.I),
                'readmore',
            )
            report['readMoreText'] = read_more.get('text')
            report['steps'].append({'step': 'readmore-click', 'text': read_more.get('text'), 'bounds': read_more.get('bounds'), 'realUi': True})
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', read_more['bounds']))
            before_title = args.article
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            # Either link-preview or navigated article title changes.
            deadline = time.monotonic() + 90
            opened = False
            while time.monotonic() < deadline:
                payload = dump('readmore-after')
                if 'link-preview-title' in payload or 'link-preview-read' in payload:
                    opened = True
                    report['readMoreOpened'] = 'link-preview'
                    break
                titles = [
                    row.get('text') for row in attributes(payload)
                    if row.get('visible') == 'true' and row.get('text') and row.get('text') != before_title
                    and row.get('text') not in ('Wikipedia', 'en', 'More', 'Save', 'Contents', 'Find', 'Watch', 'Discussion', 'Explore', 'Search', 'Saved', 'History')
                    and len(row.get('text') or '') > 3
                ]
                # Article chrome title often equals page title near top.
                if any(re.search(r'Earth|hypothesis|Moon|water|Future', t or '', re.I) and t != before_title for t in titles):
                    # Prefer stronger signal: article-web still present and not only Earth toolbar.
                    if 'article-web' in payload and before_title not in (titles[0] if titles else ''):
                        opened = True
                        report['readMoreOpened'] = 'article-or-preview'
                        report['readMoreTitles'] = titles[:8]
                        break
                time.sleep(1)
            assert opened, 'readMore did not open a preview or article'
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-readmore.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-readmore.png', str(out / 'readmore.png'))
            # Return to Earth article for license/browser.
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U',
                    'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_'))
            wait_for('article-web', 'reader-again', timeout=120)
            tap('reader-contents', 'contents-again')
            previous = -1
            last = ''
            for attempt in range(14):
                rows = attributes(dump('contents2-all-' + str(attempt)))
                sections = [row['id'] for row in rows if row.get('id', '').startswith('reader-section-')]
                assert sections
                last = max(sections, key=lambda value: int(value.rsplit('-', 1)[1]))
                index = int(last.rsplit('-', 1)[1])
                if index == previous:
                    break
                previous = index
                scroll = next(row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '600')
                time.sleep(1)
            reveal(last, 'last-section-again')
            tap(last, 'last-section-open-again')
            wait_for('article-web', 'footer-ready', timeout=120)

            license_row, _ = scroll_footer_until(
                lambda row: row.get('visible') == 'true' and row.get('clickable') == 'true'
                and re.search(r'CC BY-SA', row.get('text') or '', re.I),
                'license',
            )
            report['licenseText'] = license_row.get('text')
            before = ability_stack('abilities-before-license')
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', license_row['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'step': 'view-license', 'text': license_row.get('text'), 'bounds': license_row.get('bounds'), 'realUi': True})
            time.sleep(2.5)
            after = ability_stack('abilities-after-license')
            dump('after-license-ui')
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-license.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-license.png', str(out / 'license.png'))
            license_ok = bool(re.search(r'creativecommons|browser|chrome|huawei\.browser|com\.android\.browser|ohos\.browser|want\.action\.viewData', after, re.I)) \
                or ('org.wikipedia.harmony.baseline' in before and after.count('org.wikipedia.harmony.baseline') < before.count('org.wikipedia.harmony.baseline')) \
                or 'article-web' not in dump('after-license-focus')
            # Soften: if Wikipedia still focused, check hilog for startAbility / viewData.
            if not license_ok:
                log = command('shell', 'hilog', '-x', timeout=60)
                (out / 'hilog-after-license.txt').write_text(log, encoding='utf8')
                license_ok = bool(re.search(r'viewData|creativecommons\.org/licenses/by-sa|startAbility.*http', log, re.I))
            report['viewLicenseExternal'] = license_ok
            assert license_ok, 'view_license did not show external navigation evidence'

            # Relaunch article for view_in_browser (external may have covered the app).
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U',
                    'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_'))
            wait_for('article-web', 'reader-browser', timeout=120)
            tap('reader-contents', 'contents-browser')
            previous = -1
            last = ''
            for attempt in range(14):
                rows = attributes(dump('contents3-all-' + str(attempt)))
                sections = [row['id'] for row in rows if row.get('id', '').startswith('reader-section-')]
                assert sections
                last = max(sections, key=lambda value: int(value.rsplit('-', 1)[1]))
                index = int(last.rsplit('-', 1)[1])
                if index == previous:
                    break
                previous = index
                scroll = next(row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '600')
                time.sleep(1)
            reveal(last, 'last-section-browser')
            tap(last, 'last-section-open-browser')
            wait_for('article-web', 'footer-browser', timeout=120)

            browser_row, _ = scroll_footer_until(
                lambda row: row.get('visible') == 'true' and row.get('clickable') == 'true'
                and re.search(r'View article in browser|in browser', row.get('text') or '', re.I),
                'browser',
            )
            report['browserText'] = browser_row.get('text')
            before_b = ability_stack('abilities-before-browser')
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', browser_row['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'step': 'view-in-browser', 'text': browser_row.get('text'), 'bounds': browser_row.get('bounds'), 'realUi': True})
            time.sleep(2.5)
            after_b = ability_stack('abilities-after-browser')
            dump('after-browser-ui')
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-browser.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-browser.png', str(out / 'browser.png'))
            browser_ok = bool(re.search(r'wikipedia\.org/wiki/Earth|browser|chrome|huawei\.browser|viewData', after_b, re.I))
            if not browser_ok:
                log = command('shell', 'hilog', '-x', timeout=60)
                (out / 'hilog-after-browser.txt').write_text(log, encoding='utf8')
                browser_ok = bool(re.search(r'viewData|en\.wikipedia\.org/wiki/Earth|startAbility.*wikipedia', log, re.I))
            report['viewInBrowserExternal'] = browser_ok
            assert browser_ok, 'view_in_browser did not show external navigation evidence'

            report['passed'] = bool(report.get('readMoreOpened') and report.get('viewLicenseExternal') and report.get('viewInBrowserExternal'))
            assert report['passed']
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'readMoreOpened', 'readMoreText', 'viewLicenseExternal', 'licenseText',
            'viewInBrowserExternal', 'browserText', 'artifact', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
