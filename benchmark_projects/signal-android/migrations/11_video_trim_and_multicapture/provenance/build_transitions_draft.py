#!/usr/bin/env python3
"""Build canonical transitions (traceSchemaVersion=2), bindings, and task.json checkpoints for signal-android/11_video_trim_and_multicapture."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

MIGRATION_DIR = Path(__file__).resolve().parents[1]
ROOT = Path(__file__).resolve().parents[5]
TASK_DIR = ROOT / "benchmark_projects" / "signal-android" / "tasks" / "11_video_trim_and_multicapture"
BUILDER = ROOT / "skills" / "testgen-skill" / "scripts" / "build_transition_contract.py"
TASK_ID = "11_video_trim_and_multicapture"

EVIDENCE = {
    "androidProductionFinal": [
        "feature/camera/src/main/java/org/signal/camera/hud/MultiCaptureMode.kt",
        "feature/camera/src/main/java/org/signal/camera/hud/StandardCameraHud.kt",
        "feature/camera/src/main/java/org/signal/camera/CameraScreenViewModel.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/MediaSendFlowViewModel.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/capture/MediaCaptureViewModel.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/MediaEditViewModel.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/MediaEditScreen.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/VideoPlayerCommand.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBar.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBarPresenter.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBarGeometry.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBarState.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBarEvents.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoTrimBarAction.kt",
        "feature/media-send/src/main/java/org/signal/mediasend/screens/edit/video/trim/VideoThumbnailRepository.kt",
        "lib/video/src/main/java/org/signal/video/VideoPlayer.java",
        "lib/video/src/main/java/org/thoughtcrime/securesms/video/StreamingTranscoder.java",
        "lib/video/src/main/java/org/thoughtcrime/securesms/video/videoconverter/MediaConverter.java",
        "lib/video/src/main/java/org/thoughtcrime/securesms/video/videoconverter/VideoTrackConverter.java",
        "lib/video/src/main/java/org/thoughtcrime/securesms/video/videoconverter/exceptions/TranscodeAbortedException.kt",
    ],
    "upstreamCommits": ["00723703320", "6bff7a4bf24", "4f579848025", "63f876b9b99"],
}

CHECKPOINT_DEFS = [
    {
        "checkpointId": "cp1_multicapture_hud_and_tray",
        "order": 1,
        "title": "Multi-capture HUD toggling and media tray",
        "description": "Toggle MultiCaptureMode in camera HUD, capture multiple photos/videos into media tray in order, enforce max-selection limit, route single vs multi captures, and delete tray items.",
    },
    {
        "checkpointId": "cp2_video_trim_geometry_and_handles",
        "order": 2,
        "title": "Video trim geometry, handle clamping & thumbnails",
        "description": "VideoTrimBarPresenter start/end handle drag lifecycle, minimum duration and max range pull-along clamping via VideoTrimBarGeometry, playhead scrubbing, and thumbnail strip decoding/caching.",
    },
    {
        "checkpointId": "cp3_drag_duration_tooltip_and_playback",
        "order": 3,
        "title": "Drag duration tooltip & player playback sync",
        "description": "Live trim handle timestamp tooltip visibility, formatted clock duration & handle offset updates strictly while pressed/dragging, hidden when idle/released/playhead-dragged, and VideoPlayerCommand seek/clip/loop sync.",
    },
    {
        "checkpointId": "cp4_transcode_abort_and_error_recovery",
        "order": 4,
        "title": "Transcode abort & error recovery",
        "description": "Initiate transcode on send, abort stuck or user-cancelled transcode operations, preserve trim state and media tray on abort/failure, and handle unavailable transcoding cleanly.",
    },
    {
        "checkpointId": "cp5_multi_item_edit_and_send_commit",
        "order": 5,
        "title": "Multi-item editing, state preservation & send commit",
        "description": "Switch active media item across multi-captured photos and trimmed videos, preserve per-item trim ranges and captions, handle quality/view-once updates, and commit final send payload and cleanup.",
    },
]

P1 = "content://media/photo/1"
P2 = "content://media/photo/2"
P3 = "content://media/photo/3"
V1 = "content://media/video/1"
V2 = "content://media/video/2"


def ev(name: str, **fields: object) -> dict:
    return {"name": name, **fields}


def seq(*steps: dict) -> dict:
    return {"name": "sequence", "steps": list(steps)}


def photo_media(uri: str, size: int = 2048, width: int = 1080, height: int = 1920) -> dict:
    return {
        "uri": uri,
        "contentType": "image/jpeg",
        "size": size,
        "durationMs": 0,
        "width": width,
        "height": height,
    }


def video_media(uri: str, duration_ms: int = 10000, size: int = 4_000_000, width: int = 1280, height: int = 720) -> dict:
    return {
        "uri": uri,
        "contentType": "video/mp4",
        "size": size,
        "durationMs": duration_ms,
        "width": width,
        "height": height,
    }


def video_fixture(
    duration_us: int = 10_000_000,
    size_bytes: int = 4_000_000,
    transcode_required: bool = True,
    transcode_duration_ms: int = 1500,
    worker_stalled: bool = False,
    unblocks_on_force_release: bool = True,
    worker_wedged_on_force_release: bool = False,
    fail_encoding: bool = False,
    decoder_name: str = "OMX.qcom.video.decoder.avc",
    decode_delay_ms: int = 0,
) -> dict:
    return {
        "durationUs": duration_us,
        "sizeBytes": size_bytes,
        "transcodeRequired": transcode_required,
        "transcodeDurationMs": transcode_duration_ms,
        "workerStalled": worker_stalled,
        "unblocksOnForceRelease": unblocks_on_force_release,
        "workerWedgedOnForceRelease": worker_wedged_on_force_release,
        "failEncoding": fail_encoding,
        "decoderName": decoder_name,
        "decodeDelayMs": decode_delay_ms,
    }


def base_given(
    is_camera_first: bool = False,
    max_selection: int = 32,
    sent_media_quality: str = "STANDARD",
    video_transcode_available: bool = True,
    standard_max_duration_sec: int = 900,
    high_max_duration_sec: int = 360,
    is_pre_upload_enabled: bool = False,
    recipient_id: int | None = 1,
    videos: dict | None = None,
    blobs: dict | None = None,
) -> dict:
    g: dict = {
        "isCameraFirst": is_camera_first,
        "maxSelection": max_selection,
        "sentMediaQuality": sent_media_quality,
        "videoTranscodeAvailable": video_transcode_available,
        "standardMaxDurationSec": standard_max_duration_sec,
        "highMaxDurationSec": high_max_duration_sec,
        "isPreUploadEnabled": is_pre_upload_enabled,
        "videos": videos or {},
        "blobs": blobs or {},
    }
    if recipient_id is not None:
        g["recipientId"] = recipient_id
    return g


def case(
    index: int,
    key: str,
    checkpoint_id: str,
    area: str,
    given: dict,
    event: dict,
    state: dict,
    effects: list[dict],
    absent_effects: list[str] | None = None,
    invariants: list[str] | None = None,
) -> dict:
    expected: dict = {"state": state, "effects": effects}
    if absent_effects is not None:
        expected["absentEffects"] = absent_effects
    return {
        "caseId": f"vt_{index:03d}_{key}",
        "key": key,
        "checkpointId": checkpoint_id,
        "functionalArea": area,
        "traceSchemaVersion": 2,
        "given": given,
        "event": event,
        "expected": expected,
        "invariants": invariants or [],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


def build_cases() -> list[dict]:
    cases: list[dict] = []

    # ------------------------------------------------------------------
    # CP1: Multi-capture HUD toggling and media tray (6 cases)
    # ------------------------------------------------------------------
    cases.append(case(
        1,
        "camera_hud_offers_multicapture_off_by_default_and_toggles_on",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True),
        seq(ev("openCamera"), ev("toggleMultiCapture")),
        {
            "currentRoute": "Capture.Camera",
            "camera": {
                "multiCaptureMode": "ON",
                "isMultiCaptureEnabled": True,
                "multiCaptureToggleVisible": True,
                "selectedMediaCount": 0,
            },
        },
        effects=[],
        invariants=["camera HUD exposes MultiCaptureMode.OFF initially and toggles to ON when tapped"],
    ))

    cases.append(case(
        2,
        "single_capture_routes_to_edit_while_multicapture_stays_on_camera",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True),
        seq(
            ev("openCamera"),
            ev("capturePhoto", uri=P1),
            ev("navigateBack"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P2),
        ),
        {
            "currentRoute": "Capture.Camera",
            "camera": {
                "multiCaptureMode": "ON",
                "isMultiCaptureEnabled": True,
                "selectedMediaCount": 1,
                "canDisplayNextButton": True,
            },
            "tray": {
                "count": 1,
                "focusedUri": P2,
                "items": [{"uri": P2, "editorKind": "Image"}],
            },
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "blobDelete", "path": P1},
            {"name": "blobWrite", "path": P2},
        ],
        invariants=["single capture navigates to edit and discards camera-first capture on back, whereas multi-capture keeps camera open"],
    ))

    cases.append(case(
        3,
        "multicapture_burst_photos_and_video_preserve_capture_order_in_tray",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True, videos={V1: video_fixture(duration_us=4_000_000)}),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P1, delayMs=400),
            ev("capturePhoto", uri=P2, delayMs=50),
            ev("setCameraMode", mode="VIDEO"),
            ev("captureVideo", uri=V1, durationMs=4000),
            ev("advanceClock", ms=500),
        ),
        {
            "currentRoute": "Capture.Camera",
            "camera": {
                "multiCaptureMode": "ON",
                "selectedCameraMode": "VIDEO",
                "selectedMediaCount": 3,
                "canDisplayNextButton": True,
            },
            "tray": {
                "count": 3,
                "focusedUri": V1,
                "items": [
                    {"uri": P1, "contentType": "image/jpeg", "editorKind": "Image"},
                    {"uri": P2, "contentType": "image/jpeg", "editorKind": "Image"},
                    {"uri": V1, "contentType": "video/mp4", "editorKind": "VideoTrim", "totalDurationUs": 4_000_000},
                ],
            },
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "blobWrite", "path": P2},
            {"name": "blobWrite", "path": V1},
        ],
        invariants=["captureWriteLock serializes burst captures so tray order matches capture order even when the first photo writes slower"],
    ))

    cases.append(case(
        4,
        "multicapture_toggle_hidden_while_recording_and_next_hidden",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("setCameraMode", mode="VIDEO"),
            ev("startRecording"),
        ),
        {
            "currentRoute": "Capture.Camera",
            "camera": {
                "multiCaptureMode": "ON",
                "isMultiCaptureEnabled": True,
                "isRecording": True,
                "multiCaptureToggleVisible": False,
                "canDisplayNextButton": False,
            },
        },
        effects=[],
        invariants=["multi-capture toggle and next button are hidden while video recording is active"],
    ))

    cases.append(case(
        5,
        "multicapture_enforces_max_selection_limit_and_shows_snackbar",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True, max_selection=2),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P1),
            ev("capturePhoto", uri=P2),
            ev("capturePhoto", uri=P3),
        ),
        {
            "currentRoute": "Capture.Camera",
            "tray": {
                "count": 2,
                "maxSelection": 2,
                "isSelectionRejected": True,
                "items": [{"uri": P1}, {"uri": P2}],
            },
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "blobWrite", "path": P2},
            {"name": "blobWrite", "path": P3},
            {"name": "snackbar", "message": "MediaSendViewModel__too_many_items_selected", "args": []},
        ],
        invariants=["captures beyond maxSelection are rejected with TooManyItems snackbar without overflowing selectedMedia"],
    ))

    cases.append(case(
        6,
        "multicapture_next_opens_edit_and_tray_delete_shifts_focus",
        "cp1_multicapture_hud_and_tray",
        "multicapture_hud_and_tray",
        base_given(is_camera_first=True, videos={V1: video_fixture(duration_us=6_000_000)}),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P1),
            ev("setCameraMode", mode="VIDEO"),
            ev("captureVideo", uri=V1, durationMs=6000),
            ev("setCameraMode", mode="PHOTO"),
            ev("capturePhoto", uri=P2),
            ev("cameraNext"),
            ev("focusMedia", uri=V1),
            ev("removeMedia", uri=V1),
        ),
        {
            "currentRoute": "Edit",
            "tray": {
                "count": 2,
                "focusedUri": P2,
                "items": [{"uri": P1}, {"uri": P2}],
            },
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "blobWrite", "path": V1},
            {"name": "blobWrite", "path": P2},
            {"name": "blobDelete", "path": V1},
        ],
        invariants=["removing focused middle tray item deletes its blob and shifts focus to adjacent item"],
    ))

    # ------------------------------------------------------------------
    # CP2: Video trim geometry, handle clamping & thumbnails (6 cases)
    # ------------------------------------------------------------------
    cases.append(case(
        7,
        "trim_bar_measures_strip_decodes_thumbnails_and_learns_duration",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(videos={V1: video_fixture(duration_us=10_000_000, decode_delay_ms=100)}),
        seq(
            ev("openEdit", media=[video_media(V1, duration_ms=0)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("advanceClock", ms=200),
        ),
        {
            "currentRoute": "Edit",
            "edit": {
                "timelineVisible": True,
                "trimBar": {
                    "source": V1,
                    "durationUs": 10_000_000,
                    "startUs": 0,
                    "endUs": 10_000_000,
                    "isTrimmed": False,
                    "decodedThumbnailCount": 9,
                    "totalThumbnailSlots": 9,
                },
            },
        },
        effects=[{"name": "thumbnailDecode", "uri": V1, "count": 9}],
        invariants=["measuring a 380x40 strip yields 9 square thumbnail slots and updates duration once extracted"],
    ))

    cases.append(case(
        8,
        "start_and_end_handle_drag_lifecycle_updates_trim_and_commits_on_release",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, duration_ms=10000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", deltaPx=-136),
            ev("endDrag"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
        ),
        {
            "tray": {
                "items": [
                    {
                        "uri": V1,
                        "isDurationEdited": True,
                        "startTimeUs": 2_000_000,
                        "endTimeUs": 6_000_000,
                    }
                ]
            },
            "edit": {
                "trimBar": {
                    "durationUs": 10_000_000,
                    "startUs": 2_000_000,
                    "endUs": 6_000_000,
                    "isTrimmed": True,
                    "isDragging": False,
                    "activeDrag": None,
                }
            },
        },
        effects=[{"name": "thumbnailDecode", "uri": V1, "count": 9}],
        invariants=["pixel delta on a 340px strip maps linearly to microseconds and commits trimmed bounds on DragEnded"],
    ))

    cases.append(case(
        9,
        "handle_drag_clamps_to_minimum_500ms_range",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, duration_ms=10000)]),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=4_000_000),
            ev("endDrag"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=9_000_000),
            ev("endDrag"),
        ),
        {
            "edit": {
                "trimBar": {
                    "startUs": 3_500_000,
                    "endUs": 4_000_000,
                    "isTrimmed": True,
                }
            }
        },
        effects=[],
        invariants=["dragging start handle past end handle stops at MINIMUM_RANGE_US (500,000 us)"],
    ))

    cases.append(case(
        10,
        "max_range_pulls_opposite_handle_along_on_start_and_end_drag",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(
            sent_media_quality="HIGH",
            high_max_duration_sec=5,
            videos={V1: video_fixture(duration_us=20_000_000)},
        ),
        seq(
            ev("openEdit", media=[video_media(V1, duration_ms=20000)]),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=12_000_000),
            ev("endDrag"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
        ),
        {
            "edit": {
                "trimBar": {
                    "startUs": 2_000_000,
                    "endUs": 7_000_000,
                    "maxRangeUs": 5_000_000,
                    "isTrimmed": True,
                }
            },
            "tray": {
                "items": [{"uri": V1, "startTimeUs": 2_000_000, "endTimeUs": 7_000_000, "maxDurationUs": 5_000_000}]
            },
        },
        effects=[{"name": "snackbar", "message": "MediaSendViewModel__video_trimmed_to_fit", "args": []}],
        invariants=["dragging either handle past maxRangeUs pulls the opposite handle along while preserving maxRangeUs span"],
    ))

    cases.append(case(
        11,
        "playhead_scrub_and_tap_clamp_within_trimmed_selection",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, duration_ms=10000)]),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=5_000_000),
            ev("endDrag"),
            ev("startDrag", target="PLAYHEAD"),
            ev("dragPlayhead", positionUs=3_000_000),
            ev("endDrag"),
            ev("tapPlayhead", positionUs=9_000_000),
        ),
        {
            "edit": {
                "trimBar": {
                    "startUs": 2_000_000,
                    "endUs": 5_000_000,
                    "playheadUs": 5_000_000,
                    "isDragging": False,
                },
                "player": {
                    "uri": V1,
                    "playbackPositionUs": 5_000_000,
                },
            }
        },
        effects=[
            {"name": "playerCommand", "uri": V1, "type": "PositionDrag", "positionUs": 3_000_000},
            {"name": "playerCommand", "uri": V1, "type": "EndPositionDrag", "positionUs": 3_000_000},
            {"name": "playerCommand", "uri": V1, "type": "EndPositionDrag", "positionUs": 5_000_000},
        ],
        invariants=["playhead drags and taps clamp to [startUs, endUs] and emit VideoPlayerCommand seeks"],
    ))

    cases.append(case(
        12,
        "thumbnail_preloading_and_lru_cache_reuses_decoded_strips_without_redecode",
        "cp2_video_trim_geometry_and_handles",
        "video_trim_geometry_and_handles",
        base_given(videos={
            V1: video_fixture(duration_us=8_000_000),
            V2: video_fixture(duration_us=12_000_000),
        }),
        seq(
            ev("openEdit", media=[video_media(V1, 8000), photo_media(P1), photo_media(P2), video_media(V2, 12000)]),
            ev("measureTrimBar", widthPx=200, heightPx=40),
            ev("focusMedia", uri=P2),
            ev("focusMedia", uri=V1),
        ),
        {
            "edit": {
                "trimBar": {
                    "source": V1,
                    "decodedThumbnailCount": 4,
                    "totalThumbnailSlots": 4,
                    "cachedStripUris": [V1, V2],
                }
            }
        },
        effects=[
            {"name": "thumbnailDecode", "uri": V1, "count": 4},
            {"name": "thumbnailDecode", "uri": V2, "count": 4},
        ],
        invariants=["revisiting a previously decoded video reuses its LRU-cached thumbnail strip without triggering another decode"],
    ))

    # ------------------------------------------------------------------
    # CP3: Drag duration tooltip & player playback sync (5 cases)
    # ------------------------------------------------------------------
    cases.append(case(
        13,
        "pressing_trim_handle_shows_formatted_tooltip_at_handle_offset",
        "cp3_drag_duration_tooltip_and_playback",
        "drag_duration_tooltip_and_playback",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=6_400_000),
            ev("endDrag"),
            ev("pressHandle", target="END"),
        ),
        {
            "edit": {
                "sizeHintText": "0:06 • 902 KB",
                "trimBar": {
                    "endUs": 6_400_000,
                    "pressedHandle": "END",
                    "lastPressedHandle": "END",
                    "tooltip": {
                        "visible": True,
                        "handle": "END",
                        "formattedTime": "0:06",
                        "trimmedDurationFormatted": "0:06",
                        "handleCenterX": 247.6,
                    },
                },
            }
        },
        effects=[{"name": "thumbnailDecode", "uri": V1, "count": 9}],
        invariants=["pressing END handle shows floating clock timestamp at endHandleCenter(xFor(endUs))"],
    ))

    cases.append(case(
        14,
        "releasing_handle_hides_tooltip_while_keeping_last_pressed_handle",
        "cp3_drag_duration_tooltip_and_playback",
        "drag_duration_tooltip_and_playback",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("pressHandle", target="START"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_500_000),
            ev("endDrag"),
            ev("releaseHandle"),
        ),
        {
            "edit": {
                "trimBar": {
                    "startUs": 2_500_000,
                    "pressedHandle": None,
                    "lastPressedHandle": "START",
                    "tooltip": {
                        "visible": False,
                        "handle": None,
                        "trimmedDurationFormatted": "0:07",
                    },
                }
            }
        },
        effects=[{"name": "thumbnailDecode", "uri": V1, "count": 9}],
        invariants=["releasing handle hides tooltip (pressedHandle=null) while preserving lastPressedHandle for fade-out"],
    ))

    cases.append(case(
        15,
        "dragging_playhead_does_not_show_tooltip_and_preserves_last_pressed_handle",
        "cp3_drag_duration_tooltip_and_playback",
        "drag_duration_tooltip_and_playback",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("pressHandle", target="START"),
            ev("releaseHandle"),
            ev("pressHandle", target="PLAYHEAD"),
            ev("startDrag", target="PLAYHEAD"),
            ev("dragPlayhead", positionUs=4_000_000),
        ),
        {
            "edit": {
                "trimBar": {
                    "activeDrag": "PLAYHEAD",
                    "playheadUs": 4_000_000,
                    "pressedHandle": None,
                    "lastPressedHandle": "START",
                    "tooltip": {
                        "visible": False,
                        "handle": None,
                    },
                }
            }
        },
        effects=[
            {"name": "thumbnailDecode", "uri": V1, "count": 9},
            {"name": "playerCommand", "uri": V1, "type": "PositionDrag", "positionUs": 4_000_000},
        ],
        invariants=["pressing or dragging PLAYHEAD never activates handle tooltip or overwrites lastPressedHandle"],
    ))

    cases.append(case(
        16,
        "host_playback_updates_ignored_mid_drag_so_tooltip_stays_locked_to_drag",
        "cp3_drag_duration_tooltip_and_playback",
        "drag_duration_tooltip_and_playback",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("pressHandle", target="END"),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=6_000_000),
            ev("playbackPosition", uri=V1, positionUs=3_000_000),
        ),
        {
            "edit": {
                "trimBar": {
                    "activeDrag": "END",
                    "endUs": 6_000_000,
                    "playheadUs": 0,
                    "pressedHandle": "END",
                    "tooltip": {
                        "visible": True,
                        "handle": "END",
                        "formattedTime": "0:06",
                    },
                }
            }
        },
        effects=[{"name": "thumbnailDecode", "uri": V1, "count": 9}],
        invariants=["while a handle drag is active, host playback position updates are ignored"],
    ))

    cases.append(case(
        17,
        "trim_commit_clips_player_and_playback_loops_within_trimmed_range",
        "cp3_drag_duration_tooltip_and_playback",
        "drag_duration_tooltip_and_playback",
        base_given(videos={V1: video_fixture(duration_us=10_000_000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=5_000_000),
            ev("endDrag"),
            ev("playerLoopTick", uri=V1, deltaMs=4000),
        ),
        {
            "edit": {
                "trimBar": {
                    "startUs": 2_000_000,
                    "endUs": 5_000_000,
                    "playheadUs": 3_000_000,
                },
                "player": {
                    "uri": V1,
                    "clippedStartUs": 2_000_000,
                    "clippedEndUs": 5_000_000,
                    "playbackPositionUs": 3_000_000,
                },
            }
        },
        effects=[],
        invariants=["committed trim clips VideoPlayer to [startTimeUs, endTimeUs] and playback loops inside that clipped range"],
    ))

    # ------------------------------------------------------------------
    # CP4: Transcode abort & error recovery (6 cases)
    # ------------------------------------------------------------------
    cases.append(case(
        18,
        "user_cancels_running_transcode_aborts_and_preserves_trim_and_tray",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(videos={V1: video_fixture(duration_us=10_000_000, transcode_duration_ms=4000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=1000),
            ev("abortTranscode"),
            ev("advanceClock", ms=1500),
        ),
        {
            "currentRoute": "Edit",
            "tray": {
                "count": 1,
                "items": [{"uri": V1, "isDurationEdited": True, "startTimeUs": 2_000_000, "endTimeUs": 10_000_000}],
            },
            "edit": {
                "isSending": False,
                "isSent": False,
                "trimBar": {"startUs": 2_000_000, "endUs": 10_000_000},
            },
            "transcode": {
                "status": "aborted",
                "abortReason": "cancelled",
            },
        },
        effects=[
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeAborted", "uri": V1, "reason": "cancelled"},
            {"name": "tempFileDeleted", "uri": V1},
            {"name": "snackbar", "message": "MediaSendViewModel__error_sending_media", "args": []},
        ],
        absent_effects=["sendCommitted"],
        invariants=["cancelling a running transcode aborts via TranscoderCancelationSignal, cleans temp output, and preserves trim and tray"],
    ))

    cases.append(case(
        19,
        "stalled_transcode_watchdog_force_releases_codecs_and_aborts_after_30s",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(videos={V1: video_fixture(duration_us=10_000_000, worker_stalled=True, unblocks_on_force_release=True)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=6_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=32000),
        ),
        {
            "currentRoute": "Edit",
            "tray": {
                "count": 1,
                "items": [{"uri": V1, "isDurationEdited": True, "startTimeUs": 0, "endTimeUs": 6_000_000}],
            },
            "edit": {
                "isSending": False,
                "isSent": False,
                "trimBar": {"startUs": 0, "endUs": 6_000_000},
            },
            "transcode": {
                "status": "aborted",
                "forceReleased": True,
                "abandonedWorker": False,
            },
        },
        effects=[
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeForceRelease", "uri": V1},
            {"name": "transcodeAborted", "uri": V1},
            {"name": "tempFileDeleted", "uri": V1},
            {"name": "snackbar", "message": "MediaSendViewModel__error_sending_media", "args": []},
        ],
        absent_effects=["sendCommitted"],
        invariants=["MediaConverter watchdog force-releases wedged codecs after 30s stall and aborts without hanging"],
    ))

    cases.append(case(
        20,
        "wedged_worker_past_abort_grace_is_abandoned_without_decoder_retry",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(videos={
            V1: video_fixture(
                duration_us=10_000_000,
                worker_stalled=True,
                unblocks_on_force_release=False,
                worker_wedged_on_force_release=True,
                decoder_name="OMX.test.dec",
            )
        }),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("commitSend"),
            ev("advanceClock", ms=1000),
            ev("abortTranscode"),
            ev("advanceClock", ms=13000),
        ),
        {
            "currentRoute": "Edit",
            "edit": {"isSending": False, "isSent": False},
            "transcode": {
                "status": "aborted",
                "forceReleased": True,
                "abandonedWorker": True,
            },
        },
        effects=[
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeForceRelease", "uri": V1},
            {"name": "transcodeAborted", "uri": V1, "reason": "cancelled (worker abandoned)"},
            {"name": "tempFileDeleted", "uri": V1},
            {"name": "snackbar", "message": "MediaSendViewModel__error_sending_media", "args": []},
        ],
        absent_effects=["transcodeRetryDecoder", "sendCommitted"],
        invariants=["TranscodeAbortedException abandons wedged worker after ABORT_GRACE_MS and never triggers mid-stream decoder retry"],
    ))

    cases.append(case(
        21,
        "aborted_transcode_allows_adjusting_trim_and_retrying_send_to_succeed",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(videos={V1: video_fixture(duration_us=10_000_000, transcode_duration_ms=3000)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=7_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=1000),
            ev("abortTranscode"),
            ev("advanceClock", ms=1500),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=1_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=4000),
        ),
        {
            "edit": {
                "isSending": False,
                "isSent": True,
                "trimBar": {"startUs": 1_000_000, "endUs": 7_000_000},
            },
            "tray": {
                "items": [{"uri": V1, "startTimeUs": 1_000_000, "endTimeUs": 7_000_000}]
            },
            "transcode": {"status": "succeeded"},
        },
        effects=[
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeAborted", "uri": V1, "reason": "cancelled"},
            {"name": "tempFileDeleted", "uri": V1},
            {"name": "snackbar", "message": "MediaSendViewModel__error_sending_media", "args": []},
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeComplete", "uri": V1},
            {"name": "sendCommitted"},
        ],
        invariants=["after aborting transcode, user can adjust trim handles and retry send cleanly"],
    ))

    cases.append(case(
        22,
        "encoding_failure_preserves_tray_and_surfaces_error_without_dropping_edits",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(videos={V1: video_fixture(duration_us=10_000_000, fail_encoding=True)}),
        seq(
            ev("openEdit", media=[video_media(V1, 10000)]),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=3_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=2000),
        ),
        {
            "currentRoute": "Edit",
            "edit": {
                "isSending": False,
                "isSent": False,
                "trimBar": {"startUs": 3_000_000, "endUs": 10_000_000},
            },
            "tray": {
                "count": 1,
                "items": [{"uri": V1, "isDurationEdited": True, "startTimeUs": 3_000_000, "endTimeUs": 10_000_000}],
            },
            "transcode": {"status": "failed"},
        },
        effects=[
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeFailed", "uri": V1},
            {"name": "tempFileDeleted", "uri": V1},
            {"name": "snackbar", "message": "MediaSendViewModel__error_sending_media", "args": []},
        ],
        absent_effects=["sendCommitted"],
        invariants=["non-retryable encoding failure cleans temp file, surfaces error snackbar, and preserves trim state in Edit"],
    ))

    cases.append(case(
        23,
        "unavailable_transcoding_disables_trim_timeline_and_sends_untrimmed",
        "cp4_transcode_abort_and_error_recovery",
        "transcode_abort_and_error_recovery",
        base_given(
            is_camera_first=True,
            video_transcode_available=False,
            videos={V1: video_fixture(duration_us=10_000_000, size_bytes=1_000_000)},
        ),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("setCameraMode", mode="VIDEO"),
            ev("captureVideo", uri=V1, durationMs=10000, size=1_000_000),
            ev("cameraNext"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("commitSend"),
            ev("advanceClock", ms=1000),
        ),
        {
            "camera": {"multiCaptureMode": "ON"},
            "edit": {
                "timelineVisible": False,
                "sizeHintText": None,
                "isSent": True,
            },
            "tray": {
                "items": [{"uri": V1, "isDurationEdited": False, "startTimeUs": 0, "endTimeUs": 10_000_000}]
            },
            "transcode": {"status": "skipped"},
        },
        effects=[
            {"name": "blobWrite", "path": V1},
            {"name": "sendCommitted"},
        ],
        absent_effects=["transcodeStart"],
        invariants=["when video transcode is unavailable, trim timeline and size hint are hidden, trim edits are ignored, and video sends untrimmed"],
    ))

    # ------------------------------------------------------------------
    # CP5: Multi-item editing, state preservation & send commit (5 cases)
    # ------------------------------------------------------------------
    cases.append(case(
        24,
        "switching_between_trimmed_videos_and_photo_preserves_per_item_trim_ranges",
        "cp5_multi_item_edit_and_send_commit",
        "multi_item_edit_and_send_commit",
        base_given(videos={
            V1: video_fixture(duration_us=10_000_000),
            V2: video_fixture(duration_us=15_000_000),
        }),
        seq(
            ev("openEdit", media=[video_media(V1, 10000), photo_media(P1), video_media(V2, 15000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("focusMedia", uri=P1),
            ev("focusMedia", uri=V2),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=9_000_000),
            ev("endDrag"),
            ev("focusMedia", uri=V1),
        ),
        {
            "tray": {
                "focusedUri": V1,
                "items": [
                    {"uri": V1, "isDurationEdited": True, "startTimeUs": 2_000_000, "endTimeUs": 10_000_000},
                    {"uri": P1, "editorKind": "Image"},
                    {"uri": V2, "isDurationEdited": True, "startTimeUs": 0, "endTimeUs": 9_000_000},
                ],
            },
            "edit": {
                "timelineVisible": True,
                "trimBar": {"source": V1, "startUs": 2_000_000, "endUs": 10_000_000, "durationUs": 10_000_000},
            },
        },
        effects=[
            {"name": "thumbnailDecode", "uri": V1, "count": 9},
            {"name": "thumbnailDecode", "uri": V2, "count": 9},
        ],
        invariants=["switching focus across videos and photos restores each video's saved trim range"],
    ))

    cases.append(case(
        25,
        "switching_source_mid_drag_finishes_outgoing_video_trim_cleanly",
        "cp5_multi_item_edit_and_send_commit",
        "multi_item_edit_and_send_commit",
        base_given(videos={
            V1: video_fixture(duration_us=10_000_000),
            V2: video_fixture(duration_us=12_000_000),
        }),
        seq(
            ev("openEdit", media=[video_media(V1, 10000), video_media(V2, 12000)]),
            ev("measureTrimBar", widthPx=380, heightPx=40),
            ev("startDrag", target="END"),
            ev("dragHandle", target="END", positionUs=6_000_000),
            ev("focusMedia", uri=V2),
        ),
        {
            "tray": {
                "focusedUri": V2,
                "items": [
                    {"uri": V1, "isDurationEdited": True, "startTimeUs": 0, "endTimeUs": 6_000_000},
                    {"uri": V2, "isDurationEdited": False, "startTimeUs": 0, "endTimeUs": 12_000_000},
                ],
            },
            "edit": {
                "trimBar": {
                    "source": V2,
                    "isDragging": False,
                    "activeDrag": None,
                    "startUs": 0,
                    "endUs": 12_000_000,
                }
            },
        },
        effects=[
            {"name": "thumbnailDecode", "uri": V1, "count": 9},
            {"name": "thumbnailDecode", "uri": V2, "count": 9},
        ],
        invariants=["SourceChanged while dragging finishes the outgoing video's drag and unlocks interaction"],
    ))

    cases.append(case(
        26,
        "quality_switch_reclamps_videos_and_view_once_stashes_and_restores_message",
        "cp5_multi_item_edit_and_send_commit",
        "multi_item_edit_and_send_commit",
        base_given(
            sent_media_quality="STANDARD",
            standard_max_duration_sec=10,
            high_max_duration_sec=5,
            videos={V1: video_fixture(duration_us=20_000_000)},
        ),
        seq(
            ev("openEdit", media=[video_media(V1, 20000), photo_media(P1)]),
            ev("setMessage", text="Trip highlight"),
            ev("toggleViewOnce"),
            ev("setMediaQuality", quality="HIGH"),
            ev("toggleViewOnce"),
        ),
        {
            "edit": {
                "sentMediaQuality": "HIGH",
                "isViewOnceEnabled": False,
                "message": "Trip highlight",
                "trimBar": {
                    "startUs": 0,
                    "endUs": 5_000_000,
                    "maxRangeUs": 5_000_000,
                },
            },
            "tray": {
                "items": [
                    {"uri": V1, "isDurationEdited": True, "endTimeUs": 5_000_000, "maxDurationUs": 5_000_000},
                    {"uri": P1},
                ]
            },
        },
        effects=[
            {"name": "snackbar", "message": "MediaSendViewModel__video_trimmed_to_fit", "args": []},
            {"name": "toast", "message": "MediaSendViewModel__video_set_to_view_once"},
            {"name": "toast", "message": "MediaReviewFragment__items_set_to_high_quality"},
            {"name": "snackbar", "message": "MediaSendViewModel__video_trimmed_to_fit", "args": []},
        ],
        invariants=["switching quality re-clamps videos and updates VideoTrimBar maxRangeUs; toggling view-once off restores stashed message"],
    ))

    cases.append(case(
        27,
        "multicapture_mixed_items_preserve_captions_trim_mute_and_commit_send_payload",
        "cp5_multi_item_edit_and_send_commit",
        "multi_item_edit_and_send_commit",
        base_given(
            is_camera_first=True,
            recipient_id=42,
            is_pre_upload_enabled=True,
            videos={V1: video_fixture(duration_us=10_000_000)},
        ),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P1),
            ev("setCameraMode", mode="VIDEO"),
            ev("captureVideo", uri=V1, durationMs=10000),
            ev("cameraNext"),
            ev("setItemCaption", uri=P1, caption="Sunset"),
            ev("focusMedia", uri=V1),
            ev("setItemCaption", uri=V1, caption="Waves"),
            ev("startDrag", target="START"),
            ev("dragHandle", target="START", positionUs=2_000_000),
            ev("endDrag"),
            ev("toggleVideoMuted"),
            ev("setMessage", text="Beach trip"),
            ev("reorderMedia", fromIndex=1, toIndex=0),
            ev("commitSend"),
            ev("advanceClock", ms=2000),
        ),
        {
            "edit": {"isSent": True, "isSending": False, "message": "Beach trip"},
            "tray": {
                "items": [
                    {
                        "uri": V1,
                        "caption": "Waves",
                        "isDurationEdited": True,
                        "startTimeUs": 2_000_000,
                        "endTimeUs": 10_000_000,
                        "isMuted": True,
                    },
                    {"uri": P1, "caption": "Sunset"},
                ]
            },
            "transcode": {"status": "succeeded"},
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "preUploadStart", "uri": P1},
            {"name": "blobWrite", "path": V1},
            {"name": "preUploadStart", "uri": V1},
            {"name": "preUploadCancel", "uri": V1},
            {"name": "toast", "message": "MediaSendViewModel__video_will_be_sent_without_audio"},
            {"name": "transcodeStart", "uri": V1},
            {"name": "transcodeComplete", "uri": V1},
            {
                "name": "sendCommitted",
                "message": "Beach trip",
                "items": [
                    {"uri": V1, "caption": "Waves", "videoTrim": True, "startTimeUs": 2_000_000, "endTimeUs": 10_000_000, "videoMuted": True},
                    {"uri": P1, "caption": "Sunset", "videoTrim": False},
                ],
            },
        ],
        invariants=["multi-captured items preserve per-item captions, trim/mute transforms, and reordered display order in final send payload"],
    ))

    cases.append(case(
        28,
        "closing_unsent_flow_cancels_preuploads_and_deletes_abandoned_attachments",
        "cp5_multi_item_edit_and_send_commit",
        "multi_item_edit_and_send_commit",
        base_given(
            is_camera_first=True,
            recipient_id=42,
            is_pre_upload_enabled=True,
            videos={V1: video_fixture(duration_us=8_000_000)},
        ),
        seq(
            ev("openCamera"),
            ev("toggleMultiCapture"),
            ev("capturePhoto", uri=P1),
            ev("setCameraMode", mode="VIDEO"),
            ev("captureVideo", uri=V1, durationMs=8000),
            ev("cameraNext"),
            ev("closeFlow"),
        ),
        {
            "currentRoute": "Closed",
            "edit": {"isSent": False, "isSending": False},
        },
        effects=[
            {"name": "blobWrite", "path": P1},
            {"name": "preUploadStart", "uri": P1},
            {"name": "blobWrite", "path": V1},
            {"name": "preUploadStart", "uri": V1},
            {"name": "preUploadCancel", "uri": P1},
            {"name": "preUploadCancel", "uri": V1},
            {"name": "deleteAbandonedAttachments"},
            {"name": "closeScreen"},
        ],
        absent_effects=["sendCommitted"],
        invariants=["closing an unsent multi-capture flow cancels all pre-uploads and deletes abandoned attachments"],
    ))

    return cases


def build_checkpoints(cases: list[dict]) -> list[dict]:
    by_cp: dict[str, list[str]] = {}
    for c in cases:
        by_cp.setdefault(c["checkpointId"], []).append(c["caseId"])
    return [{**cp, "caseIds": by_cp.get(cp["checkpointId"], [])} for cp in CHECKPOINT_DEFS]


UI_ACTIONS = {
    "openCamera": {"type": "click", "targetId": "camera_open_btn"},
    "toggleMultiCapture": {"type": "click", "targetId": "camera_multicapture_toggle"},
    "setCameraMode": {"type": "click", "targetId": "camera_mode_{mode}"},
    "startRecording": {"type": "click", "targetId": "camera_start_recording_btn"},
    "capturePhoto": {"type": "click", "targetId": "camera_capture_photo_btn"},
    "captureVideo": {"type": "click", "targetId": "camera_capture_video_btn"},
    "cameraNext": {"type": "click", "targetId": "camera_next_btn"},
    "focusMedia": {"type": "click", "targetId": "tray_item_focus_{uri}"},
    "removeMedia": {"type": "click", "targetId": "tray_item_remove_{uri}"},
    "reorderMedia": {"type": "click", "targetId": "tray_reorder_{fromIndex}_to_{toIndex}"},
    "navigateBack": {"type": "key", "keyCode": "BACK"},
    "setItemCaption": {"type": "inputText", "targetId": "tray_item_caption_input_{uri}", "field": "caption"},
    "setMessage": {"type": "inputText", "targetId": "edit_message_input", "field": "text"},
    "toggleViewOnce": {"type": "click", "targetId": "edit_view_once_toggle"},
    "setMediaQuality": {"type": "click", "targetId": "edit_quality_{quality}"},
    "toggleVideoMuted": {"type": "click", "targetId": "edit_video_mute_toggle"},
    "pressHandle": {"type": "click", "targetId": "trim_press_handle_{target}"},
    "releaseHandle": {"type": "click", "targetId": "trim_release_handle_btn"},
    "commitSend": {"type": "click", "targetId": "edit_send_btn"},
    "abortTranscode": {"type": "click", "targetId": "edit_abort_transcode_btn"},
    "closeFlow": {"type": "click", "targetId": "flow_close_btn"},
}


def main() -> int:
    cases = build_cases()
    checkpoints = build_checkpoints(cases)
    draft = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "owner": "evaluator",
        "description": "Signal video trim bar, multi-capture camera flow, and transcode abort, v8.30.3 -> v8.32.0",
        "checkpoints": checkpoints,
        "cases": cases,
    }
    draft_path = Path(__file__).resolve().parent / "transitions.draft.json"
    draft_path.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    canonical_path = MIGRATION_DIR / "canonical" / "transitions.json"
    canonical_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, str(BUILDER), "--input", str(draft_path), "--output", str(canonical_path)], check=True)

    canonical = json.loads(canonical_path.read_text(encoding="utf-8"))
    TASK_DIR.mkdir(parents=True, exist_ok=True)
    (TASK_DIR / "transitions.json").write_text(json.dumps(canonical, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    android_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "android",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "applicationId": "org.thoughtcrime.securesms.benchmark.videotrim",
        "ownerClass": "org.thoughtcrime.securesms.benchmark.VideoTrimSendOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": UI_ACTIONS,
        "checkpoints": canonical["checkpoints"],
        "cases": canonical["cases"],
    }
    android_path = MIGRATION_DIR / "android" / "bindings.json"
    android_path.parent.mkdir(parents=True, exist_ok=True)
    android_path.write_text(json.dumps(android_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    arkts_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "arkts",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "bundleName": "org.thoughtcrime.securesms.benchmark.videotrim",
        "ownerClass": "VideoTrimSendOwner",
        "ownerImport": "../benchmark/VideoTrimSendOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": UI_ACTIONS,
        "checkpoints": canonical["checkpoints"],
        "cases": canonical["cases"],
    }
    arkts_path = MIGRATION_DIR / "arkts" / "bindings.json"
    arkts_path.parent.mkdir(parents=True, exist_ok=True)
    arkts_path.write_text(json.dumps(arkts_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    task_json = {
        "schemaVersion": 1,
        "projectId": "signal-android",
        "taskId": TASK_ID,
        "title": "Video trim bar, drag tooltip, multi-capture camera flow, and abortable transcoding",
        "status": "calibrating",
        "android": {
            "repository": "https://github.com/signalapp/Signal-Android.git",
            "baseRef": "v8.30.3",
            "baseCommit": "9a8f9ba79a3218ba2bddab1dabe7d23bae4cbc66",
            "finalRef": "v8.32.0",
            "finalCommit": "db06ef04799796836b773164b49e018f5ec87dc9",
        },
        "functionalAreas": [
            "multicapture_hud_and_tray",
            "video_trim_geometry_and_handles",
            "drag_duration_tooltip_and_playback",
            "transcode_abort_and_error_recovery",
            "multi_item_edit_and_send_commit",
        ],
        "handoff": {
            "requirement": "requirement.md",
            "evidence": "evidence.json",
            "transitions": "transitions.json",
            "integrationContract": "integration_contract.md",
        },
        "publicScenarioCaseIds": [
            "vt_003_multicapture_burst_photos_and_video_preserve_capture_order_in_tray",
            "vt_010_max_range_pulls_opposite_handle_along_on_start_and_end_drag",
            "vt_018_user_cancels_running_transcode_aborts_and_preserves_trim_and_tray",
        ],
        "agentInputPolicy": {
            "revision": 1,
            "publicScenarios": "examples only",
            "hiddenScenarios": len(canonical["cases"]) - 3,
        },
        "construction": "kit-v2: faithful ports of Signal-Android v8.30.3 base and v8.32.0 MultiCaptureMode, StandardCameraHud, CameraScreenViewModel, MediaCaptureViewModel, MediaSendFlowViewModel, MediaEditViewModel, VideoTrimBarPresenter, VideoTrimBarGeometry, VideoThumbnailRepository, VideoPlayerCommand, and watchdog-abortable MediaConverter/StreamingTranscoder with deterministic fixture-backed SDK leaves; ArkTS ports the exact same state machines.",
        "checkpoints": canonical["checkpoints"],
    }
    (TASK_DIR / "task.json").write_text(json.dumps(task_json, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
