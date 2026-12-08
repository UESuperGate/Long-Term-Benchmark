#!/usr/bin/env python3
"""Author the canonical transition draft for Wikipedia 11_semantic_search_dive (r/50612 -> r/50616).

Expected values are derived from the upstream r/50616 sources:
- search/semantic/SemanticSearchAbTest.kt
- search/semantic/SemanticSearchResultsViewModel.kt & SemanticSearchResultsDialog.kt & SemanticSearchResultsScreen.kt
- search/semantic/SemanticSearchInfoDialog.kt
- search/semantic/SemanticSearchFeedbackDialog.kt & SemanticSearchFeedbackViewModel.kt & SemanticSearchArticleFeedbackViewModel.kt
- search/SearchActivity.kt, SearchFragment.kt, SearchResultsFragment.kt, SearchResultsViewModel.kt, RecentSearchesFragment.kt
- page/PageActivity.kt, page/PageFragment.kt, bridge/JavaScriptActionHandler.kt, util/StringUtil.kt
- settings/SettingsPreferenceLoader.kt, SettingsFragment.kt, Prefs.kt, RemoteConfig.kt
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "11_semantic_search_dive"
INSTALL = "a1b2c3d4"

TREATMENT = {"name": "semantic-search-phase-2", "group": "treatment"}
CONTROL = {"name": "semantic-search-phase-2", "group": "control"}

EVIDENCE = {
    "androidProductionFinal": [
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchAbTest.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchEntryCard.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchInfoDialog.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchResultsDialog.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchResultsScreen.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchResultsViewModel.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchFeedbackDialog.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchFeedbackViewModel.kt",
        "app/src/main/java/org/wikipedia/search/semantic/SemanticSearchArticleFeedbackViewModel.kt",
        "app/src/main/java/org/wikipedia/search/SearchActivity.kt",
        "app/src/main/java/org/wikipedia/search/SearchFragment.kt",
        "app/src/main/java/org/wikipedia/search/SearchResultsFragment.kt",
        "app/src/main/java/org/wikipedia/search/SearchResultsViewModel.kt",
        "app/src/main/java/org/wikipedia/search/RecentSearchesFragment.kt",
        "app/src/main/java/org/wikipedia/search/SearchResult.kt",
        "app/src/main/java/org/wikipedia/page/PageActivity.kt",
        "app/src/main/java/org/wikipedia/page/PageFragment.kt",
        "app/src/main/java/org/wikipedia/bridge/JavaScriptActionHandler.kt",
        "app/src/main/java/org/wikipedia/util/StringUtil.kt",
        "app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt",
        "app/src/main/java/org/wikipedia/settings/SettingsFragment.kt",
        "app/src/main/java/org/wikipedia/settings/Prefs.kt",
        "app/src/main/java/org/wikipedia/settings/RemoteConfig.kt",
    ],
    "upstreamCommits": ["47ff621434", "5dee62f9c3", "527444100a", "a1dab98d99"],
}


def given(
    lang="en",
    langs=None,
    enabled=True,
    supported_langs=None,
    prefs=None,
    server=None,
    open_search=True,
    invoke_source="search",
):
    rc_langs = ["en", "ar", "fr", "ja"] if supported_langs is None else supported_langs
    rc = {}
    if enabled is not None:
        rc["semanticSearchEnabledv2"] = enabled
    if rc_langs is not None:
        rc["semanticSearchLanguagesv2"] = rc_langs
    g = {
        "language": lang,
        "languages": langs if langs is not None else [lang],
        "appInstallId": INSTALL,
        "remoteConfig": {"androidv1": rc},
        "prefs": dict(prefs or {}),
        "server": dict(server or {}),
        "openSearch": open_search,
    }
    if open_search:
        g["invokeSource"] = invoke_source
    return g


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "searchSequence", "steps": list(steps)}


def inter(
    action,
    source="search",
    subtype=None,
    element=None,
    exp=TREATMENT,
    wiki=None,
    funnel="search-1",
    page_data=None,
    ctx=None,
):
    return {
        "name": "interaction",
        "instrument": "apps-search",
        "action": action,
        "actionSource": source,
        "actionSubtype": subtype,
        "elementId": element,
        "wiki": wiki,
        "experiment": exp,
        "funnel": funnel,
        "pageData": page_data,
        "actionContext": ctx,
    }


def exposure(group="treatment"):
    return {
        "name": "experimentExposure",
        "experiment": "semantic-search-phase-2",
        "group": group,
        "subjectId": INSTALL,
    }


def req(api, language="en", **fields):
    return {"name": "request", "api": api, "language": language, **fields}


def lexical_reqs(query, language="en"):
    return [
        req("prefixSearch", language=language, query=query),
        req("fullTextSearch", language=language, query=query, semanticSearchType=None),
    ]


def lexical_cycle(
    query,
    language="en",
    exp=TREATMENT,
    pre_id="",
    ful_id="",
    sem_id="",
    is_recent=False,
    send_exposure=True,
    group="treatment",
):
    effects = [
        inter(
            "init",
            subtype="recent_search" if is_recent else None,
            element="search_result" if is_recent else None,
            exp=exp,
            wiki=f"{language}wiki",
            ctx={"query": query, "query_trunc": len(query) > 256},
        )
    ]
    if send_exposure and exp is not None:
        effects.append(exposure(group))
    effects.extend(lexical_reqs(query, language=language))
    std_ctx = {"search_id_pre": pre_id, "search_id_ful": ful_id}
    effects.append(inter("show_search_result", exp=exp, wiki=f"{language}wiki", ctx=std_ctx))
    if exp is not None:
        lex_ctx = dict(std_ctx)
        if exp == TREATMENT:
            lex_ctx["search_id_sem"] = sem_id
        effects.append(
            inter(
                "impression",
                subtype="lexical_result",
                element="search_result",
                exp=exp,
                wiki=f"{language}wiki",
                ctx=lex_ctx,
            )
        )
    return effects


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {
        "traceSchemaVersion": 2,
        "caseId": f"sd_{n:03d}_{key}",
        "key": key,
        "functionalArea": area,
        "given": g,
        "event": event,
        "expected": expected,
        "invariants": list(invariants) or [f"{key} is observed through the production search owner"],
        "polarity": {"base": "semantic_fail", "final": "positive"},
        "evidence": EVIDENCE,
    }


TREATMENT_PREFS = {"ab_test_semantic-search-phase-2": 1}
TREATMENT_RETURNING = {"ab_test_semantic-search-phase-2": 1, "semanticSearchFirstUse": False}
CONTROL_PREFS = {"ab_test_semantic-search-phase-2": 0}

CASES = [
    # ---- 1. Cohort, remote config, language gating, and settings
    case(
        1,
        "treatment_eligible_sets_experiment_and_impression",
        "gating_and_settings",
        given(prefs=TREATMENT_PREFS, open_search=False),
        ev("openSearch", invokeSource="feed_bar"),
        {
            "activity": "SearchActivity",
            "search": {"semanticEnabled": True, "entryCard": None},
        },
        effects=[
            {"name": "startActivity", "activity": "SearchActivity"},
            inter("impression", subtype="feed_bar", exp=TREATMENT, wiki=None, funnel="search-1"),
        ],
        invariants=[
            "opening search in an eligible language binds the semantic-search-phase-2 experiment to apps-search",
            "search screen impression uses action=impression and actionSubtype=invokeSource",
        ],
    ),
    case(
        2,
        "control_group_eligible_hides_card_and_logs_control",
        "gating_and_settings",
        given(prefs=CONTROL_PREFS),
        seq(ev("typeQuery", query="quantum"), ev("clockAdvance", ms=200)),
        {
            "search": {"semanticEnabled": False, "entryCard": None},
            "prefs": {"ab_test_exposure_sent_semantic-search-phase-2": 1},
        },
        effects=lexical_cycle("quantum", exp=CONTROL, group="control"),
        invariants=[
            "control cohort hides the semantic entry card while still emitting experiment exposure and lexical_result impression",
        ],
    ),
    case(
        3,
        "ineligible_language_disables_semantic_and_skips_experiment",
        "gating_and_settings",
        given(lang="de", prefs=TREATMENT_PREFS, open_search=False),
        seq(ev("openSearch", invokeSource="search"), ev("typeQuery", query="Einstein"), ev("clockAdvance", ms=200)),
        {
            "activity": "SearchActivity",
            "search": {"languageCode": "de", "semanticEnabled": False, "entryCard": None},
        },
        effects=[
            {"name": "startActivity", "activity": "SearchActivity"},
            *lexical_reqs("Einstein", language="de"),
            inter("show_search_result", exp=None, wiki="dewiki", ctx={"search_id_pre": "", "search_id_ful": ""}),
        ],
        absent=["experimentExposure"],
        invariants=[
            "an unsupported language skips setting the experiment, skips exposure, and emits only show_search_result",
        ],
    ),
    case(
        4,
        "exposure_capped_at_three_while_entry_card_remains_active",
        "gating_and_settings",
        given(prefs={"ab_test_semantic-search-phase-2": 1, "ab_test_exposure_sent_semantic-search-phase-2": 3}),
        seq(ev("typeQuery", query="gravity"), ev("clockAdvance", ms=200)),
        {
            "search": {
                "semanticEnabled": True,
                "entryCard": {"searchTerm": "gravity", "isFirstUse": True, "betaLabel": "semantic_search_beta_label"},
            },
            "prefs": {"ab_test_exposure_sent_semantic-search-phase-2": 3},
        },
        effects=lexical_cycle("gravity", send_exposure=False),
        absent=["experimentExposure"],
        invariants=[
            "once exposure count reaches 3, subsequent searches do not emit experimentExposure",
        ],
    ),
    case(
        5,
        "settings_visibility_and_toggle_emits_enable_disable",
        "gating_and_settings",
        given(prefs=TREATMENT_PREFS, open_search=False),
        seq(
            ev("openSettings"),
            ev("togglePreference", key="semanticSearchEnabled", value=False),
            ev("togglePreference", key="semanticSearchEnabled", value=True),
        ),
        {
            "settings": {"semanticSearch": {"visible": True, "enabled": True}},
            "prefs": {"semanticSearchEnabled": True},
        },
        effects=[
            inter("disable", source="settings", subtype="semantic_search", exp=TREATMENT, wiki=None, funnel=None),
            inter("enable", source="settings", subtype="semantic_search", exp=TREATMENT, wiki=None, funnel=None),
        ],
        invariants=[
            "treatment users with active remote config see the semantic search preference in Settings",
            "toggling it logs disable/enable interactions on apps-search with actionSource=settings",
        ],
    ),
    # ---- 2. Entry card, info dialog, recent search, and lexical error handling
    case(
        6,
        "entry_card_first_use_suppresses_no_results_when_lexical_empty",
        "entry_card_and_lexical",
        given(prefs=TREATMENT_PREFS, server={"lexicalPages": {}}),
        seq(ev("typeQuery", query="unknown topic"), ev("clockAdvance", ms=200)),
        {
            "search": {
                "query": "unknown topic",
                "semanticEnabled": True,
                "noResultsVisible": False,
                "entryCard": {"searchTerm": "unknown topic", "isFirstUse": True},
            }
        },
        effects=lexical_cycle("unknown topic"),
        invariants=[
            "when semantic search is enabled, empty lexical results hide the NoResults placeholder and show the entry card",
        ],
    ),
    case(
        7,
        "close_entry_card_disables_pref_shows_snackbar_and_opens_settings",
        "entry_card_and_lexical",
        given(prefs=TREATMENT_PREFS, server={"lexicalPages": {}}),
        seq(ev("typeQuery", query="moon"), ev("clockAdvance", ms=200), ev("tapSemanticSearchClose"), ev("tapSnackbarAction")),
        {
            "activity": "SettingsActivity",
            "search": {"semanticEnabled": False, "entryCard": None, "noResultsVisible": True},
            "prefs": {"semanticSearchEnabled": False},
        },
        effects=lexical_cycle("moon")
        + [
            inter("click", element="close_semantic_button", wiki="enwiki"),
            {"name": "snackbar", "message": "semantic_search_snackbar_message", "actionLabel": "semantic_search_snackbar_action_label"},
            {"name": "startActivity", "activity": "SettingsActivity"},
        ],
        invariants=[
            "closing the entry card persists semanticSearchEnabled=false, reveals no-results if empty, and shows a snackbar",
            "tapping the snackbar action launches SettingsActivity",
        ],
    ),
    case(
        8,
        "info_dialog_impression_learn_more_and_dismiss",
        "entry_card_and_lexical",
        given(lang="fr", prefs=TREATMENT_PREFS),
        seq(
            ev("typeQuery", query="lune"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchInfo"),
            ev("tapInfoLearnMore"),
        ),
        {"activity": "SearchActivity", "dialog": None},
        effects=lexical_cycle("lune", language="fr")
        + [
            inter("click", element="info_button", wiki="frwiki"),
            inter("impression", subtype="feature_info", element="feature_info", wiki="frwiki"),
            inter("click", subtype="feature_info", element="learn_more_button", wiki="frwiki"),
            {"name": "externalBrowser", "uri": "https://www.mediawiki.org/wiki/Readers/Information_Retrieval/Phase_2"},
        ],
        invariants=[
            "opening SemanticSearchInfoDialog logs feature_info impression",
            "tapping Learn more logs learn_more_button click, opens the Phase 2 documentation URL, and dismisses the dialog",
        ],
    ),
    case(
        9,
        "recent_search_init_logs_subtype_and_truncation_without_click_event",
        "entry_card_and_lexical",
        given(prefs=TREATMENT_PREFS),
        seq(ev("tapRecentSearch", query="a" * 260), ev("clockAdvance", ms=200)),
        {"search": {"query": "a" * 260, "semanticEnabled": True}},
        effects=lexical_cycle("a" * 260, is_recent=True),
        invariants=[
            "tapping a recent search no longer emits a separate recent_search click event",
            "search init carries actionSubtype=recent_search, elementId=search_result, and query_trunc=true for >256 chars",
        ],
    ),
    case(
        10,
        "lexical_error_hides_entry_card",
        "entry_card_and_lexical",
        given(prefs=TREATMENT_PREFS, server={"failPrefixSearch": True}),
        seq(ev("typeQuery", query="apollo"), ev("clockAdvance", ms=200)),
        {"search": {"query": "apollo", "lexicalError": True, "entryCard": None}},
        effects=[
            inter("init", wiki="enwiki", ctx={"query": "apollo", "query_trunc": False}),
            exposure("treatment"),
            req("prefixSearch", query="apollo"),
        ],
        invariants=[
            "when the lexical search fails with an error, the semantic entry card is hidden",
        ],
    ),
    # ---- 3. Semantic results fetching, attribution, localization, empty/error states
    case(
        11,
        "open_semantic_results_first_use_fetches_results_and_attribution",
        "semantic_results",
        given(
            prefs=TREATMENT_PREFS,
            server={
                "semanticResults": {
                    "how did the moon form": [
                        {
                            "title": "Moon",
                            "sectionTitle": "Formation",
                            "index": 1,
                            "snippet": 'The <span class="searchmatch">oblique impact</span> blasted material.',
                            "thumbUrl": "https://img/moon.jpg",
                        }
                    ]
                },
                "attributions": {
                    "Moon": {"totalUnique": 412, "referenceCount": 58, "lastUpdated": "2026-10-05T12:00:00Z"}
                },
                "semanticSearchId": "sem-id-1",
            },
        ),
        seq(ev("typeQuery", query="how did the moon form"), ev("clockAdvance", ms=200), ev("tapSemanticSearchEntryCard")),
        {
            "prefs": {"semanticSearchFirstUse": False},
            "search": {"isFirstUse": False, "searchIdSemantic": "sem-id-1"},
            "dialog": {
                "type": "semanticResults",
                "languageCode": "en",
                "layoutDirection": "ltr",
                "quotationMark": "«",
                "showLastUpdatedTime": False,
                "status": "success",
                "searchIdSemantic": "sem-id-1",
                "results": [
                    {
                        "title": "Moon",
                        "sectionTitle": "Formation",
                        "editCounts": 412,
                        "referenceCounts": 58,
                        "lastUpdated": "2026-10-05T12:00:00Z",
                    }
                ],
                "feedback": {"isVisible": False, "isPositive": None},
            },
        },
        effects=lexical_cycle("how did the moon form")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            inter("click", element="try_now_button", wiki="enwiki"),
            req("fullTextSearch", query="how did the moon form", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-id-1"}),
            req("attribution", title="Moon"),
        ],
        invariants=[
            "first-use entry card tap flips semanticSearchFirstUse to false and emits both enter_semantic_search and try_now_button",
            "semantic results query cirrusSemanticSearch=hl, capture x-search-id, and enrich cards via attribution",
        ],
    ),
    case(
        12,
        "arabic_rtl_uses_arabic_quote_and_last_updated_without_try_now",
        "semantic_results",
        given(
            lang="ar",
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {
                    "القمر": [
                        {
                            "title": "القمر",
                            "sectionTitle": "نشوء القمر",
                            "index": 1,
                            "snippet": "اقترحت عدة نظريات",
                        }
                    ]
                },
                "attributions": {
                    "القمر": {"totalUnique": 120, "referenceCount": 14, "lastUpdated": "2026-10-05T12:00:00Z"}
                },
                "semanticSearchId": "sem-ar-1",
            },
        ),
        seq(ev("typeQuery", query="القمر"), ev("clockAdvance", ms=200), ev("tapSemanticSearchEntryCard")),
        {
            "dialog": {
                "type": "semanticResults",
                "languageCode": "ar",
                "layoutDirection": "rtl",
                "quotationMark": "❞",
                "showLastUpdatedTime": True,
                "status": "success",
                "results": [
                    {
                        "title": "القمر",
                        "sectionTitle": "نشوء القمر",
                        "editCounts": 120,
                        "referenceCounts": 14,
                        "lastUpdated": "2026-10-05T12:00:00Z",
                    }
                ],
            }
        },
        effects=lexical_cycle("القمر", language="ar")
        + [
            inter("click", element="enter_semantic_search", wiki="arwiki"),
            req("fullTextSearch", language="ar", query="القمر", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="arwiki", ctx={"search_id_sem": "sem-ar-1"}),
            req("attribution", language="ar", title="القمر"),
        ],
        invariants=[
            "returning users do not emit try_now_button",
            "Arabic uses RTL layout, quotation mark ❞, and displays lastUpdated instead of reference count",
        ],
    ),
    case(
        13,
        "semantic_results_empty_logs_empty_impression_and_no_feedback",
        "semantic_results",
        given(lang="ja", prefs=TREATMENT_RETURNING, server={"semanticResults": {}}),
        seq(
            ev("typeQuery", query="存在しない質問"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3500),
        ),
        {
            "dialog": {
                "type": "semanticResults",
                "languageCode": "ja",
                "quotationMark": "『",
                "status": "empty",
                "results": [],
                "feedback": {"isVisible": False, "isPositive": None},
            }
        },
        effects=lexical_cycle("存在しない質問", language="ja")
        + [
            inter("click", element="enter_semantic_search", wiki="jawiki"),
            req("fullTextSearch", language="ja", query="存在しない質問", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result_empty", element="search_result", wiki="jawiki", ctx=None),
        ],
        invariants=[
            "empty semantic results emit actionSubtype=semantic_result_empty with null actionContext",
            "feedback prompt is never scheduled when semantic results are empty, and Japanese uses 『",
        ],
    ),
    case(
        14,
        "semantic_search_error_and_retry_recovers",
        "semantic_results",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "failSemanticCalls": [1],
                "semanticResults": {
                    "Mars": [{"title": "Mars", "sectionTitle": "Geology", "index": 1, "snippet": "Iron oxide"}]
                },
                "semanticSearchId": "sem-retry-1",
            },
        ),
        seq(
            ev("typeQuery", query="Mars"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("retrySemanticSearch"),
        ),
        {
            "dialog": {
                "type": "semanticResults",
                "status": "success",
                "searchIdSemantic": "sem-retry-1",
                "results": [{"title": "Mars", "sectionTitle": "Geology"}],
            }
        },
        effects=lexical_cycle("Mars")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Mars", semanticSearchType="hl"),
            req("fullTextSearch", query="Mars", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-retry-1"}),
            req("attribution", title="Mars"),
        ],
        invariants=[
            "a failed semantic search enters error state and retry re-queries and recovers to success",
        ],
    ),
    case(
        15,
        "attribution_failure_keeps_semantic_results_without_crashing",
        "semantic_results",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "failAttributionTitles": ["Venus"],
                "semanticResults": {
                    "Venus": [{"title": "Venus", "sectionTitle": "Atmosphere", "index": 1, "snippet": "Dense CO2"}]
                },
                "semanticSearchId": "sem-attr-fail",
            },
        ),
        seq(ev("typeQuery", query="Venus"), ev("clockAdvance", ms=200), ev("tapSemanticSearchEntryCard")),
        {
            "dialog": {
                "type": "semanticResults",
                "status": "success",
                "results": [{"title": "Venus", "sectionTitle": "Atmosphere", "editCounts": None, "referenceCounts": None}],
            }
        },
        effects=lexical_cycle("Venus")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Venus", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-attr-fail"}),
            req("attribution", title="Venus"),
        ],
        invariants=[
            "attribution lookup failures leave metadata null while preserving the semantic result cards",
        ],
    ),
    # ---- 4. Navigation, highlight extraction, and semantic search ID propagation
    case(
        16,
        "click_semantic_result_opens_page_with_extracted_highlight",
        "navigation_and_highlight",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {
                    "Moon": [
                        {
                            "title": "Moon",
                            "sectionTitle": "Formation",
                            "index": 1,
                            "snippet": 'Theory: <span class="searchmatch">giant &amp; oblique impact</span> formed the Moon.',
                        }
                    ]
                },
                "pages": {"Moon": {"revision": 900}},
                "semanticSearchId": "sem-nav-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("tapSemanticResult", index=0),
        ),
        {
            "activity": "PageActivity",
            "dialog": None,
            "page": {
                "title": "Moon",
                "lastJsCommand": 'pcs.c1.Highlight.jumpToHighlightOrSection("giant & oblique impact", null, { scroll: true })',
            },
        },
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-nav-1"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="semantic_result",
                element="search_result",
                wiki="enwiki",
                ctx={"position": 1, "search_id_sem": "sem-nav-1", "type": "SEMANTIC"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
        ],
        invariants=[
            "tapping a semantic result extracts and HTML-decodes the searchmatch span and invokes jumpToHighlightOrSection on the loaded page",
        ],
    ),
    case(
        17,
        "lexical_click_in_treatment_carries_semantic_search_id_after_semantic_load",
        "navigation_and_highlight",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "lexicalPages": {"Moon": [{"title": "Moon", "index": 1, "snippet": "Earth satellite"}]},
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": "Giant impact"}]},
                "pages": {"Moon": {"revision": 900}},
                "prefixSearchId": "pre-1",
                "fullTextSearchId": "ful-1",
                "semanticSearchId": "sem-42",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("closeSemanticResults"),
            ev("tapLexicalResult", index=0),
        ),
        {"activity": "PageActivity", "search": {"searchIdSemantic": "sem-42"}},
        effects=lexical_cycle("Moon", pre_id="pre-1", ful_id="ful-1")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-42"}),
            req("attribution", title="Moon"),
            inter("click", subtype="semantic_result", element="close_result_button", wiki="enwiki"),
            inter("error", subtype="cardview_result", element="feedback_prompt", wiki="enwiki", ctx={"error_type": "left_article"}),
            inter(
                "search_result_click",
                wiki="enwiki",
                page_data={"page_title": "Moon", "wiki_db": "enwiki"},
                ctx={"search_id_pre": "pre-1", "search_id_ful": "ful-1", "position": 1, "type": "PREFIX"},
            ),
            inter(
                "click",
                subtype="lexical_result",
                element="search_result",
                wiki="enwiki",
                ctx={"search_id_pre": "pre-1", "search_id_ful": "ful-1", "search_id_sem": "sem-42", "position": 1, "type": "PREFIX"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
        ],
        invariants=[
            "once semantic results load for a query, closing the sheet and clicking a lexical result attaches search_id_sem to the lexical_result click",
        ],
    ),
    case(
        18,
        "changing_query_clears_semantic_search_id",
        "navigation_and_highlight",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "lexicalPages": {
                    "Moon": [{"title": "Moon", "index": 1}],
                    "Sun": [{"title": "Sun", "index": 1}],
                },
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": "Moon"}]},
                "pages": {"Sun": {"revision": 100}},
                "prefixSearchId": "pre-2",
                "fullTextSearchId": "ful-2",
                "semanticSearchId": "sem-old",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("closeSemanticResults"),
            ev("typeQuery", query="Sun"),
            ev("clockAdvance", ms=200),
            ev("tapLexicalResult", index=0),
        ),
        {"activity": "PageActivity", "search": {"query": "Sun", "searchIdSemantic": ""}},
        effects=lexical_cycle("Moon", pre_id="pre-2", ful_id="ful-2")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-old"}),
            req("attribution", title="Moon"),
            inter("click", subtype="semantic_result", element="close_result_button", wiki="enwiki"),
            inter("error", subtype="cardview_result", element="feedback_prompt", wiki="enwiki", ctx={"error_type": "left_article"}),
        ]
        + lexical_cycle("Sun", pre_id="pre-2", ful_id="ful-2", sem_id="", send_exposure=False)
        + [
            inter(
                "search_result_click",
                wiki="enwiki",
                page_data={"page_title": "Sun", "wiki_db": "enwiki"},
                ctx={"search_id_pre": "pre-2", "search_id_ful": "ful-2", "position": 1, "type": "PREFIX"},
            ),
            inter(
                "click",
                subtype="lexical_result",
                element="search_result",
                wiki="enwiki",
                ctx={"search_id_pre": "pre-2", "search_id_ful": "ful-2", "search_id_sem": "", "position": 1, "type": "PREFIX"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Sun"),
        ],
        invariants=[
            "updating the search term clears lastXSearchIdSemantic so stale semantic IDs do not leak into new queries",
        ],
    ),
    case(
        19,
        "scroll_to_section_clears_highlight_on_same_page",
        "navigation_and_highlight",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {
                    "Moon": [
                        {
                            "title": "Moon",
                            "sectionTitle": "Formation",
                            "index": 1,
                            "snippet": '<span class="searchmatch">oblique impact</span>',
                        }
                    ]
                },
                "pages": {"Moon": {"revision": 900}},
                "semanticSearchId": "sem-hl",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("tapSemanticResult", index=0),
            ev("openPage", title="Moon", fragment="Orbit"),
        ),
        {
            "activity": "PageActivity",
            "page": {
                "title": "Moon",
                "fragment": "Orbit",
                "executedJsCommands": [
                    'pcs.c1.Highlight.jumpToHighlightOrSection("oblique impact", null, { scroll: true })',
                    "pcs.c1.Highlight.clearHighlight()",
                    'pcs.c1.Scroll.prepareToScrollTo("Orbit", false)',
                ],
            },
        },
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-hl"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="semantic_result",
                element="search_result",
                wiki="enwiki",
                ctx={"position": 1, "search_id_sem": "sem-hl", "type": "SEMANTIC"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
        ],
        invariants=[
            "navigating to a section anchor on an already-loaded highlighted page clears the previous highlight before scrolling",
        ],
    ),
    # ---- 5. Feedback prompt lifecycle & suppressions
    case(
        20,
        "cardview_feedback_appears_after_3s_and_submits_without_reshowing",
        "feedback_lifecycle",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": "Moon snippet"}]},
                "semanticSearchId": "sem-fb-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3000),
            ev("rateSemanticFeedback", isPositive=True),
            ev("submitSemanticFeedback", text="Helpful passage"),
            ev("closeSemanticResults"),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3000),
        ),
        {
            "dialog": {
                "type": "semanticResults",
                "status": "success",
                "feedback": {"isVisible": False, "isPositive": None},
            }
        },
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-fb-1"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="cardview_result",
                element="feedback_submit",
                wiki="enwiki",
                ctx={"score": "1", "text": "Helpful passage", "search_id_sem": "sem-fb-1", "type": "SEMANTIC"},
            ),
            {"name": "snackbar", "message": "semantic_search_results_feedback_submitted_message", "actionLabel": None},
            inter("click", subtype="semantic_result", element="close_result_button", wiki="enwiki"),
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-fb-1"}),
            req("attribution", title="Moon"),
        ],
        invariants=[
            "cardview feedback appears after 3s on non-empty results and submits score + text with snackbar confirmation",
            "once feedback has been shown in a SearchResultsFragment session, reopening semantic results does not prompt again",
        ],
    ),
    case(
        21,
        "cardview_feedback_suppressed_when_screen_covered_at_3s",
        "feedback_lifecycle",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": "Moon snippet"}]},
                "semanticSearchId": "sem-cov-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("backgroundApp"),
            ev("clockAdvance", ms=3000),
        ),
        {
            "dialog": {
                "type": "semanticResults",
                "feedback": {"isVisible": False},
            }
        },
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-cov-1"}),
            req("attribution", title="Moon"),
            inter("error", subtype="cardview_result", element="feedback_prompt", wiki="enwiki", ctx={"error_type": "screen_covered"}),
        ],
        invariants=[
            "if the host activity is not resumed when the 3s cardview feedback timer fires, feedback is suppressed as screen_covered",
        ],
    ),
    case(
        22,
        "defer_feedback_to_article_shows_after_5s_and_submits_with_funnel",
        "feedback_lifecycle",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": '<span class="searchmatch">crater</span>'}]},
                "pages": {"Moon": {"revision": 900}},
                "semanticSearchId": "sem-art-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3000),
            ev("tapSemanticResult", index=0),
            ev("clockAdvance", ms=5000),
            ev("rateFeedbackDialog", isPositive=False),
            ev("submitFeedbackDialog", text="Needs more context"),
        ),
        {"activity": "PageActivity", "dialog": None},
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-art-1"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="semantic_result",
                element="search_result",
                wiki="enwiki",
                ctx={"position": 1, "search_id_sem": "sem-art-1", "type": "SEMANTIC"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
            inter(
                "click",
                subtype="article_result",
                element="feedback_submit",
                wiki="enwiki",
                ctx={"score": "0", "text": "Needs more context", "search_id_sem": "sem-art-1", "type": "SEMANTIC"},
            ),
            {"name": "snackbar", "message": "semantic_search_results_feedback_submitted_message", "actionLabel": None},
        ],
        invariants=[
            "tapping a semantic result while cardview feedback is visible defers it to PageActivity's 5s article timer",
            "article feedback continues the search funnel and submits actionSubtype=article_result",
        ],
    ),
    case(
        23,
        "article_feedback_suppressed_by_started_activity_when_side_panel_open",
        "feedback_lifecycle",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": '<span class="searchmatch">crater</span>'}]},
                "pages": {"Moon": {"revision": 900}},
                "semanticSearchId": "sem-side-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3000),
            ev("tapSemanticResult", index=0),
            ev("openSidePanel"),
            ev("clockAdvance", ms=5000),
        ),
        {"activity": "PageActivity", "dialog": None},
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-side-1"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="semantic_result",
                element="search_result",
                wiki="enwiki",
                ctx={"position": 1, "search_id_sem": "sem-side-1", "type": "SEMANTIC"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
            inter("error", subtype="article_result", element="feedback_prompt", wiki="enwiki", ctx={"error_type": "started_activity"}),
        ],
        invariants=[
            "when the article side panel or text selection CAB is open at 5s, article feedback is suppressed as started_activity",
        ],
    ),
    case(
        24,
        "article_feedback_suppressed_by_left_article_when_closing_before_5s",
        "feedback_lifecycle",
        given(
            prefs=TREATMENT_RETURNING,
            server={
                "semanticResults": {"Moon": [{"title": "Moon", "index": 1, "snippet": '<span class="searchmatch">crater</span>'}]},
                "pages": {"Moon": {"revision": 900}},
                "semanticSearchId": "sem-left-1",
            },
        ),
        seq(
            ev("typeQuery", query="Moon"),
            ev("clockAdvance", ms=200),
            ev("tapSemanticSearchEntryCard"),
            ev("clockAdvance", ms=3000),
            ev("tapSemanticResult", index=0),
            ev("clockAdvance", ms=2000),
            ev("pressBack"),
        ),
        {"activity": "SearchActivity", "dialog": {"type": "semanticResults"}},
        effects=lexical_cycle("Moon")
        + [
            inter("click", element="enter_semantic_search", wiki="enwiki"),
            req("fullTextSearch", query="Moon", semanticSearchType="hl"),
            inter("impression", subtype="semantic_result", element="search_result", wiki="enwiki", ctx={"search_id_sem": "sem-left-1"}),
            req("attribution", title="Moon"),
            inter(
                "click",
                subtype="semantic_result",
                element="search_result",
                wiki="enwiki",
                ctx={"position": 1, "search_id_sem": "sem-left-1", "type": "SEMANTIC"},
            ),
            {"name": "startActivity", "activity": "PageActivity"},
            req("page", title="Moon"),
            {"name": "finishActivity", "activity": "PageActivity"},
            inter("error", subtype="article_result", element="feedback_prompt", wiki="enwiki", ctx={"error_type": "left_article"}),
        ],
        invariants=[
            "closing PageActivity before the 5s timer fires suppresses article feedback with error_type=left_article",
        ],
    ),
]


def main() -> int:
    draft = {
        "schemaVersion": 1,
        "taskId": TASK,
        "owner": "evaluator",
        "description": "Wikipedia semantic search phase 2 (dive), r/50612 -> r/50616",
        "cases": CASES,
    }
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
