# Building Blocks View

## Level 1: Repository Structure

```
aclida/
├── libs/
│   ├── cli/              # MVP focus - Core CLI parsing
│   │   ├── src/
│   │   └── alire.toml
│   ├── docgen/           # External schema-only doc tool (ADR-0024/ADR-0025)
│   ├── prompts/          # Future - Interactive prompts
│   ├── style/            # Future - Terminal styling (Lip Gloss-like feel)
│   ├── reflow/           # Future - Text reflow
│   ├── layout/           # Future - Terminal layout
│   └── progress/         # Future - Progress indicators
├── common/               # Shared infrastructure
│   ├── src/
│   │   ├── aclida-strings.ads       # Generic string abstraction (ADR-0006)
│   │   ├── aclida-results.ads       # Result types (ADR-0010)
│   │   ├── aclida-containers.ads    # SPARK-compatible containers
│   │   └── aclida-conversion.ads    # Type conversion utilities
│   └── alire.toml
└── docs/
```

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

```
┌─────────────────────────────────────────────────────────────────┐
│                     Aclida Framework                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐ │
│  │          │  │          │  │          │  │          │  │        │ │
│  │    CLI   │  │ Prompts  │  │  Style   │  │  Layout  │  │Progress│ │
│  │   (MVP)  │  │ (future) │  │  (done)  │  │ (future) │  │(future)│ │
│  │          │  │          │  │          │  │          │  │        │ │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘  └────────┘ │
│         │                │                │              │       │
│         └────────────────┴────────────────┴──────────────┘       │
│                                  │                               │
│                                  ▼                               │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                 Common Infrastructure                     │   │
│  │  ┌──────────────┐ ┌──────────────┐ ┌──────────────────┐ │   │
│  │  │ String_Types │ │Aclida.Results│ │Aclida.Containers │ │   │
│  │  │ (anystrings, │ │  (ADR-0010)  │ │                  │ │   │
│  │  │  ADR-0006)   │ │              │ │                  │ │   │
│  │  └──────────────┘ └──────────────┘ └──────────────────┘ │   │
│  │  ┌──────────────────────────────────────────────────┐   │   │
│  │  │              Aclida.Conversion                    │   │   │
│  │  │  (Vaton integration - ADR-0008, ADR-0009)        │   │   │
│  │  └──────────────────────────────────────────────────┘   │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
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
| Common | Shared utilities, types, result handling | MVP | ADR-0006, ADR-0010 |

## External Terminal Dependencies

| Dependency | Responsibility | Used By |
|------------|----------------|---------|
| `termicap` | Capability detection, color downsampling, override handling | `aclida_style`, `aclida_layout` |
| `umwi` | Unicode width calculation and grapheme support | `aclida_style`, `aclida_reflow`, `aclida_layout` |

## Level 3: CLI Library Structure

```
┌─────────────────────────────────────────────────────────────────┐
│                        CLI Library                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              Entry Point (ADR-0013)                       │  │
│  │  ┌─────────────────────────────────────────────────────┐ │  │
│  │  │   Root_Command + Run()                              │ │  │
│  │  │   Built-in --help/-h, --version/-V                  │ │  │
│  │  │   Deferred flag conflict resolution                 │ │  │
│  │  └─────────────────────────────────────────────────────┘ │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │           Argument Types (ADR-0011 Polymorphic)           │  │
│  │  ┌──────────────────────────────────────────────────┐   │  │
│  │  │           Abstract_Argument (base)               │   │  │
│  │  │    ┌────────────┐  ┌──────────┐  ┌──────────┐   │   │  │
│  │  │    │  Argument  │→ │  Option  │  │   Flag   │   │   │  │
│  │  │    │(positional)│  │ (named)  │  │(boolean) │   │   │  │
│  │  │    └────────────┘  └──────────┘  └──────────┘   │   │  │
│  │  └──────────────────────────────────────────────────┘   │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              Parsing (ADR-0007, ADR-0012)                 │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │  Lexer   │ │  Tokens  │ │  Parser  │ │    AST     │  │  │
│  │  │  POSIX   │→│  Stream  │→│          │→│            │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │            Execution & Context (FUNC-CMD-009)             │  │
│  │  ┌──────────────┐ ┌───────────────┐ ┌─────────────────┐ │  │
│  │  │   Context    │ │   Execution   │ │   Validation    │ │  │
│  │  │(typed values)│ │(hooks,handler)│ │ (pre-handler)   │ │  │
│  │  └──────────────┘ └───────────────┘ └─────────────────┘ │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              Help Generation (FUNC-HELP-*)                │  │
│  │  ┌──────────────┐ ┌───────────────┐ ┌─────────────────┐ │  │
│  │  │   Help       │ │  Categories   │ │   Epilogue      │ │  │
│  │  │  Generator   │ │ (cmd/option)  │ │ Long_Desc       │ │  │
│  │  └──────────────┘ └───────────────┘ └─────────────────┘ │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

## Layer Architecture

The CLI library follows a layered architecture for clean separation of concerns:

```
┌─────────────────────────────────────────────────────────────────┐
│ Layer 5: UX                                                      │
│   Help generation, error formatting, typo suggestions           │
│   SPARK target: AoRTE (ADR-0003 ladder)                          │
├─────────────────────────────────────────────────────────────────┤
│ Layer 4: CLI Features                                            │
│   Commands, subcommands, options, flags, arguments              │
│   Requirements: requirements/hlr/hlr_1_cli_commands.yaml, …     │
│   SPARK target: AoRTE (ADR-0003 ladder)                          │
├─────────────────────────────────────────────────────────────────┤
│ Layer 3: Type System                                             │
│   Constrained types, validators, converters (ADR-0009)          │
│   Requirements: requirements/hlr/hlr_3_cli_validation.yaml      │
│   SPARK target: AoRTE (ADR-0003 ladder)                          │
├─────────────────────────────────────────────────────────────────┤
│ Layer 2: Parsing                                                 │
│   Lexer + Parser separation (ADR-0007)                          │
│   SPARK target: AoRTE; Gold for designated units, lexer first   │
├─────────────────────────────────────────────────────────────────┤
│ Layer 1: Foundation                                              │
│   Strings (ADR-0006), Results (ADR-0010), Containers            │
│   Vaton integration (ADR-0008, ADR-0021)                        │
│   SPARK target: proved per crate (tools/prove.sh)               │
└─────────────────────────────────────────────────────────────────┘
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

```
Aclida
├── Aclida.String_Types              # String type definitions
├── Aclida.Standard_String_Operations # String operations (Unbounded_String wrapper)
├── Aclida.Results                   # Result types (ADR-0010)
├── Aclida.Errors                    # Error types for Result
├── Aclida.Containers                # SPARK-compatible containers
│   └── Aclida.Containers.String_Vectors
│
└── Aclida.CLI                       # Main CLI package
    │
    ├── Aclida.CLI.Arguments         # Polymorphic argument hierarchy (ADR-0011)
    │   # Abstract_Argument (base) → Argument → Option
    │   #                         → Flag
    │   # Argument_Access for uniform storage
    │
    ├── Aclida.CLI.Arity             # Arity specifications (required, optional, variadic)
    │
    ├── Aclida.CLI.Command           # Command structure and registry
    │   └── Aclida.CLI.Command.Options  # Extended option storage
    │
    ├── Aclida.CLI.Commands
    │   └── Aclida.CLI.Commands.Root_Command  # Entry point (ADR-0013)
    │       # New_Root_Command, Run(), built-in help/version
    │       # config-v2 (ADR-0037): owns the per-root Help_Layout, Help_Styles and
    │       # Suggestion_Policy; replaces the process-globals Aclida.Defaults.Config
    │       # and Aclida.Defaults.Help_Styles (only Defaults.Terminal_Width stays global)
    │
    ├── Aclida.CLI.Context           # Execution context for handlers
    │   # Parsed arguments, options, flags, metadata
    │
    ├── Aclida.CLI.Completion        # Shell completion (llr_20_shell); ADR-0014, ADR-0038
    │   ├── Aclida.CLI.Completion.Shells           # Built-in catalog (Shell_Kind, Kind_*)
    │   ├── Aclida.CLI.Completion.Shells.Backend   # ADR-0038: abstract Shell_Backend interface
    │   ├── Aclida.CLI.Completion.Shells.Registry  # ADR-0038: per-root Shell_Backend_Registry + selector
    │   ├── Aclida.CLI.Completion.Shells.Builtins  # ADR-0038: the four built-in backend instances
    │   ├── Aclida.CLI.Completion.Shells.Bash_Backend / Zsh_Backend / Fish_Backend / Powershell_Backend
    │   ├── Aclida.CLI.Completion.Shells.Detect    # Registry-driven shell detection
    │   └── Aclida.CLI.Completion.Install          # XDG install-path façade over the backends
    │
    ├── Aclida.CLI.Execution         # Handler dispatch, hooks, middleware
    │   # Command_Handler type, Pre/Post hooks
    │
    ├── Aclida.CLI.Parsing           # Parsing subsystem (ADR-0007)
    │   ├── Aclida.CLI.Parsing.Tokens   # Token types
    │   ├── Aclida.CLI.Parsing.Lexer    # Tokenization (POSIX compliance - ADR-0012)
    │   ├── Aclida.CLI.Parsing.AST      # Abstract syntax tree
    │   └── Aclida.CLI.Parsing.Parser   # Token to AST conversion
    │
    ├── Aclida.CLI.Validation        # Validation framework
    │   └── Aclida.CLI.Validation.Relationships  # Mutual exclusion, dependencies
    │
    ├── Aclida.CLI.Suggestions       # Typo correction (Levenshtein)
    │
    ├── Aclida.CLI.Help              # Help pipeline (produces the help IR); v2 (ADR-0036): the
    │   │                              # pull facade (Section_Index, Kind_Of, Title_Of, Group_Count, Entry_At, …)
    │   │                              # over the owning handle; the IR records become private
    │   │                              # config-v2: Help_Layout + Help_Styles records, snapshotted into the
    │   │                              # document at build, read via Layout_Of / Styles_Of
    │   ├── Aclida.CLI.Help.Builder    # Command IR -> help IR (owns the heap document)
    │   ├── Aclida.CLI.Help.Renderer   # Help IR -> plain text; v2: Render_Section (default rendering of one section)
    │   ├── Aclida.CLI.Help.Layout     # Layout primitives (measure, wrap, pad); v2: String_Type primitives only
    │   ├── Aclida.CLI.Help.List_Layout  # v2: PRIVATE child — definition-list measure/render (not nameable by applications)
    │   └── Aclida.CLI.Help.Test_Seam  # Internal view, TEST PROJECT ONLY (libs/cli/tests/src; not shipped); v2: live
    │                                  # counters + layout fixture only (section reads go through the public facade)
    │                                  # Help.Builder.Test_Seam: same, for the overflow-routing tests (v2: routing fixture)
    │
    ├── Aclida.CLI.Errors            # CLI-specific error types
    │   # config-v2: Error_Styles palette, explicit parameter of Format_Error_Color
    │
    └── Aclida.CLI.Types             # Type system (ADR-0009)
        └── Aclida.CLI.Types.Constrained
            ├── Aclida.CLI.Types.Constrained.Integers
            ├── Aclida.CLI.Types.Constrained.Floats
            ├── Aclida.CLI.Types.Constrained.Fixed_Point
            ├── Aclida.CLI.Types.Constrained.Modular
            └── Aclida.CLI.Types.Constrained.Enumerations
```

## Package Structure (Actual API)

### Aclida.CLI.Commands.Root_Command (Entry Point - ADR-0013)

```ada
package Aclida.CLI.Commands.Root_Command is
   type Root_Command is tagged limited private;
   type Root_Command_Access is access all Root_Command;

   function New_Root_Command
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Handler     : Aclida.CLI.Execution.Command_Handler := null) return Root_Command_Access;

   --  Metadata
   procedure Set_Version (Root : Root_Command_Access; Version : String_Type);
   procedure Add_Author (Root : Root_Command_Access; Author : String_Type);
   procedure Set_Epilogue (Root : Root_Command_Access; Text : String_Type);
   procedure Set_Long_Description (Root : Root_Command_Access; Text : String_Type);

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
   procedure Set_Error (Ctx : in out Execution_Context; Message : String_Type);

   --  Metadata shared with hooks
   function Get_Metadata (Ctx : Execution_Context; Key : String_Type) return String_Type;
   procedure Set_Metadata (Ctx : in out Execution_Context; Key : String_Type; Value : String_Type);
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
     (Doc : Help_Document; Root : Root_Command_Access) return String_Type;
   function Render (Doc : Help_Document) return String_Type;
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
   function Title_Of (Document : Help_Document; Section : Section_Index) return String_Type;
   function Text_Of  (Document : Help_Document; Section : Section_Index) return String_Type;
   function Group_Count (Document : Help_Document; Section : Section_Index) return Natural;
   function Entry_Count (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural;
   function Entry_At (Document : Help_Document; Section : Section_Index; Group : Group_Index;
                      Position : Entry_Index) return Definition_Entry;   --  <= 8 KiB on every backend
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

### Fluent API Pattern

```ada
App := Create ("myapp")
   .Description ("My application")
   .Add_Option (Long ("verbose").Short ('v').Flag)
   .Add_Option (Long ("output").Short ('o').Value_Required)
   .Add_Argument (Named ("input").Required)
   .Handler (My_Handler'Access);
```

### Generic Types for Type Safety

```ada
generic
   type Value_Type is private;
   with function Parse (S : String) return Value_Type;
package Aclida.CLI.Typed_Options is
   type Typed_Option is new Option_Type with record
      Default : Value_Type;
   end record;

   function Get_Value (Opt : Typed_Option;
                       Ctx : Context) return Value_Type;
end Aclida.CLI.Typed_Options;
```

### Error Handling

```ada
type CLI_Error is (
   Unknown_Command,
   Unknown_Option,
   Missing_Required,
   Invalid_Value,
   Conflict_Error
);

type Error_Info is record
   Kind     : CLI_Error;
   Message  : Unbounded_String;
   Location : Natural;  -- Character position
   Suggestion : Unbounded_String;  -- Did you mean?
end record;
```
