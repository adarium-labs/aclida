-------------------------------------------------------------------------------
--  Positional Args Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This handler demonstrates TYPE-SAFE positional argument access using
--  the captured-handle pattern (FUNC-HCAA-002, ADR-0015):
--
--  All argument handles are declared in Positional_Args_Demo_Types and
--  shared between the registration site and this handler.  No
--  Ctx.Get_Argument or Ctx.Get_Argument_Ref calls are made here.
--
--  String positional args (New_Argument):
--    Handle.Is_Set  -> Boolean
--    Args.Get_Value (Handle)  -> String_Type
--
--  Typed positional args (Create_Argument):
--    Pkg.Has_Value (Handle)   -> Boolean
--    Pkg.Get_Value (Handle)   -> T  (direct Ada type, no manual parsing)
--
--  Type validation (range / enum membership) happens during parsing,
--  before this handler is ever called.
--
--  String positional args (New_Argument):
--    if Types.Input_Arg.Is_Set then
--       Ada.Text_IO.Put_Line (To_Latin_1 (Args.Get_Value (Types.Input_Arg)));
--    end if;
--
--  Typed positional args (Create_Argument):
--    Value := Pkg.Get_Value (Types.Format_Arg);   -- direct Ada type, no manual parsing
--
--  The captured handles are library-level constants in
--  Positional_Args_Demo_Types — the same objects registered with
--  Root.Add_Option in the main procedure.  No by-name context lookup
--  (Ctx.Get_Argument / Ctx.Get_Argument_Ref) is required or available.
--
--  Type validation (range / enum membership) happens during parsing,
--  before this handler is ever called.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Positional_Args_Demo_Types;

package body Positional_Args_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Args renames Aclida.CLI.Arguments;
   package Types renames Positional_Args_Demo_Types;
   package Format_Opts renames Types.Format_Options;
   package Worker_Opts renames Types.Worker_Options;

   procedure Handle_Convert (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      -------------------------------------------------------------------------
      --  1 & 2. String positional arguments
      --
      --  Read directly through captured handles (FUNC-HCAA-002).
      --  Is_Set returns True when the token was supplied on the command line.
      --  Get_Value returns the raw String_Type value.
      -------------------------------------------------------------------------

      Input_Set  : constant Boolean := Types.Input_Arg.Is_Set;
      Output_Set : constant Boolean := Types.Output_Arg.Is_Set;

      Input_Value  : constant String :=
        (if Input_Set then To_Latin_1 (Args.Get_Value (Types.Input_Arg)) else "(not provided)");
      Output_Value : constant String :=
        (if Output_Set then To_Latin_1 (Args.Get_Value (Types.Output_Arg)) else "(not provided)");

      -------------------------------------------------------------------------
      --  3. Typed enum positional argument
      --
      --  Format_Opts.Has_Value / Get_Value through the shared handle —
      --  no Ctx.Get_Argument_Ref call needed (FUNC-HCAA-002).
      -------------------------------------------------------------------------

      Format : constant Types.Output_Format :=
        (if Format_Opts.Has_Value (Types.Format_Arg) then Format_Opts.Get_Value (Types.Format_Arg) else Types.Text);

      -------------------------------------------------------------------------
      --  4. Typed integer positional argument
      --
      --  Same pattern — Worker_Opts through the shared handle.
      --  When absent, the default (1) is already stored in the argument.
      -------------------------------------------------------------------------

      Workers : constant Types.Worker_Count :=
        (if Worker_Opts.Has_Value (Types.Workers_Arg) then Worker_Opts.Get_Value (Types.Workers_Arg) else 1);

   begin
      IO.Put_Line ("=== Positional Arguments Demo ===");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 1: string <input>
      -------------------------------------------------------------------------
      IO.Put_Line ("1. String Positional Argument  <input>  [required]");
      IO.Put_Line ("   Kind:        Untyped (New_Argument)");
      IO.Put_Line ("   Access:      Types.Input_Arg.Is_Set / Args.Get_Value (Types.Input_Arg)");
      IO.Put_Line ("   Future:      Add validator for file-path / URL / regex");
      IO.Put_Line ("   Value:       " & Input_Value);
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 2: string <output>
      -------------------------------------------------------------------------
      IO.Put_Line ("2. String Positional Argument  <output>  [required]");
      IO.Put_Line ("   Kind:        Untyped (New_Argument)");
      IO.Put_Line ("   Access:      Types.Output_Arg.Is_Set / Args.Get_Value (Types.Output_Arg)");
      IO.Put_Line ("   Value:       " & Output_Value);
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 3: typed enum <format>
      -------------------------------------------------------------------------
      IO.Put_Line ("3. Typed Enum Positional Argument  <format>  [required]");
      IO.Put_Line ("   Kind:        Format_Options.Create_Argument");
      IO.Put_Line ("   Allowed:     text, binary, csv, json  (case-insensitive)");
      IO.Put_Line ("   Access:      Format_Options.Get_Value (Types.Format_Arg)");
      IO.Put_Line ("   Validation:  enum membership checked at parse time");
      IO.Put_Line ("   Value:       " & Types.Output_Format'Image (Format));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 4: typed integer [workers]
      -------------------------------------------------------------------------
      IO.Put_Line ("4. Typed Integer Positional Argument  [workers]  [optional, default: 1]");
      IO.Put_Line ("   Kind:        Worker_Options.Create_Argument");
      IO.Put_Line ("   Range:       1 .. 16  (validated at parse time)");
      IO.Put_Line ("   Access:      Worker_Options.Get_Value (Types.Workers_Arg)");
      IO.Put_Line ("   Validation:  range constraint checked at parse time");
      IO.Put_Line ("   Value:      " & Types.Worker_Count'Image (Workers));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Simulate what the command would do
      -------------------------------------------------------------------------
      IO.Put_Line ("--- Simulated Output ---");

      if Input_Set and then Output_Set then
         IO.Put_Line ("Converting " & Input_Value & " -> " & Output_Value);
         IO.Put_Line ("Format:  " & Types.Output_Format'Image (Format));
         IO.Put_Line ("Workers:" & Types.Worker_Count'Image (Workers));
      else
         IO.New_Line;
         IO.Put_Line ("Missing required arguments. Try:");
         IO.Put_Line ("  converter input.txt output.bin binary");
         IO.Put_Line ("  converter input.txt output.json json 4");
         IO.Put_Line ("  converter --help");
      end if;

      IO.New_Line;
      IO.Put_Line ("Validation errors (try these):");
      IO.Put_Line ("  converter a.txt b.txt bad_format    -> enum validation error");
      IO.Put_Line ("  converter a.txt b.txt csv 99        -> range validation error");

   end Handle_Convert;

end Positional_Args_Demo_Handler;
