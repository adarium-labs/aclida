# Building Blocks View

## Level 1: Repository Structure

```mermaid
flowchart TD
    Root["aclida/"]
    Root --> Libs["libs/"]
    Root --> Meta["meta/aclida/ (meta-package)"]
    Root --> Docs["docs/"]
    Libs --> Cli["cli/ (MVP focus: core CLI parsing; src/, tests/, examples/, alire.toml)"]
    Libs --> Common["common/ (shared infrastructure)"]
    Libs --> Style["style/ (terminal styling, implemented)"]
    Libs --> Reflow["reflow/ (text reflow, implemented)"]
    Libs --> Terminal["aclida_terminal/ (terminal output abstraction)"]
    Libs --> Layout["layout/ (terminal layout, skeleton)"]
    Libs --> Docgen["docgen/ (external schema-only doc tool, ADR-0024/ADR-0025)"]
    Common --> CommonSrc["src/"]
    Common --> CommonToml["alire.toml"]
    CommonSrc --> Results["aclida-results.ads (Result types, ADR-0010)"]
    CommonSrc --> Errors["aclida-errors.ads (error types)"]
    CommonSrc --> Containers["aclida-containers*.ads (SPARK-compatible containers)"]
    CommonSrc --> Conversion["aclida-conversion.ads (type conversion utilities)"]
```

Text is UTF-8: the public type is the subtype `Aclida.UTF_8.UTF_8_String` in
`libs/common` (ADR-0045, which supersedes ADR-0006). There is no
`aclida-strings.ads` and no external string crate: anystrings, uxstrings and
vss_text left the dependency closure in lot U7. Prompts and progress have no
directory yet (roadmap tier 4).

### External Documentation Tool Crate (`libs/docgen`)

`libs/docgen` is an external, **schema-only** documentation tool crate — a
sibling Alire crate outside `libs/cli` (ADR-0024, refined by ADR-0025). It
consumes **only** the Command IR JSON dump emitted by a producer's hidden
`__dump-registry` subcommand (ADR-0023) and never imports `Aclida.CLI.*` (only
`libs/common`). One binary, `aclida-doc`, exposes a format selector
(`--format man|markdown`, default `man`) and dispatches to sibling renderer
modules over a shared schema core:

| Layer | Units | Scope |
|-------|-------|-------|
| Shared schema core | `Json_Reader`, `Model`, `Unicode`, `Writer`, `Options`, `Errors`, `Renderer` dispatcher, `Filename` | format-neutral |
| Man renderer | `Man_Renderer`, `Roff`, `Roff_Escape` | groff `man(7)` |
| Markdown renderer | `Markdown_Renderer`, `Markdown`, `Markdown_Escape` | GFM / CommonMark |

Adding a format is an additive renderer module plus a format value — no new
crate, binary, or manifest (ADR-0025). See `libs/docgen/README.md`.

## Level 2: Framework Overview

```mermaid
flowchart TD
    subgraph Framework["Aclida Framework"]
        Cli["CLI (MVP)"]
        Prompts["Prompts (future)"]
        Style["Style (done)"]
        Layout["Layout (future)"]
        Progress["Progress (future)"]
        subgraph Common["Common Infrastructure"]
            Strings["Aclida.UTF_8: UTF-8 text (ADR-0045)"]
            Results["Aclida.Results (ADR-0010)"]
            Containers["Aclida.Containers"]
            Conversion["Aclida.Conversion (Vaton integration, ADR-0008, ADR-0009)"]
        end
    end
    Cli --> Common
    Prompts --> Common
    Style --> Common
    Layout --> Common
    Progress --> Common
```

| Block | Responsibility | Status | ADR Reference |
|-------|---------------|--------|---------------|
| CLI | Argument parsing, command structure, help generation | MVP | ADR-0007, ADR-0013 |
| Style | Terminal styling (colors, attributes) with Lip Gloss feel | Implemented (roadmap STYLED-OUTPUT) | ADR-0019 |
| Reflow | Paragraph-aware wrapping | Implemented (roadmap TEXT-REFLOW) | - |
| Layout | Boxes, tables, and alignment | Future (roadmap TERMINAL-LAYOUT, pending) | - |
| Prompts | Interactive user input, menus, selections | Future (roadmap T4, pending) | - |
| Progress | Progress bars, spinners | Future (roadmap T4, pending) | - |
| Docgen | External man-page and Markdown documentation tool | Implemented | ADR-0024, ADR-0025, ADR-0028 |
| Common | Shared utilities, types, result handling | MVP | ADR-0045, ADR-0010 |

## External Terminal Dependencies

| Dependency | Responsibility | Used By |
|------------|----------------|---------|
| `termicap` | Capability detection, color downsampling, override handling | `aclida_style`, `aclida_layout` |
| `umwi` | Unicode width calculation and grapheme support | `aclida_style`, `aclida_reflow`, `aclida_layout` |

## Level 3: CLI Library Structure

```mermaid
flowchart TD
    subgraph Entry["Entry Point (ADR-0013)"]
        Root["Root_Command + Run(); built-in --help/-h, --version/-V; deferred flag conflict resolution"]
    end
    subgraph ArgTypes["Argument Types (ADR-0011, polymorphic)"]
        Base["Abstract_Argument (base)"]
        Argument["Argument (positional)"]
        Option["Option (named)"]
        Flag["Flag (boolean)"]
        Base --> Argument
        Argument --> Option
        Base --> Flag
    end
    subgraph Parsing["Parsing (ADR-0007, ADR-0012)"]
        Lexer["Lexer (POSIX)"] --> Tokens["Tokens (stream)"] --> Parser["Parser"] --> AST["AST"]
    end
    subgraph Exec["Execution and Context (FUNC-CMD-009)"]
        Context["Context (command, run state, metadata)"]
        Execution["Execution (hooks, handler)"]
        Validation["Validation (pre-handler)"]
    end
    subgraph Help["Help Generation (FUNC-HELP-*)"]
        Generator["Help builder and renderer"]
        Categories["Categories (command/option)"]
        Epilogue["Epilogue, long description"]
    end
    Entry --> ArgTypes --> Parsing --> Exec --> Help
```

Argument values are not stored on the context: handlers read them through the
captured handles (ADR-0015).

## Layer Architecture

The CLI library follows a layered architecture for clean separation of concerns:

```mermaid
flowchart TB
    L5["Layer 5: UX<br/>Help generation, error formatting, typo suggestions<br/>SPARK target: AoRTE (ADR-0003 ladder)"]
    L4["Layer 4: CLI Features<br/>Commands, subcommands, options, flags, arguments<br/>Requirements: requirements/hlr/hlr_1_cli_commands.yaml, ...<br/>SPARK target: AoRTE (ADR-0003 ladder)"]
    L3["Layer 3: Type System<br/>Constrained types, validators, converters (ADR-0009)<br/>Requirements: requirements/hlr/hlr_3_cli_validation.yaml<br/>SPARK target: AoRTE (ADR-0003 ladder)"]
    L2["Layer 2: Parsing<br/>Lexer + Parser separation (ADR-0007)<br/>SPARK target: AoRTE; Gold for designated units, lexer first"]
    L1["Layer 1: Foundation<br/>UTF-8 text (ADR-0045), Results (ADR-0010), Containers<br/>Vaton integration (ADR-0008, ADR-0021)<br/>SPARK target: proved per crate (tools/prove.sh)"]
    L5 --> L4 --> L3 --> L2 --> L1
```

The SPARK targets follow the verification ladder of
[ADR-0003](../adr/0003-spark-gold-target.md): absence of run-time errors
(AoRTE, SPARK Silver) is the blanket target on `libs/cli`, and Gold
(functional correctness) applies to designated core units, the lexer first.
`libs/cli` does not pass GNATprove yet (KI-039 in
[known-issues.md](../known-issues.md)).

### Layer Dependencies

| Layer | Depends On | SPARK Target (ADR-0003) |
|-------|------------|--------------|
| UX | Features, Parsing | AoRTE |
| CLI Features | Type System, Parsing | AoRTE |
| Type System | Parsing, Foundation | AoRTE |
| Parsing | Foundation | AoRTE; Gold for designated units (lexer) |
| Foundation | Ada Standard Library, External Deps | proved per crate |

### Package Hierarchy (Actual Implementation)

```mermaid
flowchart LR
    Aclida["Aclida"]
    Aclida --> Results["Aclida.Results: Result types (ADR-0010)"]
    Aclida --> Errors["Aclida.Errors: error types for Result"]
    Aclida --> Containers["Aclida.Containers: SPARK-compatible containers"]
    Containers --> StrVec["Aclida.Containers.String_Vectors"]
    Aclida --> CLI["Aclida.CLI: main CLI package"]
    Ext["Aclida.UTF_8: UTF-8 text type and operations (ADR-0045); no external string crate"]

    CLI --> Arguments["Aclida.CLI.Arguments: polymorphic hierarchy (ADR-0011); Abstract_Argument, Argument, Option, Flag; Argument_Access"]
    CLI --> Arity["Aclida.CLI.Arity: required, optional, variadic"]
    CLI --> Command["Aclida.CLI.Command: command structure and registry"]
    Command --> CmdOptions["Aclida.CLI.Command.Options: extended option storage"]
    CLI --> Commands["Aclida.CLI.Commands"]
    Commands --> RootCmd["Aclida.CLI.Commands.Root_Command: entry point (ADR-0013); New_Root_Command, Run, built-in help/version; config-v2 (ADR-0037): per-root Help_Layout, Help_Styles, Suggestion_Policy (only Defaults.Terminal_Width stays global)"]
    CLI --> Context["Aclida.CLI.Context: execution context for handlers (command, run state, metadata)"]
    CLI --> Completion["Aclida.CLI.Completion: shell completion (llr_20_shell; ADR-0014, ADR-0038)"]
    Completion --> Shells["Completion.Shells: built-in catalog (Shell_Kind, Kind_*)"]
    Completion --> Backend["Completion.Shells.Backend: abstract Shell_Backend (ADR-0038)"]
    Completion --> Registry["Completion.Shells.Registry: per-root Shell_Backend_Registry + selector"]
    Completion --> Builtins["Completion.Shells.Builtins: the four built-in backend instances"]
    Completion --> ShellBackends["Completion.Shells.Bash_Backend / Zsh_Backend / Fish_Backend / Powershell_Backend"]
    Completion --> Detect["Completion.Shells.Detect: registry-driven shell detection"]
    Completion --> Install["Completion.Install: XDG install-path facade over the backends"]
    CLI --> Execution["Aclida.CLI.Execution: handler dispatch, hooks, middleware; Command_Handler type"]
    CLI --> Parsing["Aclida.CLI.Parsing: parsing subsystem (ADR-0007)"]
    Parsing --> Tokens["Parsing.Tokens: token types"]
    Parsing --> Lexer["Parsing.Lexer: tokenization (POSIX, ADR-0012)"]
    Parsing --> ASTn["Parsing.AST: abstract syntax tree"]
    Parsing --> ParserN["Parsing.Parser: token to AST"]
    CLI --> Validation["Aclida.CLI.Validation: validation framework"]
    Validation --> Relationships["Validation.Typed_Relationships: mutual exclusion, dependencies"]
    CLI --> Suggestions["Aclida.CLI.Suggestions: typo correction (Levenshtein)"]
    CLI --> HelpPkg["Aclida.CLI.Help: help pipeline; v2 pull facade over the owning handle (ADR-0036); Help_Layout + Help_Styles snapshot, Layout_Of / Styles_Of"]
    HelpPkg --> Builder["Help.Builder: Command IR to help IR (owns the heap document)"]
    HelpPkg --> Renderer["Help.Renderer: help IR to plain text; Render_Section"]
    HelpPkg --> HLayout["Help.Layout: Aclida.UTF_8.UTF_8_String layout primitives"]
    HelpPkg --> ListLayout["Help.List_Layout: PRIVATE child, definition-list measure/render"]
    HelpPkg --> TestSeam["Help.Test_Seam and Help.Builder.Test_Seam: TEST PROJECT ONLY, not shipped"]
    CLI --> CliErrors["Aclida.CLI.Errors: CLI error types; config-v2 Error_Styles palette"]
    CLI --> Types["Aclida.CLI.Types: type system (ADR-0009)"]
    Types --> Constrained["Types.Constrained"]
    Constrained --> Integers["Constrained.Integers"]
    Constrained --> Floats["Constrained.Floats"]
    Constrained --> Fixed["Constrained.Fixed_Point"]
    Constrained --> Modular["Constrained.Modular"]
    Constrained --> Enums["Constrained.Enumerations"]
```

Corrected against `libs/*/src` (Track 2 W5): `Aclida.String_Types` and
`Aclida.Standard_String_Operations` do not exist (today the text type is
`Aclida.UTF_8.UTF_8_String`; in Track 2 it came from the external `anystrings` crate), and the relationships unit is
`Aclida.CLI.Validation.Typed_Relationships`. Units not shown here include
`Aclida.CLI.Hooks`, `Diagnostics`, `I18n`, `Environment`, `Occurrences`,
`Prerequisites`, `Shortcuts`, `Value_Providers`, the other validation units
and `Constrained.Strings` / `Booleans`.

## Package Structure (Actual API)

### Aclida.CLI.Commands.Root_Command (Entry Point - ADR-0013)

```ada
package Aclida.CLI.Commands.Root_Command is
   type Root_Command is tagged limited private;
   type Root_Command_Access is access all Root_Command;

   function New_Root_Command
     (Name        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Handler     : Aclida.CLI.Execution.Command_Handler := null) return Root_Command_Access;

   --  Metadata
   procedure Set_Version (Root : Root_Command_Access; Version : Aclida.UTF_8.UTF_8_String);
   procedure Add_Author (Root : Root_Command_Access; Author : Aclida.UTF_8.UTF_8_String);
   procedure Set_Epilogue (Root : Root_Command_Access; Text : Aclida.UTF_8.UTF_8_String);
   procedure Set_Long_Description (Root : Root_Command_Access; Text : Aclida.UTF_8.UTF_8_String);

   --  Command registration
   procedure Add_Subcommand
     (Root    : Root_Command_Access;
      Cmd     : in out Aclida.CLI.Command.Command;
      Handler : Aclida.CLI.Execution.Command_Handler);

   --  Unified entry point (handles everything)
   function Run (Root_Cmd : Root_Command_Access) return Exit_Code;
end Aclida.CLI.Commands.Root_Command;
```

### Aclida.CLI.Arguments (Polymorphic Hierarchy - ADR-0011)

```ada
package Aclida.CLI.Arguments is
   --  Base type for all argument kinds
   type Abstract_Argument is abstract tagged private;
   type Argument_Access is access all Abstract_Argument'Class;

   --  Positional argument with value storage
   type Argument is new Abstract_Argument with private;

   --  Named option (extends Argument with short and/or long names)
   type Option is new Argument with private;

   --  Boolean flag with negation support (short and/or long name)
   type Flag is new Abstract_Argument with private;

   --  Common operations (dispatching)
   function Get_Name (Arg : Abstract_Argument) return String;
   function Is_Required (Arg : Abstract_Argument) return Boolean;
   function Is_Set (Arg : Abstract_Argument) return Boolean is abstract;
   procedure Add_Value_From_String
     (Arg : in out Abstract_Argument; Value : String) is abstract;

   --  Option-specific
   function Get_Short_Name (Opt : Option) return Character;
   function Get_Long_Name (Opt : Option) return String;
   procedure Set_Category (Opt : in Out Option; Category : String);

   --  Flag-specific
   function Get_Occurrences (F : Flag) return Natural;
   procedure Set_No_Negation (F : in Out Flag);
   procedure Set_Hide_Default_Value (F : in Out Flag);
end Aclida.CLI.Arguments;
```

### Aclida.CLI.Context (Handler Context - ADR-0015)

Handlers never look a value up by name or index (ADR-0015). They read the
handles captured when the argument was declared, through the typed package
that created it; the context carries the command, the run state and the
metadata.

```ada
--  Declaration time: capture the handles
Name_Arg     : constant Args.Argument_Access := Strings.Create_Argument (...);
Excited_Flag : constant Args.Flag_Access     := Args.New_Flag (...);

--  Handler: read through the handles
procedure Handle_Greet (Context : in out Ctx.Execution_Context) is
   Name : constant String :=
     (if Strings.Has_Value (Name_Arg) then To_Latin_1 (Strings.Get_Value (Name_Arg)) else "World");
   Excited : constant Boolean := Excited_Flag.Is_Set;
begin
   ...
end Handle_Greet;

package Aclida.CLI.Context is
   type Execution_Context is record ... end record;

   --  Command and run state
   function Get_Command_Path (Ctx : Execution_Context) return Cmd.Command_Path;
   function Get_Exit_Code (Ctx : Execution_Context) return Integer;
   procedure Set_Error (Ctx : in out Execution_Context; Message : Aclida.UTF_8.UTF_8_String);

   --  Metadata shared with hooks
   function Metadata_Count (Ctx : Execution_Context) return Natural;
   function Has_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Boolean;
   function Get_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   procedure Set_Metadata
     (Ctx : in out Execution_Context; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String);
end Aclida.CLI.Context;
```

The full pattern is in `libs/cli/examples/hello_world/src/hello_world_handler.adb`.

### Aclida.CLI.Execution (Handler Dispatch)

```ada
package Aclida.CLI.Execution is
   --  Handler signature
   type Command_Handler is access procedure (Ctx : Execution_Context);

   --  Hook types
   type Hook_Procedure is access procedure (Ctx : Execution_Context);

   procedure Set_Pre_Run_Hook (Cmd : Command_Access; Hook : Hook_Procedure);
   procedure Set_Post_Run_Hook (Cmd : Command_Access; Hook : Hook_Procedure);
end Aclida.CLI.Execution;
```

### Aclida.CLI.Validation (Validation Framework)

```ada
package Aclida.CLI.Validation is
   --  Result types for validation
   type Validation_Result is private;

   function Validation_Success return Validation_Result;
   function Validation_Failure (Message : String) return Validation_Result;

   --  Validator chain for multiple validators
   type Validator_Chain is private;
   function Validate_All (Chain : Validator_Chain; Value : String)
     return Aggregate_Result;

   --  Built-in validators
   function Not_Empty (Value : String) return Validation_Result;
   function Not_Blank (Value : String) return Validation_Result;
   function Max_Length (Value : String; Max : Positive) return Validation_Result;
   function Alphanumeric_Only (Value : String) return Validation_Result;
end Aclida.CLI.Validation;
```

### Aclida.CLI.Help (Help Generation)

```ada
package Aclida.CLI.Help is
   --  Opaque owning handle: the 12-31 MB IR lives on the heap, never on the
   --  caller's stack (Aclida.CLI.Help.Help_Document).
   type Help_Document is limited private;
   procedure Free (Document : in out Help_Document);
end Aclida.CLI.Help;

package Aclida.CLI.Help.Builder is
   --  Fill a caller-provided owning handle from the Command IR.
   procedure Build_Help_Document
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Command_Id;
      Path       : Command_Path;
      Use_Path   : Boolean;
      Width      : Positive;
      Document   : in out Help_Document);
end Aclida.CLI.Help.Builder;

package Aclida.CLI.Help.Renderer is
   --  Render the document to plain text.
   function Render
     (Doc : Help_Document; Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;
   function Render (Doc : Help_Document) return Aclida.UTF_8.UTF_8_String;
end Aclida.CLI.Help.Renderer;
```

Note: the former `Aclida.CLI.Help.Formatters` child and the by-value
`Help_Template` / `Help_Config` / `Help_Text` types were deleted by Track 2 /
W2-RL (A20); man(7) and Markdown export now happens outside the process in
`aclida-doc` (ADR-0024/0025).

**Implemented — help extension contract v2 (ADR-0036).** The boundary
between the help subsystem and an application's custom section renderer is the
owning handle plus a position, read through contracted queries:

```ada
package Aclida.CLI.Help is
   subtype Section_Index is Positive range 1 .. Max_Sections;
   --  Queries over a built handle (Pre => Is_Built and then index bounds;
   --  Post bounded by the Max_* configuration constants):
   function Section_Count (Document : Help_Document) return Natural;
   function Document_Width (Document : Help_Document) return Positive;
   function Kind_Of  (Document : Help_Document; Section : Section_Index) return Section_Kind;
   function Title_Of (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String;
   function Text_Of  (Document : Help_Document; Section : Section_Index) return Aclida.UTF_8.UTF_8_String;
   function Group_Count (Document : Help_Document; Section : Section_Index) return Natural;
   function Entry_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural;
   function Entry_At (Document : Help_Document; Section : Section_Index; Group : Group_Index;
                      Position : Entry_Index) return Definition_Entry;   --  <= 8 KiB
   --  The custom-section-renderer callback: pulls through the queries,
   --  returns a styled, ANSI-free buffer; the handle is valid for the call.
   type Renderer_Func is access function
     (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;
private
   --  Help_Section, Section_Content, Section_Group, Group_List, Definition_List, Section_Vector
end Aclida.CLI.Help;

package Aclida.CLI.Help.Renderer is
   --  Default rendering of one section, reusable from inside a callback.
   function Render_Section (Doc : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;
end Aclida.CLI.Help.Renderer;
```

Design: `docs/tech-specs/help-extension-contract-v2.md`.

## Key Design Decisions

### Declaring a Command Line

A root command is created with `Aclida.CLI.Commands.Root_Command.New_Root_Command`.
Arguments, options and flags are created by the `Create_Argument`, `Create_Option`
and `New_Flag` factories, which return captured handles; the same handles are
registered with `Add_Argument`, `Add_Option` and `Add_Flag`. A handler reads the
parsed values through its captured handles, never by name or index (ADR-0015).
The reference program is `libs/cli/examples/hello_world/`:

```ada
App : constant Root.Root_Command_Access :=
  Root.New_Root_Command
    (Name        => "hello_world",
     Description => "Captured-handle pattern reference — greet a name",
     Handler     => Handler.Handle_Greet'Access);
```

The user-facing API is documented in `docs/guide/reference/`.

### Typed Constraints

Constrained value types (integers, floats, enumerations, modular and fixed-point
types, constrained strings) are generic instances of the type system of ADR-0009.
Typed validation rules live in `Aclida.CLI.Validation.Typed_Rules`
(`libs/cli/src/aclida-cli-validation-typed_rules.ads`).

### Error Handling

Failures are values, not exceptions (`Aclida.Results`, the Result pattern). A failure
is an `Aclida.CLI.Errors.CLI_Error`: a record with a category, a message and optional
suggestions. Its constructors include `Unknown_Command_Error`, `Unknown_Option_Error`
and `Missing_Required_Error` (`libs/cli/src/aclida-cli-errors.ads`).
