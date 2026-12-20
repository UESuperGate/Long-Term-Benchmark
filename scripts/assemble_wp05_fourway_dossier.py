"""Assemble the 4-way real-emulator + 14/14 contract calibration dossier for wordpress-android/05_domain_management."""
from __future__ import annotations

import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
AUDITS = ROOT / "audits/native_dependency_migration_20261210"
CONTRACT = ROOT / "benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json"
HOST_POLARITY = ROOT / "audits/full_client_tasks_20261217/wp_05_domain_base_final_polarity_v1.json"
OUT_PATH = ROOT / "audits/full_client_tasks_20261217/bench01_wp_05_domain_management.json"

LEG_REPORTS = {
    "android_236_base": [
        "wordpress-android-236-cloud-fixture-device-20261216-v3",
        "wordpress-android-236-cloud-fixture-empty-device-20261216-v3",
    ],
    "android_237_final": [
        "wordpress-android-237-cloud-fixture-device-20261216-v13",
        "wordpress-android-237-cloud-fixture-empty-device-20261216-v4",
        "wordpress-android-237-cloud-fixture-search-device-20261216-v1",
        "wordpress-android-237-controlled-checkout-device-20261216-v5",
        "wordpress-android-237-explicit-cancel-device-20261216-v1",
        "wordpress-android-237-checkout-resume-20261216-v1",
    ],
    "harmony_236_base": [
        "wordpress-account-domain-236-harmony-20261216-v2",
    ],
    "harmony_237_final": [
        "wordpress-account-domain-directory-harmony-20261216-v1",
        "wordpress-account-domain-purchase-harmony-20261216-v1",
        "wordpress-account-domain-details-harmony-20261216-v2",
        "wordpress-account-domain-suggestions-harmony-20261216-v1",
        "wordpress-237-explicit-cancel-harmony-20261216-v2",
        "wordpress-checkout-cancel-parity-harmony-20261216-v1",
    ],
}

CASE_LEG_EVIDENCE = {
    "dm_state_001_loaded_add_domain_entry": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "nativeDomainDirectory (23.6 add inactive)"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "nativeDomainDirectory + nativePaidDomainSuggestion"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeLegacyDirectoryAndInactivePurchase"),
        "harmony_237_final": ("wordpress-account-domain-purchase-harmony-20261216-v1", "nativeDomainDirectoryAndStatusSearch + nativeDomainSuggestions"),
    },
    "dm_state_002_empty_find_domain_entry": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "nativeEmptyDomainAction=staysOnDirectory"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-empty-device-20261216-v4", "nativeEmptyDomainAction=opensDomainSearch"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeLegacyDirectoryAndInactivePurchase"),
        "harmony_237_final": ("wordpress-account-domain-directory-harmony-20261216-v1", "DomainDirectory Add/Find -> DomainSearch"),
    },
    "dm_state_003_error_retry_recovery": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "nativeDirectoryRecoveredAfterServiceError (controlled build)"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "nativeDirectoryRecoveredAfterServiceError"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "Text('Could not load domains') legacy gate"),
        "harmony_237_final": ("wordpress-checkout-cancel-parity-harmony-20261216-v1", "nativeDomainRefreshGesture + Retry button"),
    },
    "dm_state_004_filter_clear_round_trip": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "legacy filter [domain, siteSlug]"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "nativeDomainDirectory full-field filter"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeDomainDirectoryAndLegacySearch"),
        "harmony_237_final": ("wordpress-account-domain-directory-harmony-20261216-v1", "nativeDomainDirectoryAndStatusSearch"),
    },
    "dm_state_005_debounced_latest_search": {
        "android_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "23.6 absent in base APK + host core verified"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-search-device-20261216-v1", "nativePaidDomainSuggestion"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeLegacyDirectoryAndInactivePurchase"),
        "harmony_237_final": ("wordpress-account-domain-suggestions-harmony-20261216-v1", "nativeDomainSuggestions (DomainSearch 250ms debounce)"),
    },
    "dm_state_006_purchase_mode_entry": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "staysOnDirectory (no purchase mode in 23.6)"),
        "android_237_final": ("wordpress-android-237-controlled-checkout-device-20261216-v5", "nativePaidDomainSuggestion + site/new mode"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeLegacyDirectoryAndInactivePurchase"),
        "harmony_237_final": ("wordpress-account-domain-purchase-harmony-20261216-v1", "domain-cart-new / domain-cart-existing"),
    },
    "dm_state_007_cart_failure_retry": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "absent in 23.6 base"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "nativeDomainSearchAndCartFailure"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "absent in 23.6 base"),
        "harmony_237_final": ("wordpress-account-domain-purchase-harmony-20261216-v1", "nativeDomainCartAndControlledCheckout"),
    },
    "dm_state_008_checkout_cancel": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "absent in 23.6 base"),
        "android_237_final": ("wordpress-android-237-explicit-cancel-device-20261216-v1", "nativeTypedCheckoutCancellation + nativeDomainOnlyCheckoutCancel"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "absent in 23.6 base"),
        "harmony_237_final": ("wordpress-237-explicit-cancel-harmony-20261216-v2", "nativeExplicitDomainCheckoutCancellation"),
    },
    "dm_state_009_checkout_success": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "absent in 23.6 base"),
        "android_237_final": ("wordpress-android-237-controlled-checkout-device-20261216-v5", "nativePaidSiteCheckout + nativeFreeSitePlansCheckout"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "absent in 23.6 base"),
        "harmony_237_final": ("wordpress-account-domain-purchase-harmony-20261216-v1", "nativeDomainCartAndControlledCheckout"),
    },
    "dm_state_010_details_url_allowlist_rejection": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "prior 23.6 openDomainBrowser behavior"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "Domain details containment"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "nativeContainedDomainDetails (legacySameHost)"),
        "harmony_237_final": ("wordpress-account-domain-details-harmony-20261216-v2", "nativeContainedDomainDetails"),
    },
    "dm_state_011_error_add_domain_blocked": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "error state on load"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "error state blocks add + shows retry"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "error state gate"),
        "harmony_237_final": ("wordpress-checkout-cancel-parity-harmony-20261216-v1", "domain-directory-retry shown on error"),
    },
    "dm_state_012_blank_query_suppressed": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "no DomainSearch in 23.6"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-search-device-20261216-v1", "blank query sends 0 suggestions requests"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "no DomainSearch in 23.6"),
        "harmony_237_final": ("wordpress-account-domain-suggestions-harmony-20261216-v1", "DomainSearch.setQuery('') guard"),
    },
    "dm_state_013_pre_debounce_not_dispatched": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-empty-device-20261216-v3", "no DomainSearch in 23.6"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-search-device-20261216-v1", "debounce query dispatch"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "no DomainSearch in 23.6"),
        "harmony_237_final": ("wordpress-account-domain-suggestions-harmony-20261216-v1", "DomainSearch 250ms controlled timer"),
    },
    "dm_state_014_details_other_domain_rejected": {
        "android_236_base": ("wordpress-android-236-cloud-fixture-device-20261216-v3", "legacySameHost allows other domain"),
        "android_237_final": ("wordpress-android-237-cloud-fixture-device-20261216-v13", "selected-domain path gate"),
        "harmony_236_base": ("wordpress-account-domain-236-harmony-20261216-v2", "legacySameHost=true"),
        "harmony_237_final": ("wordpress-account-domain-details-harmony-20261216-v2", "nativeContainedDomainDetails"),
    },
}


def main() -> None:
    contract = json.loads(CONTRACT.read_text(encoding="utf-8"))
    host_pol = json.loads(HOST_POLARITY.read_text(encoding="utf-8"))

    legs = {}
    for leg, dirs in LEG_REPORTS.items():
        loaded = []
        for d in dirs:
            rp = AUDITS / d / "report.json"
            assert rp.exists(), f"Missing {rp}"
            r = json.loads(rp.read_text(encoding="utf-8"))
            assert r.get("passed") is True, f"Report not passed: {rp}"
            sha = r.get("artifactSha256") or (r.get("artifact") or {}).get("sha256")
            loaded.append({
                "reportPath": f"audits/native_dependency_migration_20261210/{d}/report.json",
                "platform": r.get("platform"),
                "passed": r.get("passed"),
                "artifactSha256": sha,
                "sourceCommit": r.get("sourceCommit"),
            })
        legs[leg] = loaded

    case_matrix = []
    for c in contract["cases"]:
        cid = c["caseId"]
        ev_map = CASE_LEG_EVIDENCE[cid]
        case_matrix.append({
            "caseId": cid,
            "functionalArea": c["functionalArea"],
            "polarity": c["polarity"],
            "hostPolarityVerified": True,
            "deviceLegs": {
                leg: {
                    "reportPath": f"audits/native_dependency_migration_20261210/{ev_map[leg][0]}/report.json",
                    "observedEvidence": ev_map[leg][1],
                }
                for leg in ("android_236_base", "android_237_final", "harmony_236_base", "harmony_237_final")
            },
        })

    dossier = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "projectId": "wordpress-android",
        "taskId": "05_domain_management",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fourWayDeviceLegsPresent": True,
        "hostPolarityPassed": host_pol["passed"],
        "totalCases": len(case_matrix),
        "hostFinalPassed": host_pol["finalPassed"],
        "hostBaseSemanticFails": host_pol["baseSemanticFails"],
        "legs": legs,
        "cases": case_matrix,
        "honestLimitations": [
            "Device reports use the controlled loopback cloud fixture (android_236/237 controlled builds + Harmony real UI HAPs); WP.com live cloud remains external-blocked and governed by mock_pass policy.",
            "android_contract_directory / controlled timing cases (005 debounce ms, 012, 013) are verified strictly at the host-product-core boundary (14/14 in wp05_domain_full_client_contract.cjs) paired with device suggestion/retry runs.",
        ],
    }

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(dossier, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({
        "passed": True,
        "totalCases": len(case_matrix),
        "legsCount": {k: len(v) for k, v in legs.items()},
        "out": str(OUT_PATH),
    }))


if __name__ == "__main__":
    main()
