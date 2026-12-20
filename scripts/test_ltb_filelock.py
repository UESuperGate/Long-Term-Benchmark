import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from ltb_filelock import LOCK_EX, LOCK_UN, flock, lock_path


class ProcessLockTests(unittest.TestCase):
    def test_other_process_cannot_take_held_lock_and_can_take_released_lock(self):
        script = """
import sys
from ltb_filelock import flock, LOCK_EX, LOCK_NB
with open(sys.argv[1], 'a+') as lock:
    try:
        flock(lock, LOCK_EX | LOCK_NB)
        print('acquired')
    except OSError:
        print('busy')
"""
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "device.lock"
            with path.open("a+") as lock:
                flock(lock, LOCK_EX)
                held = subprocess.run([sys.executable, "-B", "-c", script, str(path)], cwd=Path(__file__).parent,
                                      text=True, capture_output=True, timeout=10, check=True)
                self.assertEqual(held.stdout.strip(), "busy")
                flock(lock, LOCK_UN)
                released = subprocess.run([sys.executable, "-B", "-c", script, str(path)], cwd=Path(__file__).parent,
                                          text=True, capture_output=True, timeout=10, check=True)
                self.assertEqual(released.stdout.strip(), "acquired")

    def test_temp_override_does_not_split_device_lock_namespace(self):
        first = lock_path("same-device")
        with patch.dict(os.environ, {"TEMP": "unrelated", "TMP": "another", "TMPDIR": "elsewhere"}):
            self.assertEqual(lock_path("same-device"), first)


if __name__ == "__main__":
    unittest.main()
