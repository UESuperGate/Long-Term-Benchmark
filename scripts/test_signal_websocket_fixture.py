"""Exercise the controlled Signal WebSocket on a real loopback connection."""
import base64
from http.client import HTTPConnection
import json
import threading
import time
import unittest
from http.server import ThreadingHTTPServer
from urllib.parse import urlsplit

from websockets.exceptions import InvalidStatus
from websockets.sync.client import connect

from signal_backend_mock import STUB_VERIFY_CODE, SignalMockStore, make_handler
from signal_websocket_fixture import field, read_fields


def credentials(account: tuple[str, str]) -> dict[str, str]:
    return {"Authorization": "Basic " + base64.b64encode(":".join(account).encode()).decode()}


def register(store: SignalMockStore, number: str) -> tuple[str, str]:
    sid = store.start_session(number)["sessionId"]
    store.request_code(sid)
    store.verify(sid, STUB_VERIFY_CODE)

    def public_record(prefix, size, marker):
        return base64.b64encode(bytes([prefix]) + bytes([marker]) * (size - 1)).decode().rstrip("=")

    body = {"sessionId": sid, "requireAtomic": True,
            "accountAttributes": {"registrationId": 128, "pniRegistrationId": 256}}
    for index, namespace in enumerate(("aci", "pni")):
        body[namespace + "IdentityKey"] = public_record(5, 33, index * 3)
        body[namespace + "SignedPreKey"] = {"keyId": 10, "publicKey": public_record(5, 33, index * 3 + 1),
                                             "signature": public_record(0, 64, index)}
        body[namespace + "PqLastResortPreKey"] = {"keyId": 11, "publicKey": public_record(8, 1569, index * 3 + 2),
                                                 "signature": public_record(0, 64, index + 2)}
    status, account = store.register_with_keys(body, (number, "controlled-password"))
    assert status == 200, account
    return account["uuid"], "controlled-password"


def request_response(socket, verb, path, request_id, body=None):
    request = field(1, verb) + field(2, path) + field(4, request_id)
    if body is not None:
        request += field(3, json.dumps(body))
    socket.send(field(1, 1) + field(2, request))
    response = read_fields(socket.recv(timeout=4))
    assert response[1] == 2
    result = read_fields(response[3])
    assert result[1] == request_id
    return result


def send_request(socket, verb, path, request_id, body=None):
    return request_response(socket, verb, path, request_id, body)[2]


def receive_request(socket):
    data = read_fields(socket.recv(timeout=4))
    assert data[1] == 1
    return read_fields(data[2])


class SignalWebSocketRegression(unittest.TestCase):
    def test_opt_in_server_receipt_follows_actual_delivery_ack_and_does_not_loop(self):
        self.store.server_delivery_receipts = True
        with connect(self.uri, additional_headers=credentials(self.sender)) as sender, \
             connect(self.uri, additional_headers=credentials(self.receiver)) as receiver:
            self.assertEqual(receive_request(sender)[2], b'/api/v1/queue/empty')
            self.assertEqual(receive_request(receiver)[2], b'/api/v1/queue/empty')
            self.assertEqual(send_request(sender, 'PUT', self.destination, 71, self.body), 200)
            delivered = receive_request(receiver)
            receiver.send(field(1,2)+field(3,field(1,delivered[4])+field(2,200)))
            receipt = receive_request(sender)
            envelope = read_fields(receipt[3])
            self.assertEqual(envelope[1],5)
            self.assertEqual(envelope[5],self.body['timestamp'])
            self.assertEqual(envelope[8],b'')
            self.assertEqual(envelope[11],self.receiver[0].encode())
            sender.send(field(1,2)+field(3,field(1,receipt[4])+field(2,200)))
            deadline=time.monotonic()+3
            while self.store.receive_messages(None,self.sender)[1]['messages'] and time.monotonic()<deadline:
                time.sleep(0.05)
            self.assertEqual(self.store.receive_messages(None,self.sender)[1]['messages'],[])
            self.assertEqual(self.store.receive_messages(None,self.receiver)[1]['messages'],[])

    def setUp(self):
        self.store = SignalMockStore()
        self.sender = register(self.store, "+12025550132")
        self.receiver = register(self.store, "+12025550133")
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(self.store, websocket=True))
        self.worker = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.worker.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.worker.join)
        self.addCleanup(self.server.shutdown)
        self.uri = f"ws://127.0.0.1:{self.server.server_port}/v1/websocket/"
        self.destination = f"/v1/messages/{self.receiver[0]}?story=false"
        self.ciphertext = b"test fixture opaque bytes"
        self.body = {"destination": self.receiver[0], "timestamp": 1234, "online": False, "urgent": True,
                     "messages": [{"type": 3, "destinationDeviceId": 1, "destinationRegistrationId": 128,
                                   "content": base64.b64encode(self.ciphertext).decode()}]}

    def test_upgrade_rejects_wrong_device_password_and_anonymous_send(self):
        with self.assertRaises(InvalidStatus) as rejected:
            connect(self.uri, additional_headers=credentials((self.receiver[0], "incorrect")))
        self.assertEqual(rejected.exception.response.status_code, 401)
        with connect(self.uri) as anonymous:
            self.assertEqual(send_request(anonymous, "GET", "/v1/keepalive", 8), 200)
            self.assertEqual(send_request(anonymous, "PUT", self.destination, 9, self.body), 401)
        self.assertEqual(self.store.receive_messages(None, self.receiver)[1]["messages"], [])

    def test_envelope_is_replayed_until_matching_ack_and_isolated_by_account(self):
        with connect(self.uri, additional_headers=credentials(self.sender)) as sender:
            self.assertEqual(receive_request(sender)[2], b"/api/v1/queue/empty")
            self.assertEqual(send_request(sender, "PUT", self.destination, 20, self.body), 200)
            self.assertEqual(send_request(sender, "PUT", self.destination, 21, self.body), 200)
            self.assertEqual(self.store.receive_messages(None, self.sender)[1]["messages"], [])

        with connect(self.uri, additional_headers=credentials(self.receiver)) as receiver:
            delivery = receive_request(receiver)
            self.assertEqual(delivery[2], b"/api/v1/message")
            first = read_fields(delivery[3])
            self.assertEqual((first[1], first[5], first[7], first[8]), (3, 1234, 1, self.ciphertext))
            self.assertEqual((first[11], first[13]), (self.sender[0].encode(), self.receiver[0].encode()))
            self.assertGreater(first[10], 1234)
            receiver.send(field(1, 2) + field(3, field(1, delivery[4] + 100) + field(2, 200)))
            self.assertEqual(send_request(receiver, "GET", "/v1/keepalive", 22), 200)
            self.assertEqual(len(self.store.receive_messages(None, self.receiver)[1]["messages"]), 1)

        with connect(self.uri, additional_headers=credentials(self.receiver)) as receiver:
            delivery = receive_request(receiver)
            self.assertEqual(read_fields(delivery[3]), first)
            receiver.send(field(1, 2) + field(3, field(1, delivery[4]) + field(2, 200)))
            self.assertEqual(receive_request(receiver)[2], b"/api/v1/queue/empty")
            self.assertEqual(self.store.receive_messages(None, self.receiver)[1]["messages"], [])

    def test_profile_accepts_only_authenticated_opaque_fixture_write(self):
        encoded = base64.b64encode(bytes(range(28))).decode()
        profile = {name: encoded for name in ("name", "about", "aboutEmoji", "phoneNumberSharing", "commitment")}
        profile.update(version="fixture-version", avatar=False)
        with connect(self.uri) as anonymous:
            self.assertEqual(send_request(anonymous, "PUT", "/v1/profile", 31, profile), 401)
        with connect(self.uri, additional_headers=credentials(self.receiver)) as receiver:
            self.assertEqual(receive_request(receiver)[2], b"/api/v1/queue/empty")
            self.assertEqual(send_request(receiver, "PUT", "/v1/profile", 32, {**profile, "name": "plain name"}), 400)
            self.assertEqual(send_request(receiver, "PUT", "/v1/profile", 33, profile), 200)
            self.assertEqual(send_request(receiver, "GET", f"/v1/profile/{self.sender[0]}", 34), 200)
            self.assertEqual(send_request(receiver, "GET", "/v1/profile/unknown-account", 35), 404)
        self.assertEqual(self.store.encrypted_profiles, {self.receiver[0]: profile})
        status, public = self.store.get_encrypted_profile(self.sender, self.receiver[0], None)
        self.assertEqual((status, public["uuid"]), (200, self.receiver[0]))
        self.assertNotIn("name", public)
        _, versioned = self.store.get_encrypted_profile(self.sender, self.receiver[0], "fixture-version")
        self.assertEqual(versioned["name"], encoded)
        self.assertNotIn("commitment", versioned)

    def test_attachment_cdn_resumes_and_returns_only_the_uploaded_opaque_file(self):
        self.store.attachment_origin = f"http://127.0.0.1:{self.server.server_port}"
        form_path = "/v4/attachments/form/upload"
        with connect(self.uri) as anonymous:
            self.assertEqual(send_request(anonymous, "GET", form_path, 40), 401)
        with connect(self.uri, additional_headers=credentials(self.sender)) as sender:
            self.assertEqual(receive_request(sender)[2], b"/api/v1/queue/empty")
            result = request_response(sender, "GET", form_path, 41)
            self.assertEqual(result[2], 200)
            form = json.loads(result[4])
        self.assertEqual(form["cdn"], 2)
        start = urlsplit(form["signedUploadLocation"]).path
        download = "/attachments/" + form["key"]
        client = HTTPConnection("127.0.0.1", self.server.server_port, timeout=5)
        self.addCleanup(client.close)

        def request(method, path, body=None, headers=None):
            client.request(method, path, body=body, headers=headers or {})
            response = client.getresponse()
            return response.status, dict(response.getheaders()), response.read()

        self.assertEqual(request("GET", download)[0], 404)
        self.assertEqual(request("POST", start + "wrong", b"")[0], 404)
        status, headers, _ = request("POST", start, b"")
        self.assertEqual(status, 201)
        upload = urlsplit(headers["Location"]).path
        status, headers, _ = request("PUT", upload, b"", {"Content-Range": "bytes */6"})
        self.assertEqual((status, headers["Connection"]), (308, "close"))
        status, headers, _ = request("PUT", upload, b"\x00\xffa", {"Content-Range": "bytes 0-2/6"})
        self.assertEqual((status, headers["Range"]), (308, "bytes=0-2"))
        self.assertEqual(request("PUT", upload, b"", {"Content-Range": "bytes */6"})[1]["Range"], "bytes=0-2")
        self.assertEqual(request("GET", download)[0], 404)
        self.assertEqual(request("PUT", upload, b"bad", {"Content-Range": "bytes 0-2/6"})[0], 409)
        self.assertEqual(request("PUT", upload, b"\x01\x02b", {"Content-Range": "bytes 3-5/6"})[0], 200)
        self.assertEqual(request("PUT", upload, b"\x01\x02b", {"Content-Range": "bytes 3-5/6"})[0], 200)
        self.assertEqual(request("PUT", upload, b"", {"Content-Range": "bytes */6"})[0], 200)
        self.assertEqual(request("PUT", upload, b"", {"Content-Range": "bytes */7"})[0], 409)
        status, _, blob = request("GET", download)
        self.assertEqual((status, blob), (200, b"\x00\xffa\x01\x02b"))
        self.assertEqual(self.store.attachment_downloads, {form["key"]: 1})


if __name__ == "__main__":
    unittest.main()
