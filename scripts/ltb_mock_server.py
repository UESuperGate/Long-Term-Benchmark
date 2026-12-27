#!/usr/bin/env python3
"""Lightweight local mock HTTP server for Telegram RPC & Matrix Client-Server API."""

from __future__ import annotations

import argparse
import json
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import unquote, urlparse


class MockState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.seq = 1
        self.faults: dict[str, int] = {}
        self.telegram_store: dict[str, Any] = {}
        self.matrix_pinned: list[str] = ["$m1"]
        self.matrix_events: list[dict[str, Any]] = [
            {
                "event_id": "$m1",
                "type": "m.room.message",
                "sender": "@alice:localhost",
                "origin_server_ts": 1700000001000,
                "content": {"msgtype": "m.text", "body": "Pinned welcome message"},
            },
            {
                "event_id": "$m2",
                "type": "m.room.message",
                "sender": "@bob:localhost",
                "origin_server_ts": 1700000002000,
                "content": {"msgtype": "m.text", "body": "Engineering sync notes"},
            },
        ]
        self.deactivated = False
        self.identity_reset_count = 0

    def next_id(self) -> int:
        with self.lock:
            val = self.seq
            self.seq += 1
            return val


def _make_handler(state: MockState):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args: Any) -> None:
            return

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return {}
            raw = self.rfile.read(length).decode("utf-8", errors="replace")
            try:
                data = json.loads(raw)
                return data if isinstance(data, dict) else {}
            except json.JSONDecodeError:
                return {}

        def _send_json(self, status: int, payload: Any) -> None:
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def _send_text(self, status: int, content_type: str, text: str, extra_headers: dict[str, str] | None = None) -> None:
            body = text.encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            for k, v in (extra_headers or {}).items():
                self.send_header(k, v)
            self.end_headers()
            self.wfile.write(body)

        def _base_url(self) -> str:
            return f"http://{self.server.server_address[0]}:{self.server.server_address[1]}"

        def _read_raw(self) -> str:
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return ""
            return self.rfile.read(length).decode("utf-8", errors="replace")

        def _check_fault(self, key: str) -> int | None:
            with state.lock:
                for pattern, code in state.faults.items():
                    if pattern in key:
                        return code
            return None

        def do_GET(self) -> None:
            parsed = urlparse(self.path)
            path = parsed.path
            fault = self._check_fault(path)
            if fault is not None:
                self._send_json(fault, {"errcode": "M_UNKNOWN", "error": f"Injected fault {fault}"})
                return

            if path == "/_mock/health":
                self._send_json(200, {"ok": True})
                return

            if path == "/.well-known/matrix/client":
                base_url = self._base_url()
                self._send_json(200, {
                    "m.homeserver": {"base_url": base_url},
                    "org.matrix.msc3575.proxy": {"url": base_url},
                })
                return

            if path == "/_matrix/client/versions":
                self._send_json(200, {
                    "versions": ["r0.6.1", "v1.1", "v1.4", "v1.6", "v1.11"],
                    "unstable_features": {
                        "org.matrix.simplified_msc3575": True,
                        "org.matrix.e2e_cross_signing": True,
                    },
                })
                return

            if path == "/xmlrpc.php":
                base_url = self._base_url()
                rsd = (
                    '<?xml version="1.0" encoding="UTF-8"?>\n'
                    '<rsd version="1.0" xmlns="http://archipelago.phrasewise.com/rsd">\n'
                    '  <service>\n'
                    '    <engineName>WordPress</engineName>\n'
                    f'    <homePageLink>{base_url}/</homePageLink>\n'
                    '    <apis>\n'
                    f'      <api name="WordPress" blogID="1" preferred="true" apiLink="{base_url}/xmlrpc.php" />\n'
                    '    </apis>\n'
                    '  </service>\n'
                    '</rsd>\n'
                )
                self._send_text(200, "application/rsd+xml; charset=utf-8", rsd)
                return

            if path in ("/", "/index.html"):
                base_url = self._base_url()
                html = (
                    "<!doctype html><html><head>"
                    f'<link rel="EditURI" type="application/rsd+xml" title="RSD" href="{base_url}/xmlrpc.php?rsd" />'
                    "</head><body>LTB WordPress Mock</body></html>"
                )
                self._send_text(200, "text/html; charset=utf-8", html, {"X-Pingback": f"{base_url}/xmlrpc.php"})
                return

            if path in ("/_matrix/client/unstable/org.matrix.simplified_msc3575/sync", "/_matrix/client/unstable/org.matrix.msc3575/sync"):
                is_initial = "pos=" not in parsed.query
                conn_id = ""
                if not is_initial:
                    time.sleep(0.4)
                    self._send_json(200, {"pos": f"pos_{state.next_id()}"})
                    return
                if conn_id == "encryption":
                    self._send_json(200, {
                        "pos": f"pos_{state.next_id()}",
                        "extensions": {"to_device": {"next_batch": "td_1", "events": []}, "e2ee": {"device_lists": {"changed": [], "left": []}, "device_one_time_keys_count": {"signed_curve25519": 50}}},
                    })
                    return
                with state.lock:
                    pinned = list(state.matrix_pinned)
                    events = list(state.matrix_events)
                self._send_json(200, {
                    "pos": f"pos_{state.next_id()}",
                    "lists": {"all_rooms": {"count": 1, "ops": [{"op": "SYNC", "range": [0, 0], "room_ids": ["!eng:localhost"]}]}},
                    "rooms": {
                        "!eng:localhost": {
                            "name": "Engineering",
                            "initial": True,
                            "num_live": 1,
                            "required_state": [
                                {"event_id": "$st1", "sender": "@alice:localhost", "origin_server_ts": 1700000000000, "type": "m.room.name", "state_key": "", "content": {"name": "Engineering"}},
                                {"event_id": "$st2", "sender": "@alice:localhost", "origin_server_ts": 1700000000001, "type": "m.room.member", "state_key": "@alice:localhost", "content": {"membership": "join", "displayname": "Alice"}},
                                {"event_id": "$st3", "sender": "@alice:localhost", "origin_server_ts": 1700000000002, "type": "m.room.power_levels", "state_key": "", "content": {"users_default": 50, "redact": 50, "events": {"m.room.pinned_events": 50, "m.room.redaction": 50}}},
                                {"event_id": "$st4", "sender": "@alice:localhost", "origin_server_ts": 1700000000003, "type": "m.room.pinned_events", "state_key": "", "content": {"pinned": pinned}},
                            ],
                            "timeline": events,
                        }
                    },
                })
                return

            if path == "/_matrix/client/v3/login":
                self._send_json(200, {"flows": [{"type": "m.login.password"}]})
                return

            if path == "/_matrix/client/v3/sync":
                with state.lock:
                    pinned = list(state.matrix_pinned)
                    events = list(state.matrix_events)
                self._send_json(200, {
                    "next_batch": f"s_{state.next_id()}",
                    "rooms": {
                        "join": {
                            "!eng:localhost": {
                                "state": {
                                    "events": [
                                        {"type": "m.room.name", "state_key": "", "content": {"name": "Engineering"}},
                                        {"type": "m.room.pinned_events", "state_key": "", "content": {"pinned": pinned}},
                                        {"type": "m.room.power_levels", "state_key": "", "content": {"users_default": 50, "events": {"m.room.pinned_events": 50}}},
                                    ]
                                },
                                "timeline": {"events": events, "limited": False, "prev_batch": "pb_1"},
                            }
                        }
                    },
                })
                return

            if path.startswith("/_matrix/client/v3/rooms/") and path.endswith("/messages"):
                with state.lock:
                    events = list(state.matrix_events)
                self._send_json(200, {"start": "s1", "end": "e1", "chunk": events})
                return

            if path == "/_matrix/client/v3/capabilities":
                self._send_json(200, {
                    "capabilities": {
                        "m.change_password": {"enabled": True},
                        "m.room_versions": {"default": "10", "available": {"10": "stable"}},
                        "m.set_displayname": {"enabled": True},
                        "m.set_avatar_url": {"enabled": True},
                        "m.3pid_changes": {"enabled": True},
                    }
                })
                return

            if path.startswith("/_matrix/client/v3/rooms/") and path.rstrip("/").endswith("/state/m.room.pinned_events"):
                with state.lock:
                    pinned = list(state.matrix_pinned)
                self._send_json(200, {"pinned": pinned})
                return

            if path.startswith("/_matrix/client/v3/rooms/") and "/event/" in path:
                eid = unquote(path.split("/event/", 1)[1].split("/", 1)[0])
                with state.lock:
                    ev = next((e for e in state.matrix_events if e.get("event_id") == eid), None)
                if ev is None:
                    self._send_json(404, {"errcode": "M_NOT_FOUND", "error": "Event not found"})
                else:
                    self._send_json(200, ev)
                return

            if path.startswith("/_matrix/client/v3/rooms/") and "/context/" in path:
                eid = unquote(path.split("/context/", 1)[1].split("/", 1)[0])
                with state.lock:
                    ev = next((e for e in state.matrix_events if e.get("event_id") == eid), None)
                if ev is None:
                    self._send_json(404, {"errcode": "M_NOT_FOUND", "error": "Event not found"})
                else:
                    self._send_json(200, {"event": ev, "events_before": [], "events_after": [], "start": "s1", "end": "e1", "state": []})
                return

            if path == "/_matrix/client/v3/account/whoami":
                self._send_json(200, {"user_id": "@alice:localhost", "device_id": "LTBDEV1"})
                return

            if "/room_keys/" in path or "/account_data/" in path or "/state/m.room.encryption" in path:
                self._send_json(404, {"errcode": "M_NOT_FOUND", "error": "Not found"})
                return

            if path.rstrip("/") == "/_matrix/client/v3/pushrules":
                self._send_json(200, {"global": {"override": [], "content": [], "room": [], "sender": [], "underride": []}})
                return

            if path.startswith("/_matrix/client/v3/profile/"):
                self._send_json(200, {"displayname": "Alice"})
                return

            if path == "/_matrix/client/v3/joined_rooms":
                self._send_json(200, {"joined_rooms": ["!eng:localhost"]})
                return

            if path.startswith("/_matrix/client/v3/rooms/") and path.endswith("/members"):
                self._send_json(200, {"chunk": [{"event_id": "$st2", "sender": "@alice:localhost", "origin_server_ts": 1700000000001, "type": "m.room.member", "state_key": "@alice:localhost", "content": {"membership": "join", "displayname": "Alice"}}]})
                return

            if path.startswith("/_matrix/"):
                self._send_json(404, {"errcode": "M_NOT_FOUND", "error": "Not found"})
                return

            # WordPress mock GET routes
            if "/domains/suggestions" in path or "domain" in path and "suggest" in path:
                self._send_json(200, {"suggestions": [{"domain_name": "ltbsite.blog", "cost": "$18.00", "available": True}]})
                return
            if "/stats" in path:
                self._send_json(200, {"views": 1240, "visitors": 410, "likes": 38, "comments": 9})
                return
            if "/rest/v1.1/" in path or "/wp-json/" in path:
                self._send_json(200, {"ok": True, "sites": [{"ID": 1, "name": "LTB Site"}], "pages": [{"ID": 10, "title": "Home", "status": "publish"}]})
                return

            # Wikipedia mock GET routes
            if "/w/api.php" in path or "/api/rest_v1/" in path:
                self._send_json(200, {
                    "ok": True,
                    "query": {"search": [{"title": "HarmonyOS", "snippet": "Distributed operating system"}]},
                    "lists": [{"id": 1, "name": "Saved", "entries": []}],
                    "items": [{"title": "HarmonyOS", "extract": "Open-source distributed OS"}],
                })
                return

            # Signal mock GET routes
            if path.startswith(("/v1/", "/v2/", "/stickers/", "/registration/")):
                self._send_json(200, {"ok": True, "packs": [{"id": "pack_1", "title": "LTB Stickers"}], "challenge": "ltb_passkey_challenge"})
                return

            self._send_json(200, {"ok": True, "path": path})

        def do_POST(self) -> None:
            parsed = urlparse(self.path)
            path = parsed.path
            raw_body = self._read_raw()
            try:
                parsed_json = json.loads(raw_body) if raw_body.strip().startswith("{") else {}
                body = parsed_json if isinstance(parsed_json, dict) else {}
            except json.JSONDecodeError:
                body = {}

            if path == "/_mock/fault":
                with state.lock:
                    if body.get("reset"):
                        state.faults.clear()
                    elif body.get("pathPrefix"):
                        pref = str(body["pathPrefix"])
                        if body.get("enabled", True):
                            state.faults[pref] = int(body.get("status", 503))
                        else:
                            state.faults.pop(pref, None)
                    elif body.get("method"):
                        state.faults[str(body["method"])] = int(body.get("status", 503))
                self._send_json(200, {"ok": True, "faults": dict(state.faults)})
                return

            fault = self._check_fault(path)
            if fault is not None:
                self._send_json(fault, {"ok": False, "errcode": "M_UNKNOWN", "error": f"Injected fault {fault}"})
                return

            if path == "/xmlrpc.php":
                base_url = self._base_url()
                if "system.listMethods" in raw_body:
                    wp_methods = [
                        "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
                        "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
                        "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
                        "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
                        "wp.newPage", "wp.getPages", "wp.getPosts",
                    ]
                    xml = (
                        '<?xml version="1.0" encoding="UTF-8"?>'
                        "<methodResponse><params><param><value><array><data>"
                        + "".join(f"<value><string>{m}</string></value>" for m in wp_methods)
                        + "</data></array></value></param></params></methodResponse>"
                    )
                elif "wp.getUsersBlogs" in raw_body:
                    xml = (
                        '<?xml version="1.0" encoding="UTF-8"?>'
                        "<methodResponse><params><param><value><array><data><value><struct>"
                        "<member><name>isAdmin</name><value><boolean>1</boolean></value></member>"
                        f"<member><name>url</name><value><string>{base_url}/</string></value></member>"
                        "<member><name>blogid</name><value><string>1</string></value></member>"
                        "<member><name>blogName</name><value><string>Primary Blog</string></value></member>"
                        f"<member><name>xmlrpc</name><value><string>{base_url}/xmlrpc.php</string></value></member>"
                        "</struct></value></data></array></value></param></params></methodResponse>"
                    )
                elif "wp.getPosts" in raw_body:
                    xml = (
                        '<?xml version="1.0" encoding="UTF-8"?>'
                        "<methodResponse><params><param><value><array><data>"
                        "<value><struct>"
                        "<member><name>post_id</name><value><string>10</string></value></member>"
                        "<member><name>post_title</name><value><string>About Us</string></value></member>"
                        "<member><name>post_status</name><value><string>publish</string></value></member>"
                        "<member><name>post_type</name><value><string>page</string></value></member>"
                        "</struct></value>"
                        "<value><struct>"
                        "<member><name>post_id</name><value><string>11</string></value></member>"
                        "<member><name>post_title</name><value><string>Roadmap Draft</string></value></member>"
                        "<member><name>post_status</name><value><string>draft</string></value></member>"
                        "<member><name>post_type</name><value><string>page</string></value></member>"
                        "</struct></value>"
                        "</data></array></value></param></params></methodResponse>"
                    )
                else:
                    xml = (
                        '<?xml version="1.0" encoding="UTF-8"?>'
                        "<methodResponse><params><param><value><struct>"
                        "<member><name>user_id</name><value><string>1</string></value></member>"
                        "<member><name>username</name><value><string>alice</string></value></member>"
                        "<member><name>display_name</name><value><string>Alice</string></value></member>"
                        "<member><name>blog_title</name><value><struct><member><name>value</name><value><string>Primary Blog</string></value></member></struct></member>"
                        "</struct></value></param></params></methodResponse>"
                    )
                self._send_text(200, "text/xml; charset=utf-8", xml)
                return

            # Telegram RPC endpoints: /mtproto/<method>
            if path.startswith("/mtproto/"):
                method = path[len("/mtproto/"):]
                lower = method.lower()
                if "star" in lower:
                    self._send_json(200, {
                        "ok": True,
                        "allowed": True,
                        "settled": True,
                        "status": "settled",
                        "revision": f"rev_{state.next_id()}",
                        "balance": 500,
                        "amount": 500,
                        "nanos": 0,
                        "capabilities": ["stars", "gifts"],
                        "wallets": [{"account": "acc_primary", "balance": 500, "pending": 0}],
                        "offers": [
                            {"id": "stars_100", "stars": 100, "priceLabel": "$1.99"},
                            {"id": "stars_500", "stars": 500, "priceLabel": "$8.99"},
                        ],
                        "apps": [{"name": "Wallet", "stars": True, "url": "https://t.me/wallet"}],
                        "posts": [{"channel": "@telegram", "id": 1, "limit": 100, "total": 50, "senders": []}],
                        "catalog": [
                            {"id": "stars_100", "stars": 100, "priceLabel": "$1.99"},
                            {"id": "stars_500", "stars": 500, "priceLabel": "$8.99"},
                        ],
                        "tiers": [
                            {"id": "stars_100", "stars": 100, "priceLabel": "$1.99"},
                            {"id": "stars_500", "stars": 500, "priceLabel": "$8.99"},
                        ],
                    })
                    return
                if "premium" in lower or "billing" in lower:
                    plans = [
                        {"id": "monthly", "title": "Monthly", "priceLabel": "$4.99/mo"},
                        {"id": "annual", "title": "Annual", "priceLabel": "$35.99/yr"},
                    ]
                    self._send_json(200, {
                        "ok": True,
                        "allowed": True,
                        "revision": f"rev_{state.next_id()}",
                        "plans": plans,
                        "products": plans,
                    })
                    return
                if "hashtag" in lower or "search" in lower:
                    tag = str(body.get("hashtag") or body.get("q") or "#news").lower()
                    if "empty" in tag or "unknown" in tag:
                        self._send_json(200, {"ok": True, "allowed": True, "revision": "rev_1", "posts": [], "next": ""})
                        return
                    self._send_json(200, {
                        "ok": True,
                        "allowed": True,
                        "revision": f"rev_{state.next_id()}",
                        "posts": [
                            {
                                "channel": "@telegram",
                                "id": 101,
                                "public": True,
                                "text": f"Release update for {tag}",
                                "factCheck": "Verified against official changelog",
                                "source": "https://telegram.org/blog",
                                "date": 1700000000,
                            },
                            {
                                "channel": "@durov",
                                "id": 102,
                                "public": True,
                                "text": f"Community highlights {tag}",
                                "date": 1700000100,
                            },
                        ],
                        "next": "cursor_2",
                    })
                    return
                seq = state.next_id()
                with state.lock:
                    state.telegram_store[method] = body
                self._send_json(200, {"ok": True, "id": seq, "revision": str(seq), "allowed": True})
                return

            # Matrix endpoints
            if path in ("/_matrix/client/unstable/org.matrix.simplified_msc3575/sync", "/_matrix/client/unstable/org.matrix.msc3575/sync"):
                is_initial = "pos=" not in parsed.query
                conn_id = str(body.get("conn_id") or "")
                if not is_initial:
                    time.sleep(0.4)
                    self._send_json(200, {"pos": f"pos_{state.next_id()}"})
                    return
                if conn_id == "encryption":
                    self._send_json(200, {
                        "pos": f"pos_{state.next_id()}",
                        "extensions": {"to_device": {"next_batch": "td_1", "events": []}, "e2ee": {"device_lists": {"changed": [], "left": []}, "device_one_time_keys_count": {"signed_curve25519": 50}}},
                    })
                    return
                with state.lock:
                    pinned = list(state.matrix_pinned)
                    events = list(state.matrix_events)
                self._send_json(200, {
                    "pos": f"pos_{state.next_id()}",
                    "lists": {"all_rooms": {"count": 1, "ops": [{"op": "SYNC", "range": [0, 0], "room_ids": ["!eng:localhost"]}]}},
                    "rooms": {
                        "!eng:localhost": {
                            "name": "Engineering",
                            "initial": True,
                            "num_live": 1,
                            "required_state": [
                                {"event_id": "$st1", "sender": "@alice:localhost", "origin_server_ts": 1700000000000, "type": "m.room.name", "state_key": "", "content": {"name": "Engineering"}},
                                {"event_id": "$st2", "sender": "@alice:localhost", "origin_server_ts": 1700000000001, "type": "m.room.member", "state_key": "@alice:localhost", "content": {"membership": "join", "displayname": "Alice"}},
                                {"event_id": "$st3", "sender": "@alice:localhost", "origin_server_ts": 1700000000002, "type": "m.room.power_levels", "state_key": "", "content": {"users_default": 50, "redact": 50, "events": {"m.room.pinned_events": 50, "m.room.redaction": 50}}},
                                {"event_id": "$st4", "sender": "@alice:localhost", "origin_server_ts": 1700000000003, "type": "m.room.pinned_events", "state_key": "", "content": {"pinned": pinned}},
                            ],
                            "timeline": events,
                        }
                    },
                })
                return

            if path == "/_matrix/client/v3/login":
                self._send_json(200, {
                    "user_id": "@alice:localhost",
                    "device_id": "LTBDEV1",
                    "access_token": "ltb_mock_token",
                })
                return

            if path == "/_matrix/client/v3/logout":
                self._send_json(200, {})
                return

            if path == "/_matrix/client/v3/account/deactivate":
                auth = body.get("auth") or {}
                if not auth:
                    self._send_json(401, {
                        "flows": [{"stages": ["m.login.password"]}],
                        "params": {},
                        "session": "ltb_uia_deactivate",
                    })
                    return
                if auth.get("password") not in (None, "", "ltbpass123"):
                    self._send_json(401, {
                        "errcode": "M_FORBIDDEN",
                        "error": "Invalid password",
                        "flows": [{"stages": ["m.login.password"]}],
                        "params": {},
                        "session": "ltb_uia_deactivate",
                    })
                    return
                with state.lock:
                    state.deactivated = True
                self._send_json(200, {"id_server_unbind_result": "success"})
                return

            if path == "/_matrix/client/v3/keys/device_signing/upload":
                auth = body.get("auth") or {}
                if not auth:
                    self._send_json(401, {
                        "flows": [{"stages": ["m.login.password"]}],
                        "params": {},
                        "session": "ltb_uia_reset",
                    })
                    return
                if auth.get("password") not in (None, "", "ltbpass123"):
                    self._send_json(401, {
                        "errcode": "M_FORBIDDEN",
                        "error": "Invalid password",
                        "flows": [{"stages": ["m.login.password"]}],
                        "params": {},
                        "session": "ltb_uia_reset",
                    })
                    return
                with state.lock:
                    state.identity_reset_count += 1
                self._send_json(200, {"master_key": {}, "device_keys": {}})
                return

            if path == "/_matrix/client/v3/keys/query":
                self._send_json(200, {"master_key": {}, "device_keys": {}})
                return

            if path == "/_matrix/client/v3/keys/upload":
                self._send_json(200, {"one_time_key_counts": {"signed_curve25519": 50}})
                return

            if path == "/_matrix/client/v3/keys/claim":
                self._send_json(200, {"one_time_keys": {}, "failures": {}})
                return

            if path == "/_matrix/client/v3/keys/signatures/upload":
                self._send_json(200, {"failures": {}})
                return

            if path.endswith("/send/m.room.message"):
                eid = f"$msg_{state.next_id()}"
                with state.lock:
                    state.matrix_events.append({
                        "event_id": eid,
                        "type": "m.room.message",
                        "sender": "@alice:localhost",
                        "origin_server_ts": int(time.time() * 1000),
                        "content": body,
                    })
                self._send_json(200, {"event_id": eid})
                return

            # WordPress / Wikipedia / Signal mock POST routes
            if "/support/tickets" in path or "/rest/v1.1/" in path or "/wp-json/" in path:
                self._send_json(200, {"ok": True, "id": state.next_id(), "status": "created"})
                return
            if "/w/api.php" in path or "/api/rest_v1/" in path:
                self._send_json(200, {"ok": True, "id": state.next_id()})
                return
            if path.startswith(("/v1/", "/v2/", "/registration/", "/stickers/")):
                self._send_json(200, {"ok": True, "verified": True, "token": "ltb_signal_token"})
                return

            self._send_json(200, {"ok": True})

        def do_PUT(self) -> None:
            parsed = urlparse(self.path)
            path = parsed.path
            body = self._read_json()
            fault = self._check_fault(path)
            if fault is not None:
                self._send_json(fault, {"errcode": "M_UNKNOWN", "error": f"Injected fault {fault}"})
                return

            if "/sendToDevice/" in path:
                self._send_json(200, {})
                return

            if "/state/m.room.pinned_events" in path:
                with state.lock:
                    state.matrix_pinned = [str(x) for x in (body.get("pinned") or [])]
                self._send_json(200, {"event_id": f"$pin_{state.next_id()}"})
                return

            if "/send/m.room.message/" in path:
                eid = f"$msg_{state.next_id()}"
                with state.lock:
                    state.matrix_events.append({
                        "event_id": eid,
                        "type": "m.room.message",
                        "sender": "@alice:localhost",
                        "origin_server_ts": int(time.time() * 1000),
                        "content": body,
                    })
                self._send_json(200, {"event_id": eid})
                return

            self._send_json(200, {"event_id": f"$ev_{state.next_id()}"})

    return Handler


class MockServerHandle:
    def __init__(self, host: str = "127.0.0.1", port: int = 18080) -> None:
        self.host = host
        self.port = port
        self.state = MockState()
        self._server: ThreadingHTTPServer | None = None
        self._thread: threading.Thread | None = None

    def start(self) -> "MockServerHandle":
        self._server = ThreadingHTTPServer((self.host, self.port), _make_handler(self.state))
        self.port = int(self._server.server_address[1])
        self._thread = threading.Thread(target=self._server.serve_forever, daemon=True)
        self._thread.start()
        return self

    def stop(self) -> None:
        if self._server is not None:
            self._server.shutdown()
            self._server.server_close()
            self._server = None
        if self._thread is not None:
            self._thread.join(timeout=3)
            self._thread = None

    def __enter__(self) -> "MockServerHandle":
        return self.start()

    def __exit__(self, *_args: Any) -> None:
        self.stop()


def main() -> int:
    parser = argparse.ArgumentParser(description="Run local LTB mock HTTP server.")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=18080)
    args = parser.parse_args()
    with MockServerHandle(args.host, args.port) as srv:
        print(f"LTB Mock Server listening on http://{srv.host}:{srv.port}", flush=True)
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
