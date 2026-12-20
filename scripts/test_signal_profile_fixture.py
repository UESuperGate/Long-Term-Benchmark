"""Real HTTP external-profile/CDN fixture checks; not native crypto evidence."""
import base64
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer
import json
import threading
import unittest
from signal_backend_mock import SignalMockStore, make_handler
from test_signal_websocket_fixture import register, credentials


class ProfileFixture(unittest.TestCase):
    def setUp(self):
        self.store = SignalMockStore()
        self.account = register(self.store, '+12025550134')
        self.server = ThreadingHTTPServer(('127.0.0.1', 0), make_handler(self.store))
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        blob = base64.b64encode(bytes(range(40))).decode()
        self.write = dict(version='a' * 64, name=blob, about=blob, aboutEmoji=blob,
                          phoneNumberSharing=blob, commitment=blob, paymentAddress=blob,
                          avatar=False, sameAvatar=False, badgeIds=[])

    def tearDown(self):
        self.server.shutdown(); self.server.server_close(); self.thread.join(5)
        self.assertFalse(self.thread.is_alive())

    def request(self, method, path, body=None, auth=True, headers=None):
        connection = HTTPConnection(*self.server.server_address, timeout=5)
        try:
            outgoing = credentials(self.account) if auth else {}
            outgoing.update(headers or {})
            if isinstance(body, dict):
                body = json.dumps(body).encode(); outgoing['Content-Type'] = 'application/json'
            connection.request(method, path, body=body, headers=outgoing)
            response = connection.getresponse(); return response.status, response.read()
        finally:
            connection.close()

    def read_profile(self):
        status, body = self.request('GET', '/v1/profile/' + self.account[0] + '/' + self.write['version'])
        self.assertEqual(status, 200); return json.loads(body)

    def form(self):
        self.write.update(avatar=True, sameAvatar=False)
        status, body = self.request('PUT', '/v1/profile', self.write)
        self.assertEqual(status, 200); return json.loads(body)

    def multipart(self, form, data, duplicate=False):
        fields = [('acl', form['acl']), ('key', form['key']), ('policy', form['policy']),
                  ('Content-Type', 'image/jpeg'), ('x-amz-algorithm', form['algorithm']),
                  ('x-amz-credential', form['credential']), ('x-amz-date', form['date']),
                  ('x-amz-signature', form['signature'])]
        if duplicate: fields.append(('key', form['key']))
        parts = []
        for name, value in fields:
            parts.append(('--profile-boundary\r\nContent-Disposition: form-data; name="' + name + '"\r\n\r\n' + value + '\r\n').encode())
        parts.extend([b'--profile-boundary\r\nContent-Disposition: form-data; name="file"; filename="file"\r\nContent-Type: image/jpeg\r\n\r\n', data, b'\r\n--profile-boundary--\r\n'])
        return self.request('POST', '/', b''.join(parts), auth=False,
                            headers={'Content-Type': 'multipart/form-data; boundary=profile-boundary'})

    def test_authenticated_http_profile_roundtrip_and_rejection(self):
        self.assertEqual(self.request('PUT', '/v1/profile', self.write, auth=False)[0], 401)
        self.assertEqual(self.request('PUT', '/v1/profile', self.write)[0], 200)
        profile = self.read_profile()
        for field in ['name', 'about', 'aboutEmoji', 'phoneNumberSharing', 'paymentAddress']:
            self.assertEqual(profile[field], self.write[field])
        self.assertIsNone(profile['avatar'])

    def test_original_multipart_fields_store_only_opaque_binary_and_keep_or_remove_avatar(self):
        form = self.form(); opaque = bytes(range(256)) + b'\0\xff\r\n'
        self.assertEqual(self.multipart(form, opaque)[0], 204)
        self.assertEqual(self.read_profile()['avatar'], form['key'])
        self.assertEqual(self.request('GET', '/' + form['key'], auth=False), (200, opaque))
        self.write.update(sameAvatar=True)
        self.assertEqual(self.request('PUT', '/v1/profile', self.write)[0], 200)
        self.assertEqual(self.read_profile()['avatar'], form['key'])
        self.write.update(avatar=False, sameAvatar=False)
        self.assertEqual(self.request('PUT', '/v1/profile', self.write)[0], 200)
        self.assertIsNone(self.read_profile()['avatar'])

    def test_bad_signed_form_and_duplicate_multipart_do_not_publish(self):
        form = self.form(); bad = dict(form, signature='wrong')
        self.assertEqual(self.multipart(bad, bytes(28))[0], 403)
        self.assertEqual(self.multipart(form, bytes(28), duplicate=True)[0], 400)
        self.assertEqual(self.multipart(form, bytes(27))[0], 400)
        self.assertIsNone(self.read_profile()['avatar'])
        self.assertEqual(self.store.profile_avatar_objects, {})


if __name__ == '__main__':
    unittest.main()
