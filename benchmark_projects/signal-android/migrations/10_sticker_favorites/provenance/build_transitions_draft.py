#!/usr/bin/env python3
"""Build canonical transitions and platform bindings for signal-android/10_sticker_favorites."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

MIGRATION_DIR = Path(__file__).resolve().parents[1]
ROOT = Path(__file__).resolve().parents[5]
TASK_DIR = ROOT / "benchmark_projects" / "signal-android" / "tasks" / "10_sticker_favorites"
BUILDER = ROOT / "skills" / "testgen-skill" / "scripts" / "build_transition_contract.py"
TASK_ID = "10_sticker_favorites"

PACK_A = "pack-alpha-0001"
KEY_A = "key-alpha-0001"
PACK_B = "pack-beta-0002"
KEY_B = "key-beta-0002"
PACK_C = "pack-gamma-0003"
KEY_C = "key-gamma-0003"
BLESSED_PACK = "fb535407d2f6497ec074df8b9c51dd1d"
BLESSED_KEY = "key-blessed-0001"

EVIDENCE = {
    "androidProductionFinal": [
        "app/src/main/java/org/thoughtcrime/securesms/database/StickerTables.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/preview/StickerFavoriteRepository.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/preview/StickerPreviewViewModel.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/preview/StickerPreviewBottomSheet.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/manage/StickerManagementRepository.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/manage/StickerManagementViewModel.kt",
        "app/src/main/java/org/thoughtcrime/securesms/stickers/manage/StickerManagementActivity.kt",
        "app/src/main/java/org/thoughtcrime/securesms/mediakeyboard/SignalStickerKeyboardRepository.kt",
        "feature/media-keyboard/src/main/java/org/signal/mediakeyboard/data/StickerKeyboardRepository.kt",
        "feature/media-keyboard/src/main/java/org/signal/mediakeyboard/screens/sticker/StickerPageViewModel.kt",
        "app/src/main/java/org/thoughtcrime/securesms/conversation/v2/ConversationFragment.kt",
    ],
    "upstreamCommits": ["c754061f3ed", "83698624b6c", "bd0c2978d8b", "bdf44435055", "649cfd7ea50"],
}


def _pack(pack_id: str, key: str, title: str, author: str = "Signal", installed: int = 1, pos: int = 0, hidden: int = 0, **extra: object) -> dict:
    row: dict = {
        "pack_id": pack_id,
        "pack_key": key,
        "pack_title": title,
        "pack_author": author,
        "installed": installed,
        "position": pos,
        "hidden": hidden,
    }
    row.update(extra)
    return row


def _cover(pack_id: str, file_path: str = "/data/blobs/cover.webp") -> dict:
    return {
        "pack_id": pack_id,
        "sticker_id": 0,
        "cover": 1,
        "emoji": "",
        "content_type": "image/webp",
        "file_path": file_path,
    }


def _sticker(pack_id: str, sticker_id: int, emoji: str, file_path: str, last_used: int = 0, favorited_at: int = 0, **extra: object) -> dict:
    row: dict = {
        "pack_id": pack_id,
        "sticker_id": sticker_id,
        "cover": 0,
        "emoji": emoji,
        "content_type": "image/webp",
        "file_path": file_path,
        "last_used": last_used,
        "favorited_at": favorited_at,
    }
    row.update(extra)
    return row


def _attachment(pack_id: str, pack_key: str, sticker_id: int, emoji: str, data_file: str, _id: int = 1) -> dict:
    return {
        "_id": _id,
        "sticker_pack_id": pack_id,
        "sticker_pack_key": pack_key,
        "sticker_id": sticker_id,
        "sticker_emoji": emoji,
        "content_type": "image/webp",
        "data_file": data_file,
        "quote": 0,
        "transfer_state": 0,
    }


def _base_given(internal: bool = True, multi_device: bool = False) -> dict:
    return {
        "internalUser": internal,
        "isMultiDevice": multi_device,
        "database": {
            "sticker_pack": [
                _pack(PACK_A, KEY_A, "Animals", "Alice", installed=1, pos=0),
                _pack(PACK_B, KEY_B, "Moods", "Bob", installed=1, pos=1),
            ],
            "sticker": [
                _cover(PACK_A, "/data/blobs/cover_a.webp"),
                _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp"),
                _sticker(PACK_A, 2, "🐱", "/data/blobs/a2.webp"),
                _cover(PACK_B, "/data/blobs/cover_b.webp"),
                _sticker(PACK_B, 1, "😀", "/data/blobs/b1.webp"),
            ],
            "attachment": [],
        },
        "blobs": {
            "/data/blobs/cover_a.webp": "covA",
            "/data/blobs/a1.webp": "dataA1",
            "/data/blobs/a2.webp": "dataA2",
            "/data/blobs/cover_b.webp": "covB",
            "/data/blobs/b1.webp": "dataB1",
        },
    }


def ev(name: str, **fields: object) -> dict:
    return {"name": name, **fields}


def seq(*steps: dict) -> dict:
    return {"name": "stickerSequence", "steps": list(steps)}


def case(
    index: int,
    key: str,
    area: str,
    given: dict,
    event: dict,
    state: dict,
    effects: list[dict] | None = None,
    absent_effects: list[str] | None = None,
    invariants: list[str] | None = None,
) -> dict:
    expected: dict = {"state": state}
    if effects is not None:
        expected["effects"] = effects
    if absent_effects is not None:
        expected["absentEffects"] = absent_effects
    return {
        "caseId": f"sf_{index:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "given": given,
        "event": event,
        "expected": expected,
        "invariants": invariants or [],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


def build_cases() -> list[dict]:
    cases: list[dict] = []

    cases.append(case(
        1, "keyboard_opens_favorites_and_skips_empty_favorites_selection", "keyboard_favorites",
        _base_given(),
        ev("openKeyboard"),
        {
            "keyboard": {
                "favoritesEnabled": True,
                "selectedPackId": PACK_A,
                "packs": [
                    {"id": "media-keyboard-favorites", "isEmptyFavorites": True, "stickers": []},
                    {"id": PACK_A, "isEmptyFavorites": False},
                    {"id": PACK_B, "isEmptyFavorites": False},
                ],
            }
        },
        effects=[],
        invariants=["empty favorites section is prepended for internal users while initial selection picks the first non-empty pack"],
    ))

    cases.append(case(
        2, "tapping_empty_favorites_tab_shows_hint_snackbar", "keyboard_favorites",
        _base_given(),
        seq(ev("openKeyboard"), ev("keyboardTapPack", packId="media-keyboard-favorites")),
        {"keyboard": {"favoritesEnabled": True, "selectedPackId": PACK_A}},
        effects=[{"name": "snackbar", "message": "ConversationFragment__press_and_hold_a_sticker_to_add_to_favorites", "args": []}],
        invariants=["tapping empty favorites keeps selectedPackId unchanged and shows the hint snackbar"],
    ))

    cases.append(case(
        3, "non_internal_user_hides_favorites_ui_while_preserving_db_rows", "keyboard_favorites",
        {
            "internalUser": False,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [_cover(PACK_A), _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=500)],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "dataA1"},
        },
        seq(
            ev("openKeyboard"),
            ev("openStickerPreview", packId=PACK_A, packKey=KEY_A, stickerId=1, emoji="🐶"),
        ),
        {
            "keyboard": {"favoritesEnabled": False, "packs": [{"id": PACK_A}]},
            "preview": {"isShowing": True, "shownFavorite": None},
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 1, "favoritedAt": 500, "hasFile": True}],
        },
        effects=[],
        invariants=["non-internal users do not see favorites UI while existing favorite rows remain stored"],
    ))

    cases.append(case(
        4, "keyboard_add_to_favorites_updates_section_and_syncs", "keyboard_favorites",
        _base_given(),
        seq(ev("openKeyboard"), ev("keyboardAddToFavorites", sectionId=PACK_A, packId=PACK_A, stickerId=2)),
        {
            "keyboard": {
                "packs": [
                    {
                        "id": "media-keyboard-favorites",
                        "isEmptyFavorites": False,
                        "stickers": [{"packId": PACK_A, "stickerId": 2, "isFavorite": True}],
                    },
                    {"id": PACK_A},
                    {"id": PACK_B},
                ]
            },
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 2, "favoritedAt": 1000000, "hasFile": True}],
        },
        effects=[
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__added_to_favorites", "args": []},
        ],
    ))

    cases.append(case(
        5, "keyboard_move_favorite_to_top_reorders_by_favorited_at", "keyboard_favorites",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=100),
                    _sticker(PACK_A, 2, "🐱", "/data/blobs/a2.webp", favorited_at=200),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1", "/data/blobs/a2.webp": "a2"},
        },
        seq(
            ev("openKeyboard"),
            ev("advanceClock", ms=5000),
            ev("keyboardMoveFavoriteToTop", sectionId="media-keyboard-favorites", packId=PACK_A, stickerId=1),
        ),
        {
            "keyboard": {
                "packs": [
                    {
                        "id": "media-keyboard-favorites",
                        "stickers": [
                            {"packId": PACK_A, "stickerId": 1, "isFavorite": True},
                            {"packId": PACK_A, "stickerId": 2, "isFavorite": True},
                        ],
                    },
                    {"id": PACK_A},
                ]
            },
            "favoriteStickers": [
                {"packId": PACK_A, "stickerId": 1, "favoritedAt": 1005000, "hasFile": True},
                {"packId": PACK_A, "stickerId": 2, "favoritedAt": 200, "hasFile": True},
            ],
        },
        effects=[{"name": "scheduleStorageSync"}],
    ))

    cases.append(case(
        6, "keyboard_remove_favorite_cancel_then_confirm", "keyboard_favorites",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [_cover(PACK_A), _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=200)],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1"},
        },
        seq(
            ev("openKeyboard"),
            ev("keyboardRemoveFavorite", sectionId="media-keyboard-favorites", packId=PACK_A, stickerId=1),
            ev("keyboardCancelRemoveFavorite"),
            ev("keyboardRemoveFavorite", sectionId="media-keyboard-favorites", packId=PACK_A, stickerId=1),
            ev("keyboardConfirmRemoveFavorite"),
        ),
        {
            "keyboard": {
                "confirmRemoveFavorite": None,
                "packs": [
                    {"id": "media-keyboard-favorites", "isEmptyFavorites": True, "stickers": []},
                    {"id": PACK_A, "stickers": [{"stickerId": 1, "isFavorite": False}]},
                ],
            },
            "favoriteStickers": [],
        },
        effects=[
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__removed_from_favorites", "args": []},
        ],
    ))

    cases.append(case(
        7, "preview_sheet_favorites_downloaded_attachment_sticker", "preview_sheet_favorites",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [],
                "sticker": [],
                "attachment": [_attachment(PACK_C, KEY_C, 9, "🦊", "/data/blobs/att_c9.webp", _id=7)],
            },
            "blobs": {"/data/blobs/att_c9.webp": "fox-webp"},
        },
        seq(
            ev("openStickerPreview", packId=PACK_C, packKey=KEY_C, stickerId=9, emoji="🦊"),
            ev("previewFavoriteClick"),
        ),
        {
            "preview": None,
            "favoriteStickers": [{"packId": PACK_C, "stickerId": 9, "emoji": "🦊", "favoritedAt": 1000000, "hasFile": True}],
        },
        effects=[
            {"name": "blobWrite"},
            {"name": "enqueueJob", "factoryKey": "StickerPackDownloadJob", "data": {"pack_id": PACK_C, "reference_pack": True}},
            {"name": "enqueueJob", "factoryKey": "StickerDownloadJob", "data": {"pack_id": PACK_C, "sticker_id": 9, "favorite": True}},
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__added_to_favorites", "args": []},
        ],
    ))

    cases.append(case(
        8, "preview_sheet_remove_favorite_dialog_deny_and_confirm", "preview_sheet_favorites",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [_cover(PACK_A), _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=300)],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1"},
        },
        seq(
            ev("openStickerPreview", packId=PACK_A, packKey=KEY_A, stickerId=1, emoji="🐶"),
            ev("previewFavoriteClick"),
            ev("previewRemoveFavoriteDeny"),
            ev("previewFavoriteClick"),
            ev("previewRemoveFavoriteConfirm"),
        ),
        {"preview": None, "favoriteStickers": []},
        effects=[
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__removed_from_favorites", "args": []},
        ],
    ))

    cases.append(case(
        9, "preview_sheet_deny_keeps_sheet_open_with_favorite_unchanged", "preview_sheet_favorites",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [_cover(PACK_A), _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=300)],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1"},
        },
        seq(
            ev("openStickerPreview", packId=PACK_A, packKey=KEY_A, stickerId=1, emoji="🐶"),
            ev("previewFavoriteClick"),
            ev("previewRemoveFavoriteDeny"),
        ),
        {
            "preview": {"isShowing": True, "packId": PACK_A, "stickerId": 1, "shownFavorite": True, "showRemoveFavoriteDialog": False},
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 1, "favoritedAt": 300, "hasFile": True}],
        },
        effects=[],
    ))

    cases.append(case(
        10, "corrupt_attachment_blob_on_missing_file_surfaces_unknown_error", "favorites_storage_and_limit",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals")],
                "sticker": [_cover(PACK_A), _sticker(PACK_A, 1, "🐶", "")],
                "attachment": [_attachment(PACK_A, KEY_A, 1, "🐶", "/data/blobs/corrupt.webp")],
            },
            "blobs": {"/data/blobs/corrupt.webp": "bad"},
            "failBlobReads": ["/data/blobs/corrupt.webp"],
        },
        seq(ev("openKeyboard"), ev("keyboardAddToFavorites", sectionId=PACK_A, packId=PACK_A, stickerId=1)),
        {"favoriteStickers": []},
        effects=[{"name": "snackbar", "message": "StickerFavorites__unknown_error", "args": []}],
    ))

    limit_given = {
        "internalUser": True,
        "database": {
            "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=1, pos=0), _pack(PACK_B, KEY_B, "Moods", installed=1, pos=1)],
            "sticker": [_cover(PACK_A, "/data/blobs/cover_a.webp"), _cover(PACK_B, "/data/blobs/cover_b.webp"), _sticker(PACK_B, 1, "😀", "/data/blobs/b1.webp", favorited_at=0)],
            "seedFavorites": {"packId": PACK_A, "count": 500, "filePath": "/data/blobs/fav_seed.webp", "baseFavoritedAt": 100},
            "attachment": [],
        },
        "blobs": {"/data/blobs/cover_a.webp": "covA", "/data/blobs/fav_seed.webp": "seed", "/data/blobs/cover_b.webp": "covB", "/data/blobs/b1.webp": "b1"},
    }

    cases.append(case(
        11, "keyboard_enforces_500_favorites_limit", "favorites_storage_and_limit",
        limit_given,
        seq(ev("openKeyboard"), ev("keyboardAddToFavorites", sectionId=PACK_B, packId=PACK_B, stickerId=1)),
        {"keyboard": {"favoritesEnabled": True, "packs": [{"id": "media-keyboard-favorites", "stickerCount": 500}, {"id": PACK_A}, {"id": PACK_B}]}, "favoriteCount": 500},
        effects=[{"name": "snackbar", "message": "StickerFavorites__favorites_limit_reached", "args": [500]}],
        absent_effects=["scheduleStorageSync"],
    ))

    cases.append(case(
        12, "preview_hits_limit_while_moving_existing_favorite_succeeds", "favorites_storage_and_limit",
        limit_given,
        seq(
            ev("openKeyboard"),
            ev("openStickerPreview", packId=PACK_B, packKey=KEY_B, stickerId=1, emoji="😀"),
            ev("previewFavoriteClick"),
            ev("advanceClock", ms=2000),
            ev("keyboardMoveFavoriteToTop", sectionId="media-keyboard-favorites", packId=PACK_A, stickerId=500),
        ),
        {
            "preview": None,
            "keyboard": {"favoritesEnabled": True, "packs": [{"id": "media-keyboard-favorites", "stickerCount": 500}, {"id": PACK_A}, {"id": PACK_B}]},
            "favoriteCount": 500,
        },
        effects=[
            {"name": "snackbar", "message": "StickerFavorites__favorites_limit_reached", "args": [500]},
            {"name": "scheduleStorageSync"},
        ],
    ))

    cases.append(case(
        13, "search_returns_favorites_results_pack_including_uninstalled_favorites", "keyboard_search_and_recents",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [
                    _pack(PACK_A, KEY_A, "Animals", installed=1, pos=0),
                    _pack(PACK_C, KEY_C, "Critters", installed=0, pos=0),
                ],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=500),
                    _cover(PACK_C),
                    _sticker(PACK_C, 4, "🐶", "/data/blobs/c4.webp", favorited_at=400),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1", "/data/blobs/c4.webp": "c4"},
        },
        seq(ev("openKeyboard"), ev("keyboardSearch", query="🐶")),
        {
            "keyboard": {
                "searchQuery": "🐶",
                "packs": [
                    {
                        "id": "media-keyboard-search-results",
                        "stickers": [
                            {"packId": PACK_A, "stickerId": 1, "isFavorite": True},
                            {"packId": PACK_C, "stickerId": 4, "isFavorite": True},
                        ],
                    }
                ],
            }
        },
        effects=[],
    ))

    cases.append(case(
        14, "recents_keep_uninstalled_favorited_sticker_and_update_on_send", "keyboard_search_and_recents",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [
                    _pack(PACK_A, KEY_A, "Animals", installed=1, pos=0),
                    _pack(PACK_C, KEY_C, "Critters", installed=0, pos=0),
                ],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", last_used=0),
                    _cover(PACK_C),
                    _sticker(PACK_C, 4, "🦊", "/data/blobs/c4.webp", last_used=500, favorited_at=400),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1", "/data/blobs/c4.webp": "c4"},
        },
        seq(ev("openKeyboard"), ev("keyboardTapSticker", sectionId=PACK_A, packId=PACK_A, stickerId=1)),
        {
            "keyboard": {
                "packs": [
                    {"id": "media-keyboard-favorites"},
                    {
                        "id": "media-keyboard-recents",
                        "stickers": [
                            {"packId": PACK_A, "stickerId": 1, "isFavorite": False},
                            {"packId": PACK_C, "stickerId": 4, "isFavorite": True},
                        ],
                    },
                    {"id": PACK_A},
                ]
            }
        },
        effects=[{"name": "sendSticker", "packId": PACK_A, "stickerId": 1}],
    ))

    cases.append(case(
        15, "uninstalling_pack_from_keyboard_preserves_favorited_sticker", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "isMultiDevice": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=1, pos=0)],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=400),
                    _sticker(PACK_A, 2, "🐱", "/data/blobs/a2.webp", favorited_at=0),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/cover.webp": "c", "/data/blobs/a1.webp": "a1", "/data/blobs/a2.webp": "a2"},
        },
        seq(
            ev("openKeyboard"),
            ev("keyboardRemovePack", packId=PACK_A, packKey=KEY_A),
            ev("keyboardConfirmRemovePack"),
        ),
        {
            "keyboard": {
                "confirmRemovePack": None,
                "packs": [{"id": "media-keyboard-favorites", "stickers": [{"packId": PACK_A, "stickerId": 1, "isFavorite": True}]}],
            },
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 1, "hasFile": True}],
        },
        effects=[
            {"name": "blobDelete", "path": "/data/blobs/a2.webp"},
            {"name": "scheduleStorageSync"},
            {"name": "enqueueJob", "factoryKey": "MultiDeviceStickerPackOperationJob", "data": {"pack_id": PACK_A, "type": "REMOVE"}},
        ],
    ))

    cases.append(case(
        16, "management_excludes_hidden_packs_and_orphan_cleanup_preserves_them", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [
                    _pack(BLESSED_PACK, BLESSED_KEY, "Blessed", installed=0, pos=0),
                    _pack(PACK_A, KEY_A, "Visible Available", installed=0, pos=1),
                    _pack(PACK_B, KEY_B, "Already Hidden", installed=0, pos=2, hidden=1, hidden_storage_service_id="hk-1"),
                    _pack(PACK_C, KEY_C, "Genuine Orphan", installed=0, pos=3, hidden=0),
                ],
                "sticker": [
                    _cover(BLESSED_PACK),
                    _cover(PACK_A),
                    _cover(PACK_B),
                    _cover(PACK_C),
                ],
                "attachment": [_attachment(PACK_A, KEY_A, 1, "🐶", "/data/blobs/att.webp")],
            },
            "blobs": {"/data/blobs/att.webp": "att"},
        },
        seq(ev("openManagement"), ev("managementResume")),
        {
            "management": {
                "blessedPackIds": [BLESSED_PACK],
                "notBlessedPackIds": [PACK_A],
            },
            "hiddenPackIds": [PACK_B],
        },
        effects=[],
    ))

    cases.append(case(
        17, "management_hides_pack_and_undo_unhides_it", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=0, pos=0)],
                "sticker": [_cover(PACK_A)],
                "attachment": [_attachment(PACK_A, KEY_A, 1, "🐶", "/data/blobs/att.webp")],
            },
            "blobs": {"/data/blobs/cover.webp": "cov", "/data/blobs/att.webp": "att"},
        },
        seq(
            ev("openManagement"),
            ev("managementMenuClick", packId=PACK_A, item="StickerManagement_menu_hide_pack"),
            ev("managementDialogConfirm"),
            ev("managementSnackbarAction"),
        ),
        {
            "management": {
                "dialog": None,
                "snackbar": None,
                "notBlessedPackIds": [PACK_A],
            },
            "hiddenPackIds": [],
        },
        effects=[
            {"name": "scheduleStorageSync"},
            {"name": "scheduleStorageSync"},
        ],
    ))

    cases.append(case(
        18, "management_hiding_installed_pack_confirm_and_deny_preserves_favorites", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "isMultiDevice": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=1, pos=0)],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", favorited_at=300),
                    _sticker(PACK_A, 2, "🐱", "/data/blobs/a2.webp", favorited_at=0),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/cover.webp": "cov", "/data/blobs/a1.webp": "a1", "/data/blobs/a2.webp": "a2"},
        },
        seq(
            ev("openManagement"),
            ev("managementResume"),
            ev("managementMenuClick", packId=PACK_A, item="StickerManagement_menu_hide_pack"),
            ev("managementDialogDeny"),
            ev("managementMenuClick", packId=PACK_A, item="StickerManagement_menu_hide_pack"),
            ev("managementDialogConfirm"),
        ),
        {
            "management": {
                "dialog": None,
                "installedPackIds": [],
                "notBlessedPackIds": [],
                "snackbar": {"message": "StickerManagement_hidden_pack", "actionLabel": "StickerManagement_undo"},
            },
            "hiddenPackIds": [PACK_A],
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 1, "hasFile": True}],
        },
        effects=[
            {"name": "blobDelete", "path": "/data/blobs/a2.webp"},
            {"name": "scheduleStorageSync"},
            {"name": "enqueueJob", "factoryKey": "MultiDeviceStickerPackOperationJob", "data": {"pack_id": PACK_A, "type": "REMOVE"}},
        ],
    ))

    cases.append(case(
        19, "management_hide_dialog_distinguishes_installed_vs_available_body", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=1, pos=0)],
                "sticker": [_cover(PACK_A)],
                "attachment": [],
            },
            "blobs": {},
        },
        seq(
            ev("openManagement"),
            ev("managementMenuClick", packId=PACK_A, item="StickerManagement_menu_hide_pack"),
        ),
        {
            "management": {
                "dialog": {
                    "title": "StickerManagement_hide_pack_confirmation",
                    "body": "StickerManagement_hide_installed_pack_confirmation_body",
                    "confirm": "StickerManagement_menu_hide_pack",
                },
                "installedPackIds": [PACK_A],
            },
            "hiddenPackIds": [],
        },
        effects=[],
    ))

    cases.append(case(
        20, "preview_favorite_skips_pack_ref_job_when_cover_exists_already", "favorites_storage_and_limit",
        {
            "internalUser": True,
            "database": {
                "sticker_pack": [_pack(PACK_C, KEY_C, "Critters", installed=0, pos=0)],
                "sticker": [_cover(PACK_C)],
                "attachment": [_attachment(PACK_C, KEY_C, 5, "🦉", "/data/blobs/att5.webp")],
            },
            "blobs": {"/data/blobs/cover.webp": "cov", "/data/blobs/att5.webp": "owl-webp"},
        },
        seq(
            ev("openStickerPreview", packId=PACK_C, packKey=KEY_C, stickerId=5, emoji="🦉"),
            ev("previewFavoriteClick"),
        ),
        {
            "preview": None,
            "favoriteStickers": [{"packId": PACK_C, "stickerId": 5, "emoji": "🦉", "hasFile": True}],
        },
        effects=[
            {"name": "blobWrite"},
            {"name": "enqueueJob", "factoryKey": "StickerDownloadJob", "data": {"pack_id": PACK_C, "sticker_id": 5, "favorite": True}},
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__added_to_favorites", "args": []},
        ],
        absent_effects=["StickerPackDownloadJob"],
    ))

    cases.append(case(
        21, "adding_favorite_while_searching_refreshes_search_results", "keyboard_search_and_recents",
        _base_given(),
        seq(
            ev("openKeyboard"),
            ev("keyboardSearch", query="🐱"),
            ev("keyboardAddToFavorites", sectionId="media-keyboard-search-results", packId=PACK_A, stickerId=2),
            ev("keyboardSearch", query=""),
        ),
        {
            "keyboard": {
                "searchQuery": "",
                "packs": [
                    {"id": "media-keyboard-favorites", "isEmptyFavorites": False, "stickers": [{"packId": PACK_A, "stickerId": 2, "isFavorite": True}]},
                    {"id": PACK_A},
                    {"id": PACK_B},
                ],
            },
            "favoriteStickers": [{"packId": PACK_A, "stickerId": 2, "hasFile": True}],
        },
        effects=[
            {"name": "scheduleStorageSync"},
            {"name": "snackbar", "message": "StickerFavorites__added_to_favorites", "args": []},
        ],
    ))

    cases.append(case(
        22, "clear_recents_and_management_multi_select_uninstall_preserve_favorites", "pack_hiding_and_uninstall_preservation",
        {
            "internalUser": True,
            "isMultiDevice": False,
            "database": {
                "sticker_pack": [_pack(PACK_A, KEY_A, "Animals", installed=1, pos=0), _pack(PACK_B, KEY_B, "Moods", installed=1, pos=1)],
                "sticker": [
                    _cover(PACK_A),
                    _sticker(PACK_A, 1, "🐶", "/data/blobs/a1.webp", last_used=50, favorited_at=200),
                    _sticker(PACK_A, 2, "🐱", "/data/blobs/a2.webp", last_used=90),
                    _cover(PACK_B),
                    _sticker(PACK_B, 1, "😀", "/data/blobs/b1.webp", favorited_at=300),
                ],
                "attachment": [],
            },
            "blobs": {"/data/blobs/a1.webp": "a1", "/data/blobs/a2.webp": "a2", "/data/blobs/b1.webp": "b1"},
        },
        seq(
            ev("openKeyboard"),
            ev("keyboardClearRecents"),
            ev("openManagement"),
            ev("managementToggleSelect", packId=PACK_A),
            ev("managementToggleSelect", packId=PACK_B),
            ev("managementRemoveSelected"),
            ev("managementDialogConfirm"),
        ),
        {
            "keyboard": {
                "packs": [
                    {
                        "id": "media-keyboard-favorites",
                        "stickers": [
                            {"packId": PACK_B, "stickerId": 1, "isFavorite": True},
                            {"packId": PACK_A, "stickerId": 1, "isFavorite": True},
                        ],
                    }
                ]
            },
            "management": {
                "installedPackIds": [],
                "snackbar": {"message": "StickerManagement_deleted_n_packs", "actionLabel": None},
            },
            "favoriteStickers": [
                {"packId": PACK_B, "stickerId": 1, "hasFile": True},
                {"packId": PACK_A, "stickerId": 1, "hasFile": True},
            ],
        },
        effects=[
            {"name": "blobDelete", "path": "/data/blobs/a2.webp"},
            {"name": "scheduleStorageSync"},
        ],
    ))

    return cases


def main() -> int:
    draft = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "owner": "evaluator",
        "description": "Signal sticker favorites and pack hiding, v8.30.3 -> v8.33.2",
        "cases": build_cases(),
    }
    draft_path = Path(__file__).resolve().parent / "transitions.draft.json"
    draft_path.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    canonical_path = MIGRATION_DIR / "canonical" / "transitions.json"
    canonical_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, str(BUILDER), "--input", str(draft_path), "--output", str(canonical_path)], check=True)

    canonical = json.loads(canonical_path.read_text(encoding="utf-8"))
    TASK_DIR.mkdir(parents=True, exist_ok=True)
    (TASK_DIR / "transitions.json").write_text(json.dumps(canonical, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    ui_actions = {
        "openKeyboard": {"type": "click", "targetId": "conv_open_keyboard_btn"},
        "openManagement": {"type": "click", "targetId": "conv_open_management_btn"},
        "openStickerPreview": {"type": "click", "targetId": "conv_preview_sticker_{packId}_{stickerId}"},
        "keyboardTapPack": {"type": "click", "targetId": "kb_pack_tab_{packId}"},
        "keyboardSearch": {
            "type": "inputText",
            "targetId": "kb_search_input",
            "field": "query",
            "clearButtonId": "kb_search_clear_btn",
        },
        "keyboardTapSticker": {"type": "click", "targetId": "kb_sticker_{packId}_{stickerId}"},
        "keyboardLongPressSticker": {"type": "longClick", "targetId": "kb_sticker_{packId}_{stickerId}"},
        "keyboardAddToFavorites": {"type": "click", "targetId": "kb_sticker_add_fav_{sectionId}_{packId}_{stickerId}"},
        "keyboardRemoveFavorite": {"type": "click", "targetId": "kb_sticker_rem_fav_{sectionId}_{packId}_{stickerId}"},
        "keyboardConfirmRemoveFavorite": {"type": "click", "targetId": "kb_confirm_remove_fav_btn"},
        "keyboardCancelRemoveFavorite": {"type": "click", "targetId": "kb_cancel_remove_fav_btn"},
        "keyboardMoveFavoriteToTop": {"type": "click", "targetId": "kb_sticker_move_top_{sectionId}_{packId}_{stickerId}"},
        "keyboardRemovePack": {"type": "click", "targetId": "kb_pack_remove_{packId}"},
        "keyboardConfirmRemovePack": {"type": "click", "targetId": "kb_confirm_remove_pack_btn"},
        "keyboardCancelRemovePack": {"type": "click", "targetId": "kb_cancel_remove_pack_btn"},
        "keyboardClearRecents": {"type": "click", "targetId": "kb_clear_recents_btn"},
        "previewFavoriteClick": {"type": "click", "targetId": "preview_favorite_btn"},
        "previewRemoveFavoriteConfirm": {"type": "click", "targetId": "preview_remove_fav_confirm_btn"},
        "previewRemoveFavoriteDeny": {"type": "click", "targetId": "preview_remove_fav_deny_btn"},
        "previewDismiss": {"type": "click", "targetId": "preview_dismiss_btn"},
        "managementToggleSelect": {"type": "click", "targetId": "mgmt_pack_select_{packId}"},
        "managementMenuClick": {"type": "click", "targetId": "mgmt_menu_{packId}_{item}"},
        "managementRemoveSelected": {"type": "click", "targetId": "mgmt_remove_selected_btn"},
        "managementDialogConfirm": {"type": "click", "targetId": "mgmt_dialog_confirm_btn"},
        "managementDialogDeny": {"type": "click", "targetId": "mgmt_dialog_deny_btn"},
        "managementSnackbarAction": {"type": "click", "targetId": "mgmt_snackbar_action_btn"},
        "managementSnackbarDismiss": {"type": "click", "targetId": "mgmt_snackbar_dismiss_btn"},
    }

    android_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "android",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "applicationId": "org.thoughtcrime.securesms.benchmark.stickers",
        "ownerClass": "org.thoughtcrime.securesms.benchmark.StickerScreenOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": ui_actions,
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
        "bundleName": "org.thoughtcrime.securesms.benchmark.stickers",
        "ownerClass": "StickerScreenOwner",
        "ownerImport": "../benchmark/StickerScreenOwner",
        "uiInteractionMode": "real_ui",
        "uiActions": ui_actions,
        "cases": canonical["cases"],
    }
    arkts_path = MIGRATION_DIR / "arkts" / "bindings.json"
    arkts_path.parent.mkdir(parents=True, exist_ok=True)
    arkts_path.write_text(json.dumps(arkts_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
