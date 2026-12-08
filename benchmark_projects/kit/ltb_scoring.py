#!/usr/bin/env python3
"""Shared scoring for kit-v2 tasks: runtime owner episodes against canonical transitions.

An episode is produced by an evaluator-owned harness that constructs the task's
production page owner (named in the public integration contract), mounts the
canonical `given`, dispatches every canonical event step, and snapshots before and
after. Scoring is a deep subset match on state (extra candidate fields are allowed),
an ordered match on effects (each expected effect is a subset of the observed one,
and no extra effects are allowed), and absence of prohibited effect names.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

SOURCE_SUFFIXES = {".kt", ".java", ".ets", ".ts"}
SKIP_PARTS = {"build", ".gradle", ".hvigor", "oh_modules", "node_modules", "ltbprobe", "androidTest"}


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(k in actual and contains(actual[k], v) for k, v in expected.items())
    if isinstance(expected, list):
        return isinstance(actual, list) and len(actual) == len(expected) and all(
            contains(a, e) for a, e in zip(actual, expected)
        )
    if isinstance(expected, float) or isinstance(actual, float):
        return isinstance(actual, (int, float)) and not isinstance(actual, bool) and abs(float(actual) - float(expected)) < 1e-9
    return actual == expected


def steps(case: dict[str, Any]) -> list[dict[str, Any]]:
    event = case["event"]
    return list(event["steps"]) if "steps" in event else [event]


def effect_names(effects: list[Any]) -> set[str]:
    return {e.get("name") for e in effects if isinstance(e, dict)}


def effects_match(observed: Any, expected: dict[str, Any]) -> bool:
    wanted = expected.get("effects", [])
    key = expected.get("effectsOrderKey")
    if not key:
        return contains(observed, wanted)
    if not isinstance(observed, list):
        return False

    # Order is only defined within each group (e.g. per target room); groups may interleave.
    def grouped(rows: list[Any]) -> dict[str, list[Any]]:
        result: dict[str, list[Any]] = {}
        for row in rows:
            group = str(row.get(key, "")) if isinstance(row, dict) else ""
            result.setdefault(group, []).append(row)
        return result

    got, exp = grouped(observed), grouped(wanted)
    return set(got) == set(exp) and all(contains(got[g], exp[g]) for g in exp)


def score_case(case: dict[str, Any], episode: dict[str, Any]) -> dict[str, Any]:
    expected = case["expected"]
    observed_state = episode.get("after", {}).get("state")
    effects = episode.get("effects", [])
    trace = episode.get("invokedMethods", [])
    dispatched = [s.get("name") for s in episode.get("dispatched", [])]
    checks = [
        ("given mounted through the production owner before the event", episode.get("mounted") is True and isinstance(episode.get("before", {}).get("state"), dict)),
        ("every canonical event step was dispatched in order", dispatched == [s["name"] for s in steps(case)]),
        ("no harness exception during mount, dispatch, or snapshot", not episode.get("error")),
        ("observed state matches the expected projection", contains(observed_state, expected.get("state", {}))),
        ("observed effects match the expected ordered effects", effects_match(effects, expected)),
        ("prohibited effects were not emitted", not (set(expected.get("absentEffects", [])) & effect_names(effects))),
    ]
    ui_mode = episode.get("uiInteractionMode")
    ui_rows = episode.get("uiInteractions") if isinstance(episode.get("uiInteractions"), list) else []
    if ui_mode == "real_ui":
        ui_ok = all(
            isinstance(r, dict) and r.get("found") is True and r.get("performed") is True
            for r in ui_rows
        )
        checks.append(("every user UI step executed via real on-screen control interaction", ui_ok))
    rows = [{"check": name, "passed": bool(ok)} for name, ok in checks]
    scored = {
        "status": "pass" if all(r["passed"] for r in rows) else "fail",
        "invariantChecks": rows,
        "observed": {"state": observed_state, "effects": effects},
        "checkpoints": [
            {"label": "before", "state": episode.get("before", {}).get("state")},
            {"label": "after", "state": observed_state},
        ],
        "productionTrace": trace,
    }
    if ui_mode == "real_ui":
        scored["uiInteractionMode"] = "real_ui"
        scored["uiInteractions"] = ui_rows
    return scored


def score_checkpoints(
    checkpoints: list[dict[str, Any]],
    rows: list[dict[str, Any]],
) -> tuple[dict[str, int], list[dict[str, Any]]]:
    """Score subtask checkpoints independently: a checkpoint passes iff all of its cases pass."""
    by_case_id = {
        str(row["caseId"]): row
        for row in rows
        if isinstance(row, dict) and row.get("caseId")
    }
    ordered = sorted(
        checkpoints,
        key=lambda cp: (int(cp.get("order", 0)), str(cp.get("checkpointId", ""))),
    )
    summary = {"passed": 0, "failed": 0, "notScored": 0, "total": len(ordered)}
    details: list[dict[str, Any]] = []
    for cp in ordered:
        cp_id = str(cp.get("checkpointId", ""))
        case_ids = [str(cid) for cid in cp.get("caseIds", [])]
        passed_cases = 0
        failed_cases = 0
        not_scored_cases = 0
        for cid in case_ids:
            row = by_case_id.get(cid)
            status = row.get("status") if row else "not_scored"
            if status == "pass":
                passed_cases += 1
            elif status == "fail":
                failed_cases += 1
            else:
                not_scored_cases += 1
        total_cases = len(case_ids)
        if total_cases == 0 or not_scored_cases > 0:
            cp_status = "not_scored"
            summary["notScored"] += 1
        elif passed_cases == total_cases:
            cp_status = "pass"
            summary["passed"] += 1
        else:
            cp_status = "fail"
            summary["failed"] += 1
        details.append({
            "checkpointId": cp_id,
            "order": cp.get("order"),
            "title": cp.get("title"),
            "status": cp_status,
            "passedCases": passed_cases,
            "failedCases": failed_cases,
            "notScoredCases": not_scored_cases,
            "totalCases": total_cases,
            "caseIds": case_ids,
        })
    return summary, details


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_inventory(project: Path) -> list[dict[str, Any]]:
    rows = []
    for path in sorted(project.rglob("*")):
        rel = path.relative_to(project)
        if not path.is_file() or path.suffix not in SOURCE_SUFFIXES or SKIP_PARTS & set(rel.parts):
            continue
        if "src" not in rel.parts:
            continue
        rows.append({"path": str(rel), "bytes": path.stat().st_size, "sha256": sha256(path)})
    return rows


def report(contract: dict[str, Any], platform: str, role: str, runtime: str, transport: str,
           project: Path, rows: list[dict[str, Any]], setup_error: str | None, compiled: bool) -> dict[str, Any]:
    sources = source_inventory(project)
    for row in rows:
        row["productionSources"] = sources
    summary = {
        "passed": sum(r["status"] == "pass" for r in rows),
        "failed": sum(r["status"] == "fail" for r in rows),
        "notScored": sum(r["status"] == "not_scored" for r in rows),
        "total": len(rows),
    }
    semantic_payload: dict[str, Any] = {"summary": summary, "cases": rows}
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        checkpoint_summary, task_checkpoints = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = checkpoint_summary
        semantic_payload["taskCheckpoints"] = task_checkpoints
    return {
        "schemaVersion": 2,
        "taskId": contract["taskId"],
        "platform": platform,
        "role": role,
        "observationMode": "runtime_state_transition",
        "runtime": runtime,
        "codeGeneration": {"passed": bool(sources), "changedProductionFiles": sources},
        "compile": {"passed": compiled},
        "semantic": semantic_payload,
        "diagnostics": {
            "adapter": "ready" if not setup_error else "unavailable",
            "transport": transport if not setup_error else "unavailable",
            "sourceObserver": False,
            "setupError": setup_error,
        },
    }


def not_scored(case: dict[str, Any], diagnostic: str) -> dict[str, Any]:
    row = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "not_scored",
        "observed": None,
        "diagnostic": diagnostic[-4000:],
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    return row


def write(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
