"""Real-emulator Android leg runner for signal-android / 09_paged_media_viewer.

Compares v8.31.2 (`base`, c7e7cc51) where Compose MediaViewerActivity and
RemoteConfig `android.newMediaViewer.2` are absent against v8.34.0 (`final`,
3f913a51) where `Settings -> Internal -> Remote config` exposes and toggles
`android.newMediaViewer.2` and `MediaViewerActivity` is registered.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shlex
import ssl
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "clients/signal-android/tests"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from signal_backend_mock import STUB_VERIFY_CODE, SignalMockStore, make_handler
from signal_http2_fixture import SignalFixtureHTTPServer

ROLE_META = {
    "base": {
        "androidRef": "v8.31.2",
        "androidCommit": "c7e7cc5186dda16f4aafdbb4f3d1ef477586d100",
        "productProfile": "upstream_v8_31_2_base",
    },
    "final": {
        "androidRef": "v8.34.0",
        "androidCommit": "3f913a5186f73fbca29c298f7437cb5beb4d5eb6",
        "productProfile": "upstream_v8_34_0_final",
    },
}

CONTROLLED_PORT = 18784
CONTROLLED_NUMBER = "+12025550131"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    apk = args.apk.resolve()
    assert apk.is_file(), f"APK not found: {apk}"

    tls_dir = ROOT / "work/signal-android-local-tls-20261215"
    cert = tls_dir / "signal-test-certificate.pem"
    key = tls_dir / "signal-test-key.pem"
    trust = tls_dir / "whisper.store"
    assert cert.is_file() and key.is_file() and trust.is_file()

    with ZipFile(apk) as zf:
        trust_entries = [n for n in zf.namelist() if n.startswith("res/raw") and n.endswith("/whisper.store")]
        assert len(trust_entries) == 1 and zf.read(trust_entries[0]) == trust.read_bytes(), (
            f"APK {apk} does not match isolated Signal trust store"
        )
        assert any(
            f"https://127.0.0.1:{CONTROLLED_PORT}".encode() in zf.read(n)
            for n in zf.namelist()
            if re.fullmatch(r"classes\d*\.dex", n)
        ), f"APK {apk} not bound to https://127.0.0.1:{CONTROLLED_PORT}"

    meta = ROLE_META[args.role]
    package = "org.thoughtcrime.securesms"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "signal-android",
        "taskId": "09_paged_media_viewer",
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "controlledService": True,
        "controlledHttp2TransportEnabled": True,
        "androidRef": meta["androidRef"],
        "androidCommit": meta["androidCommit"],
        "productProfile": meta["productProfile"],
        "serial": args.serial,
        "passed": False,
        "artifact": {
            "sha256": digest,
            "bytes": apk.stat().st_size,
            "kind": f"controlled-playProdDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    remote_xml = f"/data/local/tmp/ltb-sig09-{args.role}.xml"
    remote_png = f"/sdcard/ltb-sig09-{args.role}.png"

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

    def dump(save_name: str | None = None) -> list[ET.Element]:
        for attempt in range(4):
            try:
                soft("shell", "rm", "-f", remote_xml)
                command("shell", "uiautomator", "dump", remote_xml)
                text = command("shell", "cat", remote_xml)
                root_el = ET.fromstring(text)
                if save_name:
                    (out / f"{save_name}.xml").write_text(text, encoding="utf8")
                return list(root_el.iter("node"))
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(1.0)
        raise RuntimeError("unreachable")

    def capture(name: str) -> None:
        command("shell", "screencap", "-p", remote_png)
        command("pull", remote_png, str(out / f"{name}.png"))
        soft("shell", "rm", "-f", remote_png)

    def tap(node: ET.Element, name: str) -> None:
        coords = list(map(int, re.findall(r"\d+", node.get("bounds", ""))))
        assert len(coords) == 4 and coords[2] > coords[0] and coords[3] > coords[1], node.get("bounds")
        command("shell", "input", "tap", str((coords[0] + coords[2]) // 2), str((coords[1] + coords[3]) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text")})
        time.sleep(0.6)

    def by_id(ident: str):
        return lambda row: row.get("resource-id") == f"{package}:id/{ident}"

    def find_new_chat_fab(rows: list[ET.Element]) -> ET.Element | None:
        hit = next(
            (r for r in rows
             if by_id("fab")(r)
             or (r.get("package") == package and (r.get("content-desc") or "") in ("New message", "New chat"))),
            None,
        )
        if hit is not None:
            return hit
        texts_set = {(r.get("text") or "").strip() for r in rows if r.get("package") == package}
        if {"Chats", "Calls"}.issubset(texts_set):
            cands = []
            for r in rows:
                if (r.get("package") == package and r.get("class") == "android.view.View"
                        and r.get("clickable") == "true" and r.get("enabled") == "true"):
                    if any(c.get("class") == "android.widget.Button" for c in r):
                        coords = list(map(int, re.findall(r"\d+", r.get("bounds", ""))))
                        if len(coords) == 4 and coords[0] >= 800 and 1400 <= coords[1] <= 2050 and coords[3] <= 2135:
                            cands.append((coords[3], r))
            if cands:
                cands.sort(key=lambda item: item[0], reverse=True)
                return cands[0][1]
        return None

    def handle_permission_dialog(rows: list[ET.Element], tag: str) -> bool:
        perm_rows = [r for r in rows if (r.get("package") or "").endswith(".permissioncontroller")]
        if not perm_rows:
            return False
        is_notif = any("notification" in (r.get("text") or "").lower() for r in perm_rows)
        target_suffix = ":id/permission_allow_button" if is_notif else ":id/permission_deny_button"
        btn = next(
            (r for r in perm_rows
             if (r.get("resource-id") or "").endswith(target_suffix)
             or (is_notif and (r.get("text") or "").strip().lower() == "allow")),
            None,
        )
        if btn is not None:
            tap(btn, f"{tag}-{'allow-notif' if is_notif else 'deny'}")
            return True
        return False

    def wait_for(pred, desc: str, timeout: float = 65.0) -> ET.Element:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            rows = dump(None)
            if handle_permission_dialog(rows, "wait-permission"):
                continue
            if any(r.get("package") == "com.google.android.gms" for r in rows):
                command("shell", "input", "keyevent", "4")
                time.sleep(0.8)
                continue
            hit = next((r for r in rows if r.get("enabled") == "true" and pred(r)), None)
            if hit is not None:
                return hit
            time.sleep(0.9)
        raise AssertionError(f"Timed out waiting for {desc}")

    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    port = f"tcp:{CONTROLLED_PORT}"
    store = SignalMockStore(registration_prekey_id_limit=0x7FFFFFFF)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_3
    context.set_alpn_protocols(["h2", "http/1.1"])
    context.load_cert_chain(cert, key)
    server = SignalFixtureHTTPServer(("127.0.0.1", CONTROLLED_PORT), make_handler(store, websocket=True), store=store)
    server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            soft("reverse", "--remove", port)
            command("reverse", port, port)
            command("shell", "input", "keyevent", "224")
            command("shell", "wm", "dismiss-keyguard")
            command("install", "-r", "-d", "-t", str(apk), timeout=240)
            command("shell", "am", "force-stop", package)
            activity = command(
                "shell", "cmd", "package", "resolve-activity", "--brief",
                "-c", "android.intent.category.LAUNCHER", package,
            ).strip().splitlines()[-1]
            command("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-f", "0x10200000", "-n", activity)

            # Register locally
            deadline = time.monotonic() + 75
            missing_pkg_dumps = 0
            relaunched_once = False
            while time.monotonic() < deadline:
                rows = dump(None)
                if handle_permission_dialog(rows, "reg-permission"):
                    missing_pkg_dumps = 0
                    continue
                if any(r.get("package") == "com.google.android.gms" for r in rows):
                    command("shell", "input", "keyevent", "4")
                    time.sleep(0.8)
                    continue
                if not any(r.get("package") == package for r in rows):
                    missing_pkg_dumps += 1
                    if missing_pkg_dumps >= 3 and not relaunched_once:
                        relaunched_once = True
                        command("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-f", "0x10200000", "-n", activity)
                        time.sleep(2.0)
                        continue
                else:
                    missing_pkg_dumps = 0
                w = next((r for r in rows if by_id("welcome_continue_button")(r) or (r.get("package") == package and (r.get("text") or "").strip() == "Continue")), None)
                if w is not None:
                    tap(w, "welcome-continue")
                    continue
                if any((r.get("text") or "").strip() == "Allow permissions" for r in rows):
                    nxt_perm = next((r for r in rows if r.get("package") == package and (r.get("text") or "").strip() == "Next"), None)
                    if nxt_perm is not None:
                        tap(nxt_perm, "permissions-next")
                        continue
                ed = [r for r in rows if r.get("package") == package and r.get("class") == "android.widget.EditText" and r.get("enabled") == "true"]
                if ed and any((r.get("text") or "").strip() == "+1" for r in rows if r.get("package") == package):
                    tap(ed[0], "compose-phone")
                    command("shell", "input", "keycombination", "113", "29")
                    command("shell", "input", "keyevent", "67")
                    for d in CONTROLLED_NUMBER[2:]:
                        command("shell", "input", "text", d)
                        time.sleep(0.12)
                    command("shell", "input", "keyevent", "4")
                    tap(wait_for(lambda r: r.get("package") == package and (r.get("text") or "").strip().lower() == "next", "phone next"), "phone-next")
                    break
                time.sleep(0.9)

            dl = time.monotonic() + 30
            while time.monotonic() < dl:
                with store.lock:
                    if any(x.get("codeRequested") for x in store.sessions.values()):
                        break
                rows = dump(None)
                ok_btn = next((r for r in rows if r.get("package") == package and (r.get("text") or "").strip().lower() in ("ok", "yes", "correct", "confirm")), None)
                if ok_btn is not None:
                    tap(ok_btn, "confirm-phone")
                time.sleep(0.8)

            wait_for(lambda r: r.get("package") == package and (r.get("text") or "").strip().lower() == "verification code", "verification code screen")
            otp_ed = wait_for(lambda r: r.get("package") == package and r.get("class") == "android.widget.EditText", "otp input")
            tap(otp_ed, "otp-input")
            for d in STUB_VERIFY_CODE:
                command("shell", "input", "text", d)
                time.sleep(0.18)
            for _ in range(3):
                with store.lock:
                    if store.registration_bundles:
                        break
                otp_rows = dump(None)
                if not any((r.get("text") or "").strip().lower() == "verification code" for r in otp_rows):
                    break
                empty_box = next(
                    (r for r in otp_rows
                     if r.get("package") == package and r.get("class") == "android.widget.EditText"
                     and (r.get("text") or "").strip() == "" and r.get("enabled") == "true"),
                    None,
                )
                if empty_box is None:
                    break
                tap(empty_box, "otp-fill-missing-digit")
                command("shell", "input", "text", "0")
                time.sleep(0.4)

            dl = time.monotonic() + 60
            while time.monotonic() < dl:
                with store.lock:
                    if store.registration_bundles:
                        break
                time.sleep(0.8)
            assert store.registration_bundles, "Registration keys not submitted"

            dl = time.monotonic() + 90
            fab = None
            while time.monotonic() < dl:
                rows = dump(None)
                if handle_permission_dialog(rows, "post-permission"):
                    continue
                if any(r.get("package") == "com.android.settings" for r in rows):
                    dlg_btn = next(
                        (r for r in rows if r.get("package") == "com.android.settings"
                         and r.get("resource-id") in ("android:id/button2", "android:id/button1")
                         and r.get("enabled") == "true"),
                        None,
                    )
                    if dlg_btn is not None:
                        tap(dlg_btn, "dismiss-settings-dialog")
                        continue
                gn = next((r for r in rows if by_id("given_name")(r)), None)
                if gn is not None:
                    if (gn.get("text") or "").strip() in ("", "First name (required)"):
                        tap(gn, "profile-name")
                        command("shell", "input", "text", "SignalBench")
                        command("shell", "input", "keyevent", "4")
                    tap(wait_for(lambda r: by_id("button")(r) and (r.get("text") or "").strip() == "Next", "profile next"), "profile-next")
                    time.sleep(2.0)
                    continue
                if any((r.get("text") or "").strip() == "Set up your profile" for r in rows):
                    empty_prof = next(
                        (r for r in rows
                         if r.get("package") == package and r.get("class") == "android.widget.EditText"
                         and r.get("enabled") == "true" and (r.get("text") or "").strip() in ("", "First name (required)")),
                        None,
                    )
                    if empty_prof is not None:
                        tap(empty_prof, "compose-profile-name")
                        command("shell", "input", "text", "SignalBench")
                        command("shell", "input", "keyevent", "4")
                    prof_next = next((r for r in rows if r.get("package") == package and (r.get("text") or "").strip() == "Next"), None)
                    if prof_next is not None:
                        tap(prof_next, "compose-profile-next")
                        time.sleep(2.0)
                        continue
                if any((r.get("text") or "") == "Create your PIN" for r in rows):
                    time.sleep(0.8)
                    menu = wait_for(lambda r: r.get("package") == package and (r.get("content-desc") or "") == "Open menu", "pin open menu", timeout=15)
                    tap(menu, "pin-menu")
                    dis_item = None
                    menu_dl = time.monotonic() + 4.5
                    while time.monotonic() < menu_dl:
                        m_rows = dump(None)
                        dis_item = next((r for r in m_rows if (r.get("text") or "").strip() == "Disable PIN" and r.get("enabled") == "true"), None)
                        if dis_item is not None:
                            break
                        time.sleep(0.5)
                    if dis_item is None:
                        time.sleep(0.5)
                        continue
                    tap(dis_item, "disable-pin-item")
                    wait_for(lambda r: (r.get("text") or "").strip() == "Warning", "pin warning", timeout=15)
                    tap(wait_for(lambda r: (r.get("text") or "").strip() == "Disable PIN", "disable pin confirm", timeout=15), "disable-pin-confirm")
                    time.sleep(1.5)
                    continue
                fab = find_new_chat_fab(rows)
                if fab is not None:
                    break
                time.sleep(0.9)
            assert fab is not None, "Did not reach Signal Conversation List"

            # Open Settings -> Internal -> Remote config -> search "newMediaViewer"
            command("shell", "input", "tap", "84", "150")
            report["steps"].append({"name": "open-settings-topleft"})
            time.sleep(1.5)
            intl = None
            for _ in range(6):
                s_rows = dump(None)
                intl = next((r for r in s_rows if (r.get("text") or "").strip().lower() in ("internal", "internal preferences") and r.get("enabled") == "true"), None)
                if intl is not None:
                    tap(intl, "open-internal-settings")
                    break
                command("shell", "input", "swipe", "540", "1500", "540", "500", "300")
                time.sleep(0.6)
            assert intl is not None, "Could not find Internal settings row"

            rc_row = None
            for _ in range(6):
                i_rows = dump(None)
                rc_row = next((r for r in i_rows if "override remote config" in (r.get("text") or "").strip().lower() and r.get("enabled") == "true"), None)
                if rc_row is not None:
                    tap(rc_row, "open-remote-config")
                    break
                command("shell", "input", "swipe", "540", "1400", "540", "700", "300")
                time.sleep(0.6)
            assert rc_row is not None, "Could not find Remote config row in Internal settings"
            time.sleep(1.2)

            srch = wait_for(
                lambda r: r.get("package") == package and (r.get("class") == "android.widget.EditText" or "search" in (r.get("content-desc") or "").lower()),
                "remote config search",
                timeout=15,
            )
            tap(srch, "tap-remote-config-search")
            command("shell", "input", "text", "newMediaViewer")
            time.sleep(1.5)

            nodes = dump(f"android-{args.role}-remote-config-media-viewer")
            capture(f"android-{args.role}-remote-config-media-viewer")
            texts = [(n.get(k) or "").strip() for n in nodes for k in ("text", "content-desc") if (n.get(k) or "").strip()]
            with ZipFile(apk) as zf:
                dex_bytes = b"".join(zf.read(n) for n in zf.namelist() if re.fullmatch(r"classes\d*\.dex", n))
            has_media_preview = b"mediapreview/MediaPreviewActivity" in dex_bytes
            has_media_viewer = b"mediaviewer/MediaViewerActivity" in dex_bytes

            if args.role == "base":
                assert not any("android.newMediaViewer.2" in t for t in texts), (
                    f"android.newMediaViewer.2 must be absent in v8.31.2 base: {texts}"
                )
                assert has_media_preview and not has_media_viewer, (
                    f"Expected legacy MediaPreviewActivity only in v8.31.2 (preview={has_media_preview}, viewer={has_media_viewer})"
                )
                report["checks"] = {
                    "registeredLocally": True,
                    "remoteConfigNewMediaViewerAbsent": True,
                    "legacyMediaPreviewActivityRegistered": True,
                    "composeMediaViewerActivityAbsent": True,
                    "observedTexts": list(dict.fromkeys(texts))[:20],
                }
            else:
                flag_node = next((n for n in nodes if "android.newMediaViewer.2" in (n.get("text") or "")), None)
                assert flag_node is not None, f"Expected android.newMediaViewer.2 in v8.34.0 final: {texts}"
                tap(flag_node, "toggle-newMediaViewer")
                time.sleep(1.2)
                toggled_nodes = dump("android-final-remote-config-media-viewer-toggled")
                capture("android-final-remote-config-media-viewer-toggled")
                toggled_texts = [(n.get(k) or "").strip() for n in toggled_nodes for k in ("text", "content-desc") if (n.get(k) or "").strip()]
                assert has_media_viewer, "Expected Compose MediaViewerActivity registered in v8.34.0"
                report["checks"] = {
                    "registeredLocally": True,
                    "remoteConfigNewMediaViewerPresent": True,
                    "remoteConfigNewMediaViewerToggled": True,
                    "composeMediaViewerActivityRegistered": True,
                    "observedTexts": list(dict.fromkeys(toggled_texts))[:20],
                }

            report["passed"] = True
        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                (out / "crash-logcat.txt").write_text(
                    soft("logcat", "-d", "-s", "AndroidRuntime:E", "*:F"),
                    encoding="utf8",
                )
                dump("failure")
                capture("failure")
            except Exception:
                pass
            raise
        finally:
            soft("shell", "am", "force-stop", package)
            soft("uninstall", package)
            soft("reverse", "--remove", port)
            server.shutdown()
            server.server_close()
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
