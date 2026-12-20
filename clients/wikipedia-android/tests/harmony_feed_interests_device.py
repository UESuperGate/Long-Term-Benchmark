"""Native smoke: More → Feed interests (r/50590 personalization) surface."""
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
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False,
        'agentResult': False,
        'platform': 'harmony',
        'feature': 'feed-interests-r50590',
        'serial': args.serial,
        'steps': [],
        'bindings': {
            'taskBindingsChanged': False,
            'agentResultStarted': False,
            'fullClientParity': False,
            'androidRef': 'r/50566-r-2026-02-04',
        },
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
        try:
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'explore', timeout=120)
            tap('nav-more', 'nav-more')
            wait_for('feed-interests', 'more-menu', timeout=60)
            reveal('feed-interests', 'more-scroll')
            tap('feed-interests', 'open-feed-interests')
            wait_for('interest-selected-count', 'interests-screen', timeout=60)
            payload = dump('interests-final')
            assert 'interest-topics-heading' in payload
            assert 'interest-deselect-all' in payload
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-feed-interests.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-feed-interests.png', str(out / 'feed-interests.png'))
            # Also open Home dual-tab surface from More.
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            wait_for('feed-interests', 'more-return', timeout=30)
            reveal('home-feed-surface', 'more-home-scroll')
            tap('home-feed-surface', 'open-home-surface')
            wait_for('home-surface-preference', 'home-surface', timeout=60)
            home = dump('home-surface-final')
            assert 'home-tab-community' in home or 'home-tab-for-you' in home
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-home-feed.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-home-feed.png', str(out / 'home-feed.png'))
            report['passed'] = True
            report['claims'] = [
                'Feed interests screen opens from More with selected-count and topics heading',
                'Home dual-tab surface opens from More with preference/tab controls',
            ]
            report['nonClaims'] = [
                'Not full Compose InterestSelectionScreen / HomeScreen parity',
                'Did not exercise live articletopic API or Room SQL',
                'Did not rebind tasks; agent_result not started',
            ]
        finally:
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
            (out / 'device-lock.json').write_text(json.dumps({
                'attempted': True,
                'serial': args.serial,
                'arktsDeviceLock': 'held',
                'lockPath': str(lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])),
                'note': 'Native feed-interests + home-surface smoke under arkts device lock.',
            }, indent=2) + '\n', encoding='utf8')
    assert report['passed'], report
    print(json.dumps({'passed': True, 'evidence': str(out), 'artifact': report['artifact']}, indent=2))


if __name__ == '__main__':
    main()
