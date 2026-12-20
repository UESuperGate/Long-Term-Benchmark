#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 for Wikipedia r/50566 remaining first-version domains.

Reads:
  - audits/full_client_inventory_20261210/wikipedia-android/r__50566-*/inventory.json
  - audits/full_client_inventory_20261210/wikipedia-android/migration-gaps.json
  - clients/wikipedia-android/provenance/{coverage,unit-progress}.json
  - _seed/remaining-batch-20261214.json
  - foundational + traffic + secondary seeds (for cumulative rollup only; does NOT rewrite those domains)

Writes:
  - analytics/testkitchen/ and app/{activity,activitytab,...yearinreview}/ (30 remaining units)
      scope.json, behaviors.json, evidence.json, verdict.json, src-01.json
  - batch-summary.json (cumulative: foundational + traffic + secondary + remaining)
  - Does not modify clients/wikipedia-android/provenance/* or VER-01 / BENCH-01.
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

sys.path.insert(0, str(HERE))
import generate_foundational_spec01 as foundation  # noqa: E402

SEED = json.loads((HERE / "_seed/remaining-batch-20261214.json").read_text(encoding="utf-8"))
FOUNDATIONAL_SEED = json.loads(
    (HERE / "_seed/foundational-batch-20261214.json").read_text(encoding="utf-8")
)
TRAFFIC_SEED = json.loads(
    (HERE / "_seed/traffic-batch-20261214.json").read_text(encoding="utf-8")
)
SECONDARY_SEED = json.loads(
    (HERE / "_seed/secondary-batch-20261214.json").read_text(encoding="utf-8")
)

PRIOR_UNITS = (
    set(FOUNDATIONAL_SEED["domains"])
    | set(TRAFFIC_SEED["domains"])
    | set(SECONDARY_SEED["domains"])
)


def assert_reports_exist(seed_domain: dict) -> None:
    missing = []
    for e in seed_domain.get("evidence") or []:
        for key in ("androidReports", "harmonyReports"):
            for rel in e.get(key) or []:
                path = ROOT / rel
                if not path.is_file():
                    missing.append(rel)
    if missing:
        raise SystemExit("missing audit report paths:\n  " + "\n  ".join(missing))


def domain_summary(unit_id: str, seed_domain: dict, verdict: dict, batch_id: str) -> dict:
    c = verdict["counts"]
    return {
        "unitId": unit_id,
        "group": seed_domain["group"],
        "batchId": batch_id,
        "behaviors": c["shouldCover"],
        "dual": c["verifiedDual"],
        "dualIndirect": c["verifiedDualIndirect"],
        "harmonyOnly": c["harmonyOnly"],
        "androidOnly": c.get("androidOnly", 0),
        "unverified": c["unverified"],
        "domainComplete": verdict["domainComplete"],
    }


def summarize_seed_domains(seed: dict) -> list[dict]:
    """Compute verdict summaries from a seed without writing files."""
    old = foundation.SEED
    foundation.SEED = seed
    out = []
    try:
        for unit_id, seed_domain in seed["domains"].items():
            verdict = foundation.compute_verdict(
                unit_id, seed_domain["behaviors"], seed_domain["evidence"]
            )
            out.append(domain_summary(unit_id, seed_domain, verdict, seed["batchId"]))
    finally:
        foundation.SEED = old
    return out


def slice_totals(summaries: list[dict]) -> dict:
    t = Counter()
    for row in summaries:
        t["domains"] += 1
        t["behaviors"] += row["behaviors"]
        t["dual"] += row["dual"]
        t["dual_indirect"] += row["dualIndirect"]
        t["harmony_only"] += row["harmonyOnly"]
        t["android_only"] += row.get("androidOnly", 0)
        t["unverified"] += row["unverified"]
    return {
        "domainCount": t["domains"],
        "behaviorCount": t["behaviors"],
        "dualEvidenceBehaviors": t["dual"],
        "dualIndirectBehaviors": t["dual_indirect"],
        "harmonyOnlyBehaviors": t["harmony_only"],
        "androidOnlyBehaviors": t["android_only"],
        "unverifiedBehaviors": t["unverified"],
    }


def main() -> None:
    assert foundation.INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert SEED["androidCommit"] == FOUNDATIONAL_SEED["androidCommit"]
    assert SEED["androidCommit"] == TRAFFIC_SEED["androidCommit"]
    assert SEED["androidCommit"] == SECONDARY_SEED["androidCommit"]
    assert foundation.COV.get("androidVariant") == "prodDebug"
    assert foundation.COV.get("agentResultStarted") is False
    assert foundation.COV.get("taskBindingsChanged") is False

    overlap = PRIOR_UNITS.intersection(SEED["domains"])
    if overlap:
        raise SystemExit(f"remaining seed overlaps prior domains: {sorted(overlap)}")

    # First-version coverage completeness: all 66 must be addressable after this batch.
    first_ids = {u["id"] for u in foundation.COV["units"] if u.get("presentInFirstVersion")}
    covered = PRIOR_UNITS | set(SEED["domains"])
    if covered != first_ids:
        missing = sorted(first_ids - covered)
        extra = sorted(covered - first_ids)
        raise SystemExit(f"first-version coverage mismatch missing={missing} extra={extra}")

    foundation.SEED = SEED

    remaining_summaries = []
    totals = Counter()
    for unit_id, seed_domain in SEED["domains"].items():
        if unit_id not in foundation.inv_by:
            raise SystemExit(f"unknown unit in seed: {unit_id}")
        if unit_id in PRIOR_UNITS:
            raise SystemExit(f"refusing to write prior-batch unit: {unit_id}")
        assert_reports_exist(seed_domain)
        scope = foundation.build_scope(unit_id, seed_domain)
        behaviors = foundation.build_behaviors(unit_id, seed_domain)
        evidence = foundation.build_evidence(unit_id, seed_domain)
        verdict = foundation.compute_verdict(
            unit_id, seed_domain["behaviors"], seed_domain["evidence"]
        )
        src01 = foundation.build_src01(unit_id, seed_domain)
        out = foundation.domain_dir(unit_id)
        foundation.write_json(out / "scope.json", scope)
        foundation.write_json(out / "behaviors.json", behaviors)
        foundation.write_json(out / "evidence.json", evidence)
        foundation.write_json(out / "verdict.json", verdict)
        foundation.write_json(out / "src-01.json", src01)
        c = verdict["counts"]
        totals["domains"] += 1
        totals["behaviors"] += c["shouldCover"]
        totals["dual"] += c["verifiedDual"]
        totals["dual_indirect"] += c["verifiedDualIndirect"]
        totals["harmony_only"] += c["harmonyOnly"]
        totals["android_only"] += c["androidOnly"]
        totals["unverified"] += c["unverified"]
        remaining_summaries.append(
            domain_summary(unit_id, seed_domain, verdict, SEED["batchId"])
        )

    foundational_summaries = summarize_seed_domains(FOUNDATIONAL_SEED)
    traffic_summaries = summarize_seed_domains(TRAFFIC_SEED)
    secondary_summaries = summarize_seed_domains(SECONDARY_SEED)
    all_summaries = (
        foundational_summaries + traffic_summaries + secondary_summaries + remaining_summaries
    )
    rollup = slice_totals(all_summaries)
    rollup["unverifiedIncludingSingleEndAndIndirect"] = (
        rollup["unverifiedBehaviors"]
        + rollup["harmonyOnlyBehaviors"]
        + rollup["androidOnlyBehaviors"]
        + rollup["dualIndirectBehaviors"]
    )
    rollup["firstVersionDomainCoverage"] = f"{len(covered)}/66"

    batch_summary = {
        "schemaVersion": 1,
        "batchId": "wikipedia-r50566-spec01-cumulative-20261214",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidVariant": SEED["androidVariant"],
        "reviewDate": SEED["reviewDate"],
        "agentResult": False,
        "taskBindingsChanged": False,
        "ver01Published": False,
        "bench01Published": False,
        "batches": [
            {
                "batchId": FOUNDATIONAL_SEED["batchId"],
                "seed": "_seed/foundational-batch-20261214.json",
                "regenerator": "generate_foundational_spec01.py",
                "domainCount": len(foundational_summaries),
                "note": "Foundational domain files regenerated only by generate_foundational_spec01.py",
            },
            {
                "batchId": TRAFFIC_SEED["batchId"],
                "seed": "_seed/traffic-batch-20261214.json",
                "regenerator": "generate_traffic_spec01.py",
                "domainCount": len(traffic_summaries),
                "trafficTotals": slice_totals(traffic_summaries),
                "note": "Traffic domain files regenerated only by generate_traffic_spec01.py",
            },
            {
                "batchId": SECONDARY_SEED["batchId"],
                "seed": "_seed/secondary-batch-20261214.json",
                "regenerator": "generate_secondary_spec01.py",
                "domainCount": len(secondary_summaries),
                "secondaryTotals": slice_totals(secondary_summaries),
                "note": "Secondary domain files regenerated only by generate_secondary_spec01.py",
            },
            {
                "batchId": SEED["batchId"],
                "seed": "_seed/remaining-batch-20261214.json",
                "regenerator": "generate_remaining_spec01.py",
                "domainCount": len(remaining_summaries),
                "remainingTotals": {
                    "domainCount": totals["domains"],
                    "behaviorCount": totals["behaviors"],
                    "dualEvidenceBehaviors": totals["dual"],
                    "dualIndirectBehaviors": totals["dual_indirect"],
                    "harmonyOnlyBehaviors": totals["harmony_only"],
                    "androidOnlyBehaviors": totals["android_only"],
                    "unverifiedBehaviors": totals["unverified"],
                },
                "note": "Remaining first-version domains; mostly unverified/not_mapped. descriptions dual_pass; yearinreview harmony_only only.",
            },
        ],
        "domains": all_summaries,
        "totals": rollup,
        "regenerators": [
            "generate_foundational_spec01.py",
            "generate_traffic_spec01.py",
            "generate_secondary_spec01.py",
            "generate_remaining_spec01.py",
        ],
        "seeds": [
            "_seed/foundational-batch-20261214.json",
            "_seed/traffic-batch-20261214.json",
            "_seed/secondary-batch-20261214.json",
            "_seed/remaining-batch-20261214.json",
        ],
    }
    foundation.write_json(HERE / "batch-summary.json", batch_summary)
    print(
        json.dumps(
            {
                "remaining": dict(totals),
                "cumulative": batch_summary["totals"],
                "firstVersionCoverage": rollup["firstVersionDomainCoverage"],
            },
            ensure_ascii=False,
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
