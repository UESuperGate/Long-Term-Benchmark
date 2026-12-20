"""Android baseline TimedText counterpart probe for Harmony gallery captions PASS.

Pinned r/50566 gallery VideoView does not request viprop=timedtext and has no captions chrome.
This records an honest FAIL / baseline gap rather than fabricating caption-toggle parity.
"""
from __future__ import annotations
import argparse, hashlib, json, os, re, shlex, subprocess, sys, time, xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Big Buck Bunny')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    report = {
        'passed': False,
        'agentResult': False,
        'platform': 'android',
        'feature': 'gallery-video-timedtext-captions',
        'kind': 'honest-baseline-gap',
        'serial': args.serial,
        'steps': [],
        'counterpartOf': 'harmony-gallery-timedtext-v3',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    service = ROOT / '_sources/wikipedia-baseline-50566/app/src/main/java/org/wikipedia/dataclient/Service.kt'
    service_text = service.read_text(encoding='utf8')
    viprop = re.search(r'getVideoInfo[\s\S]*?viprop=([^"\']+)', service_text)
    report['baselineVideoInfoViprop'] = viprop.group(1) if viprop else None
    report['baselineRequestsTimedText'] = bool(viprop and 'timedtext' in viprop.group(1))
    fragment = ROOT / '_sources/wikipedia-baseline-50566/app/src/main/java/org/wikipedia/gallery/GalleryItemFragment.kt'
    fragment_text = fragment.read_text(encoding='utf8')
    report['baselinePlayer'] = {
        'usesVideoView': 'VideoView' in fragment_text or 'videoView' in fragment_text,
        'usesMediaController': 'MediaController' in fragment_text,
        'mentionsTimedText': 'timedtext' in fragment_text.lower() or 'subtitle' in fragment_text.lower(),
        'mentionsWebVTT': 'webvtt' in fragment_text.lower() or 'vtt' in fragment_text.lower(),
    }
    (out / 'baseline-videoinfo-source.txt').write_text(
        '\n'.join([
            'Service.kt getVideoInfo viprop=' + str(report['baselineVideoInfoViprop']),
            'GalleryItemFragment timedtext/subtitle/webvtt mentions=' + json.dumps(report['baselinePlayer']),
        ]),
        encoding='utf8',
    )

    # Public Commons still exposes TimedText for the same video Harmony exercised.
    media_title = 'File:Big_Buck_Bunny_4K.webm'
    api = (
        'https://commons.wikimedia.org/w/api.php?action=query&format=json&formatversion=2'
        '&titles=' + quote(media_title) +
        '&prop=videoinfo&viprop=url|mime|derivatives|timedtext&viurlwidth=640'
    )
    with urlopen(Request(api, headers={'User-Agent': 'LTB-android-timedtext-gap/1.0'}), timeout=60) as reply:
        commons = json.loads(reply.read().decode('utf8'))
    (out / 'commons-videoinfo-timedtext.json').write_text(json.dumps(commons, indent=2)[:200000], encoding='utf8')
    pages = commons.get('query', {}).get('pages', [])
    tracks = ((pages[0].get('videoinfo') or [{}])[0].get('timedtext') or []) if pages else []
    report['commonsTimedTextAvailable'] = len(tracks) > 0
    report['commonsTimedTextCount'] = len(tracks)
    report['mediaTitle'] = media_title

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

    def dump(name: str):
        remote = '/data/local/tmp/wikipedia-timedtext-' + str(os.getpid()) + '.xml'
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
        return [node for node in tree.iter('node') if node.get(field) == value and node.get('enabled') == 'true']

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
            'name': name, 'id': node.get('resource-id'), 'text': node.get('text'),
            'bounds': node.get('bounds'), 'realUi': True,
        })
        time.sleep(0.7)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        assert len(found) == 1, (value, len(found))
        tap_node(found[0], name)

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
            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'launch.txt').write_text(launch, encoding='utf8')
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True}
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
                if matches(tree, package + ':id/view_page_header_image') or matches(tree, package + ':id/page_web_view'):
                    break
                time.sleep(1)
            # Open lead image gallery when present.
            if matches(dump('reader'), package + ':id/view_page_header_image'):
                tap(package + ':id/view_page_header_image', 'gallery-open')
            tree = dump('gallery')
            caption_ids = [
                package + ':id/gallery_video_captions',
                package + ':id/captions',
                package + ':id/subtitle',
                package + ':id/cc',
            ]
            found_controls = {
                control: bool(matches(tree, control)) for control in caption_ids
            }
            # Also search text labels.
            texts = [node.get('text') or '' for node in tree.iter('node')]
            report['captionsChromeIds'] = found_controls
            report['captionsTextHits'] = [text for text in texts if re.search(r'caption|subtitle|timed ?text|cc\b', text, re.I)]
            report['hasCaptionsToggleChrome'] = any(found_controls.values()) or bool(report['captionsTextHits'])
            command('shell', 'screencap', '-p', '/sdcard/wikipedia-timedtext.png')
            command('pull', '/sdcard/wikipedia-timedtext.png', str(out / 'gallery.png'))
            report['error'] = (
                'Pinned Android r/50566 gallery VideoView baseline does not request viprop=timedtext '
                'and exposes no captions toggle chrome; Commons TimedText exists for the fixture video '
                'but cannot be toggled as in harmony-gallery-timedtext-v3 without changing the frozen baseline APK.'
            )
            assert report['baselineRequestsTimedText'] is False
            assert report['hasCaptionsToggleChrome'] is False
            assert report['commonsTimedTextAvailable'] is True
            # Keep passed=false: this is the honest counterpart outcome for the locked baseline.
            report['passed'] = False
            report['honestGapConfirmed'] = True
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            command('shell', 'am', 'force-stop', package)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'honestGapConfirmed', 'baselineRequestsTimedText', 'hasCaptionsToggleChrome',
            'commonsTimedTextAvailable', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
