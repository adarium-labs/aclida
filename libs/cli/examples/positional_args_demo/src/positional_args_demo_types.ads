-------------------------------------------------------------------------------
--  Positional Args Demo Types - Type Definitions for Positional Args Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This package defines the custom types and positional argument definitions
--  for the positional_args_demo example, demonstrating all three positional
--  argument kinds:
--
--    1. String (New_Argument) — untyped, value stored as String_Type.
--       The foundation for future constraints (URL, file path, regex, etc.).
--
--    2. Typed Enum (Create_Argument from Constrained.Enumerations) — the
--       framework converts the token to the enum type automatically and
--       rejects invalid values before the handler runs.
--
--    3. Typed Integer (Create_Argument from Constrained.Integers) — automatic
--       range validation; supports an optional default value.
--
--  All argument accesses are declared here so both the main procedure and
--  the handler can reference the same registered instances.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with String_Types; use String_Types;

package Positional_Args_Demo_Types is

   package Args renames Aclida.CLI.Arguments;

   ---------------------------------------------------------------------------
   --  Typed Enum: Output Format
   ---------------------------------------------------------------------------

   --  Enumeration of supported output formats.
   --  Constrained.Enumerations will accept "text", "binary", "csv", "json"
   --  (case-insensitive) and reject anything else with a clear parse error.
   type Output_Format is (Text, Binary, Csv, Json);

   package Format_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);

   ---------------------------------------------------------------------------
   --  Typed Integer: Worker Count
   ---------------------------------------------------------------------------

   --  Number of parallel workers: must be between 1 and 16.
   --  The range constraint is validated automatically at parse time.
   type Worker_Count is range 1 .. 16;

   package Worker_Options is new Aclida.CLI.Types.Constrained.Integers (T => Worker_Count);

   ---------------------------------------------------------------------------
   --  Argument Definitions (shared between main procedure and handler)
   ---------------------------------------------------------------------------

   --  1. String positional argument: <input>
   --
   --  Created with New_Argument — no type conversion, value stays as
   --  String_Type. Required (default arity is Required_Single_Arity).
   --  Handler accesses it via: Ctx.Get_Argument (Context, "input").Value
   --
   --  Future extension point: add a custom validator that checks whether
   --  the value is a valid file path, URL, regex pattern, etc.
   Input_Arg : Args.Argument_Access :=
     Args.New_Argument (Name => To_String_Type ("input"), Description => To_String_Type ("Input file path"));

   --  2. String positional argument: <output>
   --
   --  Same untyped pattern as Input_Arg. Both demonstrate that string
   --  positional args share the same New_Argument factory regardless of
   --  their semantic role.
   Output_Arg : Args.Argument_Access :=
     Args.New_Argument (Name => To_String_Type ("output"), Description => To_String_Type ("Output file path"));

   --  3. Typed enum positional argument: <format>
   --
   --  Created with Format_Options.Create_Argument — the token is converted
   --  to Output_Format at parse time. Invalid values produce a parse error
   --  listing all allowed values before the handler is called.
   --  Handler accesses it via:
   --    Format_Options.Get_Value (Ctx.Get_Argument_Ref (Context, "format"))
   Format_Arg : Args.Argument_Access :=
     Format_Options.Create_Argument
       (Name => To_String_Type ("format"), Description => To_String_Type ("Output format (text, binary, csv, json)"));

   --  4. Typed integer positional argument: [workers]
   --
   --  Created with Worker_Options.Create_Argument + Default => 1.
   --  The Optional_Single_Arity makes the argument non-mandatory; when
   --  absent the stored default (1) is already available via Get_Value.
   --  Handler accesses it via:
   --    Worker_Options.Get_Value (Ctx.Get_Argument_Ref (Context, "workers"))
   Workers_Arg : Args.Argument_Access :=
     Worker_Options.Create_Argument
       (Name        => To_String_Type ("workers"),
        Description => To_String_Type ("Number of worker threads (1..16)"),
        Arity_In    => Args.Optional_Single_Arity,
        Default     => 1);

end Positional_Args_Demo_Types;
