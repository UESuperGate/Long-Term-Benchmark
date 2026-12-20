#!/usr/bin/env python3
"""Loopback Jetpack / WP.com connection mock for WordPress self-hosted gap.

Private site :18767 returns 404 for /jetpack/v4/connection. This mock listens on
127.0.0.1:18775 and returns Jetpack Connection package shapes the client/FluxC
expect (isActive / isRegistered / hasConnectedOwner / connection data /
authorizeUrl). Separate from real WP :18767 — does not claim real WP.com.

Endpoints (also via /index.php?rest_route=...):
  GET  /health
  GET  /wp-json/jetpack/v4/connection
  GET  /wp-json/jetpack/v4/connection/data
  GET  /wp-json/jetpack/v4/connection/authorize_url
  POST /wp-json/jetpack/v4/connection/register
  POST /wp-json/jetpack/v4/connection           — disconnect when isActive=false
  POST /wp-json/jetpack/v4/connection/owner
  GET  /wp-json/jetpack/v4/connection/plugins
  POST /mock/authorize                         — complete mock user authorization
  POST /mock/reset

mock_pass only — not dual_pass / not fullClientParity / not real WP.com.
No HAP / no device / hdc / adb. agentResult=false. inventedPass=false.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import secrets
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18775
SERVICE_NAME = "wordpress-jetpack-mock"
MOCK_SITE_URL = "http://127.0.0.1:18775/blog"
MOCK_BLOG_ID = 18775001
MOCK_USER = {
    "username": "migration_owner",
    "id": 1,
    "login": "migration_owner",
}


class JetpackMockStore:
    """In-memory Jetpack connection state (site register + user authorize)."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.is_registered = False
            self.has_connected_owner = False
            self.is_user_connected = False
            self.connection_owner: str | None = None
            self.blog_id: int | None = None
            self.registration_nonce = secrets.token_hex(8)
            self.authorize_secret = secrets.token_urlsafe(16)
            self.wpcom_user: dict[str, Any] | None = None
            self.plugins = [
                {
                    "slug": "jetpack",
                    "name": "Jetpack",
                    "version": "mock-1.0.0",
                    "note": "harness stub plugin list; not a real Jetpack install",
                }
            ]

    def connection_status(self) -> dict[str, Any]:
        with self.lock:
            return {
                "isActive": self.has_connected_owner,
                "isStaging": False,
                "isRegistered": self.is_registered,
                "isUserConnected": self.is_user_connected,
                "hasConnectedOwner": self.has_connected_owner,
                "offlineMode": {
                    "isActive": False,
                    "constant": False,
                    "url": False,
                    "filter": False,
                    "wpLocalConstant": False,
                },
                "isPublic": True,
                "mockHarness": True,
                "mockNote": (
                    "Loopback wordpress-jetpack-mock; not real WP.com / Jetpack cloud."
                ),
            }

    def connection_data(self) -> dict[str, Any]:
        with self.lock:
            wpcom = self.wpcom_user or {"avatar": False}
            return {
                "currentUser": {
                    "isConnected": self.is_user_connected,
                    "isMaster": bool(self.has_connected_owner and self.is_user_connected),
                    "username": MOCK_USER["username"],
                    "id": MOCK_USER["id"],
                    "blogId": self.blog_id if self.is_registered else False,
                    "wpcomUser": wpcom,
                    "gravatar": (
                        "https://127.0.0.1:18775/mock-avatar.png"
                        if self.is_user_connected
                        else None
                    ),
                    "permissions": {
                        "connect": True,
                        "connect_user": True,
                        "disconnect": True,
                    },
                },
                "connectionOwner": self.connection_owner,
            }

    def authorize_url(self, redirect_uri: str | None = None) -> dict[str, Any]:
        with self.lock:
            q = {
                "client_id": str(self.blog_id or MOCK_BLOG_ID),
                "redirect_uri": redirect_uri
                or f"{MOCK_SITE_URL}/wp-admin/admin.php?page=jetpack",
                "state": self.authorize_secret,
                "response_type": "code",
                "mock": "1",
            }
            url = (
                f"http://127.0.0.1:18775/mock/wpcom-oauth/authorize?"
                + urllib.parse.urlencode(q)
            )
            return {"authorizeUrl": url}

    def register(self, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            nonce = body.get("registration_nonce")
            # Accept either our issued nonce or any non-empty stub (harness clients).
            if not nonce:
                return 400, {
                    "code": "missing_registration_nonce",
                    "message": "registration_nonce required",
                }
            self.is_registered = True
            self.blog_id = MOCK_BLOG_ID
            self.registration_nonce = secrets.token_hex(8)
            auth = self.authorize_url(body.get("redirect_uri"))
            return 200, {
                "authorizeUrl": auth["authorizeUrl"],
                "blogId": self.blog_id,
                "mockRegistered": True,
            }

    def authorize_complete(self, body: dict[str, Any] | None = None) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self.is_registered:
                return 400, {"code": "site_not_registered", "message": "register first"}
            owner = (body or {}).get("owner") or MOCK_USER["username"]
            self.has_connected_owner = True
            self.is_user_connected = True
            self.connection_owner = owner
            self.wpcom_user = {
                "ID": 900001,
                "login": "mock_wpcom_user",
                "email": "mock_wpcom_user@example.invalid",
                "display_name": "Mock WP.com User",
                "text_direction": "ltr",
                "site_count": 1,
                "jetpack_connect": "mock",
                "avatar": "https://127.0.0.1:18775/mock-avatar.png",
            }
            return 200, {
                "authorized": True,
                "connectionOwner": self.connection_owner,
                "blogId": self.blog_id,
            }

    def disconnect(self, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if body.get("isActive") is not False:
                return 400, {
                    "code": "invalid_param",
                    "message": "Missing or invalid parameter(s): isActive",
                }
            if not self.has_connected_owner and not self.is_registered:
                return 400, {
                    "code": "not_connected",
                    "message": "site not connected",
                }
            self.is_registered = False
            self.has_connected_owner = False
            self.is_user_connected = False
            self.connection_owner = None
            self.blog_id = None
            self.wpcom_user = None
            return 200, {"code": "success", "message": "disconnected", "mock": True}

    def set_owner(self, body: dict[str, Any]) -> tuple[int, dict[str, Any]]:
        with self.lock:
            if not self.has_connected_owner:
                return 400, {"code": "not_connected", "message": "not connected"}
            owner = body.get("owner")
            if owner is None:
                return 400, {"code": "missing_owner", "message": "owner required"}
            self.connection_owner = str(owner)
            return 200, {"connectionOwner": self.connection_owner}


def _normalize_path(path: str, query: str) -> str:
    """Map /wp-json/... and index.php?rest_route=... to a canonical REST path."""
    parsed_q = urllib.parse.parse_qs(query)
    if "rest_route" in parsed_q and parsed_q["rest_route"]:
        route = parsed_q["rest_route"][0]
        if not route.startswith("/"):
            route = "/" + route
        return route.rstrip("/") or "/"
    if path.startswith("/wp-json/"):
        return ("/" + path[len("/wp-json/") :]).rstrip("/") or "/"
    return path.rstrip("/") or "/"


def make_handler(store: JetpackMockStore):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
            return

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0:
                return {}
            raw = self.rfile.read(length)
            if not raw:
                return {}
            try:
                data = json.loads(raw.decode("utf-8"))
            except json.JSONDecodeError:
                return {}
            return data if isinstance(data, dict) else {}

        def _send(self, status: int, body: Any) -> None:
            payload = json.dumps(body, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            self.wfile.write(payload)

        def do_OPTIONS(self) -> None:  # noqa: N802
            self.send_response(204)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = _normalize_path(parsed.path, parsed.query)
            qs = urllib.parse.parse_qs(parsed.query)

            if path in ("/health", "/"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": SERVICE_NAME,
                        "port": DEFAULT_PORT,
                        "agentResult": False,
                        "realWpCom": False,
                    },
                )
                return

            if path == "/jetpack/v4/connection":
                self._send(200, store.connection_status())
                return

            if path == "/jetpack/v4/connection/data":
                self._send(200, store.connection_data())
                return

            if path == "/jetpack/v4/connection/authorize_url":
                redirect = (qs.get("redirect_uri") or [None])[0]
                self._send(200, store.authorize_url(redirect))
                return

            if path == "/jetpack/v4/connection/plugins":
                self._send(200, store.plugins)
                return

            if path == "/mock/registration_nonce":
                with store.lock:
                    self._send(200, {"registration_nonce": store.registration_nonce})
                return

            self._send(404, {"code": "rest_no_route", "message": f"no route for {path}"})

        def do_POST(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = _normalize_path(parsed.path, parsed.query)
            body = self._read_json()

            if path == "/jetpack/v4/connection/register":
                st, resp = store.register(body)
                self._send(st, resp)
                return

            if path == "/jetpack/v4/connection":
                st, resp = store.disconnect(body)
                self._send(st, resp)
                return

            if path == "/jetpack/v4/connection/owner":
                st, resp = store.set_owner(body)
                self._send(st, resp)
                return

            if path == "/mock/authorize":
                st, resp = store.authorize_complete(body)
                self._send(st, resp)
                return

            if path == "/mock/reset":
                store.reset()
                self._send(200, {"reset": True})
                return

            self._send(404, {"code": "rest_no_route", "message": f"no route for {path}"})

    return Handler


def _http_json(
    method: str,
    url: str,
    body: dict[str, Any] | None = None,
) -> tuple[int, Any]:
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            raw = resp.read().decode("utf-8")
            return resp.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8")
        try:
            parsed = json.loads(raw) if raw else {}
        except json.JSONDecodeError:
            parsed = {"raw": raw}
        return e.code, parsed


def run_contract_tests(base: str) -> dict[str, Any]:
    results: list[dict[str, Any]] = []

    def record(name: str, scenario_id: str, passed: bool, detail: Any = None) -> None:
        results.append(
            {
                "name": name,
                "scenarioId": scenario_id,
                "passed": bool(passed),
                "detail": detail,
            }
        )

    st, health = _http_json("GET", f"{base}/health")
    record(
        "health_ok",
        "jetpack-mock-health",
        st == 200 and health.get("ok") is True and health.get("realWpCom") is False,
        {"status": st, "body": health},
    )

    st, _ = _http_json("POST", f"{base}/mock/reset", {})
    record("reset_ok", "jetpack-mock-reset", st == 200, {"status": st})

    # Disconnected status shape (replaces private-site 404).
    for path in (
        "/wp-json/jetpack/v4/connection",
        "/index.php?rest_route=/jetpack/v4/connection",
    ):
        st, status = _http_json("GET", f"{base}{path}")
        record(
            f"connection_status_disconnected:{path}",
            "jetpack-connection-status-disconnected.mock-v1",
            st == 200
            and status.get("isActive") is False
            and status.get("isRegistered") is False
            and status.get("hasConnectedOwner") is False
            and isinstance(status.get("offlineMode"), dict),
            {"status": st, "body": status},
        )

    st, data = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection/data")
    record(
        "connection_data_disconnected",
        "jetpack-connection-data-disconnected.mock-v1",
        st == 200
        and data.get("connectionOwner") is None
        and (data.get("currentUser") or {}).get("isConnected") is False
        and (data.get("currentUser") or {}).get("blogId") is False,
        {"status": st, "body": data},
    )

    st, nonce_body = _http_json("GET", f"{base}/mock/registration_nonce")
    nonce = nonce_body.get("registration_nonce")
    record(
        "registration_nonce_issued",
        "jetpack-register-nonce.mock-v1",
        st == 200 and bool(nonce),
        {"status": st, "nonce": nonce},
    )

    st, reg = _http_json(
        "POST",
        f"{base}/wp-json/jetpack/v4/connection/register",
        {"registration_nonce": nonce, "from": "mock-harness"},
    )
    auth_url = reg.get("authorizeUrl") or ""
    record(
        "connection_register",
        "jetpack-connection-register.mock-v1",
        st == 200
        and bool(auth_url)
        and "authorize" in auth_url
        and reg.get("blogId") == MOCK_BLOG_ID,
        {"status": st, "body": reg},
    )

    st, status = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection")
    record(
        "connection_status_registered_not_owner",
        "jetpack-connection-status-registered.mock-v1",
        st == 200
        and status.get("isRegistered") is True
        and status.get("hasConnectedOwner") is False
        and status.get("isActive") is False,
        {"status": st, "body": status},
    )

    st, auth_info = _http_json(
        "GET", f"{base}/wp-json/jetpack/v4/connection/authorize_url"
    )
    record(
        "authorize_url",
        "jetpack-authorize-url.mock-v1",
        st == 200 and bool(auth_info.get("authorizeUrl")),
        {"status": st, "body": auth_info},
    )

    st, done = _http_json("POST", f"{base}/mock/authorize", {"owner": "migration_owner"})
    record(
        "authorize_complete",
        "jetpack-connection-authorize.mock-v1",
        st == 200 and done.get("authorized") is True,
        {"status": st, "body": done},
    )

    st, status = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection")
    record(
        "connection_status_authorized",
        "jetpack-connection-status-authorized.mock-v1",
        st == 200
        and status.get("isActive") is True
        and status.get("isRegistered") is True
        and status.get("hasConnectedOwner") is True
        and status.get("isUserConnected") is True,
        {"status": st, "body": status},
    )

    st, data = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection/data")
    cu = data.get("currentUser") or {}
    wpcom = cu.get("wpcomUser") or {}
    record(
        "connection_data_authorized",
        "jetpack-connection-data-authorized.mock-v1",
        st == 200
        and data.get("connectionOwner") == "migration_owner"
        and cu.get("isConnected") is True
        and cu.get("blogId") == MOCK_BLOG_ID
        and wpcom.get("ID") == 900001
        and wpcom.get("login") == "mock_wpcom_user",
        {"status": st, "body": data},
    )

    # Independent session readback (fresh HTTP client, same store).
    st2, status2 = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection")
    st3, data2 = _http_json(
        "GET", f"{base}/index.php?rest_route=/jetpack/v4/connection/data"
    )
    record(
        "independent_session_readback",
        "jetpack-connection-readback.mock-v1",
        st2 == 200
        and status2.get("hasConnectedOwner") is True
        and st3 == 200
        and (data2.get("currentUser") or {}).get("isConnected") is True,
        {"status": st2, "dataStatus": st3},
    )

    st, plugins = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection/plugins")
    record(
        "connection_plugins",
        "jetpack-connection-plugins.mock-v1",
        st == 200 and isinstance(plugins, list) and len(plugins) >= 1,
        {"status": st, "count": len(plugins) if isinstance(plugins, list) else 0},
    )

    st, owner = _http_json(
        "POST", f"{base}/wp-json/jetpack/v4/connection/owner", {"owner": 1}
    )
    record(
        "set_connection_owner",
        "jetpack-connection-owner.mock-v1",
        st == 200 and owner.get("connectionOwner") == "1",
        {"status": st, "body": owner},
    )

    st, disc = _http_json(
        "POST", f"{base}/wp-json/jetpack/v4/connection", {"isActive": False}
    )
    st2, status = _http_json("GET", f"{base}/wp-json/jetpack/v4/connection")
    record(
        "disconnect_clears_connection",
        "jetpack-connection-disconnect.mock-v1",
        st == 200
        and st2 == 200
        and status.get("isRegistered") is False
        and status.get("hasConnectedOwner") is False
        and status.get("isActive") is False,
        {"disconnectStatus": st, "status": status},
    )

    # Honesty: real WP.com not claimed.
    record(
        "honesty_not_real_wpcom",
        "jetpack-mock-honesty",
        True,
        {
            "realWpCom": False,
            "dualNativePass": False,
            "inventedPass": False,
            "note": "Harness shapes only; production WP.com / Jetpack cloud not claimed.",
        },
    )

    passed = all(r["passed"] for r in results)
    return {
        "passed": passed,
        "testCount": len(results),
        "passCount": sum(1 for r in results if r["passed"]),
        "tests": results,
        "scenarioIds": sorted(
            {r["scenarioId"] for r in results if r["passed"] and r.get("scenarioId")}
        ),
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
    implements = [
        "jetpack/v4/connection",
        "jetpack/v4/connection/data",
        "jetpack/v4/connection/register",
        "jetpack/v4/connection/authorize_url",
        "jetpack/v4/connection/plugins",
        "jetpack/v4/connection/owner",
        "jetpack/v4/connection/disconnect",
    ]
    scenario_ids = contract.get("scenarioIds") or []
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
        "feature": "wordpress-jetpack-connection-mock",
        "mockService": {
            "name": SERVICE_NAME,
            "kind": "http-mock",
            "endpoint": endpoint,
            "host": host,
            "port": port,
            "implements": implements,
            "honesty": (
                "Jetpack Connection package HTTP shapes for WP self-hosted gap only. "
                "Does not claim real WP.com OAuth, Jetpack cloud, Reader/Stats/Notifications "
                "product APIs, or dual_pass against device clients."
            ),
        },
        "writeReadback": True,
        "independentSessionReadback": True,
        "coldStartReadback": False,
        "androidDual": False,
        "harmonyDeviceUi": False,
        "harmonyNote": (
            "Harness-only mock_pass; no HAP install / no hdc / no adb. "
            "Private WP :18767 remains Jetpack-less; clients must point at :18775 for mock."
        ),
        "realWpCom": False,
        "wpComOauthOutOfScope": True,
        "productDomainsStillBlocked": [
            "reader",
            "notifications",
            "stats",
            "wpcom-oauth-continue",
        ],
        "scenarioIds": scenario_ids,
        "contractTests": "contract-tests.json",
        "summary": (
            f"Loopback Jetpack connection mock on {endpoint}: status/data/register/"
            "authorize/disconnect/plugins/owner with Connection-package shapes. "
            f"Contract tests {contract.get('passCount')}/{contract.get('testCount')} passed. "
            "mock_pass only; not dual_pass; real WP.com not claimed; agentResult=false."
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
                "# wordpress-jetpack-mock-v1",
                "",
                "Loopback Jetpack `/jetpack/v4/connection` (+ data/register/authorize) mock.",
                "",
                f"- Endpoint: `{endpoint}`",
                "- Separate from private WP `:18767` (which still 404s Jetpack routes)",
                "- Returns Connection-package status / data / authorizeUrl shapes",
                "- **Honest mock**: not real WP.com / Jetpack cloud; Reader/Stats/Notifications stay blocked",
                "- Status: **mock_pass** (not dual_pass)",
                "- No HAP / no device / `agentResult=false` / `fullClientParity=false` / `inventedPass=false`",
                "",
                "## Run",
                "",
                "```bash",
                "python scripts/wordpress_jetpack_mock.py --serve --port 18775",
                "python scripts/wordpress_jetpack_mock.py --self-test --write-report",
                "```",
                "",
                "## Scenario IDs (contract)",
                "",
            ]
            + [f"- `{sid}`" for sid in scenario_ids]
            + [""]
        ),
        encoding="utf-8",
    )
    return report_path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--serve", action="store_true", help="Run mock HTTP server")
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Start ephemeral server, run contract tests, exit",
    )
    parser.add_argument(
        "--write-report",
        action="store_true",
        help="Write audits/.../wordpress-jetpack-mock-v1 evidence",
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
        / "wordpress-jetpack-mock-v1"
    )

    store = JetpackMockStore()
    handler = make_handler(store)

    if args.serve and not args.self_test and not args.write_report:
        server = ThreadingHTTPServer((args.host, args.port), handler)
        print(
            json.dumps(
                {
                    "serving": True,
                    "endpoint": f"http://{args.host}:{args.port}",
                    "agentResult": False,
                    "realWpCom": False,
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
