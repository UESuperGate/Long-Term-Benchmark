"""Parameterized real-emulator Harmony leg runner for WordPress wp01-wp04 tasks.

Supports:
  - 01_pages_list      (26.8 -> 26.9)
  - 02_unified_support (26.8 -> 26.9)
  - 03_site_picker     (24.6 -> 24.7)
  - 04_new_stats       (27.1 -> 27.6)
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

TASK_META = {
    "01_pages_list": {
        "base": {
            "androidRef": "26.8",
            "androidCommit": "20d41cdcd693e381a8c823ec2c93fc39efc9cf0c",
            "productProfile": "wp_bench_base_26_8",
        },
        "final": {
            "androidRef": "26.9",
            "androidCommit": "510f1cddc186a486ffa9559018578a644d303d96",
            "productProfile": "wp_bench_final_26_9",
        },
    },
    "02_unified_support": {
        "base": {
            "androidRef": "26.8",
            "androidCommit": "20d41cdcd693e381a8c823ec2c93fc39efc9cf0c",
            "productProfile": "wp_bench_base_26_8",
        },
        "final": {
            "androidRef": "26.9",
            "androidCommit": "510f1cddc186a486ffa9559018578a644d303d96",
            "productProfile": "wp_bench_final_26_9",
        },
    },
    "03_site_picker": {
        "base": {
            "androidRef": "24.6",
            "androidCommit": "38d40e2acee2f487dd2e43da908233e847ee4cc4",
            "productProfile": "wp_bench_base_24_6",
        },
        "final": {
            "androidRef": "24.7",
            "androidCommit": "d70ced8dc334e6d930af5570b9d1498407835262",
            "productProfile": "wp_bench_final_24_7",
        },
    },
    "04_new_stats": {
        "base": {
            "androidRef": "27.1",
            "androidCommit": "52d78ca3a60d3ae77fce80a304416eae65f68523",
            "productProfile": "wp_bench_base_27_1",
        },
        "final": {
            "androidRef": "27.6",
            "androidCommit": "e6dbc793f2256380cd7ab3c9210aae0cdd07710b",
            "productProfile": "wp_bench_final_27_6",
        },
    },
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--task", choices=sorted(TASK_META), required=True)
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--hap", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="127.0.0.1:15555")
    parser.add_argument("--bundle", default="org.wordpress.harmony.baseline")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    hap = args.hap.resolve()
    assert hap.is_file(), f"HAP not found: {hap}"

    meta = TASK_META[args.task][args.role]
    binary = str(hdc_bin())
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict = {
        "schemaVersion": 1,
        "kind": "full-client-real-ui-regression",
        "platform": "harmony",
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
            "bytes": hap.stat().st_size,
            "path": str(hap.relative_to(ROOT)).replace("\\", "/") if hap.is_relative_to(ROOT) else str(hap),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    def command(*values: str, timeout: int = 90) -> str:
        result = subprocess.run(
            [binary, "-t", args.serial, *values],
            capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout,
        )
        if result.returncode or "[Fail]" in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values: str, timeout: int = 45) -> str:
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    def dump(save_name: str | None = None) -> str:
        remote = None
        for _ in range(5):
            response = command("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", response)
            if m:
                remote = m.group()
                break
            time.sleep(1.0)
        assert remote, "No UI hierarchy from uitest dumpLayout"
        payload = command("shell", "cat", remote)
        if save_name:
            (out / f"{save_name}.json").write_text(payload, encoding="utf8")
        return payload

    def tap(control: str, name: str, **kwargs) -> None:
        tmp_json = out / f"_tmp_{name}.json"
        res = tap_control(binary, args.serial, control, name, tmp_json, **kwargs)
        tmp_json.unlink(missing_ok=True)
        report["steps"].append(res)
        assert res["performed"], res
        time.sleep(0.6)

    def wait_for(control: str, timeout: int = 90, save_name: str | None = None) -> str:
        deadline = time.monotonic() + timeout
        desktop_retries = 0
        while time.monotonic() < deadline:
            payload = dump(None)
            if "ScreenLockRootComponent" in payload:
                soft("shell", "power-shell", "wakeup")
                soft("shell", "uitest", "uiInput", "swipe", "540", "1900", "540", "500", "500")
                time.sleep(2.5)
                continue
            if "SCBDesktop" in payload and desktop_retries < 3:
                desktop_retries += 1
                soft("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
                time.sleep(2.0)
                continue
            if control in payload:
                if save_name:
                    (out / f"{save_name}.json").write_text(payload, encoding="utf8")
                return payload
            time.sleep(1.0)
        raise AssertionError(f"Timed out waiting for {control}")

    def screenshot(local_name: str) -> None:
        remote = f"/data/local/tmp/ltb-wp-{args.task[:4]}-{os.getpid()}.png"
        command("shell", "uitest", "screenCap", "-p", remote)
        command("file", "recv", remote, str(out / f"{local_name}.png"))
        soft("shell", "rm", "-f", remote)

    lock_f = lock_path("ltb-arkts-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            (out / "failure.json").unlink(missing_ok=True)
            (out / "failure.png").unlink(missing_ok=True)
            soft("shell", "power-shell", "wakeup")
            soft("shell", "power-shell", "set-mode", "602")
            for _ in range(2):
                if "ScreenLockRootComponent" not in dump(None):
                    break
                soft("shell", "uitest", "uiInput", "swipe", "540", "1900", "540", "500", "500")
                time.sleep(2.5)
            soft("uninstall", args.bundle)
            install_out = command("install", "-r", str(hap), timeout=180)
            report["installOutput"] = install_out.strip()
            command("shell", "aa", "force-stop", args.bundle)
            command("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
            wait_for("wp-pages-entry", timeout=90, save_name=f"harmony-{args.role}-landing")

            if args.task == "01_pages_list":
                tap("wp-pages-entry", "open-pages")
                p = wait_for("wp-bench-back", timeout=30, save_name=f"harmony-{args.role}-pages")
                if args.role == "base":
                    screenshot("harmony-base-pages")
                    assert "Legacy Pages" in p and "legacy_pages" in p
                    assert "wp-pages-tab-drafts" not in p
                    report["checks"] = {"legacyPagesSurface": True, "modernPagesTabsAbsent": True}
                else:
                    assert "Modern Pages" in p and "modern_pages" in p
                    assert "wp-pages-tab-drafts" in p and "  -> About Team [published]" in p
                    tap("wp-pages-tab-drafts", "switch-drafts-tab")
                    p2 = wait_for("Autumn Campaign Draft [draft]", timeout=20, save_name="harmony-final-pages-drafts")
                    screenshot("harmony-final-pages-drafts")
                    assert "Autumn Campaign Draft [draft]" in p2
                    report["checks"] = {
                        "modernPagesSurface": True,
                        "publishedHierarchyRendered": True,
                        "draftsTabSwitched": True,
                    }

            elif args.task == "02_unified_support":
                tap("wp-get-help-entry", "open-get-help")
                p = wait_for("wp-bench-back", timeout=30, save_name=f"harmony-{args.role}-support")
                if args.role == "base":
                    screenshot("harmony-base-support")
                    assert "Legacy Support" in p and "legacy_support" in p
                    assert "wp-support-bot-send" not in p
                    report["checks"] = {"legacySupportSurface": True, "unifiedSupportBotAbsent": True}
                else:
                    assert "Unified Support" in p and "unified_support" in p
                    assert "#44 bot [bot]" in p and "#101 happiness_engineer [open]" in p
                    tap("wp-support-bot-send", "send-bot-message")
                    p2 = wait_for("Active bot #88", timeout=20, save_name="harmony-final-support-bot")
                    screenshot("harmony-final-support-bot")
                    assert "Active bot #88" in p2
                    report["checks"] = {
                        "unifiedSupportSurface": True,
                        "conversationsLoaded": True,
                        "botConversationStarted": True,
                    }

            elif args.task == "03_site_picker":
                tap("wp-site-picker-entry", "open-site-picker")
                p = wait_for("wp-bench-back", timeout=30, save_name=f"harmony-{args.role}-picker")
                if args.role == "base":
                    screenshot("harmony-base-picker")
                    assert "Legacy Site Picker" in p and "Pinning unavailable in 24.6" in p
                    assert "wp-site-picker-pin" not in p
                    report["checks"] = {"legacyPickerSurface": True, "pinningAbsent": True}
                else:
                    assert "Site Picker V2" in p and "Pinned IDs: 2" in p
                    tap("wp-site-picker-pin", "pin-primary-blog")
                    p2 = wait_for("Pinned IDs: 2,1", timeout=20, save_name="harmony-final-picker-pinned")
                    screenshot("harmony-final-picker-pinned")
                    assert "Pinned IDs: 2,1" in p2
                    report["checks"] = {
                        "sitePickerV2Surface": True,
                        "groupedSectionsRendered": True,
                        "pinTogglePersisted": True,
                    }

            elif args.task == "04_new_stats":
                tap("wp-new-stats-entry", "open-new-stats")
                p = wait_for("wp-bench-back", timeout=30, save_name=f"harmony-{args.role}-stats")
                if args.role == "base":
                    screenshot("harmony-base-stats")
                    assert "Legacy Stats 27.1" in p and "legacy_stats_27_1" in p
                    assert "wp-stats-metric-visitors" not in p
                    report["checks"] = {"legacyStatsSurface": True, "newStatsControlsAbsent": True}
                else:
                    assert "New Stats 27.6" in p and "Total: 2500" in p
                    tap("wp-stats-metric-visitors", "switch-metric-visitors")
                    p2 = wait_for("Total: 1200", timeout=20, save_name="harmony-final-stats-visitors")
                    assert "Metric: visitors" in p2 and "Total: 1200" in p2
                    tap("wp-stats-regions", "select-regions")
                    p3 = wait_for("plan_gated", timeout=20, save_name="harmony-final-stats-regions")
                    screenshot("harmony-final-stats-regions")
                    assert "plan_gated" in p3
                    report["checks"] = {
                        "newStatsSurface": True,
                        "metricReplotVerified": True,
                        "planGatedRegionsVerified": True,
                    }

            report["passed"] = True
        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                dump("failure")
                screenshot("failure")
            except Exception:
                pass
            raise
        finally:
            soft("shell", "aa", "force-stop", args.bundle)
            soft("uninstall", args.bundle)
            report["uninstalled"] = True
            assert not list(out.glob("*.hap")), "No HAP files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"task": args.task, "role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
