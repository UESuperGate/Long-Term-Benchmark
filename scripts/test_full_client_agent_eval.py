from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import run_full_client_agent_eval as fc  # noqa: E402


class FullClientAgentEvalTest(unittest.TestCase):
    def test_registry_has_twelve_long_horizon_tasks_covering_all_38_sources(self) -> None:
        reg = fc.load_registry()
        self.assertEqual(1, reg["schemaVersion"])
        tasks = reg["tasks"]
        self.assertEqual(12, len(tasks))
        constituents: list[tuple[str, str]] = []
        for task in tasks:
            dossier = fc.ROOT / task["dossierPath"]
            harmony_dir = fc.ROOT / task["harmonySourceDir"]
            spec_path = fc.ROOT / task["specPath"]
            req_path = fc.ROOT / task["requirementPath"]
            self.assertTrue(dossier.is_file(), f"missing dossier: {dossier}")
            self.assertTrue(harmony_dir.is_dir(), f"missing harmony dir: {harmony_dir}")
            self.assertTrue(spec_path.is_file(), f"missing spec: {spec_path}")
            self.assertTrue(req_path.is_file(), f"missing requirement: {req_path}")
            self.assertNotIn("migrations", task["harmonySourceDir"])
            self.assertEqual(5, len(task["layeredCheckpoints"]))
            self.assertAlmostEqual(1.0, sum(c["weight"] for c in task["layeredCheckpoints"]), places=4)
            for cid in task["constituentTasks"]:
                constituents.append((task["projectId"], cid))
        self.assertEqual(38, len(constituents))
        self.assertEqual(38, len(set(constituents)))

    def test_clean_room_staging_excludes_tests_and_internal_contract_hints(self) -> None:
        reg = fc.load_registry()
        task = fc.find_task(reg, "element-x-android", "v050_to_v063_long_horizon")
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            fake_src = tmp_path / "src"
            (fake_src / "entry/src/main/ets").mkdir(parents=True)
            (fake_src / "entry/src/main/ets/App.ets").write_text("export class App {}\n", encoding="utf-8")
            for forbidden in ("tests", "provenance", "evaluator", "audits"):
                (fake_src / forbidden).mkdir(parents=True)
                (fake_src / forbidden / "secret.txt").write_text("leak", encoding="utf-8")

            staged = tmp_path / "candidate"
            info = fc.stage_full_client_candidate(task, "harmony", staged, source_override=fake_src)
            self.assertFalse(info["hasIntegrationContractHint"])
            self.assertFalse((staged / "_benchmark_inputs/integration_contract.md").exists())
            for forbidden in ("tests", "provenance", "evaluator", "audits"):
                self.assertFalse((staged / forbidden).exists())
            req_text = (staged / "_benchmark_inputs/requirement.md").read_text(encoding="utf-8")
            prompt_text = (staged / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8")
            self.assertIn("User-Visible Behavior Specification", req_text)
            self.assertIn("There is no internal integration scaffold", prompt_text)
            self.assertNotIn("ForwardFeatureOwner", req_text)
            self.assertEqual(1, info["sourceFiles"])
            fc.rmtree_force(staged)

    def test_layered_checkpoint_scoring_produces_partial_gradients(self) -> None:
        reg = fc.load_registry()
        task = fc.find_task(reg, "wikipedia-android", "r50566_to_r50590_discovery_search_challenge")
        s1 = fc.score_layered_checkpoints(task, {
            "L1_build_and_packaging": {"passed": True, "evidence": "ok"},
            "L2_code_integration": {"passed": True, "evidence": "ok"},
        })
        self.assertEqual(2, s1["passedLayers"])
        self.assertEqual(5, s1["totalLayers"])
        self.assertAlmostEqual(0.20, s1["weightedScore"], places=4)

        s2 = fc.score_layered_checkpoints(task, {
            "L1_build_and_packaging": {"passed": True, "evidence": "ok"},
            "L2_code_integration": {"passed": True, "evidence": "ok"},
            "L3_persistence_and_protocol": {"passed": True, "evidence": "ok"},
            "L4_real_ui_workflow": {"passed": True, "evidence": "ok"},
        })
        self.assertEqual(4, s2["passedLayers"])
        self.assertAlmostEqual(0.75, s2["weightedScore"], places=4)

    def test_provider_interrupt_produces_provider_unavailable_not_zero(self) -> None:
        reg = fc.load_registry()
        task = fc.find_task(reg, "signal-android", "v740_to_v830_rich_media_and_stickers")
        with tempfile.TemporaryDirectory() as tmp:
            fake_root = Path(tmp)

            def fake_run_logged(cmd, cwd, log_path, timeout, extra_env=None):
                log_path.parent.mkdir(parents=True, exist_ok=True)
                log_path.write_text(
                    json.dumps({
                        "type": "error",
                        "error": {"name": "UnknownError", "data": {"message": "Upstream response stream was interrupted"}},
                    }) + "\n",
                    encoding="utf-8",
                )
                return 1

            def fake_stage(t, plat, dest, source_override=None):
                (dest / "_benchmark_inputs").mkdir(parents=True, exist_ok=True)
                (dest / "_benchmark_inputs/prompt.md").write_text("prompt", encoding="utf-8")
                return {"sourceFiles": 63, "sourceLoc": 8479, "hasIntegrationContractHint": False}

            with mock.patch.object(fc, "ROOT", fake_root), \
                 mock.patch.object(fc, "stage_full_client_candidate", side_effect=fake_stage), \
                 mock.patch.object(fc, "run_logged", side_effect=fake_run_logged), \
                 mock.patch.object(fc, "changed_production", return_value=[]):
                report = fc.run_single_task(
                    task=task,
                    platform="harmony",
                    model="aisecurity-deepseek/deepseek-v4.1-flash",
                    run_id="test_run",
                    agent_timeout=60,
                    build_timeout=60,
                    dry_run=False,
                )
            self.assertEqual("provider_unavailable", report["status"])
            self.assertEqual(1, len(report["providerErrors"]))


if __name__ == "__main__":
    unittest.main()
