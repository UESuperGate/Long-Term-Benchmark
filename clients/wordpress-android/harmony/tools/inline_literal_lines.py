import re
import sys
from collections import defaultdict
from pathlib import Path

log = Path(sys.argv[1])
text = log.read_text(encoding="utf-8", errors="replace")
by_file = defaultdict(list)
for m in re.finditer(
    r"arkts-no-untyped-obj-literals.*At File: (.+?):(\d+):",
    text,
):
    by_file[m.group(1)].append(int(m.group(2)))

for path, lines in sorted(by_file.items(), key=lambda kv: -len(kv[1]))[:30]:
    rel = path.split("wordpress-hometrans-pro/")[-1]
    print(len(lines), rel, sorted(set(lines))[:8])