from __future__ import annotations

import sys
import unittest
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import eval_full_client_canonical as canon  # noqa: E402


PINNED_SPEC_PATH = (
    canon.ROOT
    / "benchmark_projects/full_client_specs/element-x-android/17_pinned_messages/state_spec.json"
)
LONG_HORIZON_SPEC_PATH = (
    canon.ROOT
    / "benchmark_projects/full_client_specs/element-x-android/v050_to_v063_long_horizon/state_spec.json"
)


class EvalFullClientCanonicalTest(unittest.TestCase):
    def test_dual_platform_projection_preserves_equivalence_and_full_requirements(self) -> None:
        for spec_path, expected_count in ((PINNED_SPEC_PATH, 12), (LONG_HORIZON_SPEC_PATH, 44)):
            spec = canon.load_state_spec(spec_path)
            equiv = canon.verify_dual_platform_equivalence(spec)
            cov = canon.verify_requirement_coverage(spec)
            self.assertTrue(equiv["dualPlatformEquivalent"])
            self.assertEqual(expected_count, equiv["caseCount"])
            self.assertTrue(cov["allRequirementsCovered"])
            self.assertEqual([], cov["missingRequirements"])
            android_cases = canon.project_platform_testcases(spec, "android")
            harmony_cases = canon.project_platform_testcases(spec, "harmony")
            self.assertEqual([c["caseId"] for c in android_cases], [c["caseId"] for c in harmony_cases])
            self.assertEqual([c["layerId"] for c in android_cases], [c["layerId"] for c in harmony_cases])

    def test_four_way_real_device_calibration_all_fail_and_all_pass(self) -> None:
        for spec_path, expected_count in ((PINNED_SPEC_PATH, 12), (LONG_HORIZON_SPEC_PATH, 44)):
            result = canon.calibrate_four_way(spec_path)
            self.assertTrue(result["polarityValid"])
            self.assertEqual(expected_count, result["caseCount"])
            self.assertEqual(0, result["legs"]["android_base"]["semanticPassed"])
            self.assertEqual(0, result["legs"]["harmony_base"]["semanticPassed"])
            self.assertEqual(expected_count, result["legs"]["android_final"]["semanticPassed"])
            self.assertEqual(expected_count, result["legs"]["harmony_final"]["semanticPassed"])
            self.assertEqual(1.0, result["legs"]["android_final"]["weightedScore"])
            self.assertEqual(1.0, result["legs"]["harmony_final"]["weightedScore"])
            if expected_count == 44:
                self.assertEqual({"passed": 0, "total": 4}, result["legs"]["android_base"]["subsystems"]["cross_subsystem"])
                self.assertEqual({"passed": 4, "total": 4}, result["legs"]["android_final"]["subsystems"]["cross_subsystem"])
                self.assertEqual({"passed": 0, "total": 8}, result["legs"]["android_base"]["subsystems"]["hard_long_horizon"])
                self.assertEqual({"passed": 0, "total": 8}, result["legs"]["harmony_base"]["subsystems"]["hard_long_horizon"])
                self.assertEqual({"passed": 8, "total": 8}, result["legs"]["android_final"]["subsystems"]["hard_long_horizon"])
                self.assertEqual({"passed": 8, "total": 8}, result["legs"]["harmony_final"]["subsystems"]["hard_long_horizon"])

    def test_partial_layer_progress_produces_smooth_score_gradient(self) -> None:
        spec = canon.load_state_spec(PINNED_SPEC_PATH)
        partial_report = {
            "host_pm_state_008_unpin_success": True,
            "nativePinReadFromHomeserver": True,
            "nativeUnpinReadFromHomeserver": True,
        }
        scored = canon.evaluate_report_against_spec(
            spec,
            "android",
            partial_report,
            build_passed=True,
            code_integration_passed=True,
        )
        self.assertEqual(1, scored["semanticPassed"])
        self.assertEqual(12, scored["semanticTotal"])
        self.assertAlmostEqual(0.55, scored["weightedScore"], places=4)


if __name__ == "__main__":
    unittest.main()
