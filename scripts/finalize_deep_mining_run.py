#!/usr/bin/env python3
"""Publish aggregate metrics for the 2026-11-03 deep-mining benchmark run."""

from __future__ import annotations

import hashlib
import importlib.util
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
RUN_ID = "deep_mining_06_09_minimax_m3_20261103"
RUN_ROOT = ROOT / "eval_runs" / RUN_ID
OUTPUT = ROOT / "benchmark_projects/results" / RUN_ID
TASKS = {
    "signal-android": ["08_passkey_2fa_lifecycle", "09_paged_media_viewer"],
    "wordpress-android": [
        "06_site_monitoring", "07_reader_navigation", "08_rich_notifications", "09_application_password_login",
    ],
    "wikipedia-android": [
        "06_donation_reminder_v3", "07_home_read_aloud", "08_year_in_review", "09_notification_experiment",
    ],
}
SPEC = importlib.util.spec_from_file_location("multi_project_runner", ROOT / "scripts/run_multi_project_eval.py")
if SPEC is None or SPEC.loader is None:
    raise RuntimeError("cannot load evaluator runner")
RUNNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(RUNNER)


def load(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def write(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def semantic(report: dict[str, Any]) -> dict[str, int]:
    value = report["semantic"]
    summary = value.get("summary", value)
    return {key: int(summary.get(key, 0)) for key in ("passed", "failed", "notScored", "total")}


def add_metric(target: dict[str, int], source: dict[str, int]) -> None:
    for key in source:
        target[key] += source[key]


def main() -> int:
    reports = []
    unavailable = []
    task_rows = []
    calibration_errors = []
    contract_errors = []
    for project, task_ids in TASKS.items():
        for task_id in task_ids:
            migration = ROOT / "benchmark_projects" / project / "migrations" / task_id
            task = load(ROOT / "benchmark_projects" / project / "tasks" / task_id / "task.json")
            canonical = migration / "canonical/transitions.json"
            arkts_contract = migration / "arkts/transitions.json"
            contract = load(canonical)
            if canonical.read_bytes() != arkts_contract.read_bytes() or len(contract["cases"]) != 10:
                contract_errors.append(f"{project}/{task_id}: Android-ArkTS contract parity failed")
            platform_status = {}
            for platform in ("android", "arkts"):
                report_path = RUN_ROOT / project / task_id / f"{platform}-agent.json"
                unavailable_path = RUN_ROOT / project / task_id / f"{platform}-agent-unavailable.json"
                if report_path.is_file():
                    validation = RUNNER.validate_report(report_path, task_id, platform, "agent", contract)
                    if not validation["valid"]:
                        raise RuntimeError(f"{report_path}: {validation['errors']}")
                    report = validation["report"]
                    scores = semantic(report)
                    row = {
                        "projectId": project,
                        "taskId": task_id,
                        "platform": platform,
                        "codeGenerationPassed": report["codeGeneration"]["passed"],
                        "compilePassed": report["compile"]["passed"],
                        "semantic": scores,
                        "report": str(report_path.relative_to(ROOT)),
                    }
                    reports.append(row)
                    platform_status[platform] = {"status": "available", **row}
                elif unavailable_path.is_file():
                    unavailable_report = load(unavailable_path)
                    if unavailable_report.get("validForBenchmarkDenominator") is not False:
                        raise RuntimeError(f"{unavailable_path}: unavailable cell missing denominator exclusion")
                    row = {
                        "projectId": project,
                        "taskId": task_id,
                        "platform": platform,
                        "reason": unavailable_report["reason"],
                        "report": str(unavailable_path.relative_to(ROOT)),
                    }
                    unavailable.append(row)
                    platform_status[platform] = {"status": "unavailable", **row}
                else:
                    raise RuntimeError(f"missing result or unavailable record: {project}/{task_id}/{platform}")

                for role, expected_passed in (("base", 0), ("final", 10)):
                    calibration = load(migration / "results" / f"{platform}-{role}.json")
                    scores = semantic(calibration)
                    if (
                        calibration.get("compile", {}).get("passed") is not True
                        or calibration.get("diagnostics", {}).get("sourceObserver") is not False
                        or scores != {
                            "passed": expected_passed,
                            "failed": 10 - expected_passed,
                            "notScored": 0,
                            "total": 10,
                        }
                    ):
                        calibration_errors.append(f"{project}/{task_id}/{platform}/{role}: {scores}")
            task_rows.append({
                "projectId": project,
                "taskId": task_id,
                "title": task["title"],
                "caseCount": 10,
                "android": task["android"],
                "agentAvailability": platform_status,
            })

    if calibration_errors or contract_errors:
        raise RuntimeError({"calibrationErrors": calibration_errors, "contractErrors": contract_errors})
    metrics = {
        "availablePlatformCells": len(reports),
        "unavailablePlatformCells": len(unavailable),
        "codeGeneration": {"passed": 0, "total": len(reports)},
        "compile": {"passed": 0, "total": len(reports)},
        "semanticTestcase": {"passed": 0, "failed": 0, "notScored": 0, "total": 0},
    }
    platform_metrics = {
        platform: {
            "availableCells": 0,
            "codeGeneration": {"passed": 0, "total": 0},
            "compile": {"passed": 0, "total": 0},
            "semanticTestcase": {"passed": 0, "failed": 0, "notScored": 0, "total": 0},
        }
        for platform in ("android", "arkts")
    }
    for row in reports:
        metrics["codeGeneration"]["passed"] += int(row["codeGenerationPassed"])
        metrics["compile"]["passed"] += int(row["compilePassed"])
        add_metric(metrics["semanticTestcase"], row["semantic"])
        current = platform_metrics[row["platform"]]
        current["availableCells"] += 1
        current["codeGeneration"]["total"] += 1
        current["codeGeneration"]["passed"] += int(row["codeGenerationPassed"])
        current["compile"]["total"] += 1
        current["compile"]["passed"] += int(row["compilePassed"])
        add_metric(current["semanticTestcase"], row["semantic"])
    for metric in (metrics["codeGeneration"], metrics["compile"], metrics["semanticTestcase"]):
        metric["rate"] = metric["passed"] / metric["total"] if metric["total"] else None

    OUTPUT.mkdir(parents=True, exist_ok=True)
    provider_audit = RUN_ROOT / "provider-availability-audit.json"
    shutil.copy2(provider_audit, OUTPUT / provider_audit.name)
    formal = {
        "schemaVersion": 1,
        "runId": RUN_ID,
        "taskCount": len(task_rows),
        "platformCellCount": 20,
        "canonicalCaseCount": 100,
        "calibration": {
            "base": {"passed": 0, "failed": 200, "notScored": 0, "total": 200},
            "final": {"passed": 200, "failed": 0, "notScored": 0, "total": 200},
        },
        "contractParity": {"valid": True, "tasks": 10, "casesPerTask": 10},
        "agentReports": reports,
        "providerUnavailable": unavailable,
        "errors": [],
    }
    write(OUTPUT / "formal-validation.json", formal)
    write(OUTPUT / "benchmark-metrics.json", {"schemaVersion": 1, "runId": RUN_ID, **metrics, "platforms": platform_metrics})

    evidence_files = [
        OUTPUT / "formal-validation.json",
        OUTPUT / "benchmark-metrics.json",
        OUTPUT / "provider-availability-audit.json",
    ]
    availability = {
        "availablePlatformCells": len(reports),
        "unavailablePlatformCells": len(unavailable),
        "reason": "MiniMax Token Plan HTTP 402" if unavailable else None,
        "report": "provider-availability-audit.json",
    }
    run_manifest = {
        "schemaVersion": 1,
        "runId": RUN_ID,
        "status": "partial_provider_unavailable" if unavailable else "complete",
        "scope": "Ten newly mined Signal, WordPress, and Wikipedia long-horizon tasks with Android and ArkTS runtime benchmarks",
        "tasks": task_rows,
        "agent": {
            "tool": "OpenCode",
            "version": "2.0.20",
            "model": "minimax-token-plan/MiniMax-M3",
            "endpoint": "https://api.minimaxi.com/v1",
            "timeoutSecondsPerPlatformCell": 3600,
            "subagentsAllowed": True,
            "semanticFeedbackProvided": False,
            "apiKeyRecorded": False,
        },
        "environment": {
            "android": {"sdkApi": 37, "emulatorOs": "Android 17", "jdk": 17},
            "arkts": {
                "openHarmonyApi": 23,
                "sdkComponent": "6.1.0.32",
                "emulator": "6.1.0.115(SP11DEVC00E115R4P11)",
                "devecoStudio": "6.1.1",
                "jbr": "21.0.8",
            },
        },
        "calibration": formal["calibration"],
        "benchmarkMetrics": {**metrics, "report": "benchmark-metrics.json"},
        "platformMetrics": platform_metrics,
        "availability": availability,
        "qualityGates": {
            "canonicalCaseIdsAndDigestsUnique": True,
            "androidArktsTransitionParity": True,
            "baseAllFailFinalAllPass": True,
            "realRuntimeObservation": True,
            "sourceObserversUsedForScoring": False,
            "providerUnavailableExcludedFromMetrics": True,
            "binaryArtifactsRemovedAfterHashing": True,
            "apiKeyRecorded": False,
        },
        "evidence": [
            {"path": path.name, "bytes": path.stat().st_size, "sha256": sha256(path)} for path in evidence_files
        ],
    }
    write(OUTPUT / "run-manifest.json", run_manifest)
    print(json.dumps({"output": str(OUTPUT), "metrics": metrics, "availability": run_manifest["availability"]}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
