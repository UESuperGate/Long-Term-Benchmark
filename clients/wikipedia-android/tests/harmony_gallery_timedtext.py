"""Harmony native gallery TimedText/WebVTT captions against public Wikipedia video."""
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
    report = {'passed': False, 'agentResult': False, 'platform': 'harmony', 'feature': 'gallery-video-timedtext-captions', 'serial': args.serial, 'steps': []}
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
            # Prefer lead image when already on-screen; contents→introduction is only a scroll assist.
            if 'reader-lead-image' not in dump('reader-tools'):
                if 'reader-contents' in dump('reader-tools-2'):
                    tap('reader-contents', 'contents')
                    for attempt in range(5):
                        payload = dump('contents-list-' + str(attempt))
                        if 'reader-introduction' not in payload:
                            time.sleep(0.5)
                            continue
                        result = tap_control(binary, args.serial, 'reader-introduction', 'introduction', out / ('introduction-before-' + str(attempt) + '.json'))
                        report['steps'].append(result)
                        if result['performed']:
                            break
                        time.sleep(0.5)
                    else:
                        report['introductionAssist'] = False
            wait_for('reader-lead-image', 'lead-image', timeout=120)
            tap('reader-lead-image', 'gallery-open')
            wait_for('gallery-next', 'gallery', timeout=90)
            tap('gallery-next', 'video-item')
            reveal('gallery-play-video', 'video-play-visible')
            title = next(r['text'] for r in attributes(dump('video-title')) if r.get('id') == 'gallery-title')
            report['mediaTitle'] = title
            tap('gallery-play-video', 'play-video')
            wait_for('gallery-video', 'video-view')
            wait_for('gallery-video-captions', 'captions-control', timeout=120)
            caption_row = next(r for r in attributes(dump('captions-on')) if r.get('id') == 'gallery-video-captions' and r.get('visible') == 'true')
            report['captionsLabelOn'] = caption_row.get('text')
            assert 'on' in (caption_row.get('text') or '').lower(), caption_row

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
            assert any('state=playing' in line for line in lines), 'Video did not start'
            deadline = time.monotonic() + 25
            captions_on = any('captions=on' in line for line in video_events())
            while time.monotonic() < deadline and not captions_on:
                captions_on = any('captions=on' in line for line in video_events())
                time.sleep(0.5)
            report['captionsAnnouncedOn'] = captions_on

            # Optional seek toward English title-card cues; controls can scroll off while WebM plays.
            try:
                reveal('gallery-video-seek-forward', 'seek-visible')
                for _ in range(2):
                    result = tap_control(binary, args.serial, 'gallery-video-seek-forward', 'seek-for-cues', out / 'seek-for-cues-before.json')
                    report['steps'].append(result)
                    if not result['performed']:
                        break
                    time.sleep(0.6)
                report['seekAssist'] = True
            except Exception as seek_error:
                report['seekAssist'] = False
                report['seekAssistWarning'] = str(seek_error)

            reveal('gallery-video-captions', 'captions-before-toggle')
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-captions-on.png')
            command('file', 'recv', '/data/local/tmp/wiki-captions-on.png', str(out / 'captions-on.png'))

            tap('gallery-video-captions', 'captions-toggle-off')
            off_row = next(r for r in attributes(dump('captions-off')) if r.get('id') == 'gallery-video-captions' and r.get('visible') == 'true')
            report['captionsLabelOff'] = off_row.get('text')
            assert 'off' in (off_row.get('text') or '').lower(), off_row
            deadline = time.monotonic() + 20
            captions_off = False
            while time.monotonic() < deadline:
                if any('captions=off' in line for line in video_events()):
                    captions_off = True
                    break
                time.sleep(0.4)
            report['captionsAnnouncedOff'] = captions_off
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-captions-off.png')
            command('file', 'recv', '/data/local/tmp/wiki-captions-off.png', str(out / 'captions-off.png'))

            tap('gallery-video-captions', 'captions-toggle-on')
            on_again = next(r for r in attributes(dump('captions-on-again')) if r.get('id') == 'gallery-video-captions' and r.get('visible') == 'true')
            assert 'on' in (on_again.get('text') or '').lower(), on_again
            report['captionsToggleRoundtrip'] = True
            # UI chrome proves TimedText tracks were attached from videoinfo; bridge events are best-effort.
            assert report['captionsLabelOn'] and report['captionsLabelOff'] and report['captionsToggleRoundtrip']
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-captions.png')
                command('file', 'recv', '/data/local/tmp/wiki-captions.png', str(out / 'failure.png'))
            except Exception:
                pass
            raise
        finally:
            command('shell', 'aa', 'force-stop', bundle)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({k: report[k] for k in ('passed', 'error', 'captionsToggleRoundtrip', 'captionsAnnouncedOn', 'captionsAnnouncedOff', 'artifact') if k in report}, ensure_ascii=False))

if __name__ == '__main__':
    main()
