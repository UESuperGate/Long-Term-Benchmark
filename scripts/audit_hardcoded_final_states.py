#!/usr/bin/env python3
"""Flag ground-truth finals that embed canonical expected states verbatim.

A final that contains a case's expected state JSON literally is a lookup table keyed
on fixtures, not a migration of upstream behavior (testgen/migration skill gates).
Exit status 1 when any accepted task-platform is affected.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SUFFIXES = {".java", ".kt", ".ets", ".ts"}
NON_PRODUCTION_DIRS = {"evaluator", "stubs", ".benchmark-evaluator", "build", ".hvigor", "oh_modules", "node_modules"}


def final_sources(migration: Path, platform: str) -> str:
    rows = []
    for path in sorted((migration / platform).rglob("*")):
        if path.is_file() and path.suffix in SUFFIXES and "final" in path.parts and not NON_PRODUCTION_DIRS & set(path.relative_to(migration).parts):
            rows.append(path.read_text(encoding="utf-8", errors="ignore"))
    return re.sub(r'\\"', '"', "\n".join(rows))


def audit(migration: Path) -> dict:
    contract = json.loads((migration / "canonical/transitions.json").read_text(encoding="utf-8"))
    result = {}
    for platform in ("android", "arkts"):
        text = final_sources(migration, platform)
        embedded = []
        for case in contract["cases"]:
            state = json.dumps(case["expected"].get("state", case["expected"]), ensure_ascii=False, separators=(",", ":"))
            if len(state) > 20 and state in text:
                embedded.append(case["caseId"])
        result[platform] = {"embeddedExpectedStates": len(embedded), "cases": len(contract["cases"]), "caseIds": embedded}
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=ROOT / "benchmark_projects")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    report, failing_accepted, failing_candidate = {}, [], []
    for catalog_path in sorted(args.root.resolve().glob("*/catalog.json")):
        catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
        project = catalog_path.parent
        seen: set[str] = set()
        task_ids: list[str] = []
        for bucket in ("acceptedTaskIds", "candidateTaskIds", "saturatedTaskIds", "excludedTaskIds"):
            for tid in catalog.get(bucket, []):
                if tid not in seen:
                    seen.add(tid)
                    task_ids.append(tid)
        for task_id in task_ids:
            migration = project / "migrations" / task_id
            if not (migration / "canonical/transitions.json").is_file():
                continue
            row = audit(migration)
            report[f"{project.name}/{task_id}"] = row
            invalid = catalog.get("platformInvalidations", {}).get(task_id, [])
            for platform, value in row.items():
                if not value["embeddedExpectedStates"] or platform in invalid:
                    continue
                if task_id in catalog.get("acceptedTaskIds", []):
                    failing_accepted.append(f"{project.name}/{task_id}/{platform}")
                elif task_id in catalog.get("candidateTaskIds", []):
                    failing_candidate.append(f"{project.name}/{task_id}/{platform}")
    out = {
        "schemaVersion": 1,
        "tasks": report,
        "unflaggedAcceptedViolations": failing_accepted,
        "unflaggedCandidateViolations": failing_candidate,
    }
    text = json.dumps(out, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(text, encoding="utf-8")
    print(json.dumps({
        "unflaggedAcceptedViolations": failing_accepted,
        "unflaggedCandidateViolations": failing_candidate,
    }, indent=2))
    return 1 if (failing_accepted or failing_candidate) else 0


if __name__ == "__main__":
    raise SystemExit(main())
