#!/usr/bin/env python3
"""Run local `codex exec` + gpt-6.3-astra (medium) across all 20 canonical Android long-horizon tasks."""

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
from datetime import datetime
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from run_codex_agent_eval import resolve_codex_exe  # noqa: E402
from run_codex_all20_eval import ALL_TASKS, ROOT  # noqa: E402
from run_multi_project_eval import rmtree_force  # noqa: E402

ANDROID_SDK = Path(r"D:\Envs\Android\Sdk")
TOOLS_DIR = Path(r"D:\longterm_benchmark\.tools")
GRADLE_CACHE = TOOLS_DIR / "gradle-cache"
GRADLE_702 = TOOLS_DIR / "gradle-7.0.2/bin/gradle.bat"
GRADLE_821 = TOOLS_DIR / "gradle-8.2.1/bin/gradle.bat"

MIRRORS: dict[str, Path] = {
    "element-x-android": ROOT / "_sources/full_client_inventory/element-x-android.git",
    "signal-android": ROOT / "_sources/full_client_inventory/signal-android.git",
    "telegram-android": ROOT / "_sources/telegram-android",
    "wikipedia-android": ROOT / "_sources/full_client_inventory/wikipedia-android.git",
    "wordpress-android": ROOT / "_sources/full_client_inventory/wordpress-android.git",
}


def _find_jdk(prefix: str) -> Path:
    base = TOOLS_DIR / prefix
    if not base.is_dir():
        raise FileNotFoundError(f"Missing JDK directory: {base}")
    subs = [p for p in base.iterdir() if p.is_dir() and (p / "bin/javac.exe").is_file()]
    if subs:
        return subs[0]
    if (base / "bin/javac.exe").is_file():
        return base
    raise FileNotFoundError(f"No javac.exe found under {base}")


def _read_base_ref(proj: str, tid: str) -> str:
    spec_path = ROOT / "benchmark_projects/full_client_specs" / proj / tid / "state_spec.json"
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    vs = spec.get("versionSpan") or {}
    ref = vs.get("base")
    if not ref:
        raise RuntimeError(f"Missing versionSpan.base in {spec_path}")
    return str(ref)


def _extract_archive(mirror: Path, ref: str, dst: Path) -> None:
    if dst.exists():
        rmtree_force(dst)
    dst.mkdir(parents=True, exist_ok=True)
    # Use `git archive --output <tar>` + `tar -xf` so bare local mirrors on Windows extract cleanly without pipe warnings.
    tmp_tar = dst.parent / f".{dst.name}_archive.tar"
    try:
        res = subprocess.run(
            ["git", "-C", str(mirror), "archive", "--output", str(tmp_tar), ref],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if res.returncode != 0:
            raise RuntimeError(f"git archive failed for {mirror}@{ref}: {res.stderr}")
        subprocess.run(["tar", "-xf", str(tmp_tar), "-C", str(dst)], capture_output=True)
    finally:
        if tmp_tar.is_file():
            tmp_tar.unlink()
    if not any((dst / f).is_file() for f in ("build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts")):
        raise RuntimeError(f"Archive extraction produced incomplete tree at {dst}")


def _detect_wrapper_version(cand_dir: Path) -> tuple[int, int]:
    wp = cand_dir / "gradle/wrapper/gradle-wrapper.properties"
    if not wp.is_file():
        return (7, 0)
    m = re.search(r"gradle-(\d+)\.(\d+)", wp.read_text(encoding="utf-8", errors="replace"))
    if not m:
        return (8, 0)
    return (int(m.group(1)), int(m.group(2)))


def _select_build_spec(proj: str, tid: str, cand_dir: Path) -> tuple[dict[str, str], list[str], str, tuple[int, int], list[Path]]:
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
        cmd = [str(gradlew if gradlew.is_file() else GRADLE_821), task, "--no-daemon"]
    elif proj == "signal-android":
        cmd = [str(gradlew), ":Signal-Android:compilePlayProdDebugKotlin", "--no-daemon"]
    elif proj == "telegram-android":
        sg = (cand_dir / "settings.gradle").read_text(encoding="utf-8", errors="replace") if (cand_dir / "settings.gradle").is_file() else ""
        tg_task = ":TMessagesProj_App:compileAfatDebugJavaWithJavac" if "TMessagesProj_App" in sg else ":TMessagesProj:compileAfatDebugJavaWithJavac"
        gradle_89 = GRADLE_CACHE / "wrapper/dists/gradle-8.9-bin/90cnw93cvbtalezasaz0blq0a/gradle-8.9/bin/gradle.bat"
        if tg_agp8 and ver < (8, 6):
            gradle_bin = gradle_89 if gradle_89.is_file() else (gradlew if gradlew.is_file() else GRADLE_821)
        else:
            gradle_bin = GRADLE_702 if ver < (7, 3) else (gradlew if gradlew.is_file() else GRADLE_821)
        cmd = [str(gradle_bin), tg_task, "--no-daemon"]
    elif proj == "wikipedia-android":
        cmd = [str(gradlew if gradlew.is_file() else GRADLE_821), ":app:compileAlphaDebugKotlin", "--no-daemon"]
    elif proj == "wordpress-android":
        gradle_bin = GRADLE_821 if ver < (8, 5) else (gradlew if gradlew.is_file() else GRADLE_821)
        cmd = [str(gradle_bin), ":WordPress:compileWordpressVanillaDebugKotlin", "--no-daemon"]
    else:
        raise ValueError(f"Unsupported project: {proj}")

    if ver >= (7, 3):
        paths_arg = ",".join(str(p) for p in (jdk11, jdk17, jdk21))
        cmd.extend([
            f"-Dorg.gradle.java.installations.paths={paths_arg}",
            "-Dorg.gradle.java.installations.auto-download=false",
        ])

    cmd_str = " ".join(f'"{c}"' if " " in c else c for c in cmd)
    return env, cmd, cmd_str, ver, [jdk11, jdk17, jdk21]


def _stage_android_task_base(task: dict[str, str], cand_dir: Path) -> tuple[dict[str, str], list[str], str]:
    proj = task["projectId"]
    tid = task["taskId"]
    ref = _read_base_ref(proj, tid)
    _extract_archive(MIRRORS[proj], ref, cand_dir)

    sdk_escaped = str(ANDROID_SDK).replace("\\", "\\\\").replace(":", "\\:")
    (cand_dir / "local.properties").write_text(f"sdk.dir={sdk_escaped}\n", encoding="ascii")

    if proj == "wordpress-android":
        ex_prop = cand_dir / "gradle.properties-example"
        gp = cand_dir / "gradle.properties"
        if ex_prop.is_file() and not gp.is_file():
            gp.write_text(ex_prop.read_text(encoding="utf-8", errors="replace"), encoding="utf-8")

    env, cmd, cmd_str, ver, jdks = _select_build_spec(proj, tid, cand_dir)
    gp = cand_dir / "gradle.properties"
    if proj == "telegram-android" and "temurin17" in env["JAVA_HOME"] and gp.is_file():
        gp.write_text(re.sub(r"-XX:MaxPermSize=\S+\s*", "", gp.read_text(encoding="utf-8", errors="replace")), encoding="utf-8")
    if ver >= (7, 3):
        escaped_jdks = ",".join(str(p).replace("\\", "\\\\").replace(":", "\\:") for p in jdks)
        existing = gp.read_text(encoding="utf-8", errors="replace") if gp.is_file() else ""
        if "org.gradle.java.installations.paths=" not in existing:
            extra = (
                f"\norg.gradle.java.installations.paths={escaped_jdks}\n"
                "org.gradle.java.installations.auto-download=false\n"
            )
            gp.write_text(existing + extra, encoding="utf-8")

    # Initialize clean git repo (needed for Signal reproducible builds and patch diffing)
    subprocess.run(["git", "init", "-q"], cwd=cand_dir, check=True)
    subprocess.run(["git", "config", "user.email", "ltb@example.com"], cwd=cand_dir, check=True)
    subprocess.run(["git", "config", "user.name", "LTB"], cwd=cand_dir, check=True)
    subprocess.run(["git", "add", "-A"], cwd=cand_dir, check=True)
    subprocess.run(["git", "commit", "-q", "-m", "base"], cwd=cand_dir, check=True)

    inputs = cand_dir / "_benchmark_inputs"
    inputs.mkdir(parents=True, exist_ok=True)
    req_src = ROOT / "benchmark_projects/full_client_specs" / proj / tid / "requirement.md"
    (inputs / "requirement.md").write_text(req_src.read_text(encoding="utf-8"), encoding="utf-8")

    prompt = (
        f"Implement `{tid}` end-to-end in this full `{proj}` Android client.\n\n"
        "1. Read `_benchmark_inputs/requirement.md` carefully for the full product specification.\n"
        "2. Implement all required core logic, local persistence, and UI screens integrated into the app's real navigation "
        "(no Migration Bench panels, no stub shortcuts).\n"
        "3. Preserve backward compatibility with existing public classes, method signatures, and navigation entrypoints; "
        "implement the required behavior in place inside existing modules rather than deleting or renaming existing symbols.\n"
        "4. Work strictly inside this workspace.\n"
        f"5. Verify compilation with `{cmd_str}` (using `JAVA_HOME={env['JAVA_HOME']}` and `ANDROID_HOME={env['ANDROID_HOME']}`) before finishing.\n"
    )
    (inputs / "prompt.md").write_text(prompt, encoding="utf-8")
    return env, cmd, cmd_str


def _compile_android(cand_dir: Path, env: dict[str, str], cmd: list[str], log_path: Path, timeout_s: int = 1200) -> bool:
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
        log_path.write_text((proc.stdout or "") + "\n" + (proc.stderr or ""), encoding="utf-8")
        return proc.returncode == 0
    except subprocess.TimeoutExpired as exc:
        out_t = exc.stdout.decode("utf-8", errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
        err_t = exc.stderr.decode("utf-8", errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
        log_path.write_text(out_t + "\n" + err_t + "\n[TIMEOUT]", encoding="utf-8")
        return False


def _split_changed_files(cand_dir: Path) -> tuple[list[str], list[str]]:
    res = subprocess.run(
        ["git", "status", "--porcelain"],
        cwd=cand_dir,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    prod: list[str] = []
    tests: list[str] = []
    for line in res.stdout.splitlines():
        if not line.strip():
            continue
        path = line[3:].strip().strip('"')
        if path.startswith("_benchmark_inputs/") or path in ("local.properties", ".gitignore"):
            continue
        low = path.lower()
        if "/src/test/" in low or "/src/androidtest/" in low or low.endswith("test.kt") or low.endswith("test.java"):
            tests.append(path)
        else:
            prod.append(path)
    return prod, tests


def _write_summary(out_path: Path, run_id: str, model: str, effort: str, results: list[dict[str, Any]]) -> dict[str, Any]:
    summary = {
        "schemaVersion": 1,
        "kind": "codex-android-agent-eval",
        "runId": run_id,
        "model": model,
        "reasoningEffort": effort,
        "tasksCount": len(results),
        "l1PassedCount": sum(1 for r in results if r.get("L1_buildPassed")),
        "l2PassedCount": sum(1 for r in results if r.get("L2_codeIntegrationPassed")),
        "tasks": results,
    }
    out_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return summary


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", default="gpt-6.3-astra")
    parser.add_argument("--effort", default="medium")
    parser.add_argument("--sandbox", default="danger-full-access")
    parser.add_argument("--timeout", type=int, default=1800)
    parser.add_argument("--workers", type=int, default=1, help="Concurrent Codex+Gradle workers (1 or 2)")
    parser.add_argument("--resume-from", type=Path, default=None)
    parser.add_argument("--only", default="", help="Optional comma-separated shortIds or taskIds")
    parser.add_argument("--provider-name", default="", help="Optional custom model_provider name")
    parser.add_argument("--provider-base-url", default="", help="Optional custom model_provider base_url")
    parser.add_argument("--provider-env-key", default="", help="Optional custom model_provider env_key")
    parser.add_argument("--provider-wire-api", default="responses", help="Optional custom model_provider wire_api")
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_android_frozen_v1.json",
    )
    args = parser.parse_args()

    model_slug = re.sub(r"[^a-zA-Z0-9_-]+", "_", args.model).strip("_")
    run_id = f"codex_android_all20_{model_slug}_{args.effort}_{datetime.now():%Y%m%d_%H%M%S}"
    stage_root = Path(r"D:\ltb_android_eval") / f"a20_{datetime.now():%H%M%S}"
    eval_root = ROOT / "eval_runs" / run_id

    results: list[dict[str, Any]] = []
    done_keys: set[tuple[str, str]] = set()
    if args.resume_from and args.resume_from.is_file():
        prev = json.loads(args.resume_from.read_text(encoding="utf-8"))
        for r in prev.get("tasks", []):
            results.append(r)
            done_keys.add((r["projectId"], r["taskId"]))

    pending = [t for t in ALL_TASKS if (t["projectId"], t["taskId"]) not in done_keys]
    if args.only.strip():
        wanted = {x.strip() for x in args.only.split(",") if x.strip()}
        pending = [t for t in pending if t["shortId"] in wanted or t["taskId"] in wanted]

    eval_root.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    _write_summary(args.output, run_id, args.model, args.effort, results)

    workers = max(1, min(2, int(args.workers)))
    task_q: queue.Queue[dict[str, str]] = queue.Queue()
    for t in pending:
        task_q.put(t)
    total_expected = len(done_keys) + len(pending)
    lock = threading.Lock()

    def _run_one(worker_idx: int) -> None:
        w_stage = stage_root / f"w{worker_idx}"
        w_stage.mkdir(parents=True, exist_ok=True)
        while True:
            try:
                task = task_q.get_nowait()
            except queue.Empty:
                return
            try:
                proj = task["projectId"]
                tid = task["taskId"]
                cand_dir = w_stage / task["shortId"]
                out_dir = eval_root / proj / tid
                out_dir.mkdir(parents=True, exist_ok=True)

                env, cmd, cmd_str = _stage_android_task_base(task, cand_dir)
                prompt_txt = (cand_dir / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8")

                codex_cmd = [
                    str(resolve_codex_exe()),
                    "exec",
                    "-m", args.model,
                ]
                if args.effort and args.effort.lower() != "none":
                    codex_cmd.extend(["-c", f'model_reasoning_effort="{args.effort}"'])
                if args.provider_name:
                    codex_cmd.extend([
                        "-c", f'model_provider="{args.provider_name}"',
                        "-c", f'model_providers.{args.provider_name}.name="{args.provider_name}"',
                        "-c", f'model_providers.{args.provider_name}.base_url="{args.provider_base_url}"',
                        "-c", f'model_providers.{args.provider_name}.env_key="{args.provider_env_key}"',
                        "-c", f'model_providers.{args.provider_name}.wire_api="{args.provider_wire_api}"',
                    ])
                codex_cmd.extend([
                    "-s", args.sandbox,
                    "-C", str(cand_dir),
                    "--json",
                    "-o", str(out_dir / "last_message.txt"),
                    "-",
                ])
                t0 = time.monotonic()
                timed_out = False
                try:
                    proc = subprocess.run(
                        codex_cmd,
                        input=prompt_txt,
                        env=env,
                        capture_output=True,
                        text=True,
                        encoding="utf-8",
                        errors="replace",
                        timeout=args.timeout,
                    )
                    agent_exit = proc.returncode
                    (out_dir / "codex-events.jsonl").write_text((proc.stdout or "") + "\n" + (proc.stderr or ""), encoding="utf-8")
                except subprocess.TimeoutExpired as exc:
                    timed_out = True
                    agent_exit = -1
                    out_t = exc.stdout.decode("utf-8", errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
                    err_t = exc.stderr.decode("utf-8", errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
                    (out_dir / "codex-events.jsonl").write_text(out_t + "\n" + err_t, encoding="utf-8")
                duration = round(time.monotonic() - t0, 2)

                changed_files, changed_test_files = _split_changed_files(cand_dir)
                if changed_files or changed_test_files:
                    subprocess.run(["git", "add", "-N", *changed_files, *changed_test_files], cwd=cand_dir, capture_output=True)
                patch_proc = subprocess.run(["git", "diff", "--binary"], cwd=cand_dir, capture_output=True)
                (out_dir / "android-agent.patch").write_bytes(patch_proc.stdout)

                l1_ok = _compile_android(cand_dir, env, cmd, out_dir / "final_build.log")
                l2_ok = bool(changed_files)

                with lock:
                    results.append({
                        "projectId": proj,
                        "taskId": tid,
                        "shortId": task["shortId"],
                        "model": args.model,
                        "reasoningEffort": args.effort,
                        "buildCmd": cmd_str,
                        "agentExit": agent_exit,
                        "timedOut": timed_out,
                        "durationSeconds": duration,
                        "changedProductionFiles": changed_files,
                        "changedCount": len(changed_files),
                        "changedTestFiles": changed_test_files,
                        "changedTestCount": len(changed_test_files),
                        "L1_buildPassed": l1_ok,
                        "L2_codeIntegrationPassed": l2_ok,
                        "artifactsDir": str(out_dir.relative_to(ROOT)).replace("\\", "/"),
                    })
                    _write_summary(args.output, run_id, args.model, args.effort, results)
                    print(
                        f"[w{worker_idx} {len(results)}/{total_expected}] {proj}/{tid}: "
                        f"L1={l1_ok} L2={l2_ok} files={len(changed_files)} dur={duration}s",
                        flush=True,
                    )
                if cand_dir.exists():
                    try:
                        rmtree_force(cand_dir)
                    except PermissionError:
                        pass
            finally:
                task_q.task_done()

    try:
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = [pool.submit(_run_one, idx) for idx in range(workers)]
            for fut in futs:
                fut.result()

        summary = _write_summary(args.output, run_id, args.model, args.effort, results)
        print(json.dumps({
            "runId": run_id,
            "tasksCount": summary["tasksCount"],
            "l1PassedCount": summary["l1PassedCount"],
            "l2PassedCount": summary["l2PassedCount"],
        }, indent=2))
        return 0
    finally:
        if stage_root.exists():
            try:
                rmtree_force(stage_root)
            except PermissionError:
                pass
        ltb_eval = Path(r"D:\ltb_android_eval")
        if ltb_eval.exists() and not any(ltb_eval.iterdir()):
            ltb_eval.rmdir()


if __name__ == "__main__":
    raise SystemExit(main())
