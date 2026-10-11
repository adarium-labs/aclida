#!/usr/bin/env python3
"""W3 census — item 10: compiler diagnostics of the test crate.

Parses an `alr build` log (default: /tmp/w3_test_build.log) and reports the
GCC/Ada diagnostics grouped by kind and by source file. Library sources
built as a dependency are separated from `libs/cli/tests/src`.

The interesting kinds for the test-quality review are also emitted as
file:line lists: `condition is always True`, `condition can only be False`,
`X is assigned but never read`. The style checks (-gnatyc etc.) are the
carried item; the test crate is not built with -gnatwe, so they do not stop
the build.

Run: python3 parse_style_warnings.py [logfile]
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
LOG = sys.argv[1] if len(sys.argv) > 1 else (
    os.path.join(HERE, "test_build.log")
    if os.path.exists(os.path.join(HERE, "test_build.log"))
    else "/tmp/w3_test_build.log")
OUT = os.path.join(HERE, "style_warnings.json")

# aclida_arity_tests.adb:57:09: (style) two spaces required [-gnatyc]
DIAG = re.compile(
    r"^(?P<file>[^\s][^:]*?):(?P<line>\d+):(?P<col>\d+):\s+"
    r"(?P<kind>\(style\)|warning|error|note)\s*:?\s*(?P<msg>.*)$")

TEST_MARKERS = ("tests/src/",)


def is_test(f):
    # build cwd is libs/cli/tests: test sources are bare file names
    return not f.startswith("..") and f.endswith(".adb") and \
        (f.startswith("aclida") or f.startswith("test_"))


def normalise(msg):
    m = re.search(r"\[(-gnat\w+)\]", msg)
    switch = m.group(1) if m else ""
    body = re.sub(r"\s*\[-gnat\w+\]\s*$", "", msg)
    body = re.sub(r"\d+", "N", body)
    return body.strip(), switch


def main():
    records = []
    with open(LOG, encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.strip()
            m = DIAG.match(line)
            if not m:
                continue
            f = m.group("file")
            records.append({
                "file": f,
                "line": int(m.group("line")),
                "col": int(m.group("col")),
                "sev": m.group("kind"),
                "msg": m.group("msg"),
                "is_test": is_test(f),
            })

    tests = [r for r in records if r["is_test"]]
    lib = [r for r in records if not r["is_test"]]

    kinds = Counter()
    for r in tests:
        body, switch = normalise(r["msg"])
        kinds[(r["sev"], switch, body)] += 1

    files = Counter(r["file"] for r in tests)

    # interesting per-file lists
    interesting = defaultdict(list)
    for r in tests:
        body, switch = normalise(r["msg"])
        if "condition is always True" in r["msg"]:
            interesting["always_true"].append((r["file"], r["line"]))
        elif "condition can only be False" in r["msg"]:
            interesting["can_only_be_false"].append((r["file"], r["line"]))
        elif "is assigned but never read" in r["msg"]:
            interesting["assigned_unread"].append((r["file"], r["line"]))
        elif "is not modified, could be declared constant" in r["msg"]:
            interesting["could_be_constant"].append((r["file"], r["line"]))
        elif r["sev"] == "(style)":
            interesting["style"].append((r["file"], r["line"], switch))

    print("=== test-crate diagnostics by kind ===")
    for (sev, switch, body), v in kinds.most_common():
        print(f"{v:6d}  {sev} {switch:10s} {body}")
    print(f"\ntest-crate diagnostics: {len(tests)} in {len(files)} files")
    print(f"library diagnostics (built as dependency): {len(lib)}")
    print("\n=== test files by diagnostic count ===")
    for f, n in files.most_common():
        print(f"{n:6d}  {f}")
    print("\n=== interesting hits ===")
    for k in ("always_true", "can_only_be_false", "assigned_unread"):
        print(f"-- {k}: {len(interesting[k])}")
        for f, ln in interesting[k]:
            print(f"     {f}:{ln}")

    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({
            "by_kind": {f"{sev} {sw} {b}": v for (sev, sw, b), v in kinds.items()},
            "by_file": dict(files),
            "interesting": {k: v for k, v in interesting.items()},
            "records": tests,
            "library_records": lib,
        }, fh, indent=1)
    print(f"\n-> {OUT}")


if __name__ == "__main__":
    main()
