#!/usr/bin/env python3
from __future__ import annotations

import argparse
import contextlib
import fcntl
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse
import uuid
from pathlib import Path
from typing import Any

from run_android_semantics import (
    case_steps,
    code_generation_metric,
    evaluate_ui_interactions,
    semantic_checks,
    sha256,
    ui_verification_summary,
)

ROOT_SCRIPTS = Path(__file__).resolve().parents[5] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_checkpoints import score_checkpoints  # noqa: E402

HDC = os.environ.get("HDC_BIN") or os.environ.get("HDC") or str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc")
TARGET = os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or "127.0.0.1:10178"
HVIGOR = os.environ.get("HVIGORW", "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw")
OHOS_SDK = os.environ.get("OHOS_BASE_SDK_HOME") or os.environ.get("DEVECO_SDK_HOME") or str(Path.home() / "Library/OpenHarmony/Sdk")
JAVA_HOME = os.environ.get("JAVA_HOME") or "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home"

CHUNK = "LTB_RUNTIME_CHUNK:"
ACK = "LTB_ACK:"


def hdc(*parts: str, timeout: int = 60, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", TARGET, *parts], text=True, capture_output=True, timeout=timeout, check=check)


def bundle_name(project: Path) -> str:
    source = (project / "AppScope/app.json5").read_text()
    try:
        value = json.loads(source)["app"]["bundleName"]
        if isinstance(value, str) and value:
            return value
    except (json.JSONDecodeError, KeyError, TypeError):
        pass
    match = re.search(r'["\']?bundleName["\']?\s*:\s*["\']([^"\']+)', source)
    if not match:
        raise RuntimeError("bundleName missing")
    return match.group(1)


def source_inventory(project: Path) -> list[dict[str, Any]]:
    return [
        {"path": str(path.relative_to(project)), "sha256": sha256(path), "bytes": path.stat().st_size}
        for path in sorted((project / "entry/src/main/ets").rglob("*.ets"))
    ]


def prepare(project: Path, migration: Path, contract: dict[str, Any], temporary: Path) -> None:
    shutil.copytree(project, temporary, ignore=shutil.ignore_patterns("build", ".hvigor", "oh_modules"))
    evaluator = temporary / "entry/src/main/ets/evaluator"
    evaluator.mkdir(parents=True, exist_ok=True)
    shutil.copy2(migration / "arkts/evaluator/RuntimeHarness.ets", evaluator / "RuntimeHarness.ets")
    cases = {case["key"]: {"given": case["given"], "event": case["event"]} for case in contract["cases"]}
    encoded = json.dumps(json.dumps(cases, separators=(",", ":"), ensure_ascii=False), ensure_ascii=False)
    (evaluator / "CaseData.ets").write_text(
        "export const CASES: Record<string, Object> = JSON.parse(" + encoded + ") as Record<string, Object>;\n"
    )
    shutil.copy2(
        migration / "arkts/evaluator/EntryAbility.evaluator.ets",
        temporary / "entry/src/main/ets/entryability/EntryAbility.ets",
    )


def build(temporary: Path, log_path: Path) -> tuple[Path, dict[str, Any]]:
    env = os.environ.copy()
    env["OHOS_BASE_SDK_HOME"] = OHOS_SDK
    env["DEVECO_SDK_HOME"] = OHOS_SDK
    env["JAVA_HOME"] = JAVA_HOME
    command = [HVIGOR, "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"]
    run = subprocess.run(command, cwd=temporary, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(run.stdout)
    if run.returncode != 0:
        raise RuntimeError(f"hvigor failed; see {log_path}")
    haps = sorted((temporary / "entry/build").rglob("*.hap"))
    if not haps:
        raise RuntimeError("hvigor produced no HAP")
    hap = haps[-1]
    return hap, {"name": hap.name, "sha256": sha256(hap), "bytes": hap.stat().st_size, "cleanedAfterRecording": True}


def resolve_template(template: str, step: dict[str, Any]) -> str:
    return re.sub(
        r"\{([A-Za-z0-9_]+)\}",
        lambda m: "" if step.get(m.group(1)) is None else str(step.get(m.group(1))),
        template,
    )


def wait_for_ack(token: str, timeout: float = 15.0) -> None:
    prefix = f"{ACK}{token}:"
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        logs = hdc("shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False).stdout
        for line in logs.splitlines():
            if prefix not in line:
                continue
            status = line.split(prefix, 1)[1].strip()
            if status == "OK":
                return
            raise RuntimeError(f"device ack error ({token}): {status}")
        time.sleep(0.1)
    raise RuntimeError(f"timed out waiting for LTB_ACK {token}")


def wait_for_episode_chunks(key: str, evidence_dir: Path, wait: float = 25.0) -> dict[str, Any]:
    deadline = time.monotonic() + wait
    last_hilog = ""
    while time.monotonic() < deadline:
        logs = hdc("shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False)
        last_hilog = logs.stdout + logs.stderr
        chunks: dict[int, str] = {}
        total: int | None = None
        for line in logs.stdout.splitlines():
            if CHUNK not in line:
                continue
            parts = line.split(CHUNK, 1)[1].strip().split(":", 3)
            if len(parts) != 4 or parts[0] != key:
                continue
            try:
                idx, cand_total = int(parts[1]), int(parts[2])
            except ValueError:
                continue
            if total is None or total == cand_total:
                total = cand_total
                chunks[idx] = parts[3]
        if total is not None and len(chunks) == total:
            (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
            raw_json = urllib.parse.unquote("".join(chunks[i] for i in range(total)))
            return json.loads(raw_json)
        time.sleep(0.25)
    (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
    raise RuntimeError(f"API23 runtime episode timed out waiting for chunks ({key})")


def dump_layout(
    remote_path: str = "/data/local/tmp/ltb_layout.json",
    evidence_path: Path | None = None,
) -> dict[str, Any]:
    res = hdc("shell", f"uitest dumpLayout -p {remote_path}", timeout=30, check=False)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip() or "uitest dumpLayout failed")
    cat = hdc("shell", f"cat {remote_path}", timeout=30, check=False)
    if cat.returncode != 0 or not cat.stdout.strip():
        raise RuntimeError((cat.stdout + cat.stderr).strip() or "failed reading layout json")
    if evidence_path is not None:
        evidence_path.write_text(cat.stdout)
    return json.loads(cat.stdout)


def _parse_bounds(bounds: str) -> tuple[int, int, int, int] | None:
    nums = [int(n) for n in re.findall(r"-?\d+", bounds)]
    if len(nums) != 4:
        return None
    left, top, right, bottom = nums
    if right <= left or bottom <= top:
        return None
    return left, top, right, bottom


def is_soft_keyboard_visible(tree: dict[str, Any]) -> bool:
    def walk(node: Any) -> bool:
        if not isinstance(node, dict):
            return False
        attrs = node.get("attributes")
        if isinstance(attrs, dict):
            if str(attrs.get("type", "")) == "Keyboard":
                return True
            if "inputmethod" in str(attrs.get("bundleName", "")).lower():
                return True
            for k in ("bundleName", "id", "key", "type"):
                val = str(attrs.get(k, "")).lower()
                if any(tok in val for tok in ("inputmethod", "softkeyboard")):
                    return True
        return any(walk(child) for child in node.get("children", []))

    return walk(tree)


def dismiss_soft_keyboard_if_visible() -> bool:
    tree = dump_layout()
    if not is_soft_keyboard_visible(tree):
        return False
    hdc("shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
    time.sleep(0.2)
    return True


def find_node_info(tree: dict[str, Any], target_id: str) -> tuple[int, int, str, bool] | None:
    def walk(node: Any) -> tuple[int, int, str, bool] | None:
        if not isinstance(node, dict):
            return None
        attrs = node.get("attributes")
        if isinstance(attrs, dict) and attrs.get("id") == target_id:
            parsed = _parse_bounds(str(attrs.get("bounds", "")))
            if parsed is not None:
                left, top, right, bottom = parsed
                enabled = str(attrs.get("enabled", "true")).lower() != "false"
                return (left + right) // 2, (top + bottom) // 2, str(attrs.get("text", "")), enabled
        for child in node.get("children", []):
            hit = walk(child)
            if hit is not None:
                return hit
        return None

    return walk(tree)


def locate_with_scroll_info(
    target_id: str,
    evidence_path: Path | None = None,
) -> tuple[int, int, str, bool] | None:
    tree = dump_layout(evidence_path=evidence_path)
    hit = find_node_info(tree, target_id)
    if hit is not None:
        return hit
    if is_soft_keyboard_visible(tree):
        hdc("shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
        time.sleep(0.2)
        tree_kb = dump_layout(evidence_path=evidence_path)
        hit = find_node_info(tree_kb, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc("shell", "uitest uiInput swipe 540 1600 540 700 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_down = dump_layout(evidence_path=evidence_path)
        hit = find_node_info(tree_down, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc("shell", "uitest uiInput swipe 540 700 540 1800 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_up = dump_layout(evidence_path=evidence_path)
        hit = find_node_info(tree_up, target_id)
        if hit is not None:
            return hit
    return None


def perform_ui_action(
    step_name: str,
    spec: dict[str, Any],
    step: dict[str, Any],
    ui_interactions: list[dict[str, Any]],
    visual_delay_ms: int,
    evidence_path: Path | None = None,
) -> bool:
    atype = spec["type"]
    if atype in ("click", "longClick"):
        mode = "arkts_uitest_touch" if atype == "click" else "arkts_uitest_long_press"
        target_id = resolve_template(spec["targetId"], step)
        info = locate_with_scroll_info(target_id, evidence_path=evidence_path)
        if info is None:
            ui_interactions.append(
                {"step": step_name, "mode": mode, "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy, _, enabled = info
        if not enabled:
            ui_interactions.append(
                {
                    "step": step_name,
                    "mode": mode,
                    "targetId": target_id,
                    "found": True,
                    "performed": False,
                    "reason": "disabled",
                }
            )
            return False
        cmd = "click" if atype == "click" else "longClick"
        hdc("shell", f"uitest uiInput {cmd} {cx} {cy}", timeout=20, check=False)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": mode,
                "targetId": target_id,
                "found": True,
                "performed": True,
                "x": cx,
                "y": cy,
            }
        )
        return True

    if atype == "optionalClick":
        when_field = spec["whenField"]
        if step.get(when_field) is None:
            return True
        return perform_ui_action(
            step_name,
            {"type": "click", "targetId": spec["targetId"]},
            step,
            ui_interactions,
            visual_delay_ms,
            evidence_path=evidence_path,
        )

    if atype == "inputText":
        target_id = resolve_template(spec["targetId"], step)
        text = str(step.get(spec["field"], ""))
        info = locate_with_scroll_info(target_id, evidence_path=evidence_path)
        if info is None:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_input", "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy, current_text, enabled = info
        if not enabled:
            ui_interactions.append(
                {
                    "step": step_name,
                    "mode": "arkts_uitest_input",
                    "targetId": target_id,
                    "found": True,
                    "performed": False,
                    "reason": "disabled",
                }
            )
            return False
        text_to_type = text
        if text and current_text and text.startswith(current_text):
            text_to_type = text[len(current_text):]
        elif text and current_text:
            hdc("shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
            time.sleep(0.1)
            hdc("shell", "uitest uiInput keyEvent 2072 2017", timeout=20, check=False)
            time.sleep(0.06)
            hdc("shell", "uitest uiInput keyEvent 2055", timeout=20, check=False)
            time.sleep(0.08)
        hdc("shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
        time.sleep(0.12)
        if text_to_type:
            segments = text_to_type.split("\n")
            for idx, seg in enumerate(segments):
                words = seg.split(" ")
                for w_idx, word in enumerate(words):
                    if word:
                        hdc("shell", f"uitest uiInput text {shlex.quote(word)}", timeout=20, check=False)
                        time.sleep(0.06)
                    if w_idx < len(words) - 1:
                        hdc("shell", "uitest uiInput keyEvent 2050", timeout=20, check=False)
                        time.sleep(0.04)
                if idx < len(segments) - 1:
                    hdc("shell", "uitest uiInput keyEvent 2054", timeout=20, check=False)
                    time.sleep(0.08)
        dismiss_soft_keyboard_if_visible()
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": "arkts_uitest_input",
                "targetId": target_id,
                "found": True,
                "performed": True,
                "x": cx,
                "y": cy,
                "textLength": len(text),
            }
        )
        return True

    if atype == "key":
        key_name = spec["keyCode"]
        focus_id = resolve_template(spec["focusTargetId"], step) if spec.get("focusTargetId") else None
        if focus_id:
            info = locate_with_scroll_info(focus_id, evidence_path=evidence_path)
            if info is None:
                ui_interactions.append(
                    {
                        "step": step_name,
                        "mode": "arkts_uitest_key",
                        "targetId": focus_id,
                        "keyCode": key_name,
                        "found": False,
                        "performed": False,
                    }
                )
                return False
            hdc("shell", f"uitest uiInput click {info[0]} {info[1]}", timeout=20, check=False)
            time.sleep(0.1)
        elif key_name == "BACK":
            dismiss_soft_keyboard_if_visible()
        code_arg = "Back" if key_name == "BACK" else ("2055" if key_name == "DEL" else key_name)
        hdc("shell", f"uitest uiInput keyEvent {code_arg}", timeout=20, check=False)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_key", "keyCode": key_name, "found": True, "performed": True}
        )
        return True

    if atype == "sequence":
        for sub in spec.get("actions", []):
            if not perform_ui_action(step_name, sub, step, ui_interactions, visual_delay_ms, evidence_path=evidence_path):
                return False
        return True

    raise ValueError(f"Unsupported uiAction type: {atype}")


def read_real_ui_episode(
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    visual_delay_ms: int,
    evidence_dir: Path,
) -> dict[str, Any]:
    evidence_dir.mkdir(parents=True, exist_ok=True)
    key = case["key"]
    hdc("shell", "aa", "force-stop", bundle, check=False)
    time.sleep(0.3)
    hdc("shell", "hilog", "-r", check=False)

    mount_tok = uuid.uuid4().hex[:12]
    start = hdc(
        "shell",
        "aa",
        "start",
        "-a",
        "EntryAbility",
        "-b",
        bundle,
        "--ps",
        "ltbAction",
        "mount",
        "--ps",
        "ltbCase",
        key,
        "--ps",
        "ltbToken",
        mount_tok,
        check=False,
    )
    start_text = start.stdout + start.stderr
    (evidence_dir / f"{key}.start.txt").write_text(start_text)
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError(start_text.strip() or "ability start mount failed")
    wait_for_ack(mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    ui_interactions: list[dict[str, Any]] = []
    dispatched: list[dict[str, str]] = []
    steps = case_steps(case)
    for idx, step in enumerate(steps):
        step_name = step["name"]
        dispatched.append({"name": step_name})
        action_spec = ui_actions.get(step_name)
        if action_spec is not None:
            perform_ui_action(
                step_name,
                action_spec,
                step,
                ui_interactions,
                visual_delay_ms,
                evidence_path=evidence_dir / f"{key}.{step_name}.layout.json",
            )
        else:
            tok = uuid.uuid4().hex[:12]
            res = hdc(
                "shell",
                "aa",
                "start",
                "-a",
                "EntryAbility",
                "-b",
                bundle,
                "--ps",
                "ltbAction",
                "dispatch",
                "--ps",
                "ltbCase",
                key,
                "--ps",
                "ltbStepIdx",
                str(idx),
                "--ps",
                "ltbToken",
                tok,
                check=False,
            )
            if res.returncode != 0 or "successfully" not in res.stdout:
                raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch step {idx} failed")
            wait_for_ack(tok)
            if visual_delay_ms > 0:
                time.sleep(visual_delay_ms / 1000.0)

    fin_tok = uuid.uuid4().hex[:12]
    fin = hdc(
        "shell",
        "aa",
        "start",
        "-a",
        "EntryAbility",
        "-b",
        bundle,
        "--ps",
        "ltbAction",
        "finish",
        "--ps",
        "ltbCase",
        key,
        "--ps",
        "ltbToken",
        fin_tok,
        check=False,
    )
    if fin.returncode != 0 or "successfully" not in fin.stdout:
        raise RuntimeError((fin.stdout + fin.stderr).strip() or "finishStep start failed")
    wait_for_ack(fin_tok)
    episode = wait_for_episode_chunks(key, evidence_dir)
    episode["uiInteractionMode"] = "real_ui"
    episode["dispatched"] = dispatched
    episode["uiInteractions"] = ui_interactions
    return episode


def read_episode(bundle: str, key: str, evidence_dir: Path) -> dict[str, Any]:
    evidence_dir.mkdir(parents=True, exist_ok=True)
    failures: list[str] = []
    for attempt in range(1, 4):
        hdc("shell", "aa", "force-stop", bundle, check=False)
        time.sleep(0.5)
        hdc("shell", "hilog", "-r", check=False)
        start = hdc("shell", "aa", "start", "-a", "EntryAbility", "-b", bundle, "--ps", "ltbCase", key, check=False)
        start_text = start.stdout + start.stderr
        (evidence_dir / f"{key}.start.attempt{attempt}.txt").write_text(start_text)
        (evidence_dir / f"{key}.start.txt").write_text(start_text)
        if start.returncode != 0 or "successfully" not in start.stdout:
            failures.append(start_text.strip() or "ability start failed")
            time.sleep(1)
            continue
        try:
            return wait_for_episode_chunks(key, evidence_dir)
        except RuntimeError as exc:
            failures.append(f"attempt {attempt}: {exc}")
    raise RuntimeError(f"API23 runtime episode failed for {key}: {'; '.join(failures)}")


def run(project: Path, role: str, output: Path) -> int:
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if ui_mode == "real_ui" else 0

    sources = source_inventory(project)
    bundle = bundle_name(project)
    rows: list[dict[str, Any]] = []
    episodes: dict[str, Any] = {}
    artifact: dict[str, Any] | None = None
    error = ""
    api_level: int | None = None
    software = ""
    installed = False
    temporary_root = Path(tempfile.mkdtemp(prefix=f"ltb-signal08-arkts-{role}-"))
    temporary = temporary_root / "project"
    hilog_dir = output.with_suffix(".hilog")
    externally_locked = os.environ.get("LTB_ARKTS_DEVICE_LOCK_HELD") == "1"
    lock_context = contextlib.nullcontext(None) if externally_locked else open("/tmp/long-term-benchmark-arkts-device.lock", "a+")
    with lock_context as lock:
        if lock is not None:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            if shutil.disk_usage(project).free < 8 * 1024 ** 3:
                raise RuntimeError("refusing ArkTS build below 8 GiB free")
            prepare(project, migration, contract, temporary)
            hap, artifact = build(temporary, migration / f"provenance/build-logs/arkts-{role}.log")
            api_level = int(hdc("shell", "param", "get", "const.ohos.apiversion").stdout.strip())
            software = hdc("shell", "param", "get", "const.product.software.version", check=False).stdout.strip()
            if api_level != 23:
                raise RuntimeError(f"expected OpenHarmony API 23, found {api_level}")
            install = hdc("install", "-r", str(hap), timeout=120, check=False)
            if install.returncode != 0 or "successfully" not in install.stdout:
                raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                try:
                    if ui_mode == "real_ui":
                        episode = read_real_ui_episode(bundle, case, ui_actions, visual_delay_ms, hilog_dir)
                    else:
                        episode = read_episode(bundle, case["key"], hilog_dir)
                    episodes[case["caseId"]] = episode
                    values = semantic_checks(case["key"], episode)
                    invariant_checks = [
                        {
                            "invariant": text,
                            "passed": values[index],
                            "evidence": {
                                "before": episode.get("before"),
                                "checkpoint": episode.get("checkpoint"),
                                "after": episode.get("after"),
                            },
                        }
                        for index, text in enumerate(case["invariants"])
                    ]
                    ui_ok, ui_rows, expected_ui_steps = evaluate_ui_interactions(case, episode, ui_mode, ui_actions)
                    bound = (
                        episode.get("given") == case["given"]
                        and episode.get("event") == case["event"]
                        and episode.get("givenEstablished") is True
                        and episode.get("pageOwnerId") == "Index:PasskeyPageOwner"
                        and episode.get("commonEntryObserved") is True
                        and episode.get("transitionExecuted") is True
                        and episode.get("storageReopened") is True
                        and bool(episode.get("productionCalls"))
                    )
                    passed = bound and all(values) and all(item["passed"] for item in invariant_checks) and ui_ok
                    row: dict[str, Any] = {
                        "caseId": case["caseId"],
                        "key": case["key"],
                        "traceDigest": case["traceDigest"],
                        "status": "pass" if passed else "fail",
                        "productionSources": sources,
                        "observed": episode.get("observed"),
                        "checkpoints": [
                            {"label": "before", "state": episode.get("before")},
                            {"label": "held", "state": episode.get("checkpoint")},
                            {"label": "after", "state": episode.get("after")},
                        ],
                        "invariantChecks": invariant_checks,
                        "runtimeBoundaryChecks": {
                            "canonicalInputBound": bound,
                            "uiInteractionMode": ui_mode,
                            "uiInteractionsPassed": ui_ok,
                            "expectedUiSteps": expected_ui_steps,
                            "pageOwnerId": episode.get("pageOwnerId"),
                            "productionCalls": episode.get("productionCalls"),
                        },
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    if ui_mode == "real_ui":
                        row["uiInteractionMode"] = "real_ui"
                        row["uiInteractions"] = ui_rows
                    rows.append(row)
                except (RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
                    row = {
                        "caseId": case["caseId"],
                        "key": case["key"],
                        "traceDigest": case["traceDigest"],
                        "status": "not_scored",
                        "reason": str(failure),
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    rows.append(row)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
            error = str(failure)
            rows = []
            for case in contract["cases"]:
                row = {
                    "caseId": case["caseId"],
                    "key": case["key"],
                    "traceDigest": case["traceDigest"],
                    "status": "not_scored",
                    "reason": error,
                }
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                rows.append(row)
        finally:
            if installed:
                hdc("shell", "aa", "force-stop", bundle, check=False)
                hdc("uninstall", bundle, check=False)
            shutil.rmtree(temporary_root, ignore_errors=True)

    raw = output.with_suffix(".raw.json")
    raw.parent.mkdir(parents=True, exist_ok=True)
    raw.write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "taskId": contract["taskId"],
                "platform": "arkts",
                "role": role,
                "uiInteractionMode": ui_mode,
                "target": TARGET,
                "episodes": episodes,
                "error": error or None,
            },
            indent=2,
        )
        + "\n"
    )
    count = lambda status: sum(row["status"] == status for row in rows)
    hilog_artifacts = [
        {"path": str(path.relative_to(output.parent)), "sha256": sha256(path), "bytes": path.stat().st_size}
        for path in sorted(hilog_dir.glob("*"))
        if path.is_file()
    ]
    semantic_payload: dict[str, Any] = {
        "passed": count("pass"),
        "failed": count("fail"),
        "notScored": count("not_scored"),
        "total": len(rows),
        "cases": rows,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps
    ui_telemetry = ui_verification_summary(rows, ui_mode, ui_actions)
    report: dict[str, Any] = {
        "schemaVersion": 1,
        "taskId": contract["taskId"],
        "platform": "arkts",
        "role": role,
        "uiInteractionMode": ui_mode,
        "codeGeneration": code_generation_metric(sources, role, output),
        "observationMode": "runtime_state_transition",
        "runtime": "OpenHarmony API23 EntryAbility and mounted ArkUI Index page owner",
        "compile": {"passed": artifact is not None, "artifacts": [] if artifact is None else [artifact]},
        "semantic": semantic_payload,
        "uiVerification": ui_telemetry,
        "diagnostics": {
            "adapter": "ready" if not error and count("not_scored") == 0 else "unavailable",
            "transport": "hdc_entryability_hilog",
            "uiInteractionMode": ui_mode,
            "target": TARGET,
            "apiLevel": api_level,
            "softwareVersion": software,
            "sourceObserver": False,
            "rawEvidence": {"path": raw.name, "sha256": sha256(raw), "bytes": raw.stat().st_size},
            "rawHilog": hilog_artifacts,
        },
    }
    output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    raise SystemExit(run(args.project.resolve(), args.role, args.output.resolve()))
