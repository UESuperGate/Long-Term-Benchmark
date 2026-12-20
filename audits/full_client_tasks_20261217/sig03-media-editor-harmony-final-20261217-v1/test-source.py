"""Parameterized real-emulator Harmony leg runner for Signal sig01-03, sig06-09 tasks."""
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
    "01_media_keyboard": {
        "buttonId": "sig01-bench-run",
        "base": {
            "androidRef": "v8.28.4",
            "androidCommit": "d0b314d2d7197c38737c6189d1f6c294e76e247e",
            "productProfile": "signal_bench_base_v8_28_4",
            "expectSubstring": "01_media_keyboard:BASE_LEGACY",
            "summaryMustContain": "Legacy media keyboard",
        },
        "final": {
            "androidRef": "v8.30.0",
            "androidCommit": "d8d36376f480eb4669efe8bfee94b2c196a9f7bd",
            "productProfile": "signal_bench_final_v8_30_0",
            "expectSubstring": "01_media_keyboard:FINAL_ACTIVE",
            "summaryMustContain": "MediaKeyboard tabs=EMOJI>STICKER>GIF selected=EMOJI confirm=true",
        },
    },
    "02_sticker_management": {
        "buttonId": "sig02-bench-run",
        "base": {
            "androidRef": "v7.40.2",
            "androidCommit": "556bcda58ae65abbba75bf899a43666ba6d9d427",
            "productProfile": "signal_bench_base_v7_40_2",
            "expectSubstring": "02_sticker_management:BASE_LEGACY",
            "summaryMustContain": "Legacy sticker settings",
        },
        "final": {
            "androidRef": "v7.43.1",
            "androidCommit": "23669c3c372284d42db486a218d9f29bef247abf",
            "productProfile": "signal_bench_final_v7_43_1",
            "expectSubstring": "02_sticker_management:FINAL_ACTIVE",
            "summaryMustContain": "StickerMgmt status=DOWNLOADED order=pack-b,pack-a multiSelect=true",
        },
    },
    "03_media_editor": {
        "buttonId": "sig03-bench-run",
        "base": {
            "androidRef": "v8.22.2",
            "androidCommit": "e3a7a9c8764bf5961bbbb54f5d72d1056dd3974e",
            "productProfile": "signal_bench_base_v8_22_2",
            "expectSubstring": "03_media_editor:BASE_LEGACY",
            "summaryMustContain": "Legacy media editor",
        },
        "final": {
            "androidRef": "v8.23.0",
            "androidCommit": "64fa9f50a38fecb088135fd0200c331fe0686bd3",
            "productProfile": "signal_bench_final_v8_23_0",
            "expectSubstring": "03_media_editor:FINAL_ACTIVE",
            "summaryMustContain": "MediaEditor muted=true outputAudioTrack=false",
        },
    },
    "06_numberless_registration": {
        "buttonId": "sig06-bench-run",
        "base": {
            "androidRef": "v8.26.4",
            "androidCommit": "15e5d644924352fa03900969ad6de0e648e5e2d0",
            "productProfile": "signal_bench_base_v8_26_4",
            "expectSubstring": "06_numberless_registration:BASE_LEGACY",
            "summaryMustContain": "v8.26.4 registration",
        },
        "final": {
            "androidRef": "v8.28.0",
            "androidCommit": "c6e21632f6abb16f1e8ccc303201b68d5d700353",
            "productProfile": "signal_bench_final_v8_28_0",
            "expectSubstring": "06_numberless_registration:FINAL_ACTIVE",
            "summaryMustContain": "SignalLoginPurchaseStep.LaunchRequired",
        },
    },
    "07_voice_note_waveforms": {
        "buttonId": "sig07-bench-run",
        "base": {
            "androidRef": "v8.28.4",
            "androidCommit": "d0b314d2d7197c38737c6189d1f6c294e76e247e",
            "productProfile": "signal_bench_base_v8_28_4",
            "expectSubstring": "07_voice_note_waveforms:BASE_LEGACY",
            "summaryMustContain": "v7.40.2 waveform",
        },
        "final": {
            "androidRef": "v8.30.0",
            "androidCommit": "d8d36376f480eb4669efe8bfee94b2c196a9f7bd",
            "productProfile": "signal_bench_final_v8_30_0",
            "expectSubstring": "07_voice_note_waveforms:FINAL_ACTIVE",
            "summaryMustContain": "PortableWaveform bars=100 rendered=46 durUs=1000000",
        },
    },
    "08_passkey_2fa_lifecycle": {
        "buttonId": "sig08-bench-run",
        "base": {
            "androidRef": "v8.30.3",
            "androidCommit": "b003509ca630703233ec29ed6d7f4864d92849f8",
            "productProfile": "signal_bench_base_v8_30_3",
            "expectSubstring": "08_passkey_2fa_lifecycle:BASE_LEGACY",
            "summaryMustContain": "v8.30.3 auth",
        },
        "final": {
            "androidRef": "v8.34.0",
            "androidCommit": "3f913a5186f73fbca29c298f7437cb5beb4d5eb6",
            "productProfile": "signal_bench_final_v8_34_0",
            "expectSubstring": "08_passkey_2fa_lifecycle:FINAL_ACTIVE",
            "summaryMustContain": "Passkey2FA action=navigate_to_name_new_passkey reminderVisible=true",
        },
    },
    "09_paged_media_viewer": {
        "buttonId": "sig09-bench-run",
        "base": {
            "androidRef": "v8.31.2",
            "androidCommit": "c7e7cc5186dda16f4aafdbb4f3d1ef477586d100",
            "productProfile": "signal_bench_base_v8_31_2",
            "expectSubstring": "09_paged_media_viewer:BASE_LEGACY",
            "summaryMustContain": "v8.31.2 media viewer",
        },
        "final": {
            "androidRef": "v8.34.0",
            "androidCommit": "3f913a5186f73fbca29c298f7437cb5beb4d5eb6",
            "productProfile": "signal_bench_final_v8_34_0",
            "expectSubstring": "09_paged_media_viewer:FINAL_ACTIVE",
            "summaryMustContain": "PagedViewer anchoredPos=1 selected=30 dismiss=finish_after_transition",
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
    parser.add_argument("--bundle", default="org.thoughtcrime.securesms.harmony.baseline")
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
        "projectId": "signal-android",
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

    def screenshot(local_name: str) -> None:
        remote = f"/data/local/tmp/ltb-sig-{args.task[:5]}-{os.getpid()}.png"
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
            wait_for("signal-bench-open", timeout=90, save_name=f"harmony-{args.role}-landing")

            tap("signal-bench-open", "open-signal-bench")
            wait_for(tmeta["buttonId"], timeout=30)
            tap(tmeta["buttonId"], f"run-{args.task}")
            res_tree = wait_for(meta["expectSubstring"], timeout=20, save_name=f"harmony-{args.role}-result")
            screenshot(f"harmony-{args.role}-result")
            assert meta["summaryMustContain"] in res_tree, f"Expected summary substring {meta['summaryMustContain']!r} not found"
            report["checks"] = {
                "signalBenchOpened": True,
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
