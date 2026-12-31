"""Move onXxx callbacks from Component({...}) args to .onXxx(...) chains (rough heuristic)."""
import re
import sys
from pathlib import Path

EVENT_PROP = re.compile(r"^\s+(on[A-Z][A-Za-z0-9]*):\s*\([^)]*\)\s*=>\s*", re.M)


def fix_file(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    if "onClose:" not in text and "onDone:" not in text and "onAdd:" not in text:
        return False
    # Only process lines where ComponentName({ includes onFoo: () =>
    pattern = re.compile(
        r"(\w+)\(\{)(.*?)(\}\)\s*)",
        re.DOTALL,
    )
    changed = False

    def repl(m: re.Match) -> str:
        nonlocal changed
        name, open_br, body, close = m.group(1), m.group(2), m.group(3), m.group(4)
        if "on" not in body or ":" not in body:
            return m.group(0)
        lines = body.split("\n")
        keep: list[str] = []
        events: list[str] = []
        i = 0
        while i < len(lines):
            line = lines[i]
            em = re.match(r"(\s*)(on[A-Z]\w*):\s*", line)
            if em:
                indent = em.group(1)
                prop = em.group(2)
                chunk = [line]
                while i + 1 < len(lines) and not re.match(r"\s*\w+:", lines[i + 1]) and lines[i + 1].strip() != "}":
                    i += 1
                    chunk.append(lines[i])
                handler = "\n".join(chunk)
                handler = re.sub(rf"^\s*{prop}:\s*", "", handler, count=1).strip().rstrip(",")
                events.append(f"{indent}.{prop}({handler})")
                changed = True
            else:
                keep.append(line)
            i += 1
        if not events:
            return m.group(0)
        new_body = "\n".join(keep).rstrip().rstrip(",")
        chains = "\n".join(events)
        return f"{name}({{{new_body}\n      }}){'' if not chains else chr(10) + chains}"

    new_text = pattern.sub(repl, text)
    if changed and new_text != text:
        path.write_text(new_text, encoding="utf-8")
        return True
    return False


if __name__ == "__main__":
    root = Path(sys.argv[1])
    targets = [
        "entry/src/main/ets/plugins/JetpackRemoteInstallPage.ets",
        "entry/src/main/ets/plugins/JetpackFullPluginInstallPage.ets",
        "entry/src/main/ets/media/MediaBrowserPage.ets",
        "entry/src/main/ets/media/MediaPickerPage.ets",
        "entry/src/main/ets/media/MediaPickerPage2.ets",
        "entry/src/main/ets/posts/PostSettingsTagsPage2.ets",
        "entry/src/main/ets/people/SubscribersAddPage.ets",
    ]
    for rel in targets:
        p = root / rel
        if p.exists() and fix_file(p):
            print("fixed", rel)