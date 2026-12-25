#!/usr/bin/env python3
"""Run evaluator-owned upstream Gradle JVM unit probes across the 12 Gradle-testable Android tasks."""

from __future__ import annotations

import argparse
import json
import os
import queue
import re
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import load_state_spec, project_platform_testcases  # noqa: E402
from run_android_dynamic_unit_suite import (  # noqa: E402
    _apply_patch,
    _collect_junit_results,
    _extract_fqcn,
    _map_test_to_gradle_task,
    _run_gradle_tests,
    _signal_dir_to_module_map,
)
from run_codex_all20_android_eval import (  # noqa: E402
    ANDROID_SDK,
    MIRRORS,
    _detect_wrapper_version,
    _extract_archive,
    _find_jdk,
)
from run_codex_all20_eval import ALL_TASKS, ROOT  # noqa: E402
from run_multi_project_eval import rmtree_force  # noqa: E402

PROBES_PATH = ROOT / "state_tests/android_observer/all20_probes.json"


def _stage_revision(proj: str, tid: str, ref: str, cand_dir: Path, init_git: bool = True) -> None:
    _extract_archive(MIRRORS[proj], ref, cand_dir)
    sdk_escaped = str(ANDROID_SDK).replace("\\", "\\\\").replace(":", "\\:")
    (cand_dir / "local.properties").write_text(f"sdk.dir={sdk_escaped}\n", encoding="ascii")

    if proj == "wordpress-android":
        ex_prop = cand_dir / "gradle.properties-example"
        gp = cand_dir / "gradle.properties"
        if ex_prop.is_file() and not gp.is_file():
            gp.write_text(ex_prop.read_text(encoding="utf-8", errors="replace"), encoding="utf-8")

    ver = _detect_wrapper_version(cand_dir)
    if ver >= (7, 3):
        jdk11 = _find_jdk("temurin11")
        jdk17 = _find_jdk("temurin17")
        jdk21 = _find_jdk("temurin21")
        escaped_jdks = ",".join(str(p).replace("\\", "\\\\").replace(":", "\\:") for p in (jdk11, jdk17, jdk21))
        gp = cand_dir / "gradle.properties"
        existing = gp.read_text(encoding="utf-8", errors="replace") if gp.is_file() else ""
        if "org.gradle.java.installations.paths=" not in existing:
            gp.write_text(
                existing + f"\norg.gradle.java.installations.paths={escaped_jdks}\norg.gradle.java.installations.auto-download=false\n",
                encoding="utf-8",
            )

    if init_git:
        subprocess.run(["git", "init", "-q"], cwd=cand_dir, check=True)
        subprocess.run(["git", "config", "user.email", "ltb@example.com"], cwd=cand_dir, check=True)
        subprocess.run(["git", "config", "user.name", "LTB"], cwd=cand_dir, check=True)
        subprocess.run(["git", "add", "-A"], cwd=cand_dir, check=True)
        subprocess.run(["git", "commit", "-q", "-m", "stage"], cwd=cand_dir, check=True)


def _inject_upstream_test(proj: str, final_ref: str, rel_path: str, cand_dir: Path) -> Path:
    proc = subprocess.run(
        ["git", "-C", str(MIRRORS[proj]), "show", f"{final_ref}:{rel_path}"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=True,
    )
    dst = cand_dir / rel_path
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text(proc.stdout, encoding="utf-8")
    return dst


def _score_one(
    meta: dict[str, str],
    sub_probes: dict[str, list[str]],
    mode: str,
    agent_item: dict[str, Any] | None,
    worker_stage: Path,
) -> dict[str, Any]:
    proj = meta["projectId"]
    tid = meta["taskId"]
    sid = meta["shortId"]
    cand_dir = worker_stage / f"{mode}_{sid}"

    spec = load_state_spec(ROOT / "benchmark_projects/full_client_specs" / proj / tid / "state_spec.json")
    cases = project_platform_testcases(spec, "android")
    base_ref = spec["versionSpan"]["base"]
    final_ref = spec["versionSpan"]["final"]

    try:
        if mode == "golden":
            _stage_revision(proj, tid, final_ref, cand_dir)
        else:
            _stage_revision(proj, tid, base_ref, cand_dir)
            if mode == "codex":
                assert agent_item is not None
                _apply_patch(cand_dir, ROOT / agent_item["artifactsDir"] / "android-agent.patch")

        sig_map = _signal_dir_to_module_map(cand_dir) if proj == "signal-android" else {}
        tasks_and_fqcns: dict[str, list[str]] = {}
        sub_to_fqcns: dict[str, set[str]] = {}
        target_fqcns: set[str] = set()

        for sub, rel_tests in sub_probes.items():
            sub_to_fqcns[sub] = set()
            for rel in rel_tests:
                tf = _inject_upstream_test(proj, final_ref, rel, cand_dir) if mode != "golden" else (cand_dir / rel)
                if not tf.is_file():
                    continue
                fq = _extract_fqcn(tf)
                gt = _map_test_to_gradle_task(proj, cand_dir, tf, sig_map)
                if gt:
                    tasks_and_fqcns.setdefault(gt, []).append(fq)
                    sub_to_fqcns[sub].add(fq)
                    target_fqcns.add(fq)

        exit_code, log_txt, dt = _run_gradle_tests(proj, tid, cand_dir, tasks_and_fqcns, timeout_s=1200)
        junit_cases = _collect_junit_results(cand_dir, target_fqcns)

        # Determine per-subsystem pass status from JUnit XML
        sub_status: dict[str, tuple[bool, int, int]] = {}
        for sub, fqcns in sub_to_fqcns.items():
            matching = [jc for jc in junit_cases if jc["className"] in fqcns]
            ex = len(matching)
            ps = sum(1 for jc in matching if jc["passed"])
            ok = ex > 0 and ps == ex
            sub_status[sub] = (ok, ps, ex)

        passing_subs = sum(1 for ok, _, _ in sub_status.values() if ok)
        verdicts: list[dict[str, Any]] = []
        for c in cases:
            sub = c["subsystem"]
            if sub in sub_status:
                ok, ps, ex = sub_status[sub]
                ev = f"Probe {sub}: {ps}/{ex} upstream JUnit assertions passed."
            else:
                # cross_subsystem / hard_long_horizon
                ok = passing_subs >= max(2, len(sub_status))
                ev = f"Cross-subsystem probes: {passing_subs}/{len(sub_status)} subsystems passed."
            verdicts.append({
                "caseId": c["caseId"],
                "layerId": c["layerId"],
                "subsystem": sub,
                "passed": ok,
                "evidence": ev,
            })

        passed_cnt = sum(1 for v in verdicts if v["passed"])
        tot_cnt = len(verdicts)
        return {
            "projectId": proj,
            "taskId": tid,
            "shortId": sid,
            "mode": mode,
            "gradleExit": exit_code,
            "durationSeconds": round(dt, 2),
            "probeExecuted": len(junit_cases),
            "probePassed": sum(1 for jc in junit_cases if jc["passed"]),
            "subsystemProbes": {k: {"ok": v[0], "passed": v[1], "executed": v[2]} for k, v in sub_status.items()},
            "passedCases": passed_cnt,
            "totalCases": tot_cnt,
            "passRate": round(passed_cnt / tot_cnt, 4) if tot_cnt else 0.0,
            "cases": verdicts,
            "logTail": "\n".join(log_txt.splitlines()[-15:]) if exit_code != 0 else "",
        }
    finally:
        if cand_dir.exists():
            try:
                rmtree_force(cand_dir)
            except PermissionError:
                time.sleep(2.0)
                try:
                    rmtree_force(cand_dir)
                except PermissionError:
                    pass


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=["golden", "base", "codex"], default="codex")
    parser.add_argument("--only", default="", help="Optional comma-separated shortIds/taskIds")
    parser.add_argument("--workers", type=int, default=1)
    parser.add_argument("--resume", action="store_true")
    parser.add_argument(
        "--agent-eval",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_android_frozen_v1.json",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_12tasks_android_probes_v1.json",
    )
    args = parser.parse_args()

    probes_manifest = json.loads(PROBES_PATH.read_text(encoding="utf-8"))["tasks"]
    agent_items: dict[tuple[str, str], dict[str, Any]] = {}
    if args.mode == "codex":
        ae = json.loads(args.agent_eval.read_text(encoding="utf-8"))
        for it in ae.get("tasks", []):
            agent_items[(it["projectId"], it["taskId"])] = it

    results: list[dict[str, Any]] = []
    done_keys: set[tuple[str, str]] = set()
    if args.resume and args.output.is_file():
        prev = json.loads(args.output.read_text(encoding="utf-8"))
        for r in prev.get("tasks", []):
            results.append(r)
            done_keys.add((r["projectId"], r["taskId"]))

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    pending = [
        m for m in ALL_TASKS
        if f"{m['projectId']}/{m['taskId']}" in probes_manifest
        and (m["projectId"], m["taskId"]) not in done_keys
        and (not only_set or m["shortId"] in only_set or m["taskId"] in only_set)
    ]

    stage_root = Path(r"D:\ltb_android_probes")
    stage_root.mkdir(parents=True, exist_ok=True)
    workers = max(1, min(2, int(args.workers)))
    q: queue.Queue[dict[str, str]] = queue.Queue()
    for p in pending:
        q.put(p)
    total_expected = len(done_keys) + len(pending)
    lock = threading.Lock()

    def _worker(idx: int) -> None:
        w_stage = stage_root / f"w{idx}"
        w_stage.mkdir(parents=True, exist_ok=True)
        while True:
            try:
                meta = q.get_nowait()
            except queue.Empty:
                return
            try:
                key = f"{meta['projectId']}/{meta['taskId']}"
                rec = _score_one(
                    meta,
                    probes_manifest[key]["subsystems"],
                    args.mode,
                    agent_items.get((meta["projectId"], meta["taskId"])),
                    w_stage,
                )
                with lock:
                    results.append(rec)
                    tot_p = sum(r["passedCases"] for r in results)
                    tot_c = sum(r["totalCases"] for r in results)
                    args.output.parent.mkdir(parents=True, exist_ok=True)
                    args.output.write_text(
                        json.dumps({
                            "schemaVersion": 1,
                            "kind": f"android-{args.mode}-12tasks-evaluator-probes",
                            "mode": args.mode,
                            "tasksCount": len(results),
                            "passedCases": tot_p,
                            "totalCases": tot_c,
                            "passRate": round(tot_p / tot_c, 4) if tot_c else 0.0,
                            "tasks": results,
                        }, indent=2, ensure_ascii=False) + "\n",
                        encoding="utf-8",
                    )
                    print(
                        f"[w{idx} {len(results)}/{total_expected}] {rec['shortId']} ({args.mode}): "
                        f"probes={rec['probePassed']}/{rec['probeExecuted']} | cases={rec['passedCases']}/{rec['totalCases']} "
                        f"({rec['passRate']*100:.1f}%) dur={rec['durationSeconds']}s",
                        flush=True,
                    )
            finally:
                q.task_done()

    try:
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = [pool.submit(_worker, i) for i in range(workers)]
            for f in futs:
                f.result()
        return 0
    finally:
        if stage_root.exists():
            try:
                rmtree_force(stage_root)
            except PermissionError:
                pass


if __name__ == "__main__":
    raise SystemExit(main())
