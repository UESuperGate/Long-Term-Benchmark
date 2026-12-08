#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path


REPORT_EXPECTATIONS = (
    ("results/android-base.json", False),
    ("results/android-final.json", True),
    ("provenance/android-no-change-control.json", False),
    ("provenance/android-known-final-control.json", True),
)


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--migration", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    migration = args.migration.resolve()
    runtime = migration / "android/focused-runtime"
    task_contract = migration.parents[1] / "tasks/04_new_stats/transitions.json"
    canonical = migration / "canonical/transitions.json"
    errors: list[str] = []

    if canonical.read_bytes() != task_contract.read_bytes():
        errors.append("canonical transition contract differs from the extracted task")

    source_rows = []
    for role in ("base", "final"):
        project = runtime / role
        manifest = load(project / "upstream-source-manifest.json")
        compiled_files = manifest.get("compiledFiles", {})
        for row in manifest["files"]:
            immutable = project / "upstream-immutable" / row["path"]
            immutable_hash = sha256(immutable)
            if immutable_hash != row["sha256"]:
                errors.append(f"{role}:{row['path']}: immutable source mismatch")
            compiled_relative = compiled_files.get(row["path"])
            compiled_hash = None
            if not compiled_relative:
                errors.append(f"{role}:{row['path']}: no compiled production binding")
            else:
                compiled = runtime / "evaluator" / f"{role}-production" / compiled_relative
                compiled_hash = sha256(compiled)
                if compiled_hash != row["sha256"]:
                    errors.append(f"{role}:{compiled_relative}: compiled source mismatch")
            source_rows.append({
                "role": role,
                "path": row["path"],
                "gitBlob": row["gitBlob"],
                "sha256": row["sha256"],
                "compiledPath": compiled_relative,
                "compiledSha256": compiled_hash,
            })

    calibration = []
    contract_total = len(load(canonical)["cases"])
    for relative, expect_pass in REPORT_EXPECTATIONS:
        report = load(migration / relative)
        actual = report["semantic"]["summary"]
        total = len(report["semantic"]["cases"])
        if relative.startswith("results/") and total != contract_total:
            errors.append(f"{relative}: expected {contract_total} cases, got {total}")
        expected = (
            {"passed": total, "failed": 0, "notScored": 0, "total": total}
            if expect_pass
            else {"passed": 0, "failed": total, "notScored": 0, "total": total}
        )
        if total < 10 or actual != expected:
            errors.append(f"{relative}: expected {expected}, got {actual}")
        if report["diagnostics"]["sourceIntegrity"] != "passed":
            errors.append(f"{relative}: source integrity did not pass")
        calibration.append({
            "report": relative,
            "role": report["role"],
            "summary": actual,
            "adapter": report["diagnostics"]["adapter"],
            "transport": report["diagnostics"]["transport"],
            "reportSha256": sha256(migration / relative),
        })

    fail_closed = load(migration / "provenance/android-fail-closed-controls.json")
    for control in fail_closed["controls"]:
        sem = control["semantic"]
        ctrl_total = sem.get("total", 0)
        if control["scorerExit"] == 0 or ctrl_total < 10 or sem != {
            "passed": 0, "failed": 0, "notScored": ctrl_total, "total": ctrl_total
        }:
            errors.append(f"fail-closed control did not fail closed: {control['name']}")

    audit = {
        "schemaVersion": 1,
        "taskId": "04_new_stats",
        "status": "passed" if not errors else "failed",
        "canonicalContract": {
            "path": "canonical/transitions.json",
            "sha256": sha256(canonical),
            "byteIdenticalToTask": canonical.read_bytes() == task_contract.read_bytes(),
        },
        "sourceBytes": source_rows,
        "calibration": calibration,
        "failClosedControls": "provenance/android-fail-closed-controls.json",
        "errors": errors,
    }
    encoded = json.dumps(audit, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(encoded, encoding="utf-8")
    print(encoded, end="")
    return 0 if not errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
