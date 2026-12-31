#!/usr/bin/env python3
"""Physical feature-module & UI-entrypoint stripper for HarmonyOS migrated tasks.

Replaces empty `base_stub` class/method shells with physical file deletion (`unlink()`),
facade/service import pruning, and ArkUI screen/button/route removal across all 16 tasks
of `telegram-android`, `element-x-android`, and `wikipedia-android`.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

MIGRATED_PROJECTS = frozenset({"telegram-android", "element-x-android", "wikipedia-android"})


def _find_matching_brace(txt: str, open_idx: int) -> int:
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
            continue
        elif ch == "/" and i + 1 < n and txt[i + 1] == "*":
            end = txt.find("*/", i + 2)
            i = n if end < 0 else end + 1
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def _unlink_rel(dst: Path, rel: str) -> None:
    p = dst / rel
    if p.is_file():
        p.unlink()


def _remove_imports_from(txt: str, stems: set[str]) -> str:
    for stem in stems:
        txt = re.sub(
            rf"^[ \t]*import\s+(?:\{{[^}}]*\}}|\*\s+as\s+\w+|\w+)\s+from\s+['\"][^'\"]*/{re.escape(stem)}(?:\.(?:ts|ets))?['\"];?[ \t]*\r?\n?",
            "",
            txt,
            flags=re.MULTILINE,
        )
        txt = re.sub(
            rf"^[ \t]*import\s+['\"][^'\"]*/{re.escape(stem)}(?:\.(?:ts|ets))?['\"];?[ \t]*\r?\n?",
            "",
            txt,
            flags=re.MULTILINE,
        )
    return txt


def _remove_brace_block_at(txt: str, start_pattern: str) -> str:
    while True:
        m = re.search(start_pattern, txt, flags=re.MULTILINE)
        if not m:
            break
        open_idx = txt.find("{", m.start())
        if open_idx < 0:
            break
        close_idx = _find_matching_brace(txt, open_idx)
        if close_idx < 0:
            break
        end = close_idx + 1
        while end < len(txt) and txt[end] in " \t":
            end += 1
        if end < len(txt) and txt[end : end + 2] == "\r\n":
            end += 2
        elif end < len(txt) and txt[end] == "\n":
            end += 1
        txt = txt[: m.start()] + txt[end:]
    return txt


def _remove_named_methods(txt: str, names: list[str]) -> str:
    for name in names:
        pat = rf"^[ \t]*(?:@Builder\s+)?(?:export\s+)?(?:(?:public|private|protected|static|async)\s+)*(?:function\s+)?{re.escape(name)}\s*\("
        txt = _remove_brace_block_at(txt, pat)
    return txt


def _remove_else_if_screen(txt: str, screen_name: str) -> str:
    pat = rf"\belse\s+if\s*\(\s*this\.screen\s*===\s*['\"]{re.escape(screen_name)}['\"]\s*\)\s*\{{"
    return _remove_brace_block_at(txt, pat)


def _remove_facade_controllers(dst: Path, entries: list[tuple[str, str, str]]) -> None:
    core_dir = dst / "entry/src/main/ets/core"
    facade_path = core_dir / "TelegramClientFacade.ts"
    txt = facade_path.read_text(encoding="utf-8") if facade_path.is_file() else ""
    for fname, cls_name, field_name in entries:
        p = core_dir / fname
        if p.is_file():
            p.unlink()
        if txt:
            txt = _remove_imports_from(txt, {Path(fname).stem})
            txt = re.sub(
                rf"^[ \t]*readonly\s+{re.escape(field_name)}:\s*{re.escape(cls_name)};[ \t]*\r?\n?",
                "",
                txt,
                flags=re.MULTILINE,
            )
            txt = re.sub(
                rf"^[ \t]*this\.{re.escape(field_name)}\s*=\s*new\s+{re.escape(cls_name)}\([^)]*\);[ \t]*\r?\n?",
                "",
                txt,
                flags=re.MULTILINE,
            )
    if facade_path.is_file():
        facade_path.write_text(txt, encoding="utf-8")


def _strip_telegram_physically(dst: Path, strip_mode: str) -> None:
    from run_codex_agent_eval import _strip_telegram_for_task, _stub_ts_methods
    from run_codex_all20_eval import _strip_telegram_pre_v86

    if strip_mode in ("tg_01", "tg_06"):
        _strip_telegram_for_task(dst, strip_mode)
        if strip_mode == "tg_01":
            _remove_facade_controllers(
                dst,
                [
                    ("TopicsController.ts", "TopicsController", "topics"),
                    ("CacheByChatsController.ts", "CacheByChatsController", "cacheByChats"),
                ],
            )
        else:
            _remove_facade_controllers(
                dst,
                [
                    ("BusinessSuiteController.ts", "BusinessSuiteController", "business"),
                    ("HashtagAndFactCheckController.ts", "HashtagAndFactCheckController", "hashtagAndFactCheck"),
                ],
            )
        return

    _strip_telegram_pre_v86(dst)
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
    _remove_facade_controllers(dst, spec_map.get(strip_mode, []))

    core_dir = dst / "entry/src/main/ets/core"
    if strip_mode == "tg_02":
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
    elif strip_mode == "tg_03":
        _stub_ts_methods(core_dir / "FileLoader.ts", {"updateDownload": "return;"})
        _stub_ts_methods(core_dir / "MessagesController.ts", {"resolveUsername": "return null;", "filterFailedTargets": "return [];"})
    elif strip_mode == "tg_04":
        _stub_ts_methods(
            core_dir / "ConnectionsManager.ts",
            {"queueUnconfirmedAuth": "return;", "resolveUnconfirmedAuth": "return false;", "pruneExpiredAuth": "return;"},
            extra_replaces=[
                (
                    "unconfirmedAuthAlerts: UnconfirmedAuthAlert[] = [];",
                    "unconfirmedAuthAlerts: UnconfirmedAuthAlert[] = [{ hash: 'b1', device: 'b1', location: 'b1', expiresAtMs: 0 }, { hash: 'b2', device: 'b2', location: 'b2', expiresAtMs: 0 }];",
                )
            ],
        )
        _stub_ts_methods(core_dir / "FileLoader.ts", {"decodeAudioFrames": "return false;"}, extra_replaces=[("audioBuffersAllocated: number = 0;", "audioBuffersAllocated: number = -1;")])
    elif strip_mode == "tg_05":
        _stub_ts_methods(core_dir / "ChannelBoostsController.ts", {"boostChannel": "return false;", "boostLevel": "return 0;", "launchGiveaway": "return false;"})
        _stub_ts_methods(core_dir / "MessagesController.ts", {}, extra_replaces=[("privateSeenExactTimeAllowed: boolean = true;", "privateSeenExactTimeAllowed: boolean = false;")])
        tl_p = core_dir / "TLObject.ts"
        if tl_p.is_file():
            tl_txt = tl_p.read_text(encoding="utf-8")
            tl_txt = _remove_brace_block_at(tl_txt, r"^export\s+class\s+TLChatlistInvite\s*\{")
            tl_txt = _remove_brace_block_at(tl_txt, r"^export\s+class\s+TLStoryItem\s*\{")
            tl_p.write_text(tl_txt, encoding="utf-8")
    elif strip_mode == "tg_07":
        _stub_ts_methods(
            core_dir / "StoryWidgetsController.ts",
            {"activateStealthMode": "return false;", "tapReactionWidget": "return false;", "attachStoryLink": "return false;", "attachWeatherWidget": "return;"},
            extra_replaces=[("storyWeatherTempC: number | null = 22;", "storyWeatherTempC: number | null = null;")],
        )


def _strip_element_x_physically(dst: Path, tid: str, strip_mode: str) -> None:
    ets_dir = dst / "entry/src/main/ets"
    if strip_mode == "ex_050":
        idx_p = ets_dir / "pages/Index.ets"
        idx = idx_p.read_text(encoding="utf-8")
        idx = idx.replace("this.pinnedSupported=await this.client.supportsPinnedMessages();", "this.pinnedSupported=false;")
        idx = idx.replace("this.identityResetAvailable=status.identityResetAvailable===true;", "this.identityResetAvailable=false;")
        idx = idx.replace("this.accountDeactivationAvailable=await this.client.canDeactivateAccount();", "this.accountDeactivationAvailable=false;")
        idx = _remove_named_methods(
            idx,
            [
                "startIdentityReset",
                "openIdentityResetApproval",
                "finishIdentityReset",
                "cancelIdentityReset",
                "cancelBrowserIdentityReset",
                "readPinnedEvents",
                "openPinnedMessages",
                "closePinnedMessages",
                "openBannerMessage",
                "setMessagePinned",
                "jumpToPinnedMessage",
                "returnToLiveTimeline",
                "openPinnedForward",
                "submitPinnedForward",
                "submitDeactivation",
                "showPinnedSource",
                "removePinnedMessage",
                "openPinnedActions",
                "selectPinnedForwardTarget",
                "forwardPinnedMessage",
                "pinnedMessagesView",
                "closePinnedActionScreen",
                "pinnedForwardView",
            ],
        )
        idx = idx.replace(
            "const messages=this.focusedTimeline?await this.client.focusedTimeline():await this.client.timeline();",
            "const messages=await this.client.timeline();",
        )
        idx = idx.replace(
            "this.timelineStart=this.focusedTimeline?await this.client.paginateFocused():await this.client.paginate();",
            "this.timelineStart=await this.client.paginate();",
        )
        idx = re.sub(r"await this\.readPinnedEvents\([^)]*\);\s*", "", idx)
        idx = re.sub(r"await this\.client\.closeFocusedTimeline\(\);\s*", "", idx)
        idx = re.sub(r"^[ \t]*if\(this\.pinnedEnabled[^\n]*this\.readPinnedEvents\(\);[ \t]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*if\(this\.screen==='Forward pinned message'[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"if\(this\.screen==='Deactivate account'\)\{this\.closeDeactivation\(\);return true;\}\r?\n?", "", idx)
        idx = re.sub(r"if\(this\.screen==='Pinned messages'\)\{this\.action\(\(\)=>this\.closePinnedMessages\(\)\);return true;\}\r?\n?", "", idx)
        idx = idx.replace(
            "}else if(this.screen==='Pinned messages'){this.pinnedMessagesView()}else if(this.screen==='Forward pinned message'){this.pinnedForwardView()}else{",
            "}else{",
        )
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.screen==='Pinned message source'\)\{")
        idx = re.sub(r"^[ \t]*else if \(this\.screen === 'Welcome'\) \{", "      if (this.screen === 'Welcome') {", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*if\(this\.focusedTimeline\)\{Button\('Latest'\)[^\n]*\}\r?\n?", "", idx, flags=re.MULTILINE)
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.pinnedEnabled&&this\.pinnedEvents\.length>0\)\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.pinnedEnabled&&this\.canPinEvents&&event\.eventId&&event\.message\)\{")
        idx = re.sub(r"^\s*Button\('View all'\)\.id\('pinned-banner'\)[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.identityResetAvailable&&")
        idx = _remove_else_if_screen(idx, "Deactivate account")
        idx = _remove_else_if_screen(idx, "Pinned messages")
        idx = _remove_else_if_screen(idx, "Pinned message source")
        idx = _remove_else_if_screen(idx, "Forward pinned message")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.accountDeactivationAvailable\)\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\(this\.pinnedEnabled\)\{")
        idx_p.write_text(idx, encoding="utf-8")

        mc_p = ets_dir / "platform/MatrixClient.ets"
        mc = mc_p.read_text(encoding="utf-8")
        mc = _remove_named_methods(
            mc,
            [
                "supportsPinnedMessages",
                "openPinnedTimeline",
                "pinnedTimeline",
                "canPinEvents",
                "pinnedRedactionPermissions",
                "pinnedEventSource",
                "redactPinnedEvent",
                "forwardPinnedEvent",
                "setPinned",
                "focusTimelineEvent",
                "focusedTimeline",
                "closeFocusedTimeline",
                "startIdentityReset",
                "finishIdentityReset",
                "cancelIdentityReset",
                "canDeactivateAccount",
                "deactivateAccount",
            ],
        )
        mc_p.write_text(mc, encoding="utf-8")
        return

    # ex02..ex05: enable non-target profile flags, then physically delete target files + UI + services
    prof_p = ets_dir / "core/ElementBenchProfile.ts"
    prof_txt = re.sub(r":\s*boolean\s*=\s*false;", ": boolean = true;", prof_p.read_text(encoding="utf-8"))

    task_specs: dict[str, dict[str, object]] = {
        "v2502_to_v2506_room_trust_and_moderation": {
            "files": [
                "entry/src/main/ets/core/JoinRoomByAddress.ts",
                "entry/src/main/ets/core/UserVerification.ts",
                "entry/src/main/ets/core/ReportRoom.ts",
                "entry/src/main/ets/core/RoomUpgradeNavigation.ts",
            ],
            "flags": [
                ("joinRoomByAddressEnabled", "EX_JOIN_ROOM_BY_ADDRESS_ENABLED"),
                ("userVerificationEnabled", "EX_USER_VERIFICATION_ENABLED"),
                ("reportRoomEnabled", "EX_REPORT_ROOM_ENABLED"),
                ("roomUpgradeNavigationEnabled", "EX_ROOM_UPGRADE_NAVIGATION_ENABLED"),
            ],
            "services": [
                "runExJoinRoomByAddressBench",
                "runExUserVerificationBench",
                "runExReportRoomBench",
                "runExRoomUpgradeNavBench",
            ],
            "ui_blocks": [
                r"^[ \t]*@State verifySummary:[^\n]*\r?\n?",
                r"^[ \t]*@State joinSummary:[^\n]*\r?\n?",
                r"^[ \t]*@State upgradeStatus:[^\n]*\r?\n?",
                r"^[ \t]*@State reportStatus:[^\n]*\r?\n?",
                r"^[ \t]*Text\(this\.verifySummary\)\.id\('ex13-verify-text'\)[^\n]*\r?\n?",
                r"^[ \t]*Button\('Verify'\)\s*\.id\('ex13-verify-btn'\)[\s\S]*?\}\)\r?\n?",
                r"^[ \t]*Button\(this\.reportStatus[\s\S]*?\.id\('ex12-report-btn'\)[\s\S]*?\}\)\r?\n?",
                r"^[ \t]*// Room Upgrade Banner \(ex11\)[\s\S]*?\.backgroundColor\('#F4F6F8'\)\r?\n?",
                r"^[ \t]*Row\(\{ space: 10 \}\) \{\s*\r?\n\s*Column\(\{ space: 2 \}\) \{\s*\r?\n\s*Text\('Join Room by Address'\)[\s\S]*?\.backgroundColor\('#FFFFFF'\)\s*\r?\n\s*\.borderRadius\(10\)\r?\n?",
            ],
        },
        "v2508_to_v2510_threads_spaces_media": {
            "files": [
                "entry/src/main/ets/core/MediaUploadQuality.ts",
                "entry/src/main/ets/core/ThreadsStore.ts",
                "entry/src/main/ets/core/SpacesLifecycle.ts",
            ],
            "flags": [
                ("mediaUploadQualityEnabled", "EX_MEDIA_UPLOAD_QUALITY_ENABLED"),
                ("threadsEnabled", "EX_THREADS_ENABLED"),
                ("spacesLifecycleEnabled", "EX_SPACES_LIFECYCLE_ENABLED"),
            ],
            "services": [
                "runExMediaUploadQualityBench",
                "runExThreadsBench",
                "runExSpacesLifecycleBench",
            ],
            "ui_blocks": [
                r"^[ \t]*@State threadsStatus:[^\n]*\r?\n?",
                r"^[ \t]*@State spaceSummary:[^\n]*\r?\n?",
                r"^[ \t]*@State mediaQualitySummary:[^\n]*\r?\n?",
                r"^[ \t]*Button\(this\.threadsStatus[\s\S]*?\.id\('ex08-threads-btn'\)[\s\S]*?\}\)\r?\n?",
                r"^[ \t]*Button\('Engineering Space'\)\s*\.id\('ex09-spaces-btn'\)[\s\S]*?\}\)\r?\n?",
                r"^[ \t]*Text\(this\.spaceSummary\)\s*\.id\('ex09-spaces-status'\)[\s\S]*?\.fontColor\('#5E6670'\)\r?\n?",
                r"^[ \t]*Row\(\{ space: 10 \}\) \{\s*\r?\n\s*Column\(\{ space: 2 \}\) \{\s*\r?\n\s*Text\('Media Upload Quality'\)[\s\S]*?\.backgroundColor\('#FFFFFF'\)\s*\r?\n\s*\.borderRadius\(10\)\r?\n?",
            ],
        },
        "v2604_to_v2608_location_linking_gallery": {
            "files": [
                "entry/src/main/ets/core/LiveLocationStore.ts",
                "entry/src/main/ets/core/GalleryMessagesStore.ts",
                "entry/src/main/ets/platform/LinkNewDevice.ets",
                "entry/src/main/ets/pages/LinkNewDevicePage.ets",
                "entry/src/main/ets/pages/viewmodel/LinkNewDevicePageViewModel.ets",
            ],
            "flags": [
                ("liveLocationEnabled", "EX_LIVE_LOCATION_ENABLED"),
                ("galleryMessagesEnabled", "EX_GALLERY_MESSAGES_ENABLED"),
                ("linkNewDeviceEnabled", "EX_LINK_NEW_DEVICE_ENABLED"),
            ],
            "services": [
                "runExLiveLocationBench",
                "runExGalleryMessagesBench",
            ],
            "ui_blocks": [
                r"^[ \t]*@State galleryStatus:[^\n]*\r?\n?",
                r"^[ \t]*@State locationStatus:[^\n]*\r?\n?",
                r"^[ \t]*@State linkingSummary:[^\n]*\r?\n?",
                r"^[ \t]*// Gallery Messages Cluster \(ex02\)[\s\S]*?\.alignSelf\(ItemAlign\.Start\)\r?\n?",
                r"^[ \t]*// Live Location Card \(ex04\)[\s\S]*?\.alignSelf\(ItemAlign\.End\)\r?\n?",
                r"^[ \t]*Row\(\{ space: 10 \}\) \{\s*\r?\n\s*Column\(\{ space: 2 \}\) \{\s*\r?\n\s*Text\('Link New Device'\)[\s\S]*?\.backgroundColor\('#FFFFFF'\)\s*\r?\n\s*\.borderRadius\(10\)\r?\n?",
            ],
        },
        "v2607_to_v2609_status_protection_polls_search": {
            "files": [
                "entry/src/main/ets/core/UserStatusStore.ts",
                "entry/src/main/ets/core/TimelineProtectionRichEvents.ts",
                "entry/src/main/ets/core/MultiSelectPolls.ts",
                "entry/src/main/ets/core/RecentSearchHistory.ts",
            ],
            "flags": [
                ("userStatusEnabled", "EX_USER_STATUS_ENABLED"),
                ("timelineProtectionEnabled", "EX_TIMELINE_PROTECTION_ENABLED"),
                ("multiSelectPollsEnabled", "EX_MULTI_SELECT_POLLS_ENABLED"),
                ("recentSearchHistoryEnabled", "EX_RECENT_SEARCH_HISTORY_ENABLED"),
            ],
            "services": [
                "runExUserStatusBench",
                "runExTimelineProtectionBench",
                "runExMultiSelectPollsBench",
                "runExRecentSearchBench",
            ],
            "ui_blocks": [
                r"^[ \t]*@State userStatusSummary:[^\n]*\r?\n?",
                r"^[ \t]*@State searchSummary:[^\n]*\r?\n?",
                r"^[ \t]*@State callStatus:[^\n]*\r?\n?",
                r"^[ \t]*@State pollStatus:[^\n]*\r?\n?",
                r"^[ \t]*Text\(this\.userStatusSummary\)\.id\('ex01-status-text'\)[^\n]*\r?\n?",
                r"^[ \t]*Button\('Focus Status'\)\s*\.id\('ex01-status-btn'\)[\s\S]*?\}\)\r?\n?",
                r"^[ \t]*// Active Call Banner \(ex03\)[\s\S]*?\.backgroundColor\('#E7FAF4'\)\r?\n?",
                r"^[ \t]*// Multi-Select Poll Card \(ex06\)[\s\S]*?\.alignSelf\(ItemAlign\.Start\)\r?\n?",
                r"^[ \t]*Row\(\{ space: 8 \}\) \{\s*\r?\n\s*Text\(this\.searchSummary\)[\s\S]*?\.borderRadius\(10\)\r?\n?",
            ],
        },
    }

    spec = task_specs[tid]
    files = list(spec["files"])  # type: ignore[arg-type]
    stems = {Path(f).stem for f in files}
    for rel in files:
        _unlink_rel(dst, rel)

    for prop_name, const_name in spec["flags"]:  # type: ignore[attr-type]
        prof_txt = re.sub(rf"^[ \t]*{re.escape(prop_name)}:\s*boolean;\r?\n?", "", prof_txt, flags=re.MULTILINE)
        prof_txt = re.sub(rf"^[ \t]*export const {re.escape(const_name)}:\s*boolean\s*=\s*(?:true|false);\r?\n?", "", prof_txt, flags=re.MULTILINE)
        prof_txt = re.sub(rf"^[ \t]*{re.escape(prop_name)}:\s*{re.escape(const_name)},?\r?\n?", "", prof_txt, flags=re.MULTILINE)
    prof_p.write_text(prof_txt, encoding="utf-8")

    svc_p = ets_dir / "core/ElementBenchServices.ts"
    svc_txt = svc_p.read_text(encoding="utf-8")
    svc_txt = _remove_imports_from(svc_txt, stems)
    for _, const_name in spec["flags"]:  # type: ignore[attr-type]
        svc_txt = re.sub(rf"^[ \t]*{re.escape(const_name)},\r?\n?", "", svc_txt, flags=re.MULTILINE)
    svc_txt = _remove_named_methods(svc_txt, list(spec["services"]))  # type: ignore[arg-type]
    svc_p.write_text(svc_txt, encoding="utf-8")

    ws_p = ets_dir / "pages/ElementWorkspaceViews.ets"
    ws_txt = ws_p.read_text(encoding="utf-8")
    ws_txt = _remove_imports_from(ws_txt, stems)
    for fn_name in spec["services"]:  # type: ignore[attr-type]
        ws_txt = re.sub(rf"^[ \t]*{re.escape(fn_name)},\r?\n?", "", ws_txt, flags=re.MULTILINE)
    if tid == "v2604_to_v2608_location_linking_gallery":
        ws_txt = re.sub(r"import\s+\{\s*EX_LINK_NEW_DEVICE_ENABLED\s*\}\s*from\s*'\.\./core/ElementBenchProfile';\r?\n?", "", ws_txt)
        ws_txt = _remove_brace_block_at(ws_txt, r"^class\s+BenchLinkDeviceClient\b[^{]*\{")
        ws_txt = _remove_brace_block_at(ws_txt, r"^async\s+function\s+runExLinkNewDeviceBench\s*\(")
        mc_p = ets_dir / "platform/MatrixClient.ets"
        mc_txt = _remove_imports_from(mc_p.read_text(encoding="utf-8"), {"LinkNewDevice"})
        mc_txt = mc_txt.replace("export class MatrixClient implements LinkDeviceClient {", "export class MatrixClient {")
        mc_txt = _remove_named_methods(
            mc_txt,
            [
                "canLinkNewDevice",
                "startLinkMobile",
                "scanLinkDesktop",
                "linkDeviceState",
                "cancelLinkDevice",
                "sendLinkCheckCode",
                "confirmLinkAuthorization",
                "logoutAfterPinLockout",
            ],
        )
        mc_p.write_text(mc_txt, encoding="utf-8")
        rm_p = dst / "entry/src/main/resources/base/profile/router_map.json"
        if rm_p.is_file():
            rm_data = json.loads(rm_p.read_text(encoding="utf-8"))
            if isinstance(rm_data.get("routerMap"), list):
                rm_data["routerMap"] = [r for r in rm_data["routerMap"] if r.get("name") != "LinkNewDevicePage"]
                rm_p.write_text(json.dumps(rm_data, indent=2) + "\n", encoding="utf-8")
    for pat in spec["ui_blocks"]:  # type: ignore[attr-type]
        ws_txt = re.sub(pat, "", ws_txt, flags=re.MULTILINE)
    ws_p.write_text(ws_txt, encoding="utf-8")


def _strip_wikipedia_physically(dst: Path, tid: str) -> None:
    ets_dir = dst / "entry/src/main/ets"
    # Enable non-target profiles ('later_ref') first so sibling features stay live
    pp_p = ets_dir / "core/ProductProfile.ts"
    pp_txt = re.sub(
        r"(export const DEFAULT_PRODUCT_PROFILE\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
        r"\1'later_ref';",
        pp_p.read_text(encoding="utf-8"),
    )
    pp_p.write_text(pp_txt, encoding="utf-8")
    pc_p = ets_dir / "core/ProductProfileConfig.ts"
    if pc_p.is_file():
        pc_txt = re.sub(
            r"(export const PRODUCT_PROFILE_ID\s*:\s*ProductProfileId\s*=\s*)'[^']+';",
            r"\1'later_ref';",
            pc_p.read_text(encoding="utf-8"),
        )
        pc_p.write_text(pc_txt, encoding="utf-8")

    idx_p = ets_dir / "pages/Index.ets"
    idx = idx_p.read_text(encoding="utf-8")
    rt_p = ets_dir / "app/Runtime.ets"
    rt = rt_p.read_text(encoding="utf-8")

    if tid == "r50608_to_r50615_audio_year_review_notifications":
        for rel in (
            "entry/src/main/ets/core/HomeReadAloud.ts",
            "entry/src/main/ets/core/YearInReviewContract.ts",
            "entry/src/main/ets/core/NotificationExperiment.ts",
        ):
            _unlink_rel(dst, rel)
        idx = _remove_imports_from(idx, {"HomeReadAloud", "NotificationExperiment"})
        for field_pat in (
            r"^[ \t]*@State readAloud[^\n]*\r?\n?",
            r"^[ \t]*@State notifExp[^\n]*\r?\n?",
        ):
            idx = re.sub(field_pat, "", idx, flags=re.MULTILINE)
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(\s*Runtime\.capabilityEnabled\('year_in_review_base'\)\s*\)\s*\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(\s*Runtime\.homeReadAloudEnabled\(\)\s*\)\s*\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(\s*Runtime\.notificationExperimentEnabled\(\)\s*\)\s*\{")
        for scr in ("Year in review", "HomeReadAloud", "NotificationExp"):
            idx = _remove_else_if_screen(idx, scr)
        idx_p.write_text(idx, encoding="utf-8")
        return

    if tid == "r50600_to_r50605_reading_lists_account_donations":
        for rel in (
            "entry/src/main/ets/core/SavedCollections.ts",
            "entry/src/main/ets/core/SaveArticleSheet.ts",
            "entry/src/main/ets/core/EvergreenAccount.ts",
            "entry/src/main/ets/core/DonationReminderV3.ts",
        ):
            _unlink_rel(dst, rel)

        rt = _remove_imports_from(rt, {"SaveArticleSheet"})
        rt = re.sub(r"^[ \t]*private static saveSheet[^\n]*\r?\n?", "", rt, flags=re.MULTILINE)
        rt = _remove_named_methods(
            rt,
            [
                "openSaveArticleSheet",
                "updateSaveSheetOffline",
                "saveArticleSheetState",
                "saveArticleToggleSaved",
                "saveArticleConfirmUnsave",
                "saveArticleRequestNewCollection",
                "saveArticleCreateCollection",
                "saveArticleToggleCollection",
                "closeSaveArticleSheet",
            ],
        )
        rt = rt.replace("return donationReminderV3UiEnabled();", "return false;")
        rt = rt.replace("return evergreenAccountUiEnabled();", "return false;")
        rt_p.write_text(rt, encoding="utf-8")

        idx = _remove_imports_from(idx, {"DonationReminderV3", "EvergreenAccount", "SaveArticleSheet", "SavedCollections"})
        for pat in (
            r"^[ \t]*@State evergreen[^\n]*\r?\n?",
            r"^[ \t]*@State saveSheet[^\n]*\r?\n?",
            r"^[ \t]*@State savedContent[^\n]*\r?\n?",
            r"^[ \t]*@State savedRefreshing[^\n]*\r?\n?",
            r"^[ \t]*private savedCollections[^\n]*\r?\n?",
        ):
            idx = re.sub(pat, "", idx, flags=re.MULTILINE)
        idx = idx.replace("MAX_READING_LISTS_LIMIT", "100")
        idx = re.sub(r"^[ \t]*if\s*\(this\.screen\s*===\s*'Save article sheet'\)\s*\{[^}]*\}\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^\s*if\s*\(!this\.savedCollections\)[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*this\.savedContentSort\s*=[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^\s*const savedContent\s*=[^\n]*\r?\n\s*this\.savedContentTab[^\n]*\r?\n\s*this\.savedContentPages[^\n]*\r?\n", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^\s*if\s*\(this\.screen\s*===\s*'Save article sheet'\)[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(this\.screen\s*===\s*'Saved'\s*&&\s*Runtime\.capabilityEnabled\('save_article_sheet'\)")
        idx = _remove_named_methods(idx, ["refreshSavedCollections", "savedMembershipLabel", "applySaveSheetState", "openSaveArticleSheet"])
        idx = re.sub(
            r"if\s*\(Runtime\.capabilityEnabled\('save_article_sheet'\)\)\s*\{\s*Button\('Save'\)\.id\('save-article-sheet'\)[^\n]*\r?\n\s*\}\s*else\s*\{\s*(Button\('Save'\)\.id\('save-article'\)[^\n]*)\r?\n\s*\}",
            r"\1",
            idx,
        )
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.capabilityEnabled\('save_article_sheet'\)\)\s*\{")
        # Replace listPage() cleanly with pre-50600 UI and remove savedCollectionsPage()
        idx = _remove_brace_block_at(idx, r"^[ \t]*@Builder\s*\r?\n[ \t]*listPage\s*\(\s*\)\s*\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*@Builder\s*\r?\n[ \t]*savedCollectionsPage\s*\(\s*\)\s*\{")
        classic_list_page = (
            "  @Builder\n"
            "  listPage() {\n"
            "    this.readingSearchInput()\n"
            "    Button('Sync reading lists').id('reading-sync').onClick(() => this.navigate('Reading list sync'))\n"
            "    Row() {\n"
            "      Button('Import lists').id('import-lists').onClick(()=>this.action(async()=>{if(await Runtime.importLists())this.notice='Reading lists imported';}))\n"
            "      Button('Export lists').id('export-lists').onClick(()=>this.action(async()=>{if(await Runtime.exportLists(this.lists.map((list:ReadingList)=>list.id)))this.notice='Reading lists exported';}))\n"
            "    }\n"
            "    Row() {\n"
            "      Select([{ value: 'Name A–Z' }, { value: 'Name Z–A' }, { value: 'Recently modified' }, { value: 'Oldest modified' }]).id('list-sort').selected(this.listSort).value(['Name A–Z','Name Z–A','Recently modified','Oldest modified'][this.listSort]).onSelect((index: number) => this.action(async()=>Runtime.library.readingSort(index,false)))\n"
            "      Button('New list').id('new-list').onClick(() => { this.listName = ''; this.listDescription = ''; this.screen = 'New list'; })\n"
            "    }\n"
            "    this.readingSearchResults()\n"
            "  }\n"
        )
        idx = idx.replace("  @Builder\r\n  readingSearchInput()", classic_list_page + "  @Builder\r\n  readingSearchInput()")
        idx = idx.replace("  @Builder\n  readingSearchInput()", classic_list_page + "  @Builder\n  readingSearchInput()")
        idx = idx.replace("await this.openSaveArticleSheet(page);", "this.saveTarget=page;this.saveReturn=this.screen;this.screen='Save to list';")
        idx = idx.replace("await this.openSaveArticleSheet();", "this.screen='Save to list';")
        idx = _remove_else_if_screen(idx, "Save article sheet")
        idx = _remove_else_if_screen(idx, "EvergreenAccount")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.evergreenAccountEnabled\(\)\)\s*\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.donationReminderV3Enabled\(\)\)\s*\{")
        idx = idx.replace(
            "Runtime.donationReminderV3Enabled() ? V3_FREQUENCY_PRESETS : DONATION_REMINDER_READ_FREQUENCY_OPTIONS",
            "DONATION_REMINDER_READ_FREQUENCY_OPTIONS",
        )
        idx_p.write_text(idx, encoding="utf-8")
        return

    if tid == "r50566_to_r50590_discovery_search_challenge":
        for rel in (
            "entry/src/main/ets/core/ReadingChallenge.ts",
            "entry/src/main/ets/core/HybridSearch.ts",
            "entry/src/main/ets/core/HomeFeed.ts",
            "entry/src/main/ets/core/HomeFeedSettings.ts",
            "entry/src/main/ets/core/FeedModuleUi.ts",
            "entry/src/main/ets/entryability/ReadingChallengeWidget.ets",
            "entry/src/main/resources/base/profile/reading_challenge_form_config.json",
        ):
            _unlink_rel(dst, rel)

        mod_p = dst / "entry/src/main/module.json5"
        if mod_p.is_file():
            mod_data = json.loads(mod_p.read_text(encoding="utf-8"))
            exts = mod_data.get("module", {}).get("extensionAbilities", [])
            mod_data["module"]["extensionAbilities"] = [e for e in exts if e.get("name") != "ReadingChallengeWidget"]
            mod_p.write_text(json.dumps(mod_data, indent=2) + "\n", encoding="utf-8")

        rt = _remove_imports_from(rt, {"HybridSearch", "ReadingChallenge", "HomeFeedSettings", "HomeFeed"})
        rt = re.sub(r"if\s*\(challenge\)\s*assertCapability\('reading_challenge'\);\r?\n?", "", rt)
        rt = rt.replace("const abilityName = challenge ? 'ReadingChallengeWidget' : (featured ? 'FeaturedWidget' : 'SearchWidget');", "const abilityName = featured ? 'FeaturedWidget' : 'SearchWidget';")
        rt = rt.replace("const formName = challenge ? 'WikipediaReadingChallenge' : (featured ? 'WikipediaFeatured' : 'WikipediaSearch');", "const formName = featured ? 'WikipediaFeatured' : 'WikipediaSearch';")
        rt = re.sub(r"^[ \t]*Runtime\.hybrid(?:Assignment|Preference)[^\n]*\r?\n?", "", rt, flags=re.MULTILINE)
        rt = re.sub(r"^[ \t]*if\(capabilityEnabled\('hybrid_search'\)[^\n]*\r?\n?", "", rt, flags=re.MULTILINE)
        rt = re.sub(r"^[ \t]*Runtime\.hybrid=null;\r?\n?", "", rt, flags=re.MULTILINE)
        rt = rt.replace("const remoteConfiguration=Runtime.remoteConfiguration!,hybridAssignment=Runtime.hybridAssignment!,remoteApi=Runtime.api,remoteLanguage=Runtime.library.snapshot().settings.language;", "const remoteConfiguration=Runtime.remoteConfiguration!,remoteApi=Runtime.api,remoteLanguage=Runtime.library.snapshot().settings.language;")
        rt = re.sub(r"^[ \t]*Runtime\.hybrid\?\.updateFeature[^\n]*\r?\n?", "", rt, flags=re.MULTILINE)
        rt = re.sub(r"^[ \t]*try\s*\{\s*await Runtime\.challengeOpenArticle\(\);\s*\}[^\n]*\r?\n?", "", rt, flags=re.MULTILINE)
        rt = _remove_brace_block_at(rt, r"^[ \t]*private static challengeEffects:\s*ChallengeEffects\s*=\s*\{")
        rt = _remove_named_methods(
            rt,
            [
                "hybridPreferenceEnabled",
                "closeHybridSearch",
                "hybridLanguages",
                "hybridFeatureAvailable",
                "hybridController",
                "hybridSubmit",
                "hybridRetry",
                "hybridOptOut",
                "hybridOptIn",
                "hybridRate",
                "hybridState",
                "hybridMode",
                "hybridSections",
                "hybridSettings",
                "hybridIsEligible",
                "challengeWidgetHost",
                "challengeStore",
                "challengeRefresh",
                "challengeEnroll",
                "challengeOpenArticle",
                "challengeState",
                "challengeLabel",
                "challengeWidgetKind",
                "challengeFormBinding",
                "challengeHostSnapshot",
                "challengeWidgetInstalled",
                "challengeShouldShowOnboarding",
                "challengeShouldShowInstallPrompt",
                "challengeMarkOnboardingShown",
                "challengeMarkInstallPromptShown",
                "challengeRegisterForm",
                "pushChallengeWidgetUpdate",
                "homeFeedStore",
                "homeFeedRefresh",
                "homeFeedPreferences",
                "homeFeedSetPreference",
                "homeFeedConfiguration",
                "homeFeedTab",
                "homeFeedToggleModule",
                "homeFeedResetModules",
                "homeFeedSurfaceStore",
                "homeFeedView",
                "homeFeedSelectTab",
                "homeFeedSetCommunityFromExplore",
                "aggregatedFeedCoordinator",
                "aggregatedFeedPayloads",
                "homeFeedLoadAggregatedAges",
                "homeFeedRebuildForYou",
                "homeFeedHideCommunityCard",
                "homeFeedHideForYouCard",
                "communityCardItems",
            ],
        )
        rt = re.sub(r"^[ \t]*private static (?:hybrid|challenge|homeFeed|aggregatedFeed)\w*:[^;=\n]+=\s*[^;{\n]+;\r?\n?", "", rt, flags=re.MULTILINE)
        rt_p.write_text(rt, encoding="utf-8")

        idx = _remove_imports_from(idx, {"HomeFeedSettings", "HomeFeed", "FeedModuleUi", "ReadingChallenge"})
        for pat in (
            r"^[ \t]*@State hybrid[^\n]*\r?\n?",
            r"^[ \t]*@State challenge[^\n]*\r?\n?",
            r"^[ \t]*@State homeFeed[^\n]*\r?\n?",
            r"^[ \t]*@State homeCommunity[^\n]*\r?\n?",
            r"^[ \t]*@State homeForYou[^\n]*\r?\n?",
            r"^[ \t]*@State homeDaySections[^\n]*\r?\n?",
            r"^[ \t]*@State homeMultiAgeCount[^\n]*\r?\n?",
            r"^[ \t]*@State homeInterestHidden[^\n]*\r?\n?",
            r"^[ \t]*private homeForYouPager[^\n]*\r?\n?",
        ):
            idx = re.sub(pat, "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*if\s*\(this\.screen\s*===\s*'Home feed[^']*'[^)]*\)\s*\{[^}]*\}\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*if\s*\(this\.screen\s*===\s*'Reading challenge'\)\s*\{[^}]*\}\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*this\.hybridEnabled=Runtime\.hybridPreferenceEnabled\(\);\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*this\.applyChallengeState\(\);\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*this\.applyHomeFeedState\(\);\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*await this\.refreshHomeSurface\(\);\r?\n?", "", idx, flags=re.MULTILINE)
        idx = _remove_named_methods(
            idx,
            [
                "clearHybrid",
                "applyChallengeState",
                "refreshChallenge",
                "applyForYouPager",
                "applyHomeFeedState",
                "refreshHomeFeed",
                "refreshHomeSurface",
                "loadHomeMultiAge",
                "toggleHomeModule",
                "applyHybridState",
            ],
        )
        # Remove hybrid branches in search() & searchPage()
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(!more\s*&&\s*this\.hybridRequested")
        idx = re.sub(r"[ \t]*else\s*\{\s*this\.clearHybrid\(\);\s*\}\r?\n?", "", idx)
        idx = idx.replace("this.clearHybrid();", "")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.capabilityEnabled\('hybrid_search'\)\s*&&\s*Runtime\.hybridFeatureAvailable")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(this\.hybridEnabled\s*&&\s*!this\.hybridRequested")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(this\.hybridRequested\)\s*\{")
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.capabilityEnabled\('hybrid_search'\)\s*&&\s*this\.hybridMode==='hybrid'\)\s*\{")
        idx = re.sub(r"[ \t]*else\s*\{\s*\r?\n(\s*Text\(this\.results\.length \+ ' results'\))", r"\n\1", idx)
        idx = re.sub(r"^[ \t]*if \(this\.next !== null\) \{ Button\('More results'\)\.onClick\(\(\) => this\.search\(true\)\) \}\r?\n\s*\}", "      if (this.next !== null) { Button('More results').onClick(() => this.search(true)) }", idx, flags=re.MULTILINE)
        idx = _remove_brace_block_at(idx, r"^[ \t]*if\s*\(Runtime\.capabilityEnabled\('reading_challenge'\)\)\s*\{")
        idx = re.sub(r"^[ \t]*Button\('Home feed settings \(r/50590\)'\)[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        idx = re.sub(r"^[ \t]*Button\('Home \(r/50590 feed\)'\)[^\n]*\r?\n?", "", idx, flags=re.MULTILINE)
        for scr in ("Reading challenge", "Home", "Home feed settings", "Home feed community", "Home feed for you", "Home feed configuration"):
            idx = _remove_else_if_screen(idx, scr)
        idx_p.write_text(idx, encoding="utf-8")


def strip_migrated_task_physically(proj: str, tid: str, strip_mode: str, dst: Path) -> None:
    """Physically delete target feature modules and UI entrypoints for migrated tasks."""
    if proj == "telegram-android":
        _strip_telegram_physically(dst, strip_mode)
    elif proj == "element-x-android":
        _strip_element_x_physically(dst, tid, strip_mode)
    elif proj == "wikipedia-android":
        _strip_wikipedia_physically(dst, tid)
    else:
        raise ValueError(f"Not a full-scale migrated project: {proj}")
