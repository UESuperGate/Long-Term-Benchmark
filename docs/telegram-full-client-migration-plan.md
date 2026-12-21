# Telegram Full-Client HarmonyOS Migration Plan (`DrKLO/Telegram` -> `clients/telegram-android/harmony`)

## 1. Upstream Source Domain Audit (`release-11.4.2-5469`)

Inspected `_sources/telegram-android` at tag `release-11.4.2-5469`:
- **Java / Kotlin production files**: `1,467` files under `TMessagesProj/src/main/java/org/telegram/`
  - `ui/Components` (`620`), `ui` (`178`), `messenger` (`152`), `ui/Cells` (`138`), `ui/Stories` (`82`), `messenger/video` (`35`), `ui/ActionBar` (`29`), `ui/Charts` (`24`), `messenger/support` (`23`), `messenger/audioinfo` (`22`), `ui/Business` (`21`), `messenger/voip` (`20`), `ui/bots` (`18`), `ui/web` (`16`), `ui/Adapters` (`15`), `tgnet` (`14`), `ui/Stars` (`10`), `messenger/camera` (`7`), `messenger/time` (`7`), `tgnet/tl` (`7`), `messenger/utils` (`6`), `PhoneFormat` (`4`), `SQLite` (`4`), `messenger/secretmedia` (`4`), `ui/Gifts` (`3`).
- **JNI / Native C/C++ subsystems**: `30` top-level components under `TMessagesProj/jni/` (`tgnet`, `sqlite`, `boringssl`, `ffmpeg`, `opus`, `rlottie`, `mozjpeg`, `exoPlayer`, `voip`, `webm_encoder.c`, `TgNetWrapper.cpp`, `SqliteWrapper.cpp`, `image.cpp`, `video.c`, `audio.c`).

---

## 2. Scope Mapping (P0-Core vs. P1-Secondary)

| Priority | Upstream Domain | HarmonyOS Full-Client Target |
|---|---|---|
| **P0-Core** | `tgnet/`, `tgnet/tl/` | `core/TLObject.ts`, `core/ConnectionsManager.ts`, `platform/TelegramHttpTransport.ets` |
| **P0-Core** | `SQLite/`, `messenger/MessagesStorage` | `core/MessagesStorage.ts`, `platform/TelegramRdbDatabase.ets`, `platform/TelegramPreferencesStore.ets` |
| **P0-Core** | `messenger/AccountInstance`, `MessagesController`, `FileLoader`, `NotificationsController` | `core/AccountInstance.ts`, `core/MessagesController.ts`, `core/FileLoader.ts`, `core/NotificationsController.ts`, `core/CodeHighlightingEngine.ts` |
| **P0-Core** | `tg_01`..`tg_08` 32 Feature Controllers | 16 dedicated feature controllers (`TopicsController`, `CacheByChatsController`, `TranslateController`, `LiteModeController`, `FoldersAndArchiveController`, `ChannelBoostsController`, `SavedMessagesController`, `ChannelAppearanceController`, `BusinessSuiteController`, `HashtagAndFactCheckController`, `StarsAndReactionsController`, `BrowserTabsController`, `StoryWidgetsController`, `GiftsAndVideoController`, `BotPermissionsController`, `PublicStoriesReportController`) + `TelegramClientFacade.ts` |
| **P0-Core** | `ui/` Multi-Page Navigation & Workflows | 6 interactive ArkUI pages (`Index`, `ChatTimelinePage`, `SettingsAndStoragePage`, `BusinessSuitePage`, `StarsAndGiftsPage`, `InAppBrowserPage`) |
| **P1-Secondary** | `jni/tgnet`, `ffmpeg`, `voip`, `rlottie` | Native C/NAPI bridge + controlled local MTProto/HTTP gateway + device/emulator E2E |

---

## 3. Phased Rollout

1. **Phase 1 (Current)**:
   - Replace prototype `featureEnabled`-gated shell with 25+ production `core/` modules, 10 `platform/` HarmonyOS adapters (`relationalStore`, `file.fs`, `net.http`, audio/ringtone/sensors/notifications/web-tabs), and 6 ArkUI pages.
   - Verify real `hvigorw.bat assembleHap --no-daemon` compilation and real stripped-base (`0/44` vs `44/44`) behavioral polarity across all 8 Telegram long-horizon tasks (`352` canonical cases).
2. **Phase 2**:
   - Add `entry/src/main/cpp/` NAPI native bridge (`tgnet`/crypto/waveform/TL binary codecs) and local controlled Telegram protocol gateway server.
3. **Phase 3**:
   - Run full 4-way (`android_base`, `harmony_base`, `android_final`, `harmony_final`) real-emulator UI verification once Android NDK `21.4.7075529` and HarmonyOS emulator images are provisioned.
