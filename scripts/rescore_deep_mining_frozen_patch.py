#!/usr/bin/env python3
"""Re-evaluate an archived clean-room patch after evaluator infrastructure failure."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RUNNER_PATH = ROOT / "scripts/run_multi_project_eval.py"
SPEC = importlib.util.spec_from_file_location("multi_project_runner", RUNNER_PATH)
if SPEC is None or SPEC.loader is None:
    raise RuntimeError("cannot load evaluator runner")
RUNNER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(RUNNER)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--project", required=True)
    parser.add_argument("--task", required=True)
    parser.add_argument("--platform", choices=("android", "arkts"), required=True)
    parser.add_argument("--timeout", type=int, default=3600)
    args = parser.parse_args()

    project_dir, _ = RUNNER.project_entry(args.project)
    migration = project_dir / "migrations" / args.task
    execution = RUNNER.load(migration / "execution.json")
    config = execution[args.platform]
    out = ROOT / "eval_runs" / args.run_id / args.project / args.task
    patch = out / f"{args.platform}-agent.patch"
    generated_path = out / f"{args.platform}-agent-generated-files.json"
    if not patch.is_file() or not generated_path.is_file():
        raise FileNotFoundError("archived patch or generated-file inventory is missing")
    generated = RUNNER.load(generated_path)["generatedProductionFiles"]
    base = (migration / config["baseProject"]).resolve()
    candidate_root = ROOT.parent / f"{ROOT.name}-frozen-rescore" / args.run_id / args.project / args.task
    candidate = candidate_root / args.platform
    RUNNER.copy_candidate(base, candidate)
    RUNNER.sanitize_candidate(candidate, args.platform)
    applied = subprocess.run(
        ["git", "apply", "--binary", "--whitespace=nowarn", str(patch)],
        cwd=candidate,
        text=True,
        capture_output=True,
    )
    if applied.returncode != 0:
        raise RuntimeError(f"cannot reconstruct archived patch: {applied.stderr or applied.stdout}")
    missing = [path for path in generated if not (candidate / path).is_file()]
    if missing:
        raise RuntimeError(f"reconstructed candidate is missing generated production files: {missing}")
    # Audit the frozen model patch before hidden evaluator preparation mutates
    # production entry points.  Otherwise evaluator-owned SemanticProbe wiring
    # is incorrectly attributed to the model's code generation.
    generation_audit = RUNNER.audit_generated_production(candidate, generated)

    values = {
        "project": candidate,
        "candidate": candidate,
        "role": "agent",
        "output": out / f"{args.platform}-agent.json",
        "migration": migration,
    }
    visible_build = RUNNER.expand(config.get("agentVisibleBuildCommand", config["buildCommand"]), values)
    compile_log = out / f"{args.platform}-agent-frozen-rescore-production-build.log"
    compile_exit = RUNNER.run_logged(
        visible_build, candidate, compile_log, args.timeout, config.get("environment")
    )
    RUNNER.cleanup_builds(candidate, out / f"{args.platform}-agent-frozen-rescore-pre-eval-artifacts.json")
    if compile_exit != 0:
        raise RuntimeError("frozen candidate no longer passes its standalone production build")

    prepare_exit = None
    if config.get("agentPrepareCommand"):
        prepare_exit = RUNNER.run_logged(
            RUNNER.expand(config["agentPrepareCommand"], values),
            migration,
            out / f"{args.platform}-agent-frozen-rescore-prepare.log",
            args.timeout,
            config.get("environment"),
        )
        if prepare_exit != 0:
            raise RuntimeError("hidden evaluator preparation failed")

    rescore_out = out / ".frozen-rescore"
    rescore_out.mkdir(parents=True, exist_ok=True)
    agent_config = dict(config)
    agent_config["buildCommand"] = config.get("agentBuildCommand", config["buildCommand"])
    agent_config["semanticCommand"] = config.get("agentSemanticCommand", config["semanticCommand"])
    result = RUNNER.execute_role(
        migration,
        args.task,
        args.platform,
        "agent",
        candidate,
        agent_config,
        rescore_out,
        args.timeout,
        generated,
    )
    report_path = rescore_out / f"{args.platform}-agent.json"
    if not report_path.is_file():
        raise RuntimeError(f"frozen-patch semantic report missing: {result}")
    report = RUNNER.load(report_path)
    report["codeGeneration"] = {
        "passed": generation_audit["passed"],
        "changedProductionFiles": generated,
        "auditIssues": generation_audit["issues"],
    }
    report["compile"] = {"passed": True, "command": " ".join(visible_build)}
    report["frozenPatchRescore"] = {
        "reason": "evaluator runner nested-lock defect; model generation was not rerun",
        "patch": patch.name,
        "patchSha256": sha256(patch),
        "rescoredAt": datetime.now(timezone.utc).isoformat(),
        "prepareExit": prepare_exit,
        "runtimeBuildExit": result.get("buildExit"),
        "semanticExit": result.get("semanticExit"),
    }
    validation = RUNNER.validate_report(
        report_path,
        args.task,
        args.platform,
        "agent",
        RUNNER.load(migration / "canonical/transitions.json"),
    )
    # validate_report above read the pre-augmentation report.  Persist and
    # validate once more so the landed artifact is exactly what was checked.
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    validation = RUNNER.validate_report(
        report_path,
        args.task,
        args.platform,
        "agent",
        RUNNER.load(migration / "canonical/transitions.json"),
    )
    if not validation["valid"]:
        raise RuntimeError(f"rescored report failed validation: {validation['errors']}")
    shutil.copy2(report_path, out / f"{args.platform}-agent.json")
    for source in rescore_out.glob(f"{args.platform}-agent-*"):
        if source.is_file() and source.name != f"{args.platform}-agent.json":
            shutil.copy2(source, out / source.name.replace("-agent-", "-agent-frozen-rescore-", 1))
    audit = {
        "schemaVersion": 1,
        "taskId": args.task,
        "platform": args.platform,
        "runId": args.run_id,
        "generationRerun": False,
        "patch": {"path": patch.name, "bytes": patch.stat().st_size, "sha256": sha256(patch)},
        "compileExit": compile_exit,
        "prepareExit": prepare_exit,
        "runtimeBuildExit": result.get("buildExit"),
        "semanticExit": result.get("semanticExit"),
        "validation": {"valid": validation["valid"], "errors": validation["errors"]},
    }
    (out / f"{args.platform}-agent-frozen-rescore-audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    RUNNER.remove_candidate(candidate, candidate_root)
    print(json.dumps(audit, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
