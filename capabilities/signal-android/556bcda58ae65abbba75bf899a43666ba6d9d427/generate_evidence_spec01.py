#!/usr/bin/env python3
"""Regenerate SPEC-01 / thin SRC-01 for Signal v7.40.2 evidence-priority batch.

Reads:
  - audits/full_client_inventory_20261210/signal-android/v7.40.2/inventory.json
  - audits/full_client_inventory_20261210/signal-android/migration-gaps.json
  - clients/signal-android/provenance/{coverage,unit-progress}.json
  - _seed/evidence-batch-20261214.json

Writes per domain under this commit folder:
  <domain>/scope.json, behaviors.json, evidence.json, verdict.json, src-01.json
  batch-summary-evidence.json

Does not modify clients/signal-android/provenance/* or publish VER-01 / BENCH-01.
agentResult=false; taskBindingsChanged=false; dual_pass is never invented.
No shared product Harmony client exists — native probe reports are harmony_only only.
"""
from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SEED = json.loads((HERE / "_seed/evidence-batch-20261214.json").read_text(encoding="utf-8"))
INV_DIR = ROOT / "audits/full_client_inventory_20261210/signal-android"
INV = json.loads((INV_DIR / "v7.40.2/inventory.json").read_text(encoding="utf-8"))
GAPS = json.loads((INV_DIR / "migration-gaps.json").read_text(encoding="utf-8"))
COV = json.loads(
    (ROOT / "clients/signal-android/provenance/coverage.json").read_text(encoding="utf-8")
)
PROG = json.loads(
    (ROOT / "clients/signal-android/provenance/unit-progress.json").read_text(encoding="utf-8")
)

inv_by = {u["id"]: u for u in INV["capabilityUnits"]}
gap_by = {u["unitId"]: u for u in GAPS["units"]}
cov_by = {u["id"]: u for u in COV["units"]}
prog_by = PROG.get("units") or {}

DUAL_STATUSES = {"dual_pass", "dual_pass_indirect"}
UNVERIFIED_STATUSES = {"unverified", "harmony_only", "android_only", "blocked"}
MOCK_REPORT = (
    "audits/native_dependency_migration_20261210/signal-backend-mock-v1/report.json"
)
MOCK_SERVICE = {
    "name": "signal-backend-mock",
    "kind": "http-mock",
    "endpoint": "http://127.0.0.1:18773",
    "implements": [
        "signal-mock/registration/session",
        "signal-mock/registration/verify",
        "signal-mock/accounts/whoami",
        "signal-mock/messages/ciphertext-blob",
        "signal-mock/conversations",
        "signal-mock/keys/prekey-stub",
    ],
}


def domain_dir(unit_id: str) -> Path:
    return HERE.joinpath(*unit_id.split("/"))


def write_json(path: Path, payload: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def classify_evidence(status: str) -> str:
    if status == "dual_pass":
        return "verified_dual"
    if status == "dual_pass_indirect":
        return "verified_dual_indirect"
    if status == "mock_pass":
        return "verifiedMock"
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
    verified_dual_indirect = []
    mock_pass = []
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
        elif bucket == "verified_dual_indirect":
            verified_dual_indirect.append(bid)
        elif bucket == "verifiedMock":
            mock_pass.append(bid)
        elif bucket == "harmony_only":
            harmony_only.append(bid)
        elif bucket == "android_only":
            android_only.append(bid)
        elif bucket == "blocked":
            blocked.append(bid)
        else:
            unverified.append(bid)
    # mock_pass counts for current acceptance but does NOT satisfy fullClientParity /
    # domainComplete (still requires native dual_pass for every behavior).
    domain_complete = (
        len(should_cover) > 0
        and not unverified
        and not harmony_only
        and not android_only
        and not blocked
        and not verified_dual_indirect
        and not mock_pass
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
            "verifiedDualIndirect": len(verified_dual_indirect),
            "verifiedMock": len(mock_pass),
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
            "verifiedDualIndirect": verified_dual_indirect,
            "verifiedMock": mock_pass,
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
            "mock_pass is current acceptance via loopback harness; not dual_pass / not fullClientParity.",
            "No shared Signal product Harmony client; clients/signal-android has provenance scaffold only.",
            "Native RingRTC / libsignal probe PASS is harmony_only — never promote to dual_pass or product parity.",
            "Registration/messaging may use signal-backend-mock-v1 mock_pass; e2e calling remains blocked.",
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
            "targetProduct": "Signal Android v7.40.2 first_version (shared product client not scaffolded)",
            "controlledBackend": "absent — registration/messaging/calling-signaling blocked",
            "agentResult": False,
        },
        "unitId": unit_id,
        "group": seed_domain["group"],
        "applicableVersions": ["v7.40.2"],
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
            "method": (
                "Inventory + migration-gaps + existing native_dependency_migration "
                "libsignal/RingRTC report paths; no speculative dual_pass; no product client."
            ),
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
                "harmonyProductionCode": list(b.get("harmonyCode") or []),
                "harmonyMapping": b.get("harmonyMapping") or "not_mapped",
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
        status = e["status"]
        row: dict = {
            "behaviorId": e["behaviorId"],
            "scenarioId": e["scenarioId"],
            "status": status,
            "classification": classify_evidence(status),
            "androidBuildIdentity": {
                "commit": SEED["androidCommit"],
                "variant": e.get("androidVariant", SEED["androidVariant"]),
                "note": "Concrete APK hashes live inside linked report.json artifacts when present.",
            },
            "harmonyBuildIdentity": {
                "note": (
                    "Native client artifact identity is recorded in the linked device reports."
                    if e.get("harmonyReports")
                    else "Harness-only mock_pass; no HAP executed."
                    if status == "mock_pass"
                    else (
                        "No product device report is attached for this scenario. Linked dependency and "
                        "RingRTC reports describe their individual probe builds."
                    )
                ),
            },
            "androidReportPaths": e.get("androidReports") or [],
            "harmonyReportPaths": e.get("harmonyReports") or [],
            "summary": e.get("summary"),
            "limitation": e.get("limitation"),
            "blocker": e.get("blocker"),
            "dualNativePass": status == "dual_pass",
            "inventedPass": False,
        }
        if status == "mock_pass":
            row["mockReportPaths"] = e.get("mockReports") or [MOCK_REPORT]
            row["mockService"] = e.get("mockService") or MOCK_SERVICE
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
            "Link only existing audit report paths under audits/native_dependency_migration_20261210/.",
            "Mark unverified / single-end / blocked scenarios honestly.",
            "Do not invent dual_pass from Harmony-only RingRTC / libsignal probe PASS.",
            "Reserve product parity for the fully verified shared client and all applicable scenarios.",
            "Registration/messaging backend gap → mock_pass via signal-backend-mock-v1 when harness proves behavior.",
            "e2e calling / RingRTC signaling remains blocked (out of mock scope).",
            "Same-process host ICE / synthetic video ≠ e2e Signal account call.",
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
            "Thin SRC-01 only: records discoverable variant/source-set facts from inventory and baseline.",
            "Does not claim merged manifest, generated sources, Maven/native ABI, or full dependency closure.",
            "Shared product Harmony client not scaffolded; mapping is not_mapped unless probe-only notes.",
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
        if e.get("status") == "mock_pass":
            for rel in e.get("mockReports") or [MOCK_REPORT]:
                path = ROOT / rel
                if not path.is_file():
                    missing.append(rel)
    if missing:
        raise SystemExit("missing audit report paths:\n  " + "\n  ".join(sorted(set(missing))))


def domain_summary(unit_id: str, seed_domain: dict, verdict: dict, batch_id: str) -> dict:
    c = verdict["counts"]
    return {
        "unitId": unit_id,
        "group": seed_domain["group"],
        "batchId": batch_id,
        "behaviors": c["shouldCover"],
        "dual": c["verifiedDual"],
        "dualIndirect": c["verifiedDualIndirect"],
        "verifiedMock": c.get("verifiedMock", 0),
        "harmonyOnly": c["harmonyOnly"],
        "androidOnly": c.get("androidOnly", 0),
        "blocked": c.get("blocked", 0),
        "unverified": c["unverified"],
        "domainComplete": verdict["domainComplete"],
    }


def main() -> None:
    assert INV["commit"] == SEED["androidCommit"], "inventory commit mismatch"
    assert COV.get("androidVariant") == "requires_explicit_variant_lock_before_build"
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
        totals["dual_indirect"] += c["verifiedDualIndirect"]
        totals["mock_pass"] += c.get("verifiedMock", 0)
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
            "dualIndirectBehaviors": totals["dual_indirect"],
            "mockPassBehaviors": totals["mock_pass"],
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
