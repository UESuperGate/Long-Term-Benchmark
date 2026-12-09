#!/usr/bin/env python3
"""Build a kit-v2 ArkTS (OpenHarmony API 23) project.

visible: hvigor assembleHap in place (the command the agent may run).
runtime: copy the project to a private temporary tree, inject the evaluator-owned probe and
EntryAbility, build there, and copy the HAP back as entry/build/ltb-runtime/ltb-runtime.hap.
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

KIT = Path(__file__).resolve().parent
ROOT_SCRIPTS = KIT.parents[1] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_paths import hvigorw, openharmony_sdk  # noqa: E402

IGNORED = shutil.ignore_patterns("build", ".hvigor", "oh_modules", ".git", "_benchmark_inputs", ".benchmark-*")


def hvigor(project: Path) -> int:
    env = os.environ.copy()
    oh_sdk = str(openharmony_sdk())
    env.setdefault("OHOS_BASE_SDK_HOME", oh_sdk)
    env.setdefault("DEVECO_SDK_HOME", oh_sdk)
    return subprocess.run(
        [
            str(hvigorw()),
            "--no-daemon",
            "--mode",
            "module",
            "-p",
            "product=default",
            "-p",
            "module=entry@default",
            "assembleHap",
        ],
        cwd=project,
        env=env,
    ).returncode


def inject(project: Path, migration: Path) -> None:
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    table = {c["key"]: {"given": c["given"], "event": c["event"]} for c in contract["cases"]}
    probe = (KIT / "arkts/LtbProbe.ets.tmpl").read_text()
    probe = probe.replace("__OWNER_CLASS__", bindings["ownerClass"]).replace("__OWNER_IMPORT__", bindings["ownerImport"])
    probe = probe.replace("__CASES_LITERAL__", json.dumps(json.dumps(table, ensure_ascii=False, separators=(",", ":"))))
    target = project / "entry/src/main/ets/ltbprobe/LtbProbe.ets"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(probe, encoding="utf-8")
    shutil.copy2(KIT / "arkts/EntryAbility.ets.tmpl", project / "entry/src/main/ets/entryability/EntryAbility.ets")


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--mode", choices=("visible", "runtime"), required=True)
    p.add_argument("--migration", type=Path)
    a = p.parse_args()
    project = a.project.resolve()
    if shutil.disk_usage(project).free < 8 * 1024**3:
        print("refusing disk-heavy ArkTS build below 8 GiB free")
        return 75
    if a.mode == "visible":
        return hvigor(project)
    if a.migration is None:
        p.error("--migration is required for runtime builds")
    with tempfile.TemporaryDirectory(prefix="ltb-arkts-runtime-") as tmp:
        copy = Path(tmp) / "project"
        shutil.copytree(project, copy, ignore=IGNORED)
        inject(copy, a.migration.resolve())
        code = hvigor(copy)
        if code != 0:
            return code
        haps = sorted((copy / "entry/build").rglob("*.hap"))
        if not haps:
            print("runtime build produced no HAP")
            return 1
        out = project / "entry/build/ltb-runtime"
        out.mkdir(parents=True, exist_ok=True)
        shutil.copy2(haps[-1], out / "ltb-runtime.hap")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
