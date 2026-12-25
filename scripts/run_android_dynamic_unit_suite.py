#!/usr/bin/env python3
"""Run real Gradle JVM unit tests against the 20 Android Codex patches."""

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
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from run_codex_all20_android_eval import (  # noqa: E402
    ANDROID_SDK,
    GRADLE_702,
    GRADLE_821,
    GRADLE_CACHE,
    _detect_wrapper_version,
    _find_jdk,
    _stage_android_task_base,
)
from run_codex_all20_eval import ALL_TASKS, ROOT  # noqa: E402
from run_multi_project_eval import rmtree_force  # noqa: E402


def _apply_patch(cand_dir: Path, patch_path: Path) -> None:
    if not patch_path.is_file() or patch_path.stat().st_size == 0:
        return
    last_err = ""
    for flags in ([], ["-C1", "--recount"], ["--reject"]):
        proc = subprocess.run(
            ["git", "apply", *flags, str(patch_path)],
            cwd=cand_dir,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if proc.returncode == 0 or flags == ["--reject"]:
            return
        last_err = proc.stderr
        subprocess.run(["git", "checkout", "--", "."], cwd=cand_dir, capture_output=True)
        subprocess.run(["git", "clean", "-fd"], cwd=cand_dir, capture_output=True)
    raise RuntimeError(f"git apply failed for {patch_path}: {last_err}")


def _discover_unit_tests(cand_dir: Path) -> list[Path]:
    res = subprocess.run(
        ["git", "status", "--porcelain"],
        cwd=cand_dir,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    out: list[Path] = []
    for line in res.stdout.splitlines():
        if not line.strip():
            continue
        rel = line[3:].strip().strip('"')
        low = rel.replace("\\", "/").lower()
        if "/src/test/" not in low:
            continue
        p = cand_dir / rel
        if p.is_file() and (p.name.endswith("Test.kt") or p.name.endswith("Test.java")):
            out.append(p)
        elif p.is_dir():
            for f in sorted(p.rglob("*")):
                if f.is_file() and (f.name.endswith("Test.kt") or f.name.endswith("Test.java")):
                    out.append(f)
    # Deduplicate preserving order
    seen: set[Path] = set()
    uniq: list[Path] = []
    for p in out:
        rp = p.resolve()
        if rp not in seen:
            seen.add(rp)
            uniq.append(p)
    return uniq


def _extract_fqcn(test_file: Path) -> str:
    txt = test_file.read_text(encoding="utf-8", errors="replace")
    m = re.search(r"^\s*package\s+([A-Za-z0-9_.]+)", txt, flags=re.MULTILINE)
    pkg = m.group(1) if m else ""
    cls = test_file.stem
    return f"{pkg}.{cls}" if pkg else cls


def _signal_dir_to_module_map(cand_dir: Path) -> dict[str, str]:
    mapping: dict[str, str] = {}
    sg = cand_dir / "settings.gradle.kts"
    if not sg.is_file():
        return mapping
    txt = sg.read_text(encoding="utf-8", errors="replace")
    for m in re.finditer(r'include\("([^"]+)"\)', txt):
        mod = m.group(1)
        mapping[mod.lstrip(":").replace(":", "/")] = mod
    for m in re.finditer(r'project\("([^"]+)"\)\.projectDir\s*=\s*file\("([^"]+)"\)', txt):
        mapping[m.group(2).strip("/")] = m.group(1)
    return mapping


def _map_test_to_gradle_task(proj: str, cand_dir: Path, test_file: Path, sig_map: dict[str, str]) -> str | None:
    rel = test_file.relative_to(cand_dir).as_posix()
    mod_dir = rel.split("/src/test/")[0]
    if proj == "element-x-android":
        if mod_dir == "app":
            app_bg = cand_dir / "app/build.gradle.kts"
            bg_txt = app_bg.read_text(encoding="utf-8", errors="replace") if app_bg.is_file() else ""
            return ":app:testGplayDebugUnitTest" if "gplay" in bg_txt else ":app:testDebugUnitTest"
        mod = ":" + mod_dir.replace("/", ":")
        return f"{mod}:testDebugUnitTest"
    if proj == "signal-android":
        if mod_dir == "app":
            return ":Signal-Android:testPlayProdDebugUnitTest"
        mod = sig_map.get(mod_dir) or (":" + Path(mod_dir).name)
        return f"{mod}:testDebugUnitTest"
    if proj == "wikipedia-android":
        if mod_dir == "app":
            return ":app:testAlphaDebugUnitTest"
        mod = ":" + mod_dir.replace("/", ":")
        return f"{mod}:testDebugUnitTest"
    if proj == "wordpress-android":
        if mod_dir == "WordPress":
            wb = (cand_dir / "WordPress/build.gradle").read_text(encoding="utf-8", errors="replace") if (cand_dir / "WordPress/build.gradle").is_file() else ""
            return ":WordPress:testWordpressVanillaDebugUnitTest" if "vanilla" in wb else ":WordPress:testWordpressDebugUnitTest"
        mod = ":" + mod_dir.replace("/", ":")
        return f"{mod}:testDebugUnitTest"
    if proj == "telegram-android":
        if mod_dir == "TMessagesProj":
            return ":TMessagesProj:testAfatDebugUnitTest"
        return None
    return None


def _run_gradle_tests(proj: str, tid: str, cand_dir: Path, tasks_and_fqcns: dict[str, list[str]], timeout_s: int = 1200) -> tuple[int, str, float]:
    ver = _detect_wrapper_version(cand_dir)
    jdk11 = _find_jdk("temurin11")
    jdk17 = _find_jdk("temurin17")
    jdk21 = _find_jdk("temurin21")

    if proj == "telegram-android" and ver < (7, 3):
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
    if proj == "telegram-android":
        gbin = GRADLE_702 if ver < (7, 3) else (gradlew if gradlew.is_file() else GRADLE_821)
    elif proj == "wordpress-android":
        gbin = GRADLE_821 if ver < (8, 5) else (gradlew if gradlew.is_file() else GRADLE_821)
    else:
        gbin = gradlew if gradlew.is_file() else GRADLE_821

    cmd = [str(gbin)]
    for gtask, fqcns in tasks_and_fqcns.items():
        cmd.append(gtask)
        for fq in fqcns:
            cmd.extend(["--tests", fq])
    cmd.extend([
        "--no-daemon",
        "--continue",
        "--build-cache",
        "--parallel",
        "--max-workers=8",
        "-Dorg.gradle.jvmargs=-Xmx3g -XX:MaxMetaspaceSize=768m",
    ])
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
            timeout=timeout_s,
        )
        return proc.returncode, (proc.stdout or "") + "\n" + (proc.stderr or ""), time.monotonic() - t0
    except subprocess.TimeoutExpired:
        return -1, "TIMEOUT", time.monotonic() - t0


def _collect_junit_results(cand_dir: Path, target_fqcns: set[str]) -> list[dict[str, Any]]:
    cases: list[dict[str, Any]] = []
    for xml_path in sorted(cand_dir.rglob("TEST-*.xml")):
        if "test-results" not in xml_path.as_posix():
            continue
        try:
            root = ET.fromstring(xml_path.read_text(encoding="utf-8", errors="replace"))
        except ET.ParseError:
            continue
        suite_name = root.attrib.get("name", "")
        for tc in root.findall("testcase"):
            cls = tc.attrib.get("classname", suite_name)
            if target_fqcns and cls not in target_fqcns:
                continue
            name = tc.attrib.get("name", "")
            fail_el = tc.find("failure")
            err_el = tc.find("error")
            skip_el = tc.find("skipped")
            if skip_el is not None:
                continue
            msg = ""
            ok = True
            if fail_el is not None:
                ok = False
                msg = (fail_el.attrib.get("message") or fail_el.text or "")[:300]
            elif err_el is not None:
                ok = False
                msg = (err_el.attrib.get("message") or err_el.text or "")[:300]
            cases.append({
                "className": cls,
                "name": name,
                "passed": ok,
                "failureMessage": msg,
            })
    return cases


def _score_one(item: dict[str, Any], worker_stage: Path) -> dict[str, Any]:
    proj = item["projectId"]
    tid = item["taskId"]
    sid = item["shortId"]
    cand_dir = worker_stage / sid
    meta = next(t for t in ALL_TASKS if t["projectId"] == proj and t["taskId"] == tid)

    try:
        _stage_android_task_base(meta, cand_dir)
        _apply_patch(cand_dir, ROOT / item["artifactsDir"] / "android-agent.patch")
        test_files = _discover_unit_tests(cand_dir)
        sig_map = _signal_dir_to_module_map(cand_dir) if proj == "signal-android" else {}

        tasks_and_fqcns: dict[str, list[str]] = {}
        target_fqcns: set[str] = set()
        for tf in test_files:
            gt = _map_test_to_gradle_task(proj, cand_dir, tf, sig_map)
            fq = _extract_fqcn(tf)
            if gt:
                tasks_and_fqcns.setdefault(gt, []).append(fq)
                target_fqcns.add(fq)

        if not tasks_and_fqcns:
            return {
                "projectId": proj,
                "taskId": tid,
                "shortId": sid,
                "testFilesFound": [str(tf.relative_to(cand_dir)).replace("\\", "/") for tf in test_files],
                "gradleTasks": [],
                "gradleExit": None,
                "executed": 0,
                "passed": 0,
                "failed": 0,
                "passRate": 0.0,
                "durationSeconds": 0.0,
                "cases": [],
                "note": "No runnable Gradle JVM unit test files in candidate patch.",
            }

        exit_code, log_txt, dt = _run_gradle_tests(proj, tid, cand_dir, tasks_and_fqcns)
        out_log = ROOT / item["artifactsDir"] / "android_unit_test.log"
        out_log.write_text(log_txt, encoding="utf-8")

        cases = _collect_junit_results(cand_dir, target_fqcns)
        passed = sum(1 for c in cases if c["passed"])
        executed = len(cases)
        return {
            "projectId": proj,
            "taskId": tid,
            "shortId": sid,
            "testFilesFound": [str(tf.relative_to(cand_dir)).replace("\\", "/") for tf in test_files],
            "gradleTasks": sorted(tasks_and_fqcns.keys()),
            "gradleExit": exit_code,
            "executed": executed,
            "passed": passed,
            "failed": executed - passed,
            "passRate": round(passed / executed, 4) if executed else 0.0,
            "durationSeconds": round(dt, 2),
            "cases": cases,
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
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_android_unit_v1.json",
    )
    args = parser.parse_args()

    ae = json.loads(args.agent_eval.read_text(encoding="utf-8"))
    results: list[dict[str, Any]] = []
    done_keys: set[tuple[str, str]] = set()
    if args.resume and args.output.is_file():
        prev = json.loads(args.output.read_text(encoding="utf-8"))
        for r in prev.get("tasks", []):
            results.append(r)
            done_keys.add((r["projectId"], r["taskId"]))

    only_set = {x.strip() for x in args.only.split(",") if x.strip()}
    pending = [
        item for item in ae.get("tasks", [])
        if (item["projectId"], item["taskId"]) not in done_keys
        and (not only_set or item.get("shortId") in only_set or item["taskId"] in only_set)
    ]

    stage_root = Path(r"D:\ltb_android_unit")
    stage_root.mkdir(parents=True, exist_ok=True)
    workers = max(1, min(2, int(args.workers)))
    q: queue.Queue[dict[str, Any]] = queue.Queue()
    for p in pending:
        q.put(p)
    total_expected = len(done_keys) + len(pending)
    lock = threading.Lock()

    def _worker(idx: int) -> None:
        w_stage = stage_root / f"w{idx}"
        w_stage.mkdir(parents=True, exist_ok=True)
        while True:
            try:
                item = q.get_nowait()
            except queue.Empty:
                return
            try:
                rec = _score_one(item, w_stage)
                with lock:
                    results.append(rec)
                    tot_exec = sum(r["executed"] for r in results)
                    tot_pass = sum(r["passed"] for r in results)
                    args.output.parent.mkdir(parents=True, exist_ok=True)
                    args.output.write_text(
                        json.dumps({
                            "schemaVersion": 1,
                            "kind": "android-codex-dynamic-unit-suite",
                            "tasksCount": len(results),
                            "executed": tot_exec,
                            "passed": tot_pass,
                            "passRate": round(tot_pass / tot_exec, 4) if tot_exec else 0.0,
                            "tasks": results,
                        }, indent=2, ensure_ascii=False) + "\n",
                        encoding="utf-8",
                    )
                    print(
                        f"[w{idx} {len(results)}/{total_expected}] {rec['shortId']} {rec['projectId']}/{rec['taskId']}: "
                        f"tests={rec['passed']}/{rec['executed']} exit={rec['gradleExit']} dur={rec['durationSeconds']}s",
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
