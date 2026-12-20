#!/usr/bin/env python3
from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import os
import re
import shlex
import subprocess
import time
import urllib.parse
import uuid
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[5] / 'scripts'))
import ltb_filelock as fcntl
from ltb_filelock import lock_path
from ltb_paths import hvigorw, openharmony_sdk, java_home
from typing import Any

from score_common import case_steps, score_case, source_inventory, verified_compile_receipt, write_report

DEFAULT_HDC = str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc")
DEFAULT_TARGET = "127.0.0.1:10178"
CHUNK = "LTB_RUNTIME_CHUNK:"
ACK = "LTB_ACK:"

KEYCODE_A = "2017"
KEYCODE_SPACE = "2050"
KEYCODE_ENTER = "2054"
KEYCODE_DEL = "2055"
KEYCODE_CTRL_LEFT = "2072"


def resolve_hdc_target(hdc_bin: str, preferred: str | None = None) -> str:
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


class RuntimeEpisodeError(RuntimeError):
    def __init__(self, message: str, raw_hilog: str = "") -> None:
        super().__init__(message)
        self.raw_hilog = raw_hilog


def hdc(binary: str, target: str, *args: str, timeout: int = 90, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [binary, "-t", target, *args],
        text=True,
        errors="replace",
        capture_output=True,
        timeout=timeout,
        check=check,
    )


def bundle_name(project: Path) -> str:
    text = (project / "AppScope/app.json5").read_text()
    return re.search(r"bundleName\s*:\s*['\"]([^'\"]+)", text).group(1)  # type: ignore[union-attr]


def validate_bindings(migration: Path, contract: dict[str, Any]) -> dict[str, Any]:
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    actual = {(row["caseId"], row["traceDigest"]) for row in bindings["cases"]}
    expected = {(row["caseId"], row["traceDigest"]) for row in contract["cases"]}
    if actual != expected:
        raise RuntimeError("ArkTS bindings do not match canonical case identities and digests")
    return bindings


def resolve_template(template: str, step: dict[str, Any]) -> str:
    def _replace(match: re.Match[str]) -> str:
        val = step.get(match.group(1))
        if val is None:
            return ""
        if isinstance(val, bool):
            return "true" if val else "false"
        return str(val)

    return re.sub(r"\{([A-Za-z0-9_]+)\}", _replace, template)


def wait_for_ack(binary: str, target: str, token: str, timeout: float = 15.0) -> None:
    prefix = f"{ACK}{token}:"
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        logs = hdc(binary, target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False).stdout
        for line in logs.splitlines():
            if prefix not in line:
                continue
            status = line.split(prefix, 1)[1].strip()
            if status == "OK":
                return
            raise RuntimeEpisodeError(f"device ack error ({token}): {status}", logs)
        time.sleep(0.1)
    raise RuntimeEpisodeError(f"timed out waiting for LTB_ACK {token}")


def wait_for_episode_chunks(
    binary: str,
    target: str,
    key: str,
    evidence_dir: Path,
    wait: float = 25.0,
) -> tuple[dict[str, Any], str]:
    deadline = time.monotonic() + wait
    last_hilog = ""
    while time.monotonic() < deadline:
        logs = hdc(binary, target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False)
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
                index, count = int(parts[1]), int(parts[2])
            except ValueError:
                continue
            if total is None or total == count:
                total = count
                chunks[index] = parts[3]
        if total is not None and len(chunks) == total:
            (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
            episode = json.loads(urllib.parse.unquote("".join(chunks[index] for index in range(total))))
            if episode.get("caseKey") == key:
                return episode, last_hilog
        time.sleep(0.25)
    (evidence_dir / f"{key}.hilog.txt").write_text(last_hilog)
    raise RuntimeEpisodeError(f"runtime episode timeout: {key}", last_hilog)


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
    binary: str,
    target: str,
    target_id: str,
    evidence_path: Path | None = None,
) -> tuple[int, int, str, bool] | None:
    tree = dump_layout(binary, target, evidence_path=evidence_path)
    hit = find_node_info(tree, target_id)
    if hit is not None:
        return hit
    if is_soft_keyboard_visible(tree):
        hdc(binary, target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
        time.sleep(0.2)
        tree_kb = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_info(tree_kb, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc(binary, target, "shell", "uitest uiInput swipe 540 1600 540 700 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_down = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_info(tree_down, target_id)
        if hit is not None:
            return hit
    for _ in range(2):
        hdc(binary, target, "shell", "uitest uiInput swipe 540 700 540 1800 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_up = dump_layout(binary, target, evidence_path=evidence_path)
        hit = find_node_info(tree_up, target_id)
        if hit is not None:
            return hit
    return None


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
        hdc(binary, target, "shell", f"uitest uiInput {cmd} {cx} {cy}", timeout=20, check=False)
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
            if clear_info is None:
                ui_interactions.append(
                    {"step": step_name, "mode": "arkts_uitest_touch", "targetId": clear_btn_id, "found": False, "performed": False}
                )
                return False
            cx, cy, _, enabled = clear_info
            if not enabled:
                ui_interactions.append(
                    {
                        "step": step_name,
                        "mode": "arkts_uitest_touch",
                        "targetId": clear_btn_id,
                        "found": True,
                        "performed": False,
                        "reason": "disabled",
                    }
                )
                return False
            hdc(binary, target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
            if visual_delay_ms > 0:
                time.sleep(visual_delay_ms / 1000.0)
            ui_interactions.append(
                {
                    "step": step_name,
                    "mode": "arkts_uitest_touch",
                    "targetId": clear_btn_id,
                    "found": True,
                    "performed": True,
                    "x": cx,
                    "y": cy,
                }
            )
            return True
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
            cleared = False
            if clear_btn_id:
                clear_info2 = locate_with_scroll_info(binary, target, clear_btn_id, evidence_path=evidence_path)
                if clear_info2 is not None and clear_info2[3]:
                    hdc(binary, target, "shell", f"uitest uiInput click {clear_info2[0]} {clear_info2[1]}", timeout=20, check=False)
                    time.sleep(0.12)
                    refreshed = locate_with_scroll_info(binary, target, target_id, evidence_path=evidence_path)
                    if refreshed is not None:
                        cx, cy, current_text, _ = refreshed
                        cleared = current_text == ""
            if not cleared and current_text:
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
        hdc(binary, target, "shell", f"uitest uiInput keyEvent {code_arg}", timeout=20, check=False)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_key", "keyCode": key_name, "found": True, "performed": True}
        )
        return True

    if atype == "sequence":
        for sub in spec.get("actions", []):
            if not perform_ui_action(
                binary, target, step_name, sub, step, given, ui_interactions, visual_delay_ms, evidence_path=evidence_path
            ):
                return False
        return True

    raise ValueError(f"Unsupported uiAction type: {atype}")


def read_real_ui_episode(
    binary: str,
    target: str,
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    visual_delay_ms: int,
    evidence_dir: Path,
) -> tuple[dict[str, Any], str]:
    evidence_dir.mkdir(parents=True, exist_ok=True)
    key = case["key"]
    hdc(binary, target, "shell", "aa", "force-stop", bundle, check=False)
    time.sleep(0.3)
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
        raise RuntimeEpisodeError(start_text.strip() or "ability start mount failed")
    wait_for_ack(binary, target, mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    ui_interactions: list[dict[str, Any]] = []
    dispatched: list[dict[str, str]] = []
    steps = case_steps(case)
    given = case.get("given", {})
    for idx, step in enumerate(steps):
        step_name = step["name"]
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
                evidence_path=evidence_dir / f"{key}.{step_name}.layout.json",
            )
        else:
            tok = uuid.uuid4().hex[:12]
            res = hdc(
                binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
                "--ps", "ltbAction", "dispatch",
                "--ps", "ltbCase", key,
                "--ps", "ltbStepIdx", str(idx),
                "--ps", "ltbToken", tok,
                check=False,
            )
            if res.returncode != 0 or "successfully" not in res.stdout:
                raise RuntimeEpisodeError((res.stdout + res.stderr).strip() or f"dispatch step {idx} failed")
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
        raise RuntimeEpisodeError((fin.stdout + fin.stderr).strip() or "finishStep start failed")
    wait_for_ack(binary, target, fin_tok)
    episode, raw_hilog = wait_for_episode_chunks(binary, target, key, evidence_dir)
    episode["uiInteractionMode"] = "real_ui"
    episode["dispatched"] = dispatched
    episode["uiInteractions"] = ui_interactions
    return episode, raw_hilog


def read_episode(binary: str, target: str, bundle: str, key: str, evidence_dir: Path) -> tuple[dict[str, Any], str]:
    evidence_dir.mkdir(parents=True, exist_ok=True)
    hdc(binary, target, "shell", "aa", "force-stop", bundle, check=False)
    hdc(binary, target, "shell", "hilog", "-r", check=False)
    start = hdc(
        binary, target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle, "--ps", "caseKey", key, check=False
    )
    if start.returncode or "successfully" not in start.stdout:
        raise RuntimeEpisodeError((start.stdout + start.stderr).strip() or "ability start failed")
    return wait_for_episode_chunks(binary, target, key, evidence_dir)


def unavailable(case: dict[str, Any], reason: str) -> dict[str, Any]:
    row: dict[str, Any] = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "not_scored",
        "observed": {},
        "invariantChecks": [],
        "runtimeBoundaryChecks": [],
        "reason": reason,
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    return row


def main() -> int:
    default_hdc = os.environ.get("HDC_BIN") or os.environ.get("HDC") or DEFAULT_HDC
    default_target = os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or DEFAULT_TARGET
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent", "no-change", "known-final"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target", default=default_target)
    parser.add_argument("--hdc", default=default_hdc)
    args = parser.parse_args()
    args.target = resolve_hdc_target(args.hdc, args.target)

    project = args.project.resolve()
    output = args.output.resolve()
    compile_info = verified_compile_receipt(project)
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = validate_bindings(migration, contract)
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if ui_mode == "real_ui" else 0

    rows: list[dict[str, Any]] = []
    episodes: list[dict[str, Any]] = []
    bundle = bundle_name(project)
    haps = sorted((project / "entry/build").rglob("*.hap"))
    hap = haps[-1] if haps else None
    hilog_dir = output.with_suffix(".hilog")
    runtime: dict[str, Any] = {
        "target": args.target,
        "apiLevel": None,
        "softwareVersion": "",
        "transport": "hdc EntryAbility/hilog",
    }
    installed = False
    external_lock = os.environ.get("LTB_ARKTS_DEVICE_LOCK_HELD") == "1"
    lock_name = hashlib.sha256(args.target.encode()).hexdigest()[:16]
    lock_ctx = contextlib.nullcontext(None) if external_lock else lock_path(f"ltb-arkts-device-{lock_name}").open("a+")
    with lock_ctx as lock:
        if lock is not None:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            if hap is None:
                raise RuntimeError("calibration HAP missing")
            targets = subprocess.run(
                [args.hdc, "list", "targets", "-v"],
                text=True,
                errors="replace",
                capture_output=True,
                check=True,
            ).stdout
            if args.target not in targets or "Connected" not in targets:
                raise RuntimeError(f"HDC target unavailable: {args.target}")
            api = int(hdc(args.hdc, args.target, "shell", "param", "get", "const.ohos.apiversion").stdout.strip())
            if api != 23:
                raise RuntimeError(f"expected API 23 device, found {api}")
            runtime["apiLevel"] = api
            runtime["softwareVersion"] = hdc(
                args.hdc, args.target, "shell", "param", "get", "const.product.software.version", check=False
            ).stdout.strip()
            install = hdc(args.hdc, args.target, "install", "-r", str(hap), timeout=180, check=False)
            if install.returncode or "successfully" not in install.stdout:
                raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                try:
                    if ui_mode == "real_ui":
                        episode, raw_hilog = read_real_ui_episode(
                            args.hdc, args.target, bundle, case, ui_actions, visual_delay_ms, hilog_dir
                        )
                    else:
                        episode, raw_hilog = read_episode(args.hdc, args.target, bundle, case["key"], hilog_dir)
                    episodes.append({"caseId": case["caseId"], "episode": episode, "rawHilog": raw_hilog})
                    rows.append(score_case(case, episode, ui_mode=ui_mode, ui_actions=ui_actions))
                except Exception as exc:
                    episodes.append({
                        "caseId": case["caseId"],
                        "error": str(exc),
                        "rawHilog": getattr(exc, "raw_hilog", ""),
                    })
                    rows.append(unavailable(case, str(exc)))
        except Exception as exc:
            rows = [unavailable(case, str(exc)) for case in contract["cases"]]
        finally:
            if installed:
                hdc(args.hdc, args.target, "shell", "aa", "force-stop", bundle, check=False)
                hdc(args.hdc, args.target, "uninstall", bundle, check=False)

    hilog_artifacts = [
        {
            "path": str(path.relative_to(output.parent)),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "bytes": path.stat().st_size,
        }
        for path in sorted(hilog_dir.glob("*"))
        if path.is_file()
    ] if hilog_dir.is_dir() else []

    write_report(
        output,
        contract["taskId"],
        "arkts",
        args.role,
        rows,
        source_inventory(project / "entry/src/main", (".ets", ".json", ".json5")),
        runtime,
        episodes,
        compile_info,
        ui_mode=ui_mode,
        ui_actions=ui_actions,
        checkpoints=contract.get("checkpoints"),
        raw_extra={"target": args.target},
        diagnostics_extra={
            "transport": "hdc_entryability_hilog",
            "target": args.target,
            "deviceSerial": args.target,
            "apiLevel": runtime["apiLevel"],
            "softwareVersion": runtime["softwareVersion"],
            "rawHilog": hilog_artifacts,
        },
    )
    return 0 if all(row["status"] != "not_scored" for row in rows) else 2


if __name__ == "__main__":
    raise SystemExit(main())
