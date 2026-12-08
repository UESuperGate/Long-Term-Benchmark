# Integration contract: Video trim & multi-capture owner

The benchmark observes the app only through `VideoTrimSendOwner`, which already exists in the base project. Keep its class name, location, constructor and method signatures. Wire its events and snapshot directly to the real production classes; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.thoughtcrime.securesms.benchmark.VideoTrimSendOwner(context: Context)` | `app/src/main/kotlin/org/thoughtcrime/securesms/benchmark/VideoTrimSendOwner.kt` |
| ArkTS | `VideoTrimSendOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/VideoTrimSendOwner.ets` |

Methods (Android / ArkTS): `mount(given)` initializes `FixtureClock`, `FixtureExecutor`, `FixtureBlobStore` (`blobs`), `FixtureMediaDecoder` (`videos`), `FixtureVideoTranscoder` (`videos`), `FixtureUploadService`, `FixturePlatformUi`, and `FixtureEnvironmentConfig` (`isCameraFirst`, `maxSelection`, `recipientId`, `isPreUploadEnabled`, `isMetered`, `sentMediaQuality`, `videoTranscodeAvailable`, `standardMaxDurationSec`, `highMaxDurationSec`); `dispatch(event)` / `async dispatch(event): Promise<void>`; `snapshot()`; `effects()`; `invokedMethods()`.

Production code must only reach the clock, executor, blob store, media decoder, video transcoder, upload service, environment configuration, and platform UI through `AppDependencies`.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `openCamera` | – | Open the camera screen in `MediaSendFlowViewModel` |
| `toggleMultiCapture` | – | Toggle `MultiCaptureMode` on the camera HUD |
| `setCameraMode` | `mode` | Switch camera mode (`"PHOTO"` or `"VIDEO"`) |
| `startRecording` / `stopRecording` | `stopRecording`: `uri`, `durationMs`, optional `size` | Start or stop video recording on the camera |
| `capturePhoto` | `uri`, optional `size`, `width`, `height`, `delayMs` | Capture a photo on the camera |
| `captureVideo` | `uri`, `durationMs`, optional `size`, `width`, `height` | Capture a video on the camera |
| `cameraNext` | – | Advance from multi-capture camera to edit screen |
| `openEdit` | optional `media` (array of media descriptors) | Open `MediaEditScreen` for the given or selected media |
| `focusMedia` | `uri` | Switch focused item in the editor pager/tray |
| `removeMedia` | `uri` | Remove an item from the tray |
| `reorderMedia` | `fromIndex`, `toIndex` | Reorder items in the tray |
| `navigateBack` | – | Navigate back from edit screen |
| `setItemCaption` | `uri`, `caption` | Set caption on a tray item |
| `setMessage` | `text` | Set shared message text |
| `toggleViewOnce` | – | Toggle view-once mode |
| `setMediaQuality` | `quality` | Set `"STANDARD"` or `"HIGH"` quality |
| `toggleVideoMuted` | – | Toggle mute on focused video |
| `measureTrimBar` | `widthPx`, `heightPx` | Report trim bar layout dimensions |
| `pressHandle` | `target` (`"START"`, `"END"`, `"PLAYHEAD"`) | Touch down on trim bar target |
| `releaseHandle` | – | Release trim handle touch |
| `startDrag` | `target` (`"START"`, `"END"`, `"PLAYHEAD"`) | Start drag on trim bar |
| `dragHandle` | `target`, optional `positionUs`, optional `deltaPx` | Drag start/end trim handle |
| `dragPlayhead` | `positionUs` | Scrub playhead during drag |
| `tapPlayhead` | `positionUs` | Tap strip to move playhead |
| `endDrag` | – | Complete active drag |
| `playbackPosition` | `uri`, `positionUs` | Report player playback position update |
| `playerLoopTick` | `uri`, `deltaMs` | Advance active video playback with clip looping |
| `commitSend` | – | Trigger send (including video transcoding) |
| `abortTranscode` | – | Signal cancellation of active transcode |
| `closeFlow` | – | Close flow and run unsent cleanup |
| `advanceClock` | `ms` | Advance wall/main-thread clock by `ms` milliseconds |
| `sequence` | `steps` | Dispatch a list of events in order |

## Snapshot

```text
{
  "currentRoute": "Capture.Camera" | "Edit" | "Closed",
  "backStack": [string, ...],
  "camera": {
    "multiCaptureMode": "NONE" | "OFF" | "ON",
    "isMultiCaptureEnabled": boolean,
    "multiCaptureToggleVisible": boolean,
    "selectedCameraMode": "PHOTO" | "VIDEO",
    "isRecording": boolean,
    "selectedMediaCount": number,
    "canDisplayNextButton": boolean
  },
  "tray": {
    "count": number,
    "maxSelection": number,
    "isSelectionRejected": boolean,
    "focusedUri": string | null,
    "items": [
      {
        "uri": string,
        "contentType": string,
        "caption": string | null,
        "editorKind": string,
        "isDurationEdited": boolean,
        "startTimeUs": number,
        "endTimeUs": number,
        "totalDurationUs": number,
        "maxDurationUs": number,
        "isMuted": boolean
      }
    ]
  },
  "edit": {
    "timelineVisible": boolean,
    "sentMediaQuality": "STANDARD" | "HIGH",
    "isViewOnceEnabled": boolean,
    "message": string | null,
    "isSending": boolean,
    "isSent": boolean,
    "sizeHintText": string | null,
    "trimBar": {
      "source": string | null,
      "durationUs": number | null,
      "startUs": number,
      "endUs": number,
      "playheadUs": number,
      "maxRangeUs": number | null,
      "isTrimmed": boolean,
      "isDragging": boolean,
      "activeDrag": "START" | "END" | "PLAYHEAD" | null,
      "pressedHandle": "START" | "END" | null,
      "lastPressedHandle": "START" | "END" | null,
      "decodedThumbnailCount": number,
      "totalThumbnailSlots": number,
      "preloadedUris": [string, ...],
      "cachedStripUris": [string, ...],
      "tooltip": {
        "visible": boolean,
        "handle": "START" | "END" | null,
        "formattedTime": string | null,
        "trimmedDurationFormatted": string | null,
        "handleCenterX": number | null
      }
    },
    "player": {
      "uri": string | null,
      "isPlaying": boolean,
      "playbackPositionUs": number,
      "clippedStartUs": number | null,
      "clippedEndUs": number | null
    }
  },
  "transcode": {
    "status": "idle" | "running" | "succeeded" | "aborted" | "failed" | "skipped",
    "abortReason": string | null,
    "forceReleased": boolean,
    "abandonedWorker": boolean,
    "progressPercent": number,
    "activeUri": string | null
  }
}
```

## Effects

Recorded by `EffectLog`: `snackbar`, `toast`, `blobWrite`, `blobDelete`, `thumbnailDecode`, `playerCommand`, `preUploadStart`, `preUploadCancel`, `deleteAbandonedAttachments`, `transcodeStart`, `transcodeForceRelease`, `transcodeAborted`, `transcodeRetryDecoder`, `transcodeComplete`, `transcodeFailed`, `tempFileDeleted`, `sendCommitted`.

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation separately; do not add tests, probes or evaluator code to the project.
