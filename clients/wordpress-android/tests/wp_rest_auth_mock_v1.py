"""Controlled loopback HTTP mock for WordPress REST auth session and Gutenberg apiFetch bridge."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
import base64
import json
import threading
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "audits/native_dependency_migration_20261210/wp-rest-auth-mock-20261217-v1"
OUT.mkdir(parents=True, exist_ok=True)

HOST = "127.0.0.1"
PORT = 18799
COOKIE_VAL = "wordpress_logged_in_ltb=ltbadmin%7C9999999999%7Ctok"
NONCE_VAL = "ltb-wp-rest-nonce-20261217"
APP_USER = "ltbadmin"
APP_PASS = "ltb-app-pass-1234"
POSTS = {}
NEXT_ID = [201]

class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def _send(self, code, payload, extra_headers=None):
        raw = json.dumps(payload).encode("utf8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        if extra_headers:
            for k, v in extra_headers.items():
                self.send_header(k, v)
        self.end_headers()
        self.wfile.write(raw)

    def _authed(self):
        auth = self.headers.get("Authorization", "")
        if auth.startswith("Basic "):
            dec = base64.b64decode(auth[6:]).decode("utf8")
            if dec == f"{APP_USER}:{APP_PASS}":
                return True, "app_password"
        cookie = self.headers.get("Cookie", "")
        nonce = self.headers.get("X-WP-Nonce", "")
        if COOKIE_VAL in cookie:
            if nonce == NONCE_VAL:
                return True, "cookie_nonce"
            return False, ("rest_cookie_invalid_nonce", 403)
        return False, ("rest_not_logged_in", 401)

    def do_GET(self):
        ok, info = self._authed()
        if not ok:
            code_str, status = info
            return self._send(status, {"code": code_str, "message": "Authentication required"})
        if self.path == "/wp-json/wp/v2/users/me":
            return self._send(200, {"id": 1, "name": "LTB Admin", "slug": "ltbadmin", "authMode": info})
        if self.path.startswith("/wp-json/wp/v2/posts/"):
            pid = int(self.path.rsplit("/", 1)[-1])
            if pid not in POSTS:
                return self._send(404, {"code": "rest_post_invalid_id"})
            return self._send(200, POSTS[pid])
        return self._send(404, {"code": "rest_no_route"})

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf8") if length else "{}"
        if self.path == "/wp-login.php":
            data = json.loads(body)
            if data.get("log") == APP_USER and data.get("pwd") == APP_PASS:
                return self._send(
                    200,
                    {"loggedIn": True, "user": APP_USER, "nonce": NONCE_VAL},
                    {"Set-Cookie": f"{COOKIE_VAL}; Path=/; HttpOnly", "X-WP-Nonce": NONCE_VAL},
                )
            return self._send(401, {"code": "incorrect_password"})

        ok, info = self._authed()
        if not ok:
            code_str, status = info
            return self._send(status, {"code": code_str, "message": "Authentication required"})
        data = json.loads(body)
        if self.path == "/wp-json/wp/v2/posts":
            pid = NEXT_ID[0]
            NEXT_ID[0] += 1
            POSTS[pid] = {
                "id": pid,
                "status": data.get("status", "draft"),
                "title": {"raw": data.get("title", ""), "rendered": data.get("title", "")},
                "content": {"raw": data.get("content", ""), "rendered": data.get("content", "")},
            }
            return self._send(201, POSTS[pid])
        if self.path.startswith("/wp-json/wp/v2/posts/"):
            pid = int(self.path.rsplit("/", 1)[-1])
            if pid not in POSTS:
                return self._send(404, {"code": "rest_post_invalid_id"})
            POSTS[pid].update({
                "status": data.get("status", POSTS[pid]["status"]),
                "title": {"raw": data.get("title", POSTS[pid]["title"]["raw"]), "rendered": data.get("title", POSTS[pid]["title"]["raw"])},
                "content": {"raw": data.get("content", POSTS[pid]["content"]["raw"]), "rendered": data.get("content", POSTS[pid]["content"]["raw"])},
            })
            return self._send(200, POSTS[pid])
        return self._send(404, {"code": "rest_no_route"})

server = ThreadingHTTPServer((HOST, PORT), Handler)
thread = threading.Thread(target=server.serve_forever, daemon=True)
thread.start()

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
base = f"http://{HOST}:{PORT}"

def call(path, method="GET", body=None, headers=None):
    req = urllib.request.Request(
        base + path,
        data=None if body is None else json.dumps(body).encode("utf8"),
        headers={"Content-Type": "application/json", **(headers or {})},
        method=method,
    )
    try:
        with opener.open(req, timeout=10) as resp:
            return resp.status, dict(resp.headers), json.load(resp)
    except HTTPError as err:
        return err.code, dict(err.headers), json.load(err)

report = {
    "schemaVersion": 1,
    "kind": "controlled-http-mock-contract",
    "service": "wordpress-rest-auth-mock",
    "endpoint": base,
    "agentResult": False,
    "taskBindingsChanged": False,
    "fullClientParity": False,
    "checks": {},
    "passed": False,
}

try:
    # 1. Unauthenticated rejection
    st, _, p1 = call("/wp-json/wp/v2/users/me")
    assert st == 401 and p1["code"] == "rest_not_logged_in"
    report["checks"]["unauthMeRejected401"] = True

    # 2. Cookie login + nonce issuance
    st, hdrs, lp = call("/wp-login.php", "POST", {"log": APP_USER, "pwd": APP_PASS})
    assert st == 200 and lp["nonce"] == NONCE_VAL
    cookie = hdrs["Set-Cookie"].split(";", 1)[0]
    report["checks"]["cookieNonceAcquired"] = True

    # 3. Invalid nonce -> 403 recovery
    st, _, p_bad = call("/wp-json/wp/v2/users/me", headers={"Cookie": cookie, "X-WP-Nonce": "stale-nonce"})
    assert st == 403 and p_bad["code"] == "rest_cookie_invalid_nonce"
    report["checks"]["invalidNonceRejected403"] = True

    # 4. Valid cookie+nonce /users/me + Gutenberg apiFetch draft create/update/readback
    st, _, me = call("/wp-json/wp/v2/users/me", headers={"Cookie": cookie, "X-WP-Nonce": NONCE_VAL})
    assert st == 200 and me["authMode"] == "cookie_nonce" and me["slug"] == APP_USER
    report["checks"]["cookieNonceSessionVerified"] = True

    st, _, created = call(
        "/wp-json/wp/v2/posts",
        "POST",
        {"title": "Gutenberg Bridge Draft", "content": "<!-- wp:paragraph --><p>REST block</p><!-- /wp:paragraph -->", "status": "draft"},
        {"Cookie": cookie, "X-WP-Nonce": NONCE_VAL},
    )
    assert st == 201 and created["status"] == "draft"
    pid = created["id"]
    st, _, updated = call(
        f"/wp-json/wp/v2/posts/{pid}",
        "POST",
        {"content": "<!-- wp:paragraph --><p>REST block updated</p><!-- /wp:paragraph -->"},
        {"Cookie": cookie, "X-WP-Nonce": NONCE_VAL},
    )
    assert st == 200 and "REST block updated" in updated["content"]["raw"]
    st, _, readback = call(f"/wp-json/wp/v2/posts/{pid}", headers={"Cookie": cookie, "X-WP-Nonce": NONCE_VAL})
    assert st == 200 and "REST block updated" in readback["content"]["raw"]
    report["checks"]["gutenbergRestDraftRoundtrip"] = True

    # 5. Application Password Basic Auth bridge
    basic = base64.b64encode(f"{APP_USER}:{APP_PASS}".encode("utf8")).decode("ascii")
    st, _, me2 = call("/wp-json/wp/v2/users/me", headers={"Authorization": f"Basic {basic}"})
    assert st == 200 and me2["authMode"] == "app_password"
    report["checks"]["applicationPasswordBasicAuth"] = True

    report["passed"] = all(report["checks"].values())
finally:
    server.shutdown()
    (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8")

print(json.dumps(report))
raise SystemExit(0 if report["passed"] else 1)
