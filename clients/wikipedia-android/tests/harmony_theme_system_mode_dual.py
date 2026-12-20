"""Wikipedia HarmonyOS P0 system-mode transitions verification (`theme.system-mode-transitions`).

Installs gated HAP (`org.wikipedia.harmony.baseline`), skips onboarding if shown, confirms
`settings-theme` is `system`, toggles HarmonyOS system Light -> Dark -> Light via
`com.huawei.hmos.settings` Display & Brightness (`浅色` / `深色`), brings Wikipedia back to
foreground to trigger `EntryAbility.onConfigurationUpdate` (`Runtime.configureDark`), verifies
rendered theme colors transition between Light (`#FFFFFFFF`/`#FFF8F9FA`) and Dark (`#FF202122`/
`#FF27292D`), verifies cold persistence of `theme === 'system'`, restores Light mode, and
uninstalls cleanly (never copying HAP binary into audits/).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", default="127.0.0.1:5555")
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--project", type=Path, default=ROOT / "clients/wikipedia-android/harmony")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    binary = str(hdc_bin())
    bundle = "org.wikipedia.harmony.baseline"
    project = args.project.resolve()
    hap = project / "entry/build/default/outputs/default/entry-default-unsigned.hap"
    receipt_path = project / ".benchmark-build-receipt.json"
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    assert any(item["sha256"] == digest for item in receipt["artifacts"]), "HAP sha256 mismatch against receipt"

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "shared-client-real-ui-regression",
        "platform": "harmony",
        "feature": "theme-system-mode-transitions-dual",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "android-theme-system-mode-20261217-v3",
        "behaviors": {
            "systemThemeSelected": False,
            "nightModeTransitionApplied": False,
            "lightModeTransitionRestored": False,
            "coldPersistVerified": False,
        },
        "steps": [],
        "passed": False,
        "verdict": "FAIL",
        "artifact": {
            "sha256": digest,
            "bytes": hap.stat().st_size,
            "rebuildPath": str(hap.relative_to(ROOT)).replace("\\", "/"),
            "copiedToEvidence": False,
        },
    }

    def command(*values: str, timeout: int = 90) -> str:
        res = subprocess.run(
            [binary, "-t", args.serial, *values],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        if res.returncode or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> str:
        for _ in range(5):
            resp = command("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = command("shell", "cat", m.group())
                command("shell", "rm", "-f", m.group())
                (out / f"{name}.json").write_text(payload, encoding="utf-8")
                return payload
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed: {name}")

    def attributes(payload: str) -> list[dict[str, str]]:
        def walk(node: dict[str, object]):
            yield node.get("attributes", {})  # type: ignore[misc]
            for child in node.get("children", []):  # type: ignore[attr-defined]
                yield from walk(child)

        return list(walk(json.loads(payload)))  # type: ignore[arg-type]

    def wait_for(control: str, name: str, timeout: int = 45) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if any(a.get("id") == control or a.get("text") == control for a in attributes(payload)):
                return payload
            if any(a.get("id") == "onboarding-skip" and a.get("visible") == "true" for a in attributes(payload)):
                res = tap_control(binary, args.serial, "onboarding-skip", f"{name}-skip", out / f"{name}-skip.json")
                report["steps"].append(res)
            time.sleep(1)
        raise AssertionError(f"Timed out waiting for {control}")

    def cap(name: str) -> None:
        command("shell", "uitest", "screenCap", "-p", "/data/local/tmp/wiki-systheme.png")
        command("file", "recv", "/data/local/tmp/wiki-systheme.png", str(out / f"{name}.png"))
        command("shell", "rm", "-f", "/data/local/tmp/wiki-systheme.png")

    def background_palette(payload: str) -> list[str]:
        colors = []
        for a in attributes(payload):
            bg = (a.get("backgroundColor") or "").upper()
            if bg and bg not in ("#00000000", "#FFFFFFFF" if False else ""):
                if bg in ("#FFFFFFFF", "#FFF8F9FA", "#FF202122", "#FF27292D", "#FF000000"):
                    colors.append(bg)
        return colors

    def set_system_dark(dark: bool, tag: str) -> str:
        command("shell", "aa", "force-stop", "com.huawei.hmos.settings")
        time.sleep(0.8)
        command("shell", "aa", "start", "-b", "com.huawei.hmos.settings", "-a", "com.huawei.hmos.settings.MainAbility")
        time.sleep(2.2)
        wait_for("display_settings", f"{tag}-settings-home", timeout=25)
        res = tap_control(binary, args.serial, "display_settings", f"{tag}-open-display", out / f"{tag}-disp-before.json")
        report["steps"].append(res)
        time.sleep(1.5)
        wait_for("Setting.Display.display_setting.dark_mode", f"{tag}-display-screen", timeout=25)
        # Tap Light ('浅色', left card ~300,950) or Dark ('深色', right card ~780,950)
        cx = "780" if dark else "300"
        command("shell", "uitest", "uiInput", "click", cx, "950")
        time.sleep(2.0)
        d_payload = dump(f"{tag}-after-toggle")
        status_rows = [a for a in attributes(d_payload) if a.get("id") == "Setting.Display.display_setting.dark_mode.result"]
        status_text = status_rows[0].get("text", "") if status_rows else ""
        report[f"systemModeStatus_{tag}"] = status_text
        if dark:
            assert "开启" in status_text, f"Expected Dark mode enabled, got {status_text!r}"
        else:
            assert "关闭" in status_text, f"Expected Light mode restored, got {status_text!r}"
        return status_text

    def read_settings() -> dict[str, object]:
        remote = f"/data/app/el2/100/base/{bundle}/haps/entry/files/library.json"
        return json.loads(command("shell", "cat", remote)).get("settings", {})

    lease = lock_path("ltb-arkts-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command("uninstall", bundle)
            except Exception:
                pass
            set_system_dark(False, "init-light")
            command("install", str(hap))
            command("shell", "aa", "force-stop", bundle)
            command("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
            light_home = wait_for("home-search", "01-light-home", timeout=45)
            light_colors = background_palette(light_home)
            report["lightColors"] = sorted(set(light_colors))
            assert any(c in ("#FFFFFFFF", "#FFF8F9FA") for c in light_colors), light_colors
            cap("01-light-home")

            # Verify Settings -> theme is 'system' and explicitly save it
            report["steps"].append(tap_control(binary, args.serial, "nav-more", "open-more", out / "02-more.json"))
            report["steps"].append(tap_control(binary, args.serial, "settings", "open-settings", out / "03-settings.json"))
            wait_for("settings-theme", "04-settings-screen", timeout=25)
            report["steps"].append(tap_control(binary, args.serial, "save-settings", "save-system-theme", out / "05-save.json"))
            wait_for("Settings saved", "06-saved", timeout=20)
            saved_settings = read_settings()
            assert saved_settings.get("theme") == "system", saved_settings
            report["behaviors"]["systemThemeSelected"] = True

            # Transition system to Dark mode and resume Wikipedia in foreground
            set_system_dark(True, "dark")
            command("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
            time.sleep(2.0)
            dark_ui = dump("07-dark-wiki")
            dark_colors = background_palette(dark_ui)
            report["darkColors"] = sorted(set(dark_colors))
            assert any(c in ("#FF202122", "#FF27292D") for c in dark_colors), dark_colors
            cap("07-dark-wiki")
            report["behaviors"]["nightModeTransitionApplied"] = True

            # Restore system Light mode and resume Wikipedia in foreground
            set_system_dark(False, "restore-light")
            command("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
            time.sleep(2.0)
            restored_ui = dump("08-restored-light-wiki")
            restored_colors = background_palette(restored_ui)
            report["restoredLightColors"] = sorted(set(restored_colors))
            assert any(c in ("#FFFFFFFF", "#FFF8F9FA") for c in restored_colors), restored_colors
            cap("08-restored-light-wiki")
            report["behaviors"]["lightModeTransitionRestored"] = True

            # Cold restart and verify theme='system' persisted
            command("shell", "aa", "force-stop", bundle)
            time.sleep(0.8)
            command("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
            wait_for("home-search", "09-cold-restart", timeout=35)
            cold_settings = read_settings()
            assert cold_settings.get("theme") == "system", cold_settings
            report["behaviors"]["coldPersistVerified"] = True

            report["passed"] = True
            report["verdict"] = "PASS"
        except Exception as exc:
            report["error"] = str(exc)
            try:
                dump("failure")
                cap("failure")
            except Exception:
                pass
            raise
        finally:
            try:
                set_system_dark(False, "cleanup-light")
            except Exception:
                pass
            try:
                command("shell", "aa", "force-stop", bundle)
                command("shell", "aa", "force-stop", "com.huawei.hmos.settings")
            except Exception:
                pass
            try:
                command("uninstall", bundle)
                report["cleanupUninstalled"] = True
            except Exception as exc:
                report["cleanupWarning"] = str(exc)
            (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "behaviors": report["behaviors"]}, indent=2))


if __name__ == "__main__":
    main()
