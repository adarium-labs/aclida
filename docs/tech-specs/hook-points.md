# Technical Specification: Expanded Hook Points

**Requirements:** FUNC-HOOK-001, FUNC-HOOK-002, FUNC-HOOK-003, FUNC-HOOK-004, FUNC-HOOK-005, FUNC-HOOK-006, FUNC-HOOK-007
**Date:** 2026-05-22
**Status:** Implemented (roadmap HOOK-POINTS done)

## 1. Overview

This specification defines the expansion of Aclida's hook infrastructure from the current binary pre/post-run model to a comprehensive named-hook-point system covering the full command lifecycle. The design closes six identified gaps:

1. No parse-time hooks (before tokenisation)
2. No validation-time hooks (after built-in validation, before handler)
3. Hooks identified by type rather than named lifecycle points
4. No structured result propagation between hooks
5. Middleware chain relies on closure semantics incompatible with whole-program SPARK proof
6. No application-level On_Initialize / On_Finalize guarantees

The design preserves **full backward compatibility**: existing `Register_Pre_Hook`, `Register_Post_Hook`, and `Register_Middleware` APIs continue to function unchanged, mapping internally to the new named-point model.

## 2. Affected Packages

### New Package
- **`Aclida.CLI.Hooks`** (`aclida-cli-hooks.ads`) — Named hook points, hook result types, hook context, registration, and execution.

### Modified Packages (spec-only changes, no `.adb` edits in this phase)
- **`Aclida.CLI.Execution`** (`aclida-cli-execution.ads`)
  - Re-export legacy registration procedures as thin wrappers around `Aclida.CLI.Hooks`.
  - Replace internal `Pre_Hook_Entry`, `Post_Hook_Entry`, and their vectors with unified `Hook_Entry` and `Hook_Vector` from `Aclida.CLI.Hooks`.
  - `Execution_Engine` record gains a single `Hooks : Hook_Vector` field replacing `Pre_Hooks` and `Post_Hooks`.
  - `Middleware_Vector` remains unchanged for backward compatibility.

- **`Aclida.CLI.Context`** (`aclida-cli-context.ads`)
  - Extend `Execution_Phase` enumeration with new lifecycle phases.
  - No new fields in `Execution_Context`; metadata store already sufficient for inter-phase communication.

- **`Aclida.CLI.Commands.Root_Command`** (`aclida-cli-commands-root_command.ads`)
  - `Run` function pipeline extended to invoke new hook points at appropriate lifecycle boundaries.
  - No new public surface; hook registration remains on `Execution_Engine` accessed via `Get_Engine`.

### Unchanged Packages
- `Aclida.CLI.Command` — no changes.
- `Aclida.CLI.Validation` — validation-time hooks are consumers of validation, not modifiers of it.
- `Aclida.CLI.Parsing.*` — parse-time hooks receive raw args before parsing begins; parser itself is untouched.

## 3. Type Design

### 3.1 Hook Point Name Enumeration

```ada
type Hook_Point_Name is
  (On_Initialize,        -- FUNC-HOOK-006: app-level setup, before parsing
   On_Pre_Parse,         -- FUNC-HOOK-001: before tokenisation
   On_Post_Parse,        -- after AST construction, before validation
   On_Validation_Success,-- FUNC-HOOK-002: after validation succeeds
   On_Validation_Failure,-- when validation fails
   On_Command_Not_Found, -- when no command matches input
   On_Parse_Error,       -- when lexer/parser fails
   On_Pre_Handler,       -- replaces Pre_Run_Hook (FUNC-CMD-004)
   On_Post_Handler,      -- replaces Post_Run_Hook (FUNC-CMD-004)
   On_Finalize);         -- FUNC-HOOK-006: guaranteed teardown
```

Rationale: A single enumeration satisfies FUNC-HOOK-003's introspection requirement (`Get_All_Hook_Point_Names` can return an array slice) and provides a stable, discoverable contract for telemetry integrations.

### 3.2 Hook Result

```ada
type Hook_Result is
  (Hook_Continue,      -- proceed to next hook at this point
   Hook_Short_Circuit, -- skip remaining hooks at this point, proceed to next phase
   Hook_Error);        -- abort execution, set error state
```

Rationale: Discriminant-less enumeration, fully SPARK-compatible. Replaces the implicit "set error in context" control flow with an explicit return value.

### 3.3 Hook Context

```ada
--  Scope-limited key-value store for intra-hook-point communication.
--  Automatically cleared between hook points.
type Hook_Context_Entry is record
   Key   : String_Type;
   Value : String_Type;
end record;

function Hook_Context_Equal (Left, Right : Hook_Context_Entry) return Boolean
   is (Left.Key = Right.Key);

package Hook_Context_Vectors is new
   SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Hook_Context_Entry,
      "="          => Hook_Context_Equal);

subtype Hook_Context is Hook_Context_Vectors.Vector;

Max_Hook_Context_Entries : constant := 16;
```

Rationale: Bounded formal container, identical pattern to existing `Metadata_Vector` in `Aclida.CLI.Context`. Satisfies FUNC-HOOK-004's typed, scope-limited data flow without polluting the global `Execution_Context` metadata namespace.

### 3.4 Unified Hook Procedure

```ada
type Hook_Procedure is access procedure
  (Context  : in out Aclida.CLI.Context.Execution_Context;
   Hook_Ctx : in out Hook_Context;
   Result   : out Hook_Result);
```

Rationale: One access type for all named hook points. Old `Pre_Run_Hook` and `Post_Run_Hook` types are retained as subtypes with adapter wrappers that ignore `Hook_Ctx` and map context-mutation semantics to `Hook_Result`.

### 3.5 Hook Entry and Vector

```ada
type Hook_Entry is record
   Hook       : Hook_Procedure;
   Command_Id : Aclida.CLI.Command.Command_Id_Extended; -- No_Command = global
   Priority   : Natural;                                 -- lower = first
   Hook_Point : Hook_Point_Name;
   --  Registration_Order is implicit via vector index for tie-breaking
end record;

function Hooks_Equal (Left, Right : Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority
       and then Left.Command_Id = Right.Command_Id
       and then Left.Hook_Point = Right.Hook_Point);

package Hook_Vectors is new
   SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Hook_Entry,
      "="          => Hooks_Equal);

subtype Hook_Vector is Hook_Vectors.Vector;

Max_Hooks_Per_Point : constant := 16;
Max_Total_Hooks     : constant := 128;  -- 10 points * 16 ≈ 160, capped for SPARK
```

Rationale: A single vector replaces the separate `Pre_Hook_Vector` and `Post_Hook_Vector`. Hooks are filtered by `Hook_Point` at execution time. The `Hooks_Equal` function intentionally ignores the `Hook` access field (as required by SPARK formal vectors when the element contains an access type) and uses priority + command + point for equality.

### 3.6 Hook Point Semantics Descriptor

```ada
type Hook_Point_Category is
  (Lifecycle,  -- stop on Error or Short_Circuit
   Event,      -- invoke all hooks regardless of individual results
   Guaranteed, -- stop only on Error; Short_Circuit treated as Continue
   Finalizer); -- invoke all hooks; an Error never skips or rejects

type Hook_Point_Descriptor is record
   Category        : Hook_Point_Category;
   Runs_On_Error   : Boolean;  -- whether this point fires on error paths
   Receives_Raw_Args : Boolean;-- whether hook receives raw arg vector
end record;
```

Rationale: FUNC-HOOK-007 requires deterministic short-circuit vs. always-run semantics per hook point. A descriptor table (array indexed by `Hook_Point_Name`) provides a single source of truth for the execution engine.

## 4. Interface Design

### 4.1 New Package: Aclida.CLI.Hooks

**Registration (replaces old Execution-level registration):**

```ada
procedure Register_Hook
  (Engine     : in out Aclida.CLI.Execution.Execution_Engine;
   Hook_Point : Hook_Point_Name;
   Hook       : Hook_Procedure;
   Command_Id : Aclida.CLI.Command.Command_Id_Extended;
   Priority   : Natural := 100)
with
  Pre  => Hook /= null
          and then Hook_Count_For_Point (Engine, Hook_Point) < Max_Hooks_Per_Point,
  Post => Hook_Count_For_Point (Engine, Hook_Point)
          = Hook_Count_For_Point (Engine, Hook_Point)'Old + 1;

procedure Register_Global_Hook
  (Engine     : in out Aclida.CLI.Execution.Execution_Engine;
   Hook_Point : Hook_Point_Name;
   Hook       : Hook_Procedure;
   Priority   : Natural := 100)
with
  Pre  => Hook /= null
          and then Hook_Count_For_Point (Engine, Hook_Point) < Max_Hooks_Per_Point;
```

**Execution:**

```ada
type Hook_Outcome is (Outcome_Continue, Outcome_Short_Circuit, Outcome_Error);
type Hook_Scope   is (All_Scopes, Exact_Command_Scope);

procedure Execute_Hooks_At_Point
  (Engine     : Aclida.CLI.Execution.Execution_Engine;
   Hook_Point : Hook_Point_Name;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Context    : in out Aclida.CLI.Context.Execution_Context;
   Outcome    : out Hook_Outcome;
   Error_Msg  : out String_Type;
   Scope      : Hook_Scope := All_Scopes)
with
  Pre => Aclida.CLI.Context.Has_Command (Context);
```

Rationale: `Execute_Hooks_At_Point` is the primitive used by
`Root_Command.Run` and by `Execution.Execute_Command`. It filters the unified
`Hook_Vector` for the given point, iterates the already sorted registrations
(global before per-command at the same priority), and applies the
category-specific short-circuit logic. It reports the effective `Hook_Outcome`
instead of a boolean, so an `Error` is never inferred from message text; a
`Hook_Error` without a context message gets a generic diagnostic naming the
point. One `Hook_Context` is created per call and shared by every hook of the
point. `Exact_Command_Scope` restricts the pass to the hooks of `Command_Id`
(global hooks excluded), which is how the post-resolution `On_Initialize`
dispatch fires only the resolved subcommand's hooks.

**Introspection (FUNC-HOOK-007):**

```ada
function Get_Hook_Point_Count return Natural
   is (Hook_Point_Name'Pos (Hook_Point_Name'Last)
       - Hook_Point_Name'Pos (Hook_Point_Name'First) + 1);

function Get_Hook_Count
  (Engine     : Aclida.CLI.Execution.Execution_Engine;
   Hook_Point : Hook_Point_Name) return Natural;

function Is_Global_Hook_Registered
  (Engine     : Aclida.CLI.Execution.Execution_Engine;
   Hook_Point : Hook_Point_Name;
   Hook       : Hook_Procedure) return Boolean;
```

### 4.2 Backward Compatibility in Aclida.CLI.Execution

The following legacy APIs are **retained as subprogram renames or thin wrappers**:

```ada
--  Legacy profiles are the Hooks package access types
subtype Pre_Run_Hook  is Aclida.CLI.Hooks.Legacy_Pre_Run_Hook;
subtype Post_Run_Hook is Aclida.CLI.Hooks.Legacy_Post_Run_Hook;

--  Legacy registration wrappers append to the named-point registry
procedure Register_Pre_Hook
  (Engine : in out Execution_Engine; ...);   --  On_Pre_Handler entry

procedure Register_Post_Hook
  (Engine : in out Execution_Engine; ...);  --  On_Post_Handler entry
```

Rationale: Existing user code compiles unchanged. The wrappers adapt the
legacy procedure profile into the unified registry at `On_Pre_Handler` /
`On_Post_Handler`, so legacy and named hooks share one priority order. The
adapter keeps the legacy stop rule: a legacy pre hook that sets an error or
requests an exit stops the point (classified by the engine's `Has_Error` /
`Should_Exit` checks), while legacy post hooks always continue.

### 4.3 Hook Execution Pipeline

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         HOOK EXECUTION PIPELINE                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  [Run starts]                                                               │
│       │                                                                      │
│       ▼                                                                      │
│  ┌─────────────┐    Error/Short-Circuit    ┌─────────────┐                  │
│  │On_Initialize│ ─────────────────────────► │  On_Finalize │ ──► [Exit]      │
│  └─────────────┘                           └─────────────┘                  │
│       │ Continue                                                                  │
│       ▼                                                                      │
│  ┌─────────────┐    Error/Short-Circuit    ┌─────────────┐                  │
│  │ On_Pre_Parse│ ─────────────────────────► │  On_Finalize │ ──► [Exit]      │
│  └─────────────┘                           └─────────────┘                  │
│       │ Continue                                                                  │
│       ▼                                                                      │
│  [Lexer → Parser → AST]                                                     │
│       │                                                                      │
│       ▼                                                                      │
│  ┌─────────────┐    Error                  ┌─────────────┐    ┌───────────┐│
│  │On_Post_Parse│ ─────────────────────────► │On_Parse_Error│──►│On_Finalize│─►[Exit]│
│  └─────────────┘    (Event: all fire)       └─────────────┘    └───────────┘│
│       │ Continue                                                                  │
│       ▼                                                                      │
│  [Built-in Validation]                                                      │
│       │                                                                      │
│       ▼                                                                      │
│  ┌─────────────────┐ Error                 ┌─────────────────┐ ┌───────────┐│
│  │On_Validation_Success│ ────────────────► │On_Validation_Failure│─►│On_Finalize│─►[Exit]│
│  └─────────────────┘    (Event: all fire)  └─────────────────┘ └───────────┘│
│       │ Continue                                                                  │
│       ▼                                                                      │
│  ┌─────────────┐    Error/Short-Circuit    ┌─────────────┐                  │
│  │On_Pre_Handler│ ────────────────────────► │  On_Finalize │ ──► [Exit]      │
│  └─────────────┘                           └─────────────┘                  │
│       │ Continue                                                                  │
│       ▼                                                                      │
│  [Middleware chain] ──► [Command Handler] ──► [On_Post_Handler]           │
│       │                                                                      │
│       ▼                                                                      │
│  ┌─────────────┐                                                           │
│  │ On_Finalize  │ ──────────────────────────────────────────────────────► [Exit]│
│  └─────────────┘    (Guaranteed unless On_Initialize short-circuited)       │
│                                                                              │
│  Error paths:                                                                │
│  [Command not found] ──► On_Command_Not_Found (Event: all fire) ──► On_Finalize│
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

Key pipeline rules:
- **On_Initialize** and **On_Finalize** are the only points guaranteed to bracket the entire invocation.
- **Event** points (`On_Parse_Error`, `On_Validation_Failure`, `On_Command_Not_Found`) fire all registered hooks regardless of individual results; the first hook's `Error_Msg` is reported as a warning and the run keeps its exit code.
- **Lifecycle** points stop on `Error` or `Short_Circuit`; a terminating `Short_Circuit` always prints a diagnostic (the hook's message, else a generic one naming the point).
- **Guaranteed** point (`On_Initialize`) stops only on `Error`; `Short_Circuit` is treated as `Continue`.
- **Finalizer** point (`On_Finalize`) fires all registered hooks regardless of individual results; an `Error` is reported as a warning and never skips the remaining finalizer hooks or changes the exit code.

## 5. SPARK Strategy

### 5.1 Provable Components (SPARK_Mode => On)

| Component | SPARK Level | Justification |
|-----------|-------------|---------------|
| `Hook_Point_Name` enumeration | Gold | Pure type, no side effects |
| `Hook_Result` enumeration | Gold | Discriminant-less, pure |
| `Hook_Context` vector operations | Gold | Formal bounded vector, identical pattern to `Metadata_Vector` |
| `Hook_Entry` record | Gold | Scalar + enumeration fields; access type field is allowed in SPARK but its dereference is treated as external |
| `Hook_Vector` sorting/filtering | Gold | Vector indexing, loops with invariants |
| Hook priority ordering logic | Gold | Integer comparison, deterministic tie-breaking by registration index |
| `Hook_Point_Descriptor` table | Gold | Constant lookup table |
| Execution engine state threading | Silver/Gold | Context passed as `in out`; no global mutable state |

### 5.2 GNAT-Only Components (SPARK_Mode => Off or External)

| Component | Reason |
|-----------|--------|
| `Hook_Procedure` invocation | Access-to-subprogram dereference is an external effect in SPARK. The *call* itself must be in `SPARK_Mode => Off` or wrapped in an `pragma Annotate (GNATprove, ...)` external call. |
| `Middleware_Procedure` invocation | Same as above; `Next_Procedure` closure semantics remain unprovable. FUNC-HOOK-005 envisions replacing this with an explicit continuation index in a future refactoring. |
| Adapter wrappers for legacy hooks | Convert old `Pre_Run_Hook` signature to new `Hook_Procedure` signature; involves access type conversion. |

### 5.3 Recommended Boundary

The `Aclida.CLI.Hooks` package itself is `with SPARK_Mode`. Within it, a private helper `Invoke_Hook_Internal` is declared with `SPARK_Mode => Off` and called by the provable `Execute_Hooks_At_Point` procedure. This isolates the unprovable call site while keeping the surrounding control flow (loop invariants, vector bounds, result aggregation) fully provable.

```ada
--  In private part of Aclida.CLI.Hooks
procedure Invoke_Hook_Internal
  (Hook       : Hook_Procedure;
   Context    : in out Aclida.CLI.Context.Execution_Context;
   Hook_Ctx   : in out Hook_Context;
   Result     : out Hook_Result)
with SPARK_Mode => Off;
```

## 6. Dependencies

### New Dependencies
- None. The design uses only existing dependencies (`anystrings`, `SPARK.Containers.Formal`).

### Package Dependency Changes

```
Aclida.CLI.Hooks
   ├─► Aclida.CLI.Context
   ├─► Aclida.CLI.Command
   └─► Aclida.CLI.Execution (for Execution_Engine visibility)

Aclida.CLI.Execution (modified)
   ├─► Aclida.CLI.Hooks (new dependency)
   ├─► Aclida.CLI.Context
   └─► Aclida.CLI.Command

Aclida.CLI.Context (modified)
   └─► (no new dependencies; extends existing enumeration)

Aclida.CLI.Commands.Root_Command (modified)
   └─► Aclida.CLI.Hooks (via Execution_Engine)
```

## 7. Error Handling

### 7.1 Hook Result Mapping

The execution engine maps `Hook_Result` to `Execution_Status` as follows:

| Hook_Result | Lifecycle Point | Action |
|-------------|-----------------|--------|
| `Hook_Continue` | Any | Proceed to next hook |
| `Hook_Short_Circuit` | Lifecycle / Guaranteed / Finalizer | Skip remaining hooks at this point; at a terminating Lifecycle point the run ends and prints a diagnostic. For `On_Initialize`/`On_Finalize`, treated as `Hook_Continue`. |
| `Hook_Error` | Any | Set `Context.State.Phase := Phase_Error`; set `Error_Msg` from `Hook_Ctx` or default; proceed to appropriate error/finalize path. |

### 7.2 Event Point Aggregation

For Event-category points (`On_Parse_Error`, `On_Validation_Failure`, `On_Command_Not_Found`):
- All hooks fire regardless of individual results.
- If any hook returns `Hook_Error`, the aggregated result is error.
- If multiple hooks set error messages, the **last** hook's message wins (deterministic, registration order).
- Event hooks cannot short-circuit; `Short_Circuit` is treated as `Continue`.

### 7.3 Backward Compatibility

Legacy hooks that mutate `Execution_Context` (e.g., call `Set_Error`) are handled by adapter wrappers:
- After the legacy hook returns, the adapter inspects `Context.Has_Error`.
- If error is set, adapter returns `Hook_Error`.
- Otherwise, adapter returns `Hook_Continue`.
- Legacy hooks cannot express `Hook_Short_Circuit`; this is acceptable because the old API had no short-circuit concept.

## 8. Risks and Open Questions

### 8.1 Risks

| Risk | Severity | Mitigation |
|------|----------|------------|
| **Access-to-subprogram in SPARK** | Medium | Isolate in `SPARK_Mode => Off` private helper. Document that whole-program proof of hook *bodies* is out of scope; only the engine pipeline is proven. |
| **Vector capacity exhaustion** | Low | `Max_Total_Hooks = 128` is generous (10 points × 16). Add precondition checks and clear error messages. |
| **Performance of linear scan** | Low | Filtering hooks by point is O(n) over a bounded vector (max 128). Acceptable for CLI startup. No sorting at runtime; registration maintains sorted order via insertion sort. |
| **Breaking existing middleware semantics** | Medium | Keep `Middleware_Procedure` and `Next_Procedure` completely unchanged. Middleware is *not* migrated to the named-hook model in this phase. |
| **Tie-breaking ambiguity** | Low | Global hooks execute before per-command hooks at the same priority (FUNC-HOOK-007). Within same scope, registration order breaks ties. Document explicitly. |

### 8.2 Open Questions for Human Review

1. **Should `On_Finalize` run if `On_Initialize` short-circuits?**
   FUNC-HOOK-006 says "On_Finalize hooks SHALL be guaranteed to run unless On_Initialize short-circuits the entire execution." The pipeline diagram above respects this, but is this the desired semantics? Some frameworks (e.g., Python `atexit`) run finalizers regardless.

2. **Should middleware be modeled as a named hook point?**
   This spec leaves middleware untouched for backward compatibility. A future phase could introduce `On_Middleware` as a named point and deprecate `Middleware_Procedure`.

3. **Should parse-time hooks receive the raw argument vector as `String_Type_Array` or as a mutable reference?**
   FUNC-HOOK-001 says hooks "MAY modify the argument vector." The current design passes `Execution_Context` (which does not hold raw args). We need either: (a) add a `Raw_Arguments` field to `Execution_Context`, or (b) pass raw args as a separate `in out` parameter to `On_Pre_Parse` hooks. Option (b) is cleaner but changes the unified `Hook_Procedure` signature for *all* hooks. Recommendation: use a dedicated `Parse_Time_Hook_Procedure` subtype for `On_Pre_Parse` only.

4. **Hook_Context key namespace collision?**
   Multiple hooks at the same point may use the same key. Recommendation: last-write-wins (deterministic, registration order). Document this behavior.

5. **Should `Execution_Phase` be extended or should hook points be tracked separately?**
   Extending `Execution_Phase` is simplest but couples phase tracking to hook points. A separate `Current_Hook_Point` field in `Execution_State` could decouple them. Recommendation: extend `Execution_Phase` for now; it already tracks execution boundaries.

## 9. Framework Survey

### 9.1 Cobra (Go)

**Model:** Cobra defines four hook fields directly on the `Command` struct:

```go
type Command struct {
    PersistentPreRun func(cmd *Command, args []string)
    PreRun           func(cmd *Command, args []string)
    Run              func(cmd *Command, args []string)
    PostRun          func(cmd *Command, args []string)
    PersistentPostRun func(cmd *Command, args []string)
}
```

**Execution order:** `PersistentPreRun` → `PreRun` → `Run` → `PostRun` → `PersistentPostRun`. Persistent hooks are inherited by children unless overridden.

**Application-level hooks:** `cobra.OnInitialize(...func())` and `cobra.OnFinalize(...func())` register global initializer/finalizer slices executed at the start/end of `Execute()`.

**Comparison to Aclida:**
- Cobra's persistent/non-persistent distinction maps to Aclida's global vs. per-command registration scope.
- Cobra has no parse-time or validation-time hooks; Aclida's `On_Pre_Parse` and `On_Validation_Success` fill this gap.
- Cobra hooks mutate the `Command` object and return no value; Aclida introduces `Hook_Result` for explicit control flow.
- Cobra's `OnFinalize` is not guaranteed on panic paths; Aclida's `On_Finalize` is guaranteed on all paths except `On_Initialize` short-circuit.

### 9.2 Click (Python)

**Model:** Click uses a context-centric pipeline with parameter callbacks and result callbacks.

```python
@click.option('--version', is_flag=True, is_eager=True, callback=print_version)
def cli():
    pass

@cli.result_callback()
def process_result(result, **kwargs):
    pass
```

**Key patterns:**
- **Eager parameters:** `is_eager=True` causes the parameter's callback to fire before non-eager parameters. This is Click's closest equivalent to parse-time hooks; Aclida's `On_Pre_Parse` generalises this to all hooks, not just parameter callbacks.
- **Result callbacks:** `Group.result_callback()` collects return values from all subcommands in a chained group and processes them after the chain completes. This inspired Aclida's `Hook_Context` scope-limited data flow.
- **Context closing:** `ctx.call_on_close` registers cleanup functions guaranteed to run when the context tears down. This directly inspired Aclida's `On_Finalize` guarantee.

**Comparison to Aclida:**
- Click's eager parameters are parameter-level; Aclida's `On_Pre_Parse` is application-level and receives the raw argument vector.
- Click has no named hook point enumeration; callbacks are attached to individual parameters or groups.
- Click's `result_callback` passes data between subcommands; Aclida's `Hook_Context` passes data between hooks at the *same* point.

### 9.3 Picocli (Java)

**Model:** Picocli uses strategy and handler interfaces for execution interception.

```java
public interface IExecutionStrategy {
    int execute(ParseResult parseResult)
        throws ExecutionException, ParameterException;
}

public interface IExecutionExceptionHandler {
    int handleExecutionException(Exception ex,
        CommandLine commandLine, ParseResult parseResult)
        throws Exception;
}

public interface IParameterPreprocessor {
    boolean preprocess(Stack<String> args, CommandSpec commandSpec,
        ArgSpec argSpec, Map<String, Object> info);
}
```

**Key patterns:**
- **IExecutionStrategy:** Replaces the entire command invocation logic. Aclida's named hook points decompose this monolithic strategy into discrete, composable lifecycle events.
- **IExecutionExceptionHandler:** Catches exceptions during handler execution. Aclida's `On_Parse_Error`, `On_Validation_Failure`, and `On_Command_Not_Found` provide finer-grained error interception.
- **IParameterPreprocessor:** Intercepts arguments *before* the parser processes them, allowing mutation of the argument stack. Return `true` to consume the parameter, `false` to let picocli handle it. This is the direct inspiration for Aclida's `On_Pre_Parse` hooks.

**Comparison to Aclida:**
- Picocli's interfaces are single-point-of-entry (one strategy, one exception handler per command line). Aclida's named points allow multiple hooks per point with priority ordering.
- Picocli's `IParameterPreprocessor` operates at the parameter level; Aclida's `On_Pre_Parse` operates at the application level.
- Picocli uses exceptions for control flow (`ParameterException`, `ExecutionException`); Aclida uses the `Hook_Result` enumeration (no exceptions in library code per project conventions).

### 9.4 Summary Comparison Table

| Feature | Cobra | Click | Picocli | Aclida (Proposed) |
|---------|-------|-------|---------|-------------------|
| Parse-time interception | ❌ | ⚡ (eager params) | ✅ (`IParameterPreprocessor`) | ✅ (`On_Pre_Parse`) |
| Validation-time hooks | ❌ | ❌ | ❌ | ✅ (`On_Validation_Success`) |
| Named hook points | ❌ | ❌ | ❌ | ✅ (`Hook_Point_Name`) |
| Explicit hook result | ❌ | ❌ | ❌ | ✅ (`Hook_Result`) |
| Scope-limited hook data | ❌ | ⚡ (`result_callback`) | ❌ | ✅ (`Hook_Context`) |
| Global init/finalize | ✅ (`OnInitialize`) | ⚡ (`call_on_close`) | ❌ | ✅ (`On_Initialize`/`On_Finalize`) |
| Multiple hooks per point | ❌ (one field) | ❌ (one callback) | ❌ (one handler) | ✅ (priority vector) |
| SPARK-compatible design | N/A | N/A | N/A | ✅ (bounded vectors, explicit results) |

---

*End of Technical Specification*
