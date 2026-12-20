"""WIKI-01 Harmony dual: login reject/success/cold-auth on private MW.

Reuses first_version ProductProfile integration HAP bound to http://127.0.0.1:18765
(logout-isolation tree). Behaviors: wrong-password visible error; success →
Logged in as …; cold start still authenticated. Optional empty-username + logout/relogin.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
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
    parser.add_argument('--project', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.logout')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    redactions = [password]

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'login-reject-success-cold-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'wrongPasswordReject': False,
            'loginSuccessAccountChrome': False,
            'coldStartStillAuthenticated': False,
            'emptyUsernameReject': False,
            'logoutThenRelogin': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'android-login-dual-v1',
    }

    def safe(text: str) -> str:
        for secret in redactions:
            text = text.replace(secret, '[redacted]')
        return text

    def command(*values, timeout=90):
        argv = [binary, '-t', args.serial, *values] if values[0] != 'shell' else [binary, '-t', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def rows(node):
        yield node.get('attributes', {})
        for child in node.get('children', []):
            yield from rows(child)

    def dump(name):
        remote = None
        for _ in range(8):
            result = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', result)
            if remote:
                break
            time.sleep(1)
        assert remote, 'No UI hierarchy'
        raw = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(safe(raw), encoding='utf8')
        return list(rows(json.loads(raw)))

    def dismiss_system(tree=None):
        tree = tree if tree is not None else dump('system-overlay')
        for text in ('同意', 'Allow', '允许', 'OK', '确定'):
            hit = next((r for r in tree if r.get('text') == text and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(0.8)
                return True
        return False

    def wait(control, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if dismiss_system(tree):
                continue
            found = [r for r in tree if (r.get('id') == control or r.get('text') == control) and r.get('visible') == 'true']
            if found:
                bounds = list(map(int, re.findall(r'-?\d+', found[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[2] > bounds[0] and bounds[3] > bounds[1]:
                    return found
            target = next((r for r in tree if r.get('id') == control or r.get('text') == control), None)
            scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if target and scroll:
                sb = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '') or target.get('bounds', ''))))
                if len(sb) == 4 and len(original) == 4:
                    x1, y1, x2, y2 = sb
                    up = original[1] >= y1
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 120 if up else y1 + 120),
                        str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600',
                    )
            elif scroll and not target:
                sb = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                if len(sb) == 4:
                    x1, y1, x2, y2 = sb
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 160), str(x1 + 12), str(y1 + 160), '600',
                    )
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
                hit = next(r for r in tree if r.get('id') == 'onboarding-skip' and r.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(0.5)
                continue
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + control)

    def tap(control, name, text=None):
        found = wait(control, name + '-before')
        assert len(found) >= 1, (control, len(found))
        r = found[0]
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
        assert x2 > x1 and y2 > y1
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        if text is not None:
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2072', '2017')
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2055')
            command('shell', 'uitest', 'uiInput', 'text', text)
            time.sleep(0.5)
            for item in dump(name + '-keyboard'):
                if item.get('type') == 'Scroll':
                    bounds = list(map(int, re.findall(r'-?\d+', item.get('bounds', ''))))
                    original = list(map(int, re.findall(r'-?\d+', item.get('origBounds', ''))))
                    if len(bounds) == 4 and len(original) == 4 and original[3] - bounds[3] > 300:
                        command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                        time.sleep(1.2)
                        stay = dump(name + '-after-ime')
                        if not any(
                            (row.get('id') or '').startswith('login-') and row.get('visible') == 'true'
                            for row in stay
                        ):
                            raise AssertionError('IME dismiss navigated away from Account login')
                        break
            time.sleep(0.4)
        report['steps'].append({'name': name, 'id': control, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
        time.sleep(0.5)

    def tap_text(text, name):
        tap(text, name)

    def start_app():
        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(1)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        wait('home-search', 'home', timeout=90)

    def open_account():
        tap('nav-more', 'more-account')
        tap('account', 'account-open')

    def error_text(tree):
        hit = next((r for r in tree if r.get('id') == 'error-message' and r.get('visible') == 'true'), None)
        return (hit.get('text') or '').strip() if hit else ''

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
        shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
        digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
        assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))['artifacts'])
        prod = hashlib.sha256(
            (ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap').read_bytes()
        ).hexdigest()
        report['artifact'] = {
            'sha256': digest,
            'bytes': (out / 'subject.hap').stat().st_size,
            'kind': 'first_version-private-mw-integration',
            'productionBaselineSha256': prod,
            'productionBaselineSha256Prefix': prod[:12],
            'productionRebuildReason': 'reuse logout-isolation integration HAP (private MW bind only)',
        }

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
            else:
                report['portMapping'] = mappings
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(out / 'subject.hap'), timeout=180)
            start_app()

            open_account()
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' and r.get('visible') == 'true' for r in tree):
                tap_text('Log out', 'logout-before-tests')
                wait('login-submit', 'after-logout', timeout=60)

            # --- Optional empty username ---
            wait('login-submit', 'login-ready', timeout=60)
            tap('login-password', 'empty-user-password', 'x')
            tap('login-submit', 'empty-username-submit')
            wait('error-message', 'empty-username-error', timeout=30)
            empty_err = error_text(dump('empty-username'))
            assert empty_err, 'Empty username produced no error-message'
            assert not any((r.get('text') or '').startswith('Logged in as ') for r in dump('empty-still-anon') if r.get('visible') == 'true')
            report['behaviors']['emptyUsernameReject'] = True
            report['emptyUsernameError'] = empty_err
            report['steps'].append({'name': 'empty-username-error', 'text': empty_err, 'realUi': True})

            # --- Wrong password ---
            tap('login-username', 'wrong-username', username)
            tap('login-password', 'wrong-password', 'definitely-wrong-password-xyz')
            tap('login-submit', 'wrong-submit')
            wait('error-message', 'wrong-password-error', timeout=60)
            wrong_err = error_text(dump('wrong-password'))
            assert wrong_err, 'Wrong password produced no error-message'
            assert not any((r.get('text') or '').startswith('Logged in as ') for r in dump('wrong-still-anon') if r.get('visible') == 'true')
            report['behaviors']['wrongPasswordReject'] = True
            report['wrongPasswordError'] = wrong_err
            report['steps'].append({'name': 'wrong-password-error', 'text': wrong_err, 'realUi': True})

            # --- Success login ---
            tap('login-password', 'good-password', password)
            tap('login-submit', 'good-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['loginSuccessAccountChrome'] = True

            # --- Cold start still authenticated ---
            start_app()
            open_account()
            wait('Logged in as ' + username, 'cold-authenticated', timeout=60)
            report['behaviors']['coldStartStillAuthenticated'] = True

            # --- Optional logout then re-login ---
            try:
                wait('Logged in as ' + username, 'pre-logout', timeout=30)
                tap_text('Log out', 'logout')
                wait('login-submit', 'logged-out', timeout=60)
                tap('login-username', 'relogin-username', username)
                tap('login-password', 'relogin-password', password)
                tap('login-submit', 'relogin-submit')
                wait('Logged in as ' + username, 'relogin-authenticated', timeout=90)
                report['behaviors']['logoutThenRelogin'] = True
            except Exception as optional_error:
                report['logoutReloginWarning'] = safe(str(optional_error))
                try:
                    dump('relogin-failure')
                except Exception:
                    pass

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'wrongPasswordReject', 'loginSuccessAccountChrome', 'coldStartStillAuthenticated'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                command('uninstall', bundle)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = safe(str(cleanup_error))
            baseline = ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
            if baseline.is_file():
                try:
                    command('install', '-r', str(baseline), timeout=180)
                    report['productionPackageRestored'] = True
                except Exception as restore_error:
                    report['productionRestoreWarning'] = safe(str(restore_error))
            subject = out / 'subject.hap'
            if subject.is_file():
                subject.unlink()
                report['subjectHapDeleted'] = True

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'subjectHapDeleted': report.get('subjectHapDeleted'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
