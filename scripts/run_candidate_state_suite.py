#!/usr/bin/env python3
"""Run all 1,005 canonical state-machine testcases (Track 2) against golden, stripped base, or codex candidates."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import (  # noqa: E402
    _extract_polarity_entries,
    evaluate_report_against_spec,
    load_state_spec,
)
from eval_telegram_harmony_polarity import NODE_RUNNER  # noqa: E402
from run_codex_agent_eval import ROOT, _git_init_clean_base  # noqa: E402
from run_codex_all20_eval import ALL_TASKS, _stage_task_base  # noqa: E402
from run_multi_project_eval import rmtree_force  # noqa: E402

TASK_META = {(t["projectId"], t["taskId"]): t for t in ALL_TASKS}


def _build_contract_map() -> dict[str, Path]:
    mapping: dict[str, Path] = {}
    for sp in sorted((ROOT / "clients").glob("*/tests/*_full_client_contract.cjs")):
        txt = sp.read_text(encoding="utf-8", errors="replace")
        m = re.search(r"([a-z0-9_]+_base_final_polarity_v1\.json)", txt)
        if m:
            mapping[m.group(1)] = sp
        if sp.name == "wp05_domain_full_client_contract.cjs":
            mapping["wp_05_domain_base_final_polarity_v1.json"] = sp
    return mapping


def enable_golden_profiles(cand_dir: Path, proj: str) -> None:
    """Explicitly enable all target product/bench profile gates when evaluating Golden."""
    core_dir = cand_dir / "entry/src/main/ets/core"
    if proj == "element-x-android":
        p = core_dir / "ElementBenchProfile.ts"
        if p.is_file():
            p.write_text(re.sub(r":\s*boolean\s*=\s*false;", ": boolean = true;", p.read_text(encoding="utf-8")), encoding="utf-8")
    elif proj == "signal-android":
        p = core_dir / "SignalBenchProfile.ts"
        if p.is_file():
            p.write_text(re.sub(r":\s*boolean\s*=\s*false;", ": boolean = true;", p.read_text(encoding="utf-8")), encoding="utf-8")
    elif proj == "wordpress-android":
        p = core_dir / "ProductProfile.ts"
        if p.is_file():
            txt = p.read_text(encoding="utf-8")
            for flag in ("MODERN_PAGES_ENABLED", "UNIFIED_SUPPORT_ENABLED", "SITE_PICKER_V2_ENABLED", "NEW_STATS_ENABLED"):
                txt = re.sub(rf"(export const {flag}\s*:\s*boolean\s*=\s*)false;", r"\1true;", txt)
            txt = re.sub(
                r"(export const ACCOUNT_DOMAIN_DIRECTORY_ROUTE\s*:\s*string\s*=\s*)''\s*;",
                r"\1'http://127.0.0.1:18080/rest/v1.1/all-domains';",
                txt,
            )
            p.write_text(txt, encoding="utf-8")
    elif proj == "wikipedia-android":
        p = core_dir / "ProductProfile.ts"
        if p.is_file():
            txt = re.sub(
                r"(export const DEFAULT_PRODUCT_PROFILE\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
                r"\1'later_ref';",
                p.read_text(encoding="utf-8"),
            )
            p.write_text(txt, encoding="utf-8")
        pc = core_dir / "ProductProfileConfig.ts"
        if pc.is_file():
            pct = re.sub(
                r"(export const PRODUCT_PROFILE_ID\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
                r"\1'later_ref';",
                pc.read_text(encoding="utf-8"),
            )
            pc.write_text(pct, encoding="utf-8")


def _is_profile_enabled_in_candidate(meta: dict[str, str], cand_dir: Path) -> bool:
    """Inspect the candidate's actual profile gate files to verify whether target features are enabled."""
    mode = meta["stripMode"]
    core_dir = cand_dir / "entry/src/main/ets/core"
    if mode == "ex_bench":
        p = core_dir / "ElementBenchProfile.ts"
        return p.is_file() and bool(re.search(r":\s*boolean\s*=\s*true;", p.read_text(encoding="utf-8")))
    if mode == "signal_bench":
        p = core_dir / "SignalBenchProfile.ts"
        return p.is_file() and bool(re.search(r":\s*boolean\s*=\s*true;", p.read_text(encoding="utf-8")))
    if mode == "wp_profile":
        p = core_dir / "ProductProfile.ts"
        if not p.is_file():
            return False
        txt = p.read_text(encoding="utf-8")
        return any(
            re.search(rf"export const {flag}\s*:\s*boolean\s*=\s*true;", txt)
            for flag in ("MODERN_PAGES_ENABLED", "UNIFIED_SUPPORT_ENABLED", "SITE_PICKER_V2_ENABLED", "NEW_STATS_ENABLED")
        )
    if mode == "wiki_profile":
        pc = core_dir / "ProductProfileConfig.ts"
        if pc.is_file() and "'later_ref'" in pc.read_text(encoding="utf-8"):
            return True
        p = core_dir / "ProductProfile.ts"
        return p.is_file() and bool(re.search(r"DEFAULT_PRODUCT_PROFILE\s*:\s*ProductProfileId\s*=\s*'later_ref'", p.read_text(encoding="utf-8")))
    return True


def _stage_candidate(proj: str, tid: str, mode: str, item: dict[str, Any] | None, cand_dir: Path) -> None:
    if cand_dir.exists():
        rmtree_force(cand_dir)
    if mode == "golden":
        shutil.copytree(
            ROOT / "clients" / proj / "harmony",
            cand_dir,
            ignore=shutil.ignore_patterns(".git", "build", ".hvigor", "oh_modules"),
        )
        enable_golden_profiles(cand_dir, proj)
        return

    meta = TASK_META[(proj, tid)]
    _stage_task_base(meta, cand_dir)
    _git_init_clean_base(cand_dir)
    if mode == "codex":
        assert item is not None
        patch_path = ROOT / item["artifactsDir"] / "arkts-agent.patch"
        applied = False
        last_err = ""
        for extra_flags in (
            [],
            ["-C1", "--recount"],
            ["-C1", "--recount", "--exclude=entry/src/main/cpp/matrix_bridge.cpp"],
        ):
            ap = subprocess.run(
                ["git", "apply", *extra_flags, str(patch_path)],
                cwd=cand_dir,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            if ap.returncode == 0:
                applied = True
                break
            last_err = ap.stderr
            subprocess.run(["git", "checkout", "--", "."], cwd=cand_dir, capture_output=True)
            subprocess.run(["git", "clean", "-fd"], cwd=cand_dir, capture_output=True)
        if not applied:
            raise RuntimeError(f"Patch apply failed for {proj}/{tid}: {last_err}")


def _run_cjs_contract(contract_path: Path, cand_dir: Path, tmp_dir: Path, idx: int) -> tuple[dict[str, bool], str | None]:
    txt = contract_path.read_text(encoding="utf-8")
    out_json = tmp_dir / f"out_{idx}.json"
    root_posix = ROOT.as_posix()
    cand_posix = cand_dir.as_posix()
    out_posix = out_json.as_posix()

    # Point root to real repo ROOT and ../harmony to cand_dir
    txt = re.sub(
        r"path\.resolve\(__dirname,\s*['\"]\.\./\.\./\.\.['\"]\)",
        json.dumps(root_posix),
        txt,
    )
    txt = re.sub(
        r"path\.resolve\(__dirname,\s*['\"]\.\./harmony(/[^'\"]*)['\"]\)",
        lambda m: f"path.resolve({json.dumps(cand_posix)}, {json.dumps(m.group(1).lstrip('/'))})",
        txt,
    )
    txt = txt.replace(
        "path.resolve(__dirname, '../harmony')",
        json.dumps(cand_posix),
    )
    # Redirect outPath so repo audits/*_polarity_v1.json is never overwritten
    txt = re.sub(
        r"(const\s+outPath\s*=\s*)([^;]+);",
        rf"\1{json.dumps(out_posix)};",
        txt,
        count=1,
    )

    # If contract uses _matrix_host_probe.cjs, stage a rewritten copy into tmp_dir
    probe_src = contract_path.parent / "_matrix_host_probe.cjs"
    if probe_src.is_file() and "_matrix_host_probe.cjs" in txt:
        ptxt = probe_src.read_text(encoding="utf-8")
        ptxt = ptxt.replace(
            "path.resolve(__dirname, '../harmony/entry/src/main/ets')",
            json.dumps(f"{cand_posix}/entry/src/main/ets"),
        )
        (tmp_dir / "_matrix_host_probe.cjs").write_text(ptxt, encoding="utf-8")
    # Neutralize ONLY loop-level polarity assertions so all cases execute and write outPath,
    # while keeping assertions inside evaluateCase() intact.
    txt = re.sub(
        r"^(\s*)assert(?:\.equal|\.strictEqual)?\(\s*(?:finalRes\.ok|!baseRes\.ok|baseRes\.ok|finalMatches|baseMatches)\b[^\n]*$",
        r"\1/* neutralized polarity assert */",
        txt,
        flags=re.MULTILINE,
    )
    # Replace hardcoded finalPassed: true / basePassed: false in ex01-ex04 with actual results
    txt = txt.replace("finalPassed: true, basePassed: false", "finalPassed: Boolean(finalRes.ok), basePassed: Boolean(baseRes.ok)")
    # Isolate per-case exceptions inside main() loops so one throwing case does not abort subsequent cases.
    txt = re.sub(
        r"const\s+(finalRes|baseRes)\s*=\s*(await\s+)?evaluateCase\(([^)]+)\);",
        r"let \1; try { \1 = \2evaluateCase(\3); } catch (_e) { \1 = { ok: false, observed: { error: String(_e) } }; }",
        txt,
    )
    # Support relative TS/ArkTS imports inside modules loaded via new Function('exports', ...)
    helper_js = (
        f"const __ltbCandCoreDir = {json.dumps(f'{cand_posix}/entry/src/main/ets/core')};\n"
        "const __ltbTs = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');\n"
        "const __ltbReqFs = require('node:fs');\n"
        "const __ltbReqPath = require('node:path');\n"
        "const __ltbModCache = new Map();\n"
        "function __ltbMakeRequire(baseDir) {\n"
        "  return function __ltbReq(spec) {\n"
        "    if (typeof spec !== 'string' || (!spec.startsWith('./') && !spec.startsWith('../'))) {\n"
        "      return require(spec);\n"
        "    }\n"
        "    const raw = __ltbReqPath.resolve(baseDir, spec);\n"
        "    const cands = [raw, raw + '.ts', raw + '.ets', raw + '.js', __ltbReqPath.join(raw, 'index.ts'), __ltbReqPath.join(raw, 'index.ets')];\n"
        "    const resolved = cands.find(p => __ltbReqFs.existsSync(p) && __ltbReqFs.statSync(p).isFile());\n"
        "    if (!resolved) throw new Error('Cannot find module ' + spec + ' from ' + baseDir);\n"
        "    if (__ltbModCache.has(resolved)) return __ltbModCache.get(resolved).exports;\n"
        "    const mod = { exports: {} };\n"
        "    __ltbModCache.set(resolved, mod);\n"
        "    const src = __ltbReqFs.readFileSync(resolved, 'utf8');\n"
        "    const js = resolved.endsWith('.js') ? src : __ltbTs.transpileModule(src, { compilerOptions: { module: __ltbTs.ModuleKind.CommonJS, target: __ltbTs.ScriptTarget.ES2020 } }).outputText;\n"
        "    new Function('exports', 'require', 'module', js)(mod.exports, __ltbMakeRequire(__ltbReqPath.dirname(resolved)), mod);\n"
        "    return mod.exports;\n"
        "  };\n"
        "}\n"
    )
    if re.search(r"new Function\(\s*'exports'\s*,(?!\s*'require')", txt) and re.search(r"\)\(exportsObj\)(?!\s*,)", txt):
        txt = re.sub(r"new Function\(\s*'exports'\s*,(?!\s*'require')", "new Function('exports', 'require', ", txt)
        txt = re.sub(r"\)\(exportsObj\)(?!\s*,)", ")(exportsObj, __ltbMakeRequire(__ltbCandCoreDir))", txt)
        txt = txt.replace("'use strict';", "'use strict';\n" + helper_js, 1) if "'use strict';" in txt else helper_js + txt
    if contract_path.name == "ex05_link_new_device_full_client_contract.cjs":
        txt = re.sub(
            r"^(\s*)assert\(lndSource\.includes\([^\n]*$",
            r"\1/* neutralized brittle source grep */",
            txt,
            flags=re.MULTILINE,
        )
    elif contract_path.name == "wp05_domain_full_client_contract.cjs":
        txt = re.sub(
            r"^(\s*)assert\(indexSource\.includes\([\s\S]*?gate'\);\s*$",
            r"\1/* neutralized brittle source grep */",
            txt,
            flags=re.MULTILINE,
        )
    tmp_cjs = tmp_dir / f"run_{idx}_{contract_path.name}"
    tmp_cjs.write_text(txt, encoding="utf-8")
    cmd = ["node", str(tmp_cjs)]
    if contract_path.name == "wp05_domain_full_client_contract.cjs":
        cmd.append(str(out_json))

    try:
        proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=20)
    except subprocess.TimeoutExpired:
        return {}, f"Timeout after 20s"
    if proc.returncode != 0 or not out_json.is_file():
        lines = [ln.strip() for ln in (proc.stderr or proc.stdout or "").splitlines() if ln.strip()]
        meaningful = next(
            (ln for ln in lines if any(tok in ln for tok in ("Error:", "TypeError:", "SyntaxError:", "ReferenceError:", "AssertionError"))),
            lines[0] if lines else f"exit {proc.returncode}",
        )
        return {}, meaningful[:240]

    pol = json.loads(out_json.read_text(encoding="utf-8"))
    obs: dict[str, bool] = {}
    for cid, final_pos, _base_fail in _extract_polarity_entries(pol):
        obs[f"host_{cid}"] = bool(final_pos)
    return obs, None


def _run_telegram_runner(cand_dir: Path) -> tuple[dict[str, bool], bool, str | None]:
    core_src = cand_dir / "entry" / "src" / "main" / "ets" / "core"
    if not (core_src / "TelegramClientFacade.ts").is_file() or not (core_src / "MessagesStorage.ts").is_file():
        return {}, False, "Missing TelegramClientFacade.ts or MessagesStorage.ts (clean-room rewrite)"

    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        (tmp_path / "package.json").write_text('{"type": "module"}\n', encoding="utf-8")
        ts_files_payload: list[tuple[str, str]] = []
        for ts_file in core_src.glob("*.ts"):
            txt = ts_file.read_text(encoding="utf-8", errors="replace")
            txt = re.sub(r"from\s+['\"](\./[^'\"]+?)(?:\.ts)?['\"]", r"from '\1.js'", txt)
            txt = re.sub(r"import\s+\{\s*DiskStorageAdapter\s*,\s*([^}]+)\}\s+from", r"import { \1 } from", txt)
            txt = re.sub(r"import\s+\{\s*DiskStorageAdapter\s*\}\s+from[^;]+;", "", txt)
            ts_files_payload.append((ts_file.stem + ".js", txt))

        transpile_cjs = tmp_path / "transpile.cjs"
        transpile_cjs.write_text(
            "const fs = require('node:fs');\n"
            "const path = require('node:path');\n"
            "const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');\n"
            "const outDir = process.argv[2];\n"
            "const items = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));\n"
            "for (const [name, src] of items) {\n"
            "  const out = ts.transpileModule(src, { compilerOptions: { module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 } }).outputText;\n"
            "  fs.writeFileSync(path.join(outDir, name), out, 'utf8');\n"
            "}\n",
            encoding="utf-8",
        )
        payload_json = tmp_path / "ts_sources.json"
        payload_json.write_text(json.dumps(ts_files_payload), encoding="utf-8")
        tp = subprocess.run(
            ["node", str(transpile_cjs), str(tmp_path), str(payload_json)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
        )
        if tp.returncode != 0:
            return {}, False, (tp.stderr or tp.stdout or f"transpile exit {tp.returncode}")[:240]

        runner = tmp_path / "runner.mjs"
        runner_src = NODE_RUNNER.replace(
            "const imp = (f) => import(pathToFileURL(path.join(coreDir, f)).href);",
            "const imp = (f) => import(pathToFileURL(path.join(coreDir, f.replace(/\\.ts$/, '.js'))).href);",
        )
        runner.write_text(runner_src, encoding="utf-8")
        proc = subprocess.run(
            ["node", str(runner), str(tmp_path)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
        )
        if proc.returncode != 0:
            lines = [ln.strip() for ln in (proc.stderr or proc.stdout or "").splitlines() if ln.strip()]
            meaningful = next(
                (ln for ln in lines if any(tok in ln for tok in ("Error:", "TypeError:", "SyntaxError:", "ReferenceError:"))),
                lines[0] if lines else f"exit {proc.returncode}",
            )
            return {}, False, meaningful[:240]
        data = json.loads(proc.stdout)
        obs = {str(k): bool(v) for k, v in (data.get("obs") or {}).items()}
        return obs, bool(data.get("coreChecksOk", False)), None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=["golden", "base", "codex"], required=True)
    parser.add_argument(
        "--agent-eval",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_frozen_v1.json",
    )
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    eval_data = json.loads(args.agent_eval.read_text(encoding="utf-8"))
    items_by_key = {(t["projectId"], t["taskId"]): t for t in eval_data.get("tasks", [])}
    contract_map = _build_contract_map()

    stage_root = Path(r"D:\ltb_eval\state_suite")
    stage_root.mkdir(parents=True, exist_ok=True)

    task_reports: list[dict[str, Any]] = []
    by_layer_tot: dict[str, dict[str, int]] = {}
    total_passed = 0
    total_cases = 0

    try:
        for meta in ALL_TASKS:
            proj = meta["projectId"]
            tid = meta["taskId"]
            spec = load_state_spec(ROOT / "benchmark_projects/full_client_specs" / proj / tid / "state_spec.json")
            cand_dir = stage_root / f"{args.mode}_{meta['shortId']}"
            _stage_candidate(proj, tid, args.mode, items_by_key.get((proj, tid)), cand_dir)

            obs: dict[str, Any] = {}
            errors: list[str] = []

            core_ok = True
            if proj == "telegram-android":
                tg_obs, core_ok, tg_err = _run_telegram_runner(cand_dir)
                obs.update(tg_obs)
                if tg_err:
                    errors.append(tg_err)
            else:
                with tempfile.TemporaryDirectory() as tmp:
                    tmp_dir = Path(tmp)
                    sources = spec.get("hostPolaritySources", {}).get("harmony", [])
                    for idx, src in enumerate(sources):
                        fn = Path(src).name
                        cpath = contract_map.get(fn)
                        if cpath is None:
                            errors.append(f"Missing contract for {fn}")
                            continue
                        sub_obs, sub_err = _run_cjs_contract(cpath, cand_dir, tmp_dir, idx)
                        obs.update(sub_obs)
                        if sub_err:
                            errors.append(f"{cpath.name}: {sub_err}")

            for pred_key, cfg in spec.get("compositePredicates", {}).items():
                req_cases = cfg.get("requireHostCases", [])
                obs[pred_key] = bool(core_ok) and bool(req_cases) and all(obs.get(f"host_{c}") is True for c in req_cases)

            scored = evaluate_report_against_spec(
                spec,
                "harmony",
                obs,
                build_passed=True,
                code_integration_passed=True,
            )
            p_cnt = int(scored["semanticPassed"])
            t_cnt = int(scored["semanticTotal"])
            total_passed += p_cnt
            total_cases += t_cnt

            layer_map: dict[str, dict[str, int]] = {}
            for lrow in scored["layers"]:
                lid = lrow["layerId"]
                if lid.startswith(("L3_", "L4_", "L5_")):
                    layer_map[lid] = {"passed": int(lrow["passed"]), "total": int(lrow["total"])}
                    agg = by_layer_tot.setdefault(lid, {"passed": 0, "total": 0})
                    agg["passed"] += int(lrow["passed"])
                    agg["total"] += int(lrow["total"])

            task_reports.append({
                "projectId": proj,
                "taskId": tid,
                "passedCases": p_cnt,
                "totalCases": t_cnt,
                "passRate": round(p_cnt / t_cnt, 4) if t_cnt else 0.0,
                "byLayer": layer_map,
                "errors": errors,
                "cases": [
                    {
                        "caseId": c["caseId"],
                        "layerId": c["layerId"],
                        "subsystem": c.get("subsystem", ""),
                        "passed": bool(c["passed"]),
                    }
                    for c in scored["cases"]
                ],
            })
            print(f"[{len(task_reports)}/20] {proj}/{tid}: {p_cnt}/{t_cnt} ({(100.0*p_cnt/t_cnt) if t_cnt else 0:.1f}%)", flush=True)
            rmtree_force(cand_dir)

        summary = {
            "schemaVersion": 1,
            "kind": f"{args.mode}-20tasks-state-suite",
            "mode": args.mode,
            "tasksCompleted": len(task_reports),
            "passedCases": total_passed,
            "totalCases": total_cases,
            "passRate": round(total_passed / total_cases, 4) if total_cases else 0.0,
            "byLayer": by_layer_tot,
            "tasks": task_reports,
        }
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"STATE_SUITE_DONE ({args.mode}): {total_passed}/{total_cases} ({summary['passRate']*100:.2f}%) -> {args.output}")
        return 0
    finally:
        if stage_root.exists():
            rmtree_force(stage_root)


if __name__ == "__main__":
    raise SystemExit(main())
