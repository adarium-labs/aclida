-------------------------------------------------------------------------------
--  Aclida_Help_Encoding_Tests - UTF-8 bytes of generated help (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-013) @relation(FUNC-HELP-014)

with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;
with String_Types.Text_IO;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Help_Encoding_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  U+2026 in UTF-8, and the start of the same bytes encoded a second time
   ELLIPSIS       : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
   DOUBLE_ENCODED : constant String := Character'Val (16#C3#) & Character'Val (16#A2#) & Character'Val (16#C2#);

   function Has (Help : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Help, Pattern) > 0);

   procedure Assert_Ellipsis (Help : String; Placeholder : String; Label : String) is
   begin
      Assert
        (Has (Help, Placeholder & ELLIPSIS),
         Label & ": '" & Placeholder & "' must be followed by U+2026 (e2 80 a6); help was:" & ASCII.LF & Help);
      Assert (not Has (Help, DOUBLE_ENCODED), Label & ": no double-encoded bytes (c3 a2 c2 ...)");
   end Assert_Ellipsis;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Help_Encoding_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_Encoding_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Help_Encoding_Test);

   overriding
   function Name (T : Help_Encoding_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help encoding: variadic ellipsis bytes (KI-021)");
   end Name;

   --  ls_like: direct-mode root, optional variadic positional, a flag.
   --  @relation(FUNC-HELP-013) @relation(FUNC-HELP-014)
   procedure Test_Direct_Root_Optional_Variadic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.12 llr_12_help.13
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"ls_like", Description => +"An ls-like command in Ada");
   begin
      Root.Set_Version (App, +"1.0.0");
      Root.Set_Direct_Mode (App);
      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => +"all",
            Short_Name  => 'a',
            Description => +"Include directory entries whose names begin with a dot (`.`)"));
      Root.Add_Argument
        (App,
         Strings.Create_Argument
           (Name        => +"directories",
            Description => +"Directories to list (default: the current directory)",
            Arity_In    => Aclida.CLI.Arity.Any_Count));
      Assert_Ellipsis (To_UTF_8 (Root.Generate_Help (App, Width => 80)), "[directories", "width 80");
      Assert_Ellipsis (To_UTF_8 (Root.Generate_Help (App, Width => 200)), "[directories", "width 200");

      --  With a sub-command, as after Run installed the built-ins
      --  (`[COMMAND]` in the usage line, a Commands section).
      declare
         Sub    : Cmd.Command := Cmd.Make_Command (+"version", +"Display version information");
         Sub_Id : Cmd.Command_Id;
      begin
         Root.Add_Subcommand (App, Sub, Sub_Id);
         Assert_Ellipsis (To_UTF_8 (Root.Generate_Help (App, Width => 80)), "[directories", "with a sub-command");
      end;
   end Test_Direct_Root_Optional_Variadic;

   --  positional_args_demo: required variadic positional of a sub-command.
   --  @relation(FUNC-HELP-013) @relation(FUNC-HELP-014)
   procedure Test_Subcommand_Required_Variadic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.12 llr_12_help.13
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command (Name => +"converter");
      Archive : Cmd.Command := Cmd.Make_Command (+"archive", +"Create an archive");
      Sub_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Archive, Sub_Id);
      Root.Add_Argument
        (App,
         Sub_Id,
         Strings.Create_Argument
           (Name => +"sources", Description => +"Files to archive", Arity_In => Aclida.CLI.Arity.One_Plus));
      Assert_Ellipsis (To_UTF_8 (Root.Generate_Help (App, Sub_Id, Width => 80)), "<sources", "sub-command");
   end Test_Subcommand_Required_Variadic;

   --  The help written through the text I/O layer keeps the ellipsis bytes
   --  when the output file uses the UTF-8 wide-character method (what
   --  -gnatW8 on the main gives stdout): KI-021, fixed in anystrings.
   --  @relation(FUNC-HELP-013) @relation(FUNC-HELP-014)
   procedure Test_Written_Help_Under_WCEM_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.12 llr_12_help.13
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Root.New_Root_Command (Name => +"ls_like");
      Path : constant String := "/tmp/aclida_help_wcem8.txt";
      File : Ada.Text_IO.File_Type;
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument
        (App,
         Strings.Create_Argument
           (Name => +"directories", Description => +"Directories", Arity_In => Aclida.CLI.Arity.Any_Count));
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path, Form => "WCEM=8");
      String_Types.Text_IO.Put_Line (File, Root.Generate_Help (App, Width => 80));
      Ada.Text_IO.Close (File);
      declare
         Input  : Ada.Streams.Stream_IO.File_Type;
         Size   : constant Natural := Natural (Ada.Directories.Size (Path));
         Buffer : String (1 .. Size);
      begin
         Ada.Streams.Stream_IO.Open (Input, Ada.Streams.Stream_IO.In_File, Path);
         String'Read (Ada.Streams.Stream_IO.Stream (Input), Buffer);
         Ada.Streams.Stream_IO.Close (Input);
         Ada.Directories.Delete_File (Path);
         Assert_Ellipsis (Buffer, "[directories", "written under WCEM=8");
      end;
   end Test_Written_Help_Under_WCEM_8;

   overriding
   procedure Register_Tests (T : in out Help_Encoding_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_Written_Help_Under_WCEM_8'Access,
          AUnit.Format ("Help written under WCEM=8 keeps U+2026 (-gnatW8 main)")));
      Add_Routine
        (T,
         (Test_Direct_Root_Optional_Variadic'Access,
          AUnit.Format ("Direct-mode root, optional variadic positional (ls_like)")));
      Add_Routine
        (T,
         (Test_Subcommand_Required_Variadic'Access,
          AUnit.Format ("Sub-command, required variadic positional (positional_args_demo)")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Help_Encoding_Test));
      return Result;
   end Suite;

end Aclida_Help_Encoding_Tests;
