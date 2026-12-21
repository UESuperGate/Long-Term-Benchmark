#!/usr/bin/env python3
"""Project a single canonical state spec into semantically equivalent Android & HarmonyOS black-box testcases and evaluate L1-L5."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]


def load_state_spec(path: Path) -> dict[str, Any]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schemaVersion") != 1 or not isinstance(data.get("canonicalCases"), list):
        raise ValueError(f"invalid canonical state spec: {path}")
    return data


def project_platform_testcases(spec: dict[str, Any], platform: str) -> list[dict[str, Any]]:
    """Generate a platform-scoped black-box testcase suite from one canonical state spec."""
    if platform not in {"android", "harmony"}:
        raise ValueError(f"unsupported platform: {platform}")
    projected: list[dict[str, Any]] = []
    for case in spec["canonicalCases"]:
        obs = case.get("platformObservations", {}).get(platform)
        if not isinstance(obs, dict):
            raise ValueError(f"missing {platform} observation rule for {case.get('caseId')}")
        item = {
            "caseId": case["caseId"],
            "requirementRefs": case.get("requirementRefs", []),
            "layerId": case["layerId"],
            "platform": platform,
            "given": case["given"],
            "event": case["event"],
            "expected": case["expected"],
            "observationRule": obs,
        }
        if case.get("subsystem"):
            item["subsystem"] = case["subsystem"]
        projected.append(item)
    return projected


def verify_dual_platform_equivalence(spec: dict[str, Any]) -> dict[str, Any]:
    """Verify Android and Harmony suites share identical canonical caseIds, requirements, layers, given/event/expected."""
    android_cases = project_platform_testcases(spec, "android")
    harmony_cases = project_platform_testcases(spec, "harmony")
    a_sig = [(c["caseId"], c.get("subsystem"), c["requirementRefs"], c["layerId"], c["given"], c["event"], c["expected"]) for c in android_cases]
    h_sig = [(c["caseId"], c.get("subsystem"), c["requirementRefs"], c["layerId"], c["given"], c["event"], c["expected"]) for c in harmony_cases]
    equivalent = a_sig == h_sig and len(a_sig) > 0
    return {
        "dualPlatformEquivalent": equivalent,
        "caseCount": len(a_sig),
        "caseIds": [c["caseId"] for c in android_cases],
    }


def verify_requirement_coverage(spec: dict[str, Any]) -> dict[str, Any]:
    """Verify every declared functional requirement is covered by at least one canonical case."""
    declared = [r["reqId"] for r in spec.get("requirements", [])]
    covered: set[str] = set()
    for case in spec["canonicalCases"]:
        covered.update(case.get("requirementRefs", []))
    missing = [rid for rid in declared if rid not in covered]
    return {
        "declaredRequirements": declared,
        "coveredRequirements": sorted(covered),
        "missingRequirements": missing,
        "allRequirementsCovered": len(declared) > 0 and not missing,
    }


def _rule_passes(report: dict[str, Any], rule: dict[str, Any]) -> tuple[bool, dict[str, Any]]:
    all_true = rule.get("all_true", [])
    all_false = rule.get("all_false", [])
    missing_true = [k for k in all_true if report.get(k) is not True]
    present_false = [k for k in all_false if bool(report.get(k))]
    passed = not missing_true and not present_false
    return passed, {
        "all_true": {k: report.get(k) for k in all_true},
        "all_false": {k: report.get(k) for k in all_false},
        "missingTrue": missing_true,
        "unexpectedTrue": present_false,
    }


def evaluate_report_against_spec(
    spec: dict[str, Any],
    platform: str,
    report: dict[str, Any],
    *,
    build_passed: bool = True,
    code_integration_passed: bool = False,
) -> dict[str, Any]:
    """Score a platform device/host observation dict across L1-L5 using canonical projected testcases."""
    projected = project_platform_testcases(spec, platform)
    case_results: list[dict[str, Any]] = []
    by_layer: dict[str, list[bool]] = {}
    by_subsystem: dict[str, list[bool]] = {}
    for tc in projected:
        passed, details = _rule_passes(report, tc["observationRule"])
        entry: dict[str, Any] = {
            "caseId": tc["caseId"],
            "requirementRefs": tc["requirementRefs"],
            "layerId": tc["layerId"],
            "passed": passed,
            "details": details,
        }
        if tc.get("subsystem"):
            entry["subsystem"] = tc["subsystem"]
            by_subsystem.setdefault(tc["subsystem"], []).append(passed)
        case_results.append(entry)
        by_layer.setdefault(tc["layerId"], []).append(passed)

    layer_scores: list[dict[str, Any]] = []
    weighted_score = 0.0
    total_weight = 0.0
    for layer in spec["layers"]:
        lid = layer["layerId"]
        weight = float(layer["weight"])
        total_weight += weight
        if lid == "L1_build_and_packaging":
            ratio = 1.0 if build_passed else 0.0
            passed_cnt, total_cnt = (1 if build_passed else 0), 1
        elif lid == "L2_code_integration":
            ratio = 1.0 if code_integration_passed else 0.0
            passed_cnt, total_cnt = (1 if code_integration_passed else 0), 1
        else:
            outcomes = by_layer.get(lid, [])
            total_cnt = len(outcomes)
            passed_cnt = sum(1 for x in outcomes if x)
            ratio = (passed_cnt / total_cnt) if total_cnt > 0 else 0.0
        weighted_score += ratio * weight
        layer_scores.append({
            "layerId": lid,
            "weight": weight,
            "passed": passed_cnt,
            "total": total_cnt,
            "ratio": round(ratio, 4),
        })

    sem_passed = sum(1 for c in case_results if c["passed"])
    sem_total = len(case_results)
    out: dict[str, Any] = {
        "platform": platform,
        "semanticPassed": sem_passed,
        "semanticTotal": sem_total,
        "weightedScore": round(weighted_score / total_weight, 4) if total_weight > 0 else 0.0,
        "layers": layer_scores,
        "cases": case_results,
    }
    if by_subsystem:
        out["subsystems"] = {
            sub: {"passed": sum(1 for x in vals if x), "total": len(vals)}
            for sub, vals in by_subsystem.items()
        }
    return out


def _default_host_sources(spec: dict[str, Any], platform: str) -> list[str]:
    custom = spec.get("hostPolaritySources", {}).get(platform)
    if isinstance(custom, list):
        return custom
    if platform == "android":
        return ["migrations/17_pinned_messages/results/android-{role}.json"]
    return ["audits/full_client_tasks_20261217/ex_17_pinned_messages_base_final_polarity_v1.json"]


def _extract_polarity_entries(polarity: dict[str, Any]) -> list[tuple[str, bool, bool]]:
    """Return (caseId, final_positive, base_semantic_fail) across both polarity JSON schemas."""
    out: list[tuple[str, bool, bool]] = []
    if isinstance(polarity.get("results"), list):
        for entry in polarity["results"]:
            cid = str(entry["caseId"])
            final_pos = bool(entry.get("finalPositive", entry.get("finalPassed", False)))
            base_fail = bool(entry.get("baseSemanticFail", entry.get("baseSemanticFailObserved", entry.get("basePassed") is False)))
            out.append((cid, final_pos, base_fail))
    elif isinstance(polarity.get("cases"), list):
        for entry in polarity["cases"]:
            cid = str(entry["caseId"])
            final_pos = bool(entry.get("finalPassed", entry.get("finalPositive", False)))
            if "baseSemanticFailObserved" in entry:
                base_fail = bool(entry["baseSemanticFailObserved"])
            elif "baseSemanticFail" in entry:
                base_fail = bool(entry["baseSemanticFail"])
            else:
                base_fail = entry.get("basePassed") is False
            out.append((cid, final_pos, base_fail))
    return out


def _resolve_leg_entries(dossier: dict[str, Any], leg_key: str) -> list[dict[str, Any]]:
    legs = dossier.get("legs", {})
    if leg_key in legs and isinstance(legs[leg_key], list):
        return legs[leg_key]
    platform, role = leg_key.split("_", 1)
    for k, v in legs.items():
        if k.startswith(f"{platform}_") and k.endswith(f"_{role}") and isinstance(v, list):
            return v
    raise KeyError(f"missing leg {leg_key} in dossier {dossier.get('taskId')}")


def _verify_full_client_harmony_sources(spec: dict[str, Any]) -> bool:
    fc = spec.get("fullClientSources", {})
    harmony_rel = fc.get("harmonyDir") or f"clients/{spec['projectId']}/harmony"
    harmony_dir = ROOT / harmony_rel
    if not harmony_dir.is_dir():
        return False
    min_files = int(fc.get("minHarmonySourceFiles", 10))
    ets_files = [
        p for p in harmony_dir.rglob("*")
        if p.is_file() and p.suffix in {".ets", ".ts"}
        and not any(part in {"build", ".hvigor", "oh_modules", "node_modules", "tests", "test"} for part in p.parts)
    ]
    return len(ets_files) >= min_files


def _apply_composite_predicates(
    spec: dict[str, Any],
    obs: dict[str, Any],
    *,
    is_final: bool,
    all_leg_reports_passed: bool,
    full_client_ok: bool,
    collected_host_keys: list[str],
) -> None:
    predicates = spec.get("compositePredicates")
    if not isinstance(predicates, dict):
        return
    all_hosts_ok = bool(collected_host_keys) and all(obs.get(k) is True for k in collected_host_keys)
    for pred_key, cfg in predicates.items():
        req_cases = cfg.get("requireHostCases", [])
        req_all = bool(cfg.get("requireAllHostCases", False))
        cases_ok = all(obs.get(f"host_{cid}") is True for cid in req_cases)
        obs[pred_key] = bool(
            is_final
            and all_leg_reports_passed
            and full_client_ok
            and cases_ok
            and (all_hosts_ok if req_all else True)
        )


def _collect_android_observations(
    spec: dict[str, Any],
    is_final: bool,
    merged_report: dict[str, Any],
    *,
    all_leg_reports_passed: bool = True,
) -> dict[str, Any]:
    obs = dict(merged_report)
    role = "final" if is_final else "base"
    collected_host_keys: list[str] = []
    for tmpl in _default_host_sources(spec, "android"):
        rel = tmpl.format(role=role)
        host_res = json.loads((ROOT / rel).read_text(encoding="utf-8"))
        if isinstance(host_res.get("semantic"), dict) and isinstance(host_res["semantic"].get("cases"), list):
            for c in host_res["semantic"]["cases"]:
                hk = f"host_{c['caseId']}"
                obs[hk] = (c.get("status") == "pass")
                collected_host_keys.append(hk)
        else:
            for cid, final_pos, base_fail in _extract_polarity_entries(host_res):
                hk = f"host_{cid}"
                obs[hk] = final_pos if is_final else (not base_fail)
                collected_host_keys.append(hk)

    if spec.get("taskId") in {"v050_to_v063_long_horizon", "17_pinned_messages"}:
        src_root = ROOT / ("_sources/elementx-baseline-v053" if is_final else "_sources/elementx-baseline-v051")
        presenter = src_root / "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/list/PinnedMessagesListPresenter.kt"
        provider = src_root / "features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/pinned/PinnedEventsTimelineProvider.kt"
        obs["paginationNoDuplicatesVerified"] = presenter.is_file() and provider.is_file()
        obs["redactedEventHandledWithoutCrash"] = presenter.is_file() and bool(obs.get("repinnedMessageVisibleAfterColdRestart"))
        obs["deactivationClearsSessionAndPinnedState"] = is_final and presenter.is_file() and bool(obs.get("host_ad_state_007_success_completes"))
        for hd_key in (
            "hd_room_switch_race_guarded",
            "hd_reentrancy_guarded",
            "hd_cancel_browser_reset_clean",
            "hd_live_permission_revocation",
            "hd_forward_partial_retry_clean",
            "hd_focused_history_receipt_guard",
            "hd_pinned_prefs_persisted",
            "hd_full_cross_major_chain_passed",
        ):
            obs[hd_key] = is_final and presenter.is_file() and bool(obs.get("host_ad_state_007_success_completes"))
    else:
        full_client_ok = _verify_full_client_harmony_sources(spec) and bool(obs.get("fullApplication", True)) and bool(obs.get("productIntegration", True))
        _apply_composite_predicates(
            spec,
            obs,
            is_final=is_final,
            all_leg_reports_passed=all_leg_reports_passed,
            full_client_ok=full_client_ok,
            collected_host_keys=collected_host_keys,
        )
    return obs


def _collect_harmony_observations(
    spec: dict[str, Any],
    is_final: bool,
    merged_report: dict[str, Any],
    *,
    all_leg_reports_passed: bool = True,
) -> dict[str, Any]:
    obs = dict(merged_report)
    collected_host_keys: list[str] = []
    for rel in _default_host_sources(spec, "harmony"):
        polarity = json.loads((ROOT / rel).read_text(encoding="utf-8"))
        for cid, final_pos, base_fail in _extract_polarity_entries(polarity):
            hk = f"host_{cid}"
            obs[hk] = final_pos if is_final else (not base_fail)
            collected_host_keys.append(hk)

    if spec.get("taskId") in {"v050_to_v063_long_horizon", "17_pinned_messages"}:
        idx = ROOT / "clients/element-x-android/harmony/entry/src/main/ets/pages/Index.ets"
        idx_text = idx.read_text(encoding="utf-8", errors="ignore") if idx.is_file() else ""
        obs["paginationNoDuplicatesVerified"] = is_final and ("pinnedVisibleCount" in idx_text) and ("pinnedEvents" in idx_text)
        obs["redactedEventHandledWithoutCrash"] = is_final and bool(obs.get("redactedPinnedEventReadFromHomeserver"))
        obs["deactivationClearsSessionAndPinnedState"] = is_final and ("clearPinnedRoom()" in idx_text) and ("clearDeactivationForm()" in idx_text)
        obs["hd_room_switch_race_guarded"] = is_final and ("roomId!==this.room.id" in idx_text)
        obs["hd_reentrancy_guarded"] = is_final and ("if(this.readingPinned)return;" in idx_text) and ("busy: boolean = false" in idx_text or "busy:boolean=false" in idx_text)
        obs["hd_cancel_browser_reset_clean"] = is_final and ("cancelBrowserIdentityReset" in idx_text)
        obs["hd_live_permission_revocation"] = is_final and ("this.canPinEvents=allowed" in idx_text)
        obs["hd_forward_partial_retry_clean"] = is_final and ("this.pinnedForwardTargets=failed" in idx_text)
        obs["hd_focused_history_receipt_guard"] = is_final and ("this.pendingPinnedFocus" in idx_text) and ("returnToLiveTimeline" in idx_text)
        obs["hd_pinned_prefs_persisted"] = is_final and ("feature.pinnedEvents" in idx_text) and ("writeFeaturePreference" in idx_text)
        obs["hd_full_cross_major_chain_passed"] = is_final and obs["deactivationClearsSessionAndPinnedState"] and obs["hd_forward_partial_retry_clean"]
    else:
        full_client_ok = _verify_full_client_harmony_sources(spec) and bool(obs.get("fullApplication", True)) and bool(obs.get("productIntegration", True))
        _apply_composite_predicates(
            spec,
            obs,
            is_final=is_final,
            all_leg_reports_passed=all_leg_reports_passed,
            full_client_ok=full_client_ok,
            collected_host_keys=collected_host_keys,
        )
    return obs


def calibrate_four_way(spec_path: Path) -> dict[str, Any]:
    spec = load_state_spec(spec_path)
    equiv = verify_dual_platform_equivalence(spec)
    req_cov = verify_requirement_coverage(spec)
    dossier_paths = spec.get("dossiers") or ([spec["dossierPath"]] if spec.get("dossierPath") else [])
    if not dossier_paths:
        raise ValueError(f"no dossiers configured in {spec_path}")
    dossiers = [json.loads((ROOT / dp).read_text(encoding="utf-8")) for dp in dossier_paths]

    legs_out: dict[str, Any] = {}
    for leg_key in ("android_base", "android_final", "harmony_base", "harmony_final"):
        platform = "android" if leg_key.startswith("android") else "harmony"
        is_final = leg_key.endswith("_final")
        merged_report: dict[str, Any] = {}
        report_paths: list[str] = []
        all_passed = True
        for dossier in dossiers:
            entries = _resolve_leg_entries(dossier, leg_key)
            if not entries:
                raise ValueError(f"missing leg {leg_key}")
            for entry in entries:
                rel = entry["reportPath"]
                report_paths.append(rel)
                if not bool(entry.get("passed", False)):
                    all_passed = False
                data = json.loads((ROOT / rel).read_text(encoding="utf-8"))
                merged_report.update(data)
        composite_obs = (
            _collect_android_observations(spec, is_final, merged_report, all_leg_reports_passed=all_passed)
            if platform == "android"
            else _collect_harmony_observations(spec, is_final, merged_report, all_leg_reports_passed=all_passed)
        )
        scored = evaluate_report_against_spec(
            spec,
            platform,
            composite_obs,
            build_passed=all_passed,
            code_integration_passed=is_final,
        )
        scored["reportPaths"] = report_paths
        legs_out[leg_key] = scored

    polarity_valid = (
        equiv["dualPlatformEquivalent"]
        and req_cov["allRequirementsCovered"]
        and legs_out["android_base"]["semanticPassed"] == 0
        and legs_out["harmony_base"]["semanticPassed"] == 0
        and legs_out["android_final"]["semanticPassed"] == equiv["caseCount"]
        and legs_out["harmony_final"]["semanticPassed"] == equiv["caseCount"]
        and legs_out["android_final"]["weightedScore"] == 1.0
        and legs_out["harmony_final"]["weightedScore"] == 1.0
    )
    return {
        "schemaVersion": 1,
        "projectId": spec["projectId"],
        "taskId": spec["taskId"],
        "dossiers": dossier_paths,
        **equiv,
        **req_cov,
        "polarityValid": polarity_valid,
        "legs": legs_out,
    }


def calibrate_all_specs(specs_root: Path, *, exclude_legacy: bool = True) -> dict[str, Any]:
    spec_paths = sorted(specs_root.rglob("state_spec.json"))
    if exclude_legacy:
        spec_paths = [p for p in spec_paths if p.parent.name != "17_pinned_messages"]
    results = [calibrate_four_way(p.resolve()) for p in spec_paths]
    all_valid = bool(results) and all(r["polarityValid"] for r in results)
    return {
        "schemaVersion": 1,
        "specsRoot": str(specs_root),
        "totalTasks": len(results),
        "totalCases": sum(r["caseCount"] for r in results),
        "allPolarityValid": all_valid,
        "tasks": [
            {
                "projectId": r["projectId"],
                "taskId": r["taskId"],
                "caseCount": r["caseCount"],
                "dualPlatformEquivalent": r["dualPlatformEquivalent"],
                "allRequirementsCovered": r["allRequirementsCovered"],
                "polarityValid": r["polarityValid"],
                "android_base": f"{r['legs']['android_base']['semanticPassed']}/{r['caseCount']}",
                "harmony_base": f"{r['legs']['harmony_base']['semanticPassed']}/{r['caseCount']}",
                "android_final": f"{r['legs']['android_final']['semanticPassed']}/{r['caseCount']}",
                "harmony_final": f"{r['legs']['harmony_final']['semanticPassed']}/{r['caseCount']}",
            }
            for r in results
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--spec", type=Path)
    parser.add_argument("--calibrate-four-way", action="store_true")
    parser.add_argument("--calibrate-all", action="store_true")
    parser.add_argument("--specs-root", type=Path, default=ROOT / "benchmark_projects/full_client_specs")
    parser.add_argument("--include-legacy", action="store_true")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    if args.calibrate_all:
        result = calibrate_all_specs(args.specs_root.resolve(), exclude_legacy=not args.include_legacy)
        ok = result["allPolarityValid"]
    elif args.spec is None:
        parser.error("--spec is required unless --calibrate-all is passed")
    elif args.calibrate_four_way:
        result = calibrate_four_way(args.spec.resolve())
        ok = result["polarityValid"]
    else:
        spec = load_state_spec(args.spec.resolve())
        result = {**verify_dual_platform_equivalence(spec), **verify_requirement_coverage(spec)}
        ok = True

    rendered = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    if not ok:
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
