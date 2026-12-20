"""Native References sheet proof.

Live PCS MenuItemType no longer includes referenceList (current pcs.js). Harmony opens
the Android-parity native sheet from the Contents References/Notes entry (and still
handles PCS `reference` citation payloads + footer referenceList if emitted).
"""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
from pathlib import Path
from urllib.parse import quote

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
    parser.add_argument('--language', default='en')
    parser.add_argument('--reference-title', action='append', default=[],
                        help='Exact localized title of the References section; may be repeated')
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    parser.add_argument('--reference-deep-link', action='store_true',
                        help='Verify a cold native open at the actual References anchor before opening the sheet')
    parser.add_argument('--reference-anchor', help='Exact article anchor, for example مراجع')
    args = parser.parse_args()
    if not re.fullmatch(r'[a-z0-9]+(?:-[a-z0-9]+)*',args.language):
        parser.error('Use a normalized Wikipedia language code')
    if args.reference_anchor and not args.reference_deep_link:
        parser.error('--reference-anchor requires --reference-deep-link')
    if args.reference_deep_link and args.language != 'en' and not args.reference_anchor:
        parser.error('A non-English deep link requires --reference-anchor')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = args.bundle
    isolated = bundle != 'org.wikipedia.harmony.baseline'
    if args.reference_deep_link and not isolated:
        parser.error('--reference-deep-link requires a fresh isolated package')
    profile = json.loads((args.project / 'AppScope/app.json5').read_text(encoding='utf8'))
    assert profile['app']['bundleName'] == bundle, 'Project and bundle do not match'
    report = {
        'passed': False, 'agentResult': False, 'platform': 'harmony',
        'feature': 'pcs-native-references-sheet', 'serial': args.serial, 'steps': [],
        'article': args.article, 'articleLanguage': args.language, 'pcsMenuItemTypeHasReferenceList': False,
        'entry': 'contents-references-section',
        'note': 'Live PCS lacks MenuItemType.referenceList; TOC References opens native sheet.',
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
        for item in json.loads(receipt)['sources']:
            assert hashlib.sha256((args.project / item['path']).read_bytes()).hexdigest() == item['sha256'], item['path']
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
        for attempt in range(20):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            assert scrolls, 'No scroll for ' + control
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600')
        raise AssertionError('Could not reveal ' + control)

    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        installed = False
        try:
            if isolated:
                assert bundle not in command('shell','bm','dump','-a'), 'The isolated bundle is already installed'
            report['install'] = command('install', '-r', str(hap), timeout=180)
            installed = True
            command('shell', 'aa', 'force-stop', bundle)
            uri = 'https://' + args.language + '.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'),safe='')
            if args.reference_deep_link:
                anchor = args.reference_anchor or 'References'
                report['referenceAnchor'] = anchor
                uri += '#' + quote(anchor, safe='')
            report['launch'] = command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U',
                                       uri)
            wait_for('article-web', 'reader', timeout=120)
            if args.language!='en':
                command('shell','uitest','screenCap','-p','/data/local/tmp/wikipedia-reader-language.png')
                command('file','recv','/data/local/tmp/wikipedia-reader-language.png',str(out/'reader-language.png'))
            if args.reference_deep_link:
                library = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/library.json'
                deadline = time.monotonic() + 40
                while time.monotonic() < deadline:
                    saved = json.loads(command('shell','cat',library))
                    position = next((row.get('scrollY',0) for row in saved['history']
                                     if row['page']['title'] == args.article), 0)
                    if position > 300:
                        report['referencesDeepLinkReadingPosition'] = position
                        report['nativeReferencesDeepLinkScrolled'] = True
                        break
                    time.sleep(.7)
                else:
                    raise AssertionError('Native References deep link did not produce a saved scroll position')
                dump('references-deep-link')
            tap('reader-more', 'reader-tools')
            if 'reader-refresh' in dump('tools'):
                tap('reader-refresh', 'reader-refresh')
                wait_for('article-web', 'refreshed', timeout=120)
                tap('reader-more', 'reader-hide-tools')
            tap('reader-contents', 'contents')
            wait_for('reader-section-0', 'contents-loaded', timeout=60)

            target = None
            previous = -1
            reference_titles = {title.casefold() for title in (args.reference_title or ['References'])}
            for attempt in range(16):
                rows = attributes(dump('contents-all-' + str(attempt)))
                sections = [
                    row for row in rows
                    if (row.get('id') or '').startswith('reader-section-') and row.get('text')
                ]
                assert sections
                preferred = [row for row in sections if (row.get('text') or '').strip().casefold() in reference_titles]
                fallback = [
                    row for row in sections
                    if not args.reference_title and re.search(r'references|notes|citations|bibliography|footnotes', row.get('text') or '', re.I)
                ]
                if preferred:
                    target = preferred[0]
                    break
                if fallback:
                    target = fallback[0]
                last = max(sections, key=lambda value: int(value['id'].rsplit('-', 1)[1]))
                index = int(last['id'].rsplit('-', 1)[1])
                if index == previous:
                    break
                previous = index
                scroll = next(row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '600')
                time.sleep(0.8)
            assert target, 'Contents has no References/Notes section'
            report['contentsReferencesText'] = target.get('text')
            report['contentsReferencesId'] = target.get('id')
            reveal(target['id'], 'reveal-references-section')
            tap(target['id'], 'open-references-section')

            wait_for('reference-sheet-title', 'references-sheet', timeout=60)
            sheet = dump('references-opened')
            assert 'reference-sheet-back' in sheet
            assert 'reference-item-0' in sheet or 'reference-current-body' in sheet
            title_rows = [row for row in attributes(sheet) if row.get('id') == 'reference-sheet-title']
            report['sheetTitle'] = title_rows[0].get('text') if title_rows else ''
            assert report['sheetTitle'] in ('Reference', 'References')
            count_rows = [row for row in attributes(sheet) if row.get('id') == 'reference-sheet-count']
            report['referenceCountText'] = count_rows[0].get('text') if count_rows else ''
            if report['referenceCountText']:
                assert re.search(r'[1-9]\d*\s+citations', report['referenceCountText'], re.I)
            report['nativeReferencesSheet'] = True
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-references-sheet.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-references-sheet.png', str(out / 'references-sheet.png'))
            tap('reference-sheet-back', 'references-back')
            wait_for('article-web', 'back-to-article', timeout=60)
            assert 'reference-sheet-title' not in dump('references-closed')
            report['returnedToArticle'] = True
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                if installed:
                    command('shell', 'aa', 'force-stop', bundle)
                    if isolated:
                        command('uninstall', bundle)
                        report['isolatedBundleRemoved'] = True
            except Exception as error:
                report['cleanupError'] = str(error)
                report['passed'] = False
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'nativeReferencesSheet', 'sheetTitle', 'referenceCountText',
            'contentsReferencesText', 'returnedToArticle', 'artifact', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
