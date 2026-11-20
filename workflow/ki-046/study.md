# KI-046 study: the uxstring split cost

**Status:** study with the human decisions of 2026-11-17 recorded (§ H). No production change in this branch. Base `8011306e`, branch `ki-046/study`. Review round 3 applied: one replacement algorithm, per-back-end ingress, code-point length.
**Date:** 2026-11-17. **Platform:** Linux x86_64, 8 cores, 16 GiB.
**Toolchain:** GNAT 15.2.1 (`gnat_native 15.2.1`, the `alr` default), gprbuild 25.0.1.

## Summary

- **Root cause (anystring, as built today).** The uxstring back end pins `UXS_VARIANT = UXS1` (`anystring/alire.toml:25`). Under UXS1, `UXStrings.Element` is `Get_Unicode`, which calls `Skip (Index - 1)` from the start of the buffer, so one `Element` costs O(index). anystring's uxstring `To_Wide_Wide_String` (`uxstring_operations.adb:269-278`) calls `Element` for every index, so one whole-value conversion is O(L²) in code points.
- **Decided: move to UXS5 (§ H, Q2).** Under UXS5, `Element` and `Length` are O(1) (`uxstrings5.adb:318-319`, `:273-277`), so the per-index conversion is linear and the dominant quadratic term should disappear on uxstring (predicted from the spike, § 3.5; measured in L7). The switch is a behaviour change at the byte-ingress boundary, which § 4.2 reviews path by path.
- **Aclida side.** The count stays (about 262 conversions per attached delimited occurrence with default capacities: one whole-token and about 261 whole-value conversions, of which four per extracted field, two of them `Pre` re-counts). Under UXS5 each conversion is linear, so the constant factor remains. Splitting once per occurrence (§ 5) reduces it to one, and is needed on vss, where `Element` costs O(L) per call.
- **Other quadratic sites.** `Split_By_Char` loops over `Element`; it is linear on uxstring under UXS5 but still quadratic on vss. anystring's `From_Wide_Wide_String` appends one code point at a time, which is O(n²) under both UXS1 and UXS5, so it needs a one-shot build. The lexer converts every argv token whole (`lexer.adb:602`).
- **Invalid UTF-8 and the leading BOM (decided, § H Q4, Q11 to Q13).** One replacement algorithm R (§ 4.1: one U+FFFD per maximal ill-formed subpart, Unicode § 3.9, WHATWG) lives in one shared anystring unit and is used by the command-line and environment ingress of **all five** back ends (§ 4.3). The standard back end stores UTF-8 **bytes** (U+FFFD is the three bytes `EF BF BD`; `Length`, `Element` and `Slice` count bytes, § 3.8), so it stores the replaced bytes; the other four rebuild from the decoded code points. No ingress path calls a library decoder (they strip a leading BOM or raise). The exact decoded results are a gate (§ 7.6).
- **Code-point length.** `String_Types.Length` is bytes on standard and UTF-16 units on wide_string, so it cannot replace the lexer's code-point lengths (location offsets). L1 adds `String_Types.Code_Point_Length` (§ 4.4, decided: Q15).
- **Measured (UXS1, before the decision).** uxstring, 1 000 → 2 000 fields: 12.3 s → 61.1 s. Standard: flat at 0.3 s. One 131 000-character argument: 93.1 s on uxstring, 0.21 s on standard. The post-decision numbers are predictions until the final lot (§ 7, L7).
- **Lots.** L1 anystring: UXS5, the shared replacement unit, ingress on the five back ends, `Code_Point_Length`, the vector gates (with the UXS5 review as an explicit part); L2 Aclida API with the three helpers deleted, and the Aclida-level behaviour tests of the decided policies; L3 the conversion-boundary seam; L4 hot-path gates; L5 `Split_By_Char`; L6 audit and fixes of the other whole-value sites; L7 benchmark, KI-046 rewritten and closed. Q1 to Q15 are decided (§ H); no question is open.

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
| the U+FFFD sanitising policy is uniform | Not: standard substitutes `?` (`standard_string_operations.adb:353, 379`; its To side too, `:259`). wide_string, wide_wide_string and uxstring use U+FFFD. Q13 |
| Q4: values keep the leading U+FEFF "as on the other backends" | Only standard does. Ada `Decode` strips a leading BOM (wide_string and wide_wide_string argv, environment and `From_UTF_8`; spike, § 3.9). uxstring strips one (UXS5) or every one (From side, UXS1). vss: not run. L1 fixes every back end with the shared decoder (§ 4.1) |
| the guard-BOM decode keeps the input's BOM (earlier text of this study) | Dropped as the mechanism: no ingress path calls a library decoder any more (§ 4.1) |
| `String_Types.Length` can replace the lexer's `To_Wide_Wide_String (…)'Length` (earlier text) | No: bytes on standard, UTF-16 units on wide_string (§ 3.8). `Code_Point_Length` (§ 4.4) |
| uxstring environment: an ill-formed value is "absent" (earlier text) | The variable exists (`Env_Exists` True) with an empty value; wide_string and wide_wide_string `Iterate_Env` skip the variable instead (§ 4.3) |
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

**To side.** Under UXS1 the `Element` loop and `To_Unicode` agree on every malformed input, including the exception `ADA.IO_EXCEPTIONS.DATA_ERROR` (eleven cases, all equal). CESU surrogates (`ED A0 80`) decode to U+D800 on both paths. Under UXS5 these inputs never reach the storage: ingress replaces them (R, § 4.1).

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

So UXS5's eager decoder is **not** a validator: it accepts overlong, surrogate and out-of-range sequences, and it strips one leading BOM. The validator that anystring already uses for the standard backend (`anystrings_utf_8_validate.adb`, rules 4-6: overlong, surrogate, `> 10FFFF`) must run before any decode. A guard (`EF BB BF` + input) would keep the input's own leading U+FEFF, but it is not used: § 4.1 decodes with the shared decoder and never calls `UXStrings.From_UTF_8` on an ingress path.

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
- The full anystring test suite under UXS5 (L1), and the new vector gates (§ 7.6) on any back end: they are specified, not run.
- `Split_By_Char` and the public API. Only the command line was timed.
- vss and the wide back ends for `Split_By_Char` (its goldens are the gate, § 7, L5).
- The exact conversion count (instrumentation not added; § 1 is a code reading).

### 3.8 What each back end stores, and the substitutes it uses today

Code reading, anystring `95a76cf` (`src/strings/<backend>/`), except where § 3.9 says measured.

- **standard stores UTF-8 bytes.** `String_Type` is `Unbounded_String` and `Character_Type` is `Character` (`standard/string_types.ads:31-33`). `From_UTF_8_Standard` validates, then stores the bytes verbatim (`standard_utf_8_bridge.adb:21-30`). argv and environment are stored byte for byte with no check (`standard_command_line.adb:22`, `standard_environment.adb:13-31`). `To_String_Type (S : String)` also stores bytes as given, so Latin-1 bytes above `7F` (ill-formed UTF-8) can be stored.
- **Consequences on standard.** `Length` counts **bytes** (`string_types.ads:34`). `Element`, `Slice` and `Index` are byte-indexed, so a `Slice` can cut inside a multibyte sequence. `é` is 2 bytes, `€` 3, `😀` 4, and **U+FFFD is `EF BF BD`, 3 bytes**. The code-point view exists only through `To_Wide_Wide_String` (decode) and `From_Wide_Wide_String` (encode). Any Aclida code that needs code-point offsets must go through those, never through `Length` or `Slice`.
- **standard `To_Wide_Wide_String`** substitutes `?` for ill-formed storage and resynchronises **one byte at a time** (`standard_string_operations.adb:259, 331-337`): `E2 82 61` gives `? ? a`, where R (§ 4.1) gives one replacement then `a`. Its documentation comment says U+FFFD; the code uses `?`.
- **standard `From_Wide_Wide_String`** substitutes `?` for surrogates and values above `10FFFF` (`:353, 379`; `Invalid_Substitute_Codepoint`, `string_types.ads:200`, documented as "length-preserving", which the U+FFFD substitute is not: 1 code point in, 3 bytes out).
- **wide_string stores UTF-16 code units** (`Unbounded_Wide_String`). `Length` counts units: `😀` is 2. `From_Wide_Wide_String` emits surrogate pairs and U+FFFD for surrogates and out-of-range values (`wide_string_operations.adb:275-292`); `To_Wide_Wide_String` replaces a lone surrogate by one U+FFFD (`:221-260`).
- **wide_wide_string** stores code points; `From_Wide_Wide_String` substitutes U+FFFD (`wide_wide_string_operations.adb:249-256`).
- **vss** stores a `Virtual_String`; `Length` is `Character_Length` (code points). `To_Virtual_String (String)` raises `Constraint_Error` "Ill-formed UTF-8 data" (`vss-strings-conversions.adb:300-314`). `From_Wide_Wide_String` substitutes U+FFFD (`vss_operations.adb:318-333`).
- **uxstring (UXS5)** stores a code-point array; `Length` is O(1) and in code points.

So the same substitute character is **not** emitted today (standard `?`), `Length` has three different units, and standard is the only back end whose argv and environment ingress is a byte copy.

### 3.9 Ada `Decode` and the leading BOM (spike, measured)

`/tmp/ki046-r3/bomspike.adb`, GNAT 15.2.1, input `EF BB BF 61`: `Ada.Strings.UTF_Encoding.Wide_Strings.Decode` and `Wide_Wide_Strings.Decode`, with and without the `Input_Scheme => UTF_8` argument, all return **one** element (`a`): the BOM is stripped. wide_string and wide_wide_string argv, environment (`utf_8` policy) and checked `From_UTF_8` use these calls (`wide_command_line.adb:25-36`, `wide_wide_command_line.adb:26-40`, `anystrings_internal_wide_environment_encoding.adb:31-57`, `wide_utf_8_bridge.adb:39`, `wide_wide_utf_8_bridge.adb:36`), so they strip today, against Q4.

## 4. Options and the chosen path

Costs are predictions from § 3.2 and § 3.5, not measurements.

| Option | Status | uxstring after | standard / wide / vss | Files | Gate and risk |
|---|---|---|---|---|---|
| **Baseline (UXS1)** | rejected by § H, Q2 | O(L²) per conversion; 262 conversions | O(L) per conversion | — | — |
| **E. UXS5** (`UXS_VARIANT = UXS5`) | **chosen** (Q2) | `Element`, `Length` O(1); To-side loop linear (47 µs at 8 000 code points); `&` still O(n) | unchanged | `anystring/alire.toml:25` | Behaviour change at byte ingress (§ 4.2). Storage 4 bytes per code point (Q14) |
| **A′.** anystring: (i) the shared replacement unit R and ingress on all five back ends (§ 4.1, § 4.3); (ii) standard substitute U+FFFD (Q13); (iii) `Code_Point_Length` (§ 4.4); (iv) on uxstring, one-shot `From_Wide_Wide_String` and `To_Unicode` | **required** (the From side stays O(n²) under UXS5; Q4, Q11 to Q13 are decided) | To side linear; From side linear after the change; ingress replaced, never raising | standard changes (bytes replaced at ingress, `?` becomes U+FFFD); wide_string, wide_wide_string, vss change at ingress (no exception, BOM kept) | the files of § 4.3, plus `uxstring_operations.adb:269-296`, `uxstring_text_io.adb:23-26`, comments `uxstring_operations.adb:181-182`, `uxstring_utf_8_bridge.adb:21-26`. Aclida: unchanged source | Sibling change in anystring; suite and vector gates on all five backends (§ 7, L1) |
| **B.** Aclida: one split per occurrence (new operations, § 5); `Code_Point_Length` (§ 4.4) instead of `To_Wide_Wide_String (…)'Length` in the lexer; no `Pre` re-count on the hot path | **chosen** (Q3) | 1 conversion per occurrence; linear | 1 conversion per occurrence; linear | `arity.ads/.adb`, `arguments.adb`, `root_command.adb:5268-5286`, `parser.adb:690, 720`, `lexer.adb:602-617` | Equivalence arguments E1-E4 (§ 5.3) are supporting evidence; gates in § 7 |
| **D′.** Threshold-only count for the parser: `Field_Count_Up_To (Raw, Delimiters, Limit)` | **chosen** (Q3) | as B | as B | `arity.ads/.adb`, `parser.adb:690, 720` | SPARK-profiled. Argument E1 (§ 5.3) |
| **C.** Seam: a test-only body of the conversion boundary (Q5, option a) | **chosen** (Q5) | as B | as B | `Aclida.CLI.Conversion_Boundary`, GPR scenario `ACLIDA_CONVERSION_PROBE` | Gates in § 7.1-7.2 |
| **F.** Upstream UXStrings report | **not pursued** (Q7); noted in KI-046 | — | — | — | — |

Nothing in this table needs a further option for the performance question: E and A′ make the per-conversion cost linear; B and D′ make the number of conversions one per occurrence. The behaviour decisions (Q4, Q11 to Q14) are made (§ H) and are implemented by A′ (§ 4.1 to § 4.3).

### 4.1 A′: the anystring specification

**R, the one replacement algorithm.** A validator rejects; it does not replace. R is the Unicode Standard § 3.9 "U+FFFD Substitution of Maximal Subparts" (Table 3-7, well-formed UTF-8 byte sequences), which is also the decoder of the WHATWG Encoding Standard; Rust's `String::from_utf8_lossy` documents the same practice (not re-verified here). The frameworks of § H (second round) that replace do so through their runtimes (picocli/JVM, commander.js and oclif/Node, cliffy/Deno); which grouping each runtime applies was not checked, so R is fixed by the standard, not by them. Scan the bytes left to right; at a lead byte `b`:

| Lead byte | Accepted continuation bytes (in order) | Scalar |
|---|---|---|
| `00..7F` | none | 1 byte |
| `C2..DF` | `80..BF` | 2 bytes |
| `E0` | `A0..BF`, `80..BF` | 3 bytes |
| `E1..EC`, `EE..EF` | `80..BF`, `80..BF` | 3 bytes |
| `ED` | `80..9F`, `80..BF` | 3 bytes |
| `F0` | `90..BF`, `80..BF`, `80..BF` | 4 bytes |
| `F1..F3` | `80..BF` ×3 | 4 bytes |
| `F4` | `80..8F`, `80..BF`, `80..BF` | 4 bytes |
| `80..C1`, `F5..FF` | (not a lead byte) | ill-formed: this one byte |

- If a continuation byte is missing (end of input) or outside its range, the lead and the continuation bytes already accepted form **one** ill-formed maximal subpart, which gives **one** U+FFFD. Scanning resumes at the offending byte, which is not consumed.
- A stray continuation byte (`80..BF`, not preceded by an open sequence) is its own subpart: one U+FFFD per byte.
- `EF BB BF` is the ordinary scalar U+FEFF, **kept** (Q4), also at the start.
- The set R accepts equals the set `Anystrings_UTF_8_Validate` accepts (overlong forms, surrogates, values above `10FFFF`, `C0`, `C1` and `F5..FF` are all ill-formed). The property gate of § 7.6 checks this on a boundary alphabet.

**The shared unit.** `src/anystrings_utf_8_replace.ads/.adb`, next to `anystrings_utf_8_validate`: backend-independent, no state, spec `SPARK_Mode On`, linear:

```ada
--  One scalar or one maximal ill-formed subpart starting at Index; Scalar = 16#FFFD# when not Well_Formed.
procedure Next (Source : String; Index : Positive; Scalar : out Natural; Step : out Positive; Well_Formed : out Boolean)
  with Pre => Index in Source'Range;

function Decode_Replacing (Source : String) return Wide_Wide_String;   --  one element per Next step
function Replace_Ill_Formed (Source : String) return String;           --  the UTF-8 encoding of Decode_Replacing (Source); = Source when Source is well formed
function Code_Point_Count (Source : String) return Natural;            --  = Decode_Replacing (Source)'Length, without building it
```

`Replace_Ill_Formed (S)'Length <= 3 * S'Length` (each ill-formed byte becomes `EF BF BD`), with `Pre => S'Length <= Natural'Last / 3` for the run-time-error-free contract. `Validate (Replace_Ill_Formed (S)).Is_Ok` always.

**P, the From side (decided, Q4, Q13).** Every back end, including standard: surrogates (`16#D800#..16#DFFF#`) and values above `16#10_FFFF#` become U+FFFD; a leading U+FEFF is kept (no leading-run skip); the string is built once. On uxstring this is `UXStrings.From_Unicode` over the sanitised array (under UXS5 it stores the code points as given, with no BOM stripping, `uxstrings5.adb:570-575`; confirmed by vectors F05 and F06, § 7.6). On standard the substitute is encoded as the three bytes `EF BF BD`.

**Byte ingress (argv, `Command_Name`, environment, the checked `From_UTF_8`, Text_IO).**
- standard: `To_Unbounded_String (Replace_Ill_Formed (Raw))`.
- wide_string, wide_wide_string, vss, uxstring: `From_Wide_Wide_String (Decode_Replacing (Raw))` in the back end's own operations body.
- The checked `From_UTF_8` keeps its contract: it validates first and returns the error result for ill-formed input (`FUNC-UTF8-010`); for well-formed input it takes the same decode, so no replacement can occur.
- **No ingress path calls a library decoder.** `Ada.Strings.UTF_Encoding.*.Decode` and `UXStrings.From_UTF_8` strip a leading BOM (§ 3.5, § 3.9) or raise; `VSS.Strings.Conversions.To_Virtual_String (String)` raises. A grep gate in L1 (§ 7) checks that none of them appears in the bodies listed in § 4.3 outside `Anystrings_UTF_8_Replace`.
- Cost: one pass over the bytes plus one transient `Wide_Wide_String` (4 bytes per code point), then the back end's linear construction.

**To side (uxstring).** `return UXStrings.To_Unicode (Source)`; equal to the `Element` loop by construction (§ 3.5). On standard, `To_Wide_Wide_String` is `Decode_Replacing (To_String (Source))` (U+FFFD, algorithm R), replacing today's per-byte `?` resynchronisation.

**Comments to correct (L1).** `uxstring_operations.adb:181-182` (UXS5 stores code points, not validated UTF-8), `uxstring_utf_8_bridge.adb:21-26` (the UTF-8 storage requirement no longer applies), `standard/string_types.ads` near `:200` and `standard_string_operations.adb` near `:353` ("length-preserving", `?`), and `standard_string_operations.adb:37, 91` (the "U+FFFD, single-byte resync" default).

**Loops calling `To_UTF_8` or `To_Unicode`** inside per-character loops must be checked in L1 (one call per operation).

### 4.2 The UXS5 behaviour review (part of L1, explicit)

Each uxstring construction path, its UXS1 behaviour (today), its UXS5 behaviour (spike or code), and the fix. The other four back ends are in § 4.3.

| # | Path (file) | UXS1 today | UXS5 | Fix (L1) | Aclida-visible |
|---|---|---|---|---|---|
| 1 | `string_types.From_UTF_8` (checked; `uxstring_utf_8_bridge.adb:34`) | validator first; invalid gives an error result; valid is stored raw | validator first; then `UXStrings.From_UTF_8` strips one BOM | validator, then `From_Unicode (Decode_Replacing (…))` (no library decoder) | leading BOM kept on all backends (Q4) |
| 2 | argv: `uxstring_command_line.Argument` / `Command_Name` (`:31`, `:37`, unchecked `From_UTF_8`) | raw storage; invalid detected later, unhandled `DATA_ERROR` (§ 3.4) | raises `ENCODING_ERROR` for truncated/stray bytes and `FF`; accepts overlong, surrogate and `> 10FFFF` as code points | R (§ 4.1), Q11 | Aclida reads argv at `root_command.adb:8675-8679` (`Str_Vec.Append (Raw_Argv, OS_Args.Argument (I))`): replacement, no exception. The completion path has a `when others => null` handler (`aclida_completion_tests.adb:1530-1545`); its coverage of argv collection was not traced |
| 3 | environment: `uxstring_environment.From_OS_String` (`:28-34`, unchecked, `when others => Null_String`) | raw storage; invalid bytes kept | the catch-all returns an **empty value**; the variable still exists (`Env_Exists` is True); overlong etc. accepted | R (§ 4.1), Q12: present, with U+FFFD | Aclida reads the environment in `root_command.adb:4187, 9239, 9282` and `completion-install.adb:146` |
| 4 | `From_Latin_1` (`uxstring_operations.adb:34-39, 65, 129`) | code points | code points | none | none |
| 5 | `From_Wide_Wide_String` (+ `_With_Substitute`, `_Skip_Invalid`, `_Checked`) | sanitised to U+FFFD, leading U+FEFF run dropped, then `&` | sanitised, then `From_Unicode` | policy P (§ 4.1) | none |
| 6 | `Text_IO.From_UTF_8` (`uxstring_text_io.adb:23-26`) | validated, then decoded or Latin-1 | same, and one BOM stripped from the line | decode as row 1 | file input (not on the argv path) |
| 7 | Width and UTF-8 bridges (`uxstring_width.adb:20`) | checked bridge | checked bridge | none beyond row 1 | none |
| 8 | To side: `To_Wide_Wide_String`, `To_UTF_8` | `DATA_ERROR` on malformed storage | storage is always code points: no `DATA_ERROR` here | none | the failure moves to ingress, where R removes it (rows 2, 3) |

**Consequence for Aclida.** Without the ingress change, an invalid argv byte on uxstring would end the program at argument collection (`Encoding_Error`, unhandled) instead of later in the parse (`DATA_ERROR`, unhandled): the observable change is the place and name of the failure. With the decided policy (Q11, R) there is no failure: the value carries U+FFFD on every back end.

**Which tests and backends would notice.** No existing Aclida test asserts the behaviour of invalid argv or environment bytes on any backend (the byte literals in the tests are valid multibyte sequences, such as `E2 80 A6`; `aclida_completion_tests.adb:1537` mentions "malformed inputs" only in a comment). The change is **not** caught by the current suite, so L1 and L2 add the vector gates and behaviour tests of § 7.6 and § 7.3 on all five back ends.

### 4.3 Ingress and storage per back end: today and after L1

"After L1" is the same for argv, `Command_Name` and present environment values on every back end: R, no exception, the variable stays present, the leading BOM kept. Line numbers are anystring `95a76cf`.

| Back end | Stores; `Length` unit | argv today | Environment today | After L1: files and change |
|---|---|---|---|---|
| standard | UTF-8 **bytes**, one `Character` each; `Length` = bytes; U+FFFD = 3 bytes | bytes verbatim, no check (`standard_command_line.adb:22, 26`) | bytes verbatim (`standard_environment.adb:13, 26, 71, 88`) | `standard_command_line.adb:22, 26`: `To_Unbounded_String (Replace_Ill_Formed (Ada.Command_Line.…))`. `standard_environment.adb:13, 26` (value) and `:71, 88` (`Iterate_Env`: value and name): same. Q13: `standard_string_operations.adb:259, 331-337` (To side: `Decode_Replacing`) and `:353, 379` (From side: substitute U+FFFD, encoded as 3 bytes); `standard/string_types.ads:200` (`Invalid_Substitute_Codepoint`) and its comment |
| wide_string | UTF-16 units; `Length` = units (`😀` = 2) | `Wide_Strings.Decode`: raises `Encoding_Error` (unhandled); strips a leading BOM (§ 3.9) | `utf_8` policy: same `Decode`; `Get_Env` catch-all gives an empty value (variable exists); `Iterate_Env` **skips** the variable (`wide_environment.adb:111-160`). `latin_1` policy: byte = code point, nothing ill-formed | `wide_command_line.adb:25, 33`; `wide_env_encoding/utf_8/anystrings_internal_wide_environment_encoding.adb:31-57` (`Decode_Wide`, `Decode_Wide_Wide`); `wide_utf_8_bridge.adb:39`. The `latin_1` encoding unit is unchanged (Q11 and Q12 do not arise: every byte is a code point). The gate runs the default `utf_8` policy; Aclida's GPRs default to it (`libs/cli/aclida_cli.gpr:20`) |
| wide_wide_string | UTF-32; `Length` = code points | `Wide_Wide_Strings.Decode`: raises, strips a leading BOM | as wide_string | `wide_wide_command_line.adb:26, 35`; the same encoding unit; `wide_wide_utf_8_bridge.adb:36` |
| vss | `Virtual_String`; `Length` = `Character_Length` (code points) | `To_Virtual_String (String)`: raises `Constraint_Error` (unhandled); BOM behaviour not run | `From_UTF_8_String` catch-all gives an empty value (variable exists) (`vss_environment.adb:21-27`) | `vss_command_line.adb:34, 39`; `vss_environment.adb:21-27` (`Get_Env`, `Iterate_Env` reach it); `vss_utf_8_bridge.adb` |
| uxstring (UXS5) | code-point array; `Length` = code points, O(1) | `UXStrings.From_UTF_8`: raises, strips one BOM | `From_OS_String` catch-all gives an empty value (variable exists) (`uxstring_environment.adb:28-34`) | `uxstring_command_line.adb:31, 37`; `uxstring_environment.adb:28-34` (the catch-all is removed: nothing can fail); `uxstring_utf_8_bridge.adb:34`; `uxstring_text_io.adb:23-26`; `uxstring_operations.adb:269-296` |

Out of this study's scope: the `*_directories` bodies (file names), the `Text_IO` bodies of the other three back ends beyond using the same decode if they decode UTF-8 (the L1 grep gate lists them), and `Set_Env` and the other egress paths.

### 4.4 `Code_Point_Length` (new anystring operation; Q15)

- **Problem.** `String_Types.Length` is bytes on standard, UTF-16 units on wide_string, code points elsewhere (§ 3.8). The lexer's `Source_Loc` offsets are code points (`lexer.adb:602-628`, from `To_Wide_Wide_String (…)'Length`). Replacing those by `Length` would shift offsets on standard for every multibyte character (`é`: 2 against 1; U+FFFD: 3 against 1) and on wide_string for supplementary characters (`😀`: 2 against 1).
- **Operation.** In every `string_types.ads`: `function Code_Point_Length (Source : String_Type) return Natural` with `Global => null` and the contract `Code_Point_Length (S) = To_Wide_Wide_String (S)'Length`, for **any** storage (including ill-formed standard storage and a lone surrogate in wide_string). Linear, no allocation. standard: `Code_Point_Count` over the buffer without copying it (`Ada.Strings.Unbounded.Aux.Get_String`). wide_string: units minus the number of valid high-plus-low surrogate pairs (a lone surrogate counts as one, as `To_Wide_Wide_String` replaces it by one U+FFFD). wide_wide_string and uxstring: `Length`. vss: `Character_Length`. A `custom` back end must provide it with the same contract.
- **Aclida use.** `lexer.adb:602` (`CP_Len`), `:614` and `:617` (the option-name lengths). `:628` and the other `Element (Arg, Pos)` reads stay: they index the ASCII prefix of a token (the comment at `:595-596`: short option characters are ASCII), where byte, unit and code-point positions coincide. The location vectors of § 7.6 (a multibyte attached value after an ASCII short option) pin this.
- **Gates.** L1: `Code_Point_Length (S) = To_Wide_Wide_String (S)'Length` on every vector of § 7.6 and on the storage-only cases (standard `To_String_Type` of ill-formed bytes; wide_string and wide_wide_string with a lone surrogate), on all five back ends. L4: the location vectors of § 7.6.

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

- `Field_Span` offsets are code points, computed on the wide string as today (`Wide_Field_Span`); they do not depend on the back end's `Length` unit.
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

## 6. Decided policies

Q1 to Q15 are decided (§ H). Nothing is open; the lots implement them, and the tests of § 7.3 and the vector gates of § 7.6 are mandatory.

| Q | Decision (§ H) | Implemented by | Gate |
|---|---|---|---|
| Q4 | A leading U+FEFF is kept on every back end (confirmed after the BOM fact correction, § H) | R: the BOM is an ordinary scalar (§ 4.1); no library decoder on an ingress path | vectors I04, I05, F05, F06 (§ 7.6); Aclida-level test A4 (§ 7.3); grep gate (L1) |
| Q11 | argv: U+FFFD replacement on every back end | R at the argv and `Command_Name` ingress of the five back ends (§ 4.1, § 4.3) | vectors I01 to I23 through a child process (§ 7.6); Aclida-level tests A1 and A2 (§ 7.3) |
| Q12 | environment: U+FFFD replacement on every back end; the variable stays present | R at the environment ingress of the five back ends (`utf_8` policy; the `latin_1` encoding has no ill-formed input, § 4.3) | vectors I01 to I23 and the states E1 to E3 (§ 7.6); test A3 (§ 7.3) |
| Q13 | U+FFFD for surrogates and out-of-range values on every back end, standard included | policy P (§ 4.1); standard substitute and To side (§ 4.3) | vectors F01 to F04 (§ 7.6) |
| Q14 | UXS5 storage cost accepted | none (recorded) | L7 memory measurement |
| Q15 | `String_Types.Code_Point_Length` is added to anystring | § 4.4 | `Code_Point_Length = To_Wide_Wide_String'Length` on the vectors and storage facts; location vectors O1 to O4 (§ 7.6) |

**Q15 (decided, § H): option (a).** The facts: `String_Types.Length` counts bytes on standard and UTF-16 units on wide_string (§ 3.8); the lexer's location offsets are code points; U+FFFD, which Q11 to Q13 now put into values, is 3 bytes on standard. Framework practice: the Rust string type keeps a byte `len()` and counts characters or display width as separate operations (`clap_builder/src/output/textwrap/core.rs:137`, `"Café Plain".len() == 11` with the note that `é` is two bytes, and `display_width`, `:55-78`). The options not taken: (b) keep one `To_Wide_Wide_String` per argv element in the lexer (a transient 4 bytes per code point, about 524 KB for a 131 000-character argument), and (c) redefine `Length`, `Slice` and `Element` as code-point operations on every back end (O(L) per call on standard and wide_string, and every anystring caller changes).

## 7. Implementation lots, gates and evidence

Two kinds of item are kept apart:

- **Gate**: a pass/fail check that blocks the next lot.
- **Evidence**: a measurement or review record that supports a claim, recorded with the lot but not blocking.

For Aclida, the five backends are run one at a time with `STRING_TYPE=<backend> gmake test`: `standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`.

| Lot | Scope | Gates (pass/fail) | Evidence (recorded, not blocking) |
|---|---|---|---|
| **L1** anystring on UXS5 (sibling, path pin) | `alire.toml:25` to `UXS5`; the shared unit `Anystrings_UTF_8_Replace` (R, § 4.1); ingress on the five back ends (§ 4.3); standard substitute and To side (Q13); policy P and the one-shot From side; `Code_Point_Length` (§ 4.4); the UXS5 review (§ 4.2); comments; the vector gates (§ 7.6) | anystring's suite on the five backends (locally; its CI run follows the push decision, GitHub quota), with the expectations that encoded `?` updated to U+FFFD; **the vector gates of § 7.6, with identical results on the five backends**: ingress I01 to I23 for argv, `Command_Name` and present environment values (child process), states E1 to E3, the checked `From_UTF_8`, the From side F01 to F06, storage facts, and `Code_Point_Length = To_Wide_Wide_String'Length`; the property gate of the replacement unit; the grep gate of § 4.1 (no library decoder on an ingress path) | re-run of the § 3.5 spike against the sibling build; memory of a 131 000-character string (Q14) |
| **L2** Aclida API and migration | § 5.1 new operations; deletion of the three helpers; migration per § 5.2 (source, tests, `option-value-surface.md`) | five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli`; `gmake trace-check` (tags moved with the code); boundary tests (§ 7.3) as behaviour gates; the Aclida-level tests A1 to A4 of the decided policies (§ 7.3), on the five backends | none |
| **L3** conversion boundary (seam) | `Aclida.CLI.Conversion_Boundary` and its test body; the probe child; GPR scenario `ACLIDA_CONVERSION_PROBE` (default disabled, § 7.1); routing of every conversion in scope (§ 7.1) | production five-backend `gmake test`; a build with the probe enabled passes the same suite; `gmake prove`, then `gmake prove-diff CRATE=cli`; G-grep (§ 7.2): no direct `To_Wide_Wide_String` in the scope units outside the boundary | recorded baseline counts per scenario |
| **L4** hot path | `lexer.adb:602, 614, 617` to `Code_Point_Length` (§ 4.4; not `Length`); the count and split of L2 through the boundary | G-count and G-work (§ 7.2); boundary tests (§ 7.3); the location vectors O1 to O4 of § 7.6 (code-point offsets, identical on the five back ends); five-backend `gmake test`; `gmake e2e E2E_ARGS=--all-backends`; `gmake prove`, `gmake prove-diff CRATE=cli` | E1 and E2 sketches (§ 5.3) |
| **L5** `Split_By_Char` | one wide string, through the boundary (public path); `Split_By_Delimiter` and `Parse_And_Validate` unchanged in result | golden outputs of `Split_By_Delimiter` and `Parse_And_Validate`, captured on each of the five backends before L5 starts and committed as test data, identical after; five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli` | none. The vss timing is not required |
| **L6** audit and fixes of the other whole-value sites (Q8, Q9) | § 7.5: `diagnostics-rendering.adb:506-534, 628-636` (one conversion per token per diagnostic, not per span); `root_command.adb:4253` (`Loc_Text`) and `:7888` (`Token_Text`) keep their wide slice (code-point indexed on every back end), routed through the boundary, with a multibyte golden; **not** `String_Types.Slice` (byte-indexed on standard, UTF-16 on wide_string, § 3.8); no change where the site already converts once per call | goldens of diagnostic and help output on the five backends, captured before L6 and identical after, including a multibyte and a U+FFFD token; G-count per diagnostic (§ 7.5, pass/fail); five-backend `gmake test`; `gmake prove`, then `gmake prove-diff CRATE=cli` | none |
| **L7** final validation and closure (Q6, Q10) | the § 3.1 matrix on the final tree, run by a runner alone on the machine (no concurrent builds or other jobs); the memory measurement (Q14); the KI-046 block rewritten (`docs/known-issues.md`) and KI-046 closed; `option-value-surface.md` checked | KI-046 is closed only when the gates of L1 to L6 pass; the benchmark is reviewed by the human before closure, as evidence, with no automatic threshold | the § 3.1 table on the final tree (uxstring and standard, N = 500 to 4 000 and 131 000 chars, median of three; decision of 2026-11-20, § 12.4) |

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
- **Limit.** The seam counts conversions performed through the boundary and the code points they convert. It does not count `Code_Point_Length` (a linear, allocation-free scan inside anystring, § 4.4), and it does not measure the cost inside anystring, which is gated by L1 (correctness) and evidenced by the benchmark (L7).

### 7.3 Boundary tests (deterministic, pass/fail)

These fix expected outputs for chosen inputs. They are gates for behaviour. They are supporting evidence for E1 and E2, not proofs (§ 5.3).

- **Continuation ownership.** Values spanning two and three argv tokens with 255, 256 and 257 fields in total.
- **Overflow.** `Total` = M, M + 1, M + 2 and 2M + 5, for M in {1, 2, 64, 512}, with `t = 0` and `t > 0`: the error text, the bound fields, and their spans.
- **Spans.** The spans of fields 1, M and M + 1 equal the pre-change spans for the same argv.
- **Single field with no delimiter.** The `Count = 1` bind is unchanged.
- **Aclida-level tests of the decided policies (L2; decided 2026-11-18: bbt scenarios, accepted in place of the AUnit spawn tests of the first draft).** Each one is a bbt scenario in the example's `tests/*.md`, run by `tools/run_e2e.sh --all-backends` on the five back ends as a child process with raw bytes (`printf` inside `sh -c`). The reason for bbt: the example binaries are built per back end by the runner; an AUnit test cannot locate them without a build coupling. `options_demo` carries A1, A2 and A4; `env_vars` carries A3.
  - **A1.** `--include=a<80>b` is accepted (exit 0, one value; Q11, no exception). The value's U+FFFD is observed through the error path, `--port=1<80>2`, rejected with the value shown as `'1�2'`. The include value itself is not observable as bytes at the example level: `options_demo` prints values through `To_Latin_1`, which cannot show U+FFFD. The stored bytes (`61 EF BF BD 62` on standard) are therefore not checked; the error path shows the same decoded value.
  - **A2.** A positional `<FF>` (an unexpected argument): exit 2, and the usage error names U+FFFD (it said `?` on standard before).
  - **A3.** `LOG_LEVEL=a<FF>`: the invalid-value usage error (exit 2) with the value shown as `'a�'` and the environment-variable note (Q12). `API_TOKEN=abc<FF>` is accepted (the value is redacted). The `API_TOKEN` rule counts code points (§ H).
  - **A4.** `--port=<EF BB BF>12`: rejected as a non-integer with the value shown with its leading U+FEFF, so the BOM is kept (Q4). A stripped BOM would parse as `12` and be accepted. The error path is used because `To_Latin_1` maps U+FEFF away.

### 7.4 Scaling benchmark (evidence, not a gate; run at L7)

- The § 3.1 matrix on the final tree, run by a runner alone on the machine (no concurrent builds or other jobs), median of three runs (orchestrator decision, 2026-11-20: three runs are sufficient, since the benchmark is evidence and the before/after gap is orders of magnitude; § 12.4), uxstring and standard, N = 500, 1 000, 2 000 and 4 000, and the 131 000-character single value. The L7 run also covered N = 20 000 and wide_wide_string. The result is recorded in KI-046 at closure.
- Predictions to check: uxstring time close to standard across N; the single-argument case no longer quadratic; the 262 conversions cost about 14 ms at N = 2 000 on uxstring (§ 3.2 and § 3.5 predictions).
- Not a gate: CI timing is not reliable enough for a threshold, and a timeout cannot interrupt a synchronous parse.

### 7.5 Audit scope and gates (L6, Q9)

| Site | Finding | Action |
|---|---|---|
| `diagnostics-rendering.adb:506-534` | the primary span text converts the same argv token once per span (`To_Wide_Wide_String (Diagnostics.Argv (D).Element (S.Token + 1))`) | convert once per token per diagnostic (cache), not once per span |
| `diagnostics-rendering.adb:628-636` | `WW_Length (Q (T))` and `To_Wide_Wide_String (Raw (T))` per span | cache per token |
| `diagnostics-rendering.adb:186-234` | `WW_Length` and per-token conversions in one pass per token | linear in total; no change beyond boundary routing |
| `diagnostics-rendering.adb:405-416, 474-482, 118` | once per label, highlight or diagnostic | no change beyond boundary routing |
| `root_command.adb:4253` (`Loc_Text`) | converts the whole argv token per call, then slices the `Wide_Wide_String` (code-point indexed on every back end) | keep the wide slice, routed through the boundary; one conversion per call is the bound. **Not** `String_Types.Slice`: byte-indexed on standard, UTF-16 on wide_string (§ 3.8) |
| `root_command.adb:7888` (`Token_Text`) | the same, per span | the same |
| `completion-engine.adb:538-540` | converts `Partial` and the delimiters once per call; inner loop over the delimiter set | no change beyond boundary routing |
| `command-serialization.adb:156, 1199` | once per value; per-code-point emission is linear | no change beyond boundary routing |
| `help/renderer.adb:187`, `help/list_layout.adb:256` | delimiters only, once per call | no change beyond boundary routing |

Gates: the goldens of diagnostic and help output on the five backends (captured before L6, identical after; they include a token with `é€😀` and one with a U+FFFD, so a byte-indexed slice on standard or a UTF-16 slice on wide_string would fail), and G-count per diagnostic (inside `Diagnostics.Rendering` an argv token is converted at most once per diagnostic; `Loc_Text` and `Token_Text` convert exactly once per call; pass/fail, under the test body).

### 7.6 Vector gates (mandatory; identical results on the five back ends)

**Harness (L1, anystring tests).** Two test-only executables, both outside the production library.
- `ingress_probe`, built once per back end (`STRING_TYPE`). It prints, for each argument after argv[0]: the code points of `To_Wide_Wide_String (Argument (I))` in hex, `Code_Point_Length`, `Length`. It prints the same three for `Command_Name`. For the variable `PROBE_ENV` it prints `Env_Exists`, the code points of `Get_Env`, and whether `Iterate_Env` visits it (with its value).
- `argv0_exec`, one build, back-end independent. `argv0_exec <program> <argv0> [<arg> …]` replaces itself with `<program>` through the POSIX `execv` (imported with `Interfaces.C`; available on Linux and macOS), passing `<argv0>` verbatim as the new process's argv[0] and the rest as argv[1…]. Plain `GNAT.OS_Lib.Spawn` cannot do this: it sets argv[0] to the program path.

The AUnit test calls `GNAT.OS_Lib.Setenv ("PROBE_ENV", <raw bytes>)`, then `GNAT.OS_Lib.Spawn` of `argv0_exec` with the probe as `<program>`, the Table I bytes as `<argv0>` and as the following argument (so each row is checked once through `Command_Name` and once through `Argument`), and the output redirected to a file; it compares the printed text exactly. A probe run never raises and exits 0. Evidence that the runtime exposes a raw argv[0]: on Linux, GNAT 15.2.1's `Ada.Command_Line.Command_Name` printed the bytes `61 FF 80 62` for a program started with `exec -a` and that argv[0] (`/tmp/ki046-r3/cnspike.adb`, § 3.9); macOS was not run. Whether GNAT passes arbitrary bytes through `Setenv` and `Spawn` unchanged, and how it treats an empty argv[0] (I01), are assumed from the runtime (§ 8) and confirmed by the first run of rows I10 and I01.

**Table I, ingress.** Bytes (hex) to the decoded code points (hex), by algorithm R (§ 4.1). Each row is run as an argv element, as argv[0] (`Command_Name`), as `PROBE_ENV`, and through the checked `From_UTF_8`. `Length` is `standard / wide_string / the other three`. Every back end must print the same code points; only `Length` differs, as listed.

| ID | Bytes | Decoded code points | `Code_Point_Length` | `Length` |
|---|---|---|---:|---|
| I01 | (empty) | (none) | 0 | 0 / 0 / 0 |
| I02 | `61 62` | 61 62 | 2 | 2 / 2 / 2 |
| I03 | `C3 A9 E2 82 AC F0 9F 98 80` (valid multibyte) | E9 20AC 1F600 | 3 | 9 / 4 / 3 |
| I04 | `EF BB BF 61` (BOM, `a`) | FEFF 61 | 2 | 4 / 2 / 2 |
| I05 | `EF BB BF EF BB BF 61` | FEFF FEFF 61 | 3 | 7 / 3 / 3 |
| I06 | `78 E2 82` (truncated at the end) | 78 FFFD | 2 | 4 / 2 / 2 |
| I07 | `E2 82 61` (truncated before `a`) | FFFD 61 | 2 | 4 / 2 / 2 |
| I08 | `F0 9F 98 61` (4-byte truncated) | FFFD 61 | 2 | 4 / 2 / 2 |
| I09 | `C3` (lone lead) | FFFD | 1 | 3 / 1 / 1 |
| I10 | `61 80 62` (stray continuation) | 61 FFFD 62 | 3 | 5 / 3 / 3 |
| I11 | `80 80` | FFFD FFFD | 2 | 6 / 2 / 2 |
| I12 | `C0 80` (overlong) | FFFD FFFD | 2 | 6 / 2 / 2 |
| I13 | `C1 BF` (overlong) | FFFD FFFD | 2 | 6 / 2 / 2 |
| I14 | `E0 80 80` (overlong) | FFFD FFFD FFFD | 3 | 9 / 3 / 3 |
| I15 | `F0 80 80 80` (overlong) | FFFD ×4 | 4 | 12 / 4 / 4 |
| I16 | `ED A0 80` (surrogate, CESU) | FFFD FFFD FFFD | 3 | 9 / 3 / 3 |
| I17 | `ED 9F BF` (last scalar below the surrogates) | D7FF | 1 | 3 / 1 / 1 |
| I18 | `F4 90 80 80` (above `10FFFF`) | FFFD ×4 | 4 | 12 / 4 / 4 |
| I19 | `F5 80 80 80` (lead `F5`) | FFFD ×4 | 4 | 12 / 4 / 4 |
| I20 | `F4 8F BF BF` (`10FFFF`) | 10FFFF | 1 | 4 / 2 / 1 |
| I21 | `61 FF 62 FE` | 61 FFFD 62 FFFD | 4 | 8 / 4 / 4 |
| I22 | `E2 82 E2 82 AC` | FFFD 20AC | 2 | 6 / 2 / 2 |
| I23 | `EF BF BD` (a well-formed U+FFFD) | FFFD | 1 | 3 / 1 / 1 |

Per row, also: `To_UTF_8` of the stored value is well formed and is the canonical re-encoding (each U+FFFD is `EF BF BD`); the checked `From_UTF_8` returns Ok with the same code points for the well-formed rows (I01 to I05, I17, I20, I23) and the error result, **not** a replacement, for the others (its contract is unchanged); no exception, no non-zero exit.

**Table II, From side (policy P; code points in, code points out).**

| ID | `Wide_Wide_String` in | `To_Wide_Wide_String` of the result | standard `Length` |
|---|---|---|---|
| F01 | 61 D800 62 | 61 FFFD 62 | 5 |
| F02 | DFFF | FFFD | 3 |
| F03 | 110000 | FFFD | 3 |
| F04 | 10FFFF | 10FFFF | 4 |
| F05 | FEFF 61 | FEFF 61 | 4 |
| F06 | FEFF FEFF | FEFF FEFF | 6 |

**Table III, environment states.** E1: the variable is unset: `Env_Exists` False, `Get_Env` empty, `Iterate_Env` does not visit it. E2: set to the empty string: `Env_Exists` True, `Get_Env` empty, visited. E3: set to each non-empty row of Table I (I02 to I23): `Env_Exists` True, `Get_Env` is the decoded value of that row, visited with the same value. A non-empty malformed input therefore gives a non-empty replacement value: it is neither empty nor skipped. I01 (the empty value) is covered by E2.

**Table IV, storage-only facts (`Code_Point_Length = To_Wide_Wide_String'Length`).** S1: standard, `To_String_Type` of the single byte `E9` (Latin-1 `é`, ill-formed UTF-8): `To_Wide_Wide_String` is FFFD, `Code_Point_Length` 1. S2: standard, `To_String_Type` of `E2 82 61`: FFFD 61, 2 (R, not the old `? ? a`). S3: wide_string, a lone high surrogate `D800` built directly: FFFD, 1. S4: wide_string, `D83D DE00` (a pair): 1F600, 1. S5: wide_wide_string and uxstring, `D800` built directly: the storage value, `Code_Point_Length` = `Length` = 1.

**Table V, location vectors (L4; lexer `Source_Loc` in code points, identical on the five back ends).** Computed by hand from `Assign_Locations` (`lexer.adb:597-639`); L4 first records the pre-change values on the wide_wide_string back end (code points natively) and the hand numbers must match them before the lexer is edited.

| ID | argv element | Name token (First..Last) | Value token (First..Last) |
|---|---|---|---|
| O1 | `--include=é€😀` | 1..9 | 11..13 |
| O2 | `--include=a` + `FF` + `b` (stored as `a`, U+FFFD, `b`) | 1..9 | 11..13 |
| O3 | `--é=x` | 1..3 | 5..5 |
| O4 | `-o=é€😀` | 2..2 | 4..6 |

On standard, O2's value has 5 bytes and O1's 9; the offsets above are code points regardless.

**What the vectors pin (correction, 2026-11-19).** The vectors are hand-computed code-point offsets (Table V, from `Assign_Locations`). They were **not** captured as printed values before the edit, and the premise that the pre-L4 code gave byte or unit offsets is **wrong**: before L4 the lexer already computed `CP_Len`, `Last` and `Eq` with `To_Wide_Wide_String (...)'Length`, which is code points on every back end. So no vector changes value at L4. What the vectors do pin is the L4 choice of operation. Checked by a mutation on the standard back end (2026-11-19): the lexer with `String_Types.Length` in place of `Code_Point_Length` at the three sites fails **O1, O2, O3 and O4**. The byte offsets that `Length` gives on standard: O1 value token Last 19 (expected 13); O2 value token Last 15 (expected 13); O3 name Last 4 (expected 3) and value 6..6 (expected 5..5); O4 value Last 12 (expected 6). The committed lexer passes all four on standard, and the same expectations run on wide_string, wide_wide_string, vss and uxstring. The O-tests are AUnit tests in `aclida_cli_parsing_lexer_tests.adb` (`Test_Location_Vector_O1` to `O4`).

**Property gate of the replacement unit (L1, anystring unit test).** For every string of length 1 to 4 over the alphabet {`00 41 7F 80 8F 90 9F A0 BF C0 C1 C2 DF E0 E1 EC ED EE EF F0 F1 F3 F4 F5 FF`} (25 symbols, 25⁴ = 390 625 strings at length 4) and every 2-byte string: (a) `Decode_Replacing` equals an independent table-driven reference written in the test from Table 3-7 and sharing no code with the unit; (b) `Validate (S).Is_Ok` holds exactly when `Replace_Ill_Formed (S) = S`; (c) `Validate (Replace_Ill_Formed (S)).Is_Ok`; (d) `Code_Point_Count (S) = Decode_Replacing (S)'Length`.

## 8. Not verified

- **The UXS5 Aclida binary.** No Aclida or anystring build was run for this decision (another agent was building). The predictions in §§ 4 and 7.4 come from the spike (§ 3.5) and the code; L7 measures them.
- **The invalid-argv outcome under UXS5 in Aclida.** Inferred from the spike and from `root_command.adb:8675-8679`. Not run. The completion-mode handler's coverage of argv collection was not traced.
- **Ingress under R on any back end.** Specified (§ 4.1, § 4.3, § 7.6), not run. Only the Ada `Decode` BOM behaviour was measured (§ 3.9). The standard, wide_string, wide_wide_string and vss storage facts of § 3.8 and the "today" columns of § 4.3 are code readings.
- **vss and a leading BOM.** Whether `To_Virtual_String (String)` strips it was not run; R does not call it on an ingress path, so the question does not arise.
- **The Table V numbers** are computed by hand; the pre-change run must agree before L4 edits the lexer.
- **A short option with a non-ASCII character.** The lexer comment says short option characters are ASCII (`lexer.adb:595-596`); the `Element (Arg, Pos)` reads rely on it. Not traced.
- **`GNAT.OS_Lib.Setenv` and `Spawn` with arbitrary bytes.** Assumed to pass them unchanged; the first run of row I10 confirms it.
- **`argv0_exec` and `Command_Name`.** Linux was spiked (§ 7.6, `exec -a`), the `execv` launcher itself was not built, macOS was not run, and an empty argv[0] (row I01) was not tried; the first runs confirm them.
- **Text_IO and directories** of the back ends other than uxstring: out of scope except for the L1 grep gate (§ 4.3).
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
- **Rounds 3 and 4.** Two spikes, `/tmp/ki046-r3/bomspike.adb` (BOM) and `/tmp/ki046-r3/cnspike.adb` (raw argv[0], round 4), compiled with the GNAT 15.2.1 toolchain directly (no Aclida or anystring build, § 3.9). The anystring and vss_text sources were only read.
- **Spikes** under `/tmp/ki046-spike`, not committed. They depend on uxstrings only. The UXS5 spike rebuilt uxstrings only.
- **Bench commands** ran inline because `bench.sh` is not in the shell allowlist. Binaries ran through `alr -n exec` because direct execution is not allowlisted.

## 10. L3 and L4 record (2026-11-19)

Commit `c16b3b95` (L3 and L4 together, one commit because the lexer edits of both lots are intertwined), followed by the gap-closing pass of this record.

### 10.1 Seam counts over a real parse (G-count, G-work)

**Measurement.** `libs/cli/tests/probe_conversion_seam`, scenario `ACLIDA_CONVERSION_PROBE=enabled`. Each case is a real `Root.Run` of a configured root command: `--include` (delimiters `,`, variadic by word capture `Variadic`, repeatable) and `--name` (a plain string option). Every conversion made through `Aclida.CLI.Conversion_Boundary.To_Wide` is attributed to its call site: the boundary's `Site` parameter defaults to `GNAT.Source_Info.Source_Location`, which is evaluated at each call, so no caller changed and the production body ignores it. The probe aggregates per site (the caller's `file:line`) and per run.

**Classification.**
- *argv path (gated):* the lexer (`aclida-cli-parsing-lexer.adb`: no site after L4, since the lexer uses `Code_Point_Length`) and `aclida-cli-arity.adb`: `Field_Count_Up_To` (lines 491, 493: the parser's count of a word and its delimiter set) and `Split_Delimited` (lines 509, 512: the bind's split of a value and of its delimiter set).
- *outside (L6, not gated):* every other site. Excluded from the gates and listed below.

**Per-run table** (all sites of each run, from the final run of this pass; `calls` and `cp` are the conversions of the site and their code points):

| Run | exit | argv conversions | argv code points recorded | argv words (code points of the argv elements) | outside |
|---|---|---:|---:|---:|---|
| base (no argv) | 0 | 0 | 0 | 0 | none |
| attached N=2 (`--include=f1,f2`) | 0 | 2 | 6 | 15 | none |
| attached N=60 | 0 | 2 | 231 | 240 | none |
| attached N=4000 (overflow) | 2 | 2 | 22 893 | 22 902 | `diagnostics-rendering.adb:482` calls 1 cp 55 |
| separated W=1 N=2 | 0 | 4 | 12 | 14 | none |
| separated W=3 N=2 | 0 | 12 | 36 | 24 | none |
| separated W=3 N=20 | 0 | 12 | 426 | 219 | none |
| separated W=3 N=2000 (overflow) | 2 | 8 | 43 572 | 32 685 | `diagnostics-rendering.adb:482` calls 1 cp 55 |
| plain 100 characters | 0 | 1 | 100 | 106 | none |
| plain 20 000 characters | 0 | 1 | 20 000 | 20 006 | none |

Per site, the argv path of the successful runs is exactly: attached `arity.adb:509` (value, 1 call) and `:512` (delimiter set, 1 call); separated `arity.adb:491` (count, the set) and `:493` (count, the word) once per word, and `:509` and `:512` (split) once per word; plain `arity.adb:509` only (the empty delimiter set is not converted, see below). The overflow runs also split fewer words: the bind stops at the context capacity and binds nothing after the overflow (`Bind` exits the loop), so the split count is 1 for the first word of the overflowing occurrence (see the W=3 N=2000 row: 3 counts, 1 split).

**Budget, derived from the code path (per occurrence).**
- Attached `--include=V`: the lexer converts nothing (`Code_Point_Length`); the parser does not count attached forms; the bind splits V once: the value (V) and the delimiter set (one code point). **2 argv conversions.**
- Plain `--name V`: the bind splits V once; the delimiter set is empty and is not converted (`Split_Delimited`: `if Length (Delimiters) = 0 then ""`). **1 argv conversion** (the value).
- Separated word: the parser counts the word (`Field_Count_Up_To`: the word and the delimiter set, 2 conversions), then the bind splits it (the word and the set, 2). **4 argv conversions per word.** The word is converted twice on the argv path, once to count its fields (the parser must bound the continuation by fields, FUNC-PARSE-015 AC10) and once to split it. Both are linear in the word's length.

**G-count (independence of N and of the value length).** Attached: 2 conversions for N = 2, 60 and 4000. Separated: the same count for N = 2 and N = 20 fields per word (both successful). Plain: the same count for 100 and 20 000 characters. The overflowing runs stay within the budget (attached: 2; separated: 8 for three words, the bind stops at the capacity and splits no word after the overflow). The count differs from the successful run because the bind binds fewer words; this is the designed behaviour (past the capacity nothing more is bound), not a dependence on N.

**G-work.** Argv code points <= 2 x argv code points + 64 for every run. Measured margins: attached N=60, 231 <= 544; separated N=20, 426 <= 502 (the tightest: two whole-word conversions per word, plus one code point per delimiter-set conversion); plain 20 000, 20 000 <= 40 076; separated overflow, 43 572 <= 65 434 (the run's total of 43 627 includes the 55 code points of its diagnostic, an outside site).

**Deviation from the orchestrator's gloss, recorded.** The gloss "at most one whole-value conversion per value" is the study's G-count for the attached form counted on the value only: the value is converted once; the delimiter set is an additional constant-size conversion (one code point), counted here. The separated form converts each word twice by design (the count and the split). The study's normative gate is G-work (2 x argv + 64), which holds. **Decided by the orchestrator (2026-11-19): accepted.** The separated form keeps its two linear conversions per word (count, then split): the cost stays linear in the argument length, G-work holds, and removing the second conversion would require passing the parsed fields from the parser to the binder, an architectural change for a constant-factor gain. The work bound measured here applies to the gated scenarios (a one-code-point delimiter set); larger configured delimiter sets add a constant per conversion.

**Outside the argv path: the L6 list.** These sites were observed in the runs above and are not gated here (L6, section 7.5). Diagnostic rendering of the usage error: `aclida-cli-diagnostics-rendering.adb:482` (the offending token, 1 call, 55 code points). Not exercised by these scenarios, but in the seam's scope and outside the argv path: `aclida-cli-commands-root_command.adb` 4254 (`Loc_Text`), 6366 (the surplus-token join), 7893 (`Token_Text`); `aclida-cli-arguments.adb` 362 (`Canonical_Delimiter`), 432 (`Get_Implicit_Value_As_String`); `aclida-cli-completion-engine.adb` 539, 541; `aclida-cli-command-serialization.adb` 157, 1200; `aclida-cli-help-renderer.adb` 188 and `aclida-cli-help-list_layout.adb` 257; the other `aclida-cli-diagnostics-rendering.adb` lines (119, 187, 208, 235, 415, 440, 482, 515, 535, 638). None is changed by this lot.

### 10.2 Routed sites (every conversion of a delimited value or a location on the parse path)

| Unit | Sites (file:line, L3 state) | Form |
|---|---|---|
| `aclida-cli-arity.adb` | 491, 493 (`Field_Count_Up_To`), 509, 510 (`Split_Delimited`) | boundary |
| `aclida-cli-commands-root_command.adb` | 4254 (`Loc_Text`), 6366 (bind delimiter join), 7893 (`Token_Text`) | boundary |
| `aclida-cli-diagnostics-rendering.adb` | 119, 187, 208, 235, 415, 440, 482, 515, 535, 638 | boundary |
| `aclida-cli-completion-engine.adb` | 539, 541 | boundary |
| `aclida-cli-command-serialization.adb` | 157, 1200 | boundary |
| `aclida-cli-help-renderer.adb` | 188 | boundary |
| `aclida-cli-help-list_layout.adb` | 257 (SPARK-off `Delimiters_Annotation`) | boundary |
| `aclida-cli-arguments.adb` | 362 (`Canonical_Delimiter`), 432 (`Get_Implicit_Value_As_String`) | boundary (added in the gap-closing pass, on the parse path) |
| `aclida-cli-parsing-lexer.adb` | 602, 615, 619 (`Assign_Locations`) | `Code_Point_Length` (L4); no conversion |

Boundary sites: 25. `Code_Point_Length` sites: 3. Total 28 (the 26 of L3 plus the two `arguments.adb` sites).

**Out of the seam scope, decided by the orchestrator (2026-11-19):** `aclida-cli-suggestions.adb` (122, 123, 151, 152: edit-distance comparison of names and suggestions, not the argv parse path) and `aclida-cli-i18n.adb` (112: message templates). Both keep their direct `To_Wide_Wide_String`.

**G-grep (2026-11-19):** no `To_Wide_Wide_String` remains in the eight seam units or in `aclida-cli-arguments.adb`. The grep covers exactly those nine files.

### 10.3 Tests added (section 7.3)

`libs/cli/tests/src/aclida_delimited_boundary_tests.adb`, suite registered in `aclida_cli_tests.adb`, seven tests:

- limit boundaries, count and truncation: M in {1, 2, 64, 512}, Total in {M, M+1, M+2, 2M+5}: the first min (Total, M) fields, Truncated = (Total > M), `Field_Count_Up_To` agrees;
- limit boundaries, spans: an unlimited split, fields 1, M, M+1, M+2 with spans (2I-1, 2I-1);
- single-field and empty paths: no delimiter, empty Raw;
- empty field span: `a,,b` gives the span 3 .. 2 for the empty field;
- limit one is truncated;
- continuation over two words and over three words, Max_Values = 256: 255, 256 and 257 fields in total, and a word that starts at the maximum is a positional (see 10.4).

Scope of the boundaries: the split-level tests cover M in {1, 2, 64, 512} through the `Limit` parameter. The occurrence-level overflow at the context capacity (`Max_Options` +/- 1, +2, delimited fields) was already pinned for M = `Max_Options` = 64 by `aclida_captured_run_tests.adb`; the other M values are not run through the root command (the context capacity is one configured constant). The `t > 0` case of section 7.3 (overflow with recorded occurrences) is covered by the captured-run tests at M = 64 and not separately at other M.

### 10.4 Parser continuation: the 257-field case is the specified behaviour (AC10)

§7.3 says a continuation run of 257 fields must not put more than `Max_Values` into the occurrence. The specification says otherwise: FUNC-PARSE-015 AC10 (`aclida_option_delimiter_tests.adb`, `Test_Parser_Counts_Fields`) pins `--tag a,b c,d` with `Max_Values = 3` as `FT`: the loop guard is checked before each word, and a word that starts below the maximum is taken whole, even when it overshoots. A first attempt to bound the occurrence exactly (an exit before any word that would exceed the maximum) broke AC10 and was reverted; `aclida-cli-parsing-parser.adb` is unchanged from `ee53290c` in the branch.

The boundary test therefore pins AC10 precisely: a word that starts below `Max_Values` is taken whole (255, 256 and 257 fields in two and three words), and a word that starts at `Max_Values` is a positional. **Decided (human, 2026-11-19): AC10 governs.** §7.3's wording ("must not put more than Max_Values") is superseded: a continuation word that starts below `Max_Values` is taken whole, as picocli does by default (`ParserSpec.limitSplit` is off by default; it only caps the split at the max arity when enabled). The total number of values stays bounded by the context limit (KI-045). No behaviour change.

### 10.5 Adversarial review of `ee53290c..HEAD` (2026-11-19, performed by the implementing agent, not by a fresh reviewer)

- **AoRTE.** Every new arithmetic path was checked: `Field_Count_Up_To` (`Count` increments only below `Limit`), `Split_Delimited` (`Start := Offset + 1` over a bounded loop), the lexer `2 + Code_Point_Length` (as before), the probe's `Long_Long_Integer` counters. No new run-time check was introduced without a reason.
- **SPARK honesty.** The routed calls in SPARK-profiled units are only in SPARK-off subprograms (`Field_Count_Up_To`, `Split_Delimited`, `Assign_Locations`, `Delimiters_Annotation`, `arguments.adb`, which has no SPARK body). The boundary spec is SPARK-off; its comment on the global effect was corrected in this pass: the production body has no global effect, the probe body writes state and no proof unit depends on it. The proof gate (section 10.6) is the check.
- **Default build unchanged.** The production body is the plain conversion; `Code_Point_Length` equals `To_Wide_Wide_String'Length` by its contract (L1 tests). The disabled scenario keeps the same object, library and binary paths (`Probe_Suffix` empty); the five-backend runs use those paths.
- **Probe isolation.** The disabled scenario compiles `src` and `config` only; the probe unit is not compiled; the probe body is mapped by `package Naming` only when enabled. The seam gate program does not compile without the probe scenario (by design).
- **Found and fixed:** the boundary spec claimed the callers rely on a null Global of `To_Wide`; that is true only of the production body (corrected).
- **Found and not changed:** the parser continuation overshoot (10.4): AC10 is the specification, the open question is recorded.
- **Review round 1 (2026-11-19, Terra), fixed in this pass:**
  - P2-1: the boundary is a private child (`private package Aclida.CLI.Conversion_Boundary`); every routed caller still compiles (the bodies are in the hierarchy); the probe and the tests reach it through the probe scenario and the library-level gate; a negative probe (`tests/scripts/check_conversion_boundary.sh`, wired into `run-all-backends.sh`) proves a unit outside `Aclida.CLI` is rejected with the private-child marker.
  - P2-2: the gate drives a real `Root.Run` (section 10.1); the "modelled" caveat is removed; the gate's first separated scenario was not a continuation (the option was not variadic: word capture was not `Variadic`), which is corrected in the gate, not in the budget.
  - P3: the coverage object directory carries the probe suffix.
  - Added for the per-site attribution: the boundary's `Site` parameter is a defaulted `GNAT.Source_Info.Source_Location` (the default is evaluated at each call; the production body ignores it, so behaviour is unchanged and only the object code of each call gains a constant string).
  - Behaviour change, deliberate and small: `Split_Delimited` does not convert an empty delimiter set (`Length (Delimiters) = 0` gives the empty wide string, which is what the conversion gave). The plain option drops from 2 argv conversions to 1.

### 10.6 Gate of this record

### 10.7 Gate results (2026-11-19, the tree of this pass)

| Gate | Result |
|---|---|
| `alr build` of `libs/cli` (dev) and `alr build --release` | RC 0; no messages beyond the pre-existing `shared.gpr` notice |
| `gmake test` (standard, six crates) | cli 2638, docgen 312, style 182, reflow 87, common 110, terminal 37; 0 failed, 0 unexpected; no make error line. Exit status not captured to a file in this run |
| `tests/scripts/run-all-backends.sh` (five backends) | RC 0; 2638 passed on standard, wide_string, wide_wide_string, vss and uxstring (O1 to O4 included); the manifests are restored (`alire.toml` not modified) |
| suite with `ACLIDA_CONVERSION_PROBE=enabled` | 2638 of 2638 |
| seam gates G-count and G-work (probe scenario) | passed; N=100 and N=4000 both 2 conversions; code points 392 and 22893 |
| `tools/run_e2e.sh --all-backends` | RC 0; 161 ok; 0 FAIL |
| `tools/prove.sh cli` (timeout 900) | all proved; 130 unproved checks, 0 errors (the baseline count) |
| `gmake prove-diff CRATE=cli` | NEW 0 (RC 0); FIXED not reported (baseline captured with different arguments) |
| `gmake validate-reqs` | 52 files, 0 errors, 0 warnings; no make error line |
| `gmake trace-check` | RC 0 after the `--@covers` tags of the new tests (before the tags: 7 untraced TEST errors) |
| `gmake check-workflow` | passed; no make error line |
| `git status` | the commits of this pass only; `alire.toml` manifests unmodified |

The suite was run after the last code change (the `@covers` tags are comments): the standard build and run passed, 2638 of 2638, with the seven new tests OK.

## 11. L5 and L6 record (2026-11-19)

Goldens first: `libs/cli/tests/golden/split_parse.golden` and `diagnostics.golden` (test package `Aclida_Conversion_Golden_Tests`), captured on the five back ends before any production change; the five captures were byte-identical when made (MD5 compared in the session; the capture logs are in /tmp, not committed). The repository-visible evidence is the compare-mode run of the gate on every back end, which fails on any difference.

### 11.1 L5 `Split_By_Char`

- Before: `Element (Input, Pos)` per character and `Slice` per field, on `String_Type` (no conversion, but quadratic on vss and on uxstring under UXS1, since `Element` is O(index) there).
- After (`aclida-cli-arity.adb:397-453`): one `Aclida.CLI.Conversion_Boundary.To_Wide (Input)` (line 404); the delimiter is a code point (line 405), compared at line 432; fields are `From_Wide_Wide_String` of code-point slices. Body `SPARK_Mode => Off` with the spec unchanged, the pattern of `Field_Count_Up_To`. Register entry `B-ARITY-1` (`docs/proof/boundaries.md`).
- `Split_By_Delimiter` and `Parse_And_Validate` are unchanged in result: goldens identical on five back ends.
- Deviation, recorded: on `standard` a non-ASCII custom delimiter now matches its code point, not a byte (the study's code-point rule, § H). Before L5 that case differed by back end, so it is not in the goldens. ASCII delimiters are unaffected for well-formed input. Ill-formed input cannot reach the parser from the command line or the environment (ingress replacement, Q11 and Q12, `standard_command_line.adb:27`, `standard_environment.adb:18`); for a direct caller of the public `Split_By_Delimiter` with an ill-formed `String_Type`, standard now decodes it with U+FFFD like the other back ends, where it used to keep the bytes.
- Explicit custom-delimiter tests (`Test_Custom_Delimiter_Code_Points`, review round 2, P2-1): exact expected fields for the Latin-1 delimiters U+00E9, U+00FF and U+00C3 (the lead byte of U+00E9, which a byte split would cut), on all five back ends. They are not goldens: standard's `Character_Type` is Latin-1, so the non-Latin-1 delimiters (U+2192, U+1F600) cannot be expressed on every back end.
- Seam gate G-split (new): one `Split_By_Delimiter` converts the value once, for 2 and for 2000 fields; the conversion covers the code points of the value once; 2000 fields keep `Max_Values`.

### 11.2 L6 sites (before → after)

| Site (after the change) | Before | After |
|---|---|---|
| `diagnostics-rendering.adb:490` `Wide_Argv` (new), called once per `Render` (`:843`) | the primary span text converted per span, in `Highlighted` (base `Highlighted` at 481, its loop at 506-534) | each argv token converted once per diagnostic: 8 tokens, 8 conversions in the gate |
| `:556` `Highlighted`, primary span tokens | `To_Wide (Argv (D).Element (S.Token + 1))` per span and per `Highlighted` call (help, note, label lines) | `Argv_Wide (S.Token)`: no conversion |
| `:654-655` `Snippet`, token forms | `Quote_Token (Raw (I))`: a conversion and a `From` round trip per token | `Quote_WW (Argv_Wide (I))`: no conversion |
| `:213`, `:243` `Build_Line` | two conversions per kept token in the first pass (`Cell_Width`, `WW_Length`), one in the second (the line) | `Q (I)` directly: no conversion |
| `:664`, `:666` `Snippet` geometry | `WW_Length (Q (T))` and `To_Wide (Raw (T))` per span | `Shown'Length` and `Raw (T)`: no conversion per span |
| `:650`, `:653` redaction marker in `Snippet` | no conversion (the marker is a `String_Type` used as is) | converted through the boundary only when a token is redacted, once per redacted token |
| `Quote_Token` (`:119`) | public, used by the rendering test | kept (public API); not on the render path |
| `:374` `WW_Length` of labels; labels at `:423`, `:448` | once per label | unchanged (labels, not argv tokens) |
| `root_command.adb:4254` `Loc_Text` (arity error), `:7893` `Token_Text` (deprecation warning) | converted per call, wide slice (routed by L3) | unchanged: a code-point slice, already routed; root-run golden on the multibyte long option `--größe` (review round 2, P2-2) |
| completion-engine, command-serialization, help renderer/list_layout, arguments | routed by L3 | unchanged (linear; § 7.5) |

The G-diag gate (new, `conversion_seam_gates.adb`): one rendering of a diagnostic over an eight-word argv with 1 and with 12 spans converts 48 code points both times: 37 (the argv tokens, once) plus 11 (the message `: the value`). Empty labels add conversions but no code points.

### 11.3 Gates (2026-11-19, the final tree)

| Step | Result |
|---|---|
| `alr -n build` debug, `ACLIDA_BUILD_MODE=release alr -n build` | RC 0, no messages (after a `-gnaty0` indentation fix in `Snippet`, and one reflowed line) |
| `gmake test` (six crates) | cli 2647, docgen 312, style 182, reflow 87, common 110, terminal 37; 0 failed, 0 unexpected |
| `run-all-backends.sh` (five back ends, compare mode) | RC 0; 2647 on standard, wide_string, wide_wide_string, vss, uxstring (the root-run golden compared on each) |
| probe-enabled suite (`ACLIDA_CONVERSION_PROBE=enabled`, standard) | RC 0; 2647 |
| seam gates (probe) | all 22 checks passed: G-count, G-work, budgets, G-split, G-diag |
| `tools/run_e2e.sh --all-backends` | RC 0; 161 ok; 0 FAIL |
| `tools/prove.sh cli` (timeout 900) | all proved; 130 unproved, 0 errors (baseline 130) |
| `gmake prove-diff CRATE=cli` | NEW 0; RC 0 |
| `gmake validate-reqs` | RC 0; 52 files, 0 errors |
| `gmake trace-check` | RC 0 after the `--@covers` tags of the two golden tests (llr_8_parse.49, .54; and the `none:` form citing llr_15_diagnostics.2 and .3, as the rendering tests do) |
| `gmake check-workflow` | RC 0 |

Seam counts (G-count and G-work) are unchanged: they measure argv-path sites (`aclida-cli-parsing-lexer.adb`, `aclida-cli-arity.adb` `Field_Count_Up_To`/`Split_Delimited`), and L5 and L6 do not touch those paths.

### 11.4 Open items, recorded

- **`Loc_Text` and `Token_Text`: covered for the slice, not for every mutant (review round 2, P2-2).** The root-run golden `root_run.golden` runs `--größe` through an arity error (`Loc_Text`) and a deprecation warning (`Token_Text`); the wide slice is the one that prints the whole name. Limitation: both ranges start at code point 1, because short option characters are ASCII (`lexer.ads:133`), so no multibyte character can precede a range in this grammar. The golden kills a byte-indexed slice (it would print a truncated name, predicted, not run), but not a lexer that counts bytes at the range end, because `Natural'Min` clamps it. Decision for the human: accept this, or move the two slices into a seam-level function that a unit test can drive directly.
- **Five-back-end goldens are compare-only after this lot**: capture mode (`ACLIDA_GOLDEN_CAPTURE`) rewrites the files; it must not be used to hide a change.
- **Runner fix** (`run-all-backends.sh`, commit `ce770d92`): a failed `alr build` inside a backend let the stale binary run, because `run_backend` runs under `if`, where `set -e` does not reach the build subshell. Found while capturing the goldens; fixed by checking the build status.

### 11.5 Mutation checks (review round 3, decision 2)

Temporary mutants, applied to the tree, run on standard, then reverted and checked with `diff` against the backup:

| Mutant | Where | Result |
|---|---|---|
| byte-indexed slice (`String_Types.Slice` on code-point indexes, with the same clamp) | `libs/cli/src/aclida-cli-code_point_slice.adb` | 4 failed assertions in all: three of the four slice tests (multibyte before the range, multibyte inside it, clamp; the ASCII test passes) and `root_run.golden`, which differs at the same length |
| lexer counts bytes at the long-option range end (`Code_Point_Length (T.Value)` replaced by `Length (T.Value)`) | `libs/cli/src/aclida-cli-parsing-lexer.adb:615` | 2 failed assertions: the existing lexer test `O3: multibyte long name locations` (expected 1 .. 3, got 1 .. 4) and `root_run.golden` (514 bytes, now 528) |

The second row corrects the round-2 review, which said the lexer mutant survives because the range is clamped: the clamp does not apply, since the name is followed by `=x` in the same token. A first attempt at the byte-indexed mutant called itself recursively instead of `String_Types.Slice` and produced errors instead of wrong text; it was discarded and redone.

### 11.6 Review round 3 (2026-11-19): decisions 1 to 3

This section supersedes section 11.1 for the shape of the `Split_By_Char` body, and section 11.4 for `Loc_Text` and `Token_Text`.

1. **Proof kept.** `Split_By_Char` is a one-statement Off wrapper (`To_Wide`, then `Split_Code_Points`). The split is `Split_Code_Points`, private, SPARK On, on a `Wide_Wide_String`. `tools/prove.sh --unit libs/cli/src/aclida-cli-arity.adb`: 0 unproved. Every category of the old body is proved in the core (the table is in `B-ARITY-1`); the core has two loop invariants (the pre-L5 body had one, `Seg_Start <= Input_Len`; the L5 commit had none). Two other facts found on the way: `Seg_Start : Positive := Wide'First` left a `medium` check (`Natural := 0`, with the invariant conditioned on `Seg_Open`, removed it); `From_Wide_Wide_String` is accepted in the SPARK core.
   **Termination of `Split_By_Delimiter`.** A three-file experiment (`/tmp`, outside the repository): gnatprove proves the implicit `Always_Terminates` of a SPARK caller of a function whose SPARK Off body loops forever. So the termination proved for `Split_By_Delimiter` is an assumption about the Off wrapper, not a proof. The recommendation, not applied: an explicit `Always_Terminates` on the wrapper's specification as a trusted declared contract, registered in `B-ARITY-1`. Decision for the human.
2. **Testable slice.** The code-point slice of `Loc_Text` and `Token_Text` is `Aclida.CLI.Code_Point_Slice.Slice`, in a private unit (`libs/cli/src/aclida-cli-code_point_slice.ads`). It is not library API. The test project reaches it through `Aclida.CLI.Code_Point_Slice_Test_Seam` (`libs/cli/tests/src`, not shipped): a child of the private unit would itself be private, so the seam sits beside it under `Aclida.CLI`, the pattern of `Aclida.CLI.Help.Builder.Test_Seam`. Four unit tests (`aclida_code_point_slice_tests`) drive it on the five back ends. The mutation results are in 11.5.
3. **Accepted, documented.**
   (a) On standard, an ill-formed `String_Type` given directly to `Split_By_Delimiter` is decoded with one U+FFFD per ill-formed subpart, as on the other back ends, and the bytes are not kept. The spec comment of `Split_By_Delimiter` (`aclida-cli-arity.ads`) says so. Argv and environment values never reach it ill-formed (ingress, Q11 and Q12).
   (b) Delimiters above Latin-1: `Test_Unicode_Delimiters` (`aclida_conversion_golden_tests`). U+2192 splits on wide_string, wide_wide_string, vss and uxstring. U+1F600 splits on wide_wide_string, vss and uxstring. Skipped on standard, where `Character_Type` is Latin-1 and neither is a value, and on wide_string for U+1F600, where `Character_Type` is `Wide_Character` (the BMP). The guard is run-time (`Largest_Code`), because a static out-of-range `Character_Type'Val` does not compile on standard.

### 11.7 Gate of round 3 (final tree, 2026-11-19)

One gate, in this order, each step with its own RC: debug build RC 0 and release build RC 0 (no messages but the pre-existing `shared.gpr` notice); `gmake test` RC 0 (cli 2647, docgen 312, style 182, reflow 87, common 110, terminal 37; 0 failed); `run-all-backends.sh` RC 0 (2647 on each of the five back ends, compare mode, including the root-run golden and the Unicode delimiter test, which skips on standard and on wide_string for U+1F600 as in 11.6); probe-enabled suite RC 0 (2647); seam gates RC 0 (22 checks); `tools/run_e2e.sh --all-backends` RC 0 (161 ok, 0 FAIL); `tools/prove.sh cli` (log: all proved, 130 unproved, 0 errors; its exit code was not captured, the chain stopped after it); `gmake prove-diff CRATE=cli` RC 0 (NEW 0); `gmake validate-reqs` RC 0 (52 files, 0 errors); `gmake trace-check` RC 0; `gmake check-workflow` RC 0; `git status` clean apart from the commits. Two runs were discarded and rerun: one on a stale build log (a relaunch that returned the same job id left the earlier chain running), and one on a manifest left pinned by a killed run (restored from git).

## 12. L7 record (2026-11-20)

Lot L7 (§ 7, row L7): the § 3.1 matrix on the fixed tree, the memory measurement (Q14), the KI-046 closure. Branch `ki-046/l7-close`, base `8377392c` (L1 to L6 merged). No code changed: the only tracked edits are `docs/known-issues.md`, `CHANGELOG.md` and this section.

### 12.1 Method

- Build: `STRING_TYPE=<backend> alr -n build` in `libs/cli/examples/options_demo`, one backend at a time. `bin/` was removed before each later build and the binary copied aside (`/tmp/ki046l7-bin/<backend>/options_demo`). `obj/` was kept.
- Lockfiles: `libs/cli/alire/alire.lock` and `libs/cli/examples/options_demo/alire/alire.lock` copied read-only from the main checkout, as in § 3.6. SHA-256 identical to § 3.6 (`ae23ade4…cac4`, `2d08bd68…d104`). Both are gitignored.
- Two timings per cell, both median of three runs (orchestrator decision, 2026-11-20; see 12.4):
  - **alr mode**: `alr -n exec -- <binary> --include=<value> -i c`, the § 3.1 method. Wall time only.
  - **direct mode**: the binary run by a Python 3.13 driver (`python3 -I`, `os.wait4`). Exact exit code, `ru_maxrss` peak RSS, output MD5.
- Values: fields `1..N` joined with `,` (the `seq -s,` of § 3.1); single values `a` × L. The 131 000-character argument is `--include=` + 131 000 characters, the largest that `execve` accepts (§ 3.1).
- Benchmark runs were sequential, with no other build or benchmark running. Host load average before the run: about 5 on 8 logical CPUs.
- Scripts (throwaway, outside the worktree): `/tmp/ki046l7-bench/bench.py`, `driver.sh`, `summarize.py`. Raw data: `/tmp/ki046l7-times.tsv` (direct), `/tmp/ki046l7-times-alr.tsv` (alr), outputs under `/tmp/ki046l7-out/`.

### 12.2 Steps and RC

| Step | Result |
|------|--------|
| Copy lockfiles (gitignored) | done, SHA-256 as § 3.6 |
| `alr -n build`, uxstring | RC 0 (80.4 s) |
| `alr -n build`, standard | RC 0 |
| `alr -n build`, wide_wide_string | RC 0 |
| Direct benchmark, uxstring, standard, wide_wide_string (3 reps) | RC 0, 81 runs, `BENCH_DONE` |
| alr benchmark, uxstring, standard (3 reps) | RC 0, 54 runs, `BENCH_DONE` |
| `gmake validate-reqs` | RC 0, 0 violations, 52 files 0 errors 0 warnings |
| `gmake trace-check` | RC 0, 3196 checks from 4 inventories, 0 errors |
| `gmake check-workflow` | RC 0, 12 tasks |
| `git status` | only `CHANGELOG.md`, `docs/known-issues.md`, `workflow/ki-046/study.md` |

The `alr exec` probe for the field case (fields 2 000, both backends) returned RC 1 and the binary returned RC 2. That is an `alr` effect (12.4).

### 12.3 Measured tables (median of 3)

Table A, alr mode (§ 3.1 method), wall seconds. "Before" is § 3.1 (one run, pre-fix tree).

| Case | uxstring before | uxstring after | standard before | standard after |
|------|----------------:|---------------:|----------------:|---------------:|
| fields 500 | 2.91 | 0.297 | 0.25 | 0.217 |
| fields 1 000 | 12.33 | 0.343 | 0.31 | 0.301 |
| fields 2 000 | 61.06 | 0.356 | 0.34 | 0.286 |
| fields 4 000 | — | 0.323 | — | 0.351 |
| fields 20 000 | — | 0.578 | — | 0.558 |
| single 8 000 | 0.61 | 0.314 | 0.32 | 0.244 |
| single 32 000 | 5.46 | 0.263 | 0.24 | 0.288 |
| single 131 000 | 93.10 | 0.312 | 0.21 | 0.337 |

Table B, direct mode (binary alone): wall seconds, exit code and peak RSS (MiB).

| Case | uxstring | standard | wide_wide_string | exit | RSS uxstring | RSS standard | RSS wide_wide |
|------|---------:|---------:|-----------------:|-----:|-------------:|-------------:|--------------:|
| baseline `--include=a` | 0.018 | 0.005 | 0.009 | 0 | 13.3 | 14.9 | 15.0 |
| fields 500 | 0.033 | 0.007 | 0.018 | 2 | 13.3 | 14.9 | 15.0 |
| fields 1 000 | 0.050 | 0.007 | 0.016 | 2 | 13.5 | 14.9 | 15.0 |
| fields 2 000 | 0.064 | 0.008 | 0.015 | 2 | 13.5 | 14.9 | 15.0 |
| fields 4 000 | 0.035 | 0.009 | 0.020 | 2 | 13.8 | 14.9 | 15.0 |
| fields 20 000 | 0.047 | 0.018 | 0.020 | 2 | 18.2 | 14.9 | 15.0 |
| single 8 000 | 0.014 | 0.005 | 0.007 | 0 | 14.9 | 14.9 | 15.0 |
| single 32 000 | 0.017 | 0.006 | 0.007 | 0 | 15.0 | 14.9 | 15.0 |
| single 131 000 | 0.033 | 0.011 | 0.010 | 0 | 20.6 | 15.0 | 15.0 |

Output MD5 comparison, two separate claims. Direct mode, all three backends (`standard`, `uxstring`, `wide_wide_string`): one distinct MD5 per case. alr mode, two backends only (`uxstring`, `standard`; `wide_wide_string` was not run in alr mode): one distinct MD5 per case. The alr-mode MD5 includes the `alr` error echo. Field-case output is the usage error `too many options and values at '--include' (limit 64)` (61 bytes, KI-045). Single-value output is the normal 132 020-byte or 33 020-byte report.

### 12.4 Deviations and surprises

- **Repetitions (decided 2026-11-20 by the orchestrator).** Three runs per cell are sufficient. The benchmark is evidence, not a gate, and the before/after gap is orders of magnitude. § 7.4 and the L7 row of § 7 are amended to three runs to match.
- **`alr exec` exit code.** `alr -n exec` returns 1 for any non-zero child exit (the probe: child 2, `alr` 1). That explains the "Exit 1" of § 3.1. The binary exits 2 for the usage error, on every back end. Under `alr exec` Alire also echoes the whole argv in an `ERROR: Command […]` line: the alr-mode field output is 2 KB for N = 500 and 109 KB for N = 20 000, not 61 bytes. That echo is the same on every back end.
- **Memory tool.** `/usr/bin/time` is not installed. `ru_maxrss` from `os.wait4` of the binary is the method. `ru_maxrss` covers the binary alone, not `alr`.
- **Before values.** § 3.1 has no before value for N = 4 000 or 20 000 (only for 500, 1 000, 2 000 and single 8 000, 32 000, 131 000). The KI-046 entry from 2026-11-03 has 362 s for N = 4 000 on another tree (HEAD `425cf64`), which is not comparable with § 3.1 and is not used.
- **Prediction of § 7.4 (262 conversions, about 14 ms at N = 2 000).** Not confirmed as a figure. The uxstring minus standard gap in direct mode is 25 to 55 ms at each N, with noise of the same size. The gap is flat in N. The prediction is not used as a gate.
- **Memory increment.** The 131 000-character value costs 7.3 MiB over the uxstring baseline (UXS5 storage, 4 bytes per code point, about 0.5 MiB per copy). It is about fourteen copies' worth, not decomposed further. Accepted under Q14. `standard` adds 0.1 MiB.
- **Scaling.** The `uxstring` times are flat in N and in length, at the level of `standard`. No regression was found, so no fix was needed, and the L1 to L6 code is untouched.

### 12.5 Closure

- KI-046 is closed in `docs/known-issues.md` (table row and section rewritten, date 2026-11-20). The section carries the root cause, the L1 to L6 key commits, the decisions, Table A, Table B, the memory numbers and the residuals.
- KI-045 is unchanged. Its table still holds (the context limit of 64 gives the same usage error, now after a linear parse), so no cross-reference edit was needed.
- The `CHANGELOG.md` `Unreleased` / `Changed` gets one KI-046 entry: the behaviour changes (U+FFFD ingress on every back end, the code-point rules, the kept BOM) and the removed helpers. No `!` and no breaking-change wording (pre-release).
- Residuals recorded in KI-046 and not here: the anystring `Display_Width` sum (anystring `docs/text-model.md` § 10.1); the separated-form double conversion (accepted 2026-11-19, § 10.1); suggestions and i18n outside the seam.
- The § 7.4 "human review before closure" step is done: the human reviewed the benchmark (Table A, Table B, the memory numbers) and approved the closure of KI-046 on 2026-11-20 (Q6, Q10).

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

**Third round of decisions (human, 2026-11-17).**

- **Q15. Code-point length:** (a) **add `String_Types.Code_Point_Length`** (§ 4.4). Precedent: Rust/clap keep a byte `len()` plus separate character counting (`clap_builder/src/output/textwrap/core.rs:137`).
- **Q4, confirmed after the BOM fact correction:** keep the leading U+FEFF on all five back ends. This changes uxstring, wide_string and wide_wide_string; standard and vss already keep it (the vss part is the human's statement; this study did not run it, § 8), through the shared decoder R (§ 4.1).

**Notes added in review round 3 (not decisions).** Q4 assumed the other back ends keep a leading U+FEFF; only standard does today (§ 3.9, corrections table). The decision stands and is implemented on all five back ends by the shared decoder. Q11 to Q13 are implemented by the one algorithm R (§ 4.1) and the per-back-end assignment of § 4.3; "U+FFFD on every backend" means three bytes `EF BF BD` on standard, which stores UTF-8 (§ 3.8).

**Fourth round of decisions (human, 2026-11-18).** Recorded from the orchestrator's message of 2026-11-18.

- **Proof: saturated addition at the parser continuation.** The continuation count is added as `if Added >= Natural'Last - Taken then Taken := Natural'Last; else Taken := Taken + Added; end if;` (no overflow obligation). The loop guard `Taken < Max_Values` is unchanged, so the loop behaves identically for every reachable count. The saturation point (`Natural'Last`) differs from the former `Positive'Last - 1` only past 2^31 - 2 fields, which no argv can reach. The first-run prove NEW finding was this same obligation under its old name (`tools/proof_baseline/cli.txt`, line 94, `Taken + Ari.Delimited_Field_Count`); the baseline recalibration is a human decision.
- **Length bounds count code points.** `Min_Length`, `Max_Length` and `Length_In_Range` (the constrained-string checks and the `Aclida.CLI.Validation` built-ins) count Unicode code points with `String_Types.Code_Point_Length` on all five back ends, as Python and click do. On standard, `été` had length 5 before (bytes) and has length 3 now. The requirement statement `llr_10_constrained_strings.5` defines the unit (`meta.decision: "KI-046 H, 2026-11-18: length bounds count code points"`). Regression tests in `aclida_types_constrained_strings_tests` run on the five back ends; they fail on standard before the change.
- **A1–A4 as bbt scenarios** (§ 7.3), accepted.
- **Scope of the length rule (review round 1, 2026-11-18).** Every user-visible length comparison counts code points: the constrained-string checks, the built-in `Min_Length`/`Max_Length` validators, the length conditions of the builder and of the relationship helpers (`String_Length_Condition`), and the example token rules (`env_vars`, `env_mapping`, and the guide's example). Index loops keep storage units (`Starts_With`; the character-set loops and `Matches_Pattern` moved to code points in round 2 below), and emptiness checks are unchanged. Two character-semantics defects remain outside this lot and are recorded as findings: `Matches_Pattern` matches `?` one storage unit at a time, and the character-set checks iterate storage units, so a multibyte character appears to be rejected on standard (read from the code, not yet tested).

- **Character semantics, review round 2 (human, 2026-11-18).** The `?` of `Matches_Pattern` matches one code point on all five back ends (as Python `fnmatch` and Go `path.Match`); `*` matches any sequence of code points; literals compare as code points (`meta.decision: "KI-046 H, 2026-11-18: pattern '?' matches one code point"` on `llr_9_val.7`). The same round moved every remaining user-visible character rule to code points: the suggestion threshold (`Distance_Limit`) and the empty/length pre-filters of `Edit_Distance`, the allowed and forbidden character sets of the constrained-string checks and conditions (and the messages that list a set), `Aclida.Terminal.Display_Width`, and the `help_demo` label. Kept on storage units, with the reason: index loops that compare ASCII only (`Letters_Only`, `Digits_Only`, `Alphanumeric_Only` reject every non-ASCII unit on all back ends), prefix, suffix and substring checks (equal results on well-formed text), parsers that index and slice in one unit, `Failure_Text` and token resource bounds (proof bounds, not rules), and `Layout.Pad_Right` (its proven contract is stated in `Length`, no caller outside tests).

- **Parser continuation overshoot (human, 2026-11-19).** FUNC-PARSE-015 AC10 governs over the §7.3 wording: a continuation word that starts below `Max_Values` is taken whole (picocli default, `limitSplit` off); see § 10.4.

## Open questions

None. Q1 to Q15 and the later decisions are recorded (§ H).
