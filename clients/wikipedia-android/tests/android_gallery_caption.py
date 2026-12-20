"""Native Android gallery caption + rotation against public Wikipedia (read-only)."""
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


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--serial', default='emulator-5554')
    p.add_argument('--article', default='Mona Lisa')
    # Stable English Commons/Wikidata caption fragment for the lead painting image.
    p.add_argument('--expect', default='Gioconda')
    args = p.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    report = {
        'passed': False,
        'agentResult': False,
        'platform': 'android',
        'kind': 'shared-client-real-ui-regression',
        'feature': 'gallery-caption-rotation',
        'steps': [],
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    def command(*values, timeout=60):
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        r = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if r.returncode:
            raise RuntimeError(r.stdout + r.stderr)
        return r.stdout

    def dump(name):
        remote = '/data/local/tmp/wikipedia-caption-' + str(os.getpid()) + '.xml'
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

    def wait(value, name, field='resource-id', timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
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
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.7)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        assert len(found) == 1, (value, len(found))
        tap_node(found[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-caption.png')
        command('pull', '/sdcard/wikipedia-caption.png', str(out / (name + '.png')))

    def read_caption(tree):
        nodes = matches(tree, package + ':id/description_text')
        texts = [(n.get('text') or '').strip() for n in nodes if (n.get('text') or '').strip()]
        return texts[0] if texts else ''

    def set_rotation(degrees: int, name: str):
        # 0=portrait, 1=landscape, 2=reverse portrait, 3=reverse landscape
        mapping = {0: 0, 90: 1, 180: 2, 270: 3}
        assert degrees in mapping
        command('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0')
        command('shell', 'settings', 'put', 'system', 'user_rotation', str(mapping[degrees]))
        # Some images need an explicit wm user rotation nudge on emulator.
        try:
            command('shell', 'wm', 'user-rotation', 'lock', str(mapping[degrees]))
        except RuntimeError:
            pass
        time.sleep(1.5)
        report['steps'].append({'name': name, 'degrees': degrees, 'realUi': True})

    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    report['artifact'] = {
        'path': str(apk),
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
    }
    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            command('shell', 'am', 'force-stop', package)
            set_rotation(0, 'rotation-portrait-start')
            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True, 'article': args.article}

            for attempt in range(8):
                tree = dump('startup-overlay-' + str(attempt))
                if matches(tree, package + ':id/closeButton'):
                    tap(package + ':id/closeButton', 'close-overlay')
                    time.sleep(1)
                    continue
                if matches(tree, package + ':id/fragment_onboarding_skip_button'):
                    tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
                    time.sleep(1)
                    continue
                if matches(tree, package + ':id/page_save'):
                    break
                time.sleep(1)
            wait(package + ':id/page_save', 'reader')

            header = []
            for attempt in range(10):
                tree = dump('lead-search-' + str(attempt))
                header = matches(tree, package + ':id/view_page_header_image')
                if header:
                    break
                web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
                if web is None:
                    time.sleep(1)
                    continue
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y1 + 120), str((x1 + x2) // 2), str(y2 - 80), '500')
            assert header, 'Native lead image not visible'
            tap_node(header[0], 'gallery-open')
            wait(package + ':id/imageView', 'gallery-image', timeout=90)

            # Caption may load async from Commons/Wikidata.
            caption = ''
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline:
                tree = dump('gallery-caption')
                caption = read_caption(tree)
                if caption and args.expect.lower() in caption.lower():
                    break
                if caption:
                    # Visible but unexpected; keep waiting briefly for structured caption swap.
                    time.sleep(1)
                    continue
                time.sleep(1)
            capture('gallery-caption-portrait')
            report['captionPortrait'] = caption
            assert caption, 'Gallery description_text caption missing'
            assert args.expect.lower() in caption.lower(), f'Caption {caption!r} missing expect {args.expect!r}'
            report['steps'].append({
                'name': 'caption-visible-portrait',
                'id': package + ':id/description_text',
                'text': caption[:240],
                'realUi': True,
            })

            set_rotation(90, 'rotation-landscape')
            landscape_caption = ''
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                tree = dump('gallery-caption-landscape')
                # After rotation, gallery must still show image + caption chrome.
                if not matches(tree, package + ':id/imageView') and not matches(tree, package + ':id/pager'):
                    time.sleep(1)
                    continue
                landscape_caption = read_caption(tree)
                if landscape_caption and args.expect.lower() in landscape_caption.lower():
                    break
                time.sleep(1)
            capture('gallery-caption-landscape')
            report['captionLandscape'] = landscape_caption
            assert landscape_caption, 'Caption missing after landscape rotation'
            assert args.expect.lower() in landscape_caption.lower(), (
                f'Landscape caption {landscape_caption!r} missing expect {args.expect!r}'
            )
            report['steps'].append({
                'name': 'caption-visible-landscape',
                'id': package + ':id/description_text',
                'text': landscape_caption[:240],
                'realUi': True,
            })
            report['rotationSurvived'] = True
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                capture('failure')
            except Exception:
                pass
        finally:
            try:
                set_rotation(0, 'rotation-restore-portrait')
            except Exception:
                pass
            command('shell', 'am', 'force-stop', package)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'passed': report['passed'],
        'error': report.get('error'),
        'caption': report.get('captionPortrait'),
        'evidence': str(out),
    }, ensure_ascii=False))
    raise SystemExit(0 if report['passed'] else 1)


if __name__ == '__main__':
    main()
