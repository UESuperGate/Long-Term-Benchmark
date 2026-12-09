#!/usr/bin/env python3
"""Score evaluator-owned API23 ArkUI state-transition episodes."""

from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import urllib.parse
import uuid
from pathlib import Path
from typing import Any

ROOT_SCRIPTS = Path(__file__).resolve().parents[4] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_checkpoints import score_checkpoints  # noqa: E402


DEFAULT_HDC = "/Users/z1an/Library/OpenHarmony/Sdk/23/toolchains/hdc"
DEFAULT_TARGET = "127.0.0.1:10178"
MARKER = "LTB_RUNTIME:"
CHUNK_MARKER = "LTB_RUNTIME_CHUNK:"
ACK_MARKER = "LTB_ACK:"

KEYCODE_A = "2017"
KEYCODE_SPACE = "2050"
KEYCODE_ENTER = "2054"
KEYCODE_DEL = "2055"
KEYCODE_CTRL_LEFT = "2072"


def resolve_hdc_target(hdc_bin: str, preferred: str | None = None) -> str:
    """Prefer an explicit/env target when connected; otherwise first online hdc target."""
    candidates: list[str] = []
    if preferred:
        candidates.append(preferred)
    for key in ("HDC_TARGET", "LTB_HDC_TARGET"):
        value = os.environ.get(key)
        if value and value not in candidates:
            candidates.append(value)
    if DEFAULT_TARGET not in candidates:
        candidates.append(DEFAULT_TARGET)
    online: list[str] = []
    try:
        proc = subprocess.run([hdc_bin, "list", "targets"], text=True, capture_output=True, timeout=15, check=False)
        for line in proc.stdout.splitlines():
            target = line.strip()
            if target and target.lower() != "[empty]" and "error" not in target.lower():
                online.append(target)
    except (OSError, subprocess.TimeoutExpired):
        online = []
    for target in candidates:
        if target in online:
            return target
    if online:
        return online[0]
    return preferred or os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or DEFAULT_TARGET


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(
            key in actual and contains(actual[key], value) for key, value in expected.items()
        )
    return actual == expected


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def hdc(binary: str, target: str, *parts: str, timeout: int = 30,
        check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [binary, "-t", target, *parts], text=True, capture_output=True,
        timeout=timeout, check=check,
    )


def list_targets(binary: str) -> list[str]:
    run = subprocess.run(
        [binary, "list", "targets"], text=True, capture_output=True,
        timeout=30, check=True,
    )
    return [line.strip() for line in run.stdout.splitlines() if line.strip() and line.strip() != "[Empty]"]


def bundle_name(project: Path) -> str:
    path = project / "AppScope/app.json5"
    if not path.is_file():
        raise RuntimeError("candidate AppScope/app.json5 is missing")
    match = re.search(r"bundleName\s*:\s*['\"]([^'\"]+)", path.read_text())
    if not match:
        raise RuntimeError("bundleName missing from candidate AppScope/app.json5")
    return match.group(1)


def source_inventory(project: Path) -> list[dict[str, Any]]:
    root = project / "entry/src/main/ets"
    if not root.is_dir():
        return []
    files = []
    for path in sorted(root.rglob("*.ets")):
        relative = path.relative_to(root)
        if any(part.startswith(".") or part in {"evaluator", "test"} for part in relative.parts):
            continue
        files.append({
            "path": str(path.relative_to(project)),
            "sha256": sha256(path),
            "bytes": path.stat().st_size,
        })
    return files


def validate_bindings(migration: Path, contract: dict[str, Any]) -> dict[str, Any]:
    path = migration / "arkts/bindings.json"
    if not path.is_file():
        raise RuntimeError("ArkTS runtime bindings are missing")
    data = json.loads(path.read_text())
    if data.get("taskId") != contract.get("taskId"):
        raise RuntimeError("ArkTS binding taskId does not match canonical contract")
    bound = {(item.get("caseId"), item.get("traceDigest")) for item in data.get("cases", [])}
    canonical = {(item.get("caseId"), item.get("traceDigest")) for item in contract.get("cases", [])}
    if bound != canonical:
        raise RuntimeError("ArkTS bindings do not exactly cover canonical caseId/traceDigest identities")
    if data.get("observationMode") != "runtime_state_transition":
        raise RuntimeError("ArkTS bindings are not runtime state-transition bindings")
    return data


def flatten_strings(value: Any) -> list[str]:
    if isinstance(value, dict):
        return [text for nested in value.values() for text in flatten_strings(nested)]
    if isinstance(value, list):
        return [text for nested in value for text in flatten_strings(nested)]
    return [value] if isinstance(value, str) else []


def effect_absence(expected: dict[str, Any], effects: list[dict[str, Any]]) -> bool:
    observed_tokens = set(flatten_strings(effects))
    return all(token not in observed_tokens for token in expected.get("absentEffects", []))


def exact_projection(case: dict[str, Any], observed: dict[str, Any]) -> bool:
    observed = object_value(observed)
    required = case["expected"]
    projection = {
        "state": required.get("state", {}),
        "persistence": required.get("persistence", {}),
        "effects": required.get("effects", []),
    }
    return contains(observed, projection) and effect_absence(required, list_value(observed.get("effects")))


def value_at(value: dict[str, Any], *keys: str) -> Any:
    current: Any = value
    for key in keys:
        if not isinstance(current, dict):
            return None
        current = current.get(key)
    return current


def object_value(value: Any) -> dict[str, Any]:
    return value if isinstance(value, dict) else {}


def list_value(value: Any) -> list[Any]:
    return value if isinstance(value, list) else []


def case_steps(case: dict[str, Any]) -> list[dict[str, Any]]:
    event = case["event"]
    return list(event["steps"]) if "steps" in event else [event]


def resolve_path(obj: Any, path: str) -> Any:
    current = obj
    for part in path.split("."):
        if isinstance(current, dict) and part in current:
            current = current[part]
        else:
            return None
    return current


def resolve_template(template: str, step: dict[str, Any]) -> str:
    def _replace(match: re.Match[str]) -> str:
        val = resolve_path(step, match.group(1))
        if val is None:
            return ""
        if isinstance(val, bool):
            return "true" if val else "false"
        return str(val)

    return re.sub(r"\{([A-Za-z0-9_.]+)\}", _replace, template)


def wait_for_ack(binary: str, target: str, token: str, timeout: float = 15.0) -> None:
    prefix = f"{ACK_MARKER}{token}:"
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        logs = hdc(binary, target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False).stdout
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
    binary: str,
    target: str,
    key: str,
    evidence_dir: Path | None = None,
    wait: float = 25.0,
) -> dict[str, Any]:
    deadline = time.monotonic() + wait
    last_hilog = ""
    while time.monotonic() < deadline:
        logs = hdc(binary, target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False)
        last_hilog = logs.stdout + logs.stderr
        chunks: dict[int, str] = {}
        total: int | None = None
        for line in logs.stdout.splitlines():
            if CHUNK_MARKER not in line:
                continue
            parts = line.split(CHUNK_MARKER, 1)[1].strip().split(":", 3)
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
            if evidence_dir is not None:
                (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
            raw_json = urllib.parse.unquote("".join(chunks[i] for i in range(total)))
            return json.loads(raw_json)
        time.sleep(0.25)
    if evidence_dir is not None:
        (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
    raise RuntimeError(f"API23 runtime episode timed out waiting for chunks ({key})")


def dump_layout(
    binary: str,
    target: str,
    remote_path: str = "/data/local/tmp/ltb_layout.json",
    evidence_path: Path | None = None,
) -> dict[str, Any]:
    res = hdc(binary, target, "shell", f"uitest dumpLayout -p {remote_path}", timeout=30, check=False)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip() or "uitest dumpLayout failed")
    cat = hdc(binary, target, "shell", f"cat {remote_path}", timeout=30, check=False)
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


def dismiss_soft_keyboard_if_visible(binary: str, target: str) -> bool:
    tree = dump_layout(binary, target)
    if not is_soft_keyboard_visible(tree):
        return False
    hdc(binary, target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
    time.sleep(0.2)
    return True


def find_node_bounds_info(
    tree: dict[str, Any],
    target_id: str,
) -> tuple[int, int, int, int, str, bool] | None:
    def walk(node: Any) -> tuple[int, int, int, int, str, bool] | None:
        if not isinstance(node, dict):
            return None
        attrs = node.get("attributes")
        if isinstance(attrs, dict) and attrs.get("id") == target_id:
            parsed = _parse_bounds(str(attrs.get("bounds", "")))
            if parsed is not None:
                left, top, right, bottom = parsed
                enabled = str(attrs.get("enabled", "true")).lower() != "false"
                return left, top, right, bottom, str(attrs.get("text", "")), enabled
        for child in node.get("children", []):
            hit = walk(child)
            if hit is not None:
                return hit
        return None

    return walk(tree)


def find_node_info(tree: dict[str, Any], target_id: str) -> tuple[int, int, str, bool] | None:
    hit = find_node_bounds_info(tree, target_id)
    if hit is None:
        return None
    left, top, right, bottom, text, enabled = hit
    return (left + right) // 2, (top + bottom) // 2, text, enabled


def locate_with_scroll_bounds(
    binary: str,
    target: str,
    target_id: str,
    evidence_path: Path | None = None,
) -> tuple[int, int, int, int, str, bool] | None:
    tree = dump_layout(binary, target, evidence_path=evidence_path)
    hit = find_node_bounds_info(tree, target_id)
    if hit is not None:
        return hit
    if is_soft_keyboard_visible(tree):
        hdc(binary, target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
        time.sleep(0.2)
        tree_kb = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_bounds_info(tree_kb, target_id)
        if hit is not None:
            return hit
    for _ in range(3):
        hdc(binary, target, "shell", "uitest uiInput swipe 540 1600 540 700 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_down = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_bounds_info(tree_down, target_id)
        if hit is not None:
            return hit
    for _ in range(3):
        hdc(binary, target, "shell", "uitest uiInput swipe 540 700 540 1800 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_up = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_bounds_info(tree_up, target_id)
        if hit is not None:
            return hit
    return None


def locate_with_scroll_info(
    binary: str,
    target: str,
    target_id: str,
    evidence_path: Path | None = None,
) -> tuple[int, int, str, bool] | None:
    hit = locate_with_scroll_bounds(binary, target, target_id, evidence_path=evidence_path)
    if hit is None:
        return None
    left, top, right, bottom, text, enabled = hit
    return (left + right) // 2, (top + bottom) // 2, text, enabled


def perform_ui_action(
    binary: str,
    target: str,
    step_name: str,
    spec: dict[str, Any],
    step: dict[str, Any],
    given: dict[str, Any],
    ui_interactions: list[dict[str, Any]],
    visual_delay_ms: int,
    evidence_path: Path | None = None,
) -> bool:
    atype = spec["type"]
    if atype in ("click", "longClick"):
        mode = "arkts_uitest_touch" if atype == "click" else "arkts_uitest_long_press"
        target_id = resolve_template(spec["targetId"], step)
        info = locate_with_scroll_info(binary, target, target_id, evidence_path=evidence_path)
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
        res = hdc(binary, target, "shell", f"uitest uiInput {cmd} {cx} {cy}", timeout=20, check=False)
        performed = res.returncode == 0
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": mode,
                "targetId": target_id,
                "found": True,
                "performed": performed,
                "x": cx,
                "y": cy,
            }
        )
        return performed

    if atype == "optionalClick":
        when_field = spec["whenField"]
        if step.get(when_field) is None:
            return True
        return perform_ui_action(
            binary,
            target,
            step_name,
            {"type": "click", "targetId": spec["targetId"]},
            step,
            given,
            ui_interactions,
            visual_delay_ms,
            evidence_path=evidence_path,
        )

    if atype == "inputText":
        target_id = resolve_template(spec["targetId"], step)
        field = spec["field"]
        raw_val = step.get(field)
        if raw_val is None:
            raw_val = given.get(field, "")
        text = str(raw_val)
        clear_btn_id = resolve_template(spec["clearButtonId"], step) if spec.get("clearButtonId") else None
        if text == "" and clear_btn_id:
            clear_info = locate_with_scroll_info(binary, target, clear_btn_id, evidence_path=evidence_path)
            if clear_info is not None and clear_info[3]:
                cx, cy = clear_info[0], clear_info[1]
                res = hdc(binary, target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
                performed = res.returncode == 0
                if visual_delay_ms > 0:
                    time.sleep(visual_delay_ms / 1000.0)
                ui_interactions.append(
                    {
                        "step": step_name,
                        "mode": "arkts_uitest_touch",
                        "targetId": clear_btn_id,
                        "found": True,
                        "performed": performed,
                        "x": cx,
                        "y": cy,
                    }
                )
                return performed
        info = locate_with_scroll_info(binary, target, target_id, evidence_path=evidence_path)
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
            hdc(binary, target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
            time.sleep(0.1)
            hdc(binary, target, "shell", f"uitest uiInput keyEvent {KEYCODE_CTRL_LEFT} {KEYCODE_A}", timeout=20, check=False)
            time.sleep(0.06)
            hdc(binary, target, "shell", f"uitest uiInput keyEvent {KEYCODE_DEL}", timeout=20, check=False)
            time.sleep(0.08)
        hdc(binary, target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
        time.sleep(0.12)
        if text_to_type:
            segments = text_to_type.split("\n")
            for idx, seg in enumerate(segments):
                words = seg.split(" ")
                for w_idx, word in enumerate(words):
                    if word:
                        hdc(binary, target, "shell", f"uitest uiInput text {shlex.quote(word)}", timeout=20, check=False)
                        time.sleep(0.06)
                    if w_idx < len(words) - 1:
                        hdc(binary, target, "shell", f"uitest uiInput keyEvent {KEYCODE_SPACE}", timeout=20, check=False)
                        time.sleep(0.04)
                if idx < len(segments) - 1:
                    hdc(binary, target, "shell", f"uitest uiInput keyEvent {KEYCODE_ENTER}", timeout=20, check=False)
                    time.sleep(0.08)
        dismiss_soft_keyboard_if_visible(binary, target)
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

    if atype in ("clickOrInputThenClick", "longClickOrInputThenClick"):
        target_id = resolve_template(spec["targetId"], step)
        if locate_with_scroll_info(binary, target, target_id, evidence_path=evidence_path) is not None:
            action_type = "click" if atype == "clickOrInputThenClick" else "longClick"
            return perform_ui_action(
                binary,
                target,
                step_name,
                {"type": action_type, "targetId": target_id},
                step,
                given,
                ui_interactions,
                visual_delay_ms,
                evidence_path=evidence_path,
            )
        if not perform_ui_action(
            binary,
            target,
            step_name,
            {"type": "inputText", "targetId": spec["inputTargetId"], "field": spec["field"]},
            step,
            given,
            ui_interactions,
            visual_delay_ms,
            evidence_path=evidence_path,
        ):
            return False
        return perform_ui_action(
            binary,
            target,
            step_name,
            {"type": "click", "targetId": spec["submitTargetId"]},
            step,
            given,
            ui_interactions,
            visual_delay_ms,
            evidence_path=evidence_path,
        )

    if atype in ("swipe", "drag"):
        mode = "arkts_uitest_swipe" if atype == "swipe" else "arkts_uitest_drag"
        speed = int(spec.get("speed", 600))
        if "targetId" in spec:
            target_id = resolve_template(spec["targetId"], step)
            binfo = locate_with_scroll_bounds(binary, target, target_id, evidence_path=evidence_path)
            if binfo is None:
                ui_interactions.append(
                    {"step": step_name, "mode": mode, "targetId": target_id, "found": False, "performed": False}
                )
                return False
            left, top, right, bottom, _, enabled = binfo
            if not enabled:
                ui_interactions.append(
                    {"step": step_name, "mode": mode, "targetId": target_id, "found": True, "performed": False, "reason": "disabled"}
                )
                return False
            cx, cy = (left + right) // 2, (top + bottom) // 2
            direction = str(spec.get("direction", "left")).lower()
            w = max(20, right - left)
            h = max(20, bottom - top)
            if direction == "right":
                sx, sy, ex, ey = left + w // 5, cy, right - w // 5, cy
            elif direction == "up":
                sx, sy, ex, ey = cx, bottom - h // 5, cx, top + h // 5
            elif direction == "down":
                sx, sy, ex, ey = cx, top + h // 5, cx, bottom - h // 5
            else:
                sx, sy, ex, ey = right - w // 5, cy, left + w // 5, cy
        elif "fromTargetId" in spec and "toTargetId" in spec:
            from_id = resolve_template(spec["fromTargetId"], step)
            to_id = resolve_template(spec["toTargetId"], step)
            from_info = locate_with_scroll_info(binary, target, from_id, evidence_path=evidence_path)
            to_info = locate_with_scroll_info(binary, target, to_id, evidence_path=evidence_path)
            if from_info is None or to_info is None:
                ui_interactions.append(
                    {
                        "step": step_name,
                        "mode": mode,
                        "targetId": f"{from_id}->{to_id}",
                        "found": False,
                        "performed": False,
                    }
                )
                return False
            sx, sy = from_info[0], from_info[1]
            ex, ey = to_info[0], to_info[1]
            target_id = f"{from_id}->{to_id}"
        else:
            sx, sy = int(spec["startX"]), int(spec["startY"])
            ex, ey = int(spec["endX"]), int(spec["endY"])
            target_id = str(spec.get("label", mode))
        cmd = "swipe" if atype == "swipe" else "drag"
        res = hdc(binary, target, "shell", f"uitest uiInput {cmd} {sx} {sy} {ex} {ey} {speed}", timeout=20, check=False)
        performed = res.returncode == 0
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": mode,
                "targetId": target_id,
                "found": True,
                "performed": performed,
                "startX": sx,
                "startY": sy,
                "endX": ex,
                "endY": ey,
            }
        )
        return performed

    if atype == "key":
        key_name = spec["keyCode"]
        focus_id = resolve_template(spec["focusTargetId"], step) if spec.get("focusTargetId") else None
        if focus_id:
            info = locate_with_scroll_info(binary, target, focus_id, evidence_path=evidence_path)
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
            hdc(binary, target, "shell", f"uitest uiInput click {info[0]} {info[1]}", timeout=20, check=False)
            time.sleep(0.1)
        elif key_name == "BACK":
            dismiss_soft_keyboard_if_visible(binary, target)
        key_map = {"BACK": "Back", "DEL": KEYCODE_DEL, "ENTER": KEYCODE_ENTER, "SPACE": KEYCODE_SPACE}
        code_arg = key_map.get(key_name, key_name)
        res = hdc(binary, target, "shell", f"uitest uiInput keyEvent {code_arg}", timeout=20, check=False)
        performed = res.returncode == 0
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_key", "keyCode": key_name, "found": True, "performed": performed}
        )
        return performed

    if atype == "sequence":
        for sub in spec.get("actions", []):
            if not perform_ui_action(
                binary, target, step_name, sub, step, given, ui_interactions, visual_delay_ms, evidence_path=evidence_path
            ):
                return False
        return True

    raise ValueError(f"Unsupported uiAction type: {atype}")


def evaluate_ui_interactions(
    case: dict[str, Any],
    episode: dict[str, Any],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> tuple[bool, list[dict[str, Any]], list[str]]:
    if ui_mode != "real_ui":
        return True, [], []
    all_steps = [*list_value(case.get("setup")), *case_steps(case)]
    expected_ui_steps = [
        item["name"]
        for item in all_steps
        if isinstance(item, dict) and item.get("name") in ui_actions
    ]
    raw_rows = episode.get("uiInteractions")
    ui_rows = [row for row in raw_rows if isinstance(row, dict)] if isinstance(raw_rows, list) else []
    if episode.get("uiInteractionMode") != "real_ui":
        return False, ui_rows, expected_ui_steps
    all_performed = all(row.get("found") is True and row.get("performed") is True for row in ui_rows)
    if not expected_ui_steps:
        return len(ui_rows) == 0, ui_rows, expected_ui_steps
    if not ui_rows or not all_performed:
        return False, ui_rows, expected_ui_steps
    recorded_steps = [row.get("step") for row in ui_rows]
    # Allow one expected step to expand into multiple recorded sub-actions with the
    # same name, while still requiring intentional repeated expected steps.
    index = 0
    for step_index, step in enumerate(expected_ui_steps):
        if index >= len(recorded_steps) or recorded_steps[index] != step:
            return False, ui_rows, expected_ui_steps
        index += 1
        next_expected = expected_ui_steps[step_index + 1] if step_index + 1 < len(expected_ui_steps) else None
        if next_expected != step:
            while index < len(recorded_steps) and recorded_steps[index] == step:
                index += 1
    return index == len(recorded_steps), ui_rows, expected_ui_steps


def ui_verification_summary(
    rows: list[dict[str, Any]],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> dict[str, Any]:
    all_interactions = [
        item
        for row in rows
        for item in (row.get("uiInteractions") or [])
        if isinstance(item, dict)
    ]
    passed = sum(1 for item in all_interactions if item.get("found") is True and item.get("performed") is True)
    return {
        "uiInteractionMode": ui_mode,
        "uiActionSteps": list(ui_actions.keys()),
        "casesWithUiActions": sum(1 for row in rows if row.get("uiInteractions")),
        "totalUiInteractions": len(all_interactions),
        "passedUiInteractions": passed,
        "failedUiInteractions": len(all_interactions) - passed,
    }


def explore_invariants(key: str, before: dict[str, Any], after: dict[str, Any],
                       effects: list[dict[str, Any]]) -> list[bool]:
    prior = object_value(before.get("state"))
    state = object_value(after.get("state"))
    prior_persistence = object_value(before.get("persistence"))
    persistence = object_value(after.get("persistence"))
    effects = [item for item in list_value(effects) if isinstance(item, dict)]
    if key == "personalized_preference_restored":
        return [
            prior_persistence.get("homePreference") == "PERSONALIZED",
            state.get("selectedTab") == "FOR_YOU" and prior.get("selectedTab") == "COMMUNITY",
            effects == [{"name": "loadForYouContent", "attempt": 1, "language": "en"}],
        ]
    if key == "switch_tab_lazy_load_preserves_community":
        return [
            prior.get("community") == state.get("community"),
            prior.get("selectedTab") == "COMMUNITY" and state.get("selectedTab") == "FOR_YOU" and len(effects) == 1,
            value_at(state, "community", "cards") == value_at(prior, "community", "cards"),
        ]
    if key == "community_initial_retry_same_day":
        return [
            len(effects) == 1 and effects[0].get("date") == "2026-05-28",
            value_at(prior, "community", "phase") == "error" and value_at(state, "community", "phase") == "content",
            value_at(state, "community", "error") is None and len(value_at(state, "community", "cards") or []) == 2,
        ]
    if key == "community_inline_retry_preserves_content":
        prior_cards = value_at(prior, "community", "cards") or []
        cards = value_at(state, "community", "cards") or []
        return [
            cards[:len(prior_cards)] == prior_cards,
            len(effects) == 1 and effects[0].get("logicalAge") == 1 and effects[0].get("date") == "2026-05-27",
            bool(effects) and effects[0].get("attemptForLogicalAge") == 2 and cards.count("DAY_HEADER:1") == 1,
        ]
    if key == "unavailable_language_falls_back":
        return [
            state.get("activeLanguage") in list_value(prior.get("configuredLanguages")),
            value_at(state, "community", "language") == "en" and value_at(state, "community", "phase") == "loading",
            prior.get("forYou") == state.get("forYou"),
        ]
    if key == "foryou_same_day_cache_restored_and_filtered":
        modules = value_at(state, "forYou", "modules") or []
        cards = value_at(modules[0], "cards") if modules and isinstance(modules[0], dict) else []
        return [
            object_value(prior_persistence.get("forYouCache")).get("date") == persistence.get("cacheDate") and persistence.get("cacheLanguage") == "en",
            "Ada_Lovelace" not in cards and persistence.get("hiddenCards") == ["Ada_Lovelace"],
            len(modules) == 1 and cards == ["Grace_Hopper"],
        ]
    if key == "interest_edit_refreshes_foryou":
        return [
            persistence.get("interestArticles") == ["en:Ada_Lovelace"],
            any(effect.get("name") == "activityResult" and effect.get("value") == 100 for effect in effects),
            value_at(prior, "interestEditor", "interestsUpdated") is True and any(effect.get("name") == "refreshForYouContent" for effect in effects),
        ]
    if key == "unchanged_interest_edit_is_noop":
        return [
            value_at(prior, "interestEditor", "initialSelections") == value_at(prior, "interestEditor", "currentSelections"),
            effects == [{"name": "finishPersonalization", "result": "RESULT_OK"}],
            state.get("forYouModules") == prior.get("forYouModules") and persistence.get("forYouCacheUnchanged") is True,
        ]
    if key == "foryou_initial_retry_same_batch":
        return [
            prior.get("forYouError") == "IOException" and prior.get("forYouPhase") == "error",
            effects and effects[0].get("batch") == 0 and effects[0].get("attempt") == 2,
            state.get("forYouPhase") == "content" and state.get("communityPhase") == prior.get("communityPhase"),
        ]
    if key == "community_preference_restored":
        return [
            prior_persistence.get("homePreference") == "COMMUNITY",
            state.get("selectedTab") == "COMMUNITY",
            effects == [],
        ]
    if key == "foryou_cache_all_cards_hidden_empty_modules":
        return [
            persistence.get("cacheDate") == "2026-05-28" and persistence.get("cacheLanguage") == "en",
            value_at(state, "forYou", "modules") == [],
            effects == [{"name": "readForYouCache", "language": "en"}],
        ]
    if key == "switch_to_foryou_after_community_error":
        return [
            prior.get("community") == state.get("community"),
            state.get("selectedTab") == "FOR_YOU" and state.get("forYouPhase") == "loading",
            effects == [{"name": "loadForYouContent", "attempt": 1, "language": "en"}],
        ]
    if key == "retry_foryou_preserves_language":
        return [
            prior.get("forYouError") == "IOException",
            value_at(persistence, "forYouCache", "language") == "de",
            any(item.get("name") == "writeCurrentDayForYouCache" and item.get("language") == "de" for item in effects),
        ]
    return [
        set(list_value(persistence.get("hiddenModules"))) == {"BASED_ON_INTEREST", "BECAUSE_YOU_READ", "CONTINUE_READING"},
        state.get("forYouEmptyState") == "ALL_MODULES_HIDDEN" and state.get("forYouVisibleModules") == [],
        state.get("manageModulesDestination") == "FOR_YOU_MODULES",
        state.get("forYouBackingModulesPresent") is True,
    ]


def saved_invariants(key: str, before: dict[str, Any], after: dict[str, Any],
                     effects: list[dict[str, Any]]) -> list[bool]:
    prior = object_value(before.get("state"))
    state = object_value(after.get("state"))
    prior_persistence = object_value(before.get("persistence"))
    persistence = object_value(after.get("persistence"))
    effects = [item for item in list_value(effects) if isinstance(item, dict)]
    if key == "all_articles_deduplicates_memberships":
        rows = [row for row in list_value(state.get("articleRows")) if isinstance(row, dict)]
        return [
            {row.get("article") for row in rows} == {"en:Ada_Lovelace", "en:Paris", "fr:Paris"},
            next((row.get("containingCollections") for row in rows if row.get("article") == "en:Ada_Lovelace"), None) == ["Saved", "People"],
            len(list_value(prior.get("roomLists"))) == 3 and effects == [{"name": "collectListsWithPagesFlow"}],
        ]
    if key == "collections_tab_uses_own_sort_and_excludes_default":
        return [
            state.get("sortMode") == 0 and persistence.get("articleSortMode") == 1,
            persistence.get("collectionSortMode") == 0 and persistence.get("articleSortMode") == 1,
            state.get("defaultCollectionVisible") is False and prior.get("roomLists") == state.get("roomLists"),
        ]
    if key == "all_articles_search_is_debounced_and_scoped":
        return [
            state.get("searchQuery") == "cafe" and state.get("searchActive") is True,
            effects == [{"name": "debouncedContentReduction", "delayMillis": 150, "accentInsensitive": True}],
            state.get("rows") == [{"type": "article", "article": "en:Cafe", "displayTitle": "Café"}] and persistence.get("roomMembershipsUnchanged") is True,
        ]
    if key == "default_only_filter_uses_all_memberships":
        memberships = object_value(prior.get("articleMemberships"))
        return [
            memberships.get("en:Default_and_travel") == ["Saved", "Travel"],
            state.get("articleRows") == ["en:Default_only"],
            persistence.get("articleMembershipsUnchanged") is True,
        ]
    if key == "select_all_targets_visible_deduplicated_rows":
        ids = value_at(state, "selection", "selectedPageIds") or []
        visible = [row.get("id") for row in list_value(prior.get("visibleArticleRows")) if isinstance(row, dict)]
        return [ids == visible, len(ids) == len(set(ids)), 13 not in ids]
    if key == "offline_redirect_failure_saves_original_and_propagates":
        return [
            value_at(prior, "article", "apiTitle") == "Original_Title",
            effects and effects[0] == {"leaf": "redirect_metadata_http", "status": "failed", "exception": "IOException"},
            persistence.get("memberships") == {"en:Original_Title": ["Saved"]},
            [effect.get("name") for effect in effects[1:]] == ["addPagesToListIfNotExist", "roomFlowPropagation"],
        ]
    if key == "cancel_named_unsave_is_noop":
        return [
            value_at(prior, "saveSheet", "pendingConfirmation") is True and "People" in list_value(prior_persistence.get("memberships")),
            effects == [{"name": "dismissConfirmationOnly"}],
            persistence.get("memberships") == prior_persistence.get("memberships") and value_at(state, "saveSheet", "dismissed") is False,
        ]
    if key == "delete_deduplicated_article_undo_restores_memberships":
        rows = [row for row in list_value(state.get("articleRows")) if isinstance(row, dict)]
        memberships = object_value(persistence.get("memberships"))
        return [
            prior.get("visibleArticleRows") == ["en:Grace_Hopper"] and "en:Ada_Lovelace" in object_value(prior_persistence.get("memberships")),
            memberships.get("en:Ada_Lovelace") == ["Saved", "People"] and sum(row.get("article") == "en:Ada_Lovelace" for row in rows) == 1,
            memberships.get("en:Grace_Hopper") == ["Saved"],
        ]
    if key == "missing_collection_toggle_is_noop":
        return [
            value_at(prior, "queuedCollectionToggle", "title") == "People",
            all(item.get("title") != "People" for item in list_value(prior_persistence.get("roomCollections")) if isinstance(item, dict)),
            effects == [] and persistence == prior_persistence,
        ]
    if key == "search_before_debounce_returns_empty":
        return [
            state.get("searchQuery") == "cafe" and state.get("searchActive") is True,
            state.get("rows") == [],
            persistence.get("roomMembershipsUnchanged") is True,
        ]
    if key == "select_all_empty_visible_rows":
        return [
            value_at(state, "selection", "selectedPageIds") == [] and persistence.get("roomMembershipsUnchanged") is True,
            effects == [{"name": "replaceSelectionWithVisiblePageIds", "count": 0}],
        ]
    if key == "empty_surface_after_sync_clears_rows":
        return [
            state.get("articleRows") == [] and state.get("hasSavedArticles") is False,
            persistence.get("roomMembershipsUnchanged") is True,
            effects == [{"name": "collectListsWithPagesFlow"}],
        ]
    if key == "sync_retry_from_collections_switches_to_all_articles":
        return [
            prior.get("selectedTab") == "COLLECTIONS",
            value_at(state, "intermediate", "selectedTab") == "ALL_ARTICLES" and value_at(state, "intermediate", "isRefreshing") is True,
            value_at(state, "final", "isRefreshing") is False and persistence.get("readingListSyncEnabled") is True,
        ]
    rows = [row for row in list_value(value_at(state, "intermediate", "articleRows")) if isinstance(row, dict)]
    return [
        value_at(prior, "previousRefreshAttempt", "outcome") == "login_prompt" and prior.get("isRefreshing") is False,
        value_at(prior, "account", "isLoggedIn") is True and value_at(prior, "account", "isTemporary") is False,
        value_at(state, "intermediate", "isRefreshing") is True and any(effect.get("name") == "roomFlowPropagation" and effect.get("whileRefreshing") is True for effect in effects),
        sum(row.get("article") == "en:Synced_Article" for row in rows) == 1 and rows[0].get("containingCollections") == ["Saved", "Research"],
        value_at(state, "final", "isRefreshing") is False and bool(effects) and effects[-1].get("name") == "consumeReadingListSyncEvent",
    ]


def invariant_checks(task_id: str, case: dict[str, Any], episode: dict[str, Any]) -> list[dict[str, Any]]:
    before = object_value(episode.get("before"))
    after = object_value(episode.get("after"))
    effects = list_value(object_value(episode.get("observed")).get("effects"))
    if task_id == "03_explore_feed":
        values = explore_invariants(case["key"], before, after, effects)
    else:
        values = saved_invariants(case["key"], before, after, effects)
    if len(values) != len(case["invariants"]):
        raise RuntimeError(f"invariant adapter cardinality mismatch for {case['caseId']}")
    return [
        {
            "invariant": text,
            "passed": bool(values[index]),
            "evidence": {"before": before, "after": after, "effects": effects},
        }
        for index, text in enumerate(case["invariants"])
    ]


def boundary_checks(
    case: dict[str, Any],
    episode: dict[str, Any],
    ui_mode: str | None = None,
    ui_ok: bool = True,
) -> list[dict[str, Any]]:
    episode = object_value(episode)
    before = object_value(episode.get("before"))
    after = object_value(episode.get("after"))
    observed = object_value(episode.get("observed"))
    owner = before.get("pageOwnerId")
    methods = episode.get("invokedProductionMethods", [])
    values = [
        ("canonical given was established by the evaluator input prefix", contains(object_value(episode.get("given")), object_value(case.get("given"))) and episode.get("givenEstablished") is True),
        ("canonical event identity and parameters were dispatched", episode.get("event") == case.get("event")),
        ("one mounted Index page owner supplies before, event, and after state", bool(owner) and owner == after.get("pageOwnerId") == observed.get("pageOwnerId") and episode.get("commonEntryObserved") is True),
        ("candidate feature is bound through the page-owned production store", before.get("featureAvailable") is True and after.get("featureAvailable") is True),
        ("observed state is read from the page owner after the real event", observed.get("state") == after.get("state") and episode.get("transitionExecuted") is True),
        ("Preferences was reopened and agrees with the production owner", observed.get("persistence") == after.get("persistence") == after.get("ownerPersistence") and episode.get("storageReopened") is True),
        ("the canonical event entrypoint is present in the production invocation trace", case.get("event", {}).get("name") in methods),
        ("the production path completed without an evaluator early exit", episode.get("earlyExit") is False),
    ]
    if ui_mode == "real_ui":
        values.append(("every user UI step executed via real on-screen control interaction", ui_ok))
    return [{"check": name, "passed": passed} for name, passed in values]


def read_real_ui_episode(
    binary: str,
    target: str,
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    visual_delay_ms: int,
    evidence_dir: Path,
) -> dict[str, Any]:
    evidence_dir.mkdir(parents=True, exist_ok=True)
    key = case["key"]
    hdc(binary, target, "shell", "aa", "force-stop", bundle, check=False)
    time.sleep(0.25)
    hdc(binary, target, "shell", "hilog", "-r", check=False)

    mount_tok = uuid.uuid4().hex[:12]
    start = hdc(
        binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
        "--ps", "ltbAction", "mount",
        "--ps", "ltbCase", key,
        "--ps", "ltbToken", mount_tok,
        check=False,
    )
    start_text = start.stdout + start.stderr
    (evidence_dir / f"{key}.start.txt").write_text(start_text)
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError(start_text.strip() or "ability start mount failed")
    wait_for_ack(binary, target, mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    ui_interactions: list[dict[str, Any]] = []
    dispatched: list[dict[str, str]] = []
    given = object_value(case.get("given"))

    setup_steps = list_value(case.get("setup"))
    for idx, step in enumerate(setup_steps):
        if not isinstance(step, dict):
            continue
        step_name = str(step.get("name", ""))
        dispatched.append({"name": step_name})
        action_spec = ui_actions.get(step_name)
        if action_spec is not None:
            perform_ui_action(
                binary,
                target,
                step_name,
                action_spec,
                step,
                given,
                ui_interactions,
                visual_delay_ms,
                evidence_path=evidence_dir / f"{key}.setup_{idx}_{step_name}.layout.json",
            )
        else:
            tok = uuid.uuid4().hex[:12]
            res = hdc(
                binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
                "--ps", "ltbAction", "dispatch",
                "--ps", "ltbCase", key,
                "--ps", "ltbPhase", "setup",
                "--ps", "ltbStepIdx", str(idx),
                "--ps", "ltbToken", tok,
                check=False,
            )
            if res.returncode != 0 or "successfully" not in res.stdout:
                raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch setup step {idx} failed")
            wait_for_ack(binary, target, tok)
            if visual_delay_ms > 0:
                time.sleep(visual_delay_ms / 1000.0)

    if setup_steps:
        before_tok = uuid.uuid4().hex[:12]
        cap = hdc(
            binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
            "--ps", "ltbAction", "captureBefore",
            "--ps", "ltbCase", key,
            "--ps", "ltbToken", before_tok,
            check=False,
        )
        if cap.returncode != 0 or "successfully" not in cap.stdout:
            raise RuntimeError((cap.stdout + cap.stderr).strip() or "captureBefore start failed")
        wait_for_ack(binary, target, before_tok)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)

    event_steps = case_steps(case)
    for idx, step in enumerate(event_steps):
        step_name = str(step.get("name", ""))
        dispatched.append({"name": step_name})
        action_spec = ui_actions.get(step_name)
        if action_spec is not None:
            perform_ui_action(
                binary,
                target,
                step_name,
                action_spec,
                step,
                given,
                ui_interactions,
                visual_delay_ms,
                evidence_path=evidence_dir / f"{key}.event_{idx}_{step_name}.layout.json",
            )
        else:
            tok = uuid.uuid4().hex[:12]
            res = hdc(
                binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
                "--ps", "ltbAction", "dispatch",
                "--ps", "ltbCase", key,
                "--ps", "ltbPhase", "event",
                "--ps", "ltbStepIdx", str(idx),
                "--ps", "ltbToken", tok,
                check=False,
            )
            if res.returncode != 0 or "successfully" not in res.stdout:
                raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch event step {idx} failed")
            wait_for_ack(binary, target, tok)
            if visual_delay_ms > 0:
                time.sleep(visual_delay_ms / 1000.0)

    fin_tok = uuid.uuid4().hex[:12]
    fin = hdc(
        binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
        "--ps", "ltbAction", "finish",
        "--ps", "ltbCase", key,
        "--ps", "ltbToken", fin_tok,
        check=False,
    )
    if fin.returncode != 0 or "successfully" not in fin.stdout:
        raise RuntimeError((fin.stdout + fin.stderr).strip() or "finish start failed")
    wait_for_ack(binary, target, fin_tok)
    episode = wait_for_episode_chunks(binary, target, key, evidence_dir=evidence_dir)
    episode["uiInteractionMode"] = "real_ui"
    episode["dispatched"] = dispatched
    episode["uiInteractions"] = ui_interactions
    return episode


def read_episode(binary: str, target: str, bundle: str, case: dict[str, Any]) -> dict[str, Any]:
    key = case["key"]
    hdc(binary, target, "shell", "aa", "force-stop", bundle, check=False)
    hdc(binary, target, "shell", "hilog", "-r", check=False)
    start = hdc(
        binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
        "--ps", "caseKey", key, check=False,
    )
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start failed")
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        logs = hdc(binary, target, "shell", "hilog", "-x", "-e", "LTB_RUNTIME", check=False)
        chunks: dict[int, str] = {}
        chunk_total: int | None = None
        for line in logs.stdout.splitlines():
            if CHUNK_MARKER not in line:
                continue
            body = line.split(CHUNK_MARKER, 1)[1].strip()
            parts = body.split(":", 3)
            if len(parts) != 4 or parts[0] != key:
                continue
            try:
                index = int(parts[1])
                total = int(parts[2])
            except ValueError:
                continue
            if total <= 0 or index < 0 or index >= total:
                continue
            if chunk_total is None or chunk_total == total:
                chunk_total = total
                chunks[index] = parts[3]
        if chunk_total is not None and len(chunks) == chunk_total:
            payload = urllib.parse.unquote("".join(chunks[index] for index in range(chunk_total)))
            try:
                episode = json.loads(payload)
            except json.JSONDecodeError:
                episode = {}
            if episode.get("caseKey") == key:
                return episode
        lines = [line for line in logs.stdout.splitlines() if MARKER in line]
        for line in reversed(lines):
            payload = urllib.parse.unquote(line.split(MARKER, 1)[1].strip())
            try:
                episode = json.loads(payload)
            except json.JSONDecodeError:
                continue
            if episode.get("caseKey") == key:
                return episode
        time.sleep(0.25)
    raise RuntimeError(f"API23 page-owner episode timed out for {case['caseId']}")


def unavailable_rows(contract: dict[str, Any], reason: str) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for case in contract["cases"]:
        row: dict[str, Any] = {
            "caseId": case["caseId"], "key": case["key"],
            "traceDigest": case["traceDigest"], "status": "not_scored",
            "observed": {}, "checkpoints": [], "invariantChecks": [],
            "runtimeBoundaryChecks": [], "reason": reason,
        }
        if case.get("checkpointId"):
            row["checkpointId"] = case["checkpointId"]
        rows.append(row)
    return rows


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--migration", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent", "control"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target", default=os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or DEFAULT_TARGET)
    parser.add_argument("--hdc", default=os.environ.get("HDC_BIN") or os.environ.get("HDC") or DEFAULT_HDC)
    parser.add_argument("--visual-delay-ms", type=int, default=None)
    args = parser.parse_args()
    args.target = resolve_hdc_target(args.hdc, args.target)
    project = args.project.resolve()
    migration = args.migration.resolve()
    output = args.output.resolve()
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    sources = source_inventory(project)
    haps = sorted((project / "entry/build").rglob("*.hap")) if (project / "entry/build").is_dir() else []
    hap = haps[-1] if haps else None
    rows: list[dict[str, Any]] = []
    episodes: dict[str, Any] = {}
    error = ""
    api_level: int | None = None
    software_version = ""
    bundle = ""
    installed = False
    binding_variant = ""
    ui_mode: str | None = None
    ui_actions: dict[str, Any] = {}
    visual_delay_ms = 0
    hilog_dir = output.with_suffix(".hilog")
    lock_name = hashlib.sha256(args.target.encode()).hexdigest()[:16]
    lock_path = Path(f"/tmp/ltb-arkts-device-{lock_name}")
    lock_handle = lock_path.open("a+")
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_EX)
    try:
        bindings = validate_bindings(migration, contract)
        binding_variant = str(bindings.get("bindingVariant", ""))
        ui_mode = bindings.get("uiInteractionMode")
        ui_actions = bindings.get("uiActions", {}) if isinstance(bindings.get("uiActions"), dict) else {}
        is_real_ui = ui_mode == "real_ui"
        visual_delay_ms = (
            args.visual_delay_ms
            if args.visual_delay_ms is not None
            else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if is_real_ui else 0)
        )
        if hap is None:
            raise RuntimeError("API23 HAP is missing; candidate binding/build is unavailable")
        if args.target not in list_targets(args.hdc):
            raise RuntimeError(f"HDC target {args.target} is not connected")
        api_level = int(hdc(args.hdc, args.target, "shell", "param", "get", "const.ohos.apiversion").stdout.strip())
        if api_level != 23:
            raise RuntimeError(f"expected API 23 device, found API {api_level}")
        software_version = hdc(
            args.hdc, args.target, "shell", "param", "get", "const.product.software.version"
        ).stdout.strip()
        bundle = bundle_name(project)
        install = hdc(args.hdc, args.target, "install", "-r", str(hap), timeout=90, check=False)
        if install.returncode != 0 or "successfully" not in install.stdout:
            raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
        installed = True
        for case in contract["cases"]:
            try:
                if is_real_ui:
                    episode = object_value(
                        read_real_ui_episode(args.hdc, args.target, bundle, case, ui_actions, visual_delay_ms, hilog_dir)
                    )
                    if episode.get("mounted") is not True or episode.get("uiRendered") is not True:
                        row_unmounted: dict[str, Any] = {
                            "caseId": case["caseId"], "key": case["key"],
                            "traceDigest": case["traceDigest"], "status": "not_scored",
                            "observed": {}, "checkpoints": [], "invariantChecks": [],
                            "runtimeBoundaryChecks": [],
                            "reason": "ArkUI Index page did not remain mounted/rendered",
                        }
                        if case.get("checkpointId"):
                            row_unmounted["checkpointId"] = case["checkpointId"]
                        rows.append(row_unmounted)
                        continue
                else:
                    episode = object_value(read_episode(args.hdc, args.target, bundle, case))
                episodes[case["caseId"]] = episode
                invariants = invariant_checks(contract["taskId"], case, episode)
                ui_ok, ui_rows, _ = evaluate_ui_interactions(case, episode, ui_mode, ui_actions)
                runtime = boundary_checks(case, episode, ui_mode=ui_mode, ui_ok=ui_ok)
                projection = exact_projection(case, object_value(episode.get("observed")))
                passed = projection and ui_ok and all(item["passed"] for item in invariants) and all(
                    item["passed"] for item in runtime
                )
                row: dict[str, Any] = {
                    "caseId": case["caseId"], "key": case["key"],
                    "traceDigest": case["traceDigest"],
                    "status": "pass" if passed else "fail",
                    "productionSources": sources,
                    "invokedProductionMethods": episode.get("invokedProductionMethods", []),
                    "checkpoints": [
                        {"label": "given", "state": episode.get("given")},
                        {"label": "before", "state": episode.get("before")},
                        {"label": "event", "state": episode.get("event")},
                        {"label": "after", "state": episode.get("after")},
                    ],
                    "observed": episode.get("observed", {}),
                    "projectionMatched": projection,
                    "invariantChecks": invariants,
                    "runtimeBoundaryChecks": runtime,
                    "transitionExecuted": episode.get("transitionExecuted") is True,
                    "deviceEvidence": {
                        "serial": args.target, "apiLevel": api_level,
                        "softwareVersion": software_version,
                        "entryAbility": "EntryAbility", "surface": "ArkUI Index page",
                    },
                }
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                if is_real_ui:
                    row["uiInteractionMode"] = "real_ui"
                    row["uiInteractions"] = ui_rows
                    row["renderedFrames"] = episode.get("renderedFrames")
                rows.append(row)
            except (KeyError, IndexError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
                err_row: dict[str, Any] = {
                    "caseId": case["caseId"], "key": case["key"],
                    "traceDigest": case["traceDigest"], "status": "not_scored",
                    "observed": {}, "checkpoints": [], "invariantChecks": [],
                    "runtimeBoundaryChecks": [], "reason": str(failure),
                }
                if case.get("checkpointId"):
                    err_row["checkpointId"] = case["checkpointId"]
                rows.append(err_row)
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
        error = str(failure)
        rows = unavailable_rows(contract, error)
    finally:
        if installed:
            hdc(args.hdc, args.target, "shell", "aa", "force-stop", bundle, check=False)
            hdc(args.hdc, args.target, "uninstall", bundle, check=False)
        fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
        lock_handle.close()

    def count(status: str) -> int:
        return sum(row["status"] == status for row in rows)

    artifact = [] if hap is None else [{
        "path": str(hap.relative_to(project)), "sha256": sha256(hap), "bytes": hap.stat().st_size,
    }]
    semantic_payload: dict[str, Any] = {
        "passed": count("pass"), "failed": count("fail"),
        "notScored": count("not_scored"), "total": len(rows), "cases": rows,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps

    raw_path = output.with_name(output.stem + ".raw.json")
    hilog_artifacts = [
        {"path": str(path.relative_to(output.parent)), "sha256": sha256(path), "bytes": path.stat().st_size}
        for path in sorted(hilog_dir.glob("*")) if path.is_file()
    ] if hilog_dir.is_dir() else []

    diagnostics: dict[str, Any] = {
        "adapter": "ready" if not error and count("not_scored") == 0 else "unavailable",
        "transport": "hdc_entryability_hilog",
        "bindingVariant": binding_variant,
        "deviceSerial": args.target,
        "deviceApi": api_level,
        "deviceSoftwareVersion": software_version,
        "deviceLock": str(lock_path),
        "runtimeCompile": {"passed": hap is not None},
        "sourceObserver": False,
        "roleAffectsVerdict": False,
        "rawEvidence": {"path": raw_path.name, "sha256": "", "bytes": 0},
        "error": error or None,
    }
    report: dict[str, Any] = {
        "schemaVersion": 1,
        "taskId": contract["taskId"],
        "platform": "arkts",
        "role": args.role,
        "observationMode": "runtime_state_transition",
        "runtime": "api23_entryability_arkui_page_owner",
        "codeGeneration": {"passed": None, "changedProductionFiles": []},
        "compile": {
            "passed": hap is not None,
            "command": ["hvigorw", "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"],
            "artifacts": artifact,
        },
        "semantic": semantic_payload,
        "diagnostics": diagnostics,
    }
    if ui_mode == "real_ui":
        ui_telemetry = ui_verification_summary(rows, ui_mode, ui_actions)
        report["uiInteractionMode"] = "real_ui"
        report["uiVerification"] = ui_telemetry
        diagnostics["uiInteractionMode"] = "real_ui"
        diagnostics["uiInteractionsTotal"] = ui_telemetry["totalUiInteractions"]
        diagnostics["uiInteractionsPerformed"] = ui_telemetry["passedUiInteractions"]
        diagnostics["rawHilog"] = hilog_artifacts
    output.parent.mkdir(parents=True, exist_ok=True)
    raw = {
        "schemaVersion": 1, "taskId": contract["taskId"], "project": str(project),
        "uiInteractionMode": ui_mode, "target": args.target, "apiLevel": api_level,
        "softwareVersion": software_version, "episodes": episodes, "error": error or None,
    }
    raw_path.write_text(json.dumps(raw, indent=2, ensure_ascii=False) + "\n")
    diagnostics["rawEvidence"]["bytes"] = raw_path.stat().st_size
    diagnostics["rawEvidence"]["sha256"] = sha256(raw_path)
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
