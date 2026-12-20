"""Loopback REST adapter for the genuine MediaWiki ReadingLists extension.

No list store or fixture responses: cookies, CSRF, reads, writes and continuation
are forwarded to official PHP code and its database. Protocol reference:
https://github.com/wikimedia/restbase/blob/master/v1/lists.yaml
This bounded adapter does not yet hydrate page summaries or certify RESTBase
equivalence. Keep its host/native evidence distinct from Wikimedia production.
"""
from __future__ import annotations

import argparse
import json
import re
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PREFIX = '/api/rest_v1/data/lists'


class ApiFailure(Exception):
    def __init__(self, code):
        self.code = code


class Handler(BaseHTTPRequestHandler):
    api = 'http://127.0.0.1:18765/w/api.php'

    def log_message(self, fmt, *args):
        # Never log URLs containing CSRF tokens or request headers/cookies.
        pass

    def send_json(self, status, data):
        body = json.dumps(data, ensure_ascii=False).encode('utf-8')
        self.send_response(status)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('X-LTB-ReadingLists-Backend', 'official-mediawiki-extension')
        self.end_headers()
        self.wfile.write(body)

    def action(self, params):
        body = urllib.parse.urlencode({'format': 'json', 'formatversion': 2, **params}).encode()
        request = urllib.request.Request(self.api, data=body, headers={
            'Content-Type': 'application/x-www-form-urlencoded',
            'Cookie': self.headers.get('Cookie', ''),
            'User-Agent': 'LTB-real-readinglists-adapter/1.0',
        })
        with urllib.request.urlopen(request, timeout=45) as response:
            result = json.load(response)
        if 'error' in result:
            raise ApiFailure(result['error'].get('code', 'unknown'))
        return result

    def dispatch(self):
        parsed = urllib.parse.urlsplit(self.path)
        if parsed.path == '/health':
            return self.send_json(200, {'service': 'readinglists-extension-adapter',
                                       'backend': 'official-mediawiki-extension', 'mock': False,
                                       'summaryHydration': False})
        if parsed.path != PREFIX and not parsed.path.startswith(PREFIX + '/'):
            return self.send_json(404, {'title': 'Unknown route'})
        path = urllib.parse.unquote(parsed.path[len(PREFIX):].strip('/'))
        query = {k: v[-1] for k, v in urllib.parse.parse_qs(parsed.query).items()}
        length = int(self.headers.get('Content-Length', '0'))
        if length > 1048576:
            return self.send_json(413, {'title': 'Request too large'})
        body = json.loads(self.rfile.read(length)) if length else {}
        if not isinstance(body, dict):
            raise ValueError('Expected JSON object')
        params = {}
        if self.command == 'GET':
            params = {'action': 'query'}
            fields = []
            sort = query.get('sort', 'updated')
            direction = 'descending' if sort == 'updated' else 'ascending'
            if path == '' or path.isdecimal():
                params.update(meta='readinglists')
                if path:
                    params['rllist'] = path
                else:
                    params.update(rlsort=sort, rldir=direction, rllimit='max')
                fields = [('lists', 'readinglists')]
            elif re.fullmatch(r'\d+/entries', path):
                params.update(list='readinglistentries', rlelists=path.split('/')[0],
                              rlesort=sort, rledir=direction, rlelimit='max')
                fields = [('entries', 'readinglistentries')]
            elif path.startswith('changes/since/'):
                since = path[len('changes/since/'):]
                params.update(meta='readinglists', list='readinglistentries',
                              rlchangedsince=since, rlechangedsince=since,
                              rlsort='updated', rlesort='updated', rldir='ascending',
                              rledir='ascending', rllimit='max', rlelimit='max')
                fields = [('lists', 'readinglists'), ('entries', 'readinglistentries')]
            else:
                return self.send_json(404, {'title': 'Unsupported route'})
            if query.get('next'):
                continuation = json.loads(query['next'])
                if not isinstance(continuation, dict):
                    raise ValueError('Invalid continuation')
                params.update({k: v for k, v in continuation.items()
                               if k in ('continue', 'rlcontinue', 'rlecontinue') and isinstance(v, (str, int))})
            result = self.action(params)
            data = {key: result.get('query', {}).get(field, []) for key, field in fields}
            if result.get('continue'):
                data['next'] = json.dumps(result['continue'], separators=(',', ':'))
            safe = result.get('query', {}).get('readinglists-synctimestamp')
            if safe:
                data['continue-from'] = safe
        else:
            command = None
            params = {'action': 'readinglists', 'token': query.get('csrf_token', '')}
            if self.command == 'POST' and path in ('setup', 'teardown'):
                command = path
            elif self.command == 'POST' and path in ('', 'batch'):
                command = 'create'
                if path == 'batch':
                    params['batch'] = json.dumps(body['batch'])
                else:
                    params.update(name=body['name'], description=body.get('description', ''))
            elif path.isdecimal() and self.command in ('PUT', 'DELETE'):
                command = 'update' if self.command == 'PUT' else 'delete'
                params['list'] = path
                if self.command == 'PUT':
                    params.update(name=body['name'], description=body.get('description', ''))
            elif self.command == 'POST' and re.fullmatch(r'\d+/entries(?:/batch)?', path):
                command = 'createentry'
                params['list'] = path.split('/')[0]
                if path.endswith('/batch'):
                    params['batch'] = json.dumps(body['batch'])
                else:
                    params.update(project=body['project'], title=body['title'])
            elif self.command == 'DELETE' and re.fullmatch(r'\d+/entries/\d+', path):
                command = 'deleteentry'
                params['entry'] = path.split('/')[-1]
            if command is None:
                return self.send_json(404, {'title': 'Unsupported route'})
            params['command'] = command
            result = self.action(params).get(command, {})
            data = {k: v for k, v in result.items() if k in ('list', 'entry')}
            if 'id' in result:
                data['id'] = int(result['id'])
            if 'ids' in result:
                data['batch'] = [{'id': int(value)} for value in result['ids']]
        self.send_json(200, data)

    def handle_request(self):
        try:
            self.dispatch()
        except ApiFailure as error:
            key = error.code.removeprefix('readinglists-db-error-')
            status = 403 if key in ('notloggedin', 'badtoken') or 'not-own' in key else 409
            if key == 'not-set-up' or 'no-such' in key or key.endswith('-deleted'):
                status = 404
            self.send_json(status, {'type': 'https://mediawiki.org/wiki/HyperSwitch/errors/' + key,
                                    'title': key, 'key': key, 'upstreamCode': error.code})
        except (ValueError, KeyError, TypeError):
            self.send_json(400, {'title': 'Invalid request'})
        except (OSError, urllib.error.URLError):
            self.send_json(502, {'title': 'MediaWiki upstream unavailable'})

    do_GET = do_POST = do_PUT = do_DELETE = handle_request


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=18777)
    args = parser.parse_args()
    ThreadingHTTPServer(('127.0.0.1', args.port), Handler).serve_forever()
