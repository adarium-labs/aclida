# Building Blocks View

## Level 1: Framework Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                     Aclida Framework                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌────────┐ │
│  │             │  │             │  │             │  │        │ │
│  │    CLI      │  │   Prompts   │  │   Console   │  │Progress│ │
│  │   (core)    │  │  (future)   │  │  (future)   │  │(future)│ │
│  │             │  │             │  │             │  │        │ │
│  └─────────────┘  └─────────────┘  └─────────────┘  └────────┘ │
│         │                │                │              │       │
│         └────────────────┴────────────────┴──────────────┘       │
│                                  │                               │
│                                  ▼                               │
│                    ┌─────────────────────────┐                  │
│                    │    Common Utilities     │                  │
│                    │   (shared by all libs)  │                  │
│                    └─────────────────────────┘                  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

| Block | Responsibility | Status |
|-------|---------------|--------|
| CLI | Argument parsing, command structure, help generation | Phase 1 |
| Prompts | Interactive user input, menus, selections | Future |
| Console | ANSI colors, tables, styling | Future |
| Progress | Progress bars, spinners | Future |
| Common | Shared utilities, types | Phase 1 |

## Level 2: CLI Library Structure

```
┌─────────────────────────────────────────────────────────────────┐
│                        CLI Library                               │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                      Public API                           │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │ Command  │ │ Argument │ │  Option  │ │   Flag     │  │  │
│  │  │ Builder  │ │ Builder  │ │ Builder  │ │  Builder   │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                     Core Engine                           │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │  Parser  │ │Validator │ │ Executor │ │    Help    │  │  │
│  │  │          │ │          │ │          │ │  Generator │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│                              ▼                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                    Data Types                             │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────────┐  │  │
│  │  │ Command  │ │ Argument │ │  Parse   │ │   Error    │  │  │
│  │  │   Tree   │ │  Values  │ │  Result  │ │   Types    │  │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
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
