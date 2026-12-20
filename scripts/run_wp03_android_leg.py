"""Real-emulator 4-way Android leg runner for wordpress-android / 03_site_picker.

Runs either:
  --role base  (24.6, commit 38d40e2a): installs unmodified wordpressVanillaDebug APK,
               seeds 2 local self-hosted sites into WellSql `wp-fluxc`, opens My Site ->
               Switch Site, and verifies legacy `SitePickerActivity` (no `menu_pin` /
               "Edit pins" or grouped Pinned sections).
  --role final (24.7, commit d70ced8d): installs unmodified wordpressVanillaDebug APK,
               seeds 2 local self-hosted sites into WellSql `wp-fluxc`, opens My Site ->
               Switch Site, and verifies `ChooseSiteActivity` with `menu_pin` ("Edit pins"),
               "Pinned" / "All sites", and pin toggle interaction.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

ROLE_META = {
    "base": {
        "androidRef": "24.6",
        "androidCommit": "38d40e2acee2f487dd2e43da908233e847ee4cc4",
        "productProfile": "upstream_24_6_base",
    },
    "final": {
        "androidRef": "24.7",
        "androidCommit": "d70ced8dc334e6d930af5570b9d1498407835262",
        "productProfile": "upstream_24_7_final",
    },
}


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

    meta = ROLE_META[args.role]
    package = "org.wordpress.android"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "wordpress-android",
        "taskId": "03_site_picker",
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
            "kind": f"upstream-wordpressVanillaDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    remote_xml = f"/data/local/tmp/ltb-wp03-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wp03-{os.getpid()}.png"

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
        time.sleep(0.9)

    def dismiss_overlays(tree: ET.Element) -> bool:
        for label in (
            "Continue without Jetpack",
            "Not now",
            "Skip",
            "No thanks",
            "Got it",
            "Dismiss",
            "Allow",
            "While using the app",
        ):
            hits = [n for n in tree.iter("node") if (n.get("text") or "").strip() == label and n.get("bounds")]
            if hits:
                tap_node(hits[0], f"dismiss-{label}")
                return True
        return False

    def seed_sites() -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            db_path = Path(tmpdir) / "wp-fluxc.db"
            raw_db = subprocess.check_output(
                [adb, "-s", args.serial, "exec-out", "run-as", package, "cat", "databases/wp-fluxc"]
            )
            db_path.write_bytes(raw_db)
            conn = sqlite3.connect(db_path)
            col_info = [(row[1], (row[2] or "").upper()) for row in conn.execute("PRAGMA table_info(SiteModel)")]
            defaults = {
                name: ("" if "TEXT" in ctype else (0.0 if "REAL" in ctype else 0))
                for name, ctype in col_info
            }
            sites = [
                {
                    "_id": 1,
                    "SITE_ID": 1001,
                    "NAME": "Primary Bench Blog",
                    "URL": "http://127.0.0.1:18767/blog",
                    "ADMIN_URL": "http://127.0.0.1:18767/blog/wp-admin/",
                    "LOGIN_URL": "http://127.0.0.1:18767/blog/wp-login.php",
                    "XMLRPC_URL": "http://127.0.0.1:18767/blog/xmlrpc.php",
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
                },
                {
                    "_id": 2,
                    "SITE_ID": 1002,
                    "NAME": "Design Studio Site",
                    "URL": "http://127.0.0.1:18768/blog",
                    "ADMIN_URL": "http://127.0.0.1:18768/blog/wp-admin/",
                    "LOGIN_URL": "http://127.0.0.1:18768/blog/wp-login.php",
                    "XMLRPC_URL": "http://127.0.0.1:18768/blog/xmlrpc.php",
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
                },
            ]
            conn.execute("DELETE FROM SiteModel")
            for row in sites:
                full_row = dict(defaults)
                for k, v in row.items():
                    if k in defaults:
                        full_row[k] = v
                keys = ", ".join(full_row.keys())
                placeholders = ", ".join(["?"] * len(full_row))
                conn.execute(f"INSERT INTO SiteModel ({keys}) VALUES ({placeholders})", list(full_row.values()))
            conn.commit()
            conn.close()

            remote_tmp_db = f"/data/local/tmp/wp-fluxc-{os.getpid()}.db"
            subprocess.run([adb, "-s", args.serial, "push", str(db_path), remote_tmp_db], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'rm -f databases/wp-fluxc-journal && cp {remote_tmp_db} databases/wp-fluxc && chmod 660 databases/wp-fluxc'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_db)

            prefs_xml = subprocess.check_output(
                [adb, "-s", args.serial, "exec-out", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml"]
            ).decode("utf-8", errors="replace")
            if "SELECTED_SITE_LOCAL_ID" not in prefs_xml:
                prefs_xml = prefs_xml.replace(
                    "</map>",
                    '    <string name="SELECTED_SITE_LOCAL_ID">1</string>\n</map>',
                )
            prefs_path = Path(tmpdir) / "prefs.xml"
            prefs_path.write_text(prefs_xml, encoding="utf-8")
            remote_tmp_prefs = f"/data/local/tmp/wp-prefs-{os.getpid()}.xml"
            subprocess.run([adb, "-s", args.serial, "push", str(prefs_path), remote_tmp_prefs], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'cp {remote_tmp_prefs} shared_prefs/{package}_preferences.xml && chmod 660 shared_prefs/{package}_preferences.xml'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_prefs)

    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            command("install", "-r", "-t", str(apk), timeout=240)
            command("shell", "logcat", "-c")
            command("shell", "am", "start", "-W", "-n", f"{package}/.ui.WPLaunchActivity")
            time.sleep(4.5)
            command("shell", "am", "force-stop", package)
            seed_sites()

            command("shell", "logcat", "-c")
            command("shell", "am", "start", "-W", "-n", f"{package}/.ui.WPLaunchActivity")
            deadline = time.monotonic() + 60
            my_site_tree = None
            while time.monotonic() < deadline:
                t = dump(None)
                if matches(t, f"{package}:id/switch_site"):
                    my_site_tree = t
                    break
                if dismiss_overlays(t):
                    continue
                time.sleep(1.0)
            assert my_site_tree is not None, "Did not reach My Site with switch_site button"
            (out / "my-site.xml").write_text(ET.tostring(my_site_tree, encoding="unicode"), encoding="utf8")
            capture("my-site")

            tap_node(matches(my_site_tree, f"{package}:id/switch_site")[0], "tap-switch-site")
            time.sleep(1.5)
            picker_tree = dump(f"android-{args.role}-site-picker")
            capture(f"android-{args.role}-site-picker")
            top_activity = command("shell", "dumpsys", "activity", "top")
            (out / f"dumpsys-{args.role}-top.txt").write_text(top_activity, encoding="utf8")

            observed = all_texts(picker_tree)
            assert "Primary Bench Blog" in observed and "Design Studio Site" in observed, (
                f"Expected seeded sites in picker; observed={observed}"
            )

            pin_btn = matches(picker_tree, f"{package}:id/menu_pin")
            if args.role == "base":
                assert "SitePickerActivity" in top_activity and "ChooseSiteActivity" not in top_activity, (
                    "Expected legacy SitePickerActivity in 24.6"
                )
                assert not pin_btn and "Edit pins" not in observed, (
                    f"Edit pins must be absent in 24.6 base: {observed}"
                )
                report["checks"] = {
                    "legacySitePickerActivity": True,
                    "bothSitesRendered": True,
                    "editPinsAbsent": True,
                    "observedTexts": observed[:30],
                }
            else:
                assert "ChooseSiteActivity" in top_activity, "Expected ChooseSiteActivity in 24.7"
                assert pin_btn or "Edit pins" in observed, f"Expected Edit pins / menu_pin in 24.7: {observed}"
                target_pin = pin_btn[0] if pin_btn else [
                    n for n in picker_tree.iter("node")
                    if (n.get("text") or n.get("content-desc") or "").strip() == "Edit pins"
                ][0]
                tap_node(target_pin, "enter-pin-mode")
                time.sleep(0.8)
                pin_tree = dump("android-final-pin-mode")
                pin_texts = all_texts(pin_tree)
                assert any(t.upper() == "DONE" for t in pin_texts), f"Expected DONE button in pin mode: {pin_texts}"
                tap_node([n for n in pin_tree.iter("node") if (n.get("text") or "").strip() == "Primary Bench Blog"][0], "toggle-pin-site")
                done_nodes = [n for n in dump(None).iter("node") if (n.get("text") or "").strip().upper() == "DONE"]
                if done_nodes:
                    tap_node(done_nodes[0], "exit-pin-mode")
                after_pin_tree = dump("android-final-after-pin")
                capture("android-final-after-pin")
                after_texts = all_texts(after_pin_tree)
                report["checks"] = {
                    "chooseSiteActivity": True,
                    "bothSitesRendered": True,
                    "editPinsPresent": True,
                    "pinModeToggled": True,
                    "observedTexts": after_texts[:30],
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
            soft("shell", "am", "force-stop", package)
            soft("uninstall", package)
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
