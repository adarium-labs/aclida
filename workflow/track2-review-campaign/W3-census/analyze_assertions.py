#!/usr/bin/env python3
"""W3 census — items 2, 3, 4: assertions, vacuity, exception handling.

Reads inventory.json and the raw sources. For every Test_* routine (and the
helpers it may call) it computes:

  * the number of asserts and whether the routine effectively asserts
    (directly or through a called helper that asserts),
  * vacuous / always-true assertion patterns,
  * routines with no assertion at all,
  * exception handlers that swallow (``when others => null;`` and handlers
    with neither re-raise nor assert), plus expected-exception routines whose
    begin-block does not end in ``Assert (False, ...)``.

Run: python3 analyze_assertions.py
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(HERE, "..", "..", "..", "libs", "cli", "tests", "src"))
OUT = os.path.join(HERE, "assertions.json")

ASSERT_CALL = re.compile(r"\bAssert\s*\(")
AUNIT_ASSERT = re.compile(r"AUnit\.Assertions\.")
# helpers named Check_*/Verify_*/Expect_* that are expected to assert
CHECK_HELPER = re.compile(r"\b(Check|Verify|Expect|Require|Ensure)_\w+\s*\(")
ASSUME_HELPER = re.compile(r"\b(Assume|Given|Arrange)_\w+\s*\(")

# vacuous patterns
PAT_TRUE = re.compile(r"\bAssert\s*\(\s*True\b")
PAT_TRUE_QUOTED = re.compile(r"\bAssert\s*\(\s*True\s*[,)]")
PAT_NOT_FALSE = re.compile(r"\bAssert\s*\(\s*not\s+False\b")
PAT_SELF_EQ = re.compile(r"\bAssert\s*\(\s*([A-Za-z_]\w*)\s*=\s*\1\s*[,)]")
PAT_SELF_EQ_STR = re.compile(r"\bAssert\s*\(\s*([A-Za-z_]\w*)\s*=\s*\1\b")
PAT_FALSE = re.compile(r"\bAssert\s*\(\s*False\b")


def read(p):
    with open(p, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def strip_noise(text):
    """Remove comments and string literals so keyword scans are safe."""
    out = []
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == "-" and text[i:i + 2] == "--":
            j = text.find("\n", i)
            i = n if j < 0 else j
            continue
        if c == '"':
            j = i + 1
            while j < n:
                if text[j] == '"':
                    if j + 1 < n and text[j + 1] == '"':
                        j += 2
                        continue
                    break
                j += 1
            i = j + 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def split_exception(clean):
    """Split a cleaned body into (try_part, handler_part_or_None)."""
    m = re.search(r"\bexception\b", clean)
    if not m:
        return clean, None
    return clean[:m.start()], clean[m.start():]


def main():
    inv = json.load(open(os.path.join(HERE, "inventory.json")))
    # helper name -> cleaned body (per file)
    all_routines = []
    for f in inv:
        text = read(os.path.join(SRC, f["file"]))
        file_helpers = {}
        for h in f["helpers"]:
            b = text[h["char_start"]:h["char_end"]]
            file_helpers[h["name"]] = strip_noise(b)
        for h in f["helper_test_routines"]:
            b = text[h["char_start"]:h["char_end"]]
            file_helpers[h["name"]] = strip_noise(b)
        for r in f["test_routines"]:
            b = text[r["char_start"]:r["char_end"]]
            all_routines.append({
                "file": f["file"], "name": r["name"], "line": r["start_line"],
                "clean": strip_noise(b), "raw": b,
                "is_test": True, "helpers": file_helpers})

    # fixpoint: which routines assert through a helper call
    helper_asserts = {}
    # seed with helpers containing Assert
    for r in all_routines:
        for name, body in r["helpers"].items():
            if ASSERT_CALL.search(body) or AUNIT_ASSERT.search(body):
                helper_asserts.setdefault((r["file"], name), True)
    # propagate over calls (best effort, whole file)
    changed = True
    for _ in range(6):
        if not changed:
            break
        changed = False
        for r in all_routines:
            for name, body in r["helpers"].items():
                if helper_asserts.get((r["file"], name)):
                    continue
                for m in re.finditer(r"\b([A-Za-z_]\w*)\s*(?:\(|;)", body):
                    callee = m.group(1)
                    if helper_asserts.get((r["file"], callee)):
                        helper_asserts[(r["file"], name)] = True
                        changed = True
                        break

    def asserts_via_helper(r):
        for name, body in r["helpers"].items():
            if helper_asserts.get((r["file"], name)):
                if re.search(r"\b" + re.escape(name) + r"\s*(?:\(|;)", r["clean"]):
                    return name
        return None

    no_assert = []
    vacuous = []
    exceptions = []
    counts = Counter()
    for r in all_routines:
        clean = r["clean"]
        direct = len(ASSERT_CALL.findall(clean))
        via = asserts_via_helper(r) if direct == 0 else None
        total = direct + (1 if via else 0)
        r["direct_asserts"] = direct
        r["asserts"] = total > 0
        r["via_helper"] = via

        # vacuous patterns
        hits = []
        for label, pat in (("Assert(True)", PAT_TRUE),
                           ("Assert(not False)", PAT_NOT_FALSE),
                           ("Assert(X = X)", PAT_SELF_EQ)):
            for m in pat.finditer(r["raw"]):
                hits.append((label, r["line"] + r["raw"].count("\n", 0, m.start())))
        if hits:
            vacuous.append({**{k: r[k] for k in ("file", "name", "line")}, "hits": hits})
            counts["vacuous"] += 1
        if direct == 0 and via:
            counts["asserts_only_via_helper"] += 1
        if not r["asserts"]:
            no_assert.append({k: r[k] for k in ("file", "name", "line", "direct_asserts")})
            counts["no_assert"] += 1

        # exceptions
        try_part, handler = split_exception(clean)
        if handler is not None:
            handler_has_assert = bool(ASSERT_CALL.search(handler) or AUNIT_ASSERT.search(handler))
            handler_raises = bool(re.search(r"\braise\b", handler))
            try_has_assert_false = bool(PAT_FALSE.search(try_part))
            whens = re.findall(r"\bwhen\s+([\w'.]+(?:\s*\|\s*[\w'.]+)*)\s*=>", handler)
            others_null = bool(re.search(r"\bwhen\s+others\s*=>\s*null\s*;", handler))
            exceptions.append({
                "file": r["file"], "name": r["name"], "line": r["line"],
                "whens": whens, "others_null": others_null,
                "handler_has_assert": handler_has_assert,
                "handler_raises": handler_raises,
                "try_has_assert_false": try_has_assert_false,
            })

    print(f"test routines analysed: {len(all_routines)}")
    print(f"  with an assertion (direct or via helper): {len(all_routines) - len(no_assert)}")
    print(f"  asserts only through a helper: {counts['asserts_only_via_helper']}")
    print(f"  NO assertion at all: {len(no_assert)}")
    print(f"  vacuous-pattern routines: {len(vacuous)} (~{sum(len(v['hits']) for v in vacuous)} hits)")
    print(f"  routines with an exception handler: {len(exceptions)}")
    print(f"    handler swallows (others => null): "
          f"{sum(1 for e in exceptions if e['others_null'])}")
    print(f"    handler neither asserts nor re-raises: "
          f"{sum(1 for e in exceptions if not e['handler_has_assert'] and not e['handler_raises'])}")
    suspects = [e for e in exceptions
                if not e["try_has_assert_false"] and not e["handler_has_assert"]
                and not e["handler_raises"]]
    print(f"    expected-exception suspects (no Assert(False) after the call): "
          f"{len(suspects)}")

    print("\n=== routines with NO assertion ===")
    for r in no_assert:
        print(f"  {r['file']}:{r['line']} {r['name']}")
    print("\n=== exception handlers (swallowing / expected-exception suspects) ===")
    for e in exceptions:
        flags = []
        if e["others_null"]:
            flags.append("others=>null")
        if not e["handler_has_assert"] and not e["handler_raises"]:
            flags.append("silent-handler")
        if not e["try_has_assert_false"] and not e["handler_has_assert"] and not e["handler_raises"]:
            flags.append("expected-exception-suspect")
        if flags:
            print(f"  {e['file']}:{e['line']} {e['name']} whens={e['whens']}: {', '.join(flags)}")
    print("\n=== vacuous assertions ===")
    for v in vacuous:
        locs = ", ".join(f"{lab}@{ln}" for lab, ln in v["hits"])
        print(f"  {v['file']}:{v['line']} {v['name']}: {locs}")

    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"no_assert": no_assert, "vacuous": vacuous,
                   "exceptions": exceptions,
                   "expected_exception_suspects": suspects,
                   "asserts_only_via_helper": counts["asserts_only_via_helper"]},
                  fh, indent=1)
    print(f"\n-> {OUT}")


if __name__ == "__main__":
    main()
