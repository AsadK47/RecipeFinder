#!/usr/bin/env python3
"""Keep the two files every agent run reads, WORK.md and BACKLOG.md, under a set size.

Run from the repo root:
  python3 tools/handoff-size.py            exit 1 and one line per file over its cap (Script tests)
  python3 tools/handoff-size.py --rotate   move old BACKLOG Log lines, unchanged, to their week in docs/LOG.md

--rotate moves Log lines older than 3 days, and newer ones (oldest first) while BACKLOG.md is over ROTATE_TO, but
always leaves KEEP_LINES. It never edits or drops a line. WORK.md is pruned by hand: what to keep there needs judgement.
"""
import datetime, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KB = 1024
CAPS = {"WORK.md": 20 * KB, "BACKLOG.md": 160 * KB}
ROTATE_TO = 140 * KB   # below the cap, so a day of runs fits before the next rotation has to bite
KEEP_DAYS, KEEP_LINES = 3, 5
ADVICE = {
    "WORK.md": "drop ✅ lines that have their Log line and all but the newest 3 Next action entries",
    "BACKLOG.md": "run python3 tools/handoff-size.py --rotate, then move long Inbox lines to docs/INBOX-EDGES.md",
}
ENTRY = re.compile(r"^- (\d{4}-\d\d-\d\d) ")
WEEK = re.compile(r"^## Week of (\d{4}-\d\d-\d\d)\s*$")


def size(text):
    return len(text.encode("utf-8"))


def problems(texts):
    """One line for each file in {name: text} that is over its cap."""
    return [f"{name} is {size(texts[name]) / KB:.0f} KB, over its {cap // KB} KB cap: {ADVICE[name]}"
            for name, cap in CAPS.items() if size(texts[name]) > cap]


def split_log(backlog):
    """(everything up to the first Log entry, [(date, entry text)]). An entry keeps the lines that follow it."""
    lines = backlog.splitlines(keepends=True)
    heads = [i for i, line in enumerate(lines) if line.rstrip() == "## Log"]
    if len(heads) != 1:
        raise ValueError(f"BACKLOG.md has {len(heads)} '## Log' headings, expected 1")
    if any(line.startswith("## ") for line in lines[heads[0] + 1:]):
        raise ValueError("BACKLOG.md has a section after '## Log', which must come last")
    first = next((i for i in range(heads[0], len(lines)) if ENTRY.match(lines[i])), len(lines))
    entries = []
    for line in lines[first:]:
        match = ENTRY.match(line)
        if match:
            try:
                day = datetime.date.fromisoformat(match.group(1))
            except ValueError as error:
                raise ValueError(f"BACKLOG.md Log line has no such date: {line[:60].rstrip()}") from error
            entries.append((day, line))
        else:
            entries[-1] = (entries[-1][0], entries[-1][1] + line)
    return "".join(lines[:first]), entries


def rotate(backlog, log, today, limit=ROTATE_TO):
    """(new BACKLOG.md, new docs/LOG.md, lines moved)."""
    head, entries = split_log(backlog)
    if not entries:
        return backlog, log, 0
    # A last entry with no newline would run into the next heading once moved.
    entries = [(day, text if text.endswith("\n") else text + "\n") for day, text in entries]
    # Counted from today, not from the newest line: one mistyped future date would age every other line at once.
    oldest_kept = today - datetime.timedelta(days=KEEP_DAYS - 1)
    keep, moved = list(entries), []
    total = size(head) + sum(size(text) for _, text in keep)
    while len(keep) > KEEP_LINES:
        last = min(range(len(keep)), key=lambda i: (keep[i][0], -i))   # the oldest day, lowest in the list
        if total <= limit and keep[last][0] >= oldest_kept:
            break
        total -= size(keep[last][1])
        moved.append(keep.pop(last))
    order = {id(entry): i for i, entry in enumerate(entries)}
    moved.sort(key=lambda entry: order[id(entry)])
    return head + "".join(text for _, text in keep), insert(log, moved), len(moved)


def insert(log, moved):
    """Put each entry at the top of its week, newest week first, adding the week's heading when it is new."""
    weeks = {}
    for day, text in moved:
        weeks.setdefault(day - datetime.timedelta(days=day.weekday()), []).append(text.rstrip("\n") + "\n")
    lines = log.splitlines(keepends=True)
    for monday, texts in sorted(weeks.items()):
        found = [(i, datetime.date.fromisoformat(WEEK.match(line).group(1)))
                 for i, line in enumerate(lines) if WEEK.match(line)]
        same = [i for i, week in found if week == monday]
        if same:
            lines[same[0] + 1:same[0] + 1] = texts
            continue
        at = next((i for i, week in found if week < monday), len(lines))
        if at == len(lines) and lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        lines[at:at] = [f"## Week of {monday.isoformat()}\n", *texts, "\n"]
    return "".join(lines)


def read(name):
    with open(os.path.join(ROOT, name), encoding="utf-8") as file:
        return file.read()


def main(args):
    if args == ["--rotate"]:
        backlog, log, moved = rotate(read("BACKLOG.md"), read("docs/LOG.md"),
                                     datetime.datetime.now(datetime.timezone.utc).date())
        if moved:
            # LOG.md first: a stop in between leaves a line twice, never lost.
            for name, text in (("docs/LOG.md", log), ("BACKLOG.md", backlog)):
                with open(os.path.join(ROOT, name), "w", encoding="utf-8") as file:
                    file.write(text)
        print(f"moved {moved} Log lines to docs/LOG.md; BACKLOG.md is {size(backlog) / KB:.0f} KB")
    elif args:
        print(__doc__, file=sys.stderr)
        return 2
    found = problems({name: read(name) for name in CAPS})
    print("\n".join(found) or "WORK.md and BACKLOG.md are within their caps")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
