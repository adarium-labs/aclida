# FUNC-PARSE-005: Conflict Resolution Strategy -- Technical Specification

**Status:** Implemented (roadmap CONFLICT-RESOLUTION done)
**Priority:** Should
**Date:** 2026-03-24
**ADR:** [0004-local-priority-conflict-resolution](../adr/0004-local-priority-conflict-resolution.md)

## 1. Overview

When the same option name is defined at multiple levels of the command hierarchy (root, parent, subcommand), a "conflict" arises: which value should `Get_Option` return? FUNC-PARSE-005 introduces a configurable conflict resolution strategy that determines the answer.

The framework SHALL default to **local priority** (subcommand overrides parent/global) and provide three alternative strategies: global priority, merge, and strict error. The strategy is configured once on the root command and applies to all option lookups.

Additionally, the framework SHALL expose **level-aware accessors** (`Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain`) on the execution context, allowing handlers to bypass the configured strategy and inspect values at specific hierarchy levels.

### Terminology

- **Local option**: An option defined on the command currently being executed (the leaf of the resolved command path).
- **Parent option**: An option defined on the immediate parent command of the executing command.
- **Root option**: An option defined on the root command.
- **Global option**: An option with `Scope = Scope_Global` (FUNC-PARSE-013), which propagates its definition to all subcommands.
- **Conflict**: Two or more commands in the resolved path define an option with the same long name (or matching short name), and the user provides that option on the command line.

## 2. Current Behavior

### 2.1 Option Registration

Options are currently registered only on the root command via `Root_Command.Add_Flag` and `Root_Command.Add_Option`. These procedures store `Argument_Access` references in `Root_Command.Custom_Args`. There is no mechanism for subcommands to register their own options independently of the root.

Each `Command` record contains an `Options : Par.Option_Vector` field (basic `Option_Def` records for the parser), but in practice this field is only populated with definitions needed for `Parse_With_Options` -- it is not used for hierarchical option storage.

### 2.2 Option Parsing in Run()

In `Root_Command.Run()` (lines 1788-1939 of `aclida-cli-commands-root_command.adb`), after parsing and command resolution, the framework iterates over all AST nodes (flags and options) and:

1. Resolves short names to long names by searching `Root_Cmd.Custom_Args`.
2. Creates `Extended_Option` instances with `Set_Present` / `Add_Value`.
3. Appends each option to a **flat** `Ctx.Options` vector via `Ctx.Add_Option`.

There is no tagging of which command level an option came from. All parsed options are placed in a single flat vector on the `Execution_Context`.

### 2.3 Hierarchical Accessor Stubs

`Aclida.CLI.Command.Options` already declares level-aware accessor signatures (lines 456-476 of `aclida-cli-command-options.ads`):

- `Get_Option` -- currently delegates to `Get_Local_Option` (stub, ignores registry/hierarchy).
- `Get_Local_Option` -- searches the flat options vector by name.
- `Get_Parent_Option` -- always returns `No_Option_Found` (stub).
- `Get_Root_Option` -- delegates to `Get_Local_Option` (stub).
- `Get_Option_Chain` -- returns values from the flat vector only (stub).

These stubs were placed in anticipation of this feature. They compile and link but do not provide hierarchical behavior.

### 2.4 Scope_Global Mechanism (FUNC-PARSE-013)

The `Option_Scope` enumeration (`Scope_Local`, `Scope_Global`) and `Is_Global` accessor exist on `Extended_Option`. A `Get_Global_Options` collection filter is available. However, global propagation is not yet wired into the parsing pipeline -- global options are not automatically injected into subcommand parser definitions. This feature builds on top of `Scope_Global` by defining what happens when a global option *and* a local option share the same name.

### 2.5 Summary of Current Gaps

| Capability | Current State | Needed for FUNC-PARSE-005 |
|---|---|---|
| Per-command option registration | Root only | Each command in path |
| Option origin tracking | None | Tag each parsed option with source Command_Id |
| Strategy configuration | None | `Conflict_Strategy` on Root_Command |
| `Get_Option` with strategy | Flat search | Strategy-aware hierarchical search |
| `Get_Parent_Option` | Stub (returns nothing) | Walk to parent command's options |
| `Get_Root_Option` | Stub (flat search) | Search root command's options specifically |
| `Get_Option_Chain` | Stub (flat values) | Collect values from all levels |
| Level-aware context accessors | Not on context | Expose on `Execution_Context` |

## 3. Design

### 3.1 New Types

Add to `Aclida.CLI.Command.Options`:

```ada
--  Strategy for resolving option conflicts when the same option name
--  appears at multiple levels of the command hierarchy.
--  @relation(FUNC-PARSE-005)
type Conflict_Strategy is
  (Local_Priority,   --  Default: local (subcommand) overrides parent/root
   Global_Priority,  --  Parent/root overrides local
   Strict_Error,     --  Raise error on any conflict
   Merge_Values);    --  Combine values into list (see 3.4.4)
```

Add a tagged origin field to `Extended_Option`:

```ada
type Extended_Option is record
   --  ... existing fields ...

   --  Origin tracking: which command defined/parsed this option
   --  Set during option resolution in Run().
   --  No_Command means "unknown origin" (backward compat).
   --  @relation(FUNC-PARSE-005)
   Origin_Command_Id : Command_Id_Extended := No_Command;
end record;
```

### 3.2 Option Origin Tracking

#### Problem

The current `Execution_Context.Options` vector is flat: all parsed options are appended without recording which command in the resolved path they belong to. To implement conflict resolution, the framework must know the origin of each option.

#### Solution

During option resolution in `Run()` (Step 7.4), after resolving an AST flag/option node against registered arguments, set the `Origin_Command_Id` field on the `Extended_Option` before appending it to the context:

```ada
Ext_Opt.Origin_Command_Id := Command_Id_Extended (Resolved_Cmd_Id);
Ctx.Add_Option (Context, Ext_Opt);
```

For global options inherited from a parent, the `Origin_Command_Id` is the **defining** command (the one that registered the option), not the subcommand where the user typed it. This ensures level-aware accessors correctly attribute the value.

#### Per-Command Option Definitions

Currently, only the root command registers options (via `Custom_Args`). To support per-subcommand options (needed for conflicts to exist), the `Add_Flag` and `Add_Option` procedures must be extended to accept a `Command_Id` target:

```ada
--  Add a flag to a specific command in the hierarchy.
--  @relation(FUNC-PARSE-005)
procedure Add_Flag
  (Root       : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Flag       : Aclida.CLI.Arguments.Flag_Access);

--  Add an option to a specific command in the hierarchy.
--  Accepts any Argument_Access, including typed constrained options
--  from generic packages (Integers, Enumerations, Floats, etc.).
--  @relation(FUNC-PARSE-005)
procedure Add_Option
  (Root       : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Opt        : Aclida.CLI.Arguments.Argument_Access);
```

**Why this works with typed options:** The constrained generic packages (`Aclida.CLI.Types.Constrained.Integers`, `.Enumerations`, `.Floats`, `.Fixed_Point`, `.Modular`) all return `Argument_Access` from their `Create_Option` factory functions. Since `Add_Option` accepts `Argument_Access`, typed options can be registered on any command level without any special API:

```ada
--  Example: typed Integer option on a subcommand
Port_Option : Argument_Access := Port_Args.Create_Option
  (Long_Name => To_String_Type ("port"), Short_Name => 'p', Default => 8080);

Root.Add_Option (App, Serve_Id, Port_Option);  --  On subcommand "serve"

--  Example: typed Enum option on a subcommand
Level_Option : Argument_Access := Log_Args.Create_Option
  (Long_Name => To_String_Type ("log-level"), Default => Info);

Root.Add_Option (App, Serve_Id, Level_Option);  --  On subcommand "serve"

--  Example: plain String_Type option on a subcommand
Output_Option : Argument_Access := Args.New_Option
  (Long_Name => To_String_Type ("output"), Short_Name => 'o',
   Description => To_String_Type ("Output file"));

Root.Add_Option (App, Build_Id, Output_Option);  --  On subcommand "build"

--  Example: flag on a subcommand
Dry_Run_Flag : Flag_Access := Args.New_Flag
  (Long_Name => To_String_Type ("dry-run"),
   Description => To_String_Type ("Preview without executing"));

Root.Add_Flag (App, Deploy_Id, Dry_Run_Flag);   --  On subcommand "deploy"
```

This requires extending `Custom_Args_Record` to track which command owns each argument:

```ada
type Custom_Arg_Entry is record
   Arg        : Aclida.CLI.Arguments.Argument_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
end record;

type Custom_Arg_Array is array (Positive range <>) of Custom_Arg_Entry;

type Custom_Args_Record is record
   Args  : Custom_Arg_Array (1 .. Max_Custom_Args);
   Count : Natural := 0;
end record;
```

The existing `Add_Flag(Root, Flag)` and `Add_Option(Root, Opt)` overloads continue to work as sugar — they default `Command_Id` to `Root_Cmd.Root_Id`.

### 3.3 API Changes

#### 3.3.1 Strategy Configuration on Root_Command

Add to `Root_Command` private record:

```ada
--  Conflict resolution strategy (default: Local_Priority)
--  @relation(FUNC-PARSE-005)
Conflict : Aclida.CLI.Command.Options.Conflict_Strategy :=
  Aclida.CLI.Command.Options.Local_Priority;
```

Add public API in `aclida-cli-commands-root_command.ads`:

```ada
--  Set the conflict resolution strategy for option name collisions.
--  Applies to all Get_Option calls on the execution context.
--  Default: Local_Priority (subcommand overrides parent).
--  @relation(FUNC-PARSE-005)
--
--  @param Root The root command
--  @param Strategy The conflict resolution strategy
procedure Set_Conflict_Strategy
  (Root     : Root_Command_Access;
   Strategy : Aclida.CLI.Command.Options.Conflict_Strategy);

--  Get the current conflict resolution strategy.
--  @relation(FUNC-PARSE-005)
--
--  @param Root The root command
--  @return The configured conflict strategy
function Get_Conflict_Strategy
  (Root : Root_Command_Access)
   return Aclida.CLI.Command.Options.Conflict_Strategy;
```

#### 3.3.2 Level-Aware Accessors on Execution_Context

Add to `Aclida.CLI.Context` (public spec):

```ada
--  Get option using the configured conflict resolution strategy.
--  Searches the command hierarchy according to the active strategy.
--  @relation(FUNC-PARSE-005)
--
--  @param Ctx The execution context
--  @param Name Option name (short or long)
--  @param Strategy The conflict resolution strategy to apply
--  @return Option_Result with the resolved value
function Get_Option
  (Ctx      : Execution_Context;
   Name     : String_Type;
   Strategy : Aclida.CLI.Command.Options.Conflict_Strategy)
   return Option_Result;

--  Get option from the local (leaf) command only.
--  Ignores options from parent commands.
--  @relation(FUNC-PARSE-005)
--
--  @param Ctx The execution context
--  @param Name Option name (short or long)
--  @return Option_Result with value if found at local level
function Get_Local_Option
  (Ctx  : Execution_Context;
   Name : String_Type)
   return Option_Result;

--  Get option from the immediate parent command only.
--  @relation(FUNC-PARSE-005)
--
--  @param Ctx The execution context
--  @param Name Option name (short or long)
--  @return Option_Result with value if found at parent level
function Get_Parent_Option
  (Ctx  : Execution_Context;
   Name : String_Type)
   return Option_Result;

--  Get option from the root command only.
--  @relation(FUNC-PARSE-005)
--
--  @param Ctx The execution context
--  @param Name Option name (short or long)
--  @return Option_Result with value if found at root level
function Get_Root_Option
  (Ctx  : Execution_Context;
   Name : String_Type)
   return Option_Result;

--  Get all values for an option from every level in the command path,
--  ordered from root to leaf. Useful for merge scenarios or debugging.
--  @relation(FUNC-PARSE-005)
--
--  @param Ctx The execution context
--  @param Name Option name (short or long)
--  @return Value vector containing all values from root to leaf
function Get_Option_Chain
  (Ctx  : Execution_Context;
   Name : String_Type)
   return Opt.Value_Vector;
```

The existing `Get_Option(Ctx, Name)` (no strategy parameter) continues to work. It uses the strategy stored in the context (set during `Run()`). A new field is added to `Execution_Context`:

```ada
type Execution_Context is record
   --  ... existing fields ...

   --  Conflict resolution strategy (copied from Root_Command at Run time)
   --  @relation(FUNC-PARSE-005)
   Conflict_Strategy : Opt.Conflict_Strategy := Opt.Local_Priority;
end record;
```

### 3.4 Resolution Logic

#### 3.4.1 Local_Priority (Default)

When `Get_Option(Ctx, Name)` is called:

1. Search `Ctx.Options` for entries where `Origin_Command_Id` matches the leaf command (`Ctx.Command_Id`). If found, return that value.
2. Walk up the command path from leaf to root. For each level, search for entries with matching `Origin_Command_Id`. Return the first match.
3. If no match at any level, return `No_Option`.

This means the most specific (deepest) command wins.

#### 3.4.2 Global_Priority

Reverse of local priority:

1. Search from root toward leaf.
2. Return the first match found (root wins over intermediate, intermediate wins over leaf).

#### 3.4.3 Strict_Error

1. Collect all matches across all levels.
2. If exactly one match exists, return it.
3. If more than one match exists (same option name, different `Origin_Command_Id` values), set an error on the context:
   ```
   Error: Option '--verbose' is defined at conflicting levels: root, serve
   ```
4. Return `No_Option` with the error flag.

In practice, the error is best raised during option population in `Run()` (Step 7.4), not lazily at `Get_Option` time. This gives the user a clear error message before the handler runs.

**Detection during Run():** After populating all options in the context, scan for duplicate option names with different `Origin_Command_Id` values. If any are found and the strategy is `Strict_Error`, report the conflict and exit with `Exit_Usage_Error`.

#### 3.4.4 Merge_Values

Combine all values from root to leaf:

1. Collect values from all levels, ordered root-first, leaf-last.
2. For **multi-value options** (`Option_Multiple`): concatenate all value lists into one.
3. For **single-value options** (`Option_Single`): last value wins (leaf value), but all values are available via `Get_Option_Chain`.
4. For **flags**: last value wins. A flag set at root and also at leaf means leaf state prevails. All states available via `Get_Option_Chain`.

The merged result for `Get_Option` returns:
- For multi-value: the first value from the combined list (consistent with current single-value accessor behavior). Use `Get_Option_Values` or `Get_Option_Chain` for the full list.
- For single-value/flag: the leaf value (effectively same as Local_Priority for the primary accessor, but `Get_Option_Chain` returns all levels).

### 3.5 Integration Points

#### 3.5.1 Run() Changes

In `Root_Command.Run()`, the following modifications are needed:

1. **Copy strategy to context** (after creating the context, before option population):
   ```ada
   Context.Conflict_Strategy := Root_Cmd.Conflict;
   ```

2. **Build per-command parser definitions** (Step 4 expansion): Currently, parser definitions are built only from `Root_Cmd.Custom_Args`. With per-command option registration, definitions must include options from the resolved command and its ancestors. For each command in the resolved path:
   - Collect its registered options.
   - Build parser definitions that include options from all levels.
   - Global (`Scope_Global`) options from ancestors are automatically included.

3. **Tag parsed options with origin** (Step 7.4 expansion): When iterating AST nodes, determine which command in the path "owns" each parsed option by checking registered definitions per command. Set `Origin_Command_Id` accordingly.

4. **Strict_Error conflict detection** (new Step 7.4.2): After populating all options, if `Conflict_Strategy = Strict_Error`, scan for duplicates and report errors.

#### 3.5.2 Parser Interaction

The parser itself (`Parse_With_Options`) does not change. It continues to accept a flat `Option_Vector` of definitions and produces a flat AST. The conflict resolution logic operates **after** parsing, during option population in `Run()`. The parser only needs to know that an option is valid -- it does not need to know at which hierarchy level it was defined.

#### 3.5.3 Help System

The help generator (`Aclida.CLI.Help`) should display options grouped by origin when a subcommand has both local and inherited options:

```
Options:
  -v, --verbose   Enable verbose output

Global Options:
  -q, --quiet     Suppress output
```

This is an enhancement to FUNC-HELP but is not strictly required for FUNC-PARSE-005. The help system already has access to `Option_Scope` (`Scope_Global`) for grouping.

#### 3.5.4 Validation

Option relationship constraints (`FUNC-VAL-003`) operate on the flat `Ctx.Options` vector. After conflict resolution populates the context, the existing validation pipeline works unchanged: it sees the resolved set of options. No changes needed to `Aclida.CLI.Validation`.

If `Strict_Error` detects a conflict, validation is skipped (the error exits before the handler runs, same pattern as current parse errors).

## 4. File Changes

### New Files

None. All changes are additions to existing packages.

### Modified Files

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-command-options.ads` | Add `Conflict_Strategy` enum. Add `Origin_Command_Id` field to `Extended_Option`. |
| `libs/cli/src/aclida-cli-command-options.adb` | Implement `Get_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain` using `Origin_Command_Id` and command path traversal instead of stubs. |
| `libs/cli/src/aclida-cli-context.ads` | Add `Conflict_Strategy` field to `Execution_Context`. Add `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain` to public API. Add overloaded `Get_Option` with strategy parameter. |
| `libs/cli/src/aclida-cli-context.adb` | Implement level-aware accessors by filtering `Ctx.Options` on `Origin_Command_Id` and walking `Ctx.Command_Path`. |
| `libs/cli/src/aclida-cli-commands-root_command.ads` | Add `Set_Conflict_Strategy` / `Get_Conflict_Strategy`. Add per-command `Add_Flag` / `Add_Option` overloads. Add `Conflict` field to private `Root_Command` record. Modify `Custom_Args_Record` to include `Command_Id`. |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | Copy strategy to context in `Run()`. Build per-command parser definitions. Tag parsed options with `Origin_Command_Id`. Add `Strict_Error` conflict detection pass. |
| `libs/cli/tests/src/` | New test cases for each strategy and level-aware accessors. |

## 5. SPARK Considerations

### 5.1 New Types

- `Conflict_Strategy` is an enumeration -- fully SPARK-compatible, no issues.
- `Origin_Command_Id` is a `Command_Id_Extended` (subtype of `Natural`) -- SPARK-compatible.

### 5.2 Level-Aware Accessors

The new context accessors (`Get_Local_Option`, `Get_Parent_Option`, etc.) filter the existing `Ctx.Options` vector using `Origin_Command_Id` and iterate over `Ctx.Command_Path`. Both are bounded SPARK formal vectors. All operations are within existing proof obligation patterns.

Preconditions for `Get_Parent_Option`:
```ada
Pre => Get_Path_Depth (Ctx) >= 2
```

This ensures a parent exists. If the path has only the root, `Get_Parent_Option` returns `No_Option`.

### 5.3 Strategy-Dependent Behavior

The strategy-aware `Get_Option` dispatches on `Conflict_Strategy`, which is a simple case statement. Each branch performs bounded iteration over the options vector and command path -- no recursion, no heap allocation, no access types.

### 5.4 Strict_Error Detection

The conflict detection pass iterates over `Ctx.Options` looking for duplicate names with different origins. This is O(n^2) but bounded by `Max_Options` (64). No SPARK issues.

### 5.5 Per-Command Args Storage

The expanded `Custom_Args_Record` adds a `Command_Id` field to each entry. This is a scalar and does not affect SPARK provability. The `Argument_Access` field already requires `SPARK_Mode => Off` for storage, consistent with the current design.

## 6. Risks & Open Questions

### 6.1 Per-Subcommand Option Registration API

**Risk:** The current API only supports `Add_Flag(Root, Flag)` on the root command. Adding per-subcommand options (`Add_Flag(Root, Cmd_Id, Flag)`) is a prerequisite for conflicts to arise organically.

**Mitigation:** This is straightforward to implement. The existing `Add_Subcommand` already returns a `Command_Id` that callers can use. Since all typed constrained options (`Integers.Create_Option`, `Enumerations.Create_Option`, etc.) return `Argument_Access`, the per-command `Add_Option(Root, Cmd_Id, Opt)` overload automatically supports typed options, plain `String_Type` options (`Args.New_Option`), and flags (`Args.New_Flag`) at any command level — no changes to the type hierarchy needed.

### 6.2 Parser Definition Assembly

**Risk:** Building parser definitions from multiple command levels increases complexity in `Run()`. The parser needs to see all valid options across the hierarchy to avoid false "Unknown option" errors.

**Mitigation:** Assemble definitions by walking the resolved command path and collecting options from each level. Duplicates in the parser definition list are harmless (the parser just matches; it does not enforce uniqueness).

### 6.3 Merge Semantics for Flags

**Open question:** What does "merge" mean for boolean flags? If `--verbose` is set at root and `--no-verbose` at the subcommand level:
- Should merge produce `[True, False]` in the chain?
- Should the effective value be the last one (leaf)?

**Decision (confirmed):** For flags under `Merge_Values`, the effective value (`Get_Flag`) is the leaf value (same as `Local_Priority`). `Get_Option_Chain` returns all states for debugging. This avoids surprising behavior while still exposing the full picture.

### 6.4 Backward Compatibility

**Risk:** Adding `Origin_Command_Id` to `Extended_Option` changes the record layout. Any code that creates `Extended_Option` aggregates will need updating.

**Mitigation:** The new field has a default value (`No_Command`), so existing named-aggregate constructors (`Make_Flag`, `Make_Option`, etc.) continue to work without modification. Only the `No_Option_Found` constant aggregate in the private section needs updating.

### 6.5 Strategy per Command (Future)

**Open question:** Should the strategy be configurable per-command (not just globally on root)?

**Decision (confirmed):** No. A single strategy on the root command is sufficient for v1. Per-command strategies will only be added if the community requests it.

### 6.6 Interaction with Unknown Parameter Modes

When `Unknown_Parameter_Mode = Mode_Permissive` or `Mode_Collector`, unknown options bypass the parser. They do not participate in conflict resolution (they have no registered definition to conflict with). No special handling needed.
