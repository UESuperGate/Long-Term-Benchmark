"""Serve FluxC-compatible domain responses for the authenticated test adapters."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import re
import secrets
from pathlib import Path
import threading
from urllib.parse import parse_qs, urlsplit

PURCHASE_FIELDS = ('ID,URL,name,description,jetpack,jetpack_connection,visible,is_private,'
                   'options,plan,capabilities,quota,icon,meta,zendesk_site_meta,organization_id,'
                   'was_ecommerce_trial,single_user_site')
PURCHASE_SITES = [
    {'ID': 701, 'URL': 'https://paid.example/blog/', 'name': 'Paid site', 'plan': {'is_free': False}},
    {'ID': 702, 'URL': 'https://free.example/', 'name': 'Free site', 'plan': {'is_free': True}},
    {'ID': 703, 'URL': 'https://viewer.example/', 'name': 'Read-only site',
     'capabilities': {'manage_options': False}},
]
CHECKOUT_PAGES = {
    0: ('https://wordpress.com/checkout/no-site?isDomainOnly=1', 'Domain test checkout'),
    701: ('https://wordpress.com/checkout/paid.example/blog', 'Domain test checkout'),
    702: ('https://wordpress.com/plans/yearly/free.example?domainAndPlanPackage=true&jetpackAppPlans=true',
          'Domain test plans'),
}


@contextmanager
def domain_directory_fixture(private_site, evidence):
    state = {'status': 503, 'domains': [], 'queries': [], 'suggestionQueries': [], 'suggestionFailures': [],
             'failNextSuggestion': False, 'catalogReads': 0, 'detailRequests': [],
             'cartRequests': [], 'deniedCartSites': [], 'carts': {}, 'failNextCart': False, 'checkoutReads': [],
             'purchaseSitesReads': 0}

    class Handler(BaseHTTPRequestHandler):
        def reply(self, status, payload):
            body = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            try:
                size = int(self.headers['Content-Length'])
                if not 0 < size <= 8192:
                    raise ValueError('unexpected body size')
                fields = json.loads(self.rfile.read(size))
                if not isinstance(fields, dict):
                    raise ValueError('expected an object')
            except (TypeError, ValueError, KeyError):
                self.send_error(400)
                return
            scope = re.fullmatch(r'/rest/v1.1/me/shopping-cart/(no-site|[1-9][0-9]*)', self.path)
            if scope:
                products = fields.get('products', [])
                if fields.get('temporary') is not False or not isinstance(products, list) or len(products) != 1 or not isinstance(products[0], dict):
                    self.send_error(400)
                    return
                product = products[0]
                name = product.get('meta')
                if product.get('product_id') != state.get('productId', 8) or not isinstance(name, str) or not re.fullmatch(r'[a-z]+\.example', name) or product.get('extra') != {'privacy': True}:
                    self.send_error(400)
                    return
                site = 0 if scope[1] == 'no-site' else int(scope[1])
                if site not in CHECKOUT_PAGES:
                    state['deniedCartSites'].append(site)
                    self.send_error(403)
                    return
                state['cartRequests'].append({'site': site, 'body': fields})
                if state['failNextCart']:
                    state['failNextCart'] = False
                    self.send_error(503)
                    return
                key = secrets.token_hex(16)
                state['carts'][key] = {'domain': product['meta'], 'site': site, 'proof': secrets.token_hex(16),
                                       'cancelProof': secrets.token_hex(16), 'outcome': ''}
                self.reply(200, {'blog_id': site, 'cart_key': key, 'products': products})
                return
            if self.path == '/rest/v1.1/domain-checkout-result':
                key = fields.get('cart', '')
                cart = state['carts'].get(key)
                outcome = fields.get('outcome')
                if not cart or not cart.get('opened') or fields.get('domain') != cart['domain'] or outcome not in ('completed', 'canceled'):
                    self.send_error(409)
                    return
                proof = fields.get('proof')
                allowed_proofs = (cart['proof'],) if outcome == 'completed' else ('', cart['cancelProof'])
                if proof not in allowed_proofs or cart['outcome'] not in ('', outcome):
                    self.send_error(409)
                    return
                cart['outcome'] = outcome
                cart['returnedOutcome'] = bool(proof)
                self.reply(200, {'cart_key': key, 'domain': cart['domain'], 'outcome': outcome})
                return
            self.send_error(404)

        def do_GET(self):
            target = urlsplit(self.path)
            query = parse_qs(target.query)
            if target.path == '/rest/v1.1/all-domains' and query == {'no_wpcom': ['true'], 'resolve_status': ['true']}:
                state['queries'].append(query)
                payload = {'domains': state['domains']}
                status = state['status']
            elif target.path == '/rest/v1.1/me/sites' and query == {'fields': [PURCHASE_FIELDS]}:
                state['purchaseSitesReads'] += 1
                payload = {'sites': [
                    {'visible': True, 'jetpack_connection': False, 'capabilities': {'manage_options': True}, **site}
                    for site in PURCHASE_SITES
                ]}
                status = 200
            elif target.path == '/rest/v1.1/domain-checkout':
                key = query.get('cart', [''])[0]
                address = query.get('url', [''])[0]
                cart = state['carts'].get(key)
                if not cart or cart['outcome'] or address != CHECKOUT_PAGES[cart['site']][0]:
                    self.send_error(404)
                    return
                state['checkoutReads'].append({'domain': cart['domain'], 'site': cart['site'], 'url': address})
                cart['opened'] = True
                payload = {'html': '<!doctype html><meta charset="utf-8"><h1>' + CHECKOUT_PAGES[cart['site']][1] + '</h1>'
                           '<a href="/checkout/thank-you/?proof=' + cart['proof'] + '">Finish test checkout</a>'
                           '<p><a href="/checkout/canceled/?proof=' + cart['cancelProof'] + '">Cancel test checkout</a></p>'}
                status = 200
            elif target.path == '/rest/v1.1/domain-details' and len(query.get('url', [])) == 1:
                address = query['url'][0]
                base = 'https://wordpress.com/domains/manage/all/' + state.get('detailDomain', 'alpha.example') + '/edit/'
                if address == base + 'alpha-site':
                    page = ('<h1>Alpha domain details</h1><a href="contact">Open contact details</a>')
                elif address == base + 'contact':
                    page = ('<h1>Alpha contact details</h1><a href="http://wordpress.com/">Open insecure link</a>'
                            '<p><a href="https://google.com/domains/manage/all/some.domain/edit/contact">Open external origin</a></p>'
                            '<p><a href="https://wordpress.com/domains/manage/all/other.domain/edit/contact">Open other domain</a></p>')
                elif address == 'https://wordpress.com/domains/manage/all/other.domain/edit/contact':
                    page = '<h1>Other domain contact details</h1>'
                else:
                    self.send_error(404)
                    return
                state['detailRequests'].append(address)
                payload = {'html': '<!doctype html><meta charset="utf-8">' + page}
                status = 200
            elif target.path == '/rest/v1.1/products' and query == {'type': ['domains']}:
                state['catalogReads'] += 1
                payload = {'domain-example': {'product_id': state.get('productId', 8), 'combined_sale_cost_display': state.get('salePrice', '$5.00')}}
                status = 200
            elif target.path == '/rest/v1.1/domains/suggestions' and self.is_suggestion_query(query):
                name = query['query'][0]
                state['suggestionQueries'].append(name)
                payload = [] if name == 'empty' else [
                    {'product_id': state.get('productId', 8), 'domain_name': name + '.example', 'cost': state.get('proposalCost', '$20.00'), 'is_free': False,
                     'relevance': 5.0, 'supports_privacy': True},
                    {'product_id': 9, 'domain_name': name + '.free.example', 'cost': '$0.00', 'is_free': True,
                     'relevance': 9.0, 'supports_privacy': False},
                ]
                failed = name == 'error' or state['failNextSuggestion']
                if failed:
                    state['suggestionFailures'].append(name)
                    state['failNextSuggestion'] = False
                status = 503 if failed else 200
            else:
                self.send_error(400)
                return
            self.reply(status, payload)

        @staticmethod
        def is_suggestion_query(query):
            return len(query.get('query', [])) == 1 and {k: v for k, v in query.items() if k != 'query'} == {
                'quantity': ['20'], 'only_wordpressdotcom': ['false'], 'include_wordpressdotcom': ['false'],
                'include_dotblogsubdomain': ['false'],
            }

        def log_message(self, *_):
            pass

    with ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server:
        state['port'] = server.server_port
        target = None
        if private_site is not None:
            source = Path(__file__).with_suffix('.php').read_text(encoding='utf8')
            target = private_site / 'wp-content/mu-plugins/ltb-account-domain-directory.php'
            target.parent.mkdir(exist_ok=True)
            with target.open('x', encoding='utf8') as plugin:
                plugin.write(source.replace('__FIXTURE_PORT__', str(server.server_port)))
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        try:
            worker.start()
            yield state
        finally:
            server.shutdown()
            worker.join()
            if target is not None:
                target.unlink()
            evidence.update({'removed': True, 'queries': state['queries'], 'suggestionQueries': state['suggestionQueries'],
                             'suggestionFailures': state['suggestionFailures'],
                             'catalogReads': state['catalogReads'], 'detailRequests': state['detailRequests'], 'cartRequests': state['cartRequests'],
                             'deniedCartSites': state['deniedCartSites'],
                             'checkoutReads': state['checkoutReads'], 'purchaseSitesReads': state['purchaseSitesReads'],
                             'cartOutcomes': [
                                 {'domain': c['domain'], 'site': c['site'], 'outcome': c['outcome'],
                                  'returnedOutcome': c.get('returnedOutcome', False)}
                                 for c in state['carts'].values()]})
