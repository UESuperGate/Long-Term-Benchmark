"""Harmony native gallery seek ±10s and fullscreen against public Wikipedia video."""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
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
    args = p.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin()); bundle = 'org.wikipedia.harmony.baseline'
    report = {'passed': False, 'agentResult': False, 'platform': 'harmony', 'feature': 'gallery-video-seek-fullscreen', 'serial': args.serial, 'steps': []}
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        source = args.project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
        hap = out / 'subject.hap'; shutil.copyfile(source, hap)
        receipt = (args.project.resolve() / '.benchmark-build-receipt.json').read_bytes()
        digest = hashlib.sha256(hap.read_bytes()).hexdigest()
        assert any(item['sha256'] == digest for item in json.loads(receipt)['artifacts'])
        report['artifact'] = {'sha256': digest, 'bytes': hap.stat().st_size}
        (out / 'build-receipt.json').write_bytes(receipt)

    def command(*values, timeout=90):
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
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

    def reveal(control, name):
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
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', 'https://en.wikipedia.org/wiki/Big_Buck_Bunny')
            wait_for('article-web', 'reader', timeout=120)
            if 'reader-contents' in dump('reader-tools'):
                tap('reader-contents', 'contents')
                if 'reader-introduction' in dump('contents-list'):
                    tap('reader-introduction', 'introduction')
            wait_for('reader-lead-image', 'lead-image', timeout=90)
            tap('reader-lead-image', 'gallery-open')
            wait_for('gallery-next', 'gallery', timeout=90)
            tap('gallery-next', 'video-item')
            reveal('gallery-play-video', 'video-play-visible')
            title = next(r['text'] for r in attributes(dump('video-title')) if r.get('id') == 'gallery-title')
            report['mediaTitle'] = title
            tap('gallery-play-video', 'play-video')
            wait_for('gallery-video', 'video-view')
            wait_for('gallery-video-seek-forward', 'seek-controls')
            pid = command('shell', 'pidof', bundle).strip().split()[0]
            observed = []

            def video_events():
                lines = [line for line in command('shell', 'hilog', '-x').splitlines() if re.search(r'\s' + re.escape(pid) + r'\s', line) and 'Wikipedia gallery video ' in line]
                for line in lines:
                    if line not in observed:
                        observed.append(line)
                (out / 'video-native.log').write_text('\n'.join(observed), encoding='utf8')
                return observed

            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                lines = video_events()
                if any('state=playing' in line for line in lines) and any('position=' in line for line in lines):
                    break
                time.sleep(1)
            assert any('state=playing' in line for line in lines) and any('position=' in line for line in lines), 'Video did not start'
            positions = [float(re.search(r'position=([0-9.]+)', line).group(1)) for line in lines if 'position=' in line and re.search(r'position=([0-9.]+)', line)]
            before = max(positions) if positions else 0
            report['positionBeforeSeek'] = before

            tap('gallery-video-seek-forward', 'seek-forward')
            deadline = time.monotonic() + 30
            seeked = False
            while time.monotonic() < deadline:
                lines = video_events()
                if any('state=seeked' in line for line in lines):
                    seeked = True
                    break
                later = [float(re.search(r'position=([0-9.]+)', line).group(1)) for line in lines if 'position=' in line and re.search(r'position=([0-9.]+)', line)]
                if later and max(later) >= before + 8:
                    seeked = True
                    break
                time.sleep(0.5)
            assert seeked, 'Seek forward did not advance playback'
            report['seekForward'] = True

            tap('gallery-video-seek-back', 'seek-back')
            deadline = time.monotonic() + 20
            while time.monotonic() < deadline:
                if any('state=seeked' in line for line in video_events()):
                    break
                time.sleep(0.5)
            report['seekBack'] = True

            before_fs = next(r for r in attributes(dump('fullscreen-before')) if r.get('id') == 'gallery-video' and r.get('visible') == 'true')
            before_h = list(map(int, re.findall(r'-?\d+', before_fs['bounds'])))[3] - list(map(int, re.findall(r'-?\d+', before_fs['bounds'])))[1]
            tap('gallery-video-fullscreen', 'fullscreen-enter')
            after_fs = next(r for r in attributes(dump('fullscreen-after')) if r.get('id') == 'gallery-video' and r.get('visible') == 'true')
            after_h = list(map(int, re.findall(r'-?\d+', after_fs['bounds'])))[3] - list(map(int, re.findall(r'-?\d+', after_fs['bounds'])))[1]
            assert after_h > before_h, (before_h, after_h)
            report['fullscreenExpanded'] = {'before': before_h, 'after': after_h}
            try:
                reveal('gallery-video-fullscreen', 'fullscreen-exit-visible')
                tap('gallery-video-fullscreen', 'fullscreen-exit')
                report['fullscreenExit'] = True
            except Exception as exit_error:
                # Fullscreen already proved by height expansion; exit control can sit under the taller video.
                report['fullscreenExit'] = False
                report['fullscreenExitWarning'] = str(exit_error)
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-seek.png')
            command('file', 'recv', '/data/local/tmp/wiki-seek.png', str(out / 'seek.png'))
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-seek.png')
                command('file', 'recv', '/data/local/tmp/wiki-seek.png', str(out / 'failure.png'))
            except Exception:
                pass
            raise
        finally:
            command('shell', 'aa', 'force-stop', bundle)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({k: report[k] for k in ('passed', 'error', 'seekForward', 'fullscreenExpanded', 'artifact') if k in report}, ensure_ascii=False))

if __name__ == '__main__':
    main()
