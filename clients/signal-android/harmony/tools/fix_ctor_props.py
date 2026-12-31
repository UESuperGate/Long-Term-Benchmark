"""Rewrite ArkTS constructor parameter properties to explicit fields."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "entry" / "src" / "main" / "ets"

# constructor(private readonly foo: Type) { -> field + assign
CTOR_RE = re.compile(
    r"constructor\(\s*(private|public|protected)\s+(readonly\s+)?(\w+)\s*:\s*([^)]+)\)\s*\{",
    re.MULTILINE,
)


def fix_text(text: str) -> str:
    def repl(m: re.Match) -> str:
        _vis, ro, name, typ = m.group(1), m.group(2) or "", m.group(3), m.group(4).strip()
        # visibility in ArkTS classes is usually omitted for private fields
        ro_part = "readonly " if ro.strip() else ""
        return (
            f"  {ro_part}{name}: {typ};\n\n"
            f"  constructor({name}: {typ}) {{\n"
            f"    this.{name} = {name};"
        )

    return CTOR_RE.sub(repl, text)


def main() -> None:
    changed = 0
    for path in ROOT.rglob("*.ets"):
        raw = path.read_text(encoding="utf-8")
        new = fix_text(raw)
        if new != raw:
            path.write_text(new, encoding="utf-8")
            changed += 1
    print(f"updated {changed} files")


if __name__ == "__main__":
    main()