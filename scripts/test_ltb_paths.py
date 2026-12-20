from pathlib import Path
import os
import sys
import unittest
from unittest.mock import patch

import ltb_paths


class ToolResolutionTest(unittest.TestCase):
    def test_explicit_adb_does_not_require_sdk(self):
        with patch.dict(os.environ, {"ADB": sys.executable}), patch.object(ltb_paths, "android_sdk", side_effect=AssertionError("SDK lookup must be lazy")):
            self.assertEqual(Path(sys.executable), ltb_paths.adb_bin())

    def test_explicit_hdc_does_not_require_sdk(self):
        with patch.dict(os.environ, {"HDC_BIN": sys.executable}), patch.object(ltb_paths, "openharmony_sdk", side_effect=AssertionError("SDK lookup must be lazy")):
            self.assertEqual(Path(sys.executable), ltb_paths.hdc_bin())


if __name__ == "__main__":
    unittest.main()
