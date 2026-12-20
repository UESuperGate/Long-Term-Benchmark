"""Native smoke: More → Reading Challenge + Home feed settings (version-spread Round-8)."""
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
    parser.add_argument('--evidence-challenge', type=Path, required=True)
    parser.add_argument('--evidence-homefeed', type=Path, required=True)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    challenge_out = args.evidence_challenge.resolve()
    homefeed_out = args.evidence_homefeed.resolve()
    challenge_out.mkdir(parents=True, exist_ok=False)
    homefeed_out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    bindings = {
        'taskBindingsChanged': False,
        'agentResultStarted': False,
        'fullClientParity': False,
        'androidRef': 'r/50566-r-2026-02-04',
    }
    challenge_report = {
        'passed': False,
        'agentResult': False,
        'platform': 'harmony',
        'feature': 'reading-challenge-r50585',
        'serial': args.serial,
        'steps': [],
        'bindings': bindings,
    }
    homefeed_report = {
        'passed': False,
        'agentResult': False,
        'platform': 'harmony',
        'feature': 'home-feed-settings-r50590',
        'serial': args.serial,
        'steps': [],
        'bindings': bindings,
    }
    challenge_report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    homefeed_report['testSourceSha256'] = challenge_report['testSourceSha256']
    (challenge_out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    (homefeed_out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        source = args.project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
        receipt = (args.project.resolve() / '.benchmark-build-receipt.json').read_bytes()
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        assert any(item['sha256'] == digest for item in json.loads(receipt)['artifacts'])
        artifact = {'sha256': digest, 'bytes': source.stat().st_size}
        for out, report in ((challenge_out, challenge_report), (homefeed_out, homefeed_report)):
            shutil.copyfile(source, out / 'subject.hap')
            (out / 'build-receipt.json').write_bytes(receipt)
            report['artifact'] = artifact

    def command(*values, timeout=90):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(out: Path, name: str) -> str:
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

    def wait_for(out: Path, control: str, name: str, timeout: int = 100) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(out, name)
            if control in payload:
                return payload
            if 'onboarding-skip' in payload:
                tap_control(binary, args.serial, 'onboarding-skip', 'skip-onboarding', out / (name + '-skip.json'))
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)

    def tap(out: Path, report: dict, control: str, name: str) -> None:
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'))
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def reveal(out: Path, control: str, name: str) -> None:
        for attempt in range(20):
            rows = attributes(dump(out, name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            assert scrolls, 'No scroll for ' + control
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600')
        raise AssertionError('Could not reveal ' + control)

    lock_file = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_file.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            install = command('install', '-r', str(challenge_out / 'subject.hap'), timeout=180)
            challenge_report['install'] = install
            homefeed_report['install'] = install
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for(challenge_out, 'home-search', 'explore', timeout=120)
            tap(challenge_out, challenge_report, 'nav-more', 'nav-more')
            wait_for(challenge_out, 'reading-challenge', 'more-menu', timeout=60)
            reveal(challenge_out, 'reading-challenge', 'more-challenge-scroll')
            tap(challenge_out, challenge_report, 'reading-challenge', 'open-reading-challenge')
            wait_for(challenge_out, 'challenge-label', 'challenge-screen', timeout=60)
            challenge = dump(challenge_out, 'challenge-final')
            assert 'challenge-state' in challenge
            assert 'challenge-streak' in challenge
            assert 'challenge-widget' in challenge
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-reading-challenge.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-reading-challenge.png', str(challenge_out / 'reading-challenge.png'))
            challenge_report['passed'] = True
            challenge_report['claims'] = [
                'Reading Challenge screen opens from More with label/state/streak/widget controls',
            ]
            challenge_report['nonClaims'] = [
                'Not Android Glance / home-screen widget-host parity',
                'Did not exercise live Event Platform heartbeat transport',
                'Did not rebind task 01_reading_challenge; agent_result not started',
            ]

            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            wait_for(homefeed_out, 'home-feed-settings', 'more-return', timeout=30)
            # Mirror More dumps into homefeed evidence for standalone readability.
            shutil.copyfile(challenge_out / 'more-menu.json', homefeed_out / 'more-menu.json')
            reveal(homefeed_out, 'home-feed-settings', 'more-homefeed-scroll')
            tap(homefeed_out, homefeed_report, 'home-feed-settings', 'open-home-feed-settings')
            wait_for(homefeed_out, 'home-feed-preference', 'homefeed-screen', timeout=60)
            settings = dump(homefeed_out, 'homefeed-final')
            assert 'home-feed-tab' in settings
            assert 'home-feed-prefer-community' in settings
            assert 'home-feed-prefer-for-you' in settings
            assert 'home-feed-community' in settings
            assert 'home-feed-for-you' in settings
            command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-home-feed-settings.png')
            command('file', 'recv', '/data/local/tmp/wikipedia-home-feed-settings.png', str(homefeed_out / 'home-feed-settings.png'))
            homefeed_report['passed'] = True
            homefeed_report['claims'] = [
                'Home feed settings opens from More with preference/tab and module entry controls',
            ]
            homefeed_report['nonClaims'] = [
                'Not full Compose settings / Activity Tab parity',
                'Did not exercise empty-group dialog or feedPreferences sync on device',
                'Did not rebind tasks; agent_result not started',
            ]
        finally:
            for out, report, note in (
                (challenge_out, challenge_report, 'Native Reading Challenge smoke under arkts device lock.'),
                (homefeed_out, homefeed_report, 'Native Home feed settings smoke under arkts device lock.'),
            ):
                (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
                (out / 'device-lock.json').write_text(json.dumps({
                    'attempted': True,
                    'serial': args.serial,
                    'arktsDeviceLock': 'held',
                    'lockPath': str(lock_file),
                    'note': note,
                }, indent=2) + '\n', encoding='utf8')
    assert challenge_report['passed'] and homefeed_report['passed'], {
        'challenge': challenge_report,
        'homefeed': homefeed_report,
    }
    print(json.dumps({
        'passed': True,
        'challenge': str(challenge_out),
        'homefeed': str(homefeed_out),
        'artifact': artifact,
    }, indent=2))


if __name__ == '__main__':
    main()
