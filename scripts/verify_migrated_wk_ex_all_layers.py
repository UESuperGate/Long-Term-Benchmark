#!/usr/bin/env python3
"""Unified dual-platform (HarmonyOS + Android) verification runner for migrated Wikipedia & Element X."""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "audits/hometrans_pilot_20261229"
ONLY = "wk01,wk02,wk03,ex01,ex02,ex03,ex04,ex05"


def _run(cmd: list[str]) -> int:
    print(">>", " ".join(cmd), flush=True)
    return subprocess.run(cmd, cwd=ROOT).returncode


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify static, dynamic (Track 2), and real-UI (Track 1) layers for WK+EX.")
    parser.add_argument("--skip-ui", action="store_true", help="Skip emulator Track 1 UI tests.")
    parser.add_argument("--skip-android", action="store_true", help="Skip Android platform suites.")
    parser.add_argument("--skip-harmony", action="store_true", help="Skip HarmonyOS platform suites.")
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    py = sys.executable

    if not args.skip_harmony:
        for proj in ("wikipedia-android", "element-x-android"):
            if _run(["node", str(ROOT / f"clients/{proj}/tests/core.test.cjs")]) != 0:
                return 1
        for mode in ("golden", "base"):
            if _run([
                py, str(ROOT / "scripts/run_candidate_state_suite.py"),
                "--mode", mode, "--only", ONLY,
                "--output", str(OUT_DIR / f"harmony_track2_{mode}_8tasks.json"),
            ]) != 0:
                return 1
        if not args.skip_ui:
            for mode in ("golden", "base"):
                if _run([
                    py, str(ROOT / "scripts/score_codex_all20_ui.py"),
                    "--mode", mode, "--workers", "1", "--only", ONLY,
                    "--output", str(OUT_DIR / f"harmony_track1_ui_{mode}_8tasks.json"),
                ]) != 0:
                    return 1

    if not args.skip_android:
        for mode in ("golden", "base"):
            if _run([
                py, str(ROOT / "scripts/run_android_contract_probes.py"),
                "--mode", mode, "--workers", "2", "--only", ONLY,
                "--output", str(OUT_DIR / f"android_track2_{mode}_8tasks.json"),
            ]) != 0:
                return 1
        if not args.skip_ui:
            for mode in ("golden", "base"):
                if _run([
                    py, str(ROOT / "scripts/score_codex_all20_android_ui.py"),
                    "--mode", mode, "--workers", "1", "--only", ONLY,
                    "--output", str(OUT_DIR / f"android_track1_ui_{mode}_8tasks.json"),
                ]) != 0:
                    return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
