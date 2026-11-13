# T3-6c design study: validator carriers in the constrained generics (KI-039)

Status: measured (2026-11-13). Branch `track3/t3-6c-study`, base `32ccfdeb`.
The spike code in the worktree is scratch and is not part of this commit.
Recommendation: Design A, with one gate before implementation (§ 5.4: the numeric generics).

## 1. Problem

The 14 legality-error lines of `tools/prove.sh cli` (KI-039, `tools/proof_baseline/cli.txt` on main) come
from one cause: the validator storage of the constrained generics. They are 7 in
`aclida-cli-commands-root_command.adb` (instance `String_Args`) and 7 in
`aclida-cli-completion-shells-arguments.ads` (instance `Shell_Enums`). The messages are:

- `"Element" is not allowed in SPARK (due to equality on access types)`
- `delayed type aspect on "Vector" is required to be in SPARK`
- `parameter of Model function must allow for of iteration in SPARK`
- `instantiation error at ...` (x2 per instance: the `Element` formal, and the `Aggr_And_Iter_Model` function)

The cause is the element type of the formal vector. `Validator_Vectors` is
`SPARK.Containers.Formal.Unbounded_Vectors (Element_Type => Validator_Function)`, and `Validator_Function`
is an access-to-function. The formal container needs equality on its element, and equality on an access
type is not in SPARK. The validators are then called through the access, in `Apply_Validators_*`.

Where the same storage appears:

| Generic | Spec refs | Body refs | Instantiated in the library | Legality today |
|---|---|---|---|---|
| `Constrained.Strings` (no formal) | 12 | 16 | yes (`String_Args`, root_command) | illegal (14 lines) |
| `Constrained.Enumerations` (formal `T`) | 12 | 22 | yes (`Shell_Enums`; `Bool_Enums` via booleans.ads) | illegal (in the 14 lines) |
| `Constrained.Integers` | 12 | 22 | no | illegal when instantiated (measured, § 5.4) |
| `Constrained.Floats` | 12 | 22 | no | illegal when instantiated (measured, § 5.4) |
| `Constrained.Fixed_Point` | 12 | 22 | no | illegal when instantiated (measured, § 5.4) |
| `Constrained.Modular` | 12 | 22 | no | illegal when instantiated (measured, § 5.4) |

The four numeric generics are not instantiated in the library, so GNATprove never analyses them (the
warning is `generic compilation unit is not analyzed`). The baseline therefore has no finding for them.
The first instance exposes them. The fix must cover all six generics, and any "KI-039 closed" claim is
true only for the instantiated families until § 5.4 passes.

Two facts constrain both designs:

1. **`Validate` becomes a procedure, in both designs.** Validators are user code, so the call carries
   `Global => (In_Out => User_Code.World)`. A SPARK function cannot have an In_Out global.
2. **A validator's exception is not a validation failure** (ADR-0042 § 3; `Validation_Result` carries only
   a failure message). The outcome is a second value: `Callback_Outcome.Outcome`
   (`aclida-cli-callback_outcome.ads`), the same channel the providers use (layer 7).

## 2. The exception policy (human decision, aligned in both designs)

Decision asked: a validator that raises is caught in the Off dispatch and reported as a `callback-error`
diagnostic with exit code 3, naming the exception and its message, as hooks and handlers are (ADR-0042 § 3,
layers 2, 4 and 5; `llr_3_hooks.18` says "callback-error internal error with exit code 3, instead of propagating").
It replaces `llr_9_val.33` ("propagate, as a defect").

Three existing texts disagree on the reporting. The human decision must settle them in the same commit:

- `llr_3_hooks.18` and `llr_1_cmd.22/24`: `callback-error` internal error, exit code 3, no propagation.
- `llr_7_exit_codes.17` (the list of exceptions that reach `Run_Core`): names `callback-error` for hooks and
  handlers, but says the framework "prints the internal-error diagnostic ... and then re-raises". That is
  stale against the three LLRs above. It must be amended and must add validators.
- ADR-0042 § 3: "maps `Callback_Raised` to an internal-error diagnostic and exit code 3". The code emits
  `Callback_Error_Diagnostic` = `Diag.Error ("callback-error", ...)` (`aclida-cli-commands-root_command.adb:237`).
  The ADR wording should name `callback-error`.

The spike appends that diagnostic at the four call sites (`Diag.Append`). It does not route the raise through
the first-failure machinery of ADR-0042 layer 7 (first failure wins; a run that would exit 0 exits 3). The exit
code of a raising validator in the spike is therefore not measured, and is not claimed to be 3. Lot 5 owns it.

## 3. The two designs

### 3.1 Design A: opaque list per generic (spike implemented, measured)

Shape, per generic (`Strings` and `Enumerations` in the spike; the numeric four got the signature change only):

- **Visible part (SPARK On):** `Validator_Function`, `Type_Validator_Access`, `Add_Validator`,
  `Set_Type_Validator` are unchanged. `Validate` is a procedure with `Result` and `Outcome` out parameters
  and `Global => (In_Out => User_Code.World)`.
- **Private part (SPARK On):** a nested `Validator_Store` package with `SPARK_Mode => Off` holds the only
  instance of the formal vector of access values. `type Validator_List is new Validator_Store.Vectors.Vector;`
  is the opaque list the record components hold. `Count_Of_Validators`, `Empty_Validators`,
  `Append_Validator` and `Apply_Validators_*` are declared here, with `SPARK_Mode => Off` bodies.
- **Body:** `Apply_Validators_*` is the only code that calls a validator. It catches `when Error : others`
  and returns `Callback_Outcome.Raised_Outcome`. `Validate` (SPARK On) calls it and returns early when
  `not Is_Ok (Outcome)` or when the result is a failure.
- **Arguments and Flags:** `Argument.Validate` and `Flag.Validate` are `Global => null`; they call no
  validator (base validation is a no-op; flags are always valid). Verified in `aclida-cli-arguments.adb`.

Legality question, answered by the compiler (§ 5.3): **the derived full view is legal.**
`type Validator_List is new Validator_Store.Vectors.Vector` in the On private part, where the parent is
a private type of a nested `SPARK_Mode => Off` package, is accepted by GNAT (the full spike builds) and by
GNATprove (0 errors in the full run; 0 findings for the two instantiated bodies). What this does not claim:
the operations of the Off store are trusted, not analysed.

### 3.2 Design B: per-validator handle (ADR-0042 pattern, not measured)

- `Validator_Handle` is a `private` type in a generic package (it depends on `T` for the enumerations). Its
  full view is an access value in the `SPARK_Mode => Off` private part, as `Predicate_Handle` and
  `Value_Providers.Handle` do (layers 1 and 6).
- The handles are stored in a SPARK formal vector (`Element_Type => Validator_Handle`). The element is
  private with predefined equality, which is legal. Equality of handles is documented as an Off boundary.
- A `Callbacks` child with the Off dispatch body `Evaluate` (`Global => (In_Out => User_Code.World)`),
  which catches and returns `Callback_Outcome`.
- `Add_Validator` converts `Validator_Function` to a handle inside its body, so the public API is unchanged.

Open legality questions (not measured; B is not implemented):

- A `Callbacks` child that names `T` must itself be generic (RM 10.1.1). That makes B a generic child per
  generic, one more instantiation layer for the enumerations.
- Each instance of a generic gets its own handle type. That is correct, but it doubles the unit count.

### 3.3 Side by side

| Aspect | A: opaque list (spike) | B: per-validator handle |
|---|---|---|
| Legality of the storage | **measured legal** for Strings and Enumerations (GNAT and GNATprove); numerics: not yet (§ 5.4) | not measured |
| New units per generic | 1 nested Off package (`Validator_Store`) | 1 handle package + 1 `Callbacks` child (generic if it names `T`) + bodies |
| Precedent in repo | predicate handle's Off private part | `Predicate_Handle`, `Value_Providers.Handle`, `Callbacks` dispatch (layers 1, 6) |
| Equality | none needed | handle equality, documented as a boundary |
| `Add_Validator` | unchanged | unchanged (converted inside) |
| `Validate` | procedure, Outcome out | procedure, Outcome out |
| Exception reporting | `Apply_Validators_*` returns `Raised`; `Validate` returns it; the caller reports `callback-error` | same |
| Boundary entries | B-CB-1 extension (dispatch) and B-VAL-1 (store) | B-CB-1 extension (dispatch) and handle full view |
| Child-of-generic legality | not needed | to verify (RM 10.1.1) |
| Duplication | one Off store per generic (6 copies) | one handle + one child per generic |
| Size (6 generics, estimate) | ~600 lines of body and declarations, plus tests | roughly twice A |
| Risk | numerics unmeasured (§ 5.4); a controlled default (§ 8) | child-of-generic legality; instantiation cost |

## 4. Requirement, ADR and boundary changes

### 4.1 Requirements (human approval)

- `requirements/llr/llr_9_val.yaml` item 33 (`parent_req: hlr_3_cli_validation.4`, `verification: test`):
  it is the only LLR that states the propagate rule for validators (grep over `requirements/llr` and `hlr`).
  Rewrite: "an exception that escapes a user validator is caught at the Off validator dispatch and reported
  as `callback-error`, exit code 3, naming the exception and its message; it is never a validation failure
  and does not propagate out of the run." Update `implemented_by` to the six `Constrained.*` bodies and the
  dispatch units. Decision meta: "human decision 2026-11-13 (T3-6c), ADR-0042 § 3 applied to validators".
- `requirements/llr/llr_7_exit_codes.yaml` item 17: add validators to the `callback-error` sources, and
  replace the "re-raises" sentence with the exit-3 behaviour of `llr_3_hooks.18` (or record why it stays;
  this is the pre-existing inconsistency of § 2).
- `llr_15_diagnostics.yaml` 237 and 253 (a failing validator produces a diagnostic): unchanged; the failure
  path is not touched.
- `llr_17_env.yaml` 266 names `Validate` as an accessor: the name is unchanged, the shape is not; check the
  text reads correctly after the change.
- `hlr_3_cli_validation.4`: parent text is about built-in and custom validation logic; no change expected.
- Requirements are editable pre-release (memory), but the wording is a human approval item.

### 4.2 ADRs

- **ADR-0042:** new "Amendment (2026-11-13): layer 8, validators" with the Off store, the Outcome channel,
  the procedure shape and the reporting path (§ 2). § 3 already says "a callback or a validator", so the
  policy text needs only the diagnostic name fixed (`callback-error`, not `internal-error`).
- **ADR-0041:** decision 2 (line 60: "an exception that escapes a user validator ... propagates") stays as
  history; its amendment note (line 64, "Amended by ADR-0042 (decision 2)") gains a pointer to layer 8. The
  consequence diagram node (line 115, "raises: defect, propagates") is history; add a note, do not rewrite.
- No ADR for the store itself beyond layer 8: the store is an instance of the boundary pattern already in
  ADR-0042.

### 4.3 Boundaries (`docs/proof/boundaries.md`)

Entries are added in the same commit as the Off units (rule in boundaries.md). Two entries, not three:

- **B-CB-1 extension: validator dispatch bodies (layer 8).** The six `Apply_Validators_*` bodies (Strings,
  Enumerations, Integers, Floats, Fixed_Point, Modular). Same form as the layer 6 and 7 extensions: spec On
  with `Global => (In_Out => User_Code.World)`, body Off, catches `when Error : others`. Not claimed: the
  body is analysed; the Global is verified against the callee; user validators terminate; a validator's
  writes to `World` are undone when it raises (they are not); a validator's result is correct. Trust premise
  as ADR-0042 § 2.
- **B-VAL-1: validator store (`Validator_Store`, one per generic).** Status planned. Off because the formal
  vector instance carries access-typed elements, which SPARK rejects. Not claimed: predefined equality of
  `Validator_List` or of its elements; the store's operations; termination; that the store is not reached
  except through the Off `Append_Validator` and `Apply_Validators_*`.

The draft listed B-VAL-2 for the store's full view; it is merged into B-VAL-1.

### 4.4 Doc comments (same commit)

- `aclida-cli-arguments.ads` (the `Validate` comment): rewritten in the spike.
- `aclida-cli-types-constrained-strings.ads`, around the old "this channel catches nothing" and "propagates
  as internal-error" text: still to change; check the public part of the file, which the spike diff did not
  reach in its first hunks.

## 5. Measurements

Logs in `/tmp`. All runs on the spike state (uncommitted worktree); the tests were not built or migrated.

### 5.1 Full CLI proof: `tools/prove.sh cli -- -k` (`/tmp/t3-6c-prove-full.log`, RC=0)

- **134 findings: 0 errors, 134 unproved checks.** All 134 are `check` findings; the legality errors are gone.
- Findings by file: `command.adb` 29, `command.ads` 3, `command-options.adb` 6, `lexer.adb` 27,
  `lexer.ads` 4, `parser.adb` 47, `parser.ads` 9, `spark-containers-parameter_checks.ads` 9. Total 134.
- **Zero findings** in `constrained-*` (all six), `root_command`, `completion-shells-arguments`, `arguments`.

### 5.2 Diff against the branch baseline (`/tmp/t3-6c-prove-diff.log`)

`prove_diff` against the baseline on `32ccfdeb` (75 entries: 44 checks, 31 errors) reports
FIXED 31 and NEW 90, and exits 1 (FAIL). That baseline predates main `23c7fed5`, which records the T3-6a/b
fixes and the 90 audited parser/lexer checks. So the FAIL is not a spike regression. The numbers decompose:

- FIXED 31 = 14 KI-039 errors (the 14 lines) + 17 errors already fixed on main by `23c7fed5`
  (help-renderer 6, parser 9, lexer 2).
- NEW 90 = lexer.adb 27, lexer.ads 4, parser.adb 47, parser.ads 9, parameter_checks.ads 3. Set-equal to the
  90 entries that main's baseline records as audited (checked with `comm`).

Against **main's baseline** (`git show main:tools/proof_baseline/cli.txt`, 148 entries: 44 checks, 90 audited
checks, 14 KI-039 errors), the spike's effect is exactly the 14 KI-039 error lines removed, and nothing added:

| File (main baseline 23c7fed5 → spike) | main | spike | Δ |
|---|---|---|---|
| `aclida-cli-commands-root_command.adb` (error) | 7 | 0 | −7 |
| `aclida-cli-completion-shells-arguments.ads` (error) | 7 | 0 | −7 |
| `aclida-cli-command.adb` / `.ads` | 29 / 3 | 29 / 3 | 0 |
| `aclida-cli-command-options.adb` | 6 | 6 | 0 |
| `aclida-cli-parsing-lexer.adb` / `.ads` | 27 / 4 | 27 / 4 | 0 |
| `aclida-cli-parsing-parser.adb` / `.ads` | 47 / 9 | 47 / 9 | 0 |
| `spark-containers-parameter_checks.ads` | 9 | 9 | 0 |
| `constrained-*`, `arguments` | 0 | 0 | 0 |
| **Total** | **148** | **134** | **−14** |

The control run on unmodified `32ccfdeb` (`/tmp/t3-6c-control-prove.log`) was **incomplete**: it has no
summary and no RC marker, and stops in phase 3 after 7 `error` lines, all in
`completion-shells-arguments.ads:57`. It establishes that the unmodified base reproduces the completion-shells
legality errors. It does not show the root_command errors (not reached), so for those the baseline is the
evidence.

### 5.3 Per unit, and the derived full view

- `gmake prove-unit` on `constrained-strings.adb` (`/tmp/t3-6c-prove-strings.log`, RC=0): 0 findings,
  0 errors, 0 unproved. Warning: `generic compilation unit is not analyzed` (only instances are analysed).
- `constrained-enumerations.adb` (`/tmp/t3-6c-prove-enum.log`, RC=0): 0 findings. Same warning.
- Build of the spike with the probe instantiations (`/tmp/t3-6c-build3.log`, RC=0): GNAT accepts all spike
  units, including the derived full view of `Validator_List`.

Answer to the § 3.1 question: the derived full view of a private type declared in a nested Off package is
legal for GNAT and GNATprove, measured on the Strings and Enumerations instances.

### 5.4 Numeric generics: the gap (`/tmp/t3-6c-probe-numeric2.log`, RC=1)

The full run analyses only instances. I added a scratch probe (`aclida-cli-zz_probe_numeric.ads`, deleted
after the run, not committed) that instantiates the four numeric generics, and ran `gnatprove -u` on it:

- **8 `error:` lines**: two per instance (`spark-containers-formal-unbounded_vectors.ads:70` "Element is not
  allowed in SPARK (due to equality on access types)" / "delayed type aspect", and `:1016` "parameter of Model
  function must allow for of iteration"). Same root cause as the 14 lines, in Integers, Floats, Fixed_Point
  and Modular.
- The numeric generics in the spike have only the signature change, so this is the state the probe measures.
  It is the expected result of an unfixed storage, not a new finding.
- **Consequence:** "zero legality errors, KI-039 closed for cli" is true for the instantiated families only.
  Whether Design A also clears the numeric four is **not measured**. The same pattern should work (it does
  for the two instantiated families), but it is the first gate of lot 4.
- Note: the proof of `libs/cli` does not reach the numeric generics unless a library unit instantiates them.
  Lot 4 therefore needs a library-level instantiation unit (§ 7), which then becomes part of the proof.

### 5.5 Build and tooling notes

- A first probe attempt failed the build on my probe, not the spike (`delta 0.01` is not a multiple of the
  default Small; fixed by `delta 2.0 ** (-7)`). `/tmp/t3-6c-build2.log`, RC=1, is that failure only.
- A probe run with `tools/prove.sh --unit` selected no unit (the file was untracked; `crate_units` does not
  see it). `/tmp/t3-6c-probe-numeric.log` is discarded. The run in § 5.4 used `gnatprove -u` directly.
- The spike's root_command call sites: four `Args.Validate` calls, at `aclida-cli-commands-root_command.adb`
  5287, 5456, 6026 and 7681. The draft's "four plus a fifth" double-counted the multi-line one.
- `Validate` references outside the library: 31 lines in 11 test files (grep `\bValidate\b`, comments
  excluded). The draft's 28 in 10 is out of date. The spike did not migrate them.

## 6. Recommendation

Design A, with the numeric gate.

1. **A** (opaque list, one Off store per generic). Legal for the two instantiated families, measured (§ 5.3);
   `Add_Validator` unchanged; the precedent is the predicate handle's Off private part. B adds a child-of-generic
   question the spike does not need to answer.
2. **The numeric four are the gate.** Lot 4 passes only when the four probe instances give 0 errors after the
   same change, measured with a library-level instantiation unit.
3. **Exception reporting** (§ 2): `callback-error`, exit 3, through the first-failure machinery, no propagation.
   Needs the human decision and the LLR and ADR text in § 4 in the same commit.
4. **Do not merge the spike.** Port it in lots 2 to 5 (§ 7). The spike's tests are not migrated and its raise
   path is not routed.
5. Deduplicating the six stores into one shared Off carrier generic is optional and later, if they drift.

## 7. Task breakdown (implementation lots)

Sizes: S under half a day, M one to two days, L three days or more. Oracle = the command that must pass
before the next lot starts.

| Lot | Content | Size | Oracle |
|---|---|---|---|
| 1. Docs and requirements (human approval) | § 4: `llr_9_val.33`, `llr_7_exit_codes.17`, ADR-0042 layer 8, ADR-0041 pointers, B-CB-1 extension and B-VAL-1, doc comments | S | `gmake validate-reqs`, `gmake trace-check` |
| 2. Shape change | `Abstract_Argument.Validate` procedure; `Argument` and `Flag` overrides (`Global => null`); the six generics' three overrides each (18); four root_command call sites; migrate the 31 test lines in 11 files (assert `Is_Ok`) | M | `gmake build`, `gmake test` on `standard` |
| 3. Storage fix, Strings and Enumerations | `Validator_Store`, `Validator_List`, `Empty_Validators`, `Append_Validator`, `Count_Of_Validators`, `Apply_Validators_*` (Off bodies); `Add_Validator` through `Append_Validator` | M | `tools/prove.sh cli`: 0 legality errors for these families |
| 4. Storage fix, numeric generics | the same store in Integers, Floats, Fixed_Point, Modular; a library-level instantiation unit so the proof analyses them (§ 5.4); tests per numeric family | M | the § 5.4 probe, now inside the lib: 0 errors |
| 5. Exception reporting | route `Callback_Raised` from `Validate` through the first-failure machinery (exit 3, no propagation); tests per family: raise gives `callback-error`, exit 3, name and message; failure result unchanged; the next validator not run after a raise; a raise in a type-level validator; the environment-variable path; a regression test for a copy of a validated argument (§ 8) | M to L | `gmake test` on `standard`, `uxstring`, `wide_wide_string`; `gmake e2e` |
| 6. Proof and baseline | `tools/prove.sh cli -- -k` and `tools/prove_diff.sh cli`: the diff must show FIXED 14 and NEW 0 against main; update the baseline only then; record the unmasked checks in `docs/proof/` as `t3-6a-unmasked-audit.md` does | S | `gmake prove`, `tools/prove_diff.sh cli` |

Total: about 4 to 6 days of agent-plus-review time, dominated by lots 2 and 5. Lots 2 and 5 are the largest
diffs (test migration; the exception path).

Ordering: 1 before 2 (the requirement text governs the shape); 2 before 3 and 4; 3 and 4 before 5; 6 last.

## 8. Tests

- **Migration (lot 2):** every `Validate` call site in the 11 test files; each asserts `Is_Ok (Outcome)` before it
  reads `Result`.
- **Raise (lot 5), per family (six generics):** a validator that raises gives `Callback_Raised` with the
  exception name and message; `Result` is not a failure; the run reports `callback-error` and exits 3. Tag with
  `--@covers llr_9_val.33`.
- **Order:** validators after the raising one are not run.
- **Type-level validator** (`Set_Type_Validator`): a raise is reported the same way.
- **Environment variables:** the typed env-var path reports the same outcome.
- **Controlled default (open):** `Validator_List` defaults to `Empty_Validators`, a function call returning a
  value of a formal container. The old code had the same default (`Empty_Vector`), so the ownership model is
  not new. But `ada-lessons-learned` records a double free from a predicated component defaulted from a
  controlled-returning function. Add a copy-and-finalize regression test, or show the container is not
  controlled.
- **Backends (AGENTS.md):** `standard` for the full suite; `uxstring` and `wide_wide_string` at least once.
- **Coverage:** the Off bodies are inside the gnatcov scope of `libs/cli`; run `gmake all-coverage` once.

## 9. Public API impact (what a client sees)

Before: `function Validate (Arg : access Abstract_Argument) return Validation_Result`. Caller: `R := Arg.Validate;`

After (all of `Abstract_Argument`, `Argument`, `Flag`, and the 18 generic overrides):

```ada
procedure Validate
  (Argument_Instance : access Abstract_Argument;
   Result            : out Aclida.CLI.Types.Validation_Result;
   Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
with Global => (In_Out => Aclida.CLI.User_Code.World);
```

- **Compile-time:** `R := Arg.Validate;` and a one-argument call no longer compile. Both out parameters are
  required. A SPARK caller must allow `In_Out => User_Code.World` in its own Global; a non-SPARK caller sees no
  change beyond the shape.
- **Run-time, validator raises:** `Outcome` is `Callback_Raised` with the exception name and message, and
  `Result` is `Validation_Success`, not a failure.
- **Footgun:** a caller that ignores `Outcome` compiles and sees "valid" for a value whose validator raised.
  Document it on `Validate`. The design cannot make the out parameter mandatory to read, because Ada does not
  require reading an out parameter. Decide whether that is acceptable (§ 10).
- **Unchanged:** `Add_Validator`, `Set_Type_Validator`, `Validator_Function`, `Type_Validator_Access`,
  `Validation_Result`, the constructors, and the generic packages' other public types. `Validator_List` and the
  store are private.
- **Pre-release:** breaking is allowed (AGENTS.md); no `!` marker and no `BREAKING CHANGE:` footer.

## 10. Open questions for the human

1. **Exception policy.** Approve `callback-error`, exit 3, through the first-failure machinery, for validators, the
   same as hooks (`llr_3_hooks.18`). Also settle the stale `llr_7_exit_codes.17` ("re-raises") and the ADR-0042 § 3
   "internal-error" wording.
2. **Design.** Approve A over B, with the numeric gate (§ 6.2).
3. **Numeric gate.** Authorise the next measurement: apply the store to one numeric generic (Integers) in the spike
   and re-probe. That tells whether A holds for the numerics before lot 4 starts. It is a few hours of work, and I
   have not done it because this turn was for measurement only.
4. **Footgun.** Accept that an ignored `Outcome` silently reads as valid, or require a different shape (for example
   a function returning the failure on raise). I recommend accepting it with documentation, since the procedure
   shape is already forced by the Global.
5. **Controlled default.** Accept the regression test in § 8, or ask for a proof that `SPARK.Containers.Formal`
   unbounded vectors are not controlled.
