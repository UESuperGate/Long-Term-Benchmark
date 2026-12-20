#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 for WordPress 23.6 remaining first-version domains.

Reads evidence + remaining seeds; writes remaining domain packs and cumulative batch-summary.json.
Does not modify provenance or publish VER-01 / BENCH-01.
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

sys.path.insert(0, str(HERE))
import generate_evidence_spec01 as evidence_gen  # noqa: E402

SEED = json.loads((HERE / "_seed/remaining-batch-20261214.json").read_text(encoding="utf-8"))
EVIDENCE_SEED = json.loads((HERE / "_seed/evidence-batch-20261214.json").read_text(encoding="utf-8"))
PRIOR_UNITS = set(EVIDENCE_SEED["domains"])


def summarize_seed_domains(seed: dict) -> list[dict]:
    old = evidence_gen.SEED
    evidence_gen.SEED = seed
    out = []
    try:
        for unit_id, seed_domain in seed["domains"].items():
            verdict = evidence_gen.compute_verdict(
                unit_id, seed_domain["behaviors"], seed_domain["evidence"]
            )
            out.append(
                evidence_gen.domain_summary(unit_id, seed_domain, verdict, seed["batchId"])
            )
    finally:
        evidence_gen.SEED = old
    return out


def slice_totals(summaries: list[dict]) -> dict:
    t = Counter()
    for row in summaries:
        t["domains"] += 1
        t["behaviors"] += row["behaviors"]
        t["dual"] += row["dual"]
        t["mock"] += row["mockPass"]
        t["dual_indirect"] += row["dualIndirect"]
        t["harmony_only"] += row["harmonyOnly"]
        t["android_only"] += row.get("androidOnly", 0)
        t["blocked"] += row.get("blocked", 0)
        t["unverified"] += row["unverified"]
    return {
        "domainCount": t["domains"],
        "behaviorCount": t["behaviors"],
        "dualEvidenceBehaviors": t["dual"],
        "mockPassBehaviors": t["mock"],
        "dualIndirectBehaviors": t["dual_indirect"],
        "harmonyOnlyBehaviors": t["harmony_only"],
        "androidOnlyBehaviors": t["android_only"],
        "blockedBehaviors": t["blocked"],
        "unverifiedBehaviors": t["unverified"],
        "unverifiedIncludingSingleEndIndirectBlocked": (
            t["unverified"]
            + t["harmony_only"]
            + t["android_only"]
            + t["dual_indirect"]
            + t["blocked"]
        ),
    }


def main() -> None:
    assert evidence_gen.INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert SEED["androidCommit"] == EVIDENCE_SEED["androidCommit"]
    assert evidence_gen.COV.get("androidVariant") == "wordpressVanillaDebug"
    assert evidence_gen.COV.get("agentResultStarted") is False
    assert evidence_gen.COV.get("taskBindingsChanged") is False

    overlap = PRIOR_UNITS.intersection(SEED["domains"])
    if overlap:
        raise SystemExit(f"remaining seed overlaps evidence domains: {sorted(overlap)}")

    first_ids = {
        u["id"] for u in evidence_gen.COV["units"] if u.get("presentInFirstVersion")
    }
    covered = PRIOR_UNITS | set(SEED["domains"])
    if covered != first_ids:
        missing = sorted(first_ids - covered)
        extra = sorted(covered - first_ids)
        raise SystemExit(f"first-version coverage mismatch missing={missing} extra={extra}")

    evidence_gen.SEED = SEED

    remaining_summaries = []
    totals = Counter()
    for unit_id, seed_domain in SEED["domains"].items():
        if unit_id not in evidence_gen.inv_by:
            raise SystemExit(f"unknown unit in seed: {unit_id}")
        if unit_id in PRIOR_UNITS:
            raise SystemExit(f"refusing to write evidence-batch unit: {unit_id}")
        evidence_gen.assert_reports_exist(seed_domain)
        scope = evidence_gen.build_scope(unit_id, seed_domain)
        behaviors = evidence_gen.build_behaviors(unit_id, seed_domain)
        evidence = evidence_gen.build_evidence(unit_id, seed_domain)
        verdict = evidence_gen.compute_verdict(
            unit_id, seed_domain["behaviors"], seed_domain["evidence"]
        )
        src01 = evidence_gen.build_src01(unit_id, seed_domain)
        out = evidence_gen.domain_dir(unit_id)
        evidence_gen.write_json(out / "scope.json", scope)
        evidence_gen.write_json(out / "behaviors.json", behaviors)
        evidence_gen.write_json(out / "evidence.json", evidence)
        evidence_gen.write_json(out / "verdict.json", verdict)
        evidence_gen.write_json(out / "src-01.json", src01)
        c = verdict["counts"]
        totals["domains"] += 1
        totals["behaviors"] += c["shouldCover"]
        totals["dual"] += c["verifiedDual"]
        totals["dual_indirect"] += c["verifiedDualIndirect"]
        totals["harmony_only"] += c["harmonyOnly"]
        totals["android_only"] += c["androidOnly"]
        totals["blocked"] += c["blocked"]
        totals["unverified"] += c["unverified"]
        remaining_summaries.append(
            evidence_gen.domain_summary(unit_id, seed_domain, verdict, SEED["batchId"])
        )

    evidence_summaries = summarize_seed_domains(EVIDENCE_SEED)
    all_summaries = evidence_summaries + remaining_summaries
    rollup = slice_totals(all_summaries)
    rollup["firstVersionDomainCoverage"] = f"{len(covered)}/90"

    evidence_totals = slice_totals(evidence_summaries)
    remaining_totals = slice_totals(remaining_summaries)

    batch_summary = {
        "schemaVersion": 1,
        "batchId": "wordpress-236-spec01-cumulative-20261214",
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
                "batchId": EVIDENCE_SEED["batchId"],
                "seed": "_seed/evidence-batch-20261214.json",
                "regenerator": "generate_evidence_spec01.py",
                "domainCount": len(evidence_summaries),
                "evidenceTotals": evidence_totals,
                "note": "Evidence-priority domains regenerated only by generate_evidence_spec01.py",
            },
            {
                "batchId": SEED["batchId"],
                "seed": "_seed/remaining-batch-20261214.json",
                "regenerator": "generate_remaining_spec01.py",
                "domainCount": len(remaining_summaries),
                "remainingTotals": remaining_totals,
                "note": "Remaining first-version domains; mostly unverified/not_mapped.",
            },
        ],
        "domains": all_summaries,
        "totals": rollup,
        "blockedHonestly": [
            "WordPress/sharedlogin WP.com OAuth — wpcom-oauth-jetpack-blocked",
            "WordPress/ui/accounts WP.com continue — wpcom-oauth-jetpack-blocked",
            "WordPress/ui/jetpack connection — jetpack-v4-connection-404",
            "WordPress/ui/jetpackoverlay — jetpack-v4-connection-404",
            "WordPress/ui/jetpackplugininstall — jetpack-v4-connection-404",
            "WordPress/reader + WordPress/ui/reader — jetpack-wpcom-product-blocked",
            "WordPress/ui/notifications — jetpack-wpcom-product-blocked",
            "WordPress/ui/stats — jetpack-wpcom-product-blocked",
        ],
        "regenerator": "generate_remaining_spec01.py",
        "seed": "_seed/remaining-batch-20261214.json",
    }
    evidence_gen.write_json(HERE / "batch-summary.json", batch_summary)
    print(json.dumps(rollup, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
