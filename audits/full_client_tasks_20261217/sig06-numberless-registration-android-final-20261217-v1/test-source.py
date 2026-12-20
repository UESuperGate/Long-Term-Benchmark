"""Real-emulator Android leg runner for signal-android / 06_numberless_registration.

Compares v8.26.4 (`base`, 15e5d644) PhoneNumberEntryScreen without the
phone-numberless registration entry against v8.28.0 (`final`, c6e21632)
where `Register without number` is offered on PhoneNumberEntryScreen and
navigates into the numberless registration Signal Login flow.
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
from signal_backend_mock import SignalMockStore, make_handler
from signal_http2_fixture import SignalFixtureHTTPServer

ROLE_META = {
    "base": {
        "androidRef": "v8.26.4",
        "androidCommit": "15e5d644924352fa03900969ad6de0e648e5e2d0",
        "productProfile": "upstream_v8_26_4_base",
    },
    "final": {
        "androidRef": "v8.28.0",
        "androidCommit": "c6e21632f6abb16f1e8ccc303201b68d5d700353",
        "productProfile": "upstream_v8_28_0_final",
    },
}

CONTROLLED_PORT = 18784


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
        "taskId": "06_numberless_registration",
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

    remote_xml = f"/data/local/tmp/ltb-sig06-{args.role}.xml"
    remote_png = f"/sdcard/ltb-sig06-{args.role}.png"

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

            # Navigate to PhoneNumberEntryScreen
            deadline = time.monotonic() + 75
            missing_pkg_dumps = 0
            relaunched_once = False
            reached_phone_entry = False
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
                    reached_phone_entry = True
                    break
                time.sleep(0.9)

            assert reached_phone_entry, "Timed out reaching PhoneNumberEntryScreen"
            time.sleep(1.0)
            nodes = dump(f"android-{args.role}-phone-entry")
            capture(f"android-{args.role}-phone-entry")
            texts = [
                (n.get(k) or "").strip()
                for n in nodes
                for k in ("text", "content-desc")
                if (n.get(k) or "").strip()
            ]
            btn = next((n for n in nodes if "register without number" in (n.get("text") or "").strip().lower()), None)

            if args.role == "base":
                assert btn is None, f"Register without number must be absent in v8.26.4 base: {texts}"
                report["checks"] = {
                    "reachedPhoneNumberEntryScreen": True,
                    "registerWithoutNumberAbsent": True,
                    "observedTexts": list(dict.fromkeys(texts))[:25],
                }
            else:
                assert btn is not None and btn.get("enabled") == "true", (
                    f"Expected Register without number button in v8.28.0 final: {texts}"
                )
                tap(btn, "tap-register-without-number")
                time.sleep(2.0)
                after_nodes = dump("android-final-numberless-entry")
                capture("android-final-numberless-entry")
                after_texts = [
                    (n.get(k) or "").strip()
                    for n in after_nodes
                    for k in ("text", "content-desc")
                    if (n.get(k) or "").strip()
                ]
                assert any(
                    any(kw in t.lower() for kw in ("signal login", "without a phone number", "one-time", "purchase", "account", "payment", "google play", "unavailable"))
                    for t in after_texts
                ), f"Expected numberless registration destination screen after tap: {after_texts}"
                report["checks"] = {
                    "reachedPhoneNumberEntryScreen": True,
                    "registerWithoutNumberPresent": True,
                    "navigatedToNumberlessFlow": True,
                    "entryTexts": list(dict.fromkeys(texts))[:20],
                    "destinationTexts": list(dict.fromkeys(after_texts))[:25],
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
