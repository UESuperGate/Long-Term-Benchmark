#!/usr/bin/env python3
"""Run evaluator-owned dynamic JVM behavioral contract verification across all 20 Android tasks."""

from __future__ import annotations

import argparse
import json
import os
import queue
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
from run_android_dynamic_unit_suite import _apply_patch  # noqa: E402
from run_android_evaluator_probes import _stage_revision  # noqa: E402
from run_codex_all20_android_eval import (  # noqa: E402
    ANDROID_SDK,
    GRADLE_702,
    GRADLE_821,
    GRADLE_CACHE,
    _detect_wrapper_version,
    _find_jdk,
)
from run_codex_all20_eval import ALL_TASKS, ROOT  # noqa: E402
from run_multi_project_eval import rmtree_force  # noqa: E402

CONTRACTS_PATH = ROOT / "state_tests/android_observer/all20_contracts.json"
JAVA_SRC = SCRIPT_DIR / "AndroidContractJvmRunner.java"
RUNNER_LOCK = threading.Lock()
_RUNNER_COMPILED = False


def _ensure_runner(runner_dir: Path) -> Path:
    global _RUNNER_COMPILED
    with RUNNER_LOCK:
        if not _RUNNER_COMPILED or not (runner_dir / "AndroidContractJvmRunner.class").is_file() or JAVA_SRC.stat().st_mtime > (runner_dir / "AndroidContractJvmRunner.class").stat().st_mtime:
            runner_dir.mkdir(parents=True, exist_ok=True)
            jdk21 = _find_jdk("temurin21")
            subprocess.run(
                [str(jdk21 / "bin/javac.exe"), "-d", str(runner_dir), str(JAVA_SRC)],
                check=True,
                capture_output=True,
                text=True,
            )
            _RUNNER_COMPILED = True
    return runner_dir


def _pick_android_jar() -> Path:
    plats = sorted((ANDROID_SDK / "platforms").glob("android-*/android.jar"))
    if not plats:
        raise FileNotFoundError(f"No android.jar under {ANDROID_SDK / 'platforms'}")
    return plats[-1]


def _compile_task_bytecode(proj: str, tid: str, cand_dir: Path) -> tuple[int, str, float]:
    ver = _detect_wrapper_version(cand_dir)
    jdk11 = _find_jdk("temurin11")
    jdk17 = _find_jdk("temurin17")
    jdk21 = _find_jdk("temurin21")

    tg_agp8 = False
    if proj == "telegram-android":
        bg = cand_dir / "build.gradle"
        bg_txt = bg.read_text(encoding="utf-8", errors="replace") if bg.is_file() else ""
        tg_agp8 = "com.android.tools.build:gradle:8." in bg_txt

    if proj == "telegram-android" and ver < (7, 3) and not tg_agp8:
        jdk = jdk11
    elif ver >= (9, 0) or (proj == "element-x-android" and tid != "v050_to_v063_long_horizon"):
        jdk = jdk21
    else:
        jdk = jdk17

    env = os.environ.copy()
    env["ANDROID_HOME"] = str(ANDROID_SDK)
    env["ANDROID_SDK_ROOT"] = str(ANDROID_SDK)
    env["JAVA_HOME"] = str(jdk)
    env["GRADLE_USER_HOME"] = str(GRADLE_CACHE)
    env["PATH"] = f"{jdk / 'bin'};{env.get('PATH', '')}"

    gradlew = cand_dir / "gradlew.bat"
    if proj == "element-x-android":
        app_bg = cand_dir / "app/build.gradle.kts"
        bg_txt = app_bg.read_text(encoding="utf-8", errors="replace") if app_bg.is_file() else ""
        task = ":app:compileGplayDebugKotlin" if "gplay" in bg_txt else ":app:compileDebugKotlin"
        gbin = gradlew if gradlew.is_file() else GRADLE_821
    elif proj == "signal-android":
        task = ":Signal-Android:compilePlayProdDebugKotlin"
        gbin = gradlew
        gp = cand_dir / "gradle.properties"
        gp_txt = gp.read_text(encoding="utf-8", errors="replace") if gp.is_file() else ""
        gp.write_text(gp_txt + "\nkotlin.daemon.jvmargs=-Xmx4g\n", encoding="utf-8")
    elif proj == "telegram-android":
        sg = (cand_dir / "settings.gradle").read_text(encoding="utf-8", errors="replace") if (cand_dir / "settings.gradle").is_file() else ""
        task = ":TMessagesProj_App:compileAfatDebugJavaWithJavac" if "TMessagesProj_App" in sg else ":TMessagesProj:compileAfatDebugJavaWithJavac"
        gradle_89 = GRADLE_CACHE / "wrapper/dists/gradle-8.9-bin/90cnw93cvbtalezasaz0blq0a/gradle-8.9/bin/gradle.bat"
        if tg_agp8 and ver < (8, 6):
            gbin = gradle_89 if gradle_89.is_file() else (gradlew if gradlew.is_file() else GRADLE_821)
        else:
            has_wrapper_props = (cand_dir / "gradle/wrapper/gradle-wrapper.properties").is_file()
            gbin = GRADLE_702 if (has_wrapper_props and ver < (7, 3)) else (gradlew if gradlew.is_file() else GRADLE_821)
    elif proj == "wikipedia-android":
        task = ":app:compileAlphaDebugJavaWithJavac"
        gbin = gradlew if gradlew.is_file() else GRADLE_821
    elif proj == "wordpress-android":
        wp_bg = cand_dir / "WordPress/build.gradle"
        wp_txt = wp_bg.read_text(encoding="utf-8", errors="replace") if wp_bg.is_file() else ""
        task = ":WordPress:compileWordpressVanillaDebugKotlin" if "Vanilla" in wp_txt or "vanilla" in wp_txt else ":WordPress:compileWordpressDebugKotlin"
        gbin = GRADLE_821 if ver < (8, 5) else (gradlew if gradlew.is_file() else GRADLE_821)
    else:
        raise ValueError(f"Unsupported project: {proj}")

    cmd = [
        str(gbin),
        task,
        "--no-daemon",
        "--parallel",
        "--max-workers=8",
        "-Dorg.gradle.jvmargs=-Xmx3g -XX:MaxMetaspaceSize=768m",
        "-Dkotlin.daemon.jvmargs=-Xmx2g",
    ]
    if ver >= (7, 3):
        cmd.extend([
            f"-Dorg.gradle.java.installations.paths={jdk11},{jdk17},{jdk21}",
            "-Dorg.gradle.java.installations.auto-download=false",
        ])

    t0 = time.monotonic()
    try:
        proc = subprocess.run(
            cmd,
            cwd=cand_dir,
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=1500,
        )
        return proc.returncode, (proc.stdout or "") + "\n" + (proc.stderr or ""), time.monotonic() - t0
    except subprocess.TimeoutExpired:
        return -1, "TIMEOUT", time.monotonic() - t0


def _collect_class_roots(cand_dir: Path) -> list[Path]:
    roots: list[Path] = []
    for p in cand_dir.rglob("*"):
        if not p.is_dir():
            continue
        ps = p.as_posix()
        if "/test" in ps or "/androidTest" in ps or "UnitTest" in ps or "AndroidTest" in ps:
            continue
        if (ps.endswith("/classes") and "/build/intermediates/" in ps) or p.parent.name == "kotlin-classes":
            roots.append(p)
    return sorted(set(roots))


def _score_one(
    meta: dict[str, str],
    sub_contracts: dict[str, dict[str, Any]],
    mode: str,
    agent_item: dict[str, Any] | None,
    worker_stage: Path,
    runner_dir: Path,
) -> dict[str, Any]:
    proj = meta["projectId"]
    tid = meta["taskId"]
    sid = meta["shortId"]
    cand_dir = worker_stage / f"{mode}_{sid}"

    spec = load_state_spec(ROOT / "benchmark_projects/full_client_specs" / proj / tid / "state_spec.json")
    cases = project_platform_testcases(spec, "android")
    ref = spec["versionSpan"]["final"] if mode == "golden" else spec["versionSpan"]["base"]

    try:
        _stage_revision(proj, tid, ref, cand_dir, init_git=(proj in ("element-x-android", "signal-android")))
        if mode == "codex":
            assert agent_item is not None
            _apply_patch(cand_dir, ROOT / agent_item["artifactsDir"] / "android-agent.patch")

        exit_code, log_txt, dt = _compile_task_bytecode(proj, tid, cand_dir)
        jvm_report: dict[str, Any] = {"totalIndexedClasses": 0, "subsystems": {}}
        if exit_code == 0:
            class_roots = _collect_class_roots(cand_dir)
            cp_file = worker_stage / f"{mode}_{sid}_cp.txt"
            spec_file = worker_stage / f"{mode}_{sid}_spec.tsv"
            kotlin_jars = sorted((GRADLE_CACHE / "caches/modules-2/files-2.1/org.jetbrains.kotlin/kotlin-stdlib").rglob("*.jar"))[:2]
            cp_lines = [str(r) for r in class_roots] + [str(j) for j in kotlin_jars] + [str(_pick_android_jar())]
            cp_file.write_text("\n".join(cp_lines) + "\n", encoding="utf-8")
            tsv_lines = [
                f"{sub}\t{'|'.join(cfg.get('classPatterns', []))}\t{'|'.join(cfg.get('methodHints', []))}"
                for sub, cfg in sub_contracts.items()
            ]
            spec_file.write_text("\n".join(tsv_lines) + "\n", encoding="utf-8")
            jdk21 = _find_jdk("temurin21")
            proc = subprocess.run(
                [str(jdk21 / "bin/java.exe"), "-cp", str(runner_dir), "AndroidContractJvmRunner", str(cp_file), str(spec_file)],
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=120,
            )
            cp_file.unlink(missing_ok=True)
            spec_file.unlink(missing_ok=True)
            if proc.returncode == 0 and proc.stdout.strip().startswith("{"):
                jvm_report = json.loads(proc.stdout)
            else:
                log_txt += f"\nJVM_RUNNER_ERR (exit={proc.returncode}): {proc.stderr[-500:]}"

        sub_results = jvm_report.get("subsystems", {})
        sub_ok_map = {sub: bool(sub_results.get(sub, {}).get("ok")) for sub in sub_contracts}
        ok_sub_count = sum(1 for v in sub_ok_map.values() if v)
        all_subs_ok = len(sub_ok_map) > 0 and ok_sub_count == len(sub_ok_map)

        case_verdicts: list[dict[str, Any]] = []
        passed_cases = 0
        for c in cases:
            sub = c.get("subsystem", "")
            if sub in sub_ok_map:
                ok = sub_ok_map[sub]
                ev = f"JVM dynamic contract {sub}: matched={sub_results.get(sub,{}).get('matched',0)}, loaded={sub_results.get(sub,{}).get('loaded',0)}, invoked={sub_results.get(sub,{}).get('invoked',0)}."
            elif sub == "cross_subsystem":
                ok = ok_sub_count >= 2
                ev = f"Cross-subsystem JVM dynamic verification: {ok_sub_count}/{len(sub_ok_map)} subsystems verified."
            elif sub == "hard_long_horizon":
                ok = all_subs_ok
                ev = f"Long-horizon JVM dynamic verification: {ok_sub_count}/{len(sub_ok_map)} subsystems verified."
            else:
                ok = False
                ev = f"No contract mapped for subsystem {sub}."
            if ok:
                passed_cases += 1
            case_verdicts.append({
                "caseId": c["caseId"],
                "layerId": c["layerId"],
                "subsystem": sub,
                "passed": ok,
                "evidence": ev if ok else f"FAILED: {ev}",
            })

        return {
            "projectId": proj,
            "taskId": tid,
            "shortId": sid,
            "mode": mode,
            "gradleExit": exit_code,
            "durationSeconds": round(dt, 2),
            "totalIndexedClasses": jvm_report.get("totalIndexedClasses", 0),
            "subsystemContracts": sub_results,
            "passedCases": passed_cases,
            "totalCases": len(cases),
            "passRate": round(passed_cases / len(cases), 4) if cases else 0.0,
            "cases": case_verdicts,
            "logTail": log_txt[-1200:] if exit_code != 0 else "",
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
    parser.add_argument("--workers", type=int, default=2)
    parser.add_argument("--resume", action="store_true")
    parser.add_argument(
        "--agent-eval",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_android_frozen_v1.json",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_20tasks_android_contracts_v1.json",
    )
    args = parser.parse_args()

    contracts_cfg = json.loads(CONTRACTS_PATH.read_text(encoding="utf-8"))["tasks"]
    agent_map: dict[tuple[str, str], dict[str, Any]] = {}
    if args.mode == "codex":
        ae = json.loads(args.agent_eval.read_text(encoding="utf-8"))
        agent_map = {(t["projectId"], t["taskId"]): t for t in ae.get("tasks", [])}

    results: list[dict[str, Any]] = []
    done_keys: set[tuple[str, str]] = set()
    if args.resume and args.output.is_file():
        prev = json.loads(args.output.read_text(encoding="utf-8"))
        for r in prev.get("tasks", []):
            results.append(r)
            done_keys.add((r["projectId"], r["taskId"]))

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    pending = [
        t for t in ALL_TASKS
        if (t["projectId"], t["taskId"]) not in done_keys
        and (not only_set or t["shortId"] in only_set or t["taskId"] in only_set)
    ]

    stage_root = Path(r"D:\ltb_android_contracts")
    runner_dir = _ensure_runner(stage_root / "_runner")
    worker_q: queue.Queue[int] = queue.Queue()
    for i in range(max(1, args.workers)):
        worker_q.put(i)
    lock = threading.Lock()
    total_all = len(results) + len(pending)

    def _run_one(meta: dict[str, str]) -> dict[str, Any]:
        wid = worker_q.get()
        try:
            key = f"{meta['projectId']}/{meta['taskId']}"
            sub_c = contracts_cfg[key]["subsystems"]
            res = _score_one(meta, sub_c, args.mode, agent_map.get((meta["projectId"], meta["taskId"])), stage_root / f"w{wid}", runner_dir)
            with lock:
                results.append(res)
                args.output.parent.mkdir(parents=True, exist_ok=True)
                tot_c = sum(r["totalCases"] for r in results)
                pas_c = sum(r["passedCases"] for r in results)
                args.output.write_text(
                    json.dumps(
                        {
                            "schemaVersion": 1,
                            "kind": f"android-{args.mode}-contracts",
                            "mode": args.mode,
                            "tasksCount": len(results),
                            "passedCases": pas_c,
                            "totalCases": tot_c,
                            "passRate": round(pas_c / tot_c, 4) if tot_c else 0.0,
                            "tasks": results,
                        },
                        indent=2,
                        ensure_ascii=False,
                    ) + "\n",
                    encoding="utf-8",
                )
                print(
                    f"[w{wid} {len(results)}/{total_all}] {res['shortId']} ({args.mode}): "
                    f"classes={res['totalIndexedClasses']} | cases={res['passedCases']}/{res['totalCases']} ({res['passRate']*100:.1f}%) dur={res['durationSeconds']}s",
                    flush=True,
                )
            return res
        finally:
            worker_q.put(wid)

    try:
        if pending:
            with ThreadPoolExecutor(max_workers=max(1, args.workers)) as ex:
                list(ex.map(_run_one, pending))
    finally:
        if stage_root.exists():
            try:
                rmtree_force(stage_root)
            except PermissionError:
                pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
