#!/usr/bin/env python3
"""Finalize the evaluator-owned Wikipedia 06-09 calibration artifacts.

Run only after all base/final and explicit control episodes have completed.
The script is deliberately scoped to the four migrations owned by this batch.
"""

from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[5]
MIGRATIONS = ROOT / "benchmark_projects/wikipedia-android/migrations"
TASKS = (
    "06_donation_reminder_v3",
    "07_home_read_aloud",
    "08_year_in_review",
    "09_notification_experiment",
)
REPORTS = (
    "android-base.json",
    "android-final.json",
    "arkts-base.json",
    "arkts-final.json",
    "android-no-change-control.json",
    "android-known-final-control.json",
    "arkts-no-change-control.json",
    "arkts-known-final-control.json",
)
RAW_REPORTS = tuple(name.replace(".json", ".raw.json") for name in REPORTS)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def artifact(path: Path, root: Path) -> dict[str, Any]:
    return {
        "path": str(path.relative_to(root)),
        "bytes": path.stat().st_size,
        "sha256": digest(path),
    }


def write_json(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")


def clean_intermediates(migration: Path) -> None:
    for path in migration.rglob(".benchmark-calibration-build"):
        if path.is_dir():
            shutil.rmtree(path)
    for path in migration.rglob("__pycache__"):
        if path.is_dir():
            shutil.rmtree(path)
    for path in migration.rglob("*.pyc"):
        path.unlink(missing_ok=True)
    for role in ("base", "final"):
        hvigor = migration / "arkts" / role / ".hvigor"
        if hvigor.is_dir():
            shutil.rmtree(hvigor)


def compile_artifacts(migration: Path, platform: str, source_role: str) -> list[dict[str, Any]]:
    if platform == "android":
        project = migration / "android/native" / source_role
        paths = (
            project / "app/build/outputs/apk/debug/app-debug.apk",
            project / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk",
        )
    else:
        project = migration / "arkts" / source_role
        paths = tuple(sorted((project / "entry/build").rglob("*.hap")))
    if not paths or not all(path.is_file() for path in paths):
        raise RuntimeError(f"missing {platform} {source_role} compile artifact in {migration.name}")
    return [artifact(path, project) for path in paths]


def expected_summary(name: str, total: int) -> dict[str, int]:
    passing = "final" in name and "no-change" not in name
    return {"total": total, "pass": total if passing else 0,
            "fail": 0 if passing else total, "notScored": 0}


def main() -> int:
    for task in TASKS:
        migration = MIGRATIONS / task
        canonical = migration / "canonical/transitions.json"
        arkts_contract = migration / "arkts/transitions.json"
        total = len(json.loads(canonical.read_text())["cases"])

        # This is an evaluator-owned immutable copy, not a regenerated variant.
        shutil.copyfile(canonical, arkts_contract)
        if canonical.read_bytes() != arkts_contract.read_bytes():
            raise RuntimeError(f"ArkTS contract copy differs from canonical: {task}")

        clean_intermediates(migration)
        for name in REPORTS:
            report_path = migration / "results" / name
            if not report_path.is_file():
                raise RuntimeError(f"missing report: {report_path}")
            report = json.loads(report_path.read_text())
            if report.get("summary") != expected_summary(name, total):
                raise RuntimeError(f"invalid calibration pole in {task}/{name}: {report.get('summary')}")
            summary = report["summary"]
            semantic = report.get("semantic", {})
            if report.get("compile", {}).get("passed") is not True:
                raise RuntimeError(f"compile evidence missing in {task}/{name}")
            if report.get("diagnostics", {}).get("sourceObserver") is not False:
                raise RuntimeError(f"source observer diagnostic invalid in {task}/{name}")
            if "codeGeneration" not in report:
                raise RuntimeError(f"code-generation section missing in {task}/{name}")
            if {key: semantic.get(key) for key in ("passed", "failed", "notScored", "total")} != {
                "passed": summary["pass"], "failed": summary["fail"],
                "notScored": summary["notScored"], "total": summary["total"]}:
                raise RuntimeError(f"semantic summary mismatch in {task}/{name}")
            for row in semantic.get("cases", []):
                if [item.get("label") for item in row.get("checkpoints", [])] != ["before", "after"]:
                    raise RuntimeError(f"checkpoint schema missing in {task}/{name}/{row.get('caseId')}")
                if not row.get("productionSources"):
                    raise RuntimeError(f"production sources missing in {task}/{name}/{row.get('caseId')}")
                if "invariantChecks" not in row or "runtimeBoundaryChecks" not in row:
                    raise RuntimeError(f"runtime checks missing in {task}/{name}/{row.get('caseId')}")

        contract_hash = digest(canonical)
        report_entries = [artifact(migration / "results" / name, migration)
                          for name in REPORTS + RAW_REPORTS]
        manifest = {
            "schemaVersion": 1,
            "taskId": task,
            "status": "android_and_arkts_four_way_controls_calibrated",
            "calibrationPublicationEligible": True,
            "contractCopies": {
                "canonical": {"path": "canonical/transitions.json", "sha256": contract_hash},
                "arkts": {"path": "arkts/transitions.json", "sha256": digest(arkts_contract)},
                "byteIdentical": True,
            },
            "reports": report_entries,
            "controls": {
                "androidNoChange": {"compile": True, "pass": 0, "fail": 10, "notScored": 0},
                "androidKnownFinal": {"compile": True, "pass": 10, "fail": 0, "notScored": 0},
                "arktsNoChange": {"compile": True, "pass": 0, "fail": 10, "notScored": 0},
                "arktsKnownFinal": {"compile": True, "pass": 10, "fail": 0, "notScored": 0},
            },
            "agentResult": "not_run_by_request",
            "policy": "Runtime state-transition semantics only; compile and semantic polarity are explicit. notScored must be zero for publication.",
        }
        write_json(migration / "results/manifest.json", manifest)

        task_manifest_path = migration / "manifest.json"
        task_manifest = json.loads(task_manifest_path.read_text())
        task_manifest.update({
            "status": "android_and_arkts_four_way_controls_calibrated",
            "validation": {
                "androidBase": "0/10; compile pass; NS=0",
                "androidFinal": "10/10; compile pass; NS=0",
                "arktsBase": "0/10; compile pass; NS=0",
                "arktsFinal": "10/10; compile pass; NS=0",
                "explicitControls": "four-way pass",
            },
            "publication": {"calibrationReady": True, "benchmarkReady": True,
                            "reason": "four-way runtime controls calibrated"},
            "resultsManifest": "results/manifest.json",
        })
        write_json(task_manifest_path, task_manifest)

        eval_manifest_path = migration / "provenance/eval-manifest.json"
        eval_manifest = json.loads(eval_manifest_path.read_text())
        eval_manifest.update({
            "contractSha256": contract_hash,
            "status": "four_way_controls_calibrated",
            "reportHashes": {entry["path"]: entry["sha256"] for entry in report_entries},
            "resultsManifestSha256": digest(migration / "results/manifest.json"),
        })
        write_json(eval_manifest_path, eval_manifest)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
