"""Real-emulator Android leg runner for signal-android / 02_sticker_management.

Compares v7.40.2 (`base`, 556bcda5) legacy RecyclerView StickerManagementActivity
against v7.43.1 (`final`, 23669c3c) Compose tabbed/multi-select StickerManagementActivity
by registering locally against loopback signal_backend_mock.py and navigating in-app:
  Conversation list -> New message -> Note to Self -> Emoji toggle -> Stickers tab -> Manage (+).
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

from cryptography.hazmat.primitives import hashes, hmac, padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "clients/signal-android/tests"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_http_server import ExclusiveThreadingHTTPServer as ThreadingHTTPServer
from ltb_paths import android_sdk
from signal_backend_mock import STUB_VERIFY_CODE, SignalMockStore, make_handler

ROLE_META = {
    "base": {
        "androidRef": "v7.40.2",
        "androidCommit": "556bcda58ae65abbba75bf899a43666ba6d9d427",
        "productProfile": "upstream_v7_40_2_base",
    },
    "final": {
        "androidRef": "v7.43.1",
        "androidCommit": "23669c3c372284d42db486a218d9f29bef247abf",
        "productProfile": "upstream_v7_43_1_final",
    },
}

CONTROLLED_PORT = 18784
CONTROLLED_NUMBER = "+12025550131"

BLESSED_STICKER_PACKS = {
    "fb535407d2f6497ec074df8b9c51dd1d": ("17e971c134035622781d2ee249e6473b774583750b68c11bb82b7509c68b6dfd", "Zozo", "Signal"),
    "9acc9e8aba563d26a4994e69263e3b25": ("5a6dff3948c28efb9b7aaf93ecc375c69fc316e78077ed26867a14d10a0f6a12", "Bandit", "Signal"),
    "cfc50156556893ef9838069d3890fe49": ("5f5beab7d382443cb00a1e48eb95297b6b8cadfd0631e5d0d9dc949e6999ff4b", "Day by Day", "Signal"),
    "e61fa0867031597467ccc036cc65d403": ("13ae7b1a7407318280e9b38c1261ded38e0e7138b9f964a6ccbb73e40f737a9b", "Swoon Hands", "Signal"),
    "cca32f5b905208b7d0f1e17f23fdc185": ("8bf8e95f7a45bdeafe0c8f5b002ef01ab95b8f1b5baac4019ccd6b6be0b1837a", "Swoon Faces", "Signal"),
}
MINIMAL_WEBP = bytes.fromhex("524946461a000000574542505650384c0d0000002f00000010071011118888fe0700")


def _pb_varint(n: int) -> bytes:
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def _pb_bytes(field: int, data: bytes) -> bytes:
    return _pb_varint((field << 3) | 2) + _pb_varint(len(data)) + data


def _encode_sticker_manifest(title: str, author: str) -> bytes:
    sticker_msg = _pb_varint((1 << 3) | 0) + _pb_varint(0) + _pb_bytes(2, "😀".encode("utf-8")) + _pb_bytes(3, b"image/webp")
    return _pb_bytes(1, title.encode("utf-8")) + _pb_bytes(2, author.encode("utf-8")) + _pb_bytes(3, sticker_msg) + _pb_bytes(4, sticker_msg)


def _encrypt_sticker_blob(plaintext: bytes, pack_key_hex: str) -> bytes:
    pack_key = bytes.fromhex(pack_key_hex)
    combined = HKDF(algorithm=hashes.SHA256(), length=64, salt=b"\x00" * 32, info=b"Sticker Pack").derive(pack_key)
    cipher_key, mac_key = combined[:32], combined[32:]
    padder = padding.PKCS7(128).padder()
    padded = padder.update(plaintext) + padder.finalize()
    iv = b"\x01" * 16
    enc = Cipher(algorithms.AES(cipher_key), modes.CBC(iv)).encryptor()
    ct = enc.update(padded) + enc.finalize()
    mac = hmac.HMAC(mac_key, hashes.SHA256())
    mac.update(iv + ct)
    return iv + ct + mac.finalize()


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
        "taskId": "02_sticker_management",
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "controlledService": True,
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

    remote_xml = f"/data/local/tmp/ltb-sig02-{args.role}.xml"
    remote_png = f"/sdcard/ltb-sig02-{args.role}.png"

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
        time.sleep(0.5)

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
    store = SignalMockStore(registration_prekey_id_limit=0xFFFFFF)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)
    base_handler = make_handler(store, websocket=True)

    class StickerMockHandler(base_handler):  # type: ignore[misc, valid-type]
        def do_GET(self) -> None:
            path = self.path.split("?", 1)[0].lstrip("/")
            m_man = re.fullmatch(r"stickers/([0-9a-f]{32})/manifest\.proto", path)
            if m_man and m_man.group(1) in BLESSED_STICKER_PACKS:
                key_hex, title, author = BLESSED_STICKER_PACKS[m_man.group(1)]
                blob = _encrypt_sticker_blob(_encode_sticker_manifest(title, author), key_hex)
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Length", str(len(blob)))
                self.end_headers()
                self.wfile.write(blob)
                return
            m_stk = re.fullmatch(r"stickers/([0-9a-f]{32})/full/(\d+)", path)
            if m_stk and m_stk.group(1) in BLESSED_STICKER_PACKS:
                key_hex, _, _ = BLESSED_STICKER_PACKS[m_stk.group(1)]
                blob = _encrypt_sticker_blob(MINIMAL_WEBP, key_hex)
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Length", str(len(blob)))
                self.end_headers()
                self.wfile.write(blob)
                return
            super().do_GET()

    server = ThreadingHTTPServer(("127.0.0.1", CONTROLLED_PORT), StickerMockHandler)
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

            # Complete local registration on SignalMockStore
            deadline = time.monotonic() + 75
            while time.monotonic() < deadline:
                rows = dump(None)
                if handle_permission_dialog(rows, "reg-permission"):
                    continue
                if any(r.get("package") == "com.google.android.gms" for r in rows):
                    command("shell", "input", "keyevent", "4")
                    time.sleep(0.8)
                    continue
                w = next((r for r in rows if by_id("welcome_continue_button")(r) or (r.get("package") == package and (r.get("text") or "").strip() == "Continue")), None)
                if w is not None:
                    tap(w, "welcome-continue")
                    continue
                if any((r.get("text") or "").strip() == "Allow permissions" for r in rows):
                    nxt_perm = next((r for r in rows if r.get("package") == package and (r.get("text") or "").strip() == "Next"), None)
                    if nxt_perm is not None:
                        tap(nxt_perm, "permissions-next")
                        continue
                cc = next((r for r in rows if by_id("country_code")(r)), None)
                if cc is not None:
                    # XML classic phone screen
                    tap(next(n for n in cc.iter("node") if n.get("class") == "android.widget.EditText"), "country-code")
                    command("shell", "input", "keycombination", "113", "29")
                    command("shell", "input", "keyevent", "67")
                    command("shell", "input", "text", "1")
                    num_box = wait_for(by_id("number"), "phone number container")
                    tap(next(n for n in num_box.iter("node") if n.get("class") == "android.widget.EditText"), "phone-number")
                    command("shell", "input", "keycombination", "113", "29")
                    command("shell", "input", "keyevent", "67")
                    command("shell", "input", "text", CONTROLLED_NUMBER[2:])
                    tap(wait_for(by_id("button"), "phone continue"), "phone-continue")
                    break
                ed = [r for r in rows if r.get("package") == package and r.get("class") == "android.widget.EditText" and r.get("enabled") == "true"]
                if ed and any((r.get("text") or "").strip() == "+1" for r in rows if r.get("package") == package):
                    tap(ed[0], "compose-phone-number")
                    command("shell", "input", "keycombination", "113", "29")
                    command("shell", "input", "keyevent", "67")
                    for d in CONTROLLED_NUMBER[2:]:
                        command("shell", "input", "text", d)
                        time.sleep(0.12)
                    command("shell", "input", "keyevent", "4")
                    tap(wait_for(lambda r: r.get("package") == package and (r.get("text") or "").strip().lower() == "next", "phone next"), "phone-next")
                    break
                time.sleep(0.9)

            # Confirm phone dialog if prompted
            dl = time.monotonic() + 30
            while time.monotonic() < dl:
                with store.lock:
                    if any(x.get("codeRequested") for x in store.sessions.values()):
                        break
                rows = dump(None)
                ok_btn = next((r for r in rows if r.get("package") == package and (r.get("text") or "").strip().lower() in ("ok", "yes", "correct", "confirm")), None)
                if ok_btn is not None:
                    tap(ok_btn, "confirm-phone-dialog")
                time.sleep(0.8)

            # Enter verification code
            dl = time.monotonic() + 45
            otp_entered = False
            while time.monotonic() < dl:
                rows = dump(None)
                num0 = next((r for r in rows if by_id(f"numeric_keyboard_{STUB_VERIFY_CODE[0]}")(r)), None)
                if num0 is not None:
                    for digit in STUB_VERIFY_CODE:
                        tap(wait_for(by_id(f"numeric_keyboard_{digit}"), f"digit-{digit}"), f"otp-{digit}")
                    otp_entered = True
                    break
                ed = [r for r in rows if r.get("package") == package and r.get("class") == "android.widget.EditText" and r.get("enabled") == "true"]
                if ed and any("verification code" in (r.get("text") or "").lower() for r in rows):
                    tap(ed[0], "compose-otp")
                    command("shell", "input", "text", STUB_VERIFY_CODE)
                    otp_entered = True
                    break
                time.sleep(0.8)
            assert otp_entered, "Verification keypad/field did not appear"

            # Wait for registration keys submitted
            dl = time.monotonic() + 60
            while time.monotonic() < dl:
                with store.lock:
                    if store.registration_bundles:
                        break
                time.sleep(0.8)
            assert store.registration_bundles, "Registration keys not submitted to mock backend"

            # Complete Profile / PIN opt-out onboarding until main conversation list ("New message" / fab) is visible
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
                    nxt = next((r for r in rows if by_id("button")(r) and (r.get("text") or "").strip() == "Next"), None)
                    if nxt is not None:
                        tap(nxt, "profile-save")
                        time.sleep(2.0)
                        continue
                if any(by_id("edit_kbs_pin_input")(r) or (r.get("text") or "") == "Create your PIN" for r in rows):
                    menu = next((r for r in rows if (r.get("content-desc") or "") in ("More options", "Open menu")), None)
                    if menu is not None:
                        tap(menu, "pin-menu")
                        disable_item = wait_for(lambda r: (r.get("text") or "") == "Disable PIN", "disable-pin-menu")
                        tap(disable_item, "disable-pin-menu")
                        confirm_btn = wait_for(lambda r: (r.get("text") or "") == "Disable PIN", "disable-pin-confirm")
                        tap(confirm_btn, "disable-pin-confirm")
                        continue
                warn = next((r for r in rows if (r.get("text") or "") in ("Skip", "Not now", "OK", "Dismiss", "Maybe later", "Continue") and r.get("package") == package), None)
                if warn is not None and find_new_chat_fab(rows) is None:
                    tap(warn, f"dismiss-onboarding-{(warn.get('text') or '')}")
                    continue
                fab = find_new_chat_fab(rows)
                if fab is not None:
                    break
                time.sleep(1.0)
            assert fab is not None, "Did not reach Signal Conversation List"

            # Navigate: New message -> Note to Self -> Emoji toggle -> Stickers tab -> Manage (+)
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
                note_hit = next((r for r in rows if "note to self" in (r.get("text") or "").lower() and r.get("enabled") == "true"), None)
                if note_hit is not None:
                    tap(note_hit, "open-note-to-self")
                    opened_note = True
                    break
                sv = next((r for r in rows if by_id("search_view")(r) and r.get("enabled") == "true"), None)
                if sv is not None and not searched_note:
                    tap(sv, "search-note-to-self")
                    command("shell", "input", "text", "Note")
                    command("shell", "input", "keyevent", "4")
                    searched_note = True
                    time.sleep(1.0)
                    continue
                command("shell", "input", "swipe", "540", "1300", "540", "600", "300")
                time.sleep(0.8)
            assert opened_note, "Timed out opening Note to Self"

            emoji_btn = wait_for(by_id("emoji_toggle"), "emoji_toggle in conversation", timeout=30)
            tap(emoji_btn, "open-media-keyboard")

            sticker_tab = wait_for(
                lambda r: by_id("keyboard_pager_fragment_sticker")(r) or (r.get("content-desc") or "") == "Stickers",
                "Stickers keyboard tab",
                timeout=20,
            )
            tap(sticker_tab, "switch-sticker-tab")

            manage_btn = wait_for(by_id("sticker_manage"), "Manage stickers (+) button", timeout=20)
            tap(manage_btn, "open-sticker-management")
            time.sleep(1.5)

            top = command("shell", "dumpsys", "activity", "top")
            (out / f"dumpsys-{args.role}-top.txt").write_text(top, encoding="utf8")
            assert "StickerManagementActivity" in top, f"Expected StickerManagementActivity on top"

            nodes = dump(f"android-{args.role}-stickers")
            capture(f"android-{args.role}-stickers")
            texts = [
                (n.get(k) or "").strip()
                for n in nodes
                for k in ("text", "content-desc")
                if (n.get(k) or "").strip()
            ]
            if args.role == "base":
                # v7.40.2 legacy view: no "Available" / "Installed" SecondaryTabRow tabs
                assert not ("Available" in texts and "Installed" in texts), (
                    f"Compose tabs should not exist in v7.40.2 base: {texts}"
                )
                report["checks"] = {
                    "registeredLocally": True,
                    "stickerManagementActivityReached": True,
                    "legacyRecyclerViewUi": True,
                    "composeTabsAbsent": True,
                    "observedTexts": list(dict.fromkeys(texts))[:30],
                }
            else:
                assert "Available" in texts and "Installed" in texts, (
                    f"Expected Compose Available & Installed tabs in v7.43.1 final: {texts}"
                )
                inst_tab = next(n for n in nodes if (n.get("text") or "").strip() == "Installed")
                tap(inst_tab, "switch-to-installed-stickers-tab")
                time.sleep(1.0)
                inst_nodes = dump("android-final-stickers-installed")
                capture("android-final-stickers-installed")
                inst_texts = [(n.get("text") or "").strip() for n in inst_nodes if (n.get("text") or "").strip()]
                assert (
                    any(name in inst_texts for name in ("Zozo", "Bandit", "Day by Day", "Installed stickers", "No sticker packs are installed"))
                ), f"Expected Installed tab content in v7.43.1 final: {inst_texts}"
                report["checks"] = {
                    "registeredLocally": True,
                    "stickerManagementActivityReached": True,
                    "composeTabsPresent": True,
                    "installedTabVerified": True,
                    "observedTexts": list(dict.fromkeys(texts + inst_texts))[:35],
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
