#!/usr/bin/env python3
"""Summarize testcase and subtask-checkpoint pass rates across agent/calibration runs."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

import yaml

if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from ltb_checkpoints import normalize_case_status, resolve_task_checkpoints, score_checkpoints  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


def load_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def build_task_checkpoint_index(root: Path = ROOT) -> dict[tuple[str, str], list[dict[str, Any]]]:
    """Index (projectId, taskId) and ('*', taskId) -> resolved checkpoint definitions."""
    index: dict[tuple[str, str], list[dict[str, Any]]] = {}

    mp_dir = root / "benchmark_projects"
    if (mp_dir / "catalog.json").is_file():
        registry = load_json(mp_dir / "catalog.json")
        for proj in registry.get("projects", []):
            pid = proj["projectId"]
            troot = mp_dir / pid / "tasks"
            if not troot.is_dir():
                continue
            for tdir in sorted(troot.iterdir()):
                if not tdir.is_dir():
                    continue
                tjson = tdir / "task.json"
                trjson = tdir / "transitions.json"
                tmeta = load_json(tjson) if tjson.is_file() else None
                tr = load_json(trjson) if trjson.is_file() else None
                cps = resolve_task_checkpoints(tmeta, tr)
                if cps:
                    index[(pid, tdir.name)] = cps
                    index.setdefault(("*", tdir.name), cps)

    bt_dir = root / "benchmark_tasks"
    if bt_dir.is_dir():
        for tdir in sorted(bt_dir.iterdir()):
            if not tdir.is_dir() or not tdir.name[:2].isdigit():
                continue
            tjson = tdir / "task.json"
            trjson = tdir / "transitions.json"
            tmeta = load_json(tjson) if tjson.is_file() else None
            tr = load_json(trjson) if trjson.is_file() else None
            cps = resolve_task_checkpoints(tmeta, tr)
            if cps:
                index[("element-x-legacy", tdir.name)] = cps
                index.setdefault(("*", tdir.name), cps)

    st_dir = root / "state_tests"
    if st_dir.is_dir():
        for yf in sorted(st_dir.glob("elementx-state-test*.yaml")):
            yd = yaml.safe_load(yf.read_text(encoding="utf-8-sig")) or {}
            tid = str((yd.get("task") or {}).get("id") or "")
            cps = resolve_task_checkpoints(yd, yd)
            if tid and cps:
                index[("element-x-legacy", tid)] = cps
                index.setdefault(("*", tid), cps)

    return index


def discover_reports(target: Path, role: str, root: Path = ROOT) -> list[tuple[str, str, str, Path]]:
    """Return sorted [(projectId, taskId, platform, reportPath)] for a run directory or manifest."""
    found: dict[tuple[str, str, str], Path] = {}

    if target.is_file():
        manifest = load_json(target)
        for task_entry in manifest.get("tasks", []):
            pid = str(task_entry.get("projectId") or "unknown")
            tid = str(task_entry.get("taskId") or "")
            avail = task_entry.get("agentAvailability") or {}
            for platform, info in avail.items():
                if not isinstance(info, dict):
                    continue
                rep_rel = info.get("report")
                if not isinstance(rep_rel, str):
                    continue
                rep_path = root / rep_rel if not Path(rep_rel).is_absolute() else Path(rep_rel)
                if rep_path.is_file():
                    found[(pid, tid, str(platform))] = rep_path
        return [(p, t, pl, path) for (p, t, pl), path in sorted(found.items())]

    if not target.is_dir():
        raise FileNotFoundError(f"Target not found: {target}")

    for path in sorted(target.rglob(f"*-{role}.json")):
        if any(part.startswith("provider-unavailable") for part in path.parts):
            continue
        rel = path.relative_to(target)
        platform = path.stem.rsplit("-", 1)[0]
        if len(rel.parts) >= 3:
            pid, tid = rel.parts[0], rel.parts[1]
        elif len(rel.parts) == 2:
            pid, tid = "default", rel.parts[0]
        else:
            data = load_json(path)
            pid, tid = "default", str(data.get("taskId") or "")
        if platform in ("android", "arkts") and tid:
            found[(pid, tid, platform)] = path

    for path in sorted(target.rglob(f"*_{role}.json")):
        parts = path.stem.split("_")
        if len(parts) < 3 or parts[0] not in ("android", "arkts"):
            continue
        platform = parts[0]
        tid = "_".join(parts[1:-1])
        found.setdefault(("element-x-legacy", tid, platform), path)

    return [(p, t, pl, path) for (p, t, pl), path in sorted(found.items())]


def summarize_target(target: Path, role: str = "agent", root: Path = ROOT) -> dict[str, Any]:
    index = build_task_checkpoint_index(root)
    reports = discover_reports(target, role, root)

    rows: list[dict[str, Any]] = []
    totals = {
        "runs": 0,
        "casesPassed": 0,
        "casesFailed": 0,
        "casesNotScored": 0,
        "casesTotal": 0,
        "checkpointsPassed": 0,
        "checkpointsFailed": 0,
        "checkpointsNotScored": 0,
        "checkpointsTotal": 0,
    }
    by_platform: dict[str, dict[str, int]] = {}
    by_project: dict[str, dict[str, int]] = {}

    for pid, tid, platform, report_path in reports:
        data = load_json(report_path)
        task_id = str(data.get("taskId") or tid)
        cases = (data.get("semantic") or {}).get("cases")
        if not isinstance(cases, list):
            continue

        # Note: use resolved case statuses for both testcase and checkpoint tallies.
        case_passed = sum(1 for row in cases if normalize_case_status(row) == "pass")
        case_failed = sum(1 for row in cases if normalize_case_status(row) == "fail")
        case_ns = sum(1 for row in cases if normalize_case_status(row) == "not_scored")
        case_total = len(cases)

        cps = index.get((pid, task_id)) or index.get(("*", task_id))
        if cps:
            cp_summary, task_cps = score_checkpoints(cps, cases)
        else:
            cp_summary = {"passed": 0, "failed": 0, "notScored": 0, "total": 0}
            task_cps = []

        rows.append({
            "projectId": pid,
            "taskId": task_id,
            "platform": platform,
            "role": str(data.get("role") or role),
            "compilePassed": (data.get("compile") or {}).get("passed"),
            "codeGenerationPassed": (data.get("codeGeneration") or {}).get("passed"),
            "semanticTestcase": {
                "passed": case_passed,
                "failed": case_failed,
                "notScored": case_ns,
                "total": case_total,
                "rate": round(case_passed / case_total, 6) if case_total else None,
            },
            "semanticCheckpoint": {
                **cp_summary,
                "rate": round(cp_summary["passed"] / cp_summary["total"], 6) if cp_summary["total"] else None,
            },
            "taskCheckpoints": task_cps,
            "report": str(report_path),
        })

        for bucket in (
            totals,
            by_platform.setdefault(platform, dict.fromkeys(totals, 0)),
            by_project.setdefault(pid, dict.fromkeys(totals, 0)),
        ):
            bucket["runs"] += 1
            bucket["casesPassed"] += case_passed
            bucket["casesFailed"] += case_failed
            bucket["casesNotScored"] += case_ns
            bucket["casesTotal"] += case_total
            bucket["checkpointsPassed"] += cp_summary["passed"]
            bucket["checkpointsFailed"] += cp_summary["failed"]
            bucket["checkpointsNotScored"] += cp_summary["notScored"]
            bucket["checkpointsTotal"] += cp_summary["total"]

    def finalize(bucket: dict[str, int]) -> dict[str, Any]:
        ct = bucket["casesTotal"]
        cpt = bucket["checkpointsTotal"]
        return {
            "runs": bucket["runs"],
            "semanticTestcase": {
                "passed": bucket["casesPassed"],
                "failed": bucket["casesFailed"],
                "notScored": bucket["casesNotScored"],
                "total": ct,
                "rate": round(bucket["casesPassed"] / ct, 6) if ct else None,
            },
            "semanticCheckpoint": {
                "passed": bucket["checkpointsPassed"],
                "failed": bucket["checkpointsFailed"],
                "notScored": bucket["checkpointsNotScored"],
                "total": cpt,
                "rate": round(bucket["checkpointsPassed"] / cpt, 6) if cpt else None,
            },
        }

    return {
        "target": str(target),
        "role": role,
        "summary": finalize(totals),
        "platforms": {k: finalize(v) for k, v in sorted(by_platform.items())},
        "projects": {k: finalize(v) for k, v in sorted(by_project.items())},
        "rows": rows,
    }


def render_markdown(reports: list[dict[str, Any]]) -> str:
    lines = ["# Subtask Checkpoint & Testcase Summary", ""]
    for rep in reports:
        s = rep["summary"]
        tc = s["semanticTestcase"]
        cp = s["semanticCheckpoint"]
        tc_pct = f"{tc['rate'] * 100:.2f}%" if tc["rate"] is not None else "n/a"
        cp_pct = f"{cp['rate'] * 100:.2f}%" if cp["rate"] is not None else "n/a"
        lines.append(f"## Target: `{Path(rep['target']).name}` (`role={rep['role']}`, `runs={s['runs']}`)")
        lines.append("")
        lines.append(f"- **Testcases**: `{tc['passed']}/{tc['total']}` ({tc_pct}, `notScored={tc['notScored']}`)")
        lines.append(f"- **Checkpoints**: `{cp['passed']}/{cp['total']}` ({cp_pct}, `notScored={cp['notScored']}`)")
        lines.append("")
        lines.append("| Project | Task | Platform | Testcases | Checkpoints | Per-Checkpoint Breakdown |")
        lines.append("|---|---|---|---:|---:|---|")
        for r in rep["rows"]:
            rtc = r["semanticTestcase"]
            rcp = r["semanticCheckpoint"]
            breakdown = ", ".join(
                f"{c['checkpointId'].split('_', 1)[0]}:{'PASS' if c['status']=='pass' else ('NS' if c['status']=='not_scored' else 'FAIL')}({c['passedCases']}/{c['totalCases']})"
                for c in r["taskCheckpoints"]
            )
            lines.append(
                f"| `{r['projectId']}` | `{r['taskId']}` | `{r['platform']}` | "
                f"{rtc['passed']}/{rtc['total']} | {rcp['passed']}/{rcp['total']} | {breakdown} |"
            )
        lines.append("")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Compare testcase and subtask-checkpoint scores across benchmark runs.")
    parser.add_argument("targets", nargs="+", type=Path, help="Run directory or run-manifest.json paths")
    parser.add_argument("--role", default="agent", choices=("agent", "base", "final"))
    parser.add_argument("--output-json", type=Path)
    parser.add_argument("--output-md", type=Path)
    args = parser.parse_args()

    results = [summarize_target(t.resolve(), role=args.role, root=ROOT) for t in args.targets]
    md = render_markdown(results)
    if args.output_json:
        args.output_json.parent.mkdir(parents=True, exist_ok=True)
        payload = results[0] if len(results) == 1 else {"targets": results}
        args.output_json.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if args.output_md:
        args.output_md.parent.mkdir(parents=True, exist_ok=True)
        args.output_md.write_text(md, encoding="utf-8")
    else:
        print(md, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
