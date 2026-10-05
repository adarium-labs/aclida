# FUNC-PARSE-007: Unknown Parameter Handling -- Technical Specification

**Status:** Draft
**Priority:** Should
**Date:** 2026-03-22

## 1. Overview

This specification introduces configurable handling of unknown parameters (options and flags) in the Aclida CLI framework. Currently, unknown options always produce an error and abort parsing. FUNC-PARSE-007 adds three modes that control what happens when the parser encounters an option or flag not registered on the target command:

- **Strict** (default): error on unknown -- current behavior, preserved as the default.
- **Permissive**: silently skip unknown options and continue parsing.
- **Collector**: store unknown options (with their values) in a collection accessible to the handler, and continue parsing.

The mode is configurable per-command: it is set on the root command and inherited by subcommands unless explicitly overridden on a specific subcommand.

## 2. Current Behavior

Unknown options are rejected by `Parse_With_Options` in `aclida-cli-parsing-parser.adb` (lines 384-389):

```ada
--  Unknown option - report error
Result.Status := Parse_Error;
Result.Error_Message := To_String_Type ("Unknown option: ") & Token_Value;
Result.Error_Position := Natural (Context.Current_Index);
return Result;
```

In `Root_Command.Run()` (lines 1642-1669 of `aclida-cli-commands-root_command.adb`), the parse error is intercepted, and if the error message starts with `"Unknown option: "`, the framework extracts the option name, runs typo suggestion via `Aclida.CLI.Suggestions`, and prints a user-friendly error like:

```
Error: Unknown option 'vrebose'. Did you mean 'verbose'?
```

There is no mechanism to ignore or collect unknown options. The parser exits immediately upon encountering the first unknown.

## 3. Design

### 3.1 New Types

A new enumeration type is added to `Aclida.CLI.Parsing.Parser`:

```ada
--  Determines parser behavior when encountering an unregistered option/flag.
--  @relation(FUNC-PARSE-007)
type Unknown_Parameter_Mode is
  (Mode_Strict,     --  Error on unknown (default, current behavior)
   Mode_Permissive, --  Silently ignore unknown options
   Mode_Collector);  --  Store unknown options for later retrieval
```

A new record type holds a collected unknown parameter:

```ada
--  A single unknown parameter captured in Collector mode.
type Unknown_Parameter is record
   Name     : String_Type;   --  Option name (without leading dashes)
   Value    : String_Type;   --  Associated value (Empty_String if flag)
   Is_Long  : Boolean;       --  True if --long-form, False if -x short
   Position : Natural;       --  Token index where it appeared
end record;
```

A bounded vector stores collected unknowns:

```ada
Max_Unknown_Parameters : constant := 64;

function Unknown_Params_Equal (Left, Right : Unknown_Parameter) return Boolean;

package Unknown_Parameter_Vectors is new
  SPARK.Containers.Formal.Vectors
    (Index_Type   => Positive,
     Element_Type => Unknown_Parameter,
     "="          => Unknown_Params_Equal);

subtype Unknown_Parameter_Vector is Unknown_Parameter_Vectors.Vector;
```

### 3.2 API Changes

#### 3.2.1 Setting the Mode (on Root_Command)

Two new procedures are added to `Aclida.CLI.Commands.Root_Command`:

```ada
--  Set the unknown parameter handling mode for the root command.
--  This mode is inherited by all subcommands unless overridden.
--
--  @param Root The root command
--  @param Mode The unknown parameter mode to use
procedure Set_Unknown_Parameter_Mode
  (Root : Root_Command_Access;
   Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);

--  Get the unknown parameter handling mode for the root command.
--
--  @param Root The root command
--  @return The current unknown parameter mode
function Get_Unknown_Parameter_Mode
  (Root : Root_Command_Access)
   return Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode;
```

#### 3.2.2 Per-Command Override (on Command)

A new field and accessors are added to `Aclida.CLI.Command.Command`:

```ada
--  In the Command record:
Unknown_Mode          : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode;
Unknown_Mode_Override : Boolean;  --  True if explicitly set on this command
```

Both fields default to `Mode_Strict` and `False` respectively in `Make_Command` and `Make_Root_Command`.

New procedures on `Root_Command` to set per-subcommand overrides:

```ada
--  Override the unknown parameter mode for a specific subcommand.
--  This overrides the root-level default for this command only.
--
--  @param Root The root command (provides registry access)
--  @param Command_Id The command to override
--  @param Mode The unknown parameter mode for this command
procedure Set_Unknown_Parameter_Mode
  (Root       : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Mode       : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);
```

#### 3.2.3 Accessing Collected Unknowns (on Execution_Context)

New accessors are added to `Aclida.CLI.Context`:

```ada
--  Get the number of unknown parameters collected during parsing.
--  Returns 0 unless the command uses Collector mode.
function Unknown_Parameter_Count
  (Ctx : Execution_Context) return Natural;

--  Get unknown parameter by index (1-based).
--  @param Ctx The execution context
--  @param Index The 1-based index
--  @return The unknown parameter record
function Get_Unknown_Parameter
  (Ctx   : Execution_Context;
   Index : Positive) return Aclida.CLI.Parsing.Parser.Unknown_Parameter
with Pre => Index <= Unknown_Parameter_Count (Ctx);

--  Check if any unknown parameters were collected.
function Has_Unknown_Parameters
  (Ctx : Execution_Context) return Boolean;
```

A new field is added to the `Execution_Context` record:

```ada
--  Unknown parameters collected in Collector mode
Unknown_Params : Par.Unknown_Parameter_Vector (Par.Max_Unknown_Parameters);
```

A modification procedure for the parser/runner to populate the context:

```ada
--  Add an unknown parameter to the context (called by Run during parsing).
procedure Add_Unknown_Parameter
  (Ctx   : in out Execution_Context;
   Param : Aclida.CLI.Parsing.Parser.Unknown_Parameter)
with Pre => Unknown_Parameter_Count (Ctx) < Par.Max_Unknown_Parameters;
```

### 3.3 Parser Modifications

The `Parse_With_Options` function currently takes a `Token_Vector` and an `Option_Vector`. Two approaches are possible:

**Chosen approach: Mode parameter on Parse_With_Options.**

Add an optional `Mode` parameter to `Parse_With_Options`:

```ada
function Parse_With_Options
  (Tokens  : Tok.Token_Vector;
   Options : Option_Vector;
   Mode    : Unknown_Parameter_Mode := Mode_Strict)
   return Parse_Result
with Pre => Tok.Length (Tokens) >= 1;
```

The behavior change is localized to the `else` branch that currently reports the error (line 384 of `aclida-cli-parsing-parser.adb`):

#### Strict Mode (Mode_Strict)

No change. The existing error path is preserved:

```ada
Result.Status := Parse_Error;
Result.Error_Message := To_String_Type ("Unknown option: ") & Token_Value;
Result.Error_Position := Natural (Context.Current_Index);
return Result;
```

#### Permissive Mode (Mode_Permissive)

Skip the unknown option. If the next token is an `Option_Value` or `Argument` that could be the unknown option's value, the parser must decide whether to consume it. The safest behavior is to **not consume** it (treat it as a separate positional argument), since the parser cannot know whether the unknown option takes a value. This preserves positional argument indexing:

```ada
--  Permissive: silently skip unknown option
null;
```

If the unknown option was followed by an `=value` syntax (already split by the lexer into `Long_Option` + `Option_Value`), the `Option_Value` token is consumed as a positional argument by the existing fallback in `Process_Token`.

#### Collector Mode (Mode_Collector)

Store the unknown option and continue. Like Permissive, the parser does not consume a following argument as a value for the unknown option. However, if the next token is an `Option_Value` (indicating `--unknown=value` syntax), that value is captured:

```ada
--  Collector: store unknown option
declare
   Collected : Unknown_Parameter :=
     (Name     => Token_Value,
      Value    => Empty_String,
      Is_Long  => Current_Token.Kind = Tok.Long_Option,
      Position => Natural (Context.Current_Index));
begin
   --  Capture =value if present (Option_Value token)
   if Next_Is_Value (Tokens, Context.Current_Index) then
      declare
         Value_Token : constant Tok.Token :=
           Peek_Next (Tokens, Context.Current_Index);
      begin
         Collected.Value := Value_Token.Value;
         Context.Current_Index := Context.Current_Index + 1;
      end;
   end if;

   AST.Add_Unknown (Result.Tree, Collected);
end;
```

This requires adding unknown parameter storage to the `Parse_Tree` (see section 4).

### 3.4 Integration Points

#### 3.4.1 Root_Command.Run()

The `Run` function is modified as follows:

1. **Determine effective mode.** After command resolution, look up the resolved command's mode. If `Unknown_Mode_Override` is `True`, use the command's own mode. Otherwise, use the root command's mode (which defaults to `Mode_Strict`).

2. **Pass mode to parser.** The `Parse_With_Options` call gains the `Mode` parameter:

   ```ada
   Parse_Result : constant Par.Parse_Result :=
     Par.Parse_With_Options (Lex_Result.Tokens, Parser_Defs, Effective_Mode);
   ```

   **Sequencing note:** Currently, parsing happens before command resolution (Step 6 parses, then Step 6 resolves). This means the parser does not yet know which command is targeted, so it cannot use a per-subcommand override during parsing. Two options:

   - **Option A (recommended):** Use the root command's mode for parsing. Per-subcommand overrides are checked *after* resolution. If the resolved command has `Mode_Strict` and the root had `Mode_Permissive`, re-validate collected unknowns and reject them. This keeps the parser simple and mode-aware at one level.
   - **Option B:** Two-pass parsing -- first parse permissively to resolve the command, then re-validate options against the resolved command's mode. This is more complex and not recommended for the initial implementation.

   **Decision:** Option A. The root command's mode is used for initial parsing. Per-subcommand overrides are validated post-resolution. If a subcommand sets `Mode_Strict` but the root is `Mode_Permissive` or `Mode_Collector`, any unknown options in the parse tree trigger an error at validation time with the existing suggestion mechanism.

3. **Populate context.** In Collector mode, after resolution, copy unknown parameters from the parse tree into the `Execution_Context` so handlers can access them.

4. **Typo suggestions.** In Strict mode, the existing suggestion logic is preserved unchanged. In Permissive and Collector modes, no unknown-option error is generated, so suggestions are not displayed (the option is silently handled).

#### 3.4.2 Help System

The help system is not affected. Unknown parameter mode is a runtime parsing behavior, not a help-visible configuration. No changes to `Generate_Help` or `Aclida.CLI.Help`.

A future enhancement could display the current mode in help output (e.g., "Unknown options are ignored" for Permissive mode), but this is out of scope for FUNC-PARSE-007.

#### 3.4.3 Validation

Validation rules (typed constraints, relationship constraints) only apply to registered options. Unknown parameters are not validated by the constraint system. In Collector mode, the handler receives raw unknown parameters and is responsible for any further processing.

## 4. File Changes

| File | Change |
|------|--------|
| `libs/cli/src/aclida-cli-parsing-parser.ads` | Add `Unknown_Parameter_Mode` enum, `Unknown_Parameter` record, `Unknown_Parameter_Vectors` package instantiation, `Max_Unknown_Parameters` constant. Add `Mode` parameter to `Parse_With_Options`. |
| `libs/cli/src/aclida-cli-parsing-parser.adb` | Modify `Parse_With_Options` to branch on `Mode` in the unknown-option path. Add Collector logic to capture unknowns. |
| `libs/cli/src/aclida-cli-parsing-ast.ads` | Add unknown parameter storage to `Parse_Tree` record (bounded vector of `Unknown_Parameter`). Add `Add_Unknown` procedure and `Unknown_Count`/`Get_Unknown` accessors. |
| `libs/cli/src/aclida-cli-parsing-ast.adb` | Implement `Add_Unknown`, `Unknown_Count`, `Get_Unknown`. |
| `libs/cli/src/aclida-cli-command.ads` | Add `Unknown_Mode` and `Unknown_Mode_Override` fields to `Command` record. Initialize in `Make_Command`/`Make_Root_Command`. |
| `libs/cli/src/aclida-cli-command.adb` | Update constructors to initialize new fields. |
| `libs/cli/src/aclida-cli-context.ads` | Add `Unknown_Params` field to `Execution_Context`. Add `Unknown_Parameter_Count`, `Get_Unknown_Parameter`, `Has_Unknown_Parameters`, `Add_Unknown_Parameter`. |
| `libs/cli/src/aclida-cli-context.adb` | Implement new accessors and `Add_Unknown_Parameter`. |
| `libs/cli/src/aclida-cli-commands-root_command.ads` | Add `Unknown_Mode` field to `Root_Command` record. Add `Set_Unknown_Parameter_Mode` (root-level and per-command overloads), `Get_Unknown_Parameter_Mode`. |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | Implement new procedures. Modify `Run` to pass mode to `Parse_With_Options`, handle post-resolution validation for per-command overrides, and populate context with collected unknowns in Collector mode. |
| `libs/cli/tests/src/` | Add test cases for all three modes: Strict rejects unknowns (existing behavior), Permissive skips unknowns, Collector stores unknowns and makes them available to handler. |

### Files to Create

None. All changes fit within existing files.

## 5. SPARK Considerations

### SPARK-Compatible Types

The new `Unknown_Parameter_Mode` enum, `Unknown_Parameter` record, and `Unknown_Parameter_Vectors` package are defined in `Aclida.CLI.Parsing.Parser`, which has `SPARK_Mode` enabled. All new types use `String_Type` (from `anystrings`) and bounded SPARK formal containers, which are fully SPARK-compatible. No access types or class-wide types are introduced.

### Parse_With_Options

The `Parse_With_Options` function already has `SPARK_Mode` enabled. The new `Mode` parameter is a simple enum, and the branching logic (case on `Mode`) is straightforward. The existing proof obligations (183 verified) should not be affected. New proof obligations will arise from the Collector path (bounded vector append preconditions), which follow the same pattern as existing `AST.Add_*` calls.

### Execution_Context

The `Execution_Context` record has `SPARK_Mode` enabled. The new `Unknown_Params` field uses `SPARK.Containers.Formal.Vectors`, which is SPARK-compatible. The new accessors follow existing patterns (`Argument_Count`, `Get_Argument`, etc.) and should verify without issue.

### Root_Command

The `Root_Command` type is `tagged` and already uses non-SPARK containers (e.g., `Ada.Containers.Indefinite_Vectors` for typed rules). The new `Unknown_Mode` field is a simple enum and does not affect SPARK status.

### Command Record

The `Command` record is stored in `SPARK.Containers.Formal.Vectors`. Adding two small fields (`Unknown_Mode : Unknown_Parameter_Mode` and `Unknown_Mode_Override : Boolean`) increases the per-element size slightly but does not change SPARK compatibility. Both are scalar types that SPARK handles natively.

### Deferred Proofs

No new deferred proofs are expected. The Collector path's loop invariant situation mirrors existing patterns in `Parse_With_Options` where loop invariants are already deferred due to SPARK limitations with non-scalar objects in declare blocks.

## 6. Risks & Open Questions

### 6.1 Value Consumption for Unknown Options

**Risk:** In Permissive and Collector modes, the parser does not consume a following `Argument` token as a value for an unknown option (since it cannot know whether the unknown option expects a value). This means `--unknown-opt value` in Permissive mode would silently drop `--unknown-opt` and treat `value` as a positional argument, which could cause confusing behavior.

**Mitigation:** In Collector mode, the `--opt=value` syntax *is* captured (because the lexer produces an `Option_Value` token for `=value`). For space-separated values, the user must use `=` syntax with unknown options. This should be documented.

**Open question:** Should Collector mode attempt to consume a following `Argument` token as the unknown option's value? This would be more user-friendly but risks consuming a legitimate positional argument. The recommended approach is to be conservative and only capture `=value` syntax, documenting the limitation.

### 6.2 Parsing Before Resolution

**Risk:** The parser runs before command resolution, so per-subcommand mode overrides cannot influence initial parsing. The chosen approach (Option A in section 3.4.1) uses the root's mode for parsing and post-validates for subcommand overrides.

**Mitigation:** This is acceptable for the common use case where the root sets the mode globally. The post-resolution validation catches the edge case where a subcommand wants stricter behavior than the root.

### 6.3 Interaction with Combined Short Options

**Risk:** Combined short options like `-vxf` are expanded by the lexer into individual short option tokens. If `-v` is known but `-x` is unknown, the behavior depends on the mode. In Strict mode, `-x` triggers an error. In Permissive mode, `-x` is silently skipped. This is correct behavior.

**Mitigation:** No action needed. The lexer expansion already handles this correctly by producing individual tokens.

### 6.4 Capacity Limit

**Risk:** `Max_Unknown_Parameters` is set to 64, matching `Max_Options`. If a user passes more than 64 unknown options in Collector mode, the parser would need to handle the overflow.

**Mitigation:** Add a precondition check in the Collector path. If the unknown parameter vector is full, fall back to Permissive behavior (silently skip) for additional unknowns. This avoids a hard failure while preserving as much data as possible.

### 6.5 Backward Compatibility

This feature is fully backward compatible:

1. **Default mode is Strict**, which preserves existing behavior exactly.
2. **`Parse_With_Options` gains a defaulted parameter**, so all existing call sites compile unchanged.
3. **`Command` record gains two defaulted fields**, so `Make_Command` and `Make_Root_Command` produce identical commands.
4. **`Execution_Context` gains a new field** initialized to an empty vector, so existing context creation is unaffected.
5. **No existing API signatures are changed** (only new overloads and new subprograms are added).
