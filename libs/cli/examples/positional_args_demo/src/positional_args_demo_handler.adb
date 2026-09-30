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
--  Typed string positional args (Constrained.Strings.Create_Argument):
--    String_Opts.Has_Value (Handle)  -> Boolean
--    String_Opts.Get_Value (Handle)  -> String_Type
--
--  Typed positional args (Create_Argument):
--    Pkg.Has_Value (Handle)   -> Boolean
--    Pkg.Get_Value (Handle)   -> T  (direct Ada type, no manual parsing)
--
--  Type validation (range / enum membership) happens during parsing,
--  before this handler is ever called.
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with Positional_Args_Demo_Types;

package body Positional_Args_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Positional_Args_Demo_Types;
   package String_Opts renames Types.Strings;
   package Format_Opts renames Types.Format_Options;
   package Worker_Opts renames Types.Worker_Options;

   procedure Handle_Convert (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      -------------------------------------------------------------------------
      --  1 & 2. Typed string positional arguments
      -------------------------------------------------------------------------

      Input_Set  : constant Boolean := String_Opts.Has_Value (Types.Input_Arg);
      Output_Set : constant Boolean := String_Opts.Has_Value (Types.Output_Arg);

      Input_Value  : constant String :=
        (if Input_Set then To_Latin_1 (String_Opts.Get_Value (Types.Input_Arg)) else "(not provided)");
      Output_Value : constant String :=
        (if Output_Set then To_Latin_1 (String_Opts.Get_Value (Types.Output_Arg)) else "(not provided)");

      -------------------------------------------------------------------------
      --  3. Typed enum positional argument
      -------------------------------------------------------------------------

      Format : constant Types.Output_Format :=
        (if Format_Opts.Has_Value (Types.Format_Arg) then Format_Opts.Get_Value (Types.Format_Arg) else Types.Text);

      -------------------------------------------------------------------------
      --  4. Typed integer positional argument
      -------------------------------------------------------------------------

      Workers : constant Types.Worker_Count :=
        (if Worker_Opts.Has_Value (Types.Workers_Arg) then Worker_Opts.Get_Value (Types.Workers_Arg) else 1);

   begin
      IO.Put_Line ("=== Positional Arguments Demo ===");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 1: typed string <input>
      -------------------------------------------------------------------------
      IO.Put_Line ("1. Typed String Positional Argument  <input>  [required]");
      IO.Put_Line ("   Kind:        Strings.Create_Argument");
      IO.Put_Line ("   Access:      Strings.Has_Value / Strings.Get_Value (Types.Input_Arg)");
      IO.Put_Line ("   Future:      Add validator for file-path / URL / regex");
      IO.Put_Line ("   Value:       " & Input_Value);
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 2: typed string <output>
      -------------------------------------------------------------------------
      IO.Put_Line ("2. Typed String Positional Argument  <output>  [required]");
      IO.Put_Line ("   Kind:        Strings.Create_Argument");
      IO.Put_Line ("   Access:      Strings.Has_Value / Strings.Get_Value (Types.Output_Arg)");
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
      IO.Put_Line ("   Value:       " & Ada.Strings.Fixed.Trim (Types.Worker_Count'Image (Workers), Ada.Strings.Left));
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
         IO.Put_Line ("  converter convert input.txt output.bin binary");
         IO.Put_Line ("  converter convert input.txt output.json json 4");
         IO.Put_Line ("  converter convert --help");
      end if;

      IO.New_Line;
      IO.Put_Line ("Validation errors (try these):");
      IO.Put_Line ("  converter convert a.txt b.txt bad_format    -> enum validation error");
      IO.Put_Line ("  converter convert a.txt b.txt csv 99        -> range validation error");

   end Handle_Convert;

   -------------------------------------------------------------------------
   --  Archive Subcommand Handler
   -------------------------------------------------------------------------
   --  Demonstrates variadic positional argument access (1..infinity).
   --  Uses the captured-handle pattern for both single and multi-value args.
   --
   --  API demonstrated:
   --    Strings.Has_Value (Handle)       -> Boolean
   --    Strings.Get_Value (Handle)       -> String_Type  (first/only value)
   --    Strings.Value_Count (Handle)     -> Natural      (number of values)
   --    Strings.Get_Values (Handle)      -> Value_Vector (all values)
   --    Strings.Get_Value_At (Handle, N)   -> String_Type  (Nth value)
   -------------------------------------------------------------------------

   procedure Handle_Archive (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Output_Set   : constant Boolean := String_Opts.Has_Value (Types.Archive_Output_Arg);
      Output_Value : constant String :=
        (if Output_Set then To_Latin_1 (String_Opts.Get_Value (Types.Archive_Output_Arg)) else "(not provided)");

      Source_Count : constant Natural := String_Opts.Value_Count (Types.Archive_Sources_Arg);

   begin
      IO.Put_Line ("=== Archive Subcommand ===");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display single output argument
      -------------------------------------------------------------------------
      IO.Put_Line ("1. Single Required Positional Argument  <output>");
      IO.Put_Line ("   Kind:        Strings.Create_Argument (default arity: exactly 1)");
      IO.Put_Line ("   Access:      Strings.Has_Value / Strings.Get_Value");
      IO.Put_Line ("   Value:       " & Output_Value);
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display variadic sources argument
      -------------------------------------------------------------------------
      IO.Put_Line ("2. Required Variadic Positional Argument  <sources...>");
      IO.Put_Line ("   Kind:        Strings.Create_Argument with Arity => Ari.One_Plus");
      IO.Put_Line ("   Arity:       1 .. infinity (at least one source required)");
      IO.Put_Line ("   Access:      Strings.Value_Count, Strings.Get_Values, Strings.Get_Value_At");
      IO.Put_Line ("   Count:       " & Ada.Strings.Fixed.Trim (Natural'Image (Source_Count), Ada.Strings.Left));
      IO.New_Line;

      if Source_Count > 0 then
         IO.Put_Line ("   Sources:");
         for I in 1 .. Source_Count loop
            declare
               Source_Value : constant String := To_Latin_1 (String_Opts.Get_Value_At (Types.Archive_Sources_Arg, I));
            begin
               IO.Put_Line
                 ("     [" & Ada.Strings.Fixed.Trim (Natural'Image (I), Ada.Strings.Left) & "]  " & Source_Value);
            end;
         end loop;
      else
         IO.Put_Line ("   (no sources provided)");
      end if;

      IO.New_Line;

      -------------------------------------------------------------------------
      --  Simulate what the command would do
      -------------------------------------------------------------------------
      IO.Put_Line ("--- Simulated Output ---");

      if Output_Set and then Source_Count > 0 then
         IO.Put_Line ("Creating archive: " & Output_Value);
         IO.Put_Line ("Files included:   " & Ada.Strings.Fixed.Trim (Natural'Image (Source_Count), Ada.Strings.Left));
         for I in 1 .. Source_Count loop
            declare
               Source_Value : constant String := To_Latin_1 (String_Opts.Get_Value_At (Types.Archive_Sources_Arg, I));
            begin
               IO.Put_Line ("  + " & Source_Value);
            end;
         end loop;
      else
         IO.New_Line;
         IO.Put_Line ("Missing required arguments. Try:");
         IO.Put_Line ("  converter archive output.tar file1.txt file2.txt");
         IO.Put_Line ("  converter archive backup.zip src/*.c");
         IO.Put_Line ("  converter archive --help");
      end if;

      IO.New_Line;
      IO.Put_Line ("Variadic indicator in help:");
      IO.Put_Line ("  <sources...>  (or <sources…> with U+2026 on UTF-8 backends)");

   end Handle_Archive;

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("=== Positional Arguments Demo ===");
      IO.New_Line;
      IO.Put_Line ("Demonstrates positional argument kinds and variadic indicators.");
      IO.New_Line;
      IO.Put_Line ("Available subcommands:");
      IO.Put_Line ("  convert   - Convert a file to a different format");
      IO.Put_Line ("              Usage: converter convert <input> <output> <format> [workers]");
      IO.New_Line;
      IO.Put_Line ("  archive   - Create an archive from source files");
      IO.Put_Line ("              Usage: converter archive <output> <sources...>");
      IO.New_Line;
      IO.Put_Line ("Run 'converter --help' for full help.");
   end Handle_Root;

end Positional_Args_Demo_Handler;
