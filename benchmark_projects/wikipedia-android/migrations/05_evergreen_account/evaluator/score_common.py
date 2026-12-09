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
        return isinstance(actual, dict) and all(key in actual and contains(actual[key], value) for key, value in expected.items())
    if isinstance(expected, list):
        return actual == expected
    return actual == expected


def effects_match(actual: list[Any], expected: list[Any]) -> bool:
    remaining = list(actual)
    for item in expected:
        index = next((i for i, candidate in enumerate(remaining) if contains(candidate, item)), None)
        if index is None:
            return False
        remaining.pop(index)
    return True


def effect_names(episode: dict[str, Any]) -> list[str]:
    effects = episode.get("observed", {}).get("effects", [])
    return [str(item.get("name", item.get("leaf", ""))) for item in effects if isinstance(item, dict)]


def core_matches(case: dict[str, Any], episode: dict[str, Any]) -> bool:
    actual = episode.get("observed", {})
    expected = case["expected"]
    structural = {key: value for key, value in expected.items() if key not in {"effects", "absentEffects"}}
    names = " ".join(effect_names(episode)).lower()
    return (contains(actual, structural)
            and effects_match(actual.get("effects", []), expected.get("effects", []))
            and all(str(token).lower() not in names for token in expected.get("absentEffects", [])))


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
    if not ui_rows or not all_performed:
        return False, ui_rows, expected_ui_steps
    expected_expanded: list[str] = []
    for step_name in expected_ui_steps:
        spec = ui_actions.get(step_name, {})
        repeat = len(spec.get("actions", [])) if spec.get("type") == "sequence" else 1
        expected_expanded.extend([step_name] * max(1, repeat))
    recorded_steps = [row.get("step") for row in ui_rows]
    return recorded_steps == expected_expanded, ui_rows, expected_ui_steps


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


def invariant_values(key: str, episode: dict[str, Any]) -> list[bool]:
    before = episode.get("before", {})
    after = episode.get("after", {})
    state = after.get("state", {})
    persistence = after.get("persistence", {})
    effects = after.get("effects", [])
    names = effect_names(episode)
    history = after.get("historyDays", [])
    decision = after.get("decision", {})
    decision_after = after.get("decisionAfterRelaunch", {})
    if key == "first_eligibility_records_impression":
        return [history == ["2026-08-25", "2026-08-26"],
                decision.get("shouldShow") is True and "queryDistinctReadingDaysWithinHistoryCutoff" in names,
                persistence.get("impressions") == 1 and state.get("visible") is True]
    if key == "maybe_later_requires_two_return_days":
        return [persistence.get("impressions") == 1,
                any(item.get("name") == "countDistinctReturnReadingDays" and item.get("count") == 1 for item in effects),
                decision.get("shouldShow") is False and state.get("accountEncouragementVisible") is False]
    if key == "close_permanently_dismisses":
        return [before.get("state", {}).get("visible") is True,
                persistence.get("impressions") == 100 and episode.get("storageReopened") is True,
                decision_after.get("shouldShow") is False and state.get("accountEncouragementVisible") is False]
    if key == "create_account_success_finishes_and_suppresses":
        return ["launchRegistrationFirstAuthentication" in names and "finishAccountEncouragementAfterLoginResult" in names,
                state.get("account") == "registered",
                persistence.get("impressions") == 1 and decision_after.get("shouldShow") is False]
    if key == "registered_account_is_suppressed":
        return [len(history) == 2 and decision.get("shouldShow") is False,
                names and names[0] == "readPermanentAccountState" and "queryDistinctReadingDaysWithinHistoryCutoff" not in names,
                decision.get("evaluated") is True and state.get("accountEncouragementVisible") is False]
    if key == "external_article_deep_link_is_suppressed":
        return [episode.get("ordinaryLaunchPositiveControl") is True,
                persistence.get("impressions") == 0 and after.get("routing", {}).get("encouragementConsidered") is False,
                state.get("surface") == "article" and state.get("article") == "en:Ada_Lovelace"]
    if key == "stale_history_does_not_qualify":
        return [history == ["2025-08-31", "2025-09-01"],
                any(item.get("name") == "queryDistinctReadingDaysWithinHistoryCutoff" and item.get("qualifyingDays") == 0 for item in effects),
                persistence.get("impressions") == 0 and persistence.get("lastImpressionDate") == ""]
    if key == "invalid_persisted_date_fails_closed":
        return [any(item.get("name") == "parsePersistedLastImpressionDate" and item.get("result") == "invalid" for item in effects),
                "countDistinctReturnReadingDays" not in names,
                decision.get("completedWithoutException") is True and state.get("surface") == "main"]
    if key == "two_return_days_trigger_second_impression":
        return [all(day > "2026-08-30" for day in history), len(set(history)) == 2,
                persistence.get("impressions") == 2 and persistence.get("lastImpressionDate") == "2026-09-02"]
    if key == "too_recent_history_does_not_qualify":
        return [history == ["2026-08-29", "2026-08-30"],
                any(item.get("name") == "queryDistinctReadingDaysWithinHistoryCutoff" and item.get("qualifyingDays") == 2 for item in effects),
                decision.get("shouldShow") is False and persistence.get("impressions") == 0]
    if key == "same_day_as_impression_does_not_count_as_return_day":
        return [persistence.get("impressions") == 1,
                any(item.get("name") == "countDistinctReturnReadingDays" and item.get("count") == 0 for item in effects),
                decision.get("shouldShow") is False and state.get("accountEncouragementVisible") is False]
    if key == "maybe_later_dismisses_to_main_without_permanent_cap":
        return [before.get("state", {}).get("visible") is True,
                "finishAccountEncouragement" in names and persistence.get("impressions") == 1,
                state.get("surface") == "main" and state.get("accountEncouragementVisible") is False]
    if key == "create_account_cancelled_preserves_eligibility":
        return ["launchRegistrationFirstAuthentication" in names and "finishAccountEncouragementAfterLoginResult" not in names,
                state.get("account") != "registered" and persistence.get("impressions") == 1,
                decision_after.get("evaluated") is True and decision_after.get("shouldShow") is False]
    return [persistence.get("impressions") == 2,
            "countDistinctReturnReadingDays" not in names and decision.get("shouldShow") is False,
            persistence.get("lastImpressionDate") == "2026-08-30"]


def score_case(
    case: dict[str, Any],
    episode: dict[str, Any],
    *,
    ui_mode: str | None = None,
    ui_actions: dict[str, Any] | None = None,
    platform: str | None = None,
) -> dict[str, Any]:
    values = invariant_values(case["key"], episode)
    checks = [{"invariant": text, "passed": bool(values[index]), "evidence": {
        "before": episode.get("before", {}), "after": episode.get("after", {})
    }} for index, text in enumerate(case.get("invariants", []))]
    observed = episode.get("observed", {})
    ui_ok, ui_rows, expected_ui_steps = evaluate_ui_interactions(case, episode, ui_mode, ui_actions or {})
    if platform == "android":
        surface_ok = episode.get("activityMounted") is True and int(episode.get("renderedFrames", 0)) >= 2
    elif platform == "arkts":
        surface_ok = (
            episode.get("mounted") is True
            and episode.get("uiRendered") is True
            and int(episode.get("renderedFrames", 0)) >= 2
        )
    else:
        surface_ok = True

    boundary = [
        {"check": "canonical given/event reached the evaluator adapter", "passed": episode.get("given") == case["given"] and episode.get("event") == case["event"]},
        {"check": "real page owner executed production methods", "passed": episode.get("commonEntryObserved") is True and bool(episode.get("invokedProductionMethods"))},
        {"check": "production feature is available", "passed": observed.get("featureAvailable") is True},
        {"check": "production persistence was reopened", "passed": episode.get("storageReopened") is True},
        {"check": "transition completed without evaluator early exit", "passed": episode.get("transitionExecuted") is True and episode.get("earlyExit") is False},
    ]
    if ui_mode == "real_ui":
        boundary.append({"check": "UI surface mounted and rendered live frames", "passed": surface_ok})
        boundary.append({"check": "expected user UI steps executed via real OS control interaction", "passed": ui_ok})
    passed = core_matches(case, episode) and all(item["passed"] for item in checks + boundary)
    row: dict[str, Any] = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "pass" if passed else "fail",
        "observed": observed,
        "checkpoints": [{"label": "before", "state": episode.get("before", {})},
                        {"label": "after", "state": episode.get("after", {})}],
        "invariantChecks": checks,
        "runtimeBoundaryChecks": boundary,
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    if ui_mode == "real_ui":
        row["uiInteractionMode"] = "real_ui"
        row["uiInteractions"] = ui_rows
        row["expectedUiSteps"] = expected_ui_steps
        row["renderedFrames"] = episode.get("renderedFrames")
        if platform == "android":
            row["activityMounted"] = episode.get("activityMounted")
        elif platform == "arkts":
            row["mounted"] = episode.get("mounted")
            row["uiRendered"] = episode.get("uiRendered")
    return row


def source_inventory(root: Path, suffixes: tuple[str, ...]) -> list[dict[str, Any]]:
    rows = []
    for path in sorted(p for p in root.rglob("*") if p.is_file() and p.suffix in suffixes and "build" not in p.parts):
        data = path.read_bytes()
        rows.append({"path": str(path.relative_to(root)), "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)})
    return rows


def file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_report(
    output: Path,
    task_id: str,
    platform: str,
    role: str,
    rows: list[dict[str, Any]],
    sources: list[dict[str, Any]],
    runtime: dict[str, Any],
    episodes: list[dict[str, Any]],
    *,
    contract: dict[str, Any] | None = None,
    ui_mode: str | None = None,
    ui_actions: dict[str, Any] | None = None,
    diagnostics: dict[str, Any] | None = None,
    compile_info: dict[str, Any] | None = None,
    code_generation: dict[str, Any] | None = None,
) -> None:
    for row in rows:
        if row.get("status") in {"pass", "fail"}:
            row.setdefault("productionSources", sources)
    summary = {"total": len(rows), "pass": sum(row["status"] == "pass" for row in rows),
               "fail": sum(row["status"] == "fail" for row in rows),
               "notScored": sum(row["status"] == "not_scored" for row in rows)}
    semantic_payload: dict[str, Any] = {
        "passed": summary["pass"],
        "failed": summary["fail"],
        "notScored": summary["notScored"],
        "total": summary["total"],
        "cases": rows,
    }
    if contract and isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps

    output.parent.mkdir(parents=True, exist_ok=True)
    raw_path = output.with_name(output.stem + ".raw.json")
    raw_path.write_text(json.dumps({
        "schemaVersion": 1,
        "taskId": task_id,
        "platform": platform,
        "role": role,
        "uiInteractionMode": ui_mode,
        "episodes": episodes,
    }, indent=2, ensure_ascii=False) + "\n")

    report: dict[str, Any] = {
        "schemaVersion": 2,
        "taskId": task_id,
        "platform": platform,
        "role": role,
        "observationMode": "runtime_state_transition",
        "summary": summary,
        "semantic": semantic_payload,
        "runtime": runtime,
        "sources": sources,
        "cases": rows,
    }
    if ui_mode is not None:
        report["uiInteractionMode"] = ui_mode
        report["uiVerification"] = ui_verification_summary(rows, ui_mode, ui_actions or {})
    if code_generation is not None:
        report["codeGeneration"] = code_generation
    if compile_info is not None:
        report["compile"] = compile_info
    if diagnostics is not None:
        diag = dict(diagnostics)
        diag["rawEvidence"] = {"path": raw_path.name, "sha256": file_sha256(raw_path), "bytes": raw_path.stat().st_size}
        report["diagnostics"] = diag
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
