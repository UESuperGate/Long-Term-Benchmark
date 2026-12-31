"""Add explicit interface-typed locals before simple return { ... } in selected patterns."""
from __future__ import annotations

import re
import sys
from pathlib import Path

# Map interface name -> file path relative to entry/src/main/ets (optional filter)
INTERFACES_IN_FILE: dict[str, list[str]] = {
    "MediaBrowserPageResult": ["media/service/MediaStoreService.ets"],
    "ThemeSyncResult": ["themes/repository/ThemeRepository.ets"],
    "SitePluginsFetchResult": ["plugins/data/WpPluginNetworkClient.ets"],
    "CommentsPageResult": ["comments/data/CommentsRepository.ets"],
    "OkErrorResult": ["media/service/MediaStoreService.ets"],
}

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("entry/src/main/ets")


def patch_file(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    original = text
    # return { items: ... } when MediaBrowserPageResult exists in file
    if "MediaBrowserPageResult" in text:
        text = re.sub(
            r"return (\{ items: [^\n]+\n\s*emptyState: [^\n]+\n\s*canLoadMore: [^\n]+\s*\});",
            r"const pageResult: MediaBrowserPageResult = \1;\n      return pageResult;",
            text,
            flags=re.M,
        )
        text = re.sub(
            r"return (\{ items: [^;]+; emptyState: [^;]+; canLoadMore: [^}]+\});",
            r"const pageResult: MediaBrowserPageResult = \1;\n      return pageResult;",
            text,
        )
    if path.name == "MediaStoreService.ets" and "OkErrorResult" not in text:
        text = text.replace(
            "export interface MediaBrowserPageResult {",
            "export interface OkErrorResult {\n  ok: boolean;\n  error?: string;\n}\n\nexport interface MediaBrowserPageResult {",
            1,
        )
        text = re.sub(
            r"return \{ ok: (true|false)(?:, error: ([^}]+))?\s*\};",
            lambda m: f"const okResult: OkErrorResult = {{ ok: {m.group(1)}"
            + (f", error: {m.group(2)}" if m.group(2) else "")
            + " };\n    return okResult;",
            text,
        )
    if text != original:
        path.write_text(text, encoding="utf-8")
        return True
    return False


if __name__ == "__main__":
    base = ROOT
    n = 0
    for p in base.rglob("*.ets"):
        if patch_file(p):
            print("patched", p.relative_to(base))
            n += 1
    print("done", n)