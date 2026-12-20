"""Loopback RFC 8441 transport for the pinned modern Signal SDK.

External test service only; the SDK's TLS/H2/crypto implementations stay real.
Unimplemented gRPC operations fail explicitly rather than fabricate success.
Protocol references: https://www.rfc-editor.org/rfc/rfc8441.html
https://python-hyper.org/projects/h2/en/stable/
"""
from pathlib import Path
import base64
from email.message import Message
import io
import socket
import sys
import threading
import time

DEPENDENCIES = Path(__file__).resolve().parents[1]/'.runtime-dependencies/signal-http2'
sys.path.insert(0, str(DEPENDENCIES))
import h2
from h2.config import H2Configuration
from h2.connection import H2Connection
from h2.events import RequestReceived, DataReceived, StreamEnded, StreamReset, ConnectionTerminated
from h2.settings import SettingCodes, Settings
from websockets.protocol import Protocol, Side, State
from websockets.frames import Frame, Opcode
from ltb_http_server import ExclusiveThreadingHTTPServer
from signal_websocket_fixture import answer_request, encode_delivery, read_fields, server_request, server_response

assert h2.__version__ == '4.4.1', 'Use the explicitly pinned fixture protocol dependency'
MAX_BODY = 1024 * 1024
MAX_STREAMS = 32


def basic_credentials(headers):
    value = headers.get('authorization', '')
    if not value.startswith('Basic '):
        return None
    try:
        user, password = base64.b64decode(value[6:], validate=True).decode().split(':', 1)
        return user, password
    except (ValueError, UnicodeError):
        return None


class ChatStream:
    def __init__(self, store, credentials, on_activity=None):
        self.store, self.credentials = store, credentials
        self.protocol = Protocol(Side.SERVER, max_size=MAX_BODY)
        self.incoming = bytearray()
        self.pending = None
        self.request_id = 1
        self.empty_sent = False
        self.empty_request_id = None
        self.on_activity = on_activity

    def authenticated_activity(self):
        if self.credentials is not None and self.on_activity is not None:
            callback, self.on_activity = self.on_activity, None
            callback()

    def poll(self):
        if self.credentials is not None and self.pending is None and self.protocol.state is State.OPEN:
            status, inbox = self.store.receive_messages(None, self.credentials)
            if status != 200:
                self.protocol.send_close(4401)
            else:
                item = next((m for m in inbox.get('messages', ()) if m.get('type') in (1, 3, 5)), None)
                if item is not None:
                    self.protocol.send_binary(encode_delivery(self.request_id, item))
                    self.pending = self.request_id, item['id']
                    self.request_id += 1
                    self.empty_sent = False
                elif not self.empty_sent:
                    self.empty_request_id = self.request_id
                    self.protocol.send_binary(server_request(self.request_id, '/api/v1/queue/empty', b'', int(time.time()*1000)))
                    self.request_id += 1
                    self.empty_sent = True
        return b''.join(self.protocol.data_to_send())

    def receive(self, data):
        self.protocol.receive_data(data)
        for frame in self.protocol.events_received():
            if not isinstance(frame, Frame) or frame.opcode not in (Opcode.BINARY, Opcode.CONT):
                continue
            self.incoming.extend(frame.data)
            if len(self.incoming) > MAX_BODY:
                raise ValueError('Fixture WebSocket message too large')
            if not frame.fin:
                continue
            message = read_fields(bytes(self.incoming))
            self.incoming.clear()
            if message.get(1) == 1 and isinstance(message.get(2), bytes):
                request = read_fields(message[2])
                if type(request.get(4)) is int:
                    status, body = answer_request(self.store, self.credentials, request)
                    self.protocol.send_binary(server_response(request[4], status, body))
                    if 200 <= status < 300:self.authenticated_activity()
            elif message.get(1) == 2 and isinstance(message.get(3), bytes):
                ack = read_fields(message[3])
                if self.empty_request_id is not None and ack.get(1) == self.empty_request_id:
                    if type(ack.get(2)) is int and 200 <= ack[2] < 300:
                        self.empty_request_id = None
                        self.authenticated_activity()
                elif self.pending is not None and ack.get(1) == self.pending[0]:
                    status = ack.get(2)
                    if type(status) is int and 200 <= status < 300:
                        self.store.ack_message(None, self.pending[1], self.credentials)
                        self.authenticated_activity()
                        self.pending = None
                    else:
                        self.protocol.send_close(1011)


class SignalFixtureHTTPServer(ExclusiveThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, handler, *, store, on_h2_connect=None, on_h2_activity=None):
        self.store = store
        self.on_h2_connect = on_h2_connect
        self.on_h2_activity = on_h2_activity
        # Bounded transport diagnostics deliberately omit credentials, request
        # bodies, arbitrary paths and query parameters.
        self.h2_observations = []
        self.h2_observation_lock = threading.Lock()
        super().__init__(address, handler)

    def observe_h2(self, **event):
        with self.h2_observation_lock:
            if len(self.h2_observations) < 100:
                self.h2_observations.append(event)

    def finish_request(self, request, address):
        if getattr(request, 'selected_alpn_protocol', lambda: None)() == 'h2':
            self.serve_h2(request, address)
        else:
            super().finish_request(request, address)

    def serve_h2(self, connection, address):
        self.observe_h2(event='connection', alpn='h2')
        protocol = H2Connection(config=H2Configuration(client_side=False, header_encoding='utf-8'))
        initial = dict(protocol.local_settings.items())
        initial.update({SettingCodes.ENABLE_CONNECT_PROTOCOL: 1, SettingCodes.MAX_CONCURRENT_STREAMS: MAX_STREAMS})
        protocol.local_settings = Settings(client=False, initial_values=initial)
        protocol.initiate_connection()
        connection.settimeout(0.1)
        streams = {}
        pending = {}

        def respond(stream_id, status, body=b'', headers=()):
            protocol.send_headers(stream_id, [(':status', str(status)), ('x-signal-timestamp', str(int(time.time()*1000))), *headers], end_stream=not body)
            if body:
                pending[stream_id] = [bytearray(body), True]
            else:
                streams.pop(stream_id, None)

        def finish_http(stream_id):
            item = streams[stream_id]
            headers, body = item['headers'], item['body']
            if headers.get('content-type', '').startswith('application/grpc'):
                # Honest unsupported operation; never return an invented protobuf.
                protocol.send_headers(stream_id, [(':status', '200'), ('content-type', 'application/grpc')])
                protocol.send_headers(stream_id, [('grpc-status', '12'), ('grpc-message', 'not implemented by controlled fixture')], end_stream=True)
                streams.pop(stream_id, None)
                return
            # Reuse the exact stateful HTTP handler and authentication logic.
            handler = self.RequestHandlerClass.__new__(self.RequestHandlerClass)
            handler.server, handler.client_address = self, address
            handler.path, handler.command = headers[':path'], headers[':method']
            handler.request_version, handler.requestline = 'HTTP/2', ''
            handler.headers = Message()
            for key, value in headers.items():
                if not key.startswith(':'):
                    handler.headers[key] = value
            handler.headers['Content-Length'] = str(len(body))
            handler.rfile, handler.wfile = io.BytesIO(body), io.BytesIO()
            state = {'status': 500, 'headers': []}
            def send_response(code, message=None):
                state['status'] = code
                handler.log_request(code)
            handler.send_response = send_response
            handler.send_header = lambda k, v: state['headers'].append((k.lower(), str(v)))
            handler.end_headers = lambda: None
            method = getattr(handler, 'do_'+handler.command, None)
            if method is None:
                respond(stream_id, 405)
                return
            method()
            clean = [(k, v) for k, v in state['headers'] if k not in ('connection', 'transfer-encoding', 'upgrade', 'keep-alive')]
            respond(stream_id, state['status'], handler.wfile.getvalue(), clean)

        try:
            while True:
                for stream_id, item in list(streams.items()):
                    chat = item.get('chat')
                    if chat is not None:
                        output = chat.poll()
                        if output:
                            queued = pending.setdefault(stream_id, [bytearray(), False])
                            queued[0].extend(output)
                            if len(queued[0]) > 2*MAX_BODY:
                                raise ValueError('Fixture output backpressure limit')
                for stream_id, (body, end) in list(pending.items()):
                    while body:
                        count = min(len(body), protocol.local_flow_control_window(stream_id), protocol.max_outbound_frame_size)
                        if count <= 0:
                            break
                        protocol.send_data(stream_id, bytes(body[:count]), end_stream=end and count == len(body))
                        del body[:count]
                    if not body:
                        del pending[stream_id]
                        if end:
                            streams.pop(stream_id, None)
                outgoing = protocol.data_to_send()
                if outgoing:
                    connection.sendall(outgoing)
                try:
                    data = connection.recv(65536)
                except socket.timeout:
                    continue
                if not data:
                    return
                for event in protocol.receive_data(data):
                    if isinstance(event, ConnectionTerminated):
                        return
                    if isinstance(event, RequestReceived):
                        headers = dict(event.headers)
                        if len(streams) >= MAX_STREAMS:
                            protocol.reset_stream(event.stream_id, error_code=7)
                            continue
                        item = streams[event.stream_id] = {'headers': headers, 'body': bytearray()}
                        if headers[':method'] == 'CONNECT':
                            credentials = basic_credentials(headers)
                            self.observe_h2(event='connect', websocketProtocol=headers.get(':protocol') == 'websocket',
                                            chatPath=headers.get(':path', '').rstrip('/') == '/v1/websocket',
                                            authorizationPresent='authorization' in headers,
                                            authorizationParsed=credentials is not None)
                            if headers.get(':protocol') != 'websocket' or headers.get(':path', '').rstrip('/') != '/v1/websocket':
                                self.observe_h2(event='connect-response', status=404)
                                respond(event.stream_id, 404)
                            elif 'authorization' in headers and (credentials is None or self.store.receive_messages(None, credentials)[0] != 200):
                                self.observe_h2(event='connect-response', status=401)
                                respond(event.stream_id, 401)
                            else:
                                self.observe_h2(event='connect-response', status=200, authenticated=credentials is not None)
                                protocol.send_headers(event.stream_id, [(':status', '200'), ('x-signal-timestamp', str(int(time.time()*1000)))])
                                item['chat'] = ChatStream(self.store, credentials, self.on_h2_activity)
                                if self.on_h2_connect:
                                    self.on_h2_connect(credentials is not None)
                    elif isinstance(event, DataReceived):
                        protocol.acknowledge_received_data(event.flow_controlled_length, event.stream_id)
                        item = streams.get(event.stream_id)
                        if item is not None:
                            if 'chat' in item:
                                item['chat'].receive(event.data)
                            else:
                                item['body'].extend(event.data)
                                if len(item['body']) > MAX_BODY:
                                    protocol.reset_stream(event.stream_id, error_code=11)
                                    streams.pop(event.stream_id, None)
                    elif isinstance(event, StreamEnded):
                        item = streams.get(event.stream_id)
                        if item is not None and 'chat' not in item and item['headers'][':method'] != 'CONNECT':
                            finish_http(event.stream_id)
                        elif item is not None and 'chat' in item:
                            protocol.end_stream(event.stream_id)
                            streams.pop(event.stream_id, None)
                            pending.pop(event.stream_id, None)
                    elif isinstance(event, StreamReset):
                        streams.pop(event.stream_id, None)
                        pending.pop(event.stream_id, None)
        except (OSError, ValueError, h2.exceptions.H2Error) as error:
            # Unacknowledged deliveries remain in the real fixture inbox.
            self.observe_h2(event='transport-error', errorClass=type(error).__name__)
            return
