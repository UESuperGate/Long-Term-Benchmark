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
import tempfile
import time
import urllib.parse
import uuid
from pathlib import Path
from typing import Any

from run_android_semantics import (
    build_semantic_payload,
    code_generation_metric,
    semantic_checks,
    sha256,
    verify_real_ui,
)

HDC = os.environ.get("HDC_BIN") or os.environ.get("HDC") or str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc")
TARGET = os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or "127.0.0.1:10178"
HVIGOR = os.environ.get("HVIGORW", "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw")
CHUNK = "LTB_RUNTIME_CHUNK:"
ACK = "LTB_ACK:"


def hdc(target: str, *parts: str, timeout: int = 60, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", target, *parts], text=True, capture_output=True, timeout=timeout, check=check)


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
    env["OHOS_BASE_SDK_HOME"] = os.environ.get("OHOS_BASE_SDK_HOME", str(Path.home() / "Library/OpenHarmony/Sdk"))
    env["JAVA_HOME"] = "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home"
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


def wait_for_ack(target: str, token: str, timeout: float = 15.0) -> None:
    prefix = f"{ACK}{token}:"
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        logs = hdc(target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False).stdout
        for line in logs.splitlines():
            if prefix not in line:
                continue
            status = line.split(prefix, 1)[1].strip()
            if status == "OK":
                return
            raise RuntimeError(f"device ack error ({token}): {status}")
        time.sleep(0.1)
    raise RuntimeError(f"timed out waiting for LTB_ACK {token}")


def wait_for_episode_chunks(
    target: str, key: str, evidence_dir: Path, wait: float = 25.0
) -> dict[str, Any] | None:
    deadline = time.monotonic() + wait
    last_hilog = ""
    while time.monotonic() < deadline:
        logs = hdc(target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False)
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
                idx, candidate_total = int(parts[1]), int(parts[2])
            except ValueError:
                continue
            if total is None or total == candidate_total:
                total = candidate_total
                chunks[idx] = parts[3]
        if total is not None and len(chunks) == total:
            evidence_dir.mkdir(parents=True, exist_ok=True)
            (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
            raw = "".join(chunks[i] for i in range(total))
            decoded = urllib.parse.unquote(raw)
            return json.loads(decoded)
        time.sleep(0.25)
    evidence_dir.mkdir(parents=True, exist_ok=True)
    (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
    return None


def dump_layout(target: str, remote_path: str = "/data/local/tmp/ltb_layout.json") -> dict[str, Any]:
    res = hdc(target, "shell", f"uitest dumpLayout -p {remote_path}", timeout=30, check=False)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip() or "uitest dumpLayout failed")
    cat = hdc(target, "shell", f"cat {remote_path}", timeout=30, check=False)
    if cat.returncode != 0 or not cat.stdout.strip():
        raise RuntimeError((cat.stdout + cat.stderr).strip() or "failed reading layout json")
    return json.loads(cat.stdout)


def _parse_bounds(bounds: str) -> tuple[int, int, int, int] | None:
    nums = [int(n) for n in re.findall(r"-?\d+", bounds)]
    if len(nums) != 4:
        return None
    l, t, r, b = nums
    if r <= l or b <= t:
        return None
    return l, t, r, b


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
        for child in node.get("children", []):
            if walk(child):
                return True
        return False

    return walk(tree)


def dismiss_soft_keyboard_if_visible(target: str) -> bool:
    tree = dump_layout(target)
    if not is_soft_keyboard_visible(tree):
        return False
    hdc(target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
    time.sleep(0.2)
    return True


def find_node_bounds_and_text(tree: dict[str, Any], target_id: str) -> tuple[int, int, int, int, str] | None:
    def walk(node: Any) -> tuple[int, int, int, int, str] | None:
        if not isinstance(node, dict):
            return None
        attrs = node.get("attributes")
        if isinstance(attrs, dict) and attrs.get("id") == target_id:
            parsed = _parse_bounds(str(attrs.get("bounds", "")))
            if parsed is not None:
                l, t, r, b = parsed
                return l, t, r, b, str(attrs.get("text", ""))
        for child in node.get("children", []):
            hit = walk(child)
            if hit is not None:
                return hit
        return None

    return walk(tree)


def locate_with_scroll_bounds(target: str, target_id: str) -> tuple[int, int, int, int, str] | None:
    tree = dump_layout(target)
    hit = find_node_bounds_and_text(tree, target_id)
    if hit is not None:
        return hit
    if is_soft_keyboard_visible(tree):
        hdc(target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
        time.sleep(0.2)
        tree_kb = dump_layout(target)
        hit = find_node_bounds_and_text(tree_kb, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 1950 540 1450 600", timeout=20, check=False)
        time.sleep(0.25)
        tree2 = dump_layout(target)
        hit = find_node_bounds_and_text(tree2, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 1450 540 1950 600", timeout=20, check=False)
        time.sleep(0.25)
        tree3 = dump_layout(target)
        hit = find_node_bounds_and_text(tree3, target_id)
        if hit is not None:
            return hit
    return None


def locate_with_scroll_info(target: str, target_id: str) -> tuple[int, int, str] | None:
    hit = locate_with_scroll_bounds(target, target_id)
    if hit is None:
        return None
    l, t, r, b, txt = hit
    return (l + r) // 2, (t + b) // 2, txt


def locate_with_scroll(target: str, target_id: str) -> tuple[int, int] | None:
    hit = locate_with_scroll_info(target, target_id)
    return (hit[0], hit[1]) if hit is not None else None


def resolve_direction(spec: dict[str, Any], step: dict[str, Any]) -> str:
    field = spec.get("directionField")
    if field:
        return spec.get("trueDirection", "up") if bool(step.get(field)) else spec.get("falseDirection", "down")
    return str(spec.get("direction", "left"))


def perform_ui_action(
    target: str,
    step_name: str,
    spec: dict[str, Any],
    step: dict[str, Any],
    ui_interactions: list[dict[str, Any]],
    visual_delay_ms: int,
) -> bool:
    atype = spec["type"]
    if atype == "click":
        target_id = resolve_template(spec["targetId"], step)
        pos = locate_with_scroll(target, target_id)
        if pos is None:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_touch", "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy = pos
        res = hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
        if res.returncode != 0:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_touch", "targetId": target_id, "found": True, "performed": False, "x": cx, "y": cy}
            )
            return False
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_touch", "targetId": target_id, "found": True, "performed": True, "x": cx, "y": cy}
        )
        return True

    if atype == "inputText":
        target_id = resolve_template(spec["targetId"], step)
        raw_val = step.get(spec["field"])
        text = "" if raw_val is None else str(raw_val)
        info = locate_with_scroll_info(target, target_id)
        if info is None:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_input", "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy, current_text = info
        text_to_type = text
        if text and current_text and text.startswith(current_text):
            text_to_type = text[len(current_text):]
        elif text and current_text:
            hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
            time.sleep(0.1)
            hdc(target, "shell", "uitest uiInput keyEvent 2072 2017", timeout=20, check=False)
            time.sleep(0.06)
            hdc(target, "shell", "uitest uiInput keyEvent 2055", timeout=20, check=False)
            time.sleep(0.08)
        hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
        time.sleep(0.12)
        if text_to_type:
            segments = text_to_type.split("\n")
            for idx, seg in enumerate(segments):
                words = seg.split(" ")
                for w_idx, word in enumerate(words):
                    if word:
                        hdc(target, "shell", f"uitest uiInput text {shlex.quote(word)}", timeout=20, check=False)
                        time.sleep(0.06)
                    if w_idx < len(words) - 1:
                        hdc(target, "shell", "uitest uiInput keyEvent 2050", timeout=20, check=False)
                        time.sleep(0.04)
                if idx < len(segments) - 1:
                    hdc(target, "shell", "uitest uiInput keyEvent 2054", timeout=20, check=False)
                    time.sleep(0.08)
        dismiss_soft_keyboard_if_visible(target)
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

    if atype == "clickOrInputThenClick":
        target_id = resolve_template(spec["targetId"], step)
        if locate_with_scroll(target, target_id) is not None:
            return perform_ui_action(
                target, step_name, {"type": "click", "targetId": target_id}, step, ui_interactions, visual_delay_ms
            )
        if not perform_ui_action(
            target,
            step_name,
            {"type": "inputText", "targetId": spec["inputTargetId"], "field": spec["field"]},
            step,
            ui_interactions,
            visual_delay_ms,
        ):
            return False
        return perform_ui_action(
            target,
            step_name,
            {"type": "click", "targetId": spec["submitTargetId"]},
            step,
            ui_interactions,
            visual_delay_ms,
        )

    if atype in ("swipe", "drag"):
        target_id = resolve_template(spec["targetId"], step)
        mode = "arkts_uitest_swipe" if atype == "swipe" else "arkts_uitest_drag"
        hit = locate_with_scroll_bounds(target, target_id)
        if hit is None:
            ui_interactions.append(
                {"step": step_name, "mode": mode, "targetId": target_id, "found": False, "performed": False}
            )
            return False
        l, t, r, b, _ = hit
        direction = resolve_direction(spec, step)
        if direction == "left":
            x1, x2 = l + int((r - l) * 0.80), l + int((r - l) * 0.20)
            y1 = y2 = (t + b) // 2
        elif direction == "right":
            x1, x2 = l + int((r - l) * 0.20), l + int((r - l) * 0.80)
            y1 = y2 = (t + b) // 2
        elif direction == "up":
            x1 = x2 = (l + r) // 2
            y1, y2 = t + int((b - t) * 0.75), t + int((b - t) * 0.15)
        else:
            x1 = x2 = (l + r) // 2
            y1, y2 = t + int((b - t) * 0.25), t + int((b - t) * 0.85)
        res = hdc(target, "shell", f"uitest uiInput swipe {x1} {y1} {x2} {y2} 600", timeout=20, check=False)
        if res.returncode != 0:
            ui_interactions.append(
                {
                    "step": step_name,
                    "mode": mode,
                    "targetId": target_id,
                    "direction": direction,
                    "found": True,
                    "performed": False,
                    "startX": x1,
                    "startY": y1,
                    "endX": x2,
                    "endY": y2,
                }
            )
            return False
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": mode,
                "targetId": target_id,
                "direction": direction,
                "found": True,
                "performed": True,
                "startX": x1,
                "startY": y1,
                "endX": x2,
                "endY": y2,
            }
        )
        return True

    if atype == "key":
        key_name = spec["keyCode"]
        focus_id = resolve_template(spec["focusTargetId"], step) if spec.get("focusTargetId") else None
        if focus_id:
            pos = locate_with_scroll(target, focus_id)
            if pos is None:
                ui_interactions.append(
                    {"step": step_name, "mode": "arkts_uitest_key", "targetId": focus_id, "keyCode": key_name, "found": False, "performed": False}
                )
                return False
            hdc(target, "shell", f"uitest uiInput click {pos[0]} {pos[1]}", timeout=20, check=False)
            time.sleep(0.1)
        elif key_name == "BACK":
            dismiss_soft_keyboard_if_visible(target)
        code_arg = "Back" if key_name == "BACK" else ("2055" if key_name == "DEL" else key_name)
        hdc(target, "shell", f"uitest uiInput keyEvent {code_arg}", timeout=20, check=False)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_key", "keyCode": key_name, "found": True, "performed": True}
        )
        return True

    if atype == "sequence":
        for sub in spec.get("actions", []):
            if not perform_ui_action(target, step_name, sub, step, ui_interactions, visual_delay_ms):
                return False
        return True

    raise ValueError(f"Unsupported uiAction type: {atype}")


def read_real_ui_episode(
    target: str,
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    visual_delay_ms: int,
    evidence_dir: Path,
) -> dict[str, Any]:
    key = case["key"]
    evidence_dir.mkdir(parents=True, exist_ok=True)
    hdc(target, "shell", "aa", "force-stop", bundle, check=False)
    time.sleep(0.3)
    hdc(target, "shell", "hilog", "-r", check=False)

    mount_tok = uuid.uuid4().hex[:12]
    start = hdc(
        target,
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
    (evidence_dir / f"{key}.start.txt").write_text(start.stdout + start.stderr)
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start mount failed")
    wait_for_ack(target, mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    event = case["event"]
    step_name = event["name"]
    ui_interactions: list[dict[str, Any]] = []
    dispatched = [{"name": step_name}]
    action_spec = ui_actions.get(step_name)
    if action_spec is not None:
        perform_ui_action(target, step_name, action_spec, event, ui_interactions, visual_delay_ms)
    else:
        tok = uuid.uuid4().hex[:12]
        res = hdc(
            target,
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
            "ltbToken",
            tok,
            check=False,
        )
        if res.returncode != 0 or "successfully" not in res.stdout:
            raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch {step_name} failed")
        wait_for_ack(target, tok)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)

    fin_tok = uuid.uuid4().hex[:12]
    fin = hdc(
        target,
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
    episode = wait_for_episode_chunks(target, key, evidence_dir, wait=25.0)
    if episode is None:
        raise RuntimeError(f"API23 runtime episode failed for {key}: no runtime episode emitted in finishStep")
    episode["uiInteractionMode"] = "real_ui"
    episode["dispatched"] = dispatched
    episode["uiInteractions"] = ui_interactions
    return episode


def run(
    project: Path,
    role: str,
    output: Path,
    target: str = TARGET,
    visual_delay_ms: int | None = None,
) -> int:
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode") or "real_ui"
    ui_actions = bindings.get("uiActions", {})
    delay_ms = (
        visual_delay_ms
        if visual_delay_ms is not None
        else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if ui_mode == "real_ui" else 0)
    )
    sources = source_inventory(project)
    bundle = bundle_name(project)
    rows: list[dict[str, Any]] = []
    episodes: dict[str, Any] = {}
    artifact: dict[str, Any] | None = None
    error = ""
    api_level: int | None = None
    software = ""
    installed = False
    temporary_root = Path(tempfile.mkdtemp(prefix=f"ltb-signal09-arkts-{role}-"))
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
            api_level = int(hdc(target, "shell", "param", "get", "const.ohos.apiversion").stdout.strip())
            software = hdc(target, "shell", "param", "get", "const.product.software.version", check=False).stdout.strip()
            if api_level != 23:
                raise RuntimeError(f"expected OpenHarmony API 23, found {api_level}")
            install = hdc(target, "install", "-r", str(hap), timeout=120, check=False)
            if install.returncode != 0 or "successfully" not in install.stdout:
                raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                try:
                    episode = read_real_ui_episode(target, bundle, case, ui_actions, delay_ms, hilog_dir)
                    episodes[case["caseId"]] = episode
                    if not episode.get("mounted") or not episode.get("uiRendered"):
                        row: dict[str, Any] = {
                            "caseId": case["caseId"],
                            "key": case["key"],
                            "traceDigest": case["traceDigest"],
                            "status": "not_scored",
                            "reason": "page/ability UI not mounted: " + str(episode.get("error")),
                        }
                        if case.get("checkpointId"):
                            row["checkpointId"] = case["checkpointId"]
                        rows.append(row)
                        continue
                    values = semantic_checks(case["key"], episode)
                    event_name = case["event"]["name"]
                    ui_ok, ui_rows = verify_real_ui(episode, event_name, ui_mode, ui_actions)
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
                    if ui_mode == "real_ui":
                        invariant_checks.append(
                            {
                                "invariant": "user UI action executed via real on-screen control interaction",
                                "passed": ui_ok,
                                "evidence": {
                                    "uiInteractionMode": ui_mode,
                                    "uiActionExpected": event_name in ui_actions,
                                    "uiInteractions": ui_rows,
                                },
                            }
                        )
                    bound = (
                        episode.get("given") == case["given"]
                        and episode.get("event") == case["event"]
                        and episode.get("givenEstablished") is True
                        and episode.get("pageOwnerId") == "Index:MediaViewerPageOwner"
                        and episode.get("commonEntryObserved") is True
                        and episode.get("transitionExecuted") is True
                        and episode.get("storageReopened") is True
                        and bool(episode.get("productionCalls"))
                    )
                    passed = bound and ui_ok and all(values) and all(item["passed"] for item in invariant_checks)
                    row = {
                        "caseId": case["caseId"],
                        "key": case["key"],
                        "traceDigest": case["traceDigest"],
                        "status": "pass" if passed else "fail",
                        "uiInteractionMode": ui_mode,
                        "uiInteractions": ui_rows,
                        "uiVerification": {
                            "mode": ui_mode,
                            "uiActionExpected": event_name in ui_actions,
                            "passed": ui_ok,
                            "interactions": ui_rows,
                            "uiRendered": episode.get("uiRendered"),
                            "renderedFrames": episode.get("renderedFrames"),
                        },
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
                            "pageOwnerId": episode.get("pageOwnerId"),
                            "productionCalls": episode.get("productionCalls"),
                            "uiInteractionMode": ui_mode,
                            "uiActionExpected": event_name in ui_actions,
                            "uiInteractionPassed": ui_ok,
                            "uiInteractions": ui_rows,
                            "uiRendered": episode.get("uiRendered"),
                            "renderedFrames": episode.get("renderedFrames"),
                        },
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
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
                hdc(target, "shell", "aa", "force-stop", bundle, check=False)
                hdc(target, "uninstall", bundle, check=False)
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
                "target": target,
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
    semantic_payload = build_semantic_payload(contract, rows)
    ui_action_cases = sum(1 for c in contract["cases"] if c["event"]["name"] in ui_actions)
    ui_verified_cases = sum(
        1
        for r in rows
        if r.get("status") in {"pass", "fail"}
        and r.get("uiVerification", {}).get("uiActionExpected") is True
        and r.get("uiVerification", {}).get("passed") is True
    )
    report = {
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
        "diagnostics": {
            "adapter": "ready" if not error and count("not_scored") == 0 else "unavailable",
            "transport": "hdc_entryability_hilog",
            "target": target,
            "apiLevel": api_level,
            "softwareVersion": software,
            "sourceObserver": False,
            "uiInteractionMode": ui_mode,
            "uiActionCases": ui_action_cases,
            "uiVerifiedCases": ui_verified_cases,
            "rawEvidence": {"path": raw.name, "sha256": sha256(raw), "bytes": raw.stat().st_size},
            "rawHilog": hilog_artifacts,
        },
    }
    output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target", default=TARGET)
    parser.add_argument("--visual-delay-ms", type=int, default=None)
    args = parser.parse_args()
    return run(
        args.project.resolve(),
        args.role,
        args.output.resolve(),
        target=args.target,
        visual_delay_ms=args.visual_delay_ms,
    )


if __name__ == "__main__":
    raise SystemExit(main())
