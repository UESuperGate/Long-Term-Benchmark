"""WIKI-01 Harmony dual smoke: dataclient cookie jar + REST/mobile-html.

Reuses logout-isolation private-MW integration HAP (cfd1e2d5…) bound to MW 18765.
1) Login → authenticated account chrome (cookie jar / action API path visible)
2) Open Main Page → article-web (REST/mobile-html load if reachable)

Honest PARTIAL OK. Does NOT invent dual_pass for interceptor / service-matrix.
HARD CLEANUP: install from source HAP path; never leave subject.hap in evidence.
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

EXPECTED_HAP_PREFIX = 'cfd1e2d5c889'
HOST_REST = 'http://127.0.0.1:18765/api/rest_v1/page/mobile-html/Main_Page'
ARTICLE = 'Main Page'


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        '--project',
        type=pathlib.Path,
        default=ROOT / '_sources/wikipedia-harmony-logout-isolation-20261214163218',
    )
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.logout')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    assert hap.is_file(), hap
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_HAP_PREFIX), digest
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    redactions = [password]

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'dataclient-cookie-rest-dual-smoke-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'hostRestReachable': False,
            'cookieAuthVisible': False,
            'restMobileHtmlArticleLoad': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'articleTitle': ARTICLE,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'android-dataclient-cookie-rest-dual-smoke-v1',
        'inventedInterceptorDualPass': False,
        'inventedServiceMatrixDualPass': False,
        'subjectHapCopiedToEvidence': False,
        'hostContractRefs': [
            'audits/wikipedia_full_migration_20261210/dataclient-action-api-host-contract-v1/report.json',
            'audits/wikipedia_full_migration_20261210/dataclient-rest-mobile-html-host-v1/report.json',
        ],
        'terminalBookkeepingRef': 'audits/wikipedia_full_migration_20261210/dataclient-terminal-bookkeeping-20261214/report.json',
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')
    shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
    prod = hashlib.sha256(
        (ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap').read_bytes()
    ).hexdigest()
    report['artifact'] = {
        'sha256': digest,
        'bytes': hap.stat().st_size,
        'kind': 'first_version-private-mw-integration',
        'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
        'productionBaselineSha256': prod,
        'productionBaselineSha256Prefix': prod[:12],
        'productionRebuildReason': 'reuse logout-isolation private-MW integration HAP (cfd1e2d5…)',
        'reuseMatchedExpected': digest.startswith(EXPECTED_HAP_PREFIX),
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

    def open_account():
        tap('nav-more', 'more-account')
        tap('account', 'account-open')

    def open_article(title: str):
        tap('nav-search', 'article-search-tab')
        tap('search-input', 'article-search-query', title)
        expected_id = 'article-en-' + title
        opened = False
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline and not opened:
            tree = dump('article-search-results')
            for row in tree:
                rid = row.get('id') or ''
                if row.get('visible') != 'true':
                    continue
                if rid == expected_id or (rid.startswith('article-') and title.replace(' ', '_') in rid) or (rid.startswith('article-') and title in rid):
                    tap(rid, 'open-article')
                    opened = True
                    break
            if not opened:
                time.sleep(1)
        assert opened, 'Article not in search results: ' + title
        wait('article-web', 'article-reader', timeout=120)

    def host_rest_probe():
        request = urllib.request.Request(HOST_REST, headers={'User-Agent': 'ltb-dataclient-cookie-rest-harmony/1.0'})
        with urllib.request.urlopen(request, timeout=60) as response:
            body = response.read()
            ctype = response.headers.get('Content-Type', '')
            status = response.status
        markers = {
            'pcs-edit-section': b'pcs-edit-section' in body or b'data-mw-section-id' in body,
            'mw-parser-output': b'mw-parser-output' in body,
            'doctype': body.lstrip().startswith(b'<!DOCTYPE') or body.lstrip().startswith(b'<html'),
        }
        probe = {
            'url': HOST_REST,
            'status': status,
            'contentType': ctype,
            'byteLength': len(body),
            'markers': markers,
        }
        (out / 'host-rest-probe.json').write_text(json.dumps(probe, indent=2), encoding='utf8')
        report['hostRestProbe'] = probe
        assert status == 200, probe
        assert 'Mobile-HTML' in ctype or 'text/html' in ctype, ctype
        report['behaviors']['hostRestReachable'] = True
        report['steps'].append({'name': 'host-rest-probe', 'realUi': False, 'status': status})

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            host_rest_probe()

            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
            else:
                report['portMapping'] = mappings
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            try:
                command('uninstall', 'org.wikipedia.harmony.baseline')
            except Exception:
                pass
            # HARD CLEANUP: install from source path; do not copy subject.hap into evidence
            report['install'] = command('install', '-r', str(hap), timeout=180)
            assert not (out / 'subject.hap').exists(), 'subject.hap must not land in evidence'
            start_app()

            open_account()
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' and r.get('visible') == 'true' for r in tree):
                tap_text('Log out', 'logout-before-tests')
                wait('login-submit', 'after-pre-logout', timeout=60)

            wait('login-submit', 'login-ready', timeout=60)
            tap('login-username', 'login-username', username)
            tap('login-password', 'login-password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['cookieAuthVisible'] = True
            report['cookieAuthChrome'] = 'Logged in as ' + username
            report['steps'].append({
                'name': 'cookie-auth-visible',
                'realUi': True,
                'observable': 'Logged in as ' + username,
                'implies': 'CookieJar + MediaWiki.api clientlogin/session attached',
            })

            # Leave account sheet → open article via search (REST/mobile-html path)
            try:
                command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                time.sleep(0.8)
            except Exception:
                pass
            start_app()
            open_article(ARTICLE)
            reader = dump('article-loaded')
            assert any(r.get('id') == 'article-web' and r.get('visible') == 'true' for r in reader)
            report['behaviors']['restMobileHtmlArticleLoad'] = True
            report['steps'].append({
                'name': 'rest-mobile-html-article',
                'realUi': True,
                'title': ARTICLE,
                'observable': 'article-web',
                'implies': 'MediaWiki.article/rest mobile-html consumed in reader',
            })

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'cookieAuthVisible', 'restMobileHtmlArticleLoad'}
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
            for junk in list(out.glob('subject.hap')) + list(out.glob('*.hap')):
                try:
                    junk.unlink()
                    report['subjectHapDeleted'] = True
                except Exception:
                    pass
            report['subjectHapPresent'] = (out / 'subject.hap').exists()

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'subjectHapPresent': report.get('subjectHapPresent'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
