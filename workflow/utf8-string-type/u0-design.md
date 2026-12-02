# utf8-string-type U0 — design note: what T1 built, and the coder packets T2–T5

Lot: `utf8-string-type`, sub-lot U0 (phase 2 prototype of ADR-0045). Branch `feat/utf8-u0-prototype`, base
`ed260ed0`. Measurements: [`u0-measurements.md`](u0-measurements.md). Plan row: `migration-plan.md` § 2, U0.

## 1. What T1 built (libs/common only)

| Unit | File | Role | Proof (GNATprove 16.1.0, project switches) |
|---|---|---|---|
| `Aclida.UTF_8` | `libs/common/src/aclida-utf_8.ad[sb]` | `Octet_At`, `Sequence_Width_At` (Table 3-7, nine rows), `Is_Covered`, `Is_Well_Formed`, `subtype UTF_8_String is String with Dynamic_Predicate => Is_Well_Formed (UTF_8_String)`, ghost `Lemma_Concatenation`, ghost `Lemma_Equal_Content`; private ghost helpers `Lemma_Same_Width`, `Lemma_Covered_Inside`, `Lemma_Covered_Transfer`, `Lemma_Next_Sequence` | see `u0-measurements.md` § 2 |
| `Aclida.UTF_8_Storage` (private child of `Aclida`) | `libs/common/src/aclida-utf_8_storage.ad[sb]` | `Stored_String` private, full view `Unbounded_String`, `Type_Invariant => Is_Well_Formed (To_String (Bytes))`, DIC `Length = 0`; `Length`, `Value` (`'First = 1`), `To_Stored`, `Append` | idem |
| `Aclida.UTF_8.SPARKlib_Bridge` (private child) | `libs/common/src/aclida-utf_8-sparklib_bridge.ad[sb]` | `Lemma_Equivalent_To_SPARKlib (S) with Ghost => Static, Post => Is_Well_Formed (S) = Is_Valid_UTF_8 (S)`, proved in **both directions from SPARKlib's public contracts only** (cursor walk `First`/`Has_Element`/`Next`; `Validate` for the converse) — no extra exposure of `Is_Valid_UTF_8` was needed | idem |
| `Aclida.UTF_8.Vendored_SPARKlib[.Unicode[.Models,.UTF_8]]` | `libs/common/src/aclida-utf_8-vendored_sparklib*.ad[sb]` + `.patch` + `.README.md` | SPARKlib master `82358bd0`, renamed, private, minimal (4 units); patch = rename + `Body_Mode` → `On` + 2 listed extras | idem |

Tests: `libs/common/tests/src/aclida_utf_8_tests.ad[sb]` (12 routines since the probe removal, predicate and every invalid-octet class of
`requirements-changes.md` § 4.5), `aclida-utf_8_storage_tests.ad[sb]` (3 routines; a child of `Aclida` because the
storage package is private).

Probe (moved by T5): `libs/common/src/aclida-utf_8-literal_probe.ad[sb]`, a public child of `Aclida.UTF_8` (the test suite calls it; not API), proved by
`gmake prove-unit` (the only client-side place `prove-unit` reaches: it proves the `Source_Dirs` of a crate). It was the
standalone crate `workflow/utf8-string-type/u0-literal-probe/`, removed by T5. Its `--@covers none:` tag stays until
`llr_39_nfr.<n1>` has an id (requirements-changes.md). Its `Aclida.UTF_8.Literal_Probe` is proved with the `-gnatWb`
per-file switch (aclida_common.gpr, aclida_style.gpr): the crate's `Charset utf-8` (`-gnatW8`) rejects a `String` literal
above Latin-1, so the UTF-8 octets are written as literal bytes, as in the measured probe.

**Removed after measurement (human decision 2026-12-02).** The probe units, their `-gnatWb` switches (aclida_common.gpr,
aclida_style.gpr) and `Test_Literal_Probe` are deleted (branch `fix/utf8-storage-style`): proved again through the
`libs/style` closure, its predicate check reached the step limit. The measurements stay in `u0-measurements.md` § 4;
`llr_39_nfr.<n1>` needs a new proof target when it gets its id.

### 1.0 T2b: U+FFFD substitution (`Aclida.UTF_8.Substitution`)

Added for the T2 write seams (answer A-T2-5: ill-formed values are replaced, not rejected, per D3 (a)).

| Item | Content |
|---|---|
| Unit | `libs/common/src/aclida-utf_8-substitution.ad[sb]`, public child of `Aclida.UTF_8`, not `Pure` (its body uses `Aclida.UTF_8_Storage`; `Aclida.UTF_8` stays `Pure`) |
| Function | `function To_Well_Formed (S : String) return UTF_8_String with Pre => S'Length <= MAX_INPUT_LENGTH, Post => To_Well_Formed'Result'First = 1 and then To_Well_Formed'Result'Length <= 3 * S'Length and then (if Is_Well_Formed (S) then To_Well_Formed'Result = S)`; `MAX_INPUT_LENGTH : constant Natural := Natural'Last / 3` |
| Also public | `Maximal_Subpart_Length (S, Offset) return Positive` (`Pre => Offset < S'Length and then Sequence_Width_At (S, Offset) = 0`, `Post => Result <= 3 and then Result <= S'Length - Offset`), `REPLACEMENT_CHARACTER` (`EF BF BD`) |
| Proved | that the result is well formed (subtype of the result), its bounds and length, and identity on well-formed input. **Not proved, tested:** that each replaced run is a *maximal* subpart (Unicode § 3.9); `aclida_utf_8_substitution_tests` checks exact octets, including Table 3-8 |
| Seams | Each caller proves `S'Length <= MAX_INPUT_LENGTH` (715,827,882 octets). Linux limits one argv or environment string to `MAX_ARG_STRLEN` = 131,072 octets, but `Run (Root, Argv)` and `Unbounded_String` values carry no such bound for the prover: a seam whose length is not bounded by its own precondition tests `Value'Length <= MAX_INPUT_LENGTH` once and reports a validation failure above it (a length limit, not an encoding rejection) |
| Proof helper | `Lemma_Single_Sequence` in the private part of `Aclida.UTF_8` |

### 1.1 Deviations from ADR-0045 § 2–§ 3 (to fold into the ADR at U0 closure)

1. `Lemma_Concatenation` precondition is `(if Left'Length > 0 then Right'Length <= Positive'Last - Left'Last)`, not
   `Left'Length <= Natural'Last - Right'Length`. The ADR's form does not imply the range check of `Left & Right` when
   `Left'First > 1` (RM 4.5.3: the result starts at `Left'First`); GNATprove reported it ("range check might fail,
   cannot prove upper bound for Left & Right"). Both forms are equal for `Left'First = 1`, which every text result of
   `Aclida.UTF_8` and `Aclida.UTF_8_Storage` has (and which ADR-0045 requires of every migrated getter).
2. New public ghost lemma `Lemma_Equal_Content (Left, Right : String)`: `Pre => Left = Right`, `Post =>
   Is_Well_Formed (Left) = Is_Well_Formed (Right)`. Needed because Ada `=` on `String` ignores bounds and the prover
   does not carry the quantified predicate across it unaided (the storage invariant after `To_Unbounded_String` /
   `Append` failed without it). Clients need it for the same reason.
3. `Sequence_Width_At` keeps SPARKlib's second postcondition conjunct (`if Result > 0 then Result <= S'Length -
   Offset`), as in SPARKlib.
4. `Lemma_Equivalent_To_SPARKlib` is `Ghost => Static` (not plain `Ghost`): its proof names SPARKlib's
   `Is_Valid_Cursor`, a `Static` ghost function, in loop invariants.
5. **GNAT 16.1.0 crash (compiler bug), worked around.** An unconstrained ghost constant (`Before : constant String :=
   To_String (Target.Bytes) with Ghost`) in the body of `Aclida.UTF_8_Storage.Append` makes GNAT 16.1.0 stop with
   "GNAT BUG DETECTED … in gnat_to_gnu_entity, at ada/gcc-interface/decl.cc:489" when the unit is compiled with `-O2`
   and without `-gnata` (ghost code ignored), which is how the `libs/cli` build compiled it. Reproduced with `gcc -c
   -gnat2022 -O2` and `-O3`; not with `-gnata` or without `-O`. A constrained ghost constant fails SPARK legality
   (E0007) or proof; a ghost copy of the record compiles but proof gets fragile. Adopted: `Append` calls a local
   `Append_Bytes` whose postcondition names the old value through `'Old` and a ghost function stating the lemma. Rule
   for T2+: **no unconstrained ghost object in a non-ghost body**; use `'Old` in a local postcondition or a ghost
   procedure. A reduced reproducer for a GCC bug report is a candidate follow-up (not done).
6. **`To_Byte_Span` decision (ADR-0045 § 8, "U0 decides how").** Per-file proof switches for the vendored UTF-8 unit
   (`--steps=100000 --prover=cvc5,z3,altergo`, `libs/common/aclida_common.gpr`), plus two vendored extras beyond
   rename + `Body_Mode`: the proof hint `Lemma_Shifted_Same_Bytes` and a `--!format off` marker (README of the copy,
   changes 4–5). Evidence: `u0-measurements.md` § 3.
7. `Aclida.UTF_8` is `Pure` (as in the ADR). Consequence for T2+: a body of `Aclida.UTF_8` cannot `with` the bridge
   or the vendored units (not pure). Aclida's own operations that call SPARKlib (code-point length, decoding) go in a
   non-pure child (for example `Aclida.UTF_8.Text`, U2) or `Pure` is dropped; decide in U2.

### 1.2 Intended `--@covers` mapping (ids pending on branch `docs/utf8-ur-requirements`)

The tests carry `--@covers none: U0 prototype; the UTF-8 LLR ids are pending …` until the U-R ids exist. Mapping to
apply then (requirement texts of `requirements-changes.md` § 4.5):

| Test routine | Intended LLR |
|---|---|
| `Aclida_UTF_8_Tests.Test_Well_Formed_Widths`, `Test_Table_3_7_Bounds`, `Test_Overlong_Forms`, `Test_Surrogates`, `Test_Above_Last_Code_Point`, `Test_Truncated_Sequences`, `Test_Lone_Continuation`, `Test_Bad_Continuation`, `Test_Never_Occurring_Octets`, `Test_Bounds_Independence`, `Test_Concatenation` | `llr_39_nfr.<n1>` (predicate is an expression function equal to SPARKlib's; its verification is proof, these tests are the run-time evidence of the octet classes) |
| `Aclida.UTF_8_Storage_Tests.Test_Default_Is_Empty`, `Test_Round_Trip`, `Test_Append` | `llr_39_nfr.<n2>` (stored text invariant, `Result'First = 1`) |
| (T3) raw-value tests | `llr_8_parse.<n2>` |
| (T4) ingress tests `C3 28`, `E0 80 80`, `F4 90 80 80`, `ED A0 80`, `E2 82` → U+FFFD counts | `llr_8_parse.<n1>` |

**Applied 2026-12-02 (rebase on main 3feea5fd; the U-R ids landed as backlog ids).** The LLRs live in
`requirements/backlog/llr/` (README § Backlog), outside `trace_chain.yaml`: `llr_8_parse_backlog.1` = `<n1>`,
`.2` = `<n2>`; `llr_39_nfr_backlog.11` = `<n1>`, `.12` = `<n2>`, `.13` = `<n3>`. The trace gate rejects a backlog id in
`--@covers` (`E-TRACE-DANGLING`, checked on `Test_C3_28`), so the 42 pending tags read
`--@covers none: backlog <id> (<reason>)`, the § 1.2 mapping kept in the reason. Replacing them by traced ids needs the
statements moved to the traced containers: a requirements edit, open as Q-U0-1 in `questions.md`.

## 2. Remaining U0 tasks (coder packets)

**Orchestrator decisions (2026-12-01, after review r1 of T1):**

* **D-T2: T2 stores the values in the stored form `Aclida.UTF_8_Storage`.** The long description and the string
  argument values touched by T2 are kept as `Stored_String`, so the prototype exercises the type invariant end to end
  (store → `Value` → getter result `UTF_8_String` by proof). The T2 table below applies this decision.
* **D-T4: T4 keeps calling the current anystrings decoder at argv ingress in `Run`.** The proved replacement decoder
  (Algorithm R in `libs/common`) stays in U2, as the migration plan orders. Consequence: the ingress text is not
  proved well formed by SPARK in U0; the value enters the stored form through a run-time check of the predicate
  (`Aclida.UTF_8.Is_Well_Formed`); the T4 packet defines the failure path, with no masking default.

Common rules for every packet: SPARK way (Pre/subtypes, no guards, no clamps, no `Assume`); `-gnatwe` zero messages
in both alr profiles; `flock /tmp/aclida-heavy.lock` on every build/prove/test; `gmake prove-unit` on each changed
unit and `gmake prove-diff CRATE=cli` NEW = 0; standard backend only (U1 drops the matrix; principle 2). The CLI
still uses `String_Type` = `Unbounded_String` on `standard`, so each seam converts with
`Ada.Strings.Unbounded.To_String` / `To_Unbounded_String` (principle 2) until U5.

**Test-support identity (principle 5).** T2 is the first packet whose public signatures take `UTF_8_String`. The
3,336 test literal wraps `To_String_Type ("…")` then need an overload `function To_String_Type (Item : String) return
String is (Item)` in the test support package of `libs/cli/tests` (not in `libs/cli/src`), so a wrap passed to a
`UTF_8_String` parameter compiles and the predicate is checked on the literal. Add it in T2, only if the build needs it.


**Orchestrator answers to T2 questions (A-T2-2, A-T2-3, 2026-12-01).** A-T2-2: default values take the SPARK way: default-value creators of constrained-strings get `Pre => Aclida.UTF_8.Is_Well_Formed (To_String (Default))`; the facade `Append` keeps its Pre; no run-time failure path, no silent fallback; `Make_Topic` already uses this form (accepted). A-T2-3: the `aclida-cli-context.adb:562` SPARK_Mode error is diagnosed on HEAD before any fix.

### T2 — `Set_Long_Description` ×2 and `Get_Value` ×2 end to end (Haiku coder)

| Entry point | Today | Change |
|---|---|---|
| `libs/cli/src/aclida-cli-command.ads:472-473` | `procedure Set_Long_Description (Cmd : in out Command; Long_Description : String_Type) with Post => Has_Long_Description (Cmd) or else Is_Empty (Long_Description)` | parameter `Aclida.UTF_8.UTF_8_String`; post with `Long_Description'Length = 0` |
| `libs/cli/src/aclida-cli-command.adb:158-160` | `Cmd.Long_Description := Long_Description` | D-T2: the component (`.ads:755`) becomes `Aclida.UTF_8_Storage.Stored_String` (`private with` in the spec), set with `To_Stored (Long_Description)`; `Get_Long_Description` (`.ads:280`, `:824`) reads it through `Value` and converts to `String_Type` for its current callers |
| `libs/cli/src/aclida-cli-commands-root_command.ads:199` / `.adb:1553-1558` | root forwarder, `String_Type` | `UTF_8_String`, forwards to `Cmd.Set_Long_Description` |
| `libs/cli/src/aclida-cli-arguments.ads:1351` / `.adb:700-712` | `function Get_Value (Argument_Instance : Argument_Access) return String_Type` | `return Aclida.UTF_8.UTF_8_String with Post => Get_Value'Result'First = 1`; D-T2 (A-T2-1, option b): the values vector (`Stored_Vectors` of `Stored_String`, `Arg.Values`; shared `String_Type_Vectors` untouched until U5) holds `Stored_String`, and the getter returns `Value (…)`, a `UTF_8_String` by proof of the invariant. Values enter the vector through `To_Stored`, whose `UTF_8_String` parameter needs the predicate at the producer: ingress (T4, D-T4), defaults and providers (checked with `Is_Well_Formed` at the seam until they are migrated) |
| `libs/cli/src/aclida-cli-types-constrained-strings.ads:839-840` / `.adb:1110-1153` | `Get_Value (Arg) return String_Type with Pre => Has_Value (Arg)` | `return UTF_8_String`, `Post => 'First = 1`; D-T2 (A-T2-1): `Typed_Values` / `Default_Values` hold `Stored_String` (`Stored_Vectors`) |
| `libs/cli/src/aclida-cli-types-constrained-strings.ads:858-859` / `.adb:1181` | `Get_Value_At` | idem |
| Callers | `grep -rn 'Set_Long_Description\|Get_Value (' libs/cli/src libs/cli/examples libs/cli/tests/src` | add `To_String` at `String_Type` call sites; examples keep literals |

Inputs: ADR-0045 § 2, § 4 (text getter); `Aclida.UTF_8_Storage` (T1). Oracle: build both profiles, `gmake test`
(standard), `prove-unit` on the 6 changed units, `prove-diff CRATE=cli` NEW = 0.

### T3 — `Get_Raw_Value` ×2 and raw octets in the arena (Haiku coder; Opus if the arena proof resists)

| Entry point | Change |
|---|---|
| `libs/cli/src/aclida-cli-types-constrained-strings.ads` after `:858` | `function Get_Raw_Value (Arg : Argument_Access) return String with Pre => Has_Value (Arg), Post => Get_Raw_Value'Result'First = 1;` and `Get_Raw_Value_At (Arg; Index)` mirroring `Get_Value_At` (ADR-0045 § 4 D3 b) |
| `libs/cli/src/aclida-cli-argument_arena.ads:598-599` (`Text_Vectors` of `String_Type`), `:603-609` (`Value_Record`), `:526` (`Append_Text`), `:703-705` (`Text_At`) | `Value_Record` gains the raw octets per value, stored only when ingress replaced something (ADR § 4: "the arena keeps a separate raw copy only when ingress replaced something"); `Append_Text` takes text + raw; `Raw_At` returns `String` with `'First = 1`. Note: the arena is a K2 unit not yet called by the root (`--@covers none: K2 unit not used by the root yet`), so T3's raw path is unit-tested on the arena and wired by T4 through the argument records |
| Tests | `caf\xE9.txt` → text `63 61 66 EF BF BD 2E 74 78 74`, raw `63 61 66 E9 2E 74 78 74` (`llr_8_parse.<n2>`); a valid value: raw = text |

**T3 storage design (A-T3-1, 2026-12-02).** A parallel SPARK formal vector of plain `String` (predefined "=",
`Index_Type => Positive`) beside the texts, one entry per text: the native octets when the ingress replaced
something, else empty ("no raw copy"). Arena: `Value_Record.Raws` (`Raw_Vectors`), `Value_Fits` gains
`Length (Raws) = Length (Texts)`. Stored vectors: `Aclida.CLI.Stored_String_Vectors.Vector` becomes a private record
`{Texts : Stored.Vector; Raws : Raw_Strings.Vector}` with `Type_Invariant => Length (Raws) = Length (Texts)`; every
append goes through `Append_Ingress` (`Append_Text (X)` = `Append_Ingress (X, X)`). `Raw_At` is an expression
function: the entry when non-empty, else the text, rebased to `'First = 1`. The empty sentinel is exact under the
precondition "an empty native value has an empty text" (the replacement of nothing is nothing), so
`Raw_At (last) = Native` is a proved postcondition. Why: the coder's record wrapper and private `Raw_Octets` element
types have a user-defined "=" the formal containers cannot prove reflexive (14 + 6 unproved); `String` has the
predefined "=". Tried first and dropped: a sparse `Unbounded_Ordered_Maps` (position to octets) — exact without a
sentinel, but its axioms pushed unrelated arena VCs (`Grow`, `Is_Valid`) past the step limit; `Index_Type =>
Value_Position` on the String vector also left the instance's aggregate checks unproved, `Positive` proves. Option (b)
(octet to code-point encoding) needs encode/decode loops to prove for the same result. The coder's
`Aclida.CLI.Raw_Octets` and `Aclida.CLI.Stored_Values` units are dropped. Also closed in the same unit (T2 debt, 6
unproved in T2's own gate3 log, unseen by prove-diff because it reads the last capture only): the `Stored` instance
uses a local expression-function equality `Same_Text` (reflexive by construction), the appends carry
`Length < MAXIMUM_LENGTH`, and `Decode_Stored` uses the total `Anystrings_UTF_8_Replace.Decode_Replacing` +
`From_Wide_Wide_String` (it replaces nothing on the well-formed stored text) instead of `From_UTF_8` plus an
unprovable `pragma Assert (Is_Ok ...)`.

### T4 — argv ingress in `Run` (Sonnet coder; decoder unchanged, D-T4)

| Entry point | Change |
|---|---|
| `libs/cli/src/aclida-cli-commands-root_command.adb:9210-9226` (`Run`, `OS_Args.Argument (I)` at `:9222`; `OS_Args renames String_Types.Command_Line` at `:108`) | read `Ada.Command_Line.Argument (I)` (raw octets), keep them as the raw value, and pass `Replace_Ill_Formed (Raw)` (Algorithm R, one U+FFFD per maximal ill-formed subpart) as the text |
| `libs/cli/src/aclida-cli-commands-root_command.adb:9238-9245` (`Run (Root, Argv)`) | an injected vector takes the same path (`llr_8_parse.<n1>`: "An injected `Run (Root, Argv)` vector takes the same path") |
| Decoder (D-T4) | keep calling the current anystrings decoder (`anystrings_utf_8_replace`, reached today through `String_Types.Command_Line`, `anystring/src/strings/standard/standard_command_line.adb:25-27`, `SPARK_Mode => Off`) to build the text; the raw value is `Ada.Command_Line.Argument (I)`. The text enters the stored form through `Aclida.UTF_8.Is_Well_Formed` (run-time check of the predicate, no masking default). The proved decoder in `libs/common` is lot U2 |
| Tests | `C3 28`, `E0 80 80`, `F4 90 80 80`, `ED A0 80`, truncated `E2 82` → expected U+FFFD counts (Unicode Table 3-8) |

### T5 — tests, e2e, client example (Haiku coder)

| Item | Where |
|---|---|
| Move the literal probe into a proved crate (a SPARK client example under `libs/cli/examples/` or a unit of `libs/common` that `gmake prove-unit` reaches) and cite `llr_39_nfr.<n1>` | from `workflow/utf8-string-type/u0-literal-probe/src/literal_probe.ad[sb]` |
| e2e: a Latin-1 file name on argv reaches the handler byte-exact through `Get_Raw_Value` (`llr_8_parse.<n2>`) | `libs/cli/examples/raw_argv_demo/tests/raw_argv_demo.md` (example-local bbt scenario, run in `libs/cli/examples/raw_argv_demo`; discovered by `tools/run_e2e.sh` through `libs/<lib>/examples/<example>/tests/*.md`), standard backend |
| Replace the `--@covers none:` tags of T1 by the mapping of § 1.2 | `libs/common/tests/src/aclida_utf_8_tests.adb`, `aclida-utf_8_storage_tests.adb` |
| Closing gate of U0 | `gmake build`, `gmake test`, `gmake e2e`, `gmake prove-diff CRATE=common` and `CRATE=cli`, `gmake trace-check` |

**Rule for U3 and U5 (A-T2-4).** No visible `SPARK_Mode => Off` primitive of a type that has a `Stored_String` part, and no `Post` on an Off subprogram in an On body. Put the Off subprogram in a nested non-primitive package `with SPARK_Mode => Off` and re-export it by renaming. Cause: GNAT 16.1.0 expansion defect under `-gnata`, reproducer `workflow/utf8-string-type/gnat16-spark-mode-repro/` (4 files).

**Deviation recorded in T2 (2026-12-02).** The seams convert `String_Type` to UTF-8 octets with `String_Types.To_UTF_8` (declared on every backend), not `Ada.Strings.Unbounded.To_String`. The Unbounded form was only valid on the standard backend and failed the uxstring and wide_wide_string gate step (BACKENDS).

**T2 answers (A-T2-5, A-T2-6, 2026-12-02).** Ill-formed text is never rejected: the seams `Add_Value_From_String` (aclida-cli-arguments.adb:330) and the constrained-string write seams (aclida-cli-types-constrained-strings.adb:1425, :1504, :2632) call `Aclida.UTF_8.To_Well_Formed` (replacement, one U+FFFD per maximal ill-formed subpart; exact octets kept for T3). The Pre contracts stay on Make_Topic, the default creators and the facade Append. MASKING: the 4 `SPARK_Mode => Off` locations are the relocated Report/Report_Error (A-T2-4), waived for these 4 only.
