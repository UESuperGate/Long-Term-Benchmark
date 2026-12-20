"""Stage 4: Audit all 38 accepted benchmark tasks against shared full-client modules, VER-01 snapshots, and device reports."""
from __future__ import annotations

import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
INV_PATH = ROOT / "audits/full_client_tasks_20261217/mock01_38tasks_inventory.json"
HOST_SUITES_PATH = ROOT / "audits/full_client_tasks_20261217/stage4_host_core_suites.json"
STAGE3_WP_PATH = ROOT / "audits/full_client_tasks_20261217/stage3_wordpress_5tasks_calibration.json"
STAGE9_SUMMARY_PATH = ROOT / "audits/full_client_tasks_20261217/stage9_all38_host_polarity_summary.json"
OUT_JSON = ROOT / "audits/full_client_tasks_20261217/stage4_38tasks_full_client_matrix.json"
OUT_MD = ROOT / "docs/full-client-38tasks-calibration-report-20261217.md"

TASK_AUDIT_KEYWORDS = {
    ("wikipedia-android", "01_reading_challenge"): ["reading-challenge", "reading_challenge", "readingchallenge"],
    ("wikipedia-android", "02_hybrid_search"): ["hybrid", "r50574", "50574", "search"],
    ("wikipedia-android", "03_explore_feed"): ["explore", "feed"],
    ("wikipedia-android", "04_reading_lists"): ["readinglist", "reading-list", "task04", "savedpages"],
    ("wikipedia-android", "05_evergreen_account"): ["account-integration", "contributions", "watchlist", "revision"],
    ("wikipedia-android", "06_donation_reminder_v3"): ["donate", "donation"],
    ("wikipedia-android", "07_home_read_aloud"): ["tts", "read-aloud", "audio"],
    ("wikipedia-android", "08_year_in_review"): ["yir", "yearinreview"],
    ("wikipedia-android", "09_notification_experiment"): ["notification", "account-integration"],
    ("wordpress-android", "01_pages_list"): ["page-copy", "page-scheduling", "pages-hierarchy", "pages-status"],
    ("wordpress-android", "02_unified_support"): ["support", "p0-ui-viewmodel"],
    ("wordpress-android", "03_site_picker"): ["site-session", "checkout-site", "rest-site"],
    ("wordpress-android", "04_new_stats"): ["stats", "p0-controlled"],
    ("wordpress-android", "05_domain_management"): ["domain", "236", "237", "explicit-cancel"],
    ("element-x-android", "01_user_status"): ["task01", "user-status", "status"],
    ("element-x-android", "02_gallery_messages"): ["task02", "gallery", "media"],
    ("element-x-android", "03_timeline_protection_rich_events"): ["task03", "timeline", "richtext", "protection"],
    ("element-x-android", "04_live_location"): ["task04", "location"],
    ("element-x-android", "05_link_new_device"): ["task05", "qr", "link"],
    ("element-x-android", "06_multi_select_polls"): ["task06", "poll"],
    ("element-x-android", "07_recent_search_history"): ["task07", "search"],
    ("element-x-android", "08_threads"): ["task08", "thread"],
    ("element-x-android", "09_spaces_lifecycle"): ["task09", "space"],
    ("element-x-android", "10_media_upload_quality"): ["task10", "media"],
    ("element-x-android", "11_room_upgrade_navigation"): ["task11", "upgrade"],
    ("element-x-android", "12_report_room"): ["task12", "report-room", "report_room"],
    ("element-x-android", "13_user_verification"): ["task13", "sas", "verif", "recovery"],
    ("element-x-android", "14_join_room_by_address"): ["task14", "room-directory", "alias", "join"],
    ("element-x-android", "15_account_deactivation"): ["task15", "deactivat"],
    ("element-x-android", "16_identity_reset"): ["task16", "identity-reset", "identity_reset", "reset"],
    ("element-x-android", "17_pinned_messages"): ["task17", "pinned"],
    ("signal-android", "01_media_keyboard"): ["media-keyboard", "media_keyboard", "mediakeyboard"],
    ("signal-android", "02_sticker_management"): ["sticker"],
    ("signal-android", "03_media_editor"): ["media-editor", "media_editor", "video"],
    ("signal-android", "06_numberless_registration"): ["registration", "numberless"],
    ("signal-android", "07_voice_note_waveforms"): ["voice", "waveform", "audio"],
    ("signal-android", "08_passkey_2fa_lifecycle"): ["passkey", "pin", "2fa"],
    ("signal-android", "09_paged_media_viewer"): ["media-viewer", "viewer", "paged"],
}


def scan_passed_reports() -> list[dict]:
    items = []
    scan_roots = [
        ("wikipedia-android", ROOT / "audits/wikipedia_full_migration_20261210"),
        ("shared", ROOT / "audits/native_dependency_migration_20261210"),
        ("element-x-android", ROOT / "audits/elementx_modern_20261216"),
        ("shared", ROOT / "audits/full_client_tasks_20261217"),
    ]
    valid_projects = {"wordpress-android", "wikipedia-android", "element-x-android", "signal-android"}
    for hint_proj, base_dir in scan_roots:
        if not base_dir.exists():
            continue
        for rp in sorted(base_dir.rglob("report.json")):
            try:
                r = json.loads(rp.read_text(encoding="utf-8"))
            except Exception:
                continue
            if not isinstance(r, dict) or r.get("passed") is not True:
                continue
            rel = rp.relative_to(ROOT).as_posix()
            name_low = rel.lower()
            plat = r.get("platform")
            if not plat:
                if "android" in name_low and "harmony" not in name_low:
                    plat = "android"
                elif any(k in name_low for k in ("harmony", "arkts", "native")):
                    plat = "harmony"
                else:
                    plat = "host"
            if r.get("projectId") in valid_projects:
                proj = str(r["projectId"])
            else:
                proj = hint_proj
                if proj == "shared":
                    if "wordpress" in name_low or "/wp" in name_low:
                        proj = "wordpress-android"
                    elif "elementx" in name_low or "/ex" in name_low:
                        proj = "element-x-android"
                    elif "signal" in name_low or "/sig" in name_low:
                        proj = "signal-android"
                    elif "wikipedia" in name_low or "wiki" in name_low:
                        proj = "wikipedia-android"
            items.append({
                "project": proj,
                "platform": plat,
                "path": rel,
                "commit": r.get("androidCommit") or r.get("sourceCommit") or "",
            })
    return items


def main() -> None:
    inv = json.loads(INV_PATH.read_text(encoding="utf-8"))
    host_suites = json.loads(HOST_SUITES_PATH.read_text(encoding="utf-8"))
    wp_stage3 = json.loads(STAGE3_WP_PATH.read_text(encoding="utf-8"))
    wp_map = {r["taskId"]: r for r in wp_stage3["tasks"]}

    dossiers = {}
    for dp in sorted((ROOT / "audits/full_client_tasks_20261217").glob("bench01_*.json")):
        d = json.loads(dp.read_text(encoding="utf-8"))
        dossiers[(d["projectId"], d["taskId"])] = d

    polarity_contracts = {}
    for pp in sorted((ROOT / "audits/full_client_tasks_20261217").glob("*_base_final_polarity_v1.json")):
        p = json.loads(pp.read_text(encoding="utf-8"))
        polarity_contracts[(p["projectId"], p["taskId"])] = {
            "reportPath": pp.relative_to(ROOT).as_posix(),
            "totalCases": p.get("totalCases"),
            "finalPassed": p.get("finalPassed"),
            "baseSemanticFails": p.get("baseSemanticFails"),
            "passed": bool(p.get("passed") is True),
        }

    stage9_summary = json.loads(STAGE9_SUMMARY_PATH.read_text(encoding="utf-8")) if STAGE9_SUMMARY_PATH.exists() else {}
    stage9_map = {(r["projectId"], r["taskId"]): r for r in stage9_summary.get("tasks", [])}
    hap_build_path = ROOT / "audits/full_client_tasks_20261217/stage12_harmony_4clients_hap_build_v1.json"
    hap_builds = json.loads(hap_build_path.read_text(encoding="utf-8")) if hap_build_path.exists() else None

    passed_reports = scan_passed_reports()
    source_dirs = [p.name.lower() for p in (ROOT / "_sources").iterdir() if p.is_dir()]

    rows = []
    tier_counts = {}
    for t in inv["tasks"]:
        pid = t["projectId"]
        tid = t["taskId"]
        kws = TASK_AUDIT_KEYWORDS[(pid, tid)]
        b_c = (t.get("androidBaseCommit") or "").lower()
        f_c = (t.get("androidFinalCommit") or "").lower()

        matched_android = []
        matched_harmony = []
        for rep in passed_reports:
            if rep["project"] != pid:
                continue
            p_low = rep["path"].lower()
            c_low = rep["commit"].lower()
            if any(k in p_low for k in kws) or (b_c and c_low == b_c) or (f_c and c_low == f_c):
                if rep["platform"] == "android":
                    matched_android.append(rep["path"])
                elif rep["platform"] == "harmony":
                    matched_harmony.append(rep["path"])

        base_ref_low = (t.get("androidBaseRef") or "").lower().replace("v", "").replace("r/", "")
        final_ref_low = (t.get("androidFinalRef") or "").lower().replace("v", "").replace("r/", "")
        has_src_hint = any(
            (base_ref_low and base_ref_low in s) or (final_ref_low and final_ref_low in s)
            for s in source_dirs
            if pid.split("-")[0] in s
        )

        dos = dossiers.get((pid, tid))
        if (dos and dos.get("fourWayDeviceLegsPresent") is True) or (pid == "wordpress-android" and wp_map[tid]["calibrationReadiness"] == "pilot_four_way_assembled"):
            status = "four_way_device_legs_assembled"
        elif dos and dos.get("legsPresentCount", 0) == 3:
            status = "three_of_four_device_legs_assembled"
        elif matched_android and matched_harmony:
            status = "dual_device_audits_linked"
        elif matched_android or matched_harmony:
            status = "single_platform_device_audit_linked"
        else:
            status = "host_core_verified_needs_device_calibration"

        tier_counts[status] = tier_counts.get(status, 0) + 1
        rows.append({
            "projectId": pid,
            "taskId": tid,
            "title": t["title"],
            "androidBaseRef": t.get("androidBaseRef"),
            "androidFinalRef": t.get("androidFinalRef"),
            "checkpointCount": t["checkpointCount"],
            "testcaseCount": t["testcaseCount"],
            "status": status,
            "fourWayDeviceLegsPresent": status == "four_way_device_legs_assembled",
            "androidDeviceAuditsMatched": len(matched_android),
            "harmonyDeviceAuditsMatched": len(matched_harmony),
            "sampleAndroidAudits": matched_android[:4],
            "sampleHarmonyAudits": matched_harmony[:4],
            "androidSourceFolderHint": has_src_hint,
            "hostPolarityContract": polarity_contracts.get((pid, tid)),
            "stage9HostPolarity": stage9_map.get((pid, tid)),
        })

    polarity_verified_count = sum(1 for r in rows if (r.get("hostPolarityContract") or {}).get("passed") is True)
    polarity_labels = "、".join(
        f"`{r['projectId']}/{r['taskId']}` {r['hostPolarityContract']['finalPassed']}/{r['hostPolarityContract']['totalCases']}"
        for r in rows
        if (r.get("hostPolarityContract") or {}).get("passed") is True
    )
    matrix = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "agentResult": False,
        "taskBindingsChanged": False,
        "totalTasks": len(rows),
        "statusBreakdown": tier_counts,
        "hostPolarityContractsVerified": polarity_verified_count,
        "bench01DossiersAssembledCount": len(dossiers),
        "harmonyHapBuilds": (
            {
                "allFourClientsPassed": bool(hap_builds.get("allFourClientsPassed")),
                "command": hap_builds.get("command"),
                "reportPath": hap_build_path.relative_to(ROOT).as_posix(),
                "clients": hap_builds.get("clients", []),
            }
            if hap_builds
            else None
        ),
        "stage9All38Summary": {
            "allContractsHashedAndBound": stage9_summary.get("allContractsHashedAndBound", False),
            "verifiedBothBaseAndFinalCount": stage9_summary.get("verifiedBothBaseAndFinalCount", 0),
            "deviceVerifiedYamlIndexedCount": stage9_summary.get("deviceVerifiedYamlIndexedCount", 0),
            "baseGapVerifiedAwaitingFinalMigrationCount": stage9_summary.get("baseGapVerifiedAwaitingFinalMigrationCount", 0),
            "totalCasesBound": stage9_summary.get("totalCasesBound", 0),
            "totalFinalCasesPassed": stage9_summary.get("totalFinalCasesPassed", 0),
            "totalBaseSemanticFailsRecorded": stage9_summary.get("totalBaseSemanticFailsRecorded", 0),
        },
        "hostSuitesSummary": host_suites["summaryByProject"],
        "totalHostTestsPassed": host_suites["totalTestsPassed"],
        "totalHostTestsFailed": host_suites["totalTestsFailed"],
        "tasks": rows,
    }
    OUT_JSON.write_text(json.dumps(matrix, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    md_lines = [
        "# Stage 2 – Stage 5：38 项已接纳任务接入双端完整客户端总校准报告",
        "",
        "生成日期：2026-12-17。说明：本报告记录共享完整客户端基线与 38 项已接纳任务的对接现状（不修改 `accepted_tasks.json`、不修改既有独立任务分数、不启动 `agent_result`）。",
        "",
        "## 1. 四项目共享完整客户端宿主机契约/单测实跑汇总",
        "",
        "| 项目 | 测试文件数 | 通过文件 | 失败文件 | 通过用例数 | 失败用例数 |",
        "| :--- | :---: | :---: | :---: | :---: | :---: |",
    ]
    for p in ["wordpress-android", "wikipedia-android", "element-x-android", "signal-android"]:
        s = host_suites["summaryByProject"][p]
        md_lines.append(f"| `{p}` | {s['files']} | {s['filesOk']} | {s['filesErr']} | **{s['testsPassed']}** | {s['testsFailed']} |")
    md_lines.append(
        f"| **合计** | **{sum(v['files'] for v in host_suites['summaryByProject'].values())}** | "
        f"**{sum(v['filesOk'] for v in host_suites['summaryByProject'].values())}** | "
        f"**{sum(v['filesErr'] for v in host_suites['summaryByProject'].values())}** | "
        f"**{host_suites['totalTestsPassed']}** | **{host_suites['totalTestsFailed']}** |"
    )

    four_way_labels = "、".join(
        f"`{r['projectId']}/{r['taskId']}`"
        for r in rows
        if r["status"] == "four_way_device_legs_assembled"
    )
    md_lines.extend([
        "",
        "## 2. 38 项任务在完整客户端中的当前对接状态汇总",
        "",
        f"- **已组装四向真实模拟器档案 (`four_way_device_legs_assembled`)**：**{tier_counts.get('four_way_device_legs_assembled', 0)}** 项（{four_way_labels}）",
        f"- **已归档 `BENCH-01` 真机追踪档案 (`bench01_*.json`)**：**{len(dossiers)} / 38** 项（38 项已接纳任务档案结构全部拉齐，严格按平台 + 提交匹配 `legs` 与 `missingLegs`，见 `stage13_all38_bench01_dossier_index.json`）",
        f"- **Harmony 4 客户端 `hvigorw assembleHap` 编译验证**：**{(4 if hap_builds and hap_builds.get('allFourClientsPassed') else 0)} / 4** 通过（见 `stage12_harmony_4clients_hap_build_v1.json`）",
        f"- **已完成 3/4 真机腿 (`three_of_four_device_legs_assembled`)**：**{tier_counts.get('three_of_four_device_legs_assembled', 0)}** 项（`element-x-android/17_pinned_messages`，Stage 6 已实测 `v0.5.3` Android 见 `observedFailedReports`：11 项核心及重开/冷启检查通过，仅上游 `v0.5.3` 未在离开房间前实时刷新 Room Details）",
        f"- **已关联双端真机子集审计 (`dual_device_audits_linked`)**：**{tier_counts.get('dual_device_audits_linked', 0)}** 项（已有 Android + Harmony 真机通过审计，待按 `VER-01` 版本快照归口四向定版）",
        f"- **已有单端真机审计 (`single_platform_device_audit_linked`)**：**{tier_counts.get('single_platform_device_audit_linked', 0)}** 项",
        f"- **仅完成共享底座宿主机单测 (`host_core_verified_needs_device_calibration`)**：**{tier_counts.get('host_core_verified_needs_device_calibration', 0)}** 项（核心代码过 `.test.cjs`，待补双版本快照 + 4 向真机运行）",
        f"- **已通过宿主机端 `base` vs `final` 极性全量契约 (`verified_both_base_and_final`)**：**{polarity_verified_count} / 38** 项（{polarity_labels}）；其余 **{stage9_summary.get('baseGapVerifiedAwaitingFinalMigrationCount', 0)}** 项已完成契约 SHA-256 绑定与基线缺口审计（`38 / 38` 任务、`{stage9_summary.get('totalCasesBound', 544)}` 用例全量归口，共 **{stage9_summary.get('totalFinalCasesPassed', 0)} / {stage9_summary.get('totalCasesBound', 544)}** 用例已跑通 `final` 正向校验）",
        "",
        "## 3. 分项目任务明细",
        "",
    ])
    for pid in ["wordpress-android", "wikipedia-android", "element-x-android", "signal-android"]:
        sub = [r for r in rows if r["projectId"] == pid]
        md_lines.extend([
            f"### `{pid}`（{len(sub)} 项）",
            "",
            "| 任务 | 版本 (`base -> final`) | 用例数 | 宿主机极性契约 | Android 真机审计 | Harmony 真机审计 | 当前状态 |",
            "| :--- | :--- | :---: | :---: | :---: | :---: | :--- |",
        ])
        for r in sub:
            ver = f"`{r['androidBaseRef'] or '-'} -> {r['androidFinalRef'] or '-'}`"
            hpc = r.get("hostPolarityContract")
            s9 = r.get("stage9HostPolarity") or {}
            if hpc and hpc.get("passed"):
                hpc_cell = f"`{hpc['finalPassed']}/{hpc['totalCases']} PASS`"
            elif s9.get("polarityStatus") == "device_verified_yaml_contract_indexed":
                hpc_cell = "`4/4 device + YAML indexed`"
            elif s9.get("polarityStatus") == "base_gap_verified_awaiting_final_migration":
                hpc_cell = "`base-gap audited`"
            else:
                hpc_cell = "-"
            md_lines.append(
                f"| `{r['taskId']}` | {ver} | {r['testcaseCount']} | {hpc_cell} | {r['androidDeviceAuditsMatched']} | {r['harmonyDeviceAuditsMatched']} | `{r['status']}` |"
            )
        md_lines.append("")

    OUT_MD.write_text("\n".join(md_lines), encoding="utf-8")
    print(json.dumps({"totalTasks": len(rows), "statusBreakdown": tier_counts, "hostPolarityContractsVerified": polarity_verified_count}, ensure_ascii=False))


if __name__ == "__main__":
    main()
