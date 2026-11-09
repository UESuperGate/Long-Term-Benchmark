#!/usr/bin/env python3
"""Inject evaluator-owned runtime wiring after an agent has finished generating code.

The clean-room candidate never contains these files while OpenCode is running.  This
script accepts an arbitrary candidate directory, restores only evaluator/test wiring,
and records exactly what it injected for the later bundle audit.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from pathlib import Path


FORBIDDEN_ORACLE_NAMES = {
    "transitions.json",
    "transitions.draft.json",
    "observer_rules.json",
    "evidence.json",
}


def record(root: Path, path: Path) -> dict[str, object]:
    raw = path.read_bytes()
    return {
        "path": str(path.relative_to(root)),
        "bytes": len(raw),
        "sha256": hashlib.sha256(raw).hexdigest(),
    }


def audit_clean_candidate(project: Path) -> None:
    for path in project.rglob("*"):
        if not path.is_file() or any(part in {".git", "build", ".gradle", ".hvigor"} for part in path.parts):
            continue
        if path.name in FORBIDDEN_ORACLE_NAMES:
            raise RuntimeError(f"candidate contains evaluator-owned oracle material: {path}")
        if any(part.lower() in {"evaluator", ".benchmark-evaluator"} for part in path.parts):
            raise RuntimeError(f"candidate contains evaluator-like source before hidden injection: {path}")


def copy_tree(source: Path, target: Path) -> None:
    if not source.is_dir():
        raise RuntimeError(f"hidden evaluator source is missing: {source}")
    shutil.copytree(
        source,
        target,
        dirs_exist_ok=True,
        ignore=shutil.ignore_patterns("build", ".gradle", ".hvigor", "__pycache__"),
    )


def project_id(migration: Path) -> str:
    # .../benchmark_projects/<project>/migrations/<task>
    return migration.parents[1].name


def base_project(migration: Path) -> Path:
    execution = json.loads((migration / "execution.json").read_text(encoding="utf-8"))
    relative = execution["android"]["baseProject"]
    return (migration / relative).resolve()


def prepare_android(project: Path, migration: Path, owner: str) -> list[Path]:
    injected: list[Path] = []
    if owner == "signal-android":
        target = project / "evaluator"
        copy_tree(migration / "android/evaluator", target)
        build = project / "app/build.gradle"
        text = build.read_text(encoding="utf-8")
        old = "../../evaluator/androidTest/java"
        if old not in text:
            raise RuntimeError("Signal candidate build lacks the public androidTest source-set anchor")
        build.write_text(text.replace(old, "../evaluator/androidTest/java", 1), encoding="utf-8")
        injected.extend(path for path in target.rglob("*") if path.is_file())
        injected.append(build)
    elif owner == "wordpress-android":
        source = migration / "android/evaluator/src/androidTest"
        target = project / ".benchmark-evaluator/androidTest"
        copy_tree(source, target)
        build = project / "build.gradle.kts"
        text = build.read_text(encoding="utf-8")
        old = 'java.srcDirs("../evaluator/src/androidTest/java")'
        if old not in text:
            raise RuntimeError("WordPress candidate build lacks the public androidTest source-set anchor")
        build.write_text(
            text.replace(old, 'java.srcDirs(".benchmark-evaluator/androidTest/java")', 1),
            encoding="utf-8",
        )
        injected.extend(path for path in target.rglob("*") if path.is_file())
        injected.append(build)
    elif owner == "wikipedia-android":
        source = migration / "android/shared/native_test/kotlin"
        target = project / ".benchmark-evaluator/androidTest"
        copy_tree(source, target)
        build = project / "app/build.gradle.kts"
        text = build.read_text(encoding="utf-8")
        old = "../../../shared/native_test/kotlin"
        if old not in text:
            raise RuntimeError("Wikipedia candidate build lacks the public androidTest source-set anchor")
        build.write_text(text.replace(old, "../.benchmark-evaluator/androidTest", 1), encoding="utf-8")
        injected.extend(path for path in target.rglob("*") if path.is_file())
        injected.append(build)
    else:
        raise RuntimeError(f"unsupported deep-mining project: {owner}")
    return injected


def prepare_arkts(project: Path, migration: Path, owner: str) -> list[Path]:
    if owner in {"signal-android", "wikipedia-android"}:
        # Their semantic/build runners create a temporary evaluator-owned build and do
        # not mutate the candidate source tree.
        return []
    if owner != "wordpress-android":
        raise RuntimeError(f"unsupported deep-mining project: {owner}")
    source = migration / "arkts/base/entry/src/main/ets/evaluator"
    target = project / "entry/src/main/ets/evaluator"
    copy_tree(source, target)
    source_ability = migration / "arkts/base/entry/src/main/ets/entryability/EntryAbility.ets"
    target_ability = project / "entry/src/main/ets/entryability/EntryAbility.ets"
    shutil.copy2(source_ability, target_ability)
    return [*(path for path in target.rglob("*") if path.is_file()), target_ability]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--platform", choices=("android", "arkts"), required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--migration", type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    migration = args.migration.resolve()
    if project in {
        (migration / "android/base").resolve(),
        (migration / "android/final").resolve(),
        (migration / "android/native/base").resolve(),
        (migration / "android/native/final").resolve(),
        (migration / "arkts/base").resolve(),
        (migration / "arkts/final").resolve(),
    }:
        raise RuntimeError("refusing to inject a hidden evaluator into a calibration root")
    audit_clean_candidate(project)
    hidden = project / ".benchmark-evaluator"
    if hidden.exists():
        shutil.rmtree(hidden)
    injected = (
        prepare_android(project, migration, project_id(migration))
        if args.platform == "android"
        else prepare_arkts(project, migration, project_id(migration))
    )
    hidden.mkdir(parents=True, exist_ok=True)
    receipt = {
        "schemaVersion": 1,
        "projectId": project_id(migration),
        "taskId": migration.name,
        "platform": args.platform,
        "classification": "evaluator_owned_hidden_runtime_wiring",
        "injectedAfterGeneration": True,
        "productionLogicInjected": False,
        "files": [record(project, path) for path in sorted(set(injected))],
    }
    (hidden / "PREPARED.json").write_text(
        json.dumps(receipt, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
