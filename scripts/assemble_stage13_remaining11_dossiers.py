"""Stage 13: Assemble unified BENCH-01 dossiers for the remaining 11 host-core tasks and build the 38/38 dossier index."""
from __future__ import annotations

import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
if str(ROOT / "scripts") not in sys.path:
    sys.path.insert(0, str(ROOT / "scripts"))

from assemble_stage12_21tasks_dossiers import STAGE13_ELEVEN, _commit_matches, scan_all_passed_reports  # noqa: E402
from audit_38tasks_full_client_integration import TASK_AUDIT_KEYWORDS  # noqa: E402

ACCEPTED_PATH = ROOT / "accepted_tasks.json"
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


def main() -> None:
    accepted = json.loads(ACCEPTED_PATH.read_text(encoding="utf-8"))
    inv = json.loads(INV_PATH.read_text(encoding="utf-8"))
    matrix = json.loads(MATRIX_PATH.read_text(encoding="utf-8"))
    stage9 = json.loads(STAGE9_PATH.read_text(encoding="utf-8"))

    inv_map = {(r["projectId"], r["taskId"]): r for r in inv["tasks"]}
    stage9_map = {(r["projectId"], r["taskId"]): r for r in stage9["tasks"]}
    all_reports = scan_all_passed_reports()

    target_tasks = [
        t for t in matrix["tasks"]
        if (t["projectId"], t["taskId"]) in STAGE13_ELEVEN
    ]
    assert len(target_tasks) == 11, f"Expected 11 remaining tasks, got {len(target_tasks)}"

    newly_created = []
    for t in target_tasks:
        pid = t["projectId"]
        tid = t["taskId"]
        ir = inv_map[(pid, tid)]
        s9 = stage9_map[(pid, tid)]
        bref = t.get("androidBaseRef") or ""
        fref = t.get("androidFinalRef") or ""
        bcommit = ir.get("androidBaseCommit") or ""
        fcommit = ir.get("androidFinalCommit") or ""
        kws = TASK_AUDIT_KEYWORDS[(pid, tid)]

        out_name = f"bench01_{SHORT_PROJ[pid]}_{tid}.json"
        out_path = OUT_DIR / out_name
        existed = out_path.exists()

        matched_android = []
        matched_harmony = []
        matched_other = []
        legs: dict[str, list[dict]] = {
            "android_base": [],
            "android_final": [],
            "harmony_base": [],
            "harmony_final": [],
        }
        non_task_markers = (
            "-build-", "official-artifacts", "host", "jdk",
            "libsignal-", "scaffold", "review", "preflight", "contract", "component",
        )
        for rep in all_reports:
            if rep["project"] != pid:
                continue
            p_low = rep["reportPath"].lower()
            rc = rep["androidCommit"].lower()
            if not any(k in p_low for k in kws):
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
            is_full_app = rep["fullApplication"] is not False and rep["productIntegration"] is not False
            is_device_task_run = (
                is_full_app
                and rep["platform"] in ("android", "harmony")
                and not any(m in p_low for m in non_task_markers)
                and "not android device proof" not in str(rep["kind"] or "").lower()
                and "component" not in str(rep["kind"] or "").lower()
            )
            if is_device_task_run:
                base_hit = _commit_matches(rc, bcommit)
                final_hit = _commit_matches(rc, fcommit)
                if base_hit and not final_hit:
                    legs[f"{rep['platform']}_base"].append(entry)
                elif final_hit and not base_hit:
                    legs[f"{rep['platform']}_final"].append(entry)

        legs_present = sum(1 for v in legs.values() if len(v) > 0)
        leg_meta = {
            "android_base": f"{bref} ({bcommit[:8]})",
            "android_final": f"{fref} ({fcommit[:8]})",
            "harmony_base": f"{bref} ({bcommit[:8]})",
            "harmony_final": f"{fref} ({fcommit[:8]})",
        }
        missing_legs = [
            f"{lname} awaiting full-app real-emulator leg at {leg_meta[lname]}"
            for lname, lst in legs.items()
            if not lst
        ]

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
            "hostTests": [],
            "notes": (
                f"Indexed {len(matched_android)} Android and {len(matched_harmony)} Harmony passed audit report(s) plus "
                f"{s9.get('finalPassed')}/{s9.get('totalCases')} host base/final polarity contract; "
                f"{legs_present}/4 strict full-app versioned legs matched."
            ),
        }
        out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        if not existed:
            newly_created.append(out_path.relative_to(ROOT).as_posix())

    # Index and verify all 38/38 dossiers
    dossier_map = {}
    for dp in sorted(OUT_DIR.glob("bench01_*.json")):
        d = json.loads(dp.read_text(encoding="utf-8"))
        dossier_map[(d["projectId"], d["taskId"])] = (dp.relative_to(ROOT).as_posix(), d)

    index_rows = []
    for t in accepted["tasks"]:
        pid = t["projectId"]
        tid = t["taskId"]
        assert (pid, tid) in dossier_map, f"Missing bench01 dossier for {pid}/{tid}"
        rel, d = dossier_map[(pid, tid)]
        s9 = stage9_map[(pid, tid)]
        legs_cnt = d.get("legsPresentCount")
        if legs_cnt is None and d.get("fourWayDeviceLegsPresent") is True:
            legs_cnt = 4
        index_rows.append({
            "projectId": pid,
            "taskId": tid,
            "dossierPath": rel,
            "fourWayDeviceLegsPresent": bool(d.get("fourWayDeviceLegsPresent") is True),
            "legsPresentCount": int(legs_cnt or 0),
            "missingLegsCount": len(d.get("missingLegs") or []),
            "hostPolarityPassed": bool(s9.get("polarityStatus") == "verified_both_base_and_final"),
            "hostCases": f"{s9.get('finalPassed')}/{s9.get('totalCases')}",
        })

    assert len(dossier_map) == 38, f"Expected 38 dossiers, got {len(dossier_map)}"
    assert len(index_rows) == 38

    index_payload = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "totalDossiers": len(index_rows),
        "newlyCreatedCount": len(newly_created),
        "all38TasksCovered": True,
        "fourWayCompleteCount": sum(1 for r in index_rows if r["fourWayDeviceLegsPresent"]),
        "threeLegCount": sum(1 for r in index_rows if not r["fourWayDeviceLegsPresent"] and r["legsPresentCount"] == 3),
        "partialLegCount": sum(1 for r in index_rows if 0 < r["legsPresentCount"] < 3),
        "zeroLegCount": sum(1 for r in index_rows if r["legsPresentCount"] == 0),
        "newlyCreated": newly_created,
        "dossiers": index_rows,
    }
    (OUT_DIR / "stage13_all38_bench01_dossier_index.json").write_text(
        json.dumps(index_payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(json.dumps({
        "totalDossiers": index_payload["totalDossiers"],
        "newlyCreated": index_payload["newlyCreatedCount"],
        "all38TasksCovered": index_payload["all38TasksCovered"],
        "fourWayCompleteCount": index_payload["fourWayCompleteCount"],
        "threeLegCount": index_payload["threeLegCount"],
        "partialLegCount": index_payload["partialLegCount"],
        "zeroLegCount": index_payload["zeroLegCount"],
    }, indent=2))


if __name__ == "__main__":
    main()
