#!/usr/bin/env python3
"""Install a kit-v2 ArkTS runtime HAP and score every canonical case on OpenHarmony API 23."""
from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ltb_scoring as scoring  # noqa: E402

HDC = os.environ.get("HDC_BIN", str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc"))
CHUNK = "LTB_RUNTIME_CHUNK:"


def hdc(target: str, *parts: str, timeout: int = 60) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", target, *parts], text=True, capture_output=True, timeout=timeout)


def read_episode(target: str, bundle: str, key: str, wait: float = 25.0) -> dict | None:
    hdc(target, "shell", "aa", "force-stop", bundle)
    hdc(target, "shell", "hilog", "-r")
    start = hdc(target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle, "--ps", "ltbCase", key)
    if "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start failed")
    deadline = time.monotonic() + wait
    while time.monotonic() < deadline:
        logs = hdc(target, "shell", "hilog", "-x", "-e", "LTB_RUNTIME").stdout
        chunks: dict[int, str] = {}
        total = None
        for line in logs.splitlines():
            if CHUNK not in line:
                continue
            parts = line.split(CHUNK, 1)[1].strip().split(":", 3)
            if len(parts) != 4 or parts[0] != key:
                continue
            total = int(parts[2])
            chunks[int(parts[1])] = parts[3]
        if total and len(chunks) == total:
            return json.loads(urllib.parse.unquote("".join(chunks[i] for i in range(total))))
        time.sleep(0.5)
    return None


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--migration", type=Path, required=True)
    p.add_argument("--role", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--target", default=os.environ.get("LTB_HDC_TARGET", "127.0.0.1:10178"))
    a = p.parse_args()
    project, migration = a.project.resolve(), a.migration.resolve()
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    hap = project / "entry/build/ltb-runtime/ltb-runtime.hap"
    match = re.search(r"bundleName\"?\s*:\s*['\"]([^'\"]+)", (project / "AppScope/app.json5").read_text())
    bundle = match.group(1) if match else ""
    lock_path = Path(f"/tmp/ltb-arkts-device-{hashlib.sha256(a.target.encode()).hexdigest()[:16]}")
    rows, setup = [], None
    with lock_path.open("a+") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        installed = False
        try:
            if not hap.is_file() or not bundle:
                raise RuntimeError("runtime HAP or bundleName missing")
            targets = subprocess.run([HDC, "list", "targets"], text=True, capture_output=True, timeout=30).stdout
            if a.target not in targets:
                raise RuntimeError(f"OpenHarmony target {a.target} unavailable: {targets.strip()}")
            hdc(a.target, "uninstall", bundle)
            q = hdc(a.target, "install", "-r", str(hap), timeout=120)
            if "successfully" not in q.stdout:
                raise RuntimeError((q.stdout + q.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                episode = read_episode(a.target, bundle, case["key"])
                if episode is None:
                    rows.append(scoring.not_scored(case, "no runtime episode emitted"))
                    continue
                if not episode.get("mounted") or not episode.get("uiRendered"):
                    rows.append(scoring.not_scored(case, "page/activity UI not mounted: " + str(episode.get("error"))))
                    continue
                row = {"caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                       **scoring.score_case(case, episode), "episodeError": episode.get("error")}
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                rows.append(row)
        except Exception as error:
            setup = str(error)
            rows = [scoring.not_scored(c, setup) for c in contract["cases"]]
        finally:
            if installed:
                hdc(a.target, "shell", "aa", "force-stop", bundle)
                hdc(a.target, "uninstall", bundle)
            fcntl.flock(lock.fileno(), fcntl.LOCK_UN)
    rep = scoring.report(contract, "arkts", a.role, "OpenHarmony API23 EntryAbility owner probe (kit-v2)",
                         "hdc_entryability_hilog", project, rows, setup, hap.is_file())
    scoring.write(a.output, rep)
    print(json.dumps(rep["semantic"]["summary"]))
    return 0 if rep["semantic"]["summary"]["notScored"] == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
