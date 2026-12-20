#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 for Wikipedia r/50566 high-traffic reader batch.

Reads:
  - audits/full_client_inventory_20261210/wikipedia-android/r__50566-*/inventory.json
  - audits/full_client_inventory_20261210/wikipedia-android/migration-gaps.json
  - clients/wikipedia-android/provenance/{coverage,unit-progress}.json
  - _seed/traffic-batch-20261214.json
  - existing foundational domain summaries (does NOT rewrite foundational domain files)

Writes:
  - app/{page,bridge,search,readinglist,gallery,media,edit,talk,history,settings}/
      scope.json, behaviors.json, evidence.json, verdict.json, src-01.json
  - batch-summary.json (cumulative: foundational + traffic)
  - Does not modify clients/wikipedia-android/provenance/* or VER-01 / BENCH-01.
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

# Reuse builders from foundational generator without rewriting its domains.
sys.path.insert(0, str(HERE))
import generate_foundational_spec01 as foundation  # noqa: E402

SEED = json.loads((HERE / "_seed/traffic-batch-20261214.json").read_text(encoding="utf-8"))
FOUNDATIONAL_SEED = json.loads(
    (HERE / "_seed/foundational-batch-20261214.json").read_text(encoding="utf-8")
)

FOUNDATIONAL_UNITS = set(FOUNDATIONAL_SEED["domains"])
TRAFFIC_UNITS = list(SEED["domains"])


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


def domain_summary(unit_id: str, seed_domain: dict, verdict: dict) -> dict:
    c = verdict["counts"]
    return {
        "unitId": unit_id,
        "group": seed_domain["group"],
        "batchId": SEED["batchId"] if unit_id in SEED["domains"] else FOUNDATIONAL_SEED["batchId"],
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
    # Temporarily point foundation helpers at this seed's metadata.
    old = foundation.SEED
    foundation.SEED = seed
    out = []
    try:
        for unit_id, seed_domain in seed["domains"].items():
            verdict = foundation.compute_verdict(
                unit_id, seed_domain["behaviors"], seed_domain["evidence"]
            )
            c = verdict["counts"]
            out.append(
                {
                    "unitId": unit_id,
                    "group": seed_domain["group"],
                    "batchId": seed["batchId"],
                    "behaviors": c["shouldCover"],
                    "dual": c["verifiedDual"],
                    "dualIndirect": c["verifiedDualIndirect"],
                    "harmonyOnly": c["harmonyOnly"],
                    "androidOnly": c.get("androidOnly", 0),
                    "unverified": c["unverified"],
                    "domainComplete": verdict["domainComplete"],
                }
            )
    finally:
        foundation.SEED = old
    return out


def main() -> None:
    assert foundation.INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert SEED["androidCommit"] == FOUNDATIONAL_SEED["androidCommit"]
    assert foundation.COV.get("androidVariant") == "prodDebug"
    assert foundation.COV.get("agentResultStarted") is False
    assert foundation.COV.get("taskBindingsChanged") is False

    overlap = FOUNDATIONAL_UNITS.intersection(SEED["domains"])
    if overlap:
        raise SystemExit(f"traffic seed overlaps foundational domains: {sorted(overlap)}")

    # Point builders at traffic seed metadata for writes.
    foundation.SEED = SEED

    traffic_summaries = []
    totals = Counter()
    for unit_id, seed_domain in SEED["domains"].items():
        if unit_id not in foundation.inv_by:
            raise SystemExit(f"unknown unit in seed: {unit_id}")
        assert_reports_exist(seed_domain)
        scope = foundation.build_scope(unit_id, seed_domain)
        behaviors = foundation.build_behaviors(unit_id, seed_domain)
        evidence = foundation.build_evidence(unit_id, seed_domain)
        verdict = foundation.compute_verdict(
            unit_id, seed_domain["behaviors"], seed_domain["evidence"]
        )
        # Ensure androidOnly count present for rollup (compute_verdict already has it).
        src01 = foundation.build_src01(unit_id, seed_domain)
        out = foundation.domain_dir(unit_id)
        # Refuse to clobber foundational unit directories.
        if unit_id in FOUNDATIONAL_UNITS:
            raise SystemExit(f"refusing to write foundational unit: {unit_id}")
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
        traffic_summaries.append(domain_summary(unit_id, seed_domain, verdict))

    foundational_summaries = summarize_seed_domains(FOUNDATIONAL_SEED)
    all_summaries = foundational_summaries + traffic_summaries

    rollup = Counter()
    for row in all_summaries:
        rollup["domains"] += 1
        rollup["behaviors"] += row["behaviors"]
        rollup["dual"] += row["dual"]
        rollup["dual_indirect"] += row["dualIndirect"]
        rollup["harmony_only"] += row["harmonyOnly"]
        rollup["android_only"] += row.get("androidOnly", 0)
        rollup["unverified"] += row["unverified"]

    traffic_only_summary = {
        "schemaVersion": 1,
        "batchId": SEED["batchId"],
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidVariant": SEED["androidVariant"],
        "reviewDate": SEED["reviewDate"],
        "agentResult": False,
        "taskBindingsChanged": False,
        "ver01Published": False,
        "bench01Published": False,
        "domains": traffic_summaries,
        "totals": {
            "domainCount": totals["domains"],
            "behaviorCount": totals["behaviors"],
            "dualEvidenceBehaviors": totals["dual"],
            "dualIndirectBehaviors": totals["dual_indirect"],
            "harmonyOnlyBehaviors": totals["harmony_only"],
            "androidOnlyBehaviors": totals["android_only"],
            "unverifiedBehaviors": totals["unverified"],
        },
        "regenerator": "generate_traffic_spec01.py",
        "seed": "_seed/traffic-batch-20261214.json",
    }
    foundation.write_json(HERE / "batch-summary-traffic.json", traffic_only_summary)

    secondary_seed = HERE / "_seed/secondary-batch-20261214.json"
    if secondary_seed.exists():
        print(json.dumps({"traffic": dict(totals)}, ensure_ascii=False, indent=2))
        print(
            "Wrote traffic domain files + batch-summary-traffic.json only; "
            "re-run generate_secondary_spec01.py to refresh cumulative batch-summary.json."
        )
        return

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
                "batchId": SEED["batchId"],
                "seed": "_seed/traffic-batch-20261214.json",
                "regenerator": "generate_traffic_spec01.py",
                "domainCount": len(traffic_summaries),
                "trafficTotals": {
                    "domainCount": totals["domains"],
                    "behaviorCount": totals["behaviors"],
                    "dualEvidenceBehaviors": totals["dual"],
                    "dualIndirectBehaviors": totals["dual_indirect"],
                    "harmonyOnlyBehaviors": totals["harmony_only"],
                    "androidOnlyBehaviors": totals["android_only"],
                    "unverifiedBehaviors": totals["unverified"],
                },
            },
        ],
        "domains": all_summaries,
        "totals": {
            "domainCount": rollup["domains"],
            "behaviorCount": rollup["behaviors"],
            "dualEvidenceBehaviors": rollup["dual"],
            "dualIndirectBehaviors": rollup["dual_indirect"],
            "harmonyOnlyBehaviors": rollup["harmony_only"],
            "androidOnlyBehaviors": rollup["android_only"],
            "unverifiedBehaviors": rollup["unverified"],
            "unverifiedIncludingSingleEndAndIndirect": rollup["unverified"]
            + rollup["harmony_only"]
            + rollup["android_only"]
            + rollup["dual_indirect"],
        },
        "regenerators": [
            "generate_foundational_spec01.py",
            "generate_traffic_spec01.py",
        ],
        "seeds": [
            "_seed/foundational-batch-20261214.json",
            "_seed/traffic-batch-20261214.json",
        ],
    }
    foundation.write_json(HERE / "batch-summary.json", batch_summary)
    print(json.dumps({"traffic": dict(totals), "cumulative": batch_summary["totals"]}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
