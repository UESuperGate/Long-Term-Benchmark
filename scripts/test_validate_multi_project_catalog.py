from __future__ import annotations

import json
import hashlib
import tempfile
import unittest
from pathlib import Path

import validate_multi_project_catalog as validator


class MultiProjectCatalogTest(unittest.TestCase):
    def write(self, root: Path, relative: str, value: object) -> None:
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value), encoding="utf-8")

    def test_empty_exploration_catalog_is_valid(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = "https://example.test/app.git"
            self.write(root, "catalog.json", {"projects": [{
                "projectId": "app", "source": source, "catalog": "app/catalog.json"
            }]})
            self.write(root, "app/catalog.json", {
                "projectId": "app", "source": source, "status": "exploring",
                "acceptedTaskIds": [], "excludedTaskIds": []
            })
            self.assertEqual([], validator.validate(root))

    def test_accepted_task_requires_immutable_boundary_and_handoffs(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = "https://example.test/app.git"
            self.write(root, "catalog.json", {"projects": [{
                "projectId": "app", "source": source, "catalog": "app/catalog.json"
            }]})
            self.write(root, "app/catalog.json", {
                "projectId": "app", "source": source, "status": "calibrating",
                "acceptedTaskIds": ["01_feature"], "excludedTaskIds": []
            })
            cases = []
            for index, key in enumerate(("open", "load", "save", "failure", "retry", "complete"), 1):
                cp_idx = (index - 1) // 2 + 1
                case = {
                    "caseId": f"case_{index}", "key": key, "checkpointId": f"cp{cp_idx}_phase",
                    "given": {"step": index - 1},
                    "event": {"name": key}, "expected": {"step": index}, "invariants": ["identity preserved"]
                }
                semantic = {name: case[name] for name in ("key", "given", "event", "expected")}
                semantic = {"taskId": "01_feature", **semantic}
                encoded = json.dumps(semantic, sort_keys=True, separators=(",", ":"))
                case["traceDigest"] = hashlib.sha256(encoded.encode()).hexdigest()
                cases.append(case)
            checkpoints = [
                {"checkpointId": "cp1_phase", "order": 1, "title": "Phase 1", "description": "Open and load.", "caseIds": ["case_1", "case_2"]},
                {"checkpointId": "cp2_phase", "order": 2, "title": "Phase 2", "description": "Save and handle failure.", "caseIds": ["case_3", "case_4"]},
                {"checkpointId": "cp3_phase", "order": 3, "title": "Phase 3", "description": "Retry and complete.", "caseIds": ["case_5", "case_6"]},
            ]
            task_json = {
                "projectId": "app", "taskId": "01_feature",
                "android": {"repository": source, "baseRef": "v1", "baseCommit": "a",
                            "finalRef": "v2", "finalCommit": "b"},
                "checkpoints": checkpoints,
                "handoff": {"requirement": "requirement.md", "evidence": "evidence.json",
                            "transitions": "transitions.json", "observerRules": "observer_rules.json"}
            }
            self.write(root, "app/tasks/01_feature/task.json", task_json)
            for name in ("requirement.md", "evidence.json", "observer_rules.json"):
                (root / "app/tasks/01_feature" / name).write_text("{}", encoding="utf-8")
            contract = {"taskId": "01_feature", "owner": "evaluator", "checkpoints": checkpoints, "cases": cases}
            self.write(root, "app/tasks/01_feature/transitions.json", contract)
            self.write(root, "app/migrations/01_feature/canonical/transitions.json", contract)
            for platform in ("android", "arkts"):
                for role in ("base", "final"):
                    (root / f"app/migrations/01_feature/{platform}/{role}").mkdir(parents=True)
            self.write(root, "app/migrations/01_feature/execution.json", {
                "android": {"baseProject": "android/base", "finalProject": "android/final",
                            "buildCommand": ["build"], "semanticCommand": ["test", "{project}"]},
                "arkts": {"baseProject": "arkts/base", "finalProject": "arkts/final",
                          "buildCommand": ["build"], "semanticCommand": ["test", "{project}"]},
            })
            self.assertEqual([], validator.validate(root))

    def test_legacy_task_without_optional_contract_handoffs_remains_valid(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = "https://example.test/legacy.git"
            self.write(root, "catalog.json", {"projects": [{
                "projectId": "legacy", "source": source, "catalog": "legacy/catalog.json"
            }]})
            self.write(root, "legacy/catalog.json", {
                "projectId": "legacy", "source": source, "status": "ready",
                "acceptedTaskIds": ["01_feature"], "excludedTaskIds": []
            })
            self.write(root, "legacy/tasks/01_feature/task.json", {
                "projectId": "legacy", "taskId": "01_feature",
                "android": {"repository": source, "baseRef": "v1", "baseCommit": "a",
                            "finalRef": "v2", "finalCommit": "b"},
                "handoff": {"requirement": "requirement.md", "evidence": "evidence.json"}
            })
            (root / "legacy/tasks/01_feature/requirement.md").write_text("requirement", encoding="utf-8")
            (root / "legacy/tasks/01_feature/evidence.json").write_text("{}", encoding="utf-8")
            for role in ("base", "final"):
                (root / f"legacy/migrations/01_feature/android/{role}").mkdir(parents=True)
            self.write(root, "legacy/migrations/01_feature/execution.json", {
                "android": {"baseProject": "android/base", "finalProject": "android/final",
                            "buildCommand": ["build"], "semanticCommandDeferred": ["test"]}
            })
            self.assertEqual([], validator.validate(root))

    def test_candidate_task_and_public_scenario_case_ids_validation(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = "https://example.test/app.git"
            self.write(root, "catalog.json", {"projects": [{
                "projectId": "app", "source": source, "catalog": "app/catalog.json"
            }]})
            self.write(root, "app/catalog.json", {
                "projectId": "app", "source": source, "status": "calibrating",
                "acceptedTaskIds": [], "candidateTaskIds": ["01_cand"], "excludedTaskIds": []
            })
            cases = []
            for index, key in enumerate(("open", "load", "save", "failure", "retry", "complete"), 1):
                cp_idx = (index - 1) // 2 + 1
                case = {
                    "caseId": f"case_{index}", "key": key, "checkpointId": f"cp{cp_idx}_phase",
                    "given": {"step": index - 1},
                    "event": {"name": key}, "expected": {"step": index}, "invariants": ["identity preserved"]
                }
                semantic = {"taskId": "01_cand", "key": key, "given": case["given"],
                            "event": case["event"], "expected": case["expected"]}
                encoded = json.dumps(semantic, sort_keys=True, separators=(",", ":"))
                case["traceDigest"] = hashlib.sha256(encoded.encode()).hexdigest()
                cases.append(case)
            checkpoints = [
                {"checkpointId": "cp1_phase", "order": 1, "title": "Phase 1", "description": "Open and load.", "caseIds": ["case_1", "case_2"]},
                {"checkpointId": "cp2_phase", "order": 2, "title": "Phase 2", "description": "Save and fail.", "caseIds": ["case_3", "case_4"]},
                {"checkpointId": "cp3_phase", "order": 3, "title": "Phase 3", "description": "Retry and complete.", "caseIds": ["case_5", "case_6"]},
            ]
            self.write(root, "app/tasks/01_cand/task.json", {
                "projectId": "app", "taskId": "01_cand",
                "android": {"repository": source, "baseRef": "v1", "baseCommit": "a",
                            "finalRef": "v2", "finalCommit": "b"},
                "checkpoints": checkpoints,
                "handoff": {"requirement": "requirement.md", "evidence": "evidence.json",
                            "transitions": "transitions.json"},
                "publicScenarioCaseIds": ["case_1", "missing_case"]
            })
            for name in ("requirement.md", "evidence.json"):
                (root / "app/tasks/01_cand" / name).write_text("{}", encoding="utf-8")
            contract = {"taskId": "01_cand", "owner": "evaluator", "checkpoints": checkpoints, "cases": cases}
            self.write(root, "app/tasks/01_cand/transitions.json", contract)
            self.write(root, "app/migrations/01_cand/canonical/transitions.json", contract)
            for platform in ("android", "arkts"):
                for role in ("base", "final"):
                    (root / f"app/migrations/01_cand/{platform}/{role}").mkdir(parents=True)
            self.write(root, "app/migrations/01_cand/execution.json", {
                "android": {"baseProject": "android/base", "finalProject": "android/final",
                            "buildCommand": ["build"], "semanticCommand": ["test", "{project}"]},
                "arkts": {"baseProject": "arkts/base", "finalProject": "arkts/final",
                          "buildCommand": ["build"], "semanticCommand": ["test", "{project}"]},
            })
            errors = validator.validate(root)
            self.assertTrue(any("unknown publicScenarioCaseIds" in err for err in errors), errors)

            # Fix publicScenarioCaseIds to strict subset of valid cases
            task_json = json.loads((root / "app/tasks/01_cand/task.json").read_text())
            task_json["publicScenarioCaseIds"] = ["case_1", "case_4"]
            self.write(root, "app/tasks/01_cand/task.json", task_json)
            self.assertEqual([], validator.validate(root))

            # Reject exposing all cases as public
            task_json["publicScenarioCaseIds"] = [f"case_{i}" for i in range(1, 7)]
            self.write(root, "app/tasks/01_cand/task.json", task_json)
            errors_all_pub = validator.validate(root)
            self.assertTrue(any("strictly smaller" in err for err in errors_all_pub), errors_all_pub)


if __name__ == "__main__":
    unittest.main()
