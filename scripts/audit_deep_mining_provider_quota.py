#!/usr/bin/env python3
"""Exclude provider-quota-interrupted cells while preserving every observation."""

from __future__ import annotations

import hashlib
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
RUN_ID = "deep_mining_06_09_minimax_m3_20261103"
RUN_ROOT = ROOT / "eval_runs" / RUN_ID
TASKS = {
    "signal-android": ["08_passkey_2fa_lifecycle", "09_paged_media_viewer"],
    "wordpress-android": [
        "06_site_monitoring", "07_reader_navigation", "08_rich_notifications", "09_application_password_login",
    ],
    "wikipedia-android": [
        "06_donation_reminder_v3", "07_home_read_aloud", "08_year_in_review", "09_notification_experiment",
    ],
}


def load(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def write(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def artifact(path: Path) -> dict[str, Any]:
    return {
        "path": path.name,
        "bytes": path.stat().st_size,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


def quota_error(log: Path) -> bool:
    text = log.read_text(encoding="utf-8", errors="replace")
    return "provider.quota" in text or "Token Plan 用量上限" in text or '"status":402' in text


def preserve_observation(source: Path, destination: Path) -> dict[str, Any] | None:
    if not source.is_file():
        return artifact(destination) if destination.is_file() else None
    if destination.exists():
        destination.unlink()
    shutil.move(source, destination)
    return artifact(destination)


def update_manifests(project: str, task: str, unavailable: dict[str, dict[str, Any]]) -> None:
    migration = ROOT / "benchmark_projects" / project / "migrations" / task
    results = migration / "results"
    for platform, row in unavailable.items():
        landed = results / f"{platform}-agent.json"
        if landed.is_file():
            preserve_observation(
                landed,
                results / f"{platform}-agent-provider-interrupted-observation.json",
            )
        shutil.copy2(
            RUN_ROOT / project / task / f"{platform}-agent-unavailable.json",
            results / f"{platform}-agent-unavailable.json",
        )

    results_manifest_path = results / "manifest.json"
    results_manifest = load(results_manifest_path)
    current = results_manifest.get("agentResult")
    if not isinstance(current, dict):
        current = {}
    current.update({
        "status": "partial_provider_unavailable" if len(unavailable) == 1 else "provider_unavailable",
        "runId": RUN_ID,
        "model": "minimax-token-plan/MiniMax-M3",
    })
    for platform, row in unavailable.items():
        current[platform] = {
            "status": "unavailable",
            "validForBenchmarkDenominator": False,
            "reason": "provider_quota_http_402",
            "observedProductionChangesBeforeInterruption": row["observedProductionChanges"],
            "unavailableReport": f"results/{platform}-agent-unavailable.json",
            "diagnosticObservation": row.get("diagnosticObservation"),
        }
    current.pop("aggregate", None)
    results_manifest["agentResult"] = current

    old_summary = results / "agent-evaluation-summary.json"
    diagnostic_summary = results / "agent-evaluation-summary-provider-interrupted-observation.json"
    if old_summary.is_file() and not diagnostic_summary.is_file():
        shutil.copy2(old_summary, diagnostic_summary)

    cells: dict[str, Any] = {}
    aggregate = {
        "availableCells": 0,
        "unavailableCells": 0,
        "passed": 0,
        "failed": 0,
        "notScored": 0,
        "total": 0,
    }
    for platform in ("android", "arkts"):
        value = current.get(platform)
        if not isinstance(value, dict):
            continue
        if value.get("status") == "unavailable":
            cells[platform] = value
            aggregate["unavailableCells"] += 1
            continue
        cells[platform] = value
        aggregate["availableCells"] += 1
        for key in ("passed", "failed", "notScored", "total"):
            aggregate[key] += int(value.get(key, 0))
    summary = {
        "schemaVersion": 1,
        "taskId": task,
        "runId": RUN_ID,
        "model": "minimax-token-plan/MiniMax-M3",
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "availabilityPolicy": "provider-interrupted cells are excluded from benchmark denominators",
        "metricsPolicy": {
            "benchmark": ["codeGeneration", "standaloneCompile", "semanticTestcase"],
            "diagnosticsOnly": ["adapter", "transport", "runtimeCompile", "providerInterruptedObservation"],
        },
        "cells": cells,
        "aggregate": aggregate,
    }
    write(old_summary, summary)
    current["summary"] = "results/agent-evaluation-summary.json"

    agent_artifacts = results_manifest.get("agentArtifacts")
    if not isinstance(agent_artifacts, dict):
        agent_artifacts = {}
    for platform, row in unavailable.items():
        agent_artifacts.pop(f"{platform}Report", None)
        unavailable_path = results / f"{platform}-agent-unavailable.json"
        agent_artifacts[f"{platform}UnavailableReport"] = {
            **artifact(unavailable_path),
            "path": f"results/{unavailable_path.name}",
        }
        diagnostic_path = results / f"{platform}-agent-provider-interrupted-observation.json"
        if diagnostic_path.is_file():
            agent_artifacts[f"{platform}DiagnosticObservation"] = {
                **artifact(diagnostic_path),
                "path": f"results/{diagnostic_path.name}",
            }
    agent_artifacts["summary"] = {
        **artifact(old_summary),
        "path": "results/agent-evaluation-summary.json",
    }
    results_manifest["agentArtifacts"] = agent_artifacts
    write(results_manifest_path, results_manifest)

    manifest_path = migration / "manifest.json"
    manifest = load(manifest_path)
    current_main = manifest.get("agentResult")
    if not isinstance(current_main, dict):
        current_main = {}
    current_main.update({
        "status": current["status"],
        "runId": RUN_ID,
        "model": current["model"],
    })
    for platform in unavailable:
        current_main[platform] = current[platform]
    manifest["agentResult"] = current_main
    if manifest.get("status") == "android_and_arkts_runtime_calibrated_and_agent_evaluated":
        manifest["status"] = "runtime_calibrated_agent_partial_provider_unavailable"
    if isinstance(manifest.get("integrity"), dict):
        manifest["integrity"]["resultsManifestSha256"] = hashlib.sha256(results_manifest_path.read_bytes()).hexdigest()
    write(manifest_path, manifest)


def main() -> int:
    rows = []
    by_task: dict[tuple[str, str], dict[str, dict[str, Any]]] = {}
    for project, tasks in TASKS.items():
        for task in tasks:
            run_task = RUN_ROOT / project / task
            for platform in ("android", "arkts"):
                log = run_task / f"{platform}-agent-opencode.jsonl"
                if not log.is_file() or not quota_error(log):
                    continue
                generated_path = run_task / f"{platform}-agent-generated-files.json"
                generated = load(generated_path).get("generatedProductionFiles", []) if generated_path.is_file() else []
                report = run_task / f"{platform}-agent.json"
                diagnostic = run_task / f"{platform}-agent-provider-interrupted-observation.json"
                observed = preserve_observation(report, diagnostic)
                patch = run_task / f"{platform}-agent.patch"
                unavailable = {
                    "schemaVersion": 1,
                    "taskId": task,
                    "platform": platform,
                    "role": "agent",
                    "status": "unavailable",
                    "validForBenchmarkDenominator": False,
                    "reason": ["provider_quota_http_402"],
                    "model": "minimax-token-plan/MiniMax-M3",
                    "codeGeneration": {
                        "passed": None,
                        "observedProductionChanges": bool(generated),
                        "changedProductionFiles": generated,
                        "diagnosticOnly": True,
                    },
                    "compile": {
                        "passed": None,
                        "diagnostic": "any post-interruption compile observation is excluded from benchmark metrics",
                    },
                    "semantic": {
                        "status": "not_scored",
                        "cases": [],
                        "reason": "provider quota interrupted the one-shot generation budget",
                    },
                    "evidence": {
                        "opencodeLog": artifact(log),
                        "patch": artifact(patch) if patch.is_file() else None,
                        "diagnosticObservation": observed,
                    },
                }
                write(run_task / f"{platform}-agent-unavailable.json", unavailable)
                cell = {
                    "projectId": project,
                    "taskId": task,
                    "platform": platform,
                    "observedProductionChanges": bool(generated),
                    "changedProductionFileCount": len(generated),
                    "validForBenchmarkDenominator": False,
                    "diagnosticObservation": diagnostic.name if observed else None,
                }
                rows.append(cell)
                by_task.setdefault((project, task), {})[platform] = cell

    # A superseded early classification remains useful evidence, but must not
    # conflict with the frozen-patch compile-failure result that replaced it.
    superseded = RUN_ROOT / "wikipedia-android/06_donation_reminder_v3/arkts-agent-unavailable.json"
    if superseded.is_file() and not quota_error(RUN_ROOT / "wikipedia-android/06_donation_reminder_v3/arkts-agent-opencode.jsonl"):
        preserve_observation(
            superseded,
            superseded.with_name("arkts-agent-superseded-unavailable.json"),
        )

    for (project, task), unavailable in by_task.items():
        update_manifests(project, task, unavailable)
    audit = {
        "schemaVersion": 1,
        "runId": RUN_ID,
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "provider": "MiniMax Token Plan",
        "reason": "provider_quota_http_402" if rows else None,
        "policy": (
            "provider-interrupted cells are excluded from all benchmark metric denominators; partial artifacts remain diagnostics"
            if rows
            else "all platform cells completed after provider capacity recovered"
        ),
        "cellCount": len(rows),
        "cells": rows,
    }
    write(RUN_ROOT / "provider-availability-audit.json", audit)
    print(json.dumps(audit, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
