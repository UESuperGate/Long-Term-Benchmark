#!/usr/bin/env python3
"""Formal-snapshot release parity checkers (§5.4 / work order ⑤a).

These checkers verify SPEC-01 expected sets and per-scenario evidence so a fake
\"ready to publish\" candidate can be blocked. They do NOT derive product
fullClientParity from validate_full_client_inventory / capture_client_snapshot PASS.

Hard flags always reported:
  agentResult=false, taskBindingsChanged=false, fullClientParity=false
"""

from __future__ import annotations

import argparse
import copy
import json
import re
import shutil
import sys
import tempfile
from collections import Counter, defaultdict
from dataclasses import dataclass, field, asdict
from pathlib import Path
from typing import Any, Callable, Iterable

REPO_ROOT = Path(__file__).resolve().parents[1]

FIRST_VERSION_COMMITS = {
    "wikipedia-android": "6a085362ecf74ff69a3abf689038ba2882976c07",
    "element-x-android": "5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6",
    "wordpress-android": "08547658c58afeb4f0db8da183c8ef9928ed6b41",
    "signal-android": "556bcda58ae65abbba75bf899a43666ba6d9d427",
}

CAPABILITY_UNITS_REL = {
    "wikipedia-android": "audits/full_client_inventory_20261210/wikipedia-android/capability-units.json",
    "element-x-android": "audits/full_client_inventory_20261210/element-x-android/capability-units.json",
    "wordpress-android": "audits/full_client_inventory_20261210/wordpress-android/capability-units.json",
    "signal-android": "audits/full_client_inventory_20261210/signal-android/capability-units.json",
}

# Native dual PASS (real Android + Harmony against real/spec services).
VALID_DUAL_PASS = frozenset({"dual_pass"})
# Current acceptance policy (2026-12-14 user): mock_pass also counts as验收通过.
# Still distinct from dual_pass — reports keep separate counts; fullClientParity stays false.
VALID_ACCEPTANCE_PASS = frozenset({"dual_pass", "mock_pass"})
BLOCKING_EVIDENCE_STATUSES = frozenset(
    {
        "unverified",
        "harmony_only",
        "android_only",
        "blocked",
        "fail",
        "failed",
        "skip",
        "skipped",
        "stale",
        "stale_evidence",
        "dual_pass_indirect",
        "empty",
        "missing",
    }
)
VERDICT_DISPOSITION_KEYS = (
    "verifiedDual",
    "verifiedMock",
    "verifiedDualIndirect",
    "harmonyOnly",
    "androidOnly",
    "unverified",
    "blocked",
    "excluded",
    "staleEvidence",
)
STATUS_TO_VERDICT_KEY = {
    "dual_pass": "verifiedDual",
    "mock_pass": "verifiedMock",
    "dual_pass_indirect": "verifiedDualIndirect",
    "harmony_only": "harmonyOnly",
    "android_only": "androidOnly",
    "unverified": "unverified",
    "blocked": "blocked",
    "excluded": "excluded",
    "stale": "staleEvidence",
    "stale_evidence": "staleEvidence",
    "fail": "unverified",
    "failed": "unverified",
    "skip": "unverified",
    "skipped": "unverified",
}

WIKI_BENCHMARK_UNIT_HINTS = frozenset(
    {
        "app/search",  # hybrid search task
        "app/feed",
        "app/readinglist",
        "app/auth",
        "app/login",
        "app/donate",
        "app/recurring",
        "app/yearinreview",
        "app/notifications",
        "app/page",  # reading challenge / reader
    }
)


@dataclass
class Finding:
    code: str
    id: str
    detail: str
    unit_id: str | None = None

    def to_dict(self) -> dict[str, Any]:
        d = {"code": self.code, "id": self.id, "detail": self.detail}
        if self.unit_id:
            d["unitId"] = self.unit_id
        return d


@dataclass
class ExpectedSet:
    project_id: str
    android_commit: str
    domain_ids: set[str] = field(default_factory=set)
    entry_ids: set[str] = field(default_factory=set)
    behavior_ids: set[str] = field(default_factory=set)
    failure_recovery_ids: set[str] = field(default_factory=set)
    scenario_ids: set[str] = field(default_factory=set)
    behavior_to_unit: dict[str, str] = field(default_factory=dict)
    scenario_to_behavior: dict[str, str] = field(default_factory=dict)
    inventory_domain_ids: set[str] = field(default_factory=set)
    later_version_domain_ids: set[str] = field(default_factory=set)

    def counts(self) -> dict[str, int]:
        return {
            "domains": len(self.domain_ids),
            "entries": len(self.entry_ids),
            "behaviors": len(self.behavior_ids),
            "failureRecoveryBranches": len(self.failure_recovery_ids),
            "scenarios": len(self.scenario_ids),
            "inventoryDomains": len(self.inventory_domain_ids),
            "laterVersionOnlyDomains": len(self.later_version_domain_ids),
        }


@dataclass
class CheckReport:
    checker: str
    project_id: str
    android_commit: str
    passed: bool
    findings: list[Finding] = field(default_factory=list)
    aggregates: dict[str, Any] = field(default_factory=dict)
    id_diffs: dict[str, list[str]] = field(default_factory=dict)
    agent_result: bool = False
    task_bindings_changed: bool = False
    full_client_parity: bool = False
    publish_ready: bool = False

    def to_dict(self) -> dict[str, Any]:
        return {
            "checker": self.checker,
            "projectId": self.project_id,
            "androidCommit": self.android_commit,
            "passed": self.passed,
            "publishReady": self.publish_ready,
            "agentResult": self.agent_result,
            "taskBindingsChanged": self.task_bindings_changed,
            "fullClientParity": self.full_client_parity,
            "findingCount": len(self.findings),
            "findings": [f.to_dict() for f in self.findings],
            "aggregates": self.aggregates,
            "idDiffs": self.id_diffs,
            "notes": [
                "PASS here means the checker ran and its structural rules held, "
                "or for release-gate that the candidate is publish-ready.",
                "fullClientParity is never set true by these checkers alone.",
            ],
        }


def _load_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def _write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def _norm_branch(text: str) -> str:
    return re.sub(r"\s+", " ", text.strip().lower())


def fr_id(behavior_id: str, branch: str) -> str:
    return f"{behavior_id}#fr:{_norm_branch(branch)}"


def scenario_key(behavior_id: str, scenario_id: str) -> str:
    return f"{behavior_id}::{scenario_id}"


def capabilities_root(repo: Path, project_id: str, commit: str) -> Path:
    return repo / "capabilities" / project_id / commit


def iter_domain_dirs(cap_root: Path) -> list[Path]:
    if not cap_root.is_dir():
        return []
    out: list[Path] = []
    for scope in sorted(cap_root.rglob("scope.json")):
        out.append(scope.parent)
    return out


def load_inventory_domains(repo: Path, project_id: str, commit: str) -> tuple[set[str], set[str]]:
    rel = CAPABILITY_UNITS_REL.get(project_id)
    if not rel:
        return set(), set()
    path = repo / rel
    if not path.is_file():
        return set(), set()
    data = _load_json(path)
    in_commit: set[str] = set()
    later_only: set[str] = set()
    for unit in data.get("units", []):
        uid = unit["id"]
        commits = {v.get("commit") for v in unit.get("versions", [])}
        if commit in commits:
            in_commit.add(uid)
        else:
            later_only.add(uid)
    return in_commit, later_only


def build_expected_set(
    repo: Path,
    project_id: str,
    commit: str,
    *,
    cap_root: Path | None = None,
) -> ExpectedSet:
    """Build expected IDs from inventory units + SPEC scope/behaviors/evidence.

    Walks every SPEC domain folder (not Harmony-implemented paths only).
    """
    root = cap_root or capabilities_root(repo, project_id, commit)
    expected = ExpectedSet(project_id=project_id, android_commit=commit)
    inv, later = load_inventory_domains(repo, project_id, commit)
    expected.inventory_domain_ids = set(inv)
    expected.later_version_domain_ids = set(later)
    # Inventory domains for this commit are always expected, even if SPEC missing.
    expected.domain_ids |= inv

    for domain_dir in iter_domain_dirs(root):
        scope_path = domain_dir / "scope.json"
        beh_path = domain_dir / "behaviors.json"
        ev_path = domain_dir / "evidence.json"
        if not scope_path.is_file():
            continue
        scope = _load_json(scope_path)
        unit_id = scope.get("unitId") or str(domain_dir.relative_to(root)).replace("\\", "/")
        expected.domain_ids.add(unit_id)
        for entry in scope.get("entryIds") or []:
            expected.entry_ids.add(str(entry))

        if beh_path.is_file():
            behaviors = _load_json(beh_path).get("behaviors") or []
            for b in behaviors:
                bid = b["id"]
                expected.behavior_ids.add(bid)
                expected.behavior_to_unit[bid] = unit_id
                for branch in b.get("failureAndRecoveryBranches") or []:
                    expected.failure_recovery_ids.add(fr_id(bid, str(branch)))

        if ev_path.is_file():
            for sc in _load_json(ev_path).get("scenarios") or []:
                bid = sc.get("behaviorId") or ""
                sid = sc.get("scenarioId") or ""
                if bid and sid:
                    key = scenario_key(bid, sid)
                    expected.scenario_ids.add(key)
                    expected.scenario_to_behavior[key] = bid
    return expected


def _collect_tree_ids(cap_root: Path) -> dict[str, Any]:
    """Collect IDs actually present in a capabilities tree (for diffs)."""
    domains: set[str] = set()
    entries: set[str] = set()
    behaviors: set[str] = set()
    frs: set[str] = set()
    scenarios: set[str] = set()
    verdict_disp: dict[str, list[str]] = defaultdict(list)
    evidence_by_behavior: dict[str, list[dict[str, Any]]] = defaultdict(list)
    domain_files: dict[str, dict[str, Path]] = {}

    for domain_dir in iter_domain_dirs(cap_root):
        scope = _load_json(domain_dir / "scope.json")
        unit_id = scope.get("unitId") or str(domain_dir).replace("\\", "/")
        domains.add(unit_id)
        for e in scope.get("entryIds") or []:
            entries.add(str(e))
        files = {
            "scope": domain_dir / "scope.json",
            "behaviors": domain_dir / "behaviors.json",
            "evidence": domain_dir / "evidence.json",
            "verdict": domain_dir / "verdict.json",
        }
        domain_files[unit_id] = files

        if files["behaviors"].is_file():
            for b in _load_json(files["behaviors"]).get("behaviors") or []:
                bid = b["id"]
                behaviors.add(bid)
                for branch in b.get("failureAndRecoveryBranches") or []:
                    frs.add(fr_id(bid, str(branch)))

        if files["evidence"].is_file():
            for sc in _load_json(files["evidence"]).get("scenarios") or []:
                bid = sc.get("behaviorId") or ""
                sid = sc.get("scenarioId") or ""
                if bid and sid:
                    scenarios.add(scenario_key(bid, sid))
                if bid:
                    evidence_by_behavior[bid].append(sc)

        if files["verdict"].is_file():
            ids = (_load_json(files["verdict"]).get("ids") or {})
            for key in VERDICT_DISPOSITION_KEYS:
                for bid in ids.get(key) or []:
                    verdict_disp[bid].append(key)

    return {
        "domains": domains,
        "entries": entries,
        "behaviors": behaviors,
        "failure_recovery": frs,
        "scenarios": scenarios,
        "verdict_disp": verdict_disp,
        "evidence_by_behavior": evidence_by_behavior,
        "domain_files": domain_files,
    }


def check_expected_set(
    repo: Path,
    project_id: str,
    commit: str,
    *,
    cap_root: Path | None = None,
    expected: ExpectedSet | None = None,
) -> CheckReport:
    root = cap_root or capabilities_root(repo, project_id, commit)
    exp = expected or build_expected_set(repo, project_id, commit, cap_root=root)
    tree = _collect_tree_ids(root)
    findings: list[Finding] = []

    # Domain coverage vs inventory + tree
    missing_domains = sorted(exp.domain_ids - tree["domains"])
    orphan_domains = sorted(tree["domains"] - exp.domain_ids)
    # Later-version domains must not appear under this first-version commit tree
    later_exposed = sorted(tree["domains"] & exp.later_version_domain_ids)
    for uid in missing_domains:
        findings.append(
            Finding("missing_domain", uid, "Expected domain missing from SPEC tree", uid)
        )
    for uid in orphan_domains:
        # Orphans relative to locked expected (counterexample) or inventory drift
        findings.append(
            Finding("orphan_domain", uid, "Domain present but not in expected set", uid)
        )
    for uid in later_exposed:
        findings.append(
            Finding(
                "later_version_on_old_base",
                uid,
                "Later-version-only inventory unit exposed under first-version commit tree",
                uid,
            )
        )

    missing_behaviors = sorted(exp.behavior_ids - tree["behaviors"])
    orphan_behaviors = sorted(tree["behaviors"] - exp.behavior_ids)
    for bid in missing_behaviors:
        findings.append(
            Finding(
                "missing_behavior",
                bid,
                "Expected behavior ID missing from SPEC behaviors.json",
                exp.behavior_to_unit.get(bid),
            )
        )
    for bid in orphan_behaviors:
        findings.append(
            Finding("orphan_behavior", bid, "Behavior ID not in expected set")
        )

    missing_fr = sorted(exp.failure_recovery_ids - tree["failure_recovery"])
    for fid in missing_fr:
        findings.append(
            Finding(
                "missing_failure_recovery",
                fid,
                "Expected failure/recovery branch deleted or missing",
            )
        )

    missing_entries = sorted(exp.entry_ids - tree["entries"])
    for eid in missing_entries:
        findings.append(Finding("missing_entry", eid, "Expected entry ID missing from scope"))

    # Unique disposition in verdict for every expected behavior
    for bid in sorted(exp.behavior_ids):
        disp = tree["verdict_disp"].get(bid, [])
        if not disp:
            if bid in tree["behaviors"] or bid in missing_behaviors:
                findings.append(
                    Finding(
                        "missing_disposition",
                        bid,
                        "Behavior lacks a unique verdict disposition",
                        exp.behavior_to_unit.get(bid),
                    )
                )
        elif len(disp) > 1:
            findings.append(
                Finding(
                    "duplicate_disposition",
                    bid,
                    f"Behavior listed in multiple verdict buckets: {disp}",
                    exp.behavior_to_unit.get(bid),
                )
            )

    # Duplicate behavior IDs across domains
    beh_counts: Counter[str] = Counter()
    for domain_dir in iter_domain_dirs(root):
        bp = domain_dir / "behaviors.json"
        if not bp.is_file():
            continue
        for b in _load_json(bp).get("behaviors") or []:
            beh_counts[b["id"]] += 1
    for bid, n in sorted(beh_counts.items()):
        if n > 1:
            findings.append(
                Finding("duplicate_behavior_id", bid, f"Behavior ID appears {n} times")
            )

    # Evidence orphans / missing for behaviors present in tree
    for bid in sorted(tree["behaviors"]):
        evs = tree["evidence_by_behavior"].get(bid) or []
        if not evs:
            findings.append(
                Finding("missing_evidence_scenario", bid, "Behavior has no evidence scenario")
            )
        else:
            seen_sc: set[str] = set()
            for sc in evs:
                sid = sc.get("scenarioId") or ""
                key = scenario_key(bid, sid)
                if key in seen_sc:
                    findings.append(
                        Finding("duplicate_scenario_id", key, "Duplicate scenario under behavior")
                    )
                seen_sc.add(key)

    # Orphan evidence scenarios (behaviorId not in behaviors)
    for key, bid in (exp.scenario_to_behavior.items() if expected else []):
        pass  # locked scenario check below
    for domain_dir in iter_domain_dirs(root):
        ep = domain_dir / "evidence.json"
        bp = domain_dir / "behaviors.json"
        if not ep.is_file():
            continue
        beh_ids = set()
        if bp.is_file():
            beh_ids = {b["id"] for b in _load_json(bp).get("behaviors") or []}
        for sc in _load_json(ep).get("scenarios") or []:
            bid = sc.get("behaviorId") or ""
            sid = sc.get("scenarioId") or ""
            if bid and bid not in beh_ids:
                findings.append(
                    Finding(
                        "orphan_evidence",
                        scenario_key(bid, sid),
                        "Evidence scenario behaviorId not present in behaviors.json",
                    )
                )

    if expected is not None:
        missing_sc = sorted(exp.scenario_ids - tree["scenarios"])
        for sid in missing_sc:
            findings.append(
                Finding("missing_scenario", sid, "Expected scenario ID missing from evidence")
            )

    # Verdict orphans
    for bid, buckets in tree["verdict_disp"].items():
        if bid not in tree["behaviors"] and bid not in exp.behavior_ids:
            findings.append(
                Finding(
                    "orphan_verdict_id",
                    bid,
                    f"Verdict lists ID absent from behaviors: {buckets}",
                )
            )

    aggregates = {
        "expected": exp.counts(),
        "observed": {
            "domains": len(tree["domains"]),
            "entries": len(tree["entries"]),
            "behaviors": len(tree["behaviors"]),
            "failureRecoveryBranches": len(tree["failure_recovery"]),
            "scenarios": len(tree["scenarios"]),
        },
        "findingCodes": dict(Counter(f.code for f in findings)),
    }
    id_diffs = {
        "missingDomains": missing_domains,
        "orphanDomains": orphan_domains,
        "laterVersionExposed": later_exposed,
        "missingBehaviors": missing_behaviors[:50],
        "missingFailureRecovery": missing_fr[:50],
        "missingEntries": missing_entries[:50],
    }
    # Structural expected-set check passes only if no missing/orphan/duplicate/later issues.
    # Live Wikipedia will typically PASS expected-set structure while FAILING evidence/release.
    blocking_codes = {
        "missing_domain",
        "orphan_domain",
        "later_version_on_old_base",
        "missing_behavior",
        "orphan_behavior",
        "missing_failure_recovery",
        "missing_entry",
        "missing_disposition",
        "duplicate_disposition",
        "duplicate_behavior_id",
        "missing_evidence_scenario",
        "duplicate_scenario_id",
        "orphan_evidence",
        "missing_scenario",
        "orphan_verdict_id",
    }
    passed = not any(f.code in blocking_codes for f in findings)
    return CheckReport(
        checker="expected-set",
        project_id=project_id,
        android_commit=commit,
        passed=passed,
        findings=findings,
        aggregates=aggregates,
        id_diffs=id_diffs,
        publish_ready=False,
    )


def _exclusion_justified(scenario: dict[str, Any]) -> bool:
    for key in (
        "exclusionJustification",
        "justification",
        "exclusionReason",
        "notInProductEvidence",
        "excludeReason",
    ):
        val = scenario.get(key)
        if isinstance(val, str) and val.strip():
            return True
        if isinstance(val, dict) and val:
            return True
    return False


def _package_hashes(identity: dict[str, Any] | None) -> list[str]:
    if not isinstance(identity, dict):
        return []
    out: list[str] = []
    for key in (
        "packageSha256",
        "packageHash",
        "sha256",
        "apkSha256",
        "hapSha256",
        "artifactSha256",
    ):
        val = identity.get(key)
        if isinstance(val, str) and val.strip():
            out.append(val.strip().lower())
    return out


def _report_artifact_sha(repo: Path, report_path: str) -> str | None:
    path = repo / report_path
    if not path.is_file():
        return None
    try:
        data = _load_json(path)
    except Exception:
        return None
    art = data.get("artifact")
    if isinstance(art, dict):
        sha = art.get("sha256")
        if isinstance(sha, str) and sha:
            return sha.lower()
    return None


def check_evidence(
    repo: Path,
    project_id: str,
    commit: str,
    *,
    cap_root: Path | None = None,
    expected: ExpectedSet | None = None,
    candidate_manifest: dict[str, Any] | None = None,
) -> CheckReport:
    """Per-scenario evidence checker. Applicable IDs must match acceptance PASS.

    Acceptance PASS statuses: dual_pass (native dual) or mock_pass (mock harness).
    missing/fail/skip/stale/empty/unjustified-exclude block release.
    Aggregates are derived from per-ID details.
    """
    root = cap_root or capabilities_root(repo, project_id, commit)
    exp = expected or build_expected_set(repo, project_id, commit, cap_root=root)
    findings: list[Finding] = []
    status_counts: Counter[str] = Counter()
    dual_pass_ids: list[str] = []
    mock_pass_ids: list[str] = []
    acceptance_pass_ids: list[str] = []
    applicable_ids: list[str] = []
    non_pass_ids: list[str] = []

    cand_harmony = None
    cand_android = None
    if candidate_manifest:
        cand_harmony = (
            candidate_manifest.get("harmonyPackageSha256")
            or candidate_manifest.get("hapSha256")
        )
        cand_android = (
            candidate_manifest.get("androidPackageSha256")
            or candidate_manifest.get("apkSha256")
        )
        if isinstance(cand_harmony, str):
            cand_harmony = cand_harmony.lower()
        if isinstance(cand_android, str):
            cand_android = cand_android.lower()

    for domain_dir in iter_domain_dirs(root):
        scope = _load_json(domain_dir / "scope.json")
        unit_id = scope.get("unitId") or ""
        ep = domain_dir / "evidence.json"
        if not ep.is_file():
            findings.append(
                Finding("missing_evidence_file", unit_id, "Domain has no evidence.json", unit_id)
            )
            continue
        evidence = _load_json(ep)
        scenarios = evidence.get("scenarios") or []
        if not scenarios:
            findings.append(
                Finding("empty_evidence", unit_id, "evidence.scenarios is empty", unit_id)
            )

        for sc in scenarios:
            bid = sc.get("behaviorId") or ""
            sid = sc.get("scenarioId") or ""
            key = scenario_key(bid, sid) if bid and sid else bid or unit_id
            status = (sc.get("status") or "missing").strip()
            status_counts[status] += 1

            if status == "excluded":
                if not _exclusion_justified(sc):
                    findings.append(
                        Finding(
                            "unjustified_exclude",
                            key,
                            "Excluded without justification / not-in-product evidence",
                            unit_id,
                        )
                    )
                    non_pass_ids.append(key)
                # Justified excludes are not applicable for dual PASS set.
                continue

            applicable_ids.append(key)

            if status in BLOCKING_EVIDENCE_STATUSES or status not in VALID_ACCEPTANCE_PASS:
                findings.append(
                    Finding(
                        "non_dual_pass",
                        key,
                        f"Applicable scenario status={status!r} blocks release "
                        f"(need dual_pass or mock_pass)",
                        unit_id,
                    )
                )
                non_pass_ids.append(key)
                continue

            acceptance_pass_ids.append(key)
            a_paths = list(sc.get("androidReportPaths") or [])
            h_paths = list(sc.get("harmonyReportPaths") or [])
            m_paths = list(sc.get("mockReportPaths") or [])

            if status == "mock_pass":
                mock_pass_ids.append(key)
                mock_svc = sc.get("mockService") if isinstance(sc.get("mockService"), dict) else None
                mock_harness = sc.get("mockHarness") if isinstance(sc.get("mockHarness"), dict) else None
                if not mock_svc and not mock_harness:
                    findings.append(
                        Finding(
                            "missing_mock_service",
                            key,
                            "mock_pass requires mockService or mockHarness identity",
                            unit_id,
                        )
                    )
                    non_pass_ids.append(key)
                if not m_paths and not a_paths and not h_paths:
                    findings.append(
                        Finding(
                            "missing_mock_report",
                            key,
                            "mock_pass requires mockReportPaths and/or client report paths",
                            unit_id,
                        )
                    )
                    non_pass_ids.append(key)
                for rp in m_paths + a_paths + h_paths:
                    if not (repo / rp).is_file():
                        findings.append(
                            Finding(
                                "missing_report_file",
                                key,
                                f"Linked report path does not exist: {rp}",
                                unit_id,
                            )
                        )
                if sc.get("dualNativePass") is True:
                    findings.append(
                        Finding(
                            "unjustified_dual_claim",
                            key,
                            "status=mock_pass cannot claim dualNativePass=true",
                            unit_id,
                        )
                    )
                if sc.get("inventedPass") is True:
                    findings.append(
                        Finding(
                            "invented_pass",
                            key,
                            "inventedPass=true is not allowed (use real mock harness evidence)",
                            unit_id,
                        )
                    )
            else:
                # dual_pass path — real dual reports required
                dual_pass_ids.append(key)
                if not a_paths:
                    findings.append(
                        Finding(
                            "missing_android_report",
                            key,
                            "dual_pass scenario missing androidReportPaths",
                            unit_id,
                        )
                    )
                    non_pass_ids.append(key)
                if not h_paths:
                    findings.append(
                        Finding(
                            "missing_harmony_report",
                            key,
                            "dual_pass scenario missing harmonyReportPaths (single-side)",
                            unit_id,
                        )
                    )
                    non_pass_ids.append(key)
                for rp in a_paths + h_paths:
                    if not (repo / rp).is_file():
                        findings.append(
                            Finding(
                                "missing_report_file",
                                key,
                                f"Linked report path does not exist: {rp}",
                                unit_id,
                            )
                        )

                # Stale / mismatched package hashes (native dual only)
                for identity, cand, side in (
                    (sc.get("androidBuildIdentity"), cand_android, "android"),
                    (sc.get("harmonyBuildIdentity"), cand_harmony, "harmony"),
                ):
                    hashes = _package_hashes(identity if isinstance(identity, dict) else None)
                    if cand and hashes and cand not in hashes:
                        findings.append(
                            Finding(
                                "stale_package_hash",
                                key,
                                f"{side} package hash {hashes[0][:12]}… != candidate {cand[:12]}…",
                                unit_id,
                            )
                        )
                        non_pass_ids.append(key)
                    if cand and not hashes:
                        paths = a_paths if side == "android" else h_paths
                        report_hashes = [
                            h for h in (_report_artifact_sha(repo, p) for p in paths) if h
                        ]
                        if report_hashes and cand not in report_hashes:
                            findings.append(
                                Finding(
                                    "stale_package_hash",
                                    key,
                                    f"{side} report artifact hash != candidate",
                                    unit_id,
                                )
                            )
                            non_pass_ids.append(key)
                    if isinstance(identity, dict) and identity.get("stale") is True:
                        findings.append(
                            Finding(
                                "stale_package_hash",
                                key,
                                f"{side} identity marked stale",
                                unit_id,
                            )
                        )
                        non_pass_ids.append(key)

                if sc.get("dualNativePass") is False:
                    findings.append(
                        Finding(
                            "unjustified_dual_claim",
                            key,
                            "status=dual_pass but dualNativePass=false",
                            unit_id,
                        )
                    )
                if sc.get("inventedPass") is True:
                    findings.append(
                        Finding("invented_pass", key, "inventedPass=true is not allowed", unit_id)
                    )

    # Expected scenarios vs acceptance pass set (dual_pass | mock_pass)
    expected_applicable = set(exp.scenario_ids)
    acceptance_set = set(acceptance_pass_ids)
    if expected is not None and expected.scenario_ids:
        missing_pass = sorted(expected_applicable - acceptance_set)
        for sid in missing_pass:
            if sid in non_pass_ids:
                continue
            if not any(f.id == sid for f in findings):
                findings.append(
                    Finding(
                        "applicable_not_dual_pass",
                        sid,
                        "Expected applicable scenario not in dual_pass|mock_pass set",
                    )
                )

    # Quantity-only trap defense: compare ID sets, not only counts
    if len(applicable_ids) == len(acceptance_pass_ids) and set(applicable_ids) != set(
        acceptance_pass_ids
    ):
        findings.append(
            Finding(
                "id_set_mismatch",
                "applicable!=acceptance_pass",
                "Equal counts but different ID sets (quantity-only compare would miss this)",
            )
        )

    aggregates = {
        "statusCounts": dict(status_counts),
        "applicableCount": len(applicable_ids),
        "dualPassCount": len(dual_pass_ids),
        "mockPassCount": len(mock_pass_ids),
        "acceptancePassCount": len(acceptance_pass_ids),
        "acceptancePolicy": "dual_pass_or_mock_pass",
        "nonPassCount": len(set(non_pass_ids)),
        "findingCodes": dict(Counter(f.code for f in findings)),
        "derivedFromDetails": True,
    }
    id_diffs = {
        "dualPassIds": sorted(set(dual_pass_ids))[:100],
        "mockPassIds": sorted(set(mock_pass_ids))[:100],
        "acceptancePassIds": sorted(set(acceptance_pass_ids))[:100],
        "nonPassIds": sorted(set(non_pass_ids))[:100],
        "applicableMinusAcceptancePass": sorted(
            set(applicable_ids) - set(acceptance_pass_ids)
        )[:100],
        "acceptancePassMinusApplicable": sorted(
            set(acceptance_pass_ids) - set(applicable_ids)
        )[:100],
        # Backward-compatible aliases
        "applicableMinusDualPass": sorted(set(applicable_ids) - set(acceptance_pass_ids))[:100],
        "dualPassMinusApplicable": sorted(set(acceptance_pass_ids) - set(applicable_ids))[:100],
    }
    # Evidence checker "passed" means no structural evidence defects for a *release claim*.
    # Live Wikipedia has many non_dual_pass → passed=False.
    passed = len(findings) == 0
    return CheckReport(
        checker="evidence",
        project_id=project_id,
        android_commit=commit,
        passed=passed,
        findings=findings,
        aggregates=aggregates,
        id_diffs=id_diffs,
        publish_ready=False,
    )


def check_release_gate(
    repo: Path,
    project_id: str,
    commit: str,
    *,
    cap_root: Path | None = None,
    expected: ExpectedSet | None = None,
    candidate_manifest: dict[str, Any] | None = None,
) -> CheckReport:
    root = cap_root or capabilities_root(repo, project_id, commit)
    exp = expected or build_expected_set(repo, project_id, commit, cap_root=root)
    exp_report = check_expected_set(
        repo, project_id, commit, cap_root=root, expected=exp
    )
    ev_report = check_evidence(
        repo,
        project_id,
        commit,
        cap_root=root,
        expected=exp,
        candidate_manifest=candidate_manifest,
    )
    findings = list(exp_report.findings) + list(ev_report.findings)
    publish_ready = exp_report.passed and ev_report.passed and len(findings) == 0
    # publishReady may include mock_pass under current acceptance policy.
    # fullClientParity stays false: that flag remains reserved for native dual_pass-only parity.
    return CheckReport(
        checker="release-gate",
        project_id=project_id,
        android_commit=commit,
        passed=publish_ready,
        findings=findings,
        aggregates={
            "expectedSet": exp_report.aggregates,
            "evidence": ev_report.aggregates,
            "expectedSetPassed": exp_report.passed,
            "evidencePassed": ev_report.passed,
            "acceptancePolicy": "dual_pass_or_mock_pass",
            "fullClientParityMeans": "native_dual_pass_only",
        },
        id_diffs={
            "expectedSet": exp_report.id_diffs,
            "evidence": ev_report.id_diffs,
        },
        publish_ready=publish_ready,
        full_client_parity=False,
    )


# --- Counterexample mutations (operate on a COPY) ---------------------------------


def _domain_dir_for_unit(cap_root: Path, unit_id: str) -> Path:
    # unit_id like app/games → cap_root/app/games
    path = cap_root.joinpath(*unit_id.split("/"))
    if not (path / "scope.json").is_file():
        raise FileNotFoundError(f"domain not found: {unit_id} under {cap_root}")
    return path


def _pick_non_benchmark_unit(cap_root: Path) -> str:
    for domain_dir in iter_domain_dirs(cap_root):
        scope = _load_json(domain_dir / "scope.json")
        uid = scope.get("unitId") or ""
        if uid and uid not in WIKI_BENCHMARK_UNIT_HINTS:
            # Prefer games/donate-adjacent infra that is clearly non-task
            if uid in {"app/games", "app/mlkit", "app/parcel", "app/json", "app/staticdata"}:
                return uid
    for domain_dir in iter_domain_dirs(cap_root):
        scope = _load_json(domain_dir / "scope.json")
        uid = scope.get("unitId") or ""
        if uid and uid not in WIKI_BENCHMARK_UNIT_HINTS:
            return uid
    raise RuntimeError("no non-benchmark unit found")


def mutate_delete_non_benchmark_feature(cap_root: Path) -> str:
    uid = _pick_non_benchmark_unit(cap_root)
    path = _domain_dir_for_unit(cap_root, uid)
    shutil.rmtree(path)
    return uid


def mutate_delete_failure_recovery(cap_root: Path) -> str:
    for domain_dir in iter_domain_dirs(cap_root):
        bp = domain_dir / "behaviors.json"
        if not bp.is_file():
            continue
        data = _load_json(bp)
        for b in data.get("behaviors") or []:
            branches = b.get("failureAndRecoveryBranches") or []
            if branches:
                removed = branches.pop(0)
                b["failureAndRecoveryBranches"] = branches
                _write_json(bp, data)
                return fr_id(b["id"], removed)
    raise RuntimeError("no failureAndRecoveryBranches to delete")


def mutate_delete_single_side_report(cap_root: Path) -> str:
    for domain_dir in iter_domain_dirs(cap_root):
        ep = domain_dir / "evidence.json"
        if not ep.is_file():
            continue
        data = _load_json(ep)
        changed = False
        target = ""
        for sc in data.get("scenarios") or []:
            if sc.get("status") == "dual_pass" and sc.get("androidReportPaths"):
                sc["androidReportPaths"] = []
                target = scenario_key(sc["behaviorId"], sc["scenarioId"])
                changed = True
                break
        if changed:
            _write_json(ep, data)
            return target
    raise RuntimeError("no dual_pass android report to delete")


def mutate_stale_package_hash(cap_root: Path) -> str:
    for domain_dir in iter_domain_dirs(cap_root):
        ep = domain_dir / "evidence.json"
        if not ep.is_file():
            continue
        data = _load_json(ep)
        for sc in data.get("scenarios") or []:
            if sc.get("status") != "dual_pass":
                continue
            harm = sc.setdefault("harmonyBuildIdentity", {})
            # Establish a known good hash then swap to stale
            if not _package_hashes(harm):
                harm["packageSha256"] = "a" * 64
            good = _package_hashes(harm)[0]
            # Flip first nibble
            stale = ("b" if good[0] != "b" else "c") + good[1:]
            harm["packageSha256"] = stale
            harm["stale"] = True
            _write_json(ep, data)
            return scenario_key(sc["behaviorId"], sc["scenarioId"])
    raise RuntimeError("no dual_pass scenario for stale hash")


def mutate_blocker_to_unjustified_exclude(cap_root: Path) -> str:
    # Prefer existing blocked; else promote an unverified to blocked then flip.
    target_sc = None
    target_ep = None
    data = None
    for domain_dir in iter_domain_dirs(cap_root):
        ep = domain_dir / "evidence.json"
        if not ep.is_file():
            continue
        cur = _load_json(ep)
        for sc in cur.get("scenarios") or []:
            if sc.get("status") == "blocked":
                target_sc, target_ep, data = sc, ep, cur
                break
        if target_sc:
            break
    if target_sc is None:
        for domain_dir in iter_domain_dirs(cap_root):
            ep = domain_dir / "evidence.json"
            if not ep.is_file():
                continue
            cur = _load_json(ep)
            for sc in cur.get("scenarios") or []:
                if sc.get("status") == "unverified":
                    sc["status"] = "blocked"
                    sc["classification"] = "blocked"
                    sc["blocker"] = "counterexample-injected-blocker"
                    target_sc, target_ep, data = sc, ep, cur
                    break
            if target_sc:
                break
    if target_sc is None or target_ep is None or data is None:
        raise RuntimeError("no scenario available to convert blocker→exclude")
    target_sc["status"] = "excluded"
    target_sc["classification"] = "excluded"
    # Strip any justification fields
    for key in (
        "exclusionJustification",
        "justification",
        "exclusionReason",
        "notInProductEvidence",
        "excludeReason",
        "blocker",
    ):
        target_sc.pop(key, None)
    _write_json(target_ep, data)
    return scenario_key(target_sc["behaviorId"], target_sc["scenarioId"])


def mutate_later_version_on_old_base(cap_root: Path, later_unit: str = "app/topics") -> str:
    """Expose a later-version-only unit under the first-version commit tree."""
    # Clone structure from an existing small domain as template
    template_uid = _pick_non_benchmark_unit(cap_root)
    template = _domain_dir_for_unit(cap_root, template_uid)
    dest = cap_root.joinpath(*later_unit.split("/"))
    if dest.exists():
        shutil.rmtree(dest)
    shutil.copytree(template, dest)
    # Rewrite IDs to later_unit
    scope = _load_json(dest / "scope.json")
    scope["unitId"] = later_unit
    scope["presentInFirstVersion"] = False
    scope["entryIds"] = ["topics.interest-onboarding", "topics.pcs-ingest"]
    scope["inclusionNote"] = "counterexample: later_version_only exposed on old base"
    _write_json(dest / "scope.json", scope)

    behaviors = _load_json(dest / "behaviors.json")
    behaviors["unitId"] = later_unit
    for i, b in enumerate(behaviors.get("behaviors") or []):
        b["id"] = f"topics.counterexample.{i}"
        b["unitId"] = later_unit
        b["entryId"] = "topics.interest-onboarding"
    behaviors["behaviorCount"] = len(behaviors.get("behaviors") or [])
    _write_json(dest / "behaviors.json", behaviors)

    evidence = _load_json(dest / "evidence.json")
    evidence["unitId"] = later_unit
    for i, sc in enumerate(evidence.get("scenarios") or []):
        sc["behaviorId"] = f"topics.counterexample.{i}"
        sc["scenarioId"] = f"topics-cex-{i}"
        sc["status"] = "dual_pass"
        sc["dualNativePass"] = True
    _write_json(dest / "evidence.json", evidence)

    if (dest / "verdict.json").is_file():
        verdict = _load_json(dest / "verdict.json")
        verdict["unitId"] = later_unit
        ids = verdict.setdefault("ids", {})
        beh_ids = [b["id"] for b in behaviors.get("behaviors") or []]
        ids["shouldCover"] = beh_ids
        ids["verifiedDual"] = beh_ids
        for k in VERDICT_DISPOSITION_KEYS:
            if k != "verifiedDual":
                ids[k] = []
        _write_json(dest / "verdict.json", verdict)
    return later_unit


def mutate_equal_count_id_swap(cap_root: Path) -> str:
    """Swap two behavior IDs across domains keeping counts equal (quantity-only trap)."""
    domains = [
        d
        for d in iter_domain_dirs(cap_root)
        if (d / "behaviors.json").is_file() and (d / "evidence.json").is_file()
    ]
    if len(domains) < 2:
        raise RuntimeError("need >=2 domains for ID swap")
    d1, d2 = domains[0], domains[1]
    b1 = _load_json(d1 / "behaviors.json")
    b2 = _load_json(d2 / "behaviors.json")
    if not b1.get("behaviors") or not b2.get("behaviors"):
        raise RuntimeError("domains lack behaviors for swap")
    id1 = b1["behaviors"][0]["id"]
    id2 = b2["behaviors"][0]["id"]

    def rewrite(domain_dir: Path, old: str, new: str) -> None:
        for name in ("behaviors.json", "evidence.json", "verdict.json"):
            path = domain_dir / name
            if not path.is_file():
                continue
            text = path.read_text(encoding="utf-8")
            # Precise JSON rewrite via load
            data = json.loads(text)
            blob = json.dumps(data)
            # Use token replace on serialized then parse — safer via walk
            def walk(obj: Any) -> Any:
                if isinstance(obj, dict):
                    return {k: walk(v) for k, v in obj.items()}
                if isinstance(obj, list):
                    return [walk(x) for x in obj]
                if obj == old:
                    return new
                return obj

            _write_json(path, walk(data))

    # Use temporary ID to avoid collision
    tmp = f"__swap_tmp__{id1}"
    rewrite(d1, id1, tmp)
    rewrite(d2, id2, id1)
    rewrite(d1, tmp, id2)
    return f"{id1}<->{id2}"


COUNTEREXAMPLE_MUTATORS: list[tuple[str, Callable[[Path], str], set[str]]] = [
    (
        "delete_non_benchmark_feature",
        mutate_delete_non_benchmark_feature,
        {"missing_domain", "missing_behavior", "missing_failure_recovery", "missing_entry", "missing_disposition", "missing_scenario", "missing_evidence_scenario"},
    ),
    (
        "delete_failure_recovery_branch",
        mutate_delete_failure_recovery,
        {"missing_failure_recovery"},
    ),
    (
        "delete_single_side_report",
        mutate_delete_single_side_report,
        {"missing_android_report", "missing_harmony_report", "non_dual_pass"},
    ),
    (
        "swap_stale_package_hash",
        mutate_stale_package_hash,
        {"stale_package_hash"},
    ),
    (
        "blocker_to_unjustified_exclude",
        mutate_blocker_to_unjustified_exclude,
        {"unjustified_exclude"},
    ),
    (
        "later_version_on_old_base",
        mutate_later_version_on_old_base,
        {"later_version_on_old_base", "orphan_domain"},
    ),
    (
        "equal_count_id_swap",
        mutate_equal_count_id_swap,
        {
            "missing_behavior",
            "orphan_behavior",
            "missing_disposition",
            "orphan_verdict_id",
            "orphan_evidence",
            "missing_scenario",
            "duplicate_behavior_id",
            "id_set_mismatch",
            "non_dual_pass",
            "applicable_not_dual_pass",
        },
    ),
]


def run_counterexample(
    repo: Path,
    project_id: str,
    commit: str,
    name: str,
    mutator: Callable[[Path], str],
    expect_codes: set[str],
    *,
    work_root: Path | None = None,
) -> dict[str, Any]:
    src = capabilities_root(repo, project_id, commit)
    if not src.is_dir():
        raise FileNotFoundError(src)
    tmp_parent = work_root or Path(tempfile.mkdtemp(prefix="release-parity-cex-"))
    copy_root = tmp_parent / "capabilities" / project_id / commit
    if copy_root.exists():
        shutil.rmtree(copy_root)
    copy_root.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(src, copy_root)

    # Lock expected set from the pristine copy before mutation
    expected = build_expected_set(repo, project_id, commit, cap_root=copy_root)

    # For stale hash: lock candidate manifest to the pre-mutation hash
    candidate_manifest = None
    if name == "swap_stale_package_hash":
        # Seed a known hash on a dual_pass scenario, then mutate will change it
        for domain_dir in iter_domain_dirs(copy_root):
            ep = domain_dir / "evidence.json"
            if not ep.is_file():
                continue
            data = _load_json(ep)
            for sc in data.get("scenarios") or []:
                if sc.get("status") == "dual_pass":
                    good = "a" * 64
                    sc.setdefault("harmonyBuildIdentity", {})["packageSha256"] = good
                    _write_json(ep, data)
                    candidate_manifest = {"harmonyPackageSha256": good}
                    # Rebuild expected after seeding (IDs unchanged)
                    expected = build_expected_set(repo, project_id, commit, cap_root=copy_root)
                    break
            if candidate_manifest:
                break

    mutated_id = mutator(copy_root)
    gate = check_release_gate(
        repo,
        project_id,
        commit,
        cap_root=copy_root,
        expected=expected,
        candidate_manifest=candidate_manifest,
    )
    codes = {f.code for f in gate.findings}
    matched = sorted(codes & expect_codes)
    # Must REJECT (not publish ready) and cite concrete IDs
    rejected = not gate.publish_ready and not gate.passed
    relevant = [f for f in gate.findings if f.code in expect_codes]
    concrete_ids = sorted({f.id for f in relevant if f.id})
    # Mutated ID (or either side of an ID-swap) must appear in findings.
    mutated_tokens = [mutated_id]
    if "<->" in mutated_id:
        mutated_tokens = [p for p in mutated_id.split("<->") if p]
    mutated_cited = any(
        any(tok == f.id or tok in f.id for tok in mutated_tokens) for f in gate.findings
    )
    ok = rejected and bool(matched) and mutated_cited
    # Prefer listing the mutated ID first for audit readability.
    ordered_ids = []
    for tok in mutated_tokens:
        for cid in concrete_ids:
            if tok == cid or tok in cid:
                if cid not in ordered_ids:
                    ordered_ids.append(cid)
    for cid in concrete_ids:
        if cid not in ordered_ids:
            ordered_ids.append(cid)

    return {
        "name": name,
        "ok": ok,
        "rejected": rejected,
        "mutatedId": mutated_id,
        "mutatedCited": mutated_cited,
        "matchedCodes": matched,
        "concreteIds": ordered_ids[:40],
        "findingCount": len(gate.findings),
        "expectCodes": sorted(expect_codes),
        "observedCodes": sorted(codes),
        "publishReady": gate.publish_ready,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
    }


def run_all_counterexamples(
    repo: Path,
    project_id: str,
    commit: str,
    *,
    keep_dir: Path | None = None,
) -> dict[str, Any]:
    work = keep_dir or Path(tempfile.mkdtemp(prefix="release-parity-cex-all-"))
    work.mkdir(parents=True, exist_ok=True)
    results = []
    for name, mutator, codes in COUNTEREXAMPLE_MUTATORS:
        case_dir = work / name
        if case_dir.exists():
            shutil.rmtree(case_dir)
        case_dir.mkdir(parents=True)
        result = run_counterexample(
            repo,
            project_id,
            commit,
            name,
            mutator,
            codes,
            work_root=case_dir,
        )
        results.append(result)
        _write_json(case_dir / "result.json", result)
    passed = all(r["ok"] for r in results)
    return {
        "schemaVersion": 1,
        "suite": "release-parity-counterexamples",
        "projectId": project_id,
        "androidCommit": commit,
        "passed": passed,
        "counterexampleCount": len(results),
        "results": results,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "notes": [
            "PASS means every mutated COPY was REJECTED with concrete IDs.",
            "Does not claim product fullClientParity.",
        ],
    }


def print_report(report: CheckReport | dict[str, Any], *, limit: int = 40) -> None:
    data = report.to_dict() if isinstance(report, CheckReport) else report
    print(json.dumps({k: data[k] for k in data if k != "findings"}, indent=2, ensure_ascii=False))
    findings = data.get("findings") or data.get("results")
    if isinstance(findings, list) and findings and "code" in (findings[0] or {}):
        print(f"\nFindings (first {limit}/{len(findings)}):")
        for f in findings[:limit]:
            print(f"  [{f['code']}] {f['id']}: {f['detail']}")


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="§5.4 formal-snapshot release parity checkers (⑤a)")
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--repo", type=Path, default=REPO_ROOT)
    common.add_argument("--project", default="wikipedia-android")
    common.add_argument(
        "--commit",
        default=None,
        help="Android commit; default first-version for project",
    )
    common.add_argument("--json-out", type=Path, default=None)
    sub = p.add_subparsers(dest="cmd", required=True)

    sub.add_parser("expected", parents=[common], help="Expected-set checker")
    sub.add_parser("evidence", parents=[common], help="Per-scenario evidence checker")
    gate = sub.add_parser(
        "release", parents=[common], help="Combined release gate (blocks fake publish)"
    )
    gate.add_argument("--candidate-manifest", type=Path, default=None)

    cex = sub.add_parser(
        "counterexamples", parents=[common], help="Run mutation self-tests on a COPY"
    )
    cex.add_argument("--keep-dir", type=Path, default=None)

    sub.add_parser(
        "self-test",
        parents=[common],
        help="Alias of counterexamples + write audit pack hint",
    )
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    repo = args.repo.resolve()
    project = args.project
    commit = args.commit or FIRST_VERSION_COMMITS.get(project)
    if not commit:
        print(f"Unknown project {project}; pass --commit", file=sys.stderr)
        return 2

    if args.cmd == "expected":
        report = check_expected_set(repo, project, commit)
        print_report(report)
        if args.json_out:
            _write_json(args.json_out, report.to_dict())
        return 0 if report.passed else 1

    if args.cmd == "evidence":
        report = check_evidence(repo, project, commit)
        print_report(report)
        if args.json_out:
            _write_json(args.json_out, report.to_dict())
        # Evidence on live Wiki is expected to fail publish rules; exit 1
        return 0 if report.passed else 1

    if args.cmd == "release":
        manifest = None
        if args.candidate_manifest:
            manifest = _load_json(args.candidate_manifest)
        report = check_release_gate(
            repo, project, commit, candidate_manifest=manifest
        )
        print_report(report)
        if args.json_out:
            _write_json(args.json_out, report.to_dict())
        return 0 if report.publish_ready else 1

    if args.cmd in {"counterexamples", "self-test"}:
        keep = getattr(args, "keep_dir", None)
        if args.cmd == "self-test" and args.json_out:
            keep = args.json_out.parent / "counterexample-workdir"
        suite = run_all_counterexamples(repo, project, commit, keep_dir=keep)
        print(json.dumps({k: suite[k] for k in suite if k != "results"}, indent=2))
        print("\nCounterexamples:")
        for r in suite["results"]:
            status = "PASS" if r["ok"] else "FAIL"
            print(
                f"  [{status}] {r['name']}: rejected={r['rejected']} "
                f"mutatedId={r['mutatedId']} codes={r['matchedCodes']} ids={r['concreteIds'][:5]}"
            )
        if args.json_out:
            _write_json(args.json_out, suite)
        return 0 if suite["passed"] else 1

    return 2


if __name__ == "__main__":
    raise SystemExit(main())
