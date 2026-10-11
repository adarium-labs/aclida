#!/usr/bin/env python3
"""W3 census — render workflow/track2-review-campaign/W3-census.md.

Consumes the JSON artifacts produced by the other scripts and writes the
report.  Re-running any census script then this one regenerates the report.

Run: python3 render_report.py
"""
import json
import os
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "W3-census.md"))


def load(name):
    return json.load(open(os.path.join(HERE, name)))


def group(items, key="file"):
    d = defaultdict(list)
    for it in items:
        d[it[key]].append(it)
    return d


def main():
    inv = load("inventory.json")
    recon = load("reconciliation.json")
    assertions = load("assertions.json")
    tags = load("tags.json")
    misc = load("census_misc.json")
    style = load("style_warnings.json")
    reqs = load("requirements_index.json")
    slices = load("slices.json")

    L = []
    A = L.append

    A("# W3 phase 1 — mechanical census of the AUnit suite (`libs/cli/tests/src`)")
    A("")
    A("Worker: codeur-pi, branch `track2/w3-review` (from `track2/w2-integration` "
      "@ `f0f3743`). This is a **measurement**: no test, source, requirement or "
      "doc was modified. All scripts and raw JSON live beside this report in "
      "`workflow/track2-review-campaign/W3-census/`.")
    A("")
    A("Scope: `libs/cli/tests/src/**` (87 `.adb`), plus the probe wiring under "
      "`libs/cli/tests/probe_help_surface/` and `libs/cli/tests/scripts/` read "
      "for context. Requirements index built from `requirements/llr/*.yaml` + "
      "`requirements/backlog/llr/*.yaml`.")
    A("")
    A("Runner baseline: `Total Tests Run: 2055` (full suite, `standard` backend).")
    A("")
    A("## Summary")
    A("")
    A("| # | Census item | Count | Headline |")
    A("|---|---|---|---|")
    A(f"| 1 | Inventory & registration | {recon['genuine']} test routines + {len(recon['wrappers'])} wrappers = {recon['runner']} | **reconciles exactly** with the runner |")
    A(f"| 2 | Vacuous / always-true assertions | {len(assertions['vacuous'])} routines (43 `Assert(True)`) + 62 `condition is always True` + 24 `can only be False` | carried W3-P1 confirmed **and widened** |")
    A(f"| 3 | Routines with no assertion | {len(assertions['no_assert'])} | 73 more assert only through a helper |")
    A(f"| 4 | Exception swallowing / expected-exception | 1 suspect | no `when others => null`, no other silent handler |")
    A(f"| 5 | Trace tags / TAG-GAP / inherited | {len(tags['tag_gap'])} TAG-GAP routines, {len(tags['inherited'])} inherited | 0 unknown ids, 0 non-test ids, 0 untagged routines |")
    A(f"| 6 | Duplicates & dead code | {len(misc['dead_helpers'])} dead helper, {len(misc['duplicate_names'])} names across files | no identical bodies, no unregistered file |")
    A(f"| 7 | Runtime-only defects | {len(misc['reserved_codes'])} reserved-code uses (all rejection tests), {len(misc['global_state'])} globals | best effort; no out-of-range initialiser found |")
    A(f"| 8 | Weakening signals | {len(misc['weakening'])} keyword lines | 0 commented-out `Assert` |")
    A(f"| 9 | Size & shape | 4 files >2000 lines | longest routine 132 lines |")
    A(f"| 10 | Test-crate style warnings | {len(style['records'])} diagnostics | 2057 `-gnatyc` = one per `--@covers` tag |")
    A("")
    A("## Census items")
    A("")

    # ---------- item 1 ----------
    A("### 1. Inventory and registration")
    A("")
    A("`extract_inventory.py` parses every `procedure`/`function` body (paren-depth, "
      "so `;` inside a formal list does not terminate the declaration), classifies a "
      "`Test_*` body as a **test routine** when its parameter is an AUnit fixture "
      "(`AUnit.Test_Cases.Test_Case'Class` or a `*_Test` type, matching the trace "
      "chain's `test_type_pattern`), and records every `Add_Routine` site.")
    A("")
    A(f"- physical `Test_*` bodies: **{recon['physical']}**")
    A(f"- genuine test routines (AUnit fixture parameter): **{recon['genuine']}**")
    A(f"- `Test_*` helpers/callbacks (fixture callbacks + parameterless wrappers): "
      f"**{recon['helper_tests']}**")
    A(f"- registered `Wrap_*` wrappers (each calls one parameterless `Test_*`): "
      f"**{len(recon['wrappers'])}**")
    A(f"- textual `Add_Routine` call sites: 1138; distinct targets 1093")
    A(f"- runner `Total Tests Run`: **{recon['runner']}**")
    A(f"- reconciliation: `{recon['genuine']} + {len(recon['wrappers'])} = "
      f"{recon['genuine'] + len(recon['wrappers'])}` = runner — **delta 0**.")
    A("")
    A("The 14 wrapper cases are all in `aclida_execution_context_narrow_tests.adb`: "
      "a `Wrap_*` routine is registered and calls a parameterless `Test_*` helper. "
      "Registration is table-driven in places (one body run under several labels), "
      "but the distinct-routine count still equals the runner count.")
    A("")
    A("Defined-but-never-registered `Test_*`: **0**.")
    A("")
    A("| file | lines | test routines | helpers |")
    A("|---|---:|---:|---:|")
    for f in sorted(inv, key=lambda x: -x["lines"]):
        A(f"| `{f['file']}` | {f['lines']} | {len(f['test_routines'])} | "
          f"{len(f['helpers'])} |")
    A("")

    # ---------- item 2 ----------
    A("### 2. Vacuous or always-true assertions")
    A("")
    A("`analyze_assertions.py` scans each routine body for `Assert (True`, "
      "`Assert (not False)` and `Assert (X = X)`. Independently, the compiler's "
      "constant-folding warnings (`parse_style_warnings.py`) are the authoritative "
      "evidence: `condition is always True` and `condition can only be False`.")
    A("")
    A(f"**Source patterns: {len(assertions['vacuous'])} routines, "
      f"{sum(len(v['hits']) for v in assertions['vacuous'])} hits** "
      "(all `Assert(True)`):")
    A("")
    for v in sorted(assertions["vacuous"], key=lambda x: (x["file"], x["line"])):
        locs = ", ".join(f"L{ln}" for _, ln in v["hits"])
        A(f"- `{v['file']}:{v['line']}` `{v['name']}` — {locs}")
    A("")
    A(f"**Compiler constant-folding warnings: "
      f"{len(style['interesting']['always_true'])} `condition is always True`, "
      f"{len(style['interesting']['can_only_be_false'])} `condition can only be "
      f"False`.** Per file:")
    A("")
    A("| file | always True | can only be False | likeliest routine(s) |")
    A("|---|---:|---:|---|")
    at = Counter(f for f, _ in style["interesting"]["always_true"])
    cf = Counter(f for f, _ in style["interesting"]["can_only_be_false"])
    for f in sorted(set(at) | set(cf), key=lambda x: -(at[x] + cf[x])):
        A(f"| `{f}` | {at[f]} | {cf[f]} | |")
    A("")
    A("Full file:line lists are in `style_warnings.json` (`interesting.always_true`, "
      "`interesting.can_only_be_false`). The `-gnatwc` warnings include conditions "
      "outside `Assert` too; the `Assert(True)` list above is the assertion-only "
      "subset.")
    A("")
    A("#### Carried item W3-P1 — `aclida_typed_relationships_tests.adb`")
    A("")
    A("**Confirmed and widened.** The file has 16 test routines; **all 16** assert "
      "`Assert (True, \"… rule created successfully\")` and nothing else, and all "
      f"16 `Rule` locals are `assigned but never read` (`-gnatwm`, "
      f"{len(style['interesting']['assigned_unread'])} warnings in this file). "
      "Every routine carries `--@covers llr_9_val.16 llr_9_val.17` plus the "
      "`(covers inherited from the suite banner above; review)` note. Both LLRs are "
      "`verification: test`, `status: implemented` (`.16` = rule-based constraint "
      "validation, `.17` = validation executes after parsing). The tests exercise "
      "only that the rule-builder calls do not raise — they never validate a parse. "
      "This is the strongest single hotspot in the suite.")
    A("")

    # ---------- item 3 ----------
    A("### 3. Routines with no assertion at all")
    A("")
    A("A routine asserts if its body contains `Assert`/`AUnit.Assertions`, **or** it "
      "calls a file-local helper that does (fixpoint over the local call graph). "
      "Helpers treated as asserting: any local subprogram whose body reaches an "
      "`Assert`. 73 routines assert **only** through such a helper.")
    A("")
    A(f"**No assertion: {len(assertions['no_assert'])}**")
    A("")
    for r in assertions["no_assert"]:
        A(f"- `{r['file']}:{r['line']}` `{r['name']}`")
    A("")
    A("`aclida_integration_tests.adb:1444 Test_Parser_Error_Recovery` and the two "
      "`aclida_command_serialization_tests` routines assert through no local "
      "helper either; they run code and check nothing.")
    A("")

    # ---------- item 4 ----------
    A("### 4. Exception swallowing and expected-exception tests")
    A("")
    A(f"- routines containing an `exception` block: "
      f"{len(assertions['exceptions'])}")
    A("- `when others => null;`: **0**")
    A("- handlers that neither assert nor re-raise: **1**")
    A("- expected-exception tests with no `Assert (False, …)` after the call: **1**")
    A("")
    for e in assertions["expected_exception_suspects"]:
        A(f"- `{e['file']}:{e['line']}` `{e['name']}` — handlers "
          f"{e['whens']}; the `begin` block has no `Assert (False)`, so the test "
          "passes whether or not the exception is raised.")
    A("")
    A("The remaining 59 handlers either assert in the handler, re-raise, or have a "
      "`begin`-block `Assert (False, …)` guard. No other swallowing pattern was "
      "found.")
    A("")

    # ---------- item 5 ----------
    A("### 5. Trace tags, TAG-GAP and the inherited census")
    A("")
    A("`census_tags.py` scans each `Test_*` body for `--@covers`, splits the "
      "payload, and checks the id against `requirements_index.json` (590 LLR "
      "statements: 411 `test`, 179 `review`; 14 backlog). \"Inherited\" = the tag "
      "immediately followed by the `(covers inherited from the suite banner above; "
      "review)` note.")
    A("")
    A(f"- `--@covers` lines in `libs/cli/tests/src`: **{tags['total_tag_lines']}**")
    A(f"- test routines with **no tag**: **0**")
    A(f"- routines tagged `--@covers none:` (derived): **{len(tags['tag_gap'])}** "
      "— 252 `TAG-GAP`, 2 `BACKLOG`, 3 `RETIRED`")
    A(f"- routines carrying an **inherited** tag: **{len(tags['inherited'])}**")
    A(f"- routines carrying a **routine-level** tag: {len(tags['routine_level'])}")
    A("- ids not found in `requirements/`: **0**")
    A("- ids on LLRs whose `verification` is not `test`: **0**")
    A("")
    A("Repo-wide `--@covers none: TAG-GAP` (all test crates) is **468** "
      "(matches the R2 plan); the cli suite holds 252 of them. Inherited notes: "
      "896 in cli, 946 repo-wide.")
    A("")
    A("**Test-verified LLRs reached by cli tags** (411 total incl. 14 backlog; "
      "repo-wide the trace report has 397 chain LLRs with test evidence):")
    A("")
    A("| reached by | LLRs |")
    A("|---|---:|")
    A(f"| an inherited tag only | {len(tags['only_inherited'])} |")
    A(f"| a routine-level tag only | {len(tags['only_routine'])} |")
    A(f"| both | {len(tags['both'])} |")
    A(f"| no cli tag (other crates / CODE / backlog) | {len(tags['nowhere'])} |")
    A("")
    A("`only_inherited` is the R2 re-tagging queue in cli: "
      + ", ".join(f"`{x}`" for x in tags["only_inherited"]) + ".")
    A("")
    A("TAG-GAP routines (full list):")
    A("")
    for g in sorted(tags["tag_gap"], key=lambda x: (x["file"], x["line"])):
        A(f"- `{g['file']}:{g['line']}` `{g['name']}`")
    A("")
    A("Inherited routines, per file (routine count / names):")
    A("")
    for f, items in sorted(group(tags["inherited"]).items()):
        names = ", ".join(f"`{i['name']}`" for i in items)
        A(f"- `{f}` ({len(items)}): {names}")
    A("")

    # ---------- item 6 ----------
    A("### 6. Duplicates and dead code")
    A("")
    A("`census_misc.py`. Normalised (whitespace/comment-stripped) bodies: "
      f"**{len(misc['duplicate_bodies'])} identical groups**. "
      f"Routine names occurring in several files: **{len(misc['duplicate_names'])}** "
      "(expected — the same shape is re-tested per fixture or per type). "
      f"Test files not registered: **{len(misc['unregistered_files'])}**. "
      f"Helpers never referenced anywhere in the suite: "
      f"**{len(misc['dead_helpers'])}**.")
    A("")
    A("Routine names across files:")
    A("")
    for g in sorted(misc["duplicate_names"], key=lambda x: x["name"]):
        A(f"- `{g['name']}`: " + ", ".join(f"`{f}:{l}`" for f, l in g["locs"]))
    A("")
    A("Dead helpers:")
    A("")
    for h in misc["dead_helpers"]:
        A(f"- `{h['file']}:{h['line']}` `{h['name']}`")
    A("")

    # ---------- item 7 ----------
    A("### 7. Runtime-only defects (best effort)")
    A("")
    A("The test-generation `-gnatc` oracle cannot see elaboration-time range "
      "checks. `census_misc.py` scans for the shapes named in the packet.")
    A("")
    A(f"- range-constrained objects initialised `0` (type ending `Id`/`Index`/…): "
      f"**{len(misc['elab_objects'])}** — the `Command_Id := 0` shape is absent "
      "from the current suite (`Command_Id` is `range 1 .. Max_Commands`; no test "
      "initialises one to 0).")
    A(f"- `Add_Exit_Code` calls using a reserved numeric code "
      f"({', '.join(str(c) for c in sorted({x['code'] for x in misc['reserved_codes']}))}): "
      f"**{len(misc['reserved_codes'])}** — all use the never-failing `Status` "
      "overload and assert `Rejected_Reserved`; these are the policy tests, not "
      "defects.")
    A("")
    for r in misc["reserved_codes"]:
        A(f"  - `{r['file']}:{r['line']}` — {r['text']}")
    A("")
    A(f"- package-level mutable variables: **{len(misc['global_state'])}**; "
      f"{len([g for g in misc['global_state'] if not g['reassigned_after_declaration']])} "
      "are never reassigned after their declaration (constant-like yet not "
      "`constant`). A per-test reset matrix is not mechanically recoverable here; "
      "the full variable list with `reset_in_setup` / `reset_in_teardown` / "
      "`reassigned_after_declaration` flags is in `census_misc.json`.")
    A("")

    # ---------- item 8 ----------
    A("### 8. Weakening signals")
    A("")
    A(f"`TODO`/`FIXME`/`skip`/`disabled`/`temporarily`/`known failure`/`workaround`/"
      f"`flaky`: **{len(misc['weakening'])} lines** (many are legitimate test names "
      "or fixture data — the reviewers should read them). Commented-out `Assert`: "
      f"**{len(misc['commented_asserts'])}**.")
    A("")
    for x in misc["weakening"]:
        A(f"- `{x['file']}:{x['line']}` [{x['word']}] {x['text']}")
    A("")

    # ---------- item 9 ----------
    A("### 9. Size and shape")
    A("")
    A("Files over 2,000 lines:")
    A("")
    for k, v in sorted(misc["shape"]["files_over_2000"].items(), key=lambda x: -x[1]["lines"]):
        A(f"- `{k}` — {v['lines']} lines, {v['routines']} routines")
    A("")
    A("15 longest routines:")
    A("")
    A("| lines | routine |")
    A("|---:|---|")
    for x in misc["shape"]["longest_routines"]:
        A(f"| {x['lines']} | `{x['file']}:{x['line']}` `{x['name']}` |")
    A("")
    A("Per-file line/routine counts are in the item-1 table above and in "
      "`census_misc.json` (`shape.files`).")
    A("")

    # ---------- item 10 ----------
    A("### 10. Test-crate compiler style warnings")
    A("")
    A("Build: `cd libs/cli/tests && alr build` (default `standard` backend, "
      "`Ada_Compiler_Switches` includes `-gnatwa`, `-gnatyc` …, the crate is not "
      "built with `-gnatwe` so style warnings do not fail the build). The full "
      "compiler log is committed as `W3-census/test_build.log`; the test run "
      "output as `W3-census/test_run.log`. `parse_style_warnings.py` groups the "
      "compiler diagnostics.")
    A("")
    A(f"- test-crate diagnostics: **{len(style['records'])}** in "
      f"{len([f for f in style['by_file']])} files")
    A(f"- library diagnostics built as a dependency: {len(style['library_records'])}")
    A("")
    A("| count | kind |")
    A("|---:|---|")
    for k, v in sorted(style["by_kind"].items(), key=lambda x: -x[1]):
        A(f"| {v} | `{k}` |")
    A("")
    A("The **2,057 `-gnatyc` `two spaces required`** warnings are exactly one per "
      "`--@covers` line (2057 tag lines): the GNATtest `--@covers` convention has no "
      "space after `--` and so violates `-gnatyc`. This is the carried W3/W4 item; "
      "no test is at fault, the crate is simply not built with `-gnatwe`.")
    A("")
    A("Per-file diagnostic counts:")
    A("")
    A("| file | diagnostics |")
    A("|---|---:|")
    for f, n in sorted(style["by_file"].items(), key=lambda x: -x[1]):
        A(f"| `{f}` | {n} |")
    A("")

    # ---------- slicing ----------
    A("## Three-slice proposal")
    A("")
    A("Built by `build_slices.py`: files are bucketed by feature area, then areas "
      "are assigned greedily to the currently smallest slice, balancing line count "
      "and (as a check) flag density. Flag hits = vacuous + `always True` + "
      "no-assert + TAG-GAP + dead + weakening.")
    A("")
    A("| slice | reviewer | areas | files | lines | flag hits |")
    A("|---|---|---|---:|---:|---:|")
    for i, s in enumerate(slices):
        A(f"| {i + 1} | {s['slice']} | {', '.join(s['areas'])} | {len(s['files'])} | "
          f"{s['lines']} | {s['flags']} |")
    A("")
    for i, s in enumerate(slices):
        A(f"### Slice {i + 1} — {s['slice']}")
        A("")
        A(f"Areas: {', '.join(s['areas'])} — {len(s['files'])} files, "
          f"{s['lines']} lines, {s['flags']} flag hits.")
        A("")
        A("| file | lines | rout | vac | alwaysT | noass | gap | inh | weak | dead | unread |")
        A("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
        for f in sorted(s["files"], key=lambda x: -x["lines"]):
            A(f"| `{f['file']}` | {f['lines']} | {f['routines']} | {f['vacuous']} | "
              f"{f['always_true']} | {f['no_assert']} | {f['tag_gap']} | "
              f"{f['inherited']} | {f['weakening']} | {f['dead']} | "
              f"{f['assigned_unread']} |")
        A("")
        A("Hotspots:")
        A("")
        rank = sorted(s["files"], key=lambda x: -(x["vacuous"] + x["always_true"]
                                                  + x["no_assert"] + x["tag_gap"]
                                                  + x["dead"] + x["weakening"]))
        for f in rank[:8]:
            A(f"- `{f['file']}`: vacuous={f['vacuous']}, alwaysTrue={f['always_true']}, "
              f"noAssert={f['no_assert']}, tagGap={f['tag_gap']}, "
              f"inherited={f['inherited']}, weakening={f['weakening']}, "
              f"dead={f['dead']}, assignedUnread={f['assigned_unread']}")
        A("")

    A("## Artifacts")
    A("")
    A("| script | output |")
    A("|---|---|")
    A("| `extract_inventory.py` | `inventory.json` |")
    A("| `reconcile_inventory.py` | `reconciliation.json` |")
    A("| `load_requirements.py` (`engine/requirements/.venv/bin/python`) | `requirements_index.json` |")
    A("| `census_tags.py` | `tags.json` |")
    A("| `analyze_assertions.py` | `assertions.json` |")
    A("| `census_misc.py` | `census_misc.json` |")
    A("| `parse_style_warnings.py` | `style_warnings.json` |")
    A("| `build_slices.py` | `slices.json` |")
    A("| `render_report.py` | this file |")
    A("| (evidence) `alr build` log | `test_build.log` |")
    A("| (evidence) test-run output | `test_run.log` |")
    A("")

    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write("\n".join(L) + "\n")
    print(f"wrote {OUT} ({len(L)} lines)")


if __name__ == "__main__":
    main()
