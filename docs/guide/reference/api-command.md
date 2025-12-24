# Command API Reference

## Overview

The `Command` type represents a CLI command or sub-command.

## Package

```ada
with Aclida.CLI.Commands;
```

## Types

### Command

```ada
type Command is tagged private;
```

Represents a command with its options, arguments, and sub-commands.

### Handler_Access

```ada
type Handler_Access is access procedure (Ctx : Context);
```

Pointer to a command handler procedure.

## Functions

### Create

```ada
function Create (Name : String) return Command;
```

Creates a new command with the given name.

**Parameters:**
- `Name` - Command name (used in command line)

**Returns:** New Command instance

**Example:**
```ada
App : Command := Create ("myapp");
```

### Description

```ada
function Description (Cmd : Command; Text : String) return Command;
```

Sets the command description shown in help.

**Parameters:**
- `Cmd` - Command to modify
- `Text` - Description text

**Returns:** Modified Command (for chaining)

**Example:**
```ada
App := Create ("myapp")
   .Description ("A useful application");
```

### Add_Argument

```ada
function Add_Argument (Cmd : Command; Arg : Argument) return Command;
```

Adds a positional argument to the command.

**Parameters:**
- `Cmd` - Command to modify
- `Arg` - Argument definition

**Returns:** Modified Command

**Example:**
```ada
App := Create ("copy")
   .Add_Argument (Named ("source").Required)
   .Add_Argument (Named ("dest").Required);
```

### Add_Option

```ada
function Add_Option (Cmd : Command; Opt : Option) return Command;
```

Adds an option (flag or value option) to the command.

**Parameters:**
- `Cmd` - Command to modify
- `Opt` - Option definition

**Returns:** Modified Command

**Example:**
```ada
App := Create ("myapp")
   .Add_Option (Long ("verbose").Short ('v').Flag)
   .Add_Option (Long ("output").Short ('o').Value_Required);
```

### Add_Command

```ada
function Add_Command (Parent : Command; Child : Command) return Command;
```

Adds a sub-command to the command.

**Parameters:**
- `Parent` - Parent command
- `Child` - Sub-command to add

**Returns:** Modified Parent Command

**Example:**
```ada
App := Create ("git")
   .Add_Command (Create ("clone").Handler (Clone_Handler'Access))
   .Add_Command (Create ("commit").Handler (Commit_Handler'Access));
```

### Handler

```ada
function Handler (Cmd : Command; H : Handler_Access) return Command;
```

Sets the handler procedure for the command.

**Parameters:**
- `Cmd` - Command to modify
- `H` - Handler procedure access

**Returns:** Modified Command

### Pre_Run

```ada
function Pre_Run (Cmd : Command; H : Handler_Access) return Command;
```

Sets a hook to run before the main handler.

### Post_Run

```ada
function Post_Run (Cmd : Command; H : Handler_Access) return Command;
```

Sets a hook to run after the main handler.

### Alias

```ada
function Alias (Cmd : Command; Name : String) return Command;
```

Adds an alias for the command.

**Example:**
```ada
App := Create ("remove")
   .Alias ("rm")
   .Alias ("delete");
```

## Procedures

### Execute

```ada
procedure Execute (Cmd : Command);
```

Parses command line arguments and executes the appropriate handler.

**Parameters:**
- `Cmd` - Root command to execute

**Exceptions:**
- `CLI_Error` - On parsing or validation failure

**Example:**
```ada
App : Command := Create ("myapp").Handler (Main'Access);
begin
   App.Execute;
exception
   when E : CLI_Error =>
      Put_Line (Standard_Error, Exception_Message (E));
      Set_Exit_Status (1);
end;
```

### Execute_With_Args

```ada
procedure Execute_With_Args (Cmd : Command; Args : String_Array);
```

Executes with explicit arguments (useful for testing).

**Parameters:**
- `Cmd` - Command to execute
- `Args` - Arguments to parse

## See Also

- [Argument API](api-argument.md)
- [Option API](api-option.md)
- [Context API](api-context.md)
