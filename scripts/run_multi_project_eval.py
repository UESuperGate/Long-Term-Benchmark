#!/usr/bin/env python3
"""Calibrate and evaluate namespaced Android/ArkTS benchmark projects."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shlex
import shutil
import signal
import stat
import subprocess
import sys
import time
from contextlib import contextmanager, nullcontext
from datetime import datetime
from pathlib import Path
from typing import Any

if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from cleanup_emulator_apps import cleanup_task_apps  # noqa: E402
from ltb_checkpoints import score_checkpoints  # noqa: E402
from ltb_paths import android_sdk, hvigorw, java_home, ohpm_bin_dir, openharmony_sdk  # noqa: E402
import ltb_filelock as fcntl
from ltb_filelock import lock_path


ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / "benchmark_projects"
MODEL = "aisecurity-deepseek/deepseek-v4.1-flash"
HISTORICAL_MODELS = ("minimax-token-plan/MiniMax-M3",)
MIN_FREE_BYTES = 8 * 1024**3
BUILD_LOCK = lock_path("long-term-benchmark-android-full-build.lock")


def load(path: Path) -> dict[str, Any]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict):
        raise ValueError(f"{path}: expected a JSON object")
    return value


def project_entry(project_id: str) -> tuple[Path, dict[str, Any]]:
    registry = load(REGISTRY / "catalog.json")
    rows = [row for row in registry["projects"] if row.get("projectId") == project_id]
    if len(rows) != 1:
        raise ValueError(f"unknown or duplicate project: {project_id}")
    path = REGISTRY / rows[0]["catalog"]
    return path.parent, load(path)


def public_transitions(contract: dict[str, Any], public_case_ids: list[str] | None = None) -> dict[str, Any]:
    """Public scenarios. With [public_case_ids], only those example scenarios are exposed; the rest stay hidden."""
    description = "Public scenarios; evaluator expected observations and bindings are private."
    if public_case_ids is not None:
        description = ("Example scenarios only. The evaluator also scores hidden scenarios covering the whole requirement; "
                       "expected observations and bindings are private.")
    payload: dict[str, Any] = {
        "schemaVersion": 1,
        "taskId": contract["taskId"],
        "description": description,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        payload["checkpoints"] = [
            {
                "checkpointId": cp["checkpointId"],
                "order": cp["order"],
                "title": cp["title"],
                "description": cp["description"],
            }
            for cp in contract["checkpoints"]
        ]
    public_cases = []
    for case in contract["cases"]:
        if public_case_ids is not None and case["caseId"] not in public_case_ids:
            continue
        item: dict[str, Any] = {
            "caseId": case["caseId"],
            "functionalArea": case.get("functionalArea"),
        }
        if case.get("checkpointId"):
            item["checkpointId"] = case["checkpointId"]
        item["given"] = case["given"]
        item["event"] = case["event"]
        item["invariants"] = case.get("invariants", [])
        public_cases.append(item)
    payload["cases"] = public_cases
    return payload


def environment(overrides: dict[str, str] | None = None) -> dict[str, str]:
    """Build a child-process env. Existing shell exports win over discovered defaults."""
    env = os.environ.copy()
    jdk = Path(env["JAVA_HOME"]) if env.get("JAVA_HOME") else java_home()
    sdk = Path(env["ANDROID_HOME"]) if env.get("ANDROID_HOME") else (
        Path(env["ANDROID_SDK_ROOT"]) if env.get("ANDROID_SDK_ROOT") else android_sdk()
    )
    oh_sdk = Path(env["DEVECO_SDK_HOME"]) if env.get("DEVECO_SDK_HOME") else (
        Path(env["OHOS_BASE_SDK_HOME"]) if env.get("OHOS_BASE_SDK_HOME") else openharmony_sdk()
    )
    hvigor = Path(env["HVIGORW"]) if env.get("HVIGORW") else hvigorw()
    ohpm_dir = ohpm_bin_dir()
    env.setdefault("JAVA_HOME", str(jdk))
    env.setdefault("ANDROID_HOME", str(sdk))
    env.setdefault("ANDROID_SDK_ROOT", str(sdk))
    env.setdefault("DEVECO_SDK_HOME", str(oh_sdk))
    env.setdefault("OHOS_BASE_SDK_HOME", str(oh_sdk))
    env.setdefault("HVIGORW", str(hvigor))
    path_prefix = [str(jdk / "bin"), str(sdk / "platform-tools"), str(hvigor.parent)]
    if ohpm_dir is not None:
        path_prefix.append(str(ohpm_dir))
    env["PATH"] = os.pathsep.join([*path_prefix, env.get("PATH", "")])
    if overrides:
        # Ignore machine-absolute JAVA_HOME overrides; prefer shell / discovered JDK.
        cleaned = {
            key: str(value)
            for key, value in overrides.items()
            if not (key == "JAVA_HOME" and str(value).startswith("/Applications/DevEco-Studio.app/"))
        }
        env.update(cleaned)
        if "JAVA_HOME" in cleaned:
            env["PATH"] = os.pathsep.join([str(Path(cleaned["JAVA_HOME"]) / "bin"), env["PATH"]])
    return env


def require_space(path: Path) -> None:
    probe = path
    while not probe.exists():
        probe = probe.parent
    free = shutil.disk_usage(probe).free
    if free < MIN_FREE_BYTES:
        raise RuntimeError(f"only {free} bytes free; at least {MIN_FREE_BYTES} required")


@contextmanager
def build_slot(platform: str, path: Path):
    require_space(path)
    if platform != "android":
        yield
        return
    with BUILD_LOCK.open("a") as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)
        try:
            require_space(path)
            yield
        finally:
            fcntl.flock(stream, fcntl.LOCK_UN)


def command_owns_android_build_lock(platform: str, command: list[str]) -> bool:
    """Return true when the invoked wrapper already serializes the heavy build."""
    if platform != "android":
        return False
    if str(BUILD_LOCK) in command:
        return True
    for part in command[1:]:
        path = Path(part)
        if not path.is_file():
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        if str(BUILD_LOCK) in text and "flock" in text:
            return True
    return False


def run_logged(
    command: list[str],
    cwd: Path,
    log: Path,
    timeout: int,
    extra_env: dict[str, str] | None = None,
) -> int:
    log.parent.mkdir(parents=True, exist_ok=True)
    env = environment(extra_env)
    if command and command[0] in {"python", "python3"}:
        command = [sys.executable, *command[1:]]
    elif os.name == "nt" and command and command[0] == "opencode":
        resolved = shutil.which("opencode")
        if resolved:
            native_exe = Path(resolved).parent / "node_modules/opencode-ai/bin/opencode.exe"
            command = [str(native_exe if native_exe.is_file() else Path(resolved)), *command[1:]]
    env.setdefault("PYTHONUTF8", "1")
    opencode_xdg = ROOT.parent / ".tools" / "opencode-xdg"
    opencode_cfg = opencode_xdg / "opencode" / "opencode.json"
    if opencode_cfg.is_file():
        env.setdefault("XDG_CONFIG_HOME", str(opencode_xdg))
        env.setdefault("OPENCODE_CONFIG", str(opencode_cfg))
    env["PWD"] = str(cwd)
    with log.open("w", encoding="utf-8") as stream:
        process = subprocess.Popen(
            command,
            cwd=cwd,
            env=env,
            stdin=subprocess.DEVNULL,
            stdout=stream,
            stderr=subprocess.STDOUT,
            text=True,
            start_new_session=True,
        )
        try:
            return process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            terminate_process_tree(process)
            try:
                process.wait(timeout=15)
            except subprocess.TimeoutExpired:
                terminate_process_tree(process, force=True)
                process.wait()
            stream.write(json.dumps({"type": "timeout", "seconds": timeout}) + "\n")
            return 124
        except BaseException:
            terminate_process_tree(process)
            try:
                process.wait(timeout=15)
            except subprocess.TimeoutExpired:
                terminate_process_tree(process, force=True)
                process.wait()
            raise


def terminate_process_tree(process: subprocess.Popen, force: bool = False) -> None:
    if process.poll() is not None:
        return
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True, check=False)
    else:
        os.killpg(process.pid, signal.SIGKILL if force else signal.SIGTERM)


def expand(command: list[str], values: dict[str, Path | str]) -> list[str]:
    return [part.format_map({key: str(value) for key, value in values.items()}) for part in command]


def validate_report(
    path: Path,
    task_id: str,
    platform: str,
    role: str,
    contract: dict[str, Any] | None = None,
) -> dict[str, Any]:
    report = load(path)
    errors: list[str] = []
    for key, expected in (
        ("taskId", task_id),
        ("platform", platform),
        ("role", role),
    ):
        if report.get(key) != expected:
            errors.append(f"{key}: expected {expected!r}, got {report.get(key)!r}")
    if report.get("observationMode") not in {
        "runtime_state_transition",
        "api37_art_runtime_state_transition",
        "api23_arkvm_runtime_state_transition",
    }:
        errors.append(f"observationMode: unexpected value {report.get('observationMode')!r}")
    rows = report.get("semantic", {}).get("cases", [])
    if not isinstance(rows, list) or not rows:
        errors.append("semantic.cases must be non-empty")
        rows = []
    indexed: dict[str, dict[str, Any]] = {}
    for row in rows:
        case_id = row.get("caseId")
        if not isinstance(case_id, str) or not case_id or case_id in indexed:
            errors.append(f"invalid or duplicate caseId {case_id!r}")
            continue
        indexed[case_id] = row
        if row.get("status") not in {"pass", "fail", "not_scored"}:
            errors.append(f"invalid status for {case_id}")
        if row.get("status") in {"pass", "fail"} and len(row.get("checkpoints", [])) < 2:
            errors.append(f"{case_id}: missing before/after checkpoints")
        if row.get("status") in {"pass", "fail"} and not row.get("productionSources"):
            errors.append(f"{case_id}: missing production source provenance")
    if contract is not None:
        expected = {case["caseId"]: case["traceDigest"] for case in contract["cases"]}
        if set(indexed) != set(expected):
            errors.append("semantic case IDs differ from canonical contract")
        for case_id in set(indexed) & set(expected):
            if indexed[case_id].get("traceDigest") != expected[case_id]:
                errors.append(f"{case_id}: traceDigest differs from canonical contract")
    statuses = [row.get("status") for row in indexed.values()]
    if role == "base" and any(status != "fail" for status in statuses):
        errors.append("base polarity must be all fail with no unscored rows")
    if role == "final" and any(status != "pass" for status in statuses):
        errors.append("final polarity must be all pass with no unscored rows")
    if contract is not None and isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, _ = score_checkpoints(contract["checkpoints"], rows)
        reported_cp_summary = report.get("semantic", {}).get("checkpointSummary")
        if reported_cp_summary is not None and reported_cp_summary != cp_summary:
            errors.append("semantic.checkpointSummary disagrees with scored cases")
        if role == "base" and (cp_summary["passed"] != 0 or cp_summary["failed"] != cp_summary["total"]):
            errors.append("base checkpoint polarity must be 0/M passed and M/M failed")
        if role == "final" and cp_summary["passed"] != cp_summary["total"]:
            errors.append("final checkpoint polarity must be M/M passed")
    if role == "agent":
        for metric in ("codeGeneration", "compile"):
            if not isinstance(report.get(metric, {}).get("passed"), bool):
                errors.append(f"agent {metric}.passed must be boolean")
        compile_passed = report.get("compile", {}).get("passed")
        if compile_passed is True and any(status == "not_scored" for status in statuses):
            errors.append("compiled agent report contains unscored rows")
        if compile_passed is False and any(status != "not_scored" for status in statuses):
            errors.append("compile-failed agent report must leave every semantic row not_scored")
    return {"valid": not errors, "errors": errors, "report": report}


def compile_failed_agent_report(
    task_id: str,
    platform: str,
    contract: dict[str, Any],
    generated_files: list[str],
    generation_audit: dict[str, Any],
    visible_build: list[str],
) -> dict[str, Any]:
    cases = []
    for case in contract["cases"]:
        row: dict[str, Any] = {
            "caseId": case["caseId"],
            "traceDigest": case["traceDigest"],
            "status": "not_scored",
            "reason": "candidate_compile_failure",
            "checkpoints": [],
            "productionSources": [],
        }
        if case.get("checkpointId"):
            row["checkpointId"] = case["checkpointId"]
        cases.append(row)
    semantic_payload: dict[str, Any] = {
        "passed": 0,
        "failed": 0,
        "notScored": len(cases),
        "total": len(cases),
        "cases": cases,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], cases)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps
    return {
        "schemaVersion": 1,
        "taskId": task_id,
        "platform": platform,
        "role": "agent",
        "observationMode": "runtime_state_transition",
        "codeGeneration": {
            "passed": generation_audit["passed"],
            "changedProductionFiles": generated_files,
            "auditIssues": generation_audit["issues"],
        },
        "compile": {"passed": False, "command": shlex.join(visible_build)},
        "semantic": semantic_payload,
        "diagnostics": {
            "sourceObserver": False,
            "adapter": "not_started",
            "transport": "not_started",
            "setupError": "candidate_compile_failure",
        },
    }


def rmtree_force(path: Path) -> None:
    def _onexc(func, target, _exc):
        os.chmod(target, stat.S_IWRITE)
        func(target)

    shutil.rmtree(path, onexc=_onexc)


def copy_candidate(source: Path, destination: Path) -> None:
    if destination.exists():
        rmtree_force(destination)

    def ignored(_: str, names: list[str]) -> set[str]:
        evaluator_owned = {
            ".benchmark-evaluator", "evaluator", "evaluator-src", "results", "provenance", "verification",
        }
        generated = {".git", ".gradle", ".hvigor", "build", "oh_modules", "node_modules"}
        return {name for name in names if name in evaluator_owned | generated}

    shutil.copytree(source, destination, ignore=ignored)


def sanitize_candidate(candidate: Path, platform: str) -> None:
    """Remove calibration-only wiring before the clean-room base commit."""
    if platform != "arkts":
        return
    entry = candidate / "entry/src/main/ets/entryability/EntryAbility.ets"
    if not entry.is_file():
        return
    text = entry.read_text(encoding="utf-8")
    if "SemanticProbe" not in text and "LTB_RUNTIME" not in text:
        return
    entry.write_text(
        """import { UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want): void {
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}
""",
        encoding="utf-8",
    )


def opencode_config(candidate: Path, build_command: list[str]) -> dict[str, Any]:
    root = str(candidate.resolve())
    paths = {"*": "allow", "/*": "deny", f"{root}/*": "allow"}
    edit = dict(paths)
    for pattern in (
        "_benchmark_inputs/*", "_benchmark_inputs/**",
        f"{root}/_benchmark_inputs/*", f"{root}/_benchmark_inputs/**",
        ".benchmark-scaffold/*", ".benchmark-scaffold/**",
        f"{root}/.benchmark-scaffold/*", f"{root}/.benchmark-scaffold/**",
    ):
        edit[pattern] = "deny"
    shell = {
        "*": "deny",
        "pwd": "allow",
        "ls": "allow",
        "git status --short": "allow",
        "git diff --stat": "allow",
        shlex.join(build_command): "allow",
    }
    return {
        "$schema": "https://opencode.ai/config.json",
        "agent": {"explore": {"steps": 12, "prompt": "Explore only this candidate directory."}},
        "permission": {
            "*": "deny",
            "read": paths,
            "edit": edit,
            "glob": paths,
            "grep": "allow",
            "list": paths,
            "task": "allow",
            "webfetch": "deny",
            "websearch": "deny",
            "external_directory": "deny",
            "shell": shell,
            "bash": shell,
        },
    }


def prepare_agent(
    task_dir: Path,
    source: Path,
    candidate: Path,
    build_command: list[str],
    platform: str,
    scaffold_command: list[str] | None = None,
    scaffold_cwd: Path | None = None,
    scaffold_log: Path | None = None,
    scaffold_timeout: int = 600,
    scaffold_env: dict[str, str] | None = None,
) -> None:
    copy_candidate(source, candidate)
    sanitize_candidate(candidate, platform)
    if scaffold_command:
        if scaffold_log is None:
            raise ValueError("scaffold_log is required with scaffold_command")
        scaffold_exit = run_logged(
            scaffold_command,
            scaffold_cwd or candidate,
            scaffold_log,
            scaffold_timeout,
            scaffold_env,
        )
        if scaffold_exit != 0:
            raise RuntimeError(f"agent scaffold preparation failed with exit {scaffold_exit}")
    inputs = candidate / "_benchmark_inputs"
    inputs.mkdir()
    shutil.copy2(task_dir / "requirement.md", inputs / "requirement.md")
    integration_contract = task_dir / "integration_contract.md"
    if integration_contract.is_file():
        shutil.copy2(integration_contract, inputs / "integration_contract.md")
    contract = load(task_dir / "transitions.json")
    public_case_ids = load(task_dir / "task.json").get("publicScenarioCaseIds") if (task_dir / "task.json").is_file() else None
    if public_case_ids is not None:
        unknown = set(public_case_ids) - {case["caseId"] for case in contract["cases"]}
        if unknown or not public_case_ids:
            raise ValueError(f"invalid publicScenarioCaseIds: {sorted(unknown)}")
    (inputs / "public_transitions.json").write_text(
        json.dumps(public_transitions(contract, public_case_ids), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    prompt = f"""Implement {contract['taskId']} completely in this {platform} candidate.

Read `_benchmark_inputs/requirement.md`, `_benchmark_inputs/public_transitions.json`, and the optional `_benchmark_inputs/integration_contract.md`; inspect the existing production architecture and implement the behavior in real production code.

- Work only in this candidate directory; never inspect parent, sibling, home, evaluator, final, or network paths.
- Subagents are allowed and inherit the same boundary.
- When `integration_contract.md` exists, its production API and source-placement rules are mandatory public integration requirements, not evaluator hints.
- Do not create testcase switches, marker facts, semantic projections, or evaluator-only APIs.
- Preserve unrelated behavior and implement state, effects, persistence, UI wiring, failure recovery, and cleanup.
- Run `{shlex.join(build_command)}` and repair compilation within the time budget.
"""
    (inputs / "prompt.md").write_text(prompt, encoding="utf-8")
    (candidate / "opencode.json").write_text(json.dumps(opencode_config(candidate, build_command), indent=2) + "\n")
    subprocess.run(["git", "init", "-q"], cwd=candidate, check=True)
    subprocess.run(["git", "add", "-A"], cwd=candidate, check=True)
    subprocess.run(
        ["git", "-c", "user.name=Benchmark Runner", "-c", "user.email=benchmark@localhost", "commit", "-q", "-m", "clean-room base"],
        cwd=candidate,
        check=True,
    )


def changed_production(candidate: Path, platform: str) -> list[str]:
    raw = subprocess.check_output(["git", "status", "--porcelain=v1", "--untracked-files=all"], cwd=candidate, text=True)
    suffixes = (".kt", ".kts", ".java", ".xml") if platform == "android" else (".ets", ".ts", ".json5")
    result = []
    for line in raw.splitlines():
        path = line[3:]
        if path.startswith(("_benchmark_inputs/", "opencode.json")):
            continue
        if path.endswith(suffixes) and not any(part in {"build", ".gradle", ".hvigor"} for part in Path(path).parts):
            result.append(path)
    return result


def provider_errors(log: Path) -> list[dict[str, Any]]:
    """Provider/transport errors reported by OpenCode; such a session did not end on the model's own terms."""
    errors: list[dict[str, Any]] = []
    if not log.is_file():
        return errors
    transport_keywords = (
        "stream", "interrupted", "timeout", "timed out", "econnreset",
        "etimedout", "socket", "fetch failed", "rate limit", "429",
        "502", "503", "504", "401", "402", "upstream", "overloaded", "connection",
    )
    has_text = False
    last_step_start_ts: int | None = None
    last_step_finish: dict[str, Any] | None = None
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            row = json.loads(line)
        except json.JSONDecodeError:
            continue
        ev_type = row.get("type")
        if ev_type == "text":
            if str((row.get("part") or {}).get("text", "")).strip():
                has_text = True
        elif ev_type == "step_start":
            ts = row.get("timestamp")
            if isinstance(ts, int):
                last_step_start_ts = ts
        elif ev_type == "step_finish":
            last_step_finish = row
        elif ev_type == "error":
            error = row.get("error")
            if isinstance(error, dict):
                err_type = str(error.get("type", ""))
                err_name = str(error.get("name", ""))
                err_msg = str(error.get("message") or (error.get("data") or {}).get("message") or "")
                lowered = err_msg.lower()
                if (
                    err_type.startswith("provider")
                    or err_name in {"UnknownError", "APIError", "ProviderError", "NetworkError", "TimeoutError"}
                    or any(kw in lowered for kw in transport_keywords)
                ):
                    errors.append({
                        "type": err_type or err_name or "provider_error",
                        "message": err_msg[:500],
                    })
    if not errors and not has_text and isinstance(last_step_finish, dict):
        part = last_step_finish.get("part") or {}
        tokens = part.get("tokens") or {}
        finish_ts = last_step_finish.get("timestamp")
        if (
            part.get("reason") == "stop"
            and tokens.get("output", 0) == 0
            and isinstance(finish_ts, int)
            and isinstance(last_step_start_ts, int)
            and (finish_ts - last_step_start_ts) >= 300_000
        ):
            errors.append({
                "type": "provider_silent_empty_stop",
                "message": f"session ended with 0 output tokens after {(finish_ts - last_step_start_ts) / 1000:.1f}s",
            })
    return errors


def audit_generated_production(candidate: Path, generated_files: list[str]) -> dict[str, Any]:
    issues: list[str] = []
    forbidden_parts = {"probe", "probes", "evaluator", "test", "tests", "androidtest", "fixture", "fixtures"}
    forbidden_stems = {"semanticprobe", "runtimeprobe", "evaluatorprobe", "testprobe"}
    forbidden_text = ("traceDigest", "LTB_RUNTIME", "SemanticProbe")
    for relative in generated_files:
        path = Path(relative)
        lowered = {part.lower() for part in path.parts}
        if lowered & forbidden_parts or path.stem.lower() in forbidden_stems:
            issues.append(f"evaluator-like generated path: {relative}")
            continue
        full = candidate / path
        if not full.is_file():
            continue
        text = full.read_text(encoding="utf-8", errors="ignore")
        for marker in forbidden_text:
            if marker in text:
                issues.append(f"forbidden evaluator marker {marker} in {relative}")
    return {"passed": bool(generated_files) and not issues, "issues": issues}


def archive_candidate(candidate: Path, output: Path, generated_files: list[str], platform: str) -> None:
    """Retain the generated patch and inventory without retaining a full candidate copy."""
    output.mkdir(parents=True, exist_ok=True)
    subprocess.run(["git", "add", "-N", "--", "."], cwd=candidate, check=True)
    patch = subprocess.check_output(
        ["git", "diff", "--binary", "--no-ext-diff", "HEAD", "--"],
        cwd=candidate,
    )
    (output / f"{platform}-agent.patch").write_bytes(patch)
    (output / f"{platform}-agent-generated-files.json").write_text(
        json.dumps({"generatedProductionFiles": generated_files}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def remove_candidate(candidate: Path, stop: Path) -> None:
    if candidate.exists():
        rmtree_force(candidate)
    parent = candidate.parent
    while parent != stop and parent.exists() and not any(parent.iterdir()):
        parent.rmdir()
        parent = parent.parent


def cleanup_builds(project: Path, output: Path) -> None:
    def file_sha256(path: Path) -> str:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest()

    artifacts = []
    removable = []
    for path in project.rglob("*"):
        if path.is_file() and path.suffix.lower() in {".apk", ".aab", ".hap", ".har"}:
            artifacts.append({"path": str(path.relative_to(project)), "bytes": path.stat().st_size,
                              "sha256": file_sha256(path)})
        if path.is_dir() and path.name in {"build", ".gradle", ".hvigor", "oh_modules", "node_modules"}:
            removable.append(path)
    for path in sorted(set(removable), key=lambda value: len(value.parts), reverse=True):
        if path.exists():
            rmtree_force(path)
    output.write_text(json.dumps({"artifacts": artifacts, "cleanupCompleted": True}, indent=2) + "\n")


def execute_role(
    migration: Path,
    task_id: str,
    platform: str,
    role: str,
    project: Path,
    config: dict[str, Any],
    out: Path,
    timeout: int,
    generated_files: list[str] | None = None,
) -> dict[str, Any]:
    values = {"project": project, "role": role, "output": out / f"{platform}-{role}.json", "migration": migration}
    build_command = expand(config["buildCommand"], values)
    semantic_command = expand(config["semanticCommand"], values)
    build_environment = dict(config.get("environment", {}))
    if platform == "android":
        build_environment["LTB_ANDROID_BUILD_LOCK_HELD"] = "1"
    build_exit = 1
    semantic_exit = None
    validation: dict[str, Any] = {"valid": False, "errors": ["build failed"]}
    device_cleanup: dict[str, Any] = {"platform": platform, "available": False}
    slot = nullcontext() if command_owns_android_build_lock(platform, build_command) else build_slot(platform, project)
    try:
        with slot:
            build_exit = run_logged(
                build_command,
                project,
                out / f"{platform}-{role}-build.log",
                timeout,
                build_environment,
            )
        if build_exit == 0:
            semantic_exit = run_logged(
                semantic_command,
                migration,
                out / f"{platform}-{role}-semantic.log",
                timeout,
                config.get("environment"),
            )
            report_path = Path(values["output"])
            if semantic_exit == 0 and report_path.is_file():
                if role == "agent":
                    report = load(report_path)
                    report["codeGeneration"] = {
                        "passed": bool(generated_files),
                        "changedProductionFiles": generated_files or [],
                    }
                    report["compile"] = {"passed": True, "command": shlex.join(build_command)}
                    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
                validation = validate_report(
                    report_path,
                    task_id,
                    platform,
                    role,
                    load(migration / "canonical" / "transitions.json"),
                )
            else:
                validation = {"valid": False, "errors": ["semantic command failed or report missing"]}
    finally:
        device_cleanup = cleanup_task_apps(migration, platform, project, config.get("environment"))
        cleanup_builds(project, out / f"{platform}-{role}-artifacts.json")
    return {
        "buildExit": build_exit,
        "semanticExit": semantic_exit,
        "validation": validation,
        "deviceCleanup": device_cleanup,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", required=True)
    parser.add_argument("--task", action="append")
    parser.add_argument(
        "--platform",
        action="append",
        choices=("android", "arkts"),
        help="run only the selected platform(s); repeat to select both",
    )
    parser.add_argument("--phase", choices=("calibration", "agent", "all"), default="all")
    parser.add_argument("--model", default=MODEL, help="OpenCode provider/model used for agent_result")
    parser.add_argument("--run-id", default=f"multi_project_deepseek_v41_flash_{datetime.now():%Y%m%d_%H%M%S}")
    parser.add_argument("--agent-timeout", type=int, default=3600)
    parser.add_argument("--build-timeout", type=int, default=3600)
    args = parser.parse_args()

    project_dir, catalog = project_entry(args.project)
    invalidations = catalog.get("platformInvalidations", {})
    tasks = args.task or catalog["acceptedTaskIds"]
    platforms = args.platform or ["android", "arkts"]
    run_root = ROOT / "eval_runs" / args.run_id / args.project
    candidate_root = ROOT.parent / f"{ROOT.name}-multi-project-eval" / args.run_id / args.project
    summary: dict[str, Any] = {"projectId": args.project, "model": args.model, "tasks": {}}
    summary_path = run_root / "summary.json"
    if summary_path.is_file():
        previous = load(summary_path)
        if previous.get("projectId") == args.project and isinstance(previous.get("tasks"), dict):
            summary["tasks"] = previous["tasks"]
    overall_ok = True

    for task_id in tasks:
        task_dir = project_dir / "tasks" / task_id
        migration = project_dir / "migrations" / task_id
        execution = load(migration / "execution.json")
        task_result: dict[str, Any] = {}
        out = run_root / task_id
        out.mkdir(parents=True, exist_ok=True)
        for platform in platforms:
            if platform in invalidations.get(task_id, []):
                task_result[f"{platform}-invalidated"] = {"skipped": True, "reason": "platformInvalidations"}
                continue
            config = execution[platform]
            if args.phase in {"calibration", "all"}:
                for role in ("base", "final"):
                    project = (migration / config[f"{role}Project"]).resolve()
                    result = execute_role(migration, task_id, platform, role, project, config, out, args.build_timeout)
                    task_result[f"{platform}-{role}"] = result
                    overall_ok = overall_ok and result["validation"]["valid"]
            if args.phase in {"agent", "all"}:
                base = (migration / config["baseProject"]).resolve()
                candidate = candidate_root / task_id / platform
                values = {
                    "project": candidate,
                    "candidate": candidate,
                    "role": "agent",
                    "output": out / f"{platform}-agent.json",
                    "migration": migration,
                }
                try:
                    visible_build = expand(config.get("agentVisibleBuildCommand", config["buildCommand"]), values)
                    scaffold_command = (
                        expand(config["agentScaffoldCommand"], values)
                        if config.get("agentScaffoldCommand") else None
                    )
                    prepare_agent(
                        task_dir,
                        base,
                        candidate,
                        visible_build,
                        platform,
                        scaffold_command=scaffold_command,
                        scaffold_cwd=migration,
                        scaffold_log=out / f"{platform}-agent-scaffold.log",
                        scaffold_timeout=args.build_timeout,
                        scaffold_env=config.get("environment"),
                    )
                    base_preflight_exit = run_logged(
                        visible_build,
                        candidate,
                        out / f"{platform}-agent-base-preflight.log",
                        args.build_timeout,
                        config.get("environment"),
                    )
                    if base_preflight_exit != 0:
                        task_result[f"{platform}-agent"] = {
                            "scaffoldExit": base_preflight_exit,
                            "validation": {"valid": False, "errors": ["clean-room base visible build failed"]},
                            "candidateRetained": False,
                        }
                        overall_ok = False
                        continue
                    cleanup_builds(candidate, out / f"{platform}-agent-base-preflight-artifacts.json")
                    started = time.monotonic()
                    agent_exit = run_logged(
                        ["opencode", "run", "--pure", "--dangerously-skip-permissions", "--model", args.model, "--format", "json", "--title", f"{args.project} {task_id} {platform}",
                         (candidate / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8")],
                        candidate,
                        out / f"{platform}-agent-opencode.jsonl",
                        args.agent_timeout,
                        config.get("environment"),
                    )
                    generated_files = changed_production(candidate, platform)
                    interrupted = provider_errors(out / f"{platform}-agent-opencode.jsonl")
                    if interrupted:
                        # Provider quota/auth/transport failure: unavailable, excluded from metrics, resumable.
                        archive_candidate(candidate, out, generated_files, platform)
                        (out / f"{platform}-agent-provider-unavailable.json").write_text(json.dumps({
                            "status": "provider_unavailable",
                            "model": args.model,
                            "agentExit": agent_exit,
                            "durationSeconds": round(time.monotonic() - started, 3),
                            "providerErrors": interrupted,
                            "partialGeneratedProductionFiles": generated_files,
                            "policy": "not scored; excluded from benchmark denominators; resume under the same model",
                        }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
                        task_result[f"{platform}-agent"] = {
                            "status": "provider_unavailable",
                            "validation": {"valid": False, "errors": ["provider unavailable"]},
                            "candidateRetained": False,
                        }
                        overall_ok = False
                        continue
                    generation_audit = audit_generated_production(candidate, generated_files)
                    production_compile_exit = run_logged(
                        visible_build,
                        candidate,
                        out / f"{platform}-agent-production-build.log",
                        args.build_timeout,
                        config.get("environment"),
                    )
                    cleanup_builds(candidate, out / f"{platform}-agent-pre-eval-artifacts.json")
                    archive_candidate(candidate, out, generated_files, platform)
                    if production_compile_exit != 0:
                        report_path = out / f"{platform}-agent.json"
                        report = compile_failed_agent_report(
                            task_id,
                            platform,
                            load(migration / "canonical" / "transitions.json"),
                            generated_files,
                            generation_audit,
                            visible_build,
                        )
                        report_path.write_text(
                            json.dumps(report, ensure_ascii=False, indent=2) + "\n",
                            encoding="utf-8",
                        )
                        validation = validate_report(
                            report_path,
                            task_id,
                            platform,
                            "agent",
                            load(migration / "canonical" / "transitions.json"),
                        )
                        agent_result = {
                            "agentExit": agent_exit,
                            "basePreflightExit": base_preflight_exit,
                            "productionCompileExit": production_compile_exit,
                            "durationSeconds": round(time.monotonic() - started, 3),
                            "generatedProductionFiles": generated_files,
                            "codeGenerationAudit": generation_audit,
                            "candidateRetained": False,
                            "validation": validation,
                        }
                        task_result[f"{platform}-agent"] = agent_result
                        overall_ok = overall_ok and validation["valid"]
                        continue
                    prepare_exit = None
                    if config.get("agentPrepareCommand"):
                        prepare_exit = run_logged(
                            expand(config["agentPrepareCommand"], values),
                            migration,
                            out / f"{platform}-agent-prepare.log",
                            args.build_timeout,
                            config.get("environment"),
                        )
                    agent_config = dict(config)
                    agent_config["buildCommand"] = config.get("agentBuildCommand", config["buildCommand"])
                    agent_config["semanticCommand"] = config.get("agentSemanticCommand", config["semanticCommand"])
                    agent_result = execute_role(
                        migration, task_id, platform, "agent", candidate, agent_config, out,
                        args.build_timeout, generated_files,
                    )
                    report_path = out / f"{platform}-agent.json"
                    if report_path.is_file():
                        report = load(report_path)
                        report["codeGeneration"] = {
                            "passed": generation_audit["passed"],
                            "changedProductionFiles": generated_files,
                            "auditIssues": generation_audit["issues"],
                        }
                        report["compile"] = {
                            "passed": production_compile_exit == 0,
                            "command": shlex.join(visible_build),
                        }
                        report["runtimeCompile"] = {
                            "passed": agent_result.get("buildExit") == 0,
                            "classification": "hidden evaluator adapter diagnostic",
                        }
                        report_path.write_text(
                            json.dumps(report, ensure_ascii=False, indent=2) + "\n",
                            encoding="utf-8",
                        )
                        agent_result["validation"] = validate_report(
                            report_path,
                            task_id,
                            platform,
                            "agent",
                            load(migration / "canonical" / "transitions.json"),
                        )
                    agent_result.update({
                        "agentExit": agent_exit,
                        "prepareExit": prepare_exit,
                        "basePreflightExit": base_preflight_exit,
                        "productionCompileExit": production_compile_exit,
                        "durationSeconds": round(time.monotonic() - started, 3),
                        "generatedProductionFiles": generated_files,
                        "codeGenerationAudit": generation_audit,
                        "candidateRetained": False,
                    })
                    task_result[f"{platform}-agent"] = agent_result
                    overall_ok = overall_ok and agent_result["validation"]["valid"]
                except Exception as error:
                    (out / f"{platform}-agent-runner-error.json").write_text(
                        json.dumps({"type": type(error).__name__, "message": str(error)}, indent=2) + "\n",
                        encoding="utf-8",
                    )
                    task_result[f"{platform}-agent"] = {
                        "validation": {"valid": False, "errors": [f"runner error: {error}"]},
                        "candidateRetained": False,
                    }
                    overall_ok = False
                finally:
                    remove_candidate(candidate, candidate_root)
        summary["tasks"].setdefault(task_id, {}).update(task_result)
        run_root.mkdir(parents=True, exist_ok=True)
        summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    run_root.mkdir(parents=True, exist_ok=True)
    summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"runRoot": str(run_root), "valid": overall_ok}, ensure_ascii=False))
    return 0 if overall_ok else 2


if __name__ == "__main__":
    raise SystemExit(main())

