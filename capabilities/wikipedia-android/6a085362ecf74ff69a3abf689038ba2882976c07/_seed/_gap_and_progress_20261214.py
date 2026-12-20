#!/usr/bin/env python3
"""Refresh unit-progress evidence notes for 2026-12-14 dual packs + emit gap ranking."""
from __future__ import annotations

import json
from pathlib import Path

CAP = Path(__file__).resolve().parents[1]
ROOT = CAP.parents[2]  # Long-Term-Benchmark
PROV = ROOT / "clients/wikipedia-android/provenance"
AUD = "audits/wikipedia_full_migration_20261210"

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


def uniq(paths: list[str]) -> list[str]:
    out: list[str] = []
    for p in paths:
        if p and p not in out:
            out.append(p)
    return out


def set_unit(units: dict, unit_id: str, note: str, evidence: list[str]) -> None:
    row = units.setdefault(unit_id, {"status": "partial", "note": "", "evidence": []})
    row["status"] = "partial"  # never mark full/complete
    row["note"] = note
    row["evidence"] = uniq(evidence)


def main() -> None:
    progress_path = PROV / "unit-progress.json"
    progress = json.loads(progress_path.read_text(encoding="utf-8"))
    units = progress["units"]

    set_unit(
        units,
        "app/edit",
        "Section source, independent drafts, live preview and guarded submission implemented; "
        "prior confirmedit/conflict dual PASS retained. Harmony edit-paths-dual-v3 closed "
        "editSaveCaptcha+serverWikitextReadback+editConflict; Android edit-paths-dual-v1 PARTIAL "
        "(login only). Abuse filters / selection matrix remain open. Not fullClientParity.",
        [H_EDIT, A_EDIT],
    )
    set_unit(
        units,
        "app/places",
        "Real MapLibre, public map provider, geosearch, coordinate search, markers/clusters/list, "
        "persisted viewport and native location/compass subscriptions implemented. Selected dual "
        "reader/background-tab/menu paths passed; places-map-provider-dual-v1 smoke PASS both sides "
        "(open + Big Ben coordinate + nearby list) with visualBasemapParityAccepted=false "
        "(OpenFreeMap vs Wikimedia Maps). Location lifecycle still Harmony-leaning; precision/"
        "language/theme/a11y matrices open. Not fullClientParity.",
        [A_PLACES, H_PLACES],
    )
    set_unit(
        units,
        "app/auth",
        "Encrypted cookie store and true vendor authenticated integration; prior login/logout cold "
        "dual PASS retained. Harmony logout-isolation-dual-v1 closed logout + cold anonymous + "
        "second-account isolation; android-logout-isolation-dual-v1 FAIL (login only) so isolation "
        "dual not claimed. Central auth / AccountManager recovery stress remain open. Not fullClientParity.",
        [H_LOGOUT, A_LOGOUT],
    )
    set_unit(
        units,
        "app/createaccount",
        "Native registration, password confirmation, real MediaWiki create token and authenticated "
        "creation; Harmony createAccountSimpleCaptcha PASS reinforced by logout-isolation-dual-v1. "
        "android-logout-isolation-dual-v1 FAIL left createAccount open. Username availability / "
        "hCaptcha live matrix open. Not fullClientParity.",
        [H_LOGOUT, A_LOGOUT],
    )
    set_unit(
        units,
        "app/login",
        "Password, TOTP module selection, email token, password-reset and CAPTCHA branches; Harmony "
        "native login/restart/logout passed. Android password login/restart/logout counterpart passed; "
        "Batch B talk/edit packs also closed login both sides. Full challenge matrices remain open. "
        "Not fullClientParity.",
        uniq((units.get("app/login") or {}).get("evidence") or [] ),
    )

    # Ensure talk/watchlist/theme/settings/page/bridge/gallery/diff/usercontrib keep latest dual links
    for unit_id, extra in {
        "app/talk": [H_TALK],
        "app/watchlist": [H_TALK, A_TALK],
        "app/diff": [H_TALK, A_TALK],
        "app/usercontrib": [H_TALK, A_TALK],
        "app/page": [H_READER, A_READER],
        "app/bridge": [H_READER, A_READER],
        "app/gallery": [H_READER, A_READER],
        "app/theme": [H_THEME, A_THEME],
        "app/settings": [H_THEME, A_THEME],
    }.items():
        row = units[unit_id]
        row["status"] = "partial"
        row["evidence"] = uniq(list(row.get("evidence") or []) + extra)

    progress_path.write_text(json.dumps(progress, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    batch = json.loads((CAP / "batch-summary.json").read_text(encoding="utf-8"))
    domains = batch["domains"]
    zero_dual = [d for d in domains if d["dual"] == 0 and d.get("dualIndirect", 0) == 0]
    pure_unverified = [
        d for d in zero_dual if d["harmonyOnly"] == 0 and d.get("androidOnly", 0) == 0
    ]
    harmony_only = [d for d in zero_dual if d["harmonyOnly"] > 0]
    has_dual_gaps = [
        d for d in domains if d["dual"] > 0 and (d["unverified"] > 0 or d["harmonyOnly"] > 0)
    ]

    # User-facing leverage weights for next DEVICE batches
    leverage = {
        "app/history": 100,  # zero dual, user-facing reader adjacent
        "app/feed": 95,
        "app/notifications": 90,
        "app/readinglist": 88,
        "app/search": 85,
        "app/onboarding": 80,
        "app/talk": 78,  # publish/subscribe Android gap
        "app/edit": 77,  # Android PARTIAL edit-paths
        "app/watchlist": 76,  # unwatch Android gap
        "app/createaccount": 74,
        "app/login": 72,
        "app/places": 70,  # visual parity + location Android
        "app/theme": 65,
        "app/settings": 64,
        "app/gallery": 60,
        "app/media": 58,
        "app/widgets": 55,
        "app/categories": 50,
        "app/donate": 40,
        "app/games": 35,
        "app/suggestededits": 34,
        "app/yearinreview": 33,
        "app/commons": 32,
        "app/activitytab": 30,
    }

    recommendations = []
    # Prefer pure unverified user-facing, then harmony-only gaps, then dual-but-open
    for d in pure_unverified:
        recommendations.append(
            {
                "unitId": d["unitId"],
                "kind": "zero_dual_evidence",
                "behaviors": d["behaviors"],
                "unverified": d["unverified"],
                "harmonyOnly": d["harmonyOnly"],
                "dual": d["dual"],
                "score": leverage.get(d["unitId"], d["unverified"] * 2 + d["behaviors"]),
            }
        )
    for d in harmony_only:
        recommendations.append(
            {
                "unitId": d["unitId"],
                "kind": "harmony_only_no_dual",
                "behaviors": d["behaviors"],
                "unverified": d["unverified"],
                "harmonyOnly": d["harmonyOnly"],
                "dual": d["dual"],
                "score": leverage.get(d["unitId"], 20 + d["harmonyOnly"] * 5 + d["unverified"]),
            }
        )
    for d in has_dual_gaps:
        if d["unitId"] in {r["unitId"] for r in recommendations}:
            continue
        recommendations.append(
            {
                "unitId": d["unitId"],
                "kind": "partial_dual_gaps",
                "behaviors": d["behaviors"],
                "unverified": d["unverified"],
                "harmonyOnly": d["harmonyOnly"],
                "dual": d["dual"],
                "score": leverage.get(d["unitId"], d["unverified"] + d["harmonyOnly"]),
            }
        )

    recommendations.sort(key=lambda r: (-r["score"], -r["unverified"], r["unitId"]))
    top8 = recommendations[:8]

    out = {
        "cumulative": batch.get("totals")
        or {
            "dualEvidenceBehaviors": batch.get("dualEvidenceBehaviors"),
            "harmonyOnlyBehaviors": batch.get("harmonyOnlyBehaviors"),
            "unverifiedBehaviors": batch.get("unverifiedBehaviors"),
            "dualIndirectBehaviors": batch.get("dualIndirectBehaviors"),
        },
        "pureUnverifiedDomainCount": len(pure_unverified),
        "harmonyOnlyNoDualDomainCount": len(harmony_only),
        "pureUnverifiedDomains": [
            {"unitId": d["unitId"], "behaviors": d["behaviors"], "unverified": d["unverified"]}
            for d in sorted(pure_unverified, key=lambda x: (-x["unverified"], x["unitId"]))
        ],
        "harmonyOnlyNoDualDomains": [
            {
                "unitId": d["unitId"],
                "harmonyOnly": d["harmonyOnly"],
                "unverified": d["unverified"],
            }
            for d in sorted(harmony_only, key=lambda x: (-x["harmonyOnly"], -x["unverified"], x["unitId"]))
        ],
        "top8NextDeviceBatches": top8,
    }
    out_path = CAP / "_seed" / "_gap_ranking_20261214.json"
    out_path.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
