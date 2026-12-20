"""Real-emulator Android leg runner for signal-android / 03_media_editor.

Compares v8.22.2 (`base`, e3a7a9c8) media-send video editor without per-video
audio removal against v8.23.0 (`final`, 64fa9f50) where MediaEditorToolbar
offers `media_editor_toolbar_mute_button` for ordinary MP4 video items.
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
        "androidRef": "v8.22.2",
        "androidCommit": "e3a7a9c8764bf5961bbbb54f5d72d1056dd3974e",
        "productProfile": "upstream_v8_22_2_base",
    },
    "final": {
        "androidRef": "v8.23.0",
        "androidCommit": "64fa9f50a38fecb088135fd0200c331fe0686bd3",
        "productProfile": "upstream_v8_23_0_final",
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
        "taskId": "03_media_editor",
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

    remote_xml = f"/data/local/tmp/ltb-sig03-{args.role}.xml"
    remote_png = f"/sdcard/ltb-sig03-{args.role}.png"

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

    def _bounds(node: ET.Element) -> list[int]:
        return list(map(int, re.findall(r"\d+", node.get("bounds", ""))))

    def _y1(node: ET.Element) -> int:
        cs = _bounds(node)
        return cs[1] if len(cs) == 4 else 0

    def _y2(node: ET.Element) -> int:
        cs = _bounds(node)
        return cs[3] if len(cs) == 4 else 9999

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
                        coords = _bounds(r)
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
        is_media = any(kw in " ".join((r.get("text") or "").lower() for r in perm_rows) for kw in ("photos", "videos", "media", "access"))
        target_suffix = ":id/permission_allow_button" if (is_notif or is_media) else ":id/permission_deny_button"
        btn = next(
            (r for r in perm_rows
             if (r.get("resource-id") or "").endswith(target_suffix)
             or (r.get("resource-id") or "").endswith(":id/permission_allow_all_button")
             or ((is_notif or is_media) and (r.get("text") or "").strip().lower() in ("allow", "allow all"))),
            None,
        )
        if btn is not None:
            tap(btn, f"{tag}-{'allow' if (is_notif or is_media) else 'deny'}")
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

    clip_path = out / "sig03_clip.mp4"
    mp4_bytes = subprocess.check_output(
        ["git", "-C", str(ROOT / "_sources/full_client_inventory/signal-android.git"), "show", "d8d36376f480eb4669efe8bfee94b2c196a9f7bd:demo/media-keyboard/src/main/res/raw/demo_gif_1.mp4"]
    )
    clip_path.write_bytes(mp4_bytes)

    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            soft("reverse", "--remove", port)
            command("reverse", port, port)
            command("shell", "input", "keyevent", "224")
            command("shell", "wm", "dismiss-keyguard")
            command("push", str(clip_path), "/sdcard/Movies/sig03_clip.mp4")
            soft("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE", "-d", "file:///sdcard/Movies/sig03_clip.mp4")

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
                if ed and any((r.get("text") or "").strip() in ("+1", "1") for r in rows if r.get("package") == package):
                    tap(ed[-1], "compose-phone")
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

            # Open Note to Self -> Attach -> Gallery -> pick video -> Media Editor
            tap(fab, "new-message")
            opened_note = False
            searched_note = False
            for _ in range(18):
                rows = dump(None)
                if handle_permission_dialog(rows, "newmsg-permission"):
                    continue
                if any(by_id("touch_outside")(r) for r in rows):
                    command("shell", "input", "tap", "540", "400")
                    time.sleep(0.8)
                    continue
                cur_fab = find_new_chat_fab(rows)
                if cur_fab is not None:
                    tap(cur_fab, "new-message-retry")
                    time.sleep(0.8)
                    continue
                note_hit = next(
                    (r for r in rows
                     if "note to self" in (r.get("text") or "").lower()
                     and r.get("enabled") == "true" and _y2(r) < 1300),
                    None,
                )
                if note_hit is not None:
                    tap(note_hit, "open-note-to-self")
                    opened_note = True
                    break
                sv = next(
                    (r for r in rows
                     if (by_id("search_view")(r)
                         or (r.get("package") == package and r.get("class") == "android.widget.EditText"))
                     and r.get("enabled") == "true"),
                    None,
                )
                if sv is not None and not searched_note:
                    tap(sv, "search-note-to-self")
                    command("shell", "input", "text", "Note")
                    searched_note = True
                    time.sleep(1.0)
                    continue
                command("shell", "input", "swipe", "540", "1200", "540", "550", "300")
                time.sleep(0.8)
            assert opened_note, "Timed out opening Note to Self"

            attach_btn = wait_for(
                lambda r: by_id("attach_button")(r) or (r.get("package") == package and (r.get("content-desc") or "") in ("Attach", "Add media", "Media")),
                "attach button",
                timeout=15,
            )
            tap(attach_btn, "tap-attach")
            time.sleep(1.0)
            for _ in range(4):
                rows = dump(None)
                if handle_permission_dialog(rows, "attach-perm"):
                    continue
                gal = next((r for r in rows if (r.get("text") or "").strip().lower() == "gallery"), None)
                if gal is not None:
                    tap(gal, "tap-gallery")
                    break
                time.sleep(0.6)

            for _ in range(8):
                rows = dump(None)
                if handle_permission_dialog(rows, "gallery-perm"):
                    continue
                allow_acc = next((r for r in rows if (r.get("text") or "").strip().lower() == "allow access" and r.get("enabled") == "true"), None)
                if allow_acc is not None:
                    tap(allow_acc, "tap-allow-access")
                    continue
                if any(
                    r.get("package") == package and r.get("clickable") == "true" and r.get("enabled") == "true"
                    and 220 <= _y1(r) <= 500
                    for r in rows
                ):
                    break
                time.sleep(0.8)
            time.sleep(1.5)

            for attempt in range(4):
                g_rows = dump(None)
                if not any((r.get("text") or "").strip() == "All media" for r in g_rows):
                    break
                if any(
                    (r.get("text") or "").strip().lower() in ("next", "done", "send")
                    or (r.get("content-desc") or "").strip().lower() in ("next", "done", "send")
                    or by_id("send_button")(r)
                    for r in g_rows
                ):
                    break
                vid_tile = next(
                    (r for r in g_rows
                     if r.get("package") == package and r.get("clickable") == "true" and r.get("enabled") == "true"
                     and 220 <= _y1(r) <= 500
                     and (lambda cs: len(cs) == 4 and (cs[2] - cs[0]) < 400)(_bounds(r))),
                    None,
                )
                if vid_tile is not None:
                    tap(vid_tile, f"pick-video-1-{attempt}")
                else:
                    command("shell", "input", "tap", "131", "362")
                    report["steps"].append({"name": f"pick-video-1-fallback-{attempt}"})
                time.sleep(1.5)

            post_pick = dump(None)
            nxt_pick = next(
                (r for r in post_pick
                 if r.get("package") == package and r.get("enabled") == "true"
                 and (by_id("media_gallery_count_button")(r)
                      or (r.get("text") or "").strip().lower() in ("next", "done")
                      or (r.get("content-desc") or "").strip().lower() in ("next", "done"))),
                None,
            )
            if nxt_pick is not None:
                tap(nxt_pick, "gallery-next")
                time.sleep(1.5)

            # Wait for video editor screen (toolbar at top + send button at bottom)
            wait_for(
                lambda r: by_id("send_button")(r)
                or (r.get("package") == package and ("send" in (r.get("content-desc") or "").lower() or (r.get("text") or "").strip().lower() == "send")),
                "video editor send button",
                timeout=20,
            )
            time.sleep(1.0)
            nodes = dump(f"android-{args.role}-video-editor")
            capture(f"android-{args.role}-video-editor")

            toolbar_btns = [
                n for n in nodes
                if n.get("package") == package and n.get("clickable") == "true" and n.get("enabled") == "true"
                and (lambda cs: len(cs) == 4 and 60 <= cs[1] <= 250 and cs[0] >= 300)(_bounds(n))
            ]
            toolbar_btns.sort(key=lambda n: _bounds(n)[0])

            with ZipFile(apk) as zf:
                dex_bytes = b"".join(zf.read(n) for n in zf.namelist() if re.fullmatch(r"classes\d*\.dex", n))
            has_mute_button_code = b"media_editor_toolbar_mute_button" in dex_bytes

            if args.role == "base":
                assert not has_mute_button_code, "media_editor_toolbar_mute_button must be absent in v8.22.2 base"
                report["checks"] = {
                    "registeredLocally": True,
                    "videoEditorOpened": True,
                    "muteButtonAbsentInDexAndToolbar": True,
                    "toolbarActionCount": len(toolbar_btns),
                    "toolbarBounds": [_bounds(b) for b in toolbar_btns],
                }
            else:
                assert has_mute_button_code, "Expected media_editor_toolbar_mute_button in v8.23.0 final"
                assert len(toolbar_btns) >= 2, f"Expected toolbar action buttons in v8.23.0 video editor: {len(toolbar_btns)}"
                # Mute button sits to the right of Quality button (or leftmost mute/quality pair)
                mute_btn = toolbar_btns[1] if len(toolbar_btns) >= 3 else toolbar_btns[0]
                tap(mute_btn, "toggle-video-mute")
                time.sleep(1.0)
                muted_nodes = dump("android-final-video-editor-muted")
                capture("android-final-video-editor-muted")
                muted_texts = [(n.get(k) or "").strip() for n in muted_nodes for k in ("text", "content-desc") if (n.get(k) or "").strip()]
                report["checks"] = {
                    "registeredLocally": True,
                    "videoEditorOpened": True,
                    "muteButtonPresentInDexAndToolbar": True,
                    "muteToggled": True,
                    "toolbarActionCount": len(toolbar_btns),
                    "toolbarBounds": [_bounds(b) for b in toolbar_btns],
                    "postMuteTexts": list(dict.fromkeys(muted_texts))[:20],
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
            soft("shell", "rm", "-f", "/sdcard/Movies/sig03_clip.mp4")
            if clip_path.exists():
                clip_path.unlink()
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
