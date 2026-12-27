#!/usr/bin/env python3
"""Deterministic HarmonyOS emulator & uitest UI primitives (no LLM/GUI agent)."""

from __future__ import annotations

import json
import re
import subprocess
import time
from pathlib import Path
from typing import Any, Callable


def hdc_targets(hdc: str) -> list[str]:
    res = subprocess.run([hdc, "list", "targets"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return [line.strip() for line in res.stdout.splitlines() if line.strip() and "[Empty]" not in line]


def wait_emulator_ready(hdc: str, endpoint: str = "127.0.0.1:15555", timeout_s: int = 120) -> str:
    """Wait until HarmonyOS emulator appears in hdc targets and uitest dumpLayout responds."""
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        subprocess.run([hdc, "tconn", endpoint], capture_output=True, text=True)
        targets = hdc_targets(hdc)
        if endpoint in targets or (not endpoint and targets):
            serial = endpoint if endpoint in targets else targets[0]
            try:
                probe = subprocess.run(
                    [hdc, "-t", serial, "shell", "uitest", "dumpLayout"],
                    capture_output=True,
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    timeout=10,
                )
                if probe.returncode == 0 and "/data/" in probe.stdout:
                    return serial
            except subprocess.TimeoutExpired:
                pass
        time.sleep(2.5)
    raise RuntimeError(f"HarmonyOS emulator did not become uitest-ready within {timeout_s}s")


def setup_reverse_port(hdc: str, serial: str, port: int = 18080) -> None:
    """Forward emulator localhost:<port> to host 127.0.0.1:<port>."""
    subprocess.run(
        [hdc, "-t", serial, "rport", f"tcp:{port}", f"tcp:{port}"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
    )


def walk_attrs(node: dict[str, Any]) -> list[dict[str, Any]]:
    out = [node.get("attributes", {})]
    for ch in node.get("children", []):
        out.extend(walk_attrs(ch))
    return out


def all_visible_text(rows: list[dict[str, Any]]) -> str:
    return " | ".join((r.get("text") or "") for r in rows if r.get("visible") == "true" and (r.get("text") or ""))


def find_any_visible(rows: list[dict[str, Any]], synonyms: list[str], exact: bool = False) -> tuple[str, tuple[int, int]] | None:
    for syn in synonyms:
        pt = center_of_text(rows, syn, exact=exact, ignore_case=True)
        if pt is not None:
            return syn, pt
        pt_h = center_of_hint(rows, syn, ignore_case=True)
        if pt_h is not None:
            return syn, pt_h
    return None


def assert_text_any(rows: list[dict[str, Any]], needles: list[str]) -> bool:
    txt = all_visible_text(rows).lower()
    return any(n.lower() in txt for n in needles)


def bounds_center(bounds: str) -> tuple[int, int] | None:
    m = re.findall(r"\d+", bounds or "")
    if len(m) == 4:
        x1, y1, x2, y2 = map(int, m)
        return (x1 + x2) // 2, (y1 + y2) // 2
    return None


def center_of_text(rows: list[dict[str, Any]], needle: str, exact: bool = False, ignore_case: bool = True) -> tuple[int, int] | None:
    n_cmp = needle.lower() if ignore_case else needle
    for r in rows:
        if r.get("visible") != "true":
            continue
        txt = r.get("text") or ""
        t_cmp = txt.lower() if ignore_case else txt
        if (t_cmp == n_cmp) if exact else (n_cmp in t_cmp):
            pt = bounds_center(r.get("bounds", ""))
            if pt:
                return pt
    return None


def center_of_id(rows: list[dict[str, Any]], id_key: str) -> tuple[int, int] | None:
    for r in rows:
        if r.get("visible") == "true" and r.get("id") == id_key:
            pt = bounds_center(r.get("bounds", ""))
            if pt:
                return pt
    return None


def center_of_hint(rows: list[dict[str, Any]], needle: str, ignore_case: bool = True) -> tuple[int, int] | None:
    n_cmp = needle.lower() if ignore_case else needle
    for r in rows:
        if r.get("visible") != "true":
            continue
        hint = r.get("hint") or r.get("placeholder") or ""
        h_cmp = hint.lower() if ignore_case else hint
        if n_cmp in h_cmp:
            pt = bounds_center(r.get("bounds", ""))
            if pt:
                return pt
    return None


class HarmonyUiDriver:
    """Deterministic uitest UI driver with wake/unlock, scroll-to-find, and IME handling."""

    def __init__(self, hdc: str, serial: str, bundle: str, out_dir: Path, root_dir: Path | None = None) -> None:
        self.hdc = hdc
        self.serial = serial
        self.bundle = bundle
        self.out_dir = out_dir
        self.root_dir = root_dir
        self.out_dir.mkdir(parents=True, exist_ok=True)

    def cmd(self, *values: str, timeout: int = 90) -> str:
        res = subprocess.run(
            [self.hdc, "-t", self.serial, *values],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        if res.returncode != 0 or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dismiss_system_popups(self, rows: list[dict[str, Any]] | None = None, tag: str = "_popup") -> bool:
        """Dismiss HarmonyOS system IME/permission modals (e.g. 小艺输入法) if present."""
        cur = rows if rows is not None else self.dump(f"{tag}_probe")
        txt = all_visible_text(cur)
        has_ime = "小艺输入法" in txt or "隐私" in txt
        pt = center_of_id(cur, "Paf.Permission.button_confirm")
        if pt is None and has_ime:
            pt = center_of_text(cur, "同意", exact=True) or center_of_id(cur, "Paf.Permission.button_cancel") or center_of_text(cur, "取消", exact=True)
        if pt is not None:
            self.tap(pt, wait_s=0.6)
            return True
        return False

    def ensure_unlocked(self) -> None:
        try:
            subprocess.run([self.hdc, "-t", self.serial, "shell", "power-shell", "wakeup"], capture_output=True, text=True, timeout=20)
        except subprocess.TimeoutExpired:
            pass
        time.sleep(0.5)
        rows = self.dump("_unlock_probe")
        txt = all_visible_text(rows)
        if "无服务" in txt or "星期" in txt or "滑动解锁" in txt:
            self.swipe_up()
            time.sleep(0.8)
            rows = self.dump("_unlock_after")
        self.dismiss_system_popups(rows, tag="_unlock_popup")

    def dump(self, name: str) -> list[dict[str, Any]]:
        safe = re.sub(r"[^A-Za-z0-9_.-]+", "_", name).strip("_") or "layout"
        for _ in range(8):
            resp = self.cmd("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = self.cmd("shell", "cat", m.group())
                (self.out_dir / f"{safe}.json").write_text(payload, encoding="utf-8")
                return walk_attrs(json.loads(payload))
            time.sleep(0.8)
        raise RuntimeError(f"dumpLayout failed for {safe}")

    def screencap(self, name: str) -> str:
        safe = re.sub(r"[^A-Za-z0-9_.-]+", "_", name).strip("_") or "screen"
        remote = f"/data/local/tmp/ltb_{safe}.png"
        self.cmd("shell", "uitest", "screenCap", "-p", remote)
        local = self.out_dir / f"{safe}.png"
        self.cmd("file", "recv", remote, str(local))
        if self.root_dir is not None:
            return str(local.relative_to(self.root_dir)).replace("\\", "/")
        return str(local).replace("\\", "/")

    def tap(self, pt: tuple[int, int] | None, wait_s: float = 0.8) -> bool:
        if pt is None:
            return False
        self.cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(wait_s)
        return True

    def swipe_up(self) -> None:
        self.cmd("shell", "uitest", "uiInput", "swipe", "540", "1800", "540", "650", "450")
        time.sleep(0.5)

    def swipe_down(self) -> None:
        self.cmd("shell", "uitest", "uiInput", "swipe", "540", "650", "540", "1800", "450")
        time.sleep(0.5)

    def hide_keyboard(self) -> None:
        try:
            subprocess.run(
                [self.hdc, "-t", self.serial, "shell", "uitest", "uiInput", "keyEvent", "Back"],
                capture_output=True,
                text=True,
                timeout=20,
            )
        except subprocess.TimeoutExpired:
            pass
        time.sleep(0.4)

    def scroll_until_visible(
        self,
        finder: Callable[[list[dict[str, Any]]], tuple[int, int] | None],
        tag: str,
        max_swipes: int = 2,
    ) -> tuple[list[dict[str, Any]], tuple[int, int] | None]:
        rows = self.dump(f"{tag}_0")
        pt = finder(rows)
        if pt is not None:
            return rows, pt
        for idx in range(1, max_swipes + 1):
            self.swipe_up()
            rows = self.dump(f"{tag}_up{idx}")
            pt = finder(rows)
            if pt is not None:
                return rows, pt
        return rows, None

    def click_text_scrolling(self, needle: str, tag: str, wait_s: float = 0.8, exact: bool = False) -> bool:
        _rows, pt = self.scroll_until_visible(lambda r: center_of_text(r, needle, exact=exact), tag)
        return self.tap(pt, wait_s)

    def click_any_text_scrolling(self, candidates: list[str], tag: str, wait_s: float = 0.8, exact: bool = False, max_scrolls: int = 3) -> str | None:
        rows = self.dump(f"{tag}_0")
        for cand in candidates:
            pt = center_of_text(rows, cand, exact=exact)
            if pt is not None and self.tap(pt, wait_s):
                return cand
        for idx in range(1, max_scrolls + 1):
            self.swipe_up()
            rows = self.dump(f"{tag}_up{idx}")
            for cand in candidates:
                pt = center_of_text(rows, cand, exact=exact)
                if pt is not None and self.tap(pt, wait_s):
                    return cand
        return None

    def click_id_scrolling(self, id_key: str, tag: str, wait_s: float = 0.8) -> bool:
        _rows, pt = self.scroll_until_visible(lambda r: center_of_id(r, id_key), tag)
        return self.tap(pt, wait_s)

    def click_any_id_scrolling(self, id_keys: list[str], tag: str, wait_s: float = 0.8, max_scrolls: int = 3) -> str | None:
        rows = self.dump(f"{tag}_0")
        for k in id_keys:
            pt = center_of_id(rows, k)
            if pt is not None and self.tap(pt, wait_s):
                return k
        for idx in range(1, max_scrolls + 1):
            self.swipe_up()
            rows = self.dump(f"{tag}_up{idx}")
            for k in id_keys:
                pt = center_of_id(rows, k)
                if pt is not None and self.tap(pt, wait_s):
                    return k
        return None

    def go_back(self, tag: str = "back", wait_s: float = 0.8) -> None:
        if self.click_any_text_scrolling(["←", "‹", "Back to chats", "Back", "Close"], tag, wait_s=wait_s, exact=True):
            return
        self.hide_keyboard()

    def confirm_dialog_if_present(self, tag: str = "dlg", wait_s: float = 0.8) -> bool:
        rows = self.dump(f"{tag}_probe")
        hit = find_any_visible(rows, ["Confirm", "Save", "Continue", "OK", "Allow"], exact=True)
        if hit is not None:
            return self.tap(hit[1], wait_s)
        return False

    def input_into_hint_scrolling(
        self,
        hint_needle: str,
        text: str,
        tag: str,
        wait_s: float = 0.5,
        hide_ime: bool = True,
    ) -> bool:
        _rows, pt = self.scroll_until_visible(lambda r: center_of_id(r, hint_needle) or center_of_hint(r, hint_needle), tag)
        if pt is None:
            return False
        self.cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(0.3)
        if self.dismiss_system_popups(tag=f"{tag}_ime"):
            self.cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
            time.sleep(0.25)
        rows2 = self.dump(f"{tag}_postclick")
        pt2 = center_of_id(rows2, hint_needle) or center_of_hint(rows2, hint_needle) or pt
        self.cmd("shell", "uitest", "uiInput", "inputText", str(pt2[0]), str(pt2[1]), text)
        time.sleep(wait_s)
        if hide_ime:
            self.hide_keyboard()
        return True
