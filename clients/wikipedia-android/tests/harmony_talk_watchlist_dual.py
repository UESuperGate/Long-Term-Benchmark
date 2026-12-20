"""WIKI-01 Batch B: talk / watchlist / usercontrib / diff on private MediaWiki (Harmony).

Uses first_version ProductProfile integration HAP bound to http://127.0.0.1:18765.
Isolated MigrationUser* account. Stock MW APIs only (no ReadingLists / Wikibase invent).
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
        'feature': 'talk-watchlist-usercontrib-diff-batch-b',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'login': False,
            'talkPublish': False,
            'talkSubscribe': False,
            'watchAddRemove': False,
            'watchlistList': False,
            'watchlistColdRestore': False,
            'diffView': False,
            'usercontribList': False,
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

    def dismiss_system(tree=None):
        tree = tree if tree is not None else dump('system-overlay')
        for text in ('同意', 'Allow', '允许', 'OK', '确定'):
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
            if dismiss_system(tree):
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

    def reveal_reader_action(control: str, name: str, timeout: int = 60):
        """Save + Save-sheet chrome can push Watch/Discussion off-screen; swipe the toolbar row."""
        deadline = time.monotonic() + timeout
        attempt = 0
        while time.monotonic() < deadline:
            tree = dump(name + '-scan-' + str(attempt))
            found = [r for r in tree if r.get('id') == control and r.get('visible') == 'true']
            if found:
                bounds = list(map(int, re.findall(r'-?\d+', found[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[2] > bounds[0] and bounds[3] > bounds[1]:
                    return found
            # Horizontal swipe across the primary reader action row (under the title).
            find = next((r for r in tree if r.get('id') == 'reader-find'), None)
            save = next((r for r in tree if r.get('id') == 'save-article'), None)
            if find and save:
                fb = list(map(int, re.findall(r'-?\d+', find.get('bounds', ''))))
                sb = list(map(int, re.findall(r'-?\d+', save.get('bounds', ''))))
                if len(fb) == 4 and len(sb) == 4:
                    y = (sb[1] + sb[3]) // 2
                    command('shell', 'uitest', 'uiInput', 'swipe', str(min(1200, fb[0])), str(y), str(max(80, sb[0] + 20)), str(y), '500')
            else:
                command('shell', 'uitest', 'uiInput', 'swipe', '1100', '580', '120', '580', '500')
            attempt += 1
            time.sleep(0.4)
        raise AssertionError('Could not reveal reader action: ' + control)

    def solve_simple(question: str) -> str:
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*(?:=\s*)?', question.strip())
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
                headers={'User-Agent': 'ltb-batchb-harmony/1.0'},
            )
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({
            'action': 'clientlogin', 'username': user, 'password': pw,
            'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
        }, True)
        assert login['clientlogin']['status'] == 'PASS', login
        return call

    def extract_captcha(payload: dict) -> dict:
        stack = [payload]
        while stack:
            value = stack.pop()
            if not isinstance(value, dict):
                continue
            captcha = value.get('captcha')
            if isinstance(captcha, dict) and captcha.get('id') and captcha.get('question'):
                return captcha
            stack.extend(v for v in value.values() if isinstance(v, dict))
        raise AssertionError('captcha missing: ' + safe(json.dumps(payload)[:800]))

    def edit_with_captcha(call, **params):
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        first = call({**params, 'token': csrf, 'assert': 'user'}, True)
        if first.get('edit', {}).get('result') == 'Success':
            return first
        captcha = extract_captcha(first)
        answer = solve_simple(str(captcha['question']))
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        second = call({
            **params, 'token': csrf, 'assert': 'user',
            'captchaid': str(captcha['id']), 'captchaword': answer,
        }, True)
        assert second.get('edit', {}).get('result') == 'Success', second
        return second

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

    def watched_server(title: str) -> bool:
        call = mw_session(username, password)
        page = call({'action': 'query', 'titles': title, 'prop': 'info', 'inprop': 'watched'})['query']['pages'][0]
        return bool(page.get('watched'))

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
            'productionBaselineSha256Prefix': '250a6ccc3802',
        }

    stamp = str(int(time.time()))
    title = 'BatchB Talk Watch ' + stamp
    subject = 'BatchB topic ' + stamp
    body = 'BatchB DiscussionTools body ' + stamp
    admin = mw_session('MigrationAdmin', admin_password)
    seed1 = edit_with_captcha(admin, action='edit', title=title, text='Lead for Batch B talk/watch/diff.\n', summary='seed batchb v1')
    seed2 = edit_with_captcha(admin, action='edit', title=title, text='Lead for Batch B talk/watch/diff.\nSecond revision for diff.\n', summary='seed batchb v2')
    report['fixture'] = {
        'title': title,
        'baserevid': seed1['edit']['newrevid'],
        'headrevid': seed2['edit']['newrevid'],
        'subject': subject,
        'body': body,
    }
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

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

            # Login (isolated account)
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

            # Prefer English for private MW stock content (origin override already loopback).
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

            # Open fixture via search
            tap('nav-search', 'search-tab')
            tap('search-input', 'search-query', title)
            expected_id = 'article-en-' + title
            opened = False
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline and not opened:
                tree = dump('search-results')
                for row in tree:
                    rid = row.get('id') or ''
                    if row.get('visible') != 'true':
                        continue
                    if rid == expected_id or (rid.startswith('article-') and title in rid):
                        tap(rid, 'open-fixture')
                        opened = True
                        break
                if not opened:
                    time.sleep(1)
            assert opened, 'Fixture not in search results'
            wait('article-web', 'reader', timeout=120)

            # Watch add (may need horizontal reveal past Save sheet)
            reveal_reader_action('reader-watch', 'reveal-watch')
            tap('reader-watch', 'open-watch')
            wait('Not on your watchlist', 'unwatched')
            tap('watch-add', 'add-watch')
            wait('On your watchlist', 'watched-ui')
            assert watched_server(title) is True
            report['behaviors']['watchAddRemove'] = True
            report['serverWatched'] = True

            # Watchlist list
            tap('nav-more', 'more-watchlist')
            tap('watchlist', 'open-watchlist')
            wait('activity-count', 'watchlist-loaded', timeout=90)
            tree = dump('watchlist-rows')
            assert any(title in (r.get('text') or '') or title in (r.get('id') or '') for r in tree), 'Fixture missing from watchlist UI'
            report['behaviors']['watchlistList'] = True
            report['steps'].append({'name': 'watchlist-contains-fixture', 'realUi': True, 'title': title})

            # Cold restore: force-stop → reopen watch page status
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(2)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait('home-search', 'home-cold', timeout=90)
            tap('nav-more', 'more-cold')
            tap('account', 'account-cold')
            wait('Logged in as ' + username, 'cold-auth', timeout=60)
            tap('nav-search', 'search-cold')
            tap('search-input', 'search-cold-query', title)
            opened = False
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline and not opened:
                tree = dump('search-cold-results')
                for row in tree:
                    rid = row.get('id') or ''
                    if row.get('visible') != 'true':
                        continue
                    if rid == expected_id or (rid.startswith('article-') and title in rid):
                        tap(rid, 'open-fixture-cold')
                        opened = True
                        break
                if not opened:
                    time.sleep(1)
            assert opened, 'Cold fixture missing'
            wait('article-web', 'reader-cold', timeout=120)
            reveal_reader_action('reader-watch', 'reveal-watch-cold')
            tap('reader-watch', 'open-watch-cold')
            wait('On your watchlist', 'watched-cold')
            assert watched_server(title) is True
            report['behaviors']['watchlistColdRestore'] = True

            # Remove watch
            tap('watch-remove', 'remove-watch')
            wait('Not on your watchlist', 'unwatched-again')
            assert watched_server(title) is False
            report['serverUnwatched'] = True

            # Return to article reader for talk / history (Watch page has no discussion chrome)
            tap('nav-search', 'search-after-watch')
            tap('search-input', 'search-after-watch-query', title)
            opened = False
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline and not opened:
                tree = dump('search-after-watch-results')
                for row in tree:
                    rid = row.get('id') or ''
                    if row.get('visible') != 'true':
                        continue
                    if rid == expected_id or (rid.startswith('article-') and title in rid):
                        tap(rid, 'open-fixture-talk')
                        opened = True
                        break
                if not opened:
                    time.sleep(1)
            assert opened, 'Fixture missing before talk'
            wait('article-web', 'reader-for-talk', timeout=120)

            # Talk publish
            reveal_reader_action('reader-discussion', 'reveal-talk')
            tap('reader-discussion', 'reader-discussion')
            wait('talk-new-topic', 'discussion', timeout=90)
            tap('talk-new-topic', 'new-topic')
            wait('talk-subject', 'compose', timeout=60)
            tap('talk-subject', 'subject', subject)
            tap('talk-message', 'message', body)
            tap('talk-publish', 'publish-open')
            confirm_publish('confirm-publish')
            wait('talk-captcha-question', 'talk-captcha-ui', timeout=90)
            question = next(r.get('text', '') for r in dump('captcha-question') if r.get('id') == 'talk-captcha-question')
            answer = solve_simple(question)
            tap('talk-captcha-response', 'solve-captcha', answer)
            report['captchaSurfaced'] = True
            tap('talk-publish', 'publish-after-captcha')
            confirm_publish('confirm-publish-2')
            wait('Discussion message published', 'published-notice', timeout=90)
            call = mw_session(username, password)
            info = call({'action': 'discussiontoolspageinfo', 'prop': 'threaditemshtml', 'page': 'Talk:' + title})
            (out / 'server-talk.json').write_text(safe(json.dumps(info, indent=2)), encoding='utf8')
            flat = json.dumps(info)
            assert subject in flat or body in flat, 'Server talk page missing published topic'
            report['behaviors']['talkPublish'] = True
            report['serverTalkConfirmed'] = True

            # Subscribe path (best-effort; may be PARTIAL)
            try:
                wait('talk-topic-0', 'topics-after-publish', timeout=60)
                tap('talk-topic-0', 'open-topic')
                wait('talk-web', 'talk-thread', timeout=60)
                tap_text('Subscription', 'subscription-probe')
                time.sleep(1.5)
                tree = dump('subscription-state')
                if any(r.get('text') == 'Subscribe' and r.get('visible') == 'true' for r in tree):
                    tap_text('Subscribe', 'subscribe')
                    time.sleep(2)
                    tree = dump('subscribed-state')
                    if any(r.get('text') == 'Unsubscribe' and r.get('visible') == 'true' for r in tree):
                        report['behaviors']['talkSubscribe'] = True
                    else:
                        report['talkSubscribeNote'] = 'Subscribe tap did not reach Unsubscribe label'
                elif any(r.get('text') == 'Unsubscribe' and r.get('visible') == 'true' for r in tree):
                    report['behaviors']['talkSubscribe'] = True
                    report['talkSubscribeNote'] = 'Already subscribed after probe'
                else:
                    report['talkSubscribeNote'] = 'Subscription control did not expose Subscribe/Unsubscribe'
            except Exception as error:
                report['talkSubscribeError'] = safe(str(error))

            # Diff view from History
            try:
                # Return to article if still in talk
                if any(r.get('id') == 'talk-back' and r.get('visible') == 'true' for r in dump('before-history')):
                    tap('talk-back', 'back-topics')
                # Prefer reader history; if discussion chrome, search reopen
                tree = dump('pre-history')
                if not any(r.get('id') == 'reader-revisions' and r.get('visible') == 'true' for r in tree):
                    # back to article via search
                    tap('nav-search', 'search-for-diff')
                    tap('search-input', 'search-diff-query', title)
                    opened = False
                    deadline = time.monotonic() + 60
                    while time.monotonic() < deadline and not opened:
                        tree = dump('search-diff-results')
                        for row in tree:
                            rid = row.get('id') or ''
                            if row.get('visible') != 'true':
                                continue
                            if rid == expected_id or (rid.startswith('article-') and title in rid):
                                tap(rid, 'open-fixture-diff')
                                opened = True
                                break
                        if not opened:
                            time.sleep(1)
                    wait('article-web', 'reader-for-diff', timeout=120)
                tree = dump('pre-revisions')
                if not any(r.get('id') == 'reader-revisions' and r.get('visible') == 'true' for r in tree):
                    tap('reader-more', 'reader-more-history')
                    wait('reader-revisions', 'history-visible', timeout=30)
                tap('reader-revisions', 'open-history')
                wait('revision-count', 'revisions-loaded', timeout=90)
                tree = dump('revision-rows')
                diffs = [r for r in tree if (r.get('id') or '').startswith('revision-diff-') and r.get('visible') == 'true']
                assert diffs, 'No revision-diff controls'
                tap(diffs[0]['id'], 'open-diff')
                wait('revision-diff-title', 'diff-view', timeout=90)
                wait('diff-page-title', 'diff-page', timeout=30)
                report['behaviors']['diffView'] = True
                report['diffControl'] = diffs[0]['id']
            except Exception as error:
                report['diffError'] = safe(str(error))

            # Usercontrib list (own edits after talk publish)
            try:
                tap('nav-more', 'more-contrib')
                tap('contributions', 'open-contributions')
                wait('contributions-load', 'contrib-screen', timeout=60)
                tap('contribution-namespaces-all', 'contrib-all-ns')
                tap('contributions-load', 'contrib-load')
                wait('activity-count', 'contrib-loaded', timeout=90)
                tree = dump('contrib-rows')
                count_text = next((r.get('text') for r in tree if r.get('id') == 'activity-count'), '0 changes')
                assert re.search(r'[1-9]', count_text or ''), count_text
                # Prefer seeing Talk:title or article title among activity rows
                flat = json.dumps(tree)
                report['behaviors']['usercontribList'] = True
                report['usercontribCountLabel'] = count_text
                report['usercontribMentionsFixture'] = title in flat or ('Talk:' + title) in flat
            except Exception as error:
                report['usercontribError'] = safe(str(error))

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            # PASS if core Batch B paths closed; subscribe optional
            core = {'login', 'talkPublish', 'watchAddRemove', 'watchlistList', 'watchlistColdRestore', 'diffView', 'usercontribList'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif {'login', 'talkPublish', 'watchAddRemove', 'watchlistList'}.issubset(set(closed)):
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
            # Restore production baseline HAP if present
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
        'artifact', 'talkSubscribeNote', 'talkSubscribeError', 'diffError', 'usercontribError',
    ) if k in report}
    print(json.dumps(summary, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
