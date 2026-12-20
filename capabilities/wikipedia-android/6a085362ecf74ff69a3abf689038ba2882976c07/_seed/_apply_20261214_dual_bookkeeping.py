#!/usr/bin/env python3
"""Apply 2026-12-14 dual-pack bookkeeping to SPEC-01 seeds (honest dual_pass only).

Does not invent dual_pass. Android PARTIAL/SKIPPED → harmony_only or partial_implementation.
"""
from __future__ import annotations

import json
from copy import deepcopy
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUD = "audits/wikipedia_full_migration_20261210"

# Dual packs (latest per track)
A_THEME = f"{AUD}/android-theme-settings-dual-v1/report.json"
H_THEME = f"{AUD}/harmony-theme-settings-dual-v1/report.json"
A_TALK = f"{AUD}/android-talk-watchlist-dual-v4/report.json"
H_TALK = f"{AUD}/harmony-talk-watchlist-dual-v3/report.json"
A_READER = f"{AUD}/android-reader-lifecycle-dual-v1/report.json"
H_READER = f"{AUD}/harmony-reader-lifecycle-dual-v1/report.json"
A_EDIT = f"{AUD}/android-edit-paths-dual-v1/report.json"
H_EDIT = f"{AUD}/harmony-edit-paths-dual-v3/report.json"
A_PLACES = f"{AUD}/android-places-map-provider-dual-v1/report.json"
H_PLACES = f"{AUD}/harmony-places-map-provider-dual-v1/report.json"
H_LOGOUT = f"{AUD}/harmony-logout-isolation-dual-v1/report.json"
A_LOGOUT = f"{AUD}/android-logout-isolation-dual-v1/report.json"
# android-logout-isolation-dual-v1 report.json exists but verdict FAIL (login only) — no dual_pass


def load(name: str) -> dict:
    return json.loads((HERE / name).read_text(encoding="utf-8"))


def dump(name: str, payload: dict) -> None:
    (HERE / name).write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def ev(domain: dict, behavior_id: str) -> dict:
    for row in domain["evidence"]:
        if row["behaviorId"] == behavior_id:
            return row
    raise KeyError(behavior_id)


def uniq(paths: list[str]) -> list[str]:
    out: list[str] = []
    for p in paths:
        if p and p not in out:
            out.append(p)
    return out


def patch_traffic(seed: dict) -> list[str]:
    changes: list[str] = []
    d = seed["domains"]

    # --- settings ---
    row = ev(d["app/settings"], "settings.theme-textsize-download.persist")
    if row["status"] != "dual_pass":
        changes.append("settings.theme-textsize-download.persist: → dual_pass")
    row["status"] = "dual_pass"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_THEME])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_THEME])
    row["summary"] = (
        "Dual PASS theme/font/text-size cold persist (theme-settings-dual-v1 both sides); "
        "download Wi-Fi/quota prefs not exercised in this pack."
    )
    row["limitation"] = "Download preference dual still open."

    # --- talk ---
    row = ev(d["app/talk"], "talk.publish.discussiontools-captcha")
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["summary"] = (
        "Harmony native publish + captcha PASS (incl. Batch B talk-watchlist-dual-v3); "
        "Android talkPublish open in android-talk-watchlist-dual-v4."
    )
    row["limitation"] = "Not dual_pass (Android PARTIAL/open on talk publish)."
    row["status"] = "harmony_only"
    changes.append("talk.publish: harmony_only + Batch B Harmony link")

    row = ev(d["app/talk"], "talk.subscription.full")
    prev = row["status"]
    row["status"] = "harmony_only"
    row["androidReports"] = []
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["summary"] = (
        "Harmony Batch B talkSubscribe PASS (harmony-talk-watchlist-dual-v3); "
        "Android talk open/publish still open this batch."
    )
    row["limitation"] = "Not dual_pass."
    if prev != "harmony_only":
        changes.append(f"talk.subscription.full: {prev} → harmony_only")

    # --- edit (Android PARTIAL: only login closed) ---
    row = ev(d["app/edit"], "edit.section.source-draft-preview")
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_EDIT])
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_EDIT])
    row["status"] = "harmony_only"
    row["summary"] = (
        "Harmony section source/draft/preview + edit-paths-dual-v3 save path PASS; "
        "Android edit-paths-dual-v1 PARTIAL (login only; captcha/readback/conflict open)."
    )
    row["limitation"] = (
        "Android dual draft/preview/save not closed this pack — harmony_only, not dual_pass."
    )
    changes.append("edit.section.source-draft-preview: harmony_only + edit-paths dual links")

    row = ev(d["app/edit"], "edit.publish.confirmedit-captcha")
    # keep dual_pass from prior confirmedit packs; add Harmony edit-paths reinforcement only
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_EDIT])
    row["summary"] = (
        "ConfirmEdit/SimpleCaptcha edit path PASS both platforms (prior confirmedit dual); "
        "Harmony edit-paths-dual-v3 also closed editSaveCaptcha; Android edit-paths-dual-v1 left it open."
    )
    changes.append("edit.publish.confirmedit-captcha: +Harmony edit-paths link (still dual from prior)")

    row = ev(d["app/edit"], "edit.publish.conflict-ui")
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_EDIT])
    row["summary"] = (
        "Edit conflict UI PASS both platforms (prior editconflict dual); "
        "Harmony edit-paths-dual-v3 closed editConflict; Android edit-paths-dual-v1 left it open."
    )
    changes.append("edit.publish.conflict-ui: +Harmony edit-paths link (still dual from prior)")

    # --- page / reader lifecycle ---
    row = ev(d["app/page"], "page.reader.find-in-page")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_READER])
    row["summary"] = (
        "Find-in-page + match navigation dual PASS (reader-lifecycle-dual-v1 both sides; "
        "also prior offline/cached paths)."
    )
    changes.append("page.reader.find-in-page: +reader-lifecycle dual links")

    row = ev(d["app/page"], "page.references.native-sheet")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_READER])
    row["summary"] = (
        "Citation/references surface dual PASS incl. Batch A TOC Notes/References → "
        "citationBackJump (reader-lifecycle-dual-v1); prior gallery/sheet reports retained."
    )
    row["limitation"] = (
        "Android reference chrome dialogish subset not identical; Batch A closed back-jump / "
        "reader-visible restore, not full reference pager parity."
    )
    changes.append("page.references.native-sheet: +reader-lifecycle dual links")

    row = ev(d["app/page"], "page.reader.a11y-rtl-font-matrix")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_THEME, A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_THEME, H_READER])
    row["status"] = "partial_implementation"
    row["summary"] = (
        "Font/text-size/focus subset covered by theme-settings-dual-v1; reader-lifecycle deferred "
        "fontA11ySubset. Full a11y/RTL matrix still open."
    )
    row["limitation"] = "partial_implementation ≠ dual_pass for complete reader a11y matrix."
    changes.append("page.reader.a11y-rtl-font-matrix: unverified → partial_implementation")

    # --- bridge ---
    row = ev(d["app/bridge"], "bridge.residual.android-todos-matrix")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_READER])
    row["status"] = "partial_implementation"
    row["summary"] = (
        "Batch A dual closed TOC Notes/References citationBackJump residual "
        "(reader-lifecycle-dual-v1). Other Android TODOs / polish items remain in "
        "pcs-bridge-residual-inventory.md."
    )
    row["limitation"] = "partial_implementation ≠ dual_pass for full residual matrix."
    changes.append("bridge.residual.android-todos-matrix: unverified → partial_implementation")

    # --- gallery ---
    row = ev(d["app/gallery"], "gallery.image.attribution-caption")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_READER])
    row["summary"] = (
        "Gallery attribution/caption PASS both platforms; Batch A dual also closed "
        "galleryMediaFocus (lead image open) via reader-lifecycle-dual-v1."
    )
    changes.append("gallery.image.attribution-caption: +reader-lifecycle dual links")

    row = ev(d["app/gallery"], "gallery.video.timedtext-captions")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_READER])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_READER])
    row["status"] = "harmony_only"
    row["summary"] = (
        "Harmony TimedText/WebVTT captions prior PASS; Batch A reader-lifecycle explicitly "
        "declines galleryVideoFullscreenDual on both sides; Android timedtext remains honest gap."
    )
    row["limitation"] = "Not dual_pass; platform/version boundary recorded."
    changes.append("gallery.video.timedtext-captions: +reader-lifecycle boundary links")

    return changes


def patch_secondary(seed: dict) -> list[str]:
    changes: list[str] = []
    d = seed["domains"]

    # --- theme ---
    row = ev(d["app/theme"], "theme.advanced.font-images-focus-persist")
    prev = row["status"]
    row["status"] = "dual_pass"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_THEME])
    row["harmonyReports"] = uniq(
        (row.get("harmonyReports") or [])
        + [f"{AUD}/harmony-appearance-advanced-v2/report.json", H_THEME]
    )
    row["summary"] = (
        "Dual PASS: font/text-size/reading-focus apply + cold persist "
        "(Harmony gated HAP + Android ThemeChooser via theme-settings-dual-v1)."
    )
    row["limitation"] = (
        "Dim/collapse/load-images subset covered on Harmony advanced; "
        "Android dual focused on theme/font/text/focus."
    )
    if prev != "dual_pass":
        changes.append(f"theme.advanced.font-images-focus-persist: {prev} → dual_pass")

    row = ev(d["app/theme"], "theme.android-counterpart-matrix")
    prev = row["status"]
    row["status"] = "partial_implementation"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_THEME])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_THEME])
    row["summary"] = (
        "Focused Android counterpart dual PASS for theme/font/text-size/focus; "
        "complete appearance/accessibility matrix still open "
        "(fullAccessibilityMatrix=false both sides)."
    )
    row["limitation"] = "Not full a11y matrix; system-mode transitions remain open."
    if prev != "partial_implementation":
        changes.append(f"theme.android-counterpart-matrix: {prev} → partial_implementation")

    # --- watchlist ---
    row = ev(d["app/watchlist"], "watch.mutate.watch-unwatch-server")
    # Android closed watch-add (serverWatched) but unwatchError timed out — NOT dual_pass
    row["status"] = "harmony_only"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq(
        (row.get("harmonyReports") or []) + [H_TALK, f"{AUD}/harmony-watch-native-v3/report.json"]
    )
    row["summary"] = (
        "Harmony watch/unwatch server-confirmed PASS (talk-watchlist-dual-v3 + watch-native-v3). "
        "Android Batch B closed watch-add + list + cold; unwatch timed out (unwatchError)."
    )
    row["limitation"] = (
        "Not dual_pass for full watch+unwatch mutate — Android unwatch path incomplete this pack."
    )
    changes.append("watch.mutate.watch-unwatch-server: harmony_only + Android add-side link")

    row = ev(d["app/watchlist"], "watchlist.authenticated-integration-matrix")
    prev = row["status"]
    row["status"] = "partial_implementation"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["summary"] = (
        "Batch B dual closed watchlistList + watchlistColdRestore both sides "
        "(talk-watchlist dual packs). Full authenticated filter/expiry/matrix still open."
    )
    row["limitation"] = "partial_implementation ≠ dual_pass for complete auth matrix."
    if prev != "partial_implementation":
        changes.append(f"watchlist.authenticated-integration-matrix: {prev} → partial_implementation")

    row = ev(d["app/watchlist"], "watchlist.expiry-pagination-persist")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["status"] = "unverified"
    row["summary"] = (
        "Batch B dual cold-restore of watchlist membership closed; dedicated expiry/pagination/"
        "persistent-filter PASS still missing."
    )
    row["limitation"] = "Cold restore ≠ expiry/pagination verification."
    changes.append("watchlist.expiry-pagination-persist: +Batch B links (still unverified)")

    # --- places ---
    row = ev(d["app/places"], "places.provider.visual-parity-matrix")
    prev = row["status"]
    row["status"] = "partial_implementation"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_PLACES])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_PLACES])
    row["summary"] = (
        "places-map-provider-dual-v1 smoke PASS both sides (open + coordinate Big Ben + nearby list); "
        "visualBasemapParityAccepted=false (OpenFreeMap vs Wikimedia Maps policy boundary)."
    )
    row["limitation"] = (
        "Smoke/provider-contract dual ≠ visual basemap parity or precision/language/theme/a11y matrix."
    )
    if prev != "partial_implementation":
        changes.append(f"places.provider.visual-parity-matrix: {prev} → partial_implementation")

    row = ev(d["app/places"], "places.search.coordinate-nearby-open")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_PLACES])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_PLACES])
    row["summary"] = (
        "Dual coordinate search / nearby list paths PASS (prior places dual + "
        "places-map-provider-dual-v1 smoke reinforcement)."
    )
    changes.append("places.search.coordinate-nearby-open: +map-provider dual links")

    # --- diff ---
    row = ev(d["app/diff"], "diff.list.paginate-and-view")
    prev = row["status"]
    row["status"] = "dual_pass"
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK, f"{AUD}/harmony-diff-v1/report.json"])
    row["summary"] = (
        "Batch B dual closed History→Diff / revision diff chrome "
        "(talk-watchlist-dual both sides). Harmony prior also closed 30→60 pagination."
    )
    row["limitation"] = "Pagination depth dual not claimed in Batch B; view chrome is dual."
    if prev != "dual_pass":
        changes.append(f"diff.list.paginate-and-view: {prev} → dual_pass")

    # --- usercontrib ---
    row = ev(d["app/usercontrib"], "usercontrib.list.open-from-discussion")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["summary"] = (
        "Contributions list dual PASS (prior contribs dual + Batch B talk-watchlist "
        "usercontribList both sides)."
    )
    changes.append("usercontrib.list.open-from-discussion: +Batch B dual links")

    row = ev(d["app/usercontrib"], "usercontrib.filter-paginate-diff")
    row["androidReports"] = uniq((row.get("androidReports") or []) + [A_TALK])
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_TALK])
    row["status"] = "harmony_only"
    row["summary"] = (
        "Harmony pagination/filters/diff PASS; Android Batch B closed list chrome only "
        "(not filter/paginate matrix)."
    )
    row["limitation"] = "Not dual_pass for filter/pagination."
    changes.append("usercontrib.filter-paginate-diff: harmony_only + Android list link")

    return changes


def patch_foundational(seed: dict) -> list[str]:
    changes: list[str] = []
    d = seed["domains"]

    # Android logout isolation report not present — Harmony-only reinforcement only
    row = ev(d["app/auth"], "auth.session.logout-clears")
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_LOGOUT])
    # Keep prior dual from account-integration; do NOT add FAIL android-logout pack as dual evidence
    row["summary"] = (
        "logoutPersisted=true both sides (prior account-integration dual); "
        "Harmony logout-isolation-dual-v1 also closed logout + coldStartLoggedOut + "
        "anonymousNoPriorAccountData + secondAccountIsolation. "
        "android-logout-isolation-dual-v1 verdict FAIL (login only) — isolation dual not claimed."
    )
    changes.append("auth.session.logout-clears: +Harmony logout-isolation link (still prior dual)")

    row = ev(d["app/createaccount"], "createaccount.register.simplecaptcha-autologin")
    row["harmonyReports"] = uniq((row.get("harmonyReports") or []) + [H_LOGOUT])
    row["status"] = "harmony_only"
    row["summary"] = (
        "Harmony nativeRegistration.realSimpleCaptcha / createAccountSimpleCaptcha PASS "
        "(account-integration + logout-isolation-dual-v1). "
        "android-logout-isolation-dual-v1 FAIL left createAccountSimpleCaptcha open."
    )
    row["limitation"] = "Not dual (Android logout-isolation FAIL; createaccount dual still open)."
    changes.append("createaccount.register.simplecaptcha-autologin: +Harmony logout-isolation link")

    return changes


def main() -> None:
    all_changes: list[str] = []

    traffic = load("traffic-batch-20261214.json")
    all_changes.extend(patch_traffic(traffic))
    dump("traffic-batch-20261214.json", traffic)

    secondary = load("secondary-batch-20261214.json")
    all_changes.extend(patch_secondary(secondary))
    dump("secondary-batch-20261214.json", secondary)

    foundational = load("foundational-batch-20261214.json")
    all_changes.extend(patch_foundational(foundational))
    dump("foundational-batch-20261214.json", foundational)

    print(json.dumps({"changeCount": len(all_changes), "changes": all_changes}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
