# KI-046 study: the uxstring split cost

**Status:** study with the human decisions of 2026-11-17 recorded (§ H). No production change in this branch. Base `8011306e`, branch `ki-046/study`.
**Date:** 2026-11-17. **Platform:** Linux x86_64, 8 cores, 16 GiB.
**Toolchain:** GNAT 15.2.1 (`gnat_native 15.2.1`, the `alr` default), gprbuild 25.0.1.

## Summary

- **Root cause (anystring, as built today).** The uxstring back end pins `UXS_VARIANT = UXS1` (`anystring/alire.toml:25`). Under UXS1, `UXStrings.Element` is `Get_Unicode`, which calls `Skip (Index - 1)` from the start of the buffer, so one `Element` costs O(index). anystring's uxstring `To_Wide_Wide_String` (`uxstring_operations.adb:269-278`) calls `Element` for every index, so one whole-value conversion is O(L²) in code points.
- **Decided: move to UXS5 (§ H, Q2).** Under UXS5, `Element` and `Length` are O(1) (`uxstrings5.adb:318-319`, `:273-277`), so the per-index conversion is linear and the dominant quadratic term should disappear on uxstring (predicted from the spike, § 3.5; measured in L7). The switch is a behaviour change at the byte-ingress boundary, which § 4.2 reviews path by path.
- **Aclida side.** The count stays (about 262 conversions per attached delimited occurrence with default capacities: one whole-token and about 261 whole-value conversions, of which four per extracted field, two of them `Pre` re-counts). Under UXS5 each conversion is linear, so the constant factor remains. Splitting once per occurrence (§ 5) reduces it to one, and is needed on vss, where `Element` costs O(L) per call.
- **Other quadratic sites.** `Split_By_Char` loops over `Element`; it is linear on uxstring under UXS5 but still quadratic on vss. anystring's `From_Wide_Wide_String` appends one code point at a time, which is O(n²) under both UXS1 and UXS5, so it needs a one-shot build. The lexer converts every argv token whole (`lexer.adb:602`).
- **Measured (UXS1, before the decision).** uxstring, 1 000 → 2 000 fields: 12.3 s → 61.1 s. Standard: flat at 0.3 s. One 131 000-character argument: 93.1 s on uxstring, 0.21 s on standard. The post-decision numbers are predictions until the final lot (§ 7, L7).
- **Lots.** L1 anystring on UXS5 (with the UXS5 review as an explicit part); L2 Aclida API, with the three helpers deleted; L3 the conversion-boundary seam; L4 hot-path gates; L5 `Split_By_Char`; L6 audit and fixes of the other whole-value sites; L7 benchmark, KI-046 rewritten and closed. Four questions remain open (§ 6: Q11 to Q14), all raised by the UXS5 change.

## Corrections to KI-046

| KI-046 says | Verified now |
|---|---|
| `Bind_Option_Value` at `root_command.adb` 4901-4919 | 5268-5286 (count 5270, field 5282, span 5284) |
| parser calls at `parser.adb` 713 and 743 | 690 (space-separated value count) and 720 (per continuation token). The attached form (`--opt=value`, lines 626-636) does not count |
| `Arguments` per-field calls at 482-483 | 487-488 (`Split_Option_Value`) |
| `Split_By_Char` "is not on this path" | True for the command line. Quadratic on vss; linear on uxstring under UXS5 |
| the cost is `To_Wide_Wide_String` in anystring | Quadratic because anystring pins UXS1 (§ 2). Linear under UXS5 |
| "the `Skip` helper body was not read" | Read: `Strings_Edit.UTF8.Skip` (simple_components 4.81.1, `strings_edit-utf8.adb:330-345`) calls `Get` `Count` times |
| `Delimited_Field_Count` is the field count | Its profile is SPARK (`arity.ads` ~360-368); the parser is SPARK_Mode On. Deleted in this work (§ H, Q3) |
| anystring's comment "UXS5 stores validated UTF-8" (`uxstring_operations.adb:181-182`) | Wrong. UXS5 stores an array of code points (`uxstrings5.ads:455`, `Chars : Unicode_Character_Access`). The comment and `uxstring_utf_8_bridge.adb:21-26` must be corrected (L1) |
| `&` is an acceptable accumulation under UXS5 | Not: each concatenation copies the whole string (measured: 4.7 ms at 8 000 code points, § 3.5) |
| the U+FFFD sanitising policy is uniform | Not: standard substitutes `?` (`standard/…operations.adb:350-353`). wide_string, wide_wide_string and uxstring use U+FFFD. Q13 |
| invalid UTF-8 in argv is a usage error | Today on uxstring it is an unhandled exception (`DATA_ERROR`, exit 1), observed (§ 3.4). Standard passes the bytes through or gives a usage error. No Aclida test covers it (§ 4.2) |

## 1. Call graph and scope of the count

**Scope of the 262 figure.** Attached form `--include=V` (`parser.adb:626-636`, no count in the parser), `V` with N > M+1 fields, `M = Max_Extended_Options` (64), no earlier occurrence recorded (t = 0), `-gnata` active (every `libs/cli` build, `aclida_cli.gpr`). It is a **code-reading estimate**. It was not instrumented. The UXS1 timings in § 3 agree with it within 1.2-1.3× (the example is built `-Og -gnato`).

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

After the decisions, these counts are unchanged in number; what changes is each conversion's cost (linear under UXS5) and, after L2 to L4, the number itself (one whole-value conversion per occurrence).

## 2. Root cause split

### (a) anystring, per backend

- **UXS1 (uxstring, as pinned today).** `Element` → `Get_Unicode` → `Skip (Index - 1)`: O(index). `To_Wide_Wide_String` loops over `Element`, so O(L²). `From_Wide_Wide_String` (`uxstring_operations.adb:280-296`) appends one code point per `UXStrings."&"`, so O(f²) for a field of f code points.
- **UXS5 (decided).** `Element` is `Source.Chars (Source.Chars'First + Index - 1)` on a code-point array (`uxstrings5.adb:318-319`), O(1). `Length` is `Source.Chars'Length` (`:273-277`), O(1). The `To_Wide_Wide_String` loop is therefore O(L) (measured 47 µs at L = 8 000, § 3.2). `From_Wide_Wide_String` stays O(n²): `"&"` rebuilds the array (`uxstrings5.adb:683-700`), measured at 4.7 ms for 8 000 code points (§ 3.5).
- **Why the pin matters.** `anystring/alire.toml:25` (`UXS_VARIANT.set = "UXS1"`) is in anystrings' `[environment]`; every Aclida build that uses anystrings gets UXS1 today. A spike that did not depend on anystrings used UXS5 and was fast; the first version of this study measured that variant by mistake.
- **vss.** `vss_operations.adb:91-95`: `Element` converts the whole string on each call. An `Element` loop is O(L²) on vss, and this does not change with the decision (vss is not affected by UXS). The Aclida count and field path converts once per helper call, so it stays linear on vss. `Split_By_Char` loops over `Element`, so it is quadratic on vss.

### (b) Aclida, repeated conversions

- The conversions in § 1: the lexer's token conversion, the count, and four conversions per field, two of which are `Pre` re-counts (`arity.ads:385, 395`).
- `Split_By_Char` (`arity.adb:396-448`): `Element (Input, Pos)` per character (`:427`, `:443`) and `Slice` per field (`:429`, `:442`). Linear on uxstring under UXS5; quadratic on vss (`Element` cost O(L)).

## 3. Measurements and facts

### 3.1 The `options_demo` matrix (UXS1, before the decision)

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

### 3.2 Element and To_Unicode, uxstring under UXS1 (spike, not committed)

Built with `UXS_VARIANT=UXS1`. `Element_Loop` is anystring's `To_Wide_Wide_String` copied verbatim; `Linear` is `UXStrings.To_Unicode`. The two runs of the same binary gave 145 ms and 218 ms at L = 8 000 (the spread is about 1.5×).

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
- UXS5, `Element` loop, for contrast: 47 µs at L = 8 000 (linear, measured in the first spike round with the default variant).

### 3.3 Policy checks: From_Wide_Wide_String and malformed UTF-8 under UXS1 (spike)

Under UXS1 the current behaviour is:

**From side.** The current uxstring loop drops every leading U+FEFF and replaces surrogates and out-of-range values with U+FFFD. Standard substitutes `?` (§ 3.6). The candidate that matched uxstring was: sanitise, drop the leading U+FEFF run, encode, `From_UTF_8` (`/tmp/ki046-spike`, thirteen cases, all equal; the table in this section lists twelve, the thirteenth is `FEFF FEFF`, empty on both sides). Under UXS5 the leading-run drop is no longer needed and is removed (§ 4.1, Q4).

**To side.** Under UXS1 the `Element` loop and `To_Unicode` agree on every malformed input, including the exception `ADA.IO_EXCEPTIONS.DATA_ERROR` (eleven cases, all equal). CESU surrogates (`ED A0 80`) decode to U+D800 on both paths. Under UXS5 these inputs never reach the storage, because construction fails or is validated first (§ 4.2).

### 3.4 Invalid argv: observed behaviour today (UXS1 binaries, run through `alr -n exec`)

| Input | uxstring (UXS1) | standard |
|---|---|---|
| `--include=a` + byte `80` + `b` | unhandled exception `ADA.IO_EXCEPTIONS.DATA_ERROR` (`strings_edit-utf8.adb:147`), exit 1 | accepted (bytes kept), output as normal |
| positional byte `FF` | unhandled `DATA_ERROR`, exit 1 | usage error `unexpected argument '?'`, exit 2 |

These runs used the study's existing `/tmp/ki046-bin` binaries (built before the decision). They are not a UXS5 measurement.

### 3.5 UXS5 facts (spike, `/tmp/ki046-spike`, rebuilt with `UXS_VARIANT=UXS5`, uxstrings only)

**Byte ingress: `UXStrings.From_UTF_8` on UXS5** (`uxstrings5.adb:588-590`: `From_Unicode (Decode (Source))`, the Ada decoder, eager):

| Input bytes | UXS5 `From_UTF_8` | Under UXS1 (for contrast) |
|---|---|---|
| valid multibyte (`é € 😀`) | 233 8364 128512 | same |
| `61 62 80 63` (lone continuation) | raises `ADA.STRINGS.UTF_ENCODING.ENCODING_ERROR` | accepted, later `DATA_ERROR` |
| `78 E2 82` (truncated at end) | `ENCODING_ERROR` | accepted, later `DATA_ERROR` |
| `61 FF` | `ENCODING_ERROR` | accepted, later `DATA_ERROR` |
| `C0 80` (overlong) | **accepted as code point 0** | accepted raw, later `DATA_ERROR` |
| `ED A0 80` (surrogate, CESU) | **accepted as 55296** | accepted as 55296 |
| `F4 90 80 80` (above 10FFFF) | **accepted as 1114112** | accepted raw, later `DATA_ERROR` |
| `F5 80 80 80` (lead F5) | **accepted as 1310720** | accepted raw, later `DATA_ERROR` |
| `EF BB BF 61` (BOM then a) | `97`: **one leading BOM stripped** | `97` (stripped) |
| `EF BB BF EF BB BF 61` | `65279 97`: exactly one BOM stripped | not measured |
| guard `EF BB BF` + `EF BB BF 61` | `65279 97`: the guard is stripped, the input BOM kept | not measured |

So UXS5's eager decoder is **not** a validator: it accepts overlong, surrogate and out-of-range sequences, and it strips one leading BOM. The validator that anystring already uses for the standard backend (`anystrings_utf_8_validate.adb`, rules 4-6: overlong, surrogate, `> 10FFFF`) must run before any decode. The guard-BOM trick keeps the input's own leading U+FEFF.

**Construction: `From_Unicode` stores code points as given.** `UXStrings.From_Unicode (D800, 'a', 110000)` gives length 3 with those values stored (`uxstrings5.adb:570-575`). Sanitising must happen in anystring before construction.

**Concatenation.** `"&"` copies the whole array (`uxstrings5.adb:683-700`). Measured for a build of L code points: 2 000 → 0.31 ms; 4 000 → 0.83 ms; 8 000 → 4.66 ms; `From_Unicode` one-shot: 1 µs at 8 000. The `&` loop is quadratic under UXS5 too.

**`To_Unicode`** under UXS5 returns `Source.Chars.all` (`uxstrings5.adb:552-555`): a copy of the code-point array, so the To side equals the `Element` loop by construction.

### 3.6 Provenance of the measurements

- **Lockfiles.** A fresh `alr` in the worktree solved `libs/cli` and `examples/options_demo` to an empty solution. The two gitignored `alire.lock` files were copied from the main checkout (`/home/heziode/workspaces/aclida-next`, HEAD `8011306e`), read only. SHA-256 (identical in both trees):
  - `libs/cli/alire/alire.lock` `ae23ade4…cac4`
  - `libs/cli/examples/options_demo/alire/alire.lock` `2d08bd68…d104`
- **Dependencies** resolved through the path pins (checkouts under `/home/heziode/workspaces`, reached through worktree symlinks): anystring `95a76cf`, functional `9795914`, termicap `2883ec6`, umwi `9b9bd64`, vss_text `7dd4c48`, radix_literals `7fcdeb1`.
- **Index crates:** uxstrings 0.9.4 (`7f4c341c`), simple_components 4.81.1 (`65d78a12`). Variant UXS1 (pinned by anystring) for §§ 3.1-3.4, UXS5 (decided) for § 3.5. GNAT 15.2.1, gprbuild 25.0.1.
- **Spike** (`/tmp/ki046-spike`): `-O2`, uxstrings only. No Aclida or anystring build was run for § 3.5.

### 3.7 What was not measured

- The effect of the UXS5 switch on the Aclida binary. The predictions in § 4 come from § 3.2 and § 3.5. The final benchmark (§ 7, L7) measures it.
- The full anystring test suite under UXS5 (L1).
- `Split_By_Char` and the public API. Only the command line was timed.
- vss and the wide back ends for `Split_By_Char` (its goldens are the gate, § 7, L5).
- The exact conversion count (instrumentation not added; § 1 is a code reading).

### 3.8 Standard backend substitutes (for the policy in § 4.1)

- Standard `From_Wide_Wide_String` substitutes `?` (`standard/…operations.adb:350-353`, `Default_Substitute`).
- Standard `To_Wide_Wide_String` substitutes `?` for malformed UTF-8 (`:253-259`), so standard never raises on malformed input.
- wide_string and wide_wide_string `From_Wide_Wide_String` substitute U+FFFD (`wide_string/…operations.adb:275-282`, `wide_wide_string/…operations.adb:249-256`).

## 4. Options and the chosen path

Costs are predictions from § 3.2 and § 3.5, not measurements.

| Option | Status | uxstring after | standard / wide / vss | Files | Gate and risk |
|---|---|---|---|---|---|
| **Baseline (UXS1)** | rejected by § H, Q2 | O(L²) per conversion; 262 conversions | O(L) per conversion | — | — |
| **E. UXS5** (`UXS_VARIANT = UXS5`) | **chosen** (Q2) | `Element`, `Length` O(1); To-side loop linear (47 µs at 8 000 code points); `&` still O(n) | unchanged | `anystring/alire.toml:25` | Behaviour change at byte ingress (§ 4.2). Storage 4 bytes per code point (Q14) |
| **A′.** anystring on UXS5: one-shot `From_Wide_Wide_String` (sanitise, then `From_Unicode`); To side via `To_Unicode` (optional: same result, one copy); byte ingress through the checked validator with the guard-BOM decode | **required** (the From side stays O(n²) under UXS5) | To side linear; From side linear after the change; ingress checked | `From_Wide_Wide_String` on wide_string and wide_wide_string already has the U+FFFD policy: unchanged except Q13 for standard | `uxstring_operations.adb:269-296`, `uxstring_command_line.adb:31-40`, `uxstring_environment.adb:26-34`, `uxstring_utf_8_bridge.adb`, `uxstring_text_io.adb:23-26`, comments `uxstring_operations.adb:181-182`, `uxstring_utf_8_bridge.adb:21-26`. Aclida: unchanged source | Sibling change in anystring; test suite on all five backends (§ 7, L1) |
| **B.** Aclida: one split per occurrence (new operations, § 5); `Length` instead of `To_Wide_Wide_String'Length` in the lexer; no `Pre` re-count on the hot path | **chosen** (Q3) | 1 conversion per occurrence; linear | 1 conversion per occurrence; linear | `arity.ads/.adb`, `arguments.adb`, `root_command.adb:5268-5286`, `parser.adb:690, 720`, `lexer.adb:602-617` | Equivalence arguments E1-E4 (§ 5.3) are supporting evidence; gates in § 7 |
| **D′.** Threshold-only count for the parser: `Field_Count_Up_To (Raw, Delimiters, Limit)` | **chosen** (Q3) | as B | as B | `arity.ads/.adb`, `parser.adb:690, 720` | SPARK-profiled. Argument E1 (§ 5.3) |
| **C.** Seam: a test-only body of the conversion boundary (Q5, option a) | **chosen** (Q5) | as B | as B | `Aclida.CLI.Conversion_Boundary`, GPR scenario `ACLIDA_CONVERSION_PROBE` | Gates in § 7.1-7.2 |
| **F.** Upstream UXStrings report | **not pursued** (Q7); noted in KI-046 | — | — | — | — |

Nothing in this table needs a further option for the performance question: E and A′ make the per-conversion cost linear; B and D′ make the number of conversions one per occurrence. The decisions that remain (Q11 to Q14) are about behaviour and storage, not about speed.

### 4.1 A′: the anystring specification under UXS5

- **To side** (`To_Wide_Wide_String`, uxstring): `return UXStrings.To_Unicode (Source)`. Equal to the `Element` loop by construction (§ 3.5). Optional for complexity, chosen for clarity.
- **From side** (`From_Wide_Wide_String`, uxstring), policy P:
  1. Sanitise each code point: surrogates (`16#D800#..16#DFFF#`) and values above `16#10_FFFF#` become U+FFFD (`16#FFFD#`). This is the policy of wide_string, wide_wide_string and uxstring today; standard's `?` is Q13.
  2. Keep a leading U+FEFF (Q4): no leading-run skip.
  3. Build the `Wide_Wide_String` and call `UXStrings.From_Unicode` once. Under UXS5 this stores the code points as given, with no BOM stripping, so no guard is needed on this path (code reading, `uxstrings5.adb:570-575`; to be confirmed by the L1 vector set, which includes a leading U+FEFF).
- **Byte ingress** (argv, environment, the checked `From_UTF_8`, Text_IO): validate with `Anystrings_UTF_8_Validate` first (the policy the standard backend already uses). Only well-formed input reaches the decoder. Decode with the guard-BOM trick (`EF BB BF` + input, then `From_UTF_8`), which keeps the input's own leading BOM (§ 3.5). The failure policy for ill-formed input is Q11 (argv) and Q12 (environment).
- **Text_IO** (`uxstring_text_io.adb:23-26`): validated, then `From_UTF_8` strips one leading BOM from the line (as above). The same guard applies.
- **Comments to correct** (L1): `uxstring_operations.adb:181-182` (UXS5 stores code points, not validated UTF-8), `uxstring_utf_8_bridge.adb:21-26` (the UTF-8 storage requirement no longer applies under UXS5).
- **Loops calling `To_UTF_8` or `To_Unicode`** inside per-character loops must be checked in L1 (one call per operation).

### 4.2 The UXS5 behaviour review (part of L1, explicit)

Each construction path, its UXS1 behaviour (today), its UXS5 behaviour (spike or code), and the fix.

| # | Path (file) | UXS1 today | UXS5 | Fix (L1) | Aclida-visible |
|---|---|---|---|---|---|
| 1 | `string_types.From_UTF_8` (checked; `uxstring_utf_8_bridge.adb`) | validator first; invalid → result error; valid → raw storage | validator first (same accept set as standard); then `From_UTF_8` strips one BOM | guard-BOM decode | leading BOM kept on all backends (Q4) |
| 2 | argv: `uxstring_command_line.Argument` / `Argument_Count` (`:31-40`, unchecked `From_UTF_8`) | raw storage; invalid detected later → unhandled `DATA_ERROR` (§ 3.4) | raises `ENCODING_ERROR` for truncated/stray bytes; accepts overlong, surrogate, `> 10FFFF` | validator; failure policy Q11 | Aclida reads argv at `root_command.adb:8675-8679` (`Str_Vec.Append (Raw_Argv, OS_Args.Argument (I))`). Unhandled today; the completion path has a `when others => null` handler (`aclida_completion_tests.adb:1530-1545`), whose coverage of this path was not traced |
| 3 | environment: `uxstring_environment.From_OS_String` (`:26-34`, unchecked, `when others => Null_String`) | raw storage; invalid bytes kept | the catch-all returns an empty string for ill-formed values, silently; overlong etc. accepted | validator; failure policy Q12 | Aclida reads environment in `root_command.adb:4187, 9239, 9282` and `completion-install.adb:146` |
| 4 | `From_Latin_1` (`uxstring_operations.adb:34-39, 65, 129`) | code points | code points | none | none |
| 5 | `From_Wide_Wide_String` (+ `_With_Substitute`, `_Skip_Invalid`, `_Checked`) | sanitised to U+FFFD, then `&` | sanitised, then `From_Unicode` | policy P (§ 4.1) | none; standard `?` (Q13) |
| 6 | `Text_IO.From_UTF_8` (`uxstring_text_io.adb:23-26`) | validated, then decoded or Latin-1 | same, and BOM stripped from the line | guard-BOM decode | file input (not on argv path) |
| 7 | Width and UTF-8 bridges (`uxstring_width.adb:20`) | checked bridge | checked bridge (validator first) | none beyond 1 | none |
| 8 | To side: `To_Wide_Wide_String`, `To_UTF_8` | `DATA_ERROR` on malformed storage | storage is always code points: no `DATA_ERROR` at this point | none | the error moves to ingress (2, 3) |

**Consequence for Aclida.** After the switch and without the ingress fix, an invalid argv byte on uxstring ends the program at argument collection (`Encoding_Error`, unhandled), instead of later in the parse (`DATA_ERROR`, unhandled). The observable change is the error's place and name, not the crash. The ingress fix (L1 plus the Q11 policy) is what changes the outcome. The standard backend is not changed by UXS5.

**Which tests and backends would notice.** No existing Aclida test asserts the behaviour of invalid argv or environment bytes on any backend (the byte literals in the tests are valid multibyte sequences, such as `E2 80 A6`; `aclida_completion_tests.adb:1537` mentions "malformed inputs" only in a comment). So the UXS5 change is **not** caught by the current suite. L1 and L2 must add these tests on all five backends.

## 5. Aclida operations and equivalence

### 5.1 New public operations (decided, Q3)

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

--  min (Total, Limit).  SPARK profile; the body is SPARK_Mode Off.
function Field_Count_Up_To (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Positive;
```

- `Limit` bounds the work by the caller's need. No index argument, so no invalid-index state to define.
- **Deleted** in this work (§ H, Q3): `Delimited_Field_Count`, `Delimited_Field` and `Delimited_Field_Span` (with their `Pre` contracts). The public spec loses them; the callers in § 5.2 move.

### 5.2 Migration list (every caller, test, doc and example)

**Source (libs/cli/src):**

| Unit | Lines (today) | Change |
|---|---|---|
| `aclida-cli-arity.ads` | 364-395 (declarations, doc, `@relation` tags) | delete the three; add `Split_Delimited`, `Field_Count_Up_To` with the tags moved |
| `aclida-cli-arity.adb` | 500-548 (bodies), 508-510, 520-548 | delete; `Split_By_Char` rewritten in L5 |
| `aclida-cli-parsing-parser.adb` | 690, 720 | `Field_Count_Up_To (…, Opt_Def.Max_Values)` |
| `aclida-cli-commands-root_command.adb` | 5270, 5282, 5284 | `Split_Delimited (Value, Delimiters, Limit => M + 1)`; `Count = 1` becomes `Fields.Length = 1 and not Truncated` |
| `aclida-cli-arguments.adb` | 487-488 (`Split_Option_Value`) | `Split_Delimited (Raw, Delimiters, Limit => Positive'Last)` |
| `aclida-cli-arguments.ads` | 85, 1179 (comments naming `Delimited_Field`) | text updated |
| `aclida-cli-commands-root_command.adb` | 5762 | unchanged (through `Split_Option_Value`) |

**Tests (libs/cli/tests/src):** `aclida_option_delimiter_tests.ads` (2 references) and `aclida_option_delimiter_tests.adb` (38 references) use the three helpers and migrate. `aclida_arity_tests.adb` uses `Split_By_Delimiter` and `Parse_And_Validate` only (unchanged). `aclida_captured_run_tests.adb` uses `Split_Option_Value` (unchanged).

**Docs:** `docs/tech-specs/option-value-surface.md` (14 references: lines 61, 77, 135, 145, 146, 148, 149, 264, 437, 476, 749, 752, 806, 836). Updated in L2. `docs/known-issues.md` (KI-046 block, lines 918-997) is rewritten and closed in L7.

**Examples** (`libs/cli/examples`): none reference the three helpers. **Requirements:** no requirement names them; the `@relation` tags move with the code (FUNC-PARSE-015, FUNC-PARSE-030, and FUNC-PARSE-015 on the span helper). **CHANGELOG:** no reference.

### 5.3 Equivalence arguments (hand proof sketches, supporting evidence only)

These are arguments written by hand. The boundary tests (§ 7.3) and the proof gate are supporting evidence for them, not proofs. The boundary tests check fixed outputs for chosen inputs. The proof gate only detects regressions in units that are already proved; it does not prove E1 or E2. A machine-checked proof would need a ghost model of the guard or the bind loop, which is out of scope here.

- **E1, parser guard.** Let `T_k` be the original `Taken` and `T'_k` the one computed with `Field_Count_Up_To`. `Taken` is read only in the loop guard `Taken < Max_Values` (`parser.adb:692`; the other occurrences are the declaration and the two updates). Induction:
  - Start: `T'_1 = min (n_1, 256)`; the guard `T < 256` gives the same result for both.
  - While the guard holds, every `n_j < 256` and `T_k < 256`, so `min (n_j, 256) = n_j` and `T'_k = T_k`.
  - When the guard fails for `T_k` (≥ 256), either `n_k ≥ 256` (then `T'_{k+1} ≥ 256`) or `T'_{k+1} = T_{k+1} ≥ 256`.

  So the sequence of consumed tokens is identical, given that `Taken` is used nowhere else.
- **E2, root bind.** The original loop binds fields `1 .. Count` until `Context_Overflow` is set. Let `F = M + 1 - t` be the number of fields that set it. With `Limit = M + 1` (≥ 2) the new loop has `min (Total, M + 1)` fields:
  - If `Total ≤ M + 1`, both loops see the same fields in the same order.
  - If `Total > M + 1`, the overflow happens at field `F ≤ M + 1`, which is inside the truncated list. The fields after it are never bound in either version.

  The argument relies on `Record_Occurrence` reporting `Added = False` exactly when the recorded count would exceed M, which was read but not proved. The overflow message names the option (`root_command.adb:5163`), not the value.
- **E3, `Split_Option_Value`.** `Limit = Positive'Last` returns every field, so the result is identical by construction.
- **E4, public `Split_By_Delimiter`.** Unchanged in result: the same `Value_List` and `Truncated`. Checked by golden outputs on each backend (§ 7, L5).

### 5.4 Why not cap the existing exact count

The earlier cap proposal changed the observable answer of `Delimited_Field_Count`, which was a public, SPARK-profiled function documented as "the number of fields". It also made the parser depend on a capped number. The threshold operation keeps the exact meaning of its result for the parser's purpose and does not change any answer the parser or the binder can observe.

## 6. Open questions

Q1 to Q10 are decided (§ H). Four questions are raised by the UXS5 change and are open:

- **Q11. Invalid UTF-8 in argv: which policy on every backend?** Facts: today on uxstring an invalid argv byte is an unhandled exception (exit 1); standard passes it through or prints a usage error (exit 2). After UXS5 without a fix, the uxstring exception moves to argument collection. Options:
  - (a) **Usage error on every backend**: "argument N is not valid UTF-8", exit 2, before parsing. Standard changes (today it accepts the bytes). `--help` and `--version` behaviour to be stated.
  - (b) **Replacement**: each invalid sequence becomes U+FFFD at ingress, on every backend. Lossy and silent; standard changes.
  - (c) **Keep bytes on standard, error on uxstring**: violates the rule that code behaves identically on every back end. Not recommended.
  - Blocks: the ingress part of L1 and the argv tests of L2 (§ 7).
- **Q12. Invalid environment values: which policy on every backend?** Facts: uxstring (UXS5) returns an empty string silently for ill-formed values (`From_OS_String`); standard keeps the bytes. Aclida reads the environment for completion and for diagnostics (`root_command.adb:4187, 9239, 9282`; `completion-install.adb:146`). Options:
  - (a) **Treat an ill-formed value as absent** (the empty string, as uxstring does now), on every backend. Simple; silent.
  - (b) **Replacement**: U+FFFD for each invalid sequence, on every backend. Keeps the variable present; changes standard.
  - (c) **Keep bytes on standard, empty on uxstring**: violates identical behaviour.
  - Blocks: the environment part of L1.
- **Q13. The substitute for surrogates and out-of-range values: which character on every backend?** Facts: U+FFFD on wide_string, wide_wide_string and uxstring; `?` on standard (§ 3.8). Options:
  - (a) **U+FFFD everywhere** (standard changes; a substitute becomes three bytes). Majority of backends; the Unicode replacement character. **Recommended.**
  - (b) **`?` everywhere** (three backends change; `?` is not a Unicode-aware substitute).
  - (c) **Per backend** (today): violates identical behaviour.
  - Blocks: the standard part of the From vector set in L1.
- **Q14. Accept the storage cost of UXS5?** Facts: UXS5 stores 4 bytes per code point (`Unicode_Character_Array`), so a 131 000-character argument takes about 524 KB per copy instead of about 131 KB under UXS1 (ASCII). Aclida copies argv into several vectors. Options:
  - (a) **Accept** (default in this study). The memory cost is measured in L7.
  - (b) **Stay on UXS1** for uxstring and keep the B and A-on-UXS1 path (§ 4 earlier rounds): the quadratic conversion is then removed only by anystring's linear conversions and Aclida's single split, with the one-shot From and the ingress fix unchanged.

## 7. Implementation lots, gates and evidence

Two kinds of item are kept apart:

- **Gate**: a pass/fail check that blocks the next lot.
- **Evidence**: a measurement or review record that supports a claim, recorded with the lot but not blocking.

For Aclida, the five backends are run one at a time with `STRING_TYPE=<backend> gmake test`: `standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`.

| Lot | Scope | Gates (pass/fail) | Evidence (recorded, not blocking) |
|---|---|---|---|
| **L1** anystring on UXS5 (sibling, path pin) | `alire.toml:25` to `UXS5`; A′ (§ 4.1); the UXS5 review (§ 4.2); comments; the vector set | anystring's suite on the five backends (locally; its CI run follows the push decision, GitHub quota); identical vector results on the five backends for every row of § 4.2 that the current decisions govern; **blocked** on Q11 (argv), Q12 (environment), Q13 (standard substitute) for the rows they govern | re-run of the § 3.5 spike against the sibling build; memory of a 131 000-character string (Q14) |
| **L2** Aclida API and migration | § 5.1 new operations; deletion of the three helpers; migration per § 5.2 (source, tests, `option-value-surface.md`) | five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli`; `gmake trace-check` (tags moved with the code); boundary tests (§ 7.3) as behaviour gates; argv and environment tests for the L1 rows (blocked on Q11, Q12) | none |
| **L3** conversion boundary (seam) | `Aclida.CLI.Conversion_Boundary` and its test body; the probe child; GPR scenario `ACLIDA_CONVERSION_PROBE` (default disabled, § 7.1); routing of every conversion in scope (§ 7.1) | production five-backend `gmake test`; a build with the probe enabled passes the same suite; `gmake prove`, then `gmake prove-diff CRATE=cli`; G-grep (§ 7.2): no direct `To_Wide_Wide_String` in the scope units outside the boundary | recorded baseline counts per scenario |
| **L4** hot path | `lexer.adb:602, 614, 617` to `String_Types.Length`; the count and split of L2 through the boundary | G-count and G-work (§ 7.2); boundary tests (§ 7.3); five-backend `gmake test`; `gmake e2e E2E_ARGS=--all-backends`; `gmake prove`, `gmake prove-diff CRATE=cli` | E1 and E2 sketches (§ 5.3) |
| **L5** `Split_By_Char` | one wide string, through the boundary (public path); `Split_By_Delimiter` and `Parse_And_Validate` unchanged in result | golden outputs of `Split_By_Delimiter` and `Parse_And_Validate`, captured on each of the five backends before L5 starts and committed as test data, identical after; five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli` | none. The vss timing is not required |
| **L6** audit and fixes of the other whole-value sites (Q8, Q9) | § 7.5: `diagnostics-rendering.adb:506-534, 628-636` (one conversion per token per diagnostic, not per span); `root_command.adb:4253` (`Loc_Text`) and `:7888` (`Token_Text`) to a code-point `String_Types.Slice`; no change where the site already converts once per call | goldens of diagnostic and help output on the five backends, captured before L6 and identical after; G-count per diagnostic (§ 7.5, pass/fail); five-backend `gmake test`; `gmake prove-diff CRATE=cli` | none |
| **L7** final validation and closure (Q6, Q10) | the § 3.1 matrix on the final tree, run by a runner alone on the machine (no concurrent builds or other jobs); the memory measurement (Q14); the KI-046 block rewritten (`docs/known-issues.md`) and KI-046 closed; `option-value-surface.md` checked | KI-046 is closed only when the gates of L1 to L6 pass; the benchmark is reviewed by the human before closure, as evidence, with no automatic threshold | the § 3.1 table on the final tree (uxstring and standard, N = 500 to 4 000 and 131 000 chars, median of five) |

**Proof gate (L2 to L6).** `gmake prove` runs `tools/prove.sh` for every crate; `gmake prove-diff CRATE=cli` fails on any finding absent from `tools/proof_baseline/cli.txt`. The baseline has no arity entries, but that does not mean there is no impact: the parser is SPARK-on, the new `Field_Count_Up_To` is SPARK-profiled, and `Split_By_Char` is SPARK-on. A baseline update is a human decision. The proof gate detects regressions; it does not prove the equivalences in § 5.3.

### 7.1 Observation seam at the conversion boundary (Q5, option a)

- **Boundary.** Every whole-value or whole-token conversion in scope goes through one function, `Aclida.CLI.Conversion_Boundary.To_Wide (S : String_Type) return Wide_Wide_String` (the name is illustrative). The spec is `SPARK_Mode => Off` and has no state. Its production body is the plain conversion.
- **Scope (L3).** The lexer's `Assign_Locations`; the count and split operations; `Split_By_Char`; the bind functions of `root_command.adb`; `Loc_Text` and `Token_Text`; the diagnostics rendering units; `completion-engine.adb`; `command-serialization.adb`; `help/renderer.adb` and `help/list_layout.adb`. Units outside the scope keep their direct conversions.
- **Test body.** Under Q5 (a), the test project selects a second body of the same spec with the GPR scenario variable `ACLIDA_CONVERSION_PROBE` (default `disabled`, like `Coverage_Mode`). That body calls `Aclida.CLI.Conversion_Probe.Record (Code_Points)` and then converts. `Conversion_Probe` is a test-only child spec, present only in the test scenario, holding a protected counter and the reads `Conversions`, `Code_Points` and `Reset`.
- **SPARK and public API.** The boundary spec is SPARK-off; the mutable counter exists only in the test-only body and in the probe. The production library keeps no state and no extra public unit. The SPARK-profiled `Field_Count_Up_To` has a SPARK-off body that calls the boundary; no SPARK-on body calls it directly. Whether gnatprove rejects a direct SPARK call is to be confirmed in L3; the proof gate is the check.
- **Coverage.** Every conversion through the boundary is counted. Completeness is enforced by the grep gate in § 7.2.

### 7.2 Seam gates (deterministic, pass/fail)

- **G-count.** For the attached `--include=V` value with N = 100 and with N = 4 000 fields, the parse under the test body records the same number of conversions for both, and at most one whole-value conversion. Whole-token conversions are zero after L4 (at most one before).
- **G-work.** The sum of recorded code points over one parse of one occurrence is at most `2 × (code points of the argv token) + 64`. Before the fix it is about `262 × L`. The check counts code points and reads no clock.
- **G-grep.** No `To_Wide_Wide_String` in the scope units outside the boundary body (§ 7.1, scope).
- **Limit.** The seam counts conversions performed through the boundary and the code points they convert. It does not measure the cost inside anystring, which is gated by L1 (correctness) and evidenced by the benchmark (L7).

### 7.3 Boundary tests (deterministic, pass/fail)

These fix expected outputs for chosen inputs. They are gates for behaviour. They are supporting evidence for E1 and E2, not proofs (§ 5.3).

- **Continuation ownership.** Values spanning two and three argv tokens with 255, 256 and 257 fields in total.
- **Overflow.** `Total` = M, M + 1, M + 2 and 2M + 5, for M in {1, 2, 64, 512}, with `t = 0` and `t > 0`: the error text, the bound fields, and their spans.
- **Spans.** The spans of fields 1, M and M + 1 equal the pre-change spans for the same argv.
- **Single field with no delimiter.** The `Count = 1` bind is unchanged.
- **Invalid argv and environment** (blocked on Q11 and Q12): one test per decided policy, on all five backends.

### 7.4 Scaling benchmark (evidence, not a gate; run at L7)

- The § 3.1 matrix on the final tree, run by a runner alone on the machine (no concurrent builds or other jobs), median of five runs, uxstring and standard, N = 500, 1 000, 2 000 and 4 000, and the 131 000-character single value. The result is recorded in KI-046 at closure.
- Predictions to check: uxstring time close to standard across N; the single-argument case no longer quadratic; the 262 conversions cost about 14 ms at N = 2 000 on uxstring (§ 3.2 and § 3.5 predictions).
- Not a gate: CI timing is not reliable enough for a threshold, and a timeout cannot interrupt a synchronous parse.

### 7.5 Audit scope and gates (L6, Q9)

| Site | Finding | Action |
|---|---|---|
| `diagnostics-rendering.adb:506-534` | the primary span text converts the same argv token once per span (`To_Wide_Wide_String (Diagnostics.Argv (D).Element (S.Token + 1))`) | convert once per token per diagnostic (cache), not once per span |
| `diagnostics-rendering.adb:628-636` | `WW_Length (Q (T))` and `To_Wide_Wide_String (Raw (T))` per span | cache per token |
| `diagnostics-rendering.adb:186-234` | `WW_Length` and per-token conversions in one pass per token | linear in total; no change beyond boundary routing |
| `diagnostics-rendering.adb:405-416, 474-482, 118` | once per label, highlight or diagnostic | no change beyond boundary routing |
| `root_command.adb:4253` (`Loc_Text`) | converts the whole argv token per location, then slices | code-point `String_Types.Slice` of the token |
| `root_command.adb:7888` (`Token_Text`) | converts the whole token per span | code-point `String_Types.Slice` |
| `completion-engine.adb:538-540` | converts `Partial` and the delimiters once per call; inner loop over the delimiter set | no change beyond boundary routing |
| `command-serialization.adb:156, 1199` | once per value; per-code-point emission is linear | no change beyond boundary routing |
| `help/renderer.adb:187`, `help/list_layout.adb:256` | delimiters only, once per call | no change beyond boundary routing |

Gates: the goldens of diagnostic and help output on the five backends (captured before L6, identical after) and G-count per diagnostic (the argv token is converted at most once per diagnostic, pass/fail, under the test body).

## 8. Not verified

- **The UXS5 Aclida binary.** No Aclida or anystring build was run for this decision (another agent was building). The predictions in §§ 4 and 7.4 come from the spike (§ 3.5) and the code; L7 measures them.
- **The invalid-argv outcome under UXS5 in Aclida.** Inferred from the spike and from `root_command.adb:8675-8679`. Not run. The completion-mode handler's coverage of argv collection was not traced.
- **Standard and wide back ends under the new policies.** Their behaviour is described from the code (§ 3.8); not run.
- **`Split_By_Char` on vss.** Quadratic by code reading (`vss_operations.adb:91-95`); the L5 goldens check the result, not the time.
- **The count of 262** is a code reading (§ 1); no instrumentation was added.
- **`root_command.adb:5762`** (`Split_Option_Value` on `Elements`) was not traced.
- **E1 and E2** are hand proof sketches (§ 5.3). Supporting evidence only.
- **gnatprove** was not run in this study. Whether gnatprove rejects a direct SPARK call to the boundary is to be confirmed in L3 (§ 7.1).
- **`Record_Occurrence`** reporting `Added = False` exactly when the recorded count would exceed M was read, not proved (E2).

## 9. Process notes and side effects

- **Lockfiles.** The two `alire.lock` files in the worktree (gitignored) are copies of the main checkout's files (§ 3.6), with the same SHA-256. A fresh `alr` in this worktree solved to an empty solution without them.
- **Shared sibling build outputs.** `alr` builds the path-pinned anystrings in place, so `/home/heziode/workspaces/anystring` (which `../anystring` links to) received new `obj/` and `lib/` outputs for the uxstring and standard builds of the earlier rounds. No sibling source was edited in this study. **Other worktrees that link to this checkout may need to rebuild**, because their anystrings build outputs now reflect earlier configurations. The UXS5 switch in L1 will require a rebuild everywhere the anystrings pin is used. The sibling's `.serena/project.yml` was already modified before this study.
- **Example bins.** The example's `bin/` was deleted and rebuilt once per backend (CLAUDE.md). `obj/uxstring` and `obj/standard` are separate.
- **Spikes** under `/tmp/ki046-spike`, not committed. They depend on uxstrings only. The UXS5 spike rebuilt uxstrings only.
- **Bench commands** ran inline because `bench.sh` is not in the shell allowlist. Binaries ran through `alr -n exec` because direct execution is not allowlisted.

## H. Human decisions (2026-11-17)

Recorded from the orchestrator's message of 2026-11-17. Each decision is binding on the lots in § 7.

- **Q1. Publication of the anystring change.** Fix anystring on its path pin first (the change and its tests in the sibling). Publication (a new version, a tag, the `~0.3` pin in `libs/cli/alire.toml`) comes later, with the other siblings before 0.1.0.
- **Q2. Move to UXS5.** `anystring/alire.toml` `UXS_VARIANT` changes from UXS1 to UXS5. This is a behaviour change. The UXS5 review (§ 4.2) is an explicit part of L1, with its tests.
- **Q3. API.** Add `Split_Delimited` and `Field_Count_Up_To`, and delete `Delimited_Field_Count`, `Delimited_Field` and `Delimited_Field_Span` in this work (pre-release; aligned with the framework precedent recorded in round 1: clap has no count-only API, picocli passes an arity-derived limit). Every caller, test, doc and example is listed in § 5.2.
- **Q4. Leading U+FEFF.** Fix the quirk: values keep their leading U+FEFF, as on the other backends. Tested on all five backends, including argv and environment bytes that start with a BOM.
- **Q5. Seam.** Option (a): a test-only body of the conversion boundary, selected by the GPR scenario variable `ACLIDA_CONVERSION_PROBE` (default `disabled`). § 7.1.
- **Q6. Benchmark.** The scaling benchmark is run by a runner alone on the machine at the final lot (L7).
- **Q7. Upstream.** No upstream report. The finding is noted in KI-046 only.
- **Q8. `Split_By_Char`.** In this KI. A lot (L5) with goldens on the five backends and the proof gate.
- **Q9. Other whole-value sites.** In this KI. An audit and fix lot (L6), with its tests and gates (§ 7.5).
- **Q10. KI-046 text.** KI-046 is rewritten and closed in the final lot (L7).

**Implications recorded with the decisions.** Q2 makes the Element-based conversions linear, so the quadratic term on uxstring goes away in the variant switch itself. Q2 also moves invalid-byte handling to ingress, which is why Q11 to Q14 exist. Q3 deletes three public functions. Q5 and Q9 add a test-only build scenario and touch the diagnostics and help units.

**Second round of decisions (human, 2026-11-17).** Framework practice cited: on invalid UTF-8 in argv, 4 of 8 frameworks replace with U+FFFD through their runtime (picocli/JVM, commander.js and oclif/Node, cliffy/Deno), clap errors (`InvalidUtf8`, `clap_builder/src/error/kind.rs:256`, `parser/parser.rs:439`), cobra (Go), click (Python `surrogateescape`) and optparse-applicative pass the bytes through.

- **Q11. Invalid UTF-8 in argv:** (b) **U+FFFD replacement on every backend** (standard changes: it no longer keeps raw bytes; uxstring no longer dies with `DATA_ERROR`).
- **Q12. Invalid environment values:** (b) **U+FFFD replacement on every backend** (the variable is present; standard and uxstring both change).
- **Q13. Substitute for surrogates and out-of-range values:** (a) **U+FFFD on every backend** (standard changes from `?`).
- **Q14. UXS5 storage cost:** (a) **accepted**; the memory measurement is recorded in L7.

## Open questions

None. Q1 to Q14 are decided (§ H).
