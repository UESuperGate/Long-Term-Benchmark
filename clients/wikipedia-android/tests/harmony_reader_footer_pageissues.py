"""PCS footer pageIssues → native Page issues sheet (Grace Hopper has live mbox-text-span)."""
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
    parser.add_argument('--article', default='Grace Hopper')
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False, 'agentResult': False, 'platform': 'harmony',
        'feature': 'pcs-footer-pageissues', 'serial': args.serial, 'steps': [], 'article': args.article,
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
            # Reach PCS footer first (talk/history canary), then look for Page issues.
            reached = False
            issues = []
            for attempt in range(48):
                rows = attributes(dump('footer-' + str(attempt)))
                if any(
                    row.get('visible') == 'true' and row.get('clickable') == 'true'
                    and re.search(r'\btalk\b|edit history|last edited|CC BY|view article in browser', row.get('text') or '', re.I)
                    for row in rows
                ):
                    reached = True
                issues = [
                    row for row in rows
                    if row.get('visible') == 'true' and row.get('clickable') == 'true'
                    and re.search(r'page issues', row.get('text') or '', re.I)
                ]
                if issues:
                    break
                webs = [row for row in rows if row.get('id') == 'article-web']
                assert webs
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', webs[0]['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 80), str((x1 + x2) // 2), str(y1 + 80), '500')
                time.sleep(0.7)
            report['footerReached'] = reached
            assert reached, 'PCS footer not reached'
            assert issues, 'PCS pageIssues footer absent (mbox empty on live article)'
            report['footerIssuesText'] = issues[0].get('text')
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', issues[0]['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'step': 'footer-pageIssues', 'text': issues[0].get('text'), 'bounds': issues[0].get('bounds'), 'realUi': True})
            deadline = time.monotonic() + 60
            opened = False
            while time.monotonic() < deadline:
                payload = dump('page-issues')
                if 'page-issues-title' in payload:
                    opened = True
                    report['pageIssuesCountText'] = next(
                        (row.get('text') for row in attributes(payload) if row.get('id') == 'page-issues-count'),
                        '',
                    )
                    break
                time.sleep(1)
            assert opened, 'Page issues sheet did not open'
            report['footerPageIssuesOpenedSheet'] = True
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-footer-pageissues.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-footer-pageissues.png', str(out / 'footer-pageissues.png'))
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
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'footerIssuesText', 'footerPageIssuesOpenedSheet', 'pageIssuesCountText', 'artifact', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
