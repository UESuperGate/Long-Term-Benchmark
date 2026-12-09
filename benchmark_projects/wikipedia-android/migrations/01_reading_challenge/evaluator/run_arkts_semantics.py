#!/usr/bin/env python3
"""Install the API 23 ArkUI app and score real-UI page-triggered production-store episodes."""

from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
import re
import subprocess
import time
import urllib.parse
import uuid
from pathlib import Path
from typing import Any


HDC = os.environ.get("HDC_BIN") or os.environ.get("HDC") or "/Users/z1an/Library/OpenHarmony/Sdk/23/toolchains/hdc"
TARGET = os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or "127.0.0.1:10178"
CHUNK_MARKER = "LTB_RUNTIME_CHUNK:"
ACK_MARKER = "LTB_ACK:"


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(key in actual and contains(actual[key], value) for key, value in expected.items())
    return actual == expected


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def hdc(target: str, *parts: str, timeout: int = 30, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([HDC, "-t", target, *parts], text=True, capture_output=True, timeout=timeout, check=check)


def bundle_name(project: Path) -> str:
    text = (project / "AppScope/app.json5").read_text()
    match = re.search(r"bundleName\s*:\s*['\"]([^'\"]+)", text)
    if not match:
        raise RuntimeError("bundleName missing from AppScope/app.json5")
    return match.group(1)


def _parse_bounds(bounds: str) -> tuple[int, int, int, int] | None:
    nums = [int(n) for n in re.findall(r"-?\d+", bounds)]
    if len(nums) != 4:
        return None
    left, top, right, bottom = nums
    if right <= left or bottom <= top:
        return None
    return left, top, right, bottom


def dump_layout(target: str, remote_path: str = "/data/local/tmp/ltb_rc_layout.json") -> dict[str, Any]:
    res = hdc(target, "shell", f"uitest dumpLayout -p {remote_path}", timeout=30, check=False)
    if res.returncode != 0:
        raise RuntimeError((res.stdout + res.stderr).strip() or "uitest dumpLayout failed")
    cat = hdc(target, "shell", f"cat {remote_path}", timeout=30, check=False)
    if cat.returncode != 0 or not cat.stdout.strip():
        raise RuntimeError((cat.stdout + cat.stderr).strip() or "failed reading layout json")
    return json.loads(cat.stdout)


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
            for key in ("bundleName", "id", "key", "type"):
                val = str(attrs.get(key, "")).lower()
                if any(tok in val for tok in ("inputmethod", "softkeyboard")):
                    return True
        for child in node.get("children", []):
            if walk(child):
                return True
        return False

    return walk(tree)


def find_node_info(tree: dict[str, Any], target_id: str) -> tuple[int, int, str] | None:
    def walk(node: Any) -> tuple[int, int, str] | None:
        if not isinstance(node, dict):
            return None
        attrs = node.get("attributes")
        if isinstance(attrs, dict) and attrs.get("id") == target_id:
            parsed = _parse_bounds(str(attrs.get("bounds", "")))
            if parsed is not None:
                left, top, right, bottom = parsed
                return (left + right) // 2, (top + bottom) // 2, str(attrs.get("text", ""))
        for child in node.get("children", []):
            hit = walk(child)
            if hit is not None:
                return hit
        return None

    return walk(tree)


def locate_with_scroll(target: str, target_id: str) -> tuple[int, int] | None:
    tree = dump_layout(target)
    hit = find_node_info(tree, target_id)
    if hit is not None:
        return hit[0], hit[1]
    if is_soft_keyboard_visible(tree):
        hdc(target, "shell", "uitest uiInput keyEvent Back", timeout=20, check=False)
        time.sleep(0.2)
        tree_kb = dump_layout(target)
        hit = find_node_info(tree_kb, target_id)
        if hit is not None:
            return hit[0], hit[1]
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 1600 540 700 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_down = dump_layout(target)
        hit = find_node_info(tree_down, target_id)
        if hit is not None:
            return hit[0], hit[1]
    for _ in range(2):
        hdc(target, "shell", "uitest uiInput swipe 540 700 540 1800 600", timeout=20, check=False)
        time.sleep(0.25)
        tree_up = dump_layout(target)
        hit = find_node_info(tree_up, target_id)
        if hit is not None:
            return hit[0], hit[1]
    return None


def perform_ui_action(
    target: str,
    step_name: str,
    spec: dict[str, Any],
    ui_interactions: list[dict[str, Any]],
    visual_delay_ms: int,
) -> bool:
    if spec.get("type") != "click":
        raise ValueError(f"Unsupported uiAction type: {spec.get('type')}")
    target_id = str(spec["targetId"])
    pos = locate_with_scroll(target, target_id)
    if pos is None:
        ui_interactions.append(
            {"step": step_name, "mode": "arkts_uitest_touch", "targetId": target_id, "found": False, "performed": False}
        )
        return False
    cx, cy = pos
    click = hdc(target, "shell", f"uitest uiInput click {cx} {cy}", timeout=20, check=False)
    performed = click.returncode == 0
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)
    ui_interactions.append(
        {
            "step": step_name,
            "mode": "arkts_uitest_touch",
            "targetId": target_id,
            "found": True,
            "performed": performed,
            "x": cx,
            "y": cy,
        }
    )
    return performed


def wait_for_ack(target: str, token: str, timeout: float = 15.0) -> None:
    prefix = f"{ACK_MARKER}{token}:"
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


def wait_for_episode_chunks(target: str, key: str, timeout: float = 25.0) -> dict[str, Any]:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        logs = hdc(target, "shell", "hilog", "-x", "-T", "LTB_RUNTIME", check=False).stdout
        chunks: dict[int, str] = {}
        total: int | None = None
        for line in logs.splitlines():
            if CHUNK_MARKER not in line:
                continue
            parts = line.split(CHUNK_MARKER, 1)[1].strip().split(":", 3)
            if len(parts) != 4 or parts[0] != key:
                continue
            total = int(parts[2])
            chunks[int(parts[1])] = parts[3]
        if total and len(chunks) == total:
            payload = urllib.parse.unquote("".join(chunks[idx] for idx in range(total)))
            return json.loads(payload)
        time.sleep(0.2)
    raise RuntimeError(f"device observer timed out for {key}")


def read_real_ui_episode(
    target: str,
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    visual_delay_ms: int,
) -> dict[str, Any]:
    key = case["key"]
    hdc(target, "shell", "aa", "force-stop", bundle, check=False)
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
    if start.returncode != 0 or "successfully" not in start.stdout:
        raise RuntimeError((start.stdout + start.stderr).strip() or "ability start mount failed")
    wait_for_ack(target, mount_tok)
    if visual_delay_ms > 0:
        time.sleep(visual_delay_ms / 1000.0)

    ui_interactions: list[dict[str, Any]] = []
    dispatched: list[dict[str, str]] = []
    setup_steps = case.get("setup", [])
    for step in setup_steps:
        step_name = step["name"]
        spec = ui_actions.get(step_name)
        if spec is None:
            raise RuntimeError(f"missing uiAction spec for setup step {step_name}")
        perform_ui_action(target, step_name, spec, ui_interactions, visual_delay_ms)
        dispatched.append({"name": step_name})

    if setup_steps:
        before_tok = uuid.uuid4().hex[:12]
        cap = hdc(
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
            "captureBefore",
            "--ps",
            "ltbCase",
            key,
            "--ps",
            "ltbToken",
            before_tok,
            check=False,
        )
        if cap.returncode != 0 or "successfully" not in cap.stdout:
            raise RuntimeError((cap.stdout + cap.stderr).strip() or "captureBefore start failed")
        wait_for_ack(target, before_tok)

    event_name = case["event"]["name"]
    event_spec = ui_actions.get(event_name)
    if event_spec is None:
        raise RuntimeError(f"missing uiAction spec for event {event_name}")
    perform_ui_action(target, event_name, event_spec, ui_interactions, visual_delay_ms)
    dispatched.append({"name": event_name})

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
        raise RuntimeError((fin.stdout + fin.stderr).strip() or "finish start failed")
    wait_for_ack(target, fin_tok)
    episode = wait_for_episode_chunks(target, key)
    episode["uiInteractionMode"] = "real_ui"
    episode["uiInteractions"] = ui_interactions
    episode["dispatched"] = dispatched
    return episode


def ui_steps_verified(case: dict[str, Any], episode: dict[str, Any], ui_actions: dict[str, Any]) -> bool:
    if episode.get("uiInteractionMode") != "real_ui":
        return False
    ui_rows = episode.get("uiInteractions")
    if not isinstance(ui_rows, list) or not ui_rows:
        return False
    expected_steps = [
        step["name"]
        for step in [*case.get("setup", []), case["event"]]
        if isinstance(step, dict) and step.get("name") in ui_actions
    ]
    if len(ui_rows) != len(expected_steps):
        return False
    for expected_step, row in zip(expected_steps, ui_rows):
        if not isinstance(row, dict):
            return False
        if row.get("step") != expected_step:
            return False
        if row.get("targetId") != ui_actions[expected_step].get("targetId"):
            return False
        if row.get("found") is not True or row.get("performed") is not True:
            return False
    return True


def checks(case: dict[str, Any], episode: dict[str, Any]) -> list[dict[str, Any]]:
    before, after, observed = episode["before"], episode["after"], episode["observed"]
    pb, pa = before.get("persistence", {}), after.get("persistence", {})
    state, effects = after.get("state", {}), observed.get("effects", [])
    values = {
        "before_start": [after.get("clockDate") == case["given"]["clockDate"], pa.get("unchanged") is True],
        "start_not_enrolled": [state.get("name") == "not_enrolled", pa.get("unchanged") is True],
        "enroll": [pa.get("streak") == 0, state.get("streak") == 0],
        "first_read": [state.get("streak") == 1, effects == ["heartbeat_requested", "widget_update_requested"]],
        "duplicate_same_day": [pa.get("streak") == pb.get("streak"), effects == []],
        "next_day_continues": [state.get("streak") == 2, pa.get("lastReadDate") == after.get("clockDate")],
        "gap_resets": [pa.get("streak") == 0, effects == []],
        "read_after_reset": [pb.get("streak") == 0 and pa.get("streak") == 1, pa.get("streak") != 4],
        "goal_completion": [state.get("name") == "challenge_completed" and state.get("streak") == 25, pa.get("streak") == state.get("streak")],
        "post_end_broken_rejected": [pa.get("unchanged") is True, effects == []],
        "not_enrolled_read_ignored": [pa.get("enrolled") is False and pa.get("unchanged") is True, effects == []],
        "post_completion_read_ignored": [state.get("name") == "challenge_completed" and pa.get("streak") == 25, pa.get("unchanged") is True and effects == []],
        "post_end_active_buffer_continues": [state.get("name") == "streak_read_today" and state.get("streak") == 11, pa.get("lastReadDate") == after.get("clockDate") and effects == ["heartbeat_requested", "widget_update_requested"]],
        "after_remove_date_removed": [state.get("name") == "challenge_removed" and pa.get("unchanged") is True, effects == []],
    }[case["key"]]
    return [{
        "invariant": text,
        "passed": values[index],
        "evidence": {"before": before, "after": after, "effects": effects},
    } for index, text in enumerate(case["invariants"])]


def boundary_checks(episode: dict[str, Any], ui_ok: bool) -> list[dict[str, Any]]:
    before, after, observed = episode["before"], episode["after"], episode["observed"]
    owner = before.get("pageOwnerId")
    items = [
        ("one mounted Index owner supplies before, event, and after state",
         bool(owner) and owner == after.get("pageOwnerId") == observed.get("pageOwnerId")),
        ("observed state is the page-owned store state captured after the owner action",
         observed.get("state") == after.get("state")),
        ("observed persistence is the reopened ArkData value captured after the owner action",
         observed.get("persistence") == after.get("persistence")),
        ("every user UI step executed via real on-screen control interaction", ui_ok),
    ]
    return [{"check": name, "passed": passed} for name, passed in items]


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
    parser.add_argument("--target", default=TARGET)
    parser.add_argument("--visual-delay-ms", type=int, default=int(os.environ.get("LTB_VISUAL_DELAY_MS", "150")))
    args = parser.parse_args()
    args.project = args.project.resolve()
    target = args.target
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "arkts/bindings.json").read_text())
    ui_actions = bindings.get("uiActions", {})
    haps = sorted((args.project / "entry/build").rglob("*.hap"))
    hap = haps[-1] if haps else None
    production = sorted(path for path in (args.project / "entry/src/main/ets").rglob("*.ets") if "/evaluator/" not in str(path))
    sources = [{"path": str(path.relative_to(args.project)), "sha256": sha256(path)} for path in production]
    rows: list[dict[str, Any]] = []
    error = ""
    api_level = None
    bundle = ""
    installed = False
    lock_name = hashlib.sha256(target.encode()).hexdigest()[:16]
    lock_handle = open(f"/tmp/ltb-arkts-device-{lock_name}", "a+")
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_EX)
    if hap is None:
        error = "API23 HAP is missing; run buildCommand before semanticCommand"
    else:
        try:
            targets = hdc(target, "list", "targets").stdout.splitlines()
            if target not in [value.strip() for value in targets]:
                raise RuntimeError(f"HDC target {target} is not connected")
            api_level = int(hdc(target, "shell", "param", "get", "const.ohos.apiversion").stdout.strip())
            if api_level != 23:
                raise RuntimeError(f"expected API 23 device, found API {api_level}")
            bundle = bundle_name(args.project)
            install = hdc(target, "install", "-r", str(hap), timeout=90, check=False)
            if install.returncode != 0 or "successfully" not in install.stdout:
                raise RuntimeError((install.stdout + install.stderr).strip() or "HAP install failed")
            installed = True
            for case in contract["cases"]:
                try:
                    episode = read_real_ui_episode(target, bundle, case, ui_actions, args.visual_delay_ms)
                    if episode.get("mounted") is not True or episode.get("uiRendered") is not True:
                        row_unmounted: dict[str, Any] = {
                            "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                            "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [],
                            "reason": "ArkUI Index page did not remain mounted/rendered",
                        }
                        if case.get("checkpointId"):
                            row_unmounted["checkpointId"] = case["checkpointId"]
                        rows.append(row_unmounted)
                        continue
                    invariant_checks = checks(case, episode)
                    ui_ok = ui_steps_verified(case, episode, ui_actions)
                    runtime_checks = boundary_checks(episode, ui_ok)
                    passed = contains(episode["observed"], case["expected"]) and \
                        all(row["passed"] for row in invariant_checks) and \
                        all(row["passed"] for row in runtime_checks)
                    row: dict[str, Any] = {
                        "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                        "status": "pass" if passed else "fail", "productionSources": sources,
                        "invokedProductionMethods": [step["name"] for step in case.get("setup", [])] + [case["event"]["name"]],
                        "checkpoints": [{"label": "before", "state": episode["before"]}, {"label": "after", "state": episode["after"]}],
                        "observed": episode["observed"], "invariantChecks": invariant_checks, "transitionExecuted": True,
                        "runtimeBoundaryChecks": runtime_checks,
                        "uiInteractionMode": "real_ui",
                        "uiInteractions": episode.get("uiInteractions", []),
                        "renderedFrames": episode.get("renderedFrames"),
                        "deviceEvidence": {"serial": target, "apiLevel": api_level, "entryAbility": "EntryAbility", "surface": "ArkUI"},
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    rows.append(row)
                except (RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
                    row_err: dict[str, Any] = {
                        "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                        "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [], "reason": str(failure),
                    }
                    if case.get("checkpointId"):
                        row_err["checkpointId"] = case["checkpointId"]
                    rows.append(row_err)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as failure:
            error = str(failure)
        finally:
            if installed:
                hdc(target, "shell", "aa", "force-stop", bundle, check=False)
                hdc(target, "uninstall", bundle, check=False)
    if error:
        rows = unavailable_rows(contract, error)
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
    lock_handle.close()
    count = lambda status: sum(row["status"] == status for row in rows)
    ui_rows_all = [item for row in rows for item in (row.get("uiInteractions") or []) if isinstance(item, dict)]
    report = {
        "schemaVersion": 1, "taskId": contract["taskId"], "platform": "arkts", "role": args.role,
        "observationMode": "runtime_state_transition", "uiInteractionMode": "real_ui",
        "runtime": "api23_entryability_arkui_device",
        "codeGeneration": {"passed": None, "changedProductionFiles": []},
        "compile": {"passed": hap is not None, "command": ["hvigorw", "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"],
                    "artifacts": [] if hap is None else [{"path": str(hap.relative_to(args.project)), "sha256": sha256(hap), "bytes": hap.stat().st_size}]},
        "semantic": {"passed": count("pass"), "failed": count("fail"), "notScored": count("not_scored"), "total": len(rows), "cases": rows},
        "diagnostics": {"adapter": "ready" if not error and count("not_scored") == 0 else "unavailable", "transport": "hdc_entryability_hilog",
                        "deviceSerial": target, "deviceApi": api_level, "uiInteractionMode": "real_ui",
                        "uiInteractionsTotal": len(ui_rows_all),
                        "uiInteractionsPerformed": sum(1 for item in ui_rows_all if item.get("found") is True and item.get("performed") is True),
                        "runtimeCompile": {"passed": hap is not None}, "sourceObserver": False},
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
