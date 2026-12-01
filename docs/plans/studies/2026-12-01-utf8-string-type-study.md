# Study: one UTF-8 string type for Aclida (lot `utf8-string-type`, phase 1)

**Date:** 2026-12-01. **Status:** input to [ADR-0045](../../adr/0045-utf8-string-type.md) (proposed).
**Scope:** the human decisions D1–D4 of 2026-12-01 (`workflow/utf8-string-type/brief.md`) are taken. This study does
not reopen them. It answers ksson's question on ada-lang.io (topic 4999), "where does the [UTF_8_String] model break
down?", point by point. It also measures the API surface and weighs the remaining options.
**Method:** read-only. No build, test or proof was run for this study. Proof figures come from the logs of the GNAT 16
check of 2026-12-01 (`/tmp/gnat16-check/`) and the recorded baselines. Every count gives its command, which was run
from the worktree root at base `8214bf34`.

## 1. Inputs and what still holds

| Input | What it says | Still holds? |
|---|---|---|
| Fable research (`existing/frameworks-analysis/string-strategy/fable-research.md`, outside git) | UTF-8 "has won" across languages; only clap keeps non-UTF-8 argv losslessly; ksson's borrow model breaks in five places in Ada; recommends `String` at the API and `Unbounded_String` storage behind a private type | Yes, except § 6.3 "bytes kept, U+FFFD only when decoding" (Go/Julia model). D2/D3 chose the Rust model instead: valid text, plus a separate raw getter |
| Astra analysis (same directory) | One private, definite UTF-8 value; validate once at ingress; keep U+FFFD for OS text arguments; a distinct opaque path for byte-exact OS values; decide before K3–K8 freeze their API; adapters in separate crates | Yes. Its storage advice (private value backed by `Unbounded_String`, "preferred first experiment") is S2 here |
| Study `docs/plans/studies/etude-string-abstraction-input-adr.md` (2026-11-27) | Recommended keeping anystrings (option A + D); measured costs | Its recommendation is overruled by D1. Still valid: § 0 measured facts (help record sizes 754,624 B on `standard` vs 1,936,448 B on `vss`; CI matrix ×5); § 3 "durable storage = heap-backed, never bounded inline" (KI-040); § 3 "public API returning `String` must copy" (accepted cost, secondary stack) |
| `workflow/string-backends/study.md` (2026-11-28) | Costs of the matrix: KI-037 vss stack overflow, KI-040 record sizes, KI-046 quadratic scans, ~22,800 lines in anystring/src | Yes, as evidence for D1 |
| Road plan `docs/plans/2026-11-22-road-to-1.0.0.md` | 1.0.0 = `libs/cli` proved on `standard` (`:9-17`); `wide_wide_string` and `vss` proof runs published (`:16-17`); reserve "may change if the community prefers to replace anystrings" (`:27-28`) | The reserve has been triggered. The criterion wording changes (requirements-changes.md § 4) |

Costs of the matrix that D1 removes (all recorded, not re-measured):

- `standard` is the only backend whose facade bodies are SPARK On. The four others have Off bodies and spec-level
  checks only (Fable research § 4.3).
- `Length ("héllo")` is 6 on `standard` and 5 elsewhere (Fable research § 4.3). Aclida already bypasses
  `Length`/`Element` for code points through `Conversion_Boundary.To_Wide` (22 call sites, § 5) and for width
  through umwi UTF-8 octets.
- Incidents: KI-001 (GNAT ICE on `vss`), KI-004 (wide backends wrote Latin-1), KI-037 (vss stack overflow, 8.9 MB
  registry), KI-046 (quadratic split on `uxstring`), the `UXString` double free (string-backends study § 2).
- Gates: 2,961 tests × 5 backends in the lot-3 gate (Astra analysis, "Proof and test economics"); e2e
  `--all-backends` × 2 `TERM` values in CI (`.github/workflows/ci.yml:982-991`, `:1160-1163`).

## 2. Where the model breaks down — point by point

ksson's model (brief, § Forum feedback): `subtype UTF_8_String is String with Dynamic_Predicate =>
SPARK.Strings.Unicode.UTF_8.Is_Valid_UTF_8 (UTF_8_String);` used for setters and getters, with storage internal.

### 2.1 Invalid UTF-8 in argv

- **Today.** `Run (Root)` reads `OS_Args.Argument (I)` into a vector (`libs/cli/src/aclida-cli-commands-root_command.adb:9216-9224`;
  `OS_Args` renames `String_Types.Command_Line`, `:108`). On `standard` that is
  `To_Unbounded_String (Anystrings_UTF_8_Replace.Replace_Ill_Formed (Ada.Command_Line.Argument (Number)))`
  (`anystring/src/strings/standard/standard_command_line.adb:25-27`; anystring `914f551`, the CI pin). The body is
  `SPARK_Mode => Off` (`:17`) and does not establish `Replace_Ill_Formed`'s precondition. Environment values take the
  same path (`standard_environment.adb:18`, `:31`). `Run (Root, Argv)` takes a caller vector with no check (`:9238`).
- **Break.** A `UTF_8_String` cannot carry the octets of a Unix file name that is not UTF-8. Example: argv token
  `caf\xE9.txt` (Latin-1 file name). The text getter returns `"caf" & U+FFFD & ".txt"` (octets
  `63 61 66 EF BF BD 2E 74 78 74`), and `Ada.Directories.Exists` on it is False for the real file. Two different
  names, `\xE9` and `\xE8`, collapse into the same text.
- **Answer (D3).** Text getter with U+FFFD per maximal subpart (unchanged behaviour), plus `Get_Raw_Value` returning
  the exact octets (ADR-0045 § 4). The arena keeps the raw octets only when ingress replaced something. `Run (Root,
  Argv)` validates the injected vector: it becomes a vector of `UTF_8_String` (the caller proves) or it goes through
  the same replacement as argv. **Working hypothesis:** the same replacement, so injected and process argv behave
  alike (Astra analysis, "Current argv").

### 2.2 The predicate is lost once stored

- **Break.** A `Dynamic_Predicate` constrains objects of the subtype, but a record component of `Unbounded_String`
  (or any storage) carries no predicate. A getter `return UTF_8_String` built from storage then needs a proof that
  the stored octets are valid, which nothing states.
- **Answer.** A private storage type with a `Type_Invariant` stating well-formedness (ADR-0045 § 3). It is assumed on
  the inputs of the storage package's public subprograms and proved on their outputs. The full view is
  `Unbounded_String`, whose GNAT 16.1.0 contracts state the content exactly. In
  `~/.local/share/alire/toolchains/gnat_native_16.1.0_9f74f58a/lib/gcc/*/*/adainclude/a-strunb.ads`:
  `To_Unbounded_String` post `To_String (Result) = Source` (`:122-127`); `To_String` post `'First = 1` and length
  (`:135-139`); `Append` exact content (`:149-175`); `Default_Initial_Condition => Length (Unbounded_String) = 0`
  (`:106`). Fable research left GNAT 16 contracts unverified (its § 8 point 6); this closes that point.

### 2.3 Client proof of literal arguments

- **Measured break.** The test client `/tmp/gnat16-check/sparkutf8/src/demo.ad[sb]` declares exactly ksson's subtype
  and calls `Set ("abc")` and `Set ("Caf" & Character'Val (16#C3#) & Character'Val (16#A9#))`. GNATprove 16.1.0
  (`--level=2 -j4`, `/tmp/gnat16-check/scripts/p1.sh`) proves 2 of 4 checks in `Demo.Run` and reports "medium:
  predicate check might fail" (`/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out:37`).
- **Cause.** `Is_Valid_UTF_8` is declared in the spec with `Post => (if S'Length = 0 then Is_Valid_UTF_8'Result)`
  only (`spark-strings-unicode-utf_8.ads:146-147`) and completed in the body as `is (Valid_From (S, 0))`
  (`.adb:687-688`). `Valid_From` is a loop function (`.adb:1068-1082`). Client proofs see neither.
- **Answer.** Aclida's predicate is its own expression function in the spec, non-recursive (local coverage
  formulation, ADR-0045 § 2), plus a ghost lemma proving it equal to SPARKlib's. **Risk:** provability of long
  literals (a 200-octet help text is a 200-way quantifier instance). U0 measures it. Fallback: put an ASCII fast path
  first (`Is_ASCII (S) or else …`, where SPARKlib's `Is_ASCII` is a plain quantified expression function, `.ads:149-154`).

### 2.4 String bounds not starting at 1

- **Break.** A caller may pass `Line (7 .. 20)` or a null slice `S (10 .. 9)`. Code that indexes `S (1)` or
  `S (I)` with `I in 1 .. S'Length` fails. Results built by slicing keep the source bounds.
- **Answer.** The predicate and all `Aclida.UTF_8` operations index by zero-based offset from `S'First`, as SPARKlib
  does ("Byte offsets are zero based and independent of String bounds", `.ads:18-21`). Every function returning
  `String` or `UTF_8_String` states `Result'First = 1`. Storage normalizes bounds (`To_Unbounded_String` accepts any
  bounds; `To_String` returns `'First = 1`).

### 2.5 `&` and length overflow

- **Break.** `A & B` on `String` has a length check: `A'Length + B'Length` must not exceed the index range. In SPARK
  this is a proof obligation for the caller, and the predicate of `A & B` is not automatic.
- **Answer.** Aclida's internal appends carry `Pre => Item'Length <= Natural'Last - Length (Target)` (the
  `Unbounded_String.Append` shape, `a-strunb.ads:163`). There is no clamp and no truncation. `Lemma_Concatenation`
  gives validity of `Left & Right`. A subtype cannot overload `"&"`. KI-045 applies the same discipline to counts
  (Astra analysis, "Encoding, operating-system input and storage").

### 2.6 Windows argv

- **Break.** The command line is UTF-16 and may contain unpaired surrogates, which no UTF-8 string can represent.
- **Answer.** The GNAT run-time converts to UTF-8 before Ada code runs (Fable research § 6.2: `rtinit.c`,
  `WideCharToMultiByte`). With flags 0 on Windows Vista or later, unpaired surrogates become U+FFFD (Microsoft
  reference and the Unicode book, cited in ADR-0045 § 4). Text getter: same as Unix. Raw getter: the run-time's
  octets, lossy only for unpaired surrogates. Documented asymmetry, as clap documents its error as "Non-Windows
  platforms only" (`clap/clap_builder/src/error/kind.rs:231-233`). **Unverified on a Windows host**; check before 1.0.0.
- Options: W1, accept the run-time conversion (recommended for 1.0.0). W2, own `GetCommandLineW` binding with WTF-8
  octets in the raw getter (Rust `OsString` model): lossless, adds a Windows-only `Off` unit and needs a Windows CI
  runner, possible after 1.0.0 without an API change. W3, a different raw type per platform: rejected, as it makes the
  API platform-dependent.

### 2.7 Terminal width (umwi)

- **Today.** `aclida-style.adb:1344-1348` passes `To_UTF_8 (Strip_Ansi (Input_Text))` octets to `Umwi.Count`
  (identity on `standard`). `aclida-reflow.adb:58`, `:79`, `:430-431`, `:768-769` pass `Umwi.UTF8_String` of octets
  obtained from `To_Latin_1` (`:487`, `:542-543`, `:1186-1187`). CLI diagnostics measure one decoded
  `Wide_Wide_Character` at a time (`aclida-cli-diagnostics-rendering.adb:127`).
- **Finding (by reading, not reproduced).** On `standard`, `To_Latin_1` writes each code point up to U+00FF as one
  octet and `?` above (`anystring/src/strings/standard/standard_string_operations.adb:153-165`). So reflow's
  `Wrap_Core` hands umwi Latin-1 octets labelled UTF-8, and writes them back into storage through
  `To_String_Type (Tok_Str)` (`aclida-reflow.adb:657`, `:659`, `:688`, `:698`). Input `"é"` (`C3 A9`) is measured from
  `E9`, an ill-formed octet. `"→"` (`E2 86 92`) becomes `?`. reflow's tests pin `STRING_TYPE.append =
  "wide_wide_string"` (`libs/reflow/tests/alire.toml:19-21`), where the same `To_Latin_1` maps code points above
  U+00FF to `?` too. To confirm with a test in migration lot U4.
- **Answer.** No model break: umwi already takes UTF-8 octets. With `UTF_8_String` every conversion before umwi goes
  away (`Umwi.UTF8_String (S)` is a view conversion of a `String`). Width policy moves to `aclida_text` in split 2b.

### 2.8 Text the framework retains or builds (cannot be borrowed)

| Text | Origin | Must the framework own it? |
|---|---|---|
| Names, descriptions, help | literals or run-time (i18n, ADR-0027; generated lists) | Yes: it outlives the declaring call. Ada has no `'static` borrow, and run-time text has no stable owner |
| argv values | `Ada.Command_Line.Argument (N)`, a new `String` per call | Yes: handlers read values after parsing, through handles (ADR-0015, ADR-0044) |
| `--opt=value`, clusters, delimited values, shortcut expansions | slices or synthesized | Yes: expansions have no original slice (`root_command.adb:9230-9244`, Astra analysis) |
| Environment and provider values | OS or callback | Yes |
| Diagnostics, suggestions, rendered help, completion scripts | built by Aclida | Built, not necessarily stored: a sink or a `String` result suffices |

- **Answer.** Ownership is internal (D2). ksson's "push the problem to the user" holds for the API types, not for
  storage. This is also the reason S1 (no storage) is rejected.

### 2.9 Additional break points found during the study

- **Source encoding.** With `-gnatW8`, GNAT reads a non-ASCII `String` literal as Latin-1 characters, so `"é"` is
  the single octet `E9`, which the predicate rejects. No Aclida `.gpr` sets it (`grep -rln gnatW8 libs --include=*.gpr`
  → 0). The rule is documented for users.
- **Name clash.** `Ada.Strings.UTF_Encoding.UTF_8_String` (no predicate) and `Aclida.UTF_8.UTF_8_String`: with both
  packages `use`d, neither name is directly visible (RM 8.4). Documentation uses qualified names.
- **Proof of the replacement decoder.** Today it is trusted (body `SPARK_Mode => Off`,
  `anystring/src/anystrings_utf_8_replace.adb:16-17`), and the OS wrapper calls it without its precondition
  `Source'Length <= Natural'Last / 3` (`anystrings_utf_8_replace.ads:89-92`; call at
  `standard_command_line.adb:25-27`). U1 proves it in `libs/common`. The OS read stays an `Off` boundary, and the
  wrapper must state why the precondition holds (argv length bound) or split the input.

## 3. SPARKlib `SPARK.Strings.Unicode.UTF_8` — findings and suggestions

Clone: `/tmp/sparklib-utf8-check/sparklib`, commit `82358bd0` (2026-11-27). Package: `src/full/spark-strings-unicode-utf_8.ads`
(542 lines) and `.adb` (1,140 lines) (`wc -l`). The brief gives the closure size as 18 files, 4,162 lines.

| Toolchain | Result | Evidence |
|---|---|---|
| GNAT 15.2 | does not compile: 115 lines match `error:`, all from ghost assertion levels: "`Static` is undefined", "expression of aspect GHOST must be static" (17), and level-tagged contracts `(Runtime => …, Static => …)` read as aggregates, "expected type Boolean" (38) / "found a composite type" (39) (`grep -o 'error: .*' build.log \| sort \| uniq -c`) | `/tmp/sparklib-utf8-check/build.log` (`grep -c 'error:'`); the log does not record the toolchain, the brief states 15.2 |
| GNAT 16.1.0 | 2 errors, "argument for pragma SPARK_MODE must be identifier" on `SPARKlib_Config.Body_Mode` | `/tmp/gnat16-check/sparkutf8-compile.log`; `.ads:512`, `.adb:8` |
| GNATprove 16.1.0 after the 2-line patch to `On` | 1059 checks; 926 proved by provers, 130 by flow; 3 unproved: 2 client predicate checks (`Demo.Run`) and the `To_Byte_Span` postcondition `Scalar_Sequences.Get (Result, I) = Scalar_Sequences.Get (Source, First + I - 1)` | `/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out` (summary table, `:37`, `:165`); patch = `diff` of `vendor/` vs the clone |
| Alire | sparklib 16.1.0 ships no `spark-strings*` unit except `spark-c-strings` | `ls ~/.local/share/alire/releases/sparklib_16.1.0_6d13c714/src` |
| Packaging | the repository has no `alire.toml`; project files are templates (`sparklib.gpr.templ`, `sparklib_common.gpr` with `SPARKLIB_BODY_MODE`) | `ls /tmp/sparklib-utf8-check/sparklib` |

What the package offers Aclida: `Validate` with a zero-based error offset (`.ads:493-509`), `Decode_One`/`Encode_One`,
`Code_Point_Length`, `Byte_Span`/`Slice`, cursors with constant-time `Next`, `Is_Prefix`/`Is_Suffix`/`Compare`, and
a ghost scalar model (`Model`, `Text`) with `Lemma_Append`. The ghost model is what "Gold over text content" needs (a
statement such as "wrap preserves the text"); lib-split decision D4 deferred it as option A.

Suggestions collected while reading (for the forum reply, `workflow/utf8-string-type/forum-draft.md`):

1. Make `Is_Valid_UTF_8` usable by client proofs: an expression function visible in the spec, or a characterizing
   postcondition. Cheap first steps: `Post => (if Is_ASCII (S) then Is_Valid_UTF_8'Result)`, and a prefix/rest lemma.
2. Add `Lemma_Concat` for two valid strings. Only the one-scalar `Lemma_Append` exists (`.ads:239-262`).
3. Add a replacing (lossy) decoder, or a maximal-ill-formed-subpart length function (Unicode § 3.9). `Validate`
   gives only the first error offset.
4. Add a total `Decode_One` variant. Today it requires `Valid_At` (`.ads:118-121`).
5. Accept a static Boolean in `SPARK_Mode`, or ship `On`/`Off` variants, so that released GNAT 16.1 builds it unpatched.
6. Publish it in an Alire sparklib release.

## 4. Options per break point, with trade-offs

### 4.1 Predicate function (2.3)

| Option | Client literal provable | SPARKlib operations usable | Cost |
|---|---|---|---|
| P1 SPARKlib `Is_Valid_UTF_8` | No (measured) | Directly | 0 |
| P2 own expression function + equivalence lemma (chosen) | Expected yes for short literals; long ones measured in U0 | Through the lemma | One package (~80 lines) + lemma proof |
| P3 own predicate, no SPARKlib at all | Same as P2 | No | Re-implement cursors and models |

### 4.2 Storage (2.2, 2.8)

| Option | Validity after storage | SPARK | Size / copies | Change cost |
|---|---|---|---|---|
| S1 borrow | n/a | n/a | none | Breaks 2.8: not viable |
| S2 private + invariant, `Unbounded_String` (chosen) | Invariant | Bodies SPARK On; run-time contracts trusted (as today) | Today's `standard` sizes | Rename-level, proofs carry over |
| S3 owned `access String` | Invariant or predicate on the designated object | Fully proved | Exact | Move-only records everywhere |
| S4 per-root byte arena + spans | Invariant on the arena | Fully proved possible | Smallest, definite values | Largest. Possible after 1.0.0 behind S2's private type |
| S5 VSS / UXStrings | — | Not legal in SPARK specs (KI-039) | vss ×2.6 per field (2026-11-27 study § 0) | Rejected |

### 4.3 Raw getter (2.1)

| Option | Lossless Unix paths | OS calls | Survey alignment |
|---|---|---|---|
| R1 none | No | — | Like cobra/commander (strings only) |
| R2 `Get_Raw_Value` → `String` (chosen) | Yes | Direct | clap `get_raw` (name); commander `rawArgs`, cliffy `getRawArgs` (word "raw") |
| R3 distinct type | Yes | One conversion each | clap `OsStr` (type) |

### 4.4 Windows (2.6)

W1 is recommended for 1.0.0, W2 after (see 2.6). **[human choice]**

### 4.5 Home of `Aclida.UTF_8` (ADR-0045 § 7)

`libs/common` (chosen, reversible) vs a new crate. Deciding factors: dependency direction (below every renderer),
no new manifest and CI before 1.0.0. Package names survive a later move.

### 4.6 The anystrings units worth keeping

| Unit | SPARK today | Used by Aclida | Option A: copy into `common` (recommended) | Option B: keep depending on anystrings |
|---|---|---|---|---|
| `anystrings_utf_8_replace` (Algorithm R) | spec On, body Off | argv/env ingress, decoding | proved in `common` (U1) | the whole crate, with its backend facade, stays in the closure |
| `anystrings_utf_8_validate` | spec On | checked constructors | copy | as above |
| `anystrings_utf_8_case`, `_simple_case`, `_ucd_case` (UCD 15.1 tables) | bodies `SPARK_Mode` | `Simple_To_Lower` in 14 files of `libs/cli/src` (`grep -rc Simple_To_Lower libs/cli/src`, non-zero files) | copy with the generator note | as above |

Option B keeps `String_Types`, whose backend is chosen per build. An application on VSS that also uses Aclida would
then select a backend for Aclida's dependency (Astra analysis, "Freeze anystrings standard"). anystrings is a sibling
library owned by the project's author: copying its units is a human decision (AGENTS.md, human-only list).
**[human choice]**

### 4.7 SPARKlib adoption (L1–L4)

ADR-0045 § 8. Recommended L3 (renamed vendored copy). **[human choice]**

### 4.8 Interop adapters

ADR-0045 § 6. Recommended: documented one-line conversions for 1.0.0, separate optional crates on demand. Astra
analysis concurs ("VSS and UXStrings users should get named conversions in optional child packages distributed in
separate Alire crates. The core must compile without those dependencies"). **[human choice]**

## 5. Measured API surface

Commands run from the worktree root (`grep -w` is a whole-word match; counts include comments):

| Measure | Command | Result |
|---|---|---|
| `String_Type` in `libs/cli/src` | `grep -rwo String_Type libs/cli/src \| wc -l` | 3,528 |
| per crate (common, style, reflow, layout, aclida_terminal, docgen) | same, per `libs/<crate>/src` | 61, 64, 60, 1, 40, 12; total with cli **3,766** |
| `To_String_Type` in `libs/cli/src` | `grep -rwo To_String_Type libs/cli/src \| wc -l` | 1,427 (all crates: 1,542) |
| literal wraps in CLI tests | `grep -ro 'To_String_Type ("' libs/cli/tests/src \| wc -l` | 3,336 |
| literal wraps in examples | `grep -ro 'To_String_Type ("' libs/cli/examples \| wc -l` | 848 |
| `String_Type` in CLI tests / examples | `grep -rwo String_Type libs/cli/tests/src` / `libs/cli/examples` | 1,069 / 119 |
| `Character_Type` in `libs/*/src` | `grep -rwo Character_Type libs/<crate>/src` | 465 (cli 454) |
| CLI specs | `find libs/cli/src -name '*.ads' \| wc -l` | 103 |
| public CLI specs (not `private package`) | first non-comment/`with`/`use`/`pragma` line not starting with `private` | 97 |
| public CLI specs naming `String_Type` in their visible part | `awk '/^private$/{exit}{sub(/--.*/,"");print}' $f \| grep -wo String_Type` per spec (no spec has an indented package-level `private`) | **69**, 1,154 occurrences |
| `.ads` files naming `String_Type`, all crates | `grep -rlw String_Type libs/<crate>/src --include=*.ads` | 87 (cli 74) |
| units that `with` `Conversion_Boundary` / real `To_Wide` sites | `grep -rlE 'with Aclida\.CLI\.Conversion_Boundary' libs/cli/src` | 9 units / 22 sites |

Top public specs by visible `String_Type` occurrences (code only): `types-constrained-strings` 96,
`-enumerations` 68, `-modular`/`-integers`/`-floats`/`-fixed_point` 60 each, `commands-root_command` 58,
`arguments` 56, `errors` 49, `command-options` 45, `types-constrained-booleans` 37,
`-enumerations-boolean_forms` 30, `command-serialization` 29, `context` 29, `command` 28, `prerequisites` 27.
The 69/74 figures match the Astra analysis ("69 non-private package specs … 74 mention it").

The two examples named by ksson and D2:

- `Set_Long_Description`: `libs/cli/src/aclida-cli-command.ads:472` (`Cmd : in out Command; Long_Description :
  String_Type`, body `.adb:158`) and `aclida-cli-commands-root_command.ads:199` (`Root : Root_Command_Access`, body
  `.adb:1553`).
- `Get_Value` from a handle: `aclida-cli-arguments.ads:1351` (`Argument_Instance : Argument_Access`, string layer)
  and `aclida-cli-types-constrained-strings.ads:839`. The typed generics return `T`. Other handle getters returning
  text: `arguments.ads:1116`, `:1168`, `:1175`, `:1179`, `:1186`, `:1358` (`Get_Values`, a vector), `:1397`, `:1406`,
  `:1430`; `types-constrained-strings.ads:858`, `:1200`.

Storage sites: the argument arena instantiates `SPARK.Containers.Formal.Unbounded_Vectors (…, Element_Type =>
String_Type)` (`aclida-cli-argument_arena.ads:598-599`); `Aclida.Containers.String_Vectors` instantiates
`SPARK.Containers.Formal.Vectors` on `String_Type` (`libs/common/src/aclida-containers-string_vectors.ads:27-28`);
`Aclida.Errors.String_Error.Message : String_Type` (`libs/common/src/aclida-errors.ads:40-41`).

Output path: `Aclida.Terminal.Put_To_Sink` converts with `String_Types.To_UTF_8 (Item)` and writes octets
(`libs/aclida_terminal/src/aclida-terminal.adb:165`, `:182`). With UTF-8 text that conversion disappears.

## 6. Framework survey

Paths are relative to `existing/frameworks/` (outside git; read from the main checkout).

| Framework | argv source | Invalid UTF-8 | Raw / OS accessor | Help width |
|---|---|---|---|---|
| clap | `env::args_os()` (`clap/clap_lex/src/lib.rs:153-154`; `clap_builder/src/builder/command.rs:665`) | `String` parser rejects: `ErrorKind::InvalidUtf8` (`value_parser.rs:932-937`, `error/kind.rs:256`, "Non-Windows platforms only" `:231-233`) | `get_raw` (`parser/matches/arg_matches.rs:313`, doc `:270-275`), `get_raw_occurrences` (`:367`), raw values kept for every argument (`matched_arg.rs:20-21`); `value_parser!(OsString)` / `PathBuf` (`value_parser.rs:953`, `:995`); history: `get_raw` added and `allow_invalid_utf8` replaced in 3.2.0 (`clap/CHANGELOG.md:1484`, `:1443`) | `display_width` with the optional `unicode` feature (`output/textwrap/core.rs:55`, `Cargo.toml:49`) |
| click | `sys.argv[1:]` (`click/src/click/core.py:1390`) | `str` with surrogate escapes (`click/docs/unicode-support.md:41-45`); `bytes` input decoded with "replace" (`types.py:211-225`) | `click.Path(path_type=bytes)` → `os.fsencode` (`types.py:955-965`); display via `format_filename` (`utils.py:407-445`) | `term_len` = code points (`_compat.py:568-569`) |
| cobra | `os.Args[1:]` (`cobra/command.go:1105-1106`) | Passed through, no validation found | none (Go `string` is bytes) | `rpad` (`cobra/cobra.go:174-177`) |
| picocli | `String... args` (`picocli/src/main/java/picocli/CommandLine.java:1551`) | decoded by the JVM | `originalStringValues()` (`:9280`), strings | CJK adjustment (`:18409`, default on `:7787`) |
| commander.js | `process.argv` (`commander.js/lib/command.js:1015-1017`) | decoded by Node | `rawArgs` (`:1019`), strings | UTF-16 units (`lib/help.js:536-538`) |
| cliffy | `Deno.args` (`cliffy/internal/runtime/get_args.ts:8-12`) | decoded by the runtime | `getRawArgs()` (`cliffy/command/command.ts:2745`), strings | `unicodeWidth` (`cliffy/table/unicode_width.ts:101-102`) |
| optparse-applicative | `getArgs` (`optparse-applicative/src/Options/Applicative/Extra.hs:29`) | decoded by GHC | `str :: IsString s` reader (`src/Options/Applicative/Builder.hs:134-135`) | prettyprinter |
| oclif | the clone is the generator; `@oclif/core` not vendored (`oclif/package.json:16`) | — | — | — |

Majority findings used by ADR-0045:

1. Every framework has one text type; none offers a build-time string choice (the D1 direction).
2. A lossless path exists only as a separate accessor or type (clap `get_raw` / `OsString`, click `Path(path_type=bytes)`).
   The word used is "raw" (clap, commander, cliffy), hence `Get_Raw_Value`.
3. Lossy replacement appears in clap and click for display only. Aclida's text getter replacing (D3 a) is a human
   decision that differs from clap's rejection; it is not reopened.
4. Only click mentions a Windows wide command line, through `ctypes` declarations with no caller
   (`click/src/click/_winconsole.py:47-51`). Nobody binds `GetCommandLineW` in the surveyed code.

## 7. Closure and gates after the change

- Dependency closure: anystrings (7 crates, 14 manifest lines), and through it uxstrings and vss_text, leave every
  Aclida crate (`libs/{aclida_terminal,cli,style,layout,reflow,common}/alire.toml` and the two KI-051 spikes). The
  sibling pins of `tools/ci/siblings.txt` for anystring (`:30`) and vss_text (`:36`) go. `engine/ada_tracer` keeps
  its own `vss_text` (`engine/ada_tracer/alire.toml:37`, unrelated to the library).
- Gates: CI job `backend-gates` (`.github/workflows/ci.yml:703-960`) disappears. Job `e2e` runs one backend
  (`ci.yml:1160-1163`). `run-all-backends.sh` and its five probes, the `all-backends` / `e2e-all` steps of
  `tools/remote_gate.sh` (`:78-79`, `:129`, `:152-153`), the BACKENDS check of `tools/pre_review.sh` (`:49-55`,
  `:448-457`) and `PROVE_BACKENDS` of `tools/prove_lib.sh` are removed or reduced. Full list:
  `workflow/utf8-string-type/requirements-changes.md` § 5.
- Test executions: the lot-3 gate ran 2,961 tests on each of five backends (14,805 runs, Astra analysis); after the
  change, one run.

## 8. Open questions for the human

Each question is self-contained. Context for all of them: Aclida is an Ada 2022/SPARK command-line framework heading
for 1.0.0. The lot `utf8-string-type` replaces the five build-time string backends of anystrings by one UTF-8 type,
`UTF_8_String` (a `String` subtype with a validity predicate). Already decided by the human (2026-12-01): one UTF-8
representation before 1.0.0, ksson's `UTF_8_String` model for parameters and getters, the text getter keeps U+FFFD
replacement plus a raw-bytes getter, toolchain GNAT 16.1.0.

### Q1. How should Aclida get SPARKlib's new UTF-8 package before AdaCore releases it?

- **Today.** `SPARK.Strings.Unicode.UTF_8` (validation with error offset, decoding, cursors, slicing and a ghost
  code-point model for functional proofs) exists only in SPARKlib's git master (`82358bd0`). It is in no Alire
  release, and the repository has no Alire manifest. With GNAT 16.1.0 it needs a 2-line patch (`SPARK_Mode
  (SPARKlib_Config.Body_Mode)` → `On`). The proof then gives 1059 checks, 1 timeout in the package.
- **Options.**
  - (a) **Renamed vendored copy** in Aclida's namespace (e.g. `Aclida.Vendored_SPARKlib.…`), patched, with the
    AdaCore header kept and a NOTICE entry. Builds everywhere and no unit-name clash with a future sparklib release.
    Cost: about 4 units copied, proved in `common`'s gate (the timeout handled by a per-unit level or a baseline
    entry). Reversible: deleted when sparklib ships it.
  - (b) Copy under the original names. Same cost; a client whose closure later contains a sparklib release with these
    units gets a duplicate-unit build failure.
  - (c) Alire path pin to a local checkout with a hand-written manifest. It replaces sparklib for the whole closure,
    every client must repeat the pin, and Aclida cannot be published in the Alire index.
  - (d) No SPARKlib UTF-8 for 1.0.0. Aclida's own package covers validation and replacement; it loses the ghost model
    that "Gold over text content" needs. Reversible.
- **Recommendation:** (a).
- **Without an answer:** the prototype (U0) uses (a) and defines `Aclida.UTF_8` so that switching to (d) only drops
  the lemma.

### Q2. Should the proved Unicode helpers of anystrings be copied into Aclida, or stay a dependency?

- **Today.** Aclida uses four backend-independent units of the sibling crate anystrings: the U+FFFD replacement
  decoder (body not proved, `SPARK_Mode => Off`), the UTF-8 validator, and the proved case mapping with its Unicode
  15.1 tables (`Simple_To_Lower` in 14 CLI source files, e.g. case-insensitive option matching: `--Straße` vs
  `--strasse`).
- **Options.**
  - (a) **Copy them into `libs/common`** (prove the decoder there). anystrings, uxstrings and vss_text then leave
    Aclida's closure entirely.
  - (b) Keep depending on anystrings. Its global backend facade stays in the closure, so a VSS application using
    Aclida must still select a backend for it. The sibling crate also keeps a reason to be pinned. Reversible either way.
- **Recommendation:** (a). anystrings is a sibling library you own, so the copy and its attribution are your call.
- **Without an answer:** U1 is planned with (a). It cannot start without your OK, because touching a sibling library's
  status is a human decision.

### Q3. On Windows, what should the raw-bytes getter return for an unpaired surrogate?

- **Today.** The GNAT run-time converts the UTF-16 command line to UTF-8 before Aclida runs. An unpaired surrogate
  (e.g. a file name containing `D800` alone, possible on NTFS) becomes U+FFFD (`EF BF BD`). Aclida never sees the
  original. Not yet tested on a Windows host.
- **Options.**
  - (a) **Accept it for 1.0.0.** The raw getter returns the run-time's UTF-8, lossless for every well-formed command
    line, and the asymmetry is documented (clap documents its invalid-UTF-8 handling as non-Windows only).
  - (b) Before 1.0.0, add a Windows-only ingress that reads `GetCommandLineW` and returns WTF-8 octets, as Rust does.
    That means one more `SPARK_Mode Off` unit and a Windows CI runner. Possible after 1.0.0 without an API change,
    since the raw result promises no encoding.
- **Recommendation:** (a), plus a Windows smoke test before 1.0.0.
- **Without an answer:** (a).

### Q4. What interop with VSS, UXStrings and anystrings ships with 1.0.0?

- **Today.** Users on VSS or UXStrings build Aclida on their backend and need no conversion. After the change they
  convert at the boundary, e.g. `VSS.Strings.Conversions.To_UTF_8_String (V)` into Aclida and `To_Virtual_String (S)`
  out of it.
- **Options.**
  - (a) **A how-to page** with the one-line conversions for each library. Adapter crates (validation result, typed
    readers) come later, on demand, as separate optional Alire crates so the core never depends on VSS or UXStrings.
  - (b) Ship the adapter crates with 1.0.0. That adds 2-3 crates to build, test and publish before the release.
- **Recommendation:** (a).
- **Without an answer:** (a). The guide page is part of migration lot U7.
