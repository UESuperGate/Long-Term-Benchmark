from __future__ import annotations

import sys
from pathlib import Path

import yaml

if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from ltb_checkpoints import validate_checkpoints  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
STATE_TEST_DIR = ROOT / "state_tests"
REQUIRED_TOP_LEVEL_KEYS = (
    "version:",
    "task:",
    "source:",
    "platform_bindings:",
    "state_dimensions:",
    "checkpoints:",
    "cases:",
)


def get_case_ids(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    return [
        line.strip().removeprefix("- id:").strip()
        for line in text.splitlines()
        if line.startswith("  - id:")
    ]


def validate_file(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    errors: list[str] = []

    for key in REQUIRED_TOP_LEVEL_KEYS:
        if f"\n{key}" not in f"\n{text}":
            errors.append(f"missing top-level key {key}")

    case_ids = get_case_ids(path)
    if not case_ids:
        errors.append("missing cases")

    duplicates = sorted({case_id for case_id in case_ids if case_ids.count(case_id) > 1})
    if duplicates:
        errors.append(f"duplicate case ids: {', '.join(duplicates)}")

    if "platform_bindings:\n  android:" not in text or "\n  arkts:" not in text:
        errors.append("missing android/arkts platform bindings")

    parsed = yaml.safe_load(text)
    if not isinstance(parsed, dict):
        errors.append("YAML root must be a mapping")
        return errors
    yaml_cases = parsed.get("cases") or []
    yaml_case_ids = [str(c.get("id")) for c in yaml_cases if isinstance(c, dict) and c.get("id")]
    case_cp_map = {str(c["id"]): c.get("checkpoint_id") for c in yaml_cases if isinstance(c, dict) and c.get("id")}
    errors.extend(
        validate_checkpoints(
            parsed.get("checkpoints"),
            yaml_case_ids,
            case_checkpoint_map=case_cp_map,
            prefix=path.name,
            id_key="id",
            case_ids_key="case_ids",
        )
    )

    return errors


def main() -> int:
    files = sorted(STATE_TEST_DIR.glob("elementx-state-test*.yaml"))
    if len(files) != 5:
        print(f"expected 5 state-test YAML files, found {len(files)}", file=sys.stderr)
        return 1

    failed = False
    for path in files:
        errors = validate_file(path)
        if errors:
            failed = True
            print(f"{path.name}: FAIL")
            for error in errors:
                print(f"  - {error}")
        else:
            print(f"{path.name}: OK ({len(get_case_ids(path))} cases)")

    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
