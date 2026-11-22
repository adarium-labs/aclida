# Value Conversion Reports Failure as a Result, Not an Exception (X3)

* Status: accepted (human decision 2026-11-03, T3-2 decision gate)
* Deciders: the maintainer (human decision, recorded 2026-11-03); the orchestrator's measurements in `workflow/ci-green-code-findings/x3-exception-error-channel.md`, re-measured for this ADR (commands in § Measurements)
* Date: 2026-11-03; amended 2026-11-04 (ADR-0042, decision 2)
* Amended by: ADR-0042 (decision 2: exception policy for user validators and callbacks)
* Constrained by: CONOPS §7.1 ("never an exception used for control flow"), ADR-0003 (verification ladder, AoRTE on `libs/cli`), ADR-0010 (`Aclida.Results` for parse, validation and conversion failures), ADR-0040 (validators and carriers stored by index; Off packages)
* Requirements: KI-039 (SPARK legality), CONOPS §7.1; LLR follow-ups listed in § Follow-ups

## Context and Problem Statement

Turning a user string into a typed argument value fails for ordinary reasons: a non-integer, an out-of-range number, an unknown enumeration literal, a string that breaks its length rule. The framework's error channel for that failure is an exception. `Add_Value_From_String` is an abstract primitive of `Abstract_Argument` (`libs/cli/src/aclida-cli-arguments.ads:721`) with no result: it returns nothing, and an invalid value is signalled by raising `Constraint_Error` with a translated message. Every value source then catches the exception and turns it into a diagnostic.

This contradicts CONOPS §7.1, which requires every parse, validation or lookup failure to be "a result value the caller inspects — never an exception used for control flow". It also blocks the proof: SPARK forbids exception handlers, so every unit on the parsing path that catches the exception stays `SPARK_Mode => Off` (ADR-0003). The catch-alls make it worse: several boundaries use `when others`, which turns genuine defects (`Storage_Error`, `Program_Error`) into "invalid value" diagnostics.

The question is which shape the conversion pipeline takes: the result is returned by the conversion, checked before the conversion, or the handlers are narrowed and the exception stays.

## Decision Drivers

* **CONOPS §7.1**: user-input failure is a value, not control flow.
* **Provable parsing path**: no exception handler in the units that convert values, so they can move to `SPARK_Mode => On` (T3-2 acceptance in the plan).
* **No masked defects**: a `when others` at a value source must not report a programming error as a bad user value.
* **One conversion**: the value is converted once; the check and the store must not be able to disagree.
* **Consistency with existing code**: failure values use `Aclida.Results` (ADR-0010), as validation already does.
* **Pre-release freedom** (AGENTS.md): a breaking change of a public primitive is acceptable now, and gets more expensive after the first release.

## Considered Options

* **Option 1: result-returning conversion.** `Add_Value_From_String` and the constrained families' conversions return the outcome; the translated message travels in the result; each source boundary appends the diagnostic.
* **Option 2: validate, then add.** A pure `Check_Value (Arg, Value)` returns the outcome; the boundaries call it first; `Add_Value_From_String` carries a precondition `Check_Value (...) = Ok` and never raises for user input.
* **Option 3: narrow the handlers only.** Replace `when E : others` by `when E : Constraint_Error` everywhere; keep the exception.

## Decision Outcome

Chosen option: **Option 1, result-returning conversion**, because it removes the exception from user-input failure in one step, keeps a single conversion, and fits ADR-0010 and CONOPS §7.1 without a second entry point to keep consistent.

Concretely:

1. **The primitive returns the outcome.** `Add_Value_From_String` becomes a procedure with an `out` outcome parameter (Ada functions cannot take `in out` arguments, and the argument is updated on success):

   ```ada
   procedure Add_Value_From_String
     (Argument_Instance : in out Abstract_Argument;
      Value             : String_Type;
      Outcome           : out Validation_Result) is abstract;
   ```

   `Validation_Result` is the existing `Aclida.Results` instance (`Success_Type => Boolean`, `Error_Type => Aclida.Errors.String_Error`, `libs/cli/src/aclida-cli-types.ads:68-70`). Conversion and validation then share one outcome type and one diagnostic path. If the dependency of `aclida-cli-arguments.ads` on that unit is cyclic, the implementer adds an instance with the same shape; the shape is the decision, the name is not.
2. **Failure leaves the argument unchanged.** The value is stored only on `Ok`. A failed conversion never leaves a partly updated argument.
3. **The constrained families return the message, they do not raise.** Each `Add_Value_From_String` override of the six `aclida-cli-types-constrained-*` families returns `Failure (translated message)`. The translated message keeps its i18n seam (ADR-0027); it is built as before and placed in the result instead of the exception.
4. **Each value source appends the diagnostic on failure.** Argv options, positionals, standalone environment variables, configuration-provider fields, declared defaults, validation and completion each test the outcome and append the diagnostic of ADR-0030 with their own span or source name. No source catches an exception from the conversion.
5. **No exception on invalid user input, anywhere on the path.** A `when` handler that exists only to catch a conversion failure is removed, not narrowed.
6. **Tests.** Tests that expect `Constraint_Error` from a conversion assert on the outcome instead. The rewrite is part of the implementation packet, not of this ADR.

### User validators and callbacks

Validators are user code. Their contract is:

* A user validator (`Validator_Function`, `Type_Validator_Access`; they already return `Validation_Result`) **returns a result and never raises** to report a rejected value.
* An exception that escapes a user validator is a **defect of the user program**. It is caught at the validator dispatch boundary and reported as the `callback-error` diagnostic (internal error, exit code 3) naming the exception and its message. It is not a validation failure, and it does not propagate out of the run (ADR-0042 § 3, layer 8; T3-6c, human decision 2026-11-13).
* The contract is documented in the API docs of the validator registration (`Add_Validator`, `Set_Type_Validator`) and in the guide page for validators, with the `Run_Core` behaviour of LLR `llr_7_exit_codes` (`callback-error`, exit code 3, for validators as for hooks and handlers).
* This is consistent with ADR-0040: validators are carriers stored by index, and the Off package that holds them does not catch exceptions. ADR-0040 is silent on exception propagation; this ADR fixes that rule for validators and does not amend ADR-0040.

> **Amended by ADR-0042 (decision 2).** The rule above that an exception escaping a user validator propagates, with no catch-all at the boundary, is amended for the Off dispatch only. The Off dispatch body of each callback family catches the exception and returns a distinct `Callback_Raised` outcome that carries the exception name and message. It is never a validation failure, and the core maps it to an internal-error diagnostic with exit code 3. The exception is not swallowed: its name and message are in the diagnostic. An embedding caller no longer sees the exception propagate for a callback or validator failure; it gets the internal-error result with exit code 3 as a value. Exceptions raised outside the callback boundary (while building the outcome or diagnostics, in the driver, or in finalization, `Storage_Error` included) are not converted and still propagate. Task abort is not handled: the run terminates without an outcome. If building the diagnostic for a `Callback_Raised` itself fails, that failure propagates. The validator contract is otherwise unchanged (a validator returns a result to reject a value). History above is kept as written; see [ADR-0042](0042-callback-carriers-documented-off-boundary.md) § 3.

### Why not Option 2 and Option 3

* **Option 2** keeps the exception as the user-input path until the precondition is proved, and it converts each value twice (check, then add). The proof then has to show that `Check_Value` and `Add_Value_From_String` agree for every family, which is a second obligation per family. Option 1 has one conversion and one result, so there is nothing to agree. The option-2 recommendation in `workflow/ci-green-code-findings/x3-exception-error-channel.md` is superseded by this decision.
* **Option 3** stops the masking of defects but keeps the exception as the control-flow channel, so CONOPS §7.1 stays violated and the parsing path stays out of SPARK.

## Consequences

### Positive Consequences

* The parsing path has no exception handler left, so the units can move to `SPARK_Mode => On` (T3-2 acceptance; prerequisite of the parsing part of T3-6).
* A programming error (`Storage_Error`, `Program_Error`) reaches `Run_Core` and is reported as a defect; it is no longer reported as "invalid value".
* One conversion path: no check-versus-add agreement to prove or test.
* User-input failure follows CONOPS §7.1 and ADR-0010.

### Negative Consequences

* **Breaking change of a public primitive.** Every override and every call changes shape. Allowed pre-release (AGENTS.md), with no compatibility shim and no `!` / `BREAKING CHANGE` marker in commits.
* **Every source boundary changes.** Each of the value sources listed above gains an explicit outcome check.
* **Validators must not raise.** A user validator that raises is reported as `callback-error` (exit code 3), naming the exception, and never becomes a validation message (amended by ADR-0042 § 3, layer 8, 2026-11-13). This is intended; it is documented.

## Measurements

Re-measured on `6a98f38` (branch `track3/adr-0041-x3`). The counts in `workflow/ci-green-code-findings/x3-exception-error-channel.md` (68 calls, about 60 raises, 8 boundaries) and in the plan's T3-2 section are stale; the table below replaces them.

| Quantity | Command (run from the worktree root) | Result |
|---|---|---|
| `raise` statements in the six constrained families | `grep -rnE '\braise\s+[A-Za-z_.]+' libs/cli/src/aclida-cli-types-constrained-*.adb \| wc -l` | 27 (26 `raise Constraint_Error`, 1 `raise Ada.Assertions.Assertion_Error` at `aclida-cli-types-constrained-enumerations.adb:1210`) |
| `Add_Value_From_String` calls in `src/*.adb` | `grep -h 'Add_Value_From_String' libs/cli/src/*.adb \| wc -l` | 75 (root_command 13, arguments 4, completion registry 5, the six families 8 each + booleans 5) |
| `Add_Value_From_String` procedure declarations in `src/*.ads` | `grep -nE '^\s*procedure Add_Value_From_String' libs/cli/src/*.ads \| wc -l` | 21 (the abstract primitive, the argument and flag overrides, and the family overrides) |
| `Add_Value_From_String` lines in tests | `grep -rn 'Add_Value_From_String' libs/cli/tests/src \| wc -l` | 219 |
| `Constraint_Error` lines in tests | `grep -rn 'Constraint_Error' libs/cli/tests/src \| wc -l` (11 files, `grep -rl`) | 56 |
| Exception-section handlers in `root_command.adb` | `awk '/^[ \t]*exception[ \t]*$/{f=1} /^[ \t]*end[ \t]/{f=0} f && /^[ \t]*when[ \t]/' libs/cli/src/aclida-cli-commands-root_command.adb` | 17: 4 `Constraint_Error`, 13 `others` (8 named `E : others` / `F : others`, 5 unnamed `when others`) |
| Exception-section handlers in all `src/*.adb` | the same awk over `libs/cli/src/*.adb`, summed | 25 (root_command 17, prerequisites 3, execution 1, help builder 1, help renderer 1, booleans 1, numeric conversions 1) |
| `Constraint_Error` mentions in `src/` | `grep -rl 'Constraint_Error' libs/cli/src \| wc -l` | 15 files |
| Examples calling `Add_Value_From_String` | `grep -rn 'Add_Value_From_String' libs/cli/examples \| wc -l` | 0 |

Note on the `x3_seam` tier: the plan (§ 1, table row `x3_seam`) says the parsing seam units `Parsing.Lexer` and `Parsing.Parser` "keep exception handlers until X3 lands". The awk above finds no exception-section handler in either file; their three and one `when others` are case branches (`aclida-cli-parsing-parser.adb:248,308,616`, `aclida-cli-parsing-lexer.adb:213`). The four `x3_seam` B errors are therefore not explained by handlers in those two units. T3-2 must re-derive the membership of that tier from the proof baseline (`tools/proof_baseline/cli.txt`) before it claims those four errors clear.

## Flow

```mermaid
flowchart TD
  S["Value source<br/>argv, positional, env, config provider,<br/>default, validation, completion"] --> C["Add_Value_From_String (Arg, Value, Outcome)"]
  C --> K["Constrained family converts and checks the rule"]
  K -->|"converted and in range"| V["Value stored in Arg<br/>Outcome = Ok"]
  K -->|"rejected"| F["Arg unchanged<br/>Outcome = Failure (translated message)"]
  F --> D["Source boundary appends the diagnostic<br/>(source name or span, message)"]
  V --> N["Caller continues"]
  U["User validator<br/>returns Validation_Result"] -->|"returns Failure"| D
  U -.->|"raises: caught at dispatch (ADR-0042 § 3)"| X["callback-error diagnostic, exit 3<br/>(LLR llr_9_val.33)"]
```

## Follow-ups (for the implementation packet)

The packet is the T3-2 task. None of the items below is done by this ADR.

* **Code:** change the primitive and the six family overrides (`aclida-cli-arguments.ads/.adb`, `aclida-cli-types-constrained-*.adb`); convert every source boundary in `aclida-cli-commands-root_command.adb` (17 exception-section handlers) to outcome checks; remove the `when others` handlers that only guard conversion; keep the `Run_Core` path (LLR `llr_7_exit_codes`) as the only catch-all for defects.
* **Other handlers on the path:** `aclida-cli-execution.adb` (1), `aclida-cli-prerequisites.adb` (3), `aclida-cli-types-constrained-booleans.adb` (1) and `aclida-cli-types-numeric_conversions.adb` (1) are measured above; each is classified as conversion-channel (removed) or defect-channel (kept, re-raising) when the packet lands.
* **Tests:** rewrite the 56 `Constraint_Error` lines in 11 test files and the 219 `Add_Value_From_String` call sites in `libs/cli/tests/src`; add a regression test per source that a defect (a raising user validator) propagates and is not reported as an invalid value.
* **Examples:** none call `Add_Value_From_String`; one example mentions `Constraint_Error`; check it when the packet lands.
* **Requirements to amend** (the human approves the wording; requirements are editable pre-release):
  * `requirements/llr/llr_7_exit_codes.yaml` (the `Run_Core` exception clause, around the item that names "the value-conversion channel of `Add_Value_From_String`"): remove the expected `Constraint_Error` branch; every exception is a defect.
  * `requirements/llr/llr_17_env.yaml` (the binding of option-bound environment variables, around lines 265, 569 and 588): conversion reports through the outcome; the diagnostic stays the same.
  * `requirements/llr/llr_11_constrained_enumerations.yaml` (lines 22, 65 and 88): the `Add_Value_From_String` / `Parse_Results` pipeline wording.
  * `requirements/llr/llr_9_val.yaml` (the 2026-11-01 "conversions never raise on caller data" decision, currently scoped to `Radix_Literals`): extend it to every constrained family.
  * `requirements/llr/llr_10_constrained_strings.yaml` (line 271, "avoids exception-based validation semantics"): align with the result channel.
  * New LLR: the user-validator contract (returns a result, never raises; an escaping exception propagates), traced to CONOPS §7.1.
* **API docs:** document the validator contract on `Add_Validator` and `Set_Type_Validator`, and in the validators guide page (Diátaxis: reference for the contract, how-to for writing a validator).

## Ordering with T3-3

* T3-2 lands **before** the T3-3 layers that edit `aclida-cli-commands-root_command.adb`. The plan already records the edge `T3-2 --> T3-3` (plan § 5 graph); this decision keeps it.
* T3-3 layers that touch only the carriers (`Predicate_Function`, `Hook_Procedure`, the middleware procedures) do not touch the conversion units and may be prepared on their own branches, but each rebases on T3-2 before its measurement, so that the FIXED/NEW counts of ADR-0040 are taken on the same base.
* T3-6 (remainder) depends on both (plan § 5 edges `T3-2 --> T3-6` and `T3-3 --> T3-6`); unchanged.

### Prerequisite path checks: defects propagate

The file and directory prerequisites (`Path_Matches`, `aclida-cli-prerequisites-predicates.adb`) carry no exception handler. Defects propagate here: the anystrings directory wrappers are total on every back end (`Exists` answers `False` for a path the file system refuses, including a name with a NUL character; `Kind` answers `Special_File`), so no `Name_Error` or `Use_Error` reaches the check, and an exception that does reach it is a defect of the framework or the environment, not a prerequisite that does not hold.

## Links

* Implements: ADR-0010 (type converters return `Aclida.Results`; the integration point named there is now real for the primitive)
* Constrained by: CONOPS §7.1 (`requirements/conops.md:168-174`), ADR-0003 (verification ladder), ADR-0040 (carrier boundary; validators)
* Related to: ADR-0027 (translated messages keep their seam), ADR-0030 (diagnostic value and rendering)
* Plan: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-2 (decision line added 2026-11-03)
* Known issues: KI-039 (SPARK legality, shrinks when the parsing path is provable)
* Analysis: `workflow/ci-green-code-findings/x3-exception-error-channel.md` (facts and options; its counts are superseded by § Measurements)
