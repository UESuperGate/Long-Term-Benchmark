"""Generate the complete 38-task MOCK-01 dependency and snapshot-readiness inventory."""
from __future__ import annotations

import json
import pathlib
from collections import Counter
import yaml

ROOT = pathlib.Path(__file__).resolve().parents[1]
ACCEPTED_PATH = ROOT / "accepted_tasks.json"
LOCK_PLAN_PATH = ROOT / "audits/full_client_inventory_20261210/shared-baseline-lock.plan.json"
MOCK_DECISIONS_PATH = ROOT / "docs/mock-boundary-decisions.json"
OUT_DIR = ROOT / "audits/full_client_tasks_20261217"
OUT_JSON = OUT_DIR / "mock01_38tasks_inventory.json"
OUT_MD = ROOT / "docs/full-client-38tasks-integration-plan-20261217.md"

MOCK_SERVICE_MAP = {
    "wordpress-android": {
        "controlledServices": [
            "wordpress-loopback-xmlrpc (local)",
            "wordpress-rest-auth-mock (:18799)",
            "wordpress-domain-directory/purchase mock",
            "wordpress-stats/support/site-picker controlled mock",
        ],
        "mustStayRealClient": [
            "Site/Account state machine & persistence",
            "Classic/Gutenberg editor serialization & draft cold restore",
            "Domain search debounce/generation/cart/navigation gate",
            "Pages/Stats/Support UI transitions and cache/recovery",
        ],
    },
    "wikipedia-android": {
        "controlledServices": [
            "mediawiki-1.43.13 PHP-CGI (:18765 -> device :80)",
            "readinglists / wikibase / explore-feed / yir / donate controlled fixtures",
        ],
        "mustStayRealClient": [
            "ReadingLists DB sync/conflict/export & ReadingChallenge persistence",
            "SavedPages offline cache, TTS/player, Article link/toc/find-in-page",
            "History visit recording, Notifications read/unread/offline cache",
            "Explore feed customization, Talk/Edit/Diff/Undo/Rollback UI",
        ],
    },
    "element-x-android": {
        "controlledServices": [
            "local PostgreSQL (:18768) + Dendrite (:18769) + Sync v3 (:18770)",
            "OIDC/pushrules/roomdirectory controlled Matrix mocks (:18771 / :18795)",
        ],
        "mustStayRealClient": [
            "Matrix Rust SDK crypto/Megolm/RecoveryKey/Cold session restore",
            "Timeline send/edit/react/reply/redact, media upload/voice/file",
            "Room creation, search, kick/ban/unban, polls/threads/spaces/pins",
            "Account deactivation, identity reset, presence/receipts UI",
        ],
    },
    "signal-android": {
        "controlledServices": [
            "signal-backend-mock / HTTP2 + WebSocket fixture",
            "prekey/sealed-sender/attachment CDN mock server",
        ],
        "mustStayRealClient": [
            "libsignal SignalProtocol/Session/Group/Identity crypto",
            "SQLCipher/database transitions, message queue, media keyboard/waveform",
            "PIN/safety-number/scheduled-messages/backup-restore client logic",
        ],
    },
}


def load_meta(path: pathlib.Path) -> dict:
    raw = path.read_text(encoding="utf-8")
    if path.suffix.lower() in (".yaml", ".yml") or not raw.lstrip().startswith("{"):
        return yaml.safe_load(raw) or {}
    return json.loads(raw)


def main() -> None:
    accepted = json.loads(ACCEPTED_PATH.read_text(encoding="utf-8"))
    lock_plan = json.loads(LOCK_PLAN_PATH.read_text(encoding="utf-8"))
    mock_decisions = json.loads(MOCK_DECISIONS_PATH.read_text(encoding="utf-8"))

    snap_by_key: dict[tuple[str, str], dict] = {}
    for s in lock_plan.get("snapshots", []):
        snap_by_key[(s["projectId"], s["androidCommit"])] = s

    records = []
    proj_counts = Counter()

    for t in accepted["tasks"]:
        pid = t["projectId"]
        tid = t["taskId"]
        proj_counts[pid] += 1
        meta_path = ROOT / t["metadataPath"]
        contract_path = ROOT / t["contractPath"]
        meta = load_meta(meta_path)

        base_ref = None
        base_commit = None
        final_ref = None
        final_commit = None
        title = meta.get("title") or (meta.get("task") or {}).get("title") or tid

        if "android" in meta and isinstance(meta["android"], dict):
            base_ref = meta["android"].get("baseRef")
            base_commit = meta["android"].get("baseCommit")
            final_ref = meta["android"].get("finalRef")
            final_commit = meta["android"].get("finalCommit")
        elif "source" in meta and isinstance(meta["source"], dict):
            src = meta["source"]
            b = src.get("base") or {}
            f = src.get("final") or {}
            base_ref = b.get("ref") or b.get("tag") or src.get("base_ref")
            base_commit = b.get("commit") or src.get("base_commit")
            final_ref = f.get("ref") or f.get("tag") or src.get("final_ref")
            final_commit = f.get("commit") or src.get("final_commit")

        # Fallback: inspect lock_plan consumers if commit missing in yaml
        if not base_commit or not final_commit:
            for s in lock_plan.get("snapshots", []):
                if s["projectId"] != pid:
                    continue
                for con in s.get("consumers", []):
                    if con.get("taskId") == tid:
                        if con.get("role") == "base":
                            base_commit = base_commit or s.get("androidCommit")
                            base_ref = base_ref or s.get("androidRef")
                        elif con.get("role") == "final":
                            final_commit = final_commit or s.get("androidCommit")
                            final_ref = final_ref or s.get("androidRef")

        base_snap = snap_by_key.get((pid, base_commit or ""), {})
        final_snap = snap_by_key.get((pid, final_commit or ""), {})

        harmony_client_dir = ROOT / "clients" / pid / "harmony"
        service_profile = MOCK_SERVICE_MAP[pid]

        records.append(
            {
                "projectId": pid,
                "taskId": tid,
                "title": title,
                "statusInAcceptedTasks": t.get("status"),
                "checkpointCount": t.get("checkpointCount"),
                "testcaseCount": t.get("testcaseCount"),
                "contractPath": t.get("contractPath"),
                "metadataPath": t.get("metadataPath"),
                "androidBaseRef": base_ref,
                "androidBaseCommit": base_commit,
                "androidFinalRef": final_ref,
                "androidFinalCommit": final_commit,
                "harmonyBaseSnapshotCommit": base_snap.get("harmonySnapshotCommit"),
                "harmonyFinalSnapshotCommit": final_snap.get("harmonySnapshotCommit"),
                "sharedHarmonyClientExists": harmony_client_dir.exists(),
                "fourWaySharedClientCalibrated": False,
                "mock01Boundary": service_profile,
                "integrationTarget": "shared-full-client-ver01-bench01",
            }
        )

    payload = {
        "schemaVersion": 1,
        "generatedDate": "2026-12-17",
        "purpose": "MOCK-01 38-task boundary and snapshot-readiness inventory for applying accepted tasks to shared dual-platform full clients",
        "totalTasks": len(records),
        "projectCounts": dict(proj_counts),
        "frozenPolicyPreserved": {
            "acceptedTasksModified": False,
            "agentResultStarted": False,
            "mockBoundaryRulesRef": "docs/mock-boundary-decisions.json",
            "mockBoundaryRuleCount": len(mock_decisions.get("rules", [])),
        },
        "tasks": records,
    }

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    lines = [
        "# 38 项已接纳任务接入双端完整客户端实施清单（MOCK-01 / VER-01 / BENCH-01）",
        "",
        "生成日期：2026-12-17。本文件汇总全部 **38 项**已接纳 benchmark 任务接入迁后双端共享完整客户端（`clients/<project>/`）所需的版本快照映射、受控服务边界（`MOCK-01`）及四向校准顺序。**冻结约束保持不变**：不修改 `accepted_tasks.json`、不修改既有独立任务校准成绩、不启动 `agent_result`。",
        "",
        "## 1. 总体分布与推进顺序",
        "",
        "| 顺序 | 项目 | 任务数 | 检查点 / 用例 | 首版 P0 收口进度 | 样板/批次定位 |",
        "| :---: | :--- | :---: | :---: | :---: | :--- |",
    ]
    order = [
        ("1（样板）", "wordpress-android", "89/97 (91.8%)", "任务最少、本地 XML-RPC/REST 服务最轻"),
        ("2", "wikipedia-android", "92/137 (67.2%)", "本地 MediaWiki + Echo/ReadingLists 服务成熟"),
        ("3", "element-x-android", "92/105 (87.6%)", "本地 Dendrite + Sync v3 栈成熟，跨多版本快照"),
        ("4", "signal-android", "118/124 (95.2%)", "依赖有状态 Cipher/Prekey 服务与 libsignal 原生库"),
    ]
    for idx_lbl, pid, p0_str, note in order:
        rows = [r for r in records if r["projectId"] == pid]
        cps = sum(r["checkpointCount"] or 0 for r in rows)
        tcs = sum(r["testcaseCount"] or 0 for r in rows)
        lines.append(f"| {idx_lbl} | `{pid}` | {len(rows)} | {cps} / {tcs} | {p0_str} | {note} |")

    lines.extend([
        "",
        "## 2. 四向校准准入标准（每条任务必须满足）",
        "1. **Android `base`**：在完整客户端 `base` 版本快照下运行真实 UI/状态契约断言，确认目标增量特性 **FAIL（semantic_fail）** 且基础运行正常。",
        "2. **Harmony `base`**：在完整 ArkTS `base` 版本快照下运行相同契约，与 Android `base` 失败语义对齐。",
        "3. **Android `final`**：在完整客户端 `final` 版本快照下全量用例 **PASS**，既有底座无回归。",
        "4. **Harmony `final`**：在完整 ArkTS `final` 版本快照下全量用例 **PASS**，并在同契约服务端/持久化存储独立读回验证。",
        "",
        "## 3. 全部 38 项任务映射表",
        "",
    ])

    for pid in ("wordpress-android", "wikipedia-android", "element-x-android", "signal-android"):
        rows = [r for r in records if r["projectId"] == pid]
        svc = MOCK_SERVICE_MAP[pid]
        lines.extend([
            f"### `{pid}`（{len(rows)} 项）",
            f"- **受控外部服务**：{'; '.join(svc['controlledServices'])}",
            f"- **必须保留真机执行考点**：{'; '.join(svc['mustStayRealClient'])}",
            "",
            "| 任务 ID | 标题 | Android Base Ref | Android Final Ref | 用例数 | Harmony 快照 | 四向校准 |",
            "| :--- | :--- | :--- | :--- | :---: | :---: | :---: |",
        ])
        for r in rows:
            hb = r["harmonyBaseSnapshotCommit"] or "待切出"
            hf = r["harmonyFinalSnapshotCommit"] or "待切出"
            bref = r["androidBaseRef"] or (r["androidBaseCommit"] or "")[:8]
            fref = r["androidFinalRef"] or (r["androidFinalCommit"] or "")[:8]
            lines.append(
                f"| `{r['taskId']}` | {r['title']} | `{bref}` | `{fref}` | {r['testcaseCount']} | `{hb}` / `{hf}` | 待四向验证 |"
            )
        lines.append("")

    OUT_MD.write_text("\n".join(lines), encoding="utf-8")
    print(json.dumps({"totalTasks": len(records), "projectCounts": dict(proj_counts), "json": str(OUT_JSON), "md": str(OUT_MD)}))


if __name__ == "__main__":
    main()
