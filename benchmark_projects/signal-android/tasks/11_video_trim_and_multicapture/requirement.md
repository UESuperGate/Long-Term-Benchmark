# Video trim bar, multi-capture camera flow, and transcode abort

Signal-Android `v8.30.3` → `v8.32.0`.

In `v8.30.3`, the camera exits straight to the media editor on the first captured photo or video, video trimming relies on a legacy view-backed timeline without a dedicated presenter/geometry model, thumbnail preload cache, or drag duration tooltip, and a stalled or cancelled video transcode cannot be forcibly aborted by a watchdog.

Add end-to-end support across camera capture, the Compose media editor, and the video transcode pipeline for **multi-capture camera mode**, the **new `VideoTrimBar` presenter, geometry, and thumbnail strip cache**, a **live trim handle timestamp tooltip**, **abortable watchdog-monitored video transcoding**, and **multi-item edit switching with send commit and cleanup**.

## Multi-capture camera & media tray

- `StandardCameraHud` offers `MultiCaptureMode` (`OFF` / `ON`) when hosted by the media-send flow (`MediaSendFlowState.isMultiCaptureEnabled`), hiding the toggle along with flash while a video recording is active (`isRecording == true`).
- When multi-capture is `OFF`, capturing a photo or video appends it to `selectedMedia` and immediately routes to the media edit screen.
- When multi-capture is `ON`, capturing photos or videos keeps the user on the camera screen, enforces `maxSelection` (rejecting overflow with `MediaSendViewModel__too_many_items_selected` and `isSelectionRejected = true`), preserves capture order even across async photo writes of varying durations, and enables the Next action once `selectedMedia` is non-empty.
- Recording a video longer than the high-quality limit while `SentMediaQuality.HIGH` is selected automatically falls back to `SentMediaQuality.STANDARD`.
- Removing an item from the tray deletes its temporary blob if owned, removes its `editorStateMap` entry, cancels any pre-upload for it, and shifts focus to an adjacent remaining item.

## Video trim bar geometry, presenter & thumbnail strip

- `VideoTrimBarGeometry` maps between strip pixel coordinates (inset `20dp` on each side, handle center offset `10dp` outside selection bounds, `24dp` touch radius) and source video microseconds.
- `VideoTrimBarPresenter` manages `SourceChanged`, `TrimDataChanged`, `PreloadChanged`, `PlaybackPositionChanged`, `StripMeasured`, handle/playhead drags, and `PlayheadTapped`:
  - Enforces a minimum trim span of `MINIMUM_RANGE_US = 500_000L` microseconds (or full duration when shorter).
  - When `maxRangeUs` is set, dragging one handle past the limit pulls the opposite handle along (`clampRange`).
  - Clamps playhead scrubbing and taps within `[startUs, endUs]` and emits `VideoTrimBarAction.Seek` -> `VideoPlayerCommand` (`PositionDrag` / `EndPositionDrag`).
  - Ignores host `TrimDataChanged` and `PlaybackPositionChanged` updates while `isDragging == true` or when tagged for a non-focused `uri`, and finishes any active drag cleanly before switching sources.
  - `VideoThumbnailRepository` reads video duration and decodes evenly spaced square tiles (`ceil(stripWidthPx / stripHeightPx)`), preloading neighboring videos in the pager and caching up to `10` fully decoded strips in an LRU cache so revisiting a video avoids re-decoding.

## Drag duration tooltip & playback sync

- Pressing a trim handle (`START` or `END`, never `PLAYHEAD`) when `durationUs` is known sets `pressedHandle` and `lastPressedHandle` until `HandleReleased`, displaying a floating clock-formatted timestamp (`formatAsClock`, e.g. `"0:06"`) above the active handle center.
- Releasing the handle hides the tooltip (`pressedHandle == null`) while retaining `lastPressedHandle` for fade-out, and pressing or dragging the playhead never shows the handle tooltip.
- Committing a trim clips `VideoPlayer` to `[startTimeUs, endTimeUs]`, updates `truePlaybackPosition`, and loops playback within the clipped bounds.

## Transcode abort & error recovery

- `MediaConverter` runs video transcoding behind a watchdog (`WATCHDOG_POLL_MS = 1000ms`, `STALL_TIMEOUT_MS = 30_000ms`, `ABORT_GRACE_MS = 5000ms`) wired to `StreamingTranscoder`'s `TranscoderCancelationSignal`.
- A user cancellation or a progress stall exceeding `STALL_TIMEOUT_MS` triggers `mCancelled` and `VideoTrackConverter.forceRelease()`, abandoning a still-wedged worker after `ABORT_GRACE_MS` and throwing `TranscodeAbortedException`, which bypasses mid-stream decoder retries.
- On abort or encoding failure during send, temporary transcode files are deleted, `isSending` resets to `false`, the editor remains open, and both `selectedMedia` tray items and per-item trim/mute edits are preserved for retry.
- When `isVideoTranscodeAvailable` is `false`, the trim timeline and size hint are hidden, trim edits are ignored, and unedited videos skip transcoding on send.

## Multi-item edit switching, captions & send commit

- Switching focus across multi-captured photos and trimmed videos preserves each item's `EditorState`, restores the focused video's trim range and cached thumbnail strip, and hides the trim timeline for photos.
- Quality changes re-clamp every video in `selectedMedia` and sync `maxRangeUs` to `VideoTrimBarPresenter`; view-once stashes any typed message and restores it when toggled off.
- Final send applies `VideoTrimTransform` (`videoTrim`, `startTimeUs`, `endTimeUs`, `videoMuted`), preserves item order and per-item captions, and commits the payload; closing an unsent flow cancels pre-uploads and deletes abandoned attachments.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_multicapture_hud_and_tray` — Multi-capture HUD toggling and media tray**: Toggle `MultiCaptureMode` in camera HUD, capture multiple photos/videos into media tray in order, enforce max-selection limit, route single vs multi captures, and delete tray items.
2. **`cp2_video_trim_geometry_and_handles` — Video trim geometry, handle clamping & thumbnails**: `VideoTrimBarPresenter` start/end handle drag lifecycle, minimum duration and max range pull-along clamping via `VideoTrimBarGeometry`, playhead scrubbing, and thumbnail strip decoding/caching.
3. **`cp3_drag_duration_tooltip_and_playback` — Drag duration tooltip & player playback sync**: Live trim handle timestamp tooltip visibility, formatted clock duration & handle offset updates strictly while pressed/dragging, hidden when idle/released/playhead-dragged, and `VideoPlayerCommand` seek/clip/loop sync.
4. **`cp4_transcode_abort_and_error_recovery` — Transcode abort & error recovery**: Initiate transcode on send, abort stuck or user-cancelled transcode operations, preserve trim state and media tray on abort/failure, and handle unavailable transcoding cleanly.
5. **`cp5_multi_item_edit_and_send_commit` — Multi-item editing, state preservation & send commit**: Switch active media item across multi-captured photos and trimmed videos, preserve per-item trim ranges and captions, handle quality/view-once updates, and commit final send payload and cleanup.
