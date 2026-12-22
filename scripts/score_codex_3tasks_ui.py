#!/usr/bin/env python3
"""Run real-emulator (LTB_API23) UI functional evaluation on the 3 Codex HAPs using generic primitives + local mock server."""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from ltb_mock_server import MockServerHandle  # noqa: E402
from ltb_paths import hdc_bin  # noqa: E402
from ltb_ui_primitives import (  # noqa: E402
    HarmonyUiDriver,
    all_visible_text,
    hdc_targets,
    setup_reverse_port,
    wait_emulator_ready,
)
from run_codex_agent_eval import _bundle_name  # noqa: E402

ROOT = SCRIPT_DIR.parent
EMU_EXE = Path(r"D:\Envs\Huawei\EmulatorRuntime\Emulator.exe")
INSTANCES_DIR = ROOT.parent / "harmony_devices"
AVD_NAME = "LTB_API23"


def run_ex050(hdc: str, serial: str, stage_root: Path, eval_run_dir: Path) -> dict[str, Any]:
    cand = stage_root / "ex050"
    hap = cand / "entry/build/default/outputs/default/entry-default-unsigned.hap"
    out_dir = eval_run_dir / "element-x-android/v050_to_v063_long_horizon/ui_scoring"
    drv = HarmonyUiDriver(hdc, serial, _bundle_name(cand), out_dir, ROOT)
    obs: dict[str, Any] = {}
    shots: dict[str, str] = {}
    try:
        drv.ensure_unlocked()
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
        drv.cmd("install", "-r", str(hap), timeout=120)
        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        r1: list[dict[str, Any]] = []
        deadline = time.monotonic() + 18
        while time.monotonic() < deadline:
            r1 = drv.dump("01-launch")
            if "Element X" in all_visible_text(r1):
                break
            time.sleep(1.5)
        shots["launch"] = drv.screencap("01-launch")
        t1 = all_visible_text(r1)
        obs["launchText"] = t1
        obs["startsOnWelcome"] = "Element X" in t1 and ("Continue" in t1 or "Sign in" in t1)

        if "Continue" in t1:
            drv.click_text_scrolling("Continue", "ex-continue", wait_s=1.8, exact=True)
        drv.input_into_hint_scrolling("Username", "alice", "ex-user")
        drv.input_into_hint_scrolling("Password", "ltbpass123", "ex-pass")
        drv.click_text_scrolling("Sign in", "ex-signin", wait_s=3.0, exact=True)
        r2 = drv.dump("02-after-signin")
        shots["afterSignIn"] = drv.screencap("02-after-signin")
        t2 = all_visible_text(r2)
        obs["afterSignInText"] = t2
        obs["reachedChats"] = "Engineering" in t2 or "Chats" in t2 or "Settings" in t2

        if obs["reachedChats"]:
            # Check Settings -> Pinned toggle & Deactivate account entry
            if drv.click_text_scrolling("Settings", "ex-settings", wait_s=1.2):
                st = drv.dump("03-settings")
                shots["settings"] = drv.screencap("03-settings")
                st_txt = all_visible_text(st)
                obs["settingsDeactivateVisible"] = "Deactivate account" in st_txt
                obs["settingsPinnedToggleVisible"] = "Pinned" in st_txt
                if drv.click_id_scrolling("settings-pinned-events", "ex-toggle-pins", wait_s=0.8):
                    obs["pinnedToggleClicked"] = True
                if drv.click_text_scrolling("Deactivate account", "ex-deact-open", wait_s=1.0):
                    da = drv.dump("03b-deactivate")
                    shots["deactivate"] = drv.screencap("03b-deactivate")
                    da_txt = all_visible_text(da)
                    obs["deactivateScreenVisible"] = "Deactivate account" in da_txt
                    drv.click_text_scrolling("Back", "ex-deact-back", wait_s=0.8)
                drv.click_text_scrolling("Back to chats", "ex-settings-back", wait_s=1.0)

            # Open Engineering room -> check Pinned banner -> View all -> Pinned messages
            if drv.click_text_scrolling("Engineering", "ex-room-eng", wait_s=1.5):
                rm = drv.dump("04-room")
                shots["room"] = drv.screencap("04-room")
                rm_txt = all_visible_text(rm)
                obs["roomOpened"] = "Pinned welcome message" in rm_txt or "Engineering" in rm_txt
                obs["pinnedBannerVisible"] = "View all" in rm_txt or "Pinned" in rm_txt
                if drv.click_id_scrolling("pinned-banner", "ex-pinned-view-all", wait_s=1.2):
                    pm = drv.dump("04b-pinned-list")
                    shots["pinnedList"] = drv.screencap("04b-pinned-list")
                    pm_txt = all_visible_text(pm)
                    obs["pinnedListOpened"] = "Pinned messages" in pm_txt or "Pinned welcome message" in pm_txt

        # Cold restart check
        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        time.sleep(1.0)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        time.sleep(3.0)
        r3 = drv.dump("05-cold-restart")
        shots["coldRestart"] = drv.screencap("05-cold-restart")
        t3 = all_visible_text(r3)
        obs["coldRestartText"] = t3
        obs["coldRestartSurvived"] = "Engineering" in t3 or "Chats" in t3 or "Element X" in t3
        obs["coldSessionPersisted"] = "Engineering" in t3 or "Chats" in t3
    finally:
        subprocess.run([hdc, "-t", serial, "shell", "aa", "force-stop", drv.bundle], capture_output=True, text=True)
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
    return {"observations": obs, "screenshots": shots, "hapSha256": hashlib.sha256(hap.read_bytes()).hexdigest()}


def run_tg01(hdc: str, serial: str, stage_root: Path, eval_run_dir: Path) -> dict[str, Any]:
    cand = stage_root / "tg01"
    hap = cand / "entry/build/default/outputs/default/entry-default-unsigned.hap"
    out_dir = eval_run_dir / "telegram-android/tg_01_v860_to_v930_topics_cache_autodelete_billing/ui_scoring"
    drv = HarmonyUiDriver(hdc, serial, "org.telegram.messenger.harmony", out_dir, ROOT)
    obs: dict[str, Any] = {}
    shots: dict[str, str] = {}
    try:
        drv.ensure_unlocked()
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
        drv.cmd("install", "-r", str(hap), timeout=120)
        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        time.sleep(3.0)
        home = drv.dump("01-home")
        shots["home"] = drv.screencap("01-home")
        obs["homeText"] = all_visible_text(home)

        if drv.click_text_scrolling("Telegram Dev Forum", "tg01-forum", 1.2):
            f1 = drv.dump("02-forum")
            shots["forum"] = drv.screencap("02-forum")
            obs["forumOpen"] = "Search topics" in all_visible_text(f1) or "Create Topic" in all_visible_text(f1)
            if drv.click_text_scrolling("Create Topic", "tg01-create-topic", 1.0):
                drv.input_into_hint_scrolling("Topic name", "ReleaseNotes", "tg01-topic-name")
                drv.click_text_scrolling("Create", "tg01-create-btn", 1.2, exact=True)
                chat = drv.dump("03-topic-chat")
                shots["topicChat"] = drv.screencap("03-topic-chat")
                ct = all_visible_text(chat)
                obs["topicCreatedAndOpened"] = "ReleaseNotes" in ct and "Pin Topic" in ct
                drv.click_text_scrolling("Pin Topic", "tg01-pin", 0.6)
                drv.click_text_scrolling("Notifications", "tg01-mute", 0.6)
                drv.input_into_hint_scrolling("Message", "HelloForum", "tg01-msg")
                drv.click_text_scrolling("Send", "tg01-send", 0.8, exact=True)
                chat2 = drv.dump("03e-msg-sent")
                shots["topicChatAfter"] = drv.screencap("03e-msg-sent")
                ct2 = all_visible_text(chat2)
                obs["topicPinned"] = "Unpin Topic" in ct2
                obs["topicMuted"] = "Muted" in ct2
                obs["topicMsgSent"] = "HelloForum" in ct2
                drv.click_text_scrolling("←", "tg01-chat-back", 0.8, exact=True)
                f2 = drv.dump("03f-forum-back")
                obs["forumShowsNewTopic"] = "ReleaseNotes" in all_visible_text(f2)
                drv.click_text_scrolling("←", "tg01-forum-back", 0.8, exact=True)

        if drv.click_id_scrolling("tg-drawer-btn", "tg01-drawer", 0.8):
            if drv.click_id_scrolling("tg-drawer-settings", "tg01-settings", 1.2):
                st = drv.dump("04-settings")
                shots["settings"] = drv.screencap("04-settings")
                obs["settingsText"] = all_visible_text(st)
                if drv.click_text_scrolling("Storage Usage", "tg01-storage", 1.0):
                    su = drv.dump("05-storage-usage")
                    shots["storageUsage"] = drv.screencap("05-storage-usage")
                    obs["storageUsageOpen"] = "Cached media by chat" in all_visible_text(su)
                    if drv.click_text_scrolling("Telegram Dev Forum", "tg01-chat-storage", 1.0):
                        cs = drv.dump("05b-chat-storage")
                        shots["chatStorage"] = drv.screencap("05b-chat-storage")
                        obs["chatStorageOpen"] = "Keep media" in all_visible_text(cs)
                        if drv.click_text_scrolling("7 days", "tg01-keep7", 0.8, exact=True):
                            drv.click_text_scrolling("Confirm", "tg01-keep-confirm", 0.8, exact=True)
                            cs2 = drv.dump("05d-keep-saved")
                            obs["keepMedia7DaysSet"] = "7 days" in all_visible_text(cs2)
                        drv.click_text_scrolling("←", "tg01-cs-back", 0.8, exact=True)
                    drv.click_text_scrolling("←", "tg01-su-back", 0.8, exact=True)
                if drv.click_text_scrolling("Auto-Delete Messages", "tg01-autodelete", 1.0):
                    if drv.click_text_scrolling("7 days", "tg01-ad7", 0.8, exact=True):
                        drv.click_text_scrolling("Confirm", "tg01-ad-confirm", 0.8, exact=True)
                    ad2 = drv.dump("06c-ad-after")
                    shots["autoDelete"] = drv.screencap("06c-ad-after")
                    obs["autoDeleteSet"] = "✓" in all_visible_text(ad2)
                    drv.click_text_scrolling("←", "tg01-ad-back", 0.8, exact=True)
                if drv.click_text_scrolling("Notification Sound", "tg01-sounds", 1.0):
                    ns = drv.dump("07-sounds")
                    shots["sounds"] = drv.screencap("07-sounds")
                    obs["soundsOpen"] = "Upload Sound" in all_visible_text(ns)
                    drv.click_text_scrolling("←", "tg01-ns-back", 0.8, exact=True)
                if drv.click_text_scrolling("Telegram Premium", "tg01-premium", 1.5):
                    pr = drv.dump("08-premium")
                    shots["premium"] = drv.screencap("08-premium")
                    obs["premiumText"] = all_visible_text(pr)
                    drv.click_text_scrolling("←", "tg01-pr-back", 0.8, exact=True)

        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        time.sleep(1.0)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        time.sleep(3.0)
        drv.dump("09-cold-home")
        shots["coldHome"] = drv.screencap("09-cold-home")
        if drv.click_text_scrolling("Telegram Dev Forum", "tg01-cold-forum", 1.2):
            cold_forum = drv.dump("09b-cold-forum")
            obs["coldTopicPersisted"] = "ReleaseNotes" in all_visible_text(cold_forum)
            drv.click_text_scrolling("←", "tg01-cold-forum-back", 0.8, exact=True)
        if drv.click_id_scrolling("tg-drawer-btn", "tg01-cold-drawer", 0.8):
            if drv.click_id_scrolling("tg-drawer-settings", "tg01-cold-settings", 1.2):
                cold_st = drv.dump("09e-cold-settings")
                shots["coldSettings"] = drv.screencap("09e-cold-settings")
                cst = all_visible_text(cold_st)
                obs["coldSettingsText"] = cst
                obs["coldAutoDeletePersisted"] = "7 days" in cst
    finally:
        subprocess.run([hdc, "-t", serial, "shell", "aa", "force-stop", drv.bundle], capture_output=True, text=True)
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
    return {"observations": obs, "screenshots": shots, "hapSha256": hashlib.sha256(hap.read_bytes()).hexdigest()}


def run_tg06(hdc: str, serial: str, stage_root: Path, eval_run_dir: Path) -> dict[str, Any]:
    cand = stage_root / "tg06"
    hap = cand / "entry/build/default/outputs/default/entry-default-unsigned.hap"
    out_dir = eval_run_dir / "telegram-android/tg_06_v1061_to_v10131_business_suite_and_hashtags/ui_scoring"
    drv = HarmonyUiDriver(hdc, serial, "org.telegram.messenger.harmony", out_dir, ROOT)
    obs: dict[str, Any] = {}
    shots: dict[str, str] = {}
    try:
        drv.ensure_unlocked()
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
        drv.cmd("install", "-r", str(hap), timeout=120)
        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        time.sleep(3.0)
        drv.dump("01-home")
        shots["home"] = drv.screencap("01-home")

        if drv.click_id_scrolling("tg-public-search", "tg06-pub-search", 1.0):
            drv.input_into_hint_scrolling("#hashtag", "#news", "tg06-hashtag-in")
            drv.click_text_scrolling("Search", "tg06-search-btn", 2.0, exact=True)
            ps3 = drv.dump("02c-search-result")
            shots["publicSearch"] = drv.screencap("02c-search-result")
            obs["publicSearchText"] = all_visible_text(ps3)
            drv.click_text_scrolling("←", "tg06-ps-back", 0.8, exact=True)

        if drv.click_id_scrolling("tg-drawer-btn", "tg06-drawer", 0.8):
            if drv.click_id_scrolling("tg-drawer-settings", "tg06-settings", 1.2):
                if drv.click_text_scrolling("Telegram Business", "tg06-biz", 1.0):
                    bz = drv.dump("04-business-home")
                    shots["businessHome"] = drv.screencap("04-business-home")
                    obs["businessSectionsText"] = all_visible_text(bz)

                    if drv.click_text_scrolling("Quick replies", "tg06-qr", 1.0):
                        if drv.click_text_scrolling("Add shortcut", "tg06-qr-add", 0.8):
                            drv.input_into_hint_scrolling("Shortcut name", "hello", "tg06-qr-name")
                            drv.input_into_hint_scrolling("Message", "Welcome!", "tg06-qr-msg")
                            drv.click_text_scrolling("Save", "tg06-qr-save", 1.2, exact=True)
                            qr2 = drv.dump("05e-qr-saved")
                            shots["quickReplies"] = drv.screencap("05e-qr-saved")
                            obs["quickReplySaved"] = "/hello" in all_visible_text(qr2) and "Saved on this device" in all_visible_text(qr2)
                        drv.click_text_scrolling("←", "tg06-qr-back", 0.8, exact=True)

                    if drv.click_text_scrolling("Opening hours", "tg06-oh", 1.0):
                        if drv.click_text_scrolling("Set up", "tg06-oh-setup", 0.8):
                            drv.click_text_scrolling("Save", "tg06-oh-save", 1.2, exact=True)
                            oh2 = drv.dump("06c-oh-saved")
                            shots["openingHours"] = drv.screencap("06c-oh-saved")
                            obs["openingHoursSaved"] = "UTC+08:00" in all_visible_text(oh2)
                        drv.click_text_scrolling("←", "tg06-oh-back", 0.8, exact=True)

                    if drv.click_text_scrolling("Birthday", "tg06-bd", 1.0):
                        if drv.click_text_scrolling("Set up", "tg06-bd-setup", 0.8):
                            drv.input_into_hint_scrolling("Date of birth", "1998-05-12", "tg06-bd-in")
                            drv.click_text_scrolling("Save", "tg06-bd-save", 0.8, exact=True)
                            drv.click_text_scrolling("Save", "tg06-bd-confirm", 1.2, exact=True)
                            bd2 = drv.dump("08f-bd-saved")
                            shots["birthday"] = drv.screencap("08f-bd-saved")
                            obs["birthdaySaved"] = "1998-05-12" in all_visible_text(bd2)
                        drv.click_text_scrolling("←", "tg06-bd-back", 0.8, exact=True)

        drv.cmd("shell", "aa", "force-stop", drv.bundle)
        time.sleep(1.0)
        drv.cmd("shell", "aa", "start", "-b", drv.bundle, "-a", "EntryAbility")
        time.sleep(3.0)
        drv.dump("09-cold-home")
        shots["coldHome"] = drv.screencap("09-cold-home")
        if drv.click_id_scrolling("tg-drawer-btn", "tg06-cold-drawer", 0.8):
            cdr = drv.dump("09b-cold-drawer")
            obs["coldDrawerText"] = all_visible_text(cdr)
            obs["coldBirthdayInDrawer"] = "1998-05-12" in obs["coldDrawerText"]
            if drv.click_id_scrolling("tg-drawer-settings", "tg06-cold-settings", 1.2):
                if drv.click_text_scrolling("Telegram Business", "tg06-cold-biz", 1.0):
                    if drv.click_text_scrolling("Quick replies", "tg06-cold-qr", 1.0):
                        cqr = drv.dump("09e-cold-qr")
                        shots["coldQuickReplies"] = drv.screencap("09e-cold-qr")
                        obs["coldQuickReplyPersisted"] = "/hello" in all_visible_text(cqr)
    finally:
        subprocess.run([hdc, "-t", serial, "shell", "aa", "force-stop", drv.bundle], capture_output=True, text=True)
        subprocess.run([hdc, "-t", serial, "uninstall", drv.bundle], capture_output=True, text=True)
    return {"observations": obs, "screenshots": shots, "hapSha256": hashlib.sha256(hap.read_bytes()).hexdigest()}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--eval-run-dir", type=Path, required=True)
    parser.add_argument("--stage-root", type=Path, required=True)
    args = parser.parse_args()

    hdc = str(hdc_bin())
    started_emu = False
    try:
        with MockServerHandle("127.0.0.1", 18080):
            targets = hdc_targets(hdc)
            if not targets:
                subprocess.Popen(
                    [str(EMU_EXE), "-start", AVD_NAME, "-instancePath", str(INSTANCES_DIR), "-bootmode", "snapshot", "-hdcPort", "15555"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                started_emu = True
                serial = wait_emulator_ready(hdc, timeout_s=150)
            else:
                serial = targets[0]
            setup_reverse_port(hdc, serial, 18080)

            raw_out = {
                "ex050": run_ex050(hdc, serial, args.stage_root, args.eval_run_dir),
                "tg01": run_tg01(hdc, serial, args.stage_root, args.eval_run_dir),
                "tg06": run_tg06(hdc, serial, args.stage_root, args.eval_run_dir),
            }
            out_path = args.eval_run_dir / "raw_ui_observations.json"
            out_path.write_text(json.dumps(raw_out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            print("SAVED:", out_path)
            for k, v in raw_out.items():
                print(f"=== {k} ===")
                for ok, ov in v["observations"].items():
                    if not ok.endswith("Text"):
                        print(f"  {ok}: {ov}")
            return 0
    finally:
        if started_emu:
            subprocess.run([str(EMU_EXE), "-stop", AVD_NAME], capture_output=True, text=True, timeout=60)


if __name__ == "__main__":
    raise SystemExit(main())
