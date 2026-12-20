"""Real TLS/H2 loopback tests, not a native Android compatibility claim."""
from pathlib import Path
import json
import base64
import hashlib
import socket
import ssl
import threading
import time
import unittest

from signal_http2_fixture import SignalFixtureHTTPServer, ChatStream
from h2.connection import H2Connection
from h2.config import H2Configuration
from h2.events import ResponseReceived, DataReceived, StreamEnded, TrailersReceived, RemoteSettingsChanged
from h2.settings import SettingCodes
from websockets.protocol import Protocol, Side
from websockets.frames import Frame, Opcode
from signal_backend_mock import SignalMockStore, make_handler
from signal_websocket_fixture import field, read_fields
from test_signal_websocket_fixture import register, credentials

ROOT = Path(__file__).resolve().parents[1]
TLS = ROOT/'work/signal-android-local-tls-20261215'


class RealHttp2Fixture(unittest.TestCase):
    def setUp(self):
        self.store = SignalMockStore()
        self.sender = register(self.store, '+12025550132')
        self.receiver = register(self.store, '+12025550133')
        self.server = SignalFixtureHTTPServer(('127.0.0.1', 0), make_handler(self.store, websocket=True), store=self.store)
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(TLS/'signal-test-certificate.pem', TLS/'signal-test-key.pem')
        tls.minimum_version = ssl.TLSVersion.TLSv1_3
        tls.set_alpn_protocols(['h2', 'http/1.1'])
        self.server.socket = tls.wrap_socket(self.server.socket, server_side=True)
        thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        context = ssl.create_default_context(cafile=str(TLS/'signal-test-certificate.pem'))
        context.set_alpn_protocols(['h2'])
        self.socket = context.wrap_socket(socket.create_connection(self.server.server_address), server_hostname='127.0.0.1')
        self.socket.settimeout(1)
        self.addCleanup(self.socket.close)
        self.assertEqual(self.socket.selected_alpn_protocol(), 'h2')
        self.h2 = H2Connection(config=H2Configuration(client_side=True, header_encoding='utf-8'))
        self.h2.initiate_connection()
        self.socket.sendall(self.h2.data_to_send())
        self.events = []
        self.pump()
        first_settings = next(e for e in self.events if isinstance(e, RemoteSettingsChanged))
        self.assertEqual(first_settings.changed_settings[SettingCodes.ENABLE_CONNECT_PROTOCOL].new_value, 1)

    def pump(self):
        data = self.socket.recv(65536)
        if not data:
            raise AssertionError('Server closed H2 connection')
        for event in self.h2.receive_data(data):
            self.events.append(event)
            if isinstance(event, DataReceived):
                self.h2.acknowledge_received_data(event.flow_controlled_length, event.stream_id)
        outgoing = self.h2.data_to_send()
        if outgoing:
            self.socket.sendall(outgoing)

    def wait(self, predicate):
        deadline = time.monotonic()+5
        while not predicate(self.events):
            if time.monotonic() >= deadline:
                self.fail('Timed out waiting for H2 event')
            self.pump()

    def request(self, method, path, extra=(), end=True):
        stream = self.h2.get_next_available_stream_id()
        self.h2.send_headers(stream, [(':method', method), (':scheme', 'https'), (':authority', '127.0.0.1'), (':path', path), *extra], end_stream=end)
        self.socket.sendall(self.h2.data_to_send())
        return stream

    def response(self, stream):
        self.wait(lambda events: any(isinstance(e, ResponseReceived) and e.stream_id == stream for e in events))
        return dict(next(e.headers for e in self.events if isinstance(e, ResponseReceived) and e.stream_id == stream))

    def test_tls_h2_health_and_rest_multiplex(self):
        first = self.request('GET', '/health')
        second = self.request('GET', '/health')
        for stream in (first, second):
            self.assertEqual(self.response(stream)[':status'], '200')
            self.wait(lambda events: any(isinstance(e, StreamEnded) and e.stream_id == stream for e in events))
            body = b''.join(e.data for e in self.events if isinstance(e, DataReceived) and e.stream_id == stream)
            self.assertTrue(json.loads(body)['ok'])

    def test_connect_rejects_invalid_auth_and_unsupported_protocol(self):
        bad = [('authorization', credentials((self.sender[0], 'wrong'))['Authorization']), (':protocol', 'websocket')]
        # HTTP/2 pseudo headers must precede regular headers.
        bad.reverse()
        self.assertEqual(self.response(self.request('CONNECT', '/v1/websocket', bad, False))[':status'], '401')
        self.assertEqual(self.response(self.request('CONNECT', '/v1/websocket', [(':protocol', 'other')], False))[':status'], '404')
        observations = self.server.h2_observations
        self.assertIn({'event': 'connect-response', 'status': 401}, observations)
        self.assertIn({'event': 'connect-response', 'status': 404}, observations)
        diagnostic = json.dumps(observations)
        self.assertNotIn(credentials((self.sender[0], 'wrong'))['Authorization'], diagnostic)
        self.assertNotIn(self.sender[0], diagnostic)

    def test_actual_websocket_frames_and_stateful_keepalive(self):
        stream = self.request('CONNECT', '/v1/websocket/', [(':protocol', 'websocket'), ('authorization', credentials(self.sender)['Authorization'])], False)
        headers = self.response(stream)
        self.assertEqual(headers[':status'], '200')
        self.assertGreater(int(headers['x-signal-timestamp']), 0)
        client = Protocol(Side.CLIENT)
        packet = field(1, 'GET') + field(2, '/v1/keepalive') + field(4, 88)
        client.send_binary(field(1, 1)+field(2, packet))
        self.h2.send_data(stream, b''.join(client.data_to_send()))
        self.socket.sendall(self.h2.data_to_send())
        seen = 0
        response = None
        deadline = time.monotonic()+5
        while response is None and time.monotonic() < deadline:
            rows = [e for e in self.events if isinstance(e, DataReceived) and e.stream_id == stream]
            for row in rows[seen:]:
                client.receive_data(row.data)
                for frame in client.events_received():
                    if isinstance(frame, Frame) and frame.opcode == Opcode.BINARY:
                        message = read_fields(frame.data)
                        if message.get(1) == 2:
                            response = read_fields(message[3])
            seen = len(rows)
            if response is None:
                self.pump()
        self.assertIsNotNone(response)
        self.assertEqual((response[1], response[2]), (88, 200))
        # A separate HTTP stream remains usable while CONNECT stays open.
        self.assertEqual(self.response(self.request('GET', '/health'))[':status'], '200')

    def test_unsupported_grpc_is_explicit_unimplemented(self):
        stream = self.request('POST', '/not/implemented', [('content-type', 'application/grpc')])
        self.assertEqual(self.response(stream)[':status'], '200')
        self.wait(lambda events: any(isinstance(e, TrailersReceived) and e.stream_id == stream for e in events))
        trailers = dict(next(e.headers for e in self.events if isinstance(e, TrailersReceived) and e.stream_id == stream))
        self.assertEqual(trailers['grpc-status'], '12')

    def test_real_original_sdk_sender_certificates_over_tls_h2_websocket(self):
        # Public input from the separately executed original JNI oracle. This
        # test proves the external transport contract, not device registration.
        source=ROOT/'audits/native_dependency_migration_20261210/android-sender-certificate-oracle-device-20261217-v2/oracle/native-result.json'
        issued=json.loads(source.read_text(encoding='utf8'));self.assertTrue(issued['passed'])
        account=issued['account'];auth=(account,'public-fixture-password')
        self.store.device_auth[account]=hashlib.sha256(auth[1].encode()).digest()
        self.store.accounts[account]={'uuid':account,'number':issued['number']}
        self.store.registration_bundles[account]={'aciIdentityKey':issued['identityPublicKey']}
        self.store.inbox[account]=[]
        self.assertEqual(self.store.get_sender_certificate(None,True)[0],401)
        self.assertEqual(self.store.get_sender_certificate(auth,True)[0],503)
        with self.assertRaises(AssertionError):
            self.store.install_native_sender_certificates(account,{**issued,'tamperRejected':False})
        issued_for=[]
        def provider(actual_account,actual_number,actual_identity):
            self.assertEqual((actual_account,actual_number,actual_identity),(account,issued['number'],issued['identityPublicKey']))
            issued_for.append(actual_account)
            return issued
        self.store.sender_certificate_provider=provider
        self.assertEqual(self.store.get_sender_certificate(None,True)[0],401)
        self.assertEqual(issued_for,[])
        stream=self.request('CONNECT','/v1/websocket/',[(':protocol','websocket'),('authorization',credentials(auth)['Authorization'])],False)
        self.assertEqual(self.response(stream)[':status'],'200')
        client=Protocol(Side.CLIENT)
        paths=['/v1/certificate/delivery','/v1/certificate/delivery?includeE164=false']
        for request_id,path in enumerate(paths,101):
            client.send_binary(field(1,1)+field(2,field(1,'GET')+field(2,path)+field(4,request_id)))
        self.h2.send_data(stream,b''.join(client.data_to_send()));self.socket.sendall(self.h2.data_to_send())
        seen=0;responses={};deadline=time.monotonic()+5
        while len(responses)<2 and time.monotonic()<deadline:
            rows=[e for e in self.events if isinstance(e,DataReceived) and e.stream_id==stream]
            for row in rows[seen:]:
                client.receive_data(row.data)
                for frame in client.events_received():
                    if isinstance(frame,Frame) and frame.opcode==Opcode.BINARY:
                        message=read_fields(frame.data)
                        if message.get(1)==2:
                            response=read_fields(message[3]);responses[response[1]]=response
            seen=len(rows)
            if len(responses)<2:self.pump()
        self.assertEqual(set(responses),{101,102})
        self.assertEqual(issued_for,[account])
        for request_id,key in [(101,'senderCertificate'),(102,'senderCertificateAciOnly')]:
            self.assertEqual(responses[request_id][2],200)
            self.assertEqual(json.loads(responses[request_id][4])['certificate'],issued[key])

    def test_connect_response_and_wrong_ack_do_not_claim_authenticated_client_activity(self):
        activity=[]
        self.server.on_h2_activity=lambda:activity.append('authenticated')
        stream=self.request('CONNECT','/v1/websocket/',[(':protocol','websocket'),
            ('authorization',credentials(self.sender)['Authorization'])],False)
        self.assertEqual(self.response(stream)[':status'],'200')
        self.assertEqual(activity,[])
        client=Protocol(Side.CLIENT);seen=0;empty=None
        deadline=time.monotonic()+5
        while empty is None and time.monotonic()<deadline:
            rows=[e for e in self.events if isinstance(e,DataReceived) and e.stream_id==stream]
            for row in rows[seen:]:
                client.receive_data(row.data)
                for frame in client.events_received():
                    if isinstance(frame,Frame) and frame.opcode==Opcode.BINARY:
                        message=read_fields(frame.data)
                        if message.get(1)==1:
                            request=read_fields(message[2])
                            if request.get(2)==b'/api/v1/queue/empty':empty=request[4]
            seen=len(rows)
            if empty is None:self.pump()
        self.assertIsNotNone(empty)
        for ack_id,expected in [(empty+999,[]),(empty,['authenticated']),(empty,['authenticated'])]:
            client.send_binary(field(1,2)+field(3,field(1,ack_id)+field(2,200)))
            self.h2.send_data(stream,b''.join(client.data_to_send()))
            self.socket.sendall(self.h2.data_to_send())
            self.assertEqual(self.response(self.request('GET','/health'))[':status'],'200')
            self.assertEqual(activity,expected)

    def test_two_accounts_on_distinct_h2_streams_deliver_and_exact_ack(self):
        receiver = self.request('CONNECT', '/v1/websocket/', [(':protocol', 'websocket'), ('authorization', credentials(self.receiver)['Authorization'])], False)
        self.assertEqual(self.response(receiver)[':status'], '200')
        receiver_ws = Protocol(Side.CLIENT)
        seen = 0
        body = {'destination': self.receiver[0], 'timestamp': 1234, 'online': False, 'urgent': True,
                'messages': [{'type': 3, 'destinationDeviceId': 1, 'destinationRegistrationId': 128,
                              'content': base64.b64encode(b'public opaque fixture ciphertext').decode()}]}
        sender = self.request('CONNECT', '/v1/websocket/', [(':protocol', 'websocket'), ('authorization', credentials(self.sender)['Authorization'])], False)
        self.assertEqual(self.response(sender)[':status'], '200')
        sender_ws = Protocol(Side.CLIENT)
        request = field(1, 'PUT')+field(2, '/v1/messages/'+self.receiver[0])+field(3, json.dumps(body))+field(4, 123)
        sender_ws.send_binary(field(1, 1)+field(2, request))
        self.h2.send_data(sender, b''.join(sender_ws.data_to_send()))
        self.socket.sendall(self.h2.data_to_send())
        delivery = None
        deadline = time.monotonic()+5
        while delivery is None and time.monotonic() < deadline:
            rows = [e for e in self.events if isinstance(e, DataReceived) and e.stream_id == receiver]
            for row in rows[seen:]:
                receiver_ws.receive_data(row.data)
                for frame in receiver_ws.events_received():
                    if isinstance(frame, Frame) and frame.opcode == Opcode.BINARY:
                        message = read_fields(frame.data)
                        if message.get(1) == 1:
                            candidate = read_fields(message[2])
                            if candidate.get(2) == b'/api/v1/message':
                                delivery = candidate
            seen = len(rows)
            if delivery is None:
                self.pump()
        self.assertIsNotNone(delivery)
        self.assertEqual(len(self.store.receive_messages(None, self.receiver)[1]['messages']), 1)
        self.assertEqual(len(self.store.receive_messages(None, self.sender)[1]['messages']), 0)
        envelope = read_fields(delivery[3])
        self.assertEqual(envelope[8], b'public opaque fixture ciphertext')
        # A different request ID must not acknowledge the outstanding message.
        for ack_id in (delivery[4]+99, delivery[4]):
            receiver_ws.send_binary(field(1, 2)+field(3, field(1, ack_id)+field(2, 200)))
            self.h2.send_data(receiver, b''.join(receiver_ws.data_to_send()))
            self.socket.sendall(self.h2.data_to_send())
            if ack_id != delivery[4]:
                time.sleep(0.15)
                self.assertEqual(len(self.store.receive_messages(None, self.receiver)[1]['messages']), 1)
        deadline = time.monotonic()+3
        while self.store.receive_messages(None, self.receiver)[1]['messages'] and time.monotonic() < deadline:
            time.sleep(0.05)
        self.assertEqual(self.store.receive_messages(None, self.receiver)[1]['messages'], [])


if __name__ == '__main__':
    unittest.main()
