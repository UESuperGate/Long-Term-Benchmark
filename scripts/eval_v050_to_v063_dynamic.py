#!/usr/bin/env python3
"""Strict dynamic 44-case behavioral evaluator for element-x-android / v050_to_v063_long_horizon (HarmonyOS)."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import eval_full_client_canonical as canon  # noqa: E402

ROOT = SCRIPT_DIR.parent
SPEC_PATH = ROOT / "benchmark_projects/full_client_specs/element-x-android/v050_to_v063_long_horizon/state_spec.json"
DEFAULT_TS = Path(r"C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript")

NODE_RUNNER = r"""
const fs = require("node:fs");
const ts = require(process.argv[2]);
const mcPath = process.argv[3];
const idxPath = process.argv[4];
const mcSrc = fs.readFileSync(mcPath, "utf8");
const idxSrc = fs.readFileSync(idxPath, "utf8");

// --- Stateful virtual filesystem & OS/ArkUI shims ---
const vfs = new Map();
let nativeImpl = async () => true;
const abilityStarts = [];
const alertDialogs = [];
const actionSheets = [];
const appStorage = new Map([["matrixForeground", true]]);
let scrollToIndexCalls = [];
let scrollEdgeCalls = [];

const fsImpl = {
  OpenMode: { CREATE: 1, READ_WRITE: 2, TRUNC: 4 },
  accessSync: (p) => vfs.has(p),
  readTextSync: (p) => {
    if (!vfs.has(p)) throw new Error("ENOENT: " + p);
    return vfs.get(p);
  },
  openSync: (p, _m) => ({ fd: p }),
  writeSync: (fd, data) => { vfs.set(fd, String(data)); },
  fsyncSync: (_fd) => {},
  closeSync: (_fd) => {},
  renameSync: (src, dst) => {
    const val = vfs.get(src) || "";
    vfs.delete(src);
    vfs.set(dst, val);
  },
  unlinkSync: (p) => { vfs.delete(p); },
};

const reqShim = (id) => {
  if (id === "libmatrixclient.so") {
    return { default: { invoke: (...args) => nativeImpl(...args) } };
  }
  if (id === "@ohos.file.fs" || id === "@kit.CoreFileKit") {
    return { default: fsImpl, fileIo: fsImpl };
  }
  return {
    default: {
      TextEncoder: class { encodeInto(v) { return new TextEncoder().encode(v); } },
      Base64Helper: class { decodeSync() { return new Uint8Array(); } encodeToStringSync() { return ""; } },
      URL: URL,
    },
    URL: URL,
    KeyboardAvoidMode: { RESIZE: 1 },
  };
};

// Strip module imports from MatrixClient and compile
const mcJs = ts.transpileModule(mcSrc, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
}).outputText;
const mcMod = { exports: {} };
new Function("exports", "module", "require", mcJs)(mcMod.exports, mcMod, reqShim);

// Extract Index.ets top-level helpers + struct Index body before build()
const structMarker = "struct Index {";
const structPos = idxSrc.indexOf(structMarker);
if (structPos < 0) throw new Error("struct Index not found");
const buildPos = idxSrc.indexOf("  build() {", structPos);
if (buildPos < 0) throw new Error("build() not found in Index");

const beforeRaw = idxSrc.slice(0, structPos);
const trPos = beforeRaw.indexOf("struct TimelineRow");
const beforeStruct = (trPos >= 0 ? beforeRaw.slice(0, trPos) : beforeRaw)
  .replace(/import\s+[\s\S]*?from\s+['"][^'"]+['"];?/g, "")
  .replace(/@Entry|@Component|@Builder|@Observed/g, "");

// Extract only state fields and non-@Builder methods before build()
let body = idxSrc.slice(structPos + structMarker.length, buildPos);
// Remove @Builder methods cleanly by brace counting
function stripBuilders(src) {
  let out = "";
  let i = 0;
  while (i < src.length) {
    const bIdx = src.indexOf("@Builder", i);
    if (bIdx < 0) { out += src.slice(i); break; }
    out += src.slice(i, bIdx);
    const braceStart = src.indexOf("{", bIdx);
    if (braceStart < 0) break;
    let depth = 1;
    let j = braceStart + 1;
    while (j < src.length && depth > 0) {
      if (src[j] === "{") depth++;
      else if (src[j] === "}") depth--;
      j++;
    }
    i = j;
  }
  return out;
}
body = stripBuilders(body)
  .replace(/@State\s+/g, "")
  .replace(/@Prop\s+/g, "")
  .replace(/\bprivate\s+/g, "")
  .replace(/:\s*Scroller\s*=\s*new\s+Scroller\(\)/g, ": any = { scrollToIndex: (...a: any[]) => scrollToIndexCalls.push(a), scrollEdge: (...a: any[]) => scrollEdgeCalls.push(a) }")
  .replace(/:\s*TextAreaController\s*=\s*new\s+TextAreaController\(\)/g, ": any = { stopEditing: () => {} }")
  .replace(/:\s*Element[A-Za-z0-9_]+\b/g, ": any")
  .replace(/:\s*Matrix[A-Za-z0-9_]+\b/g, ": any")
  .replace(/:\s*TimelineMessage\b/g, ": any")
  .replace(/:\s*SheetInfo\b/g, ": any");

const fullHarnessTs = `
${beforeStruct
  .replace(/:\s*Element[A-Za-z0-9_]+\b/g, ": any")
  .replace(/:\s*Matrix[A-Za-z0-9_]+\b/g, ": any")
  .replace(/:\s*TimelineMessage\b/g, ": any")
  .replace(/\bprivate\s+/g, "")}

const defaultElementAppConfig = () => ({ versionName: "dev", pushDistributorKind: "none" });
class ElementFeatureFlags { isEnabled() { return false; } }
const defaultElementPreferences = () => ({ richTextEditorEnabled: false, sendReadReceipts: true, showDeveloperMode: false, shareAnalytics: false, pushNotificationsEnabled: false });
const isLoopbackBrowserAddress = (u: string) => u.startsWith("http://127.0.0.1") || u.startsWith("http://localhost");
const validateCreateRoomInput = () => null;
const validatePollDraft = () => null;
const runNotificationTroubleshooter = () => ({ passed: true });
const formatRelativeTimestamp = () => "now";
const planCacheClean = () => ({ freedBytes: 0 });
const runExUserStatusBench = () => ({});
const runExGalleryMessagesBench = () => ({});
const runExTimelineProtectionBench = () => ({});
const runExLiveLocationBench = () => ({});
const runExMultiSelectPollsBench = () => ({});
const runExRecentSearchBench = () => ({});
const runExThreadsBench = () => ({});
const runExSpacesLifecycleBench = () => ({});
const runExMediaUploadQualityBench = () => ({});
const runExRoomUpgradeNavBench = () => ({});
const runExReportRoomBench = () => ({});
const runExUserVerificationBench = () => ({});
const runExJoinRoomByAddressBench = () => ({});

export class IndexHarness {
  ${body}
  getUIContext() { return { setKeyboardAvoidMode: () => {} }; }
}
`;

let hMod = { exports: {} };
try {
  const hJs = ts.transpileModule(fullHarnessTs, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  new Function(
    "exports", "module", "require", "fs", "AppStorage", "getContext",
    "AlertDialog", "ActionSheet", "Edge", "ScrollAlign", "url",
    "scrollToIndexCalls", "scrollEdgeCalls", "MatrixClient",
    hJs
  )(
    hMod.exports, hMod, reqShim, fsImpl,
    { get: (k) => appStorage.get(k) },
    () => ({ filesDir: "/app", startAbility: async (want) => { abilityStarts.push(want); } }),
    { show: (cfg) => { alertDialogs.push(cfg); } },
    { show: (cfg) => { actionSheets.push(cfg); } },
    { Bottom: 1 },
    { CENTER: 1 },
    { URL: URL },
    scrollToIndexCalls,
    scrollEdgeCalls,
    mcMod.exports.MatrixClient
  );
} catch (err) {
  console.log(JSON.stringify({ harnessLoadError: String(err && err.stack || err) }));
  process.exit(0);
}

function makeClient() {
  return new mcMod.exports.MatrixClient("/app", "@alice:example.org", 1, "0000");
}

function newApp() {
  const app = new hMod.exports.IndexHarness();
  app.client = makeClient();
  app.room = { id: "!roomA:example.org", name: "Room A", membership: 2, encrypted: true };
  app.rooms = [
    { id: "!roomA:example.org", name: "Room A", membership: 2, encrypted: true },
    { id: "!roomB:example.org", name: "Room B", membership: 2, encrypted: true },
    { id: "!roomC:example.org", name: "Room C", membership: 2, encrypted: false },
  ];
  app.account = "@alice:example.org";
  return app;
}

(async () => {
  const obs = {};
  const call = async (fn) => { try { return await fn(); } catch (_) { return "__ERR__"; } };
  const hasFn = (app, name) => typeof app[name] === "function";

  // --- Shared backend mock state ---
  let state = {};
  const resetBackend = () => {
    state = {
      verificationState: "UNVERIFIED",
      identityResetAvailable: true,
      resetMode: "password",
      resetHandleStarted: false,
      finishThrows: null,
      cancelResult: true,
      canPin: true,
      pinnedItems: [{ id: "$p1", eventId: "$p1", sender: "@alice:example.org", timestamp: 1, own: true, message: true, msgtype: "text", body: "Pinned 1" }],
      liveTimeline: [{ id: "$m1", eventId: "$m1", sender: "@alice:example.org", timestamp: 2, own: true, message: true, msgtype: "text", body: "Live 1" }],
      focusedItems: [{ id: "$old1", eventId: "$old1", sender: "@alice:example.org", timestamp: 0, own: true, message: true, msgtype: "text", body: "Old Pin" }],
      pinnedFails: false,
      unpinReturns: true,
      canDeactivate: true,
      deactivateFails: false,
      deactivateCleaned: true,
      deactivateCalls: 0,
      forwardFailTargets: new Set(),
      forwardCalls: [],
      readReceipts: [],
      pinnedTimelineGate: null,
      openPinnedCalls: 0,
      focusedEventRequested: null,
      closedFocused: false,
    };
  };

  nativeImpl = async (op, _h, a1, a2) => {
    if (op === "encryptionStatus") {
      return JSON.stringify({
        recoveryState: "ENABLED",
        verificationState: state.verificationState,
        backupState: "ENABLED",
        ed25519Key: "ed",
        curve25519Key: "cv",
        isLastDevice: false,
        identityResetAvailable: state.identityResetAvailable,
      });
    }
    if (op === "verificationStatus") return JSON.stringify({ state: null });
    if (op === "deviceId") return "DEV1";
    if (op === "userId") return "@alice:example.org";
    if (op === "displayName") return "Alice";
    if (op === "notificationRules") return JSON.stringify({ defaultEncryptedMode: "all", roomMentionEnabled: true, inviteForMeEnabled: true, callEnabled: true });
    if (op === "slidingSyncPreference") return "native";
    if (op === "startSync") return null;
    if (op === "rooms") return JSON.stringify(newApp().rooms);
    if (op === "openTimeline") return null;
    if (op === "closeTimeline") return null;
    if (op === "timeline") return JSON.stringify(state.liveTimeline);
    if (op === "focusedTimeline") return JSON.stringify(state.focusedItems);
    if (op === "focusTimelineEvent") { state.focusedEventRequested = a1; return null; }
    if (op === "closeFocusedTimeline") { state.closedFocused = true; return null; }
    if (op === "timelineReadReceipt") { state.readReceipts.push([a1, a2]); return null; }
    if (op === "roomReadState") return JSON.stringify({ markedUnread: false });
    if (op === "supportsPinnedMessages") return true;
    if (op === "openPinnedTimeline") {
      state.openPinnedCalls++;
      if (state.pinnedTimelineGate) await state.pinnedTimelineGate();
      return null;
    }
    if (op === "closePinnedTimeline") return null;
    if (op === "pinnedTimeline") {
      if (state.pinnedFails) throw new Error("pinned load failed");
      return JSON.stringify(state.pinnedItems);
    }
    if (op === "canPinEvents") return state.canPin;
    if (op === "pinnedRedactionPermissions") return JSON.stringify({ own: true, other: false });
    if (op === "pinEvent") {
      state.pinnedItems.push({ id: a1, eventId: a1, sender: "@alice:example.org", timestamp: 3, own: true, message: true, msgtype: "text", body: "Pinned " + a1 });
      return true;
    }
    if (op === "unpinEvent") {
      if (!state.unpinReturns) return false;
      state.pinnedItems = state.pinnedItems.filter(x => x.eventId !== a1);
      return true;
    }
    if (op === "redactPinnedEvent") {
      state.pinnedItems = state.pinnedItems.filter(x => x.eventId !== a1);
      return true;
    }
    if (op === "forwardPinnedEvent") {
      state.forwardCalls.push(a2);
      if (state.forwardFailTargets.has(a2)) throw new Error("forward failed for " + a2);
      return null;
    }
    if (op === "startIdentityReset") {
      state.resetHandleStarted = true;
      return JSON.stringify({ mode: state.resetMode, url: state.resetMode === "browser" ? "https://auth.example.org/reset" : "" });
    }
    if (op === "finishIdentityReset") {
      if (state.finishThrows) throw new Error(state.finishThrows);
      state.verificationState = "VERIFIED";
      return null;
    }
    if (op === "cancelIdentityReset") {
      state.resetHandleStarted = false;
      return state.cancelResult;
    }
    if (op === "canDeactivateAccount") return state.canDeactivate;
    if (op === "deactivateAccount") {
      state.deactivateCalls++;
      if (state.deactivateFails) throw new Error("bad password");
      return state.deactivateCleaned;
    }
    return true;
  };

  // =========================================================================
  // 1. IDENTITY RESET (10 cases)
  // =========================================================================
  resetBackend();
  const buildIr = idxSrc.includes("identity-reset-open") && idxSrc.includes("Reset encryption identity?");
  obs.host_ir_state_001_continue_requests_confirmation = buildIr && hasFn(newApp(), "startIdentityReset");
  obs.host_ir_state_002_dismiss_confirmation = buildIr && hasFn(newApp(), "clearIdentityReset");

  const appIr = newApp();
  await call(() => appIr.openSecurity());
  if (hasFn(appIr, "startIdentityReset")) {
    await call(() => appIr.startIdentityReset());
    obs.host_ir_state_003_confirm_starts_handle = state.resetHandleStarted === true;
    obs.host_ir_state_004_password_handle_routes = appIr.identityResetMode === "password";
  }
  const appIrOidc = newApp();
  state.resetMode = "browser";
  state.verificationState = "UNVERIFIED";
  await call(() => appIrOidc.openSecurity());
  if (hasFn(appIrOidc, "startIdentityReset") && hasFn(appIrOidc, "openIdentityResetApproval")) {
    await call(() => appIrOidc.startIdentityReset());
    const routedBrowser = appIrOidc.identityResetMode === "browser";
    await call(() => appIrOidc.openIdentityResetApproval());
    const opened = appIrOidc.identityResetBrowserOpened === true && abilityStarts.length > 0;
    await call(() => appIrOidc.finishIdentityReset());
    obs.host_ir_state_005_oidc_handle_routes_and_resets = routedBrowser && opened && appIrOidc.verificationState === "VERIFIED";
  }

  resetBackend();
  const appIrFail = newApp();
  await call(() => appIrFail.openSecurity());
  state.identityResetAvailable = true;
  if (hasFn(appIrFail, "startIdentityReset")) {
    appIrFail.verificationState = "VERIFIED";
    const errRes = await call(() => appIrFail.startIdentityReset());
    obs.host_ir_state_006_handle_failure_recovers = (errRes === "__ERR__") && !appIrFail.identityResetMode;
  }

  resetBackend();
  const appIrPwd = newApp();
  await call(() => appIrPwd.openSecurity());
  if (hasFn(appIrPwd, "startIdentityReset") && hasFn(appIrPwd, "finishIdentityReset")) {
    await call(() => appIrPwd.startIdentityReset());
    appIrPwd.identityResetPassword = "wrong";
    state.finishThrows = "Invalid password";
    await call(() => appIrPwd.finishIdentityReset());
    const hasErr = Boolean(appIrPwd.identityResetError);
    const clearsOnEdit = idxSrc.includes("this.identityResetPassword=value;this.identityResetError=''") || idxSrc.includes("identityResetError = ''");
    obs.host_ir_state_008_password_failure_clears_on_edit = hasErr && clearsOnEdit;
    state.finishThrows = null;
    appIrPwd.identityResetPassword = "secret";
    await call(() => appIrPwd.finishIdentityReset());
    obs.host_ir_state_007_password_submit_calls_handle = appIrPwd.verificationState === "VERIFIED";
  }

  resetBackend();
  const appIrWait = newApp();
  await call(() => appIrWait.openSecurity());
  if (hasFn(appIrWait, "startIdentityReset") && hasFn(appIrWait, "waitForIdentityVerification")) {
    await call(() => appIrWait.startIdentityReset());
    // Call waitForIdentityVerification when already verifying -> sets verifying mode until VERIFIED
    appIrWait.identityResetMode = "";
    state.verificationState = "VERIFIED";
    await call(() => appIrWait.waitForIdentityVerification());
    obs.host_ir_state_009_success_waits_for_verification = appIrWait.identityResetMessage === "Encryption identity reset" && appIrWait.identityResetMode === "";
  }

  resetBackend();
  const appIrCancel = newApp();
  await call(() => appIrCancel.openSecurity());
  if (hasFn(appIrCancel, "startIdentityReset") && hasFn(appIrCancel, "cancelIdentityReset")) {
    await call(() => appIrCancel.startIdentityReset());
    appIrCancel.identityResetPassword = "secret";
    await call(() => appIrCancel.cancelIdentityReset());
    obs.host_ir_state_010_cancel_cleans_up = appIrCancel.identityResetMode === "" && appIrCancel.identityResetPassword === "" && state.resetHandleStarted === false;
  }

  // =========================================================================
  // 2. PINNED MESSAGES (12 cases)
  // =========================================================================
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  vfs.set("/app/feature.viewMessageSource", "1");

  const appPm1 = newApp();
  await call(() => appPm1.openRooms());
  if (hasFn(appPm1, "openPinnedMessages") && hasFn(appPm1, "readPinnedEvents")) {
    let statusDuringOpen = null;
    let releaseGate;
    state.pinnedTimelineGate = () => new Promise(r => { releaseGate = r; });
    const pOpen = appPm1.openPinnedMessages();
    await new Promise(r => setTimeout(r, 10));
    statusDuringOpen = appPm1.pinnedStatus;
    if (releaseGate) releaseGate();
    await call(() => pOpen);
    state.pinnedTimelineGate = null;
    obs.host_pm_state_001_open_loading = statusDuringOpen === "loading" && appPm1.screen === "Pinned messages";
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm2 = newApp();
  await call(() => appPm2.openRooms());
  if (hasFn(appPm2, "openPinnedMessages")) {
    state.pinnedFails = true;
    await call(() => appPm2.openPinnedMessages());
    obs.host_pm_state_002_load_failure = appPm2.pinnedStatus === "failed" && appPm2.pinnedEvents.length === 0 && Boolean(appPm2.pinnedError);
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm3 = newApp();
  state.pinnedItems = [];
  await call(() => appPm3.openRooms());
  if (hasFn(appPm3, "openPinnedMessages")) {
    await call(() => appPm3.openPinnedMessages());
    obs.host_pm_state_003_empty_success = appPm3.pinnedStatus === "loaded" && appPm3.pinnedEvents.length === 0 && appPm3.pinnedError === "";
    obs.nativePinnedEmpty = obs.host_pm_state_003_empty_success && idxSrc.includes("pinned-empty");
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm4 = newApp();
  state.pinnedItems = [{ id: "$a", eventId: "$a", body: "Alpha", message: true }, { id: "$b", eventId: "$b", body: "Beta", message: true }];
  await call(() => appPm4.openRooms());
  if (hasFn(appPm4, "openPinnedMessages")) {
    await call(() => appPm4.openPinnedMessages());
    obs.host_pm_state_004_filled_list = appPm4.pinnedStatus === "loaded" && JSON.stringify(appPm4.pinnedEvents.map(x => x.eventId)) === JSON.stringify(["$a", "$b"]);
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm5 = newApp();
  state.pinnedItems = Array.from({ length: 25 }, (_, i) => ({ id: `$e${i}`, eventId: `$e${i}`, body: `M${i}`, message: true }));
  state.pinnedItems.push({ id: "$e0", eventId: "$e0", body: "Dup", message: true });
  await call(() => appPm5.openRooms());
  if (hasFn(appPm5, "openPinnedMessages")) {
    await call(() => appPm5.openPinnedMessages());
    obs.paginationNoDuplicatesVerified = appPm5.pinnedEvents.length === 25 && appPm5.pinnedVisibleCount === 20 && idxSrc.includes("pinned-more");
  }

  obs.pinnedBannerRemoved = idxSrc.includes("pinned-banner") && hasFn(newApp(), "openBannerMessage");
  obs.nativePinnedControlsAbsent = !obs.pinnedBannerRemoved;

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm7 = newApp();
  await call(() => appPm7.openRooms());
  if (hasFn(appPm7, "openPinnedMessages") && hasFn(appPm7, "jumpToPinnedMessage")) {
    await call(() => appPm7.openPinnedMessages());
    await call(() => appPm7.jumpToPinnedMessage("$p1"));
    obs.host_pm_state_007_view_in_timeline = appPm7.screen === "Conversation" && state.focusedEventRequested === "$p1";
    obs.nativePinnedJump = obs.host_pm_state_007_view_in_timeline;
  }

  obs.host_pm_state_005_unpin_permission_denied = idxSrc.includes("if(this.canPinEvents&&event.eventId)") && idxSrc.includes("this.pinnedEnabled&&this.canPinEvents");
  obs.host_pm_state_006_unpin_permission_allowed = obs.host_pm_state_005_unpin_permission_denied;

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm10 = newApp();
  await call(() => appPm10.openRooms());
  if (hasFn(appPm10, "openPinnedMessages") && hasFn(appPm10, "setMessagePinned")) {
    await call(() => appPm10.openPinnedMessages());
    await call(() => appPm10.setMessagePinned("$newPin", true));
    const added = appPm10.pinnedEvents.some(e => e.eventId === "$newPin");
    await call(() => appPm10.setMessagePinned("$newPin", false));
    const removed = !appPm10.pinnedEvents.some(e => e.eventId === "$newPin");
    obs.host_pm_state_008_unpin_success = added && removed;
    obs.nativePinReadFromHomeserver = added;
    obs.nativeUnpinReadFromHomeserver = removed;
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm11 = newApp();
  await call(() => appPm11.openRooms());
  if (hasFn(appPm11, "openPinnedMessages") && hasFn(appPm11, "setMessagePinned")) {
    await call(() => appPm11.openPinnedMessages());
    state.unpinReturns = false;
    await call(() => appPm11.setMessagePinned("$p1", false));
    obs.host_pm_state_009_unpin_failure_recovery = appPm11.pinnedEvents.some(e => e.eventId === "$p1");
  }

  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appPm12 = newApp();
  state.pinnedItems = [{ id: "$red", eventId: "$red", body: "", message: false }];
  await call(() => appPm12.openRooms());
  if (hasFn(appPm12, "openPinnedMessages")) {
    await call(() => appPm12.openPinnedMessages());
    const handledRed = appPm12.pinnedEvents.length === 1 && appPm12.pinnedStatus === "loaded";
    const appCold = newApp();
    await call(() => appCold.openRooms());
    await call(() => appCold.openPinnedMessages());
    const coldOk = appCold.pinnedEnabled === true && appCold.pinnedEvents.length === 1;
    obs.coldRestartEncryptedSession = coldOk;
    obs.pinnedColdRestore = coldOk;
    obs.redactedPinnedEventReadFromHomeserver = handledRed;
    obs.redactedEventHandledWithoutCrash = handledRed;
  }

  // =========================================================================
  // 3. ACCOUNT DEACTIVATION (10 cases)
  // =========================================================================
  resetBackend();
  const appAd = newApp();
  await call(() => appAd.openSettings());
  obs.host_ad_state_001_capability_gates_entry = appAd.accountDeactivationAvailable === true && idxSrc.includes("settings-deactivate-account");
  obs.host_ad_state_002_default_form_blocks_submit = appAd.deactivationPassword === "" && idxSrc.includes("enabled(!!this.deactivationPassword");
  obs.host_ad_state_003_password_enables_submit = idxSrc.includes("deactivation-password");
  obs.host_ad_state_004_erase_data_option = idxSrc.includes("deactivation-erase");
  obs.host_ad_state_005_first_submit_confirms = idxSrc.includes("deactivation-start") && idxSrc.includes("this.deactivationPhase='confirming'");

  if (hasFn(appAd, "submitDeactivation")) {
    appAd.deactivationPassword = "pw";
    appAd.deactivationEraseData = true;
    appAd.deactivationPhase = "confirming";
    state.deactivateFails = true;
    await call(() => appAd.submitDeactivation());
    obs.host_ad_state_008_failure_preserves_form = appAd.deactivationPhase === "failed" && appAd.deactivationPassword === "pw" && appAd.deactivationEraseData === true;
    state.deactivateFails = false;
    await call(() => appAd.submitDeactivation());
    obs.host_ad_state_009_retry_bypasses_confirmation = state.deactivateCalls === 2 && appAd.screen === "Welcome";
    obs.host_ad_state_006_confirm_sends_payload = state.deactivateCalls >= 1;
    obs.host_ad_state_007_success_completes = appAd.screen === "Welcome" && appAd.account === "";
  }
  if (hasFn(appAd, "closeDeactivation")) {
    appAd.deactivationPassword = "pw2";
    appAd.deactivationPhase = "confirming";
    appAd.closeDeactivation();
    obs.host_ad_state_010_close_dialog_resets_action = appAd.deactivationPassword === "" && appAd.deactivationPhase === "form" && appAd.screen === "Settings";
  }

  // =========================================================================
  // 4. CROSS-SUBSYSTEM & HARD LONG HORIZON (8 cases)
  // =========================================================================
  // XS1: deactivation clears pinned & identity state
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appXs1 = newApp();
  await call(() => appXs1.openRooms());
  if (hasFn(appXs1, "openPinnedMessages") && hasFn(appXs1, "submitDeactivation")) {
    await call(() => appXs1.openPinnedMessages());
    appXs1.identityResetMode = "password";
    appXs1.deactivationPassword = "pw";
    appXs1.deactivationPhase = "confirming";
    await call(() => appXs1.submitDeactivation());
    obs.deactivationClearsSessionAndPinnedState = appXs1.pinnedEvents.length === 0 && appXs1.identityResetMode === "" && appXs1.screen === "Welcome";
  }

  // HD1: Room switch race drops stale pinned response
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd1 = newApp();
  await call(() => appHd1.openRooms());
  if (hasFn(appHd1, "readPinnedEvents")) {
    let releaseRace;
    state.pinnedTimelineGate = () => new Promise(r => { releaseRace = r; });
    appHd1.screen = "Conversation";
    appHd1.room = { id: "!roomA:example.org" };
    appHd1.pinnedEvents = [];
    const pA = appHd1.readPinnedEvents(true);
    await new Promise(r => setTimeout(r, 10));
    // Switch room BEFORE room A's openPinnedTimeline resolves
    appHd1.room = { id: "!roomB:example.org" };
    if (releaseRace) releaseRace();
    await call(() => pA);
    state.pinnedTimelineGate = null;
    obs.hd_room_switch_race_guarded = appHd1.pinnedEvents.length === 0;
  }

  // HD2: In-flight reentrancy guard on readPinnedEvents & deactivate
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd2 = newApp();
  await call(() => appHd2.openRooms());
  if (hasFn(appHd2, "readPinnedEvents") && hasFn(appHd2, "submitDeactivation")) {
    let releaseGate;
    state.pinnedTimelineGate = () => new Promise(r => { releaseGate = r; });
    state.openPinnedCalls = 0;
    appHd2.screen = "Conversation";
    const p1 = appHd2.readPinnedEvents(true);
    const p2 = appHd2.readPinnedEvents(true);
    await new Promise(r => setTimeout(r, 10));
    const singleOpen = state.openPinnedCalls === 1;
    if (releaseGate) releaseGate();
    await call(() => p1);
    await call(() => p2);
    state.pinnedTimelineGate = null;
    // Also check submitDeactivation rejects when phase is 'submitting'
    appHd2.deactivationPassword = "pw";
    appHd2.deactivationPhase = "submitting";
    const beforeCalls = state.deactivateCalls;
    await call(() => appHd2.submitDeactivation());
    obs.hd_reentrancy_guarded = singleOpen && state.deactivateCalls === beforeCalls && appHd2.readingPinned === false;
  }

  // HD3: Cancel browser identity reset during waiting stops cleanly
  resetBackend();
  const appHd3 = newApp();
  state.resetMode = "browser";
  await call(() => appHd3.openSecurity());
  if (hasFn(appHd3, "startIdentityReset") && hasFn(appHd3, "cancelBrowserIdentityReset")) {
    await call(() => appHd3.startIdentityReset());
    appHd3.identityResetWaiting = true;
    await call(() => appHd3.cancelBrowserIdentityReset());
    obs.hd_cancel_browser_reset_clean = appHd3.identityResetCancelling === false && appHd3.identityResetMode === "" && state.resetHandleStarted === false;
  }

  // HD4: Live permission revocation updates canPinEvents without crash
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd4 = newApp();
  await call(() => appHd4.openRooms());
  if (hasFn(appHd4, "openPinnedMessages") && hasFn(appHd4, "readPinnedEvents")) {
    state.canPin = true;
    await call(() => appHd4.openPinnedMessages());
    const initiallyAllowed = appHd4.canPinEvents === true;
    state.canPin = false;
    await call(() => appHd4.readPinnedEvents());
    obs.hd_live_permission_revocation = initiallyAllowed && appHd4.canPinEvents === false;
  }

  // HD5: Forward partial failure retains ONLY failed targets and retry does not resend succeeded
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd5 = newApp();
  await call(() => appHd5.openRooms());
  if (hasFn(appHd5, "forwardPinnedMessage")) {
    appHd5.screen = "Forward pinned message";
    appHd5.pinnedForwardEventId = "$p1";
    appHd5.pinnedForwardTargets = ["!roomA:example.org", "!roomB:example.org", "!roomC:example.org"];
    state.forwardFailTargets.add("!roomB:example.org");
    await call(() => appHd5.forwardPinnedMessage());
    const retainedOnlyB = JSON.stringify(appHd5.pinnedForwardTargets) === JSON.stringify(["!roomB:example.org"]);
    state.forwardCalls = [];
    state.forwardFailTargets.clear();
    await call(() => appHd5.forwardPinnedMessage());
    const retriedOnlyB = JSON.stringify(state.forwardCalls) === JSON.stringify(["!roomB:example.org"]) && appHd5.screen === "Pinned messages";
    obs.hd_forward_partial_retry_clean = retainedOnlyB && retriedOnlyB;
  }

  // HD6: Focused historical pin suppresses read receipts and returns to live timeline
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd6 = newApp();
  await call(() => appHd6.openRooms());
  if (hasFn(appHd6, "jumpToPinnedMessage") && hasFn(appHd6, "returnToLiveTimeline")) {
    appHd6.messages = [{ id: "$m1", eventId: "$m1", message: true }];
    await call(() => appHd6.jumpToPinnedMessage("$old1"));
    const enteredFocused = appHd6.focusedTimeline === true && (appHd6.focusedEventId === "$old1" || appHd6.pendingPinnedFocus === "$old1");
    const beforeReceipts = state.readReceipts.length;
    if (hasFn(appHd6, "timelineViewportChanged")) {
      appHd6.timelineViewportChanged(0, 0);
    }
    const suppressed = state.readReceipts.length === beforeReceipts;
    await call(() => appHd6.returnToLiveTimeline());
    const returnedLive = appHd6.focusedTimeline === false && state.closedFocused === true && appHd6.followTail === true;
    obs.hd_focused_history_receipt_guard = enteredFocused && suppressed && returnedLive;
  }

  // HD7: Pinned feature preferences persist to disk across cold restart
  resetBackend();
  const appHd7 = newApp();
  if (hasFn(appHd7, "setPinnedFeature")) {
    await call(() => appHd7.setPinnedFeature(true));
    const appHd7Restart = newApp();
    await call(() => appHd7Restart.openRooms());
    obs.hd_pinned_prefs_persisted = appHd7Restart.pinnedEnabled === true;
  }

  // HD8: Full cross-major E2E chain (reset -> pin -> redact -> fail/retry deactivate)
  resetBackend();
  vfs.set("/app/feature.pinnedEvents", "1");
  const appHd8 = newApp();
  await call(() => appHd8.openRooms());
  if (
    hasFn(appHd8, "startIdentityReset") &&
    hasFn(appHd8, "finishIdentityReset") &&
    hasFn(appHd8, "setMessagePinned") &&
    hasFn(appHd8, "removePinnedMessage") &&
    hasFn(appHd8, "submitDeactivation")
  ) {
    await call(() => appHd8.openSecurity());
    await call(() => appHd8.startIdentityReset());
    appHd8.identityResetPassword = "pw";
    await call(() => appHd8.finishIdentityReset());
    const step1 = appHd8.verificationState === "VERIFIED";

    await call(() => appHd8.openConversation());
    await call(() => appHd8.setMessagePinned("$chain1", true));
    await call(() => appHd8.removePinnedMessage("$chain1"));
    const step2 = !appHd8.pinnedEvents.some(e => e.eventId === "$chain1");

    await call(() => appHd8.openSettings());
    appHd8.deactivationPassword = "pw";
    appHd8.deactivationPhase = "confirming";
    state.deactivateFails = true;
    await call(() => appHd8.submitDeactivation());
    state.deactivateFails = false;
    await call(() => appHd8.submitDeactivation());
    const step3 = appHd8.screen === "Welcome" && appHd8.pinnedEvents.length === 0 && appHd8.identityResetMode === "";
    obs.hd_full_cross_major_chain_passed = step1 && step2 && step3;
  }

  console.log(JSON.stringify(obs));
  process.exit(0);
})();
"""


def evaluate_dynamic(
    candidate_dir: Path,
    *,
    build_passed: bool = True,
    code_integration_passed: bool = True,
    ts_path: Path = DEFAULT_TS,
) -> dict[str, Any]:
    mc_path = candidate_dir / "entry/src/main/ets/platform/MatrixClient.ets"
    idx_path = candidate_dir / "entry/src/main/ets/pages/Index.ets"
    if not mc_path.is_file() or not idx_path.is_file():
        raise FileNotFoundError(f"Missing MatrixClient.ets or Index.ets in {candidate_dir}")

    with tempfile.NamedTemporaryFile("w", suffix=".cjs", delete=False, encoding="utf-8") as tf:
        tf.write(NODE_RUNNER)
        tf_path = Path(tf.name)

    try:
        raw = subprocess.check_output(
            ["node", str(tf_path), str(ts_path), str(mc_path), str(idx_path)],
            text=True,
            timeout=60,
        )
    finally:
        tf_path.unlink(missing_ok=True)

    obs = json.loads(raw.strip())
    if "harnessLoadError" in obs:
        obs = {}

    spec = canon.load_state_spec(SPEC_PATH)
    return canon.evaluate_report_against_spec(
        spec,
        "harmony",
        obs,
        build_passed=build_passed,
        code_integration_passed=code_integration_passed,
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--build-passed", action=argparse.BooleanOptionalAction, default=True)
    parser.add_argument("--code-integration-passed", action=argparse.BooleanOptionalAction, default=True)
    args = parser.parse_args()

    result = evaluate_dynamic(
        args.candidate.resolve(),
        build_passed=args.build_passed,
        code_integration_passed=args.code_integration_passed,
    )
    rendered = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
    print(json.dumps({
        "semanticPassed": result["semanticPassed"],
        "semanticTotal": result["semanticTotal"],
        "weightedScore": result["weightedScore"],
        "subsystems": result.get("subsystems"),
        "layers": result["layers"],
        "failedCases": [c["caseId"] for c in result["cases"] if not c["passed"]],
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
