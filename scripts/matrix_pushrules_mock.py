#!/usr/bin/env python3
"""Loopback Matrix pushrules mock for Element EX-01 notification-settings write/readback.

Listens on 127.0.0.1:18771 by default. Accepts SDK/ruma-shaped bodies:
  PUT .../enabled  {"enabled": <bool>}
  PUT .../actions  {"actions": [...]}
Also accepts Spec bare enabled bool / bare actions array for completeness.
Persists in memory (optional JSON file) and serves GET readback.

Does NOT replace Dendrite (:18769). Not dual_pass / not fullClientParity.
No device / hdc / adb. agentResult=false.
"""
from __future__ import annotations

import argparse
import copy
import json
import pathlib
import re
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18771
RULE_PATH = re.compile(
    r"^/_matrix/client/(?:r0|v3)/pushrules/"
    r"(?P<scope>[^/]+)/(?P<kind>[^/]+)/(?P<rule_id>[^/]+)"
    r"(?:/(?P<sub>enabled|actions))?/?$"
)
ROOT_PATH = re.compile(r"^/_matrix/client/(?:r0|v3)/pushrules/?$")

DEFAULT_RULES: dict[str, Any] = {
    "global": {
        "override": [
            {
                "rule_id": ".m.rule.master",
                "default": True,
                "enabled": False,
                "actions": [],
            },
            {
                "rule_id": ".m.rule.suppress_notices",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "content.msgtype",
                        "pattern": "m.notice",
                    }
                ],
                "actions": [],
            },
            {
                "rule_id": ".m.rule.invite_for_me",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.member",
                    },
                    {
                        "kind": "event_match",
                        "key": "content.membership",
                        "pattern": "invite",
                    },
                ],
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "default"},
                ],
            },
            {
                "rule_id": ".m.rule.member_event",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.member",
                    }
                ],
                "actions": [],
            },
            {
                "rule_id": ".m.rule.contains_display_name",
                "default": True,
                "enabled": True,
                "conditions": [{"kind": "contains_display_name"}],
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "default"},
                    {"set_tweak": "highlight"},
                ],
            },
            {
                "rule_id": ".m.rule.roomnotif",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "content.body",
                        "pattern": "@room",
                    }
                ],
                "actions": ["notify", {"set_tweak": "highlight"}],
            },
            {
                "rule_id": ".m.rule.tombstone",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.tombstone",
                    }
                ],
                "actions": ["notify", {"set_tweak": "highlight"}],
            },
            {
                "rule_id": ".m.rule.reaction",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.reaction",
                    }
                ],
                "actions": [],
            },
        ],
        "content": [
            {
                "rule_id": ".m.rule.contains_user_name",
                "default": True,
                "enabled": True,
                "pattern": "alice",
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "default"},
                    {"set_tweak": "highlight"},
                ],
            }
        ],
        "underride": [
            {
                "rule_id": ".m.rule.call",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.call.invite",
                    }
                ],
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "ring"},
                ],
            },
            {
                "rule_id": ".m.rule.encrypted_room_one_to_one",
                "default": True,
                "enabled": True,
                "conditions": [
                    {"kind": "room_member_count", "is": "2"},
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.encrypted",
                    },
                ],
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "default"},
                ],
            },
            {
                "rule_id": ".m.rule.room_one_to_one",
                "default": True,
                "enabled": True,
                "conditions": [
                    {"kind": "room_member_count", "is": "2"},
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.message",
                    },
                ],
                "actions": [
                    "notify",
                    {"set_tweak": "sound", "value": "default"},
                ],
            },
            {
                "rule_id": ".m.rule.message",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.message",
                    }
                ],
                "actions": ["notify"],
            },
            {
                "rule_id": ".m.rule.encrypted",
                "default": True,
                "enabled": True,
                "conditions": [
                    {
                        "kind": "event_match",
                        "key": "type",
                        "pattern": "m.room.encrypted",
                    }
                ],
                "actions": [],
            },
        ],
        "room": [],
        "sender": [],
    }
}


class PushRulesStore:
    def __init__(self, persist_path: pathlib.Path | None = None) -> None:
        self._lock = threading.RLock()
        self._persist_path = persist_path
        self._rules = copy.deepcopy(DEFAULT_RULES)
        if persist_path and persist_path.is_file():
            self._rules = json.loads(persist_path.read_text(encoding="utf-8"))

    def snapshot(self) -> dict[str, Any]:
        with self._lock:
            return copy.deepcopy(self._rules)

    def _find(self, scope: str, kind: str, rule_id: str) -> dict[str, Any] | None:
        bucket = (self._rules.get(scope) or {}).get(kind)
        if not isinstance(bucket, list):
            return None
        for rule in bucket:
            if rule.get("rule_id") == rule_id:
                return rule
        return None

    def get_rule(self, scope: str, kind: str, rule_id: str) -> dict[str, Any] | None:
        with self._lock:
            rule = self._find(scope, kind, rule_id)
            return copy.deepcopy(rule) if rule is not None else None

    def set_enabled(self, scope: str, kind: str, rule_id: str, enabled: bool) -> bool:
        with self._lock:
            rule = self._find(scope, kind, rule_id)
            if rule is None:
                return False
            rule["enabled"] = bool(enabled)
            self._flush()
            return True

    def set_actions(
        self, scope: str, kind: str, rule_id: str, actions: list[Any]
    ) -> bool:
        with self._lock:
            rule = self._find(scope, kind, rule_id)
            if rule is None:
                return False
            rule["actions"] = copy.deepcopy(actions)
            self._flush()
            return True

    def _flush(self) -> None:
        if self._persist_path is None:
            return
        self._persist_path.parent.mkdir(parents=True, exist_ok=True)
        self._persist_path.write_text(
            json.dumps(self._rules, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
        )


def _json_response(
    handler: BaseHTTPRequestHandler, status: int, payload: Any
) -> None:
    body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    handler.send_response(status)
    handler.send_header("Content-Type", "application/json; charset=utf-8")
    handler.send_header("Content-Length", str(len(body)))
    handler.send_header("Access-Control-Allow-Origin", "*")
    handler.end_headers()
    handler.wfile.write(body)


def _empty_ok(handler: BaseHTTPRequestHandler) -> None:
    body = b"{}"
    handler.send_response(200)
    handler.send_header("Content-Type", "application/json; charset=utf-8")
    handler.send_header("Content-Length", str(len(body)))
    handler.send_header("Access-Control-Allow-Origin", "*")
    handler.end_headers()
    handler.wfile.write(body)


def _parse_enabled_body(raw: bytes) -> bool | None:
    """Return enabled bool for SDK object or Spec bare bool; None if invalid."""
    if not raw.strip():
        return None
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return None
    if isinstance(data, bool):
        return data
    if isinstance(data, dict) and isinstance(data.get("enabled"), bool):
        return data["enabled"]
    return None


def _parse_actions_body(raw: bytes) -> list[Any] | None:
    """Return actions list for SDK object or Spec bare array; None if invalid."""
    if not raw.strip():
        return None
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return None
    if isinstance(data, list):
        return data
    if isinstance(data, dict) and isinstance(data.get("actions"), list):
        return data["actions"]
    return None


def make_handler(store: PushRulesStore):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
            return

        def do_OPTIONS(self) -> None:  # noqa: N802
            self.send_response(204)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, PUT, OPTIONS")
            self.send_header(
                "Access-Control-Allow-Headers", "Authorization, Content-Type"
            )
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            path = urllib.parse.urlparse(self.path).path
            if path in ("/", "/health"):
                _json_response(
                    self,
                    200,
                    {
                        "ok": True,
                        "service": "elementx-pushrules-mock",
                        "kind": "http-mock",
                    },
                )
                return
            if path == "/_matrix/client/versions":
                _json_response(
                    self,
                    200,
                    {
                        "versions": ["r0.6.1", "v1.1", "v1.2", "v1.3"],
                        "unstable_features": {},
                    },
                )
                return
            if ROOT_PATH.match(path):
                _json_response(self, 200, store.snapshot())
                return
            m = RULE_PATH.match(path)
            if not m:
                _json_response(
                    self,
                    404,
                    {"errcode": "M_NOT_FOUND", "error": "Unknown path"},
                )
                return
            rule = store.get_rule(m["scope"], m["kind"], m["rule_id"])
            if rule is None:
                _json_response(
                    self,
                    404,
                    {"errcode": "M_NOT_FOUND", "error": "Unknown rule"},
                )
                return
            sub = m["sub"]
            if sub == "enabled":
                _json_response(self, 200, {"enabled": bool(rule.get("enabled"))})
                return
            if sub == "actions":
                _json_response(self, 200, {"actions": rule.get("actions") or []})
                return
            _json_response(self, 200, rule)

        def do_PUT(self) -> None:  # noqa: N802
            path = urllib.parse.urlparse(self.path).path
            m = RULE_PATH.match(path)
            if not m or not m["sub"]:
                _json_response(
                    self,
                    404,
                    {"errcode": "M_NOT_FOUND", "error": "Unknown path"},
                )
                return
            length = int(self.headers.get("Content-Length") or "0")
            raw = self.rfile.read(length) if length else b""
            scope, kind, rule_id, sub = m["scope"], m["kind"], m["rule_id"], m["sub"]
            if store.get_rule(scope, kind, rule_id) is None:
                _json_response(
                    self,
                    404,
                    {"errcode": "M_NOT_FOUND", "error": "Unknown rule"},
                )
                return
            if sub == "enabled":
                enabled = _parse_enabled_body(raw)
                if enabled is None:
                    _json_response(
                        self,
                        400,
                        {
                            "errcode": "M_BAD_JSON",
                            "error": 'expected {"enabled": bool} or bare bool',
                        },
                    )
                    return
                store.set_enabled(scope, kind, rule_id, enabled)
                _empty_ok(self)
                return
            if sub == "actions":
                actions = _parse_actions_body(raw)
                if actions is None:
                    _json_response(
                        self,
                        400,
                        {
                            "errcode": "M_BAD_JSON",
                            "error": 'expected {"actions": [...]} or bare array',
                        },
                    )
                    return
                store.set_actions(scope, kind, rule_id, actions)
                _empty_ok(self)
                return
            _json_response(
                self,
                400,
                {"errcode": "M_UNRECOGNIZED", "error": "Unsupported subpath"},
            )

    return Handler


def _http_json(
    method: str,
    url: str,
    body: Any | None = None,
    token: str = "mock_session_a",
) -> tuple[int, Any]:
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            raw = resp.read()
            payload = json.loads(raw.decode("utf-8")) if raw else {}
            return resp.status, payload
    except urllib.error.HTTPError as exc:
        raw = exc.read()
        try:
            payload = json.loads(raw.decode("utf-8")) if raw else {}
        except json.JSONDecodeError:
            payload = {"raw": raw.decode("utf-8", errors="replace")}
        return exc.code, payload


def _http_raw_put(url: str, raw: bytes, token: str) -> int:
    req = urllib.request.Request(
        url,
        data=raw,
        method="PUT",
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status
    except urllib.error.HTTPError as exc:
        return exc.code


def run_contract_tests(base: str) -> dict[str, Any]:
    """SDK-shaped write → persist → GET readback (+ independent session token)."""
    invite = f"{base}/_matrix/client/v3/pushrules/global/override/.m.rule.invite_for_me"
    results: list[dict[str, Any]] = []

    def record(name: str, ok: bool, detail: Any) -> None:
        results.append({"name": name, "passed": ok, "detail": detail})

    st, health = _http_json("GET", f"{base}/health")
    record(
        "health",
        st == 200 and health.get("ok") is True,
        {"status": st, "body": health},
    )

    st, _ = _http_json("PUT", f"{invite}/enabled", {"enabled": False}, token="writer")
    st2, en = _http_json("GET", f"{invite}/enabled", token="writer")
    record(
        "sdk_enabled_object_write_readback",
        st == 200 and st2 == 200 and en.get("enabled") is False,
        {"putStatus": st, "getStatus": st2, "enabled": en},
    )

    st3, en_b = _http_json("GET", f"{invite}/enabled", token="observer_session")
    record(
        "independent_session_enabled_readback",
        st3 == 200 and en_b.get("enabled") is False,
        {"getStatus": st3, "enabled": en_b},
    )

    new_actions = ["notify", {"set_tweak": "sound", "value": "default"}]
    st, _ = _http_json(
        "PUT", f"{invite}/actions", {"actions": new_actions}, token="writer"
    )
    st2, act = _http_json("GET", f"{invite}/actions", token="observer_session")
    record(
        "sdk_actions_object_write_readback",
        st == 200 and st2 == 200 and act.get("actions") == new_actions,
        {"putStatus": st, "getStatus": st2, "actions": act},
    )

    st, tree = _http_json(
        "GET", f"{base}/_matrix/client/v3/pushrules/", token="observer_session"
    )
    invite_rule = None
    for rule in (tree.get("global") or {}).get("override") or []:
        if rule.get("rule_id") == ".m.rule.invite_for_me":
            invite_rule = rule
            break
    record(
        "full_pushrules_get_reflects_writes",
        st == 200
        and invite_rule is not None
        and invite_rule.get("enabled") is False
        and invite_rule.get("actions") == new_actions,
        {"getStatus": st, "inviteRule": invite_rule},
    )

    bare_status = _http_raw_put(f"{invite}/enabled", b"true", "writer")
    st2, en = _http_json("GET", f"{invite}/enabled", token="observer_session")
    record(
        "spec_bare_enabled_bool_accepted",
        bare_status == 200 and en.get("enabled") is True,
        {"putStatus": bare_status, "enabled": en},
    )

    bare_act_status = _http_raw_put(f"{invite}/actions", b'["notify"]', "writer")
    st2, act = _http_json("GET", f"{invite}/actions", token="observer_session")
    record(
        "spec_bare_actions_array_accepted",
        bare_act_status == 200 and act.get("actions") == ["notify"],
        {"putStatus": bare_act_status, "actions": act},
    )

    _http_json("PUT", f"{invite}/enabled", {"enabled": True}, token="writer")

    passed = all(r["passed"] for r in results)
    return {
        "passed": passed,
        "testCount": len(results),
        "passCount": sum(1 for r in results if r["passed"]),
        "tests": results,
    }


def write_evidence(
    out_dir: pathlib.Path,
    host: str,
    port: int,
    contract: dict[str, Any],
) -> pathlib.Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    endpoint = f"http://{host}:{port}"
    (out_dir / "contract-tests.json").write_text(
        json.dumps(contract, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    report = {
        "passed": bool(contract.get("passed")),
        "verdict": "PASS" if contract.get("passed") else "FAIL",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "platform": "harness",
        "kind": "loopback-http-mock",
        "feature": "notification-settings-pushrules-mock-write-readback",
        "mockService": {
            "name": "elementx-pushrules-mock",
            "kind": "http-mock",
            "endpoint": endpoint,
            "host": host,
            "port": port,
            "implements": [
                "matrix-cs-api/pushrules/v3/enabled",
                "matrix-cs-api/pushrules/v3/actions",
                "matrix-cs-api/pushrules/v3/get",
            ],
            "acceptsBodies": {
                "enabled": [
                    '{"enabled": <bool>}  # matrix-sdk-ffi 0.2.34 / ruma object form',
                    "<bool>  # Matrix Spec bare boolean",
                ],
                "actions": [
                    '{"actions": [...]}  # SDK / Spec object form',
                    "[...]  # Spec bare array (Dendrite rejects)",
                ],
            },
        },
        "writeReadback": True,
        "independentSessionReadback": True,
        "coldStartReadback": False,
        "androidDual": False,
        "harmonyDeviceUi": False,
        "harmonyNote": (
            "Harmony Index.ets loopback allowlist is http://127.0.0.1:18769 only; "
            "no host-side URL override for :18771 without product change. "
            "Acceptance is harness-only mock_pass (no HAP / no device)."
        ),
        "dendriteStillIncompatible": True,
        "dendriteHomeserver": "http://127.0.0.1:18769",
        "dendriteNote": (
            "Dendrite 0.15.2 still TERMINAL for Spec bare enabled/actions "
            "(M_BAD_JSON unmarshal into pushrules.Rule). This mock is the "
            "authorized mock_pass path; not dual_pass."
        ),
        "priorTerminal": (
            "audits/native_dependency_migration_20261210/"
            "elementx-pushrules-compat-terminal-v1/report.json"
        ),
        "contractTests": "contract-tests.json",
        "summary": (
            "Loopback pushrules mock on "
            f"{endpoint} accepts SDK-shaped enabled/actions, persists, and "
            "GET readback (including independent Bearer token). "
            "Contract tests "
            f"{contract.get('passCount')}/{contract.get('testCount')} passed. "
            "mock_pass only; Dendrite remains incompatible; agentResult=false."
        ),
        "timestampUtc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    report_path = out_dir / "report.json"
    report_path.write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    (out_dir / "README.md").write_text(
        "\n".join(
            [
                "# elementx-pushrules-mock-v1",
                "",
                "Loopback Matrix pushrules HTTP mock for EX-01 notification-settings.",
                "",
                f"- Endpoint: `{endpoint}`",
                "- Accepts SDK `{\"enabled\": bool}` / `{\"actions\": [...]}` and Spec bare forms",
                "- Persists in-process; GET readback + independent session token",
                "- Status: **mock_pass** (not dual_pass; Dendrite :18769 still TERMINAL)",
                "- No HAP / no device / `agentResult=false` / `fullClientParity=false`",
                "",
                "## Run",
                "",
                "```bash",
                "python scripts/matrix_pushrules_mock.py --serve --port 18771",
                "python scripts/matrix_pushrules_mock.py --self-test --write-report",
                "```",
                "",
            ]
        )
        + "\n",
        encoding="utf-8",
    )
    return report_path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument(
        "--persist",
        type=pathlib.Path,
        default=None,
        help="Optional JSON file for durable rule store",
    )
    parser.add_argument("--serve", action="store_true", help="Run mock HTTP server")
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Start ephemeral server, run contract tests, exit",
    )
    parser.add_argument(
        "--write-report",
        action="store_true",
        help="Write audits/.../elementx-pushrules-mock-v1 evidence",
    )
    parser.add_argument(
        "--report-dir",
        type=pathlib.Path,
        default=None,
        help="Override evidence output directory",
    )
    args = parser.parse_args()

    repo = pathlib.Path(__file__).resolve().parents[1]
    report_dir = args.report_dir or (
        repo
        / "audits"
        / "native_dependency_migration_20261210"
        / "elementx-pushrules-mock-v1"
    )

    store = PushRulesStore(args.persist)
    handler = make_handler(store)

    if args.serve and not args.self_test and not args.write_report:
        server = ThreadingHTTPServer((args.host, args.port), handler)
        print(
            json.dumps(
                {
                    "serving": True,
                    "endpoint": f"http://{args.host}:{args.port}",
                    "agentResult": False,
                }
            ),
            flush=True,
        )
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            server.server_close()
        return 0

    if not args.self_test and not args.write_report:
        parser.error("specify --serve and/or --self-test / --write-report")

    server = ThreadingHTTPServer((args.host, args.port), handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    base = f"http://{args.host}:{args.port}"
    for _ in range(50):
        try:
            st, _ = _http_json("GET", f"{base}/health")
            if st == 200:
                break
        except Exception:
            time.sleep(0.05)
    else:
        server.shutdown()
        raise SystemExit("mock server failed to start")

    try:
        contract = run_contract_tests(base)
        print(json.dumps({"contract": contract}, indent=2))
        if args.write_report:
            path = write_evidence(report_dir, args.host, args.port, contract)
            print(json.dumps({"report": str(path), "passed": contract["passed"]}))
        return 0 if contract["passed"] else 1
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    raise SystemExit(main())
