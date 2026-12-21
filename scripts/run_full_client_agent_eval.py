#!/usr/bin/env python3
"""Full-client long-term agent benchmark runner with tightened black-box contracts and 5-layer subsystem scoring."""

from __future__ import annotations

import argparse
import json
import os
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from run_multi_project_eval import (  # noqa: E402
    MODEL,
    audit_generated_production,
    changed_production,
    provider_errors,
    rmtree_force,
    run_logged,
)

ROOT = SCRIPT_DIR.parent
REGISTRY_PATH = ROOT / "benchmark_projects" / "full_client_agent_tasks.json"
LAYER_ORDER = (
    "L1_build_and_packaging",
    "L2_code_integration",
    "L3_persistence_and_protocol",
    "L4_real_ui_workflow",
    "L5_cold_restart_and_recovery",
)

IGNORED_STAGE_DIRS = {
    ".git",
    ".gradle",
    ".hvigor",
    ".idea",
    "build",
    "node_modules",
    "oh_modules",
    "tests",
    "test",
    "androidTest",
    "provenance",
    "audits",
    "evaluator",
    "evaluator-src",
    "results",
    "verification",
}


def load_registry(path: Path = REGISTRY_PATH) -> dict[str, Any]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schemaVersion") != 1 or not isinstance(data.get("tasks"), list):
        raise ValueError(f"invalid full-client registry: {path}")
    return data


def find_task(registry: dict[str, Any], project_id: str, task_id: str) -> dict[str, Any]:
    matches = [
        t for t in registry["tasks"]
        if t.get("projectId") == project_id and t.get("taskId") == task_id
    ]
    if len(matches) != 1:
        raise ValueError(f"task not found or duplicate: {project_id}/{task_id}")
    return matches[0]


def build_blackbox_requirement(task: dict[str, Any]) -> str:
    """Render user-visible black-box requirements ONLY (never internal class/field scaffolding)."""
    lines = [
        f"# {task['projectId']} / {task['taskId']} — Full-Client Requirement",
        "",
        "## User-Visible Behavior Specification",
    ]
    for idx, item in enumerate(task["blackboxBehaviorSpec"], 1):
        lines.append(f"{idx}. {item}")
    lines.extend([
        "",
        "## Constraints",
        "- Implement end-to-end behavior in the existing full-client production codebase.",
        "- Do not add test switches, semantic probes, mock shortcuts, or evaluator-only hooks.",
        "- Preserve all unrelated client features, navigation, persistence, and error handling.",
    ])
    return "\n".join(lines) + "\n"


def build_tightened_prompt(task: dict[str, Any], platform: str) -> str:
    build_cmd = shlex.join(task["buildCommands"][platform])
    return (
        f"Implement `{task['taskId']}` end-to-end in this full `{task['projectId']}` ({platform}) client repository.\n\n"
        "Read `_benchmark_inputs/requirement.md` for the user-visible behavior specification. "
        "There is no internal integration scaffold or API contract hint file; explore the full production codebase, "
        "trace module boundaries, persistence, networking, and UI wiring yourself.\n\n"
        "- Work strictly inside this candidate workspace.\n"
        "- Do not create probe/evaluator helpers, hardcoded test responses, or stub shortcuts.\n"
        f"- Verify compilation with `{build_cmd}`.\n"
    )


def count_production_source_stats(workspace: Path, platform: str) -> dict[str, int]:
    suffixes = (".kt", ".kts", ".java") if platform == "android" else (".ets", ".ts")
    files = 0
    loc = 0
    for path in workspace.rglob("*"):
        if not path.is_file() or path.suffix not in suffixes:
            continue
        if any(part in {"_benchmark_inputs", "build", ".gradle", ".hvigor", "oh_modules", "node_modules"} for part in path.parts):
            continue
        files += 1
        loc += len(path.read_text(encoding="utf-8", errors="ignore").splitlines())
    return {"sourceFiles": files, "sourceLoc": loc}


def stage_full_client_candidate(
    task: dict[str, Any],
    platform: str,
    destination: Path,
    source_override: Path | None = None,
) -> dict[str, Any]:
    """Copy real full-client codebase cleanly, stripping evaluator/test dirs and writing only black-box inputs."""
    if source_override is not None:
        source = source_override
    elif platform == "harmony":
        source = ROOT / task["harmonySourceDir"]
    else:
        source = ROOT / "clients" / task["projectId"] / "android"
    if not source.is_dir():
        raise FileNotFoundError(f"full-client source dir missing for {task['projectId']}/{platform}: {source}")

    if destination.exists():
        rmtree_force(destination)

    def _ignore(_dir: str, names: list[str]) -> set[str]:
        return {name for name in names if name in IGNORED_STAGE_DIRS}

    shutil.copytree(source, destination, ignore=_ignore)
    inputs = destination / "_benchmark_inputs"
    inputs.mkdir(parents=True, exist_ok=True)
    (inputs / "requirement.md").write_text(build_blackbox_requirement(task), encoding="utf-8")
    (inputs / "prompt.md").write_text(build_tightened_prompt(task, platform), encoding="utf-8")
    (destination / "opencode.json").write_text(
        json.dumps({"permission": {"*": "allow", "external_directory": "deny"}}, indent=2) + "\n",
        encoding="utf-8",
    )

    subprocess.run(["git", "init", "-q"], cwd=destination, check=True)
    subprocess.run(["git", "add", "-A"], cwd=destination, check=True)
    subprocess.run(
        ["git", "-c", "user.name=Benchmark Runner", "-c", "user.email=benchmark@localhost", "commit", "-q", "-m", "clean-room full-client base"],
        cwd=destination,
        check=True,
    )
    stats = count_production_source_stats(destination, platform)
    return {
        "sourceDir": str(source),
        "stagedDir": str(destination),
        "hasIntegrationContractHint": (inputs / "integration_contract.md").exists(),
        **stats,
    }


def score_layered_checkpoints(
    task: dict[str, Any],
    layer_outcomes: dict[str, dict[str, Any]],
) -> dict[str, Any]:
    """Compute smooth partial scores across the 5 independent subsystem layers (L1..L5)."""
    results = []
    passed_layers = 0
    weighted_score = 0.0
    total_weight = 0.0
    for spec in task["layeredCheckpoints"]:
        lid = spec["layerId"]
        weight = float(spec["weight"])
        total_weight += weight
        outcome = layer_outcomes.get(lid, {})
        passed = bool(outcome.get("passed", False))
        if passed:
            passed_layers += 1
            weighted_score += weight
        results.append({
            "layerId": lid,
            "weight": weight,
            "passed": passed,
            "evidence": outcome.get("evidence", "not executed"),
        })
    normalized = round(weighted_score / total_weight, 4) if total_weight > 0 else 0.0
    return {
        "passedLayers": passed_layers,
        "totalLayers": len(task["layeredCheckpoints"]),
        "weightedScore": normalized,
        "layers": results,
    }


def run_single_task(
    task: dict[str, Any],
    platform: str,
    model: str,
    run_id: str,
    agent_timeout: int,
    build_timeout: int,
    dry_run: bool,
) -> dict[str, Any]:
    out_dir = ROOT / "eval_runs" / run_id / task["projectId"] / task["taskId"]
    candidate_root = ROOT.parent / f"{ROOT.name}-full-client-eval" / run_id / task["projectId"] / task["taskId"] / platform

    if dry_run:
        with tempfile.TemporaryDirectory() as tmp:
            stage_info = stage_full_client_candidate(task, platform, Path(tmp) / platform)
            return {
                "mode": "dry_run",
                "projectId": task["projectId"],
                "taskId": task["taskId"],
                "platform": platform,
                "dossierPath": task["dossierPath"],
                "staging": stage_info,
                "layeredCheckpoints": [c["layerId"] for c in task["layeredCheckpoints"]],
            }

    out_dir.mkdir(parents=True, exist_ok=True)
    stage_info = stage_full_client_candidate(task, platform, candidate_root)
    started = time.monotonic()
    try:
        opencode_log = out_dir / f"{platform}-agent-opencode.jsonl"
        agent_exit = run_logged(
            [
                "opencode", "run", "--pure", "--dangerously-skip-permissions",
                "--model", model, "--format", "json",
                "--title", f"full-client {task['projectId']} {task['taskId']} {platform}",
                (candidate_root / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8"),
            ],
            candidate_root,
            opencode_log,
            agent_timeout,
        )
        interrupted = provider_errors(opencode_log)
        generated_files = changed_production(candidate_root, "arkts" if platform == "harmony" else "android")
        if interrupted:
            report = {
                "schemaVersion": 1,
                "projectId": task["projectId"],
                "taskId": task["taskId"],
                "platform": platform,
                "status": "provider_unavailable",
                "model": model,
                "agentExit": agent_exit,
                "durationSeconds": round(time.monotonic() - started, 3),
                "providerErrors": interrupted,
                "partialGeneratedProductionFiles": generated_files,
                "staging": stage_info,
            }
            (out_dir / f"{platform}-full-client-agent.json").write_text(
                json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
            return report

        generation_audit = audit_generated_production(candidate_root, generated_files)
        build_cmd = task["buildCommands"][platform]
        build_exit = run_logged(build_cmd, candidate_root, out_dir / f"{platform}-build.log", build_timeout)
        layer_outcomes = {
            "L1_build_and_packaging": {"passed": build_exit == 0, "evidence": f"exit={build_exit}"},
            "L2_code_integration": {
                "passed": bool(generated_files) and generation_audit["passed"],
                "evidence": f"files={len(generated_files)}, audit={generation_audit['issues']}",
            },
            "L3_persistence_and_protocol": {"passed": False, "evidence": "requires live backend/device verification hook"},
            "L4_real_ui_workflow": {"passed": False, "evidence": "requires live device UI verification hook"},
            "L5_cold_restart_and_recovery": {"passed": False, "evidence": "requires cold-restart device verification hook"},
        }
        layered = score_layered_checkpoints(task, layer_outcomes)
        report = {
            "schemaVersion": 1,
            "projectId": task["projectId"],
            "taskId": task["taskId"],
            "platform": platform,
            "status": "scored",
            "model": model,
            "agentExit": agent_exit,
            "durationSeconds": round(time.monotonic() - started, 3),
            "staging": stage_info,
            "codeGeneration": {
                "passed": generation_audit["passed"],
                "changedProductionFiles": generated_files,
                "auditIssues": generation_audit["issues"],
            },
            "compile": {"passed": build_exit == 0, "command": shlex.join(build_cmd)},
            "layeredCheckpoints": layered,
        }
        (out_dir / f"{platform}-full-client-agent.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        return report
    finally:
        if candidate_root.exists():
            rmtree_force(candidate_root)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", required=True)
    parser.add_argument("--task", required=True)
    parser.add_argument("--platform", choices=("android", "harmony"), default="harmony")
    parser.add_argument("--model", default=MODEL)
    parser.add_argument("--run-id", default=f"full_client_agent_{datetime.now():%Y%m%d_%H%M%S}")
    parser.add_argument("--agent-timeout", type=int, default=3600)
    parser.add_argument("--build-timeout", type=int, default=3600)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    registry = load_registry()
    task = find_task(registry, args.project, args.task)
    result = run_single_task(
        task=task,
        platform=args.platform,
        model=args.model,
        run_id=args.run_id,
        agent_timeout=args.agent_timeout,
        build_timeout=args.build_timeout,
        dry_run=args.dry_run,
    )
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
