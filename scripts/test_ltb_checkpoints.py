#!/usr/bin/env python3
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = Path(__file__).resolve().parent
KIT = ROOT / "benchmark_projects" / "kit"
TESTGEN_SCRIPTS = ROOT / "skills" / "testgen-skill" / "scripts"
MIGRATION_SCRIPTS = ROOT / "skills" / "migration-skill" / "scripts"

for p in (SCRIPTS, KIT, TESTGEN_SCRIPTS, MIGRATION_SCRIPTS):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))

import build_transition_contract as btc  # noqa: E402
import ltb_checkpoints as cp_mod  # noqa: E402
import ltb_scoring  # noqa: E402
import run_multi_project_eval as mpe  # noqa: E402
import summarize_agent_checkpoints as sac  # noqa: E402
import summarize_multi_project_eval as smpe  # noqa: E402
import validate_multi_project_catalog as vmpc  # noqa: E402
import validate_result_matrix as vrm  # noqa: E402
import validate_transition_parity as vtp  # noqa: E402


class LtbCheckpointsTests(unittest.TestCase):
    def sample_checkpoints(self) -> list[dict]:
        return [
            {"checkpointId": "cp1_init", "order": 1, "title": "Init", "description": "Initial flow.", "caseIds": ["c1", "c2"]},
            {"checkpointId": "cp2_recovery", "order": 2, "title": "Recovery", "description": "Recovery flow.", "caseIds": ["c3", "c4"]},
            {"checkpointId": "cp3_persist", "order": 3, "title": "Persist", "description": "Persist flow.", "caseIds": ["c5", "c6"]},
        ]

    def sample_draft(self) -> dict:
        cps = self.sample_checkpoints()
        cases = []
        for idx, (cid, cp_id) in enumerate(
            [("c1", "cp1_init"), ("c2", "cp1_init"), ("c3", "cp2_recovery"), ("c4", "cp2_recovery"), ("c5", "cp3_persist"), ("c6", "cp3_persist")],
            1,
        ):
            cases.append({
                "caseId": cid,
                "key": f"k_{idx}" if idx != 3 else "failure_retry",
                "checkpointId": cp_id,
                "given": {"v": idx - 1},
                "event": {"name": "step"},
                "expected": {"state": {"v": idx}},
                "invariants": ["kept"],
            })
        return {"taskId": "01_demo", "checkpoints": cps, "cases": cases}

    def test_validate_checkpoints_rejects_broken_partitions(self) -> None:
        cps = self.sample_checkpoints()
        case_ids = ["c1", "c2", "c3", "c4", "c5", "c6"]
        self.assertEqual([], cp_mod.validate_checkpoints(cps, case_ids))

        missing_case = [cps[0], cps[1], {**cps[2], "caseIds": ["c5"]}]
        errs = cp_mod.validate_checkpoints(missing_case, case_ids)
        self.assertTrue(any("missing checkpoint assignment" in e for e in errs), errs)

        duplicate_case = [cps[0], {**cps[1], "caseIds": ["c2", "c3", "c4"]}, cps[2]]
        errs = cp_mod.validate_checkpoints(duplicate_case, case_ids)
        self.assertTrue(any("assigned to multiple checkpoints" in e for e in errs), errs)

        mismatch_errs = cp_mod.validate_checkpoints(
            cps, case_ids, case_checkpoint_map={"c1": "cp1_init", "c2": "cp2_recovery", "c3": "cp2_recovery", "c4": "cp2_recovery", "c5": "cp3_persist", "c6": "cp3_persist"}
        )
        self.assertTrue(any("mismatch" in e for e in mismatch_errs), mismatch_errs)

    def test_score_checkpoints_strict_and_independent(self) -> None:
        cps = self.sample_checkpoints()
        # Pass cp1 (c1, c2) and cp3 (c5, c6), partially pass cp2 (c3 pass, c4 fail) -> 2/3 checkpoints passed!
        rows = [
            {"caseId": "c1", "status": "pass"},
            {"caseId": "c2", "status": "pass"},
            {"caseId": "c3", "status": "pass"},
            {"caseId": "c4", "status": "fail"},
            {"caseId": "c5", "status": "pass"},
            {"caseId": "c6", "status": "pass"},
        ]
        summary, details = cp_mod.score_checkpoints(cps, rows)
        self.assertEqual({"passed": 2, "failed": 1, "notScored": 0, "total": 3}, summary)
        self.assertEqual(["pass", "fail", "pass"], [d["status"] for d in details])

        # Any not_scored case marks its checkpoint not_scored
        rows[0]["status"] = "not_scored"
        summary_ns, details_ns = cp_mod.score_checkpoints(cps, rows)
        self.assertEqual({"passed": 1, "failed": 1, "notScored": 1, "total": 3}, summary_ns)
        self.assertEqual("not_scored", details_ns[0]["status"])

    def test_build_transition_contract_preserves_digest_and_validates_checkpoints(self) -> None:
        draft = self.sample_draft()
        built_with_cp = btc.build(draft)
        draft_no_cp = json.loads(json.dumps(draft))
        del draft_no_cp["checkpoints"]
        for c in draft_no_cp["cases"]:
            del c["checkpointId"]
        built_no_cp = btc.build(draft_no_cp)

        self.assertEqual(
            [c["traceDigest"] for c in built_with_cp["cases"]],
            [c["traceDigest"] for c in built_no_cp["cases"]],
        )
        self.assertEqual(3, len(built_with_cp["checkpoints"]))

    def test_kit_report_emits_task_checkpoints_without_clobbering_case_snapshots(self) -> None:
        contract = btc.build(self.sample_draft())
        with tempfile.TemporaryDirectory() as tmp:
            proj = Path(tmp)
            src = proj / "app/src/main/Demo.kt"
            src.parent.mkdir(parents=True, exist_ok=True)
            src.write_text("class Demo\n", encoding="utf-8")
            rows = []
            for idx, case in enumerate(contract["cases"]):
                ep = {
                    "mounted": True,
                    "before": {"state": case["given"]},
                    "after": {"state": case["expected"]["state"] if idx != 3 else {"v": 999}},
                    "dispatched": [case["event"]],
                    "effects": [],
                }
                scored = ltb_scoring.score_case(case, ep)
                self.assertEqual(2, len(scored["checkpoints"]))  # per-case before/after preserved!
                rows.append({"caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                             "checkpointId": case["checkpointId"], **scored})
            rep = ltb_scoring.report(contract, "android", "agent", "unit", "unit", proj, rows, None, True)
            self.assertEqual({"passed": 5, "failed": 1, "notScored": 0, "total": 6}, rep["semantic"]["summary"])
            self.assertEqual({"passed": 2, "failed": 1, "notScored": 0, "total": 3}, rep["semantic"]["checkpointSummary"])
            self.assertEqual(3, len(rep["semantic"]["taskCheckpoints"]))
            checked = mpe.validate_report_result if hasattr(mpe, "validate_report_result") else None
            _ = checked

            rep_path = proj / "agent.json"
            rep_path.write_text(json.dumps(rep), encoding="utf-8")
            val = mpe.validate_report(rep_path, "01_demo", "android", "agent", contract)
            self.assertTrue(val["valid"], val["errors"])

    def test_public_transitions_exposes_checkpoint_descriptions_without_hidden_case_ids(self) -> None:
        contract = btc.build(self.sample_draft())
        pub = mpe.public_transitions(contract, public_case_ids=["c1", "c5"])
        self.assertEqual(2, len(pub["cases"]))
        self.assertEqual("cp1_init", pub["cases"][0]["checkpointId"])
        self.assertEqual(3, len(pub["checkpoints"]))
        self.assertTrue(all("caseIds" not in cp for cp in pub["checkpoints"]))
        encoded = json.dumps(pub)
        for hidden_id in ("c2", "c3", "c4", "c6"):
            self.assertNotIn(hidden_id, encoded)

    def test_validate_transition_parity_checks_checkpoint_alignment(self) -> None:
        contract = btc.build(self.sample_draft())
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            a_path = root / "android.json"
            h_path = root / "arkts.json"
            a_path.write_text(json.dumps(contract), encoding="utf-8")
            bad = json.loads(json.dumps(contract))
            bad["cases"][0]["checkpointId"] = "cp2_recovery"
            h_path.write_text(json.dumps(bad), encoding="utf-8")
            import subprocess
            proc = subprocess.run(
                [sys.executable, str(MIGRATION_SCRIPTS / "validate_transition_parity.py"),
                 "--android", str(a_path), "--arkts", str(h_path)],
                capture_output=True, text=True,
            )
            self.assertEqual(1, proc.returncode)
            self.assertIn("checkpointId differs", proc.stdout)

    def test_validate_result_matrix_and_summarize_multi_project_checkpoints(self) -> None:
        contract = btc.build(self.sample_draft())
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "benchmark_projects").mkdir()
            (root / "benchmark_projects/catalog.json").write_text(
                json.dumps({"projects": [{"projectId": "demo", "catalog": "demo/catalog.json"}]}),
                encoding="utf-8",
            )
            (root / "benchmark_projects/demo/tasks/01_demo").mkdir(parents=True)
            (root / "benchmark_projects/demo/catalog.json").write_text(
                json.dumps({"acceptedTaskIds": ["01_demo"]}), encoding="utf-8",
            )
            (root / "benchmark_projects/demo/tasks/01_demo/task.json").write_text(
                json.dumps({"taskId": "01_demo", "checkpoints": contract["checkpoints"]}), encoding="utf-8",
            )
            (root / "benchmark_projects/demo/tasks/01_demo/transitions.json").write_text(
                json.dumps(contract), encoding="utf-8",
            )

            def make_rep(platform: str, role: str, statuses: list[str]) -> dict:
                rows = [
                    {
                        "caseId": c["caseId"],
                        "traceDigest": c["traceDigest"],
                        "status": st,
                        "checkpoints": [{"label": "before", "state": {}}, {"label": "after", "state": {}}],
                        "productionSources": [{"path": "F.kt", "sha256": "0" * 64}],
                    }
                    for c, st in zip(contract["cases"], statuses)
                ]
                return {
                    "schemaVersion": 2,
                    "taskId": "01_demo",
                    "platform": platform,
                    "role": role,
                    "observationMode": "runtime_state_transition",
                    "codeGeneration": {"passed": True},
                    "compile": {"passed": True},
                    "semantic": {
                        "summary": {
                            "passed": statuses.count("pass"),
                            "failed": statuses.count("fail"),
                            "notScored": 0,
                            "total": len(statuses),
                        },
                        "cases": rows,
                    },
                }

            run_root = root / "eval_runs/r1"
            for plat, st in [("android", ["pass", "pass", "pass", "fail", "pass", "pass"]),
                             ("arkts", ["pass", "fail", "fail", "fail", "pass", "pass"])]:
                tdir = run_root / "demo/01_demo"
                tdir.mkdir(parents=True, exist_ok=True)
                (tdir / f"{plat}-base.json").write_text(json.dumps(make_rep(plat, "base", ["fail"] * 6)))
                (tdir / f"{plat}-final.json").write_text(json.dumps(make_rep(plat, "final", ["pass"] * 6)))
                (tdir / f"{plat}-agent.json").write_text(json.dumps(make_rep(plat, "agent", st)))

            res = smpe.summarize(run_root, root / "benchmark_projects/catalog.json")
            # android: 2/3 checkpoints, arkts: 1/3 checkpoints -> 3/6 = 0.5
            self.assertEqual({"passed": 3, "total": 6, "rate": 0.5}, res["metrics"]["semanticCheckpoint"])

            import subprocess
            vrm_out = root / "vrm.json"
            proc = subprocess.run(
                [sys.executable, str(TESTGEN_SCRIPTS / "validate_result_matrix.py"),
                 "--base", str(run_root / "demo/01_demo/android-base.json"),
                 "--final", str(run_root / "demo/01_demo/android-final.json"),
                 "--agent", str(run_root / "demo/01_demo/android-agent.json"),
                 "--contract", str(root / "benchmark_projects/demo/tasks/01_demo/transitions.json"),
                 "--output", str(vrm_out)],
                capture_output=True, text=True, check=True,
            )
            _ = proc
            vrm_data = json.loads(vrm_out.read_text())
            self.assertTrue(vrm_data["valid"])
            self.assertEqual({"passed": 2, "failed": 1, "notScored": 0, "total": 3},
                             vrm_data["benchmarkMetrics"]["semanticCheckpoint"])

            sac_res = sac.summarize_target(run_root, role="agent", root=root)
            self.assertEqual(3, sac_res["summary"]["semanticCheckpoint"]["passed"])
            self.assertEqual(6, sac_res["summary"]["semanticCheckpoint"]["total"])


if __name__ == "__main__":
    unittest.main()
