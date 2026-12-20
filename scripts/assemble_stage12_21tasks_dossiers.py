"""Stage 12: Assemble auditable BENCH-01 calibration dossiers for all 21 dual/single-device-audited tasks."""
from __future__ import annotations

import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
if str(ROOT / "scripts") not in sys.path:
    sys.path.insert(0, str(ROOT / "scripts"))

from audit_38tasks_full_client_integration import TASK_AUDIT_KEYWORDS  # noqa: E402

INV_PATH = ROOT / "audits/full_client_tasks_20261217/mock01_38tasks_inventory.json"
MATRIX_PATH = ROOT / "audits/full_client_tasks_20261217/stage4_38tasks_full_client_matrix.json"
STAGE9_PATH = ROOT / "audits/full_client_tasks_20261217/stage9_all38_host_polarity_summary.json"
OUT_DIR = ROOT / "audits/full_client_tasks_20261217"

SHORT_PROJ = {
    "wordpress-android": "wp",
    "wikipedia-android": "wiki",
    "element-x-android": "ex",
    "signal-android": "sig",
}

SCAN_ROOTS = [
    ("wikipedia-android", ROOT / "audits/wikipedia_full_migration_20261210"),
    ("shared", ROOT / "audits/native_dependency_migration_20261210"),
    ("element-x-android", ROOT / "audits/elementx_modern_20261216"),
    ("shared", ROOT / "audits/full_client_tasks_20261217"),
]

VALID_PROJECTS = {
    "wordpress-android",
    "wikipedia-android",
    "element-x-android",
    "signal-android",
}

PRESERVED_PREBUILT_SIX = {
    ("wordpress-android", "05_domain_management"),
    ("wikipedia-android", "04_reading_lists"),
    ("element-x-android", "05_link_new_device"),
    ("element-x-android", "15_account_deactivation"),
    ("element-x-android", "16_identity_reset"),
    ("element-x-android", "17_pinned_messages"),
}

STAGE13_ELEVEN = {
    ("element-x-android", "04_live_location"),
    ("element-x-android", "06_multi_select_polls"),
    ("element-x-android", "07_recent_search_history"),
    ("element-x-android", "08_threads"),
    ("element-x-android", "09_spaces_lifecycle"),
    ("element-x-android", "11_room_upgrade_navigation"),
    ("element-x-android", "12_report_room"),
    ("element-x-android", "14_join_room_by_address"),
    ("signal-android", "03_media_editor"),
    ("signal-android", "09_paged_media_viewer"),
    ("wikipedia-android", "07_home_read_aloud"),
}


def _extract_sha(r: dict) -> str | None:
    arts = r.get("artifacts")
    art_sha = arts[0].get("sha256") if isinstance(arts, list) and arts and isinstance(arts[0], dict) else None
    return (
        r.get("artifactSha256")
        or r.get("apkSha256")
        or r.get("hapSha256")
        or (r.get("artifact") or {}).get("sha256")
        or art_sha
    )


def _infer_platform(rel: str, r: dict) -> str:
    plat = r.get("platform")
    if isinstance(plat, str) and plat.lower() in ("android", "harmony"):
        return plat.lower()
    low = rel.lower()
    if "android" in low and "harmony" not in low:
        return "android"
    if any(k in low for k in ("harmony", "arkts", "native")):
        return "harmony"
    return str(plat or "host").lower()


def _infer_project(hint_proj: str, rel: str, r: dict | None = None) -> str:
    if isinstance(r, dict) and r.get("projectId") in VALID_PROJECTS:
        return str(r["projectId"])
    if hint_proj != "shared":
        return hint_proj
    low = rel.lower()
    if "wordpress" in low or "/wp" in low:
        return "wordpress-android"
    if "elementx" in low or "/ex" in low:
        return "element-x-android"
    if "signal" in low or "libsignal" in low or "/sig" in low:
        return "signal-android"
    if "wikipedia" in low or "wiki" in low:
        return "wikipedia-android"
    return "shared"


def scan_all_passed_reports() -> list[dict]:
    reports = []
    for hint_proj, base_dir in SCAN_ROOTS:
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
            reports.append({
                "reportPath": rel,
                "project": _infer_project(hint_proj, rel, r),
                "platform": _infer_platform(rel, r),
                "passed": True,
                "androidCommit": str(r.get("androidCommit") or r.get("sourceCommit") or r.get("commit") or ""),
                "artifactSha256": _extract_sha(r),
                "fullApplication": r.get("fullApplication"),
                "productIntegration": r.get("productIntegration"),
                "kind": r.get("kind"),
            })
    return reports


def _commit_matches(rep_commit: str, target_commit: str) -> bool:
    if not rep_commit or not target_commit:
        return False
    rc = rep_commit.lower()
    tc = target_commit.lower()[:8]
    return rc.startswith(tc) or tc.startswith(rc[:8])


def main() -> None:
    inv = json.loads(INV_PATH.read_text(encoding="utf-8"))
    matrix = json.loads(MATRIX_PATH.read_text(encoding="utf-8"))
    stage9 = json.loads(STAGE9_PATH.read_text(encoding="utf-8"))

    inv_map = {(r["projectId"], r["taskId"]): r for r in inv["tasks"]}
    stage9_map = {(r["projectId"], r["taskId"]): r for r in stage9["tasks"]}

    all_reports = scan_all_passed_reports()
    target_tasks = [
        t for t in matrix["tasks"]
        if (t["projectId"], t["taskId"]) not in PRESERVED_PREBUILT_SIX
        and (t["projectId"], t["taskId"]) not in STAGE13_ELEVEN
    ]

    summary_rows = []
    for t in target_tasks:
        pid = t["projectId"]
        tid = t["taskId"]
        ir = inv_map[(pid, tid)]
        s9 = stage9_map[(pid, tid)]
        bref = t.get("androidBaseRef") or ""
        fref = t.get("androidFinalRef") or ""
        bcommit = (ir.get("androidBaseCommit") or "")
        fcommit = (ir.get("androidFinalCommit") or "")
        kws = TASK_AUDIT_KEYWORDS[(pid, tid)]

        matched_android = []
        matched_harmony = []
        matched_other = []
        legs: dict[str, list[dict]] = {
            "android_base": [],
            "android_final": [],
            "harmony_base": [],
            "harmony_final": [],
        }

        for rep in all_reports:
            if rep["project"] != pid:
                continue
            p_low = rep["reportPath"].lower()
            rc = rep["androidCommit"].lower()
            kw_hit = any(k in p_low for k in kws)
            base_hit = _commit_matches(rc, bcommit)
            final_hit = _commit_matches(rc, fcommit)
            if not (kw_hit or base_hit or final_hit):
                continue

            entry = {
                "reportPath": rep["reportPath"],
                "passed": True,
                "platform": rep["platform"],
                "androidCommit": rep["androidCommit"] or None,
                "artifactSha256": rep["artifactSha256"],
                "fullApplication": rep["fullApplication"],
                "kind": rep["kind"],
            }
            if rep["platform"] == "android":
                matched_android.append(entry)
            elif rep["platform"] == "harmony":
                matched_harmony.append(entry)
            else:
                matched_other.append(entry)

            # Only admit a leg into strict 4-way tracking if:
            # 1) task keyword matches path (never mis-attribute another task's commit-sharing report),
            # 2) genuine device/UI audit (exclude build-only, host/JDK, libsignal ABI, preflight, review, scaffold, or component-only probes),
            # 3) exact platform (android or harmony) and exact base/final commit match.
            is_full_app = rep["fullApplication"] is not False and rep["productIntegration"] is not False
            non_task_markers = (
                "-build-",
                "official-artifacts",
                "host",
                "jdk",
                "libsignal-",
                "scaffold",
                "review",
                "preflight",
                "contract",
                "component",
            )
            is_device_task_run = (
                kw_hit
                and is_full_app
                and rep["platform"] in ("android", "harmony")
                and not any(m in p_low for m in non_task_markers)
                and "not android device proof" not in str(rep["kind"] or "").lower()
                and "component" not in str(rep["kind"] or "").lower()
            )
            if is_device_task_run:
                if base_hit and not final_hit:
                    legs[f"{rep['platform']}_base"].append(entry)
                elif final_hit and not base_hit:
                    legs[f"{rep['platform']}_final"].append(entry)

        # Preserve componentAndModernEvidence if bench01_sig_07 already existed
        out_name = f"bench01_{SHORT_PROJ[pid]}_{tid}.json"
        out_path = OUT_DIR / out_name
        existing = json.loads(out_path.read_text(encoding="utf-8")) if out_path.exists() else {}

        if pid == "signal-android" and tid == "07_voice_note_waveforms":
            # Exclude Stage 5 component/null fullApplication probes while admitting verified fullApplication=True emulator runs
            legs = {k: [e for e in v if e.get("fullApplication") is True] for k, v in legs.items()}

        legs_present = sum(1 for v in legs.values() if len(v) > 0)
        missing_legs = []
        leg_meta = {
            "android_base": f"{bref} ({bcommit[:8]})",
            "android_final": f"{fref} ({fcommit[:8]})",
            "harmony_base": f"{bref} ({bcommit[:8]})",
            "harmony_final": f"{fref} ({fcommit[:8]})",
        }
        for lname, lst in legs.items():
            if not lst:
                missing_legs.append(f"{lname} awaiting full-app real-emulator leg at {leg_meta[lname]}")

        payload = {
            "schemaVersion": 1,
            "generatedDate": "2026-12-17",
            "agentResult": False,
            "taskBindingsChanged": False,
            "fullClientParity": False,
            "projectId": pid,
            "taskId": tid,
            "priorStatus": t["status"],
            "androidRefs": {"base": bref, "final": fref},
            "androidCommits": {"base": bcommit[:8], "final": fcommit[:8]},
            "fourWayDeviceLegsPresent": legs_present == 4,
            "legsPresentCount": legs_present,
            "missingLegs": missing_legs,
            "legs": legs,
            "linkedDeviceAudits": {
                "androidCount": len(matched_android),
                "harmonyCount": len(matched_harmony),
                "otherCount": len(matched_other),
                "android": matched_android,
                "harmony": matched_harmony,
            },
            "hostPolarityContract": {
                "reportPath": s9.get("reportPath"),
                "polarityStatus": s9.get("polarityStatus"),
                "totalCases": s9.get("totalCases"),
                "finalPassed": s9.get("finalPassed"),
                "baseSemanticFails": s9.get("baseSemanticFails"),
            },
            "hostTests": existing.get("hostTests") or [],
            "notes": existing.get("notes") or (
                f"Indexed {len(matched_android)} Android and {len(matched_harmony)} Harmony passed audit report(s) plus "
                f"{s9.get('finalPassed')}/{s9.get('totalCases')} host base/final polarity contract; "
                f"{legs_present}/4 strict full-app versioned legs matched."
            ),
        }
        if "componentAndModernEvidence" in existing:
            payload["componentAndModernEvidence"] = existing["componentAndModernEvidence"]

        out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        summary_rows.append({
            "projectId": pid,
            "taskId": tid,
            "dossier": out_path.relative_to(ROOT).as_posix(),
            "priorStatus": t["status"],
            "legsPresentCount": legs_present,
            "fourWayDeviceLegsPresent": legs_present == 4,
            "androidLinked": len(matched_android),
            "harmonyLinked": len(matched_harmony),
            "hostPolarity": f"{s9.get('finalPassed')}/{s9.get('totalCases')}",
        })

    summary_payload = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "tasksProcessed": len(summary_rows),
        "fourWayCompletedCount": sum(1 for r in summary_rows if r["fourWayDeviceLegsPresent"]),
        "partialVersionedLegsCount": sum(1 for r in summary_rows if r["legsPresentCount"] > 0),
        "tasks": summary_rows,
    }
    (OUT_DIR / "stage12_21tasks_dossier_summary.json").write_text(
        json.dumps(summary_payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(json.dumps({
        "tasksProcessed": summary_payload["tasksProcessed"],
        "fourWayCompletedCount": summary_payload["fourWayCompletedCount"],
        "partialVersionedLegsCount": summary_payload["partialVersionedLegsCount"],
        "byLegsCount": {
            str(k): sum(1 for r in summary_rows if r["legsPresentCount"] == k)
            for k in range(5)
        },
    }, indent=2))


if __name__ == "__main__":
    main()
