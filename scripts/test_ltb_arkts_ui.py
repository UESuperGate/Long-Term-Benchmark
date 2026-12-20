import json
import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from ltb_arkts_ui import tap_control, verify_ui_episode


class RealInputTests(unittest.TestCase):
    def invoke(self, attributes, response="No Error", exit_code=0):
        tree = json.dumps({"attributes": attributes, "children": []})
        outputs = [subprocess.CompletedProcess([], 0, "/data/local/tmp/layout.json", ""),
                   subprocess.CompletedProcess([], 0, tree, ""),
                   subprocess.CompletedProcess([], exit_code, response, "")]
        with tempfile.TemporaryDirectory() as folder, patch("ltb_arkts_ui.subprocess.run", side_effect=outputs) as run:
            result = tap_control("hdc", "device", "button", "retry", Path(folder) / "layout.json")
            return result, run.call_count

    def test_success_literal_is_not_misclassified_as_error(self):
        row, count = self.invoke(dict(id="button", enabled="true", clickable="true", bounds="[0,0][20,40]"))
        self.assertTrue(row["performed"])
        self.assertEqual((row["x"], row["y"], count), (10, 20, 3))
        self.assertEqual(row["response"], "No Error")

    def test_disabled_control_never_dispatches_input(self):
        row, count = self.invoke(dict(id="button", enabled="false", clickable="true", bounds="[0,0][20,40]"))
        self.assertFalse(row["performed"])
        self.assertEqual(count, 2)

    def test_input_error_is_not_success(self):
        row, _ = self.invoke(dict(id="button", enabled="true", clickable="true", bounds="[0,0][20,40]"), "Error: input failed")
        self.assertFalse(row["performed"])

    def test_empty_replacement_uses_real_select_all_and_delete(self):
        tree = json.dumps({"attributes": dict(id="query", enabled="true", clickable="true", bounds="[0,0][20,40]"), "children": []})
        outputs = [subprocess.CompletedProcess([], 0, "/data/local/tmp/layout.json", ""),
                   subprocess.CompletedProcess([], 0, tree, "")] + [subprocess.CompletedProcess([], 0, "No Error", "") for _ in range(3)]
        with tempfile.TemporaryDirectory() as folder, patch("ltb_arkts_ui.subprocess.run", side_effect=outputs) as run:
            row = tap_control("hdc", "device", "query", "clear", Path(folder) / "layout.json", action_type="inputText", replace_text=True)
            self.assertTrue(row["performed"])
            commands = [shlex.split(call.args[0][-1]) for call in run.call_args_list]
            self.assertEqual(commands[-2], ["uitest", "uiInput", "keyEvent", "2072", "2017"])
            self.assertEqual(commands[-1], ["uitest", "uiInput", "keyEvent", "2055"])
            self.assertFalse(any("inputText" in command for command in commands))

    def test_semantic_success_cannot_replace_missing_ui_proof(self):
        case = {"event": {"name": "retry"}}
        self.assertFalse(verify_ui_episode(case, {"uiInteractionMode": "real_ui", "uiInteractions": []}, {"retry": {}}))


if __name__ == "__main__":
    unittest.main()
