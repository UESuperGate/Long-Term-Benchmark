"""Close Android talkSubscribe on private MW (Unsubscribe/Subscribed confirm). Reuses APK 2454875…"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

PACKAGE = 'org.wikipedia.integration'


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--build-report', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = PACKAGE
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    admin_password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text(encoding='utf8').strip()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'talk-subscribe-close',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {'login': False, 'talkPublish': False, 'talkSubscribe': False},
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'testAccount': username,
    }

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]').replace(admin_password, '[redacted]')

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-talksub-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(safe(raw), encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1)

    def found(tree, value):
        nodes = []
        for n in tree.iter('node'):
            if n.get('resource-id') == value or n.get('text') == value or n.get('content-desc') == value:
                if n.get('enabled') == 'true':
                    nodes.append(n)
        return nodes

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if found(tree, value):
                return found(tree, value)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name, text=None):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        if text is not None:
            command('shell', 'input', 'text', shlex.quote(text).strip("'"))
        report['steps'].append({'name': name, 'bounds': node.get('bounds'), 'realUi': True, 'input': text is not None})
        time.sleep(0.8)

    def tap(value, name, text=None):
        nodes = wait(value, name + '-before')
        tap_node(nodes[0], name, text)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-talksub.png')
        command('pull', '/sdcard/wiki-talksub.png', str(out / (name + '.png')))

    def reverse_port():
        port = str(receipt.get('reversePort', 80))
        command('reverse', 'tcp:' + port, 'tcp:18765')
        report['reverse'] = 'tcp:' + port + ' -> 18765'

    def dismiss_overlays(name_prefix='overlay', attempts=12):
        """Dismiss permission / intro / onboarding until main chrome is usable."""
        for attempt in range(attempts):
            tree = dump(name_prefix + '-' + str(attempt))
            if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
                tap_node(found(tree, 'com.android.permissioncontroller:id/permission_allow_button')[0], name_prefix + '-allow')
                time.sleep(0.6)
                continue
            if found(tree, package + ':id/fragment_onboarding_skip_button'):
                tap_node(found(tree, package + ':id/fragment_onboarding_skip_button')[0], name_prefix + '-skip')
                time.sleep(0.6)
                continue
            if found(tree, package + ':id/closeButton'):
                tap_node(found(tree, package + ':id/closeButton')[0], name_prefix + '-close')
                time.sleep(0.6)
                continue
            if found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_explore') or found(tree, package + ':id/nav_tab_search') or found(tree, package + ':id/search_card'):
                return tree
            # Soft back if stuck on an intermediate sheet
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.7)
        tree = dump(name_prefix + '-final')
        assert found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_explore') or found(tree, package + ':id/search_card'), (
            'Main chrome not visible after overlay dismiss'
        )
        return tree

    def wait_home_tabs(name='home-tabs', timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
                tap_node(found(tree, 'com.android.permissioncontroller:id/permission_allow_button')[0], name + '-allow')
                time.sleep(0.5)
                continue
            if found(tree, package + ':id/closeButton'):
                tap_node(found(tree, package + ':id/closeButton')[0], name + '-close')
                time.sleep(0.5)
                continue
            if found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_explore'):
                return tree
            time.sleep(1)
        raise AssertionError('Timed out waiting for home tabs')

    def open_search(title: str):
        """Avoid nav_tab_search race: fall back to explore/search_card with explicit waits."""
        tree = dismiss_overlays('pre-search')
        if found(tree, package + ':id/nav_tab_search'):
            tap(package + ':id/nav_tab_search', 'search-tab')
        elif found(tree, package + ':id/search_card'):
            tap(package + ':id/search_card', 'open-search-card-home')
        else:
            wait(package + ':id/nav_tab_explore', 'explore-wait', timeout=45)
            tap(package + ':id/nav_tab_explore', 'explore-for-search')
            wait(package + ':id/search_card', 'search-card-wait', timeout=45)
            tap(package + ':id/search_card', 'open-search-card')
        tree = dump('search-tab')
        if found(tree, package + ':id/search_card') and not found(tree, package + ':id/search_src_text'):
            tap(package + ':id/search_card', 'open-search')
        wait(package + ':id/search_src_text', 'search-ready', timeout=60)
        # Clear any residual query then type fixture title (%s = space for adb input text)
        command('shell', 'input', 'keyevent', 'KEYCODE_MOVE_END')
        for _ in range(80):
            command('shell', 'input', 'keyevent', '67')
        tap(package + ':id/search_src_text', 'search-title', title.replace(' ', '%s'))
        deadline = time.monotonic() + 60
        hit = None
        while time.monotonic() < deadline and hit is None:
            tree = dump('search-hits')
            for n in tree.iter('node'):
                rid = n.get('resource-id') or ''
                if n.get('text') != title:
                    continue
                if rid.endswith('search_src_text') or rid.endswith('search_card'):
                    continue
                if n.get('enabled') == 'true':
                    hit = n
                    break
            if hit is None:
                time.sleep(1)
        assert hit is not None, 'search miss: ' + title
        reverse_port()
        tap_node(hit, 'open-fixture')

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
            request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None, headers={'User-Agent': 'ltb-talksub-android/1.0'})
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({'action': 'clientlogin', 'username': user, 'password': pw, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True)
        assert login['clientlogin']['status'] == 'PASS', login
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']

        def authed(params, post=False):
            if post and 'token' not in params:
                params = {**params, 'token': csrf}
            return call(params, post)

        return authed

    def edit_with_captcha(call, **params):
        first = call({**params, 'assert': 'user'}, True)
        if first.get('edit', {}).get('result') == 'Success':
            return first
        captcha = first.get('edit', {}).get('captcha') or {}
        assert captcha, first
        answer = solve_simple(str(captcha['question']))
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        second = call({**params, 'token': csrf, 'assert': 'user', 'captchaid': str(captcha['id']), 'captchaword': answer}, True)
        assert second.get('edit', {}).get('result') == 'Success', second
        return second

    def subscription_confirmed(tree) -> bool:
        """first_version Android uses 'Subscribed'; Harmony/Unsubscribe also accepted."""
        flat = ET.tostring(tree, encoding='unicode')
        if found(tree, 'Unsubscribe') or 'Unsubscribe' in flat:
            return True
        btn = found(tree, package + ':id/subscribeButton')
        if btn and (btn[0].get('text') or '') in ('Subscribed', 'Unsubscribe'):
            return True
        if found(tree, 'Subscribed') or 'Subscribed to' in flat:
            return True
        return False

    receipt = json.loads(args.build_report.read_text(encoding='utf8'))
    assert receipt['passed']
    apk = pathlib.Path(receipt['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
    report['artifact'] = receipt['artifact']
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())

    stamp = str(int(time.time()))
    title = 'Android TalkSub ' + stamp
    subject = 'Subscribe topic ' + stamp
    body = 'Subscribe body ' + stamp
    admin = mw_session('MigrationAdmin', admin_password)
    edit_with_captcha(admin, action='edit', title=title, text='== Lead ==\nTalk subscribe fixture.\n', summary='seed talksub')
    report['fixtures'] = {'title': title, 'subject': subject}

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            reverse_port()
            try:
                command('shell', 'am', 'force-stop', package)
                command('shell', 'pm', 'clear', package)
            except Exception as warning:
                report['clearWarning'] = safe(str(warning))
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(apk), timeout=180)
            command('shell', 'am', 'force-stop', package)
            command(
                'shell', 'am', 'start', '-W',
                '-a', 'android.intent.action.MAIN',
                '-c', 'android.intent.category.LAUNCHER',
                '-n', package + '/org.wikipedia.main.MainActivity',
                '--activity-clear-task',
            )
            time.sleep(2)
            dismiss_overlays('launch')

            # Login
            wait_home_tabs('pre-login-home')
            tap(package + ':id/nav_tab_more', 'more-login')
            if found(dump('login-entry-scan'), package + ':id/main_drawer_login_button'):
                tap(package + ':id/main_drawer_login_button', 'login-entry')
            else:
                tap('Log in / join Wikipedia', 'login-entry')
            if found(dump('create-or-login'), package + ':id/create_account_login_button'):
                tap(package + ':id/create_account_login_button', 'existing-account')
            wait(package + ':id/login_username_text', 'login-form', timeout=45)
            tap(package + ':id/login_username_text', 'username', username)
            tap(package + ':id/login_password_input', 'password', password)
            tap(package + ':id/login_button', 'login-submit')
            # Permission + intro race: keep dismissing until home tabs return
            wait_home_tabs('post-login-home', timeout=90)
            dismiss_overlays('post-login')
            report['behaviors']['login'] = True
            capture('authenticated')

            # Search fixture (resilient; no blind nav_tab_search)
            open_search(title)
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                tree = dump('reader')
                # Games / feature intros sit above reader chrome and hide page_save in dumps
                if found(tree, package + ':id/closeButton'):
                    tap_node(found(tree, package + ':id/closeButton')[0], 'close-reader-intro')
                    time.sleep(0.6)
                    continue
                flat = ET.tostring(tree, encoding='unicode')
                if found(tree, package + ':id/page_save') and ('Lead' in flat or title in flat) and 'Cannot connect to internet' not in flat:
                    break
                if found(tree, 'Retry') or found(tree, package + ':id/view_wiki_error_button'):
                    reverse_port()
                    if found(tree, package + ':id/view_wiki_error_button'):
                        tap(package + ':id/view_wiki_error_button', 'retry-load')
                    else:
                        tap('Retry', 'retry-load')
                time.sleep(1)
            else:
                raise AssertionError('Timed out waiting for article load')
            capture('reader')

            # Open talk
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow')
            time.sleep(1)
            tree = dump('overflow')
            talk = next(
                (
                    n for n in tree.iter('node')
                    if (n.get('text') or '') in ('Talk page', 'Talk', 'Discussion')
                    or 'talk' in (n.get('resource-id') or '').lower()
                ),
                None,
            )
            assert talk is not None, 'talk menu missing'
            tap_node(talk, 'open-talk')
            time.sleep(2)

            # New topic
            tree = dump('talk-screen')
            if found(tree, package + ':id/talkNewTopicButton'):
                tap(package + ':id/talkNewTopicButton', 'new-topic')
            elif found(tree, 'Add topic'):
                tap('Add topic', 'new-topic')
            tree = dump('compose-probe')
            if found(tree, package + ':id/replySubjectText'):
                wait(package + ':id/replySubjectText', 'compose')
            else:
                wait('Subject', 'compose-subject')
            tree = dump('compose')
            subj = found(tree, package + ':id/replySubjectText') or found(tree, 'Subject')
            body_nodes = (
                found(tree, package + ':id/inputEditText')
                or found(tree, package + ':id/replyText')
                or found(tree, 'Compose message')
                or [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText' and n.get('enabled') == 'true']
            )
            assert subj and body_nodes
            tap_node(subj[0], 'subject', subject.replace(' ', '%s'))
            tap_node(body_nodes[-1], 'body', body.replace(' ', '%s'))
            # first_version TalkReply: Subject/Body → Next → Publish (same as talk-watch-close)
            if found(dump('before-next'), package + ':id/replyNextButton'):
                tap(package + ':id/replyNextButton', 'next-preview')
            elif found(dump('before-next-2'), 'Next'):
                tap('Next', 'next-preview')
            time.sleep(2)
            tree = dump('before-publish')
            if found(tree, 'Publish'):
                tap('Publish', 'publish')
            elif found(tree, package + ':id/replyNextButton'):
                # Preview screen reuses replyNextButton labeled Publish
                tap(package + ':id/replyNextButton', 'publish')
            elif found(tree, package + ':id/reply_button'):
                tap(package + ':id/reply_button', 'publish')
            else:
                raise AssertionError('Publish control missing after Next')

            # Captcha / leave preview. Do NOT treat subject-on-preview as success.
            published_ui = False
            for attempt in range(45):
                tree = dump('after-publish-' + str(attempt))
                if found(tree, package + ':id/talk_captcha_question'):
                    question = (found(tree, package + ':id/talk_captcha_question')[0].get('text') or '').replace('=', '').strip()
                    answer = solve_simple(question)
                    resp = found(tree, package + ':id/talk_captcha_response') or [
                        n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText' and n.get('enabled') == 'true'
                    ]
                    assert resp, 'captcha response field missing'
                    tap_node(resp[0], 'captcha', answer)
                    # Dialog Publish is android:id/button1; avoid toolbar Publish behind the dialog
                    if found(dump('captcha-btns'), 'android:id/button1'):
                        tap('android:id/button1', 'publish-captcha')
                    elif found(dump('captcha-btns-2'), 'Publish'):
                        # Prefer the dialog button if multiple Publishes exist
                        pubs = found(dump('captcha-btns-2b'), 'Publish')
                        tap_node(pubs[-1], 'publish-captcha')
                    time.sleep(1.5)
                    continue
                # Still on preview chrome → re-tap Publish once captcha dismissed / pending
                if found(tree, package + ':id/edit_preview_container') or (
                    found(tree, package + ':id/replyNextButton') and any(
                        (n.get('text') or '') == 'Publish' for n in found(tree, package + ':id/replyNextButton')
                    )
                ):
                    if attempt in (0, 1, 8, 16) and found(tree, package + ':id/replyNextButton'):
                        tap(package + ':id/replyNextButton', 'publish-retry')
                    time.sleep(1)
                    continue
                if found(tree, package + ':id/talkNewTopicButton') or found(tree, package + ':id/topicTitleText') or found(tree, subject):
                    published_ui = True
                    break
                time.sleep(1)
            report['talkPublishUiReturned'] = published_ui

            deadline = time.monotonic() + 60
            while time.monotonic() < deadline:
                info = mw_session(username, password)({'action': 'discussiontoolspageinfo', 'prop': 'threaditemshtml', 'page': 'Talk:' + title})
                (out / 'server-talk.json').write_text(safe(json.dumps(info, indent=2)), encoding='utf8')
                if subject in json.dumps(info):
                    report['behaviors']['talkPublish'] = True
                    break
                time.sleep(2)
            assert report['behaviors']['talkPublish'], 'talk publish missing on server'
            capture('talk-published')

            # Open topic and subscribe
            tree = dump('topics')
            if found(tree, subject):
                tap(subject, 'open-topic')
            elif found(tree, package + ':id/topicTitleText'):
                tap(package + ':id/topicTitleText', 'open-topic-0')
            time.sleep(2)
            tree = dump('thread')
            subscribed = False
            if found(tree, package + ':id/subscribeButton') or found(tree, 'Subscribe') or found(tree, 'Unsubscribe') or found(tree, 'Subscribed'):
                if subscription_confirmed(tree):
                    subscribed = True
                    report['talkSubscribeNote'] = 'Already subscribed on thread open'
                else:
                    if found(tree, 'Subscribe'):
                        tap('Subscribe', 'subscribe')
                    else:
                        tap(package + ':id/subscribeButton', 'subscribe')
                    deadline = time.monotonic() + 45
                    while time.monotonic() < deadline:
                        tree = dump('subscribed-poll')
                        if subscription_confirmed(tree):
                            subscribed = True
                            btn = found(tree, package + ':id/subscribeButton')
                            report['talkSubscribeConfirmLabel'] = (btn[0].get('text') if btn else None) or (
                                'Unsubscribe' if found(tree, 'Unsubscribe') else 'Subscribed'
                            )
                            capture('subscribed')
                            break
                        if found(tree, 'Subscribe'):
                            tap('Subscribe', 'subscribe-retry')
                        time.sleep(2)
            else:
                report['talkSubscribeNote'] = 'No subscribe control on thread'
            report['behaviors']['talkSubscribe'] = subscribed
            if not subscribed and 'talkSubscribeNote' not in report:
                report['talkSubscribeNote'] = 'Subscribe control present but Unsubscribe/Subscribed not confirmed'
            report['passed'] = report['behaviors']['talkPublish'] and report['behaviors']['talkSubscribe']
            report['status'] = 'dual_pass_candidate' if report['passed'] else 'partial'
            report['notes'] = [
                'Android talkSubscribe close; first_version confirm accepts Subscribed or Unsubscribe',
                'Nav flake fix: dismiss permission/intro overlays before search; explore/search_card fallback',
            ]
        except Exception as error:
            report['error'] = safe(str(error))
            report['status'] = 'fail'
            report['passed'] = False
            try:
                dump('failure')
                capture('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
                command('uninstall', package)
            except Exception as warning:
                report['cleanupWarning'] = safe(str(warning))
            try:
                command('reverse', '--remove', 'tcp:' + str(receipt.get('reversePort', 80)))
            except Exception:
                pass
            # HARD CLEANUP: never leave APK/HAP copies in evidence
            for stale in out.glob('*.apk'):
                stale.unlink(missing_ok=True)
            for stale in out.glob('*.hap'):
                stale.unlink(missing_ok=True)
            for stale in out.glob('subject.*'):
                stale.unlink(missing_ok=True)
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'confirmLabel': report.get('talkSubscribeConfirmLabel'),
        'note': report.get('talkSubscribeNote'),
        'error': report.get('error'),
        'agentResult': False,
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
