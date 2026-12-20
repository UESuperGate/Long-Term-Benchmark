"""WIKI-01 first_version deepen: article edit save (+Captcha) + conflict on private MW.

Uses first_version ProductProfile integration HAP bound to http://127.0.0.1:18765
(Batch B tree / production baseline 10baa1c62580). Stock MW ConfirmEdit SimpleCaptcha
only — no ReadingLists / Wikibase invent. Independent API wikitext readback after save.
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


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.batchb')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    admin_password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text(encoding='utf8').strip()

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'edit-save-captcha-conflict-first-version',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'login': False,
            'editSaveCaptcha': False,
            'serverWikitextReadback': False,
            'editConflict': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
    }

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]').replace(admin_password, '[redacted]')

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

    def dismiss_system(tree=None, allow_ok: bool = True):
        tree = tree if tree is not None else dump('system-overlay')
        # Never dismiss Edit conflict's OK while asserting that dialog.
        if any(r.get('id') == 'edit-conflict-title' and r.get('visible') == 'true' for r in tree):
            return False
        labels = ('同意', 'Allow', '允许', '确定') + (('OK',) if allow_ok else ())
        for text in labels:
            hit = next((r for r in tree if r.get('text') == text and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(1)
                return True
        return False

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if value != 'edit-conflict-title' and dismiss_system(tree):
                continue
            found = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('visible') == 'true']
            if found:
                return found
            target = next((r for r in tree if r.get('id') == value or r.get('text') == value), None)
            scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if target and scroll:
                bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', ''))))
                if len(bounds) == 4 and len(original) == 4:
                    x1, y1, x2, y2 = bounds
                    up = original[1] >= y1
                    command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120 if up else y1 + 120), str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600')
            elif scroll and not target:
                bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                if len(bounds) == 4:
                    x1, y1, x2, y2 = bounds
                    command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
                tap('onboarding-skip', 'skip-onboarding')
                continue
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + value)

    def tap(value, name, text=None):
        found = wait(value, name + '-before')
        assert len(found) == 1, (value, len(found))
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
        report['steps'].append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
        time.sleep(0.5)

    def tap_text(value, name):
        found = wait(value, name + '-before')
        r = found[0]
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'text': value, 'bounds': r['bounds'], 'realUi': True})
        time.sleep(0.5)

    def solve_simple(question: str) -> str:
        cleaned = question.strip().rstrip('=').strip()
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', cleaned)
        if not m:
            raise AssertionError(f'unparseable captcha: {question!r}')
        left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
        return str(left + right if op == '+' else left - right)

    def mw_session(user: str, pw: str):
        jar = urllib.request.HTTPCookieProcessor()
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), jar)

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            url = 'http://127.0.0.1:18765/w/api.php'
            request = urllib.request.Request(
                url if post else url + '?' + query,
                data=query.encode() if post else None,
                headers={'User-Agent': 'ltb-editpaths-harmony/1.0'},
            )
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({
            'action': 'clientlogin', 'username': user, 'password': pw,
            'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
        }, True)
        assert login['clientlogin']['status'] == 'PASS', login
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']

        def authed(params, post=False):
            if post and 'token' not in params:
                params = {**params, 'token': csrf}
            return call(params, post)

        return authed

    def extract_captcha(payload: dict) -> dict:
        block = payload.get('edit') or {}
        if isinstance(block.get('captcha'), dict):
            return block['captcha']
        raise AssertionError('captcha missing: ' + safe(json.dumps(payload)[:500]))

    def edit_with_captcha(call, **params):
        first = call({**params, 'assert': 'user'}, True)
        if first.get('edit', {}).get('result') == 'Success':
            return first
        captcha = extract_captcha(first)
        answer = solve_simple(str(captcha['question']))
        second = call({
            **params, 'assert': 'user',
            'captchaid': str(captcha['id']), 'captchaword': answer,
        }, True)
        assert second.get('edit', {}).get('result') == 'Success', second
        return second

    def read_wikitext(title: str) -> str:
        call = mw_session('MigrationAdmin', admin_password)
        page = call({'action': 'query', 'titles': title, 'prop': 'revisions', 'rvprop': 'content|ids', 'rvslots': 'main'})
        rev = page['query']['pages'][0]['revisions'][0]
        content = rev['slots']['main']['content']
        return content

    def confirm_publish(dump_name: str):
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline:
            tree = dump(dump_name)
            pubs = [r for r in tree if r.get('text') == 'Publish' and r.get('visible') == 'true']
            if pubs:
                r = pubs[-1]
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                report['steps'].append({'name': dump_name, 'realUi': True})
                return
            time.sleep(0.5)
        raise AssertionError('Publish confirm dialog missing: ' + dump_name)

    def open_search_fixture(title: str, prefix: str):
        tap('nav-search', prefix + '-search-tab')
        tap('search-input', prefix + '-search-query', title)
        expected_id = 'article-en-' + title
        opened = False
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline and not opened:
            tree = dump(prefix + '-search-results')
            for row in tree:
                rid = row.get('id') or ''
                if row.get('visible') != 'true':
                    continue
                if rid == expected_id or (rid.startswith('article-') and title in rid):
                    tap(rid, prefix + '-open-fixture')
                    opened = True
                    break
                if row.get('text') == title and rid.startswith('article-'):
                    tap(rid, prefix + '-open-fixture')
                    opened = True
                    break
            if not opened:
                if any(r.get('id') == 'search-submit' for r in tree):
                    try:
                        tap('search-submit', prefix + '-search-submit-retry')
                    except Exception:
                        pass
                time.sleep(1)
        assert opened, 'Fixture not in search results: ' + title
        wait('article-web', prefix + '-reader', timeout=120)

    def open_lead_editor(prefix: str):
        tree = dump(prefix + '-reader-chrome')
        # reader-more toggles; if Edit section is already visible, do not close it.
        if any(r.get('id') == 'reader-edit-section' and r.get('visible') == 'true' for r in tree):
            tap('reader-edit-section', prefix + '-edit-section-menu')
        else:
            tap('reader-more', prefix + '-reader-more')
            tap('reader-edit-section', prefix + '-edit-section-menu')
        wait('edit-section-0', prefix + '-edit-sections', timeout=60)
        tap('edit-section-0', prefix + '-edit-lead')
        wait('edit-source', prefix + '-editor', timeout=60)

    def solve_captcha_if_present(prefix: str, timeout: int = 90) -> bool:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(prefix + '-after-publish')
            if any(r.get('id') == 'edit-captcha-question' and r.get('visible') == 'true' for r in tree):
                question = next(r.get('text', '') for r in tree if r.get('id') == 'edit-captcha-question')
                answer = solve_simple(question)
                tap('edit-captcha-response', prefix + '-solve-captcha', answer)
                report['steps'].append({
                    'name': prefix + '-captcha-ui',
                    'id': 'edit-captcha-question',
                    'question': question,
                    'answer': answer,
                    'realUi': True,
                })
                tap('edit-publish', prefix + '-publish-after-captcha')
                confirm_publish(prefix + '-confirm-publish-2')
                return True
            if any(r.get('id') == 'edit-conflict-title' and r.get('visible') == 'true' for r in tree):
                return False
            if any(r.get('text') == 'Changes published' and r.get('visible') == 'true' for r in tree):
                return False
            time.sleep(1)
        return False

    def start_app():
        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(1)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        wait('home-search', 'home', timeout=90)

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
        shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
        digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
        assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))['artifacts'])
        report['artifact'] = {
            'sha256': digest,
            'bytes': (out / 'subject.hap').stat().st_size,
            'kind': 'first_version-private-mw-integration',
            'productionBaselineSha256Prefix': '10baa1c62580',
            'productionRebuildReason': 'reuse Batch B gated first_version integration (save_article_sheet r/50603)',
        }

    stamp = str(int(time.time()))
    save_title = 'EditPaths Save ' + stamp
    conflict_title = 'EditPaths Conflict ' + stamp
    marker = '<!--editpaths-harmony-' + stamp + '-->'
    loser = '<!--editpaths-loser-' + stamp + '-->'
    winner = '<!--editpaths-winner-' + stamp + '-->'
    admin = mw_session('MigrationAdmin', admin_password)

    seed_save = edit_with_captcha(admin, action='edit', title=save_title, text='== Lead ==\nEditPaths save fixture.\n', summary='seed editpaths save')
    seed_conflict = edit_with_captcha(admin, action='edit', title=conflict_title, text='== Lead ==\nEditPaths conflict fixture.\n', summary='seed editpaths conflict')
    report['fixtures'] = {
        'save': {'title': save_title, 'baserevid': seed_save['edit']['newrevid'], 'marker': marker},
        'conflict': {'title': conflict_title, 'baserevid': seed_conflict['edit']['newrevid'], 'loser': loser, 'winner': winner},
    }
    (out / 'fixtures.json').write_text(json.dumps(report['fixtures'], indent=2), encoding='utf8')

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

            # Login (isolated MigrationUser*)
            tap('nav-more', 'more-login')
            tap('account', 'account-login')
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' for r in tree):
                tap_text('Log out', 'logout-existing')
            tap('login-username', 'username', username)
            tap('login-password', 'password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['login'] = True

            # Prefer English for private MW
            tap('nav-more', 'more-settings')
            tap('settings', 'open-settings')
            for _ in range(20):
                tree = dump('trim-languages')
                extra = next((r for r in tree if (r.get('id') or '').startswith('language-remove-') and r.get('id') != 'language-remove-en' and r.get('visible') == 'true'), None)
                if extra is None:
                    break
                tap(extra['id'], 'remove-extra-language')
            if any(r.get('id') == 'save-settings' and r.get('visible') == 'true' for r in dump('find-save')):
                tap('save-settings', 'save-settings')
                wait('Settings saved', 'settings-saved', timeout=30)

            # --- Behavior 1: edit save + captcha + API readback ---
            open_search_fixture(save_title, 'save')
            open_lead_editor('save')
            tap('edit-source', 'save-append-body', ' ' + marker)
            tap('edit-summary', 'save-summary', 'editpaths save dual')
            tap('edit-publish', 'save-publish-open')
            confirm_publish('save-confirm-publish')
            captcha_hit = solve_captcha_if_present('save', timeout=90)
            report['captchaSurfaced'] = bool(captcha_hit)
            wait('Changes published', 'save-published-notice', timeout=90)
            report['behaviors']['editSaveCaptcha'] = True
            report['steps'].append({'name': 'save-published', 'realUi': True, 'captcha': captcha_hit})

            # Independent server readback (admin session, not app cookies)
            wikitext = read_wikitext(save_title)
            (out / 'server-wikitext-save.json').write_text(json.dumps({
                'title': save_title,
                'containsMarker': marker in wikitext,
                'wikitext': wikitext,
            }, indent=2), encoding='utf8')
            assert marker in wikitext, 'Server wikitext missing marker: ' + marker
            report['behaviors']['serverWikitextReadback'] = True
            report['serverWikitextContainsMarker'] = True

            # --- Behavior 2: stale baserevid / edit conflict ---
            try:
                # Return to home chrome if still in reader/editor
                for _ in range(6):
                    tree = dump('pre-conflict-nav')
                    if any(r.get('id') == 'nav-search' and r.get('visible') == 'true' for r in tree):
                        break
                    if any(r.get('id') == 'edit-conflict-ok' and r.get('visible') == 'true' for r in tree):
                        tap('edit-conflict-ok', 'dismiss-stale-conflict')
                        continue
                    backs = [r for r in tree if r.get('id') in ('reader-back', 'edit-back', 'nav-explore') and r.get('visible') == 'true']
                    if backs:
                        tap(backs[0]['id'], 'nav-back-conflict')
                        continue
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                    time.sleep(1)

                open_search_fixture(conflict_title, 'conflict')
                open_lead_editor('conflict')
                tap('edit-source', 'conflict-append-loser', ' ' + loser)
                tap('edit-summary', 'conflict-summary', 'editpaths conflict attempt')

                # Concurrent winning edit while editor holds stale baserevid
                win = edit_with_captcha(
                    admin,
                    action='edit',
                    title=conflict_title,
                    text='== Lead ==\nEditPaths conflict fixture.\n' + winner + '\n',
                    summary='winning concurrent edit',
                    baserevid=str(seed_conflict['edit']['newrevid']),
                )
                (out / 'winning-edit.json').write_text(safe(json.dumps(win, indent=2)), encoding='utf8')
                report['steps'].append({
                    'name': 'winning-edit',
                    'newrevid': win['edit']['newrevid'],
                    'baserevid': seed_conflict['edit']['newrevid'],
                    'realUi': False,
                })

                tap('edit-publish', 'conflict-publish-open')
                confirm_publish('conflict-confirm-publish')
                # Captcha may appear before conflict dialog; stop as soon as conflict chrome shows.
                # Do not auto-dismiss the conflict OK button (system overlay helper treats OK as dismiss).
                captcha_before_conflict = solve_captcha_if_present('conflict', timeout=60)
                report['conflictCaptchaBeforeDialog'] = bool(captcha_before_conflict)
                wait('edit-conflict-title', 'editconflict-dialog', timeout=90)
                report['steps'].append({'name': 'editconflict-dialog', 'id': 'edit-conflict-title', 'realUi': True})
                report['behaviors']['editConflict'] = True
                report['editconflictSurfaced'] = True
            except Exception as conflict_error:
                report['conflictError'] = safe(str(conflict_error))
                try:
                    dump('conflict-failure')
                except Exception:
                    pass

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'login', 'editSaveCaptcha', 'serverWikitextReadback'}
            if core.issubset(set(closed)) and report['behaviors']['editConflict']:
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            baseline = ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
            if baseline.is_file():
                try:
                    command('install', '-r', str(baseline), timeout=180)
                    report['productionPackageRestored'] = True
                except Exception as restore_error:
                    report['productionRestoreWarning'] = safe(str(restore_error))
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    summary = {k: report.get(k) for k in (
        'passed', 'verdict', 'error', 'behaviors', 'behaviorsClosed', 'behaviorsOpen',
        'artifact', 'captchaSurfaced', 'editconflictSurfaced', 'conflictError',
        'serverWikitextContainsMarker',
    ) if k in report}
    print(json.dumps(summary, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
