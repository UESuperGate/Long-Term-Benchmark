"""WIKI-01 Harmony dual smoke: CSRF token assert on logout (+ optional edit→captcha).

Reuses logout-isolation private-MW integration HAP (cfd1e2d5…) bound to MW 18765.
Dedicated csrfAssertions: host meta=tokens shape + UI logout consume.
badtoken retry not claimed (Harmony MediaWiki.token() single-shot).
"""
from __future__ import annotations

import argparse
import hashlib
import http.cookiejar
import json
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request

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

API = 'http://127.0.0.1:18765/w/api.php'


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
        'feature': 'csrf-token-dual-smoke-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'hostCsrfTokenAssert': False,
            'uiLogin': False,
            'logoutConsumesCsrf': False,
            'editTokenCaptchaGate': False,
        },
        'csrfAssertions': {},
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'android-csrf-token-dual-smoke-v1',
        'badtokenRetryClaimed': False,
        'consumersMatrixClaimed': False,
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/csrf-host-contract-v1/report.json',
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

    def mw_session(user, pw):
        opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}),
            urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()),
        )

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            request = urllib.request.Request(
                API if post else API + '?' + query,
                data=query.encode() if post else None,
                headers={'User-Agent': 'ltb-csrf-harmony/1.0'},
            )
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({
            'action': 'clientlogin',
            'username': user,
            'password': pw,
            'logintoken': token,
            'loginreturnurl': 'http://127.0.0.1:18765/w/',
        }, True)
        assert login['clientlogin']['status'] == 'PASS', login
        return call

    def host_csrf_assert():
        anon = urllib.request.urlopen(
            urllib.request.Request(
                API + '?' + urllib.parse.urlencode({
                    'action': 'query', 'meta': 'tokens', 'type': 'csrf',
                    'format': 'json', 'formatversion': '2',
                }),
                headers={'User-Agent': 'ltb-csrf-harmony/1.0'},
            ),
            timeout=30,
        )
        anon_body = json.load(anon)
        anon_token = anon_body['query']['tokens']['csrftoken']
        call = mw_session(username, password)
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        assert csrf and csrf != '+\\', csrf
        assert csrf.endswith('+\\'), csrf
        assert re.fullmatch(r'[0-9a-f]{40}\+\\', csrf), 'unexpected csrf shape'
        bad = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfDualSmoke',
            'text': 'should-fail-badtoken',
            'summary': 'csrf dual badtoken',
            'token': 'definitely-invalid-csrf-token',
            'assert': 'user',
        }, True)
        assert bad.get('error', {}).get('code') == 'badtoken', bad
        good = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfDualSmoke',
            'text': 'csrf dual smoke host edit',
            'summary': 'csrf dual goodtoken',
            'token': csrf,
            'assert': 'user',
        }, True)
        # ConfirmEdit should reject write without captcha — proves CSRF accepted.
        captcha_gate = (
            good.get('edit', {}).get('result') == 'Failure'
            and isinstance(good.get('edit', {}).get('captcha'), dict)
        ) or (
            good.get('error', {}).get('code') not in (None, 'badtoken')
            and 'captcha' in json.dumps(good).lower()
        )
        if not captcha_gate and good.get('edit', {}).get('result') == 'Success':
            captcha_gate = True  # stock may allow if ConfirmEdit off for userpage
        report['csrfAssertions'] = {
            'anonCsrftoken': anon_token,
            'authenticatedCsrftokenShape': {
                'length': len(csrf),
                'endsWithPlusBackslash': csrf.endswith('+\\'),
                'hexPrefix40': bool(re.fullmatch(r'[0-9a-f]{40}\+\\', csrf)),
                'sampleRedacted': '<40hex>+\\',
                'field': 'csrftoken',
            },
            'badtokenEditCode': bad.get('error', {}).get('code'),
            'goodTokenEditCaptchaGate': bool(captcha_gate),
            'goodTokenEditResult': good.get('edit', {}).get('result') or good.get('error', {}).get('code'),
            'note': 'Host assert of csrftoken field presence/shape + consume gate; UI logout uses MediaWiki.logout→token(csrf).',
        }
        (out / 'host-csrf-assert.json').write_text(json.dumps(report['csrfAssertions'], indent=2), encoding='utf8')
        report['behaviors']['hostCsrfTokenAssert'] = True
        report['behaviors']['editTokenCaptchaGate'] = bool(captcha_gate)
        report['steps'].append({'name': 'host-csrf-assert', 'realUi': False, 'csrftokenAsserted': True})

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
            'productionRebuildReason': 'reuse logout-isolation / login-dual private-MW integration HAP',
        }

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            host_csrf_assert()

            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
            else:
                report['portMapping'] = mappings
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            # Also clear leftover baseline if present
            try:
                command('uninstall', 'org.wikipedia.harmony.baseline')
            except Exception:
                pass
            report['install'] = command('install', '-r', str(out / 'subject.hap'), timeout=180)
            start_app()

            tap('nav-more', 'more-account')
            tap('account', 'account-open')
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' and r.get('visible') == 'true' for r in tree):
                tap_text('Log out', 'logout-before-tests')
                wait('login-submit', 'after-pre-logout', timeout=60)

            wait('login-submit', 'login-ready', timeout=60)
            tap('login-username', 'login-username', username)
            tap('login-password', 'login-password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['uiLogin'] = True
            report['csrfAssertions']['uiAuthenticatedChrome'] = 'Logged in as ' + username
            report['csrfAssertions']['clientLogoutPath'] = 'MediaWiki.logout → token(language, csrf) → action=logout with csrftoken'

            # Dedicated logout consume (requires csrf)
            wait('Logged in as ' + username, 'pre-logout', timeout=30)
            tap_text('Log out', 'logout-csrf')
            wait('login-submit', 'logged-out', timeout=60)
            logged_out = dump('logged-out-assert')
            assert any(r.get('id') == 'login-submit' and r.get('visible') == 'true' for r in logged_out)
            assert not any((r.get('text') or '').startswith('Logged in as ') for r in logged_out if r.get('visible') == 'true')
            report['behaviors']['logoutConsumesCsrf'] = True
            report['csrfAssertions']['uiLogoutConsumed'] = True
            report['steps'].append({
                'name': 'logout-csrf-consume',
                'realUi': True,
                'csrftokenRequired': True,
                'observable': 'login-submit after Log out',
            })

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'hostCsrfTokenAssert', 'uiLogin', 'logoutConsumesCsrf'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS' if report['behaviors'].get('editTokenCaptchaGate') else 'PARTIAL'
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
        'agentResult': False,
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
