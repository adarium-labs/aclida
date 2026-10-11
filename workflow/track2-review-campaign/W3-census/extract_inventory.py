#!/usr/bin/env python3
"""W3 census — item 1/6: extract the test-routine inventory.

Reads libs/cli/tests/src/*.adb and emits inventory.json with, per file:
  - line count
  - test-case types (type X_Test is new ...Test_Case)
  - Register_Tests -> Add_Routine registrations (routine name, line)
  - Suite function -> Add_Test (new X)
  - every "procedure Test_*" declaration and body (body range for analysis)
  - helper subprograms (non Test_*) declared in the file

Registration is matched structurally (Add_Routine argument lists) rather
than by line so multi-line calls are counted once.

Run: python3 extract_inventory.py
"""
import json
import os
import re
import sys

SRC = os.path.join(os.path.dirname(__file__), "..", "..", "..",
                   "libs", "cli", "tests", "src")
SRC = os.path.abspath(SRC)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "inventory.json")

ROUTINE_HEAD = re.compile(
    r"^[ \t]*(?:overriding\s+)?procedure\s+([A-Za-z_]\w*)\b", re.M)
END_RE = re.compile(r"^[ \t]*end\s+([A-Za-z_]\w*)\s*;", re.M)
ADD_ROUTINE_ACCESS = re.compile(r"([A-Za-z_]\w*)'Access")
TYPE_CASE = re.compile(
    r"^[ \t]*type\s+([A-Za-z_]\w*)\s+is\s+new\s+AUnit\.Test_Cases", re.M)
FUNC_SUITE = re.compile(
    r"^[ \t]*function\s+([A-Za-z_]\w*)\s+return\s+AUnit\.Test_Suites", re.M)


def balanced_span(text, open_index):
    """Return index just after the paren group starting at text[open_index]."""
    depth = 0
    i = open_index
    while i < len(text):
        c = text[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return i + 1
        elif c == "-" and text[i:i + 2] == "--":
            j = text.find("\n", i)
            i = len(text) if j < 0 else j
            continue
        i += 1
    return len(text)


def parse_add_routine_calls(text):
    """Yield (routine_name, char_index) for every Add_Routine call.

    One registration per textual call: the first 'Access after the call.
    Data-driven calls that pass a Name'Access through a local helper are
    caught separately (all_access_names).
    """
    out = []
    for m in re.finditer(r"\bAdd_Routine\b", text):
        j = text.find("(", m.end())
        if j < 0:
            continue
        end = text.find(";", j)
        if end < 0:
            end = len(text)
        args = text[j:end]
        a = ADD_ROUTINE_ACCESS.search(args)
        if a:
            out.append((a.group(1), m.start()))
    return out


def line_of(text, index):
    return text.count("\n", 0, index) + 1


def classify_decl(text, start):
    """From a `procedure NAME` match, return ('body', is_index) or
    ('decl', semi_index) or (None, None).  Semicolons inside the formal
    parameter list (or a default expression) are not terminators."""
    i = start
    depth = 0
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
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        elif c == ";" and depth == 0:
            return "decl", i
        elif depth == 0 and text.startswith("is", i):
            before = text[i - 1] if i > 0 else " "
            after = text[i + 2] if i + 2 < n else " "
            if not (before.isalnum() or before == "_") and not (after.isalnum() or after == "_"):
                return "body", i
        i += 1
    return None, None


def is_fixture_param(preamble):
    """True when the declaration's parameter is an AUnit test fixture.

    Either the raw AUnit class-wide type (``AUnit.Test_Cases.Test_Case'Class``)
    or a package-local fixture type derived from a test case (``..._Test``),
    matching the trace chain's `test_type_pattern`.  This rejects the fixture
    callbacks that happen to be named ``Test_*`` (e.g. ``Test_Handler`` with a
    ``Ctx.Execution_Context`` parameter).
    """
    if "Test_Case'Class" in preamble:
        return True
    return re.search(r"\bin\s+out\s+\w+_Test\b", preamble) is not None


def parse_file(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    lines = text.splitlines()
    nlines = len(lines)

    # bodies: procedure NAME ... is ... end NAME;
    bodies = []
    for hm in ROUTINE_HEAD.finditer(text):
        name = hm.group(1)
        start = hm.start()
        kind, kw_index = classify_decl(text, hm.end())
        if kind != "body":
            continue
        # end NAME;
        em = re.compile(r"^[ \t]*end\s+" + re.escape(name) + r"\s*;", re.M)
        em = em.search(text, kw_index)
        if not em:
            continue
        preamble = text[hm.end():kw_index]
        bodies.append({
            "name": name,
            "start_line": line_of(text, start) + 1,
            "is_line": line_of(text, kw_index) + 1,
            "end_line": line_of(text, em.end()) + 1,
            "char_start": start,
            "char_end": em.end(),
            "has_test_case_param": is_fixture_param(preamble),
        })

    # declarations (forward) of Test_*: procedure Test_X (...); with no 'is'
    decls = []
    for dm in re.finditer(r"^[ \t]*procedure\s+(Test_\w+)\b", text, re.M):
        kind, _ = classify_decl(text, dm.end())
        if kind == "decl":
            decls.append({"name": dm.group(1), "line": line_of(text, dm.start()) + 1})

    registrations = parse_add_routine_calls(text)
    reg_list = [{"name": n, "line": line_of(text, i)} for n, i in registrations]
    # Every Test_*'Access reference anywhere (direct Add_Routine or a local
    # Add (Routine, Label) helper table) is treated as a registration.
    all_access = sorted({m.group(1) for m in
                         re.finditer(r"\b(Test_\w+)'Access", text)})

    types = [m.group(1) for m in TYPE_CASE.finditer(text)]
    suites = [m.group(1) for m in FUNC_SUITE.finditer(text)]

    test_bodies = [b for b in bodies if b["name"].startswith("Test_")]
    access_set = set(all_access)
    # A Test_* routine is registered if its name is referenced through
    # Routine'Access (direct Add_Routine or a local Add (Routine, Label)
    # helper table). A handful of parameterless Test_* routines are called
    # from Wrap_* wrappers and never appear as 'Access.
    registered_bodies = [b for b in test_bodies if b["has_test_case_param"]]
    helper_test_bodies = [b for b in test_bodies if not b["has_test_case_param"]]
    helpers = [b for b in bodies if not b["name"].startswith("Test_")]

    registered_bodies = [dict(b, registered=True) for b in registered_bodies]

    return {
        "file": os.path.basename(path),
        "lines": nlines,
        "test_case_types": types,
        "suite_functions": suites,
        "registrations": reg_list,
        "all_access_routines": all_access,
        "test_routines": registered_bodies,
        "unregistered_test_routines": [
            {"name": b["name"], "start_line": b["start_line"], "end_line": b["end_line"]}
            for b in test_bodies if b["name"] not in access_set and b["has_test_case_param"]],
        "helper_test_routines": [
            {"name": h["name"], "start_line": h["start_line"], "is_line": h["is_line"],
             "end_line": h["end_line"], "char_start": h["char_start"], "char_end": h["char_end"]}
            for h in helper_test_bodies],
        "helpers": [{"name": h["name"], "start_line": h["start_line"], "is_line": h["is_line"],
                     "end_line": h["end_line"], "char_start": h["char_start"],
                     "char_end": h["char_end"]} for h in helpers],
        "decl_only": decls,
    }


def main():
    files = sorted(f for f in os.listdir(SRC) if f.endswith(".adb"))
    inv = []
    for f in files:
        inv.append(parse_file(os.path.join(SRC, f)))
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(inv, fh, indent=1)

    total_tests = sum(len(f["test_routines"]) for f in inv)
    total_helpers = sum(len(f["helper_test_routines"]) for f in inv)
    total_unreg = sum(len(f["unregistered_test_routines"]) for f in inv)
    total_reg = sum(len(f["registrations"]) for f in inv)
    unique_reg = len({r["name"] for f in inv for r in f["registrations"]})
    print(f"files: {len(inv)}")
    print(f"registered test routines: {total_tests}")
    print(f"parameterless Test_* helpers: {total_helpers}")
    print(f"unregistered Test_* (Test_Case param, no 'Access): {total_unreg}")
    print(f"registration entries: {total_reg} (unique names {unique_reg})")
    print(f"test-case types: {sum(len(f['test_case_types']) for f in inv)}")
    print(f"helpers: {sum(len(f['helpers']) for f in inv)}")
    print(f"-> {OUT}")


if __name__ == "__main__":
    main()
