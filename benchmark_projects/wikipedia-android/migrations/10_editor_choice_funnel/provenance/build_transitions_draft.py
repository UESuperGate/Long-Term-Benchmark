#!/usr/bin/env python3
"""Author the canonical transition draft for Wikipedia 10_editor_choice_funnel (r/50600 -> r/50610).

Expected values are derived by hand from the upstream r/50610 sources: edit/EditorChoiceDialog.kt (dialog modes,
instrument interactions), page/PageActivity.kt (onPageRequestEditSection, openVisualEditorInExternalBrowser, handleIntent
for veaction links and wikipedia:// return links), edit/EditSectionViewModel.kt (retryUntilNewRevision, editCount),
edit/EditSectionActivity.kt (EditAttemptStep funnel), edit/EditHandler.kt (lead-section menu dismissal),
page/PageFragment.kt (editCount from page metadata, dismissEditHandlerMenu), analytics/eventplatform/EditAttemptStepEvent.kt,
settings/SettingsPreferenceLoader.kt, settings/Prefs.kt, settings/RemoteConfig.kt and AndroidManifest.xml.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TASK = "10_editor_choice_funnel"
INSTALL = "a1b2c3d4"

PAGES = {
    "Lovelace": {"revision": 500, "isArticle": True, "descriptionEditable": True,
                 "sections": [{"id": 0, "anchor": ""}, {"id": 1, "anchor": "Early_life"}, {"id": 2, "anchor": "Legacy"}],
                 "wikitext": "Ada Lovelace was a mathematician.", "summaryRevisions": [500, 500, 512]},
    "Babbage": {"revision": 300, "isArticle": True, "descriptionEditable": False,
                "sections": [{"id": 0, "anchor": ""}, {"id": 1, "anchor": "Engines"}],
                "wikitext": "Charles Babbage designed engines.", "summaryRevisions": [300]},
}


def given(ve=True, prefs=None, logged=True, edit_count=41, open_page="Lovelace", pages=None, **server):
    android = {} if ve is None else {"visualEditorEnabled": ve}
    g = {"language": "en", "appInstallId": INSTALL,
         "account": {"loggedIn": logged, "temporary": False, "userId": 77 if logged else 0},
         "remoteConfig": {"androidv1": android}, "prefs": dict(prefs or {}),
         "server": {"pages": pages or PAGES, "userEditCount": edit_count, **server}}
    if open_page:
        g["openPage"] = open_page
    return g


def ev(name, **fields):
    return {"name": name, **fields}


def seq(*steps):
    return {"name": "editingSequence", "steps": list(steps)}


def inter(instrument, action, source=None, element=None, ctx=None):
    return {"name": "interaction", "instrument": instrument, "action": action, "actionSource": source,
            "elementId": element, "actionContext": ctx}


IMPRESSION = inter("apps-editing", "impression", "edit_choice_select")
APP_OPEN = inter("apps-open", "app_open", "external_link")


def submit(choice, is_default):
    return inter("apps-editing", "click", "edit_choice_select", "edit_choice_submit", {"edit_choice": choice, "is_default": is_default})


def eas(action, title="Lovelace", count=41, rev=None, logged=True):
    return {"name": "event", "stream": "eventlogging_EditAttemptStep",
            "body": {"wiki": "enwiki", "event": {
                "action": action, "app_install_id": INSTALL, "editor_interface": "wikitext", "integration": "app-android",
                "platform": "phone", "user_editcount": count, "user_id": 77 if logged else 0, "is_anon": not logged,
                "user_is_temp": False, "version": 1, "page_title": title, "page_ns": 0, "revision_id": rev}}}


def req(api, title="Lovelace", **fields):
    return {"name": "request", "api": api, "title": title, **fields}


def start_editor(section, title="Lovelace"):
    return {"name": "startActivity", "activity": "EditSectionActivity",
            "extras": {"org.wikipedia.edit_section.sectionid": section, "org.wikipedia.edit_section.title": title,
                       "org.wikipedia.edit_section.invokesource": "PAGE_ACTIVITY"}}


def browser(title, section):
    return {"name": "externalBrowser",
            "uri": f"https://en.wikipedia.org/w/index.php?title={title}&veaction=edit&section={section}&returntoapp=1&appinstallid={INSTALL}"}


def snack(message="edit_saved_successfully"):
    return {"name": "snackbar", "message": message}


def finish(activity, code, data=None):
    row = {"name": "finishActivity", "activity": activity, "resultCode": code}
    if data is not None:
        row["data"] = data
    return row


def choice_dialog(selected="visual", dont=False):
    return {"type": "editorChoice", "title": "editor_select_dialog_title", "confirmButton": "editor_select_dialog_continue",
            "selected": selected, "dontShowAgain": dont, "showsDontShowAgain": True}


def settings_dialog(selected="visual"):
    return {"type": "editorChoice", "title": "editor_select_title_settings_screen",
            "confirmButton": "editor_select_save_btn_settings_screen", "selected": selected, "dontShowAgain": False,
            "showsDontShowAgain": False}


def editor(section, step, title="Lovelace"):
    return {"title": title, "sectionId": section, "step": step}


EVIDENCE = {
    "androidProductionFinal": [
        "app/src/main/java/org/wikipedia/edit/EditorChoiceDialog.kt",
        "app/src/main/java/org/wikipedia/page/PageActivity.kt",
        "app/src/main/java/org/wikipedia/page/PageFragment.kt",
        "app/src/main/java/org/wikipedia/page/PageFragmentLoadState.kt",
        "app/src/main/java/org/wikipedia/edit/EditHandler.kt",
        "app/src/main/java/org/wikipedia/edit/EditSectionActivity.kt",
        "app/src/main/java/org/wikipedia/edit/EditSectionViewModel.kt",
        "app/src/main/java/org/wikipedia/analytics/eventplatform/EditAttemptStepEvent.kt",
        "app/src/main/java/org/wikipedia/settings/SettingsPreferenceLoader.kt",
        "app/src/main/java/org/wikipedia/settings/SettingsFragment.kt",
        "app/src/main/java/org/wikipedia/settings/Prefs.kt",
        "app/src/main/java/org/wikipedia/settings/RemoteConfig.kt",
        "app/src/main/java/org/wikipedia/main/MainActivity.kt",
        "app/src/main/AndroidManifest.xml",
    ],
    "upstreamCommits": ["d099fe42de", "8d70752a51", "44fdca1336", "33998f0ffd", "be95370cb7", "b943a492e2"],
}


def case(n, key, area, g, event, state, effects=(), absent=(), invariants=()):
    expected = {"state": state, "effects": list(effects)}
    if absent:
        expected["absentEffects"] = list(absent)
    return {"traceSchemaVersion": 2, "caseId": f"ec_{n:03d}_{key}", "key": key, "functionalArea": area,
            "given": g, "event": event, "expected": expected,
            "invariants": list(invariants) or [f"{key} is observed through the production editing owner after the real events"],
            "polarity": {"base": "semantic_fail", "final": "positive"}, "evidence": EVIDENCE}


SOURCE_NO_DIALOG = {"editorModeChoice": 1, "editorModeChoiceShowDialog": False}
OPEN_SOURCE_1 = [ev("tapEditPencil", sectionId=1)]
SOURCE_OPENED = [start_editor(1), req("sectionText", section=1), eas("init")]
SAVE_STEPS = [ev("typeWikitext", text="Ada Lovelace was an English mathematician."), ev("editorNext"), ev("editorNext"), ev("editorNext")]
NEW_TEXT = "Ada Lovelace was an English mathematician."
SAVE_EFFECTS = [eas("saveIntent"), {"name": "request", "api": "edit", "title": "Lovelace", "section": "1", "baseRevId": 500, "text": NEW_TEXT},
                eas("saveAttempt")]

CASES = [
    # ---- editor choice when editing from the page
    case(1, "first_edit_asks_how_to_edit", "editor_choice", given(), ev("tapEditPencil", sectionId=1),
         {"activity": "PageActivity", "dialog": choice_dialog(), "editor": None},
         effects=[IMPRESSION],
         invariants=["with visual editing enabled remotely and no saved default, editing a section first asks how to edit"]),
    case(2, "visual_choice_opens_browser_and_keeps_asking", "editor_choice", given(),
         seq(ev("tapEditPencil", sectionId=1), ev("confirmEditorChoice")),
         {"activity": "PageActivity", "dialog": None, "editor": None,
          "prefs": {"editorModeChoice": 0, "editorModeChoiceShowDialog": True}},
         effects=[IMPRESSION, submit("visual", False), browser("Lovelace", 1)],
         invariants=["confirming visual editing opens the section in the browser's VisualEditor", "without 'don't show again' the dialog keeps being shown"]),
    case(3, "source_choice_as_default_opens_source_editor", "editor_choice", given(),
         seq(ev("tapEditPencil", sectionId=2), ev("selectEditor", editor="source"), ev("toggleDontShowAgain"), ev("confirmEditorChoice")),
         {"activity": "EditSectionActivity", "dialog": None, "editor": editor(2, "editing"),
          "prefs": {"editorModeChoice": 1, "editorModeChoiceShowDialog": False}},
         effects=[IMPRESSION, submit("source", True), start_editor(2), req("sectionText", section=2), eas("init")],
         invariants=["choosing source editing with 'don't show again' saves it as the default and opens the source editor"]),
    case(4, "saved_visual_default_skips_dialog", "editor_choice",
         given(prefs={"editorModeChoice": 0, "editorModeChoiceShowDialog": False}), ev("tapEditPencil", sectionId=1),
         {"activity": "PageActivity", "dialog": None},
         effects=[browser("Lovelace", 1)],
         invariants=["a saved visual default opens the browser directly"]),
    case(5, "disabled_remote_flag_ignores_visual_default", "editor_choice",
         given(ve=False, prefs={"editorModeChoice": 0, "editorModeChoiceShowDialog": True}), ev("tapEditPencil", sectionId=1),
         {"activity": "EditSectionActivity", "dialog": None, "editor": editor(1, "editing")},
         effects=SOURCE_OPENED,
         invariants=["without the remote flag the source editor always opens and no dialog is shown"]),
    case(6, "cancelled_choice_launches_nothing", "editor_choice", given(),
         seq(ev("tapEditPencil", sectionId=1), ev("selectEditor", editor="source"), ev("cancelEditorChoice")),
         {"activity": "PageActivity", "dialog": None, "editor": None,
          "prefs": {"editorModeChoice": None, "editorModeChoiceShowDialog": None}},
         effects=[IMPRESSION, inter("apps-editing", "click", "edit_choice_select", "edit_choice_cancel")],
         invariants=["cancelling the dialog keeps the preferences and opens no editor"]),
    case(7, "dialog_preselects_saved_choice", "editor_choice", given(prefs={"editorModeChoice": 1}),
         seq(ev("tapEditPencil", sectionId=1), ev("confirmEditorChoice")),
         {"activity": "EditSectionActivity", "editor": editor(1, "editing"),
          "prefs": {"editorModeChoice": 1, "editorModeChoiceShowDialog": True}},
         effects=[IMPRESSION, submit("source", False)] + SOURCE_OPENED,
         invariants=["the dialog starts on the saved choice", "confirming without 'don't show again' keeps asking next time"]),
    case(8, "remote_flag_missing_counts_as_disabled", "editor_choice", given(ve=None), ev("tapEditPencil", sectionId=1),
         {"activity": "EditSectionActivity", "dialog": None, "editor": editor(1, "editing")},
         effects=SOURCE_OPENED,
         invariants=["a remote config without visualEditorEnabled behaves like a disabled flag"]),
    case(9, "edit_article_action_opens_whole_article_in_browser", "editor_choice",
         given(prefs={"editorModeChoice": 0, "editorModeChoiceShowDialog": False}), ev("tapEditArticle"),
         {"activity": "PageActivity", "dialog": None},
         effects=[browser("Lovelace", -1)],
         invariants=["editing the whole article passes section -1 to VisualEditor"]),
    # ---- lead section menu
    case(10, "dismissed_lead_menu_logs_abort_with_page_edit_count", "edit_menu", given(),
         seq(ev("tapEditPencil", sectionId=0), ev("dismissEditMenu")),
         {"popup": None, "dialog": None, "activity": "PageActivity"},
         effects=[eas("abort")],
         invariants=["closing the lead-section edit menu without choosing logs an abort", "its edit count comes from the page metadata"]),
    case(11, "lead_menu_edit_goes_through_editor_choice", "edit_menu", given(),
         seq(ev("tapEditPencil", sectionId=0), ev("chooseEditMenuItem", item="editLeadSection")),
         {"popup": None, "dialog": choice_dialog(), "activity": "PageActivity"},
         effects=[IMPRESSION],
         invariants=["choosing a menu item is not an abort", "editing the lead section asks how to edit like any section"]),
    case(12, "anonymous_abort_uses_zero_edit_count", "edit_menu", given(logged=False, edit_count=None),
         seq(ev("tapEditPencil", sectionId=0), ev("dismissEditMenu")),
         {"popup": None},
         effects=[eas("abort", count=0, logged=False)],
         invariants=["without user info in the page metadata the edit count is 0"]),
    # ---- settings
    case(13, "settings_show_editing_preference_with_choice", "settings", given(prefs={"editorModeChoice": 1}), ev("openSettings"),
         {"settings": {"editorModeChoice": {"visible": True, "summary": "editor_select_dialog_source_title"}}},
         effects=[],
         invariants=["with the remote flag the settings show the editing preference summarised by the current choice"]),
    case(14, "settings_hide_editing_preference_without_flag", "settings", given(ve=False),
         seq(ev("openSettings"), ev("tapPreference", key="editorModeChoice")),
         {"settings": {"editorModeChoice": {"visible": False}}, "dialog": None},
         effects=[],
         invariants=["without the remote flag the editing preference is hidden"]),
    case(15, "settings_dialog_saves_choice_only", "settings", given(prefs={"editorModeChoiceShowDialog": False}),
         seq(ev("openSettings"), ev("tapPreference", key="editorModeChoice"), ev("selectEditor", editor="source"), ev("confirmEditorChoice")),
         {"settings": {"editorModeChoice": {"visible": True, "summary": "editor_select_dialog_source_title"}}, "dialog": None,
          "prefs": {"editorModeChoice": 1, "editorModeChoiceShowDialog": False}},
         effects=[inter("apps-editing", "click", "settings", "editing_method"), inter("apps-editing", "click", "settings", "source_editing")],
         invariants=["saving in settings updates the choice and the summary but not whether the dialog is shown"]),
    case(16, "settings_dialog_has_no_dont_show_again", "settings", given(),
         seq(ev("openSettings"), ev("tapPreference", key="editorModeChoice"), ev("toggleDontShowAgain")),
         {"dialog": settings_dialog()},
         effects=[inter("apps-editing", "click", "settings", "editing_method")],
         invariants=["the settings dialog has its own title and save button and no 'don't show again' option"]),
    case(17, "settings_dialog_cancel_keeps_choice", "settings", given(),
         seq(ev("openSettings"), ev("tapPreference", key="editorModeChoice"), ev("selectEditor", editor="source"), ev("cancelEditorChoice")),
         {"settings": {"editorModeChoice": {"visible": True, "summary": "editor_select_dialog_ve_title"}}, "dialog": None,
          "prefs": {"editorModeChoice": None}},
         effects=[inter("apps-editing", "click", "settings", "editing_method"), inter("apps-editing", "click", "settings", "cancel_editing_button")],
         invariants=["cancelling the settings dialog changes nothing"]),
    case(18, "settings_choice_applies_to_next_edit", "settings", given(prefs={"editorModeChoice": 0, "editorModeChoiceShowDialog": False}),
         seq(ev("openSettings"), ev("tapPreference", key="editorModeChoice"), ev("selectEditor", editor="source"), ev("confirmEditorChoice"),
             ev("tapEditPencil", sectionId=1)),
         {"activity": "EditSectionActivity", "editor": editor(1, "editing")},
         effects=[inter("apps-editing", "click", "settings", "editing_method"), inter("apps-editing", "click", "settings", "source_editing")] + SOURCE_OPENED,
         invariants=["the default chosen in settings is used by the next edit"]),
    # ---- links back into the app
    case(19, "visual_editor_link_bounces_to_browser", "links", given(),
         ev("openLink", uri="https://en.wikipedia.org/wiki/Babbage?veaction=edit&section=1"),
         {"page": {"title": "Lovelace", "tabCount": 1}},
         effects=[browser("Babbage", 1)],
         invariants=["a VisualEditor edit link is reopened in the browser instead of loading the article"]),
    case(20, "return_link_without_revision_confirms_save", "links", given(),
         ev("openLink", uri="wikipedia://en.wikipedia.org/wiki/Lovelace?saved=true"),
         {"page": {"title": "Lovelace", "tabCount": 2}},
         effects=[APP_OPEN, req("page"), snack()],
         invariants=["a wikipedia:// return link reporting a saved edit confirms it", "the linked article opens in a new tab"]),
    case(21, "return_link_polls_until_new_revision", "links", given(),
         seq(ev("openLink", uri="wikipedia://en.wikipedia.org/wiki/Lovelace?saved=true&revision=512"),
             ev("clockAdvance", ms=1999), ev("clockAdvance", ms=1), ev("clockAdvance", ms=2000), ev("clockAdvance", ms=2000)),
         {"page": {"title": "Lovelace", "tabCount": 2, "isLoading": False}},
         effects=[APP_OPEN, req("page"), req("summary"), req("summary"), req("summary"), req("page"), snack()],
         invariants=["the page summary is polled every 2 s until it reports the saved revision", "then the page is refreshed and the save confirmed"]),
    case(22, "return_link_polling_gives_up_after_ten_tries", "links", given(),
         seq(ev("openLink", uri="wikipedia://en.wikipedia.org/wiki/Babbage?saved=true&revision=999"), ev("clockAdvance", ms=30000)),
         {"page": {"title": "Babbage", "tabCount": 2}},
         effects=[APP_OPEN, req("page", "Babbage")] + [req("summary")] * 10 + [req("page", "Babbage"), snack()],
         invariants=["polling stops after 10 summaries", "the currently shown page is the one polled before the new tab opens"]),
    case(23, "return_link_poll_failure_stays_silent", "links", given(failSummaryCalls=[2]),
         seq(ev("openLink", uri="wikipedia://en.wikipedia.org/wiki/Lovelace?saved=true&revision=512"), ev("clockAdvance", ms=20000)),
         {"page": {"title": "Lovelace", "tabCount": 2}},
         effects=[APP_OPEN, req("page"), req("summary"), req("summary")],
         absent=["snackbar"],
         invariants=["a failed summary request ends the wait without refreshing or confirming"]),
    case(24, "return_link_with_no_page_confirms_immediately", "links", given(open_page=None),
         seq(ev("openLink", uri="wikipedia://en.wikipedia.org/wiki/Lovelace?saved=true&revision=512"), ev("clockAdvance", ms=4000)),
         {"page": {"title": "Lovelace", "tabCount": 1}},
         effects=[APP_OPEN, req("page"), snack()],
         invariants=["with no article on screen there is nothing to poll, so the save is confirmed at once"]),
    # ---- EditAttemptStep funnel in the source editor
    case(25, "source_save_funnel_reports_edit_counts", "funnel", given(prefs=SOURCE_NO_DIALOG, editResponses=[{"result": "Success", "newRevId": 512}]),
         seq(*OPEN_SOURCE_1, *SAVE_STEPS, ev("clockAdvance", ms=6000), ev("clockAdvance", ms=2000)),
         {"activity": "PageActivity", "editor": None, "page": {"title": "Lovelace", "tabCount": 1}},
         effects=SOURCE_OPENED + SAVE_EFFECTS + [req("summary"), req("summary"), req("summary"), eas("saveSuccess", count=42, rev=512),
                  finish("EditSectionActivity", 1, {"org.wikipedia.edit_section.sectionid": 1, "org.wikipedia.edit_section.revid": 512}),
                  snack(), req("page")],
         invariants=["every funnel event carries the user's edit count", "the success event counts the new edit"]),
    case(26, "init_waits_for_section_text", "funnel", given(ve=False, deferred=["sectionText"]),
         seq(*OPEN_SOURCE_1, ev("pressBack")),
         {"activity": "PageActivity", "editor": None},
         effects=[start_editor(1), req("sectionText", section=1), finish("EditSectionActivity", 0)],
         absent=["event"],
         invariants=["init is only logged once the section text has loaded or failed"]),
    case(27, "section_load_failure_logs_init_then_abort", "funnel",
         given(ve=False, open_page="Babbage", pages={**PAGES, "Babbage": {**PAGES["Babbage"], "failSectionText": True}}),
         ev("tapEditPencil", sectionId=1),
         {"activity": "EditSectionActivity", "editor": editor(1, "error", "Babbage")},
         effects=[start_editor(1, "Babbage"), req("sectionText", "Babbage", section=1), eas("init", "Babbage", count=0), eas("abort", "Babbage", count=0)],
         invariants=["a failed load is reported as init followed by abort", "without a response the edit count stays 0"]),
    case(28, "abandoning_changes_logs_abort", "funnel", given(ve=False),
         seq(*OPEN_SOURCE_1, ev("typeWikitext", text="changed"), ev("pressBack"), ev("dialogPositive")),
         {"activity": "PageActivity", "editor": None, "dialog": None},
         effects=SOURCE_OPENED + [eas("abort"), finish("EditSectionActivity", 0)],
         invariants=["confirming the exit with unsaved changes logs abort"]),
    case(29, "keep_editing_after_exit_prompt", "funnel", given(ve=False),
         seq(*OPEN_SOURCE_1, ev("typeWikitext", text="changed"), ev("pressBack"), ev("dialogNegative")),
         {"activity": "EditSectionActivity", "editor": editor(1, "editing"), "dialog": None},
         effects=SOURCE_OPENED,
         invariants=["staying in the editor logs nothing"]),
    case(30, "save_failure_reports_edit_count", "funnel",
         given(ve=False, editResponses=[{"result": "Failure", "code": "abusefilter-disallowed", "info": "Blocked"}]),
         seq(*OPEN_SOURCE_1, *SAVE_STEPS),
         {"activity": "EditSectionActivity", "dialog": {"type": "alert", "title": "abusefilter-disallowed", "message": "Blocked"}},
         effects=SOURCE_OPENED + SAVE_EFFECTS + [eas("saveFailure")],
         invariants=["a rejected edit logs saveFailure with the edit count"]),
    case(31, "revision_wait_failure_still_completes_save", "funnel",
         given(prefs=SOURCE_NO_DIALOG, failSummaryCalls=[1], editResponses=[{"result": "Success", "newRevId": 512}]),
         seq(*OPEN_SOURCE_1, *SAVE_STEPS, ev("clockAdvance", ms=2000), ev("clockAdvance", ms=2000)),
         {"activity": "PageActivity", "editor": None},
         effects=SOURCE_OPENED + SAVE_EFFECTS + [req("summary"), eas("saveSuccess", count=42, rev=512),
                  finish("EditSectionActivity", 1, {"org.wikipedia.edit_section.sectionid": 1, "org.wikipedia.edit_section.revid": 512}),
                  snack(), req("page")],
         invariants=["if waiting for the new revision fails the save still completes with the saved revision"]),
    case(32, "veaction_link_without_section_defaults_to_zero", "links", given(),
         ev("openLink", uri="https://en.wikipedia.org/wiki/Babbage?veaction=edit"),
         {"page": {"title": "Lovelace", "tabCount": 1}},
         effects=[browser("Babbage", 0)],
         absent=["interaction"],
         invariants=["a VisualEditor link without an explicit section parameter defaults section to 0 and skips app_open"]),
    case(33, "visual_editor_url_encodes_title_with_spaces_and_parens", "editor_choice",
         given(prefs={"editorModeChoice": 0, "editorModeChoiceShowDialog": False}, open_page="Ada_(writer)",
               pages={**PAGES, "Ada_(writer)": {"revision": 100, "isArticle": True, "descriptionEditable": False,
                                                 "sections": [{"id": 0, "anchor": ""}, {"id": 1, "anchor": "Life"}],
                                                 "wikitext": "Ada was a writer."}}),
         ev("tapEditPencil", sectionId=1),
         {"activity": "PageActivity", "dialog": None},
         effects=[browser("Ada_%28writer%29", 1)],
         invariants=["the VisualEditor browser URL encodes special characters in the article title"]),
    case(34, "whole_article_source_save_omits_section_and_increments_edit_count", "funnel",
         given(prefs=SOURCE_NO_DIALOG, editResponses=[{"result": "Success", "newRevId": 512}]),
         seq(ev("tapEditArticle"), *SAVE_STEPS, ev("clockAdvance", ms=6000), ev("clockAdvance", ms=2000)),
         {"activity": "PageActivity", "editor": None, "page": {"title": "Lovelace", "tabCount": 1}},
         effects=[start_editor(-1), req("sectionText", section=None), eas("init"), eas("saveIntent"),
                  {"name": "request", "api": "edit", "title": "Lovelace", "section": None, "baseRevId": 500, "text": NEW_TEXT},
                  eas("saveAttempt"), req("summary"), req("summary"), req("summary"), eas("saveSuccess", count=42, rev=512),
                  finish("EditSectionActivity", 1, {"org.wikipedia.edit_section.sectionid": -1, "org.wikipedia.edit_section.revid": 512}),
                  snack(), req("page")],
         invariants=["editing the whole article passes section -1 to the editor, omits section on API requests, and increments edit count"]),
    case(35, "network_error_on_save_logs_save_failure_with_edit_count", "funnel",
         given(ve=False, editResponses=[{"result": "NetworkError"}]),
         seq(*OPEN_SOURCE_1, *SAVE_STEPS),
         {"activity": "EditSectionActivity", "dialog": {"type": "alert"}},
         effects=SOURCE_OPENED + SAVE_EFFECTS + [eas("saveFailure")],
         invariants=["a network failure while submitting an edit logs saveFailure with the user edit count and shows an alert"]),
]


UI_ACTIONS = {
    "tapEditArticle": {"type": "click", "targetId": "page_edit_article_btn"},
    "tapEditPencil": {"type": "click", "targetId": "page_edit_pencil_{sectionId}"},
    "chooseEditMenuItem": {"type": "click", "targetId": "edit_menu_item_{item}"},
    "dismissEditMenu": {"type": "click", "targetId": "edit_menu_dismiss_btn"},
    "selectEditor": {"type": "click", "targetId": "editor_choice_option_{editor}"},
    "toggleDontShowAgain": {"type": "click", "targetId": "editor_choice_dont_show_again"},
    "confirmEditorChoice": {"type": "click", "targetId": "editor_choice_confirm_btn"},
    "cancelEditorChoice": {"type": "click", "targetId": "editor_choice_cancel_btn"},
    "typeWikitext": {
        "type": "inputText",
        "targetId": "editor_wikitext_input",
        "field": "text",
        "clearButtonId": "editor_wikitext_clear_btn",
    },
    "editorNext": {"type": "click", "targetId": "editor_next_btn"},
    "dialogPositive": {"type": "click", "targetId": "dialog_positive_btn"},
    "dialogNegative": {"type": "click", "targetId": "dialog_negative_btn"},
    "openSettings": {"type": "click", "targetId": "page_open_settings_btn"},
    "tapPreference": {"type": "click", "targetId": "settings_pref_{key}"},
    "pressBack": {"type": "key", "keyCode": "BACK"},
}


def main() -> int:
    draft = {"schemaVersion": 1, "taskId": TASK, "owner": "evaluator",
             "description": "Wikipedia editor choice (VisualEditor or source) and edit funnel, r/50600 -> r/50610",
             "uiInteractionMode": "real_ui", "uiActions": UI_ACTIONS, "cases": CASES}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("transitions.draft.json")
    out.write_text(json.dumps(draft, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
