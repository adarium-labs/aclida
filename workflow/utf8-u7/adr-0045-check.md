# ADR-0045 check against the built tree (U7-5, 2026-12-31; review fix F4-F6)

Scope: read-only check of `docs/adr/0045-utf8-string-type.md` (not edited) against the tree of the branch `feat/utf8-u7-closing` on 2026-12-31 (revision 3). Verdicts: **true**, **false**, **pending U7-4** (the claim is for the interop guide and its example crate, which do not exist yet), or **external** (the claim is about a sibling crate that is not in the closure, so it cannot be checked in this tree).

## Table: claim (ADR line) → built state → verdict

| # | ADR line | Claim | Built state (file:line / command) | Verdict |
|---|---|---|---|---|
| 1 | 3, 8 | Status `accepted`, Date 2026-12-01 | header line 3 and 8 | true |
| 2 | 9–10 | Supersedes ADR-0006 and ADR-0018 (whole record) | `docs/adr/0006…md` header `Superseded by: ADR-0045`; `docs/adr/0018…md` header `Superseded by: ADR-0045` | true |
| 3 | 11–12 | Constrained by ADR-0003, 0015, 0019, 0044 | the four files exist in `docs/adr/` | true |
| 4 | 67 | Chosen: P2, S2, R2 (WTF-8, A3), H1, L3 (A1) | `libs/common/src/aclida-utf_8.ads:114` (P2 predicate); `aclida-utf_8_storage.ads:65,67` (S2 invariant on `Unbounded_String`); `aclida-utf_8-wtf_8.ads` (A3); `aclida-utf_8-vendored_sparklib*.ads` (L3); package in `libs/common` (H1) | true |
| 5 | 71–74 | Text is UTF-8 in Ada `String`; index is a byte index | `aclida-utf_8.ads:114` `subtype UTF_8_String is String with Dynamic_Predicate …` | true |
| 6 | 76 | anystrings, uxstrings, vss_text leave the closure of every Aclida crate | Evidence: `tools/ci/build_all_crates.sh` `check_closure` (lines 60-81) runs `alr -n show --solve` per `libs/` crate and fails on `anystrings uxstrings vss_text` (ADR-0045 forbidden list). A manifest grep (`libs/*/alire.toml`, `tools/ci/siblings.txt`) is a secondary check only. **Exception:** `engine/ada_tracer/alire.toml:38` keeps `vss_text = "=26.2.0"` (decision O-2, Codex 8a3c3af9). The engine tracer is not a distributed crate. | true for `libs/*` (closure check); add the O-2 exception (amendment A-1) |
| 7 | 77 | `Character_Type`, `String_Type`, `To_String_Type`, `STRING_TYPE` disappear from Aclida | `grep -rln 'String_Type\b\|To_String_Type\|Character_Type\|STRING_TYPE' libs/*/src libs/*/alire.toml libs/*/*.gpr` → only `libs/common/src/aclida-utf_8-anystrings_provenance.README.md` (documentation). `grep String_Types tools libs engine (*.ad[sb])` → none (O-3 done) | true |
| 8 | 141–146 | P2 prototype must measure provability | historical (study); not checked | not checked (historical) |
| 9 | 160–162 | "The predicate and every operation use zero-based offsets"; "Every Aclida function that returns a `String` or `UTF_8_String` states `Result'First = 1` in its postcondition" | Zero-based: `Is_Well_Formed` (`aclida-utf_8.ads:109-110`, `Offset in 0 .. S'Length - 1`), `Is_Covered` (`:103-106`), `Sequence_Width_At` (`:95-99`). `Result'First = 1` is stated by the text getters `Get_Value` (`libs/cli/src/aclida-cli-types-constrained-strings.ads:890`) and `Get_Value_At` (`:909`), and by the raw getter `Get_Raw_Value` (`aclida-cli-arguments.ads:1613`). **Universal claim false:** `Name_Of` returns `UTF_8_String` (`libs/cli/src/aclida-cli-arguments.ads:275`) with no postcondition. | **false** (universal sentence); the zero-based part is true for the predicate → amendment A-2 |
| 10 | 40 | The 1.0.0 public API must not name a storage type | `grep -ln Unbounded_String libs/cli/src/*.ads libs/common/src/aclida-utf_8.ads libs/common/src/aclida-containers*.ads` → no match; the only `Unbounded_String` is the private full view of `Stored_String` (`aclida-utf_8_storage.ads:28,65`) | true |
| 11 | 45 | Validity must survive storage (type invariant) | `aclida-utf_8_storage.ads:67` `with Type_Invariant => Aclida.UTF_8.Is_Well_Formed (…)` | true |
| 12 | 46 | A raw non-UTF-8 Unix path reaches the handler unchanged (D3b) | `Get_Raw_Value` exists (`aclida-cli-arguments.ads:1612`); end-to-end scenario `libs/cli/examples/raw_argv_demo/tests/raw_argv_demo.md:11` ("a Latin-1 file name reaches the handler byte-exact"), with `raw` = `Get_Raw_Value` and `text` = `Get_Value` (lines 6-9) | true |
| 13 | 48 | The parser must not import rendering | `grep '^with' libs/cli/src/aclida-cli-parsing-parser.ad[sb] \| grep -i 'style\|terminal\|reflow\|umwi'` → none | true |
| 14 | 160–163 | Concatenation costs the caller the length check | Ada semantics; not a tree claim | not checked |
| 15 | 168 | Name `UTF_8_String` homonymous with `Ada.Strings.UTF_Encoding.UTF_8_String` | Ada library fact | true (not a tree claim) |
| 16 | 171–173 | Non-ASCII literal is UTF-8 only without `-gnatW8`; "No Aclida project file sets `-gnatW8` (`grep -rln gnatW8 libs --include=*.gpr`: 0 files)" | **The claim is false.** The tracked test project `libs/cli/tests/common/aclida_cli_tests_common.gpr:17` sets `-gnatW8` in `Profile_Switches` (lines 12-17), so the grep does not return 0 files. `libs/cli/aclida_cli.gpr` does not set it. The consequence stated at l. 171-173 (how `-gnatW8` reads a non-ASCII literal) is **not verified** here, and neither is whether that profile reaches a source with a non-ASCII literal. | **false** (the "0 files" claim) → amendment A-8 |
| 17 | 209, 216 | `Aclida.UTF_8_Storage` is a private child of `Aclida`; nothing public names the store | `aclida-utf_8_storage.ads:28,30` `private with Ada.Strings.Unbounded; private package Aclida.UTF_8_Storage` | true |
| 18 | 231 | Text getter returns `UTF_8_String` with `Result'First = 1` | raw getter `aclida-cli-arguments.ads:1613` and text getters `Get_Value` (`aclida-cli-types-constrained-strings.ads:890`), `Get_Value_At` (`:909`) all state `Result'First = 1` | true for the getters named; false as a universal (see row 9) |
| 19 | 291–353 | Windows ingress lossless (WTF-8, OS ingress units) | `aclida-utf_8-wtf_8.ads`; 24 `aclida-os_ingress_*` units in `libs/common/src/`; `.github/workflows/windows.yml` job `windows-ingress` (line 61) | true |
| 20 | 355–403 | Amendment 2026-12-12 (A-U3w-*) | decision history; the splitter grammar is recorded in `workflow/utf8-u3w/win-probe/results.txt` (exists) and stated at ADR-0045 l. 360-371 | true (history) |
| 21 | 405–415 | Terminal width (umwi) | not re-verified in U7-5 | not checked |
| 22 | 416–425 | Interop table: anystrings, UXStrings, VSS conversions | external sibling APIs (`vss-strings-conversions.ads`, `uxstrings5.ads`) are not in the closure | external |
| 23 | 432–433 | "or with the checked constructor of `Aclida.UTF_8` that returns a `Result` with the error offset" | **false.** `Aclida.UTF_8` has no such constructor. The checked form is `Aclida.UTF_8.Validation.Validate (Source : String) return Validation_Result` (`libs/common/src/aclida-utf_8-validation.ads:66`, `Offset` at `:58`); `Validate` has **no postcondition** linking `Is_Ok` to `Is_Well_Formed` (`:66`, no `Post`). `Aclida.UTF_8` does not call it (`validation.ads:17`) | **false** → amendment A-3 |
| 24 | 435–436 | A4: 1.0.0 documents the conversions in a how-to guide page with verified examples in the guide's example crate (migration U7) | no interop how-to under `docs/guide/how-to/` (grep `interop`); no interop example in `libs/cli/examples/` (25 example directories, none for UTF-8 conversion) | **pending U7-4** |
| 25 | 437–439 | Adapters ship only on demand as separate optional crates (`aclida_vss`, …) | none exists; consistent with "on demand" | true |
| 26 | 443–446 | `common` sits below cli, style, reflow, layout, aclida_terminal | `libs/common/alire.toml` is a dependency of style and cli; `libs/style/aclida_style.gpr:14,16` includes `../common/src` (`Source_Dirs`, `posix`/`windows` branch at 14-16) | true |
| 27 | 449 | `common` drops `anystrings ~0.1.0` (`alire.toml:14`, `:22`) | `libs/common/alire.toml` has no anystrings line; the cited lines no longer exist | true (the cited lines are historical) |
| 28 | 451–456 | Units copied from anystrings into `common` | `aclida-utf_8-validation.ad[sb]`, `aclida-utf_8-case_mapping.ad[sb]`, `aclida-utf_8-simple_case.ad[sb]`, `aclida-utf_8-ucd_case_tables.ads` present; decoder is `aclida-utf_8-substitution.ads` | true (the decoder's name differs: `Substitution`, not `anystrings_utf_8_replace`) |
| 29 | 458 | "`Simple_To_Lower` is used in 14 files of `libs/cli/src`" | **false.** `grep -c Simple_To_Lower libs/cli/src` → 0. The unit is `Aclida.UTF_8.Simple_Case` (`aclida-utf_8-simple_case.ads`), used in 9 files of `libs/cli/src` | **false** → amendment A-4 |
| 30 | 459–462 | Unicode 18.0.0 for Aclida tables | `aclida-utf_8.ads:119` `UNICODE_VERSION : constant String := "18.0.0"`; `libs/common/src/aclida-utf_8-ucd_case_tables.ads:24` `UCD_Version : constant String := "18.0.0"`; `tools/ucd/data/18.0.0` present | true |
| 31 | 466–469 | umwi pinned at `20ffbd5` | pin: `tools/ci/siblings.txt:27` (`umwi\|https://github.com/mosteo/umwi.git\|20ffbd514bd3f062f83a56f85b6a5af662894d05`); version comment at `tools/ci/siblings.txt:26` ("UCD 18.0.0 tables (20ffbd5)") | true for the pin; the ADR's line cite `siblings.txt:31-32` is false → amendment A-5 |
| 32 | 463–465 | anystrings case tables generated from UCD 15.1.0 | historical (pre-U2). Now `UCD_Version = 18.0.0` (row 30) | true after U2 (the present tense of l.463 is historical; amendment A-6) |
| 33 | 471–472 | A test compares `UNICODE_VERSION` with the umwi pin | `libs/common/tests/src/aclida_utf_8_case_mapping_tests.adb:329` (`--@covers none: UNICODE_VERSION equals the generated UCD_Version and umwi…`); the gate is `tools/check_unicode_version.sh:41` (compares umwi, `UNICODE_VERSION` and `UCD_Version`) | true |
| 34 | 473–475 | umwi comment names 15.0.0 (`umwi/src/umwi.ads:84`) | external sibling, not in tree | external |
| 35 | 523–528 | L3: vendored, renamed, private, minimal subset of SPARKlib | `aclida-utf_8-vendored_sparklib*.ads` present; **but** `sparklib` is still a dependency: `libs/common/alire.toml:19` `sparklib = "^16.1.0"`, `libs/common/aclida_common.gpr:2` `with "sparklib";`, `aclida-utf_8-sparklib_bridge.ads` | partly true: the vendored subset is used, the sparklib dependency remains. Amendment A-7 (clarification only) |
| 36 | 549–550 | "a SPARK argument splitter that must match the Microsoft C run-time, WTF-8 conversions, and a Windows CI job" | The Windows job exists, but in `.github/workflows/windows.yml` (job `windows-ingress`, line 61), not in `ci.yml` (no Windows job there). The C run-time claim is **superseded** by the 4.1 amendment at ADR-0045 l. 360-371: the splitter follows the GNAT 16 run-time grammar, "the Microsoft C run-time rules are not applied". The recorded vectors show the difference: `prog "a b""c d"` gives one argument `a bc d` under GNAT and `a b"c` and `d` under the CRT (doubled quotes; `ADR-0045` l. 362-363; `workflow/utf8-u3w/win-probe/results.txt`). | false as written (superseded) → amendment A-9 |

Other "will / must" statements (grep `\bwill\b|\bmust\b`, lines 40, 43, 45, 46, 48, 146, 330, 487, 495, 528, 550): rows 9, 10, 11, 12, 13, 19 and 36 cover the tree-checkable ones. Line 43 (a client literal must be provable at the client) and 146 (the prototype must measure provability) are proof-level claims, **not checked** in U7-5 (no proof run, per the scope).

## Pending U7-4 (not false, not yet true)

* Row 24: interop how-to page and its example crate (A4, migration U7). Once U7-4 adds them, re-check the table rows 22 and 24 (the examples must compile and run in the example crate).

## False claims and proposed amendments (wording only)

Each amendment names the file, quotes the current text, and gives the replacement, so it can be applied mechanically.
The file is `docs/adr/0045-utf8-string-type.md` (not edited). Each quoted text is complete sentence(s) of the ADR; where
the ADR wraps a sentence over lines, the quote keeps the ADR's line breaks. None of them changes a decision. They are
for the parent to approve.

### A-1 (row 6, l.76)

Current:

```
anystrings, uxstrings and vss_text leave the dependency closure of every Aclida crate (study § 7).
```

Replacement:

```
anystrings, uxstrings and vss_text leave the dependency closure of every crate under `libs/` (study § 7); the build
checks the resolved solution of each of these crates (`tools/ci/build_all_crates.sh`, `check_closure`). The engine
tracer (`engine/ada_tracer`, not a distributed crate) keeps the registry pin `vss_text = "=26.2.0"`
(`engine/ada_tracer/alire.toml:38`), because `prettier_ada` 26.0.0 depends on it (decision O-2, 2026-12-31).
```

### A-2 (row 9, l.160-162): two replacements in the bullet "String bounds"

Current, first sentence (line 160):

```
The predicate and every operation use zero-based offsets.
```

Replacement:

```
The predicate and its helper functions (`Is_Well_Formed`, `Is_Covered`, `Sequence_Width_At`) use zero-based offsets.
```

Current, last sentence (lines 161-162, starting after "on its content alone. "):

```
Every Aclida function that returns a `String`
  or `UTF_8_String` states `Result'First = 1` in its postcondition.
```

Replacement (the sentence about the slice `S (5 .. 9)` is kept as it is):

```
The text getters of the CLI state `Result'First = 1` in their postcondition (`Get_Value`, `Get_Value_At`,
  `Get_Raw_Value`). Other functions that return a `UTF_8_String`, such as `Name_Of`, state no `Result'First`.
```

### A-3 (row 23, l.430-433)

Current (from "It establishes" in line 430 to "shows both." in line 433):

```
It establishes the predicate with a run-time test
(`if Aclida.UTF_8.Is_Well_Formed (S) then Set_Long_Description (Cmd, S); end if;`, after which the predicate holds
by flow), or with the checked constructor of `Aclida.UTF_8` that returns a `Result` with the error offset. The guide
page shows both.
```

Replacement:

```
It establishes the predicate with a run-time test
(`if Aclida.UTF_8.Is_Well_Formed (S) then Set_Long_Description (Cmd, S); end if;`, after which the predicate holds
by flow). To get the offset of the first error, the caller uses the diagnostic validator
`Aclida.UTF_8.Validation.Validate`, which returns a `Validation_Result` with the offset. `Validate` has no
postcondition, so its result does not establish the predicate for the prover. The guide page shows the test and the
validator.
```

### A-4 (row 29, l.458)

Current:

```
`Simple_To_Lower` is used in 14 files of `libs/cli/src`.
```

Replacement:

```
`Aclida.UTF_8.Simple_Case` is named in 9 files of `libs/cli/src`.
```

### A-5 (row 31, l.466-467)

Current (the complete sentence, verbatim: it starts at line 466 of the ADR and ends on line 467 with `).`, just
before the next sentence `Its generated`; the line break is the one of the file):

```
  * umwi, which owns display width and grapheme clusters, is pinned at `20ffbd5` (`tools/ci/siblings.txt:31-32`, "UCD
    18.0.0 tables (20ffbd5)"; umwi commit `20ffbd5` "chore: refresh Unicode data tables (UCD 18.0.0)").
```

Replacement (the same sentence, same line break; only `31-32` becomes `26-27`: line 26 holds the comment "UCD 18.0.0
tables (20ffbd5)", line 27 the pin). The text from `Its generated` on is not touched:

```
  * umwi, which owns display width and grapheme clusters, is pinned at `20ffbd5` (`tools/ci/siblings.txt:26-27`, "UCD
    18.0.0 tables (20ffbd5)"; umwi commit `20ffbd5` "chore: refresh Unicode data tables (UCD 18.0.0)").
```

### A-6 (row 32, l.463-465)

Current (the complete bullet, lines 463 to 465 of the ADR, verbatim, the three lines as they are in the file):

```
  * anystrings' case tables are generated from UCD **15.1.0** (`anystring/src/anystrings_ucd_case.ads:4-6`,
    "Generated by tools/ucd … from the Unicode Character Database 15.1.0 files"). The copy is regenerated from UCD
    18.0.0 in migration lot U2.
```

Replacement (the same three lines; only "are generated" becomes "were generated"):

```
  * anystrings' case tables were generated from UCD **15.1.0** (`anystring/src/anystrings_ucd_case.ads:4-6`,
    "Generated by tools/ucd … from the Unicode Character Database 15.1.0 files"). The copy is regenerated from UCD
    18.0.0 in migration lot U2.
```

### A-7 (row 35, l.508): clarification, no change of decision

Current (line 508):

```
  * **Removal.** When an Alire sparklib release ships the units, the copy is deleted and only the bridge changes.
```

Replacement (the same line, then a new bullet):

```
  * **Removal.** When an Alire sparklib release ships the units, the copy is deleted and only the bridge changes.
  * **Dependency kept.** `sparklib` 16.1.0 stays a dependency of `common` (`libs/common/alire.toml:19`,
    `libs/common/aclida_common.gpr:2`): the vendored units are added over the released sparklib (see "Minimal" above).
```

### A-8 (row 16, l.172)

Current (fragment of line 172, a complete sentence):

```
No Aclida project file sets `-gnatW8` (`grep -rln gnatW8 libs --include=*.gpr`: 0 files).
```

Replacement:

```
The tracked test project `libs/cli/tests/common/aclida_cli_tests_common.gpr` sets `-gnatW8` in its `Profile_Switches`
(line 17). This ADR does not check whether that profile reaches a source with a non-ASCII literal.
```

### A-9 (row 36, l.549-550)

Current:

```
* Windows needs its own ingress (A3): a `GetCommandLineW` and wide-environment binding, a SPARK argument splitter that
  must match the Microsoft C run-time, WTF-8 conversions, and a Windows CI job.
```

Replacement:

```
* Windows needs its own ingress (A3): a `GetCommandLineW` and wide-environment binding, a SPARK argument splitter that
  follows the GNAT 16 run-time grammar (the 4.1 amendment of 2026-12-12, lines 360-371: the Microsoft C run-time rules
  are not applied), WTF-8 conversions, and a Windows CI job (`.github/workflows/windows.yml`, job `windows-ingress`).
```

## Other observations (not ADR-0045 false claims)

* Rows 27 and 31: cited line numbers in ADR-0045 point to content that no longer exists. Amendments A-5 and the "historical" note cover it; the parent can decide whether to strip them.
* `docs/adr/0045*` line 76 and the ADR-0046 cited lines (see `adr-0046-amendment-draft.md`) are the only cites checked in this pass.

## T3 — tombstone form (ADR-0006, ADR-0018) against `docs/adr/README.md`

README rules: `* Status:` holds exactly one of `proposed | accepted | accepted, partially superseded | deprecated | superseded`; the link lines are `* Supersedes:` / `* Superseded by:` (reciprocal); the date line records amendments.

| ADR | Status line | Superseded-by line | Date line | Verdict |
|---|---|---|---|---|
| 0006 | `* Status: superseded by ADR-0045 (human decision …)` (link text stripped here) | `* Superseded by: ADR-0045 (whole record: …)` (line 5) | `2026-12-24; amended 2026-10-06 …; superseded 2026-12-01` | the pointer exists and is reciprocal (ADR-0045 `Supersedes:` l.9). **The Status value is not the README's exact word:** it carries "by ADR-0045" and a decision reference. The README index row says `superseded`. |
| 0018 | `* Status: superseded by ADR-0045 (human decision …)` (link text stripped here) | `* Superseded by: ADR-0045 (whole record: …)` (line 6) | `2026-06-09; amended 2026-10-06 …; superseded 2026-12-01` | same as 0006 |

The README form for a tombstone is `* Status: superseded` plus the `* Superseded by:` line, which both files already have. The `template.md` form (`superseded by ADR-XXXX`) is looser. **Result: no field is missing; the status wording deviates from the README's exact-value rule.** Per the brief, nothing was changed. Draft fix (for the parent, not applied): `* Status: superseded` in both headers, the pointer stays on the `* Superseded by:` line, and the human decision reference moves into the Date line.
