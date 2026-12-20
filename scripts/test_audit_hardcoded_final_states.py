from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parent / "audit_hardcoded_final_states.py"


class AuditHardcodedFinalStatesTest(unittest.TestCase):
    def write(self, root: Path, relative: str, value: object) -> None:
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value), encoding="utf-8")

    def test_detects_embedded_expected_state_in_candidate_and_accepted(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            expected_state = {"screen": "rs", "items": ["alpha", "bravo", "charlie"]}
            self.write(root, "app/catalog.json", {
                "projectId": "app",
                "acceptedTaskIds": ["01_ok"],
                "candidateTaskIds": ["02_cand"],
                "excludedTaskIds": [],
            })
            for tid, leak in (("01_ok", False), ("02_cand", True)):
                self.write(root, f"app/migrations/{tid}/canonical/transitions.json", {
                    "cases": [{"caseId": "c1", "expected": {"state": expected_state}}]
                })
                src = root / f"app/migrations/{tid}/android/final/Owner.kt"
                src.parent.mkdir(parents=True, exist_ok=True)
                body = json.dumps(expected_state, separators=(",", ":")) if leak else "fun ok() = Unit"
                src.write_text(f'val s = "{body.replace(chr(34), chr(92) + chr(34))}"\n', encoding="utf-8")
                # Hvigor keeps a generated copy of the injected observer. Its
                # fixture JSON must not be attributed to the production owner.
                cache = root / f"app/migrations/{tid}/arkts/final/entry/build/cache/.benchmark-evaluator/RuntimeObserver.ts"
                cache.parent.mkdir(parents=True, exist_ok=True)
                cache.write_text(json.dumps(expected_state, separators=(",", ":")), encoding="utf-8")
            proc = subprocess.run(
                [sys.executable, str(SCRIPT), "--root", str(root)],
                text=True,
                capture_output=True,
            )
            self.assertEqual(proc.returncode, 1, proc.stdout + proc.stderr)
            out = json.loads(proc.stdout)
            self.assertEqual(out["unflaggedAcceptedViolations"], [])
            self.assertEqual(out["unflaggedCandidateViolations"], ["app/02_cand/android"])


if __name__ == "__main__":
    unittest.main()
