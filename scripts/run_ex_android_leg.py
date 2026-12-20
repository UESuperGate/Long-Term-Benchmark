"""Real-emulator Android leg runner for element-x-android benchmark tasks."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import secrets
import shlex
import shutil
import sqlite3
import struct
import subprocess
import sys
import threading
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TESTS = ROOT / "clients/element-x-android/tests"
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(TESTS))
sys.path.insert(0, str(TESTS / "fixtures"))

from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from oauth_gateway import Backend
from original_browser_handoff import sdk_authorization_uri
from provision_oauth_device_account import provision

PACKAGE = "io.element.android.x.debug"

TASK_SPECS = {
    "10_media_upload_quality": {
        "base": {"androidRef": "v25.08.2", "androidCommit": "8b4b3217124e77f064c8e9fce6cbe6fd121a9a2c"},
        "final": {"androidRef": "v25.08.3", "androidCommit": "4c67edf0582ea30b34f5469a6bb84e5617cea76e"},
    },
    "08_threads": {
        "base": {"androidRef": "v25.08.3", "androidCommit": "4c67edf0582ea30b34f5469a6bb84e5617cea76e"},
        "final": {"androidRef": "v25.08.4", "androidCommit": "5048d05e4f912585cd6100b1cbf505eac29d409f"},
    },
    "09_spaces_lifecycle": {
        "base": {"androidRef": "v25.08.4", "androidCommit": "5048d05e4f912585cd6100b1cbf505eac29d409f"},
        "final": {"androidRef": "v25.10.0", "androidCommit": "a2ad98c2c6606e4d27f7f53edffd7443b3e91ce3"},
    },
    "01_user_status": {
        "base": {"androidRef": "v26.07.0", "androidCommit": "2f7748bc64e99674459fe4671f4d528ca49c0587"},
        "final": {"androidRef": "v26.08.4", "androidCommit": "ec3286ef8fb4beaf89989763af32b3f4144733e6"},
    },
    "06_multi_select_polls": {
        "base": {"androidRef": "v26.08.4", "androidCommit": "ec3286ef8fb4beaf89989763af32b3f4144733e6"},
        "final": {"androidRef": "v26.09.1", "androidCommit": "18bb4632f2448b21464cea77d38fb7b6a2d0d1bf"},
    },
    "07_recent_search_history": {
        "base": {"androidRef": "v26.09.2", "androidCommit": "477c81399761c02db99f3ae9447a528f3be4d1d7"},
        "final": {"androidRef": "v26.09.3", "androidCommit": "d2ca5629c87e898362b6a907eb22c8922d8fe35b"},
    },
    "04_live_location": {
        "base": {"androidRef": "v26.04.0", "androidCommit": "8019e235d4adaaf7b613cd3591dcb66c4b77cc90"},
        "final": {"androidRef": "v26.05.1", "androidCommit": "c1fcb0f6f69e3092fe39e072fa3a9b229dd99ae2"},
    },
    "02_gallery_messages": {
        "base": {"androidRef": "v26.06.1", "androidCommit": "8bafc84210a7e744f4a53d85c092f146b0fbb832"},
        "final": {"androidRef": "v26.08.1", "androidCommit": "cfc1e8e5e9b9a57811ffe1a6390560f8a3238b6d"},
    },
    "03_timeline_protection_rich_events": {
        "base": {"androidRef": "v26.07.1", "androidCommit": "c10f4e521d0efe30847aeb1f1e17ebc3e36b44eb"},
        "final": {"androidRef": "v26.08.0", "androidCommit": "a598ff263f2de7eb4802c89c7391e7ca7b92bf89"},
    },
    "14_join_room_by_address": {
        "base": {"androidRef": "v25.02.0", "androidCommit": "c87cc4c98667983040dfca0669dc1a7bcfe01f52"},
        "final": {"androidRef": "v25.03.0", "androidCommit": "18b9593c147141974c542b6c06a33e770f01886a"},
    },
    "13_user_verification": {
        "base": {"androidRef": "v25.03.1", "androidCommit": "232f1db645b5710d1eee451c9c8cee1525dc38d6"},
        "final": {"androidRef": "v25.03.2", "androidCommit": "bee248e2d59149d0deab4da4b8265199cb722ffe"},
    },
    "12_report_room": {
        "base": {"androidRef": "v25.04.3", "androidCommit": "a69d126e2619653aee244fdf24a206b11ecaf64d"},
        "final": {"androidRef": "v25.05.4", "androidCommit": "0fab33ae06dbb0499491c8edc2f24af38d2725e2"},
    },
    "11_room_upgrade_navigation": {
        "base": {"androidRef": "v25.06.2", "androidCommit": "3818b166d0bb730c5a497ca8e5a40197fbaa94e5"},
        "final": {"androidRef": "v25.06.3", "androidCommit": "426e5de99caac15a44f3d4f27f1ff6e3d4960f84"},
    },
}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def make_png_bytes(width: int = 128, height: int = 128) -> bytes:
    """Create a valid uncompressed-filter RGBA PNG for Android gallery/upload picker."""
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            raw.extend((32, (x * 2) % 256, (y * 2) % 256, 255))
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )


def matrix_api(backend: Backend, method: str, path: str, token: str, payload: dict | None = None) -> dict:
    body = json.dumps(payload).encode("utf8") if payload is not None else None
    headers = {"Authorization": f"Bearer {token}"}
    if body is not None:
        headers["Content-Type"] = "application/json"
    status, _, raw = backend.request(method, path, body, headers)
    if status not in (200, 201):
        raise RuntimeError(f"Matrix {method} {path} failed HTTP {status}: {raw.decode('utf8', 'replace')}")
    return json.loads(raw) if raw else {}


def start_user_status_overlay_proxy(listen_port: int = 18889, upstream_origin: str = "http://127.0.0.1:18886", disable_oidc: bool = False) -> ThreadingHTTPServer:
    """Ephemeral local proxy advertising MSC4133/MSC4426 m.profile_fields (or disabling OIDC for legacy v25.02..v25.06) on top of 18886."""
    proxy_origin = f"http://127.0.0.1:{listen_port}"
    status_store: dict[str, dict[str, object]] = {}
    status_lock = threading.Lock()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())

    class ProxyHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *args):
            pass

        def _handle(self):
            length = int(self.headers.get("Content-Length", "0") or "0")
            req_body = self.rfile.read(length) if length > 0 else None
            path_only = urllib.parse.urlsplit(self.path).path

            if disable_oidc and path_only in (
                "/_matrix/client/unstable/org.matrix.msc2965/auth_issuer",
                "/_matrix/client/unstable/org.matrix.msc2965/auth_metadata",
                "/_matrix/client/v1/auth_metadata",
                "/.well-known/oauth-authorization-server",
                "/.well-known/openid-configuration",
            ):
                err = json.dumps({"errcode": "M_UNRECOGNIZED", "error": "OIDC disabled for legacy password login"}).encode("utf8")
                self.send_response(404)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(err)))
                self.end_headers()
                self.wfile.write(err)
                return

            # Local MSC4133/MSC4426 extended profile field m.status endpoints
            m_prof_field = re.fullmatch(
                r"/_matrix/client/(?:v3|unstable/[^/]+)/profile/([^/]+)/(m\.status|org\.matrix\.msc4426\.status|[^/]*status[^/]*)",
                path_only,
            )
            if m_prof_field:
                uid = urllib.parse.unquote(m_prof_field.group(1))
                field_key = urllib.parse.unquote(m_prof_field.group(2))
                with status_lock:
                    if self.command == "PUT":
                        parsed = json.loads(req_body.decode("utf8")) if req_body else {}
                        val = parsed[field_key] if isinstance(parsed, dict) and field_key in parsed else parsed
                        status_store.setdefault(uid, {})[field_key] = val
                        keys_desc = list(parsed.keys()) if isinstance(parsed, dict) else type(parsed).__name__
                        print(f"[overlay] PUT {path_only} keys={keys_desc}", flush=True)
                        raw_resp = b"{}"
                    elif self.command == "DELETE":
                        status_store.get(uid, {}).pop(field_key, None)
                        raw_resp = b"{}"
                    else:
                        val = status_store.get(uid, {}).get(field_key)
                        if val is None:
                            err = json.dumps({"errcode": "M_NOT_FOUND", "error": "Status not set"}).encode("utf8")
                            self.send_response(404)
                            self.send_header("Content-Type", "application/json")
                            self.send_header("Content-Length", str(len(err)))
                            self.end_headers()
                            self.wfile.write(err)
                            return
                        raw_resp = json.dumps({field_key: val}).encode("utf8")
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(raw_resp)))
                self.end_headers()
                self.wfile.write(raw_resp)
                return

            if disable_oidc and self.command == "POST" and path_only == "/_matrix/client/unstable/org.matrix.simplified_msc3575/sync" and req_body:
                try:
                    req_obj = json.loads(req_body.decode("utf8"))
                    if isinstance(req_obj, dict):
                        for section in ("lists", "room_subscriptions"):
                            sec = req_obj.get(section)
                            if isinstance(sec, dict):
                                cleaned_sec = {}
                                for k, cfg in sec.items():
                                    if isinstance(cfg, dict):
                                        c_cfg = {ck: cv for ck, cv in cfg.items() if ck in ("ranges", "filters", "required_state", "timeline_limit")}
                                        if isinstance(c_cfg.get("filters"), dict):
                                            c_cfg["filters"] = {fk: fv for fk, fv in c_cfg["filters"].items() if fk in ("is_dm", "is_encrypted", "is_invite", "room_types", "not_room_types")}
                                        cleaned_sec[k] = c_cfg
                                    else:
                                        cleaned_sec[k] = cfg
                                req_obj[section] = cleaned_sec
                        if isinstance(req_obj.get("extensions"), dict):
                            req_obj["extensions"] = {ek: ev for ek, ev in req_obj["extensions"].items() if ek in ("e2ee", "to_device", "account_data", "receipts", "typing", "org.matrix.msc4262.profiles")}
                        req_body = json.dumps(req_obj).encode("utf8")
                except Exception:
                    pass

            fwd_headers = {
                k: v for k, v in self.headers.items()
                if k.lower() not in ("host", "content-length", "connection", "accept-encoding")
            }
            req = urllib.request.Request(upstream_origin + self.path, data=req_body, headers=fwd_headers, method=self.command)
            try:
                resp = opener.open(req, timeout=65)
            except urllib.error.HTTPError as err:
                resp = err
            with resp:
                status = resp.status
                hdrs = dict(resp.headers)
                body = resp.read()
            if status >= 500:
                print(f"[overlay] {self.command} {path_only} -> {status} ({len(body)}B)", flush=True)

            ctype = (hdrs.get("Content-Type") or "").lower()
            if "json" in ctype or path_only.endswith(("/capabilities", "/versions", "/auth_metadata", "/auth_issuer")) or "/profile/" in path_only:
                text = body.decode("utf8", "replace").replace(upstream_origin, proxy_origin)
                try:
                    obj = json.loads(text)
                    if path_only == "/_matrix/client/v3/capabilities":
                        obj.setdefault("capabilities", {})["m.profile_fields"] = {"enabled": True}
                    elif path_only in ("/_matrix/client/versions", "/_matrix/client/v3/versions"):
                        uf = obj.setdefault("unstable_features", {})
                        uf["org.matrix.msc4133"] = True
                        uf["org.matrix.msc4426"] = True
                        uf["org.matrix.msc4151"] = True
                        vers = obj.setdefault("versions", [])
                        if isinstance(vers, list):
                            for v_spec in ("v1.13", "v1.14"):
                                if v_spec not in vers:
                                    vers.append(v_spec)
                    elif re.fullmatch(r"/_matrix/client/(?:v3|unstable/[^/]+)/profile/[^/]+", path_only):
                        uid = urllib.parse.unquote(path_only.rsplit("/", 1)[-1])
                        with status_lock:
                            if uid in status_store and isinstance(obj, dict):
                                obj.update(status_store[uid])
                    elif path_only == "/_matrix/client/unstable/org.matrix.simplified_msc3575/sync":
                        with status_lock:
                            if status_store:
                                prof_ext = obj.setdefault("extensions", {}).setdefault("org.matrix.msc4262.profiles", {})
                                users_map = prof_ext.setdefault("users", {})
                                for uid, fields_map in status_store.items():
                                    u_entry = users_map.setdefault(uid, {})
                                    if isinstance(u_entry, dict):
                                        u_entry.setdefault("updated", {}).update(fields_map)
                    body = json.dumps(obj).encode("utf8")
                except Exception:
                    body = text.encode("utf8")
            elif "html" in ctype:
                body = body.decode("utf8", "replace").replace(upstream_origin, proxy_origin).encode("utf8")

            self.send_response(status)
            for k, v in hdrs.items():
                if k.lower() not in ("content-length", "transfer-encoding", "connection"):
                    if k.lower() == "location":
                        v = v.replace(upstream_origin, proxy_origin)
                    self.send_header(k, v)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if body:
                self.wfile.write(body)

        def do_GET(self): self._handle()
        def do_POST(self): self._handle()
        def do_PUT(self): self._handle()
        def do_DELETE(self): self._handle()

    srv = ThreadingHTTPServer(("127.0.0.1", listen_port), ProxyHandler)
    srv.daemon_threads = True
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def ensure_owned_services() -> None:
    recover_ev = ROOT / "work/elementx-services-recovery-private" / f"ex-leg-recover-{time.time_ns()}"
    r = subprocess.run(
        [sys.executable, str(TESTS / "recover_owned_matrix_services.py"), "--evidence", str(recover_ev), "--minimum-mib", "512"],
        cwd=ROOT,
        capture_output=True,
        text=True,
        timeout=120,
    )
    if r.returncode != 0:
        raise RuntimeError(f"recover_owned_matrix_services failed: {r.stdout}\n{r.stderr}")
    data = json.loads(r.stdout.strip().splitlines()[-1])
    assert data.get("passed"), f"Matrix services not ready: {data}"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--task", choices=sorted(TASK_SPECS), required=True)
    ap.add_argument("--role", choices=["base", "final"], required=True)
    ap.add_argument("--apk", type=Path, required=True)
    ap.add_argument("--evidence", type=Path, required=True)
    ap.add_argument("--serial", default="emulator-5554")
    args = ap.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    apk = args.apk.resolve()
    assert apk.is_file(), f"APK not found: {apk}"
    spec = TASK_SPECS[args.task][args.role]
    apk_sha = hashlib.file_digest(apk.open("rb"), "sha256").hexdigest()

    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "element-x-android",
        "taskId": args.task,
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "androidRef": spec["androidRef"],
        "androidCommit": spec["androidCommit"],
        "productProfile": f"ex_android_{args.role}_{spec['androidRef'].replace('.', '_')}",
        "serial": args.serial,
        "passed": False,
        "artifact": {
            "sha256": apk_sha,
            "bytes": apk.stat().st_size,
            "kind": f"gplayDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    adb = str(android_sdk() / "platform-tools/adb.exe")
    authority = ROOT / "work/elementx-oauth-rooms18886-runtime-private"
    account_runtime = ROOT / "work/elementx-oauth-original-android-private"

    def command(*values: str, timeout: int = 120) -> str:
        argv = [adb, "-s", args.serial] + (["shell", shlex.join(map(str, values[1:]))] if values and values[0] == "shell" else list(map(str, values)))
        r = subprocess.run(argv, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
        if r.returncode:
            raise RuntimeError(r.stdout + r.stderr)
        return r.stdout

    def soft(*values: str, timeout: int = 45) -> str:
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    remote_xml = f"/data/local/tmp/ltb-ex-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-ex-{os.getpid()}.png"

    def dump(save_name: str | None = None) -> list[ET.Element]:
        for attempt in range(4):
            try:
                soft("shell", "rm", "-f", remote_xml)
                command("shell", "uiautomator", "dump", remote_xml)
                raw = command("shell", "cat", remote_xml)
                tree = ET.fromstring(raw)
                if save_name:
                    (out / f"{save_name}.xml").write_text(raw, encoding="utf8")
                return list(tree.iter("node"))
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(1.0)
        raise RuntimeError("unreachable")

    def capture(name: str) -> None:
        command("shell", "screencap", "-p", remote_png)
        command("pull", remote_png, str(out / f"{name}.png"))
        soft("shell", "rm", "-f", remote_png)

    def node_center(node: ET.Element) -> tuple[int, int]:
        x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", node.get("bounds", "")))
        assert x2 > x1 and y2 > y1, node.get("bounds")
        return (x1 + x2) // 2, (y1 + y2) // 2

    def tap(node: ET.Element, name: str) -> None:
        cx, cy = node_center(node)
        command("shell", "input", "tap", str(cx), str(cy))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "desc": node.get("content-desc")})
        time.sleep(0.8)

    def long_press(node: ET.Element, name: str) -> None:
        cx, cy = node_center(node)
        command("shell", "input", "swipe", str(cx), str(cy), str(cx), str(cy), "900")
        report["steps"].append({"name": name, "longPress": True, "text": node.get("text")})
        time.sleep(1.0)

    def matches(node: ET.Element, label: str) -> bool:
        return (node.get("text") or "") == label or (node.get("content-desc") or "") == label or (node.get("resource-id") or "").endswith(label)

    def wait_for(pred, desc: str, timeout: float = 75.0) -> list[ET.Element]:
        dl = time.monotonic() + timeout
        while time.monotonic() < dl:
            try:
                rows = dump(None)
                if any(pred(r) and r.get("enabled") == "true" for r in rows):
                    return rows
            except Exception:
                pass
            time.sleep(1.0)
        raise AssertionError(f"Timed out waiting for {desc}")

    def records(bucket: str) -> list[tuple[str, dict]]:
        db = sqlite3.connect(authority / "oauth.sqlite")
        try:
            return [(k, json.loads(v)) for k, v in db.execute("SELECT key,value FROM oauth_state WHERE bucket=?", (bucket,))]
        finally:
            db.close()

    def dismiss_post_auth_prompts(rows: list[ET.Element]) -> bool:
        if any(r.get("package") == "com.android.chrome" for r in rows):
            fre_btn = next(
                (r for r in rows
                 if r.get("package") == "com.android.chrome" and r.get("enabled") == "true"
                 and ((r.get("resource-id") or "").endswith("signin_fre_dismiss_button")
                      or (r.get("text") or "") in ("Stay signed out", "Use without an account", "Got it", "No thanks", "Accept & continue"))),
                None,
            )
            if fre_btn is not None:
                tap(fre_btn, "chrome-fre-dismiss")
                return True
        has_allow_access = any(matches(r, "Allow access") and r.get("enabled") == "true" for r in rows)
        for txt in ("Not now", "Skip", "Allow", "No thanks", "Continue", "Can't confirm?", "Reset identity", "Reset"):
            if txt == "Not now" and has_allow_access:
                continue
            hit = next((r for r in rows if (r.get("package") in (PACKAGE, "com.android.permissioncontroller", "com.google.android.permissioncontroller"))
                        and (r.get("text") or "") == txt and r.get("enabled") == "true"), None)
            if hit is not None and not any((r.get("text") or "") == "Sign in manually" for r in rows):
                tap(hit, f"dismiss-{txt.lower().replace(' ', '-').replace('?', '').replace(chr(39), '')}")
                return True
        return False

    ensure_owned_services()
    account = None
    backend = None
    pushed_files: list[str] = []
    overlay_srv = None
    use_legacy_pwd = args.task in ("14_join_room_by_address", "13_user_verification", "12_report_room", "11_room_upgrade_navigation")
    active_port = "18889" if ((args.task == "01_user_status" and args.role == "final") or use_legacy_pwd) else "18886"
    active_origin = f"http://127.0.0.1:{active_port}"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])

    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            if active_port == "18889":
                overlay_srv = start_user_status_overlay_proxy(18889, "http://127.0.0.1:18886", disable_oidc=use_legacy_pwd)
            provision(account_runtime, "http://127.0.0.1:18886")
            account = json.loads((account_runtime / "device-account.json").read_text(encoding="utf8"))
            backend = Backend(account["backend"])
            user_sess = backend.login(account["username"], account["password"], "PreSeed" + secrets.token_hex(4))
            seed_token = user_sess["access_token"]

            # Seed task-specific real Dendrite fixtures before login
            room_name = f"LTB {args.task} {secrets.token_hex(3)}"
            room_id = ""
            root_msg_body = ""
            space_name = ""
            child_names: list[str] = []
            peer_username = ""
            successor_name = ""
            if args.task == "10_media_upload_quality":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for media upload check"})
                soft("shell", "content", "delete", "--uri", "content://media/external/images/media", "--where", "_display_name LIKE 'ltb-upload%'")
                soft("shell", "rm", "-f", "/sdcard/Pictures/ltb-upload-*.png")
                png_bytes = make_png_bytes()
                sample_name = f"ltb-upload-{args.role}-{secrets.token_hex(3)}.png"
                local_png = out / sample_name
                local_png.write_bytes(png_bytes)
                remote_sample = f"/sdcard/Pictures/{sample_name}"
                pushed_files.append(remote_sample)
                command("push", str(local_png), remote_sample)
                local_png.unlink(missing_ok=True)
                soft("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", remote_sample)
                soft("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE", "-d", f"file://{remote_sample}")
            elif args.task == "08_threads":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                root_msg_body = f"Thread root {secrets.token_hex(4)}"
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": root_msg_body})
            elif args.task == "09_spaces_lifecycle":
                space_name = f"LTB Space {secrets.token_hex(3)}"
                space_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": space_name, "creation_content": {"type": "m.space"}, "preset": "private_chat"})["room_id"]
                for i in range(2):
                    cname = f"Child Room {i + 1} {secrets.token_hex(2)}"
                    cid = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": cname, "preset": "private_chat"})["room_id"]
                    matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(space_id, safe='')}/state/m.space.child/{urllib.parse.quote(cid, safe='')}", seed_token, {"via": ["127.0.0.1"]})
                    child_names.append(cname)
                room_id = space_id
            elif args.task == "06_multi_select_polls":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for poll creation check"})
            elif args.task == "07_recent_search_history":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for search history check"})
            elif args.task == "04_live_location":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for live location check"})
            elif args.task == "02_gallery_messages":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for gallery message check"})
                if args.role == "final":
                    soft("shell", "content", "delete", "--uri", "content://media/external/images/media", "--where", "_display_name LIKE 'ltb-gal%'")
                    soft("shell", "rm", "-f", "/sdcard/Pictures/ltb-gal-*.png")
                    for idx_g in (1, 2):
                        png_bytes = make_png_bytes()
                        sample_name = f"ltb-gal-{idx_g}-{secrets.token_hex(3)}.png"
                        local_png = out / sample_name
                        local_png.write_bytes(png_bytes)
                        remote_sample = f"/sdcard/Pictures/{sample_name}"
                        pushed_files.append(remote_sample)
                        command("push", str(local_png), remote_sample)
                        local_png.unlink(missing_ok=True)
                        soft("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", remote_sample)
                        soft("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE", "-d", f"file://{remote_sample}")
            elif args.task == "03_timeline_protection_rich_events":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                uid = user_sess["user_id"]
                member_ev = matrix_api(
                    backend,
                    "PUT",
                    f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/state/org.matrix.msc3401.call.member/{urllib.parse.quote(f'_{uid}_CALLDEV_m.call', safe='')}",
                    seed_token,
                    {
                        "application": "m.call",
                        "call_id": "",
                        "device_id": "CALLDEV",
                        "expires": 3600000,
                        "scope": "m.room",
                        "focus_active": {"type": "livekit", "focus_selection": "oldest_membership"},
                        "foci_preferred": [{"type": "livekit", "livekit_alias": room_id, "livekit_service_url": "https://livekit.local"}],
                    },
                )
                matrix_api(
                    backend,
                    "PUT",
                    f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/org.matrix.msc4075.rtc.notification/{secrets.token_hex(8)}",
                    seed_token,
                    {
                        "notification_type": "ring",
                        "sender_ts": int(time.time() * 1000),
                        "lifetime": 3600000,
                        "m.mentions": {},
                        "m.relates_to": {"rel_type": "m.reference", "event_id": member_ev["event_id"]},
                    },
                )
            elif args.task == "14_join_room_by_address":
                pass
            elif args.task == "13_user_verification":
                import base64
                from nacl.signing import SigningKey

                def _b64u(raw: bytes) -> str:
                    return base64.b64encode(raw).decode("ascii").rstrip("=")

                def _sign_json(obj: dict, sk: SigningKey, uid: str, key_id: str) -> dict:
                    copy_obj = {k: v for k, v in obj.items() if k not in ("signatures", "unsigned")}
                    canon = json.dumps(copy_obj, separators=(",", ":"), sort_keys=True, ensure_ascii=False).encode("utf8")
                    sig = _b64u(sk.sign(canon).signature)
                    out_obj = dict(copy_obj)
                    out_obj["signatures"] = {uid: {key_id: sig}}
                    return out_obj

                peer_rt = ROOT / f"work/elementx-oauth-peer-{secrets.token_hex(4)}-private"
                provision(peer_rt, "http://127.0.0.1:18886")
                peer_acct = json.loads((peer_rt / "device-account.json").read_text(encoding="utf8"))
                peer_username = peer_acct["username"]
                peer_sess = backend.login(peer_acct["username"], peer_acct["password"], "PeerSeed" + secrets.token_hex(4))
                peer_tok = peer_sess["access_token"]
                peer_uid = peer_sess["user_id"]

                mk_sk = SigningKey.generate()
                ssk_sk = SigningKey.generate()
                usk_sk = SigningKey.generate()
                mk_pub = _b64u(bytes(mk_sk.verify_key))
                ssk_pub = _b64u(bytes(ssk_sk.verify_key))
                usk_pub = _b64u(bytes(usk_sk.verify_key))
                mk_kid = f"ed25519:{mk_pub}"
                cs_payload = {
                    "master_key": {"user_id": peer_uid, "usage": ["master"], "keys": {mk_kid: mk_pub}},
                    "self_signing_key": _sign_json({"user_id": peer_uid, "usage": ["self_signing"], "keys": {f"ed25519:{ssk_pub}": ssk_pub}}, mk_sk, peer_uid, mk_kid),
                    "user_signing_key": _sign_json({"user_id": peer_uid, "usage": ["user_signing"], "keys": {f"ed25519:{usk_pub}": usk_pub}}, mk_sk, peer_uid, mk_kid),
                }
                st_u, _, raw_u = backend.request("POST", "/_matrix/client/v3/keys/device_signing/upload", json.dumps(cs_payload).encode("utf8"), {"Authorization": f"Bearer {peer_tok}", "Content-Type": "application/json"})
                if st_u == 401:
                    uiaa = json.loads(raw_u.decode("utf8"))
                    cs_payload["auth"] = {"type": "m.login.password", "identifier": {"type": "m.id.user", "user": peer_acct["username"]}, "password": peer_acct["password"], "session": uiaa.get("session", "")}
                    matrix_api(backend, "POST", "/_matrix/client/v3/keys/device_signing/upload", peer_tok, cs_payload)
                elif st_u not in (200, 201):
                    raise RuntimeError(f"device_signing/upload failed HTTP {st_u}: {raw_u.decode('utf8', 'replace')}")

                room_id = matrix_api(
                    backend,
                    "POST",
                    "/_matrix/client/v3/createRoom",
                    peer_tok,
                    {
                        "name": room_name,
                        "preset": "private_chat",
                        "invite": [user_sess["user_id"]],
                        "initial_state": [{"type": "m.room.encryption", "state_key": "", "content": {"algorithm": "m.megolm.v1.aes-sha2"}}],
                    },
                )["room_id"]
                matrix_api(backend, "POST", f"/_matrix/client/v3/join/{urllib.parse.quote(room_id, safe='')}", seed_token, {})
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", peer_tok, {"msgtype": "m.text", "body": "Peer ready for verification"})
                try:
                    backend.request("POST", "/_matrix/client/v3/logout", b"{}", {"Authorization": f"Bearer {peer_tok}", "Content-Type": "application/json"})
                except Exception:
                    pass
                shutil.rmtree(peer_rt, ignore_errors=True)
            elif args.task == "12_report_room":
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Ready for report room check"})
            elif args.task == "11_room_upgrade_navigation":
                successor_name = f"LTB Successor {secrets.token_hex(3)}"
                room_id = matrix_api(backend, "POST", "/_matrix/client/v3/createRoom", seed_token, {"name": room_name, "preset": "private_chat"})["room_id"]
                msg_ev = matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Earlier message"})
                succ_id = matrix_api(
                    backend,
                    "POST",
                    "/_matrix/client/v3/createRoom",
                    seed_token,
                    {
                        "name": successor_name,
                        "preset": "private_chat",
                        "creation_content": {"predecessor": {"room_id": room_id, "event_id": msg_ev["event_id"]}},
                    },
                )["room_id"]
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(succ_id, safe='')}/send/m.room.message/{secrets.token_hex(8)}", seed_token, {"msgtype": "m.text", "body": "Welcome to upgraded room"})
                matrix_api(backend, "PUT", f"/_matrix/client/v3/rooms/{urllib.parse.quote(room_id, safe='')}/state/m.room.tombstone/", seed_token, {"body": "This room has been replaced", "replacement_room": succ_id})
            try:
                backend.request("POST", "/_matrix/client/v3/logout", b"{}", {"Authorization": f"Bearer {seed_token}", "Content-Type": "application/json"})
            except Exception:
                pass

            soft("uninstall", PACKAGE)
            soft("shell", "am", "force-stop", "com.android.chrome")
            soft("shell", "pm", "clear", "com.android.chrome")
            soft("reverse", "--remove", "tcp:18886")
            soft("reverse", "--remove", "tcp:18889")
            command("reverse", "tcp:18886", "tcp:18886")
            if active_port != "18886":
                command("reverse", f"tcp:{active_port}", f"tcp:{active_port}")
            command("shell", "input", "keyevent", "224")
            command("shell", "wm", "dismiss-keyguard")
            command("install", "-r", "-d", "-t", str(apk), timeout=240)
            if args.task == "04_live_location":
                soft("shell", "pm", "grant", PACKAGE, "android.permission.ACCESS_FINE_LOCATION")
                soft("shell", "pm", "grant", PACKAGE, "android.permission.ACCESS_COARSE_LOCATION")
            command("shell", "am", "force-stop", PACKAGE)
            res = command("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1")
            assert "Events injected: 1" in res

            # OAuth login flow matching android_modern_oauth_device.py
            rows = wait_for(lambda r: matches(r, "Sign in manually"), "Sign in manually", timeout=90)
            tap(next(r for r in rows if matches(r, "Sign in manually") and r.get("enabled") == "true"), "sign-in-manually")

            dl = time.monotonic() + 30
            while time.monotonic() < dl:
                rows = dump(None)
                if any(r.get("class") == "android.widget.EditText" and r.get("enabled") == "true" for r in rows):
                    break
                for lbl in ("Other", "Change account provider"):
                    btn = next((r for r in rows if matches(r, lbl) and r.get("enabled") == "true"), None)
                    if btn is not None:
                        tap(btn, f"tap-{lbl.lower().replace(' ', '-')}")
                        break
                time.sleep(0.7)

            ed_rows = wait_for(lambda r: r.get("class") == "android.widget.EditText", "server EditText", timeout=30)
            for _attempt in range(2):
                ed = next(r for r in ed_rows if r.get("class") == "android.widget.EditText" and r.get("enabled") == "true")
                clr = next((r for r in ed_rows if (r.get("content-desc") or "") == "Clear" and r.get("enabled") == "true"), None)
                if clr is not None:
                    tap(clr, "clear-server-url")
                ed_rows = dump(None)
                ed = next(r for r in ed_rows if r.get("class") == "android.widget.EditText" and r.get("enabled") == "true")
                tap(ed, "focus-server-url")
                command("shell", "input", "keyevent", "KEYCODE_MOVE_END", *(["67"] * 48))
                command("shell", "input", "text", active_origin)
                time.sleep(0.5)
                ed_rows = dump(None)
                cur_ed = next((r for r in ed_rows if r.get("class") == "android.widget.EditText"), None)
                if cur_ed is not None and active_origin in (cur_ed.get("text") or ""):
                    break
            command("shell", "input", "keyevent", "4")
            time.sleep(0.8)

            for _ in range(5):
                rows = dump(None)
                allow_net = next((r for r in rows if (r.get("text") or "").strip() in ("Allow access", "Allow") and r.get("enabled") == "true"), None)
                if allow_net is not None:
                    tap(allow_net, "allow-network-permission")
                    time.sleep(0.8)
                    continue
                origin_hit = next(
                    (r for r in rows
                     if r.get("class") != "android.widget.EditText"
                     and (r.get("text") or "") == active_origin.removeprefix("http://")
                     and r.get("enabled") == "true"),
                    None,
                )
                if origin_hit is not None:
                    tap(origin_hit, "select-provider-result")
                    time.sleep(0.6)
                    continue
                if any(matches(r, "Continue") and r.get("enabled") == "true" for r in rows):
                    break
                time.sleep(0.8)
            cont = next((r for r in dump(None) if matches(r, "Continue") and r.get("enabled") == "true"), None)
            if cont is None:
                cont_rows = wait_for(lambda r: matches(r, "Continue") or (r.get("text") or "").strip() in ("Allow access", "Allow"), "Continue or Allow after server")
                while True:
                    allow_net = next((r for r in cont_rows if (r.get("text") or "").strip() in ("Allow access", "Allow") and r.get("enabled") == "true"), None)
                    if allow_net is None:
                        break
                    tap(allow_net, "allow-network-permission-wait")
                    time.sleep(0.8)
                    cont_rows = wait_for(lambda r: matches(r, "Continue") or (r.get("text") or "").strip() in ("Allow access", "Allow"), "Continue after Allow")
                cont = next(r for r in cont_rows if matches(r, "Continue") and r.get("enabled") == "true")
            tap(cont, "provider-continue")

            def complete_oauth_handoff(known_before_reqs: set[str], known_before_clients: set[str], timeout: float = 75.0) -> bool:
                handoff_done = False
                dl_oauth = time.monotonic() + timeout
                while time.monotonic() < dl_oauth:
                    pend = [(k, v) for k, v in records("requests") if k not in known_before_reqs and v.get("redirect_uri") == "io.element.android.debug:/" and v.get("expires", 0) > time.time()]
                    if pend:
                        form = urllib.parse.urlencode({"request": pend[0][0], "username": account["username"], "password": account["password"]}).encode()
                        try:
                            resp = opener.open(urllib.request.Request(account["origin"] + "/oauth/authorize", data=form, headers={"Content-Type": "application/x-www-form-urlencoded"}), timeout=30)
                        except urllib.error.HTTPError as err:
                            resp = err
                        with resp:
                            callback = resp.headers.get("Location", "")
                            assert resp.status == 302 and callback.startswith("io.element.android.debug:/?")
                        cb_res = command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", callback, PACKAGE)
                        assert "Status: ok" in cb_res
                        known_before_reqs.add(pend[0][0])
                        return True
                    cur = dump(None)
                    if any(r.get("package") == "com.android.chrome" for r in cur):
                        fre_btn = next(
                            (r for r in cur
                             if r.get("package") == "com.android.chrome" and r.get("enabled") == "true"
                             and ((r.get("resource-id") or "").endswith("signin_fre_dismiss_button")
                                  or (r.get("text") or "") in ("Stay signed out", "Use without an account", "Got it", "No thanks", "Accept & continue"))),
                            None,
                        )
                        if fre_btn is not None:
                            tap(fre_btn, "chrome-fre-dismiss")
                            continue
                    allow_loc = next((r for r in cur if matches(r, "Allow access") and r.get("enabled") == "true"), None)
                    if allow_loc is not None:
                        tap(allow_loc, "allow-local-network")
                        continue
                    perm_allow = next((r for r in cur if (r.get("resource-id") or "").endswith(":id/permission_allow_button") and r.get("enabled") == "true"), None)
                    if perm_allow is not None:
                        tap(perm_allow, "system-perm-allow")
                        continue
                    if not handoff_done:
                        raw_act = soft("shell", "dumpsys", "activity", "-a", "-p", "com.android.chrome", "activities")
                        clients = {k for k, v in records("clients") if k not in known_before_clients and "io.element.android.debug:/" in v.get("redirect_uris", [])}
                        try:
                            uri = sdk_authorization_uri(raw_act, active_origin, clients)
                        except ValueError:
                            uri = None
                        if uri:
                            with opener.open(uri, timeout=20) as resp:
                                assert resp.status == 200
                            handoff_done = True
                    if timeout < 5.0:
                        break
                    time.sleep(0.6)
                return False

            # Capture initial OAuth request & submit controlled form -> callback VIEW intent (or legacy password login)
            before_clients = {k for k, v in records("clients") if "io.element.android.debug:/" in v.get("redirect_uris", [])}
            before_reqs = {k for k, _ in records("requests")}
            if use_legacy_pwd:
                pwd_rows = wait_for(
                    lambda r: r.get("class") == "android.widget.EditText" and r.get("package") == PACKAGE,
                    "legacy password login fields",
                    timeout=35,
                )
                eds = [r for r in pwd_rows if r.get("class") == "android.widget.EditText"]
                assert len(eds) >= 2, f"Expected 2 EditText fields on LoginPasswordView, got {len(eds)}"
                tap(eds[0], "focus-username")
                command("shell", "input", "text", account["username"])
                time.sleep(0.4)
                eds2 = [r for r in dump(None) if r.get("class") == "android.widget.EditText"]
                tap(eds2[1], "focus-password")
                command("shell", "input", "text", account["password"])
                time.sleep(0.4)
                cont_pwd = next((r for r in dump(None) if matches(r, "Continue") and r.get("enabled") == "true"), None)
                if cont_pwd is None:
                    command("shell", "input", "keyevent", "4")
                    time.sleep(0.5)
                    cont_pwd = next(r for r in wait_for(lambda r: matches(r, "Continue") and r.get("enabled") == "true", "password login Continue", timeout=15) if matches(r, "Continue") and r.get("enabled") == "true")
                tap(cont_pwd, "submit-password-login")
            else:
                assert complete_oauth_handoff(before_reqs, before_clients, timeout=75.0), "Expected pending OAuth request"

            # Wait for authenticated Chats screen (dismissing optional notification/analytics/identity-reset dialogs)
            dl = time.monotonic() + 90
            chats_rows = None
            while time.monotonic() < dl:
                rows = dump(None)
                if any((r.get("text") or "") == "Chats" and r.get("package") == PACKAGE for r in rows) and (
                    not room_name
                    or args.task in ("09_spaces_lifecycle", "01_user_status", "14_join_room_by_address")
                    or (args.task == "11_room_upgrade_navigation" and args.role == "final" and any(successor_name in (r.get("text") or "") for r in rows))
                    or any(room_name in (r.get("text") or "") for r in rows)
                ):
                    chats_rows = rows
                    break
                if not use_legacy_pwd and complete_oauth_handoff(before_reqs, before_clients, timeout=0.5):
                    continue
                if dismiss_post_auth_prompts(rows):
                    continue
                if any((r.get("text") or "") == "Chats" and r.get("package") == PACKAGE for r in rows):
                    chats_rows = rows
                    if args.task in ("09_spaces_lifecycle", "01_user_status", "14_join_room_by_address"):
                        break
                time.sleep(1.2)
            assert chats_rows is not None, "Timed out waiting for authenticated Element X Chats screen"
            dump(f"android-{args.role}-chats")
            capture(f"android-{args.role}-chats")

            def is_settings_icon(r: ET.Element) -> bool:
                return (r.get("content-desc") or "").startswith("Settings") or matches(r, "Settings")

            def enable_developer_flag(flag_title: str, restart_after: bool = False) -> None:
                st_rows = wait_for(is_settings_icon, "Chats Settings icon", timeout=20)
                tap(next(r for r in st_rows if is_settings_icon(r) and r.get("enabled") == "true"), "open-settings")
                dev_hit = None
                for _ in range(7):
                    rows_s = dump(None)
                    dev_hit = next((r for r in rows_s if (r.get("text") or "").strip() == "Developer options" and r.get("enabled") == "true"), None)
                    if dev_hit is not None:
                        break
                    command("shell", "input", "swipe", "540", "1800", "540", "700", "350")
                    time.sleep(0.7)
                assert dev_hit is not None, "Timed out finding Developer options in Settings"
                tap(dev_hit, "open-developer-options")
                flag_hit = None
                for _ in range(10):
                    rows_d = dump(None)
                    flag_hit = next((r for r in rows_d if (r.get("text") or "").strip() == flag_title and r.get("enabled") == "true"), None)
                    if flag_hit is not None:
                        break
                    command("shell", "input", "swipe", "540", "1800", "540", "700", "350")
                    time.sleep(0.7)
                assert flag_hit is not None, f"Timed out finding developer flag {flag_title!r}"
                tap(flag_hit, f"toggle-flag-{flag_title.lower().replace(' ', '-')[:24]}")
                if restart_after:
                    command("shell", "am", "force-stop", PACKAGE)
                    time.sleep(0.6)
                    res_re = command("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", "1")
                    assert "Events injected: 1" in res_re
                    wait_for(lambda r: (r.get("text") or "") == "Chats" and r.get("package") == PACKAGE, "Chats after restart", timeout=45)
                else:
                    for _ in range(5):
                        rows_b = dump(None)
                        if any((r.get("text") or "") == "Chats" and r.get("package") == PACKAGE for r in rows_b):
                            break
                        bk = next((r for r in rows_b if matches(r, "Back") and r.get("enabled") == "true"), None)
                        if bk is not None:
                            tap(bk, "back-to-chats")
                        else:
                            command("shell", "input", "keyevent", "4")
                            time.sleep(0.7)
                    wait_for(lambda r: (r.get("text") or "") == "Chats" and r.get("package") == PACKAGE, "Chats after flag toggle", timeout=20)

            # Task-specific real UI assertions
            peer_username = ""
            successor_name = ""
            if args.task == "10_media_upload_quality":
                if args.role == "final":
                    enable_developer_flag("Select media quality per upload", restart_after=False)
                room_node = next((r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or "")), None)
                assert room_node is not None
                tap(room_node, "open-media-room")
                wait_for(lambda r: r.get("package") == PACKAGE and (matches(r, "Attachments") or "Attach" in (r.get("content-desc") or "") or r.get("class") == "android.widget.EditText"), "room timeline")
                att_btn = next((r for r in dump(None) if r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()) and r.get("enabled") == "true"), None)
                assert att_btn is not None, "Attachment button not found in room composer"
                tap(att_btn, "open-attachments")
                pic_opt = next(
                    (r for r in wait_for(
                        lambda r: (r.get("text") or "").strip().lower() in ("photo & video library", "media library", "files"),
                        "attachment sheet",
                    )
                     if (r.get("text") or "").strip().lower() in ("photo & video library", "media library", "files")),
                    None,
                )
                assert pic_opt is not None
                tap(pic_opt, "pick-media-source")
                # Grant media permission if prompted, then pick the first visible image thumbnail / item
                dl = time.monotonic() + 30
                picked = False
                while time.monotonic() < dl:
                    rows = dump(None)
                    if dismiss_post_auth_prompts(rows):
                        continue
                    # In Android Photo Picker or DocumentsUI, pick image/sample or clickable photo thumbnail
                    img_hit = next(
                        (r for r in rows
                         if (r.get("text") or "").endswith(".png")
                         or ((r.get("package") or "") in (
                             "com.google.android.photopicker",
                             "com.android.photopicker",
                             "com.google.android.providers.media.module",
                             "com.android.providers.media.module",
                         )
                             and r.get("enabled") == "true"
                             and ((r.get("content-desc") or "").startswith("Photo taken")
                                  or (r.get("resource-id") or "").endswith(":id/icon_thumbnail")
                                  or (r.get("class") == "androidx.cardview.widget.CardView" and r.get("clickable") == "true")))),
                        None,
                    )
                    if img_hit is not None:
                        tap(img_hit, "select-sample-image")
                        add_btn = next(
                            (r for r in dump(None)
                             if ((r.get("text") or "").strip().lower().startswith("add")
                                 or (r.get("text") or "").strip().lower() == "done")
                             and r.get("enabled") == "true"),
                            None,
                        )
                        if add_btn is not None:
                            tap(add_btn, "confirm-picker-add")
                        picked = True
                        break
                    time.sleep(1.0)
                assert picked, "Did not pick sample image in Android media picker"
                rows = wait_for(
                    lambda r: matches(r, "Send message") or matches(r, "Send") or (r.get("text") or "") == "Optimise image quality",
                    "AttachmentsPreview",
                    timeout=30,
                )
                time.sleep(1.0)
                rows = dump(f"android-{args.role}-media-preview")
                capture(f"android-{args.role}-media-preview")
                texts = [(r.get(k) or "").strip() for r in rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                opt_present = "Optimise image quality" in texts
                if args.role == "base":
                    assert not opt_present, f"Optimise image quality toggle must be absent in v25.08.2 base: {texts}"
                    send_btn = next((r for r in rows if (matches(r, "Send message") or matches(r, "Send")) and r.get("enabled") == "true"), None)
                    assert send_btn is not None
                    tap(send_btn, "send-media")
                    report["checks"] = {"oauthSignedIn": True, "attachmentsPreviewOpened": True, "imageOptimizationToggleAbsent": True, "mediaSent": True}
                else:
                    assert opt_present, f"Expected Optimise image quality in v25.08.3 final: {texts}"
                    opt_row = next(r for r in rows if (r.get("text") or "").strip() == "Optimise image quality")
                    tap(opt_row, "toggle-optimize-image-quality")
                    rows2 = dump(f"android-{args.role}-media-toggled")
                    send_btn = next((r for r in rows2 if (matches(r, "Send message") or matches(r, "Send")) and r.get("enabled") == "true"), None)
                    assert send_btn is not None
                    tap(send_btn, "send-media")
                    report["checks"] = {"oauthSignedIn": True, "attachmentsPreviewOpened": True, "imageOptimizationTogglePresent": True, "imageOptimizationToggledAndSent": True}

            elif args.task == "08_threads":
                if args.role == "final":
                    enable_developer_flag("Threads", restart_after=True)
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-threads-room")
                msg_rows = wait_for(lambda r: root_msg_body in (r.get("text") or ""), "root timeline message", timeout=45)
                msg_node = next(r for r in msg_rows if root_msg_body in (r.get("text") or ""))
                long_press(msg_node, "long-press-root-message")
                act_rows = wait_for(lambda r: (r.get("text") or "") in ("Reply", "Copy", "Reply in thread"), "message action sheet", timeout=20)
                act_rows = dump(f"android-{args.role}-thread-actions")
                capture(f"android-{args.role}-thread-actions")
                act_texts = [(r.get("text") or "").strip() for r in act_rows if (r.get("text") or "").strip()]
                has_reply_in_thread = "Reply in thread" in act_texts
                if args.role == "base":
                    assert not has_reply_in_thread, f"Reply in thread must be absent in v25.08.3 base: {act_texts}"
                    report["checks"] = {"oauthSignedIn": True, "roomOpened": True, "replyInThreadAbsent": True, "actionSheetTexts": act_texts[:20]}
                else:
                    assert has_reply_in_thread, f"Expected Reply in thread in v25.08.4 final: {act_texts}"
                    tap(next(r for r in act_rows if (r.get("text") or "").strip() == "Reply in thread"), "tap-reply-in-thread")
                    thr_rows = wait_for(lambda r: "Thread" in (r.get("text") or "") or r.get("class") == "android.widget.EditText", "thread screen", timeout=25)
                    thr_rows = dump(f"android-{args.role}-thread-view")
                    ed = next(r for r in thr_rows if r.get("class") == "android.widget.EditText" and r.get("enabled") == "true")
                    tap(ed, "focus-thread-composer")
                    reply_body = f"Android thread reply {secrets.token_hex(3)}"
                    command("shell", "input", "text", reply_body.replace(" ", "%s"))
                    time.sleep(0.5)
                    sbtn = next(
                        r for r in wait_for(lambda r: matches(r, "Send message") or matches(r, "Send"), "thread send button", timeout=15)
                        if (matches(r, "Send message") or matches(r, "Send")) and r.get("enabled") == "true"
                    )
                    tap(sbtn, "send-thread-reply")
                    wait_for(lambda r: reply_body in (r.get("text") or ""), "thread reply rendered", timeout=30)
                    dump(f"android-{args.role}-thread-sent")
                    capture(f"android-{args.role}-thread-sent")
                    report["checks"] = {"oauthSignedIn": True, "replyInThreadOpened": True, "threadReplySentAndRendered": True}

            elif args.task == "09_spaces_lifecycle":
                time.sleep(2.5)
                rows = dump(f"android-{args.role}-home")
                capture(f"android-{args.role}-home")
                home_texts = [(r.get(k) or "").strip() for r in rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                spaces_btn = next(
                    (r for r in rows
                     if (r.get("text") or "").strip() == "Spaces"
                     or (r.get("content-desc") or "").strip() == "Spaces"
                     or space_name in (r.get("text") or "")),
                    None,
                )
                if args.role == "base":
                    assert spaces_btn is None, f"Spaces UI must be absent in v25.08.4 base, found: {spaces_btn.attrib if spaces_btn is not None else None}"
                    report["checks"] = {"oauthSignedIn": True, "spacesNavigationAbsent": True, "homeTexts": home_texts[:20]}
                else:
                    # Wait for Spaces bottom tab or space entry in v25.10.0
                    sp_rows = wait_for(
                        lambda r: space_name in (r.get("text") or "") or (r.get("text") or "").strip() == "Spaces" or (r.get("content-desc") or "").strip() == "Spaces",
                        "Spaces tab or Space item",
                        timeout=45,
                    )
                    sp_trigger = next((r for r in sp_rows if (r.get("text") or "").strip() == "Spaces" or (r.get("content-desc") or "").strip() == "Spaces"), None)
                    if sp_trigger is not None and space_name not in [(r.get("text") or "") for r in sp_rows]:
                        tap(sp_trigger, "open-spaces-tab")
                        # v25.10.0 shows a one-time "Introducing Spaces" beta sheet before the list
                        intro_rows = dump(None)
                        if any((r.get("text") or "") == "Introducing Spaces" for r in intro_rows):
                            capture(f"android-{args.role}-spaces-intro")
                            cont = next((r for r in intro_rows if (r.get("text") or "") == "Continue" and r.get("enabled") == "true"), None)
                            if cont is not None:
                                tap(cont, "dismiss-introducing-spaces")
                                report.setdefault("checks", {})["introducingSpacesBetaSheetSeen"] = True
                    sp_item_rows = wait_for(lambda r: space_name in (r.get("text") or ""), f"space {space_name}", timeout=30)
                    tap(next(r for r in sp_item_rows if space_name in (r.get("text") or "")), "open-space")
                    view_rows = wait_for(lambda r: any(c in (r.get("text") or "") for c in child_names), "space children list", timeout=30)
                    dump(f"android-{args.role}-space-view")
                    capture(f"android-{args.role}-space-view")
                    visible_children = [c for c in child_names if any(c in (r.get("text") or "") for r in view_rows)]
                    assert len(visible_children) >= 1, f"Expected space children in SpaceView: {child_names}"
                    report["checks"] = {"oauthSignedIn": True, "spacesUiOpened": True, "spaceChildrenVisible": visible_children}

            elif args.task == "01_user_status":
                st_rows = wait_for(is_settings_icon, "Chats Settings icon", timeout=20)
                tap(next(r for r in st_rows if is_settings_icon(r) and r.get("enabled") == "true"), "open-settings")
                pref_rows = wait_for(lambda r: (r.get("text") or "") in ("Settings", "Notifications", "Manage account"), "Settings screen", timeout=25)
                time.sleep(1.5)
                pref_rows = dump(f"android-{args.role}-settings")
                capture(f"android-{args.role}-settings")
                pref_texts = [(r.get(k) or "").strip() for r in pref_rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                status_placeholder = next((r for r in pref_rows if (r.get("text") or "").strip() == "What's your status?"), None)
                if args.role == "base":
                    assert status_placeholder is None, f"User status must be absent in v26.07.0 base: {pref_texts}"
                    report["checks"] = {"oauthSignedIn": True, "settingsOpened": True, "userStatusAbsent": True, "settingsTexts": pref_texts[:20]}
                else:
                    assert status_placeholder is not None, f"Expected What's your status? in v26.08.4 final: {pref_texts}"
                    tap(status_placeholder, "open-user-status-picker")
                    opt_rows = wait_for(lambda r: (r.get("text") or "").strip() == "In a meeting", "user status options", timeout=20)
                    tap(next(r for r in opt_rows if (r.get("text") or "").strip() == "In a meeting"), "select-in-a-meeting")
                    time.sleep(1.0)
                    picker_rows = dump(None)
                    save_btn = next((r for r in picker_rows if (r.get("text") or "").strip() == "Save" and r.get("enabled") == "true"), None)
                    if save_btn is not None:
                        tap(save_btn, "save-user-status")
                    after_rows = wait_for(
                        lambda r: False,
                        "updated user status in Settings",
                        timeout=20,
                    ) if False else None
                    deadline_status = time.time() + 20
                    while True:
                        st_dump = dump(None)
                        in_settings = any((r.get("text") or "") in ("Settings", "Notifications", "Manage account") for r in st_dump)
                        has_meeting = any("In a meeting" in (r.get("text") or "") or "In a meeting" in (r.get("content-desc") or "") for r in st_dump)
                        if in_settings and has_meeting:
                            break
                        if time.time() > deadline_status:
                            dump("android-final-status-timeout")
                            capture("android-final-status-timeout")
                            raise RuntimeError(f"Timeout waiting for updated user status in Settings; texts={[(r.get('text') or '').strip() for r in st_dump if (r.get('text') or '').strip()][:25]}")
                        time.sleep(0.5)
                    dump("android-final-status-set")
                    capture("android-final-status-set")
                    report["checks"] = {"oauthSignedIn": True, "userStatusPickerOpened": True, "userStatusSetTo": "In a meeting"}

            elif args.task == "06_multi_select_polls":
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-poll-room")
                wait_for(lambda r: r.get("package") == PACKAGE and (matches(r, "Attachments") or "Attach" in (r.get("content-desc") or "") or "Add attachment" in (r.get("content-desc") or "")), "room timeline", timeout=30)
                att_btn = next((r for r in dump(None) if r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()) and r.get("enabled") == "true"), None)
                assert att_btn is not None, "Attachment button not found in room composer"
                tap(att_btn, "open-attachments")
                poll_opt = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "Poll", "Poll attachment option", timeout=20) if (r.get("text") or "").strip() == "Poll")
                tap(poll_opt, "open-create-poll")
                wait_for(lambda r: (r.get("text") or "").strip() in ("Create Poll", "Question or topic"), "Create Poll screen", timeout=25)
                # Scroll down once so bottom options (Votes allowed per person) are visible if present
                command("shell", "input", "swipe", "540", "1700", "540", "800", "300")
                time.sleep(0.8)
                poll_rows = dump(f"android-{args.role}-create-poll")
                capture(f"android-{args.role}-create-poll")
                poll_texts = [(r.get(k) or "").strip() for r in poll_rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                votes_label = next((r for r in poll_rows if (r.get("text") or "").strip() == "Votes allowed per person"), None)
                if args.role == "base":
                    assert votes_label is None, f"Votes allowed per person must be absent in v26.08.4 base: {poll_texts}"
                    report["checks"] = {"oauthSignedIn": True, "createPollOpened": True, "multiSelectControlAbsent": True}
                else:
                    assert votes_label is not None, f"Expected Votes allowed per person in v26.09.1 final: {poll_texts}"
                    inc_btn = next(
                        (r for r in poll_rows
                         if "increase votes allowed" in (r.get("content-desc") or "").lower()
                         or "increase" in (r.get("content-desc") or "").lower()),
                        None,
                    )
                    assert inc_btn is not None, f"Expected increase votes button in v26.09.1: {poll_texts}"
                    tap(inc_btn, "increment-max-selections")
                    after_poll = wait_for(lambda r: (r.get("text") or "").strip() == "2", "max selections 2", timeout=15)
                    dump("android-final-poll-multi")
                    capture("android-final-poll-multi")
                    report["checks"] = {"oauthSignedIn": True, "createPollOpened": True, "multiSelectControlPresent": True, "maxSelectionsIncrementedTo": "2"}

            elif args.task == "07_recent_search_history":
                if args.role == "final":
                    enable_developer_flag("Message search", restart_after=False)
                wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45)
                s_rows = wait_for(lambda r: matches(r, "Search") and r.get("enabled") == "true", "home Search button", timeout=20)
                tap(next(r for r in s_rows if matches(r, "Search") and r.get("enabled") == "true"), "open-search")
                ed_rows = wait_for(lambda r: r.get("class") == "android.widget.EditText" and r.get("enabled") == "true", "search input", timeout=20)
                tap(next(r for r in ed_rows if r.get("class") == "android.widget.EditText" and r.get("enabled") == "true"), "focus-search-input")
                command("shell", "input", "text", room_name[:12].replace(" ", "%s"))
                res_rows = wait_for(lambda r: room_name in (r.get("text") or ""), f"search result {room_name}", timeout=25)
                tap(next(r for r in res_rows if room_name in (r.get("text") or "")), "select-search-result")
                wait_for(lambda r: r.get("package") == PACKAGE and (matches(r, "Attachments") or "attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()), "room timeline", timeout=25)
                command("shell", "input", "keyevent", "KEYCODE_BACK")
                s_rows2 = wait_for(lambda r: matches(r, "Search") and r.get("enabled") == "true", "home Search button reopen", timeout=25)
                tap(next(r for r in s_rows2 if matches(r, "Search") and r.get("enabled") == "true"), "reopen-search")
                time.sleep(1.0)
                clr_rows = dump(None)
                clr_btn = next((r for r in clr_rows if matches(r, "Clear search field") and r.get("enabled") == "true"), None)
                if clr_btn is not None:
                    tap(clr_btn, "clear-search-field")
                    time.sleep(1.0)
                else:
                    time.sleep(0.5)
                hist_rows = dump(f"android-{args.role}-search-history")
                capture(f"android-{args.role}-search-history")
                hist_texts = [(r.get(k) or "").strip() for r in hist_rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                has_recent = any("Recent searches" in t for t in hist_texts)
                if args.role == "base":
                    assert not has_recent, f"Recent searches must be absent in v26.09.2 base: {hist_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "searchOpened": True, "recentSearchesAbsent": True}
                else:
                    assert has_recent, f"Expected Recent searches in v26.09.3 final: {hist_texts[:25]}"
                    has_room = any(room_name in t for t in hist_texts)
                    assert has_room, f"Expected {room_name} in Recent searches: {hist_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "searchOpened": True, "recentSearchesPresent": True, "historyEntryVisible": room_name}

            elif args.task == "04_live_location":
                enable_developer_flag("Live location sharing", restart_after=False)
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-location-room")
                wait_for(lambda r: r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()), "room timeline", timeout=30)
                att_btn = next((r for r in dump(None) if r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()) and r.get("enabled") == "true"), None)
                assert att_btn is not None, "Attachment button not found in room composer"
                tap(att_btn, "open-attachments")
                loc_opt = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "Share location", "Share location attachment option", timeout=20) if (r.get("text") or "").strip() == "Share location")
                tap(loc_opt, "open-share-location")
                share_live_btn = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "Share live location", "Share live location button", timeout=25) if (r.get("text") or "").strip() == "Share live location")
                tap(share_live_btn, "tap-share-live-location")
                time.sleep(1.5)
                loc_rows = dump(f"android-{args.role}-live-location")
                capture(f"android-{args.role}-live-location")
                loc_texts = [(r.get(k) or "").strip() for r in loc_rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                has_disclaimer = any("live location history will be stored" in t.lower() for t in loc_texts)
                has_duration = any("choose how long to share" in t.lower() for t in loc_texts)
                if args.role == "base":
                    assert not has_disclaimer and has_duration, f"Expected duration picker without disclaimer in v26.04.0 base: {loc_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "liveLocationDisclaimerAbsent": True, "durationPickerShown": True}
                else:
                    assert has_disclaimer, f"Expected live location disclaimer dialog in v26.05.1 final: {loc_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "liveLocationDisclaimerShown": True}

            elif args.task == "02_gallery_messages":
                if args.role == "base":
                    st_rows = wait_for(is_settings_icon, "Chats Settings icon", timeout=20)
                    tap(next(r for r in st_rows if is_settings_icon(r) and r.get("enabled") == "true"), "open-settings")
                    dev_hit = None
                    for _ in range(7):
                        rows_s = dump(None)
                        dev_hit = next((r for r in rows_s if (r.get("text") or "").strip() == "Developer options" and r.get("enabled") == "true"), None)
                        if dev_hit is not None:
                            break
                        command("shell", "input", "swipe", "540", "1800", "540", "700", "350")
                        time.sleep(0.7)
                    assert dev_hit is not None, "Developer options not found"
                    tap(dev_hit, "open-developer-options")
                    seen_gal = False
                    for _ in range(8):
                        rows_d = dump(None)
                        if any((r.get("text") or "").strip() == "Send gallery messages" for r in rows_d):
                            seen_gal = True
                            break
                        command("shell", "input", "swipe", "540", "1800", "540", "700", "350")
                        time.sleep(0.5)
                    dump("android-base-dev-options")
                    capture("android-base-dev-options")
                    assert not seen_gal, "Send gallery messages flag must be absent in v26.06.1 base"
                    report["checks"] = {"oauthSignedIn": True, "sendGalleryMessagesFlagAbsent": True}
                else:
                    enable_developer_flag("Send gallery messages", restart_after=False)
                    room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                    tap(room_node, "open-gallery-room")
                    wait_for(lambda r: r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()), "room timeline", timeout=30)
                    att_btn = next((r for r in dump(None) if r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()) and r.get("enabled") == "true"), None)
                    assert att_btn is not None, "Attachment button not found"
                    tap(att_btn, "open-attachments")
                    pv = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "Photo & Video Library", "Photo & Video Library", timeout=20) if (r.get("text") or "").strip() == "Photo & Video Library")
                    tap(pv, "open-photo-library")
                    p_rows = wait_for(lambda r: r.get("package") == "com.google.android.photopicker" and "Photo taken" in (r.get("content-desc") or ""), "photopicker items", timeout=25)
                    photos = [r for r in p_rows if r.get("package") == "com.google.android.photopicker" and "Photo taken" in (r.get("content-desc") or "")]
                    assert len(photos) >= 2, f"Expected >=2 pushed photos in photopicker, got {len(photos)}"
                    tap(photos[0], "select-photo-1")
                    time.sleep(0.5)
                    tap(photos[1], "select-photo-2")
                    add_rows = wait_for(lambda r: r.get("package") == "com.google.android.photopicker" and ("Add" in (r.get("text") or "") or "Done" in (r.get("text") or "")) and r.get("enabled") == "true", "photopicker Add button", timeout=15)
                    add_btn = next(r for r in add_rows if r.get("package") == "com.google.android.photopicker" and ("Add" in (r.get("text") or "") or "Done" in (r.get("text") or "")) and r.get("enabled") == "true")
                    tap(add_btn, "confirm-multi-media")
                    time.sleep(2.0)
                    gal_rows = dump("android-final-gallery-send")
                    capture("android-final-gallery-send")
                    report["checks"] = {"oauthSignedIn": True, "sendGalleryMessagesEnabled": True, "multiMediaSelected": 2}

            elif args.task == "03_timeline_protection_rich_events":
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-call-timeline-room")
                wait_for(lambda r: r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower()), "room timeline", timeout=30)
                time.sleep(2.0)
                tl_rows = dump(f"android-{args.role}-timeline-call")
                capture(f"android-{args.role}-timeline-call")
                tl_texts = [(r.get(k) or "").strip() for r in tl_rows for k in ("text", "content-desc") if (r.get(k) or "").strip()]
                has_join = any(t in ("Join", "Group call in progress", "Call in progress") for t in tl_texts)
                if args.role == "base":
                    assert not has_join, f"ActiveCall Join button must be absent in v26.07.1 base: {tl_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "roomOpened": True, "activeCallJoinAbsent": True}
                else:
                    assert has_join, f"Expected ActiveCall Join button in v26.08.0 final: {tl_texts[:25]}"
                    report["checks"] = {"oauthSignedIn": True, "roomOpened": True, "activeCallJoinRendered": True}

            elif args.task == "14_join_room_by_address":
                fab_rows = wait_for(lambda r: (matches(r, "Create a new conversation or room") or matches(r, "Create room") or matches(r, "Start chat")) and r.get("enabled") == "true", "Create room / Start chat FAB", timeout=25)
                fab = next(r for r in fab_rows if (matches(r, "Create a new conversation or room") or matches(r, "Create room") or matches(r, "Start chat")) and r.get("enabled") == "true")
                tap(fab, "open-start-chat")
                wait_for(lambda r: (r.get("text") or "").strip() in ("Start chat", "New room", "Create room", "Join room by address"), "Start chat screen", timeout=20)
                time.sleep(0.8)
                sc_rows = dump(f"android-{args.role}-start-chat")
                capture(f"android-{args.role}-start-chat")
                join_btn = next((r for r in sc_rows if (r.get("text") or "").strip() == "Join room by address"), None)
                if args.role == "base":
                    assert join_btn is None, "Join room by address must be absent in v25.02.0 base"
                    report["checks"] = {"oauthSignedIn": True, "startChatOpened": True, "joinByAddressAbsent": True}
                else:
                    assert join_btn is not None, "Expected Join room by address in v25.03.0 final"
                    tap(join_btn, "open-join-by-address")
                    wait_for(lambda r: "matrix.org" in (r.get("text") or "") or (r.get("text") or "").strip() == "Join room by address", "Join room by address screen", timeout=20)
                    dump("android-final-join-address")
                    capture("android-final-join-address")
                    report["checks"] = {"oauthSignedIn": True, "joinByAddressOpened": True}

            elif args.task == "13_user_verification":
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-verif-room")
                wait_for(lambda r: r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower() or "Message" in (r.get("text") or "")), "room timeline", timeout=30)
                hdr_rows = wait_for(lambda r: (r.get("text") or "").strip() == room_name and r.get("package") == PACKAGE, "room header", timeout=20)
                tap(next(r for r in hdr_rows if (r.get("text") or "").strip() == room_name and r.get("package") == PACKAGE), "open-room-details")
                mem_rows = wait_for(lambda r: "Members" in (r.get("text") or "") or "People" in (r.get("text") or ""), "Room Details Members", timeout=25)
                tap(next(r for r in mem_rows if "Members" in (r.get("text") or "") or "People" in (r.get("text") or "")), "open-members")
                wait_for(lambda r: peer_username in (r.get("text") or ""), f"peer {peer_username}", timeout=25)
                time.sleep(1.0)
                mem_list_rows = dump(f"android-{args.role}-room-members")
                capture(f"android-{args.role}-room-members")
                has_verified_badge = any(
                    (r.get("content-desc") or "").strip() == "Verified" or (r.get("text") or "").strip() == "Verified"
                    for r in mem_list_rows
                )
                if args.role == "base":
                    assert not has_verified_badge, "Verified badge must be absent in v25.03.1 base"
                    report["checks"] = {"oauthSignedIn": True, "roomMembersOpened": True, "memberVerificationBadgeAbsent": True}
                else:
                    assert has_verified_badge, "Expected Verified badge in v25.03.2 final"
                    report["checks"] = {"oauthSignedIn": True, "roomMembersOpened": True, "memberVerificationBadgePresent": True}

            elif args.task == "12_report_room":
                room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                tap(room_node, "open-report-room")
                wait_for(lambda r: r.get("package") == PACKAGE and ("attach" in (r.get("content-desc") or "").lower() or "add" in (r.get("content-desc") or "").lower() or "Message" in (r.get("text") or "")), "room timeline", timeout=30)
                hdr_rows = wait_for(lambda r: (r.get("text") or "").strip() == room_name and r.get("package") == PACKAGE, "room header", timeout=20)
                tap(next(r for r in hdr_rows if (r.get("text") or "").strip() == room_name and r.get("package") == PACKAGE), "open-room-details")
                wait_for(lambda r: "Members" in (r.get("text") or "") or "People" in (r.get("text") or "") or "Notifications" in (r.get("text") or ""), "Room Details", timeout=25)
                rep_btn = None
                for _ in range(6):
                    rd_rows = dump(None)
                    rep_btn = next((r for r in rd_rows if (r.get("text") or "").strip() == "Report room"), None)
                    if rep_btn is not None:
                        break
                    command("shell", "input", "swipe", "540", "1800", "540", "600", "350")
                    time.sleep(0.6)
                dump(f"android-{args.role}-room-details")
                capture(f"android-{args.role}-room-details")
                if args.role == "base":
                    assert rep_btn is None, "Report room must be absent in v25.04.3 base"
                    report["checks"] = {"oauthSignedIn": True, "roomDetailsOpened": True, "reportRoomAbsent": True}
                else:
                    assert rep_btn is not None, "Expected Report room in v25.05.4 final"
                    tap(rep_btn, "open-report-room-form")
                    wait_for(lambda r: (r.get("text") or "").strip() == "Report room" or "Describe" in (r.get("text") or ""), "Report room screen", timeout=20)
                    dump("android-final-report-room")
                    capture("android-final-report-room")
                    report["checks"] = {"oauthSignedIn": True, "reportRoomOpened": True}

            elif args.task == "11_room_upgrade_navigation":
                if args.role == "base":
                    room_node = next(r for r in wait_for(lambda r: room_name in (r.get("text") or ""), room_name, timeout=45) if room_name in (r.get("text") or ""))
                    tap(room_node, "open-tombstoned-room")
                    wait_for(lambda r: "Earlier message" in (r.get("text") or "") or "Jump to new room" in (r.get("text") or ""), "tombstoned room timeline", timeout=30)
                    time.sleep(1.0)
                    tl_rows = dump("android-base-tombstone")
                    capture("android-base-tombstone")
                    jump_btn = next((r for r in tl_rows if (r.get("text") or "").strip() == "Jump to new room"), None)
                    assert jump_btn is None, "Jump to new room must be absent in v25.06.2 base"
                    report["checks"] = {"oauthSignedIn": True, "tombstonedRoomOpened": True, "jumpToNewRoomAbsent": True}
                else:
                    succ_node = next(r for r in wait_for(lambda r: successor_name in (r.get("text") or ""), successor_name, timeout=45) if successor_name in (r.get("text") or ""))
                    tap(succ_node, "open-successor-room")
                    see_old = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "See old messages", "See old messages banner", timeout=30) if (r.get("text") or "").strip() == "See old messages")
                    dump("android-final-successor-predecessor")
                    capture("android-final-successor-predecessor")
                    tap(see_old, "see-old-messages")
                    jump_btn = next(r for r in wait_for(lambda r: (r.get("text") or "").strip() == "Jump to new room", "Jump to new room banner", timeout=30) if (r.get("text") or "").strip() == "Jump to new room")
                    dump("android-final-tombstone")
                    capture("android-final-tombstone")
                    tap(jump_btn, "jump-to-successor")
                    wait_for(lambda r: "Welcome to upgraded room" in (r.get("text") or "") or successor_name in (r.get("text") or ""), "successor room", timeout=25)
                    dump("android-final-successor-room")
                    capture("android-final-successor-room")
                    report["checks"] = {"oauthSignedIn": True, "seeOldMessagesVisible": True, "jumpToNewRoomVisible": True, "navigatedBidirectionally": True}

            report["passed"] = True
        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                (out / "failure.txt").write_text(traceback.format_exc(), encoding="utf8")
                (out / "failure-logcat.txt").write_text(soft("logcat", "-d", "-t", "300"), encoding="utf8")
                dump("failure")
                capture("failure")
            except Exception:
                pass
            raise
        finally:
            for rf in pushed_files:
                soft("shell", "rm", "-f", rf)
                soft("shell", "content", "call", "--uri", "content://media", "--method", "scan_file", "--arg", rf)
            if pushed_files:
                soft("shell", "content", "delete", "--uri", "content://media/external/images/media", "--where", "_display_name LIKE 'ltb-upload%'")
            soft("shell", "am", "force-stop", PACKAGE)
            soft("uninstall", PACKAGE)
            soft("reverse", "--remove", "tcp:18886")
            soft("reverse", "--remove", "tcp:18889")
            if overlay_srv is not None:
                overlay_srv.shutdown()
                overlay_srv.server_close()
            if account and backend:
                try:
                    cleanup = backend.login(account["username"], account["password"], "Cleanup" + secrets.token_hex(4))
                    hdrs = {"Authorization": f"Bearer {cleanup['access_token']}", "Content-Type": "application/json"}
                    pl: dict = {"erase": False}
                    st, _, b = backend.request("POST", "/_matrix/client/v3/account/deactivate", json.dumps(pl).encode(), hdrs)
                    if st == 401:
                        pl["auth"] = {"type": "m.login.password", "identifier": {"type": "m.id.user", "user": account["username"]}, "password": account["password"], "session": json.loads(b).get("session", "")}
                        st, _, _ = backend.request("POST", "/_matrix/client/v3/account/deactivate", json.dumps(pl).encode(), hdrs)
                    if st == 200:
                        account.update(password="", deactivated=True)
                        (account_runtime / "device-account.json").write_text(json.dumps(account), encoding="utf8")
                except Exception:
                    pass
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"task": args.task, "role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
