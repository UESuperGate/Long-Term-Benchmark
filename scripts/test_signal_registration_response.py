"""Controlled service contract tests; public key shapes are fixtures, not crypto proof."""
import base64
import json
import unittest

from signal_backend_mock import SignalMockStore, STUB_VERIFY_CODE, signal_public_bytes


def fixture_request(session_id):
    encode = lambda data: base64.b64encode(data).decode().rstrip('=')
    body = {'sessionId': session_id, 'requireAtomic': True,
            'accountAttributes': {'registrationId': 17, 'pniRegistrationId': 19}}
    for index, namespace in enumerate(('aci', 'pni')):
        body[namespace + 'IdentityKey'] = encode(bytes([5]) + bytes([index + 1]) * 32)
        for ordinal, suffix, size, kind in ((0, 'SignedPreKey', 33, 5),
                                          (1, 'PqLastResortPreKey', 1569, 8)):
            body[namespace + suffix] = {
                'keyId': 1, 'publicKey': encode(bytes([kind]) + bytes([index + 3 + ordinal * 2]) * (size - 1)),
                'signature': encode(bytes([7]) * 64)}
    return body


class RegistrationResponseContract(unittest.TestCase):
    def setUp(self):
        self.store = SignalMockStore()
        self.credentials = ('+15551234567', 'fixture-device-secret')
        self.session = self.store.start_session(self.credentials[0])['sessionId']
        self.body = fixture_request(self.session)

    def verify_session(self):
        self.assertEqual(self.store.request_code(self.session)[0], 200)
        self.assertEqual(self.store.verify(self.session, STUB_VERIFY_CODE)[0], 200)

    def test_required_nullable_fields_survive_json_and_retry(self):
        self.verify_session()
        status, result = self.store.register_with_keys(self.body, self.credentials)
        self.assertEqual(status, 200)
        wire = json.loads(json.dumps(result))
        self.assertEqual(set(wire), {'uuid', 'pni', 'number', 'usernameHash',
                                   'usernameLinkHandle', 'storageCapable',
                                   'entitlements', 'reregistration'})
        for field in ('usernameHash', 'usernameLinkHandle', 'entitlements'):
            self.assertIsNone(wire[field])
        self.assertIs(wire['reregistration'], False)
        self.assertEqual(self.store.register_with_keys(self.body, self.credentials), (200, result))
        self.assertEqual(len(self.store.accounts), 1)

    def test_unverified_registration_cannot_create_account(self):
        self.assertEqual(self.store.register_with_keys(self.body, self.credentials)[0], 403)
        self.assertFalse(self.store.accounts)

    def test_changed_device_password_cannot_rebind(self):
        self.verify_session()
        self.assertEqual(self.store.register_with_keys(self.body, self.credentials)[0], 200)
        self.assertEqual(self.store.register_with_keys(self.body, (self.credentials[0], 'changed'))[0], 401)
        self.assertEqual(len(self.store.accounts), 1)

    def test_modern_padded_signatures_retry_the_same_public_bundle(self):
        self.verify_session()
        expected = self.store.register_with_keys(self.body, self.credentials)
        self.assertEqual(expected[0], 200)
        modern = json.loads(json.dumps(self.body))
        for namespace in ('aci', 'pni'):
            for suffix in ('SignedPreKey', 'PqLastResortPreKey'):
                row = modern[namespace + suffix]
                row['signature'] = base64.b64encode(base64.b64decode(row['signature'] + '==')).decode()
        self.assertEqual(self.store.register_with_keys(modern, self.credentials), expected)
        self.assertEqual(len(self.store.accounts), 1)

    def test_base64_rejects_partial_padding_and_nonzero_unused_bits(self):
        canonical = base64.b64encode(bytes([7]) * 64).decode()
        self.assertEqual(signal_public_bytes(canonical, 64), bytes([7]) * 64)
        self.assertEqual(signal_public_bytes(canonical.rstrip('='), 64), bytes([7]) * 64)
        for invalid in (canonical[:-1], canonical[:-3] + 'x==', canonical + '=', ' ' + canonical):
            with self.subTest(invalidLength=len(invalid)):
                with self.assertRaises(ValueError):
                    signal_public_bytes(invalid, 64)

    def test_modern_registration_int32_ids_are_an_explicit_version_boundary(self):
        self.verify_session()
        for namespace in ('aci', 'pni'):
            for suffix in ('SignedPreKey', 'PqLastResortPreKey'):
                self.body[namespace + suffix]['keyId'] = 0x7FFFFFFE
        self.assertEqual(self.store.register_with_keys(self.body, self.credentials)[0], 400)
        modern = SignalMockStore(registration_prekey_id_limit=0x7FFFFFFF)
        sid = modern.start_session(self.credentials[0])['sessionId']
        modern.request_code(sid); modern.verify(sid, STUB_VERIFY_CODE)
        self.body['sessionId'] = sid
        self.assertEqual(modern.register_with_keys(self.body, self.credentials)[0], 200)
        self.body['aciSignedPreKey']['keyId'] = 0x7FFFFFFF
        self.assertEqual(modern.register_with_keys(self.body, self.credentials)[0], 400)


if __name__ == '__main__':
    unittest.main()
