#!/usr/bin/env python3
"""Land clean-room agent results for the 2026-11-03 deep-mining task set."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_RUN_ID = "deep_mining_06_09_minimax_m3_20261103"
TASKS = {
    "signal-android": ["08_passkey_2fa_lifecycle", "09_paged_media_viewer"],
    "wordpress-android": [
        "06_site_monitoring",
        "07_reader_navigation",
        "08_rich_notifications",
        "09_application_password_login",
    ],
    "wikipedia-android": [
        "06_donation_reminder_v3",
        "07_home_read_aloud",
        "08_year_in_review",
        "09_notification_experiment",
    ],
}


def load(path: Path) -> dict[str, Any]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict):
        raise ValueError(f"{path}: expected object")
    return value


def write(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def digest(path: Path, display_path: str | None = None) -> dict[str, Any]:
    return {
        "path": display_path or path.name,
        "bytes": path.stat().st_size,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def semantic(report: dict[str, Any]) -> dict[str, int]:
    value = report.get("semantic", {})
    summary = value.get("summary", value)
    passed = int(summary.get("passed", 0))
    failed = int(summary.get("failed", 0))
    not_scored = int(summary.get("notScored", 0))
    total = int(summary.get("total", passed + failed + not_scored))
    return {"passed": passed, "failed": failed, "notScored": not_scored, "total": total}


def validate(report: dict[str, Any], task_id: str, platform: str) -> None:
    expected = {
        "taskId": task_id,
        "platform": platform,
        "role": "agent",
        "observationMode": "runtime_state_transition",
    }
    errors = [f"{key}={report.get(key)!r}, expected {value!r}" for key, value in expected.items() if report.get(key) != value]
    for metric in ("codeGeneration", "compile"):
        if not isinstance(report.get(metric, {}).get("passed"), bool):
            errors.append(f"{metric}.passed is not boolean")
    scores = semantic(report)
    compile_passed = report.get("compile", {}).get("passed")
    if scores["total"] != 10:
        errors.append(f"semantic summary does not contain 10 cases: {scores}")
    if compile_passed is True and scores["notScored"] != 0:
        errors.append(f"compiled result contains unscored cases: {scores}")
    if compile_passed is False and scores != {"passed": 0, "failed": 0, "notScored": 10, "total": 10}:
        errors.append(f"compile-failed result has invalid semantic disposition: {scores}")
    cases = report.get("semantic", {}).get("cases", [])
    if len(cases) != 10:
        errors.append(f"semantic case count is {len(cases)}, expected 10")
    if report.get("diagnostics", {}).get("sourceObserver") is not False:
        errors.append("sourceObserver must be false")
    if errors:
        raise ValueError(f"{task_id}/{platform}: " + "; ".join(errors))


def archive_platform(run_task: Path, destination: Path, platform: str) -> list[dict[str, Any]]:
    destination.mkdir(parents=True, exist_ok=True)
    artifacts = []
    for source in sorted(run_task.glob(f"{platform}-agent*")):
        if not source.is_file():
            continue
        target = destination / source.name
        shutil.copy2(source, target)
        artifacts.append(digest(target, target.name))
    return artifacts


def cell(report: dict[str, Any], report_path: str, artifacts: list[dict[str, Any]]) -> dict[str, Any]:
    scores = semantic(report)
    return {
        "report": report_path,
        "codeGenerationPassed": report["codeGeneration"]["passed"],
        "compilePassed": report["compile"]["passed"],
        **scores,
        "observationMode": report["observationMode"],
        "sourceObserver": report["diagnostics"]["sourceObserver"],
        "diagnostics": {
            "adapter": report.get("diagnostics", {}).get("adapter"),
            "transport": report.get("diagnostics", {}).get("transport"),
        },
        "artifacts": artifacts,
    }


def finalize_task(run_id: str, project: str, task_id: str) -> dict[str, Any]:
    run_task = ROOT / "eval_runs" / run_id / project / task_id
    migration = ROOT / "benchmark_projects" / project / "migrations" / task_id
    results = migration / "results"
    cells: dict[str, Any] = {}
    for platform in ("android", "arkts"):
        source_report = run_task / f"{platform}-agent.json"
        if not source_report.is_file():
            raise FileNotFoundError(source_report)
        report = load(source_report)
        validate(report, task_id, platform)
        target_report = results / f"{platform}-agent.json"
        shutil.copy2(source_report, target_report)
        archive = results / "agent-runs" / run_id / platform
        artifacts = archive_platform(run_task, archive, platform)
        cells[platform] = cell(report, f"results/{target_report.name}", artifacts)

    total = sum(row["total"] for row in cells.values())
    passed = sum(row["passed"] for row in cells.values())
    failed = sum(row["failed"] for row in cells.values())
    not_scored = sum(row["notScored"] for row in cells.values())
    summary = {
        "schemaVersion": 1,
        "taskId": task_id,
        "runId": run_id,
        "model": "minimax-token-plan/MiniMax-M3",
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "metricsPolicy": {
            "benchmark": ["codeGeneration", "standaloneCompile", "semanticTestcase"],
            "diagnosticsOnly": ["adapter", "transport", "runtimeCompile"],
        },
        "cells": cells,
        "aggregate": {"passed": passed, "failed": failed, "notScored": not_scored, "total": total},
    }
    summary_path = results / "agent-evaluation-summary.json"
    write(summary_path, summary)

    results_manifest_path = results / "manifest.json"
    results_manifest = load(results_manifest_path)
    results_manifest["agentResult"] = {
        "status": "evaluated",
        "runId": run_id,
        "model": summary["model"],
        "android": cells["android"],
        "arkts": cells["arkts"],
        "aggregate": summary["aggregate"],
        "summary": "results/agent-evaluation-summary.json",
    }
    results_manifest["agentArtifacts"] = {
        "androidReport": digest(results / "android-agent.json", "results/android-agent.json"),
        "arktsReport": digest(results / "arkts-agent.json", "results/arkts-agent.json"),
        "summary": digest(summary_path, "results/agent-evaluation-summary.json"),
    }
    write(results_manifest_path, results_manifest)

    manifest_path = migration / "manifest.json"
    manifest = load(manifest_path)
    manifest["status"] = "android_and_arkts_runtime_calibrated_and_agent_evaluated"
    manifest["agentResult"] = {
        "status": "evaluated",
        "runId": run_id,
        "model": summary["model"],
        "summary": "results/agent-evaluation-summary.json",
        "android": {
            "codeGenerationPassed": cells["android"]["codeGenerationPassed"],
            "compilePassed": cells["android"]["compilePassed"],
            "semantic": f"{cells['android']['passed']}/{cells['android']['total']}",
            "notScored": cells["android"]["notScored"],
        },
        "arkts": {
            "codeGenerationPassed": cells["arkts"]["codeGenerationPassed"],
            "compilePassed": cells["arkts"]["compilePassed"],
            "semantic": f"{cells['arkts']['passed']}/{cells['arkts']['total']}",
            "notScored": cells["arkts"]["notScored"],
        },
    }
    if isinstance(manifest.get("integrity"), dict):
        manifest["integrity"]["resultsManifestSha256"] = hashlib.sha256(results_manifest_path.read_bytes()).hexdigest()
    write(manifest_path, manifest)
    return summary


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run-id", default=DEFAULT_RUN_ID)
    parser.add_argument("--project", choices=sorted(TASKS))
    parser.add_argument("--task", action="append")
    args = parser.parse_args()
    selected = {args.project: TASKS[args.project]} if args.project else TASKS
    completed = []
    for project, task_ids in selected.items():
        for task_id in task_ids:
            if args.task and task_id not in args.task:
                continue
            summary = finalize_task(args.run_id, project, task_id)
            completed.append({"project": project, "taskId": task_id, "aggregate": summary["aggregate"]})
    print(json.dumps({"runId": args.run_id, "completed": completed}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
