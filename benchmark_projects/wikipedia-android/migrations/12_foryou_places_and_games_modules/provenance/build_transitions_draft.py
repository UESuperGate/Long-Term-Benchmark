#!/usr/bin/env python3
"""Author and emit the canonical transition contract and platform bindings for
Wikipedia 12_foryou_places_and_games_modules (r/50590 -> r/50598).

Target upstream PRs / commits:
- #6648 (ac1fc58efd): PlacesOfInterestModule, PlacesOfInterestCard, PlacesOfInterestLocationPromptCard, HomeViewModel, ForYouContentTab, ModulesViewModel, Prefs, SettingsRepository
- #6671 (bb35274c52): reload Places module on feed language change
- #6683 (573cff5d13): catch exceptions in Places module flow
- #6698 (a9dd4034da) + #6709 (7bf3351a6b): GamesModule, WikiGameCard, GamesModulePromptCard, WikiGame, DailyGameHistoryDao.findGameHistoryByDateFlow, OnThisDayGameProvider
- #6711 (e82d6f277f): GameEventCard click action
- #6724 (d5f232addf): supported-language gating for Games module
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

TASK_ID = "12_foryou_places_and_games_modules"
APP_ID = "org.wikipedia.benchmark.placesgames"
ANDROID_OWNER = "org.wikipedia.benchmark.PlacesGamesFeedOwner"
ARKTS_OWNER = "PlacesGamesFeedOwner"
ARKTS_OWNER_IMPORT = "../benchmark/PlacesGamesFeedOwner"

DEFAULT_TODAY = {"year": 2026, "month": 7, "day": 1}

EVIDENCE = {
    "androidProductionFinal": [
        "app/src/main/java/org/wikipedia/feed/HomeViewModel.kt",
        "app/src/main/java/org/wikipedia/feed/ForYouContentTab.kt",
        "app/src/main/java/org/wikipedia/feed/HomeFragment.kt",
        "app/src/main/java/org/wikipedia/feed/HomeScreen.kt",
        "app/src/main/java/org/wikipedia/feed/places/PlacesOfInterestModule.kt",
        "app/src/main/java/org/wikipedia/feed/model/PlacesOfInterestCard.kt",
        "app/src/main/java/org/wikipedia/feed/model/PlacesOfInterestLocationPromptCard.kt",
        "app/src/main/java/org/wikipedia/feed/wikigames/GamesModule.kt",
        "app/src/main/java/org/wikipedia/feed/wikigames/WikiGame.kt",
        "app/src/main/java/org/wikipedia/feed/model/WikiGameCard.kt",
        "app/src/main/java/org/wikipedia/feed/model/GamesModulePromptCard.kt",
        "app/src/main/java/org/wikipedia/games/WikiGames.kt",
        "app/src/main/java/org/wikipedia/games/db/DailyGameHistoryDao.kt",
        "app/src/main/java/org/wikipedia/games/onthisday/OnThisDayGameProvider.kt",
        "app/src/main/java/org/wikipedia/settings/Prefs.kt",
        "app/src/main/java/org/wikipedia/settings/SettingsRepository.kt",
        "app/src/main/java/org/wikipedia/settings/homefeed/ForYouModulesScreen.kt",
        "app/src/main/java/org/wikipedia/settings/homefeed/FeedConfigurationScreen.kt",
        "app/src/main/java/org/wikipedia/settings/homefeed/ModulesViewModel.kt",
    ],
    "upstreamCommits": [
        "ac1fc58efd",
        "bb35274c52",
        "573cff5d13",
        "a9dd4034da",
        "7bf3351a6b",
        "e82d6f277f",
        "d5f232addf",
    ],
}

PARIS_LOC = {"latitude": 48.8584, "longitude": 2.2945, "zoom": 13.0}
LONDON_LOC = {"latitude": 51.5007, "longitude": -0.1246, "zoom": 13.0}

PARIS_GEO_EN = [
    {"title": "Louvre Museum", "displayTitle": "Louvre Museum", "description": "Art museum in Paris", "extract": "The Louvre is a national art museum.", "lat": 48.8606, "lon": 2.3376},
    {"title": "Champ de Mars", "displayTitle": "Champ de Mars", "description": "Public greenspace in Paris", "extract": "Large public greenspace near the Eiffel Tower.", "lat": 48.8556, "lon": 2.2986},
    {"title": "NoCoordsLandmark", "displayTitle": "NoCoordsLandmark", "description": "Missing coords"},
    {"title": "Arc de Triomphe", "displayTitle": "Arc de Triomphe", "description": "Monument in Paris", "extract": "Monument at the western end of Champs-Élysées.", "lat": 48.8738, "lon": 2.2950},
]

PARIS_GEO_FR = [
    {"title": "Champ-de-Mars", "displayTitle": "Champ-de-Mars", "description": "Jardin public parisien", "extract": "Grand espace vert à Paris.", "lat": 48.8556, "lon": 2.2986},
    {"title": "Arc de triomphe de l'Étoile", "displayTitle": "Arc de triomphe de l'Étoile", "description": "Monument parisien", "extract": "Monument situé à Paris.", "lat": 48.8738, "lon": 2.2950},
]

LONDON_GEO_EN = [
    {"title": "London Eye", "displayTitle": "London Eye", "description": "Observation wheel", "lat": 51.5033, "lon": -0.1195},
    {"title": "Westminster Abbey", "displayTitle": "Westminster Abbey", "description": "Abbey church in London", "lat": 51.4993, "lon": -0.1273},
]

SAMPLE_OTD_EVENTS = [
    {"text": "Year 1800 leak event", "year": 1800},
    {"text": "Charter of Canada is signed.", "year": 1867},
    {"text": "First transatlantic cable opens.", "year": 1858},
    {"text": "Battle of Gettysburg begins.", "year": 1863},
    {"text": "Somme offensive launches.", "year": 1916},
    {"text": "Apollo capsule test completes.", "year": 1969},
    {"text": "Hong Kong handover ceremony occurs.", "year": 1997},
    {"text": "Euro currency enters circulation.", "year": 2002},
    {"text": "First iPhone model ships.", "year": 2007},
    {"text": "Mars rover Perseverance lands.", "year": 2021},
    {"text": "Magna Carta seal granted.", "year": 1215},
]

SAMPLE_TOPIC_ARTICLES = {
    "science": [
        {"title": "Quantum mechanics", "description": "Fundamental physics theory", "extract": "Study of matter at atomic scales."}
    ]
}


def given(
    language: str = "en",
    languages: list[str] | None = None,
    location_permission: bool = False,
    last_location: dict[str, Any] | None = None,
    hidden_modules: list[str] | None = None,
    hidden_cards: list[str] | None = None,
    topic_interests: list[dict[str, str]] | None = None,
    daily_game_history: list[dict[str, Any]] | None = None,
    server: dict[str, Any] | None = None,
    open_feed: bool = True,
    locale_country: str = "FR",
) -> dict[str, Any]:
    prefs: dict[str, Any] = {}
    if last_location is not None:
        prefs["placesLastLocation"] = dict(last_location)
    if hidden_modules is not None:
        prefs["hiddenModules"] = list(hidden_modules)
    if hidden_cards is not None:
        prefs["hiddenCards"] = list(hidden_cards)
    db: dict[str, Any] = {}
    if topic_interests is not None:
        db["topicInterests"] = list(topic_interests)
    if daily_game_history is not None:
        db["dailyGameHistory"] = list(daily_game_history)
    return {
        "language": language,
        "languages": languages if languages is not None else [language],
        "selectedTab": "FOR_YOU",
        "today": dict(DEFAULT_TODAY),
        "locationPermission": location_permission,
        "localeCountry": locale_country,
        "prefs": prefs,
        "db": db,
        "server": dict(server or {}),
        "openFeed": open_feed,
    }


def ev(name: str, **fields: Any) -> dict[str, Any]:
    return {"name": name, **fields}


def seq(*steps: dict[str, Any]) -> dict[str, Any]:
    return {"name": "feedSequence", "steps": list(steps)}


def req(api: str, language: str = "en", **fields: Any) -> dict[str, Any]:
    return {"name": "request", "api": api, "language": language, **fields}


def inter(
    action: str,
    source: str | None = None,
    subtype: str | None = None,
    element: str | None = None,
    page_data: dict[str, Any] | None = None,
    ctx: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "name": "interaction",
        "instrument": "apps-feed",
        "action": action,
        "actionSource": source,
        "actionSubtype": subtype,
        "elementId": element,
        "pageData": page_data,
        "actionContext": ctx,
    }


def start_act(activity: str, extras: dict[str, Any] | None = None) -> dict[str, Any]:
    out: dict[str, Any] = {"name": "startActivity", "activity": activity}
    if extras is not None:
        out["extras"] = extras
    return out


def snackbar(message: str, action_label: str | None = None) -> dict[str, Any]:
    return {"name": "snackbar", "message": message, "actionLabel": action_label}


def case(
    num: int,
    key: str,
    checkpoint_id: str,
    functional_area: str,
    g: dict[str, Any],
    event: dict[str, Any],
    state: dict[str, Any],
    effects: list[dict[str, Any]] | None = None,
    absent_effects: list[str] | None = None,
    invariants: list[str] | None = None,
) -> dict[str, Any]:
    expected: dict[str, Any] = {
        "state": state,
        "effects": effects if effects is not None else [],
    }
    if absent_effects:
        expected["absentEffects"] = absent_effects
    return {
        "traceSchemaVersion": 2,
        "caseId": f"pg_{num:03d}_{key}",
        "key": key,
        "checkpointId": checkpoint_id,
        "functionalArea": functional_area,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": invariants or [],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


CHECKPOINTS = [
    {
        "checkpointId": "cp1_places_location_prompt_and_nearby_cards",
        "order": 1,
        "title": "Places location prompt & nearby geotagged cards",
        "description": "Render location prompt CTA when permission or saved location is unavailable, fetch and sort nearby geotagged Places cards when available, and route Places CTA and article clicks.",
        "caseIds": [
            "pg_001_places_no_permission_renders_location_prompt_without_geosearch",
            "pg_002_places_permission_granted_missing_last_location_renders_prompt",
            "pg_003_places_prompt_cta_click_tracks_interaction_and_opens_places",
            "pg_004_places_with_location_fetches_sorts_by_distance_and_renders_cards",
            "pg_005_places_deferred_geosearch_shows_loading_then_cards",
            "pg_006_places_card_click_opens_page_with_places_history_source",
        ],
    },
    {
        "checkpointId": "cp2_places_language_reload_and_error_recovery",
        "order": 2,
        "title": "Places language reload, error isolation & retry recovery",
        "description": "Reload Places cards on feed language or coordinate changes while ignoring zoom-only updates, isolate Places geosearch failures so other For You modules remain intact, and recover on retry.",
        "caseIds": [
            "pg_007_places_language_change_reloads_places_cards_for_new_wiki",
            "pg_008_places_location_change_reloads_cards_while_zoom_only_change_is_ignored",
            "pg_009_places_geosearch_empty_omits_places_module_without_error",
            "pg_010_places_geosearch_error_isolated_preserves_other_modules",
            "pg_011_places_geosearch_error_retry_recovers_places_cards",
        ],
    },
    {
        "checkpointId": "cp3_wikigames_language_gating_and_daily_states",
        "order": 3,
        "title": "WikiGames language eligibility & daily game card states",
        "description": "Gate GamesModule strictly on supported feed languages including variants, and render WikiGameCard plus GamesModulePromptCard across unplayed preview, in-progress, and completed states.",
        "caseIds": [
            "pg_012_games_unsupported_feed_language_hides_module_even_if_app_langs_include_en",
            "pg_013_games_supported_language_unplayed_renders_preview_and_prompt",
            "pg_014_games_supported_variant_zh_hans_enables_games_module",
            "pg_015_games_in_progress_history_renders_continue_state_and_question_events",
            "pg_016_games_completed_history_renders_review_score_and_streak",
            "pg_017_games_switching_from_en_to_unsupported_ko_and_back_toggles_module",
        ],
    },
    {
        "checkpointId": "cp4_game_card_actions_and_history_sync",
        "order": 4,
        "title": "Game card actions, routing & reactive history sync",
        "description": "Route GameEventCard, play CTA, and GamesHub prompt clicks with game status metadata, observe DailyGameHistoryDao updates reactively in For You, and support hiding WikiGameCard while retaining the prompt card.",
        "caseIds": [
            "pg_018_game_event_card_click_on_preview_launches_activity_in_progress",
            "pg_019_game_cta_click_on_in_progress_and_completed_routes_with_status",
            "pg_020_games_prompt_card_click_opens_games_hub",
            "pg_021_game_progress_write_to_dao_updates_feed_card_reactively",
            "pg_022_hiding_wiki_game_card_keeps_prompt_card_visible",
        ],
    },
    {
        "checkpointId": "cp5_module_visibility_settings_and_persistence",
        "order": 5,
        "title": "Module visibility settings & preference persistence",
        "description": "Expose PLACES_OF_INTEREST and GAMES toggles in ForYouModulesScreen and LOCATION in FeedConfigurationScreen, handle all-off confirmation, support overflow hide/undo, and persist visibility and location across reloads.",
        "caseIds": [
            "pg_023_for_you_modules_screen_lists_places_and_games_toggles",
            "pg_024_toggle_off_places_and_games_in_settings_persists_and_hides_in_feed",
            "pg_025_toggle_modules_back_on_restores_ordered_feed_modules",
            "pg_026_overflow_hide_places_module_and_undo_snackbar_restores_it",
            "pg_027_toggle_all_modules_off_shows_dialog_and_cancel_restores_last",
            "pg_028_places_location_and_card_hides_persist_across_feed_reload",
        ],
    },
]

CASES: list[dict[str, Any]] = [
    # ---------------- CP1: Places location prompt & nearby cards ----------------
    case(
        1,
        "places_no_permission_renders_location_prompt_without_geosearch",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(language="ja", location_permission=False, last_location=PARIS_LOC, open_feed=False),
        ev("openFeed"),
        {
            "activity": "HomeActivity",
            "forYou": {
                "moduleKeys": ["PLACES_OF_INTEREST"],
                "placesModule": {
                    "isLoading": False,
                    "hasLocationPermission": False,
                    "mode": "location_prompt",
                    "promptCard": {
                        "title": "Stories from places you love",
                        "buttonText": "Go to Places",
                    },
                    "cards": [],
                },
            },
        },
        effects=[
            inter("impression", source="PlacesOfInterestLocationPromptCard", ctx={"card_index": 0}),
        ],
        absent_effects=["request"],
        invariants=[
            "without location permission, PlacesOfInterestModule renders PlacesOfInterestLocationPromptCard",
            "geosearch is never called when location permission is denied",
        ],
    ),
    case(
        2,
        "places_permission_granted_missing_last_location_renders_prompt",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(language="ja", location_permission=True, last_location=None, open_feed=False),
        ev("openFeed"),
        {
            "forYou": {
                "moduleKeys": ["PLACES_OF_INTEREST"],
                "placesModule": {
                    "isLoading": False,
                    "hasLocationPermission": False,
                    "mode": "location_prompt",
                    "cards": [],
                },
            },
        },
        effects=[
            inter("impression", source="PlacesOfInterestLocationPromptCard", ctx={"card_index": 0}),
        ],
        absent_effects=["request"],
        invariants=[
            "when location permission is granted but Prefs.placesLastLocationAndZoomLevel is null, Places falls back to the location prompt",
        ],
    ),
    case(
        3,
        "places_prompt_cta_click_tracks_interaction_and_opens_places",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(language="ja", location_permission=False),
        ev("tapPlacesPromptCta"),
        {
            "activity": "PlacesActivity",
        },
        effects=[
            inter("click", source="PlacesOfInterestLocationPromptCard", element="go_to_places"),
            start_act("PlacesActivity"),
        ],
        invariants=[
            "tapping Go to Places logs click interaction and opens PlacesActivity",
        ],
    ),
    case(
        4,
        "places_with_location_fetches_sorts_by_distance_and_renders_cards",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(
            language="ja",
            location_permission=True,
            last_location=None,
            server={"geoPages": {"ja": PARIS_GEO_EN}},
        ),
        ev("updateLocation", latitude=48.8584, longitude=2.2945, zoom=13.0),
        {
            "forYou": {
                "moduleKeys": ["PLACES_OF_INTEREST"],
                "placesModule": {
                    "isLoading": False,
                    "hasLocationPermission": True,
                    "mode": "cards",
                    "cards": [
                        {
                            "title": "Champ de Mars",
                            "distance": "0.43 km",
                            "footerText": "0.43 km • Based on your location in Places",
                            "languageCode": "ja",
                        },
                        {
                            "title": "Arc de Triomphe",
                            "distance": "1.71 km",
                            "footerText": "1.71 km • Based on your location in Places",
                            "languageCode": "ja",
                        },
                        {
                            "title": "Louvre Museum",
                            "distance": "3.16 km",
                            "footerText": "3.16 km • Based on your location in Places",
                            "languageCode": "ja",
                        },
                    ],
                },
            },
        },
        effects=[
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "pages missing coordinates are filtered out of PlacesOfInterestCard results",
            "nearby cards are sorted ascending by distance from Prefs.placesLastLocation",
        ],
    ),
    case(
        5,
        "places_deferred_geosearch_shows_loading_then_cards",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(
            language="ja",
            location_permission=False,
            last_location=PARIS_LOC,
            server={"geoPages": {"ja": PARIS_GEO_EN}, "deferred": ["geoSearch"]},
        ),
        seq(
            ev("grantLocationPermission", granted=True),
            ev("serverRespond", api="geoSearch"),
        ),
        {
            "forYou": {
                "placesModule": {
                    "isLoading": False,
                    "hasLocationPermission": True,
                    "mode": "cards",
                    "cards": [
                        {"title": "Champ de Mars", "distance": "0.43 km"},
                        {"title": "Arc de Triomphe", "distance": "1.71 km"},
                        {"title": "Louvre Museum", "distance": "3.16 km"},
                    ],
                },
            },
        },
        effects=[
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "deferred geosearch transitions PlacesOfInterestModule from loading to rendered cards on response",
        ],
    ),
    case(
        6,
        "places_card_click_opens_page_with_places_history_source",
        "cp1_places_location_prompt_and_nearby_cards",
        "places_module",
        given(
            language="ja",
            location_permission=True,
            last_location=PARIS_LOC,
            server={"geoPages": {"ja": PARIS_GEO_EN}},
        ),
        ev("tapPlacesCard", index=0),
        {
            "activity": "PageActivity",
            "lastLaunchedExtras": {
                "title": "Champ de Mars",
                "language": "ja",
                "source": "FEED_PLACES",
            },
        },
        effects=[
            inter(
                "click",
                source="PlacesOfInterestCard",
                element="article_open",
                page_data={"title": "Champ de Mars", "language": "ja"},
            ),
            start_act("PageActivity", {"title": "Champ de Mars", "language": "ja", "source": "FEED_PLACES"}),
        ],
        invariants=[
            "tapping a PlacesOfInterestCard logs article_open and starts PageActivity with HistoryEntry.SOURCE_FEED_PLACES",
        ],
    ),

    # ---------------- CP2: Places language reload & error recovery ----------------
    case(
        7,
        "places_language_change_reloads_places_cards_for_new_wiki",
        "cp2_places_language_reload_and_error_recovery",
        "places_module",
        given(
            language="ja",
            languages=["ja", "fr"],
            location_permission=True,
            last_location=PARIS_LOC,
            server={"geoPages": {"ja": PARIS_GEO_EN, "fr": PARIS_GEO_FR}, "onThisDay": {"fr": SAMPLE_OTD_EVENTS}},
        ),
        ev("selectFeedLanguage", language="fr"),
        {
            "wikiSiteLanguage": "fr",
            "forYou": {
                "placesModule": {
                    "isLoading": False,
                    "hasLocationPermission": True,
                    "mode": "cards",
                    "cards": [
                        {"title": "Champ-de-Mars", "distance": "0.43 km", "languageCode": "fr"},
                        {"title": "Arc de triomphe de l'Étoile", "distance": "1.71 km", "languageCode": "fr"},
                    ],
                },
            },
        },
        effects=[
            inter("click", source="language_menu", element="language_change", ctx={"selected_tab": "FOR_YOU", "language_code": "fr"}),
            req("geoSearch", language="fr", coordinates="48.8584|2.2945"),
            req("onThisDay", language="fr", month=7, day=1),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
            inter("impression", source="WikiGameCard", ctx={"card_index": 1}),
        ],
        invariants=[
            "changing the For You feed language reactively reloads PlacesOfInterestModule for the new WikiSite",
        ],
    ),
    case(
        8,
        "places_location_change_reloads_cards_while_zoom_only_change_is_ignored",
        "cp2_places_language_reload_and_error_recovery",
        "places_module",
        given(
            language="ja",
            location_permission=True,
            last_location=PARIS_LOC,
            server={"geoPages": {"ja": PARIS_GEO_EN, "london": LONDON_GEO_EN}},
        ),
        seq(
            ev("updateLocation", latitude=48.8584, longitude=2.2945, zoom=16.0),
            ev("updateLocation", latitude=51.5007, longitude=-0.1246, zoom=13.0),
        ),
        {
            "forYou": {
                "placesModule": {
                    "mode": "cards",
                    "cards": [
                        {"title": "Westminster Abbey", "distance": "0.24 km"},
                        {"title": "London Eye", "distance": "0.46 km"},
                    ],
                },
            },
            "prefs": {
                "placesLastLocation": {"latitude": 51.5007, "longitude": -0.1246, "zoom": 13.0},
            },
        },
        effects=[
            req("geoSearch", language="ja", coordinates="51.5007|-0.1246"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "placesLastLocationFlow deduplicates zoom-only updates with identical coordinates",
            "changing latitude/longitude reactively fetches updated nearby Places cards",
        ],
    ),
    case(
        9,
        "places_geosearch_empty_omits_places_module_without_error",
        "cp2_places_language_reload_and_error_recovery",
        "places_module",
        given(
            language="ja",
            location_permission=True,
            last_location=PARIS_LOC,
            topic_interests=[{"topicId": "science", "title": "Science"}],
            server={"geoPages": {"ja": []}, "topicArticles": SAMPLE_TOPIC_ARTICLES},
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "forYou": {
                "error": None,
                "moduleKeys": ["BASED_ON_INTEREST"],
                "placesModule": None,
            },
        },
        effects=[
            req("articlesByTopic", language="ja", topic="science"),
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="BasedOnInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "when geosearch returns no geotagged pages, PlacesOfInterest is omitted instead of rendering an empty card",
        ],
    ),
    case(
        10,
        "places_geosearch_error_isolated_preserves_other_modules",
        "cp2_places_language_reload_and_error_recovery",
        "places_module",
        given(
            language="en",
            location_permission=True,
            last_location=PARIS_LOC,
            topic_interests=[{"topicId": "science", "title": "Science"}],
            server={
                "geoPages": {"en": PARIS_GEO_EN},
                "failGeoSearchCalls": [1],
                "onThisDay": {"en": SAMPLE_OTD_EVENTS},
                "topicArticles": SAMPLE_TOPIC_ARTICLES,
            },
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "forYou": {
                "error": None,
                "moduleKeys": ["BASED_ON_INTEREST", "GAMES"],
                "placesModule": None,
            },
        },
        effects=[
            req("articlesByTopic", language="en", topic="science"),
            req("geoSearch", language="en", coordinates="48.8584|2.2945"),
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="BasedOnInterestCard", ctx={"card_index": 0}),
            inter("impression", source="WikiGameCard", ctx={"card_index": 1}),
        ],
        invariants=[
            "exceptions in the Places flow are caught locally and emit null without setting forYouState.error",
            "other For You modules such as BasedOnInterest and Games remain rendered when Places fails",
        ],
    ),
    case(
        11,
        "places_geosearch_error_retry_recovers_places_cards",
        "cp2_places_language_reload_and_error_recovery",
        "places_module",
        given(
            language="ja",
            location_permission=True,
            last_location=PARIS_LOC,
            topic_interests=[{"topicId": "science", "title": "Science"}],
            server={
                "geoPages": {"ja": PARIS_GEO_EN},
                "failGeoSearchCalls": [1],
                "topicArticles": SAMPLE_TOPIC_ARTICLES,
            },
        ),
        ev("refreshForYou"),
        {
            "forYou": {
                "error": None,
                "moduleKeys": ["BASED_ON_INTEREST", "PLACES_OF_INTEREST"],
                "placesModule": {
                    "mode": "cards",
                    "cards": [
                        {"title": "Champ de Mars", "distance": "0.43 km"},
                        {"title": "Arc de Triomphe", "distance": "1.71 km"},
                        {"title": "Louvre Museum", "distance": "3.16 km"},
                    ],
                },
            },
        },
        effects=[
            req("articlesByTopic", language="ja", topic="science"),
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 1}),
        ],
        invariants=[
            "after an isolated geosearch failure, refreshing For You retries geosearch and restores PlacesOfInterest cards",
        ],
    ),

    # ---------------- CP3: WikiGames language gating & daily states ----------------
    case(
        12,
        "games_unsupported_feed_language_hides_module_even_if_app_langs_include_en",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="ja",
            languages=["ja", "en"],
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS, "ja": SAMPLE_OTD_EVENTS}},
        ),
        seq(
            ev("selectFeedLanguage", language="en"),
            ev("selectFeedLanguage", language="ja"),
        ),
        {
            "wikiSiteLanguage": "ja",
            "forYou": {
                "moduleKeys": [],
                "gamesModule": None,
            },
        },
        effects=[
            inter("click", source="language_menu", element="language_change", ctx={"selected_tab": "FOR_YOU", "language_code": "en"}),
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="WikiGameCard", ctx={"card_index": 0}),
            inter("click", source="language_menu", element="language_change", ctx={"selected_tab": "FOR_YOU", "language_code": "ja"}),
        ],
        invariants=[
            "GamesModule checks only the current feed language rather than all appLanguageCodes",
            "unsupported feed languages short-circuit before querying DailyGameHistoryDao or OnThisDay API",
        ],
    ),
    case(
        13,
        "games_supported_language_unplayed_renders_preview_and_prompt",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "forYou": {
                "moduleKeys": ["GAMES"],
                "gamesModule": {
                    "isLoading": False,
                    "cards": [
                        {
                            "type": "wikiGame",
                            "game": "WHICH_CAME_FIRST",
                            "date": "2026-07-01",
                            "langCode": "en",
                            "gameState": "preview",
                            "buttonText": "Play today's game",
                            "event1": {"text": "First iPhone model ships.", "year": 2007},
                            "event2": {"text": "Euro currency enters circulation.", "year": 2002},
                        },
                        {
                            "type": "gamesPrompt",
                            "title": "Want to play more games?",
                            "buttonText": "Games hub",
                        },
                    ],
                },
            },
        },
        effects=[
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="WikiGameCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "unplayed today renders Preview state with Play today's game CTA and trailing GamesModulePromptCard",
            "OnThisDayGameProvider filters out events whose text contains a 1-4 digit year",
        ],
    ),
    case(
        14,
        "games_supported_variant_zh_hans_enables_games_module",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="zh-hans",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"zh-hans": SAMPLE_OTD_EVENTS}},
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "wikiSiteLanguage": "zh-hans",
            "forYou": {
                "moduleKeys": ["GAMES"],
                "gamesModule": {
                    "isLoading": False,
                    "cards": [
                        {"type": "wikiGame", "game": "WHICH_CAME_FIRST", "langCode": "zh-hans", "gameState": "preview"},
                        {"type": "gamesPrompt"},
                    ],
                },
            },
        },
        effects=[
            req("onThisDay", language="zh-hans", month=7, day=1),
            inter("impression", source="WikiGameCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "WikiGames.WHICH_CAME_FIRST expands base language variants such as zh-hans via LanguageUtil",
        ],
    ),
    case(
        15,
        "games_in_progress_history_renders_continue_state_and_question_events",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            daily_game_history=[
                {
                    "id": 1,
                    "gameName": 0,
                    "language": "en",
                    "year": 2026,
                    "month": 7,
                    "day": 1,
                    "score": 1,
                    "playType": 0,
                    "gameData": "[true,false]",
                    "status": 0,
                    "currentQuestionIndex": 2,
                }
            ],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "forYou": {
                "gamesModule": {
                    "cards": [
                        {
                            "type": "wikiGame",
                            "gameState": "in_progress",
                            "buttonText": "Continue today's game",
                            "currentQuestion": 2,
                            "event1": {"text": "Magna Carta seal granted.", "year": 1215},
                            "event2": {"text": "First transatlantic cable opens.", "year": 1858},
                        },
                        {"type": "gamesPrompt"},
                    ],
                },
            },
        },
        effects=[
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="WikiGameCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "InProgress state reflects currentQuestionIndex and selects the matching question event pair",
        ],
    ),
    case(
        16,
        "games_completed_history_renders_review_score_and_streak",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            daily_game_history=[
                {
                    "id": 1,
                    "gameName": 0,
                    "language": "en",
                    "year": 2026,
                    "month": 6,
                    "day": 30,
                    "score": 5,
                    "playType": 0,
                    "gameData": "[true,true,true,true,true]",
                    "status": 1,
                    "currentQuestionIndex": 5,
                },
                {
                    "id": 2,
                    "gameName": 0,
                    "language": "en",
                    "year": 2026,
                    "month": 7,
                    "day": 1,
                    "score": 4,
                    "playType": 0,
                    "gameData": "[true,true,false,true,true]",
                    "status": 1,
                    "currentQuestionIndex": 5,
                },
            ],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
            open_feed=False,
        ),
        ev("openFeed"),
        {
            "forYou": {
                "gamesModule": {
                    "cards": [
                        {
                            "type": "wikiGame",
                            "gameState": "completed",
                            "buttonText": "Review results",
                            "score": 4,
                            "totalQuestions": 5,
                            "currentStreak": 2,
                            "event1": {"text": "Apollo capsule test completes.", "year": 1969},
                            "event2": {"text": "Somme offensive launches.", "year": 1916},
                        },
                        {"type": "gamesPrompt"},
                    ],
                },
            },
        },
        effects=[
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="WikiGameCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "Completed state renders Review results CTA, score, currentStreak from consecutive same-day plays, and last question event pair",
        ],
    ),
    case(
        17,
        "games_switching_from_en_to_unsupported_ko_and_back_toggles_module",
        "cp3_wikigames_language_gating_and_daily_states",
        "games_module",
        given(
            language="en",
            languages=["en", "ko", "de"],
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS, "de": SAMPLE_OTD_EVENTS}},
        ),
        seq(
            ev("selectFeedLanguage", language="ko"),
            ev("selectFeedLanguage", language="de"),
        ),
        {
            "wikiSiteLanguage": "de",
            "forYou": {
                "moduleKeys": ["GAMES"],
                "gamesModule": {
                    "cards": [
                        {"type": "wikiGame", "langCode": "de", "gameState": "preview"},
                        {"type": "gamesPrompt"},
                    ],
                },
            },
        },
        effects=[
            inter("click", source="language_menu", element="language_change", ctx={"selected_tab": "FOR_YOU", "language_code": "ko"}),
            inter("click", source="language_menu", element="language_change", ctx={"selected_tab": "FOR_YOU", "language_code": "de"}),
            req("onThisDay", language="de", month=7, day=1),
        ],
        invariants=[
            "switching from en to ko removes GamesModule without hitting OnThisDay API; switching to de restores GamesModule for de",
        ],
    ),

    # ---------------- CP4: Game card actions & history sync ----------------
    case(
        18,
        "game_event_card_click_on_preview_launches_activity_in_progress",
        "cp4_game_card_actions_and_history_sync",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
        ),
        ev("tapGameEventCard", cardIndex=0, eventIndex=1),
        {
            "activity": "OnThisDayGameActivity",
            "lastLaunchedExtras": {
                "invokeSource": "FEED",
                "language": "en",
                "gameStatus": 0,
            },
        },
        effects=[
            inter("click", source="WikiGameCard", element="play_click", ctx={"game": "WHICH_CAME_FIRST"}),
            start_act("OnThisDayGameActivity", {"invokeSource": "FEED", "language": "en", "gameStatus": 0}),
        ],
        invariants=[
            "tapping a GameEventCard invokes the same action handler as the game CTA button",
            "Preview game click logs elementId=play_click and passes gameStatus=GAME_IN_PROGRESS",
        ],
    ),
    case(
        19,
        "game_cta_click_on_in_progress_and_completed_routes_with_status",
        "cp4_game_card_actions_and_history_sync",
        "games_module",
        given(
            language="fr",
            hidden_modules=["PLACES_OF_INTEREST"],
            daily_game_history=[
                {
                    "id": 10,
                    "gameName": 0,
                    "language": "fr",
                    "year": 2026,
                    "month": 7,
                    "day": 1,
                    "score": 5,
                    "playType": 0,
                    "gameData": "[true,true,true,true,true]",
                    "status": 1,
                    "currentQuestionIndex": 5,
                }
            ],
            server={"onThisDay": {"fr": SAMPLE_OTD_EVENTS}},
        ),
        ev("tapGameActionButton", cardIndex=0),
        {
            "activity": "OnThisDayGameActivity",
            "lastLaunchedExtras": {
                "invokeSource": "FEED",
                "language": "fr",
                "gameStatus": 1,
            },
        },
        effects=[
            inter("click", source="WikiGameCard", element="review_click", ctx={"game": "WHICH_CAME_FIRST"}),
            start_act("OnThisDayGameActivity", {"invokeSource": "FEED", "language": "fr", "gameStatus": 1}),
        ],
        invariants=[
            "Completed game CTA logs elementId=review_click and passes gameStatus=GAME_COMPLETED and language metadata",
        ],
    ),
    case(
        20,
        "games_prompt_card_click_opens_games_hub",
        "cp4_game_card_actions_and_history_sync",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
        ),
        ev("tapGamesHubPrompt"),
        {
            "activity": "GamesHubActivity",
        },
        effects=[
            inter("click", source="GamesModulePromptCard", element="go_to_games_hub"),
            start_act("GamesHubActivity"),
        ],
        invariants=[
            "tapping GamesModulePromptCard logs go_to_games_hub and opens GamesHubActivity",
        ],
    ),
    case(
        21,
        "game_progress_write_to_dao_updates_feed_card_reactively",
        "cp4_game_card_actions_and_history_sync",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
        ),
        seq(
            ev("recordGameProgress", language="en", status=0, score=1, currentQuestionIndex=2, gameData="[true,false]", playType=0),
            ev("recordGameProgress", language="en", status=1, score=4, currentQuestionIndex=5, gameData="[true,false,true,true,true]", playType=0),
        ),
        {
            "forYou": {
                "gamesModule": {
                    "cards": [
                        {
                            "type": "wikiGame",
                            "gameState": "completed",
                            "buttonText": "Review results",
                            "score": 4,
                            "currentStreak": 1,
                            "event1": {"text": "Apollo capsule test completes.", "year": 1969},
                            "event2": {"text": "Somme offensive launches.", "year": 1916},
                        },
                        {"type": "gamesPrompt"},
                    ],
                },
            },
        },
        effects=[
            req("onThisDay", language="en", month=7, day=1),
            req("onThisDay", language="en", month=7, day=1),
        ],
        invariants=[
            "upserting DailyGameHistory triggers findGameHistoryByDateFlow and rebuilds GamesModule without manual feed refresh",
        ],
    ),
    case(
        22,
        "hiding_wiki_game_card_keeps_prompt_card_visible",
        "cp4_game_card_actions_and_history_sync",
        "games_module",
        given(
            language="en",
            hidden_modules=["PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
        ),
        ev("hideGameCard", index=0),
        {
            "forYou": {
                "moduleKeys": ["GAMES"],
                "gamesModule": {
                    "cards": [
                        {"type": "gamesPrompt", "buttonText": "Games hub"},
                    ],
                },
            },
        },
        effects=[
            inter("click", source="WikiGameCard", subtype="feed_overflow", element="card_hide"),
            snackbar("menu_feed_card_dismissed", "explore_feed_header_overflow_hide_module_message_action"),
        ],
        invariants=[
            "hiding WikiGameCard leaves GamesModulePromptCard visible inside the Games module",
        ],
    ),

    # ---------------- CP5: Module visibility settings & persistence ----------------
    case(
        23,
        "for_you_modules_screen_lists_places_and_games_toggles",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(language="en"),
        seq(
            ev("openForYouModulesSettings"),
            ev("openFeedConfiguration"),
            ev("tapFeedConfigLocation"),
        ),
        {
            "activity": "PlacesActivity",
            "settings": {
                "screen": "feedConfiguration",
                "availableModuleKeys": [
                    "BASED_ON_INTEREST",
                    "BECAUSE_YOU_READ",
                    "CONTINUE_READING",
                    "PLACES_OF_INTEREST",
                    "GAMES",
                ],
                "feedConfigTypes": ["INTERESTS", "LOCATION", "READING_HISTORY", "LANGUAGES"],
            },
        },
        effects=[
            start_act("HomeFeedSettingsActivity"),
            start_act("PlacesActivity"),
        ],
        invariants=[
            "ForYouModuleType includes PLACES_OF_INTEREST and GAMES",
            "FeedConfigurationScreen exposes LOCATION and routes it to PlacesActivity",
        ],
    ),
    case(
        24,
        "toggle_off_places_and_games_in_settings_persists_and_hides_in_feed",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(
            language="en",
            location_permission=True,
            last_location=PARIS_LOC,
            topic_interests=[{"topicId": "science", "title": "Science"}],
            server={
                "geoPages": {"en": PARIS_GEO_EN},
                "onThisDay": {"en": SAMPLE_OTD_EVENTS},
                "topicArticles": SAMPLE_TOPIC_ARTICLES,
            },
        ),
        seq(
            ev("openForYouModulesSettings"),
            ev("toggleForYouModule", moduleKey="PLACES_OF_INTEREST", visible=False),
            ev("toggleForYouModule", moduleKey="GAMES", visible=False),
            ev("recreateFeed"),
        ),
        {
            "activity": "HomeActivity",
            "forYou": {
                "moduleKeys": ["BASED_ON_INTEREST"],
                "placesModule": None,
                "gamesModule": None,
            },
            "prefs": {
                "hiddenModules": ["PLACES_OF_INTEREST", "GAMES"],
            },
        },
        effects=[
            start_act("HomeFeedSettingsActivity"),
            inter("disable", subtype="feed_for_you", element="PLACES_OF_INTEREST"),
            inter("disable", subtype="feed_for_you", element="GAMES"),
            req("articlesByTopic", language="en", topic="science"),
            req("geoSearch", language="en", coordinates="48.8584|2.2945"),
            req("onThisDay", language="en", month=7, day=1),
            inter("impression", source="BasedOnInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "toggling PLACES_OF_INTEREST and GAMES off persists hiddenModules and omits both from ForYouContentState across feed reloads",
        ],
    ),
    case(
        25,
        "toggle_modules_back_on_restores_ordered_feed_modules",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(
            language="en",
            location_permission=True,
            last_location=PARIS_LOC,
            hidden_modules=["PLACES_OF_INTEREST", "GAMES"],
            topic_interests=[{"topicId": "science", "title": "Science"}],
            server={
                "geoPages": {"en": PARIS_GEO_EN},
                "onThisDay": {"en": SAMPLE_OTD_EVENTS},
                "topicArticles": SAMPLE_TOPIC_ARTICLES,
            },
        ),
        seq(
            ev("openForYouModulesSettings"),
            ev("toggleForYouModule", moduleKey="GAMES", visible=True),
            ev("toggleForYouModule", moduleKey="PLACES_OF_INTEREST", visible=True),
            ev("returnToFeed"),
        ),
        {
            "activity": "HomeActivity",
            "forYou": {
                "moduleKeys": ["BASED_ON_INTEREST", "PLACES_OF_INTEREST", "GAMES"],
            },
            "prefs": {
                "hiddenModules": [],
            },
        },
        effects=[
            start_act("HomeFeedSettingsActivity"),
            inter("enable", subtype="feed_for_you", element="GAMES"),
            inter("enable", subtype="feed_for_you", element="PLACES_OF_INTEREST"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 1}),
            inter("impression", source="WikiGameCard", ctx={"card_index": 2}),
        ],
        invariants=[
            "re-enabling hidden modules restores them sorted by ForYouModuleType enum ordinal",
        ],
    ),
    case(
        26,
        "overflow_hide_places_module_and_undo_snackbar_restores_it",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(
            language="ja",
            location_permission=True,
            last_location=PARIS_LOC,
            server={"geoPages": {"ja": PARIS_GEO_EN}},
        ),
        seq(
            ev("hideModule", moduleKey="PLACES_OF_INTEREST"),
            ev("tapSnackbarAction"),
        ),
        {
            "forYou": {
                "moduleKeys": ["PLACES_OF_INTEREST"],
                "placesModule": {"mode": "cards"},
            },
            "prefs": {
                "hiddenModules": [],
            },
        },
        effects=[
            inter("click", source="PLACES_OF_INTEREST", subtype="feed_overflow", element="module_hide"),
            snackbar("explore_feed_header_overflow_hide_module_message", "explore_feed_header_overflow_hide_module_message_action"),
            inter("click", source="PLACES_OF_INTEREST", subtype="feed_overflow", element="undo_module_hide"),
        ],
        invariants=[
            "overflow module hide adds moduleKey to hiddenModules and undo snackbar action removes it",
        ],
    ),
    case(
        27,
        "toggle_all_modules_off_shows_dialog_and_cancel_restores_last",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(
            language="en",
            hidden_modules=["BASED_ON_INTEREST", "BECAUSE_YOU_READ", "CONTINUE_READING", "PLACES_OF_INTEREST"],
            server={"onThisDay": {"en": SAMPLE_OTD_EVENTS}},
        ),
        seq(
            ev("openForYouModulesSettings"),
            ev("toggleForYouModule", moduleKey="GAMES", visible=False),
            ev("cancelAllModulesOff"),
            ev("returnToFeed"),
        ),
        {
            "activity": "HomeActivity",
            "forYou": {
                "emptyState": None,
                "moduleKeys": ["GAMES"],
            },
            "prefs": {
                "hiddenModules": ["BASED_ON_INTEREST", "BECAUSE_YOU_READ", "CONTINUE_READING", "PLACES_OF_INTEREST"],
            },
        },
        effects=[
            start_act("HomeFeedSettingsActivity"),
            inter("disable", subtype="feed_for_you", element="GAMES"),
            inter("click", subtype="feed_for_you", element="modules_off_cancel"),
        ],
        invariants=[
            "disabling the last remaining For You module shows the empty-feed confirmation dialog",
            "cancelling the dialog logs modules_off_cancel and re-enables the last toggled module",
        ],
    ),
    case(
        28,
        "places_location_and_card_hides_persist_across_feed_reload",
        "cp5_module_visibility_settings_and_persistence",
        "settings_and_persistence",
        given(
            language="ja",
            location_permission=True,
            last_location=None,
            server={"geoPages": {"ja": PARIS_GEO_EN}},
        ),
        seq(
            ev("updateLocation", latitude=48.8584, longitude=2.2945, zoom=14.0),
            ev("hidePlacesCard", index=0),
            ev("recreateFeed"),
        ),
        {
            "forYou": {
                "moduleKeys": ["PLACES_OF_INTEREST"],
                "placesModule": {
                    "mode": "cards",
                    "cards": [
                        {"title": "Arc de Triomphe", "distance": "1.71 km"},
                        {"title": "Louvre Museum", "distance": "3.16 km"},
                    ],
                },
            },
            "prefs": {
                "placesLastLocation": {"latitude": 48.8584, "longitude": 2.2945, "zoom": 14.0},
            },
        },
        effects=[
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
            inter("click", source="PlacesOfInterestCard", subtype="feed_overflow", element="card_hide"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
            snackbar("menu_feed_card_dismissed", "explore_feed_header_overflow_hide_module_message_action"),
            req("geoSearch", language="ja", coordinates="48.8584|2.2945"),
            inter("impression", source="PlacesOfInterestCard", ctx={"card_index": 0}),
        ],
        invariants=[
            "saved Places location and DataStore hiddenCards persist across feed reloads",
        ],
    ),
]


def transition_digest(task_id: str, case_obj: dict[str, Any]) -> str:
    semantic = {
        "taskId": task_id,
        "key": case_obj["key"],
        "given": case_obj["given"],
        "event": case_obj["event"],
        "expected": case_obj["expected"],
        "invariants": case_obj["invariants"],
        "traceSchemaVersion": 2,
    }
    encoded = json.dumps(semantic, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()


UI_ACTIONS: dict[str, dict[str, Any]] = {
    "openFeed": {"type": "click", "targetId": "wiki_open_feed"},
    "refreshForYou": {"type": "click", "targetId": "feed_refresh_btn"},
    "returnToFeed": {"type": "click", "targetId": "settings_return_to_feed_btn"},
    "selectFeedLanguage": {"type": "click", "targetId": "feed_lang_{language}"},
    "openFeedConfiguration": {"type": "click", "targetId": "settings_feed_config_btn"},
    "openForYouModulesSettings": {"type": "click", "targetId": "feed_modules_settings_btn"},
    "toggleForYouModule": {"type": "click", "targetId": "settings_module_toggle_{moduleKey}"},
    "hideModule": {"type": "click", "targetId": "hide_module_{moduleKey}"},
    "cancelAllModulesOff": {"type": "click", "targetId": "settings_all_off_cancel_btn"},
    "tapFeedConfigLocation": {"type": "click", "targetId": "settings_config_LOCATION"},
    "tapPlacesPromptCta": {"type": "click", "targetId": "places_prompt_cta_btn"},
    "tapPlacesCard": {"type": "click", "targetId": "places_card_{index}"},
    "hidePlacesCard": {"type": "click", "targetId": "places_card_hide_{index}"},
    "tapGamesHubPrompt": {"type": "click", "targetId": "games_hub_prompt_btn"},
    "tapGameActionButton": {"type": "click", "targetId": "game_action_btn_{cardIndex}"},
    "tapGameEventCard": {"type": "click", "targetId": "game_event_card_{cardIndex}_{eventIndex}"},
    "hideGameCard": {"type": "click", "targetId": "game_card_hide_{index}"},
    "tapSnackbarAction": {"type": "click", "targetId": "snackbar_action_btn"},
}


def main() -> int:
    mig_dir = Path(__file__).resolve().parents[1]
    proj_dir = mig_dir.parents[1]
    task_dir = proj_dir / "tasks" / TASK_ID

    enriched_cases = []
    for raw in CASES:
        c = dict(raw)
        c["taskId"] = TASK_ID
        c["traceDigest"] = transition_digest(TASK_ID, c)
        enriched_cases.append(c)

    draft = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "owner": "evaluator",
        "description": "Wikipedia For You Places of Interest & WikiGames modules, r/50590 -> r/50598",
        "cases": enriched_cases,
        "checkpoints": CHECKPOINTS,
    }
    (mig_dir / "provenance" / "transitions.draft.json").write_text(
        json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    canonical = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "description": "Wikipedia For You Places of Interest & WikiGames modules, r/50590 -> r/50598",
        "cases": enriched_cases,
        "checkpoints": CHECKPOINTS,
        "owner": "evaluator",
    }
    canonical_text = json.dumps(canonical, ensure_ascii=False, indent=2) + "\n"
    (mig_dir / "canonical" / "transitions.json").parent.mkdir(parents=True, exist_ok=True)
    (mig_dir / "canonical" / "transitions.json").write_text(canonical_text, encoding="utf-8")
    task_dir.mkdir(parents=True, exist_ok=True)
    (task_dir / "transitions.json").write_text(canonical_text, encoding="utf-8")

    android_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "android",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "applicationId": APP_ID,
        "ownerClass": ANDROID_OWNER,
        "uiInteractionMode": "real_ui",
        "uiActions": UI_ACTIONS,
        "cases": enriched_cases,
        "checkpoints": CHECKPOINTS,
    }
    (mig_dir / "android").mkdir(parents=True, exist_ok=True)
    (mig_dir / "android" / "bindings.json").write_text(
        json.dumps(android_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    arkts_bindings = {
        "schemaVersion": 1,
        "taskId": TASK_ID,
        "canonicalContract": "../canonical/transitions.json",
        "platform": "arkts",
        "observationMode": "runtime_state_transition",
        "bindingVariant": "kit_v2_owner",
        "bundleName": APP_ID,
        "ownerClass": ARKTS_OWNER,
        "ownerImport": ARKTS_OWNER_IMPORT,
        "uiInteractionMode": "real_ui",
        "uiActions": UI_ACTIONS,
        "cases": enriched_cases,
        "checkpoints": CHECKPOINTS,
    }
    (mig_dir / "arkts").mkdir(parents=True, exist_ok=True)
    (mig_dir / "arkts" / "bindings.json").write_text(
        json.dumps(arkts_bindings, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Wrote {len(enriched_cases)} cases across {len(CHECKPOINTS)} checkpoints.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
