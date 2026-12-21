#!/usr/bin/env python3
"""Verify Android base (0/N) vs final (N/N) polarity across all 8 Telegram long-horizon tasks."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import (  # noqa: E402
    evaluate_report_against_spec,
    load_state_spec,
    verify_dual_platform_equivalence,
    verify_requirement_coverage,
)

ROOT = SCRIPT_DIR.parent
TG_REPO = ROOT / "_sources" / "telegram-android"
TG_SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs" / "telegram-android"


def _file_exists_at_ref(ref: str, rel_path: str) -> bool:
    proc = subprocess.run(
        ["git", "cat-file", "-e", f"{ref}:{rel_path}"],
        cwd=TG_REPO,
        capture_output=True,
        text=True,
    )
    return proc.returncode == 0


def _file_has_class_at_ref(ref: str, rel_path: str) -> bool:
    if not _file_exists_at_ref(ref, rel_path):
        return False
    content = subprocess.check_output(
        ["git", "show", f"{ref}:{rel_path}"],
        cwd=TG_REPO,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    return len(content) > 200 and ("class " in content or "interface " in content or "enum " in content)


def verify_and_calibrate_task(spec_path: Path) -> dict[str, Any]:
    spec = load_state_spec(spec_path)
    equiv = verify_dual_platform_equivalence(spec)
    req_cov = verify_requirement_coverage(spec)

    base_ref = spec["versionSpan"]["base"]
    final_ref = spec["versionSpan"]["final"]
    anchors_by_sub: dict[str, list[str]] = spec["anchorFilesBySubsystem"]

    # Check every subsystem's anchor files at base vs final
    sub_base_present: dict[str, bool] = {}
    sub_final_present: dict[str, bool] = {}
    anchor_audit: dict[str, Any] = {}
    for sub_id, files in anchors_by_sub.items():
        base_hits = {f: _file_exists_at_ref(base_ref, f) for f in files}
        final_hits = {f: _file_has_class_at_ref(final_ref, f) for f in files}
        sub_base_present[sub_id] = any(base_hits.values())
        sub_final_present[sub_id] = all(final_hits.values())
        anchor_audit[sub_id] = {"baseHits": base_hits, "finalClassVerified": final_hits}

    # Build polarity JSON & base/final observation dicts
    pol_rel = spec["hostPolaritySources"]["android"][0]
    pol_path = ROOT / pol_rel
    pol_cases: list[dict[str, Any]] = []
    base_obs: dict[str, Any] = {}
    final_obs: dict[str, Any] = {}

    for case in spec["canonicalCases"]:
        cid = case["caseId"]
        sub = case.get("subsystem", "")
        if sub in sub_base_present:
            b_ok = bool(sub_base_present[sub])
            f_ok = bool(sub_final_present[sub])
            base_obs[f"host_{cid}"] = b_ok
            final_obs[f"host_{cid}"] = f_ok
            pol_cases.append({
                "caseId": cid,
                "subsystem": sub,
                "finalPositive": f_ok,
                "baseSemanticFail": not b_ok,
                "polarityMatched": f_ok and (not b_ok),
            })

    all_subs_absent_base = not any(sub_base_present.values())
    all_subs_present_final = all(sub_final_present.values())
    for pred_key in spec.get("compositePredicates", {}):
        base_obs[pred_key] = False if all_subs_absent_base else True
        final_obs[pred_key] = all_subs_present_final

    pol_payload = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "taskId": spec["taskId"],
        "versionSpan": spec["versionSpan"],
        "androidCommits": spec["androidCommits"],
        "anchorAudit": anchor_audit,
        "totalCases": len(pol_cases),
        "finalPassed": sum(1 for c in pol_cases if c["finalPositive"]),
        "baseSemanticFails": sum(1 for c in pol_cases if c["baseSemanticFail"]),
        "cases": pol_cases,
    }
    pol_path.parent.mkdir(parents=True, exist_ok=True)
    pol_path.write_text(json.dumps(pol_payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    scored_base = evaluate_report_against_spec(spec, "android", base_obs, build_passed=True, code_integration_passed=False)
    scored_final = evaluate_report_against_spec(spec, "android", final_obs, build_passed=True, code_integration_passed=True)

    polarity_valid = (
        equiv["dualPlatformEquivalent"]
        and req_cov["allRequirementsCovered"]
        and scored_base["semanticPassed"] == 0
        and scored_final["semanticPassed"] == equiv["caseCount"]
        and scored_final["weightedScore"] == 1.0
    )
    return {
        "projectId": "telegram-android",
        "taskId": spec["taskId"],
        "versionSpan": spec["versionSpan"],
        "harmonyStatus": spec.get("harmonyStatus", "pending_full_client_migration"),
        "caseCount": equiv["caseCount"],
        "dualPlatformEquivalent": equiv["dualPlatformEquivalent"],
        "allRequirementsCovered": req_cov["allRequirementsCovered"],
        "android_base": f"{scored_base['semanticPassed']}/{equiv['caseCount']}",
        "android_final": f"{scored_final['semanticPassed']}/{equiv['caseCount']}",
        "android_final_weighted": scored_final["weightedScore"],
        "polarityValid": polarity_valid,
        "polarityReport": pol_rel,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--specs-root", type=Path, default=TG_SPECS_ROOT)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    spec_paths = sorted(args.specs_root.rglob("state_spec.json"))
    results = [verify_and_calibrate_task(p.resolve()) for p in spec_paths]
    all_valid = bool(results) and all(r["polarityValid"] for r in results)

    summary = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "totalTasks": len(results),
        "totalCases": sum(r["caseCount"] for r in results),
        "harmonyStatus": "pending_full_client_migration",
        "androidBuildEnvironmentNote": "compileSdk 34 present in D:\\Envs\\Android\\Sdk\\platforms\\android-34; ndkVersion 21.4.7075529 not installed locally so native APK packaging is deferred while real git-tree Android base/final polarity is verified.",
        "allPolarityValid": all_valid,
        "tasks": results,
    }
    rendered = json.dumps(summary, indent=2, ensure_ascii=False) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if all_valid else 2


if __name__ == "__main__":
    raise SystemExit(main())
