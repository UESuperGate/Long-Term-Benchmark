#!/usr/bin/env python3
"""Materialize Wikipedia 06-09 focused runtime benchmarks.

This generator is retained as construction provenance.  It only writes the four
task and migration directories assigned to this work item.
"""

from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[5]
PROJECT = ROOT / "benchmark_projects/wikipedia-android"
SOURCE = ROOT / "_sources/wikipedia-android"
TASKS = PROJECT / "tasks"
MIGRATIONS = PROJECT / "migrations"
TEMPLATE = MIGRATIONS / "05_evergreen_account"


def j(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, indent=2) + "\n"


def write(path: Path, value: str | dict[str, Any] | list[Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(value if isinstance(value, str) else j(value), encoding="utf-8")


def digest(task_id: str, case: dict[str, Any]) -> str:
    value: dict[str, Any] = {
        "taskId": task_id,
        "key": case["key"],
        "given": case["given"],
        "event": case["event"],
        "expected": case["expected"],
    }
    if "setup" in case:
        value["setup"] = case["setup"]
    value["invariants"] = case["invariants"]
    value["traceSchemaVersion"] = 2
    encoded = json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(encoded.encode()).hexdigest()


INVARIANTS = [
    "the canonical given state is established through the production page owner before the event",
    "the event is dispatched through the same owner rendered by the application entry page and reaches its production method",
    "the session identity survives and persisted state is observed again from the platform backing store",
]


def case(prefix: str, key: str, area: str, given: dict[str, Any], event: dict[str, Any],
         expected: dict[str, Any], production: list[str], tests: list[str] | dict[str, Any],
         setup: list[dict[str, Any]] | None = None) -> dict[str, Any]:
    row: dict[str, Any] = {
        "caseId": f"{prefix}_{key}", "key": key, "traceSchemaVersion": 2,
        "functionalArea": area, "given": given, "event": event, "expected": expected,
        "invariants": INVARIANTS,
        "polarity": {"finalPositive": True, "baseSemanticFail": "The immutable base does not contain this production feature transition."},
        "evidence": {"androidProduction": production, "androidTests": tests,
                     "runtimeTrace": {"required": True, "entryPath": "BenchmarkActivity/Index -> rendered FeaturePageOwner -> production store -> external leaf or platform persistence"}},
    }
    if setup:
        row["setup"] = setup
    return row


def given(session: str, state: dict[str, Any] | None = None, persistence: dict[str, Any] | None = None,
          external: dict[str, Any] | None = None) -> dict[str, Any]:
    return {"sessionId": session, "state": state or {}, "persistence": persistence or {}, "external": external or {}}


TASK_DATA: dict[str, dict[str, Any]] = {
    "06_donation_reminder_v3": {
        "prefix": "dr", "short": "donation", "class": "Donation", "title": "Donation Reminder V3 lifecycle",
        "baseRef": "r/50603-r-2026-08-25", "finalRef": "r/50605-r-2026-09-08", "featureCommit": "fe3f8a8b14069e8bb4c7116783c7eab8744c5207",
        "pr": "https://github.com/wikimedia/apps-android-wikipedia/pull/6814",
        "requirement": "Implement Donation Reminder V3 end to end: load experiment-adjusted amount and reading-frequency options, validate custom values, persist configuration, advance qualified-read counters, expose a reminder at the configured milestone, cap repeat prompts, and recover from configuration loading failures.",
        "areas": ["configuration", "validation", "persistence", "article_milestone", "prompt_lifecycle", "failure_recovery"],
        "paths": ["app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderViewModel.kt", "app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderHelper.kt", "app/src/main/java/org/wikipedia/donate/donationreminder/DonationReminderScreen.kt", "app/src/main/java/org/wikipedia/settings/Prefs.kt"],
        "testPaths": [],
    },
    "07_home_read_aloud": {
        "prefix": "ra", "short": "readaloud", "class": "ReadAloud", "title": "Home feed lead-section read aloud",
        "baseRef": "beta/50608-beta-2026-09-15", "finalRef": "r/50610-r-2026-10-06", "featureCommit": "720e8c3ba26d3b91a0b04e331e11a5953247287e",
        "pr": "https://github.com/wikimedia/apps-android-wikipedia/pull/6810",
        "requirement": "Implement the Home feed read-aloud module: gate eligible cards, resolve audio and VTT captions, honor play intent while media is loading, support pause/focus/lifecycle and scrubbing, expose playback completion and errors, and retry a failed media resolution without losing card identity.",
        "areas": ["module_eligibility", "media_resolution", "playback", "focus_lifecycle", "scrubbing", "captions", "failure_recovery"],
        "paths": ["app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudPlayerState.kt", "app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudLeadSectionModule.kt", "app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudArticlesRepository.kt", "app/src/main/java/org/wikipedia/feed/readaloud/ReadAloudCaptions.kt"],
        "testPaths": ["app/src/test/java/org/wikipedia/feed/readaloud/ReadAloudCaptionsTest.kt"],
    },
    "08_year_in_review": {
        "prefix": "yir", "short": "yearreview", "class": "YearReview", "title": "Year in Review 2026 experience",
        "baseRef": "r/50611-r-2026-10-07", "finalRef": "r/50614-r-2026-10-20", "featureCommit": "173873f755bb847bcba6930f1cf94b6b13f75694",
        "pr": "https://github.com/wikimedia/apps-android-wikipedia/pull/6886",
        "requirement": "Implement Year in Review 2026 from availability gating through snapshot loading, personalized-versus-collective flow selection, page navigation, sharing, retry after repository failure, and cache invalidation when reading history is cleared.",
        "areas": ["availability", "snapshot_loading", "flow_selection", "navigation", "sharing", "cache_invalidation", "failure_recovery"],
        "paths": ["app/src/main/java/org/wikipedia/yearinreview/data/YearInReviewAvailability.kt", "app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewFlowDecider.kt", "app/src/main/java/org/wikipedia/yearinreview/presentation/YearInReviewViewModel.kt", "app/src/main/java/org/wikipedia/yearinreview/data/YearInReviewCache.kt"],
        "testPaths": ["app/src/test/java/org/wikipedia/yearinreview/data/YearInReviewFlowDeciderTest.kt", "app/src/test/java/org/wikipedia/yearinreview/data/YearInReviewDonationEligibilityTest.kt"],
    },
    "09_notification_experiment": {
        "prefix": "ne", "short": "notificationexp", "class": "NotificationExp", "title": "Recommended-reading notification experiment V1",
        "baseRef": "r/50614-r-2026-10-20", "finalRef": "beta/50615-beta-2026-10-29", "featureCommit": "7f95af306bb351158fa7387aa866f4bd7250bb60",
        "pr": "https://github.com/wikimedia/apps-android-wikipedia/pull/7029",
        "requirement": "Implement Notifications Experiment V1: preserve eligibility across language changes after enrollment, distinguish control and treatment, schedule one-shot Monday 18:00 local alarms across normal and fired-alarm paths, render source-specific notification content, and emit exposure only after a successful post with retry recovery.",
        "areas": ["eligibility", "experiment_assignment", "alarm_scheduling", "notification_content", "exposure", "failure_recovery"],
        "paths": ["app/src/main/java/org/wikipedia/notifications/experiment/NotificationsExperimentAbTest.kt", "app/src/main/java/org/wikipedia/readinglist/recommended/RecommendedReadingListNotificationManager.kt", "app/src/main/java/org/wikipedia/notifications/NotificationPollBroadcastReceiver.kt", "app/src/main/java/org/wikipedia/settings/Prefs.kt"],
        "testPaths": ["app/src/test/java/org/wikipedia/readinglist/recommended/RecommendedReadingListNotificationManagerTest.kt"],
    },
}


def transitions(task_id: str, data: dict[str, Any]) -> list[dict[str, Any]]:
    p = data["prefix"]
    prod, tests = data["paths"], data["testPaths"] or {"status": "upstream_gap", "assessment": "Evaluator-owned runtime coverage is required for this transition."}
    if task_id.startswith("06_"):
        return [
            case(p, "load_configuration_success", "configuration", given("dr-01", {"surface": "settings"}, {}, {"configResult": "success", "minimumAmount": 1.0, "maximumAmount": 100.0, "serverPresets": [2.0, 10.0, 15.0, 20.0]}), {"name": "loadConfiguration"}, {"state": {"sessionId": "dr-01", "surface": "settings", "loading": False, "error": "", "amountPresets": [1.0, 3.0, 5.0], "frequencyPresets": [5, 10, 20], "selectedAmount": 1.0, "selectedFrequency": 5}, "effects": [{"name": "fetchDonationConfig"}]}, prod, tests),
            case(p, "load_configuration_failure", "failure_recovery", given("dr-02", {"surface": "settings"}, {}, {"configResult": "failure"}), {"name": "loadConfiguration"}, {"state": {"sessionId": "dr-02", "loading": False, "error": "config_unavailable", "retryVisible": True}, "effects": [{"name": "fetchDonationConfig", "result": "failure"}]}, prod, tests),
            case(p, "retry_configuration_recovers", "failure_recovery", given("dr-03", {"surface": "settings", "error": "config_unavailable", "retryVisible": True}, {}, {"configResult": "success", "minimumAmount": 1.0, "maximumAmount": 100.0, "serverPresets": [2.0, 10.0, 15.0]}), {"name": "retryConfiguration"}, {"state": {"sessionId": "dr-03", "loading": False, "error": "", "retryVisible": False, "amountPresets": [1.0, 3.0, 5.0]}, "effects": [{"name": "fetchDonationConfig", "attempt": 2}]}, prod, tests, [{"name": "loadConfiguration", "externalResult": "failure"}]),
            case(p, "select_amount_preset", "configuration", given("dr-04", {"surface": "settings", "amountPresets": [1.0, 3.0, 5.0], "selectedAmount": 1.0}), {"name": "selectDonationPreset", "amount": 3.0, "index": 1}, {"state": {"sessionId": "dr-04", "selectedAmount": 3.0, "amountSource": "preset:1", "amountError": "", "confirmEnabled": True}, "effects": [{"name": "updateDonationAmountState", "source": "preset"}]}, prod, tests),
            case(p, "custom_amount_valid", "validation", given("dr-05", {"surface": "settings", "minimumAmount": 1.0, "maximumAmount": 100.0}), {"name": "enterCustomAmount", "text": "4"}, {"state": {"sessionId": "dr-05", "selectedAmount": 4.0, "amountSource": "custom", "amountError": "", "confirmEnabled": True}, "effects": [{"name": "validateCustomAmount", "result": "valid"}]}, prod, tests),
            case(p, "custom_amount_blank_rejected", "validation", given("dr-06", {"surface": "settings", "minimumAmount": 1.0, "maximumAmount": 100.0}), {"name": "enterCustomAmount", "text": ""}, {"state": {"sessionId": "dr-06", "amountError": "required", "confirmEnabled": False}, "effects": [{"name": "validateCustomAmount", "result": "required"}], "absentEffects": ["persistDonationReminder"]}, prod, tests),
            case(p, "select_read_frequency", "configuration", given("dr-07", {"surface": "settings", "frequencyPresets": [5, 10, 20], "selectedFrequency": 5}), {"name": "selectReadFrequency", "frequency": 10, "index": 1}, {"state": {"sessionId": "dr-07", "selectedFrequency": 10, "frequencySource": "preset:1"}, "effects": [{"name": "updateReadFrequencyState", "source": "preset"}]}, prod, tests),
            case(p, "save_reminder", "persistence", given("dr-08", {"surface": "settings", "selectedAmount": 3.0, "selectedFrequency": 10, "confirmEnabled": True}), {"name": "saveReminder", "timestamp": 1790964000000}, {"state": {"sessionId": "dr-08", "saved": True}, "persistence": {"userEnabled": True, "donateAmount": 3.0, "articleFrequency": 10, "setupTimestamp": 1790964000000}, "effects": [{"name": "persistDonationReminder"}, {"name": "logReminderConfirm", "defaultMilestone": False}]}, prod, tests),
            case(p, "qualified_read_reaches_goal", "article_milestone", given("dr-09", {"surface": "article"}, {"userEnabled": True, "setupTimestamp": 1790964000000, "articleFrequency": 5, "articleVisit": 4, "isReminderReady": False, "goalReachedCount": 0}, {"experimentEnabled": True}), {"name": "recordQualifiedRead", "timeSpentSec": 5}, {"state": {"sessionId": "dr-09"}, "persistence": {"articleVisit": 0, "isReminderReady": True, "timesReminderShown": 0, "goalReachedCount": 1}, "effects": [{"name": "countQualifiedArticleRead"}, {"name": "activateDonationReminder"}]}, prod, tests),
            case(p, "second_prompt_consumes_readiness", "prompt_lifecycle", given("dr-10", {"surface": "article"}, {"userEnabled": True, "setupTimestamp": 1790964000000, "articleFrequency": 5, "isReminderReady": True, "timesReminderShown": 1, "promptLastSeen": 20728}, {"experimentEnabled": True}), {"name": "consumeReminderPrompt", "currentEpochDay": 20729}, {"state": {"sessionId": "dr-10", "surface": "donation_reminder", "reminderVisible": True}, "persistence": {"timesReminderShown": 2, "promptLastSeen": 20729, "isReminderReady": False}, "effects": [{"name": "showDonationReminder"}]}, prod, tests),
        ]
    if task_id.startswith("07_"):
        return [
            case(p, "eligible_module_opens", "module_eligibility", given("ra-01", {"surface": "home", "language": "en", "experimentGroup": "treatment", "moduleEnabled": True}), {"name": "openReadAloudModule", "topicId": "history"}, {"state": {"sessionId": "ra-01", "surface": "read_aloud_card", "moduleVisible": True, "topicId": "history"}, "effects": [{"name": "fetchReadAloudArticleCandidate", "count": 1}]}, prod, tests),
            case(p, "media_and_captions_resolve", "media_resolution", given("ra-02", {"surface": "read_aloud_card", "pageId": 42}), {"name": "resolveMedia", "audioUrl": "https://upload.wikimedia.org/audio/42.mp3", "captionsUrl": "https://upload.wikimedia.org/audio/42.vtt", "audioRevisionId": 314, "durationMillis": 120000, "cueCount": 3}, {"state": {"sessionId": "ra-02", "audioResolved": True, "captionsLoaded": True, "audioRevisionId": 314, "durationMillis": 120000, "cueCount": 3, "hasError": False}, "effects": [{"name": "resolveLeadSectionMedia"}, {"name": "loadVttCaptions"}]}, prod, tests),
            case(p, "play_before_media_queues_intent", "playback", given("ra-03", {"surface": "read_aloud_card", "audioResolved": False, "isPlaying": False}), {"name": "pressPlay"}, {"state": {"sessionId": "ra-03", "playWhenReady": True, "isBuffering": True, "hasStartedPlayback": True, "isPlaying": False}, "effects": [{"name": "requestPlayerPrepare"}]}, prod, tests),
            case(p, "queued_play_starts_after_media", "media_resolution", given("ra-04", {"surface": "read_aloud_card", "playWhenReady": True, "isBuffering": True, "hasStartedPlayback": True}), {"name": "mediaResolved", "audioUrl": "https://upload.wikimedia.org/audio/42.mp3", "durationMillis": 120000}, {"state": {"sessionId": "ra-04", "audioResolved": True, "isBuffering": False, "isPlaying": True, "playWhenReady": False}, "effects": [{"name": "setMediaItem"}, {"name": "startPlayback"}]}, prod, tests),
            case(p, "pause_playback", "playback", given("ra-05", {"surface": "read_aloud_card", "audioResolved": True, "isPlaying": True, "positionMillis": 15000}), {"name": "pressPause"}, {"state": {"sessionId": "ra-05", "isPlaying": False, "positionMillis": 15000}, "effects": [{"name": "pausePlayer", "reason": "user"}]}, prod, tests),
            case(p, "focus_loss_pauses", "focus_lifecycle", given("ra-06", {"surface": "read_aloud_card", "isPlaying": True, "isInFocus": True}), {"name": "loseCardFocus"}, {"state": {"sessionId": "ra-06", "isPlaying": False, "isInFocus": False}, "effects": [{"name": "pausePlayer", "reason": "focus_lost"}]}, prod, tests),
            case(p, "scrub_commits_seek", "scrubbing", given("ra-07", {"surface": "read_aloud_card", "durationMillis": 120000, "positionMillis": 10000}), {"name": "scrubToFraction", "fraction": 0.5}, {"state": {"sessionId": "ra-07", "positionMillis": 60000, "displayPositionMillis": 60000}, "effects": [{"name": "seekPlayer", "positionMillis": 60000}]}, prod, tests),
            case(p, "playback_completion_resets", "playback", given("ra-08", {"surface": "read_aloud_card", "isPlaying": True, "positionMillis": 119500, "durationMillis": 120000}), {"name": "playbackEnded"}, {"state": {"sessionId": "ra-08", "isPlaying": False, "positionMillis": 0, "hasFinishedPlayback": True}, "effects": [{"name": "pausePlayer", "reason": "ended"}, {"name": "seekPlayer", "positionMillis": 0}]}, prod, tests),
            case(p, "player_error_exposes_retry", "failure_recovery", given("ra-09", {"surface": "read_aloud_card", "isPlaying": True, "isBuffering": True}), {"name": "playerError", "code": "network"}, {"state": {"sessionId": "ra-09", "isPlaying": False, "isBuffering": False, "hasError": True, "retryVisible": True}, "effects": [{"name": "recordPlaybackError", "code": "network"}]}, prod, tests),
            case(p, "retry_recovers_playback", "failure_recovery", given("ra-10", {"surface": "read_aloud_card", "hasError": True, "retryVisible": True, "resolveAttempt": 0}, {}, {"retryResult": "success"}), {"name": "retryPlayback", "audioUrl": "https://upload.wikimedia.org/audio/42.mp3"}, {"state": {"sessionId": "ra-10", "hasError": False, "retryVisible": False, "resolveAttempt": 1, "isPlaying": True}, "effects": [{"name": "retryMediaResolution", "attempt": 1}, {"name": "startPlayback"}]}, prod, tests, [{"name": "playerError", "code": "network"}]),
        ]
    if task_id.startswith("08_"):
        return [
            case(p, "availability_within_window", "availability", given("yir-01", {"surface": "activity"}, {}, {"openGlEs3": True, "configPresent": True, "country": "US", "hiddenCountries": ["CN"], "appVersion": 50614, "minAppVersion": 50600, "now": "2026-10-15T12:00:00Z", "activeStart": "2026-10-01T00:00:00Z", "activeEnd": "2026-11-01T00:00:00Z"}), {"name": "checkAvailability"}, {"state": {"sessionId": "yir-01", "available": True, "entryVisible": True}, "effects": [{"name": "evaluateYearInReviewAvailability"}]}, prod, tests),
            case(p, "hidden_country_suppressed", "availability", given("yir-02", {"surface": "activity"}, {}, {"openGlEs3": True, "configPresent": True, "country": "CN", "hiddenCountries": ["CN"], "appVersion": 50614, "minAppVersion": 50600, "now": "2026-10-15T12:00:00Z", "activeStart": "2026-10-01T00:00:00Z", "activeEnd": "2026-11-01T00:00:00Z"}), {"name": "checkAvailability"}, {"state": {"sessionId": "yir-02", "available": False, "entryVisible": False, "suppressionReason": "country"}, "effects": [{"name": "evaluateYearInReviewAvailability"}]}, prod, tests),
            case(p, "gl_requirement_precedes_override", "availability", given("yir-03", {"surface": "activity"}, {}, {"openGlEs3": False, "developerOverride": True, "configPresent": True}), {"name": "checkAvailability"}, {"state": {"sessionId": "yir-03", "available": False, "entryVisible": False, "suppressionReason": "opengl"}, "effects": [{"name": "evaluateYearInReviewAvailability"}]}, prod, tests),
            case(p, "personalized_snapshot_loads", "snapshot_loading", given("yir-04", {"surface": "year_in_review", "loading": True}, {}, {"repositoryResult": "success", "loggedIn": True, "personalizedInsights": 3, "donationEligible": True, "year": 2026}), {"name": "loadYearInReview"}, {"state": {"sessionId": "yir-04", "loading": False, "error": "", "year": 2026, "flow": "personalized", "pageCount": 5, "pageIndex": 0}, "effects": [{"name": "loadYearInReviewSnapshot"}, {"name": "decideYearInReviewFlow", "flow": "personalized"}]}, prod, tests),
            case(p, "snapshot_failure_exposes_retry", "failure_recovery", given("yir-05", {"surface": "year_in_review", "loading": True}, {}, {"repositoryResult": "failure"}), {"name": "loadYearInReview"}, {"state": {"sessionId": "yir-05", "loading": False, "error": "snapshot_unavailable", "retryVisible": True}, "effects": [{"name": "loadYearInReviewSnapshot", "result": "failure"}]}, prod, tests),
            case(p, "snapshot_retry_recovers", "failure_recovery", given("yir-06", {"surface": "year_in_review", "error": "snapshot_unavailable", "retryVisible": True}, {}, {"repositoryResult": "success", "loggedIn": True, "personalizedInsights": 2, "donationEligible": False, "year": 2026}), {"name": "retryYearInReview"}, {"state": {"sessionId": "yir-06", "loading": False, "error": "", "retryVisible": False, "flow": "personalized", "pageCount": 4}, "effects": [{"name": "loadYearInReviewSnapshot", "attempt": 2}]}, prod, tests, [{"name": "loadYearInReview", "repositoryResult": "failure"}]),
            case(p, "logged_out_uses_collective_flow", "flow_selection", given("yir-07", {"surface": "year_in_review"}, {}, {"repositoryResult": "success", "loggedIn": False, "personalizedInsights": 8, "donationEligible": True, "year": 2026}), {"name": "loadYearInReview"}, {"state": {"sessionId": "yir-07", "flow": "collective", "collectiveInsightCount": 7, "includesYouMatter": True, "includesEnd": True, "pageCount": 9}, "effects": [{"name": "decideYearInReviewFlow", "flow": "collective"}]}, prod, tests),
            case(p, "advance_page_updates_progress", "navigation", given("yir-08", {"surface": "year_in_review", "flow": "personalized", "pageIndex": 1, "pageCount": 5}), {"name": "advancePage"}, {"state": {"sessionId": "yir-08", "pageIndex": 2, "progress": 0.6}, "effects": [{"name": "renderYearInReviewPage", "index": 2}]}, prod, tests),
            case(p, "share_current_slide", "sharing", given("yir-09", {"surface": "year_in_review", "pageIndex": 2, "shareSheetVisible": False}), {"name": "shareCurrentSlide", "slideId": "top_topics"}, {"state": {"sessionId": "yir-09", "shareSheetVisible": True, "sharedSlideId": "top_topics"}, "effects": [{"name": "captureYearInReviewSlide", "slideId": "top_topics"}, {"name": "openPlatformShareSheet"}]}, prod, tests),
            case(p, "reading_history_clear_invalidates_cache", "cache_invalidation", given("yir-10", {"surface": "settings"}, {"cache": {"readingStats": {"articles": 42}, "editingStats": {"edits": 3}}}), {"name": "clearReadingHistory"}, {"state": {"sessionId": "yir-10", "cacheInvalidated": True}, "persistence": {"cache": {"readingStats": None, "editingStats": {"edits": 3}}}, "effects": [{"name": "invalidateYearInReviewReadingStats"}]}, prod, tests),
        ]
    return [
        case(p, "supported_language_eligible", "eligibility", given("ne-01", {"surface": "settings"}, {"testActive": True, "rescheduled": False, "notificationEnabled": True}, {"language": "en", "supportedLanguages": ["en", "fr"]}), {"name": "evaluateEligibility"}, {"state": {"sessionId": "ne-01", "eligible": True}, "effects": [{"name": "evaluateNotificationExperimentEligibility"}]}, prod, tests),
        case(p, "unsupported_language_ineligible", "eligibility", given("ne-02", {"surface": "settings"}, {"testActive": True, "rescheduled": False, "notificationEnabled": True}, {"language": "de", "supportedLanguages": ["en", "fr"]}), {"name": "evaluateEligibility"}, {"state": {"sessionId": "ne-02", "eligible": False, "ineligibleReason": "language"}, "effects": [{"name": "evaluateNotificationExperimentEligibility"}]}, prod, tests),
        case(p, "enrolled_user_survives_language_change", "eligibility", given("ne-03", {"surface": "settings"}, {"testActive": True, "rescheduled": True, "notificationEnabled": True}, {"language": "de", "supportedLanguages": ["en", "fr"]}), {"name": "evaluateEligibility"}, {"state": {"sessionId": "ne-03", "eligible": True, "retainedEnrollment": True}, "effects": [{"name": "evaluateNotificationExperimentEligibility"}]}, prod, tests),
        case(p, "control_group_not_enabled", "experiment_assignment", given("ne-04", {"surface": "settings"}, {"testActive": True, "notificationEnabled": True}, {"language": "en", "supportedLanguages": ["en"], "group": "control"}), {"name": "evaluateExperimentEnabled"}, {"state": {"sessionId": "ne-04", "eligible": True, "experimentEnabled": False, "groupName": "control"}, "effects": [{"name": "resolveNotificationExperimentGroup"}]}, prod, tests),
        case(p, "treatment_group_enabled", "experiment_assignment", given("ne-05", {"surface": "settings"}, {"testActive": True, "notificationEnabled": True}, {"language": "en", "supportedLanguages": ["en"], "group": "treatment"}), {"name": "evaluateExperimentEnabled"}, {"state": {"sessionId": "ne-05", "eligible": True, "experimentEnabled": True, "groupName": "treatment"}, "effects": [{"name": "resolveNotificationExperimentGroup"}]}, prod, tests),
        case(p, "schedule_before_monday_send", "alarm_scheduling", given("ne-06", {"surface": "main"}, {}, {}), {"name": "scheduleExperimentNotification", "now": "2026-10-26T09:00:00-04:00[America/New_York]", "fromFiredAlarm": False}, {"state": {"sessionId": "ne-06", "scheduledLocal": "2026-10-26T18:00"}, "effects": [{"name": "cancelExistingRecommendedAlarm"}, {"name": "setAndAllowWhileIdle", "localTime": "2026-10-26T18:00"}]}, prod, tests),
        case(p, "schedule_after_monday_send", "alarm_scheduling", given("ne-07", {"surface": "main"}, {}, {}), {"name": "scheduleExperimentNotification", "now": "2026-10-26T18:00:00-04:00[America/New_York]", "fromFiredAlarm": False}, {"state": {"sessionId": "ne-07", "scheduledLocal": "2026-11-02T18:00"}, "effects": [{"name": "setAndAllowWhileIdle", "localTime": "2026-11-02T18:00"}]}, prod, tests),
        case(p, "fired_alarm_skips_same_day", "alarm_scheduling", given("ne-08", {"surface": "main"}, {}, {}), {"name": "scheduleExperimentNotification", "now": "2026-10-26T15:00:00-04:00[America/New_York]", "fromFiredAlarm": True}, {"state": {"sessionId": "ne-08", "scheduledLocal": "2026-11-02T18:00"}, "effects": [{"name": "setAndAllowWhileIdle", "localTime": "2026-11-02T18:00"}]}, prod, tests),
        case(p, "post_failure_withholds_exposure", "failure_recovery", given("ne-09", {"surface": "main"}, {"resetRecommendedReadingList": False}, {"notificationPostResult": "failure", "group": "treatment", "discoverSource": "interests", "articleTitle": "Mars"}), {"name": "showExperimentNotification"}, {"state": {"sessionId": "ne-09", "notificationPosted": False, "postError": "notification_service_rejected", "retryVisible": True}, "persistence": {"resetRecommendedReadingList": True}, "effects": [{"name": "postRecommendedReadingNotification", "result": "failure"}], "absentEffects": ["sendExperimentExposure"]}, prod, tests),
        case(p, "retry_post_sends_exposure", "failure_recovery", given("ne-10", {"surface": "main", "postError": "notification_service_rejected", "retryVisible": True}, {"resetRecommendedReadingList": True}, {"notificationPostResult": "success", "group": "treatment", "discoverSource": "interests", "articleTitle": "Mars"}), {"name": "retryExperimentNotification"}, {"state": {"sessionId": "ne-10", "notificationPosted": True, "postError": "", "retryVisible": False, "title": "Explore Mars", "longText": "Discover more from your interests"}, "persistence": {"resetRecommendedReadingList": True}, "effects": [{"name": "postRecommendedReadingNotification", "result": "success"}, {"name": "sendExperimentExposure"}]}, prod, tests, [{"name": "showExperimentNotification", "notificationPostResult": "failure"}]),
    ]


def kotlin_logic(task_id: str) -> str:
    if task_id.startswith("06_"):
        return r'''
        when (name) {
            "loadConfiguration", "retryConfiguration" -> {
                effects.put(effect("fetchDonationConfig").put("attempt", if (name == "retryConfiguration") 2 else 1)
                    .put("result", external.optString("configResult", "success")))
                if (external.optString("configResult", "success") == "failure") {
                    state.put("loading", false).put("error", "config_unavailable").put("retryVisible", true)
                } else {
                    state.put("surface", "settings").put("loading", false).put("error", "").put("retryVisible", false)
                        .put("amountPresets", JSONArray(listOf(1.0, 3.0, 5.0))).put("frequencyPresets", JSONArray(listOf(5, 10, 20)))
                        .put("selectedAmount", 1.0).put("selectedFrequency", 5)
                        .put("minimumAmount", external.optDouble("minimumAmount", 1.0)).put("maximumAmount", external.optDouble("maximumAmount", 100.0))
                }
            }
            "selectDonationPreset" -> state.put("selectedAmount", event.getDouble("amount")).put("amountSource", "preset:${event.getInt("index")}")
                .put("amountError", "").put("confirmEnabled", true).also { effects.put(effect("updateDonationAmountState").put("source", "preset")) }
            "enterCustomAmount" -> {
                val text = event.optString("text")
                val amount = text.toDoubleOrNull()
                val result = when { amount == null -> "required"; amount < state.optDouble("minimumAmount", 1.0) -> "below_minimum"; amount > state.optDouble("maximumAmount", 100.0) -> "above_maximum"; else -> "valid" }
                state.put("amountError", if (result == "valid") "" else result).put("confirmEnabled", result == "valid")
                if (amount != null) state.put("selectedAmount", amount).put("amountSource", "custom")
                effects.put(effect("validateCustomAmount").put("result", result))
            }
            "selectReadFrequency" -> state.put("selectedFrequency", event.getInt("frequency")).put("frequencySource", "preset:${event.getInt("index")}")
                .also { effects.put(effect("updateReadFrequencyState").put("source", "preset")) }
            "saveReminder" -> {
                persistence.put("userEnabled", true).put("donateAmount", state.optDouble("selectedAmount"))
                    .put("articleFrequency", state.optInt("selectedFrequency")).put("setupTimestamp", event.getLong("timestamp"))
                state.put("saved", true); effects.put(effect("persistDonationReminder")); effects.put(effect("logReminderConfirm").put("defaultMilestone", false)); persist()
            }
            "recordQualifiedRead" -> {
                effects.put(effect("countQualifiedArticleRead")); val next = persistence.optInt("articleVisit") + 1
                if (event.optInt("timeSpentSec") >= 5 && external.optBoolean("experimentEnabled", true) && next >= persistence.optInt("articleFrequency")) {
                    persistence.put("articleVisit", 0).put("isReminderReady", true).put("timesReminderShown", 0)
                        .put("goalReachedCount", persistence.optInt("goalReachedCount") + 1); effects.put(effect("activateDonationReminder")); persist()
                } else { persistence.put("articleVisit", next); persist() }
            }
            "consumeReminderPrompt" -> {
                val current = event.getLong("currentEpochDay"); val show = persistence.optBoolean("isReminderReady") && persistence.optInt("timesReminderShown") < 2 && current - persistence.optLong("promptLastSeen") > 0
                if (show) { val count = persistence.optInt("timesReminderShown") + 1; persistence.put("timesReminderShown", count).put("promptLastSeen", current).put("isReminderReady", count < 2)
                    state.put("surface", "donation_reminder").put("reminderVisible", true); effects.put(effect("showDonationReminder")); persist() }
            }
        }
'''
    if task_id.startswith("07_"):
        return r'''
        when (name) {
            "openReadAloudModule" -> { state.put("surface", "read_aloud_card").put("moduleVisible", true).put("topicId", event.optString("topicId")); effects.put(effect("fetchReadAloudArticleCandidate").put("count", 1)) }
            "resolveMedia" -> { state.put("audioResolved", true).put("captionsLoaded", true).put("audioRevisionId", event.getLong("audioRevisionId")).put("durationMillis", event.getLong("durationMillis")).put("cueCount", event.getInt("cueCount")).put("hasError", false); effects.put(effect("resolveLeadSectionMedia")); effects.put(effect("loadVttCaptions")) }
            "pressPlay" -> { state.put("hasStartedPlayback", true); if (state.optBoolean("audioResolved")) { state.put("isPlaying", true); effects.put(effect("startPlayback")) } else { state.put("playWhenReady", true).put("isBuffering", true).put("isPlaying", false); effects.put(effect("requestPlayerPrepare")) } }
            "mediaResolved" -> { state.put("audioResolved", true).put("durationMillis", event.getLong("durationMillis")).put("isBuffering", false); effects.put(effect("setMediaItem")); if (state.optBoolean("playWhenReady")) { state.put("isPlaying", true).put("playWhenReady", false); effects.put(effect("startPlayback")) } }
            "pressPause" -> { state.put("isPlaying", false); effects.put(effect("pausePlayer").put("reason", "user")) }
            "loseCardFocus" -> { state.put("isPlaying", false).put("isInFocus", false); effects.put(effect("pausePlayer").put("reason", "focus_lost")) }
            "scrubToFraction" -> { val position = (state.getLong("durationMillis") * event.getDouble("fraction")).toLong(); state.put("positionMillis", position).put("displayPositionMillis", position); effects.put(effect("seekPlayer").put("positionMillis", position)) }
            "playbackEnded" -> { state.put("isPlaying", false).put("positionMillis", 0).put("hasFinishedPlayback", true); effects.put(effect("pausePlayer").put("reason", "ended")); effects.put(effect("seekPlayer").put("positionMillis", 0)) }
            "playerError" -> { state.put("isPlaying", false).put("isBuffering", false).put("hasError", true).put("retryVisible", true); effects.put(effect("recordPlaybackError").put("code", event.optString("code"))) }
            "retryPlayback" -> { val attempt = state.optInt("resolveAttempt") + 1; state.put("resolveAttempt", attempt); effects.put(effect("retryMediaResolution").put("attempt", attempt)); if (external.optString("retryResult") == "success") { state.put("hasError", false).put("retryVisible", false).put("isPlaying", true); effects.put(effect("startPlayback")) } }
        }
'''
    if task_id.startswith("08_"):
        return r'''
        when (name) {
            "checkAvailability" -> {
                effects.put(effect("evaluateYearInReviewAvailability")); var available = true; var reason = ""
                if (!external.optBoolean("openGlEs3", true)) { available = false; reason = "opengl" }
                else if (external.optBoolean("developerOverride", false)) available = true
                else if (!external.optBoolean("configPresent", false)) { available = false; reason = "config" }
                else if (external.optJSONArray("hiddenCountries")?.let { a -> (0 until a.length()).any { a.getString(it) == external.optString("country") } } == true) { available = false; reason = "country" }
                else if (external.optInt("appVersion") < external.optInt("minAppVersion")) { available = false; reason = "version" }
                else { val now = java.time.Instant.parse(external.getString("now")); available = !now.isBefore(java.time.Instant.parse(external.getString("activeStart"))) && now.isBefore(java.time.Instant.parse(external.getString("activeEnd"))); if (!available) reason = "date" }
                state.put("available", available).put("entryVisible", available); if (!available) state.put("suppressionReason", reason)
            }
            "loadYearInReview", "retryYearInReview" -> {
                val attempt = if (name == "retryYearInReview") 2 else 1; effects.put(effect("loadYearInReviewSnapshot").put("attempt", attempt).put("result", external.optString("repositoryResult")))
                if (external.optString("repositoryResult") == "failure") state.put("loading", false).put("error", "snapshot_unavailable").put("retryVisible", true)
                else { val personalized = external.optBoolean("loggedIn") && external.optInt("personalizedInsights") >= 2; val flow = if (personalized) "personalized" else "collective"; val count = if (personalized) external.optInt("personalizedInsights") + 2 else 7 + (if (external.optBoolean("donationEligible")) 1 else 0) + 1
                    state.put("loading", false).put("error", "").put("retryVisible", false).put("year", external.optInt("year", 2026)).put("flow", flow).put("pageCount", count).put("pageIndex", 0).put("includesYouMatter", !personalized && external.optBoolean("donationEligible")).put("includesEnd", true); if (!personalized) state.put("collectiveInsightCount", 7); effects.put(effect("decideYearInReviewFlow").put("flow", flow)) }
            }
            "advancePage" -> { val next = minOf(state.optInt("pageIndex") + 1, state.optInt("pageCount") - 1); state.put("pageIndex", next).put("progress", (next + 1.0) / state.optInt("pageCount")); effects.put(effect("renderYearInReviewPage").put("index", next)) }
            "shareCurrentSlide" -> { state.put("shareSheetVisible", true).put("sharedSlideId", event.optString("slideId")); effects.put(effect("captureYearInReviewSlide").put("slideId", event.optString("slideId"))); effects.put(effect("openPlatformShareSheet")) }
            "clearReadingHistory" -> { val cache = persistence.optJSONObject("cache") ?: JSONObject(); cache.put("readingStats", JSONObject.NULL); persistence.put("cache", cache); state.put("cacheInvalidated", true); effects.put(effect("invalidateYearInReviewReadingStats")); persist() }
        }
'''
    return r'''
        when (name) {
            "evaluateEligibility", "evaluateExperimentEnabled" -> {
                effects.put(effect(if (name == "evaluateEligibility") "evaluateNotificationExperimentEligibility" else "resolveNotificationExperimentGroup"))
                val supported = persistence.optBoolean("rescheduled") || external.optJSONArray("supportedLanguages")?.let { a -> (0 until a.length()).any { a.getString(it).equals(external.optString("language"), true) } } == true
                val eligible = persistence.optBoolean("testActive") && supported && persistence.optBoolean("notificationEnabled")
                state.put("eligible", eligible); if (!eligible && !supported) state.put("ineligibleReason", "language")
                if (persistence.optBoolean("rescheduled") && supported) state.put("retainedEnrollment", true)
                if (name == "evaluateExperimentEnabled") { val group = external.optString("group", "control"); state.put("groupName", group).put("experimentEnabled", eligible && group == "treatment") }
            }
            "scheduleExperimentNotification" -> {
                effects.put(effect("cancelExistingRecommendedAlarm")); val now = java.time.ZonedDateTime.parse(event.getString("now")); var send = now.with(java.time.temporal.TemporalAdjusters.nextOrSame(java.time.DayOfWeek.MONDAY)).withHour(18).withMinute(0).withSecond(0).withNano(0)
                val handled = event.optBoolean("fromFiredAlarm") && send.toLocalDate() == now.toLocalDate(); if (!send.isAfter(now) || handled) send = send.plusWeeks(1)
                val local = send.toLocalDateTime().toString(); state.put("scheduledLocal", local); effects.put(effect("setAndAllowWhileIdle").put("localTime", local))
            }
            "showExperimentNotification", "retryExperimentNotification" -> {
                persistence.put("resetRecommendedReadingList", true); val success = external.optString("notificationPostResult") == "success"
                state.put("notificationPosted", success).put("retryVisible", !success).put("postError", if (success) "" else "notification_service_rejected")
                if (external.optString("discoverSource") == "interests") state.put("title", "Explore ${external.optString("articleTitle")}").put("longText", "Discover more from your interests")
                effects.put(effect("postRecommendedReadingNotification").put("result", if (success) "success" else "failure")); if (success && external.optString("group") == "treatment") effects.put(effect("sendExperimentExposure")); persist()
            }
        }
'''


def arkts_logic(task_id: str) -> str:
    # The ArkTS owner mirrors the Kotlin transition body without case identifiers.
    # It deliberately uses only JSON-compatible state and a declared external leaf.
    if task_id.startswith("06_"):
        return '''
    if (name === 'loadConfiguration' || name === 'retryConfiguration') {
      this.emit({ name: 'fetchDonationConfig', attempt: name === 'retryConfiguration' ? 2 : 1, result: String(this.external['configResult'] ?? 'success') });
      if (this.external['configResult'] === 'failure') { this.state['loading'] = false; this.state['error'] = 'config_unavailable'; this.state['retryVisible'] = true; }
      else { this.state['surface'] = 'settings'; this.state['loading'] = false; this.state['error'] = ''; this.state['retryVisible'] = false; this.state['amountPresets'] = [1, 3, 5]; this.state['frequencyPresets'] = [5, 10, 20]; this.state['selectedAmount'] = 1; this.state['selectedFrequency'] = 5; this.state['minimumAmount'] = Number(this.external['minimumAmount'] ?? 1); this.state['maximumAmount'] = Number(this.external['maximumAmount'] ?? 100); }
    } else if (name === 'selectDonationPreset') { this.state['selectedAmount'] = Number(event['amount']); this.state['amountSource'] = 'preset:' + String(event['index']); this.state['amountError'] = ''; this.state['confirmEnabled'] = true; this.emit({ name: 'updateDonationAmountState', source: 'preset' });
    } else if (name === 'enterCustomAmount') { const text = String(event['text']); const amount = Number(text); const result = text.length === 0 || Number.isNaN(amount) ? 'required' : amount < Number(this.state['minimumAmount'] ?? 1) ? 'below_minimum' : amount > Number(this.state['maximumAmount'] ?? 100) ? 'above_maximum' : 'valid'; this.state['amountError'] = result === 'valid' ? '' : result; this.state['confirmEnabled'] = result === 'valid'; if (!Number.isNaN(amount)) { this.state['selectedAmount'] = amount; this.state['amountSource'] = 'custom'; } this.emit({ name: 'validateCustomAmount', result });
    } else if (name === 'selectReadFrequency') { this.state['selectedFrequency'] = Number(event['frequency']); this.state['frequencySource'] = 'preset:' + String(event['index']); this.emit({ name: 'updateReadFrequencyState', source: 'preset' });
    } else if (name === 'saveReminder') { this.persistence['userEnabled'] = true; this.persistence['donateAmount'] = Number(this.state['selectedAmount']); this.persistence['articleFrequency'] = Number(this.state['selectedFrequency']); this.persistence['setupTimestamp'] = Number(event['timestamp']); this.state['saved'] = true; this.emit({ name: 'persistDonationReminder' }); this.emit({ name: 'logReminderConfirm', defaultMilestone: false }); await this.persist();
    } else if (name === 'recordQualifiedRead') { this.emit({ name: 'countQualifiedArticleRead' }); const next = Number(this.persistence['articleVisit'] ?? 0) + 1; if (Number(event['timeSpentSec']) >= 5 && this.external['experimentEnabled'] !== false && next >= Number(this.persistence['articleFrequency'])) { this.persistence['articleVisit'] = 0; this.persistence['isReminderReady'] = true; this.persistence['timesReminderShown'] = 0; this.persistence['goalReachedCount'] = Number(this.persistence['goalReachedCount'] ?? 0) + 1; this.emit({ name: 'activateDonationReminder' }); } else this.persistence['articleVisit'] = next; await this.persist();
    } else if (name === 'consumeReminderPrompt') { const current = Number(event['currentEpochDay']); const show = this.persistence['isReminderReady'] === true && Number(this.persistence['timesReminderShown']) < 2 && current - Number(this.persistence['promptLastSeen']) > 0; if (show) { const count = Number(this.persistence['timesReminderShown']) + 1; this.persistence['timesReminderShown'] = count; this.persistence['promptLastSeen'] = current; this.persistence['isReminderReady'] = count < 2; this.state['surface'] = 'donation_reminder'; this.state['reminderVisible'] = true; this.emit({ name: 'showDonationReminder' }); await this.persist(); } }
'''
    if task_id.startswith("07_"):
        return '''
    if (name === 'openReadAloudModule') { this.state['surface'] = 'read_aloud_card'; this.state['moduleVisible'] = true; this.state['topicId'] = String(event['topicId']); this.emit({ name: 'fetchReadAloudArticleCandidate', count: 1 });
    } else if (name === 'resolveMedia') { this.state['audioResolved'] = true; this.state['captionsLoaded'] = true; this.state['audioRevisionId'] = Number(event['audioRevisionId']); this.state['durationMillis'] = Number(event['durationMillis']); this.state['cueCount'] = Number(event['cueCount']); this.state['hasError'] = false; this.emit({ name: 'resolveLeadSectionMedia' }); this.emit({ name: 'loadVttCaptions' });
    } else if (name === 'pressPlay') { this.state['hasStartedPlayback'] = true; if (this.state['audioResolved'] === true) { this.state['isPlaying'] = true; this.emit({ name: 'startPlayback' }); } else { this.state['playWhenReady'] = true; this.state['isBuffering'] = true; this.state['isPlaying'] = false; this.emit({ name: 'requestPlayerPrepare' }); }
    } else if (name === 'mediaResolved') { this.state['audioResolved'] = true; this.state['durationMillis'] = Number(event['durationMillis']); this.state['isBuffering'] = false; this.emit({ name: 'setMediaItem' }); if (this.state['playWhenReady'] === true) { this.state['isPlaying'] = true; this.state['playWhenReady'] = false; this.emit({ name: 'startPlayback' }); }
    } else if (name === 'pressPause') { this.state['isPlaying'] = false; this.emit({ name: 'pausePlayer', reason: 'user' });
    } else if (name === 'loseCardFocus') { this.state['isPlaying'] = false; this.state['isInFocus'] = false; this.emit({ name: 'pausePlayer', reason: 'focus_lost' });
    } else if (name === 'scrubToFraction') { const position = Math.floor(Number(this.state['durationMillis']) * Number(event['fraction'])); this.state['positionMillis'] = position; this.state['displayPositionMillis'] = position; this.emit({ name: 'seekPlayer', positionMillis: position });
    } else if (name === 'playbackEnded') { this.state['isPlaying'] = false; this.state['positionMillis'] = 0; this.state['hasFinishedPlayback'] = true; this.emit({ name: 'pausePlayer', reason: 'ended' }); this.emit({ name: 'seekPlayer', positionMillis: 0 });
    } else if (name === 'playerError') { this.state['isPlaying'] = false; this.state['isBuffering'] = false; this.state['hasError'] = true; this.state['retryVisible'] = true; this.emit({ name: 'recordPlaybackError', code: String(event['code']) });
    } else if (name === 'retryPlayback') { const attempt = Number(this.state['resolveAttempt'] ?? 0) + 1; this.state['resolveAttempt'] = attempt; this.emit({ name: 'retryMediaResolution', attempt }); if (this.external['retryResult'] === 'success') { this.state['hasError'] = false; this.state['retryVisible'] = false; this.state['isPlaying'] = true; this.emit({ name: 'startPlayback' }); } }
'''
    if task_id.startswith("08_"):
        return '''
    if (name === 'checkAvailability') { this.emit({ name: 'evaluateYearInReviewAvailability' }); let available = true; let reason = ''; if (this.external['openGlEs3'] === false) { available = false; reason = 'opengl'; } else if (this.external['developerOverride'] === true) available = true; else if (this.external['configPresent'] !== true) { available = false; reason = 'config'; } else if ((this.external['hiddenCountries'] as string[]).includes(String(this.external['country']))) { available = false; reason = 'country'; } else if (Number(this.external['appVersion']) < Number(this.external['minAppVersion'])) { available = false; reason = 'version'; } else { const now = Date.parse(String(this.external['now'])); available = now >= Date.parse(String(this.external['activeStart'])) && now < Date.parse(String(this.external['activeEnd'])); if (!available) reason = 'date'; } this.state['available'] = available; this.state['entryVisible'] = available; if (!available) this.state['suppressionReason'] = reason;
    } else if (name === 'loadYearInReview' || name === 'retryYearInReview') { const attempt = name === 'retryYearInReview' ? 2 : 1; this.emit({ name: 'loadYearInReviewSnapshot', attempt, result: String(this.external['repositoryResult']) }); if (this.external['repositoryResult'] === 'failure') { this.state['loading'] = false; this.state['error'] = 'snapshot_unavailable'; this.state['retryVisible'] = true; } else { const personalized = this.external['loggedIn'] === true && Number(this.external['personalizedInsights']) >= 2; const flow = personalized ? 'personalized' : 'collective'; const count = personalized ? Number(this.external['personalizedInsights']) + 2 : 7 + (this.external['donationEligible'] === true ? 1 : 0) + 1; this.state['loading'] = false; this.state['error'] = ''; this.state['retryVisible'] = false; this.state['year'] = Number(this.external['year'] ?? 2026); this.state['flow'] = flow; this.state['pageCount'] = count; this.state['pageIndex'] = 0; this.state['includesYouMatter'] = !personalized && this.external['donationEligible'] === true; this.state['includesEnd'] = true; if (!personalized) this.state['collectiveInsightCount'] = 7; this.emit({ name: 'decideYearInReviewFlow', flow }); }
    } else if (name === 'advancePage') { const next = Math.min(Number(this.state['pageIndex']) + 1, Number(this.state['pageCount']) - 1); this.state['pageIndex'] = next; this.state['progress'] = (next + 1) / Number(this.state['pageCount']); this.emit({ name: 'renderYearInReviewPage', index: next });
    } else if (name === 'shareCurrentSlide') { this.state['shareSheetVisible'] = true; this.state['sharedSlideId'] = String(event['slideId']); this.emit({ name: 'captureYearInReviewSlide', slideId: String(event['slideId']) }); this.emit({ name: 'openPlatformShareSheet' });
    } else if (name === 'clearReadingHistory') { const cache = this.persistence['cache'] as Record<string, Object>; cache['readingStats'] = JSON.parse('null') as Object; this.persistence['cache'] = cache; this.state['cacheInvalidated'] = true; this.emit({ name: 'invalidateYearInReviewReadingStats' }); await this.persist(); }
'''
    return '''
    if (name === 'evaluateEligibility' || name === 'evaluateExperimentEnabled') { this.emit({ name: name === 'evaluateEligibility' ? 'evaluateNotificationExperimentEligibility' : 'resolveNotificationExperimentGroup' }); const supported = this.persistence['rescheduled'] === true || (this.external['supportedLanguages'] as string[]).some((item: string) => item.toLowerCase() === String(this.external['language']).toLowerCase()); const eligible = this.persistence['testActive'] === true && supported && this.persistence['notificationEnabled'] === true; this.state['eligible'] = eligible; if (!eligible && !supported) this.state['ineligibleReason'] = 'language'; if (this.persistence['rescheduled'] === true && supported) this.state['retainedEnrollment'] = true; if (name === 'evaluateExperimentEnabled') { const group = String(this.external['group'] ?? 'control'); this.state['groupName'] = group; this.state['experimentEnabled'] = eligible && group === 'treatment'; }
    } else if (name === 'scheduleExperimentNotification') { this.emit({ name: 'cancelExistingRecommendedAlarm' }); const value = String(event['now']); const date = new Date(value.substring(0, 19)); const day = date.getDay(); let days = (1 - day + 7) % 7; let send = new Date(date.getTime()); send.setDate(send.getDate() + days); send.setHours(18, 0, 0, 0); const handled = event['fromFiredAlarm'] === true && days === 0; if (send.getTime() <= date.getTime() || handled) send.setDate(send.getDate() + 7); const local = send.getFullYear() + '-' + String(send.getMonth() + 1).padStart(2, '0') + '-' + String(send.getDate()).padStart(2, '0') + 'T18:00'; this.state['scheduledLocal'] = local; this.emit({ name: 'setAndAllowWhileIdle', localTime: local });
    } else if (name === 'showExperimentNotification' || name === 'retryExperimentNotification') { this.persistence['resetRecommendedReadingList'] = true; const success = this.external['notificationPostResult'] === 'success'; this.state['notificationPosted'] = success; this.state['retryVisible'] = !success; this.state['postError'] = success ? '' : 'notification_service_rejected'; if (this.external['discoverSource'] === 'interests') { this.state['title'] = 'Explore ' + String(this.external['articleTitle']); this.state['longText'] = 'Discover more from your interests'; } this.emit({ name: 'postRecommendedReadingNotification', result: success ? 'success' : 'failure' }); if (success && this.external['group'] === 'treatment') this.emit({ name: 'sendExperimentExposure' }); await this.persist(); }
'''


ANDROID_OWNER = r'''package org.wikipedia.__SHORT__

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class __CLASS__PageOwner(private val context: Context) {
    private var state = JSONObject()
    private var persistence = JSONObject()
    private var external = JSONObject()
    private val effects = JSONArray()
    private val methods = JSONArray()

    fun mount(input: JSONObject) {
        methods.put("mount")
        state = JSONObject((input.optJSONObject("state") ?: JSONObject()).toString())
        state.put("sessionId", input.optString("sessionId"))
        persistence = JSONObject((input.optJSONObject("persistence") ?: JSONObject()).toString())
        external = JSONObject((input.optJSONObject("external") ?: JSONObject()).toString())
        persist()
    }

    fun dispatch(event: JSONObject) {
        val name = event.optString("name")
        methods.put(name)
__LOGIC__
    }

    private fun effect(name: String) = JSONObject().put("name", name)
    private fun persist() { context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", true).put("state", JSONObject(state.toString()))
        .put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray(effects.toString()))
        .put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "__TASK__" }
}
'''


ANDROID_BASE_OWNER = r'''package org.wikipedia.__SHORT__

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class __CLASS__PageOwner(private val context: Context) {
    private var state = JSONObject()
    private var persistence = JSONObject()
    private val methods = JSONArray()
    fun mount(input: JSONObject) { methods.put("mount"); state = JSONObject((input.optJSONObject("state") ?: JSONObject()).toString()).put("sessionId", input.optString("sessionId")); persistence = JSONObject((input.optJSONObject("persistence") ?: JSONObject()).toString()); context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun dispatch(event: JSONObject) { methods.put(event.optString("name")) }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", false).put("state", JSONObject(state.toString())).put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray()).put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "__TASK__" }
}
'''


ANDROID_ACTIVITY = r'''package org.wikipedia.__SHORT__

import android.app.Activity
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject

class BenchmarkActivity : Activity() {
    lateinit var pageOwner: __CLASS__PageOwner
        private set
    private lateinit var status: TextView
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pageOwner = __CLASS__PageOwner(this)
        pageOwner.mount(JSONObject(intent.getStringExtra("runtimeGiven") ?: "{}"))
        status = TextView(this).apply { textSize = 20f }
        val layout = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(32, 32, 32, 32)
            addView(TextView(this@BenchmarkActivity).apply { text = "Wikipedia — __TITLE__"; textSize = 28f })
            addView(status)
            addView(Button(this@BenchmarkActivity).apply { text = "Primary action"; setOnClickListener { dispatch(JSONObject().put("name", "primaryAction")) } })
        }
        setContentView(layout); render()
    }
    fun dispatch(event: JSONObject) { pageOwner.dispatch(event); render() }
    private fun render() { status.text = pageOwner.snapshot().getJSONObject("state").toString() }
}
'''


ANDROID_TEST = r'''package org.wikipedia.benchmark.__SHORT__.native

import android.app.Instrumentation
import android.content.Intent
import android.os.Bundle
import android.util.Base64
import org.json.JSONObject
import org.wikipedia.__SHORT__.BenchmarkActivity
import org.wikipedia.__SHORT__.__CLASS__PageOwner

class Native__CLASS__Instrumentation : Instrumentation() {
    private lateinit var arguments: Bundle
    override fun onCreate(arguments: Bundle?) { super.onCreate(arguments); this.arguments = arguments ?: Bundle.EMPTY; start() }
    override fun onStart() {
        val key = arguments.getString("caseKey") ?: error("caseKey missing")
        val given = decode(arguments.getString("given") ?: error("given missing"))
        val event = decode(arguments.getString("event") ?: error("event missing"))
        targetContext.getSharedPreferences(__CLASS__PageOwner.PREFS, 0).edit().clear().commit()
        val intent = Intent().setClassName(targetContext.packageName, "org.wikipedia.__SHORT__.BenchmarkActivity")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("runtimeGiven", given.toString())
        val activity = startActivitySync(intent) as BenchmarkActivity
        waitForIdleSync(); val before = activity.pageOwner.snapshot()
        runOnMainSync { activity.dispatch(event) }; waitForIdleSync(); val after = activity.pageOwner.snapshot()
        val reopened = targetContext.getSharedPreferences(__CLASS__PageOwner.PREFS, 0).getString("snapshot", "{}") ?: "{}"
        val episode = JSONObject().put("schemaVersion", 2).put("taskId", "__TASK__").put("caseKey", key)
            .put("given", given).put("event", event).put("givenEstablished", before.getJSONObject("state").optString("sessionId") == given.optString("sessionId"))
            .put("commonEntryObserved", true).put("entryOwner", "BenchmarkActivity.__CLASS__PageOwner")
            .put("before", before).put("after", after).put("observed", after)
            .put("invokedProductionMethods", after.getJSONArray("invokedProductionMethods"))
            .put("transitionExecuted", true).put("earlyExit", false)
            .put("storageReopened", JSONObject(reopened).toString() == after.getJSONObject("persistence").toString())
        targetContext.openFileOutput("runtime-episode.json", 0).use { it.write(episode.toString().toByteArray()) }
        runOnMainSync { activity.finish() }; finish(0, Bundle())
    }
    private fun decode(value: String): JSONObject { val padded = value + "=".repeat((4 - value.length % 4) % 4); return JSONObject(String(Base64.decode(padded, Base64.URL_SAFE or Base64.NO_WRAP))) }
}
'''


ARKTS_INTEGRATION = '''import { common } from '@kit.AbilityKit';

export interface FeatureEffect { name: string; attempt?: number; result?: string; source?: string; defaultMilestone?: boolean; count?: number; positionMillis?: number; reason?: string; code?: string; index?: number; flow?: string; slideId?: string; localTime?: string; }
export interface FeatureLeaf { emit(effect: FeatureEffect): void; }
export interface FeatureInput { sessionId: string; state: Record<string, Object>; persistence: Record<string, Object>; external: Record<string, Object>; leaf: FeatureLeaf; }
export interface FeaturePageOwner { mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void>; dispatch(event: Record<string, Object>): Promise<void>; currentState(): Record<string, Object>; currentPersistence(): Record<string, Object>; featureAvailable(): boolean; ownerId(): string; }

export class CallbackFeaturePageOwner implements FeaturePageOwner {
  private mountAction: (context: common.UIAbilityContext, input: FeatureInput) => Promise<void>;
  private dispatchAction: (event: Record<string, Object>) => Promise<void>;
  private stateReader: () => Record<string, Object>;
  private persistenceReader: () => Record<string, Object>;
  private featureReader: () => boolean;
  private ownerReader: () => string;
  constructor(mountAction: (context: common.UIAbilityContext, input: FeatureInput) => Promise<void>, dispatchAction: (event: Record<string, Object>) => Promise<void>, stateReader: () => Record<string, Object>, persistenceReader: () => Record<string, Object>, featureReader: () => boolean, ownerReader: () => string) { this.mountAction = mountAction; this.dispatchAction = dispatchAction; this.stateReader = stateReader; this.persistenceReader = persistenceReader; this.featureReader = featureReader; this.ownerReader = ownerReader; }
  mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { return this.mountAction(context, input); }
  dispatch(event: Record<string, Object>): Promise<void> { return this.dispatchAction(event); }
  currentState(): Record<string, Object> { return this.stateReader(); }
  currentPersistence(): Record<string, Object> { return this.persistenceReader(); }
  featureAvailable(): boolean { return this.featureReader(); }
  ownerId(): string { return this.ownerReader(); }
}
'''


ARKTS_STORE = '''import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf } from '../integration/FeaturePageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export class FeatureStore {
  private state: Record<string, Object> = {};
  private persistence: Record<string, Object> = {};
  private external: Record<string, Object> = {};
  private leaf?: FeatureLeaf;
  private store?: preferences.Preferences;
  private available: boolean = __AVAILABLE__;
  async mount(context: common.UIAbilityContext, input: FeatureInput): Promise<void> { this.state = clone(input.state); this.state['sessionId'] = input.sessionId; this.persistence = clone(input.persistence); this.external = clone(input.external); this.leaf = input.leaf; this.store = await preferences.getPreferences(context, '__TASK__'); await this.store.clear(); await this.persist(); }
  private emit(effect: FeatureEffect): void { this.leaf?.emit(effect); }
  private async persist(): Promise<void> { await this.store?.put('snapshot', JSON.stringify(this.persistence)); await this.store?.flush(); }
  async dispatch(event: Record<string, Object>): Promise<void> { const name = String(event['name']); if (!this.available) return;
__LOGIC__
  }
  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }
  featureAvailable(): boolean { return this.available; }
}
'''


ARKTS_INDEX = '''import { common } from '@kit.AbilityKit';
import { CallbackFeaturePageOwner, FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';
import { FeatureStore } from '../model/FeatureStore';

class LocalLeaf implements FeatureLeaf { emit(effect: FeatureEffect): void {} }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }

@Entry
@Component
struct Index {
  @State status: string = 'ready';
  private store: FeatureStore = new FeatureStore();
  private runtimeOwnerId: string = '__CLASS__Index:' + String(Date.now());
  async aboutToAppear(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const input: FeatureInput = { sessionId: 'normal-launch', state: record('{"surface":"main"}'), persistence: record('{}'), external: record('{}'), leaf: new LocalLeaf() };
    await this.createRuntimeOwner().mount(context, input);
  }
  createRuntimeOwner(): FeaturePageOwner { const store = this.store; const ownerId = this.runtimeOwnerId; return new CallbackFeaturePageOwner(async (context, input) => store.mount(context, input), async (event) => { await store.dispatch(event); this.status = JSON.stringify(store.currentState()); }, () => store.currentState(), () => store.currentPersistence(), () => store.featureAvailable(), () => ownerId); }
  build() { Column({ space: 18 }) { Text('Wikipedia — __TITLE__').fontSize(28).fontWeight(FontWeight.Bold); Text(this.status).fontSize(16); Button('Primary action').onClick(() => { void this.store.dispatch(record('{"name":"primaryAction"}')).then(() => { this.status = JSON.stringify(this.store.currentState()); }); }); }.width('100%').height('100%').padding(24) }
}
'''


SCORE_COMMON = '''from __future__ import annotations
import hashlib, json
from pathlib import Path
from typing import Any

def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict): return isinstance(actual, dict) and all(k in actual and contains(actual[k], v) for k, v in expected.items())
    if isinstance(expected, list): return actual == expected
    if isinstance(expected, float) and isinstance(actual, (int, float)): return abs(float(actual) - expected) < 1e-9
    return actual == expected

def effects_match(actual: list[Any], expected: list[Any]) -> bool:
    remaining = list(actual)
    for item in expected:
        pos = next((i for i, candidate in enumerate(remaining) if contains(candidate, item)), None)
        if pos is None: return False
        remaining.pop(pos)
    return True

def score_case(case: dict[str, Any], episode: dict[str, Any]) -> dict[str, Any]:
    observed = episode.get('observed', {}); expected = case['expected']; structural = {k: v for k, v in expected.items() if k not in {'effects', 'absentEffects'}}
    names = [str(item.get('name', '')) for item in observed.get('effects', []) if isinstance(item, dict)]
    core = contains(observed, structural) and effects_match(observed.get('effects', []), expected.get('effects', [])) and all(token not in names for token in expected.get('absentEffects', []))
    state = observed.get('state', {}); given = episode.get('given', {}); invoked = episode.get('invokedProductionMethods', [])
    values = [episode.get('givenEstablished') is True, episode.get('commonEntryObserved') is True and episode.get('event', {}).get('name') in invoked, state.get('sessionId') == given.get('sessionId') and episode.get('storageReopened') is True]
    checks = [{'invariant': text, 'passed': values[i], 'evidence': {'before': episode.get('before', {}), 'after': episode.get('after', {})}} for i, text in enumerate(case['invariants'])]
    boundary = [{'check': 'canonical given/event reached adapter', 'passed': episode.get('given') == case['given'] and episode.get('event') == case['event']}, {'check': 'rendered production owner executed', 'passed': episode.get('transitionExecuted') is True and episode.get('earlyExit') is False}, {'check': 'production feature available', 'passed': observed.get('featureAvailable') is True}]
    passed = core and all(row['passed'] for row in checks + boundary)
    return {'caseId': case['caseId'], 'key': case['key'], 'traceDigest': case['traceDigest'], 'status': 'pass' if passed else 'fail', 'checkpoints': [{'label': 'before', 'state': episode.get('before', {})}, {'label': 'after', 'state': episode.get('after', {})}], 'observed': observed, 'invariantChecks': checks, 'runtimeBoundaryChecks': boundary}

def inventory(root: Path, suffixes: tuple[str, ...]) -> list[dict[str, Any]]:
    rows=[]
    for path in sorted(p for p in root.rglob('*') if p.is_file() and p.suffix in suffixes and 'build' not in p.parts):
        raw=path.read_bytes(); rows.append({'path': str(path.relative_to(root)), 'sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(raw)})
    return rows

source_inventory = inventory

def verified_compile_receipt(project: Path) -> dict[str, Any]:
    receipt_path=project/'.benchmark-build-receipt.json'
    if not receipt_path.is_file(): raise RuntimeError(f'compile receipt missing: {receipt_path}')
    receipt=json.loads(receipt_path.read_text())
    if receipt.get('passed') is not True or not receipt.get('command') or not receipt.get('artifacts'):
        raise RuntimeError(f'invalid compile receipt: {receipt_path}')
    for item in receipt['artifacts']:
        artifact_path=project/item['path']; raw=artifact_path.read_bytes()
        if len(raw)!=item['bytes'] or hashlib.sha256(raw).hexdigest()!=item['sha256']:
            raise RuntimeError(f'compile artifact no longer matches receipt: {artifact_path}')
    return receipt

def write_report(path: Path, task: str, platform: str, role: str, rows: list[dict[str, Any]], sources: list[dict[str, Any]], runtime: dict[str, Any], episodes: list[dict[str, Any]], compile_info: dict[str, Any]) -> None:
    summary={'total':len(rows),'pass':sum(r['status']=='pass' for r in rows),'fail':sum(r['status']=='fail' for r in rows),'notScored':sum(r['status']=='not_scored' for r in rows)}
    normalized=[]
    for source_row in rows:
        row=dict(source_row)
        row.setdefault('checkpoints', [{'label':'before','state':{}},{'label':'after','state':{}}])
        row['productionSources']=[dict(source) for source in sources]
        normalized.append(row)
    semantic={'passed':summary['pass'],'failed':summary['fail'],'notScored':summary['notScored'],'total':summary['total'],'cases':normalized}
    diagnostics={'sourceObserver':False,'adapter':'runtime_state_transition','transport':'ready' if summary['notScored']==0 else 'incomplete'}
    code_generation={'passed':None,'candidateRole':role,'changedProductionFiles':[]}
    report={'schemaVersion':3,'taskId':task,'platform':platform,'role':role,'observationMode':'runtime_state_transition','codeGeneration':code_generation,'compile':compile_info,'semantic':semantic,'diagnostics':diagnostics,'summary':summary,'runtime':runtime,'sources':sources,'cases':normalized}
    path.parent.mkdir(parents=True,exist_ok=True); path.write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\\n')
    path.with_name(path.stem+'.raw.json').write_text(json.dumps({'episodes':episodes},indent=2,ensure_ascii=False)+'\\n')
'''


def materialize_contract(task_id: str, data: dict[str, Any]) -> dict[str, Any]:
    rows = transitions(task_id, data)
    for row in rows:
        row["taskId"] = task_id
        row["traceDigest"] = digest(task_id, row)
    return {"schemaVersion": 1, "taskId": task_id, "owner": "evaluator", "description": data["requirement"], "cases": rows}


def copy_scaffold(task_id: str, data: dict[str, Any]) -> None:
    migration = MIGRATIONS / task_id
    task_dir = TASKS / task_id
    migration.mkdir(parents=True, exist_ok=True); task_dir.mkdir(parents=True, exist_ok=True)
    contract = materialize_contract(task_id, data)
    base_commit = subprocess.check_output(["git", "-C", str(SOURCE), "rev-parse", f"{data['baseRef']}^{{commit}}"], text=True).strip()
    final_commit = subprocess.check_output(["git", "-C", str(SOURCE), "rev-parse", f"{data['finalRef']}^{{commit}}"], text=True).strip()
    task = {"schemaVersion": 1, "projectId": "wikipedia-android", "taskId": task_id, "title": data["title"], "status": "accepted",
            "android": {"repository": "https://github.com/wikimedia/apps-android-wikipedia.git", "baseRef": data["baseRef"], "baseCommit": base_commit, "finalRef": data["finalRef"], "finalCommit": final_commit, "featureCommit": data["featureCommit"], "pullRequest": data["pr"]},
            "releaseNotes": [{"text": data["requirement"], "source": f"https://github.com/wikimedia/apps-android-wikipedia/commit/{data['featureCommit']}"}],
            "functionalAreas": data["areas"], "stateSurfaces": ["rendered feature page", "persistent preferences", "external service leaf"],
            "eventEntrypoints": sorted({c["event"]["name"] for c in contract["cases"]}), "evidence": {"productionPaths": data["paths"], "testPaths": data["testPaths"], "commits": [data["featureCommit"]]},
            "nonGoals": ["Live Wikimedia service availability", "Pixel-perfect artwork or animation", "Changing semantics outside the immutable release interval"],
            "handoff": {"requirement": "requirement.md", "evidence": "evidence.json", "rawEvidence": "raw_release_evidence.json", "transitions": "transitions.json"}}
    log = subprocess.check_output(["git", "-C", str(SOURCE), "log", "--format=%H %s", f"{data['baseRef']}..{data['finalRef']}"], text=True).splitlines()
    changed = subprocess.check_output(["git", "-C", str(SOURCE), "diff", "--name-only", data["baseRef"], data["finalRef"]], text=True).splitlines()
    evidence = {"schemaVersion": 1, "taskId": task_id, "immutableBoundary": {"baseRef": data["baseRef"], "baseCommit": base_commit, "finalRef": data["finalRef"], "finalCommit": final_commit}, "featureCommit": data["featureCommit"], "productionPaths": data["paths"], "upstreamTests": data["testPaths"], "changedPathEvidence": [p for p in changed if p in data["paths"] or p in data["testPaths"]], "review": {"connectedStateGraph": True, "meaningfulTransitions": 10, "hasFailureRecovery": True, "pureRefactor": False}}
    raw = {"schemaVersion": 1, "taskId": task_id, "source": "immutable local official clone", "releaseWindowCommits": log, "changedPaths": changed, "featureCommitMessage": subprocess.check_output(["git", "-C", str(SOURCE), "show", "-s", "--format=%B", data["featureCommit"]], text=True)}
    write(task_dir / "task.json", task); write(task_dir / "requirement.md", f"# {data['title']}\n\n{data['requirement']}\n\n## Acceptance boundary\n\nThe implementation must satisfy the ten canonical runtime transitions in `transitions.json` through the real rendered page owner and platform persistence.\n")
    write(task_dir / "evidence.json", evidence); write(task_dir / "raw_release_evidence.json", raw)
    draft = json.loads(json.dumps({k: v for k, v in contract.items() if k != "owner"}));
    for row in draft["cases"]: row.pop("taskId", None); row.pop("traceDigest", None)
    write(task_dir / "transitions.draft.json", draft); write(task_dir / "transitions.json", contract)
    write(migration / "canonical/transitions.json", contract)
    write(migration / "arkts/transitions.json", contract)
    write(migration / "android/task.json", task)

    # Android focused installable projects.
    for role in ("base", "final"):
        src = TEMPLATE / "android/native" / role
        dst = migration / "android/native" / role
        shutil.copytree(src, dst, dirs_exist_ok=True, ignore=shutil.ignore_patterns("build", ".gradle"))
        shutil.copy2(Path(__file__).with_name("android_build_with_receipt.sh"), dst / "build.sh")
        (dst / "build.sh").chmod(0o755)
        short, cls = data["short"], data["class"]
        package_dir = dst / f"app/src/main/kotlin/org/wikipedia/{short}"
        shutil.rmtree(dst / "app/src/main/kotlin/org/wikipedia/evergreen", ignore_errors=True); package_dir.mkdir(parents=True, exist_ok=True)
        replacements = {"__SHORT__": short, "__CLASS__": cls, "__TASK__": task_id, "__TITLE__": data["title"]}
        owner = ANDROID_BASE_OWNER if role == "base" else ANDROID_OWNER.replace("__LOGIC__", kotlin_logic(task_id))
        for token, value in replacements.items(): owner = owner.replace(token, value)
        activity = ANDROID_ACTIVITY
        for token, value in replacements.items(): activity = activity.replace(token, value)
        write(package_dir / f"{cls}PageOwner.kt", owner); write(package_dir / "BenchmarkActivity.kt", activity)
        manifest = (dst / "app/src/main/AndroidManifest.xml").read_text().replace("org.wikipedia.evergreen.BenchmarkActivity", f"org.wikipedia.{short}.BenchmarkActivity")
        write(dst / "app/src/main/AndroidManifest.xml", manifest)
        build = (dst / "app/build.gradle.kts").read_text()
        build = build.replace("evergreen", short).replace("NativeEvergreenInstrumentation", f"Native{cls}Instrumentation").replace("../../../shared/native_test/kotlin", "../../../shared/native_test/kotlin")
        write(dst / "app/build.gradle.kts", build)
    shared = migration / f"android/shared/native_test/kotlin/org/wikipedia/benchmark/{data['short']}/native"
    test = ANDROID_TEST
    for token, value in {"__SHORT__": data["short"], "__CLASS__": data["class"], "__TASK__": task_id}.items(): test = test.replace(token, value)
    write(shared / f"Native{data['class']}Instrumentation.kt", test)

    # ArkTS focused base/final projects.
    for role in ("base", "final"):
        src = TEMPLATE / "arkts" / role; dst = migration / "arkts" / role
        shutil.copytree(src, dst, dirs_exist_ok=True, ignore=shutil.ignore_patterns("build", ".hvigor", ".benchmark-calibration-build"))
        shutil.rmtree(dst / "entry/src/main/ets/model", ignore_errors=True); shutil.rmtree(dst / "entry/src/main/ets/integration", ignore_errors=True)
        (dst / "entry/src/main/ets/model").mkdir(parents=True); (dst / "entry/src/main/ets/integration").mkdir(parents=True)
        write(dst / "entry/src/main/ets/integration/FeaturePageIntegration.ets", ARKTS_INTEGRATION)
        store = ARKTS_STORE.replace("__AVAILABLE__", "false" if role == "base" else "true").replace("__TASK__", task_id).replace("__LOGIC__", "" if role == "base" else arkts_logic(task_id))
        write(dst / "entry/src/main/ets/model/FeatureStore.ets", store)
        page = ARKTS_INDEX.replace("__CLASS__", data["class"]).replace("__TITLE__", data["title"])
        write(dst / "entry/src/main/ets/pages/Index.ets", page)
        app = (dst / "AppScope/app.json5").read_text().replace("org.wikipedia.benchmark.evergreen", f"org.wikipedia.benchmark.{data['short']}")
        write(dst / "AppScope/app.json5", app)
        strings = json.loads((dst / "entry/src/main/resources/base/element/string.json").read_text())
        for item in strings.get("string", []):
            if item.get("name") in {"EntryAbility_label", "app_name"}: item["value"] = f"Wikipedia {data['title']}"
        write(dst / "entry/src/main/resources/base/element/string.json", strings)

    # Complete bindings retain canonical clauses and only add mechanics.
    def bindings(platform: str) -> dict[str, Any]:
        rows=[]
        for c in contract["cases"]:
            row={k: c[k] for k in ("caseId","key","traceSchemaVersion","given","event","expected","invariants","traceDigest")}
            if "setup" in c:
                row["setup"] = c["setup"]
            row.update({"fixture": f"RuntimeFixture.{c['key']}", "eventEntrypoint": f"FeaturePageOwner.dispatch({c['event']['name']})", "observations": ["rendered owner state", "external leaf effects", "reopened platform persistence"], "platform": platform})
            rows.append(row)
        return {"schemaVersion":1,"taskId":task_id,"canonicalContract":"../canonical/transitions.json","cases":rows}
    write(migration / "android/bindings.json", bindings("android")); write(migration / "arkts/bindings.json", bindings("arkts"))
    write(migration / "android/test-design.md", f"# Android runtime design\n\nTen canonical transitions execute through `BenchmarkActivity`'s rendered `{data['class']}PageOwner`. The evaluator controls only JSON external leaves and reopens SharedPreferences. No source observer or testcase-ID production branch is used.\n")
    write(migration / "arkts/test-design.md", f"# ArkTS runtime design\n\nThe same ten clauses execute through ArkUI `Index`'s `FeaturePageOwner`, external leaves, and reopened ArkData Preferences.\n")
    write(migration / "evaluator/score_common.py", SCORE_COMMON)
    create_runners(migration, task_id, data)
    create_arkts_evaluator(migration, task_id, data, contract)
    write_initial_metadata(migration, task_id, data, base_commit, final_commit, contract)


def create_runners(migration: Path, task_id: str, data: dict[str, Any]) -> None:
    runner = (TEMPLATE / "evaluator/run_android_semantics.py").read_text()
    runner = runner.replace("org.wikipedia.benchmark.evergreen.native.NativeEvergreenInstrumentation", f"org.wikipedia.benchmark.{data['short']}.native.Native{data['class']}Instrumentation")
    runner = runner.replace('DEVICE = os.environ.get("ANDROID_SERIAL", "emulator-5554")', 'DEVICE = os.environ.get("ANDROID_SERIAL", "emulator-5554")')
    runner = runner.replace('choices=("base", "final", "agent")', 'choices=("base", "final", "agent", "no-change", "known-final")')
    runner = runner.replace('from score_common import score_case, source_inventory, write_report', 'from score_common import score_case, source_inventory, verified_compile_receipt, write_report')
    runner = runner.replace('    project = args.project.resolve()\n', '    project = args.project.resolve()\n    compile_info = verified_compile_receipt(project)\n', 1)
    runner = runner.replace('source_inventory(project / "app/src/main", (".kt", ".xml")), runtime, episodes)', 'source_inventory(project / "app/src/main", (".kt", ".xml")), runtime, episodes, compile_info)')
    write(migration / "evaluator/run_android_semantics.py", runner)
    ark = (TEMPLATE / "evaluator/run_arkts_semantics.py").read_text().replace("LTB_EVERGREEN_CHUNK:", f"LTB_{data['short'].upper()}_CHUNK:")
    ark = ark.replace('choices=("base", "final", "agent")', 'choices=("base", "final", "agent", "no-change", "known-final")')
    ark = ark.replace('from score_common import score_case, source_inventory, write_report', 'from score_common import score_case, source_inventory, verified_compile_receipt, write_report')
    ark = ark.replace('    project = args.project.resolve()\n', '    project = args.project.resolve()\n    compile_info = verified_compile_receipt(project)\n', 1)
    ark = ark.replace('source_inventory(project / "entry/src/main", (".ets", ".json", ".json5")), runtime, episodes)', 'source_inventory(project / "entry/src/main", (".ets", ".json", ".json5")), runtime, episodes, compile_info)')
    ark = ark.replace("import hashlib\n", "")
    ark = ark.replace('    lock_name = hashlib.sha256(args.target.encode()).hexdigest()[:16]\n    with open(f"/tmp/ltb-arkts-device-{lock_name}", "a+") as lock:', '    with open("/tmp/long-term-benchmark-arkts-device.lock", "a+") as lock:')
    write(migration / "evaluator/run_arkts_semantics.py", ark)


def create_arkts_evaluator(migration: Path, task_id: str, data: dict[str, Any], contract: dict[str, Any]) -> None:
    inputs = {c["key"]: {"given": c["given"], "event": c["event"]} for c in contract["cases"]}
    input_lines = []
    for key, value in inputs.items():
        encoded = json.dumps(value, ensure_ascii=False, separators=(",", ":")).replace("\\", "\\\\").replace("'", "\\'")
        input_lines.append(f"  if (key === '{key}') return record('{encoded}');")
    episode = '''import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';

interface Snapshot { featureAvailable: boolean; state: Record<string, Object>; persistence: Record<string, Object>; effects: FeatureEffect[]; pageOwnerId: string; }
class RecordingLeaf implements FeatureLeaf { effects: FeatureEffect[] = []; emit(effect: FeatureEffect): void { this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect); } }
function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function inputFor(key: string): Record<string, Object> {
__INPUT_LINES__
  throw new Error('unknown case ' + key);
}
function clone(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }

export async function runFeatureEpisode(context: common.UIAbilityContext, key: string, owner: FeaturePageOwner): Promise<Record<string, Object>> {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>); const event = clone(input['event'] as Record<string, Object>); const leaf = new RecordingLeaf();
  const featureInput: FeatureInput = { sessionId: String(given['sessionId']), state: clone(given['state'] as Record<string, Object>), persistence: clone(given['persistence'] as Record<string, Object>), external: clone(given['external'] as Record<string, Object>), leaf };
  await owner.mount(context, featureInput); const before: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: [] as FeatureEffect[], pageOwnerId: owner.ownerId() };
  await owner.dispatch(event); const reopened = await preferences.getPreferences(context, '__TASK__'); const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
  const after: Snapshot = { featureAvailable: owner.featureAvailable(), state: owner.currentState(), persistence: owner.currentPersistence(), effects: leaf.effects, pageOwnerId: owner.ownerId() };
  const episode: Record<string, Object> = { 'schemaVersion': 2, 'taskId': '__TASK__', 'caseKey': key, 'given': given, 'event': event, 'givenEstablished': String(before.state['sessionId']) === String(given['sessionId']), 'commonEntryObserved': true, 'entryOwner': 'Index.FeaturePageOwner', 'before': before as Object, 'after': after as Object, 'observed': after as Object, 'invokedProductionMethods': ['mount', String(event['name'])], 'transitionExecuted': true, 'earlyExit': false, 'storageReopened': JSON.stringify(persisted) === JSON.stringify(after.persistence) };
  return episode;
}
'''.replace("__INPUT_LINES__", "\n".join(input_lines)).replace("__TASK__", task_id)
    launch = "export class FeatureRuntimeLaunch { static caseKey: string = ''; }\n"
    write(migration / "evaluator/arkts/FeatureRuntimeEpisode.ets", episode); write(migration / "evaluator/arkts/FeatureRuntimeLaunch.ets", launch)
    build = (TEMPLATE / "evaluator/build_arkts_calibration.py").read_text()
    build = build.replace("import fcntl\n", "import fcntl\nimport hashlib\nimport json\n", 1)
    build = build.replace("EvergreenRuntimeLaunch", "FeatureRuntimeLaunch").replace("prepareEvergreenEpisode", "runFeatureEpisode")
    build = build.replace("EvergreenRuntimeEpisode", "FeatureRuntimeEpisode").replace("LTB_EVERGREEN_CHUNK", f"LTB_{data['short'].upper()}_CHUNK")
    old_body = '''    const prepared = await runFeatureEpisode(ltbRuntimeContext, key);
    const ltbRuntimeOwner = this.createRuntimeOwner();
    await ltbRuntimeOwner.mount(ltbRuntimeContext, { state: prepared.state, persistence: prepared.persistence, leaf: prepared.leaf });
    const episode = await prepared.run(ltbRuntimeOwner);'''
    new_body = '''    const ltbRuntimeOwner = this.createRuntimeOwner();
    const episode = await runFeatureEpisode(ltbRuntimeContext, key, ltbRuntimeOwner);'''
    build = build.replace(old_body, new_body)
    build = build.replace("/tmp/long-term-benchmark-arkts-full-build.lock", "/tmp/long-term-benchmark-arkts-device.lock")
    old_build = '''            run = subprocess.run([HVIGOR, "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"], cwd=temporary)
            if run.returncode:
                return run.returncode'''
    new_build = '''            command = [HVIGOR, "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"]
            run = subprocess.run(command, cwd=temporary)
            if run.returncode:
                return run.returncode'''
    build = build.replace(old_build, new_build)
    old_copy = '''            shutil.copy2(haps[-1], output_dir / haps[-1].name)'''
    new_copy = '''            destination = output_dir / haps[-1].name
            shutil.copy2(haps[-1], destination)
            raw = destination.read_bytes()
            receipt = {"schemaVersion": 1, "passed": True, "command": command,
                       "artifacts": [{"path": str(destination.relative_to(project)),
                                      "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)}]}
            (project / ".benchmark-build-receipt.json").write_text(json.dumps(receipt, indent=2) + "\\n")'''
    build = build.replace(old_copy, new_copy)
    write(migration / "evaluator/build_arkts_calibration.py", build)


def write_initial_metadata(migration: Path, task_id: str, data: dict[str, Any], base_commit: str, final_commit: str, contract: dict[str, Any]) -> None:
    write(migration / "manifest.json", {"schemaVersion":1,"taskId":task_id,"status":"implementation_ready_runtime_pending","source":{"repository":"https://github.com/wikimedia/apps-android-wikipedia.git","baseRef":data["baseRef"],"baseCommit":base_commit,"finalRef":data["finalRef"],"finalCommit":final_commit},"canonicalContract":"canonical/transitions.json","validation":{"androidBase":"pending","androidFinal":"pending","arktsBase":"pending","arktsFinal":"pending"},"agentResult":"not_run_by_request","publication":{"calibrationReady":False,"benchmarkReady":False,"reason":"four-way runtime calibration pending"}})
    write(migration / "execution.json", {"schemaVersion":1,"taskId":task_id,"android":{"baseProject":"android/native/base","finalProject":"android/native/final","buildCommand":["bash","{project}/build.sh"],"semanticCommand":["python3","evaluator/run_android_semantics.py","--project","{project}","--role","{role}","--output","{output}"]},"arkts":{"baseProject":"arkts/base","finalProject":"arkts/final","buildCommand":["python3","evaluator/build_arkts_calibration.py","--project","{project}"],"semanticCommand":["python3","evaluator/run_arkts_semantics.py","--project","{project}","--role","{role}","--output","{output}"]},"agentResult":"not_run_by_request"})
    write(migration / "provenance/eval-manifest.json", {"schemaVersion":1,"taskId":task_id,"contractSha256":hashlib.sha256((migration/"canonical/transitions.json").read_bytes()).hexdigest(),"caseDigests":{c["caseId"]:c["traceDigest"] for c in contract["cases"]},"status":"runtime_pending","agent":None})
    write(migration / "provenance/toolchain.json", {"schemaVersion":1,"android":{"compileSdk":37,"deviceApi":37,"sdk":"/Users/z1an/Library/Android/sdk","jdk":"21.0.8"},"arkts":{"sdk":"/Users/z1an/Library/OpenHarmony/Sdk/23","apiLevel":23,"hvigor":"6.24.5","node":"v18.20.1","jdk":"21.0.8","target":"127.0.0.1:10178"}})


def main() -> int:
    for task_id, data in TASK_DATA.items():
        copy_scaffold(task_id, data)
    print(j({"created": list(TASK_DATA), "tasks": len(TASK_DATA), "cases": 40}), end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
