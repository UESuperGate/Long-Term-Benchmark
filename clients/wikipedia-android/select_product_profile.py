#!/usr/bin/env python3
"""Select Wikipedia Harmony product profile (first_version | later_ref).

Rewrites ProductProfileConfig.ts PRODUCT_PROFILE_ID so the next HAP build and
Runtime/Index gates use the chosen surface. Does not start VER-01 or rebind tasks.

Usage:
  python clients/wikipedia-android/select_product_profile.py
  python clients/wikipedia-android/select_product_profile.py --print
  python clients/wikipedia-android/select_product_profile.py first_version
  python clients/wikipedia-android/select_product_profile.py later_ref
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CONFIG = ROOT / "harmony" / "entry" / "src" / "main" / "ets" / "core" / "ProductProfileConfig.ts"
VALID = ("first_version", "later_ref", "task04_base", "task04_final")


def current_profile(text: str) -> str:
    match = re.search(r"PRODUCT_PROFILE_ID:\s*ProductProfileId\s*=\s*'([^']+)'", text)
    return match.group(1) if match else "(unknown)"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, help='Isolated product project; defaults to canonical harmony directory')
    parser.add_argument(
        "profile",
        nargs="?",
        choices=VALID,
        help="first_version = r/50566 lock; later_ref = version-spread development",
    )
    parser.add_argument(
        "--print",
        action="store_true",
        help="Print current profile without changing the file",
    )
    args = parser.parse_args()
    config = args.project.resolve() / 'entry/src/main/ets/core/ProductProfileConfig.ts' if args.project else CONFIG
    text = config.read_text(encoding="utf-8")
    current = current_profile(text)
    if args.print or not args.profile:
        print(current)
        return 0
    if current == args.profile:
        print(f"already {args.profile}: {CONFIG}")
        return 0
    updated, count = re.subn(
        r"(PRODUCT_PROFILE_ID:\s*ProductProfileId\s*=\s*')([^']+)(')",
        rf"\g<1>{args.profile}\g<3>",
        text,
        count=1,
    )
    if count != 1:
        print("failed to rewrite PRODUCT_PROFILE_ID in", CONFIG, file=sys.stderr)
        return 1
    config.write_text(updated, encoding="utf-8", newline="\n")
    print(f"{current} -> {args.profile}: {config}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
