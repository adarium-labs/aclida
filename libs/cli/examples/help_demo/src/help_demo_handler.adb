-------------------------------------------------------------------------------
--  Help Demo Handler - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler body for the help_demo example.
--  All option and flag values are read through the captured handles declared
--  in Help_Demo_Handler.  No Ctx.Get_Option_Or or Ctx.Get_Flag calls are
--  made here (FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-005).
--

with Ada.Text_IO;

package body Help_Demo_Handler is

   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Get Help Format from String
   ---------------------------------------------------------------------------

   function Get_Help_Format (S : String) return Hlp.Help_Format is
   begin
      if S = "markdown" or else S = "md" then
         return Hlp.Format_Markdown;
      elsif S = "man" or else S = "manpage" then
         return Hlp.Format_Man_Page;
      elsif S = "color" then
         return Hlp.Format_Terminal_Color;
      else
         return Hlp.Format_Terminal;
      end if;
   end Get_Help_Format;

   ---------------------------------------------------------------------------
   --  Generate Custom Help with Examples and See Also
   ---------------------------------------------------------------------------

   function Generate_Custom_Help
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Format : Hlp.Help_Format) return String
   is
      Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
   begin
      --  Add comprehensive examples
      Hlp.Add_Example
        (Help_Data, To_String_Type ("Basic file processing"), To_String_Type ("help_demo --input data.txt"));

      Hlp.Add_Example
        (Help_Data,
         To_String_Type ("Process with output file"),
         To_String_Type ("help_demo -i input.txt -o output.txt"));

      Hlp.Add_Example
        (Help_Data, To_String_Type ("Verbose processing"), To_String_Type ("help_demo --input data.txt --verbose"));

      Hlp.Add_Example (Help_Data, To_String_Type ("Get markdown help"), To_String_Type ("help_demo --format=markdown"));

      Hlp.Add_Example (Help_Data, To_String_Type ("Get man page help"), To_String_Type ("help_demo --format=man"));

      --  Add see also references
      Hlp.Add_See_Also (Help_Data, To_String_Type ("flags_demo"));
      Hlp.Add_See_Also (Help_Data, To_String_Type ("options_demo"));
      Hlp.Add_See_Also (Help_Data, To_String_Type ("validation_app"));

      --  Generate and return help
      return Hlp.To_String (Hlp.Generate_Help (Registry, Root_Id, Format, Help_Data));
   end Generate_Custom_Help;

   ---------------------------------------------------------------------------
   --  Main Handler
   --
   --  Reads all captured handles — no Ctx.Get_Option_Or or Ctx.Get_Flag.
   --  @relation(FUNC-HCAA-002)
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Demo (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Resolve option values through captured handles.
      Format_Str : constant String :=
        (if Format_Option.Is_Set then To_Latin_1 (Args.Get_Value (Format_Option)) else "");
      Input_Str  : constant String := (if Input_Option.Is_Set then To_Latin_1 (Args.Get_Value (Input_Option)) else "");
      Output_Str : constant String :=
        (if Output_Option.Is_Set then To_Latin_1 (Args.Get_Value (Output_Option)) else "");
      --  Read flag state through captured handle.
      Verbose    : constant Boolean := Verbose_Flag.Is_Set;
   begin
      -------------------------------------------------------------------------
      --  If --format is provided without --input, show custom formatted help
      -------------------------------------------------------------------------
      if Format_Str /= "" and then Input_Str = "" then
         --  Note: In real usage, you'd pass these through custom metadata.
         --  For now, just show a message about the format.
         IO.Put_Line ("Use --help for help, or specify --input for " & "processing.");
         IO.Put_Line ("Format '" & Format_Str & "' requires custom help data.");
         IO.New_Line;
         IO.Put_Line ("The --format option demonstrates that different " & "help formats");
         IO.Put_Line ("(terminal, markdown, man, color) can be generated " & "using:");
         IO.Put_Line ("  Aclida.CLI.Help.Generate_Help with custom " & "Help_Data");
         return;
      end if;

      -------------------------------------------------------------------------
      --  Normal Execution - Check for required input
      -------------------------------------------------------------------------
      if Input_Str = "" then
         IO.Put_Line ("No input file specified. Use --help for usage.");
         return;
      end if;

      IO.Put_Line ("=== Help Demo Processing ===");
      IO.New_Line;

      if Verbose then
         IO.Put_Line ("[Verbose] Starting file processing...");
      end if;

      IO.Put_Line ("Input:  " & Input_Str);
      IO.Put_Line ("Output: " & (if Output_Str /= "" then Output_Str else "stdout"));

      if Verbose then
         IO.Put_Line ("[Verbose] Processing complete.");
      end if;

      IO.New_Line;
      IO.Put_Line ("Processing complete. (This is a demo - no actual " & "processing occurs.)");
      IO.New_Line;
      IO.Put_Line ("Try 'help_demo --help' to see help output.");

   end Handle_Demo;

end Help_Demo_Handler;
