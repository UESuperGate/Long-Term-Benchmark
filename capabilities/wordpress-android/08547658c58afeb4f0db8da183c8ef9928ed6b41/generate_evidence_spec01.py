#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 for WordPress 23.6 evidence-priority batch.

Reads:
  - audits/full_client_inventory_20261210/wordpress-android/23.6/inventory.json
  - audits/full_client_inventory_20261210/wordpress-android/migration-gaps.json
  - clients/wordpress-android/provenance/{coverage,unit-progress}.json
  - _seed/evidence-batch-20261214.json

Writes per domain under this commit folder:
  <domain>/scope.json, behaviors.json, evidence.json, verdict.json, src-01.json
  batch-summary-evidence.json

Does not modify clients/wordpress-android/provenance/* or publish VER-01 / BENCH-01.
agentResult=false; taskBindingsChanged=false; dual_pass is never invented.
"""
from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SEED = json.loads((HERE / "_seed/evidence-batch-20261214.json").read_text(encoding="utf-8"))
INV_DIR = ROOT / "audits/full_client_inventory_20261210/wordpress-android"
INV = json.loads((INV_DIR / "23.6/inventory.json").read_text(encoding="utf-8"))
GAPS = json.loads((INV_DIR / "migration-gaps.json").read_text(encoding="utf-8"))
COV = json.loads(
    (ROOT / "clients/wordpress-android/provenance/coverage.json").read_text(encoding="utf-8")
)
PROG = json.loads(
    (ROOT / "clients/wordpress-android/provenance/unit-progress.json").read_text(encoding="utf-8")
)

inv_by = {u["id"]: u for u in INV["capabilityUnits"]}
gap_by = {u["unitId"]: u for u in GAPS["units"]}
cov_by = {u["id"]: u for u in COV["units"]}
prog_by = PROG.get("units") or {}

DUAL_STATUSES = {"dual_pass", "dual_pass_indirect"}
UNVERIFIED_STATUSES = {"unverified", "harmony_only", "android_only", "blocked"}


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
    if status == "blocked":
        return "blocked"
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
        status = ev.get("status") or "unverified"
        bucket = classify_evidence(status)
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
        elif bucket == "blocked":
            blocked.append(bid)
        else:
            unverified.append(bid)
    domain_complete = (
        len(should_cover) > 0
        and not unverified
        and not harmony_only
        and not android_only
        and not blocked
        and not verified_dual_indirect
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
            "Domain remains incomplete while any unverified / single-end / blocked / indirect-only behavior remains.",
            "dual_pass_indirect is counted separately from dual_pass and does not satisfy full domain acceptance.",
            "blocked marks Jetpack / WP.com OAuth and private-site Jetpack connection 404 blockers; do not invent dual_pass.",
            "Harmony-only native PASS must not be promoted to dual_pass without matching Android product evidence.",
            "Partial shared-client implementation is reflected in coverage ledger status=partial, not here as pass.",
        ],
    }


def build_scope(unit_id: str, seed_domain: dict) -> dict:
    inv = inv_by[unit_id]
    gap = gap_by.get(unit_id) or {}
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
            "gradleModule": unit_id.split("/")[0] if "/" in unit_id else unit_id,
            "knownSourceSets": SEED["commonSrc01"]["appModuleSourceSetsKnown"],
            "productFlavorsKnown": SEED["commonSrc01"]["productFlavorsKnown"],
            "buildTypesKnown": SEED["commonSrc01"]["buildTypesKnown"],
            "dependencyClosureClaimed": False,
            "note": SEED["commonSrc01"]["sourceSetsNote"],
        },
        "runtimeConfig": {
            "targetProduct": "WordPress Android 23.6 first_version shared client",
            "selfHostedTest": "private WordPress 7.2 + MariaDB on loopback (when evidence cited)",
            "agentResult": False,
        },
        "unitId": unit_id,
        "group": seed_domain["group"],
        "applicableVersions": ["23.6"],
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
        "ledgerStatus": cov.get("status") or (prog.get("status") if isinstance(prog, dict) else None),
        "ledgerNote": cov.get("note")
        or (prog.get("note") if isinstance(prog, dict) else None),
        "inclusion": {
            "included": True,
            "rationale": seed_domain["inclusionRationale"],
            "exclusion": None,
        },
        "review": {
            "date": SEED["reviewDate"],
            "method": "Inventory + migration-gaps + existing native_dependency_migration audit report paths; no speculative dual_pass.",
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
                    f"clients/wordpress-android/harmony/entry/src/main/ets/{p}"
                    if not p.startswith("clients/") and not p.startswith("entry/")
                    else (
                        f"clients/wordpress-android/harmony/{p}"
                        if p.startswith("entry/")
                        else p
                    )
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
        rows.append(
            {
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
                "blocker": e.get("blocker"),
                "dualNativePass": e["status"] == "dual_pass",
                "inventedPass": False,
            }
        )
        if e["status"] == "mock_pass":
            rows[-1].update({"mockService": e["mockService"], "mockReportPaths": e["mockReports"]})
    return {
        "schemaVersion": 1,
        "recordKind": "SPEC-01-evidence",
        "projectId": SEED["projectId"],
        "androidCommit": SEED["androidCommit"],
        "unitId": unit_id,
        "scenarioCount": len(rows),
        "scenarios": rows,
        "policy": [
            "Link only existing audit report paths under audits/native_dependency_migration_20261210/.",
            "Mark unverified / single-end / blocked scenarios honestly.",
            "Do not invent dual_pass from Harmony-only native PASS.",
            "Do not invent Jetpack / WP.com OAuth dual_pass (private site /jetpack/v4/connection 404; WP.com site-info 400 on loopback).",
            "Patched Android login APK private-discovery evidence remains android_only and does not close original cloud discovery.",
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


def assert_reports_exist(seed_domain: dict) -> None:
    missing = []
    for e in seed_domain.get("evidence") or []:
        for key in ("androidReports", "harmonyReports", "mockReports"):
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
        "mockPass": c["verifiedMock"],
        "dualIndirect": c["verifiedDualIndirect"],
        "harmonyOnly": c["harmonyOnly"],
        "androidOnly": c.get("androidOnly", 0),
        "blocked": c.get("blocked", 0),
        "unverified": c["unverified"],
        "domainComplete": verdict["domainComplete"],
    }


def main() -> None:
    assert INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert COV.get("androidVariant") == "wordpressVanillaDebug"
    assert COV.get("agentResultStarted") is False
    assert COV.get("taskBindingsChanged") is False
    assert SEED.get("agentResult") is False

    totals = Counter()
    domain_summaries = []
    for unit_id, seed_domain in SEED["domains"].items():
        if unit_id not in inv_by:
            raise SystemExit(f"unknown unit in seed: {unit_id}")
        if not cov_by[unit_id].get("presentInFirstVersion"):
            raise SystemExit(f"seed unit not presentInFirstVersion: {unit_id}")
        assert_reports_exist(seed_domain)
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
        totals["mock"] += c["verifiedMock"]
        totals["dual_indirect"] += c["verifiedDualIndirect"]
        totals["harmony_only"] += c["harmonyOnly"]
        totals["android_only"] += c["androidOnly"]
        totals["blocked"] += c["blocked"]
        totals["unverified"] += c["unverified"]
        domain_summaries.append(domain_summary(unit_id, seed_domain, verdict, SEED["batchId"]))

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
            "mockPassBehaviors": totals["mock"],
            "dualIndirectBehaviors": totals["dual_indirect"],
            "harmonyOnlyBehaviors": totals["harmony_only"],
            "androidOnlyBehaviors": totals["android_only"],
            "blockedBehaviors": totals["blocked"],
            "unverifiedBehaviors": totals["unverified"],
            "unverifiedIncludingSingleEndIndirectBlocked": totals["unverified"]
            + totals["harmony_only"]
            + totals["android_only"]
            + totals["dual_indirect"]
            + totals["blocked"],
        },
        "regenerator": "generate_evidence_spec01.py",
        "seed": "_seed/evidence-batch-20261214.json",
    }
    write_json(HERE / "batch-summary-evidence.json", batch_summary)
    remaining_seed = HERE / "_seed/remaining-batch-20261214.json"
    if remaining_seed.exists():
        print(json.dumps(batch_summary["totals"], ensure_ascii=False, indent=2))
        print(
            "Wrote batch-summary-evidence.json only; "
            "re-run generate_remaining_spec01.py to refresh cumulative batch-summary.json."
        )
    else:
        write_json(HERE / "batch-summary.json", batch_summary)
        print(json.dumps(batch_summary["totals"], ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
