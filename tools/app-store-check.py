"""Checks docs/APP-STORE.md against App Store Connect limits and the copy rules in CLAUDE.md.

Usage: python3 tools/app-store-check.py [path]   (exit 1 and one line per problem when something is wrong)
Each field is an HTML comment `<!-- field: <name> max=<n> -->` followed by a ```text block.
"""
import os, re, sys

DOC = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "docs", "APP-STORE.md")
REQUIRED = {"name": 30, "subtitle": 30, "promotional": 170, "keywords": 100, "description": 4000}
FIELD = re.compile(r"<!-- field: (\w+) max=(\d+) -->\s*```text\n(.*?)\n```", re.S)
# CLAUDE.md: positive, open-ended copy — no limiting words, no "no X, no Y" lists.
LIMITING = re.compile(r"\b(only|just)\b", re.I)
NO_LIST = re.compile(r"\bno \w+(?: \w+)?, no\b", re.I)


def fields(text):
    return {m.group(1): (int(m.group(2)), m.group(3)) for m in FIELD.finditer(text)}


def problems(text):
    found = fields(text)
    out = []
    for name, limit in REQUIRED.items():
        if name not in found:
            out.append(f"{name}: missing")
            continue
        declared, value = found[name]
        if declared != limit:
            out.append(f"{name}: max={declared} but App Store Connect allows {limit}")
        if len(value) > limit:
            out.append(f"{name}: {len(value)} characters, limit {limit}")
        if LIMITING.search(value):
            out.append(f"{name}: limiting word {LIMITING.search(value).group(0)!r}")
        if NO_LIST.search(value):
            out.append(f"{name}: 'no X, no Y' list {NO_LIST.search(value).group(0)!r}")
    if "keywords" in found:
        words = found["keywords"][1].split(",")
        if any(w != w.strip() or not w for w in words):
            out.append("keywords: spaces or empty entries waste characters")
        lower = [w.strip().lower() for w in words]
        dupes = sorted({w for w in lower if lower.count(w) > 1})
        if dupes:
            out.append(f"keywords: repeated {dupes}")
        title = " ".join(found.get(k, (0, ""))[1] for k in ("name", "subtitle")).lower()
        indexed = sorted(w for w in lower if re.search(rf"\b{re.escape(w)}\b", title))
        if indexed:
            out.append(f"keywords: already in name/subtitle {indexed}")
    return out


def main(argv):
    path = argv[1] if len(argv) > 1 else DOC
    with open(path, encoding="utf-8") as f:
        found = problems(f.read())
    for p in found:
        print(p)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
