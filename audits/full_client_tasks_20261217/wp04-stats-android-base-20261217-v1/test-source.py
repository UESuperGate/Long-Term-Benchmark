"""Real-emulator 4-way Android leg runner for wordpress-android / 04_new_stats.

Runs either:
  --role base  (27.1, commit 52d78ca3): installs unmodified jetpackDebug APK,
               seeds WP.com SiteModel (`IS_WPCOM=1`, `ORIGIN=1`) + `AccountModel` +
               `ACCOUNT_TOKEN_PREF_KEY` + `NEW_STATS_USER_OPTED_IN=true`, disables wifi/data
               so token isn't invalidated, opens My Site -> Stats -> `NewStatsActivity`
               -> `Insights` tab, verifying `Insights` renders without 27.6's
               `Latest Post Summary` card.
  --role final (27.6, commit e6dbc793): repeats the same flow on 27.6 and verifies
               `Insights` tab renders `"Latest Post Summary"` (`InsightsCardType.LATEST_POST`).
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
        "androidRef": "27.1",
        "androidCommit": "52d78ca3a60d3ae77fce80a304416eae65f68523",
        "productProfile": "upstream_27_1_base",
    },
    "final": {
        "androidRef": "27.6",
        "androidCommit": "e6dbc793f2256380cd7ab3c9210aae0cdd07710b",
        "productProfile": "upstream_27_6_final",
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
    package = "com.jetpack.android.prealpha"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "wordpress-android",
        "taskId": "04_new_stats",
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

    remote_xml = f"/data/local/tmp/ltb-jp-wp04-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-jp-wp04-{os.getpid()}.png"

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

            site_url = "https://bench-stats.example.invalid"
            insert_with_defaults("SiteModel", {
                "_id": 1,
                "SITE_ID": 1001,
                "NAME": "Primary Bench Blog",
                "URL": site_url,
                "ADMIN_URL": f"{site_url}/wp-admin/",
                "LOGIN_URL": f"{site_url}/wp-login.php",
                "ORIGIN": 1,
                "IS_WPCOM": 1,
                "IS_JETPACK_INSTALLED": 1,
                "IS_JETPACK_CONNECTED": 1,
                "IS_VISIBLE": 1,
                "HAS_CAPABILITY_VIEW_STATS": 1,
                "HAS_CAPABILITY_MANAGE_OPTIONS": 1,
                "PLAN_ID": 1008,
                "PLAN_SHORT_NAME": "Personal",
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

            remote_tmp_db = f"/data/local/tmp/jp04-fluxc-{os.getpid()}.db"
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
                ("NEW_STATS_USER_OPTED_IN", '<string name="NEW_STATS_USER_OPTED_IN">true</string>'),
                ("NEW_STATS_INTRO_SHOWN", '<string name="NEW_STATS_INTRO_SHOWN">true</string>'),
                ("NEW_STATS_USER_OPTED_OUT", '<string name="NEW_STATS_USER_OPTED_OUT">false</string>'),
            ]
            for key, line in additions:
                if key not in prefs_xml:
                    prefs_xml = prefs_xml.replace("</map>", f"    {line}\n</map>")
            prefs_path = Path(tmpdir) / "prefs.xml"
            prefs_path.write_text(prefs_xml, encoding="utf-8")
            remote_tmp_prefs = f"/data/local/tmp/jp04-prefs-{os.getpid()}.xml"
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
            remote_tmp_fprefs = f"/data/local/tmp/jp04-fprefs-{os.getpid()}.xml"
            subprocess.run([adb, "-s", args.serial, "push", str(fluxc_prefs), remote_tmp_fprefs], check=True)
            subprocess.run(
                [adb, "-s", args.serial, "shell", f"run-as {package} sh -c 'cp {remote_tmp_fprefs} shared_prefs/{package}_fluxc-preferences.xml && chmod 660 shared_prefs/{package}_fluxc-preferences.xml'"],
                check=True,
            )
            soft("shell", "rm", "-f", remote_tmp_fprefs)

    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            command("install", "-r", "-d", "-t", str(apk), timeout=240)
            launch_comp = f"{package}/org.wordpress.android.ui.WPLaunchActivity"
            command("shell", "am", "start", "-W", "-n", launch_comp)
            time.sleep(4.5)
            command("shell", "am", "force-stop", package)
            seed_fluxc_and_prefs()

            soft("shell", "svc", "wifi", "disable")
            soft("shell", "svc", "data", "disable")
            command("shell", "logcat", "-c")
            command("shell", "am", "start", "-W", "-n", launch_comp)

            deadline = time.monotonic() + 75
            ms = None
            while time.monotonic() < deadline:
                t = dump(None)
                if matches(t, f"{package}:id/switch_site") or by_text(t, "Primary Bench Blog"):
                    ms = t
                    break
                if dismiss_overlays(t):
                    continue
                time.sleep(1.0)
            assert ms is not None, "Timed out waiting for Jetpack My Site"
            (out / "my-site.xml").write_text(ET.tostring(ms, encoding="unicode"), encoding="utf8")

            # Re-enable Wi-Fi once My Site is reached so NewStatsActivity passes NetworkUtils.isNetworkAvailable()
            soft("shell", "svc", "wifi", "enable")
            net_deadline = time.monotonic() + 10.0
            while time.monotonic() < net_deadline:
                route_out = soft("shell", "ip", "route")
                if "wlan" in route_out or "default via" in route_out:
                    break
                time.sleep(0.8)
            time.sleep(2.0)

            stats_hits = by_text(ms, "Stats")
            if not stats_hits:
                more_hits = by_text(ms, "More") or by_text(ms, "Menu") or matches(ms, f"{package}:id/nav_more")
                if more_hits:
                    tap_node(more_hits[0], "open-more-menu")
                    time.sleep(1.2)
                    ms = dump("my-site-menu")
                    stats_hits = by_text(ms, "Stats")
            assert stats_hits, f"Stats entry not found: {all_texts(ms)}"
            tap_node(stats_hits[0], "open-new-stats")
            time.sleep(2.0)

            traffic_tree = dump(f"android-{args.role}-newstats-traffic")
            capture(f"android-{args.role}-newstats-traffic")
            top = command("shell", "dumpsys", "activity", "top")
            (out / f"dumpsys-{args.role}-top.txt").write_text(top, encoding="utf8")
            assert "NewStatsActivity" in top, f"Expected NewStatsActivity in top: {all_texts(traffic_tree)}"

            insights_hits = by_text(traffic_tree, "Insights")
            assert insights_hits, f"Insights tab missing: {all_texts(traffic_tree)}"
            tap_node(insights_hits[0], "open-insights-tab")
            time.sleep(3.5)

            insights_tree = dump(f"android-{args.role}-newstats-insights")
            observed = all_texts(insights_tree)
            if "Unable to load this content right now" in observed and by_text(insights_tree, "Retry"):
                tap_node(by_text(insights_tree, "Retry")[0], "retry-insights-network")
                time.sleep(3.5)
                insights_tree = dump(f"android-{args.role}-newstats-insights")
                observed = all_texts(insights_tree)
            capture(f"android-{args.role}-newstats-insights")

            # Collect full text across up to 2 vertical scrolls so cards below the fold are seen
            all_observed = list(observed)
            for s in range(2):
                command("shell", "input", "swipe", "540", "1700", "540", "700", "400")
                time.sleep(1.0)
                st = dump(f"android-{args.role}-newstats-insights-scroll{s+1}")
                all_observed.extend(all_texts(st))
            capture(f"android-{args.role}-newstats-insights-scrolled")

            assert "Year in Review" in all_observed or "All-time stats" in all_observed, (
                f"Expected Insights cards to render: {all_observed[:40]}"
            )
            if args.role == "base":
                assert "Latest Post Summary" not in all_observed, (
                    f"Latest Post Summary must be absent in 27.1 base: {all_observed}"
                )
                report["checks"] = {
                    "newStatsActivityReached": True,
                    "insightsTabRendered": True,
                    "latestPostCardAbsent": True,
                    "observedTexts": list(dict.fromkeys(all_observed))[:40],
                }
            else:
                assert "Latest Post Summary" in all_observed, (
                    f"Expected Latest Post Summary card in 27.6 final: {all_observed}"
                )
                report["checks"] = {
                    "newStatsActivityReached": True,
                    "insightsTabRendered": True,
                    "latestPostCardPresent": True,
                    "observedTexts": list(dict.fromkeys(all_observed))[:40],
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
            soft("shell", "am", "force-stop", package)
            soft("uninstall", package)
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
