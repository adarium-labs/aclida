# ADR-0045 check against the built tree (U7-5, 2026-12-31)

Scope: read-only check of `docs/adr/0045-utf8-string-type.md` (not edited) against the tree at `1e3b6501` plus the U7-5 edits. Verdicts: **true**, **false**, **pending U7-4** (the claim is for the interop guide and its example crate, which do not exist yet), or **external** (the claim is about a sibling crate that is not in the closure, so it cannot be checked in this tree).

## Table: claim (ADR line) → built state → verdict

| # | ADR line | Claim | Built state (file:line / command) | Verdict |
|---|---|---|---|---|
| 1 | 3, 8 | Status `accepted`, Date 2026-12-01 | header line 3 and 8 | true |
| 2 | 9–10 | Supersedes ADR-0006 and ADR-0018 (whole record) | `docs/adr/0006…md` header `Superseded by: ADR-0045`; `docs/adr/0018…md` header `Superseded by: ADR-0045` | true |
| 3 | 11–12 | Constrained by ADR-0003, 0015, 0019, 0044 | the four files exist in `docs/adr/` | true |
| 4 | 67 | Chosen: P2, S2, R2 (WTF-8, A3), H1, L3 (A1) | `libs/common/src/aclida-utf_8.ads:114` (P2 predicate); `aclida-utf_8_storage.ads:65,67` (S2 invariant on `Unbounded_String`); `aclida-utf_8-wtf_8.ads` (A3); `aclida-utf_8-vendored_sparklib*.ads` (L3); package in `libs/common` (H1) | true |
| 5 | 71–74 | Text is UTF-8 in Ada `String`; index is a byte index | `aclida-utf_8.ads:114` `subtype UTF_8_String is String with Dynamic_Predicate …` | true |
| 6 | 76 | anystrings, uxstrings, vss_text leave the closure of every Aclida crate | `grep -i 'anystring\|uxstring\|vss' libs/*/alire.toml tools/ci/siblings.txt` → no match (rc 1). **Exception:** `engine/ada_tracer/alire.toml:38` keeps `vss_text = "=26.2.0"` (decision O-2, Codex 8a3c3af9). The engine tracer is not a distributed crate. | true for `libs/*`; add the O-2 exception (amendment A-1) |
| 7 | 77 | `Character_Type`, `String_Type`, `To_String_Type`, `STRING_TYPE` disappear from Aclida | `grep -rln 'String_Type\b\|To_String_Type\|Character_Type\|STRING_TYPE' libs/*/src libs/*/alire.toml libs/*/*.gpr` → only `libs/common/src/aclida-utf_8-anystrings_provenance.README.md` (documentation). `grep String_Types tools libs engine (*.ad[sb])` → none (O-3 done) | true |
| 8 | 141–146 | P2 prototype must measure provability | historical (study); not checked | not checked (historical) |
| 9 | 160 | "The predicate and every operation use zero-based offsets" | `Is_Well_Formed` uses zero-based `Offset` (`aclida-utf_8.ads:98–99`); but `Get_Raw_Value'Result'First = 1` (`libs/cli/src/aclida-cli-arguments.ads:1613`, and D3a l.231 says the same for text getters) | ambiguous: true for the predicate, false as "every operation" (getters return 1-based `String`). Amendment A-2 |
| 10 | 40 | The 1.0.0 public API must not name a storage type | `grep -ln Unbounded_String libs/cli/src/*.ads libs/common/src/aclida-utf_8.ads libs/common/src/aclida-containers*.ads` → no match; the only `Unbounded_String` is the private full view of `Stored_String` (`aclida-utf_8_storage.ads:28,65`) | true |
| 11 | 45 | Validity must survive storage (type invariant) | `aclida-utf_8_storage.ads:67` `with Type_Invariant => Aclida.UTF_8.Is_Well_Formed (…)` | true |
| 12 | 46 | A raw non-UTF-8 Unix path reaches the handler unchanged (D3b) | `Get_Raw_Value` exists (`aclida-cli-arguments.ads:1612`) | true |
| 13 | 48 | The parser must not import rendering | `grep '^with' libs/cli/src/aclida-cli-parsing-parser.ad[sb] \| grep -i 'style\|terminal\|reflow\|umwi'` → none | true |
| 14 | 160–163 | Concatenation costs the caller the length check | Ada semantics; not a tree claim | not checked |
| 15 | 168 | Name `UTF_8_String` homonymous with `Ada.Strings.UTF_Encoding.UTF_8_String` | Ada library fact | true (not a tree claim) |
| 16 | 171 | Non-ASCII literal is UTF-8 only without `-gnatW8` | `libs/cli/aclida_cli.gpr` (switches `-gnat2022 -gnata -gnatwe`, no `-gnatW8` on the library; tests add it per KI-004 history) | true for `libs/cli`; not re-checked for every project |
| 17 | 209, 216 | `Aclida.UTF_8_Storage` is a private child of `Aclida`; nothing public names the store | `aclida-utf_8_storage.ads:28,30` `private with Ada.Strings.Unbounded; private package Aclida.UTF_8_Storage` | true |
| 18 | 231 | Text getter returns `UTF_8_String` with `Result'First = 1` | raw getter: `aclida-cli-arguments.ads:1613` `Post => Get_Raw_Value'Result'First = 1`; text getter not re-checked here | true for the raw getter; text getter pending a grep of `Get_Value` posts |
| 19 | 291–353 | Windows ingress lossless (WTF-8, OS ingress units) | `aclida-utf_8-wtf_8.ads`; 24 `aclida-os_ingress_*` units in `libs/common/src/`; `.github/workflows/windows.yml` (job `windows-ingress`) | true |
| 20 | 355–403 | Amendment 2026-12-12 (A-U3w-*) | decision history; not re-verified | not checked |
| 21 | 405–415 | Terminal width (umwi) | not re-verified in U7-5 | not checked |
| 22 | 416–425 | Interop table: anystrings, UXStrings, VSS conversions | external sibling APIs (`vss-strings-conversions.ads`, `uxstrings5.ads`) are not in the closure | external |
| 23 | 432–433 | "the checked constructor of `Aclida.UTF_8` returns a `Result` with the error offset" | **false.** `Aclida.UTF_8` has no such constructor. The checked form is `Aclida.UTF_8.Validation.Validate (Source : String) return Validation_Result` (`libs/common/src/aclida-utf_8-validation.ads:66`, `Offset` at `:58`); `Aclida.UTF_8` does not call it (`validation.ads:17`) | **false** → amendment A-3 |
| 24 | 435–436 | A4: 1.0.0 documents the conversions in a how-to guide page with verified examples in the guide's example crate (migration U7) | no interop how-to under `docs/guide/how-to/` (grep `interop`); no interop example in `libs/cli/examples/` (25 example directories, none for UTF-8 conversion) | **pending U7-4** |
| 25 | 437–439 | Adapters ship only on demand as separate optional crates (`aclida_vss`, …) | none exists; consistent with "on demand" | true |
| 26 | 443–446 | `common` sits below cli, style, reflow, layout, aclida_terminal | `libs/common/alire.toml` is a dependency of style and cli (`libs/style/aclida_style.gpr:14,16` includes `../common/src`) | true |
| 27 | 449 | `common` drops `anystrings ~0.1.0` (`alire.toml:14`, `:22`) | `libs/common/alire.toml` has no anystrings line; the cited lines no longer exist | true (the cited lines are historical) |
| 28 | 451–456 | Units copied from anystrings into `common` | `aclida-utf_8-validation.ad[sb]`, `aclida-utf_8-case_mapping.ad[sb]`, `aclida-utf_8-simple_case.ad[sb]`, `aclida-utf_8-ucd_case_tables.ads` present; decoder is `aclida-utf_8-substitution.ads` | true (the decoder's name differs: `Substitution`, not `anystrings_utf_8_replace`) |
| 29 | 458 | "`Simple_To_Lower` is used in 14 files of `libs/cli/src`" | **false.** `grep -c Simple_To_Lower libs/cli/src` → 0. The unit is `Aclida.UTF_8.Simple_Case` (`aclida-utf_8-simple_case.ads`), used in 9 files of `libs/cli/src` | **false** → amendment A-4 |
| 30 | 459–462 | Unicode 18.0.0 for Aclida tables | `aclida-utf_8.ads:119` `UNICODE_VERSION : constant String := "18.0.0"`; `libs/common/src/aclida-utf_8-ucd_case_tables.ads:24` `UCD_Version : constant String := "18.0.0"`; `tools/ucd/data/18.0.0` present | true |
| 31 | 466–469 | umwi pinned at `20ffbd5` (`tools/ci/siblings.txt:31-32`) | pin is `tools/ci/siblings.txt:27` (`umwi\|…\|20ffbd514bd3f062f83a56f85b6a5af662894d05`); the cited lines 31–32 are not the umwi entry | true for the pin; **line cite false** → amendment A-5 |
| 32 | 463–465 | anystrings case tables generated from UCD 15.1.0 | historical (pre-U2). Now `UCD_Version = 18.0.0` (row 30) | true after U2 (the present tense of l.463 is historical; amendment A-6) |
| 33 | 471–472 | A test compares `UNICODE_VERSION` with the umwi pin | `libs/common/tests/src/aclida_utf_8_case_mapping_tests.adb:329` (`--@covers none: UNICODE_VERSION equals the generated UCD_Version and umwi…`) | true |
| 34 | 473–475 | umwi comment names 15.0.0 (`umwi/src/umwi.ads:84`) | external sibling, not in tree | external |
| 35 | 523–528 | L3: vendored, renamed, private, minimal subset of SPARKlib | `aclida-utf_8-vendored_sparklib*.ads` present; **but** `sparklib` is still a dependency: `libs/common/alire.toml:19` `sparklib = "^16.1.0"`, `libs/common/aclida_common.gpr:2` `with "sparklib";`, `aclida-utf_8-sparklib_bridge.ads` | partly true: the vendored subset is used, the sparklib dependency remains. Amendment A-7 (state the remaining dependency) |
| 36 | 549–550 | WTF-8 conversions must match the Microsoft C run-time and a Windows CI job | `.github/workflows/windows.yml` exists | true (match with the C run-time: not re-checked) |

Other "will / must" statements (grep `\bwill\b|\bmust\b`, lines 40, 43, 45, 46, 48, 146, 330, 487, 495, 528, 550): rows 9, 10, 11, 12, 13, 19 and 36 cover the tree-checkable ones. Line 43 (a client literal must be provable at the client) and 146 (the prototype must measure provability) are proof-level claims, **not checked** in U7-5 (no proof run, per the scope).

## Pending U7-4 (not false, not yet true)

* Row 24: interop how-to page and its example crate (A4, migration U7). Once U7-4 adds them, re-check the table rows 22 and 24 (the examples must compile and run in the example crate).
* Row 18: text getter `Result'First = 1` (grep `Get_Value` posts in `libs/cli/src/aclida-cli-arguments.ads`).

## False claims and proposed amendments (wording only)

Each proposed sentence is a wording amendment. None changes the decision. Nothing in `docs/adr/0045*` was edited. These are for the parent to decide.

* **A-1 (row 6, l.76).** After "leave the dependency closure of every Aclida crate", add:
  > The engine tracer (`engine/ada_tracer`, not a distributed crate) keeps the registry pin `vss_text = "=26.2.0"` (`engine/ada_tracer/alire.toml:38`): `prettier_ada` 26.0.0 depends on it (decision O-2, 2026-12-31). The rule covers the crates under `libs/`.
* **A-2 (row 9, l.160).** Replace "The predicate and every operation use zero-based offsets" with:
  > The predicate and the offsets of `Aclida.UTF_8` use zero-based offsets; the argument getters return text whose `'First` is 1 (`Get_Raw_Value'Result'First = 1`).
* **A-3 (row 23, l.432–433).** Replace "the checked constructor of `Aclida.UTF_8` that returns a `Result` with the error offset" with:
  > the checked validator `Aclida.UTF_8.Validation.Validate`, which returns a `Validation_Result` with the error offset.
* **A-4 (row 29, l.458).** Replace "`Simple_To_Lower` is used in 14 files of `libs/cli/src`" with:
  > `Aclida.UTF_8.Simple_Case` (the ported case mapping) is used in 9 files of `libs/cli/src` (2026-12-31).
* **A-5 (row 31, l.466–467).** Replace the cited lines `siblings.txt:31-32` with `siblings.txt:27`.
* **A-6 (row 32, l.463–465).** Change the present tense to the history: "anystrings' case tables were generated from UCD 15.1.0; Aclida's copy is regenerated from UCD 18.0.0 (lot U2, `UCD_Version`)".
* **A-7 (row 35, l.494–528).** Add after the L3 decision:
  > `sparklib 16.1.0` remains a dependency of `common` (`libs/common/alire.toml:19`) for the bridge `Aclida.UTF_8.SPARKlib_Bridge`; the vendored subset is the proof surface of `Aclida.UTF_8`.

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
