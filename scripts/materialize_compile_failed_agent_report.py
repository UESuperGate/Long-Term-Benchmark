#!/usr/bin/env python3
"""Materialize a scored metadata record for an archived compile-failed agent patch."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import shutil
import subprocess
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
    args = parser.parse_args()

    project_dir, _ = RUNNER.project_entry(args.project)
    migration = project_dir / "migrations" / args.task
    config = RUNNER.load(migration / "execution.json")[args.platform]
    out = ROOT / "eval_runs" / args.run_id / args.project / args.task
    patch = out / f"{args.platform}-agent.patch"
    generated_path = out / f"{args.platform}-agent-generated-files.json"
    compile_log = out / f"{args.platform}-agent-production-build.log"
    if not all(path.is_file() for path in (patch, generated_path, compile_log)):
        raise FileNotFoundError("compile-failure evidence is incomplete")
    if "BUILD FAILED" not in compile_log.read_text(encoding="utf-8", errors="replace"):
        raise RuntimeError("refusing to materialize compile failure without a failed-build receipt")

    generated = RUNNER.load(generated_path)["generatedProductionFiles"]
    base = (migration / config["baseProject"]).resolve()
    candidate_root = ROOT.parent / f"{ROOT.name}-compile-failure-audit" / args.run_id / args.project / args.task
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
    generation_audit = RUNNER.audit_generated_production(candidate, generated)
    values = {
        "project": candidate,
        "candidate": candidate,
        "role": "agent",
        "output": out / f"{args.platform}-agent.json",
        "migration": migration,
    }
    visible_build = RUNNER.expand(config.get("agentVisibleBuildCommand", config["buildCommand"]), values)
    contract = RUNNER.load(migration / "canonical/transitions.json")
    report = RUNNER.compile_failed_agent_report(
        args.task,
        args.platform,
        contract,
        generated,
        generation_audit,
        visible_build,
    )
    report["compileFailureEvidence"] = {
        "log": compile_log.name,
        "logSha256": sha256(compile_log),
        "patch": patch.name,
        "patchSha256": sha256(patch),
        "generationRerun": False,
    }
    report_path = out / f"{args.platform}-agent.json"
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    validation = RUNNER.validate_report(report_path, args.task, args.platform, "agent", contract)
    if not validation["valid"]:
        raise RuntimeError(f"materialized report failed validation: {validation['errors']}")
    audit = {
        "schemaVersion": 1,
        "taskId": args.task,
        "platform": args.platform,
        "classification": "candidate_compile_failure",
        "generationRerun": False,
        "codeGenerationAudit": generation_audit,
        "patch": {"path": patch.name, "bytes": patch.stat().st_size, "sha256": sha256(patch)},
        "compileLog": {"path": compile_log.name, "bytes": compile_log.stat().st_size, "sha256": sha256(compile_log)},
        "validation": {"valid": validation["valid"], "errors": validation["errors"]},
    }
    (out / f"{args.platform}-agent-compile-failure-audit.json").write_text(
        json.dumps(audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    shutil.rmtree(candidate_root, ignore_errors=True)
    print(json.dumps(audit, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
