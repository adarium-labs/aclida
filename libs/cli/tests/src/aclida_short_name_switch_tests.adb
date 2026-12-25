-------------------------------------------------------------------------------
--  Aclida_Short_Name_Switch_Tests - Unicode short names end to end (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(llr_1_cmd.15) @relation(llr_8_parse.22) @relation(llr_21_command_ir_json_dump.5)

with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Short_Name_Switch_Tests is

   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;

   --  The UTF-8 octets of U+00E9 (e-acute), built from octets: the source is ASCII.
   E_ACUTE : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   --  The short name U+00E9 as a code point (Short_Names.Is_Valid_Short_Name: Ll).
   E_ACUTE_Short : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);

   function Has (Text : String; Needle : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Needle) > 0);

   ---------------------------------------------------------------------------
   --  Test cases: built-in help and version spellings (llr_1_cmd.15)
   ---------------------------------------------------------------------------

   --  Without a user -h, the built-in help keeps -h.
   procedure Test_Builtin_Help_Keeps_H (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "-h prints the built-in help: " & Run.Stderr);
         Assert (Has (Run.Stdout, "-h, --help"), "the built-in help row is -h, --help: " & Run.Stdout);
      end;
   end Test_Builtin_Help_Keeps_H;

   --  A user -h takes the spelling: the built-in help shows --help alone,
   --  -h goes to the user flag, and -? is not the help flag.
   procedure Test_User_H_Leaves_Help_Long_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Host : constant Args.Flag_Access := Args.New_Flag (Long_Name => "host", Short_Name => 'h', Description => "Host");
   begin
      Root.Add_Flag (App, Host);

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Run.Code = Root.Exit_Success and then not Root_Ran, "--help prints help: " & Run.Stderr);
         Assert (Has (Run.Stdout, "--help"), "the help shows --help: " & Run.Stdout);
         Assert (not Has (Run.Stdout, "-h, --help"), "the user -h takes the spelling: " & Run.Stdout);
         Assert (not Has (Run.Stdout, "-?"), "no -? alias in the help: " & Run.Stdout);
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-h");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "-h reaches the user flag: " & Run.Stderr);
         Assert (Args.Is_Set (Host), "-h sets the user flag");
      end;
   end Test_User_H_Leaves_Help_Long_Only;

   --  -? is never the help flag, with or without a user -h.
   procedure Test_Question_Mark_Is_Never_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Host : constant Args.Flag_Access := Args.New_Flag (Long_Name => "host", Short_Name => 'h', Description => "Host");
   begin
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-?");
      begin
         Assert (Run.Code /= Root.Exit_Success, "-? is not an option when no -h is taken");
         Assert (not Has (Run.Stdout, "Usage:"), "-? prints no help");
         Assert (not Root_Ran, "-? runs no handler");
      end;

      Root.Add_Flag (App, Host);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-?");
      begin
         Assert (Run.Code /= Root.Exit_Success, "-? is not an option when -h is taken");
         Assert (not Has (Run.Stdout, "Usage:"), "-? prints no help when -h is taken");
         Assert (not Root_Ran, "-? runs no handler when -h is taken");
      end;
   end Test_Question_Mark_Is_Never_Help;

   --  A user -V takes the spelling; --version still prints the built-in version.
   procedure Test_User_V_Takes_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'V', Description => "Verbose");
   begin
      Root.Add_Flag (App, Verbose);

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "-V reaches the user flag: " & Run.Stderr);
         Assert (Args.Is_Set (Verbose), "-V sets the user flag");
      end;

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success, "--version still exits 0: " & Run.Stderr);
      end;
   end Test_User_V_Takes_Spelling;

   ---------------------------------------------------------------------------
   --  Test cases: non-ASCII short name end to end (llr_8_parse.22,
   --  llr_21_command_ir_json_dump.5)
   ---------------------------------------------------------------------------

   --  -e-acute x and -e-acute=x parse to x; the help shows -e-acute, --encoding; the Command
   --  IR carries the short name in UTF-8; an ASCII short name gives the same
   --  shape.
   procedure Test_Non_ASCII_Short_Name_End_To_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);

      --  Parses Line on a fresh root and checks that encoding binds x.
      procedure Check_Binds_X (Line : String) is
         App : constant Root.Root_Command_Access := New_App;
         Enc : constant Args.Argument_Access :=
           String_Args.Create_Option (Long_Name => "encoding", Short_Name => E_ACUTE_Short, Description => "Encoding");
      begin
         Root.Add_Option (App, Enc);
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
         begin
            Assert (Run.Code = Root.Exit_Success, Line & " must succeed: " & Run.Stderr);
            Assert (Values_Image (Enc) = "x", Line & " must bind x, got " & Values_Image (Enc));
         end;
      end Check_Binds_X;
   begin
      Check_Binds_X ("-" & E_ACUTE & " x");
      Check_Binds_X ("-" & E_ACUTE & "=x");

      declare
         App : constant Root.Root_Command_Access := New_App;
         Enc : constant Args.Argument_Access :=
           String_Args.Create_Option (Long_Name => "encoding", Short_Name => E_ACUTE_Short, Description => "Encoding");
      begin
         Root.Add_Option (App, Enc);
         declare
            Help : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
         begin
            Assert
              (Has (Help.Stdout, "-" & E_ACUTE & ", --encoding"),
               "the help row is -e-acute, --encoding (UTF-8): " & Help.Stdout);
         end;
         declare
            Dump : constant Integ.Captured_Run := Integ.Run_Captured (App, "__dump-registry");
         begin
            Assert (Dump.Code = Root.Exit_Success, "__dump-registry exits 0: " & Dump.Stderr);
            Assert
              (Has (Dump.Stdout, """-\u00e9"""),
               "the IR escapes the short name as \u00e9 in aliases (llr_21_command_ir_json_dump.5): " & Dump.Stdout);
            Assert (Has (Dump.Stdout, """--encoding"""), "the IR carries --encoding");
            Assert (Dump.Stdout'Length > 0 and then Dump.Stdout (Dump.Stdout'First) = '{', "the IR is a JSON object");
         end;
      end;
   end Test_Non_ASCII_Short_Name_End_To_End;

   --  An ASCII short name gives the same kind of output: -e, --encoding.
   procedure Test_ASCII_Short_Name_Same_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Enc : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "encoding", Short_Name => 'e', Description => "Encoding");
   begin
      Root.Add_Option (App, Enc);
      declare
         Help : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Has (Help.Stdout, "-e, --encoding"), "the ASCII help row is -e, --encoding: " & Help.Stdout);
      end;
      declare
         Dump : constant Integ.Captured_Run := Integ.Run_Captured (App, "__dump-registry");
      begin
         Assert (Has (Dump.Stdout, """-e"""), "the IR carries -e: " & Dump.Stdout);
      end;
   end Test_ASCII_Short_Name_Same_Shape;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   type Short_Name_Switch_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Short_Name_Switch_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Short_Name_Switch_Test);

   overriding
   function Name (T : Short_Name_Switch_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Unicode short names: built-in spellings and non-ASCII switch");
   end Name;

   overriding
   procedure Register_Tests (T : in out Short_Name_Switch_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_Builtin_Help_Keeps_H'Access, AUnit.Format ("-h free: built-in help is -h, --help")));
      Add_Routine (T, (Test_User_H_Leaves_Help_Long_Only'Access, AUnit.Format ("user -h: help is --help alone")));
      Add_Routine (T, (Test_Question_Mark_Is_Never_Help'Access, AUnit.Format ("-? is never the help flag")));
      Add_Routine
        (T, (Test_User_V_Takes_Spelling'Access, AUnit.Format ("user -V: --version stays, -V is the user flag")));
      Add_Routine
        (T, (Test_Non_ASCII_Short_Name_End_To_End'Access, AUnit.Format ("e-acute short name: parse, help, IR")));
      Add_Routine (T, (Test_ASCII_Short_Name_Same_Shape'Access, AUnit.Format ("ASCII short name: same output shape")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Short_Name_Switch_Test));
      return Result;
   end Suite;

end Aclida_Short_Name_Switch_Tests;
