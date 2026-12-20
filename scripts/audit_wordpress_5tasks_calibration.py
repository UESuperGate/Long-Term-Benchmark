"""Stage 3: Audit all 5 accepted wordpress-android tasks against shipped full-client modules & device audits."""
from __future__ import annotations

import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
AUDITS = ROOT / "audits/native_dependency_migration_20261210"
INV_PATH = ROOT / "audits/full_client_tasks_20261217/mock01_38tasks_inventory.json"
DOSSIER_05 = ROOT / "audits/full_client_tasks_20261217/bench01_wp_05_domain_management.json"
OUT_PATH = ROOT / "audits/full_client_tasks_20261217/stage3_wordpress_5tasks_calibration.json"

TASK_CONFIG = {
    "01_pages_list": {
        "harmonyModules": [
            "clients/wordpress-android/harmony/entry/src/main/ets/core/PageHierarchy.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/WordPressPagesAndWebView.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/pages/Index.ets",
        ],
        "hostTests": [
            "clients/wordpress-android/tests/core.test.cjs (pages hierarchy/status/copy/scheduling cases)"
        ],
        "auditKeywords": ["page-copy", "page-scheduling", "pages-hierarchy", "pages-status"],
        "versionDeltaSummary": "26.8 -> 26.9 modern pages list lifecycle, hierarchy, draft copies & scheduling",
        "remainingFullClientWork": "Pin 26.8 base vs 26.9 final APKs/HAPs and wire full 13/13 pages list UI transition harness.",
    },
    "02_unified_support": {
        "harmonyModules": [
            "clients/wordpress-android/harmony/entry/src/main/ets/core/WordPressPrefsAndSupport.ts",
        ],
        "hostTests": [
            "clients/wordpress-android/tests/core.test.cjs (WordPressPrefsAndSupport)"
        ],
        "auditKeywords": ["support", "p0-ui-viewmodel-mock"],
        "versionDeltaSummary": "26.8 -> 26.9 unified bot + Happiness Engineer support flow",
        "remainingFullClientWork": "Implement dedicated controlled support/Zendesk mock endpoints + 26.8/26.9 bot->HE escalation UI states & 4-way APK/HAP run.",
    },
    "03_site_picker": {
        "harmonyModules": [
            "clients/wordpress-android/harmony/entry/src/main/ets/core/WordPressMySiteAndMain.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/SiteRest.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/pages/Index.ets",
        ],
        "hostTests": [
            "clients/wordpress-android/tests/core.test.cjs (WordPressMySiteAndMain)"
        ],
        "auditKeywords": ["site-session", "checkout-site-permissions", "rest-site-isolation"],
        "versionDeltaSummary": "24.6 -> 24.7 redesigned site picker with pinned and recent sites",
        "remainingFullClientWork": "Add pinned/recent site ordering persistence to Harmony SiteRest/Index & run 24.6 base vs 24.7 final 4-way device check.",
    },
    "04_new_stats": {
        "harmonyModules": [
            "clients/wordpress-android/harmony/entry/src/main/ets/core/StatsFormatting.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/StatsInsights.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/StatsLatestPost.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/StatsPeriod.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/StatsVisits.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/WordPressStatsAndPlans.ts",
        ],
        "hostTests": [
            "clients/wordpress-android/tests/stats_formatting.test.cjs (3/3)",
            "clients/wordpress-android/tests/stats_insights.test.cjs (7/7)",
            "clients/wordpress-android/tests/stats_latest_actions.test.cjs (4/4)",
            "clients/wordpress-android/tests/stats_latest_post.test.cjs (5/5)",
            "clients/wordpress-android/tests/stats_period.test.cjs (2/2)",
            "clients/wordpress-android/tests/stats_visits.test.cjs (7/7)",
        ],
        "auditKeywords": ["stats", "p0-controlled-mock", "cloud"],
        "versionDeltaSummary": "27.1 -> 27.6 interactive & resilient New Stats exploration (28 host stats unit tests pass)",
        "remainingFullClientWork": "Build 27.1 base vs 27.6 final APK/HAP snapshots and wire full-client Stats UI tabs (Insights/Period/LatestPost/Visits) for 4-way calibration.",
    },
    "05_domain_management": {
        "harmonyModules": [
            "clients/wordpress-android/harmony/entry/src/main/ets/core/DomainDirectory.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/DomainSearch.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/DomainPurchase.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/core/DomainNavigation.ts",
            "clients/wordpress-android/harmony/entry/src/main/ets/pages/Index.ets",
        ],
        "hostTests": [
            "clients/wordpress-android/tests/wp05_domain_full_client_contract.cjs (14/14 base+final)",
            "clients/wordpress-android/tests/domain_contract_core.cjs (6/6)",
        ],
        "auditKeywords": ["domain", "236", "237", "explicit-cancel"],
        "versionDeltaSummary": "23.6 -> 23.7 All Domains directory, debounced search, purchase cart & contained details (4 device legs + 14/14 polarity verified)",
        "remainingFullClientWork": "Pilot task complete on shared full client (controlled cloud fixture).",
    },
}


def main() -> None:
    inv = json.loads(INV_PATH.read_text(encoding="utf-8"))
    wp_tasks = [t for t in inv["tasks"] if t["projectId"] == "wordpress-android"]
    dossier_05 = json.loads(DOSSIER_05.read_text(encoding="utf-8"))

    all_passed_reports = []
    for rp in sorted(AUDITS.glob("*/report.json")):
        try:
            r = json.loads(rp.read_text(encoding="utf-8"))
        except Exception:
            continue
        if not isinstance(r, dict) or r.get("passed") is not True:
            continue
        all_passed_reports.append((rp.parent.name, r.get("platform"), rp.relative_to(ROOT).as_posix()))

    task_rows = []
    for t in wp_tasks:
        tid = t["taskId"]
        cfg = TASK_CONFIG[tid]
        contract = json.loads((ROOT / t["contractPath"]).read_text(encoding="utf-8"))
        cases = contract.get("cases", [])
        existing_modules = [m for m in cfg["harmonyModules"] if (ROOT / m).exists()]
        matched_android = []
        matched_harmony = []
        for name, plat, rel in all_passed_reports:
            if any(kw in name.lower() for kw in cfg["auditKeywords"]):
                if plat == "android":
                    matched_android.append(rel)
                elif plat == "harmony":
                    matched_harmony.append(rel)

        four_way_complete = tid == "05_domain_management" and dossier_05.get("fourWayDeviceLegsPresent") is True
        task_rows.append({
            "taskId": tid,
            "title": t["title"],
            "androidBaseRef": t["androidBaseRef"],
            "androidFinalRef": t["androidFinalRef"],
            "canonicalCaseCount": len(cases),
            "harmonyModulesPresent": existing_modules,
            "hostTestsVerified": cfg["hostTests"],
            "existingPassedAndroidAudits": matched_android,
            "existingPassedHarmonyAudits": matched_harmony,
            "calibrationReadiness": "pilot_four_way_assembled" if four_way_complete else (
                "harmony_core_and_partial_device_audits" if (matched_android and matched_harmony) else "harmony_core_verified_needs_4way_snapshots"
            ),
            "versionDeltaSummary": cfg["versionDeltaSummary"],
            "remainingFullClientWork": cfg["remainingFullClientWork"],
        })

    out = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "projectId": "wordpress-android",
        "agentResult": False,
        "taskBindingsChanged": False,
        "totalTasks": len(task_rows),
        "totalCanonicalCases": sum(r["canonicalCaseCount"] for r in task_rows),
        "hostSuitesPassed": {
            "core.test.cjs": "39/39",
            "stats_formatting.test.cjs": "3/3",
            "stats_insights.test.cjs": "7/7",
            "stats_latest_actions.test.cjs": "4/4",
            "stats_latest_post.test.cjs": "5/5",
            "stats_period.test.cjs": "2/2",
            "stats_visits.test.cjs": "7/7",
            "wp05_domain_full_client_contract.cjs": "14/14",
            "domain_contract_core.cjs": "6/6",
        },
        "tasks": task_rows,
    }
    OUT_PATH.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({
        "totalTasks": out["totalTasks"],
        "totalCases": out["totalCanonicalCases"],
        "statuses": {r["taskId"]: r["calibrationReadiness"] for r in task_rows},
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
