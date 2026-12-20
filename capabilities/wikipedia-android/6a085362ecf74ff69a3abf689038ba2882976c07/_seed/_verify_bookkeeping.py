#!/usr/bin/env python3
from __future__ import annotations

import json
from pathlib import Path

CAP = Path(__file__).resolve().parents[1]
AUD = CAP.parents[2] / "audits/wikipedia_full_migration_20261210"

batch = json.loads((CAP / "batch-summary.json").read_text(encoding="utf-8"))
print("TOTALS", json.dumps(batch["totals"], indent=2))

checks = [
    ("app/theme", "theme.advanced.font-images-focus-persist"),
    ("app/theme", "theme.android-counterpart-matrix"),
    ("app/settings", "settings.theme-textsize-download.persist"),
    ("app/talk", "talk.subscription.full"),
    ("app/watchlist", "watch.mutate.watch-unwatch-server"),
    ("app/watchlist", "watchlist.authenticated-integration-matrix"),
    ("app/places", "places.provider.visual-parity-matrix"),
    ("app/diff", "diff.list.paginate-and-view"),
    ("app/edit", "edit.section.source-draft-preview"),
    ("app/page", "page.reader.a11y-rtl-font-matrix"),
    ("app/bridge", "bridge.residual.android-todos-matrix"),
]
for unit, bid in checks:
    j = json.loads((CAP.joinpath(*unit.split("/")) / "evidence.json").read_text(encoding="utf-8"))
    for s in j["scenarios"]:
        if s["behaviorId"] == bid:
            print(
                f"{bid}: {s['status']} a={len(s['androidReportPaths'])} h={len(s['harmonyReportPaths'])}"
            )

print("android logout report", (AUD / "android-logout-isolation-dual-v1/report.json").is_file())

gap_path = CAP / "_seed/_gap_ranking_20261214.json"
print("gap exists", gap_path.is_file())
if gap_path.is_file():
    gap = json.loads(gap_path.read_text(encoding="utf-8"))
    print("top8:")
    for i, row in enumerate(gap["top8NextDeviceBatches"], 1):
        print(i, row)
    print("pureUnverified count", gap["pureUnverifiedDomainCount"])
    print("harmonyOnlyNoDual count", gap["harmonyOnlyNoDualDomainCount"])
else:
    out = CAP / "_seed/_gap_ranking_20261214.out.json"
    print("out exists", out.is_file())
    if out.is_file():
        print(out.read_text(encoding="utf-8")[:3000])
