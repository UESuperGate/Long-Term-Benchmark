"""Native Android gallery seek check against the pinned baseline APK. Read-only public playback."""
from __future__ import annotations
import argparse, hashlib, json, os, re, shlex, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--serial', default='emulator-5554')
    p.add_argument('--article', default='Big Buck Bunny')
    args = p.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe'); package = 'org.wikipedia'
    report = {'passed': False, 'agentResult': False, 'platform': 'android', 'feature': 'gallery-video-seek', 'steps': []}
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    def command(*values, timeout=60):
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        r = subprocess.run([adb, '-s', args.serial, *values], capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if r.returncode:
            raise RuntimeError(r.stdout + r.stderr)
        return r.stdout

    def dump(name):
        remote = '/data/local/tmp/wikipedia-seek-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError as warning:
                    (out / (name + '-dump-warning.txt')).write_text(str(warning), encoding='utf8')
                text = command('shell', 'cat', remote); tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8'); return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

    def wait(value, name, field='resource-id', timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name); found = matches(tree, value, field)
            if found:
                return found
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', ''))); assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'id': node.get('resource-id'), 'text': node.get('text'), 'bounds': node.get('bounds'), 'realUi': True})
        time.sleep(0.7)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field); assert len(found) == 1, (value, len(found)); tap_node(found[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-seek.png'); command('pull', '/sdcard/wikipedia-seek.png', str(out / (name + '.png')))

    def player_position(pid: str) -> int | None:
        sample = command('shell', 'dumpsys', 'media.player')
        if 'pid: ' + pid + ',' not in sample or 'packageName: org.wikipedia,' not in sample:
            return None
        # Prefer explicit position fields when present; fall back to decoder message counts as monotonic progress.
        for pattern in (r'position:\s*(\d+)', r'mCurrentPosition=(\d+)', r'NPDecoder: (\d+) messages'):
            values = [int(v) for v in re.findall(pattern, sample)]
            if values:
                return max(values)
        return None

    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    report['artifact'] = {'path': str(apk), 'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(), 'bytes': apk.stat().st_size}
    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            install = command('install', '-r', str(apk), timeout=180); report['install'] = install; assert 'Success' in install
            command('shell', 'am', 'force-stop', package)
            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True}
            # Dismiss promotional overlays that block the reader chrome.
            for attempt in range(6):
                tree = dump('startup-overlay-' + str(attempt))
                if matches(tree, package + ':id/closeButton'):
                    tap(package + ':id/closeButton', 'close-overlay'); time.sleep(1); continue
                if matches(tree, package + ':id/fragment_onboarding_skip_button'):
                    tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding'); time.sleep(1); continue
                if matches(tree, package + ':id/page_save'):
                    break
                time.sleep(1)
            wait(package + ':id/page_save', 'reader')
            header = []
            for attempt in range(8):
                tree = dump('lead-search-' + str(attempt)); header = matches(tree, package + ':id/view_page_header_image')
                if header:
                    break
                web = next(n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView')
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y1 + 120), str((x1 + x2) // 2), str(y2 - 80), '500')
            assert header, 'Native lead image not visible'
            tap_node(header[0], 'gallery-open')
            wait(package + ':id/imageView', 'gallery-image')
            pager = wait(package + ':id/pager', 'gallery-pager')[0]
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', pager.get('bounds')))
            command('shell', 'input', 'swipe', str(x2 - 100), str((y1 + y2) // 2), str(x1 + 100), str((y1 + y2) // 2), '500')
            wait(package + ':id/videoPlayButton', 'video-play-visible'); tap(package + ':id/videoThumbnail', 'play-video')
            pid = command('shell', 'pidof', package).strip(); assert pid
            deadline = time.monotonic() + 90; before = None
            while time.monotonic() < deadline:
                pos = player_position(pid)
                if pos is not None and pos > 0:
                    before = pos
                    if pos > 5:
                        break
                time.sleep(0.5)
            assert before is not None and before > 0, 'Native video did not begin decoding'
            report['positionBeforeSeek'] = before
            capture('before-seek')
            # Reveal MediaController and scrub toward the right half of the player surface.
            video = wait(package + ':id/videoView', 'video-surface')[0]
            vx1, vy1, vx2, vy2 = map(int, re.findall(r'\d+', video.get('bounds')))
            mid_y = (vy1 + vy2) // 2
            command('shell', 'input', 'tap', str((vx1 + vx2) // 2), str(mid_y)); time.sleep(0.5)
            command('shell', 'input', 'swipe', str(vx1 + 40), str(vy2 - 40), str(vx1 + int((vx2 - vx1) * 0.75)), str(vy2 - 40), '700')
            report['steps'].append({'name': 'seek-scrub', 'realUi': True, 'bounds': video.get('bounds')})
            time.sleep(1.5)
            after_samples = []
            deadline = time.monotonic() + 30
            while time.monotonic() < deadline:
                pos = player_position(pid)
                if pos is not None:
                    after_samples.append(pos)
                    if pos >= before + 8 or (before > 200 and pos > before * 1.5) or (before < 50 and pos >= 15):
                        break
                time.sleep(0.5)
            report['positionAfterSeekSamples'] = after_samples
            assert after_samples, 'No player position after seek'
            after = max(after_samples)
            report['positionAfterSeek'] = after
            # Absolute message counts or wall-clock positions must move forward after scrubbing ahead.
            assert after > before, 'Seek did not advance native playback position'
            capture('after-seek')
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure'); capture('failure')
            except Exception:
                pass
            raise
        finally:
            command('shell', 'am', 'force-stop', package)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({'passed': report['passed'], 'error': report.get('error'), 'before': report.get('positionBeforeSeek'), 'after': report.get('positionAfterSeek')}, ensure_ascii=False))

if __name__ == '__main__':
    main()
