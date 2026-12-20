"""Exercise the genuine local MediaWiki extension; never claims device parity.

Uses an existing private test account, creates a uniquely named list, then deletes
only that list. Credentials, cookies and tokens are deliberately not recorded.
"""
from __future__ import annotations

import argparse
import http.cookiejar
import json
import sqlite3
import time
import threading
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--api', default='http://127.0.0.1:18765/w/api.php')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--adapter', action='store_true', help='Exercise the local REST adapter against the real extension')
    args = parser.parse_args()
    private = ROOT / '_sources/integration-services/private'
    db = ROOT / '_sources/integration-services/mediawiki-data/enwiki.sqlite'
    jar = http.cookiejar.CookieJar()
    client = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
    checks: dict[str, bool] = {}
    report = {'service': 'official MediaWiki ReadingLists REL1_43',
              'extensionCommit': '214241e306c3fc7e20ddc4a718f9eddb3d4f07e0',
              'agentResult': False, 'fullClientParity': False,
              'scope': 'host API and genuine SQLite persistence, not native client regression',
              'checks': checks, 'passed': False}

    def api(params, *, post=False, anonymous=False, session=client):
        body = urllib.parse.urlencode({'format': 'json', 'formatversion': 2, **params}).encode()
        req = urllib.request.Request(args.api if post else args.api + '?' + body.decode(),
                                     data=body if post else None)
        opener = urllib.request.urlopen if anonymous else session.open
        with opener(req, timeout=30) as response:
            return json.load(response)

    def require(response):
        if 'error' in response:
            raise RuntimeError('MediaWiki error: ' + response['error'].get('code', 'unknown'))
        return response

    token = None
    list_id = None
    server = None
    try:
        if args.adapter:
            from serve_readinglists_extension import Handler, ThreadingHTTPServer
            server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
            threading.Thread(target=server.serve_forever, daemon=True).start()
            rest_base = f'http://127.0.0.1:{server.server_address[1]}/api/rest_v1/data/lists/'
            report['scope'] = 'host REST adapter to genuine extension and SQLite; not native client regression'

            def rest(path='', method='GET', body=None, csrf=None, anonymous=False, session=client):
                url = rest_base + path
                if csrf is not None:
                    url += '?' + urllib.parse.urlencode({'csrf_token': csrf})
                req = urllib.request.Request(url, method=method,
                    data=json.dumps(body).encode() if body is not None else None,
                    headers={'Content-Type': 'application/json'})
                opener = urllib.request.urlopen if anonymous else session.open
                try:
                    with opener(req, timeout=45) as response:
                        return response.status, json.load(response)
                except urllib.error.HTTPError as error:
                    return error.code, json.load(error)
        login_token = require(api({'action': 'query', 'meta': 'tokens', 'type': 'login'}))['query']['tokens']['logintoken']
        login = api({'action': 'login', 'lgname': (private/'mediawiki-batchb-username.txt').read_text().strip(),
                     'lgpassword': (private/'mediawiki-batchb-password.txt').read_text().strip(),
                     'lgtoken': login_token}, post=True)
        checks['login'] = login.get('login', {}).get('result') == 'Success'
        assert checks['login'], 'Login failed'
        token = require(api({'action': 'query', 'meta': 'tokens'}))['query']['tokens']['csrftoken']

        def write(command, **params):
            return api({'action': 'readinglists', 'command': command, 'token': token, **params}, post=True)

        setup = write('setup')
        assert not setup.get('error') or setup['error']['code'] == 'readinglists-db-error-already-set-up', 'Setup failed'
        checks['setup'] = True
        name = 'LTB real extension ' + str(time.time_ns())
        created = require(write('create', name=name, description='Disposable genuine service probe'))
        list_id = int(created['create']['id'])
        checks['create'] = list_id > 0
        with sqlite3.connect(db.resolve().as_uri() + '?mode=ro', uri=True) as connection:
            project = connection.execute('SELECT rlp_project FROM reading_list_project LIMIT 1').fetchone()[0]
            if isinstance(project, bytes):
                project = project.decode()
            checks['listPersisted'] = connection.execute('SELECT COUNT(*) FROM reading_list WHERE rl_id=? AND rl_deleted=0', (list_id,)).fetchone()[0] == 1
        entries = require(write('createentry', list=list_id, project=project, title='Main Page'))
        entry_id = int(entries['createentry']['id'])
        current = require(api({'action': 'query', 'list': 'readinglistentries', 'rlelists': list_id}))
        checks['addReadback'] = any(int(e['id']) == entry_id for e in current['query']['readinglistentries'])
        duplicate = write('createentry', list=list_id, project=project, title='Main Page')
        require(duplicate)
        repeated = require(api({'action': 'query', 'list': 'readinglistentries', 'rlelists': list_id}))
        checks['duplicateMerged'] = int(duplicate['createentry']['id']) == entry_id and len(repeated['query']['readinglistentries']) == 1
        if args.adapter:
            status, snapshot = rest()
            checks['restListsAndSafeCursor'] = status == 200 and any(int(row['id']) == list_id for row in snapshot['lists']) and bool(snapshot.get('continue-from'))
            status, members = rest(f'{list_id}/entries/')
            checks['restEntries'] = status == 200 and any(int(row['id']) == entry_id for row in members['entries'])
            status, _ = rest(f'{list_id}/entries/', anonymous=True)
            checks['restAnonymousDenied'] = status == 403
            status, _ = rest(f'{list_id}', 'PUT', {'name': name, 'description': 'forbidden'}, csrf='invalid')
            checks['restBadCsrfDenied'] = status == 403
            other = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
            other_login_token = require(api({'action': 'query', 'meta': 'tokens', 'type': 'login'}, session=other))['query']['tokens']['logintoken']
            other_login = api({'action': 'login', 'lgname': 'MigrationAdmin',
                               'lgpassword': (private/'mediawiki-admin-password.txt').read_text().strip(),
                               'lgtoken': other_login_token}, post=True, session=other)
            assert other_login.get('login', {}).get('result') == 'Success', 'Second test account login failed'
            other_token = require(api({'action': 'query', 'meta': 'tokens'}, session=other))['query']['tokens']['csrftoken']
            status, denied_read = rest(f'{list_id}/entries/', session=other)
            checks['otherAccountReadDenied'] = (status, denied_read.get('key')) in {
                (403, 'not-own-list'), (404, 'no-such-list')
            }
            status, denied_delete = rest(f'{list_id}/entries/{entry_id}', 'DELETE', csrf=other_token, session=other)
            checks['otherAccountDeleteDenied'] = (status, denied_delete.get('key')) in {
                (403, 'not-own-list-entry'), (404, 'no-such-list-entry')
            }
            status, members = rest(f'{list_id}/entries/')
            checks['ownerMembershipUnchanged'] = status == 200 and any(int(row['id']) == entry_id for row in members['entries'])
            status, ack = rest(f'{list_id}/entries/', 'POST', {'project': project, 'title': 'Main Page'}, csrf=token)
            checks['restIdempotentWrite'] = status == 200 and ack['id'] == entry_id
            status, _ = rest(f'{list_id}/entries/{entry_id}', 'DELETE', csrf=token)
            checks['restDelete'] = status == 200
            status, repeated_delete = rest(f'{list_id}/entries/{entry_id}', 'DELETE', csrf=token)
            checks['restDeleteRetry'] = status == 200 or (
                status == 404 and repeated_delete.get('key') in ('list-entry-deleted', 'no-such-list-entry')
            )
            report['restDeleteRetryResponse'] = {'status': status, 'key': repeated_delete.get('key')}
            # Continue the same direct-API deletion check with a recreated entry.
            entry_id = int(require(write('createentry', list=list_id, project=project, title='Main Page'))['createentry']['id'])
        anonymous = api({'action': 'query', 'list': 'readinglistentries', 'rlelists': list_id}, anonymous=True)
        checks['anonymousDenied'] = anonymous.get('error', {}).get('code') == 'notloggedin'
        require(write('deleteentry', entry=entry_id))
        after = require(api({'action': 'query', 'list': 'readinglistentries', 'rlelists': list_id}))
        checks['deleteReadback'] = not after.get('query', {}).get('readinglistentries', [])
        with sqlite3.connect(db.resolve().as_uri() + '?mode=ro', uri=True) as connection:
            checks['entryTombstonePersisted'] = connection.execute('SELECT rle_deleted FROM reading_list_entry WHERE rle_id=?', (entry_id,)).fetchone()[0] == 1
    except Exception as error:
        report['error'] = str(error)
    finally:
        if list_id is not None and token:
            cleanup = api({'action': 'readinglists', 'command': 'delete', 'list': list_id, 'token': token}, post=True)
            checks['cleanupOwnList'] = 'error' not in cleanup
        if server:
            server.shutdown()
            server.server_close()
        report['passed'] = bool(checks) and all(checks.values()) and 'error' not in report
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        print(json.dumps(report, ensure_ascii=False))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
