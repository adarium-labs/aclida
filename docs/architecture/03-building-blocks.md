# Building Blocks View

## Level 1: Repository Structure

```
aclida/
├── libs/
│   ├── cli/              # MVP focus - Core CLI parsing
│   │   ├── src/
│   │   └── alire.toml
│   ├── prompts/          # Future - Interactive prompts
│   ├── console/          # Future - Terminal styling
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

## Level 2: Framework Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                     Aclida Framework                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌────────┐ │
│  │             │  │             │  │             │  │        │ │
│  │    CLI      │  │   Prompts   │  │   Console   │  │Progress│ │
│  │   (MVP)     │  │  (future)   │  │  (future)   │  │(future)│ │
│  │             │  │             │  │             │  │        │ │
│  └─────────────┘  └─────────────┘  └─────────────┘  └────────┘ │
│         │                │                │              │       │
│         └────────────────┴────────────────┴──────────────┘       │
│                                  │                               │
│                                  ▼                               │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                 Common Infrastructure                     │   │
│  │  ┌──────────────┐ ┌──────────────┐ ┌──────────────────┐ │   │
│  │  │Aclida.Strings│ │Aclida.Results│ │Aclida.Containers │ │   │
│  │  │  (ADR-0006)  │ │  (ADR-0010)  │ │                  │ │   │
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
| CLI | Argument parsing, command structure, help generation | MVP | ADR-0002, ADR-0007 |
| Prompts | Interactive user input, menus, selections | Future | - |
| Console | ANSI colors, tables, styling | Future | - |
| Progress | Progress bars, spinners | Future | - |
| Common | Shared utilities, types, result handling | MVP | ADR-0006, ADR-0010 |

## Level 3: CLI Library Structure

```
┌─────────────────────────────────────────────────────────────────┐
│                        CLI Library                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                 Public API (Aclida.CLI.*)                 │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │ Command  │ │ Argument │ │  Option  │ │   Flag     │  │  │
│  │  │ Builder  │ │ Builder  │ │ Builder  │ │  Builder   │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │           Internal Implementation (Aclida.CLI.Internal.*) │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │  Lexer   │ │  Parser  │ │Validator │ │    Help    │  │  │
│  │  │(ADR-0007)│ │(ADR-0007)│ │          │ │  Generator │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              Type System (Aclida.CLI.Types.*)             │  │
│  │  ┌──────────────┐ ┌───────────────┐ ┌─────────────────┐ │  │
│  │  │ Constrained  │ │  Constrained  │ │   Constrained   │ │  │
│  │  │   Integers   │ │    Floats     │ │  Enumerations   │ │  │
│  │  │  (ADR-0009)  │ │   (ADR-0009)  │ │    (ADR-0009)   │ │  │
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
│   SPARK Level: Silver (no runtime errors)                        │
├─────────────────────────────────────────────────────────────────┤
│ Layer 4: CLI Features                                            │
│   Commands, subcommands, options, flags, arguments              │
│   Requirements: FUNC-CMD-*, FUNC-PARSE-*                        │
│   SPARK Level: Silver                                            │
├─────────────────────────────────────────────────────────────────┤
│ Layer 3: Type System                                             │
│   Constrained types, validators, converters (ADR-0009)          │
│   Requirements: FUNC-VAL-*                                       │
│   SPARK Level: Gold (functional correctness)                     │
├─────────────────────────────────────────────────────────────────┤
│ Layer 2: Parsing                                                 │
│   Lexer + Parser separation (ADR-0007)                          │
│   Applicative pattern (ADR-0002)                                │
│   SPARK Level: Gold (functional correctness)                     │
├─────────────────────────────────────────────────────────────────┤
│ Layer 1: Foundation                                              │
│   Strings (ADR-0006), Results (ADR-0010), Containers            │
│   Vaton integration (ADR-0008)                                  │
│   SPARK Level: Gold (functional correctness)                     │
└─────────────────────────────────────────────────────────────────┘
```

### Layer Dependencies

| Layer | Depends On | SPARK Target |
|-------|------------|--------------|
| UX | Features, Parsing | Silver |
| CLI Features | Type System, Parsing | Silver |
| Type System | Parsing, Foundation | Gold |
| Parsing | Foundation | Gold |
| Foundation | Ada Standard Library, External Deps | Gold |

### Package Hierarchy

```
Aclida
├── Aclida.Strings              # Generic string abstraction (ADR-0006)
├── Aclida.Results              # Result types (ADR-0010)
├── Aclida.Containers           # SPARK-compatible containers
├── Aclida.Conversion           # Vaton-based conversion (ADR-0008)
│
└── Aclida.CLI                  # Main CLI package
    ├── Aclida.CLI.Commands     # Command definition API
    ├── Aclida.CLI.Options      # Option/flag definition API
    ├── Aclida.CLI.Arguments    # Argument definition API
    ├── Aclida.CLI.Help         # Help generation
    ├── Aclida.CLI.Types        # Type system (ADR-0009)
    │   ├── Aclida.CLI.Types.Integers
    │   ├── Aclida.CLI.Types.Floats
    │   ├── Aclida.CLI.Types.Enumerations
    │   └── Aclida.CLI.Types.Modular
    │
    └── Aclida.CLI.Internal     # Implementation (not for public use)
        ├── Aclida.CLI.Internal.Lexer     # Tokenization (ADR-0007)
        ├── Aclida.CLI.Internal.Parser    # Parsing (ADR-0007)
        ├── Aclida.CLI.Internal.Validator # Validation
        └── Aclida.CLI.Internal.Executor  # Command execution
```

## Package Structure

### Aclida.CLI (Root Package)

```ada
package Aclida.CLI is
   -- Main entry point, re-exports key types
end Aclida.CLI;
```

### Aclida.CLI.Commands

```ada
package Aclida.CLI.Commands is
   type Command_Type is tagged private;

   function Create (Name : String) return Command_Type;
   function Add_Command (Parent : Command_Type;
                         Child : Command_Type) return Command_Type;
   function Add_Option (Cmd : Command_Type;
                        Opt : Option_Type) return Command_Type;
   function Add_Argument (Cmd : Command_Type;
                          Arg : Argument_Type) return Command_Type;

   procedure Execute (Cmd : Command_Type);

private
   type Command_Type is tagged record
      Name        : Unbounded_String;
      Description : Unbounded_String;
      Options     : Option_List;
      Arguments   : Argument_List;
      Sub_Commands: Command_List;
      Handler     : Handler_Access;
   end record;
end Aclida.CLI.Commands;
```

### Aclida.CLI.Parser

```ada
package Aclida.CLI.Parser is
   -- SPARK-compatible parsing logic

   type Parse_Result is record
      Success : Boolean;
      Values  : Parsed_Values;
      Errors  : Error_List;
   end record;

   function Parse (Cmd  : Command_Type;
                   Args : String_Array) return Parse_Result
     with SPARK_Mode => On;
end Aclida.CLI.Parser;
```

### Aclida.CLI.Validation

```ada
package Aclida.CLI.Validation is
   type Validator is interface;

   function Validate (V     : Validator;
                      Value : String) return Boolean is abstract;

   -- Built-in validators
   type Range_Validator is new Validator with record
      Min, Max : Integer;
   end record;

   type Enum_Validator is new Validator with record
      Allowed : String_Set;
   end record;
end Aclida.CLI.Validation;
```

### Aclida.CLI.Help

```ada
package Aclida.CLI.Help is
   type Format is (Text, Man_Page, Markdown);

   function Generate (Cmd    : Command_Type;
                      Fmt    : Format := Text) return String;

   procedure Print_Help (Cmd : Command_Type);
end Aclida.CLI.Help;
```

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
