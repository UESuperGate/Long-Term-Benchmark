#!/usr/bin/env python3
"""Install the API 23 ArkUI app and score page-triggered hybrid-search episodes."""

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

ROOT_SCRIPTS = Path(__file__).resolve().parents[5] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_checkpoints import score_checkpoints  # noqa: E402


HDC = os.environ.get("HDC_BIN") or os.environ.get("HDC") or str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc")
TARGET = os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or "127.0.0.1:10178"
MARKER = "LTB_RUNTIME:"
CHUNK = "LTB_RUNTIME_CHUNK:"
ACK = "LTB_ACK:"

KEYCODE_A = "2017"
KEYCODE_SPACE = "2050"
KEYCODE_ENTER = "2054"
KEYCODE_DEL = "2055"
KEYCODE_CTRL_LEFT = "2072"


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(key in actual and contains(actual[key], value) for key, value in expected.items())
    return actual == expected


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def hdc(*parts: str, timeout: int = 30, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", TARGET, *parts], text=True, capture_output=True, timeout=timeout, check=check)


def bundle_name(project: Path) -> str:
    text = (project / "AppScope/app.json5").read_text()
    match = re.search(r"bundleName\s*:\s*['\"]([^'\"]+)", text)
    if not match:
        raise RuntimeError("bundleName missing from AppScope/app.json5")
    return match.group(1)


def case_steps(case: dict[str, Any]) -> list[dict[str, Any]]:
    event = case["event"]
    return list(event["steps"]) if "steps" in event else [event]


def resolve_template(template: str, step: dict[str, Any]) -> str:
    def _replace(match: re.Match[str]) -> str:
        val = step.get(match.group(1))
        if val is None:
            return ""
        if isinstance(val, bool):
            return "true" if val else "false"
        return str(val)

    return re.sub(r"\{([A-Za-z0-9_]+)\}", _replace, template)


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
    given: dict[str, Any],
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
            hdc("shell", f"uitest uiInput keyEvent {KEYCODE_CTRL_LEFT} {KEYCODE_A}", timeout=20, check=False)
            time.sleep(0.06)
            hdc("shell", f"uitest uiInput keyEvent {KEYCODE_DEL}", timeout=20, check=False)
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
                        hdc("shell", f"uitest uiInput keyEvent {KEYCODE_SPACE}", timeout=20, check=False)
                        time.sleep(0.04)
                if idx < len(segments) - 1:
                    hdc("shell", f"uitest uiInput keyEvent {KEYCODE_ENTER}", timeout=20, check=False)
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
        key_map = {"BACK": "Back", "DEL": KEYCODE_DEL, "ENTER": KEYCODE_ENTER, "SPACE": KEYCODE_SPACE}
        code_arg = key_map.get(key_name, key_name)
        hdc("shell", f"uitest uiInput keyEvent {code_arg}", timeout=20, check=False)
        if visual_delay_ms > 0:
            time.sleep(visual_delay_ms / 1000.0)
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_key", "keyCode": key_name, "found": True, "performed": True}
        )
        return True

    if atype == "sequence":
        for sub in spec.get("actions", []):
            if not perform_ui_action(step_name, sub, step, given, ui_interactions, visual_delay_ms, evidence_path=evidence_path):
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
    expected_ui_steps = [step["name"] for step in case_steps(case) if step["name"] in ui_actions]
    raw_rows = episode.get("uiInteractions")
    ui_rows = [row for row in raw_rows if isinstance(row, dict)] if isinstance(raw_rows, list) else []
    if episode.get("uiInteractionMode") != "real_ui":
        return False, ui_rows, expected_ui_steps
    all_performed = bool(ui_rows) and all(row.get("found") is True and row.get("performed") is True for row in ui_rows)
    if not expected_ui_steps:
        return all(row.get("found") is True and row.get("performed") is True for row in ui_rows), ui_rows, expected_ui_steps
    recorded_steps = [row.get("step") for row in ui_rows]
    dedup_steps = [s for idx, s in enumerate(recorded_steps) if idx == 0 or s != recorded_steps[idx - 1]]
    return dedup_steps == expected_ui_steps and all_performed, ui_rows, expected_ui_steps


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


def checks(case: dict[str, Any], episode: dict[str, Any]) -> list[dict[str, Any]]:
    before, after, observed = episode["before"], episode["after"], episode["observed"]
    state, prior = after.get("state", {}), before.get("state", {})
    effects = observed.get("effects", [])
    key = case["key"]
    if key == "enable_supported":
        values = [state.get("query") == prior.get("query"), effects == []]
    elif key == "concurrent_dispatch":
        values = [{item.get("leaf") for item in effects} == {"lexical_http", "semantic_http"}, state.get("phase") == "loading"]
    elif key == "both_sources_lexical_first":
        values = [state.get("lexicalTitles") == ["Paris", "Paris,_Texas"], all("#" in title for title in state.get("semanticTitles", [])), state.get("sections") == ["lexical", "semantic"]]
    elif key == "both_sources_semantic_first":
        values = [bool(state.get("lexicalTitles")) and bool(state.get("semanticTitles")), state.get("sections") == ["semantic", "lexical"]]
    elif key == "lexical_failure_fallback":
        values = [state.get("semanticTitles") == ["History_of_Paris#Origins"], state.get("phase") == "success"]
    elif key == "semantic_failure_fallback":
        values = [state.get("lexicalTitles") == ["Paris"] and state.get("semanticTitles") == [], state.get("sections") == ["lexical"]]
    elif key == "both_fail":
        values = [state.get("phase") == "error" and not state.get("lexicalTitles") and not state.get("semanticTitles"), state.get("query") == "Paris"]
    elif key == "retry_recovers":
        values = [prior.get("phase") == "error" and state.get("phase") == "success", [item.get("attempt") for item in effects] == [2, 2]]
    elif key == "feedback_mapping":
        values = [state.get("semanticTitles") == prior.get("semanticTitles"), bool(effects) and effects[0].get("payload", {}).get("position") == 1]
    elif key == "positive_feedback_second_item":
        values = [state.get("semanticTitles") == prior.get("semanticTitles"), bool(effects) and effects[0].get("payload", {}).get("position") == 2 and effects[0].get("payload", {}).get("elementId") == "thumb_up"]
    elif key == "prefix_sufficient_skips_fulltext":
        values = [state.get("lexicalTitles") == ["Paris", "Paris_commune", "Paris_Metro"], [item.get("leaf") for item in effects] == ["prefix_http", "semantic_http"]]
    elif key == "semantic_empty_response_notice":
        values = [state.get("notice") == "semantic_empty" and state.get("sections") == ["lexical"], state.get("lexicalTitles") == ["Paris", "Paris,_Texas", "Paris_Commune"]]
    elif key == "retry_partial_recovery":
        values = [prior.get("phase") == "error" and state.get("phase") == "success" and state.get("notice") == "lexical_empty", [item.get("attempt") for item in effects] == [2, 2]]
    else:
        values = [state.get("query") == prior.get("query"), after.get("persistence", {}).get("hybridEnabled") is False]
    return [{
        "invariant": text,
        "passed": values[index],
        "evidence": {"before": before, "after": after, "effects": effects},
    } for index, text in enumerate(case["invariants"])]


def boundary_checks(episode: dict[str, Any]) -> list[dict[str, Any]]:
    before, after, observed = episode["before"], episode["after"], episode["observed"]
    calls = observed.get("leafCalls", [])
    owner = before.get("pageOwnerId")
    url_checks = []
    for call in calls:
        parsed = urllib.parse.urlparse(call.get("url", ""))
        query = urllib.parse.parse_qs(parsed.query)
        leaf = call.get("leaf")
        if leaf == "semantic_http":
            url_checks.append(parsed.netloc == "semantic-search.wmcloud.org" and
                              query.get("query") == ["Paris"] and query.get("k") == ["3"] and
                              query.get("table") == ["frwiki_sections"] and
                              query.get("include_text") == ["true"])
        else:
            expected_mode = "prefix" if leaf == "prefix_http" else "text"
            url_checks.append(parsed.netloc == "fr.wikipedia.org" and
                              query.get("action") == ["query"] and query.get("format") == ["json"] and
                              query.get("gsrwhat") == [expected_mode] and query.get("gsrsearch") == ["Paris"])
    effects = observed.get("effects", [])
    http_effects_backed = all(
        effect.get("leaf") not in {"prefix_http", "fulltext_http", "lexical_http", "semantic_http"} or
        (effect.get("leaf") == "semantic_http" and any(call.get("leaf") == "semantic_http" for call in calls)) or
        (effect.get("leaf") in {"prefix_http", "fulltext_http"} and
         any(call.get("leaf") == effect.get("leaf") for call in calls)) or
        (effect.get("leaf") == "lexical_http" and
         any(call.get("leaf") in {"prefix_http", "fulltext_http"} for call in calls))
        for effect in effects
    )
    semantic_mapping = not after.get("state", {}).get("semanticTitles") or (
        any(call.get("leaf") == "semantic_http" and call.get("status") == "completed" for call in calls) and
        all("#" in title for title in after["state"]["semanticTitles"])
    )
    values = [
        ("one mounted Index owner supplies before, event, and after state",
         bool(owner) and owner == after.get("pageOwnerId") == observed.get("pageOwnerId")),
        ("observed state is read from the page-owned HybridSearchPageStore",
         observed.get("state") == after.get("state")),
        ("every controlled transport call has the production HttpSearchLeaf URL mapping",
         all(url_checks)),
        ("reported HTTP effects are backed by controlled transport call records", http_effects_backed),
        ("semantic transport payloads are mapped to section-qualified titles by HttpSearchLeaf", semantic_mapping),
    ]
    return [{"check": name, "passed": passed} for name, passed in values]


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
        "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
        "--ps", "ltbAction", "mount",
        "--ps", "ltbCase", key,
        "--ps", "ltbToken", mount_tok,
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
    given = case.get("given", {})
    for idx, step in enumerate(steps):
        step_name = step["name"]
        dispatched.append({"name": step_name})
        action_spec = ui_actions.get(step_name)
        if action_spec is not None:
            perform_ui_action(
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
                "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
                "--ps", "ltbAction", "dispatch",
                "--ps", "ltbCase", key,
                "--ps", "ltbStepIdx", str(idx),
                "--ps", "ltbToken", tok,
                check=False,
            )
            if res.returncode != 0 or "successfully" not in res.stdout:
                raise RuntimeError((res.stdout + res.stderr).strip() or f"dispatch step {idx} failed")
            wait_for_ack(tok)
            if visual_delay_ms > 0:
                time.sleep(visual_delay_ms / 1000.0)

    fin_tok = uuid.uuid4().hex[:12]
    fin = hdc(
        "shell", "aa", "start", "-a", "EntryAbility", "-b", bundle,
        "--ps", "ltbAction", "finish",
        "--ps", "ltbCase", key,
        "--ps", "ltbToken", fin_tok,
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


def read_episode(bundle: str, key: str) -> dict[str, Any]:
    hdc("shell", "aa", "force-stop", bundle, check=False)
    hdc("shell", "hilog", "-r")
    start = hdc("shell", "aa", "start", "-a", "EntryAbility", "-b", bundle, "--ps", "caseKey", key, check=False)
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start failed")
    deadline = time.monotonic() + 15
    while time.monotonic() < deadline:
        logs = hdc("shell", "hilog", "-x", "-e", "LTB_RUNTIME", check=False)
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
    raise RuntimeError(f"device observer timed out for {key}")


def unavailable_rows(contract: dict[str, Any], reason: str) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for case in contract["cases"]:
        row: dict[str, Any] = {
            "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
            "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [], "reason": reason,
        }
        if case.get("checkpointId"):
            row["checkpointId"] = case["checkpointId"]
        rows.append(row)
    return rows


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    args.output = args.output.resolve()
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")) if ui_mode == "real_ui" else 0

    haps = sorted((args.project / "entry/build").rglob("*.hap"))
    hap = haps[-1] if haps else None
    production = sorted(
        path for path in (args.project / "entry/src/main/ets").rglob("*.ets")
        if "/evaluator/" not in str(path) and "/.benchmark-evaluator/" not in str(path)
    )
    sources = [{"path": str(path.relative_to(args.project)), "sha256": sha256(path)} for path in production]
    rows: list[dict[str, Any]] = []
    raw_episodes: dict[str, Any] = {}
    error = ""
    api_level = None
    bundle = ""
    installed = False
    hilog_dir = args.output.with_suffix(".hilog")
    lock_name = hashlib.sha256(TARGET.encode()).hexdigest()[:16]
    lock_handle = open(f"/tmp/ltb-arkts-device-{lock_name}", "a+")
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_EX)
    if hap is None:
        error = "API23 HAP is missing; run buildCommand before semanticCommand"
    else:
        try:
            targets = hdc("list", "targets").stdout.splitlines()
            if TARGET not in [value.strip() for value in targets]:
                raise RuntimeError(f"HDC target {TARGET} is not connected")
            api_level = int(hdc("shell", "param", "get", "const.ohos.apiversion").stdout.strip())
            if api_level != 23:
                raise RuntimeError(f"expected API 23 device, found API {api_level}")
            bundle = bundle_name(args.project)
            install = hdc("install", "-r", str(hap), timeout=90, check=False)
            if install.returncode != 0 or "successfully" not in install.stdout:
                raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                try:
                    if ui_mode == "real_ui":
                        episode = read_real_ui_episode(bundle, case, ui_actions, visual_delay_ms, hilog_dir)
                    else:
                        episode = read_episode(bundle, case["key"])
                    raw_episodes[case["caseId"]] = episode
                    invariant_checks = checks(case, episode)
                    runtime_checks = boundary_checks(episode)
                    ui_ok, ui_rows, _ = evaluate_ui_interactions(case, episode, ui_mode, ui_actions)
                    absent = set(case["expected"].get("absentEffects", []))
                    expected_projection = {k: v for k, v in case["expected"].items() if k != "absentEffects"}
                    effect_tokens = {
                        token
                        for item in episode["observed"].get("effects", [])
                        if isinstance(item, dict)
                        for token in (item.get("leaf"), item.get("name"))
                        if token
                    }
                    passed = contains(episode["observed"], expected_projection) and \
                        absent.isdisjoint(effect_tokens) and \
                        ui_ok and \
                        all(row["passed"] for row in invariant_checks) and \
                        all(row["passed"] for row in runtime_checks)
                    row: dict[str, Any] = {
                        "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                        "status": "pass" if passed else "fail", "productionSources": sources,
                        "invokedProductionMethods": [step["name"] for step in case.get("setup", [])] + [case["event"]["name"]],
                        "checkpoints": [{"label": "before", "state": episode["before"]}, {"label": "after", "state": episode["after"]}],
                        "observed": episode["observed"], "invariantChecks": invariant_checks, "transitionExecuted": True,
                        "runtimeBoundaryChecks": runtime_checks,
                        "deviceEvidence": {"serial": TARGET, "apiLevel": api_level, "entryAbility": "EntryAbility", "surface": "ArkUI"},
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    if ui_mode == "real_ui":
                        row["uiInteractionMode"] = "real_ui"
                        row["uiInteractions"] = ui_rows
                    rows.append(row)
                except (RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
                    row = {
                        "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                        "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [], "reason": str(failure),
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    rows.append(row)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as failure:
            error = str(failure)
        finally:
            if installed:
                hdc("shell", "aa", "force-stop", bundle, check=False)
                hdc("uninstall", bundle, check=False)
    if error:
        rows = unavailable_rows(contract, error)
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
    lock_handle.close()
    count = lambda status: sum(row["status"] == status for row in rows)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    raw = args.output.with_suffix(".raw.json")
    raw.write_text(json.dumps({
        "schemaVersion": 1, "taskId": contract["taskId"], "platform": "arkts", "role": args.role,
        "uiInteractionMode": ui_mode, "target": TARGET, "episodes": raw_episodes, "error": error or None,
    }, indent=2) + "\n")
    hilog_artifacts = [
        {"path": str(path.relative_to(args.output.parent)), "sha256": sha256(path), "bytes": path.stat().st_size}
        for path in sorted(hilog_dir.glob("*")) if path.is_file()
    ] if hilog_dir.is_dir() else []
    semantic_payload: dict[str, Any] = {
        "passed": count("pass"), "failed": count("fail"), "notScored": count("not_scored"),
        "total": len(rows), "cases": rows,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps
    ui_telemetry = ui_verification_summary(rows, ui_mode, ui_actions)
    report = {
        "schemaVersion": 1, "taskId": contract["taskId"], "platform": "arkts", "role": args.role,
        "uiInteractionMode": ui_mode,
        "observationMode": "runtime_state_transition", "runtime": "api23_entryability_arkui_device",
        "codeGeneration": {"passed": None, "changedProductionFiles": []},
        "compile": {"passed": hap is not None, "command": ["hvigorw", "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"],
                    "artifacts": [] if hap is None else [{"path": str(hap.relative_to(args.project)), "sha256": sha256(hap), "bytes": hap.stat().st_size}]},
        "semantic": semantic_payload,
        "uiVerification": ui_telemetry,
        "diagnostics": {
            "adapter": "ready" if not error and count("not_scored") == 0 else "unavailable",
            "transport": "hdc_entryability_hilog",
            "uiInteractionMode": ui_mode,
            "target": TARGET,
            "deviceSerial": TARGET,
            "deviceApi": api_level,
            "runtimeCompile": {"passed": hap is not None},
            "sourceObserver": False,
            "rawEvidence": {"path": raw.name, "sha256": sha256(raw), "bytes": raw.stat().st_size},
            "rawHilog": hilog_artifacts,
        },
    }
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
