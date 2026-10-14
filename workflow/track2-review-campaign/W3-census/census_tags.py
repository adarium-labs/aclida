#!/usr/bin/env python3
"""W3 census — item 5: the --@covers tag census.

Reads inventory.json, the raw sources and requirements_index.json and reports:

  * test routines with no --@covers tag at all,
  * `--@covers none: …` (derived / TAG-GAP) routines,
  * routines whose tag is followed by the "(covers inherited from the suite
    banner above; review)" note,
  * tag ids that do not exist in requirements/,
  * tag ids whose LLR declares a verification method other than `test`,
  * for each test-verified LLR: whether it is reached only by an inherited tag,
    only by a routine-level tag, or both.

"routine-level" = a `--@covers` tag inside a Test_* body with no inherited
note after it.  "inherited" = the tag immediately followed by the note.
Tags outside any Test_* body (suite banners / Register_Tests) are counted
separately as suite-level.

Run with the requirements engine interpreter (needs no PyYAML at run time,
only the pre-built requirements_index.json):
  python3 census_tags.py
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(os.path.join(HERE, "..", "..", "..", "libs", "cli", "tests", "src"))
OUT = os.path.join(HERE, "tags.json")

COVERS = re.compile(r"--\s*@covers\s*(.*)$")
COVERS_COUNT = re.compile(r"--\s*@covers")
NONE_RE = re.compile(r"^\s*none\b", re.IGNORECASE)
INHERITED_MARK = "inherited from the suite banner"


def read(p):
    with open(p, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def payload_ids(payload):
    payload = re.sub(r"\(.*\)\s*$", "", payload).strip()
    return [t for t in re.split(r"[,\s]+", payload) if t]


def main():
    inv = json.load(open(os.path.join(HERE, "inventory.json")))
    reqs = json.load(open(os.path.join(HERE, "requirements_index.json")))

    no_tag = []
    tag_gap = []
    inherited = []
    routine_level = []
    suite_level = []
    id_use = defaultdict(set)        # id -> {"inherited","routine","gap","suite"}
    unknown = []
    non_test = []

    all_tag_lines = 0

    for f in inv:
        text = read(os.path.join(SRC, f["file"]))
        # All covers lines with absolute line numbers
        for _m in COVERS_COUNT.finditer(text):
            all_tag_lines += 1
        # routine bodies
        covered_ranges = []
        for r in f["test_routines"]:
            covered_ranges.append((r["char_start"], r["char_end"]))
            body = text[r["char_start"]:r["char_end"]]
            lines = body.splitlines()
            tags = []  # (abs_line, payload, inherited_bool)
            for i, ln in enumerate(lines):
                cm = COVERS.search(ln)
                if not cm:
                    continue
                payload = cm.group(1).strip()
                note = " ".join(lines[i + 1:i + 3])
                tags.append((r["start_line"] + i, payload,
                             INHERITED_MARK in note))
            if not tags:
                no_tag.append({"file": f["file"], "name": r["name"], "line": r["start_line"]})
                continue
            has_gap = False
            for line, payload, inh in tags:
                if NONE_RE.match(payload):
                    has_gap = True
                    id_use["none: TAG-GAP"].add("gap")
                    continue
                for rid in payload_ids(payload):
                    if rid not in reqs:
                        unknown.append({"file": f["file"], "name": r["name"],
                                        "line": line, "id": rid})
                    else:
                        methods = reqs[rid]["methods"]
                        if "test" not in methods:
                            non_test.append({"file": f["file"], "name": r["name"],
                                             "line": line, "id": rid,
                                             "methods": methods})
                    id_use[rid].add("inherited" if inh else "routine")
            if has_gap:
                tag_gap.append({"file": f["file"], "name": r["name"], "line": r["start_line"]})
            if any(inh for _, _, inh in tags):
                inherited.append({"file": f["file"], "name": r["name"],
                                  "line": r["start_line"], "tags": len(tags)})
            if any(not inh for _, _, inh in tags):
                routine_level.append({"file": f["file"], "name": r["name"],
                                      "line": r["start_line"]})

        # suite-level covers outside Test_* bodies
        for h in f["helpers"] + f["helper_test_routines"]:
            body = text[h["char_start"]:h["char_end"]]
            for i, ln in enumerate(body.splitlines()):
                cm = COVERS.search(ln)
                if cm:
                    suite_level.append({"file": f["file"], "name": h["name"],
                                        "line": h["start_line"] + i,
                                        "payload": cm.group(1).strip()})

    # id-level rollups
    test_llrs = {rid for rid, v in reqs.items() if "test" in (v["methods"] or [])}
    only_inherited = sorted(r for r in test_llrs
                            if id_use.get(r, set()) == {"inherited"})
    only_routine = sorted(r for r in test_llrs
                          if "routine" in id_use.get(r, set())
                          and "inherited" not in id_use.get(r, set()))
    both = sorted(r for r in test_llrs
                  if "routine" in id_use.get(r, set())
                  and "inherited" in id_use.get(r, set()))
    nowhere = sorted(r for r in test_llrs if not id_use.get(r))

    print(f"test routines: {sum(len(f['test_routines']) for f in inv)}")
    print(f"  with no --@covers tag:        {len(no_tag)}")
    print(f"  with `--@covers none:` (TAG-GAP): {len(tag_gap)}")
    print(f"  with an inherited tag:        {len(inherited)}")
    print(f"  with a routine-level tag:     {len(routine_level)}")
    print(f"total --@covers lines in cli/tests/src: {all_tag_lines}")
    print(f"suite-level --@covers (outside Test_*): {len(suite_level)}")
    print(f"\ntag ids not found in requirements/: {len(unknown)}")
    for u in unknown:
        print(f"  {u['file']}:{u['line']} {u['name']} -> {u['id']}")
    print(f"\ntag ids on non-test-verified LLRs: {len(non_test)}")
    for u in non_test:
        print(f"  {u['file']}:{u['line']} {u['name']} -> {u['id']} {u['methods']}")
    print(f"\ntest-verified LLRs: {len(test_llrs)}")
    print(f"  reached ONLY by inherited tags:  {len(only_inherited)}")
    print(f"  reached ONLY by routine-level:   {len(only_routine)}")
    print(f"  reached by both:                 {len(both)}")
    print(f"  reached by no tag:               {len(nowhere)}")

    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"no_tag": no_tag, "tag_gap": tag_gap, "inherited": inherited,
                   "routine_level": routine_level, "suite_level": suite_level,
                   "unknown": unknown, "non_test": non_test,
                   "only_inherited": only_inherited, "only_routine": only_routine,
                   "both": both, "nowhere": nowhere,
                   "total_tag_lines": all_tag_lines}, fh, indent=1)
    print(f"\n-> {OUT}")


if __name__ == "__main__":
    main()
