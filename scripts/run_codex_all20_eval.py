#!/usr/bin/env python3
"""Run local `codex exec` + gpt-6.3-astra (medium) across all 20 canonical HarmonyOS long-horizon tasks."""

from __future__ import annotations

import argparse
import hashlib
import json
import queue
import re
import shutil
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from ltb_mock_server import MockServerHandle  # noqa: E402
from ltb_paths import hdc_bin  # noqa: E402
from ltb_ui_primitives import (  # noqa: E402
    HarmonyUiDriver,
    hdc_targets as _hdc_targets,
    setup_reverse_port,
    wait_emulator_ready,
)
from run_codex_agent_eval import (  # noqa: E402
    AVD_NAME,
    EMU_EXE,
    HVIGOR,
    IGNORED_DIRS,
    INSTANCES_DIR,
    ROOT,
    _bundle_name,
    _compile_hap,
    _git_init_clean_base,
    _split_changed_files,
    _strip_element_x_for_task,
    _strip_telegram_for_task,
    _stub_ts_methods,
    _verify_hap_on_emulator,
    resolve_codex_exe,
)
from run_multi_project_eval import audit_generated_production, rmtree_force  # noqa: E402

ALL_TASKS: list[dict[str, str]] = [
    # Element X (5)
    {
        "projectId": "element-x-android",
        "taskId": "v050_to_v063_long_horizon",
        "shortId": "ex01",
        "stripMode": "ex_050",
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2502_to_v2506_room_trust_and_moderation",
        "shortId": "ex02",
        "stripMode": "ex_bench",
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2508_to_v2510_threads_spaces_media",
        "shortId": "ex03",
        "stripMode": "ex_bench",
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2604_to_v2608_location_linking_gallery",
        "shortId": "ex04",
        "stripMode": "ex_bench",
    },
    {
        "projectId": "element-x-android",
        "taskId": "v2607_to_v2609_status_protection_polls_search",
        "shortId": "ex05",
        "stripMode": "ex_bench",
    },
    # Signal (2)
    {
        "projectId": "signal-android",
        "taskId": "v740_to_v830_rich_media_and_stickers",
        "shortId": "sg01",
        "stripMode": "signal_bench",
    },
    {
        "projectId": "signal-android",
        "taskId": "v826_to_v834_identity_auth_and_media_viewer",
        "shortId": "sg02",
        "stripMode": "signal_bench",
    },
    # Telegram (8)
    {
        "projectId": "telegram-android",
        "taskId": "tg_01_v860_to_v930_topics_cache_autodelete_billing",
        "shortId": "tg01",
        "stripMode": "tg_01",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_02_v930_to_v950_translate_litemode_storage_proxy",
        "shortId": "tg02",
        "stripMode": "tg_02",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_03_v950_to_v976_folders_archive_wallpapers_downloads",
        "shortId": "tg03",
        "stripMode": "tg_03",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_04_v976_to_v1010_boosts_auth_audio_stories",
        "shortId": "tg04",
        "stripMode": "tg_04",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_05_v1010_to_v1061_saved_tags_channel_boosts_preview",
        "shortId": "tg05",
        "stripMode": "tg_05",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_06_v1061_to_v10131_business_suite_and_hashtags",
        "shortId": "tg06",
        "stripMode": "tg_06",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_07_v10131_to_v1100_stars_browser_tabs_stories",
        "shortId": "tg07",
        "stripMode": "tg_07",
    },
    {
        "projectId": "telegram-android",
        "taskId": "tg_08_v1100_to_v1142_gifts_video_quality_bot_perms",
        "shortId": "tg08",
        "stripMode": "tg_08",
    },
    # Wikipedia (3)
    {
        "projectId": "wikipedia-android",
        "taskId": "r50566_to_r50590_discovery_search_challenge",
        "shortId": "wk01",
        "stripMode": "wiki_profile",
    },
    {
        "projectId": "wikipedia-android",
        "taskId": "r50600_to_r50605_reading_lists_account_donations",
        "shortId": "wk02",
        "stripMode": "wiki_profile",
    },
    {
        "projectId": "wikipedia-android",
        "taskId": "r50608_to_r50615_audio_year_review_notifications",
        "shortId": "wk03",
        "stripMode": "wiki_profile",
    },
    # WordPress (2)
    {
        "projectId": "wordpress-android",
        "taskId": "v236_to_v276_domains_and_stats",
        "shortId": "wp01",
        "stripMode": "wp_profile",
    },
    {
        "projectId": "wordpress-android",
        "taskId": "v246_to_v269_site_pages_support",
        "shortId": "wp02",
        "stripMode": "wp_profile",
    },
]


def _strip_telegram_pre_v86(dst: Path) -> None:
    """Reset Telegram Harmony client to the clean pre-v8.6 DialogsActivity baseline."""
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


def _strip_telegram_controllers(dst: Path, mode: str) -> None:
    """Remove target core controllers and their TelegramClientFacade bindings for source-level clean-room bases."""
    spec_map: dict[str, list[tuple[str, str, str]]] = {
        "tg_02": [
            ("TranslateController.ts", "TranslateController", "translate"),
            ("LiteModeController.ts", "LiteModeController", "liteMode"),
        ],
        "tg_03": [
            ("FoldersAndArchiveController.ts", "FoldersAndArchiveController", "foldersAndArchive"),
        ],
        "tg_04": [
            ("ChannelBoostsController.ts", "ChannelBoostsController", "boosts"),
            ("ChannelAppearanceController.ts", "ChannelAppearanceController", "channelAppearance"),
            ("StoryWidgetsController.ts", "StoryWidgetsController", "storyWidgets"),
        ],
        "tg_05": [
            ("SavedMessagesController.ts", "SavedMessagesController", "savedMessages"),
            ("ChannelAppearanceController.ts", "ChannelAppearanceController", "channelAppearance"),
            ("CodeHighlightingEngine.ts", "CodeHighlightingEngine", "codeHighlighter"),
        ],
        "tg_07": [
            ("StarsAndReactionsController.ts", "StarsAndReactionsController", "stars"),
            ("BrowserTabsController.ts", "BrowserTabsController", "browserTabs"),
        ],
        "tg_08": [
            ("GiftsAndVideoController.ts", "GiftsAndVideoController", "giftsAndVideo"),
            ("BotPermissionsController.ts", "BotPermissionsController", "botPermissions"),
            ("PublicStoriesReportController.ts", "PublicStoriesReportController", "publicStoriesReport"),
        ],
    }
    for fname, _cls_name, _field_name in spec_map.get(mode, []):
        ctrl = dst / "entry/src/main/ets/core" / fname
        _strip_core_module_to_stub(ctrl)
    core_dir = dst / "entry/src/main/ets/core"
    if mode == "tg_02":
        _stub_ts_methods(core_dir / "FileLoader.ts", {"shouldSaveToGallery": "return false;", "setGalleryException": "return;", "resetDataUsage": "return false;"})
        _stub_ts_methods(
            core_dir / "ConnectionsManager.ts",
            {"setProxyRotationEnabled": "return;", "rotateProxyIfNeeded": "return 'unmigrated';"},
            extra_replaces=[
                ("proxyRotationEnabled: boolean = true;", "proxyRotationEnabled: boolean = false;"),
                ("this.proxyRotationEnabled = this.storage.getBoolean('net', 'proxy_rotation', true);", "this.proxyRotationEnabled = false;"),
            ],
        )
        _stub_ts_methods(core_dir / "AccountInstance.ts", {"storeAuthToken": "return;", "readAuthToken": "return null;", "logoutUser": "return;"})
    elif mode == "tg_03":
        _stub_ts_methods(core_dir / "FileLoader.ts", {"updateDownload": "return;"})
        _stub_ts_methods(core_dir / "MessagesController.ts", {"resolveUsername": "return null;", "filterFailedTargets": "return [];"})
    elif mode == "tg_04":
        _stub_ts_methods(core_dir / "ConnectionsManager.ts", {"queueUnconfirmedAuth": "return;", "resolveUnconfirmedAuth": "return false;", "pruneExpiredAuth": "return;"}, extra_replaces=[("unconfirmedAuthAlerts: UnconfirmedAuthAlert[] = [];", "unconfirmedAuthAlerts: UnconfirmedAuthAlert[] = [{ hash: 'b1', device: 'b1', location: 'b1', expiresAtMs: 0 }, { hash: 'b2', device: 'b2', location: 'b2', expiresAtMs: 0 }];")])
        _stub_ts_methods(core_dir / "FileLoader.ts", {"decodeAudioFrames": "return false;"}, extra_replaces=[("audioBuffersAllocated: number = 0;", "audioBuffersAllocated: number = -1;")])
    elif mode == "tg_05":
        _stub_ts_methods(core_dir / "ChannelBoostsController.ts", {"boostChannel": "return false;", "boostLevel": "return 0;", "launchGiveaway": "return false;"})
        _stub_ts_methods(core_dir / "MessagesController.ts", {}, extra_replaces=[("privateSeenExactTimeAllowed: boolean = true;", "privateSeenExactTimeAllowed: boolean = false;")])
        tl_p = core_dir / "TLObject.ts"
        if tl_p.is_file():
            _strip_core_module_to_stub(tl_p)
    elif mode == "tg_07":
        _stub_ts_methods(core_dir / "StoryWidgetsController.ts", {"activateStealthMode": "return false;", "tapReactionWidget": "return false;", "attachStoryLink": "return false;", "attachWeatherWidget": "return;"}, extra_replaces=[("storyWeatherTempC: number | null = 22;", "storyWeatherTempC: number | null = null;")])


TASK_TARGET_CORE_FILES: dict[str, list[str]] = {
    "v2502_to_v2506_room_trust_and_moderation": [
        "entry/src/main/ets/core/JoinRoomByAddress.ts",
        "entry/src/main/ets/core/UserVerification.ts",
        "entry/src/main/ets/core/ReportRoom.ts",
        "entry/src/main/ets/core/RoomUpgradeNavigation.ts",
    ],
    "v2508_to_v2510_threads_spaces_media": [
        "entry/src/main/ets/core/MediaUploadQuality.ts",
        "entry/src/main/ets/core/ThreadsStore.ts",
        "entry/src/main/ets/core/SpacesLifecycle.ts",
    ],
    "v2604_to_v2608_location_linking_gallery": [
        "entry/src/main/ets/core/LiveLocationStore.ts",
        "entry/src/main/ets/core/GalleryMessagesStore.ts",
        "entry/src/main/ets/platform/LinkNewDevice.ets",
    ],
    "v2607_to_v2609_status_protection_polls_search": [
        "entry/src/main/ets/core/UserStatusStore.ts",
        "entry/src/main/ets/core/TimelineProtectionRichEvents.ts",
        "entry/src/main/ets/core/MultiSelectPolls.ts",
        "entry/src/main/ets/core/RecentSearchHistory.ts",
    ],
    "v740_to_v830_rich_media_and_stickers": [
        "entry/src/main/ets/core/MediaKeyboard.ts",
        "entry/src/main/ets/core/StickerManagement.ts",
        "entry/src/main/ets/core/MediaEditor.ts",
        "entry/src/main/ets/core/AudioWaveform.ts",
    ],
    "v826_to_v834_identity_auth_and_media_viewer": [
        "entry/src/main/ets/core/NumberlessRegistration.ts",
        "entry/src/main/ets/core/Passkey2faLifecycle.ts",
        "entry/src/main/ets/core/PagedMediaViewer.ts",
    ],
    "r50566_to_r50590_discovery_search_challenge": [
        "entry/src/main/ets/core/ReadingChallenge.ts",
        "entry/src/main/ets/core/HybridSearch.ts",
        "entry/src/main/ets/core/HomeFeed.ts",
        "entry/src/main/ets/core/HomeFeedSettings.ts",
    ],
    "r50600_to_r50605_reading_lists_account_donations": [
        "entry/src/main/ets/core/SavedCollections.ts",
        "entry/src/main/ets/core/SaveArticleSheet.ts",
        "entry/src/main/ets/core/EvergreenAccount.ts",
        "entry/src/main/ets/core/DonationReminderV3.ts",
    ],
    "r50608_to_r50615_audio_year_review_notifications": [
        "entry/src/main/ets/core/HomeReadAloud.ts",
        "entry/src/main/ets/core/YearInReviewContract.ts",
        "entry/src/main/ets/core/NotificationExperiment.ts",
    ],
    "v236_to_v276_domains_and_stats": [
        "entry/src/main/ets/core/NewStatsStore.ts",
        "entry/src/main/ets/core/DomainDirectory.ts",
        "entry/src/main/ets/core/DomainNavigation.ts",
        "entry/src/main/ets/core/DomainPurchase.ts",
        "entry/src/main/ets/core/DomainSearch.ts",
    ],
    "v246_to_v269_site_pages_support": [
        "entry/src/main/ets/core/SitePickerStore.ts",
        "entry/src/main/ets/core/ModernPagesList.ts",
        "entry/src/main/ets/core/UnifiedSupportStore.ts",
    ],
}


def _stub_body_for_return_type(ret_type: str) -> str:
    return " throw new Error('base_stub'); "


def _find_matching_delim(txt: str, open_idx: int, open_ch: str, close_ch: str) -> int:
    depth = 0
    i = open_idx
    n = len(txt)
    while i < n:
        ch = txt[i]
        if ch in ("'", '"', "`"):
            q = ch
            i += 1
            while i < n:
                if txt[i] == "\\":
                    i += 2
                    continue
                if txt[i] == q:
                    break
                i += 1
        elif ch == "/" and i + 1 < n and txt[i + 1] == "/":
            nl = txt.find("\n", i + 2)
            i = n if nl < 0 else nl
        elif ch == "/" and i + 1 < n and txt[i + 1] == "*":
            end = txt.find("*/", i + 2)
            i = n if end < 0 else end + 1
        elif ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def _find_matching_brace(txt: str, open_idx: int) -> int:
    return _find_matching_delim(txt, open_idx, "{", "}")


def _strip_core_module_to_stub(path: Path) -> None:
    """Replace exported function and class method bodies with type-safe pre-feature stubs."""
    if not path.is_file():
        return
    txt = path.read_text(encoding="utf-8")
    # Collect interface/type block spans so we never touch interface method signatures
    skip_spans: list[tuple[int, int]] = []
    for im in re.finditer(r"^[ \t]*(?:export\s+)?interface\s+[A-Za-z_]\w*[^{]*\{", txt, flags=re.MULTILINE):
        end = _find_matching_brace(txt, im.end() - 1)
        if end > im.end() - 1:
            skip_spans.append((im.start(), end + 1))

    hdr_re = re.compile(
        r"^[ \t]*(?:export\s+)?(?:(?:public|private|protected|static|async)\s+)*(?:function\s+)?([A-Za-z_]\w*)\s*(?:<[^>\n]+>)?\s*\(",
        re.MULTILINE,
    )
    skip_names = {"constructor", "if", "for", "while", "switch", "catch", "else", "return", "throw", "try"}
    edits: list[tuple[int, int, str]] = []
    pos = 0
    n = len(txt)
    while True:
        m = hdr_re.search(txt, pos)
        if not m:
            break
        if any(s <= m.start() < e for s, e in skip_spans):
            pos = m.end()
            continue
        name = m.group(1)
        if name in skip_names:
            pos = m.end()
            continue
        close_paren = _find_matching_delim(txt, m.end() - 1, "(", ")")
        if close_paren < 0:
            pos = m.end()
            continue
        # Scan return type after ')' up to body '{' (skipping nested '<...>' and '{...}' in type annotations)
        j = close_paren + 1
        while j < n and txt[j] in " \t\r\n":
            j += 1
        ret_type = ""
        body_open = -1
        if j < n and txt[j] == ":":
            j += 1
            rt_start = j
            ang = 0
            br = 0
            while j < n:
                ch = txt[j]
                if ch == "<":
                    ang += 1
                elif ch == ">" and ang > 0:
                    ang -= 1
                elif ch == "{" and ang == 0 and br == 0:
                    # Check if this '{' starts an object return type (e.g. ': { a: number } {') vs the function body
                    cand_end = _find_matching_brace(txt, j)
                    after = cand_end + 1 if cand_end > j else j + 1
                    while after < n and txt[after] in " \t":
                        after += 1
                    if cand_end > j and after < n and txt[after] in ("{", "|", "&", ";", "\n"):
                        # Peek if another '{' follows on same/next token (meaning this '{' was a type literal)
                        if txt[after] in ("{", "|", "&"):
                            j = cand_end + 1
                            continue
                    ret_type = txt[rt_start:j].strip()
                    body_open = j
                    break
                elif ch == ";" and ang == 0 and br == 0:
                    break
                j += 1
        elif j < n and txt[j] == "{":
            body_open = j

        if body_open < 0:
            pos = close_paren + 1
            continue
        close_idx = _find_matching_brace(txt, body_open)
        if close_idx > body_open:
            edits.append((body_open + 1, close_idx, _stub_body_for_return_type(ret_type)))
            pos = close_idx + 1
        else:
            pos = body_open + 1
    for start, end, body in reversed(edits):
        txt = txt[:start] + body + txt[end:]
    path.write_text(txt, encoding="utf-8")


def _stage_task_base(task: dict[str, str], dst: Path) -> None:
    if dst.exists():
        rmtree_force(dst)
    proj = task["projectId"]
    tid = task["taskId"]
    src = ROOT / "clients" / proj / "harmony"
    shutil.copytree(src, dst, ignore=lambda _d, names: {n for n in names if n in IGNORED_DIRS})
    for om_rel in ("oh_modules", "entry/oh_modules"):
        om_src = src / om_rel
        om_dst = dst / om_rel
        if om_src.is_dir() and not om_dst.exists():
            shutil.copytree(om_src, om_dst, symlinks=True)

    mode = task["stripMode"]
    if mode == "ex_050":
        _strip_element_x_for_task(dst)
    elif mode == "ex_bench":
        p = dst / "entry/src/main/ets/core/ElementBenchProfile.ts"
        p.write_text(re.sub(r":\s*boolean\s*=\s*false;", ": boolean = true;", p.read_text(encoding="utf-8")), encoding="utf-8")
    elif mode == "signal_bench":
        p = dst / "entry/src/main/ets/core/SignalBenchProfile.ts"
        p.write_text(re.sub(r":\s*boolean\s*=\s*false;", ": boolean = true;", p.read_text(encoding="utf-8")), encoding="utf-8")
    elif mode in ("tg_01", "tg_06"):
        _strip_telegram_for_task(dst, mode)
        if mode == "tg_01":
            for fname in ("TopicsController.ts", "CacheByChatsController.ts"):
                _strip_core_module_to_stub(dst / "entry/src/main/ets/core" / fname)
        elif mode == "tg_06":
            for fname in ("BusinessSuiteController.ts", "HashtagAndFactCheckController.ts"):
                _strip_core_module_to_stub(dst / "entry/src/main/ets/core" / fname)
    elif mode in ("tg_02", "tg_03", "tg_04", "tg_05", "tg_07", "tg_08"):
        _strip_telegram_pre_v86(dst)
        _strip_telegram_controllers(dst, mode)
    elif mode == "wp_profile":
        p = dst / "entry/src/main/ets/core/ProductProfile.ts"
        txt = p.read_text(encoding="utf-8")
        for flag in ("MODERN_PAGES_ENABLED", "UNIFIED_SUPPORT_ENABLED", "SITE_PICKER_V2_ENABLED", "NEW_STATS_ENABLED"):
            txt = re.sub(rf"(export const {flag}\s*:\s*boolean\s*=\s*)false;", r"\1true;", txt)
        p.write_text(txt, encoding="utf-8")
    elif mode == "wiki_profile":
        p = dst / "entry/src/main/ets/core/ProductProfile.ts"
        txt = re.sub(
            r"(export const DEFAULT_PRODUCT_PROFILE\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
            r"\1'later_ref';",
            p.read_text(encoding="utf-8"),
        )
        p.write_text(txt, encoding="utf-8")
        pc = dst / "entry/src/main/ets/core/ProductProfileConfig.ts"
        if pc.is_file():
            pct = re.sub(
                r"(export const PRODUCT_PROFILE_ID\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
                r"\1'later_ref';",
                pc.read_text(encoding="utf-8"),
            )
            pc.write_text(pct, encoding="utf-8")

    for rel in TASK_TARGET_CORE_FILES.get(tid, []):
        _strip_core_module_to_stub(dst / rel)

    if tid == "v740_to_v830_rich_media_and_stickers":
        inc_p = dst / "entry/src/main/ets/platform/IncomingMessages.ets"
        if inc_p.is_file():
            inc_txt = inc_p.read_text(encoding="utf-8")
            inc_txt = inc_txt.replace(
                "function readAttachment(data: ContentReader, portableAudio: boolean): SignalAttachmentPointer {",
                "function readAttachment(data: ContentReader, portableAudio: boolean): SignalAttachmentPointer { portableAudio = false;",
            )
            inc_p.write_text(inc_txt, encoding="utf-8")
        out_p = dst / "entry/src/main/ets/platform/OutgoingSessions.ets"
        if out_p.is_file():
            out_txt = out_p.read_text(encoding="utf-8")
            out_txt = re.sub(
                r"(export function messageContent\([^)]*\):\s*Uint8Array\s*\{)",
                r"\1 portableAudio = false;",
                out_txt,
                count=1,
            )
            out_p.write_text(out_txt, encoding="utf-8")

    inputs = dst / "_benchmark_inputs"
    inputs.mkdir(parents=True, exist_ok=True)
    req_src = ROOT / "benchmark_projects/full_client_specs" / proj / tid / "requirement.md"
    (inputs / "requirement.md").write_text(req_src.read_text(encoding="utf-8"), encoding="utf-8")
    prompt = (
        f"Implement `{tid}` end-to-end in this full `{proj}` HarmonyOS ArkTS client.\n\n"
        "1. Read `_benchmark_inputs/requirement.md` carefully for the full product specification.\n"
        "2. Implement all required core logic, local persistence, and authentic ArkUI screens integrated into the app's real navigation "
        "(no Migration Bench panels, no stub shortcuts).\n"
        "3. Preserve backward compatibility with existing exported classes, method signatures, and navigation entrypoints in the repository; "
        "implement the required behavior in place inside existing modules rather than deleting or renaming existing exported symbols.\n"
        "4. Work strictly inside this workspace.\n"
        f"5. Verify compilation with `\"{HVIGOR}\" assembleHap --no-daemon` before finishing.\n"
    )
    (inputs / "prompt.md").write_text(prompt, encoding="utf-8")


def _write_summary(out_path: Path, run_id: str, model: str, effort: str, results: list[dict[str, Any]]) -> dict[str, Any]:
    summary = {
        "schemaVersion": 1,
        "kind": "codex-agent-eval",
        "runId": run_id,
        "model": model,
        "reasoningEffort": effort,
        "tasksCount": len(results),
        "l1PassedCount": sum(1 for r in results if r.get("L1_buildPassed")),
        "l2PassedCount": sum(1 for r in results if r.get("L2_codeIntegrationPassed")),
        "emuSmokePassedCount": sum(
            1 for r in results
            if (r.get("emulatorSmoke") or {}).get("installed")
            and (r.get("emulatorSmoke") or {}).get("launched")
            and (r.get("emulatorSmoke") or {}).get("coldRestartSurvived")
        ),
        "tasks": results,
    }
    out_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return summary


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", default="gpt-6.3-astra")
    parser.add_argument("--effort", default="medium")
    parser.add_argument("--sandbox", default="danger-full-access")
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--resume-from", type=Path, default=None)
    parser.add_argument("--tasks", default="", help="Optional comma-separated shortIds or taskIds to run")
    parser.add_argument("--workers", type=int, default=1, help="Concurrent Codex+hvigor workers (1..3)")
    parser.add_argument("--skip-emu-smoke", action="store_true", help="Skip per-task emulator smoke during generation")
    parser.add_argument("--provider-name", default="", help="Optional custom model_provider name")
    parser.add_argument("--provider-base-url", default="", help="Optional custom model_provider base_url")
    parser.add_argument("--provider-env-key", default="", help="Optional custom model_provider env_key")
    parser.add_argument("--provider-wire-api", default="responses", help="Optional custom model_provider wire_api")
    parser.add_argument("--preflight-only", action="store_true")
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "audits/full_client_tasks_20261217/codex_gpt63_astra_medium_20tasks_agent_result_v1.json",
    )
    args = parser.parse_args()

    model_slug = re.sub(r"[^a-zA-Z0-9_-]+", "_", args.model).strip("_")
    run_id = f"codex_all20_{model_slug}_{args.effort}_{datetime.now():%Y%m%d_%H%M%S}"
    stage_root = Path(r"D:\ltb_eval") / ("a20_pre" if args.preflight_only else f"a20_{datetime.now():%H%M%S}")
    eval_root = ROOT / "eval_runs" / run_id

    results: list[dict[str, Any]] = []
    done_keys: set[tuple[str, str]] = set()
    if args.resume_from and args.resume_from.is_file():
        prev = json.loads(args.resume_from.read_text(encoding="utf-8"))
        for r in prev.get("tasks", []):
            results.append(r)
            done_keys.add((r["projectId"], r["taskId"]))

    pending = [t for t in ALL_TASKS if (t["projectId"], t["taskId"]) not in done_keys]
    if args.tasks.strip():
        wanted = {x.strip() for x in args.tasks.split(",") if x.strip()}
        pending = [t for t in pending if t["shortId"] in wanted or t["taskId"] in wanted]

    if args.preflight_only:
        stage_root.mkdir(parents=True, exist_ok=True)
        try:
            for task in pending:
                cand_dir = stage_root / task["shortId"]
                _stage_task_base(task, cand_dir)
                ok, _hap = _compile_hap(cand_dir, stage_root / f"{task['shortId']}_preflight.log")
                print(f"PREFLIGHT {task['projectId']}/{task['taskId']}: compiled={ok}", flush=True)
                if not ok:
                    return 1
                rmtree_force(cand_dir)
            print(f"PREFLIGHT_ALL_OK: {len(pending)} tasks", flush=True)
            return 0
        finally:
            if stage_root.exists():
                rmtree_force(stage_root)
            ltb_eval = Path(r"D:\ltb_eval")
            if ltb_eval.exists() and not any(ltb_eval.iterdir()):
                ltb_eval.rmdir()

    eval_root.mkdir(parents=True, exist_ok=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    _write_summary(args.output, run_id, args.model, args.effort, results)

    hdc = str(hdc_bin())
    started_emu = False
    workers = max(1, min(3, int(args.workers)))
    task_q: queue.Queue[dict[str, str]] = queue.Queue()
    for t in pending:
        task_q.put(t)
    total_expected = len(done_keys) + len(pending)
    lock = threading.Lock()
    emu_lock = threading.Lock()

    def _run_one(worker_idx: int) -> None:
        nonlocal started_emu
        w_stage = stage_root / f"w{worker_idx}"
        w_stage.mkdir(parents=True, exist_ok=True)
        while True:
            try:
                task = task_q.get_nowait()
            except queue.Empty:
                return
            try:
                tid = task["taskId"]
                proj = task["projectId"]
                cand_dir = w_stage / task["shortId"]
                out_dir = eval_root / proj / tid
                out_dir.mkdir(parents=True, exist_ok=True)

                _stage_task_base(task, cand_dir)
                pre_ok, _ = _compile_hap(cand_dir, out_dir / "preflight_base_build.log")
                if not pre_ok:
                    raise RuntimeError(f"Clean-room base failed preflight build for {proj}/{tid}")
                _git_init_clean_base(cand_dir)

                prompt_txt = (cand_dir / "_benchmark_inputs/prompt.md").read_text(encoding="utf-8")
                codex_cmd = [
                    str(resolve_codex_exe()),
                    "exec",
                    "-m", args.model,
                ]
                if args.effort and args.effort.lower() != "none":
                    codex_cmd.extend(["-c", f'model_reasoning_effort="{args.effort}"'])
                if args.provider_name:
                    codex_cmd.extend([
                        "-c", f'model_provider="{args.provider_name}"',
                        "-c", f'model_providers.{args.provider_name}.name="{args.provider_name}"',
                        "-c", f'model_providers.{args.provider_name}.base_url="{args.provider_base_url}"',
                        "-c", f'model_providers.{args.provider_name}.env_key="{args.provider_env_key}"',
                        "-c", f'model_providers.{args.provider_name}.wire_api="{args.provider_wire_api}"',
                    ])
                codex_cmd.extend([
                    "-s", args.sandbox,
                    "-C", str(cand_dir),
                    "--json",
                    "-o", str(out_dir / "last_message.txt"),
                    "-",
                ])
                t0 = time.monotonic()
                timed_out = False
                try:
                    proc = subprocess.run(
                        codex_cmd,
                        input=prompt_txt,
                        capture_output=True,
                        text=True,
                        encoding="utf-8",
                        errors="replace",
                        timeout=args.timeout,
                    )
                    agent_exit = proc.returncode
                    (out_dir / "codex-events.jsonl").write_text(proc.stdout + "\n" + proc.stderr, encoding="utf-8")
                except subprocess.TimeoutExpired as exc:
                    timed_out = True
                    agent_exit = -1
                    out_text = (exc.stdout.decode("utf-8", errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or ""))
                    err_text = (exc.stderr.decode("utf-8", errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or ""))
                    (out_dir / "codex-events.jsonl").write_text(out_text + "\n" + err_text, encoding="utf-8")
                duration = round(time.monotonic() - t0, 2)

                patch_scopes = [
                    p for p in ("entry/src", "AppScope", "build-profile.json5", "entry/build-profile.json5", "oh-package.json5", "entry/oh-package.json5")
                    if (cand_dir / p).exists()
                ]
                subprocess.run(["git", "add", "-N", *patch_scopes], cwd=cand_dir, capture_output=True)
                patch_proc = subprocess.run(["git", "diff", "--binary", "--", *patch_scopes], cwd=cand_dir, capture_output=True)
                (out_dir / "arkts-agent.patch").write_bytes(patch_proc.stdout)

                changed_files, changed_test_files = _split_changed_files(cand_dir)
                gen_audit = audit_generated_production(cand_dir, changed_files)

                l1_ok, hap_path = _compile_hap(cand_dir, out_dir / "final_build.log")
                hap_sha = hashlib.sha256(hap_path.read_bytes()).hexdigest() if hap_path else None
                l2_ok = bool(changed_files) and bool(gen_audit["passed"])

                if args.skip_emu_smoke:
                    emu_res: dict[str, Any] = {"skipped": True, "reason": "skip-emu-smoke"}
                elif not (l1_ok and hap_path is not None):
                    emu_res = {"skipped": True, "reason": "L1 compile failed"}
                else:
                    with emu_lock:
                        with MockServerHandle("127.0.0.1", 18080):
                            targets = _hdc_targets(hdc)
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
                            emu_res = _verify_hap_on_emulator(hdc, serial, hap_path, _bundle_name(cand_dir), out_dir)

                with lock:
                    results.append({
                        "projectId": proj,
                        "taskId": tid,
                        "model": args.model,
                        "reasoningEffort": args.effort,
                        "agentExit": agent_exit,
                        "timedOut": timed_out,
                        "durationSeconds": duration,
                        "changedProductionFiles": changed_files,
                        "changedCount": len(changed_files),
                        "changedTestFiles": changed_test_files,
                        "changedTestCount": len(changed_test_files),
                        "L1_buildPassed": l1_ok,
                        "hapSha256": hap_sha,
                        "L2_codeIntegrationPassed": l2_ok,
                        "L2_auditIssues": gen_audit["issues"],
                        "emulatorSmoke": emu_res,
                        "artifactsDir": str(out_dir.relative_to(ROOT)).replace("\\", "/"),
                    })
                    _write_summary(args.output, run_id, args.model, args.effort, results)
                    print(
                        f"[w{worker_idx} {len(results)}/{total_expected}] {proj}/{tid}: L1={l1_ok} L2={l2_ok} emu={emu_res.get('coldRestartSurvived')} dur={duration}s",
                        flush=True,
                    )
                if cand_dir.exists():
                    rmtree_force(cand_dir)
            finally:
                task_q.task_done()

    try:
        with ThreadPoolExecutor(max_workers=workers) as pool:
            futs = [pool.submit(_run_one, idx) for idx in range(workers)]
            for fut in futs:
                fut.result()

        summary = _write_summary(args.output, run_id, args.model, args.effort, results)
        print(json.dumps({
            "runId": run_id,
            "tasksCount": summary["tasksCount"],
            "l1PassedCount": summary["l1PassedCount"],
            "l2PassedCount": summary["l2PassedCount"],
            "emuSmokePassedCount": summary["emuSmokePassedCount"],
        }, indent=2))
        return 0
    finally:
        if started_emu:
            subprocess.run([str(EMU_EXE), "-stop", AVD_NAME], capture_output=True, text=True, timeout=60)
        if stage_root.exists():
            rmtree_force(stage_root)
        ltb_eval = Path(r"D:\ltb_eval")
        if ltb_eval.exists() and not any(ltb_eval.iterdir()):
            ltb_eval.rmdir()


if __name__ == "__main__":
    raise SystemExit(main())
