#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 records for Wikipedia r/50566 foundational batch.

Reads:
  - audits/full_client_inventory_20261210/wikipedia-android/r__50566-*/inventory.json
  - audits/full_client_inventory_20261210/wikipedia-android/migration-gaps.json
  - clients/wikipedia-android/provenance/{coverage,unit-progress}.json
  - _seed/foundational-batch-20261214.json (curated behaviors + evidence links)

Writes per domain under this commit folder:
  <domain>/scope.json, behaviors.json, evidence.json, verdict.json, src-01.json

Does not modify clients/wikipedia-android/provenance/* or publish VER-01 / BENCH-01.
agentResult=false; taskBindingsChanged=false; full domain pass is never invented.
"""
from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SEED = json.loads((HERE / "_seed/foundational-batch-20261214.json").read_text(encoding="utf-8"))
INV_DIR = ROOT / "audits/full_client_inventory_20261210/wikipedia-android"
INV = json.loads((INV_DIR / "r__50566-r-2026-02-04/inventory.json").read_text(encoding="utf-8"))
GAPS = json.loads((INV_DIR / "migration-gaps.json").read_text(encoding="utf-8"))
COV = json.loads((ROOT / "clients/wikipedia-android/provenance/coverage.json").read_text(encoding="utf-8"))
PROG = json.loads((ROOT / "clients/wikipedia-android/provenance/unit-progress.json").read_text(encoding="utf-8"))

inv_by = {u["id"]: u for u in INV["capabilityUnits"]}
gap_by = {u["unitId"]: u for u in GAPS["units"]}
cov_by = {u["id"]: u for u in COV["units"]}
prog_by = PROG.get("units") or {}

DUAL_STATUSES = {"dual_pass", "dual_pass_indirect"}
UNVERIFIED_STATUSES = {"unverified", "harmony_only", "android_only"}


def domain_dir(unit_id: str) -> Path:
    return HERE.joinpath(*unit_id.split("/"))


def write_json(path: Path, payload: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def classify_evidence(status: str) -> str:
    if status == "dual_pass":
        return "verified_dual"
    if status == "mock_pass":
        return "verified_mock"
    if status == "dual_pass_indirect":
        return "verified_dual_indirect"
    if status == "harmony_only":
        return "harmony_only"
    if status == "android_only":
        return "android_only"
    if status == "partial_implementation":
        # Evidence status retained for honesty; verdict buckets these under unverified.
        return "partial_implementation"
    return "unverified"


def compute_verdict(unit_id: str, behaviors: list, evidence: list) -> dict:
    by_behavior = {e["behaviorId"]: e for e in evidence}
    should_cover = [b["id"] for b in behaviors]
    verified_dual = []
    verified_mock = []
    verified_dual_indirect = []
    harmony_only = []
    android_only = []
    unverified = []
    blocked = []
    excluded = []
    stale = []
    for bid in should_cover:
        ev = by_behavior.get(bid)
        if not ev:
            unverified.append(bid)
            continue
        bucket = classify_evidence(ev.get("status") or "unverified")
        if bucket == "verified_dual":
            verified_dual.append(bid)
        elif bucket == "verified_mock":
            verified_mock.append(bid)
        elif bucket == "verified_dual_indirect":
            verified_dual_indirect.append(bid)
        elif bucket == "harmony_only":
            harmony_only.append(bid)
        elif bucket == "android_only":
            android_only.append(bid)
        else:
            unverified.append(bid)
    # fullClientParity / domainComplete still require native dual only (mock does not flip).
    domain_complete = (
        len(should_cover) > 0
        and not unverified
        and not harmony_only
        and not android_only
        and not blocked
        and not verified_dual_indirect
        and not verified_mock
        and len(verified_dual) == len(should_cover)
    )
    return {
        "schemaVersion": 1,
        "recordKind": "SPEC-01-verdict",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidRef": SEED["androidRef"],
        "androidVariant": SEED["androidVariant"],
        "unitId": unit_id,
        "reviewDate": SEED["reviewDate"],
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "domainComplete": domain_complete,
        "computedFrom": ["scope.json", "behaviors.json", "evidence.json"],
        "counts": {
            "shouldCover": len(should_cover),
            "verifiedDual": len(verified_dual),
            "verifiedMock": len(verified_mock),
            "verifiedDualIndirect": len(verified_dual_indirect),
            "harmonyOnly": len(harmony_only),
            "androidOnly": len(android_only),
            "unverified": len(unverified),
            "blocked": len(blocked),
            "excluded": len(excluded),
            "staleEvidence": len(stale),
        },
        "ids": {
            "shouldCover": should_cover,
            "verifiedDual": verified_dual,
            "verifiedMock": verified_mock,
            "verifiedDualIndirect": verified_dual_indirect,
            "harmonyOnly": harmony_only,
            "androidOnly": android_only,
            "unverified": unverified,
            "blocked": blocked,
            "excluded": excluded,
            "staleEvidence": stale,
        },
        "notes": [
            "Domain remains incomplete while any unverified / single-end / indirect-only behavior remains.",
            "dual_pass_indirect is counted separately from dual_pass and does not satisfy full domain acceptance.",
            "Partial shared-client implementation is reflected in coverage ledger status=partial, not here as pass.",
            "evidence status=partial_implementation is counted under unverified for domainComplete.",
            "mock_pass (verifiedMock) counts for current acceptance gate but does not set fullClientParity or domainComplete.",
        ],
    }


def build_scope(unit_id: str, seed_domain: dict) -> dict:
    inv = inv_by[unit_id]
    gap = gap_by[unit_id]
    cov = cov_by[unit_id]
    prog = prog_by.get(unit_id) or {}
    source_files = [
        {"path": f["path"], "blob": f.get("blob")} for f in (inv.get("sourceFiles") or [])
    ]
    return {
        "schemaVersion": 1,
        "recordKind": "SPEC-01-scope",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidTree": SEED["androidTree"],
        "androidRef": SEED["androidRef"],
        "androidVariant": SEED["androidVariant"],
        "buildInputs": {
            "baselinePath": SEED["commonSrc01"]["baselinePath"],
            "inventoryPath": SEED["commonSrc01"]["inventoryPath"],
            "gradleModule": "app",
            "knownSourceSets": SEED["commonSrc01"]["appModuleSourceSetsKnown"],
            "productFlavorsKnown": SEED["commonSrc01"]["productFlavorsKnown"],
            "buildTypesKnown": SEED["commonSrc01"]["buildTypesKnown"],
            "dependencyClosureClaimed": False,
            "note": SEED["commonSrc01"]["sourceSetsNote"],
        },
        "runtimeConfig": {
            "targetProduct": "r/50566 first_version shared client",
            "harmonyProductProfile": "first_version (see ProductProfile)",
            "agentResult": False,
        },
        "unitId": unit_id,
        "group": seed_domain["group"],
        "applicableVersions": ["r/50566-r-2026-02-04"],
        "presentInFirstVersion": True,
        "entryIds": seed_domain["entryIds"],
        "androidSymbols": seed_domain["androidSymbols"],
        "inventoryDeclaredTypes": inv.get("declaredTypes") or [],
        "sourceFiles": source_files,
        "relatedTaskIds": inv.get("relatedTaskIds") or [],
        "migrationGap": {
            "category": gap.get("category"),
            "priority": gap.get("priority"),
            "migrationStatus": gap.get("migrationStatus"),
            "verifiedPorted": gap.get("verifiedPorted"),
            "requiredWork": gap.get("requiredWork"),
            "acceptance": gap.get("acceptance"),
            "harmonyEvidenceKinds": [
                (e.get("kind") if isinstance(e, dict) else e) for e in (gap.get("harmonyEvidence") or [])
            ],
        },
        "ledgerStatus": cov.get("status") or prog.get("status"),
        "ledgerNote": cov.get("note") or prog.get("note"),
        "inclusion": {
            "included": True,
            "rationale": seed_domain["inclusionRationale"],
            "exclusion": None,
        },
        "review": {
            "date": SEED["reviewDate"],
            "method": "Inventory + migration-gaps + existing audit report paths; no speculative call chains.",
            "batchId": SEED["batchId"],
        },
    }


def build_behaviors(unit_id: str, seed_domain: dict) -> dict:
    rows = []
    for b in seed_domain["behaviors"]:
        rows.append(
            {
                "id": b["id"],
                "unitId": unit_id,
                "entryId": b["entry"],
                "preconditions": b["preconditions"],
                "actions": b["actions"],
                "androidExpected": b["androidExpected"],
                "observableResults": b["observable"],
                "allowedSystemDifferences": b.get("allowedSystemDelta") or [],
                "failureAndRecoveryBranches": b.get("failureBranches") or [],
                "harmonyProductionCode": [
                    f"clients/wikipedia-android/harmony/entry/src/main/ets/{p}"
                    if not p.startswith("clients/")
                    else p
                    for p in (b.get("harmonyCode") or [])
                ],
            }
        )
    return {
        "schemaVersion": 1,
        "recordKind": "SPEC-01-behaviors",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidVariant": SEED["androidVariant"],
        "unitId": unit_id,
        "behaviorCount": len(rows),
        "behaviors": rows,
    }


def build_evidence(unit_id: str, seed_domain: dict) -> dict:
    rows = []
    for e in seed_domain["evidence"]:
        row = {
            "behaviorId": e["behaviorId"],
            "scenarioId": e["scenarioId"],
            "status": e["status"],
            "classification": classify_evidence(e["status"]),
            "androidBuildIdentity": {
                "commit": SEED["androidCommit"],
                "variant": SEED["androidVariant"],
                "note": "Concrete APK hashes live inside linked report.json artifacts when present.",
            },
            "harmonyBuildIdentity": {
                "note": "Concrete HAP hashes live inside linked report.json artifacts when present.",
            },
            "androidReportPaths": e.get("androidReports") or [],
            "harmonyReportPaths": e.get("harmonyReports") or [],
            "summary": e.get("summary"),
            "limitation": e.get("limitation"),
            "dualNativePass": e["status"] == "dual_pass",
            "inventedPass": False,
        }
        if e.get("mockService"):
            row["mockService"] = e["mockService"]
        if e.get("mockHarness"):
            row["mockHarness"] = e["mockHarness"]
        if e.get("mockReportPaths"):
            row["mockReportPaths"] = e["mockReportPaths"]
        if e.get("notes"):
            row["notes"] = e["notes"]
        rows.append(row)
    return {
        "schemaVersion": 1,
        "recordKind": "SPEC-01-evidence",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "unitId": unit_id,
        "scenarioCount": len(rows),
        "scenarios": rows,
        "policy": [
            "Link only existing audit report paths.",
            "Mark unverified / single-end scenarios honestly.",
            "Do not promote partial implementation to verified behavior.",
        ],
    }


def build_src01(unit_id: str, seed_domain: dict) -> dict:
    inv = inv_by[unit_id]
    return {
        "schemaVersion": 1,
        "recordKind": "SRC-01-thin-note",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "androidRef": SEED["androidRef"],
        "androidTree": SEED["androidTree"],
        "unitId": unit_id,
        "androidVariant": SEED["commonSrc01"]["androidVariant"],
        "knownSourceSets": SEED["commonSrc01"]["appModuleSourceSetsKnown"],
        "productFlavorsKnown": SEED["commonSrc01"]["productFlavorsKnown"],
        "buildTypesKnown": SEED["commonSrc01"]["buildTypesKnown"],
        "unitSourceFiles": [f["path"] for f in (inv.get("sourceFiles") or [])],
        "unitSourceFileCount": len(inv.get("sourceFiles") or []),
        "baselinePath": SEED["commonSrc01"]["baselinePath"],
        "discoverableFlags": SEED["commonSrc01"]["knownFlagsDiscoverable"],
        "dependencyClosureClaimed": False,
        "notes": [
            "Thin SRC-01 only: records discoverable variant/source-set facts from inventory and baseline gradle.",
            "Does not claim merged manifest, generated sources, Maven/native ABI, or full dependency closure.",
            SEED["commonSrc01"]["sourceSetsNote"],
        ],
        "harmonyMappingHints": seed_domain.get("harmonyProductionCode") or [],
        "reviewDate": SEED["reviewDate"],
    }


def main() -> None:
    assert INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert COV.get("androidVariant") == "prodDebug"
    assert COV.get("agentResultStarted") is False
    assert COV.get("taskBindingsChanged") is False

    totals = Counter()
    domain_summaries = []
    for unit_id, seed_domain in SEED["domains"].items():
        if unit_id not in inv_by:
            raise SystemExit(f"unknown unit in seed: {unit_id}")
        scope = build_scope(unit_id, seed_domain)
        behaviors = build_behaviors(unit_id, seed_domain)
        evidence = build_evidence(unit_id, seed_domain)
        verdict = compute_verdict(unit_id, seed_domain["behaviors"], seed_domain["evidence"])
        src01 = build_src01(unit_id, seed_domain)
        out = domain_dir(unit_id)
        write_json(out / "scope.json", scope)
        write_json(out / "behaviors.json", behaviors)
        write_json(out / "evidence.json", evidence)
        write_json(out / "verdict.json", verdict)
        write_json(out / "src-01.json", src01)
        c = verdict["counts"]
        totals["domains"] += 1
        totals["behaviors"] += c["shouldCover"]
        totals["dual"] += c["verifiedDual"]
        totals["dual_indirect"] += c["verifiedDualIndirect"]
        totals["harmony_only"] += c["harmonyOnly"]
        totals["unverified"] += c["unverified"]
        domain_summaries.append(
            {
                "unitId": unit_id,
                "group": seed_domain["group"],
                "behaviors": c["shouldCover"],
                "dual": c["verifiedDual"],
                "dualIndirect": c["verifiedDualIndirect"],
                "harmonyOnly": c["harmonyOnly"],
                "unverified": c["unverified"],
                "domainComplete": verdict["domainComplete"],
            }
        )

    batch_summary = {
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
        "domains": domain_summaries,
        "totals": {
            "domainCount": totals["domains"],
            "behaviorCount": totals["behaviors"],
            "dualEvidenceBehaviors": totals["dual"],
            "dualIndirectBehaviors": totals["dual_indirect"],
            "harmonyOnlyBehaviors": totals["harmony_only"],
            "unverifiedBehaviors": totals["unverified"],
            "unverifiedIncludingSingleEndAndIndirect": totals["unverified"]
            + totals["harmony_only"]
            + totals["dual_indirect"],
        },
        "regenerator": "generate_foundational_spec01.py",
        "seed": "_seed/foundational-batch-20261214.json",
    }
    # Always write foundational-only summary. Cumulative batch-summary.json is owned by
    # generate_traffic_spec01.py once the traffic seed exists (avoids wiping traffic rows).
    write_json(HERE / "batch-summary-foundational.json", batch_summary)
    traffic_seed = HERE / "_seed/traffic-batch-20261214.json"
    if traffic_seed.exists():
        print(json.dumps(batch_summary["totals"], ensure_ascii=False, indent=2))
        print(
            "Wrote batch-summary-foundational.json only; "
            "re-run generate_traffic_spec01.py to refresh cumulative batch-summary.json."
        )
    else:
        write_json(HERE / "batch-summary.json", batch_summary)
        print(json.dumps(batch_summary["totals"], ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
