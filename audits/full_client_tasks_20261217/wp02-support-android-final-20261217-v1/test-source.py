"""Real-emulator 4-way Android leg runner for wordpress-android:
  - 02_unified_support (26.8 20d41cdc vs 26.9 510f1cdd)
  - 01_pages_list      (26.8 20d41cdc vs 26.9 510f1cdd)

Uses unmodified upstream `jetpackDebug` (`com.jetpack.android`) APKs.
Seeds WellSql `SiteModel` + `AccountModel` and `com.jetpack.android_preferences.xml`
(`SELECTED_SITE_LOCAL_ID`, `ACCOUNT_TOKEN_PREF_KEY`, `EXPERIMENTAL_FEATURE_CONFIG*`).
For `01_pages_list` (`26.9`), triggers real exported `jetpack://app-pass-authorize`
deep link against a loopback WP REST endpoint (`127.0.0.1:18769` via `adb reverse`)
so the app itself encrypts & persists application-password credentials and launches
`PagesRsListActivity` cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import http.server
import json
import os
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

ROLE_META = {
    "base": {
        "androidRef": "26.8",
        "androidCommit": "20d41cdcd693e381a8c823ec2c93fc39efc9cf0c",
        "productProfile": "upstream_26_8_base",
    },
    "final": {
        "androidRef": "26.9",
        "androidCommit": "510f1cddc186a486ffa9559018578a644d303d96",
        "productProfile": "upstream_26_9_final",
    },
}


def start_wp_rest_loopback(port: int = 18769) -> http.server.ThreadingHTTPServer:
    pages_payload = [
        {
            "id": 101,
            "date": "2026-12-17T10:00:00",
            "date_gmt": "2026-12-17T10:00:00",
            "modified": "2026-12-17T10:00:00",
            "modified_gmt": "2026-12-17T10:00:00",
            "slug": "home",
            "status": "publish",
            "type": "page",
            "link": f"http://127.0.0.1:{port}/home/",
            "title": {"rendered": "Home Bench Page", "raw": "Home Bench Page"},
            "content": {"rendered": "<p>Home page</p>", "raw": "<p>Home page</p>", "protected": False},
            "excerpt": {"rendered": "", "raw": "", "protected": False},
            "author": 1,
            "featured_media": 0,
            "parent": 0,
            "menu_order": 0,
            "template": "",
        },
        {
            "id": 102,
            "date": "2026-12-17T11:00:00",
            "date_gmt": "2026-12-17T11:00:00",
            "modified": "2026-12-17T11:00:00",
            "modified_gmt": "2026-12-17T11:00:00",
            "slug": "about-team",
            "status": "publish",
            "type": "page",
            "link": f"http://127.0.0.1:{port}/about-team/",
            "title": {"rendered": "About Team", "raw": "About Team"},
            "content": {"rendered": "<p>Team page</p>", "raw": "<p>Team page</p>", "protected": False},
            "excerpt": {"rendered": "", "raw": "", "protected": False},
            "author": 1,
            "featured_media": 0,
            "parent": 101,
            "menu_order": 1,
            "template": "",
        },
    ]

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt: str, *args) -> None:
            return

        def do_HEAD(self) -> None:  # noqa: N802
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Link", f'<http://127.0.0.1:{port}/wp-json/>; rel="https://api.w.org/"')
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            print(f"[MOCK_WP_HTTP] GET {self.path}", flush=True)
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path
            if path in ("", "/"):
                html = (
                    f'<!doctype html><html><head>'
                    f'<link rel="https://api.w.org/" href="http://127.0.0.1:{port}/wp-json/" />'
                    f'<title>Bench WP</title></head><body>OK</body></html>'
                ).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Link", f'<http://127.0.0.1:{port}/wp-json/>; rel="https://api.w.org/"')
                self.send_header("Content-Length", str(len(html)))
                self.end_headers()
                self.wfile.write(html)
                return

            if path in ("/wp-json", "/wp-json/") and "rest_route" not in parsed.query:
                body = {
                    "name": "Primary Bench Blog",
                    "description": "Local bench site",
                    "url": f"http://127.0.0.1:{port}",
                    "home": f"http://127.0.0.1:{port}",
                    "gmt_offset": 0,
                    "timezone_string": "UTC",
                    "namespaces": ["wp/v2", "wpcom/v2"],
                    "routes": {},
                    "site_icon_url": "",
                    "authentication": {
                        "application-passwords": {
                            "endpoints": {
                                "authorization": f"http://127.0.0.1:{port}/wp-admin/authorize-application.php"
                            }
                        }
                    },
                }
            elif "/wp/v2/pages" in self.path:
                body = pages_payload
            elif "/wp/v2/users/me" in self.path:
                body = {"id": 1, "name": "Bench Admin", "slug": "benchadmin", "roles": ["administrator"]}
            else:
                body = []
            raw = json.dumps(body).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            if isinstance(body, list):
                self.send_header("X-WP-Total", str(len(body)))
                self.send_header("X-WP-TotalPages", "1")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_POST(self) -> None:  # noqa: N802
            length = int(self.headers.get("Content-Length") or "0")
            body_bytes = self.rfile.read(length) if length > 0 else b""
            if "xmlrpc" in self.path:
                req_txt = body_bytes.decode("utf-8", errors="ignore")
                if "getUsersBlogs" in req_txt:
                    resp = (
                        '<?xml version="1.0"?><methodResponse><params><param><value><array><data><value><struct>'
                        '<member><name>isAdmin</name><value><boolean>1</boolean></value></member>'
                        f'<member><name>url</name><value><string>http://127.0.0.1:{port}/</string></value></member>'
                        '<member><name>blogid</name><value><string>1001</string></value></member>'
                        '<member><name>blogName</name><value><string>Primary Bench Blog</string></value></member>'
                        f'<member><name>xmlrpc</name><value><string>http://127.0.0.1:{port}/xmlrpc.php</string></value></member>'
                        '</struct></value></data></array></value></param></params></methodResponse>'
                    ).encode("utf-8")
                else:
                    resp = b'<?xml version="1.0"?><methodResponse><params><param><value><struct></struct></value></param></params></methodResponse>'
                self.send_response(200)
                self.send_header("Content-Type", "text/xml; charset=utf-8")
                self.send_header("Content-Length", str(len(resp)))
                self.end_headers()
                self.wfile.write(resp)
                return
            resp = b"{}"
            self.send_response(200)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(resp)))
            self.end_headers()
            self.wfile.write(resp)

    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--task", choices=["01_pages_list", "02_unified_support"], required=True)
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
    parser.add_argument("--port", type=int, default=18769)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    apk = args.apk.resolve()
    assert apk.is_file(), f"APK not found: {apk}"

    meta = ROLE_META[args.role]
    package = "com.jetpack.android.prealpha"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "wordpress-android",
        "taskId": args.task,
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "androidRef": meta["androidRef"],
        "androidCommit": meta["androidCommit"],
        "productProfile": meta["productProfile"],
        "serial": args.serial,
        "passed": False,
        "artifact": {
            "sha256": digest,
            "bytes": apk.stat().st_size,
            "kind": f"upstream-jetpackDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    remote_xml = f"/data/local/tmp/ltb-jp-{args.task[:4]}-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-jp-{args.task[:4]}-{os.getpid()}.png"

    def command(*values: str, timeout: int = 120) -> str:
        if values and values[0] == "shell":
            argv = [adb, "-s", args.serial, "shell", shlex.join(values[1:])]
        else:
            argv = [adb, "-s", args.serial, *values]
        result = subprocess.run(argv, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values: str, timeout: int = 45) -> str:
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    def dump(save_name: str | None = None) -> ET.Element:
        for attempt in range(5):
            try:
                soft("shell", "rm", "-f", remote_xml)
                command("shell", "uiautomator", "dump", remote_xml)
                text = command("shell", "cat", remote_xml)
                tree = ET.fromstring(text)
                if save_name:
                    (out / f"{save_name}.xml").write_text(text, encoding="utf8")
                return tree
            except Exception:
                if attempt == 4:
                    raise
                time.sleep(1.5)
        raise RuntimeError("unreachable")

    def capture(name: str) -> None:
        command("shell", "screencap", "-p", remote_png)
        command("pull", remote_png, str(out / f"{name}.png"))
        soft("shell", "rm", "-f", remote_png)

    def matches(tree: ET.Element, value: str, field: str = "resource-id") -> list[ET.Element]:
        return [n for n in tree.iter("node") if n.get(field) == value and n.get("enabled") == "true"]

    def by_text(tree: ET.Element, label: str) -> list[ET.Element]:
        return [
            n for n in tree.iter("node")
            if (n.get("text") or "").strip() == label or (n.get("content-desc") or "").strip() == label
        ]

    def all_texts(tree: ET.Element) -> list[str]:
        vals: list[str] = []
        for n in tree.iter("node"):
            for k in ("text", "content-desc"):
                v = (n.get(k) or "").strip()
                if v:
                    vals.append(v)
        return vals

    def tap_node(node: ET.Element, name: str) -> None:
        coords = list(map(int, re.findall(r"\d+", node.get("bounds", ""))))
        assert len(coords) == 4, node.get("bounds")
        x1, y1, x2, y2 = coords
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({
            "name": name,
            "id": node.get("resource-id"),
            "text": node.get("text"),
            "contentDesc": node.get("content-desc"),
            "bounds": node.get("bounds"),
            "realUi": True,
        })
        time.sleep(1.0)

    def dismiss_overlays(tree: ET.Element) -> bool:
        targets = {"cancel", "not now", "skip", "no thanks", "got it", "dismiss", "allow", "while using the app"}
        for n in tree.iter("node"):
            txt = (n.get("text") or "").strip().lower()
            if txt in targets and n.get("bounds"):
                tap_node(n, f"dismiss-{txt}")
                return True
        return False

    def seed_fluxc_and_prefs() -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            db_path = Path(tmpdir) / "wp-fluxc.db"
            raw_db = subprocess.check_output(
                [adb, "-s", args.serial, "exec-out", "run-as", package, "cat", "databases/wp-fluxc"]
            )
            db_path.write_bytes(raw_db)
            conn = sqlite3.connect(db_path)

            def insert_with_defaults(table: str, row: dict) -> None:
                col_info = [(r[1], (r[2] or "").upper()) for r in conn.execute(f"PRAGMA table_info({table})")]
                defaults = {
                    name: ("" if "TEXT" in ctype else (0.0 if "REAL" in ctype else 0))
                    for name, ctype in col_info
                }
                full = dict(defaults)
                for k, v in row.items():
                    if k in defaults:
                        full[k] = v
                keys = ", ".join(full.keys())
                qs = ", ".join(["?"] * len(full))
                conn.execute(f"DELETE FROM {table}")
                conn.execute(f"INSERT INTO {table} ({keys}) VALUES ({qs})", list(full.values()))

            site_url = f"http://127.0.0.1:{args.port}"
            insert_with_defaults("SiteModel", {
                "_id": 1,
                "SITE_ID": 1001,
                "NAME": "Primary Bench Blog",
                "URL": site_url,
                "ADMIN_URL": f"{site_url}/wp-admin/",
                "LOGIN_URL": f"{site_url}/wp-login.php",
                "XMLRPC_URL": f"{site_url}/xmlrpc.php",
                "WP_API_REST_URL": f"{site_url}/wp-json/",
                "ORIGIN": 2,
                "IS_WPCOM": 0,
                "IS_SELF_HOSTED_ADMIN": 1,
                "IS_VISIBLE": 1,
                "USERNAME": "MigrationAdmin",
                "PASSWORD": "local-test-password",
                "HAS_CAPABILITY_EDIT_PAGES": 1,
                "HAS_CAPABILITY_EDIT_POSTS": 1,
                "HAS_CAPABILITY_MANAGE_OPTIONS": 1,
                "HAS_CAPABILITY_PUBLISH_POSTS": 1,
            })
            insert_with_defaults("AccountModel", {
                "_id": 1,
                "USER_ID": 9001,
                "USER_NAME": "benchadmin",
                "DISPLAY_NAME": "Bench Admin",
                "EMAIL": "bench@example.invalid",
            })
            conn.commit()
            conn.close()

            remote_tmp_db = f"/data/local/tmp/jp-fluxc-{os.getpid()}.db"
            subprocess.run([adb, "-s", args.serial, "push", str(db_path), remote_tmp_db], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'rm -f databases/wp-fluxc-journal && cp {remote_tmp_db} databases/wp-fluxc && chmod 660 databases/wp-fluxc'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_db)

            prefs_xml = subprocess.check_output(
                [adb, "-s", args.serial, "exec-out", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml"]
            ).decode("utf-8", errors="replace")
            additions = [
                ("SELECTED_SITE_LOCAL_ID", '<string name="SELECTED_SITE_LOCAL_ID">1</string>'),
                ("ACCOUNT_TOKEN_PREF_KEY", '<string name="ACCOUNT_TOKEN_PREF_KEY">ltb-bench-wpcom-token</string>'),
                ("EXPERIMENTAL_FEATURE_CONFIGmodern_support", '<boolean name="EXPERIMENTAL_FEATURE_CONFIGmodern_support" value="true" />'),
                ("EXPERIMENTAL_FEATURE_CONFIGrs_pages_list", '<boolean name="EXPERIMENTAL_FEATURE_CONFIGrs_pages_list" value="true" />'),
            ]
            for key, line in additions:
                if key not in prefs_xml:
                    prefs_xml = prefs_xml.replace("</map>", f"    {line}\n</map>")
            prefs_path = Path(tmpdir) / "prefs.xml"
            prefs_path.write_text(prefs_xml, encoding="utf-8")
            remote_tmp_prefs = f"/data/local/tmp/jp-prefs-{os.getpid()}.xml"
            subprocess.run([adb, "-s", args.serial, "push", str(prefs_path), remote_tmp_prefs], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'cp {remote_tmp_prefs} shared_prefs/{package}_preferences.xml && chmod 660 shared_prefs/{package}_preferences.xml'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_prefs)

            fluxc_prefs = Path(tmpdir) / "fluxc_prefs.xml"
            fluxc_prefs.write_text(
                '<?xml version=\'1.0\' encoding=\'utf-8\' standalone=\'yes\' ?>\n'
                '<map>\n'
                '    <string name="ACCOUNT_TOKEN_PREF_KEY">ltb-bench-wpcom-token</string>\n'
                '</map>\n',
                encoding="utf-8",
            )
            remote_tmp_fprefs = f"/data/local/tmp/jp-fprefs-{os.getpid()}.xml"
            subprocess.run([adb, "-s", args.serial, "push", str(fluxc_prefs), remote_tmp_fprefs], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'cp {remote_tmp_fprefs} shared_prefs/{package}_fluxc-preferences.xml && chmod 660 shared_prefs/{package}_fluxc-preferences.xml'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_fprefs)

    def wait_my_site() -> ET.Element:
        deadline = time.monotonic() + 75
        while time.monotonic() < deadline:
            t = dump(None)
            if matches(t, f"{package}:id/switch_site") or by_text(t, "Primary Bench Blog"):
                return t
            if dismiss_overlays(t):
                continue
            time.sleep(1.0)
        raise AssertionError("Timed out waiting for Jetpack My Site")

    server = start_wp_rest_loopback(args.port)
    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            command("install", "-r", "-d", "-t", str(apk), timeout=240)
            command("reverse", f"tcp:{args.port}", f"tcp:{args.port}")
            launch_comp = f"{package}/org.wordpress.android.ui.WPLaunchActivity"
            command("shell", "am", "start", "-W", "-n", launch_comp)
            time.sleep(4.5)
            command("shell", "am", "force-stop", package)
            seed_fluxc_and_prefs()

            if args.task == "02_unified_support":
                soft("shell", "svc", "wifi", "disable")
                soft("shell", "svc", "data", "disable")
                command("shell", "logcat", "-c")
                command("shell", "am", "start", "-W", "-n", launch_comp)
                ms = wait_my_site()
                (out / "my-site.xml").write_text(ET.tostring(ms, encoding="unicode"), encoding="utf8")

                avatar_hits = matches(ms, f"{package}:id/nav_me") or by_text(ms, "Me")
                if not avatar_hits:
                    avatar_hits = matches(ms, f"{package}:id/avatar_account_settings")
                assert avatar_hits, f"Could not locate Me tab entry in {all_texts(ms)}"
                tap_node(avatar_hits[0], "open-me")
                time.sleep(1.2)
                me_tree = dump("me-screen")
                help_hits = matches(me_tree, f"{package}:id/row_support") or by_text(me_tree, "Help & support")
                if not help_hits:
                    help_hits = [n for n in me_tree.iter("node") if "help" in (n.get("text") or "").lower()]
                assert help_hits, f"Help & support missing on Me screen: {all_texts(me_tree)}"
                tap_node(help_hits[0], "open-support")
                time.sleep(1.5)
                sup_tree = dump(f"android-{args.role}-support")
                capture(f"android-{args.role}-support")
                top = command("shell", "dumpsys", "activity", "top")
                (out / f"dumpsys-{args.role}-top.txt").write_text(top, encoding="utf8")
                observed = all_texts(sup_tree)
                assert "SupportActivity" in top, f"Expected SupportActivity on top: {observed}"

                if args.role == "base":
                    assert "Ask the Bots" in observed and "Ask the Happiness Engineers" in observed, (
                        f"Expected legacy dual support options in 26.8: {observed}"
                    )
                    assert "Get help" not in observed, f"Get help must be absent in 26.8: {observed}"
                    report["checks"] = {
                        "supportActivityReached": True,
                        "askBotsAndHePresent": True,
                        "unifiedGetHelpAbsent": True,
                        "observedTexts": observed[:30],
                    }
                else:
                    assert "Get help" in observed, f"Expected unified Get help in 26.9: {observed}"
                    assert "Ask the Bots" not in observed and "Ask the Happiness Engineers" not in observed, (
                        f"Legacy separate options must be absent in 26.9: {observed}"
                    )
                    tap_node(by_text(sup_tree, "Get help")[0], "open-unified-support")
                    time.sleep(1.5)
                    uni_tree = dump("android-final-unified-support")
                    capture("android-final-unified-support")
                    top2 = command("shell", "dumpsys", "activity", "top")
                    (out / "dumpsys-final-unified-top.txt").write_text(top2, encoding="utf8")
                    assert "UnifiedSupportActivity" in top2, "Expected UnifiedSupportActivity after Get help tap"
                    report["checks"] = {
                        "supportActivityReached": True,
                        "unifiedGetHelpPresent": True,
                        "legacySplitOptionsAbsent": True,
                        "unifiedSupportActivityOpened": True,
                        "observedTexts": all_texts(uni_tree)[:30],
                    }

            elif args.task == "01_pages_list":
                if args.role == "final":
                    command("shell", "logcat", "-c")
                    uri = f"jetpack://app-pass-authorize?site_url=http://127.0.0.1:{args.port}&user_login=MigrationAdmin&password=bench-app-pass"
                    command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", uri)
                    time.sleep(5.0)
                    ap_logs = soft("logcat", "-d", "-s", "WordPress-API:V", "WordPress-MAIN:V", "WordPress-DB:V", "WordPress:V")
                    ap_lines = [l for l in ap_logs.splitlines() if "A_P" in l or "wp-json" in l or "apiDiscovery" in l]
                    print("AP_LOGCAT:", ap_lines[:20], flush=True)
                    (out / "ap-logcat.txt").write_text("\n".join(ap_lines) + "\n", encoding="utf8")
                    # Wait for auto-redirect back to WPMainActivity / My Site
                    ms = wait_my_site()
                else:
                    command("shell", "am", "start", "-W", "-n", launch_comp)
                    ms = wait_my_site()

                (out / "my-site.xml").write_text(ET.tostring(ms, encoding="unicode"), encoding="utf8")
                pages_hits = by_text(ms, "Pages")
                if not pages_hits:
                    more_hits = by_text(ms, "More") or by_text(ms, "Menu") or matches(ms, f"{package}:id/nav_more")
                    if more_hits:
                        tap_node(more_hits[0], "open-more-menu")
                        time.sleep(1.2)
                        ms = dump("my-site-menu")
                        pages_hits = by_text(ms, "Pages")
                assert pages_hits, f"Pages entry not found: {all_texts(ms)}"
                tap_node(pages_hits[0], "open-pages")
                time.sleep(2.0)
                pages_tree = dump(f"android-{args.role}-pages")
                capture(f"android-{args.role}-pages")
                top = command("shell", "dumpsys", "activity", "top")
                (out / f"dumpsys-{args.role}-top.txt").write_text(top, encoding="utf8")
                observed = all_texts(pages_tree)

                if args.role == "base":
                    assert "PagesActivity" in top and "PagesRsListActivity" not in top, (
                        f"Expected legacy PagesActivity in 26.8: {observed}"
                    )
                    report["checks"] = {
                        "legacyPagesActivity": True,
                        "pagesRsListAbsent": True,
                        "observedTexts": observed[:30],
                    }
                else:
                    assert "PagesRsListActivity" in top, f"Expected PagesRsListActivity in 26.9; observed={observed}"
                    assert "Published" in observed and "Drafts" in observed, (
                        f"Expected modern pages tabs in PagesRsListActivity: {observed}"
                    )
                    report["checks"] = {
                        "pagesRsListActivityOpened": True,
                        "modernTabsPresent": True,
                        "observedTexts": observed[:30],
                    }

            report["passed"] = True
        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                (out / "crash-logcat.txt").write_text(
                    soft("logcat", "-d", "-s", "AndroidRuntime:E", "WordPress:E", "*:F"),
                    encoding="utf8",
                )
                dump("failure")
                capture("failure")
            except Exception:
                pass
            raise
        finally:
            soft("shell", "svc", "wifi", "enable")
            soft("shell", "svc", "data", "enable")
            soft("reverse", "--remove", f"tcp:{args.port}")
            server.shutdown()
            server.server_close()
            soft("shell", "am", "force-stop", package)
            soft("uninstall", package)
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"task": args.task, "role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
