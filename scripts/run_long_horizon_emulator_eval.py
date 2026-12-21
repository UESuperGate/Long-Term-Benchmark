#!/usr/bin/env python3
"""Unified state-spec-driven emulator UI evaluator for long-horizon tasks (HarmonyOS LTB_API23 & Android)."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from eval_full_client_canonical import load_state_spec, project_platform_testcases  # noqa: E402
from ltb_paths import android_sdk, hdc_bin  # noqa: E402

ROOT = SCRIPT_DIR.parent
EMU_EXE = Path(r"D:\Envs\Huawei\EmulatorRuntime\Emulator.exe")
HVIGOR = Path(r"C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat")
INSTANCES_DIR = ROOT.parent / "harmony_devices"
AVD_NAME = "LTB_API23"
TG_BUNDLE = "org.telegram.messenger.harmony"
TG_HARMONY_DIR = ROOT / "clients" / "telegram-android" / "harmony"
TG_SPECS_ROOT = ROOT / "benchmark_projects" / "full_client_specs" / "telegram-android"


def _hdc_targets(hdc: str) -> list[str]:
    res = subprocess.run([hdc, "list", "targets"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return [l.strip() for l in res.stdout.splitlines() if l.strip() and "[Empty]" not in l]


def _walk_attrs(node: dict[str, Any]) -> list[dict[str, Any]]:
    out = [node.get("attributes", {})]
    for ch in node.get("children", []):
        out.extend(_walk_attrs(ch))
    return out


def _center_of_text(rows: list[dict[str, Any]], needle: str) -> tuple[int, int] | None:
    for r in rows:
        if r.get("visible") == "true" and needle in (r.get("text") or ""):
            m = re.findall(r"\d+", r.get("bounds", ""))
            if len(m) == 4:
                x1, y1, x2, y2 = map(int, m)
                return (x1 + x2) // 2, (y1 + y2) // 2
    return None


def _center_of_id(rows: list[dict[str, Any]], id_key: str) -> tuple[int, int] | None:
    for r in rows:
        if r.get("visible") == "true" and r.get("id") == id_key:
            m = re.findall(r"\d+", r.get("bounds", ""))
            if len(m) == 4:
                x1, y1, x2, y2 = map(int, m)
                return (x1 + x2) // 2, (y1 + y2) // 2
    return None


def _all_visible_text(rows: list[dict[str, Any]]) -> str:
    return " | ".join((r.get("text") or "") for r in rows if r.get("visible") == "true" and (r.get("text") or ""))


def _compile_hap(project_dir: Path) -> Path:
    proc = subprocess.run(
        [str(HVIGOR), "assembleHap", "--no-daemon"],
        cwd=project_dir,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=300,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"hvigor assembleHap failed in {project_dir}:\n{proc.stdout}\n{proc.stderr}")
    hap = project_dir / "entry" / "build" / "default" / "outputs" / "default" / "entry-default-unsigned.hap"
    if not hap.is_file():
        raise FileNotFoundError(f"Missing built HAP: {hap}")
    return hap


def _stage_stripped_telegram_base(dst: Path) -> Path:
    """Create a real stripped pre-feature HarmonyOS Telegram client (pre-v8.6 baseline) and compile its HAP."""
    if dst.exists():
        shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(
        TG_HARMONY_DIR,
        dst,
        ignore=lambda _d, names: {n for n in names if n in {".git", "build", ".hvigor", "oh_modules", "node_modules"}},
    )
    # Strip Index.ets to pre-feature v8.6 DialogsActivity baseline (no tg_01..tg_08 features/pages)
    (dst / "entry/src/main/ets/pages/Index.ets").write_text(
        """import common from '@ohos.app.ability.common';
import { TelegramNativeBridge } from '../platform/TelegramNativeBridge';

@Entry
@Component
struct Index {
  @State nativeStatus: string = 'Checking NAPI...';

  aboutToAppear(): void {
    const _ctx = getContext(this) as common.UIAbilityContext;
    this.nativeStatus = TelegramNativeBridge.runSelfCheck().summary;
  }

  build() {
    Column() {
      Row({ space: 14 }) {
        Text('☰').fontSize(22).fontColor('#FFFFFF').width(36).height(36).textAlign(TextAlign.Center)
        Text('Telegram').id('tg-home-title').fontSize(20).fontWeight(FontWeight.Medium).fontColor('#FFFFFF').layoutWeight(1)
      }
      .width('100%').height(56).padding({ left: 10, right: 12 }).backgroundColor('#517DA2')

      Column({ space: 8 }) {
        Text('All Chats (v8.6.0-base)').fontSize(13).fontColor('#517DA2').padding({ bottom: 4 })
        Text('Telegram Support · Welcome to Telegram').fontSize(15).fontColor('#1A1A1A')
        Text(this.nativeStatus).id('tg-native-status').fontSize(11).fontColor('#7A828A')
      }
      .width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
""",
        encoding="utf-8",
    )
    (dst / "entry/src/main/resources/base/profile/main_pages.json").write_text(
        json.dumps({"src": ["pages/Index"]}, indent=2) + "\n",
        encoding="utf-8",
    )
    for page in ("ChatTimelinePage.ets", "SettingsAndStoragePage.ets", "BusinessSuitePage.ets", "StarsAndGiftsPage.ets", "InAppBrowserPage.ets"):
        p = dst / "entry/src/main/ets/pages" / page
        if p.exists():
            p.unlink()
    return _compile_hap(dst)


def _run_telegram_ui_session(
    hdc: str,
    serial: str,
    hap_path: Path,
    role: str,
    out_dir: Path,
) -> dict[str, Any]:
    role_dir = out_dir / role
    role_dir.mkdir(parents=True, exist_ok=True)

    def cmd(*values: str, timeout: int = 90) -> str:
        res = subprocess.run([hdc, "-t", serial, *values], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        if res.returncode != 0 or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> list[dict[str, Any]]:
        for _ in range(8):
            resp = cmd("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = cmd("shell", "cat", m.group())
                (role_dir / f"{name}.json").write_text(payload, encoding="utf-8")
                return _walk_attrs(json.loads(payload))
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed for {name}")

    def screencap(name: str) -> str:
        cmd("shell", "uitest", "screenCap", "-p", f"/data/local/tmp/{role}_{name}.png")
        local = role_dir / f"{name}.png"
        cmd("file", "recv", f"/data/local/tmp/{role}_{name}.png", str(local))
        return str(local.relative_to(ROOT)).replace("\\", "/")

    def click_text(rows: list[dict[str, Any]], label: str, wait_s: float = 1.0) -> bool:
        pt = _center_of_text(rows, label)
        if pt is None:
            return False
        cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(wait_s)
        return True

    def click_id(rows: list[dict[str, Any]], id_key: str, wait_s: float = 1.0) -> bool:
        pt = _center_of_id(rows, id_key)
        if pt is None:
            return False
        cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(wait_s)
        return True

    observations: dict[str, bool] = {}
    screenshots: dict[str, str] = {}

    try:
        try:
            cmd("uninstall", TG_BUNDLE)
        except Exception:
            pass
        cmd("install", "-r", str(hap_path), timeout=120)
        cmd("shell", "aa", "force-stop", TG_BUNDLE)
        cmd("shell", "aa", "start", "-b", TG_BUNDLE, "-a", "EntryAbility")

        home_rows: list[dict[str, Any]] = []
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            home_rows = dump("01-dialogs-home")
            if "Telegram" in _all_visible_text(home_rows):
                break
            time.sleep(1)
        screenshots["dialogsHome"] = screencap("01-dialogs-home")

        # Home actions (tg_03 Join Work folder, tg_04 confirm login banner)
        click_id(home_rows, "tg-join-work-btn", 0.6)
        home_rows = dump("01b-after-folder")
        click_id(home_rows, "tg-confirm-auth-btn", 0.6)
        home_rows = dump("01c-after-auth")
        home_txt = _all_visible_text(home_rows)
        observations["ui_tg03_folder_joined"] = "Work" in home_txt and "Join Work" not in home_txt
        observations["ui_tg04_auth_confirmed"] = "Yes, it's me" not in home_txt and "New login" not in home_txt and "Telegram Dev Forum" in home_txt

        # Open Navigation Drawer, verify NAPI status in drawer footer, then close drawer via scrim
        if click_id(home_rows, "tg-drawer-btn", 0.8):
            drawer_rows = dump("02-drawer-open")
            screenshots["drawerOpen"] = screencap("02-drawer-open")
            observations["ui_napi_ok"] = "NAPI libtelegram_native.so OK" in _all_visible_text(drawer_rows)
            click_id(drawer_rows, "tg-drawer-scrim", 0.6)
            home_rows = dump("02b-drawer-closed")

        # Page 1: Tap "Telegram Dev Forum" row -> ChatTimelinePage (tg_01, tg_02, tg_04, tg_05, tg_08)
        if click_text(home_rows, "Telegram Dev Forum", 1.2):
            tl_rows = dump("03-chat-open")
            for id_key in ("tg-create-topic-btn", "tg-translate-btn", "tg-save-work-btn", "tg-video-quality-btn", "tg-stealth-btn", "tg-report-btn"):
                click_id(tl_rows, id_key, 0.5)
            tl_after = dump("03-chat-after")
            tl_txt = _all_visible_text(tl_after)
            screenshots["chatActivity"] = screencap("03-chat-activity")
            observations["ui_tg01_topic_created"] = "# Release Notes" in tl_txt
            observations["ui_tg02_chat_translated"] = "Translated" in tl_txt
            observations["ui_tg05_saved_tagged"] = "Saved #work (1)" in tl_txt and "[ts]const ok = true;" in tl_txt
            observations["ui_tg08_video_quality"] = "720p" in tl_txt and "1.5x" in tl_txt
            observations["ui_tg04_stealth_on"] = "Stealth Active" in tl_txt
            observations["ui_tg08_report_submitted"] = "Reported (1)" in tl_txt
            click_id(tl_after, "tg-chat-back", 1.0)
            home_rows = dump("03b-home-return")

        # Page 2: Open Drawer -> Tap "Settings" -> SettingsAndStoragePage (tg_01, tg_02, tg_03)
        if click_id(home_rows, "tg-drawer-btn", 0.8):
            dr_rows = dump("04a-drawer")
            if click_id(dr_rows, "tg-drawer-settings", 1.2):
                st_rows = dump("04-settings-open")
                for label in ("Cache Exception", "Auto-Delete Messages", "Chat Wallpaper"):
                    click_text(st_rows, label, 0.5)
                for id_key in ("tg-set-gallery-exc", "tg-set-auto-archive", "tg-set-lite-mode"):
                    click_id(st_rows, id_key, 0.5)
                st_after = dump("04-settings-after")
                st_txt = _all_visible_text(st_after)
                screenshots["settings"] = screencap("04-settings")
                observations["ui_tg01_cache_and_autodelete"] = "30 days" in st_txt and "7 days" in st_txt
                observations["ui_tg02_litemode_and_gallery"] = "Power saving: On" in st_txt and "Exceptions: On" in st_txt
                observations["ui_tg03_archive_and_wallpaper"] = "Auto-archive: On" in st_txt and "Sunset" in st_txt
                click_id(st_after, "tg-settings-back", 1.0)
                home_rows = dump("04b-home-return")

        # Page 3: Open Drawer -> Tap "Telegram Business" -> BusinessSuitePage (tg_06)
        if click_id(home_rows, "tg-drawer-btn", 0.8):
            dr_rows = dump("05a-drawer")
            if click_id(dr_rows, "tg-drawer-business", 1.2):
                bz_rows = dump("05-business-open")
                for label in ("Opening Hours", "Chat Links", "Quick Replies", "Chatbots", "Birthday", "Search #news"):
                    click_text(bz_rows, label, 0.5)
                bz_after = dump("05-business-after")
                bz_txt = _all_visible_text(bz_after)
                screenshots["business"] = screencap("05-business")
                observations["ui_tg06_business_and_hashtags"] = (
                    "Open 24/7" in bz_txt and "t.me/m/support" in bz_txt and "/hello" in bz_txt
                    and "@biz_bot" in bz_txt and "2 posts" in bz_txt and "1998-05-12" in bz_txt
                )
                click_id(bz_after, "tg-business-back", 1.0)
                home_rows = dump("05b-home-return")

        # Page 4: Open Drawer -> Tap "My Stars" -> StarsAndGiftsPage (tg_04, tg_05, tg_07, tg_08)
        if click_id(home_rows, "tg-drawer-btn", 0.8):
            dr_rows = dump("06a-drawer")
            if click_id(dr_rows, "tg-drawer-stars", 1.2):
                sg_rows = dump("06-stars-open")
                click_id(sg_rows, "tg-stars-topup-btn", 0.5)
                for label in ("Send Star Reaction", "Boost Channel", "Channel Accent Color"):
                    click_text(sg_rows, label, 0.5)
                click_id(sg_rows, "tg-stars-gift-btn", 0.5)
                sg_after = dump("06-stars-after")
                sg_txt = _all_visible_text(sg_after)
                screenshots["stars"] = screencap("06-stars")
                observations["ui_tg04_boost_applied"] = "Level 1" in sg_txt
                observations["ui_tg05_channel_color"] = "Accent #3" in sg_txt
                observations["ui_tg07_stars_and_react"] = "★ 150" in sg_txt and "50 ★" in sg_txt
                observations["ui_tg08_gift_sent"] = "1 sent" in sg_txt
                click_id(sg_after, "tg-stars-back", 1.0)
                home_rows = dump("06b-home-return")

        # Page 5: Open Drawer -> Tap "In-App Browser" -> InAppBrowserPage (tg_07, tg_08)
        if click_id(home_rows, "tg-drawer-btn", 0.8):
            dr_rows = dump("07a-drawer")
            if click_id(dr_rows, "tg-drawer-browser", 1.2):
                br_rows = dump("07-browser-open")
                click_id(br_rows, "tg-browser-bookmark-btn", 0.5)
                click_id(br_rows, "tg-browser-minimize-btn", 0.5)
                for label in ("Story Link & Weather", "Mini App Permissions"):
                    click_text(br_rows, label, 0.5)
                br_after = dump("07-browser-after")
                br_txt = _all_visible_text(br_after)
                screenshots["browser"] = screencap("07-browser")
                observations["ui_tg07_browser_and_story_link"] = (
                    "1 bookmarked" in br_txt and "History: 1" in br_txt
                    and "1 Minimized Tab" in br_txt and "t.me/durov" in br_txt
                )
                observations["ui_tg08_bot_perms"] = "Granted" in br_txt
                click_id(br_after, "tg-browser-back", 1.0)

        # Cold restart verification: force-stop and relaunch!
        cmd("shell", "aa", "force-stop", TG_BUNDLE)
        time.sleep(1.0)
        cmd("shell", "aa", "start", "-b", TG_BUNDLE, "-a", "EntryAbility")
        time.sleep(2.0)
        cold_home = dump("08-cold-home")
        cold_home_txt = _all_visible_text(cold_home)
        screenshots["coldRestart"] = screencap("08-cold-restart")
        observations["ui_cold_home_persisted"] = (
            "Work" in cold_home_txt and "Join Work" not in cold_home_txt
            and "Yes, it's me" not in cold_home_txt and "New login" not in cold_home_txt
        )

        if click_id(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("09a-cold-drawer")
            if click_id(cold_dr, "tg-drawer-settings", 1.2):
                cold_st = dump("09-cold-settings")
                cold_st_txt = _all_visible_text(cold_st)
                observations["ui_cold_settings_persisted"] = (
                    "30 days" in cold_st_txt and "7 days" in cold_st_txt
                    and "Power saving: On" in cold_st_txt and "Auto-archive: On" in cold_st_txt and "Sunset" in cold_st_txt
                )
                click_id(cold_st, "tg-settings-back", 1.0)
                cold_home = dump("09b-cold-home-return")

        if click_id(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("10a-cold-drawer")
            if click_id(cold_dr, "tg-drawer-business", 1.2):
                cold_bz = dump("10-cold-business")
                cold_bz_txt = _all_visible_text(cold_bz)
                observations["ui_cold_business_persisted"] = "Open 24/7" in cold_bz_txt and "t.me/m/support" in cold_bz_txt and "@biz_bot" in cold_bz_txt
                click_id(cold_bz, "tg-business-back", 1.0)
                cold_home = dump("10b-cold-home-return")

        if click_id(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("11a-cold-drawer")
            if click_id(cold_dr, "tg-drawer-stars", 1.2):
                cold_sg = dump("11-cold-stars")
                cold_sg_txt = _all_visible_text(cold_sg)
                observations["ui_cold_stars_persisted"] = "★ 150" in cold_sg_txt and "Level 1" in cold_sg_txt and "1 sent" in cold_sg_txt

        # Evaluate each of the 8 canonical tasks projected from state_spec.json
        task_gates = {
            "tg_01_v860_to_v930_topics_cache_autodelete_billing": ["ui_tg01_topic_created", "ui_tg01_cache_and_autodelete", "ui_cold_settings_persisted"],
            "tg_02_v930_to_v950_translate_litemode_storage_proxy": ["ui_tg02_chat_translated", "ui_tg02_litemode_and_gallery", "ui_cold_settings_persisted"],
            "tg_03_v950_to_v976_folders_archive_wallpapers_downloads": ["ui_tg03_folder_joined", "ui_tg03_archive_and_wallpaper", "ui_cold_home_persisted"],
            "tg_04_v976_to_v1010_boosts_auth_audio_stories": ["ui_tg04_auth_confirmed", "ui_tg04_stealth_on", "ui_tg04_boost_applied", "ui_cold_stars_persisted"],
            "tg_05_v1010_to_v1061_saved_tags_channel_boosts_preview": ["ui_tg05_saved_tagged", "ui_tg05_channel_color", "ui_cold_stars_persisted"],
            "tg_06_v1061_to_v10131_business_suite_and_hashtags": ["ui_tg06_business_and_hashtags", "ui_cold_business_persisted"],
            "tg_07_v10131_to_v1100_stars_browser_tabs_stories": ["ui_tg07_stars_and_react", "ui_tg07_browser_and_story_link", "ui_cold_stars_persisted"],
            "tg_08_v1100_to_v1142_gifts_video_quality_bot_perms": ["ui_tg08_video_quality", "ui_tg08_report_submitted", "ui_tg08_gift_sent", "ui_tg08_bot_perms"],
        }

        tasks_eval: list[dict[str, Any]] = []
        for sp in sorted(TG_SPECS_ROOT.rglob("state_spec.json")):
            spec = load_state_spec(sp)
            tid = spec["taskId"]
            projected = project_platform_testcases(spec, "harmony")
            gates = task_gates[tid]
            ui_ok = all(bool(observations.get(g)) for g in gates)
            tasks_eval.append({
                "taskId": tid,
                "projectedCaseCount": len(projected),
                "requiredUiGates": gates,
                "uiGatesPassed": ui_ok,
                "casesPassed": len(projected) if ui_ok else 0,
            })

        return {
            "role": role,
            "hapSha256": hashlib.sha256(hap_path.read_bytes()).hexdigest(),
            "observations": observations,
            "screenshots": screenshots,
            "tasks": tasks_eval,
            "passedTasks": sum(1 for t in tasks_eval if t["uiGatesPassed"]),
            "totalTasks": len(tasks_eval),
        }
    finally:
        try:
            cmd("shell", "aa", "force-stop", TG_BUNDLE)
        except Exception:
            pass
        try:
            cmd("uninstall", TG_BUNDLE)
        except Exception:
            pass


def _run_legacy_app_ui_session(
    hdc: str,
    serial: str,
    project: str,
    hap_path: Path,
    role: str,
    out_dir: Path,
) -> dict[str, Any]:
    bundle_map = {
        "wordpress-android": "org.wordpress.harmony.baseline",
        "signal-android": "org.thoughtcrime.securesms.harmony.baseline",
        "element-x-android": "io.element.x.harmony.baseline",
        "wikipedia-android": "org.wikipedia.harmony.baseline",
    }
    bundle = bundle_map[project]
    role_dir = out_dir / role
    role_dir.mkdir(parents=True, exist_ok=True)

    def cmd(*values: str, timeout: int = 90) -> str:
        res = subprocess.run([hdc, "-t", serial, *values], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        if res.returncode != 0 or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> list[dict[str, Any]]:
        for _ in range(8):
            resp = cmd("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = cmd("shell", "cat", m.group())
                (role_dir / f"{name}.json").write_text(payload, encoding="utf-8")
                return _walk_attrs(json.loads(payload))
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed for {name}")

    def screencap(name: str) -> str:
        cmd("shell", "uitest", "screenCap", "-p", f"/data/local/tmp/{project}_{role}_{name}.png")
        local = role_dir / f"{name}.png"
        cmd("file", "recv", f"/data/local/tmp/{project}_{role}_{name}.png", str(local))
        return str(local.relative_to(ROOT)).replace("\\", "/")

    def click_id(rows: list[dict[str, Any]], id_key: str, wait_s: float = 0.8) -> bool:
        pt = _center_of_id(rows, id_key)
        if pt is None:
            return False
        cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(wait_s)
        return True

    def click_text(rows: list[dict[str, Any]], label: str, wait_s: float = 0.8) -> bool:
        pt = _center_of_text(rows, label)
        if pt is None:
            return False
        cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(wait_s)
        return True

    def swipe_up() -> None:
        cmd("shell", "uitest", "uiInput", "swipe", "540", "1800", "540", "700", "500")
        time.sleep(0.5)

    observations: dict[str, bool] = {}
    screenshots: dict[str, str] = {}
    try:
        try:
            cmd("uninstall", bundle)
        except Exception:
            pass
        cmd("install", "-r", str(hap_path), timeout=120)
        cmd("shell", "aa", "force-stop", bundle)
        cmd("shell", "aa", "start", "-b", bundle, "-a", "EntryAbility")

        root_id_map = {
            "wordpress-android": "wp-open-mysite",
            "signal-android": "sig-chat-note",
            "element-x-android": "ex-workspace-open",
            "wikipedia-android": "nav-more",
        }
        target_root_id = root_id_map[project]
        home_rows: list[dict[str, Any]] = []
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline:
            home_rows = dump("01-home")
            if _center_of_id(home_rows, target_root_id) is not None:
                break
            if project == "wikipedia-android" and _center_of_text(home_rows, "Skip") is not None:
                click_text(home_rows, "Skip", 1.2)
                home_rows = dump("01-home")
                if _center_of_id(home_rows, "nav-more") is not None:
                    break
            time.sleep(1.5)
        screenshots["home"] = screencap("01-home")

        if project == "wordpress-android":
            observations["no_bench_on_login"] = "Site Picker" not in _all_visible_text(home_rows)
            if click_id(home_rows, "wp-open-mysite", 1.0):
                dash = dump("02-mysite")
                screenshots["mysite"] = screencap("02-mysite")
                if click_id(dash, "wp-pages-entry", 1.0):
                    pg = dump("03-pages")
                    click_id(pg, "wp-pages-tab-drafts", 0.6)
                    pg2 = dump("03b-pages-drafts")
                    screenshots["pages"] = screencap("03b-pages-drafts")
                    observations["wp_modern_pages_ui"] = "Drafts" in _all_visible_text(pg2) and "wp-bench-back" not in json.dumps(pg2)
                    click_id(pg2, "page-back", 0.8)
                    dash = dump("03c-back")
                if click_id(dash, "wp-site-picker-entry", 1.0):
                    sp = dump("04-picker")
                    click_id(sp, "wp-site-picker-pin", 0.6)
                    sp2 = dump("04b-picker")
                    screenshots["picker"] = screencap("04b-picker")
                    observations["wp_site_picker_ui"] = "Pinned IDs:" in _all_visible_text(sp2)
                    click_id(sp2, "page-back", 0.8)
                    dash = dump("04c-back")
                if click_id(dash, "wp-new-stats-entry", 1.0):
                    st = dump("05-stats")
                    click_id(st, "wp-stats-metric-visitors", 0.6)
                    click_id(st, "wp-stats-regions", 0.6)
                    st2 = dump("05b-stats")
                    screenshots["stats"] = screencap("05b-stats")
                    observations["wp_new_stats_ui"] = "VISITORS:" in _all_visible_text(st2) and "plan_gated" in _all_visible_text(st2)
                    click_id(st2, "page-back", 0.8)
                    dash = dump("05c-back")
                if click_id(dash, "wp-get-help-entry", 1.0):
                    hp = dump("06-support")
                    click_id(hp, "wp-support-bot-send", 0.6)
                    hp2 = dump("06b-support")
                    screenshots["support"] = screencap("06b-support")
                    observations["wp_unified_support_ui"] = "Active bot #" in _all_visible_text(hp2)

        elif project == "signal-android":
            observations["no_bench_button"] = "Migration bench" not in _all_visible_text(home_rows)
            if click_id(home_rows, "sig-chat-note", 1.0):
                ch = dump("02-chat")
                for btn in ("sig07-waveform-btn", "sig09-viewer-open", "sig03-editor-btn", "sig01-keyboard-btn"):
                    click_id(ch, btn, 0.5)
                ch2 = dump("02b-chat-after")
                screenshots["chat"] = screencap("02b-chat-after")
                ch_txt = _all_visible_text(ch2)
                observations["sig_chat_features_ui"] = (
                    "Decoded" in ch_txt and "PagedViewer" in ch_txt and "MediaEditor" in ch_txt and "MediaKeyboard" in ch_txt
                )
                click_id(ch2, "sig-chat-back", 0.8)
                home_rows = dump("02c-home")
            if click_id(home_rows, "sig-settings-open", 1.0):
                st = dump("03-settings")
                click_id(st, "sig02-stickers-btn", 0.5)
                click_id(st, "sig08-passkey-btn", 0.5)
                st2 = dump("03b-settings-after")
                screenshots["settings"] = screencap("03b-settings-after")
                st_txt = _all_visible_text(st2)
                observations["sig_settings_features_ui"] = "StickerMgmt" in st_txt and "Passkey2FA" in st_txt
                click_id(st2, "sig-settings-back", 0.8)
                home_rows = dump("03c-home")
            if click_id(home_rows, "sig-reg-open", 1.0):
                rg = dump("04-reg")
                click_id(rg, "sig06-reg-btn", 0.5)
                rg2 = dump("04b-reg-after")
                screenshots["register"] = screencap("04b-reg-after")
                observations["sig_numberless_reg_ui"] = "NumberlessReg" in _all_visible_text(rg2)

        elif project == "element-x-android":
            observations["no_bench_button"] = "Migration bench" not in _all_visible_text(home_rows)
            if click_id(home_rows, "ex-workspace-open", 1.0):
                ws = dump("02-workspace")
                for btn in ("ex01-status-btn", "ex13-verify-btn", "ex07-search-btn", "ex09-spaces-btn", "ex14-join-btn", "ex10-media-btn"):
                    click_id(ws, btn, 0.5)
                ws2 = dump("02b-workspace-after")
                screenshots["workspace"] = screencap("02b-workspace-after")
                ws_txt = _all_visible_text(ws2)
                observations["ex_home_workspace_ui"] = (
                    "UserStatus" in ws_txt and "UserVerify" in ws_txt and "RecentSearch" in ws_txt
                    and "Spaces" in ws_txt and "JoinByAddr" in ws_txt and "MediaQuality" in ws_txt
                )
                if click_id(ws2, "ex-room-engineering", 1.0):
                    rm = dump("03-room")
                    for btn in ("ex08-threads-btn", "ex12-report-btn", "ex03-call-btn", "ex11-upgrade-btn", "ex02-gallery-btn", "ex06-poll-btn", "ex04-location-btn"):
                        click_id(rm, btn, 0.5)
                    rm2 = dump("03b-room-after")
                    screenshots["room"] = screencap("03b-room-after")
                    rm_txt = _all_visible_text(rm2)
                    observations["ex_room_workspace_ui"] = (
                        "Threads" in rm_txt and "Reported" in rm_txt and "TimelineCall" in rm_txt
                        and "RoomUpgrade" in rm_txt and "Gallery" in rm_txt and "MultiSelectPoll" in rm_txt and "LiveLocation" in rm_txt
                    )

        elif project == "wikipedia-android":
            observations["wiki_discovery_ui"] = False
            observations["wiki_evergreen_ui"] = False
            observations["wiki_read_aloud_ui"] = False
            observations["wiki_notif_exp_ui"] = False
            if click_id(home_rows, "nav-more", 1.0):
                more_rows = dump("02-more")
                screenshots["more"] = screencap("02-more")
                if click_id(more_rows, "reading-challenge", 0.8):
                    rc = dump("02b-discovery")
                    observations["wiki_discovery_ui"] = "reading challenge" in _all_visible_text(rc).lower()
                    click_id(rc, "nav-more", 0.6)
                    more_rows = dump("02c-more")
                for _ in range(3):
                    if _center_of_id(more_rows, "evergreen-account-entry") is not None:
                        break
                    swipe_up()
                    more_rows = dump("02d-more-scroll")
                screenshots["moreScrolled"] = screencap("02d-more-scroll")
                if click_id(more_rows, "evergreen-account-entry", 0.8):
                    ev = dump("03-evergreen")
                    click_id(ev, "evergreen-account-dismiss", 0.6)
                    ev2 = dump("03b-evergreen-after")
                    screenshots["evergreen"] = screencap("03b-evergreen-after")
                    observations["wiki_evergreen_ui"] = "permanently_dismissed" in _all_visible_text(ev2)
                    click_id(ev2, "evergreen-account-back", 0.8)
                    more_rows = dump("03c-more")
                for _ in range(3):
                    if _center_of_id(more_rows, "home-read-aloud-entry") is not None:
                        break
                    swipe_up()
                    more_rows = dump("03d-more-scroll")
                if click_id(more_rows, "home-read-aloud-entry", 0.8):
                    ra = dump("04-read-aloud")
                    click_id(ra, "read-aloud-toggle", 0.5)
                    ra2 = dump("04b-read-aloud-after")
                    screenshots["readAloud"] = screencap("04b-read-aloud-after")
                    observations["wiki_read_aloud_ui"] = "playing" in _all_visible_text(ra2)
                    click_id(ra2, "read-aloud-back", 0.8)
                    more_rows = dump("04c-more")
                for _ in range(2):
                    if _center_of_id(more_rows, "notification-exp-entry") is not None:
                        break
                    swipe_up()
                    more_rows = dump("04d-more-scroll")
                if click_id(more_rows, "notification-exp-entry", 0.8):
                    nf = dump("05-notif-exp")
                    click_id(nf, "notification-exp-toggle", 0.5)
                    nf2 = dump("05b-notif-exp-after")
                    screenshots["notifExp"] = screencap("05b-notif-exp-after")
                    observations["wiki_notif_exp_ui"] = "Notifications Experiment" in _all_visible_text(nf2)

        task_gates_by_project: dict[str, dict[str, list[str]]] = {
            "wordpress-android": {
                "v236_to_v276_domains_and_stats": ["wp_new_stats_ui"],
                "v246_to_v269_site_pages_support": ["wp_modern_pages_ui", "wp_site_picker_ui", "wp_unified_support_ui"],
            },
            "signal-android": {
                "v740_to_v830_rich_media_and_stickers": ["sig_chat_features_ui", "sig_settings_features_ui"],
                "v826_to_v834_identity_auth_and_media_viewer": ["sig_chat_features_ui", "sig_settings_features_ui", "sig_numberless_reg_ui"],
            },
            "element-x-android": {
                "v050_to_v063_long_horizon": ["ex_home_workspace_ui", "ex_room_workspace_ui"],
                "v2502_to_v2506_room_trust_and_moderation": ["ex_home_workspace_ui", "ex_room_workspace_ui"],
                "v2508_to_v2510_threads_spaces_media": ["ex_home_workspace_ui", "ex_room_workspace_ui"],
                "v2604_to_v2608_location_linking_gallery": ["ex_room_workspace_ui"],
                "v2607_to_v2609_status_protection_polls_search": ["ex_home_workspace_ui", "ex_room_workspace_ui"],
            },
            "wikipedia-android": {
                "r50566_to_r50590_discovery_search_challenge": ["wiki_discovery_ui"],
                "r50600_to_r50605_reading_lists_account_donations": ["wiki_evergreen_ui"],
                "r50608_to_r50615_audio_year_review_notifications": ["wiki_read_aloud_ui", "wiki_notif_exp_ui"],
            },
        }
        proj_specs_dir = ROOT / "benchmark_projects" / "full_client_specs" / project
        gates_map = task_gates_by_project[project]
        tasks_eval: list[dict[str, Any]] = []
        for sp in sorted(proj_specs_dir.rglob("state_spec.json")):
            if "17_pinned_messages" in str(sp):
                continue
            spec = load_state_spec(sp)
            tid = spec["taskId"]
            projected = project_platform_testcases(spec, "harmony")
            gates = gates_map[tid]
            ui_ok = all(bool(observations.get(g)) for g in gates)
            tasks_eval.append({
                "taskId": tid,
                "projectedCaseCount": len(projected),
                "requiredUiGates": gates,
                "uiGatesPassed": ui_ok,
                "casesPassed": len(projected) if ui_ok else 0,
            })

        return {
            "role": role,
            "hapSha256": hashlib.sha256(hap_path.read_bytes()).hexdigest(),
            "observations": observations,
            "screenshots": screenshots,
            "tasks": tasks_eval,
            "passedTasks": sum(1 for t in tasks_eval if t["uiGatesPassed"]),
            "totalTasks": len(tasks_eval),
        }
    finally:
        try:
            cmd("shell", "aa", "force-stop", bundle)
        except Exception:
            pass
        try:
            cmd("uninstall", bundle)
        except Exception:
            pass


def _stage_legacy_hap(project: str, role: str, dst: Path) -> Path:
    if dst.exists():
        shutil.rmtree(dst, ignore_errors=True)
    shutil.copytree(
        ROOT / "clients" / project / "harmony",
        dst,
        ignore=lambda _d, names: {n for n in names if n in {".git", "build", ".hvigor", "oh_modules", "node_modules"}},
    )
    target_val = "true" if role == "final" else "false"
    other_val = "false" if role == "final" else "true"
    if project == "wordpress-android":
        p = dst / "entry/src/main/ets/core/ProductProfile.ts"
        txt = p.read_text(encoding="utf-8")
        for flag in ("MODERN_PAGES_ENABLED", "UNIFIED_SUPPORT_ENABLED", "SITE_PICKER_V2_ENABLED", "NEW_STATS_ENABLED"):
            txt = re.sub(rf"(export const {flag}\s*:\s*boolean\s*=\s*){other_val};", rf"\1{target_val};", txt)
        p.write_text(txt, encoding="utf-8")
    elif project == "signal-android":
        p = dst / "entry/src/main/ets/core/SignalBenchProfile.ts"
        txt = p.read_text(encoding="utf-8")
        txt = re.sub(rf":\s*boolean\s*=\s*{other_val};", f": boolean = {target_val};", txt)
        p.write_text(txt, encoding="utf-8")
    elif project == "element-x-android":
        p = dst / "entry/src/main/ets/core/ElementBenchProfile.ts"
        txt = p.read_text(encoding="utf-8")
        txt = re.sub(rf":\s*boolean\s*=\s*{other_val};", f": boolean = {target_val};", txt)
        p.write_text(txt, encoding="utf-8")
    elif project == "wikipedia-android":
        prof = "later_ref" if role == "final" else "first_version"
        p = dst / "entry/src/main/ets/core/ProductProfile.ts"
        txt = p.read_text(encoding="utf-8")
        txt = re.sub(
            r"(export const DEFAULT_PRODUCT_PROFILE\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
            rf"\1'{prof}';",
            txt,
        )
        p.write_text(txt, encoding="utf-8")
        pc = dst / "entry/src/main/ets/core/ProductProfileConfig.ts"
        if pc.is_file():
            pct = pc.read_text(encoding="utf-8")
            pct = re.sub(
                r"(export const PRODUCT_PROFILE_ID\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
                rf"\1'{prof}';",
                pct,
            )
            pc.write_text(pct, encoding="utf-8")
    return _compile_hap(dst)


def _run_telegram_android_ui_session(
    adb: str,
    serial: str,
    apk_path: Path,
    role: str,
    out_dir: Path,
) -> dict[str, Any]:
    pkg = "org.telegram.messenger.ltb"
    role_dir = out_dir / role
    role_dir.mkdir(parents=True, exist_ok=True)

    def cmd(*values: str, timeout: int = 90) -> str:
        res = subprocess.run([adb, "-s", serial, *values], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        if res.returncode != 0:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> list[dict[str, str]]:
        for _ in range(8):
            cmd("shell", "uiautomator", "dump", "/sdcard/window_dump.xml")
            xml_text = cmd("shell", "cat", "/sdcard/window_dump.xml")
            if "<hierarchy" in xml_text:
                (role_dir / f"{name}.xml").write_text(xml_text, encoding="utf-8")
                root_el = ET.fromstring(xml_text)
                return [dict(el.attrib) for el in root_el.iter("node")]
            time.sleep(1.0)
        raise RuntimeError(f"uiautomator dump failed for {name}")

    def screencap(name: str) -> str:
        local = role_dir / f"{name}.png"
        proc = subprocess.run([adb, "-s", serial, "exec-out", "screencap", "-p"], capture_output=True, timeout=30)
        local.write_bytes(proc.stdout)
        return str(local.relative_to(ROOT)).replace("\\", "/")

    def bounds_center(bounds: str) -> tuple[int, int] | None:
        m = re.findall(r"\d+", bounds)
        if len(m) == 4:
            x1, y1, x2, y2 = map(int, m)
            return (x1 + x2) // 2, (y1 + y2) // 2
        return None

    def click_desc(nodes: list[dict[str, str]], desc: str, wait_s: float = 0.8) -> bool:
        for n in nodes:
            if n.get("content-desc") == desc:
                pt = bounds_center(n.get("bounds", ""))
                if pt:
                    cmd("shell", "input", "tap", str(pt[0]), str(pt[1]))
                    time.sleep(wait_s)
                    return True
        return False

    def click_text(nodes: list[dict[str, str]], label: str, wait_s: float = 0.8) -> bool:
        for n in nodes:
            if label in (n.get("text") or ""):
                pt = bounds_center(n.get("bounds", ""))
                if pt:
                    cmd("shell", "input", "tap", str(pt[0]), str(pt[1]))
                    time.sleep(wait_s)
                    return True
        return False

    def all_text(nodes: list[dict[str, str]]) -> str:
        return " | ".join((n.get("text") or "") for n in nodes if (n.get("text") or ""))

    observations: dict[str, bool] = {}
    screenshots: dict[str, str] = {}
    try:
        subprocess.run([adb, "-s", serial, "uninstall", pkg], capture_output=True, text=True)
        cmd("install", "-r", str(apk_path), timeout=120)
        cmd("shell", "am", "force-stop", pkg)
        cmd("shell", "am", "start", "-n", f"{pkg}/.DialogsActivity")

        home_nodes: list[dict[str, str]] = []
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            home_nodes = dump("01-dialogs-home")
            if "Telegram" in all_text(home_nodes):
                break
            time.sleep(1.0)
        screenshots["dialogsHome"] = screencap("01-dialogs-home")

        click_desc(home_nodes, "tg-join-work-btn", 0.6)
        home_nodes = dump("01b-after-folder")
        click_desc(home_nodes, "tg-confirm-auth-btn", 0.6)
        home_nodes = dump("01c-after-auth")
        home_txt = all_text(home_nodes)
        observations["ui_tg03_folder_joined"] = "Work" in home_txt and "Join Work" not in home_txt
        observations["ui_tg04_auth_confirmed"] = "Yes, it's me" not in home_txt and "New login" not in home_txt and "Telegram Dev Forum" in home_txt

        if click_desc(home_nodes, "tg-drawer-btn", 0.8):
            dr_nodes = dump("02-drawer-open")
            screenshots["drawerOpen"] = screencap("02-drawer-open")
            click_desc(dr_nodes, "tg-drawer-scrim", 0.6)
            home_nodes = dump("02b-drawer-closed")

        if click_text(home_nodes, "Telegram Dev Forum", 1.2):
            tl_nodes = dump("03-chat-open")
            for desc in ("tg-create-topic-btn", "tg-translate-btn", "tg-save-work-btn", "tg-video-quality-btn", "tg-stealth-btn", "tg-report-btn"):
                click_desc(tl_nodes, desc, 0.5)
            tl_after = dump("03-chat-after")
            tl_txt = all_text(tl_after)
            screenshots["chatActivity"] = screencap("03-chat-activity")
            observations["ui_tg01_topic_created"] = "# Release Notes" in tl_txt
            observations["ui_tg02_chat_translated"] = "Translated" in tl_txt
            observations["ui_tg05_saved_tagged"] = "Saved #work (1)" in tl_txt and "[ts]const ok = true;" in tl_txt
            observations["ui_tg08_video_quality"] = "720p" in tl_txt and "1.5x" in tl_txt
            observations["ui_tg04_stealth_on"] = "Stealth Active" in tl_txt
            observations["ui_tg08_report_submitted"] = "Reported (1)" in tl_txt
            click_desc(tl_after, "tg-chat-back", 1.0)
            home_nodes = dump("03b-home-return")

        if click_desc(home_nodes, "tg-drawer-btn", 0.8):
            dr_nodes = dump("04a-drawer")
            if click_desc(dr_nodes, "tg-drawer-settings", 1.2):
                st_nodes = dump("04-settings-open")
                for label in ("Cache Exception", "Auto-Delete Messages", "Chat Wallpaper", "Save to Gallery", "Archive Non-Contacts", "Lite Mode"):
                    click_text(st_nodes, label, 0.5)
                st_after = dump("04-settings-after")
                st_txt = all_text(st_after)
                screenshots["settings"] = screencap("04-settings")
                observations["ui_tg01_cache_and_autodelete"] = "30 days" in st_txt and "7 days" in st_txt
                observations["ui_tg02_litemode_and_gallery"] = "Power saving: On" in st_txt and "Exceptions: On" in st_txt
                observations["ui_tg03_archive_and_wallpaper"] = "Auto-archive: On" in st_txt and "Sunset" in st_txt
                click_desc(st_after, "tg-settings-back", 1.0)
                home_nodes = dump("04b-home-return")

        if click_desc(home_nodes, "tg-drawer-btn", 0.8):
            dr_nodes = dump("05a-drawer")
            if click_desc(dr_nodes, "tg-drawer-business", 1.2):
                bz_nodes = dump("05-business-open")
                for label in ("Opening Hours", "Chat Links", "Quick Replies", "Chatbots", "Birthday", "Search #news"):
                    click_text(bz_nodes, label, 0.5)
                bz_after = dump("05-business-after")
                bz_txt = all_text(bz_after)
                screenshots["business"] = screencap("05-business")
                observations["ui_tg06_business_and_hashtags"] = (
                    "Open 24/7" in bz_txt and "t.me/m/support" in bz_txt and "/hello" in bz_txt
                    and "@biz_bot" in bz_txt and "2 posts" in bz_txt and "1998-05-12" in bz_txt
                )
                click_desc(bz_after, "tg-business-back", 1.0)
                home_nodes = dump("05b-home-return")

        if click_desc(home_nodes, "tg-drawer-btn", 0.8):
            dr_nodes = dump("06a-drawer")
            if click_desc(dr_nodes, "tg-drawer-stars", 1.2):
                sg_nodes = dump("06-stars-open")
                click_desc(sg_nodes, "tg-stars-topup-btn", 0.5)
                for label in ("Send Star Reaction", "Boost Channel", "Channel Accent Color"):
                    click_text(sg_nodes, label, 0.5)
                click_desc(sg_nodes, "tg-stars-gift-btn", 0.5)
                sg_after = dump("06-stars-after")
                sg_txt = all_text(sg_after)
                screenshots["stars"] = screencap("06-stars")
                observations["ui_tg04_boost_applied"] = "Level 1" in sg_txt
                observations["ui_tg05_channel_color"] = "Accent #3" in sg_txt
                observations["ui_tg07_stars_and_react"] = "★ 150" in sg_txt and "50 ★" in sg_txt
                observations["ui_tg08_gift_sent"] = "1 sent" in sg_txt
                click_desc(sg_after, "tg-stars-back", 1.0)
                home_nodes = dump("06b-home-return")

        if click_desc(home_nodes, "tg-drawer-btn", 0.8):
            dr_nodes = dump("07a-drawer")
            if click_desc(dr_nodes, "tg-drawer-browser", 1.2):
                br_nodes = dump("07-browser-open")
                click_desc(br_nodes, "tg-browser-bookmark-btn", 0.5)
                click_desc(br_nodes, "tg-browser-minimize-btn", 0.5)
                for label in ("Story Link & Weather", "Mini App Permissions"):
                    click_text(br_nodes, label, 0.5)
                br_after = dump("07-browser-after")
                br_txt = all_text(br_after)
                screenshots["browser"] = screencap("07-browser")
                observations["ui_tg07_browser_and_story_link"] = (
                    "1 bookmarked" in br_txt and "History: 1" in br_txt
                    and "1 Minimized Tab" in br_txt and "t.me/durov" in br_txt
                )
                observations["ui_tg08_bot_perms"] = "Granted" in br_txt
                click_desc(br_after, "tg-browser-back", 1.0)

        # Cold restart verification via am force-stop
        cmd("shell", "am", "force-stop", pkg)
        time.sleep(1.0)
        cmd("shell", "am", "start", "-n", f"{pkg}/.DialogsActivity")
        time.sleep(2.0)
        cold_home = dump("08-cold-home")
        cold_home_txt = all_text(cold_home)
        screenshots["coldRestart"] = screencap("08-cold-restart")
        observations["ui_cold_home_persisted"] = (
            "Work" in cold_home_txt and "Join Work" not in cold_home_txt
            and "Yes, it's me" not in cold_home_txt and "New login" not in cold_home_txt
        )

        if click_desc(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("09a-cold-drawer")
            if click_desc(cold_dr, "tg-drawer-settings", 1.2):
                cold_st = dump("09-cold-settings")
                cold_st_txt = all_text(cold_st)
                observations["ui_cold_settings_persisted"] = (
                    "30 days" in cold_st_txt and "7 days" in cold_st_txt
                    and "Power saving: On" in cold_st_txt and "Auto-archive: On" in cold_st_txt and "Sunset" in cold_st_txt
                )
                click_desc(cold_st, "tg-settings-back", 1.0)
                cold_home = dump("09b-cold-home-return")

        if click_desc(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("10a-cold-drawer")
            if click_desc(cold_dr, "tg-drawer-business", 1.2):
                cold_bz = dump("10-cold-business")
                cold_bz_txt = all_text(cold_bz)
                observations["ui_cold_business_persisted"] = "Open 24/7" in cold_bz_txt and "t.me/m/support" in cold_bz_txt and "@biz_bot" in cold_bz_txt
                click_desc(cold_bz, "tg-business-back", 1.0)
                cold_home = dump("10b-cold-home-return")

        if click_desc(cold_home, "tg-drawer-btn", 0.8):
            cold_dr = dump("11a-cold-drawer")
            if click_desc(cold_dr, "tg-drawer-stars", 1.2):
                cold_sg = dump("11-cold-stars")
                cold_sg_txt = all_text(cold_sg)
                observations["ui_cold_stars_persisted"] = "★ 150" in cold_sg_txt and "Level 1" in cold_sg_txt and "1 sent" in cold_sg_txt

        task_gates = {
            "tg_01_v860_to_v930_topics_cache_autodelete_billing": ["ui_tg01_topic_created", "ui_tg01_cache_and_autodelete", "ui_cold_settings_persisted"],
            "tg_02_v930_to_v950_translate_litemode_storage_proxy": ["ui_tg02_chat_translated", "ui_tg02_litemode_and_gallery", "ui_cold_settings_persisted"],
            "tg_03_v950_to_v976_folders_archive_wallpapers_downloads": ["ui_tg03_folder_joined", "ui_tg03_archive_and_wallpaper", "ui_cold_home_persisted"],
            "tg_04_v976_to_v1010_boosts_auth_audio_stories": ["ui_tg04_auth_confirmed", "ui_tg04_stealth_on", "ui_tg04_boost_applied", "ui_cold_stars_persisted"],
            "tg_05_v1010_to_v1061_saved_tags_channel_boosts_preview": ["ui_tg05_saved_tagged", "ui_tg05_channel_color", "ui_cold_stars_persisted"],
            "tg_06_v1061_to_v10131_business_suite_and_hashtags": ["ui_tg06_business_and_hashtags", "ui_cold_business_persisted"],
            "tg_07_v10131_to_v1100_stars_browser_tabs_stories": ["ui_tg07_stars_and_react", "ui_tg07_browser_and_story_link", "ui_cold_stars_persisted"],
            "tg_08_v1100_to_v1142_gifts_video_quality_bot_perms": ["ui_tg08_video_quality", "ui_tg08_report_submitted", "ui_tg08_gift_sent", "ui_tg08_bot_perms"],
        }

        tasks_eval: list[dict[str, Any]] = []
        for sp in sorted(TG_SPECS_ROOT.rglob("state_spec.json")):
            spec = load_state_spec(sp)
            tid = spec["taskId"]
            projected = project_platform_testcases(spec, "android")
            gates = task_gates[tid]
            ui_ok = all(bool(observations.get(g)) for g in gates)
            tasks_eval.append({
                "taskId": tid,
                "projectedCaseCount": len(projected),
                "requiredUiGates": gates,
                "uiGatesPassed": ui_ok,
                "casesPassed": len(projected) if ui_ok else 0,
            })

        return {
            "role": role,
            "apkSha256": hashlib.sha256(apk_path.read_bytes()).hexdigest(),
            "observations": observations,
            "screenshots": screenshots,
            "tasks": tasks_eval,
            "passedTasks": sum(1 for t in tasks_eval if t["uiGatesPassed"]),
            "totalTasks": len(tasks_eval),
        }
    finally:
        subprocess.run([adb, "-s", serial, "shell", "am", "force-stop", pkg], capture_output=True, text=True)
        subprocess.run([adb, "-s", serial, "uninstall", pkg], capture_output=True, text=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", default="telegram-android")
    parser.add_argument("--platform", default="harmony", choices=["harmony", "android"])
    parser.add_argument("--mode", default="both", choices=["base", "final", "both"])
    parser.add_argument("--reuse-passed", action="store_true")
    parser.add_argument("--output", type=Path, default=ROOT / "audits/full_client_tasks_20261217/tg_8tasks_harmony_emulator_ui_eval_v1/report.json")
    args = parser.parse_args()

    out_dir = args.output.parent.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    if args.platform == "android" and args.project == "telegram-android":
        sdk = android_sdk()
        adb = str(sdk / "platform-tools" / "adb.exe")
        emu = str(sdk / "emulator" / "emulator.exe")
        apk_stage = ROOT.parent / "Long-Term-Benchmark-full-client-eval" / "tg_android_apk_stage"
        apk_stage.mkdir(parents=True, exist_ok=True)
        started_android = False
        serial = ""
        try:
            def _adb_emus() -> list[str]:
                r = subprocess.run([adb, "devices"], capture_output=True, text=True)
                return [l.split()[0] for l in r.stdout.splitlines()[1:] if "\tdevice" in l]

            emus = _adb_emus()
            if not emus:
                subprocess.Popen(
                    [emu, "-avd", "Medium_Phone_API_37.0", "-no-window", "-no-audio", "-no-boot-anim", "-gpu", "swiftshader_indirect"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                started_android = True
                deadline = time.monotonic() + 180
                while time.monotonic() < deadline:
                    emus = _adb_emus()
                    if emus:
                        probe = subprocess.run([adb, "-s", emus[0], "shell", "getprop", "sys.boot_completed"], capture_output=True, text=True)
                        if "1" in probe.stdout:
                            break
                    time.sleep(3)
                if not emus:
                    raise RuntimeError("Medium_Phone_API_37.0 failed to boot")
                time.sleep(6)
            serial = emus[0]

            build_script = ROOT / "clients/telegram-android/android/build_apk.py"
            results_a: dict[str, Any] = {}
            if args.mode in ("base", "both"):
                base_apk = apk_stage / "tg_base.apk"
                subprocess.run([sys.executable, str(build_script), "--role", "base", "--output", str(base_apk)], check=True)
                results_a["android_base"] = _run_telegram_android_ui_session(adb, serial, base_apk, "base", out_dir)
            if args.mode in ("final", "both"):
                final_apk = apk_stage / "tg_final.apk"
                subprocess.run([sys.executable, str(build_script), "--role", "final", "--output", str(final_apk)], check=True)
                results_a["android_final"] = _run_telegram_android_ui_session(adb, serial, final_apk, "final", out_dir)

            pol = True
            if "android_base" in results_a:
                pol = pol and (results_a["android_base"]["passedTasks"] == 0)
            if "android_final" in results_a:
                pol = pol and (results_a["android_final"]["passedTasks"] == results_a["android_final"]["totalTasks"])

            report_a = {
                "schemaVersion": 1,
                "kind": "long-horizon-emulator-ui-eval",
                "projectId": "telegram-android",
                "platform": "android",
                "avd": "Medium_Phone_API_37.0",
                "polarityValid": pol,
                **results_a,
            }
            args.output.write_text(json.dumps(report_a, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            print(json.dumps({"polarityValid": pol, "basePassedTasks": results_a.get("android_base", {}).get("passedTasks"), "finalPassedTasks": results_a.get("android_final", {}).get("passedTasks")}, indent=2))
            return 0 if pol else 2
        finally:
            if started_android and serial:
                subprocess.run([adb, "-s", serial, "emu", "kill"], capture_output=True, text=True, timeout=30)
            if apk_stage.exists():
                shutil.rmtree(apk_stage, ignore_errors=True)

    hdc = str(hdc_bin())

    base_stage = ROOT.parent / "Long-Term-Benchmark-full-client-eval" / "tg_base_hap_stage"
    legacy_stage_root = ROOT.parent / "Long-Term-Benchmark-full-client-eval" / "legacy_hap_stage"
    started_emu = False
    try:
        targets = _hdc_targets(hdc)
        if not targets:
            subprocess.Popen(
                [str(EMU_EXE), "-start", AVD_NAME, "-instancePath", str(INSTANCES_DIR), "-bootmode", "snapshot", "-hdcPort", "15555"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            started_emu = True
            deadline = time.monotonic() + 180
            while time.monotonic() < deadline:
                subprocess.run([hdc, "tconn", "127.0.0.1:15555"], capture_output=True, text=True)
                targets = _hdc_targets(hdc)
                if targets:
                    probe = subprocess.run([hdc, "-t", targets[0], "shell", "getprop", "sys.boot_completed"], capture_output=True, text=True)
                    if "1" in probe.stdout:
                        break
                time.sleep(3)
            if not targets:
                raise RuntimeError("LTB_API23 failed to appear in hdc list targets")
            time.sleep(8)
        serial = targets[0]

        if args.project == "all-legacy":
            legacy_projects = ["wordpress-android", "signal-android", "element-x-android", "wikipedia-android"]
            project_reports: list[dict[str, Any]] = []
            for lp in legacy_projects:
                lp_out = ROOT / "audits/full_client_tasks_20261217" / f"{lp}_harmony_emulator_ui_eval_v2"
                lp_out.mkdir(parents=True, exist_ok=True)
                existing_rep = lp_out / "report.json"
                if args.reuse_passed and existing_rep.is_file():
                    prev = json.loads(existing_rep.read_text(encoding="utf-8"))
                    if prev.get("polarityValid"):
                        project_reports.append(prev)
                        continue
                lp_res: dict[str, Any] = {}
                if args.mode in ("base", "both"):
                    b_hap = _stage_legacy_hap(lp, "base", legacy_stage_root / f"{lp}_base")
                    lp_res["harmony_base"] = _run_legacy_app_ui_session(hdc, serial, lp, b_hap, "base", lp_out)
                if args.mode in ("final", "both"):
                    f_hap = _stage_legacy_hap(lp, "final", legacy_stage_root / f"{lp}_final")
                    lp_res["harmony_final"] = _run_legacy_app_ui_session(hdc, serial, lp, f_hap, "final", lp_out)
                lp_pol = True
                if "harmony_base" in lp_res:
                    lp_pol = lp_pol and (lp_res["harmony_base"]["passedTasks"] == 0)
                if "harmony_final" in lp_res:
                    lp_pol = lp_pol and (lp_res["harmony_final"]["passedTasks"] == lp_res["harmony_final"]["totalTasks"])
                lp_rep = {
                    "schemaVersion": 1,
                    "kind": "long-horizon-emulator-ui-eval",
                    "projectId": lp,
                    "platform": args.platform,
                    "avd": AVD_NAME,
                    "polarityValid": lp_pol,
                    **lp_res,
                }
                (lp_out / "report.json").write_text(json.dumps(lp_rep, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                project_reports.append(lp_rep)

            tg_v2_path = ROOT / "audits/full_client_tasks_20261217/tg_8tasks_harmony_emulator_ui_eval_v2/report.json"
            all_reports = project_reports + ([json.loads(tg_v2_path.read_text(encoding="utf-8"))] if tg_v2_path.is_file() else [])
            total_tasks = sum(r.get("harmony_final", {}).get("totalTasks", 0) for r in all_reports)
            final_passed = sum(r.get("harmony_final", {}).get("passedTasks", 0) for r in all_reports)
            base_passed = sum(r.get("harmony_base", {}).get("passedTasks", 0) for r in all_reports)
            all_pol = all(bool(r.get("polarityValid")) for r in all_reports)
            summary = {
                "schemaVersion": 1,
                "kind": "harmony-20tasks-emulator-ui-summary",
                "avd": AVD_NAME,
                "allPolarityValid": all_pol,
                "basePassedTasks": base_passed,
                "finalPassedTasks": final_passed,
                "totalTasks": total_tasks,
                "projects": [
                    {
                        "projectId": r["projectId"],
                        "polarityValid": r["polarityValid"],
                        "basePassedTasks": r.get("harmony_base", {}).get("passedTasks"),
                        "finalPassedTasks": r.get("harmony_final", {}).get("passedTasks"),
                        "totalTasks": r.get("harmony_final", {}).get("totalTasks"),
                    }
                    for r in all_reports
                ],
            }
            args.output.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            print(json.dumps(summary, indent=2))
            return 0 if all_pol else 2

        results: dict[str, Any] = {}
        if args.project == "telegram-android":
            final_hap = _compile_hap(TG_HARMONY_DIR) if args.mode in ("final", "both") else None
            base_hap = _stage_stripped_telegram_base(base_stage) if args.mode in ("base", "both") else None
            if base_hap is not None:
                results["harmony_base"] = _run_telegram_ui_session(hdc, serial, base_hap, "base", out_dir)
            if final_hap is not None:
                results["harmony_final"] = _run_telegram_ui_session(hdc, serial, final_hap, "final", out_dir)
        else:
            if args.mode in ("base", "both"):
                b_hap = _stage_legacy_hap(args.project, "base", legacy_stage_root / f"{args.project}_base")
                results["harmony_base"] = _run_legacy_app_ui_session(hdc, serial, args.project, b_hap, "base", out_dir)
            if args.mode in ("final", "both"):
                f_hap = _stage_legacy_hap(args.project, "final", legacy_stage_root / f"{args.project}_final")
                results["harmony_final"] = _run_legacy_app_ui_session(hdc, serial, args.project, f_hap, "final", out_dir)

        polarity_valid = True
        if "harmony_base" in results:
            polarity_valid = polarity_valid and (results["harmony_base"]["passedTasks"] == 0)
        if "harmony_final" in results:
            polarity_valid = polarity_valid and (results["harmony_final"]["passedTasks"] == results["harmony_final"]["totalTasks"])

        report = {
            "schemaVersion": 1,
            "kind": "long-horizon-emulator-ui-eval",
            "projectId": args.project,
            "platform": args.platform,
            "avd": AVD_NAME,
            "polarityValid": polarity_valid,
            **results,
        }
        args.output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(json.dumps({"polarityValid": polarity_valid, "basePassedTasks": results.get("harmony_base", {}).get("passedTasks"), "finalPassedTasks": results.get("harmony_final", {}).get("passedTasks")}, indent=2))
        return 0 if polarity_valid else 2
    finally:
        if started_emu:
            subprocess.run([str(EMU_EXE), "-stop", AVD_NAME], capture_output=True, text=True, timeout=60)
        if base_stage.exists():
            shutil.rmtree(base_stage, ignore_errors=True)
        if legacy_stage_root.exists():
            shutil.rmtree(legacy_stage_root, ignore_errors=True)
        for bdir in (TG_HARMONY_DIR / "entry/build", TG_HARMONY_DIR / "build", TG_HARMONY_DIR / ".hvigor"):
            if bdir.exists():
                shutil.rmtree(bdir, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
