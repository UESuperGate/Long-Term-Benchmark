#!/usr/bin/env python3
"""Run local `codex exec` + gpt-6.3-astra (medium) on 3 clean-room HarmonyOS long-horizon tasks."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from ltb_mock_server import MockServerHandle  # noqa: E402
from ltb_paths import hdc_bin  # noqa: E402
from ltb_ui_primitives import (  # noqa: E402
    HarmonyUiDriver,
    hdc_targets as _hdc_targets,
    setup_reverse_port,
    wait_emulator_ready,
)
from run_multi_project_eval import audit_generated_production, rmtree_force  # noqa: E402

ROOT = SCRIPT_DIR.parent
CODEX_EXE = Path(r"C:\Program Files\WindowsApps\OpenAI.Codex_26.1215.8310.0_x64__2p2nqsd0c76g0\app\resources\codex.exe")


def resolve_codex_exe() -> Path:
    """Resolve the current OpenAI.Codex WindowsApps executable dynamically (handles Store auto-updates)."""
    try:
        ps = subprocess.run(
            ["powershell", "-NoProfile", "-Command", "(Get-AppxPackage OpenAI.Codex).InstallLocation"],
            capture_output=True,
            text=True,
            timeout=10,
        )
        loc = ps.stdout.strip()
        if loc:
            exe = Path(loc) / "app" / "resources" / "codex.exe"
            if exe.is_file():
                return exe
    except Exception:
        pass
    winapps = Path(r"C:\Program Files\WindowsApps")
    candidates = sorted(winapps.glob("OpenAI.Codex_*/app/resources/codex.exe"), key=lambda p: p.stat().st_mtime, reverse=True)
    if candidates:
        return candidates[0]
    if CODEX_EXE.is_file():
        return CODEX_EXE
    raise FileNotFoundError("Could not locate OpenAI.Codex codex.exe under WindowsApps")
HVIGOR = Path(r"C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat")
EMU_EXE = Path(r"D:\Envs\Huawei\EmulatorRuntime\Emulator.exe")
INSTANCES_DIR = ROOT.parent / "harmony_devices"
AVD_NAME = "LTB_API23"

IGNORED_DIRS = {".git", "build", ".hvigor", "oh_modules", "node_modules", "tests", ".cxx"}

TASKS: list[dict[str, str]] = [
    {
        "projectId": "element-x-android",
        "taskId": "v050_to_v063_long_horizon",
        "shortId": "ex050",
        "baseSource": "clients/element-x-android/harmony",
        "specReq": "benchmark_projects/full_client_specs/element-x-android/v050_to_v063_long_horizon/requirement.md",
        "stripMode": "ex_050",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_01_v860_to_v930_topics_cache_autodelete_billing",
        "shortId": "tg01",
        "baseSource": "clients/telegram-android/harmony",
        "specReq": "benchmark_projects/full_client_specs/telegram-android/tg_01_v860_to_v930_topics_cache_autodelete_billing/requirement.md",
        "stripMode": "tg_01",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_06_v1061_to_v10131_business_suite_and_hashtags",
        "shortId": "tg06",
        "baseSource": "clients/telegram-android/harmony",
        "specReq": "benchmark_projects/full_client_specs/telegram-android/tg_06_v1061_to_v10131_business_suite_and_hashtags/requirement.md",
        "stripMode": "tg_06",
    },
]


def _stub_ts_methods(path: Path, replacements: dict[str, str], extra_replaces: list[tuple[str, str]] | None = None) -> None:
    """Replace specific TypeScript/ArkTS method bodies in-place while preserving exact signatures."""
    if not path.is_file():
        return
    txt = path.read_text(encoding="utf-8")
    for old, new in (extra_replaces or []):
        txt = txt.replace(old, new)
    for method_name, new_body in replacements.items():
        m = re.search(rf"(^[ \t]*{re.escape(method_name)}\([^)]*\)[^{{]*\{{)", txt, flags=re.MULTILINE)
        if not m:
            continue
        start_brace = m.end() - 1
        depth = 0
        end_brace = -1
        for i in range(start_brace, len(txt)):
            ch = txt[i]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    end_brace = i
                    break
        if end_brace > start_brace:
            txt = txt[: start_brace + 1] + f" {new_body} " + txt[end_brace:]
    path.write_text(txt, encoding="utf-8")


def _strip_telegram_for_task(dst: Path, mode: str) -> None:
    """Create a genuine clean-room base for tg_01 or tg_06 by removing target feature modules and UI pages."""
    facade_path = dst / "entry/src/main/ets/core/TelegramClientFacade.ts"
    facade_txt = facade_path.read_text(encoding="utf-8")
    pages_json = dst / "entry/src/main/resources/base/profile/main_pages.json"
    pages_list: list[str] = json.loads(pages_json.read_text(encoding="utf-8"))["src"]
    index_path = dst / "entry/src/main/ets/pages/Index.ets"
    index_txt = index_path.read_text(encoding="utf-8")

    if mode == "tg_01":
        for rel in (
            "entry/src/main/ets/core/TopicsController.ts",
            "entry/src/main/ets/core/CacheByChatsController.ts",
            "entry/src/main/ets/pages/ChatTimelinePage.ets",
            "entry/src/main/ets/pages/SettingsAndStoragePage.ets",
        ):
            p = dst / rel
            if p.exists():
                p.unlink()
        for sym in ("TopicsController", "CacheByChatsController"):
            facade_txt = re.sub(rf"import \{{ {sym} \}} from '[^']+';\r?\n", "", facade_txt)
        facade_txt = re.sub(r"\s*readonly topics: TopicsController;\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*readonly cacheByChats: CacheByChatsController;\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*this\.topics = new TopicsController\([^)]*\);\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*this\.cacheByChats = new CacheByChatsController\([^)]*\);\r?\n", "\n", facade_txt)
        pages_list = [x for x in pages_list if x not in ("pages/ChatTimelinePage", "pages/SettingsAndStoragePage")]
        index_txt = index_txt.replace("this.topicsCount = this.facade.topics.topics.length;", "this.topicsCount = 0;")
        index_txt = index_txt.replace("'ChatTimelinePage'", "'StarsAndGiftsPage'")
        index_txt = index_txt.replace("'SettingsAndStoragePage'", "'InAppBrowserPage'")
        _stub_ts_methods(
            dst / "entry/src/main/ets/core/NotificationsController.ts",
            {
                "setGlobalAutoDelete": "return false;",
                "setTopicMute": "return false;",
                "uploadRingtone": "return false;",
                "deleteRingtone": "return false;",
                "loadBillingProducts": "return false;",
                "executeBillingFlow": "return false;",
            },
            extra_replaces=[("globalAutoDeleteDays: number = 0;", "globalAutoDeleteDays: number = -1;")],
        )
        _stub_ts_methods(
            dst / "entry/src/main/ets/core/FileLoader.ts",
            {"enqueueFile": "return;"},
        )

    elif mode == "tg_06":
        for rel in (
            "entry/src/main/ets/core/BusinessSuiteController.ts",
            "entry/src/main/ets/core/HashtagAndFactCheckController.ts",
            "entry/src/main/ets/pages/BusinessSuitePage.ets",
        ):
            p = dst / rel
            if p.exists():
                p.unlink()
        for sym in ("BusinessSuiteController", "HashtagAndFactCheckController"):
            facade_txt = re.sub(rf"import \{{ {sym} \}} from '[^']+';\r?\n", "", facade_txt)
        facade_txt = re.sub(r"\s*readonly business: BusinessSuiteController;\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*readonly hashtagAndFactCheck: HashtagAndFactCheckController;\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*this\.business = new BusinessSuiteController\([^)]*\);\r?\n", "\n", facade_txt)
        facade_txt = re.sub(r"\s*this\.hashtagAndFactCheck = new HashtagAndFactCheckController\([^)]*\);\r?\n", "\n", facade_txt)
        pages_list = [x for x in pages_list if x != "pages/BusinessSuitePage"]
        index_txt = index_txt.replace("this.birthdayText = this.facade.hashtagAndFactCheck.birthdayText;", "this.birthdayText = '';")
        index_txt = re.sub(
            r"\s*this\.DrawerItem\('tg-drawer-business'[\s\S]*?\}\)\r?\n",
            "\n",
            index_txt,
        )

    facade_path.write_text(facade_txt, encoding="utf-8")
    pages_json.write_text(json.dumps({"src": pages_list}, indent=2) + "\n", encoding="utf-8")
    index_path.write_text(index_txt, encoding="utf-8")


def _strip_element_x_for_task(dst: Path) -> None:
    """Strip v050_to_v063 target features (identity reset, pinned messages, account deactivation) from full Element X."""
    index_path = dst / "entry/src/main/ets/pages/Index.ets"
    txt = index_path.read_text(encoding="utf-8")
    txt = txt.replace(
        "this.pinnedSupported=await this.client.supportsPinnedMessages();",
        "this.pinnedSupported=false;",
    )
    txt = txt.replace(
        "this.identityResetAvailable=status.identityResetAvailable===true;",
        "this.identityResetAvailable=false;",
    )
    txt = txt.replace(
        "this.accountDeactivationAvailable=await this.client.canDeactivateAccount();",
        "this.accountDeactivationAvailable=false;",
    )
    # Strip ex15/ex16/ex17 target UI/state-machine bindings so Base fails all 3 contract suites cleanly
    for old_id, new_id in (
        ("Button('Finish identity reset').id('identity-reset-finish')", "Button('Finish identity reset').id('identity-reset-finish-base')"),
        ("Button('Cancel identity reset').id('identity-reset-cancel')", "Button('Cancel identity reset').id('identity-reset-cancel-base')"),
        ("Text('Waiting for device verification').id('identity-reset-verifying')", "Text('Waiting for device verification').id('identity-reset-verifying-base')"),
        ("Button('Deactivate account').id('deactivate-submit')", "Button('Deactivate account').id('deactivate-submit-base')"),
        ("Button('Confirm deactivation').id('deactivation-confirm')", "Button('Confirm deactivation').id('deactivation-confirm-base')"),
        ("Button('Retry').id('deactivation-retry')", "Button('Retry').id('deactivation-retry-base')"),
        ("Button('Deactivate account').id('settings-deactivate-account')", "Button('Deactivate account').id('settings-deactivate-account-base')"),
        ("this.pinnedStatus='failed';", "this.pinnedStatus='base_failed';"),
        ("id('pinned-banner')", "id('pinned-banner-base')"),
        ("id('pinned-list')", "id('pinned-list-base')"),
    ):
        txt = txt.replace(old_id, new_id)
    index_path.write_text(txt, encoding="utf-8")


def _split_changed_files(candidate: Path) -> tuple[list[str], list[str]]:
    """Return (changed_production_files, changed_test_files) excluding build/cache dirs."""
    raw = subprocess.check_output(
        ["git", "status", "--porcelain=v1", "--untracked-files=all"],
        cwd=candidate,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    ignored_parts = {"build", ".gradle", ".hvigor", ".buildhome", "oh_modules", "node_modules", ".cxx", ".git"}
    test_parts = {"tests", "test", "ohostest"}
    suffixes = (".ets", ".ts", ".js", ".json5")
    prod_files: list[str] = []
    test_files: list[str] = []
    for line in raw.splitlines():
        if len(line) < 4:
            continue
        path = line[3:].strip().strip('"')
        if " -> " in path:
            path = path.split(" -> ", 1)[1].strip().strip('"')
        if path.startswith(("_benchmark_inputs/", "opencode.json")):
            continue
        parts = Path(path).parts
        lowered_parts = {p.lower() for p in parts}
        if any(p in ignored_parts or p.lower() in ignored_parts for p in parts):
            continue
        if not path.endswith(suffixes):
            continue
        if lowered_parts & test_parts:
            test_files.append(path)
        else:
            prod_files.append(path)
    return sorted(prod_files), sorted(test_files)


def _stage_candidate(task: dict[str, str], dst: Path) -> None:
    if dst.exists():
        rmtree_force(dst)
    src = ROOT / task["baseSource"]
    shutil.copytree(src, dst, ignore=lambda _d, names: {n for n in names if n in IGNORED_DIRS})
    if task["stripMode"] == "ex_050":
        _strip_element_x_for_task(dst)
    elif task["stripMode"] != "none":
        _strip_telegram_for_task(dst, task["stripMode"])

    inputs = dst / "_benchmark_inputs"
    inputs.mkdir(parents=True, exist_ok=True)
    req_src = ROOT / task["specReq"]
    (inputs / "requirement.md").write_text(req_src.read_text(encoding="utf-8"), encoding="utf-8")
    prompt = (
        f"Implement `{task['taskId']}` end-to-end in this full `{task['projectId']}` HarmonyOS ArkTS client.\n\n"
        "1. Read `_benchmark_inputs/requirement.md` carefully for the full product specification.\n"
        "2. Implement all required core logic, local persistence, and authentic ArkUI screens integrated into the app's real navigation "
        "(no Migration Bench control panels, no featureEnabled switches, no stub shortcuts).\n"
        "3. Work strictly inside this workspace.\n"
        f"4. Verify compilation with `\"{HVIGOR}\" assembleHap --no-daemon` before finishing.\n"
    )
    (inputs / "prompt.md").write_text(prompt, encoding="utf-8")


def _git_init_clean_base(dst: Path) -> None:
    for rel in ("build", ".hvigor", "entry/build", "entry/.cxx"):
        p = dst / rel
        if p.exists():
            rmtree_force(p)
    subprocess.run(["git", "init", "-q"], cwd=dst, check=True)
    subprocess.run(["git", "add", "-A"], cwd=dst, check=True)
    subprocess.run(
        ["git", "-c", "user.name=Benchmark", "-c", "user.email=bench@local", "commit", "-q", "-m", "clean-room base"],
        cwd=dst,
        check=True,
    )


def _compile_hap(project_dir: Path, log_path: Path) -> tuple[bool, Path | None]:
    proc = subprocess.run(
        [str(HVIGOR), "assembleHap", "--no-daemon"],
        cwd=project_dir,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=360,
    )
    log_path.write_text(proc.stdout + "\n" + proc.stderr, encoding="utf-8")
    hap = project_dir / "entry/build/default/outputs/default/entry-default-unsigned.hap"
    return (proc.returncode == 0 and hap.is_file()), (hap if hap.is_file() else None)


def _bundle_name(project_dir: Path) -> str:
    app_json = json.loads((project_dir / "AppScope/app.json5").read_text(encoding="utf-8"))
    return str(app_json["app"]["bundleName"])


def _hdc_targets(hdc: str) -> list[str]:
    r = subprocess.run([hdc, "list", "targets"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return [l.strip() for l in r.stdout.splitlines() if l.strip() and "[Empty]" not in l]


def _verify_hap_on_emulator(hdc: str, serial: str, hap: Path, bundle: str, out_dir: Path) -> dict[str, Any]:
    def cmd(*values: str, timeout: int = 90) -> str:
        res = subprocess.run([hdc, "-t", serial, *values], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        if res.returncode != 0 or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    try:
        HarmonyUiDriver(hdc, serial, bundle, out_dir, ROOT).ensure_unlocked()
        subprocess.run([hdc, "-t", serial, "uninstall", bundle], capture_output=True, text=True)
        cmd("install", "-r", str(hap), timeout=120)
        cmd("shell", "aa", "force-stop", bundle)
        cmd("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
        time.sleep(3.5)

        resp = cmd("shell", "uitest", "dumpLayout")
        m = re.search(r"/data/\S+\.json", resp)
        launch_layout = cmd("shell", "cat", m.group()) if m else ""
        (out_dir / "emulator_launch.json").write_text(launch_layout, encoding="utf-8")

        cmd("shell", "uitest", "screenCap", "-p", "/data/local/tmp/codex_eval_launch.png")
        launch_png = out_dir / "emulator_launch.png"
        cmd("file", "recv", "/data/local/tmp/codex_eval_launch.png", str(launch_png))

        # Cold restart check
        cmd("shell", "aa", "force-stop", bundle)
        time.sleep(1.0)
        cmd("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")
        time.sleep(2.5)
        resp2 = cmd("shell", "uitest", "dumpLayout")
        m2 = re.search(r"/data/\S+\.json", resp2)
        cold_layout = cmd("shell", "cat", m2.group()) if m2 else ""
        (out_dir / "emulator_cold.json").write_text(cold_layout, encoding="utf-8")

        return {
            "installed": True,
            "launched": len(launch_layout) > 200,
            "coldRestartSurvived": len(cold_layout) > 200,
            "launchScreenshot": str(launch_png.relative_to(ROOT)).replace("\\", "/"),
        }
    except Exception as exc:
        return {"installed": False, "error": str(exc)}
    finally:
        subprocess.run([hdc, "-t", serial, "shell", "aa", "force-stop", bundle], capture_output=True, text=True)
        subprocess.run([hdc, "-t", serial, "uninstall", bundle], capture_output=True, text=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", default="gpt-6.3-astra")
    parser.add_argument("--effort", default="medium")
    parser.add_argument("--sandbox", default="danger-full-access")
    parser.add_argument("--timeout", type=int, default=1200)
    parser.add_argument("--output", type=Path, default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_3tasks_agent_result_v1.json")
    args = parser.parse_args()

    run_id = f"codex_{args.model.replace('.', '_')}_{args.effort}_{datetime.now():%Y%m%d_%H%M%S}"
    stage_root = Path(r"D:\ltb_eval") / datetime.now().strftime("%H%M%S")
    eval_root = ROOT / "eval_runs" / run_id
    eval_root.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)

    hdc = str(hdc_bin())
    started_emu = False
    serial = ""
    results: list[dict[str, Any]] = []

    try:
        for task in TASKS:
            tid = task["taskId"]
            proj = task["projectId"]
            cand_dir = stage_root / task["shortId"]
            out_dir = eval_root / proj / tid
            out_dir.mkdir(parents=True, exist_ok=True)

            _stage_candidate(task, cand_dir)
            pre_ok, _ = _compile_hap(cand_dir, out_dir / "preflight_base_build.log")
            if not pre_ok:
                raise RuntimeError(f"Clean-room base failed preflight build for {tid}")
            _git_init_clean_base(cand_dir)

            prompt_txt = (cand_dir / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8")
            codex_cmd = [
                str(resolve_codex_exe()),
                "exec",
                "-m", args.model,
                "-c", f'model_reasoning_effort="{args.effort}"',
                "-s", args.sandbox,
                "-C", str(cand_dir),
                "--json",
                "-o", str(out_dir / "last_message.txt"),
                "-",
            ]
            t0 = time.monotonic()
            timed_out = False
            try:
                proc = subprocess.run(
                    codex_cmd,
                    input=prompt_txt,
                    capture_output=True,
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    timeout=args.timeout,
                )
                agent_exit = proc.returncode
                (out_dir / "codex-events.jsonl").write_text(proc.stdout + "\n" + proc.stderr, encoding="utf-8")
            except subprocess.TimeoutExpired as exc:
                timed_out = True
                agent_exit = -1
                out_text = (exc.stdout.decode("utf-8", errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or ""))
                err_text = (exc.stderr.decode("utf-8", errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or ""))
                (out_dir / "codex-events.jsonl").write_text(out_text + "\n" + err_text, encoding="utf-8")
            duration = round(time.monotonic() - t0, 2)

            # Archive patch (including newly created files, excluding _benchmark_inputs and build artifacts)
            subprocess.run(["git", "add", "-N", "entry/src", "AppScope"], cwd=cand_dir, capture_output=True)
            patch_proc = subprocess.run(["git", "diff", "--binary", "--", "entry/src", "AppScope"], cwd=cand_dir, capture_output=True)
            (out_dir / "arkts-agent.patch").write_bytes(patch_proc.stdout)

            changed_files, changed_test_files = _split_changed_files(cand_dir)
            gen_audit = audit_generated_production(cand_dir, changed_files)

            # L1 Build & Packaging
            l1_ok, hap_path = _compile_hap(cand_dir, out_dir / "final_build.log")
            hap_sha = hashlib.sha256(hap_path.read_bytes()).hexdigest() if hap_path else None

            # L2 Code Integration
            l2_ok = bool(changed_files) and bool(gen_audit["passed"])

            # L3-L5 Emulator launch + cold restart check if L1 compiled
            emu_res: dict[str, Any] = {"skipped": True, "reason": "L1 compile failed"}
            if l1_ok and hap_path is not None:
                with MockServerHandle("127.0.0.1", 18080):
                    targets = _hdc_targets(hdc)
                    if not targets:
                        subprocess.Popen(
                            [str(EMU_EXE), "-start", AVD_NAME, "-instancePath", str(INSTANCES_DIR), "-bootmode", "snapshot", "-hdcPort", "15555"],
                            stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL,
                        )
                        started_emu = True
                        serial = wait_emulator_ready(hdc, timeout_s=150)
                    else:
                        serial = targets[0]
                    setup_reverse_port(hdc, serial, 18080)
                    emu_res = _verify_hap_on_emulator(hdc, serial, hap_path, _bundle_name(cand_dir), out_dir)

            results.append({
                "projectId": proj,
                "taskId": tid,
                "model": args.model,
                "reasoningEffort": args.effort,
                "agentExit": agent_exit,
                "timedOut": timed_out,
                "durationSeconds": duration,
                "changedProductionFiles": changed_files,
                "changedCount": len(changed_files),
                "changedTestFiles": changed_test_files,
                "changedTestCount": len(changed_test_files),
                "L1_buildPassed": l1_ok,
                "hapSha256": hap_sha,
                "L2_codeIntegrationPassed": l2_ok,
                "L2_auditIssues": gen_audit["issues"],
                "emulatorSmoke": emu_res,
                "artifactsDir": str(out_dir.relative_to(ROOT)).replace("\\", "/"),
            })
            args.output.write_text(json.dumps({
                "schemaVersion": 1,
                "kind": "codex-agent-eval",
                "runId": run_id,
                "model": args.model,
                "reasoningEffort": args.effort,
                "tasksCount": len(results),
                "l1PassedCount": sum(1 for r in results if r["L1_buildPassed"]),
                "l2PassedCount": sum(1 for r in results if r["L2_codeIntegrationPassed"]),
                "tasks": results,
            }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

            if cand_dir.exists():
                rmtree_force(cand_dir)

        summary = {
            "schemaVersion": 1,
            "kind": "codex-agent-eval",
            "runId": run_id,
            "model": args.model,
            "reasoningEffort": args.effort,
            "tasksCount": len(results),
            "l1PassedCount": sum(1 for r in results if r["L1_buildPassed"]),
            "l2PassedCount": sum(1 for r in results if r["L2_codeIntegrationPassed"]),
            "tasks": results,
        }
        args.output.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(json.dumps({
            "runId": run_id,
            "tasksCount": summary["tasksCount"],
            "l1PassedCount": summary["l1PassedCount"],
            "l2PassedCount": summary["l2PassedCount"],
            "durations": {r["taskId"]: r["durationSeconds"] for r in results},
        }, indent=2))
        return 0
    finally:
        if started_emu:
            subprocess.run([str(EMU_EXE), "-stop", AVD_NAME], capture_output=True, text=True, timeout=60)
        if stage_root.exists():
            rmtree_force(stage_root)
        ltb_eval = Path(r"D:\ltb_eval")
        if ltb_eval.exists() and not any(ltb_eval.iterdir()):
            ltb_eval.rmdir()


if __name__ == "__main__":
    raise SystemExit(main())
