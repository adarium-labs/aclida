# Technical Specification: Command Prerequisites

**Requirements:** FUNC-CMD-016, FUNC-CMD-017, FUNC-CMD-018, FUNC-CMD-019, FUNC-CMD-020, FUNC-CMD-021  
**Date:** 2026-05-26  
**Status:** Implemented (roadmap CMD-PREREQUISITES done)

## 1. Overview

This specification defines a new **Command Prerequisites** feature for Aclida's
execution layer. A prerequisite is a declaratively registered check attached to a
command definition and evaluated **after `On_Validation_Success` and before
`On_Pre_Handler`**. If any prerequisite fails, evaluation short-circuits, the
handler is not executed, later prerequisites are not evaluated, and the failure
is reported through Aclida's standard execution error path with a non-zero exit
code.

The feature is intentionally positioned in **Layer 4 (CLI Features)** rather
than parsing or validation:

- parsing still answers "what arguments were supplied?"
- validation still answers "are the supplied values syntactically and
  semantically valid?"
- prerequisites answer "is the current execution state allowed to run this
  command?"

This split matches the current runtime pipeline documented in
`docs/architecture/04-runtime-view.md`, the lexer/parser separation of
ADR-0007, the Result-pattern error model of ADR-0010, the execution entry-point
structure of ADR-0013, and the no-name-lookup execution philosophy of ADR-0015.

The design supports six requirement-driven concerns:

1. **Declarative registration** on commands and subcommands.
2. **Ordered, short-circuit evaluation**.
3. **Built-in prerequisite kinds** for metadata/state, filesystem, and
   environment.
4. **Custom predicates** over `Execution_Context`.
5. **Custom and generated failure messages**.
6. **SPARK-aware separation** between pure checks and host-environment checks.

## 2. Affected Packages

| Package | Change | Rationale |
|---------|--------|-----------|
| `Aclida.CLI.Prerequisites` **(new)** | Defines prerequisite types, builders, bounded storage, default-message generation, and evaluation entry points. | Keeps command prerequisite logic separate from hooks, validation, and parsing. |
| `Aclida.CLI.Command` | Adds per-command prerequisite storage and registration procedures. | FUNC-CMD-016 requires prerequisites to be attached to commands/subcommands declaratively. |
| `Aclida.CLI.Execution` | Evaluates prerequisites before `On_Pre_Handler`; adds prerequisite-related execution status and optional pre-prerequisite middleware stage. | FUNC-CMD-018 and FUNC-CMD-020 place prerequisites inside the execution lifecycle. |
| `Aclida.CLI.Context` | Adds explicit prerequisite state/control fields and a `Phase_Prerequisites` lifecycle phase. | Makes bypass/failure state typed instead of stringly metadata-only. |
| `Aclida.CLI.Commands.Root_Command` | No new public entry point; relies on updated `Execution.Execute_Command` after `On_Validation_Success`. | Keeps ADR-0013's `Run` pipeline intact while inserting prerequisite handling at the correct boundary. |
| `Aclida.CLI.Hooks` | No required public API change. Existing `On_Validation_Success` and `On_Pre_Handler` remain the boundaries around prerequisite evaluation. | Requirement is satisfied by placement, not by adding a new hook point. |

### Unchanged Packages

- `Aclida.CLI.Validation`: prerequisites are not value validators.
- `Aclida.CLI.Parsing.*`: prerequisites consume resolved execution state, not raw
  tokens.
- `Aclida.CLI.Help*`: out of scope for this phase; prerequisites are execution
  policy, not help content.

## 3. Type Design

### 3.1 New package: `Aclida.CLI.Prerequisites`

The new package owns the feature's public model.

```ada
package Aclida.CLI.Prerequisites with SPARK_Mode is

   Max_Prerequisites_Per_Command : constant := 16;

   type Prerequisite_Kind is
     (Metadata_Key_Present,
      Metadata_Key_Equals,
      File_Exists,
      Directory_Exists,
      Environment_Variable_Present,
      Environment_Variable_Equals,
      Custom_Predicate);

   type Evaluation_Mode is (Evaluate_Normally, Bypass_All);

   --  Aclida.CLI.Predicate_Handle.Handle: an opaque private type whose full
   --  view is an access-to-function value, declared in a SPARK_Mode Off
   --  private part, so the predicate's profile is not analysed (ADR-0042).

   type Prerequisite_Definition (Kind : Prerequisite_Kind := Metadata_Key_Present) is record
      Failure_Message : String_Type := Empty_String;
      case Kind is
         when Metadata_Key_Present =>
            Metadata_Key : String_Type;
         when Metadata_Key_Equals =>
            Metadata_Key    : String_Type;
            Expected_Value  : String_Type;
         when File_Exists | Directory_Exists =>
            Path : String_Type;
         when Environment_Variable_Present =>
            Variable_Name : String_Type;
         when Environment_Variable_Equals =>
            Variable_Name   : String_Type;
            Expected_Value  : String_Type;
         when Custom_Predicate =>
            Predicate        : Predicate_Handle.Handle;  --  No_Handle unless registered
            Predicate_Name   : String_Type;
            Spark_Compatible : Boolean := False;
      end case;
   end record;

end Aclida.CLI.Prerequisites;
```

### 3.2 Built-in prerequisite kinds

The built-in kinds map directly to FUNC-CMD-017:

- **State-based**
  - metadata key present
  - metadata key equals value
- **File existence**
  - file exists
  - directory exists
- **Environment variable**
  - variable present
  - variable equals expected value
- **Custom predicate**
  - user-supplied function over `Execution_Context`

The state-based variant uses `Execution_Context.Metadata`, which already exists
and aligns with the architecture docs' "metadata for middleware and hooks"
contract.

### 3.3 Command-attached storage

`Aclida.CLI.Command.Command` gains:

```ada
Prerequisites : Aclida.CLI.Prerequisites.Prerequisite_Vector
  (Aclida.CLI.Prerequisites.Max_Prerequisites_Per_Command);
```

This keeps prerequisite definitions alongside the command they guard and allows
subcommands to define their own prerequisite chains independently.

### 3.4 Execution-context state

`Aclida.CLI.Context` gains a typed prerequisite control/state record:

```ada
type Prerequisite_State is record
   Mode            : Aclida.CLI.Prerequisites.Evaluation_Mode := Evaluate_Normally;
   Last_Index      : Natural := 0;
   Failed          : Boolean := False;
   Failure_Message : String_Type := Empty_String;
end record;
```

And `Execution_Phase` gains `Phase_Prerequisites` between
`Phase_Validation_Success` and `Phase_Pre_Hooks` / `On_Pre_Handler` execution.

Rationale:

- avoids overloading metadata with control-plane state;
- gives middleware and tests a typed bypass toggle;
- preserves ADR-0015: no new by-name argument/option lookup API is introduced.

### 3.5 Execution result extension

`Aclida.CLI.Execution.Execution_Status` gains:

```ada
Exec_Prerequisite_Error
```

This distinguishes "command rejected before running" from handler, middleware,
and hook failures while still flowing through the same error-reporting path.

### 3.6 Middleware staging

To satisfy FUNC-CMD-020's "middleware MAY inspect or bypass prerequisite
checks", `Aclida.CLI.Execution` gains:

```ada
type Middleware_Stage is (Stage_Pre_Prerequisites, Stage_Handler);
```

Existing middleware registrations default to `Stage_Handler`, preserving current
behavior. A small pre-prerequisite stage allows testing, force-run, and host
integration scenarios to set `Context.Prerequisites.Mode := Bypass_All` before
evaluation begins.

## 4. Interface Design

### 4.1 Prerequisite builders

`Aclida.CLI.Prerequisites` exposes builder functions:

```ada
function Require_Metadata
  (Key : String_Type; Message : String_Type := Empty_String)
   return Prerequisite_Definition;

function Require_Metadata_Value
  (Key            : String_Type;
   Expected_Value : String_Type;
   Message        : String_Type := Empty_String)
   return Prerequisite_Definition;

function Require_File
  (Path : String_Type; Message : String_Type := Empty_String)
   return Prerequisite_Definition;

function Require_Directory
  (Path : String_Type; Message : String_Type := Empty_String)
   return Prerequisite_Definition;

function Require_Environment
  (Variable_Name : String_Type; Message : String_Type := Empty_String)
   return Prerequisite_Definition;

function Require_Environment_Value
  (Variable_Name  : String_Type;
   Expected_Value : String_Type;
   Message        : String_Type := Empty_String)
   return Prerequisite_Definition;

--  In Aclida.CLI.Prerequisites.Predicates (ADR-0042 amendment, 2026-11-05).
function Require_Predicate
  (Predicate        : Aclida.CLI.Predicate_Handle.Callbacks.Predicate_Function;  --  not null
   Predicate_Name   : String_Type := Empty_String;
   Message          : String_Type := Empty_String;
   Spark_Compatible : Boolean := False)
   return Prerequisite_Definition;
```

### 4.2 Command registration API

`Aclida.CLI.Command` gains:

```ada
procedure Add_Prerequisite
  (Cmd  : in out Command;
   Item : Aclida.CLI.Prerequisites.Prerequisite_Definition)
with
   Pre => Prerequisite_Count (Cmd) < Max_Prerequisites_Per_Command;

function Prerequisite_Count (Cmd : Command) return Natural;

function Get_Prerequisite
  (Cmd   : Command;
   Index : Positive)
   return Aclida.CLI.Prerequisites.Prerequisite_Definition
with Pre => Index <= Prerequisite_Count (Cmd);
```

This is deliberately append-only so registration order is the evaluation order.

### 4.3 Evaluation entry point

`Aclida.CLI.Prerequisites` exposes:

```ada
type Evaluation_Result is record
   Satisfied     : Boolean;
   Failed_Index  : Natural;
   Error_Message : String_Type;
end record;

--  In Aclida.CLI.Prerequisites.Predicates (ADR-0042 amendment, 2026-11-05).
procedure Evaluate_Predicate
  (Command_Definition : Aclida.CLI.Command.Command;
   Context            : Aclida.CLI.Context.Execution_Context;
   Index              : Positive;
   Evaluation         : out Evaluation_Result)
with Global => (In_Out => Aclida.CLI.User_Code.World),
     Pre    => Index <= Aclida.CLI.Command.Prerequisite_Count (Command_Definition);
```

Semantics (E-pull step 6, 2026-11-08: `Evaluate_All` is replaced by this one-predicate operation):

- evaluates only the prerequisite at `Index`; the caller (the execution machine's driver) asks for the
  prerequisites in registration order and stops at the first one that does not hold or raises;
- a failure is reported at `Index` (`Failed_Index = Index`);
- returns `Satisfied = True` when bypass is active or the prerequisite holds;
- uses custom failure message when supplied, otherwise generates one from
  `Prerequisite_Definition`.

### 4.4 Execution integration

`Aclida.CLI.Execution.Execute_Command` changes conceptually to:

1. run `Stage_Pre_Prerequisites` middleware;
2. if not bypassed, evaluate command prerequisites;
3. on failure, set `Exec_Prerequisite_Error`, set context error/exit code, and
   return immediately;
4. only then run `On_Pre_Handler`, legacy pre-hooks, `Stage_Handler`
   middleware, handler, and post-hooks.

This ordering satisfies FUNC-CMD-018 and FUNC-CMD-020 exactly:

- `On_Validation_Success` already happened in `Root_Command.Run`;
- prerequisites run next;
- `On_Pre_Handler` only runs if prerequisites passed;
- later middleware/handler never observe a failed prerequisite unless bypass was
  requested earlier.

### 4.5 Default failure messages

The evaluator generates messages of the form:

- metadata present: `command '<path>' requires metadata key '<key>'`
- metadata equals: `command '<path>' requires metadata '<key>' = '<value>'`
- file exists: `command '<path>' requires file '<path>' to exist`
- directory exists: `command '<path>' requires directory '<path>' to exist`
- env present: `command '<path>' requires environment variable '<name>'`
- env equals: `command '<path>' requires environment variable '<name>' = '<value>'`
- custom predicate: `command '<path>' failed prerequisite '<predicate-name>'`
- custom predicate that raises: `command '<path>' failed prerequisite '<predicate-name>' with the exception '<name>': <message>`,
  reported with diagnostic code `callback-error` as an internal error with exit
  code 3, not as a failed prerequisite (ADR-0042)

If the definition carries `Failure_Message`, that message is used verbatim.

## 5. SPARK Strategy

### 5.1 SPARK-on surface

The following remain `SPARK_Mode => On`:

- prerequisite type definitions;
- bounded storage and ordering;
- metadata-based evaluation;
- custom predicate handle (`Aclida.CLI.Predicate_Handle`), whose full view is
  in an Off private part;
- execution ordering and short-circuit logic;
- bypass-state handling.

This preserves the project's Gold/Silver split from ADR-0003 and the runtime
view: the decision logic is verifiable even when some data sources are not.

### 5.2 Trusted host-boundary checks

Filesystem and environment inspection are host interactions. Their concrete
implementation SHOULD be isolated behind a tiny helper in the prerequisite
package body (or a leaf helper subpackage) compiled with `SPARK_Mode => Off`.

Only two operations need the trusted boundary:

- `Path_Exists (Path, Expect_Directory)`
- `Environment_Matches (Variable_Name, Expected_Value, Check_Mode)`

All ordering, message selection, and result composition stay in SPARK-visible
code.

### 5.3 Custom predicate contract

`Require_Predicate` keeps the requirement-mandated boolean profile. The
predicate is user code (ADR-0042):

- usage note: a predicate should modify only its parameters and return
  normally. This is guidance for predicate authors, not a premise the proof
  relies on;
- `Aclida.CLI.Predicate_Handle.Callbacks.Evaluate` is a procedure whose
  contract declares `Global => (In_Out => Aclida.CLI.User_Code.World)`, a
  trusted, not proved (boundary B-CB-1): callbacks affect only their
  parameters and World, which excludes library state; the callback's effects
  are not checked;
- the dispatch body is SPARK_Mode Off and is the unanalysed boundary B-CB-1
  (`docs/proof/boundaries.md`, ADR-0042);
- an exception that a predicate propagates is caught at that boundary and
  reported as the `Callback_Raised` outcome, which evaluation returns as an
  internal error (`Exec_Callback_Error`, exit code 3), never as a failed
  prerequisite. The command handler does not run.

Predicates intended for formally analyzed code set `Spark_Compatible => True`
and are expected to be declared `with SPARK_Mode => On` by the application.

## 6. Dependencies

| Dependency | Source | Purpose |
|------------|--------|---------|
| `Aclida.CLI.Context` | Existing | Evaluation input: command path, metadata, execution state, bypass mode. |
| `Aclida.CLI.Command` | Existing | Stores per-command prerequisite chains. |
| `Aclida.CLI.Execution` | Existing | Integrates prerequisite evaluation into lifecycle. |
| `SPARK.Containers.Formal.Vectors` | Existing | Bounded, deterministic prerequisite storage. |
| `String_Types` | Existing (`anystrings`) | All keys, paths, variable names, and messages remain `String_Type`. |
| Ada host environment/file facilities | Standard library, wrapped behind trusted helper | Required only for FUNC-CMD-017 file/env checks. |

No new Alire dependency is needed.

## 7. Error Handling

Prerequisite failures use the same high-level error path as other execution
failures:

1. `Evaluate_Predicate` sets `Evaluation` to an `Evaluation_Result` with `Satisfied = False` for the failing prerequisite.
2. `Execution.Execute_Command` converts that to `Exec_Prerequisite_Error`.
3. The context error message is set to the prerequisite failure message.
4. `Root_Command.Run` prints `Error: <message>` on `stderr` and returns a
   non-zero exit code.

This deliberately does **not** reuse validation failure output (`Validation
failed:`), because prerequisites are execution gating, not parse/validation
diagnostics.

Error categorization rules:

- **validation errors**: malformed or missing command-line values;
- **prerequisite errors**: runtime state does not allow execution;
- **handler errors**: command started and failed during business logic.

Generated failure messages must be deterministic and side-effect free. For file
and environment checks, the evaluator reports only the unmet condition, never a
stack trace or exception text.

## 8. Risks and Open Questions

1. **Middleware timing expansion**  
   Current middleware runs after `On_Pre_Handler`. Supporting prerequisite
   bypass cleanly requires staged middleware. This spec adopts that change, but
   it is the most intrusive part of the design.

2. **Context narrowing compatibility**  
   `Execution_Context` is intentionally being narrowed. Adding typed prerequisite
   state is acceptable because it is execution-control state, not new
   name-based argument access, but the exact record layout should be reviewed
   against `docs/tech-specs/execution-context-narrow.md`.

3. **Filesystem semantics**  
   `exists` is underspecified across symlinks, permission-denied paths, and
   broken links. The implementation should define "exists" as "the stat-like
   probe succeeds and matches the requested file/directory kind".

4. **Environment semantics**  
   For presence checks, empty-string handling must be explicit. This spec treats
   "present but empty" as satisfied for `Environment_Variable_Present`; equality
   checks compare exact value, including empty string.

5. **Custom predicate purity**  
   Aclida can document purity expectations but cannot enforce them for arbitrary
   user callbacks. This is acceptable under FUNC-CMD-021 as long as the
   framework itself remains side-effect free and SPARK-friendly.

6. **Help/documentation exposure**  
   This phase intentionally does not render prerequisites in help output. If
   users need discoverability for prerequisites, a follow-up feature should add
   optional help text derived from the same definitions.

## 9. Framework Survey

### clap

- Relevant artifacts: `existing/frameworks/clap/tests/builder/require.rs`,
  `env.rs`, `default_vals.rs`, `help_env.rs`.
- clap offers strong **declarative relationships** (`requires`, `requires_if`,
  `requires_ifs`, `requires_unless`) and **environment-backed values**
  (`.env(...)`) with `ValueSource` tracking.
- Good precedent for Aclida:
  - declarative builder-style registration;
  - source-aware execution state;
  - default/generated diagnostics.
- Not adopted directly:
  - clap relations are parse-time argument constraints, not a command-level
    pre-execution lifecycle stage;
  - clap has no hook/middleware pipeline equivalent to Aclida's.

### click

- Relevant artifacts: `existing/frameworks/click/src/click/core.py`,
  `src/click/types.py`, `examples/validation/validation.py`,
  `examples/repo/repo.py`.
- Click uses **parameter callbacks**, `envvar` / `auto_envvar_prefix`, and
  `click.Path(exists=True, ...)` to express file/environment preconditions.
- Good precedent for Aclida:
  - built-in file/environment checks are useful ergonomic primitives;
  - context-driven callbacks enable custom runtime gating.
- Not adopted directly:
  - Click's model is parameter-centric and exception-based;
  - failures are raised through exceptions rather than Aclida's Result/error
    path;
  - ordered command-level prerequisite chains are not first-class.

### cobra

- Relevant artifacts: `existing/frameworks/cobra/command.go`,
  `active_help.go`, `args.go`; analysis in `cobra_analysis.md`.
- Cobra's main precedent is **execution ordering**:
  `PersistentPreRunE`/`PreRunE` are executed before `RunE`, and an error stops
  execution.
- Good precedent for Aclida:
  - explicit before-run stage;
  - short-circuit on first returned error;
  - parent/child command lifecycle.
- Not adopted directly:
  - Cobra prerequisites are usually handwritten imperative code in hooks;
  - it does not provide a typed, declarative prerequisite registry;
  - environment/config integration is external (commonly Viper).

### optparse-applicative

- Relevant artifacts: `existing/frameworks/optparse-applicative/src/Options/Applicative/Builder.hs`,
  `Common.hs`, `Extra.hs`, `Applicative.hs`.
- optparse-applicative keeps the parser as **static data** and uses readers like
  `eitherReader` for typed validation.
- Good precedent for Aclida:
  - declarative composition;
  - pure readers and static analysis friendliness;
  - clean separation between parser description and interpreter.
- Not adopted directly:
  - it lacks a mutable execution context and dedicated pre-handler pipeline;
  - command prerequisites beyond parse-time readers are not a first-class API.

### picocli

- Relevant artifacts: `existing/frameworks/picocli/src/main/.../CommandLine.java`,
  `IExecutionStrategy` usages, `ParameterPreprocessorTest.java`,
  `ExampleInterface.java`; analysis in `picocli_analysis.md`.
- Picocli provides strong **execution strategy** and **custom conversion /
  validation hooks** plus rich command metadata.
- Good precedent for Aclida:
  - strategy-based execution customization;
  - declarative command attachment model;
  - clear separation between parse result and execution strategy.
- Not adopted directly:
  - picocli's extension points are reflection- and exception-heavy;
  - there is no built-in ordered prerequisite chain tied to a SPARK-style,
    side-effect-conscious execution context.

### Survey synthesis

Across the five frameworks, two useful patterns recur:

1. **Declarative registration of constraints** (clap, click, picocli).
2. **A dedicated pre-handler execution boundary** that can stop execution early
   (cobra, picocli custom execution strategies).

Aclida's command prerequisites combine these patterns but place them in an
execution engine designed around:

- bounded SPARK-friendly data structures;
- explicit hook and middleware ordering;
- non-exception error propagation;
- command-local declarative registration rather than ad hoc imperative checks.
