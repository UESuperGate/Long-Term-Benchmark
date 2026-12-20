"""Loopback WordPress.com account endpoints for a disposable Android Jetpack build."""

from contextlib import contextmanager
from http.cookies import CookieError, SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import re
import secrets
import threading
from urllib.error import HTTPError
from urllib.parse import parse_qs, unquote, urlencode, urlsplit
from urllib.request import Request, urlopen

from domain_directory_fixture import CHECKOUT_PAGES, PURCHASE_FIELDS, PURCHASE_SITES, domain_directory_fixture


PORT = 18779
PASSWORD_ENDPOINTS = {'23.6': '/oauth2/token', '23.7': '/wp-login.php?action=login-endpoint'}
EMAIL = 'domain-runner@example.test'
USERNAME = 'ltb-domain-runner'
PASSWORD = 'ltb-local-jetpack-only'
ACCOUNT = {
    'ID': 7101,
    'display_name': 'Domain Runner',
    'username': USERNAME,
    'email': EMAIL,
    'primary_blog': 701,
    'primary_blog_url': 'https://paid.example/blog/',
    'primary_blog_is_jetpack': False,
    'email_verified': True,
    'verified': True,
    'site_count': 3,
    'visible_site_count': 3,
    'language': 'en',
    'avatar_URL': '',
    'profile_URL': '',
}
ACCOUNT_SETTINGS = {
    'user_login': USERNAME,
    'display_name': ACCOUNT['display_name'],
    'first_name': 'Domain',
    'last_name': 'Runner',
    'description': '',
    'new_user_email': '',
    'user_URL': '',
    'avatar_URL': '',
    'primary_site_ID': ACCOUNT['primary_blog'],
    'two_step_enabled': False,
    'user_email_change_pending': False,
    'user_login_can_be_changed': False,
    'tracks_opt_out': True,
}
PUBLIC_MOBILE_CONFIG = {'/wpcom/v2/mobile/feature-flags', '/wpcom/v2/mobile/remote-config'}
AUTHENTICATED_ACCOUNT_READS = {
    '/rest/v1.1/me', '/rest/v1.1/me/settings', '/rest/v1.1/me/sites/features', '/rest/v1.1/me/sites', '/rest/v1.2/me/sites',
    '/rest/v1.2/read/following/mine',
}
AUTHENTICATED_DOMAIN_READS = {
    '/rest/v1.1/all-domains', '/rest/v1.1/domain-checkout', '/rest/v1.1/domain-details',
    '/rest/v1.1/products', '/rest/v1.1/domains/suggestions',
}


@contextmanager
def android_cloud_fixture(evidence, port=PORT, *, source_tag='23.6'):
    password_endpoint = PASSWORD_ENDPOINTS[source_tag]
    token = 'ltb-domain-' + secrets.token_urlsafe(24)
    settings = ACCOUNT_SETTINGS.copy()
    identity = {'authOptions': 0, 'validCredentials': 0, 'rejectedCredentials': 0, 'accountReads': 0,
                'siteReads': 0, 'deniedRequests': 0, 'publicMobileConfigReads': {}, 'unsupportedRoutes': 0,
                'passwordEndpoint': password_endpoint, 'passwordRequests': 0, 'settingsReads': 0,
                'settingsWrites': 0, 'subscriptionReads': 0, 'localizedRequests': 0,
                'webCheckoutStarts': 0, 'webCheckoutCompletions': 0, 'webCheckoutDenied': 0}
    evidence['identity'] = identity
    with domain_directory_fixture(None, evidence.setdefault('domains', {})) as domains:
        origin = f"http://127.0.0.1:{domains['port']}"

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *_):
                pass

            def reply(self, status, value):
                self.send_body(status, json.dumps(value).encode(), 'application/json')

            def send_body(self, status, body, content_type, cookie=None):
                self.send_response(status)
                self.send_header('Content-Type', content_type)
                self.send_header('Content-Length', str(len(body)))
                self.send_header('Cache-Control', 'no-store')
                if cookie is not None:
                    self.send_header('Set-Cookie', cookie)
                self.end_headers()
                self.wfile.write(body)

            def authorized(self):
                presented = self.headers.get('Authorization', '')
                if secrets.compare_digest(presented.encode(), ('Bearer ' + token).encode()):
                    return True
                identity['deniedRequests'] += 1
                self.reply(401, {'error': 'authorization_required'})
                return False

            def unsupported(self):
                identity['unsupportedRoutes'] += 1
                self.reply(404, {'error': 'unsupported_fixture_route'})

            def read_body(self):
                try:
                    length = int(self.headers.get('Content-Length', '0'))
                    if not 0 < length <= 8192:
                        raise ValueError('Invalid fixture body length')
                    return self.rfile.read(length)
                except ValueError:
                    self.reply(400, {'error': 'invalid_request'})
                    return None

            def service_query(self, raw):
                query = parse_qs(raw, keep_blank_values=True)
                locale = query.pop('locale', None)
                if locale is not None:
                    if len(locale) != 1 or not re.fullmatch(r'[A-Za-z]{2,3}(?:[-_][A-Za-z0-9]{2,8})*', locale[0]):
                        self.reply(400, {'error': 'invalid_request_locale'})
                        return None
                    identity['localizedRequests'] += 1
                return query

            def domain_request(self, method, path, *, body=None, query=None, content_type='application/json'):
                suffix = path + ('?' + urlencode(query, doseq=True) if query else '')
                request = Request(origin + suffix, data=body, headers={'Content-Type': content_type}, method=method)
                try:
                    response = urlopen(request, timeout=5)
                except HTTPError as error:
                    response = error
                with response:
                    return response.status, response.read()

            def forward(self, body=None, query=None):
                path = urlsplit(self.path)
                if not path.path.startswith('/rest/v1.1/') or path.scheme or path.netloc:
                    self.unsupported()
                    return
                if query is None:
                    query = self.service_query(path.query)
                    if query is None:
                        return
                status, result = self.domain_request(self.command, path.path.rstrip('/'), body=body, query=query,
                                                     content_type=self.headers.get('Content-Type', 'application/json'))
                if status >= 400:
                    self.reply(status, {'error': 'domain_service_error'})
                    return
                self.send_body(status, result, 'application/json')

            def deny_web_checkout(self, status):
                identity['webCheckoutDenied'] += 1
                self.reply(status, {'error': 'checkout_not_authorized'})

            def open_web_checkout(self, body):
                try:
                    form = parse_qs(body.decode('utf8'), keep_blank_values=True, strict_parsing=True)
                except (ValueError, UnicodeError):
                    self.deny_web_checkout(400)
                    return
                authorization = form.get('authorization', [])
                if (form.get('log') != [USERNAME] or form.get('pwd') != [''] or len(authorization) != 1
                        or not secrets.compare_digest(authorization[0].encode(), ('Bearer ' + token).encode())):
                    self.deny_web_checkout(401)
                    return
                redirect = form.get('redirect_to', [])
                pending = [key for key, cart in domains['carts'].items()
                           if not cart.get('opened') and not cart['outcome'] and redirect == [CHECKOUT_PAGES[cart['site']][0]]]
                if len(pending) != 1:
                    self.deny_web_checkout(409)
                    return
                key = pending[0]
                status, result = self.domain_request('GET', '/rest/v1.1/domain-checkout',
                                                     query={'cart': key, 'url': redirect[0]})
                if status != 200:
                    self.deny_web_checkout(status)
                    return
                identity['webCheckoutStarts'] += 1
                self.send_body(200, json.loads(result)['html'].encode('utf8'), 'text/html; charset=utf-8',
                               cookie=f'ltb_checkout={key}; Path=/checkout/; HttpOnly; SameSite=Strict')

            def finish_web_checkout(self, query):
                try:
                    cookie = SimpleCookie(self.headers.get('Cookie', '')).get('ltb_checkout')
                except CookieError:
                    cookie = None
                key = cookie.value if cookie else ''
                cart = domains['carts'].get(key)
                proof = query.get('proof', [])
                if not cart or cart['outcome'] or set(query) != {'proof'} or len(proof) != 1:
                    self.deny_web_checkout(403)
                    return
                payload = {'cart': key, 'domain': cart['domain'], 'proof': proof[0], 'outcome': 'completed'}
                status, _ = self.domain_request('POST', '/rest/v1.1/domain-checkout-result', body=json.dumps(payload).encode())
                if status != 200:
                    self.deny_web_checkout(status)
                    return
                identity['webCheckoutCompletions'] += 1
                self.send_body(200, b'<!doctype html><title>Checkout completed</title>', 'text/html',
                               cookie='ltb_checkout=; Path=/checkout/; Max-Age=0; HttpOnly; SameSite=Strict')

            def do_POST(self):
                body = self.read_body()
                if body is None:
                    return
                if self.path == password_endpoint:
                    identity['passwordRequests'] += 1
                    try:
                        form = parse_qs(body.decode('utf8'))
                    except UnicodeDecodeError:
                        self.reply(400, {'error': 'invalid_request'})
                        return
                    if (form.get('grant_type') != ['password'] or form.get('username') not in ([EMAIL], [USERNAME])
                            or form.get('password') != [PASSWORD]):
                        identity['rejectedCredentials'] += 1
                        self.reply(400, {'error': 'invalid_request', 'error_description': 'Incorrect username or password.'})
                        return
                    if source_tag == '23.7' and (form.get('get_bearer_token') != ['true'] or
                                                 form.get('wpcom_supports_2fa') != ['true']):
                        self.reply(400, {'error': 'invalid_request', 'error_description': 'Missing login endpoint flags.'})
                        return
                    identity['validCredentials'] += 1
                    result = {'data': {'bearer_token': token}} if source_tag == '23.7' else {
                        'access_token': token, 'token_type': 'bearer', 'blog_id': 701,
                        'blog_url': ACCOUNT['primary_blog_url'], 'scope': 'global'}
                    self.reply(200, result)
                    return
                if source_tag == '23.7' and self.path == '/wp-login.php':
                    self.open_web_checkout(body)
                    return
                path = urlsplit(self.path).path.rstrip('/')
                if path == '/rest/v1.1/me/settings':
                    if not self.authorized():
                        return
                    try:
                        changes = json.loads(body)
                    except (ValueError, UnicodeError):
                        changes = None
                    if not isinstance(changes, dict) or set(changes) != {'tracks_opt_out'} or not isinstance(
                            changes['tracks_opt_out'], bool):
                        self.reply(400, {'error': 'unsupported_settings_change'})
                        return
                    settings.update(changes)
                    identity['settingsWrites'] += 1
                    self.reply(200, changes)
                    return
                if path != '/rest/v1.1/domain-checkout-result' and not re.fullmatch(
                        r'/rest/v1\.1/me/shopping-cart/(no-site|[1-9][0-9]*)', path):
                    self.unsupported()
                    return
                if self.authorized():
                    self.forward(body)

            def do_GET(self):
                url = urlsplit(self.path)
                path = url.path.rstrip('/')
                if source_tag == '23.7' and url.path == '/checkout/thank-you/':
                    self.finish_web_checkout(parse_qs(url.query, keep_blank_values=True))
                    return
                if path in PUBLIC_MOBILE_CONFIG:
                    reads = identity['publicMobileConfigReads']
                    reads[path] = reads.get(path, 0) + 1
                    self.reply(200, {})
                    return
                auth = re.fullmatch(r'/rest/v1\.1/users/([^/]+)/auth-options', path)
                if auth:
                    identity['authOptions'] += 1
                    if unquote(auth[1]).lower() in (EMAIL, USERNAME):
                        self.reply(200, {'passwordless': False, 'email_verified': True})
                    else:
                        self.reply(404, {'error': 'unknown_user'})
                    return
                if path not in AUTHENTICATED_ACCOUNT_READS and path not in AUTHENTICATED_DOMAIN_READS:
                    self.unsupported()
                    return
                if not self.authorized():
                    return
                query = self.service_query(url.query)
                if query is None:
                    return
                if path == '/rest/v1.1/me':
                    identity['accountReads'] += 1
                    self.reply(200, ACCOUNT)
                elif path == '/rest/v1.1/me/settings':
                    identity['settingsReads'] += 1
                    self.reply(200, settings.copy())
                elif path == '/rest/v1.2/read/following/mine':
                    if query != {'meta': ['site']}:
                        self.reply(400, {'error': 'unsupported_fixture_query'})
                        return
                    identity['subscriptionReads'] += 1
                    self.reply(200, {'subscriptions': [], 'total': 0})
                elif path == '/rest/v1.1/me/sites/features':
                    self.reply(200, {'sites': {}})
                elif path in ('/rest/v1.1/me/sites', '/rest/v1.2/me/sites'):
                    identity['siteReads'] += 1
                    if path == '/rest/v1.1/me/sites' and query == {'fields': [PURCHASE_FIELDS]}:
                        self.forward(query=query)
                        return
                    sites = [{'visible': True, 'jetpack': False, 'jetpack_connection': False,
                              'capabilities': {'manage_options': True, 'publish_posts': True},
                              'options': {}, **site} for site in PURCHASE_SITES]
                    self.reply(200, {'sites': sites})
                else:
                    self.forward(query=query)

        with ThreadingHTTPServer(('127.0.0.1', port), Handler) as server:
            worker = threading.Thread(target=server.serve_forever, daemon=True)
            worker.start()
            try:
                yield server.server_port, domains
            finally:
                server.shutdown()
                worker.join()
