#!/usr/bin/env python3
from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

HVIGOR = os.environ.get("HVIGORW", "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw")
OHOS_SDK = os.environ.get("OHOS_BASE_SDK_HOME") or os.environ.get("DEVECO_SDK_HOME") or str(Path.home() / "Library/OpenHarmony/Sdk")
JAVA_HOME = os.environ.get("JAVA_HOME") or "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    migration = Path(__file__).resolve().parents[1]
    if shutil.disk_usage(project).free < 8 * 1024 ** 3:
        raise SystemExit("refusing disk-heavy ArkTS build below 8 GiB free")
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    temporary = project / ".benchmark-calibration-build"
    shutil.rmtree(temporary, ignore_errors=True)
    shutil.copytree(project, temporary, ignore=shutil.ignore_patterns(
        "build", ".hvigor", "oh_modules", ".benchmark-calibration-build", ".git", "_benchmark_inputs",
        "build-agent.sh", "opencode.json", "__pycache__",
    ))
    evaluator = temporary / "entry/src/main/ets/evaluator"
    evaluator.mkdir(parents=True, exist_ok=True)
    for source in (migration / "evaluator/arkts").glob("*.ets"):
        if source.name == "EntryAbility.evaluator.ets":
            continue
        shutil.copy2(source, evaluator / source.name)

    cases = {
        case["key"]: {
            "given": case["given"],
            "setup": case.get("setup", []),
            "event": case["event"],
        }
        for case in contract["cases"]
    }
    encoded_cases = json.dumps(json.dumps(cases, separators=(",", ":"), ensure_ascii=False), ensure_ascii=False)
    (evaluator / "CaseData.ets").write_text(
        "export const CASES: Record<string, Object> = JSON.parse(" + encoded_cases + ") as Record<string, Object>;\n"
    )

    ability = temporary / "entry/src/main/ets/entryability/EntryAbility.ets"
    ability_text = ability.read_text()
    if "FeatureRuntimeLaunch" in ability_text:
        raise RuntimeError("candidate collides with hidden FeatureRuntimeLaunch evaluator symbol")
    shutil.copy2(migration / "evaluator/arkts/EntryAbility.evaluator.ets", ability)

    page = temporary / "entry/src/main/ets/pages/Index.ets"
    text = page.read_text()
    for symbol in ("FeatureRuntimeLaunch", "runFeatureRuntimeEntry", "LTB_RUNTIME_CHUNK", "LTB_ACK"):
        if symbol in text:
            raise RuntimeError(f"candidate collides with hidden evaluator symbol: {symbol}")
    page_import = "import { common } from '@kit.AbilityKit';"
    if text.count(page_import) != 1:
        raise RuntimeError("Index AbilityKit import ABI is missing or ambiguous")
    text = text.replace(
        page_import,
        page_import
        + "\nimport { FeatureRuntimeLaunch } from '../evaluator/FeatureRuntimeLaunch';"
        + "\nimport { runFeatureRuntimeEntry } from '../evaluator/FeatureRuntimeEpisode';",
    )
    body = """    const key = FeatureRuntimeLaunch.caseKey;
    if (key.length > 0) {
      const ltbRuntimeContext = getContext(this) as common.UIAbilityContext;
      const ltbRuntimeOwner = this.createRuntimeOwner();
      await runFeatureRuntimeEntry(ltbRuntimeContext, ltbRuntimeOwner);
      return;
    }
"""
    lifecycle = re.compile(r"(\s+async aboutToAppear\(\): Promise<void> \{\s*\n)")
    text, count = lifecycle.subn(lambda match: match.group(1) + body, text, count=1)
    if count != 1:
        raise RuntimeError("Index async aboutToAppear ABI is missing or ambiguous")
    page.write_text(text)

    output_dir = project / "entry/build/default/outputs/default"
    output_dir.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env.setdefault("OHOS_BASE_SDK_HOME", OHOS_SDK)
    env.setdefault("DEVECO_SDK_HOME", OHOS_SDK)
    env.setdefault("JAVA_HOME", JAVA_HOME)
    with open("/tmp/long-term-benchmark-arkts-device.lock", "a+") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            command = [HVIGOR, "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"]
            run = subprocess.run(command, cwd=temporary, env=env)
            if run.returncode:
                return run.returncode
            haps = sorted((temporary / "entry/build").rglob("*.hap"))
            if not haps:
                raise RuntimeError("no HAP produced")
            destination = output_dir / haps[-1].name
            shutil.copy2(haps[-1], destination)
            raw = destination.read_bytes()
            receipt = {
                "schemaVersion": 1,
                "passed": True,
                "command": command,
                "artifacts": [{
                    "path": str(destination.relative_to(project)),
                    "sha256": hashlib.sha256(raw).hexdigest(),
                    "bytes": len(raw),
                }],
            }
            (project / ".benchmark-build-receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
        finally:
            shutil.rmtree(temporary, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
