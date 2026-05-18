-------------------------------------------------------------------------------
--  Help Demo Handler - Command Handler for Help System Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Help_Demo_Handler
--
--  Purpose: Auxiliary handler for the help_demo example.
--
--  Responsibilities:
--    * Expose captured option and flag handles for demonstration purposes.
--    * Provide Handle_Demo that reads values through captured handles with
--      no Ctx.Get_Option_Or or Ctx.Get_Flag calls (FUNC-HCAA-002).
--
--  External Effects: Writes to Ada.Text_IO standard output.
--  Thread Safety: Not applicable (single-threaded CLI example).
--  SPARK Status: Not Applicable.

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Help;
with String_Types; use String_Types;

package Help_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hlp renames Aclida.CLI.Help;

   ---------------------------------------------------------------------------
   --  Captured Handles  (Registration Site)
   --
   --  Allocated at elaboration time.  Any main procedure that uses
   --  Handle_Demo must register these handles before calling Run.
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Format_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Help output format: terminal, markdown, man, color"));

   Input_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("input"),
        Short_Name  => 'i',
        Description => To_String_Type ("Input file to process"));

   Output_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("output"),
        Short_Name  => 'o',
        Description => To_String_Type ("Output file (default: stdout)"));

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   ---------------------------------------------------------------------------
   --  Handler
   --
   --  Reads all four handles — no Ctx lookups.
   --  @relation(FUNC-HCAA-002)
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   --  Handler that demonstrates help customization
   procedure Handle_Demo (Context : in out Ctx.Execution_Context);

   --  Determine help format from string value
   function Get_Help_Format (S : String) return Hlp.Help_Format;

   --  Generate custom help with examples and see_also references
   function Generate_Custom_Help
     (Registry : Cmd.Command_Registry; Root_Id : Cmd.Command_Id; Format : Hlp.Help_Format) return String;

end Help_Demo_Handler;
