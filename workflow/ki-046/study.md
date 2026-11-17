# KI-046 study: the uxstring split cost

**Status:** study only. No production change. Branch `ki-046/study`, base `8011306e`.
**Date:** 2026-11-17. **Platform:** Linux x86_64, 8 cores, 16 GiB, GNAT 15.2.1 (`alr` default).
**Sources:** `libs/cli` at `8011306e`; anystrings at `95a76cf` (`../anystring`, which resolves to `/home/heziode/workspaces/anystring`); uxstrings 0.9.4; simple_components 4.81.1.

## Summary

- **Root cause (anystring side).** The uxstring back end pins `UXS_VARIANT = UXS1` (`anystring/alire.toml:25`). In UXS1, `UXStrings.Element` is `Get_Unicode`, which calls `Skip (Index - 1)` from the start of the buffer, so one `Element` costs O(index). anystring's `To_Wide_Wide_String` (`uxstring_operations.adb:269-278`) calls `Element` for every index, so one whole-value conversion is O(L²) in code points.
- **Root cause (Aclida side).** One option occurrence with an attached value of N fields causes about **262** whole-value conversions with default capacities. Four of them come from each extracted field, two of which are `Pre` re-counts that `-gnata` evaluates on every call. The conversions are spread over the lexer, the root bind loop and `Delimited_Field`/`Delimited_Field_Span`.
- **Other quadratic sites found** (not in KI-046): `Split_By_Char` (public `Split_By_Delimiter`/`Parse_And_Validate`) uses `Element` per character; `From_Wide_Wide_String` appends one code point at a time; the **lexer converts every argv token** (`aclida-cli-parsing-lexer.adb:602`), so a single long argument without delimiters is quadratic too.
- **Measured.** uxstring N = 1000 → 2000 fields: 12.3 s → 61.1 s. Standard: flat at 0.3 s. A single 131 000-character argument: 93.1 s on uxstring, 0.21 s on standard.
- **Recommendation.** Fix the root in anystring first (option A: linear `To_Wide_Wide_String` and `From_Wide_Wide_String` for uxstring). Then reduce Aclida's conversions to a constant (option B). Aclida-only changes cannot make a long single argument linear, so A is required.

## Corrections to KI-046

| KI-046 says | Verified now |
|---|---|
| `Bind_Option_Value` at `root_command.adb` 4901-4919 | 5268-5286 (count 5270, field 5282, span 5284) |
| parser calls at `parser.adb` 713 and 743 | 690 (space-separated value count) and 720 (per continuation token). The attached form (`--opt=value`, lines 626-636) does not count at all |
| `Arguments` per-field calls at 482-483 | 487-488 (`Split_Option_Value`) |
| `Split_By_Char` "is not on this path" | True for the command line. It is itself quadratic on uxstring (per-character `Element`, `Slice` per field) |
| the cost is `To_Wide_Wide_String` in anystring | The loop is linear on UXS5 (the uxstrings default). It is quadratic only because anystring pins UXS1. See § 2 |
| "the `Skip` helper body was not read" | Read: `Strings_Edit.UTF8.Skip` (simple_components 4.81.1, `strings_edit-utf8.adb:330-345`) loops `Get` `Count` times |

## 1. Call graph (`8011306e`)

Attached form, `--include=V` with `V` of N fields and the study's `options_demo` (`Delimiters => ","`, `Repeatable`). `WVC` = whole-value conversion of `V` (or of the argv token).

| # | Site (file:line) | What it calls | WVC |
|---|---|---|---|
| 1 | `lexer.adb:766` → `Assign_Locations` (`lexer.adb:597-639`), line 602 | `To_Wide_Wide_String (Arg)'Length` on the whole argv token, once per argv element | 1 |
| 2 | `parser.adb:626-636` | Attached value: `AST.Make_Option` only, **no count** | 0 |
| 3 | `root_command.adb:5270` (`Bind_Option_Value`) | `Ari.Delimited_Field_Count (Value, Delimiters)`: `arity.adb:508` (delimiters) and `:510` (whole value) | 1 |
| 4 | `root_command.adb:5276-5285`, loop K = 1 .. 65 | Per field, before the overflow exit (`:5279`) | 4 × 65 |
| 4a | `root_command.adb:5282` → `arity.adb:520` `Delimited_Field` | `Pre` (`arity.ads:385`) runs `Delimited_Field_Count` (`:510`, 1 WVC). Body: `:528` (1 WVC), `Wide_Field_Span` (linear scan, `:481-497`), `From_Wide_Wide_String` of the field | 2 |
| 4b | `root_command.adb:5284` → `arity.adb:539` `Delimited_Field_Span` | `Pre` (`arity.ads:395`, 1 WVC). Body: `:542` (1 WVC) | 2 |
| 5 | `Bind_One_Value` → `Mirror` | Stores the field, no further conversion of `V` | 0 |

**Total: 1 + 0 + 1 + 4 × 65 = 262** for the attached form with default capacities (`Max_Extended_Options` = 64). The loop stops at K = 66 because the 65th occurrence sets `Context_Overflow` (`root_command.adb:5163`, `:5279`). The general formula is `4 × (Max_Extended_Options + 1) + 2`. The space-separated form adds the parser count at `parser.adb:690`, plus one per continuation token (`:720`).

`-gnata` is on for every build of `libs/cli` (`aclida_cli.gpr`, the `Compiler` package has `-gnata` in both branches), so the `Pre` counts run.

Per backend, the cost of one WVC of a value of length L (code points) is:

| Backend | Cost of one WVC | Source |
|---|---|---|
| `standard` | O(L): decode of the byte buffer | `standard/…operations.adb:253` |
| `wide_string` | O(L) | `wide_string/…operations.adb:221` |
| `wide_wide_string` | O(L): index loop | `wide_wide_string/…operations.adb:28` |
| `vss` | O(L): one fill (`VSS.Strings.Conversions.To_Wide_Wide_String`) | `vss_text/source/text/implementation/vss-strings-conversions.adb:375-388` |
| `uxstring` | **O(L²)** on UXS1 (see § 2). Linear on UXS5 | `uxstring_operations.adb:269-278` + `uxstrings1.adb:199, 433-440` |

So the 262 conversions cost O(262 · L) on the linear backends and O(262 · L²) on uxstring. Worked example: N = 1000 gives L = 3 892 characters. That is about 7.6 M `Skip` steps per conversion, times 262 conversions, about 2 G steps.

## 2. Root cause split

### (a) anystring's per-call cost (per backend)

- **UXS1 (uxstring, as pinned).** `Element` → `Get_Unicode` → `Skip (Source.Chars.all, Pointer, Index - 1)`: O(index). `To_Wide_Wide_String` calls `Element` for every index, so it is O(L²). The same pattern applies to `From_Wide_Wide_String` (`uxstring_operations.adb:280-296`): one `UXStrings."&"` per code point, measured below.
- **UXS5 (uxstrings default).** `Element` is `Source.Chars (Source.Chars'First + Index - 1)` on a UTF-32 array (`uxstrings5.adb:318-319`), so O(1). The same anystring loop is linear there. Measured below: 47 µs at L = 8 000 (default variant) against 145 ms under UXS1.
- **Why the pin matters.** `anystring/alire.toml:25` (`UXS_VARIANT.set = "UXS1"`) is in the `[environment]` of anystrings. Alire propagates it, so every Aclida build that uses anystrings gets UXS1. A spike that did not depend on anystrings used UXS5 and was fast; the first version of this study measured the wrong variant until this was found.
- **vss.** `vss_operations.adb:91-95`: `Element` converts the whole string on every call. An `Element` loop is therefore O(L²) on vss too. Aclida's count and field path does not loop over `Element` (only one conversion per helper call), so it stays linear on vss. `Split_By_Char` does loop over `Element` and is quadratic on vss (code reading; not measured, see § 8).

### (b) Aclida's repeated conversions

- 262 WVC per occurrence, as in § 1. Four of them per field are `Pre` re-counts (`arity.ads:385`, `:395`) and the field bodies, so each field costs four conversions where one would suffice.
- The lexer converts the whole argv token (`lexer.adb:602`) and then the parser and binder convert the value again. A single long argument without delimiters therefore costs 2 WVC (lexer + root count). That is why the single-argument case is quadratic too.
- The root loop does stop at the overflow, but only after the 65 fields have been converted 4 times each.
- `Split_By_Char` (`arity.adb:396-448`): `Element (Input, Pos)` for each Pos (`:427`, `:443`) and `Slice` per field (`:429`, `:442`). On UXS1 that is O(L²) + O(L · F). It is public (`Split_By_Delimiter`, `Parse_And_Validate`) and SPARK-on (`arity.ads:55-56`).

## 3. Measurements

### 3.1 The `options_demo` matrix

Built per backend with `STRING_TYPE=<backend> alr -n build` in `libs/cli/examples/options_demo` (`obj/<backend>`; `bin/` copied aside after each build; binaries in `/tmp/ki046-bin/`). Timed with `alr -n exec -- <binary> --include=… -i c`, one run each, wall clock. `alr -n exec` adds about 0.25 s (visible on the standard rows).

| Case | uxstring wall (s) | standard wall (s) | Exit | Output |
|---|---:|---:|---|---|
| fields N = 500 | **2.91** | 0.25 | 1 | `too many options and values at '--include' (limit 64)` (both) |
| fields N = 1 000 | **12.33** | 0.31 | 1 | same |
| fields N = 2 000 | **61.06** | 0.34 | 1 | same |
| single value 2 000 chars, no comma | 0.32 | 0.32 | 0 | accepted |
| single value 4 000 chars | 0.41 | 0.26 | 0 | accepted |
| single value 8 000 chars | 0.61 | 0.32 | 0 | accepted |
| single value 32 000 chars | 5.46 | 0.24 | 0 | accepted |
| single value 65 000 chars (separate run) | 27.85 | not run | 0 | accepted |
| single value 131 000 chars | **93.10** | 0.21 | 0 | accepted |

- The output is the same on both backends for the field cases, so the difference is parse cost only.
- Scaling. Fields: N 500 → 1 000 is ×4.2, and 1 000 → 2 000 is ×4.95 on uxstring; flat on standard. Single value: 32 000 → 131 000 characters (×4.1 in length) is ×17 on uxstring (quadratic), ×0.9 on standard.
- The 131 000-character case is the largest argument Linux accepts for one string (`MAX_ARG_STRLEN` 128 KiB). The first try at 131 071 characters failed at `execve` (E2BIG) because the `--include=` prefix pushed the argument over the limit. The run at 131 000 is the valid one.
- Model check (§ 3.3): with 4.5 ns per `Skip` step (measured below, `-O2` spike), 262 WVC predict 46.7 s for N = 2 000 (measured 60.7 s); two WVC predict 77 s for 131 000 characters (measured 93.1 s). The ratio is 1.2 to 1.3, which is within the expected difference between the `-Og -gnato` example build and an `-O2` spike. Scaling and order of magnitude are consistent with the call count.

### 3.2 The spike (`/tmp/ki046-spike`, not committed)

Built with `UXS_VARIANT=UXS1` (the variant anystrings pins). `Element_Loop` is anystring's `To_Wide_Wide_String` copied verbatim. `Linear` is `UXStrings.To_Unicode`. Both results compared with `=`.

| L (code points) | UXS1 `Element` loop | UXS1 `To_Unicode` | Same result |
|---:|---:|---:|---|
| 1 000 | 3.17 ms | 26 µs | yes |
| 2 000 | 9.25 ms | 26 µs | yes |
| 4 000 | 35.3 ms | 27 µs | yes |
| 8 000 | 145.3 ms | 51 µs | yes |
| 16 000 | (not run) | 115 µs | |
| 32 000 | (not run) | 216 µs | |
| 1 000 000 | (not run) | 7.8 ms | |

| L | `From_Wide_Wide_String` loop (anystring shape, UXS1) |
|---:|---:|
| 2 000 | 3.2 ms |
| 4 000 | 13.2 ms |
| 8 000 | 78.7 ms |

Default variant, for contrast (UXS5, `Element` loop): 47 µs at L = 8 000 (linear), same results.

- UXS1 `Element` loop per step: 145 ms / 32 M steps ≈ 4.5 ns.
- `To_Unicode` is about 2 800× faster at L = 8 000 and linear: 6.4 ns per code point at 8 000 characters, 7.8 ns at 1 000 000.

### 3.3 What was not measured

- The effect of options A and B on the Aclida binary (no fix was made). The predictions in § 4 are from the model above.
- The UXS5 variant through Aclida. anystrings pins UXS1 and the pin cannot be overridden from the shell.
- vss, standard and wide back ends for `Split_By_Char`.

## 4. Options

Complexity below is the cost of one WVC of a value of length L, and the total for the attached N-field case (262 WVC). Predictions use the 4.5 ns UXS1 step and the 6.4 ns UXS linear step.

| Option | uxstring after | standard / wide / vss after | Files | SPARK / proof | Tests | Risk | Cost |
|---|---|---|---|---|---|---|---|
| **Baseline** | O(L²) per WVC; 262 WVC (N = 2 000: 61 s; 131 000 chars: 93 s) | O(L) per WVC; 262 WVC linear | — | — | — | — | — |
| **A.** anystring: `To_Wide_Wide_String` (uxstring) = `UXStrings.To_Unicode (Source)`; `From_Wide_Wide_String` = encode to UTF-8, then `From_UTF_8` (no per-character `&`) | O(L) per WVC. Predicted N = 2 000: 262 × 0.06 ms ≈ 15 ms + alr overhead. 131 000 chars: about 2 ms | unchanged | `anystring/src/strings/uxstring/uxstring_operations.adb:269-296` (+ tests in anystring). Aclida: pin bump only (path pin today) | none (anystring is not SPARK-checked by libs/cli) | anystring: equality test of the new `To_Wide_Wide_String` against the `Element` loop, on valid multibyte and invalid UTF-8 under UXS1 | Equal result by construction (same decoder: `Get`). Needs a sibling change, CI and a release for publication | S (one-line body + one encoder + tests). Publication is a human decision |
| **B.** Aclida: convert once per occurrence and split the wide string; `Length` instead of `To_Wide_Wide_String'Length` in the lexer (`lexer.adb:602`); remove the `Pre` re-count (`arity.ads:385, 395`); rewrite `Split_By_Char` on one wide string | Constant: 1 WVC (count and split share it; the lexer uses `Length`). Predicted N = 2 000: 39.5 M × 4.5 ns ≈ 0.18 s. Still quadratic for one long argument without delimiters: 131 000 chars ≈ 39 s (1 WVC). A single long field *with* a delimiter also pays the per-character `From_Wide_Wide_String` (≈ 21 s for 131 000 chars) until A lands | O(L) for the split; O(L²) for `From_Wide_Wide_String` on uxstring until A | `arity.ads/.adb` (internal API: `Delimited_Field*` replaced by one split returning fields and spans), `arguments.adb:477-491`, `root_command.adb:5268-5286`, `parser.adb:690, 720`, `lexer.adb:602` | `Split_By_Char` is SPARK-on (`arity.ads:55-56`). New code must stay SPARK-off or be proven (libs/cli is an AoRTE/Silver target, ADR-0003). `tools/proof_baseline/cli.txt` has no arity entries, so no baseline change is expected. gnatprove not run here | `aclida_option_delimiter_tests`, `aclida_captured_run_tests` reference the old API; run on all backends | Medium: parser and binder touched. Behaviour equivalence is covered by the existing suites | M |
| **C.** A + B | Linear, one conversion per value. Predicted N = 4 000: well under 1 ms of conversions (A alone: about 32 ms) | O(L) | union of A and B | as B | as A and B, plus the time-bounded test (§ 7) | as B | M + S |
| **D.** Bound the scan: stop after the cap of delimiters | The cap bounds the number of fields extracted (work), not the conversion cost. Without A it does not bound the O(L²) conversions. With A it removes the O(L) scan beyond the cap | same | `arity.adb` (count/split) | as B | exactness test (below) | see below | S (on top of B) |
| **E.** Switch anystrings to `UXS_VARIANT = UXS5` (O(1) `Element`) | `Element` loops become O(1) in Aclida and anystring. Everything else as A | same | `anystring/alire.toml:25` | none | anystring: full suite (the UXS1 comment at `uxstring_operations.adb:181` says the representation matters) | **Behaviour change**: UXS5 stores validated UTF-8, UXS1 raw bytes "as given to From_UTF_8". Invalid UTF-8 handling may differ | S code, M behaviour review. Not recommended without a human decision |
| **F.** Upstream UXStrings: an O(1) (or cached) index on UXS1 | Would fix `Element` for everyone | — | outside this repo | — | — | Timeline outside our control | optional report |

**D: observable behaviour.** The overflow error names the option spelling, not the value (`root_command.adb:5163`, `Context_Overflow := Label`). So capping the scan does not change its text. The cap must stay large enough not to change acceptance:

- The parser stops consuming continuation tokens at `Max_Values` (`parser.adb:692`, `:718-720`), which is 256 (`arity.ads:64`). A cap below 256 would change which argv tokens belong to the occurrence.
- The root bind binds up to `Max_Extended_Options + 1` occurrences before it overflows. `Max_Extended_Options` is configurable up to 512 (`alire.toml`). A cap below that would silently drop fields.

So the cap must be `max (Max_Values, Max_Extended_Options) + 1`. With defaults this is 257. Under that cap the outputs are identical. This is an implementation detail for lot L2, not a design decision.

## 5. Recommendation

1. **Land A first, in anystring** (sibling repo, its own commit and CI). It is the only change that makes a single long argument linear on uxstring (the lexer, the count and the field extraction all use `To_Wide_Wide_String`). It removes the root cause; the rest of Aclida benefits without changes.
2. **Land B in Aclida**: one split per occurrence, `Length` in the lexer, no `Pre` re-count, `Split_By_Char` on one wide string. It cuts the conversion count from 262 to 1, and fixes `Split_By_Char` on uxstring and vss, which A does not reach.
3. **D** is optional defence on top of B. Its cap is `max (Max_Values, Max_Extended_Options) + 1`.
4. **E** only after a separate behaviour study. **F** as an optional upstream report.

Order: A (anystring, tests, pin bump in `libs/cli/alire.toml`, anystring CI) → B and the lexer change (Aclida) → D (optional) → the time-bounded regression test.

## 6. Open questions for the human

1. **Publish the anystring change?** Either a new anystrings version and tag (needs the CI of `adarium-labs/anystring` and a `~0.3` bump in `libs/cli/alire.toml`), or keep the path pin until the change is released. The pin is a path to `../anystring`, so local work does not need a publish.
2. **UXS1 or UXS5?** Keep anystring's current UXS1 pin (raw-byte representation) or move to UXS5 (O(1) `Element`, validated UTF-8). This decides whether anystring and Aclida can keep `Element`-based helpers, and it changes how invalid UTF-8 is handled.
3. **Regression-test budget.** The proposed budget is 2 s for N = 4 000 fields on uxstring. Predicted after A alone: about 32 ms (60× margin). Before the fix: about 270 s (predicted). Acceptable for CI, or should the test use a smaller N with a stricter ratio check?
4. **Scope of `Split_By_Char`.** It is public (`Split_By_Delimiter`, `Parse_And_Validate`), SPARK-on, and quadratic on uxstring and vss. Include it in this KI or split it into its own?
5. **Other whole-value sites.** `root_command.adb:4253` (`Loc_Text`), `:7888` (`Token_Text`, per diagnostic), `completion-engine.adb:538` (per completion), `command-serialization.adb:156, 1199`, `help/renderer.adb:187` and `help/list_layout.adb:256` (`Delimiters`, short), `diagnostics-rendering.adb:186-234` (per-character `To_Wide_Wide_String`). These are not on the argv path and were not measured. Audit now or later?
6. **Update KI-046.** The study proposes replacing the 2026-11-03 table with § 3.1, correcting the line numbers and recording the UXS1 finding. Approve?
7. **Upstream report** to UXStrings (`Element` is O(index) under UXS1): file it or not?

## 7. Implementation lots and gates

Each lot has an oracle that must pass before the next. Gates use the backend binaries directly (CLAUDE.md), with `STRING_TYPE` set for each run.

| Lot | Scope | Gate |
|---|---|---|
| **L1** anystring (sibling) | `uxstring_operations.adb`: `To_Wide_Wide_String` via `UXStrings.To_Unicode`; `From_Wide_Wide_String` via UTF-8 encode and `From_UTF_8`. Tests: equality with the old loop on valid multibyte and invalid UTF-8 under UXS1; timing test (linear growth) | anystring test suite on `uxstring` and `vss`; the spike rerun shows the Element loop gone |
| **L2** Aclida arity | One split per occurrence: `arity.ads/.adb` (new internal function returning fields and spans; `Pre` removed; `Split_By_Char` on one wide string; cap per § 4 D if taken); callers `arguments.adb:477-491`, `root_command.adb:5268-5286`, `parser.adb:690, 720` | `gmake test` on `standard`, `uxstring`, `vss`, `wide_string`, `wide_wide_string`; existing `aclida_option_delimiter_tests` and `aclida_captured_run_tests` pass; `gnatprove` on `arity` (SPARK-on part unchanged or proven) |
| **L3** Aclida lexer | `lexer.adb:602` (and 614, 617 if needed): `Length` instead of `To_Wide_Wide_String'Length` | `gmake test` on the same five backends; `gmake e2e` |
| **L4** regression test | See below | the test passes on all five backends; it fails on the pre-fix code for uxstring |
| **L5** validation | Rerun § 3.1 on the fixed tree (same N, same single-value sizes) and record the table in KI-046 | the table shows linear growth on uxstring |

**Regression test (L4), designed not to be flaky:**
- Input: one `--include` value of 4 000 fields (about 18 900 characters). The expected result is the usage error `too many options and values at '--include' (limit 64)`, not a successful parse.
- Budget: the parse must return within 2 s, timed with `Ada.Real_Time`. Predicted after A alone: about 32 ms of conversions (60× margin); after A + B, well under 1 ms. Before the fix: about 270 s predicted (measured 61 s at N = 2 000, so 4 000 is about 4× that), so the test fails clearly.
- Expected result asserted too, so a quiet change in the error message fails the test.
- Runs on every backend. Standard, wide and vss are fast before and after; the test documents that.
- If the 2 s budget proves too tight on CI, the fallback is a ratio test: time(N = 4 000) / time(N = 500) ≤ 20. Linear growth gives about 8 (4 000/500); quadratic gives about 60 (predicted). Less absolute, more relative.

## 8. Not verified

- **vss.** `Split_By_Char` is quadratic on vss by code reading (`vss_operations.adb:91-95`). Not measured. The vss gate must measure it.
- **`Split_By_Char` and the public API** were not timed; only the command-line path was.
- **Other sites** in § 6.5 were not timed or traced.
- **The effect of A and B** on the binary is predicted, not measured.
- **gnatprove** was not run on arity.
- **Count of 262 WVC** is from code reading. Timing is consistent with it (§ 3.1), but no counter was added.
- **`root_command.adb:5762`** (`Split_Option_Value` on `Elements`) was not traced.
- **UXS1 `Element` as the cause** is established by the spike (variant switch from 47 µs to 145 ms at L = 8 000) and the code. The UXS5 Aclida run was not measured because anystrings pins UXS1.

## 9. Environment and side effects

- The worktree had no `alire.lock` for `libs/cli` or `examples/options_demo` (they are gitignored). A fresh `alr` solve gave an empty solution (`GPR_PROJECT_PATH` without `aclida_cli`). Copying the two lock files from the main checkout (`/home/heziode/workspaces/aclida-next/…`, read only) fixed it. Those copies are gitignored and not committed.
- `alr` builds the path-pinned anystrings in place, so `/home/heziode/workspaces/anystring` (the sibling `../anystring`) received new `obj/` and `lib/` build outputs for uxstring and standard. No sibling source was edited, and `git status` in the sibling was not changed by this study (it already showed `.serena/project.yml` as modified before this study).
- The example's `bin/` was deleted and rebuilt once per backend, as CLAUDE.md says. `obj/uxstring` and `obj/standard` are separate.
- The spike is under `/tmp/ki046-spike` and is not committed. It depends on uxstrings only.
- The bench was run as inline commands because `bench.sh` is not in the shell allowlist.
