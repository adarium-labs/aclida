# KI-046 study: the uxstring split cost

**Status:** study only, review rounds 1 and 2 applied. No production change. Base `8011306e`, branch `ki-046/study`.
**Date:** 2026-11-17. **Platform:** Linux x86_64, 8 cores, 16 GiB.
**Toolchain:** GNAT 15.2.1 (`gnat_native 15.2.1`, the `alr` default), gprbuild 25.0.1.

## Summary

- **Root cause (anystring).** The uxstring back end pins `UXS_VARIANT = UXS1` (`anystring/alire.toml:25`). Under UXS1, `UXStrings.Element` is `Get_Unicode`, which calls `Skip (Index - 1)` from the start of the buffer, so one `Element` costs O(index). anystring's uxstring `To_Wide_Wide_String` (`uxstring_operations.adb:269-278`) calls `Element` for every index, so one whole-value conversion is O(L²) in code points.
- **Root cause (Aclida).** In the measured scenario (attached delimited value, empty context, overflow, `-gnata`) the value is converted about 262 times: one whole-token conversion in the lexer and about 261 whole-value conversions. Four whole-value conversions come from each extracted field, two of them `Pre` re-counts. The count is a code-reading estimate; § 1 gives the scope.
- **Other quadratic sites** (not in KI-046): `Split_By_Char` (public `Split_By_Delimiter`, `Parse_And_Validate`) loops over `Element`; `From_Wide_Wide_String` appends one code point at a time; the **lexer converts every argv token whole** (`lexer.adb:602`), so one long argument without delimiters is quadratic too.
- **Measured.** uxstring, 1 000 → 2 000 fields: 12.3 s → 61.1 s. Standard: flat at 0.3 s. One 131 000-character argument: 93.1 s on uxstring, 0.21 s on standard.
- **Recommendation.** (A) fix anystring's uxstring conversions to be linear, with the current input policy preserved and tested; (B) in Aclida, split once per occurrence through new operations, and a separate threshold-only count for the parser; (C) a test-only observation seam at the conversion boundary, to gate the number and size of conversions on the parse path. Aclida-only changes cannot make one long argument linear, so A is required. Changes to the public contract, and the seam placement, are human decisions (§ 6).

## Corrections to KI-046

| KI-046 says | Verified now |
|---|---|
| `Bind_Option_Value` at `root_command.adb` 4901-4919 | 5268-5286 (count 5270, field 5282, span 5284) |
| parser calls at `parser.adb` 713 and 743 | 690 (space-separated value count) and 720 (per continuation token). The attached form (`--opt=value`, lines 626-636) does not count |
| `Arguments` per-field calls at 482-483 | 487-488 (`Split_Option_Value`) |
| `Split_By_Char` "is not on this path" | True for the command line. It is quadratic on uxstring itself (per-character `Element`, `Slice` per field) |
| the cost is `To_Wide_Wide_String` in anystring | The loop is linear on UXS5 (the uxstrings default). It is quadratic because anystring pins UXS1 (§ 2) |
| "the `Skip` helper body was not read" | Read: `Strings_Edit.UTF8.Skip` (simple_components 4.81.1, `strings_edit-utf8.adb:330-345`) calls `Get` `Count` times |
| `Delimited_Field_Count` is the field count | Its profile is SPARK (`arity.ads` ~360-368: "the parser calls it"); the parser is SPARK_Mode On. Any change of its profile is a proof change |

## 1. Call graph and scope of the count

**Scope of the 262 figure.** Attached form `--include=V` (`parser.adb:626-636`, no count in the parser), `V` with N > M+1 fields, `M = Max_Extended_Options` (64), no earlier occurrence recorded (t = 0), `-gnata` active (every `libs/cli` build, `aclida_cli.gpr`). It is a **code-reading estimate**. It was not instrumented. The timings in § 3 agree with it within 1.2-1.3× (the example is built `-Og -gnato`).

| # | Site (file:line) | Conversion | Whole token | Whole value |
|---|---|---|---:|---:|
| 1 | `lexer.adb:766` → `Assign_Locations` (`:597-639`), line 602: `To_Wide_Wide_String (Arg)'Length` | the argv element, once per argv element | 1 | 0 |
| 2 | `parser.adb:626-636` (attached value) | none | 0 | 0 |
| 3 | `root_command.adb:5270` (`Bind_Option_Value`): `Ari.Delimited_Field_Count (Value, Delimiters)`, `arity.adb:508, 510` | count | 0 | 1 |
| 4 | `root_command.adb:5276-5285`, one iteration per field K | per field, before the overflow exit (`:5279`) | 0 | 4 |
| 4a | `:5282` → `arity.adb:520` `Delimited_Field`: `Pre` (`arity.ads:385`) runs the count (`:510`); body `:528` converts; `Wide_Field_Span` (`:481-497`) is a linear scan; `From_Wide_Wide_String` of the field | | 0 | 2 |
| 4b | `:5284` → `arity.adb:539` `Delimited_Field_Span`: `Pre` (`arity.ads:395`) runs the count; body `:542` converts | | 0 | 2 |
| 5 | `Bind_One_Value` → `Mirror` | the field is stored, the value is not converted | 0 | 0 |

**Totals.** Let `t` be the occurrences already recorded before this value. The loop stops when the context is full (`Mirror` sets `Context_Overflow := Label`, `root_command.adb:5163`; the next iteration exits at `:5279`). The loop therefore processes `F = M + 1 - t` fields:

- Whole value: `1 + 4F`. Whole token: `1`. **Total `2 + 4F`.** With `t = 0`: `2 + 4 × 65 = 262`.
- Single argument, no delimiter (count = 1): whole value 1 (count), whole token 1. **Total 2**, whatever N is.
- The space-separated form (`--include V`) adds the count at `parser.adb:690` (one whole value) and one count per continuation token at `:720`. Not measured.

## 2. Root cause split

### (a) anystring, per backend

- **UXS1 (uxstring, as pinned).** `Element` → `Get_Unicode` → `Skip (Index - 1)`: O(index). `To_Wide_Wide_String` loops over `Element`, so O(L²). `From_Wide_Wide_String` (`uxstring_operations.adb:280-296`) appends one code point per `UXStrings."&"`, so O(f²) for a field of f code points (measured § 3.2).
- **UXS5 (uxstrings default).** `Element` is a direct index into a UTF-32 array (`uxstrings5.adb:318-319`), O(1). The same loop is linear there. Not usable for anystring without a behaviour review (§ 6, Q2).
- **Why the pin matters.** `anystring/alire.toml:25` (`UXS_VARIANT.set = "UXS1"`) is in anystrings' `[environment]`; every Aclida build that uses anystrings gets UXS1. A spike that did not depend on anystrings used UXS5 and was fast. The first version of this study measured that variant by mistake.
- **vss.** `vss_operations.adb:91-95`: `Element` converts the whole string on each call. An `Element` loop is O(L²) on vss too. The Aclida count and field path converts once per helper call, so it stays linear on vss. `Split_By_Char` loops over `Element`, so it is quadratic on vss (code reading; not measured).

### (b) Aclida, repeated conversions

- The conversions in § 1: the lexer's token conversion, the count, and four conversions per field, two of which are `Pre` re-counts (`arity.ads:385, 395`). Each field therefore costs four conversions where one would do.
- `Split_By_Char` (`arity.adb:396-448`): `Element (Input, Pos)` per character (`:427`, `:443`) and `Slice` per field (`:429`, `:442`). On UXS1 that is O(L²) + O(L·F). It is public and SPARK-on (`arity.ads:55-56`).

## 3. Measurements

### 3.1 The `options_demo` matrix

Built per backend with `STRING_TYPE=<backend> alr -n build` in `libs/cli/examples/options_demo` (`obj/<backend>`; `bin/` copied aside after each build). Timed with `alr -n exec -- <binary> --include=… -i c`, one run per cell, wall clock. `alr -n exec` adds about 0.25 s (the standard rows show it).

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

- The field cases give the same output on both backends; only the parse cost differs.
- Scaling. Fields, uxstring: ×4.2 (500 → 1 000) and ×4.95 (1 000 → 2 000); standard flat. Single value: 32 000 → 131 000 characters (×4.1 in length) is ×17 on uxstring and ×0.9 on standard.
- 131 000 is the largest valid single argument on Linux for this option (the `--include=` prefix counts toward the 128 KiB `MAX_ARG_STRLEN`; the first try at 131 071 failed at `execve`).
- Model check: with the 4.5 ns UXS1 step (§ 3.2), 262 conversions predict 46.5 s for N = 2 000 (measured 60.7 s), and 2 conversions predict 77 s for 131 000 characters (measured 93.1 s).

### 3.2 Element and To_Unicode, uxstring (the spike, not committed)

Built with `UXS_VARIANT=UXS1`. `Element_Loop` is anystring's `To_Wide_Wide_String` copied verbatim; `Linear` is `UXStrings.To_Unicode`. The two runs of the same binary gave 145 ms and 218 ms at L = 8 000 (the spread is about 1.5×; the conclusions do not depend on it).

| L (code points) | UXS1 `Element` loop | UXS1 `To_Unicode` | Same result |
|---:|---:|---:|---|
| 1 000 | 3.0-3.2 ms | 14-26 µs | yes |
| 2 000 | 9.3-39.6 ms | 15-26 µs | yes |
| 4 000 | 35-66 ms | 27-89 µs | yes |
| 8 000 | 145-218 ms | 51-78 µs | yes |
| 16 000 | not run | 115-154 µs | |
| 32 000 | not run | 216-332 µs | |
| 1 000 000 | not run | 7.8-10.9 ms | |

- `From_Wide_Wide_String` loop (anystring's shape, UXS1): 2 000 → 3.2-4.8 ms; 4 000 → 13-19 ms; 8 000 → 74-79 ms. Quadratic.
- UXS5, `Element` loop, for contrast: 47 µs at L = 8 000 (linear).

### 3.3 Policy checks: From_Wide_Wide_String and malformed UTF-8 (the spike, UXS1)

Review round 1 asked that the linear replacement preserve the current input policy and that equivalence be established rather than assumed. The check is in the spike (`/tmp/ki046-spike/src/spike.adb`, not committed). Candidate: sanitise (surrogates and `> 16#10_FFFF#` become U+FFFD), drop the leading run of U+FEFF (the current behaviour, observed below), encode to UTF-8 without exceptions, and call `UXStrings.From_UTF_8` once.

**From side** (current loop against the candidate):

| Input (code points) | Current | Candidate | Same |
|---|---|---|---|
| empty | (empty) | (empty) | yes |
| `a b` | 97 98 | 97 98 | yes |
| `é € 😀` (233, 8364, 128512) | 233 8364 128512 | same | yes |
| `a D800 b` (surrogate in the middle) | 97 65533 98 | same | yes |
| `DFFF a` (surrogate first) | 65533 97 | same | yes |
| `110000 a` (out of range) | 65533 97 | same | yes |
| `7FFFFFFF` (out of range) | 65533 | same | yes |
| `FEFF a` (leading BOM) | 97 | 97 | yes |
| `FEFF` alone | (empty) | (empty) | yes |
| `FEFF FEFF a` | 97 | 97 | yes |
| `a FEFF` (BOM not first) | 97 65279 | same | yes |
| `0 10FFFF` (NUL and max valid) | 0 1114111 | same | yes |

The current loop **drops every leading U+FEFF** (`FEFF FEFF a` gives `97`). Two earlier candidates were rejected by this table: a guard BOM kept the leading U+FEFF (differs), and a single From_UTF_8 without the explicit skip dropped one U+FEFF instead of all of them (differs). The explicit skip matches the current loop in all twelve cases. Whether to keep that quirk is question Q4.

**To side** (`Element` loop against `UXStrings.To_Unicode`, malformed UTF-8 stored raw by UXS1):

| Input bytes | Element loop | To_Unicode | Same |
|---|---|---|---|
| empty | ok, no code points | same | yes |
| `C3 A9 E2 82 AC F0 9F 98 80` (valid) | 233 8364 128512 | same | yes |
| `61 80 63` (lone continuation) | `ADA.IO_EXCEPTIONS.DATA_ERROR` | same | yes |
| `78 E2 82` (truncated at end) | DATA_ERROR | same | yes |
| `C0 80` (overlong) | DATA_ERROR | same | yes |
| `ED A0 80` (surrogate code point, CESU) | ok 55296 | same | yes |
| `F4 90 80 80` (above 10FFFF) | DATA_ERROR | same | yes |
| `F5 80 80 80` (lead byte F5) | DATA_ERROR | same | yes |
| `61 FF` | DATA_ERROR | same | yes |
| `61 E2 82 62` (truncated mid-sequence) | DATA_ERROR | same | yes |
| `EF BB BF 61` (BOM bytes) | ok 97 (`From_UTF_8` strips the BOM) | same | yes |

Both paths decode through `Strings_Edit.UTF8.Get` in the same order. So an error at the first malformed code point raises the same exception, and the Element loop does not raise earlier. The current policy on malformed input is therefore **an exception** (DATA_ERROR), not replacement. The candidate must keep that. Whether argv bytes can reach the uxstring buffer unvalidated was **not established** (`uxstring_command_line.adb` has no validation of its own).

### 3.4 Provenance of the measurements

- **Lockfiles.** A fresh `alr` in the worktree solved `libs/cli` and `examples/options_demo` to an empty solution. The two gitignored `alire.lock` files were copied from the main checkout (`/home/heziode/workspaces/aclida-next`, HEAD `8011306e`), read only. SHA-256 (identical in both trees):
  - `libs/cli/alire/alire.lock` `ae23ade4…cac4`
  - `libs/cli/examples/options_demo/alire/alire.lock` `2d08bd68…d104`
- **Dependencies** resolved through the path pins (checkouts under `/home/heziode/workspaces`, reached through worktree symlinks): anystring `95a76cf`, functional `9795914`, termicap `2883ec6`, umwi `9b9bd64`, vss_text `7dd4c48`, radix_literals `7fcdeb1`.
- **Index crates:** uxstrings 0.9.4 (`7f4c341c`), simple_components 4.81.1 (`65d78a12`), UXS variant UXS1 (pinned by anystring), GNAT 15.2.1, gprbuild 25.0.1.
- **Spike** (`/tmp/ki046-spike`): built with `UXS_VARIANT=UXS1` and `-O2`.

### 3.5 What was not measured

- The effect of A and B on the Aclida binary. The predictions in § 4 come from the model in § 3.1.
- The UXS5 variant through Aclida (anystrings pins UXS1).
- `Split_By_Char` and the public API. Only the command line was timed.
- vss and the wide back ends for `Split_By_Char`.
- The exact conversion count (instrumentation not added; § 1 is a code reading).

## 4. Options

Costs use the 4.5 ns UXS1 step and the 6.4-7.8 ns UXS linear step. Predictions are not measurements.

| Option | uxstring after | standard / wide / vss | Files | SPARK / proof | Tests | Risk | Cost |
|---|---|---|---|---|---|---|---|
| **Baseline** | O(L²) per conversion; 262 conversions (N = 2 000: 61 s; 131 000 chars: 93 s) | O(L) per conversion | — | — | — | — | — |
| **A.** anystring: `To_Wide_Wide_String` (uxstring) = `UXStrings.To_Unicode (Source)`; `From_Wide_Wide_String` = sanitise, drop the leading U+FEFF run, encode, one `From_UTF_8` | O(L) per conversion. Predicted N = 2 000: 262 × 0.06 ms ≈ 15 ms. 131 000 chars: about 2 ms in total | unchanged | `anystring/src/strings/uxstring/uxstring_operations.adb:269-296` plus tests in anystring. Aclida: a pin bump when published | none in libs/cli (anystring is not checked by gnatprove) | §4.1 test list | The To side is the same decoder, so the same results and exceptions (§ 3.3). The From side has a written policy (§ 4.1). Needs a sibling change, its CI, and a release to publish | S code; publication is a human decision (Q1) |
| **B.** Aclida: one split per occurrence (new operations, § 5); `Length` instead of `To_Wide_Wide_String'Length` in the lexer (`lexer.adb:602`); no `Pre` re-count on the hot path; `Split_By_Char` on one wide string | **1 conversion** per occurrence (count and split share it), or 0 for the single-field case if it is checked first. Predicted N = 2 000: 39.5 M × 4.5 ns ≈ 0.18 s. Still quadratic in one long argument with no delimiter: 131 000 chars ≈ 39 s. A long single field with a delimiter also pays the quadratic `From_Wide_Wide_String` (≈ 21 s at 131 000 chars) until A | O(L) for the split; quadratic on uxstring until A | `arity.ads/.adb`, `arguments.adb:477-491`, `root_command.adb:5268-5286`, `parser.adb:690, 720`, `lexer.adb:602` | Operations get SPARK-off bodies (they convert). The parser threshold is SPARK-profiled (§ 5). `Split_By_Char` is SPARK-on: any rewrite is proof work. Baseline has no arity entries, but that does not mean no impact (§ 7) | Existing `aclida_option_delimiter_tests`, `aclida_arity_tests`, `aclida_captured_run_tests` (about 80 references); golden outputs for `Split_By_Delimiter` (§ 7) | Medium: parser and binder touched; equivalence in § 5 | M |
| **C.** A + B, plus the observation seam (§ 7.1) | Linear, one conversion per value. Predicted N = 4 000: well under 1 ms of conversions (A alone: about 32 ms) | O(L) | union of A and B, plus the seam | as B, plus the gates in § 7 | as A and B, plus the seam gates (§ 7.2) and boundary tests (§ 7.3) | as B | M + S |
| **D′.** Threshold-only count for the parser: `Field_Count_Up_To (Raw, Delimiters, Limit)` returns `min (exact count, Limit)` | Does not reduce conversions by itself (still one). Removes the need for an exact count where only "at least Max_Values" matters. Argument in § 5.3 (E1) | same | `arity.ads/.adb`, `parser.adb:690, 720` | SPARK-profiled (parser is SPARK_Mode On) | § 7.3 (boundary tests) | low, if the E1 argument holds | S |
| **E.** `UXS_VARIANT = UXS5` (O(1) `Element`) | `Element` loops become O(1) in anystring and Aclida. Everything else as A | same | `anystring/alire.toml:25` | none | anystring full suite; the representation comment at `uxstring_operations.adb:181` says it matters | **Behaviour change.** UXS5 validates UTF-8 at construction, UXS1 keeps raw bytes. Malformed-input behaviour may differ | S code, M behaviour review. Not recommended without Q2 |
| **F.** Upstream UXStrings: O(1) or cached index under UXS1 | Fixes `Element` for everyone | — | outside this repo | — | — | Outside our control | optional report (Q7) |

### 4.1 A: the linear anystring conversions, with their policy

- **To side** (`To_Wide_Wide_String`, uxstring): `return UXStrings.To_Unicode (Source)`. Specified to give the same code points and the same exceptions as the `Element` loop (§ 3.3). The current behaviour on malformed bytes is DATA_ERROR and is kept.
- **From side** (`From_Wide_Wide_String`, uxstring). Specified as:
  1. Sanitise each code point: surrogates (`16#D800#..16#DFFF#`) and values above `16#10_FFFF#` become U+FFFD (`16#FFFD#`), as today.
  2. Drop the leading run of U+FEFF code points (as today; Q4).
  3. Encode to UTF-8 by hand (no exceptions), then one `UXStrings.From_UTF_8`. Do **not** prepend a guard BOM and do **not** rely on From_UTF_8's single-BOM stripping: the explicit skip in step 2 keeps the buffer from starting with a BOM.
- **Tests (anystring, uxstring and vss).** The § 3.3 table as a test vector set: surrogates first and in the middle, out-of-range, the `7FFFFFFF` case, valid non-ASCII (`é € 😀`), empty, leading BOM run, BOM not first, NUL, max valid, and malformed UTF-8 (each row of the To-side table, expecting the same exception). Plus: To and From round-trip for valid strings. Equality with the current loop is the reference.
- **Not covered by the spike:** vss and wide back ends (vss is a different implementation; its own tests must pass).

## 5. Aclida operations and equivalence

### 5.1 New public operations (for decision, Q3)

```ada
type Delimited_Field is record
   Value : String_Type;
   Span  : Field_Span;
end record;
package Delimited_Field_Vectors is new Ada.Containers.Vectors (Positive, Delimited_Field);

type Delimited_Split is record
   Fields    : Delimited_Field_Vectors.Vector;  --  the first min (Total, Limit) fields
   Truncated : Boolean;                         --  True when Total > Limit
end record;

--  One conversion of Raw; fields 1 .. min (Total, Limit).  Delimiters = "" gives one field.
function Split_Delimited (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Delimited_Split;

--  min (Total, Limit) with Total = Delimited_Field_Count's definition.  SPARK profile.
function Field_Count_Up_To (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Positive;
```

- `Limit` makes the work bounded by the caller's need, without changing any answer the caller can observe (§ 5.3).
- No index argument, so there is no invalid-index state to define for the new operations.
- The three existing helpers (`Delimited_Field_Count`, `Delimited_Field`, `Delimited_Field_Span`) keep their contracts while Q3 is open. They leave the hot path.

### 5.2 Caller table

| Caller | Today | Needs | Replacement |
|---|---|---|---|
| `parser.adb:690` (space-separated first token) | exact count, adds to `Taken` | threshold: only `Taken < Max_Values` matters | `Field_Count_Up_To (Next_Tok.Value, Opt_Def.Delimiters, Opt_Def.Max_Values)` |
| `parser.adb:720` (continuation token) | exact count, adds to `Taken` | threshold | `Field_Count_Up_To (Lookahead.Value, Opt_Def.Delimiters, Opt_Def.Max_Values)` |
| `root_command.adb:5270` (`Bind_Option_Value`) | exact count; `Count = 1` decides the whole-value bind | the number of fields up to the overflow | `Split_Delimited (Value, Delimiters, Limit => M + 1)`; `Count = 1` becomes `Fields.Length = 1 and not Truncated` |
| `root_command.adb:5282, 5284` | `Delimited_Field` and `Delimited_Field_Span` per K | value and span of each field | the `Fields` vector (one pass) |
| `arguments.adb:487-488` (`Split_Option_Value`) | exact field list (all fields) | all fields | `Split_Delimited (Raw, Delimiters, Limit => Positive'Last)` |
| `root_command.adb:5762` | `Split_Option_Value` on each element | all fields | unchanged (through `Split_Option_Value`) |
| `Split_By_Delimiter`, `Parse_And_Validate` (`arity.adb:450-461, 584-591`) | public, `Value_List` with `Max_Values` truncation | unchanged | same results; `Split_By_Char` internals rewritten on one wide string (§ 7, L4) |
| tests (about 80 references across `aclida_arity_tests`, `aclida_option_delimiter_tests`, `aclida_captured_run_tests`) | the three helpers and the split operations | | keep the results; migrate calls that use the three helpers |

### 5.3 Equivalence arguments (hand proof sketches, supporting evidence only)

These are arguments written by hand. The boundary tests (§ 7.3) and the proof gate are supporting evidence for them, not proofs. The boundary tests check fixed outputs for chosen inputs. The proof gate only detects regressions in units that are already proved; it does not prove E1 or E2. A machine-checked proof would need a ghost model of the guard or the bind loop, which is out of scope here.

- **E1, parser guard.** Let `T_k` be the original `Taken` and `T'_k` the one computed with `Field_Count_Up_To`. `Taken` is read only in the loop guard `Taken < Max_Values` (`parser.adb:692`; the other occurrences are the declaration and the two updates). Induction:
  - Start: `T'_1 = min (n_1, 256)`; the guard `T < 256` gives the same result for both.
  - While the guard holds, every `n_j < 256` and `T_k < 256`, so `min (n_j, 256) = n_j` and `T'_k = T_k`.
  - When the guard fails for `T_k` (≥ 256), either `n_k ≥ 256` (then `T'_{k+1} ≥ 256`) or `T'_{k+1} = T_{k+1} ≥ 256`.

  So the sequence of consumed tokens is identical, given the hypotheses that `Taken` is used nowhere else and that the update arithmetic is not capped differently.
- **E2, root bind.** The original loop binds fields `1 .. Count` until `Context_Overflow` is set. Let `F = M + 1 - t` be the number of fields that set it. With `Limit = M + 1` (≥ 2) the new loop has `min (Total, M + 1)` fields:
  - If `Total ≤ M + 1`, both loops see the same fields in the same order.
  - If `Total > M + 1`, the overflow happens at field `F ≤ M + 1`, which is inside the truncated list. The fields after it are never bound in either version.

  `Count = 1` in the new code is `Length = 1 and not Truncated`, which is the same test. The overflow message names the option (`root_command.adb:5163`), not the value, so its text does not change. The argument relies on `Record_Occurrence` reporting `Added = False` exactly when the recorded count would exceed M, which was read but not proved.
- **E3, `Split_Option_Value`.** `Limit = Positive'Last` returns every field, so the result is identical by construction.
- **E4, public `Split_By_Delimiter`.** Unchanged: the same `Value_List` and `Truncated`. Checked by golden outputs on each backend (§ 7, L4).

### 5.4 Why not cap the existing exact count

The earlier cap proposal changed the observable answer of `Delimited_Field_Count`, which is a public, SPARK-profiled function documented as "the number of fields". It also made the parser depend on a capped number. The threshold operation (D′) keeps the exact count and gives the parser only what it reads.

## 6. Decisions for the human

- **Public contract (Q3).** Keep `Delimited_Field_Count`, `Delimited_Field` and `Delimited_Field_Span` as they are (their `Pre` contracts stay; they leave the hot path), or delete them (AGENTS.md allows removal before the first release; they become dead code)? Accept the new names `Split_Delimited` and `Field_Count_Up_To`? Recommendation: add the new operations and keep the old ones in this lot; delete them in a later lot after the human review.
- **Framework precedent.** clap splits every raw value into values in the parser (`existing/frameworks/clap/clap_builder/src/parser/parser.rs:1170-1185`, `raw_val.split(val_delim)`); there is no count-only API. picocli's `splitValue` passes an arity-derived `limit` to the split (`existing/frameworks/picocli/src/main/java/picocli/CommandLine.java:9318-9324`): a bounded split, the precedent for `Field_Count_Up_To`. Neither exposes a field-count function in the call sites read.
- **Q1.** Publish the anystring change (a new anystrings version and tag, CI in `adarium-labs/anystring`, a `~0.3` bump in `libs/cli/alire.toml`)? Or keep the path pin until it is released? The path pin needs no publication for local work.
- **Q2.** Keep UXS1 (raw bytes, current pin) or move to UXS5 (O(1) `Element`, validated UTF-8)? This decides whether anystring and Aclida can keep `Element`-based helpers and changes malformed-input behaviour.
- **Q4.** The leading U+FEFF run is dropped today. Keep the quirk (the candidate reproduces it) or fix it (changes the value of inputs that start with U+FEFF)?
- **Q5.** Seam placement for the observation gate (§ 7.1). Choose one concrete option:
  - (a) **Test-only body of the conversion boundary**, selected by a GPR scenario variable (`ACLIDA_CONVERSION_PROBE`, default `disabled`, like `Coverage_Mode`). The probe child spec exists only in the test project. The production build has no mutable state and no extra public unit. Cost: a GPR scenario and one more source list. **Recommended.**
  - (b) **Counter in the production body**, always compiled, read through a private child. Adds state and one increment per conversion to the production library. Simpler build, but the production code changes.
  - (c) **Generic formal `Probe`** on the parse units, instantiated in the test project. No state in the production library, but it changes the unit structure of the parse path.
- **Q6.** Who runs the scaling benchmark (§ 7.4, evidence, not a gate), and where the result is recorded (KI-046 or the review record)?
- **Q7.** File the upstream UXStrings report (`Element` is O(index) under UXS1)?
- **Q8.** `Split_By_Char` (public, SPARK-on, quadratic on uxstring and vss): in this KI or its own?
- **Q9.** Other whole-value sites: `root_command.adb:4253` (`Loc_Text`), `:7888` (`Token_Text`, per diagnostic), `completion-engine.adb:538` (per completion), `command-serialization.adb:156, 1199`, `help/renderer.adb:187`, `help/list_layout.adb:256` (delimiters, short), `diagnostics-rendering.adb:186-234` (per-character conversion). Not on the argv path and not measured. Audit now or later?
- **Q10.** Update KI-046: replace the 2026-11-03 table with § 3.1, correct the references, record UXS1 as the cause. Approve?

## 7. Implementation lots, gates and evidence

Two kinds of item are kept apart:

- **Gate**: a pass/fail check that blocks the next lot.
- **Evidence**: a measurement or review record required for a claim, recorded with the lot but not blocking.

For Aclida, the five backends are run one at a time with `STRING_TYPE=<backend> gmake test` (the Makefile builds and runs the AUnit suite on that backend): `standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`.

| Lot | Gates (pass/fail) | Evidence (recorded, not blocking) |
|---|---|---|
| **L1** anystring (sibling) | anystring's test suite on `uxstring` (UXS1), `vss` and `standard`; the § 4.1 vector set (To and From, including the malformed rows) | re-run of the § 3.2 and § 3.3 spike with the candidate |
| **L2** Aclida API | five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli` | none |
| **L3** hot path | five-backend `gmake test`; `gmake e2e E2E_ARGS=--all-backends`; the seam gates (§ 7.2); the boundary tests (§ 7.3); `gmake prove`, then `gmake prove-diff CRATE=cli` | E1 and E2 sketches (§ 5.3) |
| **L4** `Split_By_Char` | golden outputs of `Split_By_Delimiter` and `Parse_And_Validate`, captured on each backend before the change, identical after; `gmake prove`, then `gmake prove-diff CRATE=cli` | none. A vss timing of `Split_By_Char` is not required (§ 8) |
| **L5** validation | none (no blocking gate in this lot) | the scaling benchmark (§ 7.4) on the fixed tree, recorded with the lot; the KI-046 text update (Q10) after human approval |

**Proof gate (L2, L3, L4).** `gmake prove` runs `tools/prove.sh` for every crate; `gmake prove-diff CRATE=cli` fails on any finding absent from `tools/proof_baseline/cli.txt`. The baseline has no arity entries, but that does not mean there is no impact: the parser is SPARK-on, `Delimited_Field_Count` is SPARK-profiled, and `Split_By_Char` is SPARK-on. A baseline update is a human decision. The proof gate detects regressions; it does not prove the equivalences in § 5.3.

### 7.1 Observation seam at the conversion boundary

- **Boundary.** Every whole-value or whole-token conversion on the parse path goes through one function, `Aclida.CLI.Conversion_Boundary.To_Wide (S : String_Type) return Wide_Wide_String` (the name is illustrative). The spec is `SPARK_Mode => Off` and has no state. Its body is the plain conversion.
- **Callers after L2 to L4.** The lexer's `Assign_Locations` (`lexer.adb:602, 614, 617`); the new count and split operations (`arity.adb`); the kept helpers `Delimited_Field*` while they exist; `Split_By_Char` (L4). The parser and the root bind convert nothing directly after L3.
- **Test body (Q5).** The seam's observable body is selected by the test project. Under option (a) of Q5 it calls `Aclida.CLI.Conversion_Probe.Record (Code_Points)` and then converts. `Conversion_Probe` is a test-only child spec, present only in the test scenario, with a protected counter and the reads `Conversions`, `Code_Points` and `Reset`.
- **SPARK and public API.** The boundary spec is SPARK-off, and the mutable counter exists only in the test-only body and probe. The production library keeps no state and no extra public unit. SPARK-on code must not call the boundary directly: the parse units that call it are SPARK-off bodies (`arity.adb` body, `Assign_Locations`, the bind functions), and SPARK-profiled functions whose bodies are SPARK-off (`Field_Count_Up_To`) are the only SPARK-visible entries. Whether gnatprove rejects a direct SPARK call is to be confirmed in L3; the proof gate is the check.
- **Coverage.** Every conversion through the boundary is counted. Completeness is enforced by the grep gate in § 7.2: no `To_Wide_Wide_String` in the parse-path units (`lexer.adb`, `parser.adb`, `arity.adb`, `arguments.adb`, and the bind functions of `root_command.adb`) outside the boundary body. Diagnostics (`Loc_Text`, `Token_Text`) and completion are out of scope and excluded by function name.

### 7.2 Seam gates (deterministic, pass/fail)

- **G-count.** For the attached `--include=V` value with N = 100 and with N = 4 000 fields, the parse under the test body records the same number of conversions for both, and at most one whole-value conversion. Whole-token conversions are zero after L3 (at most one before).
- **G-work.** The sum of recorded code points over one parse of one occurrence is at most `2 × (code points of the argv token) + 64`. Before the fix it is about `262 × L`. The check counts code points and reads no clock.
- **G-grep.** No `To_Wide_Wide_String` in the parse-path units outside the boundary body (§ 7.1, coverage).
- **Limit.** The seam counts conversions performed through the boundary and the code points they convert. It does not measure the cost inside anystring. That cost is anystring's: its correctness is gated by the L1 vector set, and its linearity is argued from the code (one pass, § 4.1) and evidenced only by the scaling benchmark (§ 7.4).

### 7.3 Boundary tests (deterministic, pass/fail)

These fix expected outputs for chosen inputs. They are gates for behaviour. They are supporting evidence for E1 and E2, not proofs (§ 5.3).

- **Continuation ownership.** Values spanning two and three argv tokens with 255, 256 and 257 fields in total.
- **Overflow.** `Total` = M, M + 1, M + 2 and 2M + 5, for M in {1, 2, 64, 512}, with `t = 0` and `t > 0`: the error text, the bound fields, and their spans.
- **Spans.** The spans of fields 1, M and M + 1 equal the pre-change spans for the same argv.
- **Single field with no delimiter.** The `Count = 1` bind is unchanged.

### 7.4 Scaling benchmark (required evidence, not a gate)

- Median of five runs of the § 3.1 cases on uxstring and standard, for N = 500, 1 000, 2 000 and 4 000, and the 131 000-character single value. Run by a human on the fixed tree. The result is recorded with the lot.
- Predictions to check: uxstring time close to standard across N, and the single-argument case no longer quadratic.
- It is not a gate. CI timing is not reliable enough for a threshold, and a timeout cannot interrupt a synchronous parse (a test that exceeds it still runs to completion).

## 8. Not verified

- **vss `Split_By_Char`.** Quadratic on vss by code reading (`vss_operations.adb:91-95`). Not measured. Not a gate, and not required by L4. If the timing claim is to be recorded, it is optional evidence (Q8).
- **`Split_By_Char` and the public API** were not timed; only the command line was.
- **Other sites** in Q9 were not timed or traced.
- **A and B** on the binary are predicted, not measured.
- **The count of 262** is a code reading (§ 1); no instrumentation was added.
- **`root_command.adb:5762`** (`Split_Option_Value` on `Elements`) was not traced.
- **Whether argv can carry malformed UTF-8 into the uxstring buffer** was not established (§ 3.3).
- **E1 and E2** are hand proof sketches (§ 5.3). Supporting evidence only.
- **gnatprove** was not run in this study. Whether gnatprove rejects a direct SPARK call to the boundary is to be confirmed in L3 (§ 7.1).

## 9. Process notes and side effects

- **Lockfiles.** The two `alire.lock` files in the worktree (gitignored) are copies of the main checkout's files (§ 3.4), with the same SHA-256. A fresh `alr` in this worktree solved to an empty solution without them.
- **Shared sibling build outputs.** `alr` builds the path-pinned anystrings in place, so `/home/heziode/workspaces/anystring` (which `../anystring` links to) received new `obj/` and `lib/` outputs for the uxstring and standard builds. No sibling source was edited. **Other worktrees that link to this checkout may need to rebuild**, because their build outputs for anystrings are now the ones from this study's configuration. The sibling's `.serena/project.yml` was already modified before this study.
- **Example bins.** The example's `bin/` was deleted and rebuilt once per backend (CLAUDE.md). `obj/uxstring` and `obj/standard` are separate.
- **Spike** under `/tmp/ki046-spike`, not committed. It depends on uxstrings only. The policy and malformed-input checks are in the same spike.
- **Bench commands** ran inline because `bench.sh` is not in the shell allowlist.
