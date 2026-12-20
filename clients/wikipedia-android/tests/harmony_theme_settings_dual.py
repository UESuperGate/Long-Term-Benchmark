"""WIKI-01 batch C: first_version theme / font / text-size / reading-focus (Harmony).

Rebinds gated HAP on hdc primary. Does not claim system-theme transitions or full a11y matrix.
"""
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
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--article', default='Worcestershire')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    project = args.project.resolve()
    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'theme-settings-font-textsize-focus-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'passed': False,
    }
    test_source = Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(test_source)
    report['testSourceSha256'] = hashlib.sha256(test_source).hexdigest()

    source_hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    hap = out / 'subject.hap'
    receipt_path = project / '.benchmark-build-receipt.json'
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        shutil.copyfile(source_hap, hap)
        receipt = receipt_path.read_bytes()
        artifact_hash = hashlib.sha256(hap.read_bytes()).hexdigest()
        assert any(item['sha256'] == artifact_hash for item in json.loads(receipt)['artifacts'])
        report['artifact'] = {
            'sha256': artifact_hash,
            'bytes': hap.stat().st_size,
            'kind': 'production-gated-first_version',
        }
        (out / 'build-receipt.json').write_bytes(receipt)
        restore = out / 'restore.hap'
        shutil.copyfile(source_hap, restore)

    helper = (ROOT / 'scripts/ltb_arkts_ui.py').read_bytes()
    (out / 'ui-helper.py').write_bytes(helper)
    report['uiHelperSha256'] = hashlib.sha256(helper).hexdigest()

    def command(*values, timeout=45):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        for attempt in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                break
            (out / (name + '-dump-warning-' + str(attempt) + '.txt')).write_text(response, encoding='utf8')
            time.sleep(1)
        if not remote:
            raise RuntimeError('UI hierarchy unavailable after five attempts')
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload

    def tap(control, name, text=None):
        result = tap_control(
            binary, args.serial, control, name, out / (name + '-before.json'),
            action_type='inputText' if text is not None else 'click',
            text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None,
        )
        report['steps'].append(result)
        if not result['performed']:
            raise AssertionError(f'Visible control {control} was not operated: {result}')
        time.sleep(0.4)

    def wait_for(control, name, timeout=50):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            if 'error-message' in payload:
                raise AssertionError('Application reported an error; see ' + name)
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + control)

    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def reveal(control, name):
        for attempt in range(18):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                bounds = list(map(int, re.findall(r'-?\d+', matches[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[3] > bounds[1] and bounds[2] > bounds[0]:
                    return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            assert scrolls, 'No visible scroll container for ' + control
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
            target = next((row for row in rows if row.get('id') == control), None)
            target_bounds = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '')))) if target else []
            upward = not (len(target_bounds) == 4 and target_bounds[1] < y1) if target else attempt < 9
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 12), str(y2 - 120 if upward else y1 + 120),
                str(x1 + 12), str(y1 + 120 if upward else y2 - 120), '600',
            )
        raise AssertionError('Could not reveal ' + control)

    def click_visible(value, name):
        payload = dump(name + '-before')
        rows = [r for r in attributes(payload) if r.get('text') == value and r.get('visible') == 'true']
        if len(rows) > 1:
            rows = [r for r in rows if r.get('type') == 'Option']
        assert len(rows) == 1, (value, len(rows))
        r = rows[0]
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'step': name, 'text': value, 'bounds': r['bounds'], 'realUi': True})
        time.sleep(1)

    def read_settings():
        remote = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/library.json'
        return json.loads(command('shell', 'cat', remote))['settings']

    def label_scale(name):
        rows = attributes(dump(name))
        labels = [r for r in rows if r.get('id') == 'settings-text-size-label' and r.get('visible') == 'true']
        assert labels, 'text-size label missing'
        match = re.search(r'(\d+)%', labels[0].get('text') or '')
        assert match, labels[0]
        return int(match.group(1))

    def verify_reader(name):
        pid = command('shell', 'pidof', bundle).strip().split()[0]
        deadline = time.monotonic() + 50
        completed = []
        while time.monotonic() < deadline:
            log = command('shell', 'hilog', '-x')
            completed = [
                line for line in log.splitlines()
                if re.search(r'\s' + re.escape(pid) + r'\s', line)
                and 'OnPageEnd httpStatusCode:200 url:data:text/html' in line
            ]
            if completed:
                break
            time.sleep(1)
        assert completed, 'Native Web engine did not complete the article document'
        report['nativeWebCompletion'] = [line.split('url:')[0].strip() for line in completed]
        dump(name + '-rendered')
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-theme-dual.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-theme-dual.png', str(out / (name + '.png')))
        assert (out / (name + '.png')).is_file()

    def open_settings(tag):
        tap('nav-more', 'more-' + tag)
        tap('settings', 'settings-' + tag)

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            report['install'] = command('install', '-r', str(hap))
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home')

            open_settings('apply')
            reveal('settings-theme', 'theme-visible')
            tap('settings-theme', 'theme-select')
            click_visible('Black', 'theme-option-black')
            reveal('settings-font', 'font-visible')
            tap('settings-font', 'font-select')
            click_visible('Serif', 'font-option-serif')
            reveal('settings-text-size-increase', 'text-size-visible')
            before_scale = label_scale('text-size-before')
            for i in range(2):
                tap('settings-text-size-increase', 'text-size-bump-' + str(i))
            after_scale = label_scale('text-size-after')
            assert after_scale == before_scale + 20, (before_scale, after_scale)
            reveal('settings-reading-focus', 'focus-visible')
            tap('settings-reading-focus', 'focus-toggle-on')
            reveal('save-settings', 'save-visible')
            tap('save-settings', 'save-settings')
            wait_for('Settings saved', 'saved-notice')
            applied = read_settings()
            (out / 'settings-applied.json').write_text(json.dumps(applied, indent=2), encoding='utf8')
            assert applied.get('theme') == 'black', applied
            assert applied.get('fontFamily') == 'serif', applied
            assert int(applied.get('textScale', 0)) == after_scale, applied
            assert applied.get('readingFocus') is True, applied
            report['settingsApplied'] = applied
            report['textScaleBefore'] = before_scale
            report['textScaleAfter'] = after_scale

            command('shell', 'aa', 'force-stop', bundle)
            entry = 'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U', entry)
            wait_for('article-web', 'reader-cold', timeout=100)
            cold = read_settings()
            (out / 'settings-cold.json').write_text(json.dumps(cold, indent=2), encoding='utf8')
            assert cold.get('theme') == 'black' and cold.get('fontFamily') == 'serif'
            assert int(cold.get('textScale', 0)) == after_scale and cold.get('readingFocus') is True
            report['settingsCold'] = cold
            tap('reader-contents', 'contents-cold')
            tap('reader-introduction', 'introduction-cold')
            verify_reader('appearance-black-cold')

            rows = attributes(dump('reader-focus-ready'))
            web = next(r for r in rows if r.get('id') == 'article-web')
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', web['bounds']))
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 30), str(y2 - 150), str(x1 + 30), str(y1 + 150), '600',
            )
            time.sleep(1)
            hidden = attributes(dump('focus-hidden'))
            assert not any(r.get('id') == 'nav-more' and r.get('visible') == 'true' for r in hidden)
            report['readingFocusHidesChrome'] = True
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str(x1 + 30), str(y1 + 150), str(x1 + 30), str(y2 - 150), '600',
            )
            time.sleep(1)
            wait_for('nav-more', 'focus-restored')

            # Restore light / sans / previous scale / focus off.
            open_settings('restore')
            reveal('settings-theme', 'theme-visible-restore')
            tap('settings-theme', 'theme-select-restore')
            click_visible('Light', 'theme-option-light')
            reveal('settings-font', 'font-visible-restore')
            tap('settings-font', 'font-select-restore')
            click_visible('Sans serif', 'font-option-sans')
            reveal('settings-text-size-decrease', 'text-size-restore-visible')
            for i in range(2):
                tap('settings-text-size-decrease', 'text-size-decrease-' + str(i))
            restore_scale = label_scale('text-size-restored-label')
            assert restore_scale == before_scale, (restore_scale, before_scale)
            reveal('settings-reading-focus', 'focus-restore-visible')
            tap('settings-reading-focus', 'focus-toggle-off')
            reveal('save-settings', 'save-restore-visible')
            tap('save-settings', 'save-restore')
            wait_for('Settings saved', 'saved-restore')
            restored = read_settings()
            (out / 'settings-restored.json').write_text(json.dumps(restored, indent=2), encoding='utf8')
            assert restored.get('theme') == 'light', restored
            assert restored.get('fontFamily') == 'sans-serif', restored
            assert int(restored.get('textScale', 0)) == before_scale, restored
            assert restored.get('readingFocus') is not True, restored
            report['settingsRestored'] = restored

            report.update(
                passed=True,
                themeFontTextSizeFocusPersisted=True,
                systemConfigurationChangeVerified=False,
                fullAccessibilityMatrix=False,
                readingListsSyncClaimed=False,
                wikibaseClaimed=False,
            )
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            command('shell', 'aa', 'force-stop', bundle)
            try:
                command('install', '-r', str(restore))
                report['productionPackageRestored'] = True
            finally:
                (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps(report, ensure_ascii=False))


if __name__ == '__main__':
    main()
