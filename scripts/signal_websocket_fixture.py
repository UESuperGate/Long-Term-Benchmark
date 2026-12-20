"""Controlled Signal v7.40.2 direct-message transport for the loopback fixture."""
from __future__ import annotations

import base64
import json
import time
from http import HTTPStatus
from urllib.parse import parse_qs, unquote, urlsplit

from websockets.datastructures import Headers
from websockets.frames import Frame, Opcode
from websockets.http11 import Request
from websockets.protocol import State
from websockets.server import ServerProtocol


def varint(value: int) -> bytes:
    encoded = bytearray()
    while value >= 128:
        encoded.append((value & 127) | 128)
        value >>= 7
    encoded.append(value)
    return bytes(encoded)


def field(number: int, value: bytes | str | int) -> bytes:
    if isinstance(value, int):
        return varint(number << 3) + varint(value)
    data = value.encode() if isinstance(value, str) else value
    return varint((number << 3) | 2) + varint(len(data)) + data


def read_fields(data: bytes) -> dict[int, bytes | int]:
    fields: dict[int, bytes | int] = {}
    offset = 0

    def take_varint() -> int:
        nonlocal offset
        value = 0
        for shift in range(0, 64, 7):
            if offset == len(data):
                break
            byte = data[offset]
            offset += 1
            value |= (byte & 127) << shift
            if byte < 128 and value < 1 << 64:
                return value
        raise ValueError("Invalid Signal WebSocket varint")

    while offset < len(data):
        tag = take_varint()
        number, wire = tag >> 3, tag & 7
        if not number:
            raise ValueError("Invalid Signal WebSocket field")
        if wire == 0:
            fields[number] = take_varint()
            continue
        if wire not in (1, 2, 5):
            raise ValueError("Unsupported Signal WebSocket field type")
        length = take_varint() if wire == 2 else (8 if wire == 1 else 4)
        end = offset + length
        if end > len(data):
            raise ValueError("Incomplete Signal WebSocket field")
        fields[number] = data[offset:end]
        offset = end
    return fields


def encode_delivery(request_id: int, message: dict) -> bytes:
    # SignalService.proto Envelope and WebSocketResources.proto WebSocketRequestMessage.
    sent = message["timestamp"]
    server_time = message.get("serverTimestamp", sent)
    envelope = b"".join((
        field(1, message["type"]), field(5, sent), field(7, message["sourceDevice"]),
        field(8, base64.b64decode(message["content"], validate=True)), field(9, message["id"]),
        field(10, server_time), field(11, message["sourceUuid"]), field(13, message["destinationUuid"]),
        field(14, int(message.get("urgent", True))),
    ))
    return server_request(request_id, "/api/v1/message", envelope, server_time)


def server_request(request_id: int, path: str, body: bytes, server_time: int) -> bytes:
    request = b"".join((field(1, "PUT"), field(2, path), field(3, body), field(4, request_id),
                        field(5, f"X-Signal-Timestamp: {server_time}")))
    return field(1, 1) + field(2, request)


def server_response(request_id: int, status: int, body: dict) -> bytes:
    response = b"".join((field(1, request_id), field(2, status), field(3, HTTPStatus(status).phrase),
                         field(4, json.dumps(body).encode()), field(5, "Content-Type: application/json")))
    return field(1, 2) + field(3, response)


def answer_request(store, credentials, request: dict[int, bytes | int]) -> tuple[int, dict]:
    verb, raw_path = request.get(1), request.get(2)
    if not isinstance(raw_path, bytes):
        return 400, {"error": "missing_path"}
    path = urlsplit(raw_path.decode()).path
    if verb == b"GET" and path == "/v1/keepalive":
        return 200, {}
    if credentials is None:
        return 401, {"error": "unauthorized"}
    if verb == b"GET" and path == "/v1/certificate/delivery":
        query = parse_qs(urlsplit(raw_path.decode()).query)
        return store.get_sender_certificate(credentials, query.get("includeE164") != ["false"])
    if verb == b"GET" and path == "/v4/attachments/form/upload":
        return store.attachment_upload_form(credentials)
    if verb == b"GET" and path.startswith("/v2/keys/"):
        destination, _, device = unquote(path.removeprefix("/v2/keys/")).partition("/")
        return store.claim_pre_keys(credentials, destination, device)
    if verb == b"GET" and path.startswith("/v1/profile/"):
        parts = path.removeprefix("/v1/profile/").split("/")
        if len(parts) > 2:
            return 501, {"error": "profile_credentials_not_supported_by_fixture"}
        return store.get_encrypted_profile(credentials, parts[0], parts[1] if len(parts) == 2 else None)
    direct_message = path.startswith("/v1/messages/") and path != "/v1/messages/multi_recipient"
    if verb == b"PUT" and (path == "/v1/profile" or direct_message):
        try:
            body = json.loads(request.get(3, b""))
        except (TypeError, ValueError):
            body = None
        if not isinstance(body, dict):
            return 400, {"error": "invalid_json_body"}
        if path == "/v1/profile":
            return store.put_encrypted_profile(credentials, body)
        return store.submit_envelope(credentials, unquote(path.removeprefix("/v1/messages/")), body)
    return 404, {"error": "not_found"}


def serve_websocket(handler, store, credentials) -> None:
    protocol = ServerProtocol(max_size=512 * 1024)
    protocol.receive_data(Request(handler.path, Headers(handler.headers.raw_items())).serialize())
    request, = protocol.events_received()
    is_authenticated = credentials is not None and store.receive_messages(None, credentials)[0] == 200
    if handler.headers.get("Authorization") and not is_authenticated:
        response = protocol.reject(HTTPStatus.UNAUTHORIZED, "Invalid fixture credentials")
    else:
        response = protocol.accept(request)
    response.headers['X-Signal-Timestamp'] = str(int(time.time() * 1000))
    protocol.send_response(response)
    handler.log_request(response.status_code)
    handler.close_connection = True
    connection = handler.connection

    def flush() -> None:
        for data in protocol.data_to_send():
            if data:
                connection.sendall(data)

    try:
        flush()
        if protocol.state is not State.OPEN:
            return
        connection.settimeout(0.25)
        incoming = bytearray()
        in_flight: tuple[int, str] | None = None
        request_id = 1
        queue_empty_sent = False
        while protocol.state is State.OPEN:
            if is_authenticated and in_flight is None:
                _, inbox = store.receive_messages(None, credentials)
                message = next((entry for entry in inbox.get("messages", ()) if entry.get("type") in (1, 3, 5)), None)
                if message is not None:
                    protocol.send_binary(encode_delivery(request_id, message))
                    in_flight = (request_id, message["id"])
                    queue_empty_sent = False
                    request_id += 1
                elif not queue_empty_sent:
                    protocol.send_binary(server_request(request_id, "/api/v1/queue/empty", b"", int(time.time() * 1000)))
                    queue_empty_sent = True
                    request_id += 1
                flush()
            try:
                chunk = connection.recv(65536)
            except TimeoutError:
                continue
            if not chunk:
                return
            protocol.receive_data(chunk)
            for frame in protocol.events_received():
                if not isinstance(frame, Frame) or frame.opcode not in (Opcode.BINARY, Opcode.CONT):
                    continue
                incoming.extend(frame.data)
                if not frame.fin:
                    continue
                message = read_fields(bytes(incoming))
                incoming.clear()
                if message.get(1) == 1 and isinstance(message.get(2), bytes):
                    request = read_fields(message[2])
                    if isinstance(request.get(4), int):
                        protocol.send_binary(server_response(request[4], *answer_request(store, credentials, request)))
                elif message.get(1) == 2 and isinstance(message.get(3), bytes) and in_flight is not None:
                    acknowledgement = read_fields(message[3])
                    status = acknowledgement.get(2)
                    if acknowledgement.get(1) == in_flight[0]:
                        if type(status) is not int or not 200 <= status < 300:
                            protocol.send_close(1011)
                        else:
                            store.ack_message(None, in_flight[1], credentials)
                            in_flight = None
            flush()
    except (OSError, ValueError):
        # A closed transport leaves any unacknowledged message in the fixture inbox.
        return
