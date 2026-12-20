"""Parameterized real-emulator Harmony leg runner for Element X (ex01-ex04, ex06-ex14)."""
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
    "01_user_status": {
        "buttonId": "ex01-bench-run",
        "base": {
            "androidRef": "v26.07.0",
            "androidCommit": "2f7748bc64e99674459fe4671f4d528ca49c0587",
            "productProfile": "ex_bench_base_v26_07_0",
            "expectSubstring": "01_user_status:BASE_LEGACY",
            "summaryMustContain": "v26.07.0 base",
        },
        "final": {
            "androidRef": "v26.08.4",
            "androidCommit": "ec3286ef8fb4beaf89989763af32b3f4144733e6",
            "productProfile": "ex_bench_final_v26_08_4",
            "expectSubstring": "01_user_status:FINAL_ACTIVE",
            "summaryMustContain": "UserStatus own=user_set",
        },
    },
    "02_gallery_messages": {
        "buttonId": "ex02-bench-run",
        "base": {
            "androidRef": "v26.06.1",
            "androidCommit": "8bafc84210a7e744f4a53d85c092f146b0fbb832",
            "productProfile": "ex_bench_base_v26_06_1",
            "expectSubstring": "02_gallery_messages:BASE_LEGACY",
            "summaryMustContain": "v26.06.1 base",
        },
        "final": {
            "androidRef": "v26.08.1",
            "androidCommit": "cfc1e8e5e9b9a57811ffe1a6390560f8a3238b6d",
            "productProfile": "ex_bench_final_v26_08_1",
            "expectSubstring": "02_gallery_messages:FINAL_ACTIVE",
            "summaryMustContain": "Gallery viewer=opened_selected_item idx=1",
        },
    },
    "03_timeline_protection_rich_events": {
        "buttonId": "ex03-bench-run",
        "base": {
            "androidRef": "v26.07.1",
            "androidCommit": "c10f4e521d0efe30847aeb1f1e17ebc3e36b44eb",
            "productProfile": "ex_bench_base_v26_07_1",
            "expectSubstring": "03_timeline_protection_rich_events:BASE_LEGACY",
            "summaryMustContain": "v26.07.1 base",
        },
        "final": {
            "androidRef": "v26.08.0",
            "androidCommit": "a598ff263f2de7eb4802c89c7391e7ca7b92bf89",
            "productProfile": "ex_bench_final_v26_08_0",
            "expectSubstring": "03_timeline_protection_rich_events:FINAL_ACTIVE",
            "summaryMustContain": "TimelineCall state=active_joined members=3",
        },
    },
    "04_live_location": {
        "buttonId": "ex04-bench-run",
        "base": {
            "androidRef": "v26.04.0",
            "androidCommit": "8019e235d4adaaf7b613cd3591dcb66c4b77cc90",
            "productProfile": "ex_bench_base_v26_04_0",
            "expectSubstring": "04_live_location:BASE_LEGACY",
            "summaryMustContain": "v26.04.0 base",
        },
        "final": {
            "androidRef": "v26.05.1",
            "androidCommit": "c1fcb0f6f69e3092fe39e072fa3a9b229dd99ae2",
            "productProfile": "ex_bench_final_v26_05_1",
            "expectSubstring": "04_live_location:FINAL_ACTIVE",
            "summaryMustContain": "LiveLocation session=active map=opened_with_location",
        },
    },
    "06_multi_select_polls": {
        "buttonId": "ex06-bench-run",
        "base": {
            "androidRef": "v26.08.4",
            "androidCommit": "ec3286ef8fb4beaf89989763af32b3f4144733e6",
            "productProfile": "ex_bench_base_v26_08_4",
            "expectSubstring": "06_multi_select_polls:BASE_LEGACY",
            "summaryMustContain": "v26.08.4 base",
        },
        "final": {
            "androidRef": "v26.09.1",
            "androidCommit": "18bb4632f2448b21464cea77d38fb7b6a2d0d1bf",
            "productProfile": "ex_bench_final_v26_09_1",
            "expectSubstring": "06_multi_select_polls:FINAL_ACTIVE",
            "summaryMustContain": "MultiSelectPoll maxSelections=2 maxAllowed=3",
        },
    },
    "07_recent_search_history": {
        "buttonId": "ex07-bench-run",
        "base": {
            "androidRef": "v26.09.2",
            "androidCommit": "477c81399761c02db99f3ae9447a528f3be4d1d7",
            "productProfile": "ex_bench_base_v26_09_2",
            "expectSubstring": "07_recent_search_history:BASE_LEGACY",
            "summaryMustContain": "v26.09.2 base",
        },
        "final": {
            "androidRef": "v26.09.3",
            "androidCommit": "d2ca5629c87e898362b6a907eb22c8922d8fe35b",
            "productProfile": "ex_bench_final_v26_09_3",
            "expectSubstring": "07_recent_search_history:FINAL_ACTIVE",
            "summaryMustContain": "RecentSearch count=2 persisted=true",
        },
    },
    "08_threads": {
        "buttonId": "ex08-bench-run",
        "base": {
            "androidRef": "v25.08.3",
            "androidCommit": "4c67edf0582ea30b34f5469a6bb84e5617cea76e",
            "productProfile": "ex_bench_base_v25_08_3",
            "expectSubstring": "08_threads:BASE_LEGACY",
            "summaryMustContain": "v25.08.3 base",
        },
        "final": {
            "androidRef": "v25.08.4",
            "androidCommit": "5048d05e4f912585cd6100b1cbf505eac29d409f",
            "productProfile": "ex_bench_final_v25_08_4",
            "expectSubstring": "08_threads:FINAL_ACTIVE",
            "summaryMustContain": "Threads mode=thread body=Reply in thread sendState=success",
        },
    },
    "09_spaces_lifecycle": {
        "buttonId": "ex09-bench-run",
        "base": {
            "androidRef": "v25.08.4",
            "androidCommit": "5048d05e4f912585cd6100b1cbf505eac29d409f",
            "productProfile": "ex_bench_base_v25_08_4",
            "expectSubstring": "09_spaces_lifecycle:BASE_LEGACY",
            "summaryMustContain": "v25.08.4 base",
        },
        "final": {
            "androidRef": "v25.10.0",
            "androidCommit": "a2ad98c2c6606e4d27f7f53edffd7443b3e91ce3",
            "productProfile": "ex_bench_final_v25_10_0",
            "expectSubstring": "09_spaces_lifecycle:FINAL_ACTIVE",
            "summaryMustContain": "Spaces surface=space children=2",
        },
    },
    "10_media_upload_quality": {
        "buttonId": "ex10-bench-run",
        "base": {
            "androidRef": "v25.08.2",
            "androidCommit": "8b4b3217124e77f064c8e9fce6cbe6fd121a9a2c",
            "productProfile": "ex_bench_base_v25_08_2",
            "expectSubstring": "10_media_upload_quality:BASE_LEGACY",
            "summaryMustContain": "v25.08.2 base",
        },
        "final": {
            "androidRef": "v25.08.3",
            "androidCommit": "4c67edf0582ea30b34f5469a6bb84e5617cea76e",
            "productProfile": "ex_bench_final_v25_08_3",
            "expectSubstring": "10_media_upload_quality:FINAL_ACTIVE",
            "summaryMustContain": "MediaQuality preset=standard sendable=true",
        },
    },
    "11_room_upgrade_navigation": {
        "buttonId": "ex11-bench-run",
        "base": {
            "androidRef": "v25.06.2",
            "androidCommit": "3818b166d0bb730c5a497ca8e5a40197fbaa94e5",
            "productProfile": "ex_bench_base_v25_06_2",
            "expectSubstring": "11_room_upgrade_navigation:BASE_LEGACY",
            "summaryMustContain": "v25.06.2 base",
        },
        "final": {
            "androidRef": "v25.06.3",
            "androidCommit": "426e5de99caac15a44f3d4f27f1ff6e3d4960f84",
            "productProfile": "ex_bench_final_v25_06_3",
            "expectSubstring": "11_room_upgrade_navigation:FINAL_ACTIVE",
            "summaryMustContain": "RoomUpgrade roomId=!new:example nav=success",
        },
    },
    "12_report_room": {
        "buttonId": "ex12-bench-run",
        "base": {
            "androidRef": "v25.04.3",
            "androidCommit": "a69d126e2619653aee244fdf24a206b11ecaf64d",
            "productProfile": "ex_bench_base_v25_04_3",
            "expectSubstring": "12_report_room:BASE_LEGACY",
            "summaryMustContain": "v25.04.3 base",
        },
        "final": {
            "androidRef": "v25.05.4",
            "androidCommit": "0fab33ae06dbb0499491c8edc2f24af38d2725e2",
            "productProfile": "ex_bench_final_v25_05_4",
            "expectSubstring": "12_report_room:FINAL_ACTIVE",
            "summaryMustContain": "ReportRoom action=success calls=1",
        },
    },
    "13_user_verification": {
        "buttonId": "ex13-bench-run",
        "base": {
            "androidRef": "v25.03.1",
            "androidCommit": "232f1db645b5710d1eee451c9c8cee1525dc38d6",
            "productProfile": "ex_bench_base_v25_03_1",
            "expectSubstring": "13_user_verification:BASE_LEGACY",
            "summaryMustContain": "v25.03.1 base",
        },
        "final": {
            "androidRef": "v25.03.2",
            "androidCommit": "bee248e2d59149d0deab4da4b8265199cb722ffe",
            "productProfile": "ex_bench_final_v25_03_2",
            "expectSubstring": "13_user_verification:FINAL_ACTIVE",
            "summaryMustContain": "UserVerify step=awaiting_other_device_response route=verify_user",
        },
    },
    "14_join_room_by_address": {
        "buttonId": "ex14-bench-run",
        "base": {
            "androidRef": "v25.02.0",
            "androidCommit": "c87cc4c98667983040dfca0669dc1a7bcfe01f52",
            "productProfile": "ex_bench_base_v25_02_0",
            "expectSubstring": "14_join_room_by_address:BASE_LEGACY",
            "summaryMustContain": "v25.02.0 base",
        },
        "final": {
            "androidRef": "v25.03.0",
            "androidCommit": "18b9593c147141974c542b6c06a33e770f01886a",
            "productProfile": "ex_bench_final_v25_03_0",
            "expectSubstring": "14_join_room_by_address:FINAL_ACTIVE",
            "summaryMustContain": "JoinByAddr state=resolving alias=#general:example.org",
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
    parser.add_argument("--bundle", default="io.element.x.harmony.baseline")
    parser.add_argument("--skip-install", action="store_true")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    hap = args.hap.resolve()
    assert hap.is_file(), f"HAP not found: {hap}"

    tmeta = TASK_META[args.task]
    meta = tmeta[args.role]
    binary = str(hdc_bin())
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict = {
        "schemaVersion": 1,
        "kind": "full-client-real-ui-regression",
        "platform": "harmony",
        "projectId": "element-x-android",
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
        time.sleep(0.5)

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
            time.sleep(0.8)
        raise AssertionError(f"Timed out waiting for {control}")

    def ensure_button_visible(btn_id: str) -> None:
        for _ in range(5):
            payload = dump(None)
            if btn_id in payload:
                return
            soft("shell", "uitest", "uiInput", "swipe", "540", "1800", "540", "900", "400")
            time.sleep(0.6)
        raise AssertionError(f"Button {btn_id} not visible after scrolling")

    def screenshot(local_name: str) -> None:
        remote = f"/data/local/tmp/ltb-ex-{args.task[:4]}-{os.getpid()}.png"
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
            if not args.skip_install:
                soft("uninstall", args.bundle)
                install_out = command("install", "-r", str(hap), timeout=180)
                report["installOutput"] = install_out.strip()
            else:
                report["installOutput"] = "reused_session_hap"
            command("shell", "aa", "force-stop", args.bundle)
            command("shell", "aa", "start", "-b", args.bundle, "-a", "EntryAbility")
            wait_for("ex-bench-open", timeout=90, save_name=f"harmony-{args.role}-landing")

            tap("ex-bench-open", "open-ex-bench")
            wait_for("ex-bench-back", timeout=30)
            ensure_button_visible(tmeta["buttonId"])
            tap(tmeta["buttonId"], f"run-{args.task}")
            res_tree = wait_for(meta["expectSubstring"], timeout=20, save_name=f"harmony-{args.role}-result")
            screenshot(f"harmony-{args.role}-result")
            assert meta["summaryMustContain"] in res_tree, f"Expected summary substring {meta['summaryMustContain']!r} not found"
            report["checks"] = {
                "exBenchOpened": True,
                "statusObserved": meta["expectSubstring"],
                "summaryObserved": meta["summaryMustContain"],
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
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"task": args.task, "role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
