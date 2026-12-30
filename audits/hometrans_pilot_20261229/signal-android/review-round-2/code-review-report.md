# Signal HarmonyOS code review • Round 2

## Scope and verdict rule

- **Project:** `signal-harmony-hometrans`; holistic review, no commit ID and no Git inspection.
- **Scenario sources:** `.hometrans/tcg-work/all-SPEC.md` and all seven `.hometrans/specs/*-SPEC.md` files (74 numbered scenarios).
- **Reference:** sibling `Signal-Android` v8.34.0, with Round 1 postrepair report as the comparison baseline.
- **Method:** static call-path and state-flow inspection plus inspection of Round 2 host tests. This report does not claim a device, server, or hardware passkey run. The parent agent owns build and test execution metrics; it reported 31/31 new host tests and 8/8 workflow tests passing after final repairs.
- **PASS** means the described behavior is implemented within the controlled local-provider scope specified for this round and has relevant code and host-test evidence where newly deepened. **PARTIAL** marks a material user-visible or external boundary that is still missing. A successful SDK build alone does not establish runtime correctness.

The Android passkey reference (`Signal-Android/app/src/main/java/org/thoughtcrime/securesms/components/settings/app/account/passkey/PasskeySetupRepository.kt:54–116`) obtains WebAuthn creation parameters from `AccountApiV2` and submits authenticator attestation/client data to the service. The Harmony controlled P-256 credential lifecycle lacks that ceremony, which explains the four retained PARTIAL verdicts. Android's `StickerPackDownloadJob.java:79–98` also shows queued, retryable pack acquisition; Round 2 implements a bounded controlled equivalent rather than Signal's production job manager.

| Assessment | PASS | PARTIAL | FAIL | UNABLE TO VERIFY | Total |
|---|---:|---:|---:|---:|---:|
| Round 1 after repair | 47 | 27 | 0 | 0 | 74 |
| Round 2 static review | 70 | 4 | 0 | 0 | 74 |

**Round 2 improvement:** 23 of the 27 prior PARTIAL scenarios have a complete controlled path by static inspection. Four remain PARTIAL: **52, 58, 59, 60**. No scenario is marked UNABLE TO VERIFY merely because no device was available: the code gaps below are observable statically. The PASS count is a controlled-scope code verdict, not a claim of live Signal service interoperability.

## Per-scenario ledger

The short evidence column cites the implementation path. Unchanged Round 1 PASS contracts were checked for retained entry points and state handling; the Round 1 report contains the prior detailed trace. IDs follow `all-SPEC.md` order.

| ID | Scenario | Round 2 | Evidence and remaining limit |
|---:|---|---|---|
| 1 | Tab switch preserves draft | PASS | `MediaPanel.ets:58–67`; parent chat draft in `SignalWorkspaceViews.ets`. |
| 2 | Insert emoji without send | PASS | `MediaPanel.ets` pick callback; `SignalWorkspaceViews.ets` draft append. |
| 3 | GIF search by topic | PASS | `MediaCatalogService.ts:17–31` searches title/tags; `MediaCatalogGateway.ets:37–48` uses configured HTTP catalog; `MediaPanel.ets:69–85`. Host search test. |
| 4 | Clear search restores list | PASS | `MediaPanel.ets:58–67,249–251` resets results/query and reruns current filter. |
| 5 | Late GIF result rejected | PASS | `GifSearchSession` generation at `MediaCatalogService.ts:34–48`, UI request/query checks at `MediaPanel.ets:69–85`; delayed-response host test. |
| 6 | Recent uniqueness | PASS | `MediaLibrary.ts` `recordSelection` removes previous key and prepends once. |
| 7 | Cross-chat recents | PASS | `LibraryDisk.ets:29–43` shared persisted catalog, loaded at `MediaPanel.ets:33–42`. |
| 8 | Uninstall refresh | PASS | `MediaLibrary.ts` `setInstalled`; `MediaPanel.ets:169–190`. |
| 9 | Live GIF capability change | PASS | `MediaPanel.ets` GIF availability checks and `LibraryDisk.ets` persisted `allowGifs`. Local policy scope. |
| 10 | Pack preview | PASS | `MediaPanel.ets:209–245` previews without altering installed IDs. |
| 11 | Install pack | PASS | `MediaPanel.ets:120–127,198–205` invokes `StickerInstallSession`; `StickerDownload.ets:106–125` verifies and publishes complete assets. Configured HTTP or picked-local source. |
| 12 | Duplicate install blocked | PASS | `StickerInstallSession` running guard at `MediaCatalogService.ts:66–67`; title check in `StickerDownload.ets:111–116`. |
| 13 | Interrupted download and retry | PASS | Chunk generation/cancel checks at `MediaCatalogService.ts:68–104`; `.part` cleanup at `StickerDownload.ets:128–132`, verified-file resume at lines 37–47. Host interruption/retry tests. |
| 14 | Offline restart | PASS | `LibraryDisk.ets` private file copies and persisted index; preview resolves local assets. |
| 15 | Reorder installed packs | PASS | `MediaLibrary.ts` `movePack`; `MediaPanel.ets:217–222` persists order. |
| 16 | First pack boundary | PASS | `MediaPanel.ets:217–219` disables Up at index zero. |
| 17 | Cancel uninstall | PASS | `MediaPanel.ets:173–181` cancel does not change installed list. |
| 18 | Offline removal | PASS | `MediaLibrary.ts` `setInstalled`; atomic index update in `LibraryDisk.ets:29–43`. |
| 19 | Retain favorites | PASS | `MediaLibrary.ts` keeps asset/favorite keys on uninstall; favorites filter remains local. |
| 20 | Square crop | PASS | `StudioTimeline.ts` `cropSize`; `StudioLibrary.ets` render uses selected crop frame. |
| 21 | Reject zero-width crop | PASS | `MediaStudio.ets:223–230` slider minimum 10; `StudioTimeline.ts` validates frame. |
| 22 | Rotate image | PASS | `MediaStudio.ets` rotate action; `StudioLibrary.ets` canvas transform. |
| 23 | Center annotation | PASS | `StudioLibrary.ets` preview/export render reads `StudioFrame.label`. |
| 24 | Undo | PASS | `StudioTimeline.ts` history index and `MediaStudio.ets` undo action. |
| 25 | Redo branch | PASS | `StudioTimeline.ts` `apply` drops future frames after new edit; host ratio-switch test. |
| 26 | Trim and mute video | PASS | `StudioMp4.ts:39–48,51–184` validates interval/codec and writes silent MP4 with 3-second playback edit list; `MediaStudio.ets:189–215` exposes controls and warns that excluded frames remain; host MP4 test covers 10s→2–5s and fast/slow layouts. Classic MP4 ≤32 MB only; unsuitable for redaction. |
| 27 | Single export | PASS | `MediaStudio.ets:80–91,173–182` busy guard; `StudioLibrary.ets` publishes a distinct copy. |
| 28 | Discard edit | PASS | `MediaStudio.ets:53–59` resets view; draft removal remains source-specific. |
| 29 | Export failure preserves edit | PASS | `StudioLibrary.ets` temp cleanup; `MediaStudio.ets:173–182` resets only after success. |
| 30 | Draft isolation | PASS | `MediaStudio.ets:61–74` selected-path reconciliation and render generation; `StudioTimeline.ts` copies frames. |
| 31 | Welcome Continue | PASS | `Welcome.ets` callback routes via `Index.ets:129,151–156`. |
| 32 | Recovery choices | PASS | `Welcome.ets` presents old-phone and no-old-phone choices. QR transfer is outside this scenario. |
| 33 | Dismiss recovery sheet | PASS | `Welcome.ets` Cancel returns to welcome without changing account state. |
| 34 | Reject malformed username | PASS | `IdentityFlow.ts:13–27,144–147` validation precedes provider call. |
| 35 | Occupied username | PASS | `AccountAuthority.ets:125–131` checks persisted accounts before bundle; `IdentityFlow.ts:184–193` returns retryable unavailability; collision test. |
| 36 | Save/cancel registration | PASS | `IdentityPanel.ets:124–132,292–299` save/acknowledge/cancel; `IdentityFlow.ts:109–118` discards uncommitted bundle. |
| 37 | Wrong credentials | PASS | `IdentityFlow.ts:202–218` checks ID/key before finish; `AccountAuthority.ets:241–257` rejects wrong recovery proof without changing session; test. |
| 38 | Register once and restart | PASS | Static operation guard in `IdentityFlow.ts:122–127`; persisted authority session `AccountAuthority.ets:71–87,241–253`; `Index.ets:76–83` routes restored session. Parallel-submit test. |
| 39 | Recover account | PASS | `IdentityPanel.ets:216–229`; hash comparison and session restore `AccountAuthority.ets:255–257`; recovery host test. Controlled authority only. |
| 40 | Exact username discovery | PASS | `IdentityFlow.ts:161–169`; `AccountAuthority.ets:134–139` exact match; UI excludes number in result. |
| 41 | Phone discovery privacy | PASS | `AccountAuthority.ets:141–159,281–282` persists number and applies discoverability gate; host test toggles both directions. |
| 42 | Denied microphone | PASS | `SignalVoiceRecorder.ets` permission result checked before recorder allocation. |
| 43 | Live meter | PASS | `SignalVoiceRecorder.ets` periodic amplitude sampling feeds `VoicePanel.ets:43–47`. |
| 44 | Pause | PASS | `SignalVoiceRecorder.ets` pause cancels meter updates and preserves elapsed time. |
| 45 | Resume | PASS | `SignalVoiceRecorder.ets` resumes same recorder and accumulated time. |
| 46 | Seek preview | PASS | `VoicePanel.ets:178–205` waveform/seek controls call `AttachmentAudioPlayer.ets`. |
| 47 | Send once | PASS | `VoiceOutbox.ts:28–65` serializes by client ID; `VoicePanel.ets:130–145` archives and sends; `VoiceHistory.ets` now supports HTTPS PUT of sealed audio and verifies an ID/digest receipt, with a controlled local receiver fallback. Double-submit and HTTP-double tests. No live gateway is configured. |
| 48 | Discard recording | PASS | `SignalVoiceRecorder.ets` cancel invalidates generation and clears active recording. |
| 49 | Background interruption | PASS | `EntryAbility.ets` background cancellation; `VoicePanel.ets:48–53` restart state. |
| 50 | Retry failed send | PASS | `VoiceOutbox.ts:42–65` reuses exact pending envelope and status transitions; `VoicePanel.ets:100–115,206–208` exposes retry. `VoiceHistory.ets` HTTPS PUT uses the client ID as idempotency key and validates the receipt. Host reboot/failure and HTTP-double tests. |
| 51 | Cold-restart waveform replay | PASS | `VoiceHistory.ets:35–67` persists envelope/status and resolves archived encrypted audio; `VoiceDraftStore.ets:99–123` archives asset; `SignalWorkspaceViews.ets:22–35,73–86` reloads list and `VoicePanel.ets:98–104` reopens playback. Host restart test. |
| 52 | Enroll passkey | PARTIAL | `AccountAuthority.ets:18–56,278–288,335–345,378–384` now generates a P-256 keypair and verifies a challenge signature before storing a unique `cred_` record; `IdentityPanel.ets:249–258` lists it. `DeviceConfirmation.ets:1–38` supplies system user presence. This is a controlled key credential, not a WebAuthn platform passkey or live relying-party registration. |
| 53 | Cancel enrollment | PASS | `DeviceConfirmation.ets:23–38` false/cancel result; `AccountAuthority.ets:197–203` returns no proof; host canceled-confirmation test retains list. Controlled scope. |
| 54 | Credential limit | PASS | `IdentityFlow.ts:231–235` blocks before ceremony; `AccountAuthority.ets:259–262` enforces again; host five-key test. |
| 55 | Expired challenge | PASS | `IdentityFlow.ts:129–136,243–247` guards expiry/RP/account; `AccountAuthority.ets:218–224` rejects forged or expired request; host tests. |
| 56 | Replay defense | PASS | `AccountAuthority.ets:218–237` checks persisted consumed IDs (64-ring), and `IdentityFlow.ts:257–260` writes vault IDs before finish; cold-restart replay test. Controlled scope. |
| 57 | Enable two-step PIN | PASS | `IdentityFlow.ts:221–226` validates matching numeric PIN; `AccountAuthority.ets:276–280` stores salted verifier and confirms state; host test checks no plaintext PIN. |
| 58 | Failed rotation | PARTIAL | `AccountAuthority.ets:385–396,416–421` preserves the old P-256 key and record on persistence failure; injected-failure and restart host tests verify its signature still works. Live relying-party rollback and a platform authenticator remain untested/unavailable. |
| 59 | Successful rotation | PARTIAL | `AccountAuthority.ets:278–288,335–345,385–392` requires old-key and new-key signatures, swaps both controlled key and ID atomically, and persists; cold-restart test rejects old ID. No live relying-party or WebAuthn authenticator invalidation. |
| 60 | Revoke one credential | PARTIAL | `IdentityPanel.ets:299–302` confirms selected ID; `AccountAuthority.ets:335–345,385–396` requires its signature then removes only that key and record; host test checks cold-restart state. No platform passkey revocation or remote relying-party deletion. |
| 61 | Lock persists across restart | PASS | `AccountAuthority.ets:284–289` stores lock deadline; `IdentityFlow.ts:176–180` blocks actions; `IdentityPanel.ets:52–53,285` shows countdown; restart test. |
| 62 | Unlock/recover same account | PASS | `IdentityFlow.ts:202–207,270–275` retains account binding and clears expired lock on accepted recovery; authority checks hash at `AccountAuthority.ets:255–257`; host expiry/recovery test. |
| 63 | Swipe to next item | PASS | `MediaStudio.ets` `Swiper.onChange` updates index and displayed one-based counter. |
| 64 | First-page boundary | PASS | `MediaStudio.ets` non-looping Swiper. |
| 65 | Zoom and reset | PASS | `MediaStudio.ets` pinch bounds and double-tap reset. |
| 66 | Zoom resets per page | PASS | `MediaStudio.ets` resets zoom in page-change handler. |
| 67 | Current metadata | PASS | `StudioLibrary.ets:48–50` creates item metadata; `MediaStudio.ets` info reads active item, retains Unicode label. |
| 68 | Save complete copy | PASS | `MediaStudio.ets` save captures current item and validates copied byte count. |
| 69 | Cancel deletion | PASS | `MediaStudio.ets` confirmation cancel does not call `StudioLibrary.remove`. |
| 70 | Delete middle item | PASS | `StudioLibrary.ets:84–87` removes item; `MediaStudio.ets:61–74` reconciles current path/index. |
| 71 | Earlier-item live deletion | PASS | `StudioLibrary.ets:55–79` subscribes an OS file watcher for deletes and moves by another writer; `StudioCatalogEvents.ts:4–25` publishes events; `MediaStudio.ets:25–49,61–74` reconciles by selected path and unsubscribes. Second-writer observer host test. Cross-device sync still requires an external sync client to mutate this local catalog. |
| 72 | Delete last item | PASS | `MediaStudio.ets:61–74` clamps to last surviving index. |
| 73 | Delete only item | PASS | `MediaStudio.ets:61–74` closes viewer when list empties; `StudioLibrary.ets:84–87` persists removal. |
| 74 | Async save scope | PASS | `MediaStudio.ets:76–91` generation/conversation checks bind completion to original item; save captures source before picker. |

## Cross-cutting findings

- **Navigation and state:** `main_pages.json` launches `Index`, whose component routes lead to welcome, registration, workspace, chat, voice, keyboard, editor and settings (`Index.ets:129–156`; `SignalWorkspaceViews.ets:40–86`). No missing route found for these scenarios. The reviewed UI components use the V1 `@Component`/`@State`/`@Prop` pattern consistently.
- **Permissions and API target:** `entry/src/main/module.json5:13–26` declares biometric, network-information, Internet and microphone permissions used by the new flows. SDK 23 compilation was reported successful by the parent; this review did not run a separate build.
- **Persistence and rollback:** authority state, including controlled P-256 private key encodings, persists through the AES-GCM backed `PrivateRecord` (`PrivateRecord.ets:1–24`); voice journal writes via temp rename (`VoiceHistory.ets:46–56`); media catalog writes through temp rename (`LibraryDisk.ets:29–43`). Tests cover injected rollback, signature binding, replay and cold restart. The local account authority is app-private state, not an external Signal account service.
- **Sticker staging:** `.part` chunks are removed on failure; fully verified `.ready` files remain as resumable cache (`StickerDownload.ets:28–46,140–144`). The revised sink serializes installs, uses a monotonic token, and expires verified resume cache after one day. The cache is not catalog-published until verification and index commit.
- **Media editor:** MP4 export supports a narrow, explicitly diagnosed classic AVC/HEVC subset. The edit-list output plays the requested range but contains excluded source frames (`MediaStudio.ets:212–215`); this must never be presented as redaction or sample-level trim.

## External and runtime limits

The configured account, media and voice HTTP adapters have no live service URL in this workspace (`AccountAuthority.ets` account origin constant; media endpoint defaults empty in `MediaPanel.ets:26`; `VoiceHistory.ets:11`). Host tests exercise a controlled persistent local authority, real P-256 signatures against a host crypto double, and injected catalog/voice transports. No device was attached, so system biometric prompt, picker behavior, actual microphone meter, media playback, UI gestures and hardware codec handling remain unmeasured. No `HOMETRANS_MODEL_API_KEY` was available. The controlled P-256 credential is not a WebAuthn credential; `confirmDevice` documents that its user-auth result is presence only. A live peer messaging service and remote media deletion subscription were unavailable for end-to-end tests. Existing full Signal protocol paths continue to depend on unavailable native `.so` binaries, including `libsignal_ffi`, RingRTC and SQLCipher; no conclusion here claims full Signal interoperability.

## Recommended follow-ups

1. Integrate actual platform passkey credential creation/assertion and relying-party verification, rotation, and revocation while preserving the controlled authority for offline testing (IDs 52, 58–60).
2. Exercise the configured voice gateway, account server and media catalog on a real device and server; verify recipient history after retry and a second device's deletion propagation.
3. Validate classic MP4 playback, OS file watcher delivery, recorder/biometric/picker flows and missing native libraries on a device.

