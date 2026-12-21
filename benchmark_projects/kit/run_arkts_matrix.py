#!/usr/bin/env python3
"""Install a kit-v2 ArkTS runtime HAP and score every canonical case on OpenHarmony API 23."""
from __future__ import annotations

import argparse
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

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ltb_scoring as scoring  # noqa: E402

ROOT_SCRIPTS = Path(__file__).resolve().parents[2] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
import ltb_filelock as fcntl  # noqa: E402
from ltb_filelock import lock_path as host_lock_path  # noqa: E402
from ltb_paths import hdc_bin, resolve_hdc_target  # noqa: E402

HDC = str(hdc_bin())
CHUNK = "LTB_RUNTIME_CHUNK:"
ACK = "LTB_ACK:"


def hdc(target: str, *parts: str, timeout: int = 60) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", target, *parts], text=True, capture_output=True, timeout=timeout)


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
        logs = hdc(target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME").stdout
        for line in logs.splitlines():
            if prefix not in line:
                continue
            status = line.split(prefix, 1)[1].strip()
            if status == "OK":
                return
            raise RuntimeError(f"device ack error ({token}): {status}")
        time.sleep(0.1)
    raise RuntimeError(f"timed out waiting for LTB_ACK {token}")


def wait_for_episode_chunks(target: str, key: str, wait: float = 25.0) -> dict[str, Any] | None:
    deadline = time.monotonic() + wait
    while time.monotonic() < deadline:
        logs = hdc(target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME").stdout
        chunks: dict[int, str] = {}
        total = None
        for line in logs.splitlines():
            if CHUNK not in line:
                continue
            parts = line.split(CHUNK, 1)[1].strip().split(":", 3)
            if len(parts) != 4 or parts[0] != key:
                continue
            total = int(parts[2])
            chunks[int(parts[1])] = parts[3]
        if total and len(chunks) == total:
            return json.loads(urllib.parse.unquote("".join(chunks[i] for i in range(total))))
        time.sleep(0.25)
    return None


def read_episode(target: str, bundle: str, key: str, wait: float = 25.0) -> dict[str, Any] | None:
    hdc(target, "shell", "aa", "force-stop", bundle)
    hdc(target, "shell", "hilog", "-r")
    start = hdc(target, "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle, "--ps", "ltbCase", key)
    if "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start failed")
    return wait_for_episode_chunks(target, key, wait=wait)


def dump_layout(target: str, remote_path: str = "/data/local/tmp/ltb_layout.json") -> dict[str, Any]:
    res = hdc(target, "shell", f"uitest dumpLayout -p {remote_path}", timeout=30)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip() or "uitest dumpLayout failed")
    cat = hdc(target, "shell", f"cat {remote_path}", timeout=30)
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
    hdc(target, "shell", "uitest uiInput keyEvent Back", timeout=20)
    time.sleep(0.2)
    return True


def find_node_info(tree: dict[str, Any], target_id: str) -> tuple[int, int, str] | None:
    def walk(node: Any) -> tuple[int, int, str] | None:
        if not isinstance(node, dict):
            return None
        attrs = node.get("attributes")
        if isinstance(attrs, dict) and attrs.get("id") == target_id:
            parsed = _parse_bounds(str(attrs.get("bounds", "")))
            if parsed is not None:
                l, t, r, b = parsed
                return (l + r) // 2, (t + b) // 2, str(attrs.get("text", ""))
        for child in node.get("children", []):
            hit = walk(child)
            if hit is not None:
                return hit
        return None

    return walk(tree)


def find_node_center(tree: dict[str, Any], target_id: str) -> tuple[int, int] | None:
    hit = find_node_info(tree, target_id)
    return (hit[0], hit[1]) if hit is not None else None


def locate_with_scroll_info(target: str, target_id: str) -> tuple[int, int, str] | None:
    tree = dump_layout(target)
    hit = find_node_info(tree, target_id)
    if hit is not None:
        return hit
    if is_soft_keyboard_visible(tree):
        hdc(target, "shell", "uitest uiInput keyEvent Back", timeout=20)
        time.sleep(0.2)
        tree_kb = dump_layout(target)
        hit = find_node_info(tree_kb, target_id)
        if hit is not None:
            return hit
    # Try scrolling down up to twice if offscreen inside a Scroll container
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 1600 540 700 600", timeout=20)
        time.sleep(0.25)
        tree2 = dump_layout(target)
        hit = find_node_info(tree2, target_id)
        if hit is not None:
            return hit
    # Try scrolling back up up to twice in case we scrolled past or target is above fold
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 700 540 1800 600", timeout=20)
        time.sleep(0.25)
        tree3 = dump_layout(target)
        hit = find_node_info(tree3, target_id)
        if hit is not None:
            return hit
    return None


def locate_with_scroll(target: str, target_id: str) -> tuple[int, int] | None:
    hit = locate_with_scroll_info(target, target_id)
    return (hit[0], hit[1]) if hit is not None else None


def perform_ui_action(
    target: str,
    step_name: str,
    spec: dict[str, Any],
    step: dict[str, Any],
    ui_interactions: list[dict[str, Any]],
    visual_delay_ms: int,
) -> bool:
    atype = spec["type"]
    if atype in {"click", "clickDispatch"}:
        target_id = resolve_template(spec["targetId"], step)
        pos = locate_with_scroll(target, target_id)
        if pos is None:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_touch", "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy = pos
        hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": "arkts_uitest_touch",
                "targetId": target_id,
                "found": True,
                "performed": True,
                "x": cx,
                "y": cy,
            }
        )
        return True

    if atype == "longClick":
        target_id = resolve_template(spec["targetId"], step)
        pos = locate_with_scroll(target, target_id)
        if pos is None:
            ui_interactions.append(
                {"step": step_name, "mode": "arkts_uitest_long_press", "targetId": target_id, "found": False, "performed": False}
            )
            return False
        cx, cy = pos
        hdc(target, "shell", f"uitest uiInput longClick {cx} {cy}", timeout=20)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {
                "step": step_name,
                "mode": "arkts_uitest_long_press",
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
            target, step_name, {"type": "click", "targetId": spec["targetId"]}, step, ui_interactions, visual_delay_ms
        )

    if atype == "inputText":
        target_id = resolve_template(spec["targetId"], step)
        text = str(step.get(spec["field"], ""))
        clear_btn_id = resolve_template(spec["clearButtonId"], step) if spec.get("clearButtonId") else None
        if text == "" and clear_btn_id:
            clear_pos = locate_with_scroll(target, clear_btn_id)
            if clear_pos is not None:
                cx, cy = clear_pos
                hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20)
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
            if clear_btn_id:
                clear_pos2 = locate_with_scroll(target, clear_btn_id)
                if clear_pos2 is not None:
                    hdc(target, "shell", f"uitest uiInput click {clear_pos2[0]} {clear_pos2[1]}", timeout=20)
                    time.sleep(0.12)
                    refreshed = locate_with_scroll_info(target, target_id)
                    if refreshed is not None:
                        cx, cy, current_text = refreshed
            if current_text:
                hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20)
                time.sleep(0.1)
                hdc(target, "shell", "uitest uiInput keyEvent 2072 2017", timeout=20)
                time.sleep(0.06)
                hdc(target, "shell", "uitest uiInput keyEvent 2055", timeout=20)
                time.sleep(0.08)
        hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20)
        time.sleep(0.12)
        if text_to_type:
            segments = text_to_type.split("\n")
            for idx, seg in enumerate(segments):
                words = seg.split(" ")
                for w_idx, word in enumerate(words):
                    if word:
                        hdc(target, "shell", f"uitest uiInput text {shlex.quote(word)}", timeout=20)
                        time.sleep(0.06)
                    if w_idx < len(words) - 1:
                        hdc(target, "shell", "uitest uiInput keyEvent 2050", timeout=20)
                        time.sleep(0.04)
                if idx < len(segments) - 1:
                    hdc(target, "shell", "uitest uiInput keyEvent 2054", timeout=20)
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

    if atype == "longClickOrInputThenClick":
        target_id = resolve_template(spec["targetId"], step)
        if locate_with_scroll(target, target_id) is not None:
            return perform_ui_action(
                target, step_name, {"type": "longClick", "targetId": target_id}, step, ui_interactions, visual_delay_ms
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

    if atype == "key":
        key_name = spec["keyCode"]
        focus_id = resolve_template(spec["focusTargetId"], step) if spec.get("focusTargetId") else None
        if focus_id:
            pos = locate_with_scroll(target, focus_id)
            if pos is None:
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
            hdc(target, "shell", f"uitest uiInput click {pos[0]} {pos[1]}", timeout=20)
            time.sleep(0.1)
        elif key_name == "BACK":
            dismiss_soft_keyboard_if_visible(target)
        code_arg = "Back" if key_name == "BACK" else ("2055" if key_name == "DEL" else key_name)
        hdc(target, "shell", f"uitest uiInput keyEvent {code_arg}", timeout=20)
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
) -> dict[str, Any]:
    key = case["key"]
    hdc(target, "shell", "aa", "force-stop", bundle)
    hdc(target, "shell", "hilog", "-r")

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
    )
    if "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start mount failed")
    wait_for_ack(target, mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    ui_interactions: list[dict[str, Any]] = []
    dispatched: list[dict[str, str]] = []
    steps = scoring.steps(case)
    for idx, step in enumerate(steps):
        step_name = step["name"]
        dispatched.append({"name": step_name})
        action_spec = ui_actions.get(step_name)
        if action_spec is not None:
            performed = perform_ui_action(target, step_name, action_spec, step, ui_interactions, visual_delay_ms)
            # Marker controls are tappable only; payload-bearing fixture steps still need
            # the full step JSON delivered through the existing dispatch channel.
            if action_spec.get("type") == "clickDispatch":
                if not performed:
                    continue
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
                    "ltbStepIdx",
                    str(idx),
                    "--ps",
                    "ltbToken",
                    tok,
                )
                if "successfully" not in res.stdout:
                    raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch step {idx} failed")
                wait_for_ack(target, tok)
                if visual_delay_ms > 0:
                    time.sleep(visual_delay_ms / 1000.0)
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
                "ltbStepIdx",
                str(idx),
                "--ps",
                "ltbToken",
                tok,
            )
            if "successfully" not in res.stdout:
                raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch step {idx} failed")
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
    )
    if "successfully" not in fin.stdout:
        raise RuntimeError((fin.stdout + fin.stderr).strip() or "finishStep start failed")
    episode = wait_for_episode_chunks(target, key, wait=25.0)
    if episode is None:
        raise RuntimeError("no runtime episode emitted in finishStep")
    episode["uiInteractionMode"] = "real_ui"
    episode["dispatched"] = dispatched
    episode["uiInteractions"] = ui_interactions
    return episode


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--migration", type=Path, required=True)
    p.add_argument("--role", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--target", default=None)
    p.add_argument("--visual-delay-ms", type=int, default=None)
    a = p.parse_args()
    a.target = resolve_hdc_target(a.target)
    project, migration = a.project.resolve(), a.migration.resolve()
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = (
        a.visual_delay_ms
        if a.visual_delay_ms is not None
        else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if ui_mode == "real_ui" else 0)
    )
    hap = project / "entry/build/ltb-runtime/ltb-runtime.hap"
    match = re.search(r"bundleName\"?\s*:\s*['\"]([^'\"]+)", (project / "AppScope/app.json5").read_text())
    bundle = match.group(1) if match else ""
    lock_path = host_lock_path(f"ltb-arkts-device-{hashlib.sha256(a.target.encode()).hexdigest()[:16]}")
    rows, setup = [], None
    with lock_path.open("a+") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        installed = False
        try:
            if not hap.is_file() or not bundle:
                raise RuntimeError("runtime HAP or bundleName missing")
            targets = subprocess.run([HDC, "list", "targets"], text=True, capture_output=True, timeout=30).stdout
            if a.target not in targets:
                raise RuntimeError(f"OpenHarmony target {a.target} unavailable: {targets.strip()}")
            hdc(a.target, "uninstall", bundle)
            installed = True
            q = hdc(a.target, "install", "-r", str(hap), timeout=120)
            if "successfully" not in q.stdout:
                raise RuntimeError((q.stdout + q.stderr).strip() or "HAP install failed")
            for case in contract["cases"]:
                if ui_mode == "real_ui":
                    try:
                        episode = read_real_ui_episode(a.target, bundle, case, ui_actions, visual_delay_ms)
                    except Exception as case_error:
                        rows.append(scoring.not_scored(case, str(case_error)))
                        continue
                else:
                    episode = read_episode(a.target, bundle, case["key"])
                    if episode is None:
                        rows.append(scoring.not_scored(case, "no runtime episode emitted"))
                        continue
                if not episode.get("mounted") or not episode.get("uiRendered"):
                    rows.append(scoring.not_scored(case, "page/activity UI not mounted: " + str(episode.get("error"))))
                    continue
                row = {"caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                       **scoring.score_case(case, episode), "episodeError": episode.get("error")}
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                rows.append(row)
        except Exception as error:
            setup = str(error)
            rows = [scoring.not_scored(c, setup) for c in contract["cases"]]
        finally:
            if installed and bundle:
                try:
                    hdc(a.target, "shell", "aa", "force-stop", bundle)
                    hdc(a.target, "uninstall", bundle)
                except Exception:
                    pass
            fcntl.flock(lock.fileno(), fcntl.LOCK_UN)
    rep = scoring.report(contract, "arkts", a.role, "OpenHarmony API23 EntryAbility owner probe (kit-v2)",
                         "hdc_entryability_hilog", project, rows, setup, hap.is_file())
    scoring.write(a.output, rep)
    print(json.dumps(rep["semantic"]["summary"]))
    return 0 if rep["semantic"]["summary"]["notScored"] == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
