#!/usr/bin/env python3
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

MIGRATION = Path(__file__).resolve().parents[2]
CONTRACT_PATH = MIGRATION / "canonical/transitions.json"
BINDINGS_PATH = MIGRATION / "arkts/bindings.json"
DEFAULT_HDC = "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc"
DEFAULT_TARGET = "127.0.0.1:5555"
HILOG_TAG = "LTB_RUNTIME"
KEYCODE_SPACE = "2050"
KEYCODE_ENTER = "2054"
KEYCODE_DEL = "2055"
KEYCODE_CTRL_LEFT = "2072"
KEYCODE_A = "2017"
IME_BUNDLES = (
    "inputmethod",
    "com.huawei.hmos.inputmethod",
    "com.ohos.inputmethod",
    "kika",
)


def run(argv: list[str], *, check: bool = True, timeout: int = 90) -> subprocess.CompletedProcess[str]:
    return subprocess.run(argv, text=True, encoding="utf-8", errors="replace", capture_output=True, check=check, timeout=timeout)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def artifact(path: Path) -> dict[str, Any]:
    return {"path": str(path), "bytes": path.stat().st_size, "sha256": sha256(path)}


def summary(rows: list[dict[str, Any]]) -> dict[str, int]:
    return {
        "passed": sum(row["status"] == "pass" for row in rows),
        "failed": sum(row["status"] == "fail" for row in rows),
        "notScored": sum(row["status"] == "not_scored" for row in rows),
        "total": len(rows),
    }


def score_checkpoints(checkpoints: list[dict[str, Any]], rows: list[dict[str, Any]]) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    by_case = {row["caseId"]: row for row in rows}
    task_cps: list[dict[str, Any]] = []
    for cp in checkpoints:
        case_ids = list(cp.get("caseIds", []))
        cp_rows = [by_case[cid] for cid in case_ids if cid in by_case]
        passed_n = sum(r["status"] == "pass" for r in cp_rows)
        failed_n = sum(r["status"] == "fail" for r in cp_rows)
        ns_n = sum(r["status"] == "not_scored" for r in cp_rows)
        if not case_ids or ns_n > 0 or len(cp_rows) != len(case_ids):
            status = "not_scored"
        elif passed_n == len(case_ids):
            status = "pass"
        else:
            status = "fail"
        task_cps.append({
            "checkpointId": cp["checkpointId"],
            "title": cp.get("title", ""),
            "status": status,
            "passedCases": passed_n,
            "failedCases": failed_n,
            "notScoredCases": ns_n,
            "totalCases": len(case_ids),
            "caseIds": case_ids,
        })
    cp_summary = {
        "passed": sum(c["status"] == "pass" for c in task_cps),
        "failed": sum(c["status"] == "fail" for c in task_cps),
        "notScored": sum(c["status"] == "not_scored" for c in task_cps),
        "total": len(task_cps),
    }
    return cp_summary, task_cps


def bundle_name(project: Path) -> str:
    match = re.search(r'"bundleName"\s*:\s*"([^"]+)"', (project / "AppScope/app.json5").read_text(encoding="utf-8"))
    if match is None:
        raise RuntimeError("candidate bundleName is unavailable")
    return match.group(1)


def find_hap(project: Path) -> Path:
    haps = sorted((project / "entry/build").rglob("*.hap"))
    if len(haps) != 1:
        raise RuntimeError(f"expected exactly one candidate HAP, found {len(haps)}")
    return haps[0]


def source_inventory(project: Path) -> list[dict[str, Any]]:
    root = project / "entry/src/main/ets"
    rows = []
    for path in sorted(root.rglob("*.ets")):
        relative = path.relative_to(root)
        if "evaluator" in relative.parts:
            continue
        rows.append({"path": str(path.relative_to(project)), "bytes": path.stat().st_size, "sha256": sha256(path)})
    if not rows:
        raise RuntimeError("candidate production source inventory is empty")
    return rows


def validate_bindings(contract: dict[str, Any]) -> dict[str, Any]:
    bindings = json.loads(BINDINGS_PATH.read_text(encoding="utf-8"))
    if bindings.get("taskId") != contract.get("taskId") or bindings.get("observationMode") != "runtime_state_transition":
        raise RuntimeError("ArkTS binding header does not match the canonical contract")
    if bindings.get("uiInteractionMode") != "real_ui" or not isinstance(bindings.get("uiActions"), dict):
        raise RuntimeError("ArkTS bindings must declare uiInteractionMode='real_ui' and uiActions")
    expected = {(case["caseId"], case["traceDigest"]) for case in contract["cases"]}
    actual = {(case.get("caseId"), case.get("traceDigest")) for case in bindings.get("cases", [])}
    if actual != expected:
        raise RuntimeError("ArkTS bindings do not exactly cover canonical identities")
    return bindings


def effect_index(effects: list[dict[str, Any]], name: str) -> int:
    return next((index for index, effect in enumerate(effects) if effect.get("name") == name), -1)


def exact_observation(case: dict[str, Any], observed: dict[str, Any]) -> bool:
    expected = case["expected"]
    if observed.get("state") != expected.get("state") or observed.get("effects") != expected.get("effects", []):
        return False
    names = {effect.get("name") for effect in observed.get("effects", [])}
    return all(name not in names for name in expected.get("absentEffects", []))


def invariant_values(case: dict[str, Any], episode: dict[str, Any]) -> list[bool]:
    key = case["key"]
    given = case["given"]
    before = episode["before"]["state"]
    state = episode["after"]["state"]
    effects = episode["observed"]["effects"]
    calls = episode["runtimeEvidence"]["backendCalls"]
    if key == "loaded_add_domain_entry":
        return [state.get("visibleDomains") == ["alpha.example", "beta.example"], state.get("listState") == "complete" and state.get("addDomainEnabled") is True, calls.get("fetchAllDomains") == 1 and calls.get("createCart") == 0]
    if key == "empty_find_domain_entry":
        return [state.get("listState") == "empty", state.get("findDomainEnabled") is True and state.get("destination") == "new_domain_search", calls.get("searchForDomains") == 0 and calls.get("createCart") == 0]
    if key == "error_retry_recovery":
        return [before.get("listState") == "error", calls.get("fetchAllDomains") == 2, state.get("visibleDomains") == ["recovered.example"]]
    if key == "filter_clear_round_trip":
        return [before.get("listState") == "filtered", state.get("beforeClear", {}).get("visibleDomains") == ["alpha.example"], calls.get("fetchAllDomains") == 1 and state.get("afterClear", {}).get("visibleDomains") == ["alpha.example", "beta.example"]]
    if key == "debounced_latest_search":
        search = next((effect for effect in effects if effect.get("name") == "searchForDomains"), {})
        return [search.get("dispatchAtMs") == 350, state.get("normalizedQuery") == "latest", calls.get("searchForDomains") == 1 and "old.example" not in state.get("visibleDomains", [])]
    if key == "purchase_mode_entry":
        proposal = state.get("selectedProposal", {})
        return [proposal.get("domain") == "chosen.example", proposal == {"productId": 42, "domain": "chosen.example", "supportsPrivacy": True}, calls.get("createCart") == 0 and state.get("purchaseUiState") == "initial"]
    if key == "cart_failure_retry":
        return [before.get("purchaseUiState") == "error_submitting_cart", calls.get("createCart") == 2 and state.get("checkoutDomain") == "retry.example", effect_index(effects, "openDomainCheckout") >= 0]
    if key == "checkout_cancel":
        return ["domain" in given["checkout"], state.get("registrationOutcome") == "canceled" and state.get("purchaseScreenOpen") is False, effect_index(effects, "recordDomainPurchaseCompleted") < 0]
    if key == "checkout_success":
        return ["domain" in given["checkout"], effect_index(effects, "recordDomainPurchaseCompleted") == 0 and effect_index(effects, "openDomainManagement") == 1, calls.get("createCart") == 0]
    if key == "error_add_domain_blocked":
        return [state.get("listState") == "error" and state.get("retryVisible") is True, not state.get("addDomainEnabled") and effect_index(effects, "openNewDomainSearch") < 0, calls.get("fetchAllDomains") == 1 and calls.get("searchForDomains") == 0 and calls.get("createCart") == 0]
    if key == "blank_query_suppressed":
        return [state.get("normalizedQuery") == "", calls.get("searchForDomains") == 0 and effect_index(effects, "searchForDomains") < 0, state.get("searchState") == "waiting_for_debounce" and "visibleDomains" not in state]
    if key == "pre_debounce_not_dispatched":
        return [state.get("normalizedQuery") == "early" and state.get("searchState") == "waiting_for_debounce", calls.get("searchForDomains") == 0 and effect_index(effects, "searchForDomains") < 0, "visibleDomains" not in state]
    if key in ("details_url_allowlist_rejection", "details_other_domain_rejected"):
        return [effect_index(effects, "redirectToExternalBrowser") >= 0, state.get("requestedUrlLoadedInContainedWebView") is False, state.get("containedWebViewUrl") == given["detailsWebView"]["currentUrl"]]
    raise RuntimeError(f"unknown invariant key: {key}")


def ui_steps_verified(case: dict[str, Any], episode: dict[str, Any], ui_actions: dict[str, Any]) -> bool:
    if episode.get("uiInteractionMode") != "real_ui":
        return False
    ui_rows = episode.get("uiInteractions")
    if not isinstance(ui_rows, list):
        return False
    if not all(isinstance(row, dict) and row.get("found") is True and row.get("performed") is True for row in ui_rows):
        return False
    expected_ui_steps = [
        step["name"]
        for step in [*case.get("setup", []), case["event"]]
        if isinstance(step, dict) and step.get("name") in ui_actions
    ]
    for step_name in expected_ui_steps:
        matching = [row for row in ui_rows if row.get("step") == step_name]
        if not matching or not all(row.get("found") is True and row.get("performed") is True for row in matching):
            return False
    return True


def parse_bounds(bounds_str: str) -> tuple[int, int, int, int] | None:
    match = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", bounds_str or "")
    if not match:
        return None
    x1, y1, x2, y2 = (int(match.group(i)) for i in range(1, 5))
    return (x1, y1, x2, y2)


def dump_layout(hdc: str, target: str) -> dict[str, Any] | None:
    remote_path = "/data/local/tmp/ltb_wp05_layout.json"
    res = run([hdc, "-t", target, "shell", f"uitest dumpLayout -p {remote_path} && cat {remote_path}"], check=False, timeout=20)
    raw = res.stdout or ""
    brace = raw.find("{")
    if brace < 0:
        return None
    try:
        return json.loads(raw[brace:])
    except json.JSONDecodeError:
        return None


def is_soft_keyboard_visible(tree: dict[str, Any] | None) -> bool:
    if not tree:
        return False
    stack = [tree]
    while stack:
        node = stack.pop()
        if not isinstance(node, dict):
            continue
        attrs = node.get("attributes") or {}
        bundle = str(attrs.get("bundleName") or "").lower()
        if any(token in bundle for token in IME_BUNDLES):
            return True
        stack.extend(node.get("children") or [])
    return False


def dismiss_soft_keyboard_if_visible(hdc: str, target: str) -> None:
    tree = dump_layout(hdc, target)
    if is_soft_keyboard_visible(tree):
        run([hdc, "-t", target, "shell", "uitest", "uiInput", "keyEvent", "Back"], check=False, timeout=15)
        time.sleep(0.25)


def find_node_info(tree: dict[str, Any] | None, target_id: str) -> dict[str, Any] | None:
    if not tree:
        return None
    stack = [tree]
    while stack:
        node = stack.pop()
        if not isinstance(node, dict):
            continue
        attrs = node.get("attributes") or {}
        node_id = str(attrs.get("id") or "")
        if node_id == target_id:
            bounds = parse_bounds(str(attrs.get("bounds") or ""))
            if bounds is not None:
                x1, y1, x2, y2 = bounds
                if x2 > x1 and y2 > y1:
                    return {
                        "id": node_id,
                        "bounds": bounds,
                        "center": ((x1 + x2) // 2, (y1 + y2) // 2),
                        "text": str(attrs.get("text") or ""),
                        "enabled": str(attrs.get("enabled") or "true").lower() != "false",
                    }
        stack.extend(node.get("children") or [])
    return None


def locate_with_scroll_info(hdc: str, target: str, target_id: str, max_swipes: int = 4) -> dict[str, Any] | None:
    for attempt in range(max_swipes + 1):
        tree = dump_layout(hdc, target)
        info = find_node_info(tree, target_id)
        if info is not None:
            return info
        if attempt < max_swipes:
            if attempt < max_swipes // 2:
                run([hdc, "-t", target, "shell", "uitest", "uiInput", "fling", "500", "1700", "500", "650", "1200"], check=False, timeout=15)
            else:
                run([hdc, "-t", target, "shell", "uitest", "uiInput", "fling", "500", "650", "500", "1700", "1200"], check=False, timeout=15)
            time.sleep(0.25)
    return None


def resolve_template(template: str, context: dict[str, Any]) -> str:
    def repl(match: re.Match[str]) -> str:
        key = match.group(1)
        return str(context.get(key, ""))
    return re.sub(r"\{([A-Za-z0-9_]+)\}", repl, template)


def input_text_via_uitest(hdc: str, target: str, target_id: str, info: dict[str, Any], value: str) -> bool:
    cx, cy = info["center"]
    run([hdc, "-t", target, "shell", "uitest", "uiInput", "click", str(cx), str(cy)], check=False, timeout=15)
    time.sleep(0.2)
    existing = str(info.get("text") or "")
    if existing:
        run([hdc, "-t", target, "shell", "uitest", "uiInput", "keyEvent", KEYCODE_CTRL_LEFT, KEYCODE_A], check=False, timeout=15)
        time.sleep(0.1)
        run([hdc, "-t", target, "shell", "uitest", "uiInput", "keyEvent", KEYCODE_DEL], check=False, timeout=15)
        time.sleep(0.15)
    if value:
        parts = value.split(" ")
        for idx, part in enumerate(parts):
            if part:
                res = run([hdc, "-t", target, "shell", "uitest", "uiInput", "inputText", str(cx), str(cy), part], check=False, timeout=20)
                if res.returncode != 0:
                    return False
            if idx + 1 < len(parts):
                run([hdc, "-t", target, "shell", "uitest", "uiInput", "keyEvent", KEYCODE_SPACE], check=False, timeout=15)
            time.sleep(0.1)
    time.sleep(0.15)
    run([hdc, "-t", target, "shell", "uitest", "uiInput", "keyEvent", KEYCODE_ENTER], check=False, timeout=15)
    time.sleep(0.25)
    dismiss_soft_keyboard_if_visible(hdc, target)
    return True


def perform_ui_action(
    hdc: str,
    target: str,
    step_name: str,
    spec: dict[str, Any],
    context: dict[str, Any],
    records: list[dict[str, Any]],
) -> bool:
    action_type = str(spec.get("type") or "")
    if action_type == "sequence":
        ok = True
        for sub in spec.get("actions", []):
            if not perform_ui_action(hdc, target, step_name, sub, context, records):
                ok = False
                break
        return ok
    target_id = resolve_template(str(spec.get("targetId") or ""), context)
    info = locate_with_scroll_info(hdc, target, target_id)
    if info is None:
        dismiss_soft_keyboard_if_visible(hdc, target)
        info = locate_with_scroll_info(hdc, target, target_id)
    if info is None:
        records.append({
            "step": step_name,
            "type": action_type,
            "targetId": target_id,
            "found": False,
            "performed": False,
        })
        return False
    cx, cy = info["center"]
    if action_type == "click":
        res = run([hdc, "-t", target, "shell", "uitest", "uiInput", "click", str(cx), str(cy)], check=False, timeout=15)
        performed = res.returncode == 0
        time.sleep(0.35)
        records.append({
            "step": step_name,
            "type": "click",
            "targetId": target_id,
            "found": True,
            "performed": performed,
            "x": cx,
            "y": cy,
        })
        return performed
    if action_type == "inputText":
        field = str(spec.get("field") or "")
        value = str(context.get(field, ""))
        performed = input_text_via_uitest(hdc, target, target_id, info, value)
        time.sleep(0.25)
        records.append({
            "step": step_name,
            "type": "inputText",
            "targetId": target_id,
            "found": True,
            "performed": performed,
            "value": value,
        })
        return performed
    records.append({
        "step": step_name,
        "type": action_type,
        "targetId": target_id,
        "found": True,
        "performed": False,
    })
    return False


def start_ability_action(
    hdc: str,
    target: str,
    bundle: str,
    key: str,
    action: str,
    token: str,
    step_idx: int | None = None,
) -> subprocess.CompletedProcess[str]:
    argv = [
        hdc, "-t", target, "shell", "aa", "start",
        "-a", "EntryAbility", "-b", bundle, "-m", "entry",
        "--ps", "semanticCase", key,
        "--ps", "semanticAction", action,
        "--ps", "semanticToken", token,
    ]
    if step_idx is not None:
        argv.extend(["--ps", "semanticStepIdx", str(step_idx)])
    return run(argv, check=False, timeout=30)


def wait_for_ack(hdc: str, target: str, token: str, timeout_s: float = 20.0) -> tuple[str, str]:
    prefix = f"LTB_ACK:{token}:"
    deadline = time.monotonic() + timeout_s
    raw_hilog = ""
    while time.monotonic() < deadline:
        time.sleep(0.2)
        captured = run([hdc, "-t", target, "shell", "hilog", "-x", "-T", HILOG_TAG], check=False, timeout=20)
        raw_hilog = captured.stdout + captured.stderr
        for line in raw_hilog.splitlines():
            at = line.find(prefix)
            if at >= 0:
                status = line[at + len(prefix):].strip()
                return status, raw_hilog
    raise RuntimeError(f"timed out waiting for LTB_ACK:{token}")


def run_probe_action(
    hdc: str,
    target: str,
    bundle: str,
    key: str,
    action: str,
    step_idx: int | None = None,
) -> tuple[subprocess.CompletedProcess[str], str]:
    token = uuid.uuid4().hex
    started = start_ability_action(hdc, target, bundle, key, action, token, step_idx=step_idx)
    if started.returncode != 0 or "successfully" not in (started.stdout + started.stderr):
        raise RuntimeError(f"ability action {action} failed: {(started.stdout + started.stderr).strip()}")
    status, raw_hilog = wait_for_ack(hdc, target, token)
    if status != "OK":
        raise RuntimeError(f"probe action {action} returned {status}")
    return started, raw_hilog


def extract_chunked_episode(raw_hilog: str, key: str) -> dict[str, Any]:
    prefix = f"LTB_RUNTIME_CHUNK:{key}:"
    chunks: dict[int, str] = {}
    total: int | None = None
    for line in raw_hilog.splitlines():
        at = line.find(prefix)
        if at < 0:
            continue
        match = re.match(r"(\d+):(\d+):(.*)$", line[at + len(prefix):])
        if match is not None:
            chunks[int(match.group(1))] = match.group(3)
            total = int(match.group(2))
    if total is None or len(chunks) != total:
        raise RuntimeError(f"incomplete LTB_RUNTIME_CHUNK payload for {key}")
    encoded = "".join(chunks[idx] for idx in range(total))
    payload = json.loads(urllib.parse.unquote(encoded))
    if payload.get("key") != key:
        raise RuntimeError("runtime payload key differs from requested case")
    return json.loads(payload["episodeJson"])


def collect_episode(
    hdc: str,
    target: str,
    bundle: str,
    case: dict[str, Any],
    ui_actions: dict[str, Any],
    raw_dir: Path,
) -> tuple[dict[str, Any], dict[str, Any]]:
    key = case["key"]
    case_id = case["caseId"]
    stem = f"{case_id}-{key}"
    start_path = raw_dir / f"{stem}.start.json"
    hilog_path = raw_dir / f"{stem}.hilog.txt"
    episode_path = raw_dir / f"{stem}.episode.json"

    run([hdc, "-t", target, "shell", "aa", "force-stop", bundle], check=False)
    run([hdc, "-t", target, "shell", "hilog", "-r"], check=False)

    started, _ = run_probe_action(hdc, target, bundle, key, "mount")
    start_path.write_text(json.dumps({
        "caseId": case_id,
        "key": key,
        "returnCode": started.returncode,
        "stdout": started.stdout,
        "stderr": started.stderr,
    }, indent=2) + "\n", encoding="utf-8")

    ui_interactions: list[dict[str, Any]] = []
    given = case.get("given") or {}
    given_established_names = {
        item.get("name")
        for item in (given.get("givenEstablishedBy") or [])
        if isinstance(item, dict) and item.get("name")
    }
    observation_started = False

    for idx, step in enumerate(case.get("setup") or []):
        step_name = str(step.get("name") or "")
        if not observation_started and step_name in given_established_names:
            run_probe_action(hdc, target, bundle, key, "clearSetupEffects")
            observation_started = True
        if step_name in ui_actions:
            merged_ctx = {**given, **step}
            perform_ui_action(hdc, target, step_name, ui_actions[step_name], merged_ctx, ui_interactions)
        else:
            run_probe_action(hdc, target, bundle, key, "dispatchSetup", step_idx=idx)

    run_probe_action(hdc, target, bundle, key, "captureBefore")

    event = case["event"]
    event_name = str(event.get("name") or "")
    if event_name in ui_actions:
        merged_ctx = {**given, **event}
        perform_ui_action(hdc, target, event_name, ui_actions[event_name], merged_ctx, ui_interactions)
    else:
        run_probe_action(hdc, target, bundle, key, "dispatchEvent")

    _, final_hilog = run_probe_action(hdc, target, bundle, key, "finish")
    hilog_path.write_text(final_hilog, encoding="utf-8")
    episode = extract_chunked_episode(final_hilog, key)
    episode["uiInteractionMode"] = "real_ui"
    episode["uiInteractions"] = ui_interactions
    episode_path.write_text(json.dumps(episode, indent=2) + "\n", encoding="utf-8")
    return episode, {
        "abilityStart": artifact(start_path),
        "hilog": artifact(hilog_path),
        "episode": artifact(episode_path),
    }


def not_scored(case: dict[str, Any], reason: str) -> dict[str, Any]:
    row: dict[str, Any] = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "not_scored",
        "observed": None,
        "invariantChecks": [],
        "diagnostic": reason,
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    return row


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent", "control"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target", default=os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET") or DEFAULT_TARGET)
    parser.add_argument("--hdc", default=os.environ.get("HDC_BIN") or os.environ.get("HDC") or DEFAULT_HDC)
    parser.add_argument("--raw-dir", type=Path, help="Directory for per-case raw hilog and runtime episodes")
    args = parser.parse_args()
    project = args.project.resolve()
    output = args.output.resolve()
    raw_dir = (args.raw_dir or output.parent / f"{args.role}-runtime-raw").resolve()
    raw_dir.mkdir(parents=True, exist_ok=True)
    contract = json.loads(CONTRACT_PATH.read_text(encoding="utf-8"))
    rows: list[dict[str, Any]] = []
    sources: list[dict[str, Any]] = []
    hap: Path | None = None
    bundle = ""
    installed = False
    api_level: int | None = None
    setup_error = ""
    suffix = hashlib.sha256(args.target.encode()).hexdigest()[:16]
    legacy = Path("/tmp/long-term-benchmark-arkts-device.lock").open("a+")
    target_lock = Path(f"/tmp/ltb-arkts-device-{suffix}").open("a+")
    fcntl.flock(legacy.fileno(), fcntl.LOCK_EX)
    fcntl.flock(target_lock.fileno(), fcntl.LOCK_EX)
    try:
        try:
            bindings = validate_bindings(contract)
            ui_actions = bindings["uiActions"]
            sources = source_inventory(project)
            hap = find_hap(project)
            if args.target not in run([args.hdc, "list", "targets"]).stdout.split():
                raise RuntimeError(f"HDC target {args.target} is not connected")
            api_text = run([args.hdc, "-t", args.target, "shell", "param", "get", "const.ohos.apiversion"]).stdout.strip()
            api_level = int(api_text)
            if api_level != 23:
                raise RuntimeError(f"expected OpenHarmony API23, observed {api_text!r}")
            bundle = bundle_name(project)
            install = run([args.hdc, "-t", args.target, "install", "-r", str(hap)], check=False)
            if install.returncode != 0 or "successfully" not in (install.stdout + install.stderr):
                raise RuntimeError(f"HAP install failed: {(install.stdout + install.stderr).strip()}")
            installed = True
            for case in contract["cases"]:
                try:
                    episode, raw_evidence = collect_episode(
                        args.hdc, args.target, bundle, case, ui_actions, raw_dir,
                    )
                    values = invariant_values(case, episode)
                    checks = [{"invariant": name, "passed": bool(values[index]), "evidence": {"before": episode["before"], "after": episode["after"], "effects": episode["observed"]["effects"]}} for index, name in enumerate(case["invariants"])]
                    evidence = episode.get("runtimeEvidence", {})
                    ui_ok = ui_steps_verified(case, episode, ui_actions)
                    boundary = [
                        episode.get("given") == case.get("given"),
                        episode.get("event") == case.get("event"),
                        episode.get("commonEntryObserved") is True,
                        evidence.get("storeSource") == "Index.DomainPageOwner.controller.store",
                        evidence.get("evaluatorStoreWrites") == 0,
                        evidence.get("detachedControllers") == 0,
                        evidence.get("storageReopened") is True,
                        episode.get("transitionExecuted") is True and episode.get("earlyExit") is False,
                        ui_ok,
                    ]
                    passed = exact_observation(case, episode["observed"]) and all(values) and all(boundary)
                    row: dict[str, Any] = {
                        "caseId": case["caseId"],
                        "key": case["key"],
                        "traceDigest": case["traceDigest"],
                        "status": "pass" if passed else "fail",
                        "productionSources": sources,
                        "productionBodies": episode.get("invokedProductionMethods", []),
                        "checkpoints": [{"label": "before", "state": episode["before"]}, {"label": "after", "state": episode["after"]}],
                        "observed": episode["observed"],
                        "effects": episode["observed"]["effects"],
                        "invariantChecks": checks,
                        "runtimeBoundaryChecks": boundary,
                        "runtimeEvidence": evidence,
                        "rawEvidence": raw_evidence,
                        "uiInteractionMode": "real_ui",
                        "uiInteractions": episode.get("uiInteractions", []),
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    rows.append(row)
                except Exception as error:
                    rows.append(not_scored(case, str(error)))
        except Exception as error:
            setup_error = str(error)
            rows = [not_scored(case, setup_error) for case in contract["cases"]]
    finally:
        if installed and bundle:
            run([args.hdc, "-t", args.target, "shell", "aa", "force-stop", bundle], check=False)
            run([args.hdc, "-t", args.target, "uninstall", bundle], check=False)
        fcntl.flock(target_lock.fileno(), fcntl.LOCK_UN)
        fcntl.flock(legacy.fileno(), fcntl.LOCK_UN)
        target_lock.close()
        legacy.close()

    semantic = summary(rows)
    semantic_payload: dict[str, Any] = {"summary": semantic, "cases": rows}
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps
    ui_rows_all = [item for row in rows for item in (row.get("uiInteractions") or []) if isinstance(item, dict)]
    report = {
        "schemaVersion": 2,
        "taskId": contract["taskId"],
        "platform": "arkts",
        "role": args.role,
        "observationMode": "runtime_state_transition",
        "uiInteractionMode": "real_ui",
        "runtime": "OpenHarmony API23 EntryAbility/ArkUI Index page-owner runtime (real_ui)",
        "device": {"target": args.target, "apiLevel": api_level},
        "codeGeneration": {"passed": bool(sources), "changedProductionFiles": sources},
        "compile": {"passed": hap is not None, "command": ["bash", "build.sh"], "hapSha256": sha256(hap) if hap else None, "hapBytes": hap.stat().st_size if hap else None},
        "semantic": semantic_payload,
        "diagnostics": {
            "adapter": "temporary_injected_page_owner",
            "transport": "hdc" if installed else "unavailable",
            "uiInteractionMode": "real_ui",
            "uiInteractionsTotal": len(ui_rows_all),
            "uiInteractionsPerformed": sum(1 for item in ui_rows_all if item.get("found") is True and item.get("performed") is True),
            "productionEntryExecuted": installed,
            "sourceObserver": False,
            "roleAffectsVerdict": False,
            "setupError": setup_error or None,
        },
        "provenance": {
            "contractSha256": sha256(CONTRACT_PATH),
            "bindingsSha256": sha256(BINDINGS_PATH),
            "injectionManifestSha256": sha256(MIGRATION / "arkts/evaluator/injection_manifest.json"),
            "rawEvidenceDirectory": str(raw_dir),
        },
    }
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(semantic))
    return 0 if semantic["notScored"] == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
