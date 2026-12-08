#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from ltb_checkpoints import resolve_task_checkpoints, score_checkpoints  # noqa: E402


ROOT = Path(__file__).resolve().parents[1]


def load(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def semantic_counts(report: dict[str, Any]) -> dict[str, int]:
    semantic = report.get("semantic", {})
    counts = semantic.get("summary", semantic)
    result = {
        key: counts.get(key)
        for key in ("passed", "failed", "notScored", "total")
    }
    if not all(isinstance(value, int) and value >= 0 for value in result.values()):
        raise ValueError("semantic counts must be non-negative integers")
    if result["passed"] + result["failed"] + result["notScored"] != result["total"]:
        raise ValueError("semantic counts do not add up to total")
    return result  # type: ignore[return-value]


def metric(passed: int, total: int) -> dict[str, Any]:
    return {
        "passed": passed,
        "total": total,
        "rate": round(passed / total, 6) if total else None,
    }


def empty_bucket() -> dict[str, int]:
    return {
        "runs": 0,
        "codeGeneration": 0,
        "compile": 0,
        "semanticPassed": 0,
        "semanticTotal": 0,
        "checkpointPassed": 0,
        "checkpointTotal": 0,
    }


def checkpoint_counts(
    report: dict[str, Any],
    project_dir: Path | None = None,
    task_id: str | None = None,
) -> tuple[dict[str, int], list[dict[str, Any]]]:
    semantic = report.get("semantic", {})
    cases = semantic.get("cases")
    checkpoints = None
    if project_dir is not None and task_id:
        task_path = project_dir / "tasks" / task_id / "task.json"
        trans_path = project_dir / "tasks" / task_id / "transitions.json"
        task_meta = load(task_path) if task_path.is_file() else None
        contract = load(trans_path) if trans_path.is_file() else None
        checkpoints = resolve_task_checkpoints(task_meta, contract)
    if checkpoints and isinstance(cases, list):
        return score_checkpoints(checkpoints, cases)
    if isinstance(semantic.get("checkpointSummary"), dict):
        cp_sum = semantic["checkpointSummary"]
        return (
            {
                "passed": int(cp_sum.get("passed", 0)),
                "failed": int(cp_sum.get("failed", 0)),
                "notScored": int(cp_sum.get("notScored", 0)),
                "total": int(cp_sum.get("total", 0)),
            },
            list(semantic.get("taskCheckpoints", [])),
        )
    if isinstance(semantic.get("taskCheckpoints"), list) and semantic["taskCheckpoints"]:
        rows = semantic["taskCheckpoints"]
        passed = sum(1 for r in rows if r.get("status") == "pass")
        failed = sum(1 for r in rows if r.get("status") == "fail")
        not_scored = sum(1 for r in rows if r.get("status") == "not_scored")
        return {"passed": passed, "failed": failed, "notScored": not_scored, "total": len(rows)}, list(rows)
    return {"passed": 0, "failed": 0, "notScored": 0, "total": 0}, []


def add_report(
    bucket: dict[str, int],
    report: dict[str, Any],
    cp_summary: dict[str, int] | None = None,
) -> None:
    code_generation = report.get("codeGeneration", {}).get("passed")
    compile_passed = report.get("compile", {}).get("passed")
    if not isinstance(code_generation, bool) or not isinstance(compile_passed, bool):
        raise ValueError("codeGeneration.passed and compile.passed must be boolean")
    semantic = semantic_counts(report)
    if semantic["notScored"]:
        raise ValueError("formal agent report contains unscored semantic cases")
    bucket["runs"] += 1
    bucket["codeGeneration"] += int(code_generation)
    bucket["compile"] += int(compile_passed)
    bucket["semanticPassed"] += semantic["passed"]
    bucket["semanticTotal"] += semantic["total"]
    if cp_summary is not None:
        if cp_summary["notScored"]:
            raise ValueError("formal agent report contains unscored semantic checkpoints")
        bucket["checkpointPassed"] += cp_summary["passed"]
        bucket["checkpointTotal"] += cp_summary["total"]


def render(bucket: dict[str, int]) -> dict[str, Any]:
    return {
        "taskRuns": bucket["runs"],
        "codeGeneration": metric(bucket["codeGeneration"], bucket["runs"]),
        "compile": metric(bucket["compile"], bucket["runs"]),
        "semanticTestcase": metric(bucket["semanticPassed"], bucket["semanticTotal"]),
        "semanticCheckpoint": metric(bucket["checkpointPassed"], bucket["checkpointTotal"]),
    }


def summarize(run_root: Path, catalog_path: Path) -> dict[str, Any]:
    catalog = load(catalog_path)
    aggregate = empty_bucket()
    platforms = {"android": empty_bucket(), "arkts": empty_bucket()}
    projects: dict[str, Any] = {}
    rows: list[dict[str, Any]] = []

    for project_entry in catalog["projects"]:
        project_id = project_entry["projectId"]
        project_catalog_path = catalog_path.parent / project_entry["catalog"]
        project_catalog = load(project_catalog_path)
        project_buckets = {"android": empty_bucket(), "arkts": empty_bucket()}
        for task_id in project_catalog["acceptedTaskIds"]:
            for platform in ("android", "arkts"):
                report_path = run_root / project_id / task_id / f"{platform}-agent.json"
                if not report_path.is_file():
                    raise FileNotFoundError(f"missing formal report: {report_path}")
                report = load(report_path)
                if report.get("taskId") != task_id or report.get("platform") != platform:
                    raise ValueError(f"report identity mismatch: {report_path}")
                semantic = semantic_counts(report)
                cp_summary, cp_details = checkpoint_counts(report, project_catalog_path.parent, task_id)
                add_report(project_buckets[platform], report, cp_summary)
                add_report(platforms[platform], report, cp_summary)
                add_report(aggregate, report, cp_summary)
                row_entry: dict[str, Any] = {
                    "projectId": project_id,
                    "taskId": task_id,
                    "platform": platform,
                    "codeGeneration": report["codeGeneration"]["passed"],
                    "compile": report["compile"]["passed"],
                    "semanticTestcase": semantic,
                    "semanticCheckpoint": cp_summary,
                    "report": str(report_path.relative_to(run_root.parent)),
                }
                if cp_details:
                    row_entry["taskCheckpoints"] = cp_details
                rows.append(row_entry)
        projects[project_id] = {
            platform: render(project_buckets[platform])
            for platform in ("android", "arkts")
        }

    return {
        "schemaVersion": 1,
        "runId": run_root.name,
        "metrics": render(aggregate),
        "platforms": {platform: render(bucket) for platform, bucket in platforms.items()},
        "projects": projects,
        "rows": rows,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run-root", type=Path, required=True)
    parser.add_argument("--catalog", type=Path, default=ROOT / "benchmark_projects/catalog.json")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    result = summarize(args.run_root.resolve(), args.catalog.resolve())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
