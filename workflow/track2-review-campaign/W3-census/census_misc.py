#!/usr/bin/env python3
"""W3 census — items 6, 7, 8, 9: duplicates/dead code, weakening signals,
runtime-only defects, size and shape.

The four sections are independent; each prints its hits and everything goes to
census_misc.json.  Item 7 is best-effort: Ada range checks are elaboration-time,
so the script only surfaces the syntactic shapes named in the packet (a
range-constrained object initialised outside its range, reserved exit codes in
fixtures, package-level mutable state).

Run: python3 census_misc.py
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(HERE, "..", "..", "..", "libs", "cli", "tests", "src"))
OUT = os.path.join(HERE, "census_misc.json")
RUNNER = os.path.join(SRC, "aclida_cli_tests.adb")

WEAK_WORDS = re.compile(
    r"\b(TODO|FIXME|XXX|HACK|skip(?:ped)?|disabled?|temporarily|"
    r"known failure|workaround|assume|flaky)\b", re.IGNORECASE)
COMMENTED_ASSERT = re.compile(r"^\s*--.*\bAssert\s*\(")
ELAB_OBJECT = re.compile(
    r":\s*(?:constant\s+)?(\w+)\s*:=\s*(-?\d+)\s*;")
# reserved exit codes: 2,3,4 plain; 64,78 sysexits
RESERVED = {"Exit_Usage_Error": 2, "Exit_Internal": 3, "Exit_Hook_Rejected": 4,
            "EX_USAGE": 64, "EX_CONFIG": 78}


def read(p):
    with open(p, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def norm_body(text):
    # drop comments and collapse whitespace
    lines = []
    for ln in text.splitlines():
        ln = re.sub(r"--.*$", "", ln)
        ln = ln.strip()
        if ln:
            lines.append(ln)
    return "\n".join(lines)


def main():
    inv = json.load(open(os.path.join(HERE, "inventory.json")))
    files = {f["file"]: read(os.path.join(SRC, f["file"])) for f in inv}
    runner_text = read(RUNNER)
    registered_pkgs = set()
    for m in re.finditer(r"Result\.Add_Test\s*\(\s*([A-Za-z_]\w*)\s*\.", runner_text):
        registered_pkgs.add(m.group(1).upper())
    for m in re.finditer(r"Result\.Add_Test\s*\(\s*new\s+([A-Za-z_]\w*)", runner_text):
        registered_pkgs.add(m.group(1).upper())
    for m in re.finditer(r"\bwith\s+([A-Za-z_]\w*_Tests)\s*;", runner_text):
        registered_pkgs.add(m.group(1).upper())

    out = {"duplicate_bodies": [], "duplicate_names": [], "unregistered_files": [],
           "dead_helpers": [], "weakening": [], "commented_asserts": [],
           "elab_objects": [], "reserved_codes": [], "global_state": [],
           "shape": {}}

    # ---- item 6: duplicate bodies / names / unregistered files / dead helpers
    body_map = defaultdict(list)
    name_map = defaultdict(list)
    all_called = Counter()
    for f in inv:
        text = files[f["file"]]
        for r in f["test_routines"]:
            b = text[r["char_start"]:r["char_end"]]
            body_map[norm_body(b)].append((f["file"], r["name"], r["start_line"]))
            name_map[r["name"]].append((f["file"], r["start_line"]))
        for h in f["helpers"] + f["helper_test_routines"]:
            all_called[h["name"]] += 0
        # count calls anywhere in the file
        for m in re.finditer(r"\b([A-Za-z_]\w*)\s*(?:\(|;|'Access)", text):
            all_called[m.group(1)] += 1
    for body, locs in body_map.items():
        if len(locs) > 1:
            out["duplicate_bodies"].append({"body_len": len(body), "locs": locs})
    for name, locs in name_map.items():
        fileset = {l[0] for l in locs}
        if len(fileset) > 1:
            out["duplicate_names"].append({"name": name, "locs": locs})
    for f in inv:
        base = f["file"][:-4]
        # test files have a matching package; seam/support files do not
        if f["file"].endswith(".adb") and not f["test_case_types"]:
            continue
        if base.upper() not in registered_pkgs:
            out["unregistered_files"].append({"file": f["file"], "package": base})
    all_files = list(files.values())
    for f in inv:
        text = files[f["file"]]
        lines = text.splitlines()
        for h in f["helpers"]:
            if h["name"] in ("Set_Up", "Tear_Down", "Register_Tests", "Name"):
                continue
            pre = lines[h["start_line"] - 2] if h["start_line"] >= 2 else ""
            if pre.strip().startswith("overriding"):
                continue
            others = "\n".join(t for fn, t in files.items() if fn != f["file"])
            if re.search(r"\b" + re.escape(h["name"]) + r"\b", others):
                continue
            trimmed = text[:h["char_start"]] + text[h["char_end"]:]
            trimmed = re.sub(r"^[ \t]*(?:procedure|function)\s+" + re.escape(h["name"])
                             + r"\b.*?;[ \t]*$", "", trimmed, flags=re.M)
            if not re.search(r"\b" + re.escape(h["name"]) + r"\b", trimmed):
                out["dead_helpers"].append({"file": f["file"], "name": h["name"],
                                            "line": h["start_line"]})

    # ---- item 8: weakening signals
    for f in inv:
        text = files[f["file"]]
        for i, ln in enumerate(text.splitlines(), 1):
            m = WEAK_WORDS.search(ln)
            if m:
                out["weakening"].append({"file": f["file"], "line": i,
                                         "word": m.group(1), "text": ln.strip()[:140]})
            if COMMENTED_ASSERT.search(ln):
                out["commented_asserts"].append({"file": f["file"], "line": i,
                                                 "text": ln.strip()[:140]})

    # ---- item 7: runtime-only defects (best effort)
    for f in inv:
        text = files[f["file"]]
        for i, ln in enumerate(text.splitlines(), 1):
            m = ELAB_OBJECT.search(ln)
            if m:
                typ, val = m.group(1), int(m.group(2))
                # flag only names that look like a bounded id/range object
                if re.search(r"(Id|Index|Level|Kind|Mode|Priority)$", typ) and val == 0:
                    out["elab_objects"].append({"file": f["file"], "line": i,
                                                "type": typ, "value": val,
                                                "text": ln.strip()[:140]})
            if "Add_Exit_Code" in ln:
                nums = re.findall(r"[,(]\s*(-?\d[\d_]*)\s*,", ln)
                for n in nums:
                    try:
                        v = int(n.replace("_", ""))
                    except ValueError:
                        continue
                    if v in (2, 3, 4, 64, 78):
                        out["reserved_codes"].append({"file": f["file"], "line": i,
                                                      "code": v, "text": ln.strip()[:140]})
        # package-level variables (before the first test case type / between
        # declarations) with no local reset detected in Set_Up
        setup_body = ""
        for h in f["helpers"]:
            if h["name"] == "Set_Up":
                setup_body = text[h["char_start"]:h["char_end"]]
        teardown_body = ""
        for h in f["helpers"]:
            if h["name"] == "Tear_Down":
                teardown_body = text[h["char_start"]:h["char_end"]]
        for m in re.finditer(r"^\s{3}(\w+)\s*:\s*(?!constant)[A-Za-z_][\w.]*\s*(?::=.*)?;",
                             text, re.M):
            name = m.group(1)
            line_no = text.count("\n", 0, m.start()) + 1
            reassigned = bool(re.search(r"\b" + re.escape(name) + r"\s*:=",
                                        text[m.end():]))
            out["global_state"].append({
                "file": f["file"], "name": name, "line": line_no,
                "reset_in_setup": bool(re.search(r"\b" + re.escape(name) + r"\s*:=", setup_body)),
                "reset_in_teardown": bool(re.search(r"\b" + re.escape(name) + r"\s*:=", teardown_body)),
                "reassigned_after_declaration": reassigned,
            })

    # ---- item 9: shape
    shape = {}
    longest = []
    for f in inv:
        shape[f["file"]] = {"lines": f["lines"],
                            "routines": len(f["test_routines"]) + len(f["helper_test_routines"])}
        for r in f["test_routines"]:
            longest.append({"file": f["file"], "name": r["name"],
                            "line": r["start_line"], "end": r["end_line"],
                            "lines": r["end_line"] - r["start_line"] + 1})
    longest.sort(key=lambda x: -x["lines"])
    out["shape"] = {"files": shape, "longest_routines": longest[:15],
                    "files_over_2000": {k: v for k, v in shape.items() if v["lines"] > 2000}}

    # ---- print summary
    print("=== item 6: duplicates / dead code ===")
    print(f"  identical body groups: {len(out['duplicate_bodies'])}")
    for g in out["duplicate_bodies"]:
        print(f"    x{len(g['locs'])} len={g['body_len']}: " +
              ", ".join(f"{f}:{n}@{l}" for f, n, l in g["locs"]))
    print(f"  routine names across files: {len(out['duplicate_names'])}")
    for g in out["duplicate_names"]:
        print(f"    {g['name']}: " + ", ".join(f"{f}:{l}" for f, l in g["locs"]))
    print(f"  files not registered in the runner: {len(out['unregistered_files'])}")
    for x in out["unregistered_files"]:
        print(f"    {x['file']}")
    print(f"  helpers never referenced: {len(out['dead_helpers'])}")
    for x in out["dead_helpers"]:
        print(f"    {x['file']}:{x['line']} {x['name']}")

    print("\n=== item 8: weakening signals ===")
    print(f"  keyword hits: {len(out['weakening'])}")
    for x in out["weakening"]:
        print(f"    {x['file']}:{x['line']} [{x['word']}] {x['text']}")
    print(f"  commented-out Assert lines: {len(out['commented_asserts'])}")
    for x in out["commented_asserts"]:
        print(f"    {x['file']}:{x['line']} {x['text']}")

    print("\n=== item 7: runtime-only defects (best effort) ===")
    print(f"  range-bound objects initialised 0: {len(out['elab_objects'])}")
    for x in out["elab_objects"]:
        print(f"    {x['file']}:{x['line']} {x['type']} := {x['value']} | {x['text']}")
    print(f"  reserved exit codes near Add_Exit_Code: {len(out['reserved_codes'])}")
    for x in out["reserved_codes"]:
        print(f"    {x['file']}:{x['line']} {x['code']} | {x['text']}")
    print(f"  package-level mutable variables: {len(out['global_state'])}")
    unreset = [g for g in out["global_state"]
               if not g["reset_in_setup"] and not g["reset_in_teardown"]]
    print(f"    not reset in Set_Up/Tear_Down: {len(unreset)}")
    never_reassigned = [g for g in out["global_state"] if not g["reassigned_after_declaration"]]
    print(f"    never reassigned after their declaration (constant-like yet non-constant): "
          f"{len(never_reassigned)}")
    for x in never_reassigned[:40]:
        print(f"    {x['file']}:{x['line']} {x['name']}")

    print("\n=== item 9: shape ===")
    print(f"  files over 2000 lines: {len(out['shape']['files_over_2000'])}")
    for k, v in sorted(out["shape"]["files_over_2000"].items(), key=lambda x: -x[1]["lines"]):
        print(f"    {v['lines']:6d}  {k}")
    print("  15 longest routines:")
    for x in out["shape"]["longest_routines"]:
        print(f"    {x['lines']:6d}  {x['file']}:{x['line']} {x['name']}")

    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(out, fh, indent=1)
    print(f"\n-> {OUT}")


if __name__ == "__main__":
    main()
