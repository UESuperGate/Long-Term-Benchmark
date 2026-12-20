"""Harmony native gallery caption against public Wikipedia (read-only counterpart to Android)."""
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
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument('--serial', default='127.0.0.1:15555')
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    p.add_argument('--article', default='Mona_Lisa')
    p.add_argument('--expect', default='Leonardo')
    args = p.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False,
        'agentResult': False,
        'platform': 'harmony',
        'kind': 'shared-client-real-ui-regression',
        'feature': 'gallery-caption',
        'serial': args.serial,
        'steps': [],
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

    def dump(name):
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

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def wait_for(control, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            if 'onboarding-skip' in payload:
                tap_control(binary, args.serial, 'onboarding-skip', 'skip-onboarding', out / (name + '-skip.json'))
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + control)

    def tap(control, name):
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'))
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def caption_text(payload: str) -> tuple[str, str]:
        """Return (sourceId, text). Prefer structured caption, then description, then attribution."""
        rows = {row.get('id'): (row.get('text') or '').strip() for row in attributes(payload) if row.get('id')}
        for key in ('gallery-caption', 'gallery-description', 'gallery-attribution', 'gallery-title'):
            text = rows.get(key) or ''
            if text:
                return key, text
        return '', ''

    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(2)
            url = 'https://en.wikipedia.org/wiki/' + args.article
            report['entry'] = {'kind': 'public-article-deep-link', 'url': url, 'readOnly': True}
            launched = False
            for attempt in range(4):
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', url)
                time.sleep(6 + attempt * 2)
                payload = dump('launch-' + str(attempt))
                if 'article-web' in payload or 'nav-search' in payload or 'onboarding-skip' in payload:
                    launched = True
                    break
                command('shell', 'aa', 'force-stop', bundle)
                time.sleep(1)
            assert launched, 'EntryAbility did not leave the desktop'
            wait_for('article-web', 'reader', timeout=120)
            # Wait for article chrome + lead image. Do not open Contents: that can send the
            # ability to the desktop on this device while PCS is still binding.
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                payload = dump('article-loading')
                if 'SCBDesktop' in payload and 'article-web' not in payload:
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', url)
                    time.sleep(4)
                    continue
                rows = attributes(payload)
                lead = [r for r in rows if r.get('id') == 'reader-lead-image' and r.get('visible') == 'true']
                titled = any(
                    (args.article.replace('_', ' ').lower() in (r.get('text') or '').lower())
                    for r in rows if r.get('text')
                )
                if lead and titled:
                    break
                time.sleep(1)
            wait_for('reader-lead-image', 'lead-image', timeout=30)
            tap('reader-lead-image', 'gallery-open')
            # If tap missed (still reader), retry once after a short settle.
            if 'gallery-image' not in dump('gallery-probe'):
                time.sleep(1.5)
                if 'reader-lead-image' in dump('lead-retry'):
                    tap('reader-lead-image', 'gallery-open-retry')
            wait_for('gallery-image', 'gallery', timeout=90)

            caption = ''
            source = ''
            deadline = time.monotonic() + 75
            while time.monotonic() < deadline:
                payload = dump('gallery-caption')
                source, caption = caption_text(payload)
                if caption and args.expect.lower() in caption.lower():
                    break
                # Attribution/description can sit below the fold on tall galleries.
                scrolls = [row for row in attributes(payload) if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600')
                time.sleep(1)
            report['caption'] = caption
            report['captionSource'] = source
            report['steps'].append({
                'name': 'caption-visible',
                'id': source or 'gallery-caption',
                'text': caption[:240],
                'realUi': True,
            })
            assert caption, 'gallery caption/description/attribution empty'
            assert args.expect.lower() in caption.lower(), f'Caption {caption!r} missing expect {args.expect!r}'
            assert 'gallery-image' in dump('gallery-after-caption')
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'passed': report['passed'],
        'error': report.get('error'),
        'caption': report.get('caption'),
        'evidence': str(out),
    }, ensure_ascii=False))
    raise SystemExit(0 if report['passed'] else 1)


if __name__ == '__main__':
    main()
