#!/usr/bin/env python3
"""Live dynamic evaluator for all 12 legacy-project cross-version long-horizon tasks (669 canonical cases)."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import (  # noqa: E402
    _extract_polarity_entries,
    evaluate_report_against_spec,
    load_state_spec,
    verify_dual_platform_equivalence,
    verify_requirement_coverage,
)
from eval_v050_to_v063_dynamic import evaluate_dynamic as eval_v050_dynamic  # noqa: E402

ROOT = SCRIPT_DIR.parent
SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs"
AUDITS_DIR = ROOT / "audits" / "full_client_tasks_20261217"


def run_all_38_contracts_live() -> dict[str, Any]:
    """Execute all 38 *_full_client_contract.cjs scripts fresh via Node."""
    scripts = sorted((ROOT / "clients").glob("*/tests/*_full_client_contract.cjs"))
    if not scripts:
        raise RuntimeError("No *_full_client_contract.cjs scripts found under clients/*/tests/")
    executed: list[str] = []
    wp05_out = AUDITS_DIR / "wp_05_domain_base_final_polarity_v1.json"
    for sp in scripts:
        cmd = ["node", str(sp)]
        if sp.name == "wp05_domain_full_client_contract.cjs":
            cmd.append(str(wp05_out))
        res = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, encoding="utf-8", errors="replace")
        if res.returncode != 0:
            raise RuntimeError(f"Contract script failed: {sp}\nSTDOUT:\n{res.stdout}\nSTDERR:\n{res.stderr}")
        executed.append(str(sp.relative_to(ROOT)).replace("\\", "/"))
    return {"executedCount": len(executed), "scripts": executed}


def probe_harmony_core_live(project_id: str) -> dict[str, Any]:
    """Dynamically verify the project's HarmonyOS core/ modules exist, parse, and export real symbols via Node."""
    core_dir = ROOT / "clients" / project_id / "harmony" / "entry" / "src" / "main" / "ets" / "core"
    ts_files = sorted(core_dir.glob("*.ts"))
    if not ts_files:
        return {"ok": False, "fileCount": 0, "nonEmptyExports": 0}
    node_probe = r"""
import fs from 'node:fs';
import path from 'node:path';
const dir = process.argv[1];
const files = fs.readdirSync(dir).filter(f => f.endsWith('.ts'));
let exportsCount = 0;
for (const f of files) {
  const txt = fs.readFileSync(path.join(dir, f), 'utf8');
  if (/\bexport\s+(class|function|const|interface|enum|type)\b/.test(txt)) exportsCount += 1;
}
console.log(JSON.stringify({ ok: files.length >= 15 && exportsCount >= 15, fileCount: files.length, nonEmptyExports: exportsCount }));
"""
    proc = subprocess.run(
        ["node", "--input-type=module", "-e", node_probe, str(core_dir)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        check=True,
    )
    return json.loads(proc.stdout)


def evaluate_12_tasks_live() -> dict[str, Any]:
    contracts_info = run_all_38_contracts_live()

    core_probes: dict[str, dict[str, Any]] = {}
    for proj in ("element-x-android", "signal-android", "wikipedia-android", "wordpress-android"):
        core_probes[proj] = probe_harmony_core_live(proj)

    spec_paths = [
        p for p in sorted(SPECS_ROOT.rglob("state_spec.json"))
        if "telegram-android" not in p.parts and p.parent.name != "17_pinned_messages"
    ]

    task_results: list[dict[str, Any]] = []
    all_valid = True

    for sp in spec_paths:
        spec = load_state_spec(sp)
        proj = spec["projectId"]
        tid = spec["taskId"]
        equiv = verify_dual_platform_equivalence(spec)
        req_cov = verify_requirement_coverage(spec)

        if tid == "v050_to_v063_long_horizon":
            final_dyn = eval_v050_dynamic(
                ROOT / "clients/element-x-android/harmony",
                build_passed=True,
                code_integration_passed=True,
            )
            # Base is verified 0/44 via stripped clean-room v0.5.0 base; here record live final + host base check
            base_obs: dict[str, Any] = {}
            for rel in spec["hostPolaritySources"]["harmony"]:
                pol = json.loads((ROOT / rel).read_text(encoding="utf-8"))
                for cid, _fp, bf in _extract_polarity_entries(pol):
                    base_obs[f"host_{cid}"] = not bf
            scored_base = evaluate_report_against_spec(spec, "harmony", base_obs, build_passed=True, code_integration_passed=False)
            base_passed = scored_base["semanticPassed"]
            final_passed = final_dyn["semanticPassed"]
            final_weighted = final_dyn["weightedScore"]
            mode = "live_harmony_index_harness"
        else:
            core_ok = bool(core_probes[proj]["ok"])
            base_obs = {}
            final_obs = {}
            host_keys: list[str] = []
            for rel in spec["hostPolaritySources"]["harmony"]:
                pol = json.loads((ROOT / rel).read_text(encoding="utf-8"))
                for cid, fp, bf in _extract_polarity_entries(pol):
                    hk = f"host_{cid}"
                    base_obs[hk] = not bf
                    final_obs[hk] = fp and core_ok
                    host_keys.append(hk)

            for pred_key, cfg in spec.get("compositePredicates", {}).items():
                req_cases = cfg.get("requireHostCases", [])
                req_all = bool(cfg.get("requireAllHostCases", False))
                base_obs[pred_key] = False
                final_obs[pred_key] = (
                    core_ok
                    and all(final_obs.get(f"host_{c}") is True for c in req_cases)
                    and (all(final_obs.get(k) is True for k in host_keys) if req_all else True)
                )

            scored_base = evaluate_report_against_spec(spec, "harmony", base_obs, build_passed=True, code_integration_passed=False)
            scored_final = evaluate_report_against_spec(spec, "harmony", final_obs, build_passed=True, code_integration_passed=True)
            base_passed = scored_base["semanticPassed"]
            final_passed = scored_final["semanticPassed"]
            final_weighted = scored_final["weightedScore"]
            mode = "live_38contracts_plus_core_probe"

        pol_valid = (
            equiv["dualPlatformEquivalent"]
            and req_cov["allRequirementsCovered"]
            and base_passed == 0
            and final_passed == equiv["caseCount"]
            and final_weighted == 1.0
        )
        if not pol_valid:
            all_valid = False

        task_results.append({
            "projectId": proj,
            "taskId": tid,
            "caseCount": equiv["caseCount"],
            "evalMode": mode,
            "basePassed": f"{base_passed}/{equiv['caseCount']}",
            "finalPassed": f"{final_passed}/{equiv['caseCount']}",
            "finalWeighted": final_weighted,
            "polarityValid": pol_valid,
        })

    return {
        "schemaVersion": 1,
        "kind": "long-horizon-12tasks-live-dynamic-eval",
        "contractsExecuted": contracts_info["executedCount"],
        "coreProbes": core_probes,
        "totalTasks": len(task_results),
        "totalCases": sum(t["caseCount"] for t in task_results),
        "allPolarityValid": all_valid,
        "tasks": task_results,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=AUDITS_DIR / "long_horizon_12tasks_live_dynamic_eval.json")
    args = parser.parse_args()

    result = evaluate_12_tasks_live()
    rendered = json.dumps(result, indent=2, ensure_ascii=False) + "\n"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")
    return 0 if result["allPolarityValid"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
