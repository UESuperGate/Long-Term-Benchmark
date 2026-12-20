"""
Restore real host-microphone capture for the DevEco Harmony Emulator.

Root cause of OHAudio CapturerInClientInner ret:-62980096 on the emulator:
express_mic open_mic reads an empty Qt MicrophoneInfo name (64-byte buffer),
never opens the host DirectShow device, and the guest capturer times out about
once per second. Playback is unaffected.

This injects audits/.../host-audio-diagnosis-v2/ohaudo_mic_hook.dll into the
running Emulator.exe:
  1) hooks get-mic-name to return a short placeholder that fits the buffer
  2) IAT-hooks avformat_open_input to rewrite audio=<placeholder|empty> to the
     real host dshow device URL

Does not fake OHOS audio samples. agentResult remains false.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIAG = ROOT / "audits/native_dependency_migration_20261210/host-audio-diagnosis-v2"
HOOK_C = DIAG / "ohaudo_mic_hook.c"
HOOK_DLL = DIAG / "ohaudo_mic_hook.dll"
INJECT = DIAG / "inject_hook_dll.py"
CLANG = Path(r"D:\longterm_benchmark\.tools\llvm-mingw-20250305-msvcrt-x86_64\bin\clang.exe")


def compile_hook() -> None:
    if not CLANG.exists():
        raise SystemExit(f"clang not found: {CLANG}")
    cmd = [str(CLANG), "-shared", "-O2", str(HOOK_C), "-o", str(HOOK_DLL)]
    result = subprocess.run(cmd, capture_output=True, text=True, encoding="utf8", errors="replace")
    (DIAG / "hook-compile.log").write_text(result.stdout + result.stderr, encoding="utf8")
    if result.returncode != 0 or not HOOK_DLL.exists():
        raise SystemExit("hook compile failed:\n" + result.stdout + result.stderr)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild", action="store_true", help="rebuild the hook DLL")
    args = parser.parse_args()
    DIAG.mkdir(parents=True, exist_ok=True)
    if args.rebuild or not HOOK_DLL.exists():
        compile_hook()
    result = subprocess.run([sys.executable, str(INJECT)], cwd=str(ROOT))
    installed = DIAG / "hook-installed.txt"
    report = {
        "passed": result.returncode == 0 and installed.exists(),
        "agentResult": False,
        "dll": str(HOOK_DLL),
        "installed": installed.read_text(encoding="utf8", errors="replace") if installed.exists() else None,
    }
    (DIAG / "fix-host-mic.json").write_text(json.dumps(report, indent=2), encoding="utf8")
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
