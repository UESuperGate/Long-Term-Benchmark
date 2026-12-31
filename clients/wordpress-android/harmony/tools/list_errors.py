import re
import sys
from collections import Counter

log = sys.argv[1]
text = open(log, encoding="utf-8", errors="replace").read()
files = Counter()
for b in re.split(r"\d+ ERROR:", text)[1:]:
    em = re.search(r"Error Message: ([^\n]+)", b)
    fm = re.search(r"At File: (.+?):(\d+):", b)
    if em and fm:
        rel = fm.group(1).replace("\\", "/").split("wordpress-hometrans-pro/")[-1]
        files[(rel, int(fm.group(2)), em.group(1).split(" (")[0])] += 1

for (rel, line, msg), _ in sorted(files.items(), key=lambda x: (-files[x[0]], x[0][0]))[:80]:
    print(f"{rel}:{line} {msg[:100]}")
print("TOTAL", sum(files.values()))