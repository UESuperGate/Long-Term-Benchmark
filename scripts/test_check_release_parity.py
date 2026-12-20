#!/usr/bin/env python3
"""Tests for §5.4 / ⑤a release parity checkers."""

from __future__ import annotations

import json
import tempfile
import unittest
from pathlib import Path

from check_release_parity import (
    FIRST_VERSION_COMMITS,
    REPO_ROOT,
    VALID_ACCEPTANCE_PASS,
    build_expected_set,
    check_evidence,
    check_expected_set,
    check_release_gate,
    run_all_counterexamples,
    run_counterexample,
    COUNTEREXAMPLE_MUTATORS,
)


WIKI = "wikipedia-android"
WIKI_COMMIT = FIRST_VERSION_COMMITS[WIKI]


class ExpectedSetLiveWikiTests(unittest.TestCase):
    def test_builds_expected_from_inventory_and_spec(self):
        exp = build_expected_set(REPO_ROOT, WIKI, WIKI_COMMIT)
        self.assertEqual(exp.counts()["inventoryDomains"], 66)
        self.assertGreaterEqual(exp.counts()["behaviors"], 200)
        self.assertGreater(exp.counts()["failureRecoveryBranches"], 0)
        self.assertIn("app/topics", exp.later_version_domain_ids)

    def test_expected_set_structural_on_live_wiki(self):
        report = check_expected_set(REPO_ROOT, WIKI, WIKI_COMMIT)
        # Live SPEC folders are complete for first-version → structural expected-set should hold.
        self.assertTrue(
            report.passed,
            msg=json.dumps([f.to_dict() for f in report.findings[:20]], indent=2),
        )
        self.assertFalse(report.full_client_parity)
        self.assertFalse(report.agent_result)

    def test_evidence_blocks_live_wiki_publish(self):
        report = check_evidence(REPO_ROOT, WIKI, WIKI_COMMIT)
        self.assertFalse(report.passed)
        self.assertFalse(report.publish_ready)
        codes = {f.code for f in report.findings}
        self.assertIn("non_dual_pass", codes)
        self.assertGreater(report.aggregates["nonPassCount"], 0)
        # Aggregates derived from details
        self.assertTrue(report.aggregates.get("derivedFromDetails"))

    def test_release_gate_rejects_live_wiki(self):
        report = check_release_gate(REPO_ROOT, WIKI, WIKI_COMMIT)
        self.assertFalse(report.publish_ready)
        self.assertFalse(report.full_client_parity)


class AllClientSchemaTests(unittest.TestCase):
    def test_first_version_ids_and_mock_verdicts_are_consistent(self):
        for project, commit in FIRST_VERSION_COMMITS.items():
            with self.subTest(project=project):
                expected = check_expected_set(REPO_ROOT, project, commit)
                self.assertTrue(expected.passed, msg=[f.to_dict() for f in expected.findings])
                evidence = check_evidence(REPO_ROOT, project, commit)
                # Mock acceptance must remain separately represented in the
                # persisted verdict, without duplicate behavior IDs across domains.
                schema_findings = [f.to_dict() for f in evidence.findings
                                   if f.code != 'non_dual_pass']
                self.assertEqual(schema_findings, [])


class CounterexampleSuiteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.suite = run_all_counterexamples(REPO_ROOT, WIKI, WIKI_COMMIT)

    def test_all_seven_counterexamples_reject(self):
        self.assertEqual(self.suite["counterexampleCount"], 7)
        self.assertTrue(
            self.suite["passed"],
            msg=json.dumps(self.suite["results"], indent=2),
        )
        for r in self.suite["results"]:
            self.assertTrue(r["ok"], msg=r)
            self.assertTrue(r["rejected"])
            self.assertTrue(r.get("mutatedCited"), msg=r)
            self.assertTrue(r["concreteIds"], msg=r)
            self.assertFalse(r["fullClientParity"])

    def test_each_named_mutator_matches_expected_codes(self):
        by_name = {r["name"]: r for r in self.suite["results"]}
        for name, _mut, codes in COUNTEREXAMPLE_MUTATORS:
            r = by_name[name]
            self.assertTrue(set(r["matchedCodes"]) & codes, msg=r)


class QuantityOnlyTrapTests(unittest.TestCase):
    def test_id_swap_not_fooled_by_equal_counts(self):
        name, mutator, codes = next(t for t in COUNTEREXAMPLE_MUTATORS if t[0] == "equal_count_id_swap")
        with tempfile.TemporaryDirectory(prefix="cex-swap-") as td:
            result = run_counterexample(
                REPO_ROOT, WIKI, WIKI_COMMIT, name, mutator, codes, work_root=Path(td)
            )
        self.assertTrue(result["rejected"])
        self.assertTrue(result["ok"], msg=result)


class MockPassPolicyTests(unittest.TestCase):
    def test_acceptance_set_includes_mock_pass(self):
        self.assertEqual(VALID_ACCEPTANCE_PASS, frozenset({"dual_pass", "mock_pass"}))

    def test_mock_pass_without_service_blocks(self):
        with tempfile.TemporaryDirectory(prefix="mock-pass-") as td:
            root = Path(td)
            domain = root / "app" / "readinglist"
            domain.mkdir(parents=True)
            (domain / "scope.json").write_text(
                json.dumps({"unitId": "app/readinglist", "projectId": WIKI}),
                encoding="utf8",
            )
            (domain / "behaviors.json").write_text(
                json.dumps(
                    {
                        "behaviors": [
                            {
                                "id": "readinglist.sync.add",
                                "failureRecoveryBranches": [],
                            }
                        ]
                    }
                ),
                encoding="utf8",
            )
            (domain / "evidence.json").write_text(
                json.dumps(
                    {
                        "scenarios": [
                            {
                                "behaviorId": "readinglist.sync.add",
                                "scenarioId": "readinglist.sync.add.mock-bad",
                                "status": "mock_pass",
                                "dualNativePass": False,
                            }
                        ]
                    }
                ),
                encoding="utf8",
            )
            (domain / "verdict.json").write_text(
                json.dumps({"unitId": "app/readinglist", "domainComplete": False}),
                encoding="utf8",
            )
            report = check_evidence(REPO_ROOT, WIKI, WIKI_COMMIT, cap_root=root)
            codes = {f.code for f in report.findings}
            self.assertIn("missing_mock_service", codes)
            self.assertFalse(report.passed)


if __name__ == "__main__":
    unittest.main()
