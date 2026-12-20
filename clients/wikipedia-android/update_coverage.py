"""Bind shared-client migration progress to every inventoried upstream domain.

Status/notes/evidence live in provenance/unit-progress.json so regeneration
does not drop hand-merged evidence (descriptions, YiR, topics, offline, …).
Top-level counts are always derived from the units array.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
PROV = HERE / "provenance"
INVENTORY = ROOT / "audits/full_client_inventory_20261210/wikipedia-android"

all_units = json.loads((INVENTORY / "capability-units.json").read_text(encoding="utf-8"))["units"]
base = json.loads((INVENTORY / "r__50566-r-2026-02-04/inventory.json").read_text(encoding="utf-8"))
base_units = {u["id"]: u for u in base["capabilityUnits"]}
mapping = json.loads((PROV / "source-map.json").read_text(encoding="utf-8"))
progress_path = PROV / "unit-progress.json"
progress = json.loads(progress_path.read_text(encoding="utf-8"))
progress_units = progress.get("units") or {}

DEFAULT_NOTE = (
    "Retained in full migration scope; no completed shared-client implementation "
    "or regression claimed."
)

rows = []
for unit in all_units:
    name = unit["id"]
    active = name in base_units
    override = progress_units.get(name) or {}
    if "status" in override:
        status = override["status"]
    elif active:
        status = "not_started"
    else:
        status = "later_version_only"
    # First-version units must not be later_version_only; later-only must not be not_started.
    if active and status == "later_version_only":
        raise SystemExit(f"unit {name} is in first version but marked later_version_only")
    if (not active) and status == "not_started":
        status = "later_version_only"
    note = override.get("note") or DEFAULT_NOTE
    evidence = list(override.get("evidence") or [])
    row = {
        "id": name,
        "presentInFirstVersion": active,
        "status": status,
        "note": note,
        "versions": unit["versions"],
        "firstVersionSourceFiles": base_units.get(name, {}).get("sourceFiles", []),
    }
    if evidence:
        row["evidence"] = evidence
    rows.append(row)

# Ensure every progress key exists in inventory (no orphan overrides).
unknown = sorted(set(progress_units) - {u["id"] for u in all_units})
if unknown:
    raise SystemExit(f"unit-progress.json has unknown ids: {unknown}")

source_hashes = []
baseline = ROOT / "_sources/wikipedia-baseline-50566"
for item in mapping["mappings"]:
    for relative in item["android"]:
        path = baseline / relative
        if not path.exists():
            raise FileNotFoundError(relative)
        files = sorted(p for p in path.rglob("*") if p.is_file()) if path.is_dir() else [path]
        for source in files:
            source_relative = source.relative_to(baseline).as_posix()
            if not any(row["path"] == source_relative for row in source_hashes):
                source_hashes.append(
                    {
                        "path": source_relative,
                        "sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
                    }
                )

full = sum(r["status"] == "full" for r in rows)
partial = sum(r["status"] == "partial" for r in rows)
not_started = sum(r["status"] == "not_started" for r in rows)
later_only = sum(r["status"] == "later_version_only" for r in rows)

report = {
    "schemaVersion": 2,
    "androidRef": base["ref"],
    "androidCommit": base["commit"],
    "androidTree": base["tree"],
    "androidVariant": "prodDebug",
    "androidBuildTool": "Gradle 8.14.3 (host override; upstream wrapper is 8.13)",
    "harmonyCommit": None,
    "snapshotStatus": "implementation_in_progress",
    "fullClientParity": False,
    "taskBindingsChanged": False,
    "agentResultStarted": False,
    "unitsAcrossVersions": len(rows),
    "unitsInFirstVersion": len(base_units),
    "fullyMigratedUnits": full,
    "partiallyImplementedUnits": partial,
    "notStartedUnits": not_started,
    "laterVersionOnlyUnits": later_only,
    "unitProgressSource": "provenance/unit-progress.json",
    "units": rows,
    "reviewedSourceHashes": source_hashes,
    "limitations": [
        "Domain inventory is exhaustive at source-file level; individual behavior review is not yet complete.",
        "Partial means implementation work exists, not accepted parity; device and protocol results are separately recorded.",
        "Counts (fullyMigratedUnits / partiallyImplementedUnits / notStartedUnits / laterVersionOnlyUnits) are derived from units[].status.",
        "No new complete Harmony snapshot or benchmark calibration is claimed.",
    ],
}

(PROV / "coverage.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
summary = {k: v for k, v in report.items() if k not in ("units", "reviewedSourceHashes")}
print(json.dumps(summary, ensure_ascii=False, indent=2))
