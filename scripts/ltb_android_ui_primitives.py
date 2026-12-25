#!/usr/bin/env python3
"""Deterministic Android emulator & uiautomator UI primitives (no LLM/GUI agent)."""

from __future__ import annotations

import re
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any


def adb_targets(adb: str) -> list[str]:
    res = subprocess.run([adb, "devices"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    out: list[str] = []
    for line in res.stdout.splitlines():
        line = line.strip()
        if not line or line.startswith("List of devices"):
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            out.append(parts[0])
    return out


def wait_android_emulator_ready(adb: str, serial: str = "emulator-5554", timeout_s: int = 180) -> str:
    """Wait until Android emulator boots (`sys.boot_completed=1`) and uiautomator responds."""
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        targets = adb_targets(adb)
        ser = serial if serial in targets else (targets[0] if targets else "")
        if ser:
            r = subprocess.run(
                [adb, "-s", ser, "shell", "getprop", "sys.boot_completed"],
                capture_output=True,
                text=True,
                timeout=10,
            )
            if r.returncode == 0 and r.stdout.strip() == "1":
                return ser
        time.sleep(2.5)
    raise RuntimeError(f"Android emulator did not boot within {timeout_s}s")


def setup_reverse_port(adb: str, serial: str, port: int = 18080) -> None:
    subprocess.run(
        [adb, "-s", serial, "reverse", f"tcp:{port}", f"tcp:{port}"],
        capture_output=True,
        text=True,
        timeout=15,
    )


def all_visible_text(rows: list[dict[str, Any]]) -> str:
    seen: list[str] = []
    for r in rows:
        t = (r.get("text") or "").strip()
        cd = (r.get("contentDesc") or "").strip()
        if t:
            seen.append(t)
        if cd and cd != t:
            seen.append(cd)
    return " | ".join(seen)


def assert_text_any(rows: list[dict[str, Any]], needles: list[str]) -> bool:
    txt = all_visible_text(rows).lower()
    return any(n.lower() in txt for n in needles)


def bounds_center(bounds: str) -> tuple[int, int] | None:
    m = re.findall(r"\d+", bounds or "")
    if len(m) == 4:
        x1, y1, x2, y2 = map(int, m)
        return (x1 + x2) // 2, (y1 + y2) // 2
    return None


class AndroidUiDriver:
    def __init__(self, adb: str, serial: str, pkg: str, out_dir: Path, root: Path, launch_activity: str | None = None) -> None:
        self.adb = adb
        self.serial = serial
        self.pkg = pkg
        self.launch_activity = launch_activity
        self.out_dir = out_dir
        self.root = root
        self.out_dir.mkdir(parents=True, exist_ok=True)

    def cmd(self, *args: str, timeout: int = 30) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [self.adb, "-s", self.serial, *args],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )

    def install_apk(self, apk_path: Path) -> None:
        self.cmd("uninstall", self.pkg, timeout=30)
        res = self.cmd("install", "-r", "-t", str(apk_path), timeout=120)
        if res.returncode != 0:
            raise RuntimeError(f"adb install failed for {apk_path}: {res.stdout} {res.stderr}")

    def launch_app(self, wait_s: float = 3.0) -> None:
        if self.launch_activity:
            self.cmd("shell", "am", "start", "-W", "-n", f"{self.pkg}/{self.launch_activity}", timeout=20)
        else:
            self.cmd("shell", "monkey", "-p", self.pkg, "-c", "android.intent.category.LAUNCHER", "1", timeout=20)
        time.sleep(wait_s)

    def cold_restart(self, wait_s: float = 3.0) -> list[dict[str, Any]]:
        self.cmd("shell", "am", "force-stop", self.pkg, timeout=15)
        time.sleep(1.0)
        self.launch_app(wait_s=wait_s)
        return self.dump("99-cold-restart")

    def uninstall_app(self) -> None:
        self.cmd("shell", "am", "force-stop", self.pkg, timeout=15)
        self.cmd("uninstall", self.pkg, timeout=30)

    def dump(self, tag: str) -> list[dict[str, Any]]:
        self.cmd("shell", "uiautomator", "dump", "/sdcard/window_dump.xml", timeout=20)
        res = self.cmd("shell", "cat", "/sdcard/window_dump.xml", timeout=20)
        xml_txt = res.stdout or ""
        (self.out_dir / f"{tag}.xml").write_text(xml_txt, encoding="utf-8")
        rows: list[dict[str, Any]] = []
        if "<hierarchy" not in xml_txt:
            return rows
        try:
            root = ET.fromstring(xml_txt)
        except ET.ParseError:
            return rows
        for node in root.iter("node"):
            a = node.attrib
            rid = a.get("resource-id", "")
            short_id = rid.split(":id/")[-1] if ":id/" in rid else rid
            rows.append({
                "id": short_id,
                "fullId": rid,
                "text": a.get("text", ""),
                "contentDesc": a.get("content-desc", ""),
                "hint": a.get("hint", ""),
                "class": a.get("class", ""),
                "bounds": a.get("bounds", ""),
                "clickable": a.get("clickable", "false"),
            })
        return rows

    def screencap(self, tag: str) -> str:
        out_png = self.out_dir / f"{tag}.png"
        proc = subprocess.run(
            [self.adb, "-s", self.serial, "exec-out", "screencap", "-p"],
            capture_output=True,
            timeout=20,
        )
        if proc.returncode == 0 and proc.stdout:
            out_png.write_bytes(proc.stdout)
        return str(out_png.relative_to(self.root)).replace("\\", "/") if out_png.is_file() else ""

    def tap(self, x: int, y: int, wait_s: float = 0.8) -> None:
        self.cmd("shell", "input", "tap", str(x), str(y), timeout=15)
        time.sleep(wait_s)

    def swipe_up(self, wait_s: float = 0.6) -> None:
        self.cmd("shell", "input", "swipe", "540", "1600", "540", "700", "300", timeout=15)
        time.sleep(wait_s)

    def go_back(self, tag: str = "back", wait_s: float = 0.8) -> None:
        self.cmd("shell", "input", "keyevent", "4", timeout=15)
        time.sleep(wait_s)

    def click_any_id_scrolling(self, ids: list[str], tag: str, wait_s: float = 0.9, max_scrolls: int = 2) -> bool:
        for step in range(max_scrolls + 1):
            rows = self.dump(f"{tag}_s{step}")
            for target_id in ids:
                for r in rows:
                    if r["id"] == target_id or r["fullId"] == target_id:
                        pt = bounds_center(r["bounds"])
                        if pt:
                            self.tap(pt[0], pt[1], wait_s=wait_s)
                            return True
            if step < max_scrolls:
                self.swipe_up()
        return False

    def click_any_text_scrolling(
        self,
        texts: list[str],
        tag: str,
        wait_s: float = 0.9,
        exact: bool = False,
        max_scrolls: int = 2,
    ) -> bool:
        for step in range(max_scrolls + 1):
            rows = self.dump(f"{tag}_s{step}")
            for needle in texts:
                nl = needle.lower()
                for r in rows:
                    for field in (r["text"], r["contentDesc"]):
                        fl = (field or "").strip().lower()
                        if (fl == nl) if exact else (nl in fl and fl):
                            pt = bounds_center(r["bounds"])
                            if pt:
                                self.tap(pt[0], pt[1], wait_s=wait_s)
                                return True
            if step < max_scrolls:
                self.swipe_up()
        return False

    def input_into_hint_scrolling(self, hint_or_id: str, value: str, tag: str, wait_s: float = 0.5) -> bool:
        rows = self.dump(f"{tag}_in")
        hl = hint_or_id.lower()
        for r in rows:
            if (
                r["id"].lower() == hl
                or hl in (r["text"] or "").lower()
                or hl in (r["hint"] or "").lower()
                or hl in (r["contentDesc"] or "").lower()
            ):
                pt = bounds_center(r["bounds"])
                if pt:
                    self.tap(pt[0], pt[1], wait_s=0.4)
                    escaped = value.replace(" ", "%s")
                    self.cmd("shell", "input", "text", escaped, timeout=15)
                    time.sleep(wait_s)
                    return True
        return False
