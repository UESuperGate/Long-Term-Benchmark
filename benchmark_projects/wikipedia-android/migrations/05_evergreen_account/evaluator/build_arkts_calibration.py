#!/usr/bin/env python3
from __future__ import annotations

import argparse
import fcntl
import os
import re
import shutil
import subprocess
from pathlib import Path

HVIGOR = os.environ.get("HVIGORW", "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw")
DEFAULT_OHOS_SDK = str(Path.home() / "Library/OpenHarmony/Sdk")
DEFAULT_JAVA_HOME = "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home"


def patch_entry_ability(ability_path: Path) -> None:
    text = ability_path.read_text()
    for symbol in ("EvergreenRuntimeLaunch", "handleEvergreenRuntimeWant"):
        if symbol in text:
            raise RuntimeError(f"candidate collides with hidden {symbol} evaluator symbol")

    import_anchor = "import { window } from '@kit.ArkUI';"
    if text.count(import_anchor) != 1:
        raise RuntimeError("EntryAbility ArkUI import ABI is missing or ambiguous")
    text = text.replace(
        import_anchor,
        import_anchor
        + "\nimport { EvergreenRuntimeLaunch } from '../evaluator/EvergreenRuntimeLaunch';"
        + "\nimport { handleEvergreenRuntimeWant } from '../evaluator/EvergreenRuntimeEpisode';",
    )

    create_re = re.compile(r"(\s+onCreate\(want: Want, launchParam: AbilityConstant\.LaunchParam\): void \{\s*\n)")
    text, count = create_re.subn(r"\1    EvergreenRuntimeLaunch.captureWant(want);\n", text, count=1)
    if count != 1:
        raise RuntimeError("EntryAbility onCreate ABI is missing or ambiguous")

    new_want_re = re.compile(r"(\s+onNewWant\(want: Want,\s*_?launchParam: AbilityConstant\.LaunchParam\): void \{\s*\n)")
    if new_want_re.search(text):
        text, ncount = new_want_re.subn(
            r"\1    EvergreenRuntimeLaunch.captureWant(want);\n    void handleEvergreenRuntimeWant();\n",
            text,
            count=1,
        )
        if ncount != 1:
            raise RuntimeError("EntryAbility onNewWant ABI is ambiguous")
    else:
        stage_re = re.compile(r"(\n\s+onWindowStageCreate\(windowStage: window\.WindowStage\): void \{)")
        text, scount = stage_re.subn(
            "\n  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {\n"
            "    EvergreenRuntimeLaunch.captureWant(want);\n"
            "    void handleEvergreenRuntimeWant();\n"
            "  }\n"
            r"\1",
            text,
            count=1,
        )
        if scount != 1:
            raise RuntimeError("EntryAbility onWindowStageCreate ABI is missing or ambiguous")

    ability_path.write_text(text)


def patch_index_page(page_path: Path) -> None:
    text = page_path.read_text()
    for symbol in (
        "EvergreenRuntimeLaunch",
        "prepareEvergreenEpisode",
        "runEvergreenRuntimeEntry",
        "handleEvergreenRuntimeWant",
        "LTB_EVERGREEN_CHUNK",
        "LTB_RUNTIME_CHUNK",
        "LTB_ACK",
    ):
        if symbol in text:
            raise RuntimeError(f"candidate collides with hidden evaluator symbol: {symbol}")

    page_import = "import { common } from '@kit.AbilityKit';"
    if text.count(page_import) != 1:
        raise RuntimeError("Index AbilityKit import ABI is missing or ambiguous")
    text = text.replace(
        page_import,
        page_import
        + "\nimport { EvergreenRuntimeLaunch } from '../evaluator/EvergreenRuntimeLaunch';"
        + "\nimport { runEvergreenRuntimeEntry } from '../evaluator/EvergreenRuntimeEpisode';",
    )

    body = (
        "    if (EvergreenRuntimeLaunch.caseKey.length > 0) {\n"
        "      const ltbRuntimeContext = getContext(this) as common.UIAbilityContext;\n"
        "      const ltbRuntimeOwner = this.createRuntimeOwner();\n"
        "      await runEvergreenRuntimeEntry(ltbRuntimeContext, ltbRuntimeOwner);\n"
        "      return;\n"
        "    }\n"
    )
    lifecycle = re.compile(r"(\s+async aboutToAppear\(\): Promise<void> \{\s*\n)")
    text, count = lifecycle.subn(lambda match: match.group(1) + body, text, count=1)
    if count != 1:
        raise RuntimeError("Index async aboutToAppear ABI is missing or ambiguous")
    page_path.write_text(text)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    migration = Path(__file__).resolve().parents[1]
    if shutil.disk_usage(project).free < 8 * 1024 ** 3:
        raise SystemExit("refusing disk-heavy ArkTS build below 8 GiB free")
    temporary = project / ".benchmark-calibration-build"
    shutil.rmtree(temporary, ignore_errors=True)
    shutil.copytree(project, temporary, ignore=shutil.ignore_patterns(
        "build", ".hvigor", ".benchmark-calibration-build", ".git", "_benchmark_inputs",
        "build-agent.sh", "opencode.json", "__pycache__",
    ))
    evaluator = temporary / "entry/src/main/ets/evaluator"
    evaluator.mkdir(parents=True)
    for source in (migration / "evaluator/arkts").glob("*.ets"):
        shutil.copy2(source, evaluator / source.name)

    patch_entry_ability(temporary / "entry/src/main/ets/entryability/EntryAbility.ets")
    patch_index_page(temporary / "entry/src/main/ets/pages/Index.ets")

    output_dir = project / "entry/build/default/outputs/default"
    output_dir.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env.setdefault("OHOS_BASE_SDK_HOME", DEFAULT_OHOS_SDK)
    env.setdefault("DEVECO_SDK_HOME", DEFAULT_OHOS_SDK)
    if Path(DEFAULT_JAVA_HOME).is_dir():
        env.setdefault("JAVA_HOME", DEFAULT_JAVA_HOME)

    with open("/tmp/long-term-benchmark-arkts-full-build.lock", "a+") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            run = subprocess.run(
                [HVIGOR, "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"],
                cwd=temporary,
                env=env,
            )
            if run.returncode:
                return run.returncode
            haps = sorted((temporary / "entry/build").rglob("*.hap"))
            if not haps:
                raise RuntimeError("no HAP produced")
            shutil.copy2(haps[-1], output_dir / haps[-1].name)
        finally:
            shutil.rmtree(temporary, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
