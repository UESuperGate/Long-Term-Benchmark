"""Host-side real input for visible ArkUI controls; no owner dispatch fallback."""
from __future__ import annotations

import json
import re
import shlex
import subprocess
import time
from pathlib import Path


def tap_control(binary: str, target: str, control: str, step: str, evidence: Path,
                *, action_type: str = "click", text_value: str = "", replace_text: bool = False, allow_disabled: bool = False, hide_keyboard: bool = False) -> dict:
    def run(*args):
        # HDC passes shell arguments through the device shell. A host argv
        # boundary alone does not preserve spaces, quotes or metacharacters.
        if args and args[0] == 'shell':
            args = ('shell', ' '.join(shlex.quote(value) for value in args[1:]))
        return subprocess.run([binary, "-t", target, *args], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=20)

    result = {"step": step, "mode": "arkts_uitest_click", "targetId": control, "found": False, "performed": False}
    dump = run("shell", "uitest", "dumpLayout")
    remote = re.search(r"/data/\S+\.json", dump.stdout)
    if dump.returncode or remote is None:
        raise RuntimeError(f"layout unavailable: {dump.stdout} {dump.stderr}")
    try:
        payload = run("shell", "cat", remote.group()).stdout
    finally:
        removed = run("shell", "rm", "-f", remote.group())
        if removed.returncode:
            raise RuntimeError("Failed to remove owned UI hierarchy file")
    evidence.parent.mkdir(parents=True, exist_ok=True)
    evidence.write_text(payload, encoding="utf-8")
    tree = json.loads(payload)

    def walk(node):
        yield node.get("attributes", {})
        for child in node.get("children", []):
            yield from walk(child)

    matches = [a for a in walk(tree) if a.get("id") == control and a.get("visible") != "false"]
    if len(matches) != 1:
        return result
    attrs = matches[0]
    result["found"] = True
    if (attrs.get("enabled") != "true" and not allow_disabled) or (attrs.get("clickable") != "true" and not allow_disabled):
        return result
    coords = re.findall(r"-?\d+", attrs.get("bounds", ""))
    if len(coords) != 4:
        return result
    left, top, right, bottom = map(int, coords)
    if right <= left or bottom <= top:
        return result
    x, y = (left + right) // 2, (top + bottom) // 2
    if action_type not in {"click", "longClick", "inputText"}:
        raise ValueError(f"unsupported input action: {action_type}")
    args = ["shell", "uitest", "uiInput", action_type, str(x), str(y)]
    if action_type == "inputText":
        args.append(text_value)
    if action_type == "inputText" and replace_text:
        # Real keyboard selection/deletion, including an empty replacement.
        results = [run("shell", "uitest", "uiInput", "click", str(x), str(y)),
                   run("shell", "uitest", "uiInput", "keyEvent", "2072", "2017"),
                   run("shell", "uitest", "uiInput", "keyEvent", "2055")]
        if text_value:
            # Keep focus: opening the IME may move a bottom-aligned field.
            results.append(run("shell", "uitest", "uiInput", "text", text_value))
        if hide_keyboard:
            post_dump = run("shell", "uitest", "dumpLayout")
            post_path = re.search(r"/data/\S+\.json", post_dump.stdout)
            if post_path:
                try:
                    post_text = run("shell", "cat", post_path.group()).stdout
                finally:
                    removed = run("shell", "rm", "-f", post_path.group())
                    if removed.returncode:
                        raise RuntimeError("Failed to remove owned post-input UI hierarchy file")
                evidence.with_name(evidence.stem + "-after.json").write_text(post_text, encoding="utf-8")
                keyboards = [a for a in walk(json.loads(post_text)) if a.get("id") == "KeyHideKbd" and a.get("visible") == "true"]
                if len(keyboards) == 1:
                    bounds = list(map(int, re.findall(r"-?\d+", keyboards[0].get("bounds", ""))))
                    if len(bounds) == 4:
                        results.append(run("shell", "uitest", "uiInput", "click", str((bounds[0]+bounds[2])//2), str((bounds[1]+bounds[3])//2)))
        result["inputCommands"] = [{"exitCode": r.returncode, "response": (r.stdout + r.stderr).strip()} for r in results]
        action = next((r for r in results if r.returncode or (r.stdout + r.stderr).strip().lower() != "no error"), results[-1])
        result["mode"] = "arkts_uitest_keyboard"
    else:
        action = run(*args)
    response = (action.stdout + action.stderr).strip()
    # API23 reports a successful input as "No Error".
    result.update(x=x, y=y, exitCode=action.returncode, response=response,
                  performed=action.returncode == 0 and response.lower() == "no error")
    time.sleep(0.15)
    return result


def verify_ui_episode(case: dict, episode: dict, actions: dict) -> bool:
    if episode.get("uiInteractionMode") != "real_ui":
        return False
    expected = [s["name"] for s in case["event"].get("steps", [case["event"]]) if s["name"] in actions]
    rows = episode.get("uiInteractions", [])
    return [r.get("step") for r in rows] == expected and all(r.get("found") is True and r.get("performed") is True for r in rows)
