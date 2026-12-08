#!/usr/bin/env python3
"""Shared subtask checkpoint schema validation and strict scoring helpers."""
from __future__ import annotations

from typing import Any

STATUS_NORMALIZATION = {
    "pass": "pass",
    "passed": "pass",
    "fail": "fail",
    "failed": "fail",
    "not_scored": "not_scored",
}


def normalize_case_status(row: dict[str, Any]) -> str:
    """Normalize a case result row from runtime, legacy, or snapshot matrix reports."""
    raw_status = row.get("status")
    if raw_status is not None:
        normalized = STATUS_NORMALIZATION.get(str(raw_status).strip().lower())
        if normalized:
            return normalized
    raw_semantic = row.get("semanticStatus")
    if raw_semantic is not None:
        normalized = STATUS_NORMALIZATION.get(str(raw_semantic).strip().lower())
        if normalized:
            return normalized
    if row.get("strictStatus") == "matched":
        return "pass" if row.get("observedPolarity") == "pass" else "fail"
    return "not_scored"


def resolve_task_checkpoints(
    task_meta: dict[str, Any] | None = None,
    contract: dict[str, Any] | None = None,
) -> list[dict[str, Any]] | None:
    """Resolve task checkpoints from contract or task metadata and derive missing caseIds if needed."""
    raw = None
    if isinstance(contract, dict) and contract.get("checkpoints") is not None:
        raw = contract.get("checkpoints")
    elif isinstance(task_meta, dict) and task_meta.get("checkpoints") is not None:
        raw = task_meta.get("checkpoints")
    if raw is None:
        return None
    if not isinstance(raw, list):
        return []

    derived_case_ids: dict[str, list[str]] = {}
    if isinstance(contract, dict) and isinstance(contract.get("cases"), list):
        for case in contract["cases"]:
            if not isinstance(case, dict):
                continue
            cid = case.get("caseId") or case.get("id")
            cp_id = case.get("checkpointId") or case.get("checkpoint_id")
            if isinstance(cid, str) and isinstance(cp_id, str) and cp_id:
                derived_case_ids.setdefault(cp_id, []).append(cid)

    resolved: list[dict[str, Any]] = []
    for item in raw:
        if not isinstance(item, dict):
            continue
        cp_id = item.get("checkpointId") or item.get("id")
        case_ids = item.get("caseIds") if "caseIds" in item else item.get("case_ids")
        if case_ids is None and isinstance(cp_id, str) and cp_id in derived_case_ids:
            case_ids = list(derived_case_ids[cp_id])
        resolved.append({
            "checkpointId": cp_id,
            "order": item.get("order"),
            "title": item.get("title"),
            "description": item.get("description"),
            "caseIds": list(case_ids) if isinstance(case_ids, list) else case_ids,
        })
    return resolved


def validate_checkpoints(
    checkpoints: Any,
    case_ids: list[str],
    case_checkpoint_map: dict[str, Any] | None = None,
    prefix: str = "",
    *,
    min_checkpoints: int = 2,
    id_key: str = "checkpointId",
    case_ids_key: str = "caseIds",
) -> list[str]:
    """Validate that checkpoints cleanly partition all canonical case IDs."""
    errors: list[str] = []
    label = f"{prefix}: " if prefix else ""
    if not isinstance(checkpoints, list) or len(checkpoints) < min_checkpoints:
        errors.append(f"{label}at least {min_checkpoints} checkpoints are required")
        return errors

    expected_case_set = set(case_ids)
    seen_cp_ids: set[str] = set()
    orders: list[int] = []
    assigned_cases: dict[str, str] = {}

    for index, cp in enumerate(checkpoints):
        if not isinstance(cp, dict):
            errors.append(f"{label}checkpoint {index} must be an object")
            continue
        cp_id = cp.get(id_key) or cp.get("checkpointId") or cp.get("id")
        order = cp.get("order")
        title = cp.get("title")
        description = cp.get("description")
        cp_cases = cp.get(case_ids_key) if case_ids_key in cp else (cp.get("caseIds") or cp.get("case_ids"))

        if not isinstance(cp_id, str) or not cp_id.strip():
            errors.append(f"{label}checkpoint {index} missing non-empty {id_key}")
            continue
        if cp_id in seen_cp_ids:
            errors.append(f"{label}duplicate checkpoint id {cp_id}")
        seen_cp_ids.add(cp_id)

        if type(order) is not int or order < 1:
            errors.append(f"{label}checkpoint {cp_id} order must be a positive integer")
        else:
            orders.append(order)

        if not isinstance(title, str) or not title.strip():
            errors.append(f"{label}checkpoint {cp_id} missing non-empty title")
        if not isinstance(description, str) or not description.strip():
            errors.append(f"{label}checkpoint {cp_id} missing non-empty description")

        if not isinstance(cp_cases, list) or not cp_cases or not all(isinstance(x, str) and x for x in cp_cases):
            errors.append(f"{label}checkpoint {cp_id} {case_ids_key} must be a non-empty string list")
            continue
        if len(cp_cases) != len(set(cp_cases)):
            errors.append(f"{label}checkpoint {cp_id} contains duplicate case ids")

        for cid in cp_cases:
            if cid not in expected_case_set:
                errors.append(f"{label}checkpoint {cp_id} references unknown caseId {cid}")
                continue
            if cid in assigned_cases:
                errors.append(f"{label}caseId {cid} assigned to multiple checkpoints ({assigned_cases[cid]}, {cp_id})")
                continue
            assigned_cases[cid] = cp_id

    if len(orders) == len(checkpoints) and sorted(orders) != list(range(1, len(checkpoints) + 1)):
        errors.append(f"{label}checkpoint order values must be contiguous 1..{len(checkpoints)}")

    unassigned = sorted(expected_case_set - set(assigned_cases))
    if unassigned:
        errors.append(f"{label}cases missing checkpoint assignment: {', '.join(unassigned)}")

    if case_checkpoint_map is not None:
        for cid in case_ids:
            declared = case_checkpoint_map.get(cid)
            if not isinstance(declared, str) or not declared:
                errors.append(f"{label}case {cid} missing checkpointId")
            elif declared not in seen_cp_ids:
                errors.append(f"{label}case {cid} references unknown checkpointId {declared}")
            elif cid in assigned_cases and assigned_cases[cid] != declared:
                errors.append(
                    f"{label}case {cid} checkpointId mismatch: case says {declared}, checkpoint owns {assigned_cases[cid]}"
                )

    return errors


def score_checkpoints(
    checkpoints: list[dict[str, Any]],
    case_rows: list[dict[str, Any]],
) -> tuple[dict[str, int], list[dict[str, Any]]]:
    """Score checkpoints independently using strict 100%-pass per checkpoint (Plan A)."""
    by_case_id: dict[str, dict[str, Any]] = {}
    for row in case_rows:
        if not isinstance(row, dict):
            continue
        cid = row.get("caseId") or row.get("id")
        if isinstance(cid, str) and cid:
            by_case_id[cid] = row

    ordered = sorted(checkpoints, key=lambda cp: (int(cp.get("order", 0)), str(cp.get("checkpointId") or cp.get("id") or "")))
    task_checkpoints: list[dict[str, Any]] = []
    summary = {"passed": 0, "failed": 0, "notScored": 0, "total": len(ordered)}

    for cp in ordered:
        cp_id = str(cp.get("checkpointId") or cp.get("id") or "")
        case_ids = [str(x) for x in (cp.get("caseIds") if "caseIds" in cp else cp.get("case_ids") or [])]
        passed_cases = 0
        failed_cases = 0
        not_scored_cases = 0
        for cid in case_ids:
            row = by_case_id.get(cid)
            if row is None:
                not_scored_cases += 1
                continue
            status = normalize_case_status(row)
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

        task_checkpoints.append({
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

    return summary, task_checkpoints
