from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path
from typing import Any

ROOT_SCRIPTS = Path(__file__).resolve().parents[5] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_checkpoints import score_checkpoints  # noqa: E402


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(k in actual and contains(actual[k], v) for k, v in expected.items())
    if isinstance(expected, list):
        return isinstance(actual, list) and len(actual) == len(expected) and all(
            contains(a, e) for a, e in zip(actual, expected)
        )
    if isinstance(expected, float) and isinstance(actual, (int, float)):
        return abs(float(actual) - expected) < 1e-9
    return actual == expected


def effects_match(actual: list[Any], expected: list[Any]) -> bool:
    remaining = list(actual)
    for item in expected:
        pos = next((i for i, candidate in enumerate(remaining) if contains(candidate, item)), None)
        if pos is None:
            return False
        remaining.pop(pos)
    return True


def case_steps(case: dict[str, Any]) -> list[dict[str, Any]]:
    event = case["event"]
    return list(event["steps"]) if "steps" in event else [event]


def evaluate_ui_interactions(
    case: dict[str, Any],
    episode: dict[str, Any],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> tuple[bool, list[dict[str, Any]], list[str]]:
    if ui_mode != "real_ui":
        return True, [], []
    expected_ui_steps = [step["name"] for step in case_steps(case) if step["name"] in ui_actions]
    raw_rows = episode.get("uiInteractions")
    ui_rows = [row for row in raw_rows if isinstance(row, dict)] if isinstance(raw_rows, list) else []
    if episode.get("uiInteractionMode") != "real_ui":
        return False, ui_rows, expected_ui_steps
    all_performed = all(row.get("found") is True and row.get("performed") is True for row in ui_rows)
    if not expected_ui_steps:
        return all_performed, ui_rows, expected_ui_steps
    recorded_steps = [row.get("step") for row in ui_rows]
    dedup_steps = [s for idx, s in enumerate(recorded_steps) if idx == 0 or s != recorded_steps[idx - 1]]
    return bool(ui_rows) and dedup_steps == expected_ui_steps and all_performed, ui_rows, expected_ui_steps


def ui_verification_summary(
    rows: list[dict[str, Any]],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> dict[str, Any]:
    all_interactions = [
        item
        for row in rows
        for item in (row.get("uiInteractions") or [])
        if isinstance(item, dict)
    ]
    passed = sum(1 for item in all_interactions if item.get("found") is True and item.get("performed") is True)
    return {
        "uiInteractionMode": ui_mode,
        "uiActionSteps": list(ui_actions.keys()),
        "casesWithUiActions": sum(1 for row in rows if row.get("uiInteractions")),
        "totalUiInteractions": len(all_interactions),
        "passedUiInteractions": passed,
        "failedUiInteractions": len(all_interactions) - passed,
    }


def score_case(
    case: dict[str, Any],
    episode: dict[str, Any],
    ui_mode: str | None = None,
    ui_actions: dict[str, Any] | None = None,
) -> dict[str, Any]:
    observed = episode.get("observed", {})
    expected = case["expected"]
    structural = {k: v for k, v in expected.items() if k not in {"effects", "absentEffects"}}
    names = [str(item.get("name", "")) for item in observed.get("effects", []) if isinstance(item, dict)]
    core = (
        contains(observed, structural)
        and effects_match(observed.get("effects", []), expected.get("effects", []))
        and all(token not in names for token in expected.get("absentEffects", []))
    )
    state = observed.get("state", {})
    given = episode.get("given", {})
    invoked = episode.get("invokedProductionMethods", [])
    values = [
        episode.get("givenEstablished") is True,
        episode.get("commonEntryObserved") is True and episode.get("event", {}).get("name") in invoked,
        state.get("sessionId") == given.get("sessionId") and episode.get("storageReopened") is True,
    ]
    checks = [
        {
            "invariant": text,
            "passed": values[i],
            "evidence": {"before": episode.get("before", {}), "after": episode.get("after", {})},
        }
        for i, text in enumerate(case["invariants"])
    ]
    ui_ok, ui_rows, expected_ui_steps = evaluate_ui_interactions(case, episode, ui_mode, ui_actions or {})
    ui_mounted_ok = (
        (episode.get("activityMounted") is True or episode.get("uiRendered") is True)
        and int(episode.get("renderedFrames", 0)) >= 1
    )
    boundary = [
        {
            "check": "canonical given/event reached adapter",
            "passed": episode.get("given") == case["given"] and episode.get("event") == case["event"],
        },
        {
            "check": "rendered production owner executed",
            "passed": episode.get("transitionExecuted") is True and episode.get("earlyExit") is False,
        },
        {
            "check": "production feature available",
            "passed": observed.get("featureAvailable") is True,
        },
    ]
    if ui_mode == "real_ui":
        boundary.append({
            "check": "real UI actions executed without fallback",
            "passed": ui_ok,
            "expectedUiSteps": expected_ui_steps,
        })
        boundary.append({
            "check": "activity/page UI mounted and rendered",
            "passed": ui_mounted_ok,
        })
    passed = core and all(row["passed"] for row in checks + boundary)
    row: dict[str, Any] = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "pass" if passed else "fail",
        "checkpoints": [
            {"label": "before", "state": episode.get("before", {})},
            {"label": "after", "state": episode.get("after", {})},
        ],
        "observed": observed,
        "invariantChecks": checks,
        "runtimeBoundaryChecks": boundary,
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    if ui_mode == "real_ui":
        row["uiInteractionMode"] = "real_ui"
        row["uiInteractions"] = ui_rows
    return row


def inventory(root: Path, suffixes: tuple[str, ...]) -> list[dict[str, Any]]:
    rows = []
    for path in sorted(p for p in root.rglob("*") if p.is_file() and p.suffix in suffixes and "build" not in p.parts):
        raw = path.read_bytes()
        rows.append({"path": str(path.relative_to(root)), "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)})
    return rows


source_inventory = inventory


def verified_compile_receipt(project: Path) -> dict[str, Any]:
    receipt_path = project / ".benchmark-build-receipt.json"
    if not receipt_path.is_file():
        raise RuntimeError(f"compile receipt missing: {receipt_path}")
    receipt = json.loads(receipt_path.read_text())
    if receipt.get("passed") is not True or not receipt.get("command") or not receipt.get("artifacts"):
        raise RuntimeError(f"invalid compile receipt: {receipt_path}")
    for item in receipt["artifacts"]:
        artifact_path = project / item["path"]
        raw = artifact_path.read_bytes()
        if len(raw) != item["bytes"] or hashlib.sha256(raw).hexdigest() != item["sha256"]:
            raise RuntimeError(f"compile artifact no longer matches receipt: {artifact_path}")
    return receipt


def write_report(
    path: Path,
    task: str,
    platform: str,
    role: str,
    rows: list[dict[str, Any]],
    sources: list[dict[str, Any]],
    runtime: dict[str, Any],
    episodes: list[dict[str, Any]],
    compile_info: dict[str, Any],
    *,
    ui_mode: str | None = None,
    ui_actions: dict[str, Any] | None = None,
    checkpoints: list[dict[str, Any]] | None = None,
    raw_extra: dict[str, Any] | None = None,
    diagnostics_extra: dict[str, Any] | None = None,
) -> None:
    summary = {
        "total": len(rows),
        "pass": sum(r["status"] == "pass" for r in rows),
        "fail": sum(r["status"] == "fail" for r in rows),
        "notScored": sum(r["status"] == "not_scored" for r in rows),
    }
    normalized = []
    for source_row in rows:
        row = dict(source_row)
        row.setdefault("checkpoints", [{"label": "before", "state": {}}, {"label": "after", "state": {}}])
        row["productionSources"] = [dict(source) for source in sources]
        normalized.append(row)
    semantic: dict[str, Any] = {
        "passed": summary["pass"],
        "failed": summary["fail"],
        "notScored": summary["notScored"],
        "total": summary["total"],
        "cases": normalized,
    }
    if isinstance(checkpoints, list) and checkpoints:
        cp_summary, task_cps = score_checkpoints(checkpoints, normalized)
        semantic["checkpointSummary"] = cp_summary
        semantic["taskCheckpoints"] = task_cps
    ui_telemetry = ui_verification_summary(normalized, ui_mode, ui_actions or {})

    path.parent.mkdir(parents=True, exist_ok=True)
    raw_path = path.with_name(path.stem + ".raw.json")
    raw_payload: dict[str, Any] = {
        "schemaVersion": 1,
        "taskId": task,
        "platform": platform,
        "role": role,
        "uiInteractionMode": ui_mode,
        "episodes": episodes,
    }
    if raw_extra:
        raw_payload.update(raw_extra)
    raw_path.write_text(json.dumps(raw_payload, indent=2, ensure_ascii=False) + "\n")
    raw_bytes = raw_path.read_bytes()

    diagnostics: dict[str, Any] = {
        "sourceObserver": False,
        "adapter": "ready" if summary["notScored"] == 0 else "unavailable",
        "transport": "ready" if summary["notScored"] == 0 else "incomplete",
        "uiInteractionMode": ui_mode,
        "rawEvidence": {
            "path": raw_path.name,
            "sha256": hashlib.sha256(raw_bytes).hexdigest(),
            "bytes": len(raw_bytes),
        },
    }
    if diagnostics_extra:
        diagnostics.update(diagnostics_extra)

    code_generation = {"passed": None, "candidateRole": role, "changedProductionFiles": []}
    report: dict[str, Any] = {
        "schemaVersion": 3,
        "taskId": task,
        "platform": platform,
        "role": role,
        "uiInteractionMode": ui_mode,
        "observationMode": "runtime_state_transition",
        "codeGeneration": code_generation,
        "compile": compile_info,
        "semantic": semantic,
        "uiVerification": ui_telemetry,
        "diagnostics": diagnostics,
        "summary": summary,
        "runtime": runtime,
        "sources": sources,
        "cases": normalized,
    }
    path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
