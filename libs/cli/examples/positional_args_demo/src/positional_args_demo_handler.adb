-------------------------------------------------------------------------------
--  Positional Args Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This handler demonstrates TYPE-SAFE positional argument access:
--
--  String positional args (New_Argument):
--    Result := Ctx.Get_Argument (Context, To_String_Type ("name"));
--    if Result.Found then ... Result.Value ...
--
--  Typed positional args (Create_Argument):
--    Ref   := Ctx.Get_Argument_Ref (Context, To_String_Type ("name"));
--    Value := Pkg.Get_Value (Ref);   --  direct Ada type, no manual parsing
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

   use type Args.Argument_Access;

   procedure Handle_Convert (Context : in out Ctx.Execution_Context) is

      -------------------------------------------------------------------------
      --  1 & 2. String positional arguments
      --
      --  Get_Argument by name returns Argument_Result (Found + Value).
      --  Value is String_Type — no automatic conversion, no type safety.
      --  This is the base form; validators can be layered on top later.
      -------------------------------------------------------------------------

      Input_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, To_String_Type ("input"));

      Output_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, To_String_Type ("output"));

      -------------------------------------------------------------------------
      --  3. Typed enum positional argument
      --
      --  Get_Argument_Ref returns the Argument_Access registered for "format".
      --  Format_Opts.Get_Value converts it to Output_Format — no string
      --  parsing in the handler; that happened at parse time.
      -------------------------------------------------------------------------

      Format_Ref : constant Args.Argument_Access := Ctx.Get_Argument_Ref (Context, To_String_Type ("format"));

      Format : constant Types.Output_Format :=
        (if Format_Ref /= null and then Format_Opts.Has_Value (Format_Ref)
         then Format_Opts.Get_Value (Format_Ref)
         else Types.Text);

      -------------------------------------------------------------------------
      --  4. Typed integer positional argument
      --
      --  Same pattern as Format: Get_Argument_Ref then Worker_Opts.Get_Value.
      --  When absent, the default (1) is already stored in the argument, so
      --  Has_Value returns True and Get_Value returns 1.
      -------------------------------------------------------------------------

      Workers_Ref : constant Args.Argument_Access := Ctx.Get_Argument_Ref (Context, To_String_Type ("workers"));

      Workers : constant Types.Worker_Count :=
        (if Workers_Ref /= null and then Worker_Opts.Has_Value (Workers_Ref)
         then Worker_Opts.Get_Value (Workers_Ref)
         else 1);

   begin
      IO.Put_Line ("=== Positional Arguments Demo ===");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 1: string <input>
      -------------------------------------------------------------------------
      IO.Put_Line ("1. String Positional Argument  <input>  [required]");
      IO.Put_Line ("   Kind:        Untyped (New_Argument)");
      IO.Put_Line ("   Access:      Ctx.Get_Argument (Context, ""input"").Value");
      IO.Put_Line ("   Future:      Add validator for file-path / URL / regex");
      IO.Put_Line
        ("   Value:       " & (if Input_Result.Found then To_Latin_1 (Input_Result.Value) else "(not provided)"));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 2: string <output>
      -------------------------------------------------------------------------
      IO.Put_Line ("2. String Positional Argument  <output>  [required]");
      IO.Put_Line ("   Kind:        Untyped (New_Argument)");
      IO.Put_Line ("   Access:      Ctx.Get_Argument (Context, ""output"").Value");
      IO.Put_Line
        ("   Value:       " & (if Output_Result.Found then To_Latin_1 (Output_Result.Value) else "(not provided)"));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 3: typed enum <format>
      -------------------------------------------------------------------------
      IO.Put_Line ("3. Typed Enum Positional Argument  <format>  [required]");
      IO.Put_Line ("   Kind:        Format_Options.Create_Argument");
      IO.Put_Line ("   Allowed:     text, binary, csv, json  (case-insensitive)");
      IO.Put_Line ("   Access:      Format_Options.Get_Value (Ctx.Get_Argument_Ref (...))");
      IO.Put_Line ("   Validation:  enum membership checked at parse time");
      IO.Put_Line ("   Value:       " & Types.Output_Format'Image (Format));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Display argument 4: typed integer [workers]
      -------------------------------------------------------------------------
      IO.Put_Line ("4. Typed Integer Positional Argument  [workers]  [optional, default: 1]");
      IO.Put_Line ("   Kind:        Worker_Options.Create_Argument");
      IO.Put_Line ("   Range:       1 .. 16  (validated at parse time)");
      IO.Put_Line ("   Access:      Worker_Options.Get_Value (Ctx.Get_Argument_Ref (...))");
      IO.Put_Line ("   Validation:  range constraint checked at parse time");
      IO.Put_Line ("   Value:      " & Types.Worker_Count'Image (Workers));
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Simulate what the command would do
      -------------------------------------------------------------------------
      IO.Put_Line ("--- Simulated Output ---");

      if Input_Result.Found and then Output_Result.Found then
         IO.Put_Line ("Converting " & To_Latin_1 (Input_Result.Value) & " -> " & To_Latin_1 (Output_Result.Value));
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
