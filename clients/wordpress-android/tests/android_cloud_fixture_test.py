"""Verify the pinned Jetpack password contracts and token acceptance on loopback."""

import json
import re
import unittest
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from android_cloud_fixture import EMAIL, PASSWORD, android_cloud_fixture
from domain_directory_fixture import CHECKOUT_PAGES


def request(origin, route, *, fields=None, payload=None, token=None):
    body = urlencode(fields).encode() if fields is not None else None
    headers = {'Authorization': 'Bearer ' + token} if token else {}
    if payload is not None:
        body = json.dumps(payload).encode()
        headers['Content-Type'] = 'application/json'
    try:
        response = urlopen(Request(origin + route, headers=headers, data=body), timeout=5)
    except HTTPError as error:
        response = error
    with response:
        return response.status, json.load(response)


class PasswordContractTest(unittest.TestCase):
    def test_version_bound_password_route_and_account_fetch(self):
        token_route = '/oauth2/token'
        login_route = '/wp-login.php?action=login-endpoint'
        for version, route, other in [('23.6', token_route, login_route), ('23.7', login_route, token_route)]:
            with self.subTest(version=version):
                evidence = {}
                with android_cloud_fixture(evidence, port=0, source_tag=version) as (port, _):
                    origin = f'http://127.0.0.1:{port}'
                    fields = {'username': EMAIL, 'password': PASSWORD, 'grant_type': 'password'}
                    self.assertEqual(request(origin, other, fields=fields)[0], 404)
                    if version == '23.7':
                        self.assertEqual(request(origin, route, fields=fields)[0], 400)
                        fields.update(get_bearer_token='true', wpcom_supports_2fa='true')
                    self.assertEqual(request(origin, route, fields={**fields, 'password': 'wrong'})[0], 400)
                    status, result = request(origin, route, fields=fields)
                    self.assertEqual(status, 200)
                    token = result['access_token'] if version == '23.6' else result['data']['bearer_token']
                    self.assertEqual(request(origin, '/rest/v1.1/me')[0], 401)
                    status, account = request(origin, '/rest/v1.1/me', token=token)
                    self.assertEqual(status, 200)
                    self.assertEqual(account['email'], EMAIL)
                    self.assertEqual(request(origin, '/rest/v1.1/me/settings')[0], 401)
                    status, settings = request(origin, '/rest/v1.1/me/settings', token=token)
                    self.assertEqual(status, 200)
                    self.assertEqual(settings['user_login'], account['username'])
                    self.assertEqual(settings['primary_site_ID'], account['primary_blog'])
                self.assertEqual(evidence['identity']['validCredentials'], 1)
                self.assertEqual(evidence['identity']['rejectedCredentials'], 1)
                self.assertEqual(evidence['identity']['passwordEndpoint'], route)
                self.assertEqual(evidence['identity']['settingsReads'], 1)

    def test_authenticated_login_followups_have_state(self):
        evidence = {}
        with android_cloud_fixture(evidence, port=0, source_tag='23.7') as (port, domains):
            origin = f'http://127.0.0.1:{port}'
            status, result = request(origin, '/wp-login.php?action=login-endpoint', fields={
                'username': EMAIL, 'password': PASSWORD, 'grant_type': 'password',
                'get_bearer_token': 'true', 'wpcom_supports_2fa': 'true',
            })
            self.assertEqual(status, 200)
            token = result['data']['bearer_token']
            self.assertEqual(request(origin, '/wpcom/v2/mobile/remote-config/'), (200, {}))
            settings = '/rest/v1.1/me/settings/'
            self.assertEqual(request(origin, settings, payload={'tracks_opt_out': False})[0], 401)
            self.assertEqual(request(origin, settings, payload={'tracks_opt_out': 'false'}, token=token)[0], 400)
            self.assertEqual(request(origin, settings, payload={'user_login': 'another-account'}, token=token)[0], 400)
            self.assertEqual(request(origin, settings, payload={'tracks_opt_out': False}, token=token),
                             (200, {'tracks_opt_out': False}))
            self.assertIs(request(origin, settings, token=token)[1]['tracks_opt_out'], False)
            subscriptions = '/rest/v1.2/read/following/mine/?meta=site'
            self.assertEqual(request(origin, subscriptions)[0], 401)
            self.assertEqual(request(origin, subscriptions, token=token), (200, {'subscriptions': [], 'total': 0}))
            directory = '/rest/v1.1/all-domains/?no_wpcom=true&resolve_status=true&locale=en_US'
            self.assertEqual(request(origin, directory, token=token)[0], 503)
            domains.update(status=200, domains=[{'domain': 'alpha.example'}])
            self.assertEqual(request(origin, directory, token=token), (200, {'domains': [{'domain': 'alpha.example'}]}))
            self.assertEqual(request(origin, directory + '&locale=fr', token=token)[0], 400)
            self.assertEqual(request(origin, directory + '&unrecognized=value', token=token)[0], 400)
            self.assertEqual(len(domains['queries']), 2)
        self.assertEqual(evidence['identity']['settingsWrites'], 1)
        self.assertEqual(evidence['identity']['subscriptionReads'], 1)
        self.assertEqual(evidence['identity']['localizedRequests'], 3)

    def test_webview_checkout_requires_matching_cart_and_proof(self):
        evidence = {}
        with android_cloud_fixture(evidence, port=0, source_tag='23.7') as (port, _):
            origin = f'http://127.0.0.1:{port}'
            status, result = request(origin, '/wp-login.php?action=login-endpoint', fields={
                'username': EMAIL, 'password': PASSWORD, 'grant_type': 'password',
                'get_bearer_token': 'true', 'wpcom_supports_2fa': 'true',
            })
            self.assertEqual(status, 200)
            token = result['data']['bearer_token']
            form = {'log': 'ltb-domain-runner', 'pwd': '', 'redirect_to': CHECKOUT_PAGES[0][0],
                    'authorization': 'Bearer ' + token}
            self.assertEqual(request(origin, '/wp-login.php', fields={**form, 'authorization': 'Bearer wrong'})[0], 401)
            self.assertEqual(request(origin, '/wp-login.php', fields=form)[0], 409)
            payload = {'temporary': False, 'products': [
                {'product_id': 8, 'meta': 'custom.example', 'extra': {'privacy': True}},
            ]}
            self.assertEqual(request(origin, '/rest/v1.1/me/shopping-cart/703', payload=payload, token=token)[0], 403)
            for site, (target, title) in CHECKOUT_PAGES.items():
                with self.subTest(site=site):
                    cart_scope = site or 'no-site'
                    status, cart = request(origin, f'/rest/v1.1/me/shopping-cart/{cart_scope}',
                                           payload=payload, token=token)
                    self.assertEqual(status, 200)
                    self.assertEqual(request(origin, '/wp-login.php', fields={**form, 'redirect_to': 'https://example.test'})[0], 409)
                    with urlopen(Request(origin + '/wp-login.php', data=urlencode({**form, 'redirect_to': target}).encode()),
                                 timeout=5) as page:
                        self.assertEqual(page.status, 200)
                        self.assertIn('HttpOnly', page.headers['Set-Cookie'])
                        cookie = page.headers['Set-Cookie'].split(';', 1)[0]
                        body = page.read().decode('utf8')
                    self.assertIn(title, body)
                    self.assertEqual(cookie, 'ltb_checkout=' + cart['cart_key'])
                    route = re.search(r'href="([^\"]+)"', body)[1]
                    self.assertEqual(request(origin, route)[0], 403)
                    with self.assertRaises(HTTPError) as wrong:
                        urlopen(Request(origin + '/checkout/thank-you/?proof=wrong', headers={'Cookie': cookie}), timeout=5)
                    self.assertEqual(wrong.exception.code, 409)
                    wrong.exception.close()
                    with urlopen(Request(origin + route, headers={'Cookie': cookie}), timeout=5) as done:
                        self.assertEqual(done.status, 200)
                    with self.assertRaises(HTTPError) as replay:
                        urlopen(Request(origin + route, headers={'Cookie': cookie}), timeout=5)
                    self.assertEqual(replay.exception.code, 403)
                    replay.exception.close()
        self.assertEqual(evidence['identity']['webCheckoutStarts'], 3)
        self.assertEqual(evidence['identity']['webCheckoutCompletions'], 3)
        self.assertEqual(evidence['domains']['deniedCartSites'], [703])
        self.assertEqual([cart['outcome'] for cart in evidence['domains']['cartOutcomes']], ['completed'] * 3)


class ExactContractProductTest(unittest.TestCase):
    def test_fixture_accepts_the_canonical_product_without_rewriting_client_requests(self):
        from domain_directory_fixture import domain_directory_fixture
        evidence = {}
        with domain_directory_fixture(None, evidence) as state:
            state.update(productId=42, proposalCost='$12', salePrice='', failNextCart=True)
            origin = 'http://127.0.0.1:' + str(state['port'])
            query = urlencode({'query':'retry','quantity':20,'only_wordpressdotcom':'false',
                'include_wordpressdotcom':'false','include_dotblogsubdomain':'false'})
            status, proposals = request(origin, '/rest/v1.1/domains/suggestions?' + query)
            self.assertEqual(status, 200)
            self.assertEqual(proposals[0]['product_id'], 42)
            self.assertEqual(proposals[0]['cost'], '$12')
            cart = {'temporary':False,'products':[{'product_id':42,'meta':'retry.example','extra':{'privacy':True}}]}
            # The first HTTP 503 has an HTML error body, so inspect it without JSON decoding.
            try:
                urlopen(Request(origin + '/rest/v1.1/me/shopping-cart/no-site', data=json.dumps(cart).encode(), headers={'Content-Type':'application/json'}), timeout=5)
                self.fail('Expected a configured 503')
            except HTTPError as error:
                self.assertEqual(error.code, 503)
                error.close()
            status, result = request(origin, '/rest/v1.1/me/shopping-cart/no-site', payload=cart)
            self.assertEqual(status, 200)
            self.assertEqual(result['products'], cart['products'])
            self.assertEqual(len(state['cartRequests']), 2)
            self.assertEqual(state['cartRequests'][0], state['cartRequests'][1])


if __name__ == '__main__':
    unittest.main()
