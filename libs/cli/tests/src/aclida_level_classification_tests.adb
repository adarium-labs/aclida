-------------------------------------------------------------------------------
--  Aclida_Level_Classification_Tests - Classification by command level (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-027) @relation(FUNC-PARSE-028) @relation(FUNC-CMD-006)
--    @relation(FUNC-DIAG-001)

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Parsing;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Tokens;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Level_Classification_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Tok renames Aclida.CLI.Parsing.Tokens;
   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;
   use type Aclida.CLI.Parsing.Source_Loc;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  A root "app" (version 1.0) without the translation spy: these tests
   --  read the text a user sees.
   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      Root.Set_Version (App, +"1.0");
      return App;
   end New_Plain_App;

   function Value_Option (Long : String; Short : Character := ASCII.NUL) return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => Long, Short_Name => Wide_Wide_Character'Val (Character'Pos (Short)), Description => "option"));

   function Switch (Long : String; Short : Character := ASCII.NUL) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name => Long, Short_Name => Wide_Wide_Character'Val (Character'Pos (Short)), Description => "flag"));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Level_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Level_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Level_Test);
   overriding
   procedure Set_Up (T : in out Level_Test);
   overriding
   procedure Tear_Down (T : in out Level_Test);

   overriding
   function Name (T : Level_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Parsing: classification by command level (KI-024, KI-026)");
   end Name;

   overriding
   procedure Set_Up (T : in out Level_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Level_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   --  FUNC-PARSE-027 AC15: a sub-command's value-taking --version
   procedure Test_Sub_Command_Version_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39 llr_8_parse.41
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := New_Plain_App;
      Install_Id : constant Cmd.Command_Id := Add_Sub (App, "install", Sub_Handler'Access);
      Pkg        : constant Args.Argument_Access := New_Pos ("pkg");
      Version    : constant Args.Argument_Access := Value_Option ("version");
   begin
      Root.Add_Argument (App, Install_Id, Pkg);
      Root.Add_Option (App, Install_Id, Version);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "install aunit --version=2.0");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "attached form runs install: " & Run.Stderr);
         Assert (Values_Image (Version) = "2.0", "install --version=2.0 binds 2.0, got " & Values_Image (Version));
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "install aunit --version 2.0");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "separate form runs install: " & Run.Stderr);
         Assert (Values_Image (Version) = "2.0", "install --version 2.0 binds 2.0, got " & Values_Image (Version));
         Assert (Run.Stdout = "", "no version text: " & Run.Stdout);
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "the root --version is the built-in");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "version text, got [" & Run.Stdout & "]");
      end;
   end Test_Sub_Command_Version_Option;

   --  KI-048 D-h: the unknown-option diagnostic of a command line whose
   --  offending token is Name, at code offset Offset (Width characters).
   --  The snippet shows the program name first ("app ") and the token starts
   --  at Offset in Line.
   function Unknown_Option_Text (Name, Line : String; Offset, Width : Positive) return String is
      Pad   : constant String (1 .. Offset + 5) := [others => ' '];
      Marks : constant String (1 .. Width) := [others => '^'];
   begin
      return
        "error: unknown option '"
        & Name
        & "'"
        & Integ.LF
        & "  |"
        & Integ.LF
        & "  | app "
        & Line
        & Integ.LF
        & "  |"
        & Pad
        & Marks
        & Integ.LF;
   end Unknown_Option_Text;

   --  KI-048 D-h: a version spelling on a sub-command with no user declaration
   --  visible there is an unknown option: the usage code, no handler, no
   --  version text, the unknown-option diagnostic (llr_1_cmd.58).
   procedure Check_Unknown_Option (App : Root.Root_Command_Access; Line, Name : String; Offset, Width : Positive) is
   begin
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, Line & ": the usage code, got" & Run.Code'Image);
         Assert (No_Handler_Ran, Line & ": no handler runs");
         Assert (Run.Stdout = "", Line & ": no version text, got [" & Run.Stdout & "]");
         Assert
           (Run.Stderr = Unknown_Option_Text (Name, Line, Offset, Width),
            Line & ": the unknown-option diagnostic, got [" & Run.Stderr & "]");
      end;
   end Check_Unknown_Option;

   --  KI-048 D-h (was FUNC-PARSE-027 AC14): the built-in --version is root-only;
   --  at a sub-command level it is an unknown option.
   procedure Test_Version_Spelling_At_Sub_Level_Is_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.41 llr_1_cmd.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Check_Unknown_Option (App, "sub --version", "--version", 4, 9);
   end Test_Version_Spelling_At_Sub_Level_Is_Unknown_Option;

   --  KI-048 D-h: the short -V is root-only too.
   procedure Test_Short_Version_At_Sub_Level_Is_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Check_Unknown_Option (App, "sub -V", "-V", 4, 2);
   end Test_Short_Version_At_Sub_Level_Is_Unknown_Option;

   --  KI-048 D-h: at any depth, not only one level below the root.
   procedure Test_Version_Spelling_Nested_Is_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.58
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Grp_Id  : constant Cmd.Command_Id := Add_Sub (App, "grp", Sub_Handler'Access);
      Leaf_Id : constant Cmd.Command_Id := Add_Nested (App, Grp_Id, "leaf", Sub2_Handler'Access);
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Sub2_Id : constant Cmd.Command_Id := Add_Nested (App, Sub_Id, "sub2", Sub2_Handler'Access);
      pragma Unreferenced (Leaf_Id, Sub2_Id);
   begin
      Check_Unknown_Option (App, "grp leaf -V", "-V", 9, 2);
      Check_Unknown_Option (App, "grp leaf --version", "--version", 9, 9);
      Check_Unknown_Option (App, "sub sub2 --version", "--version", 9, 9);
   end Test_Version_Spelling_Nested_Is_Unknown_Option;

   --  KI-048 D-h: a user -V inherited from the root binds at the sub-command;
   --  the long --version there is still the unknown option (llr_8_parse.39).
   procedure Test_Root_Short_V_Inherited_Binds_At_Sub (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39 llr_1_cmd.58
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Verbose : constant Args.Flag_Access := Switch ("verbose", 'V');
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Verbose);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub -V");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "sub -V runs the sub-command: " & Run.Stderr);
         Assert (Args.Is_Set (Args.To_Argument_Access (Verbose)), "sub -V sets the inherited root flag");
         Assert (Run.Stdout = "", "sub -V prints no version, got [" & Run.Stdout & "]");
      end;
      Check_Unknown_Option (App, "sub --version", "--version", 4, 9);
   end Test_Root_Short_V_Inherited_Binds_At_Sub;

   --  KI-048 D-h: a root -V that is not inherited is not visible at the sub-command.
   procedure Test_Root_Short_V_Not_Inherited_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.58
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => "verbose",
           Short_Name  => Wide_Wide_Character'Val (Character'Pos ('V')),
           Description => "flag",
           Inheritable => False);
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Verbose);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub -V");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error and then No_Handler_Ran, "sub -V: the usage code, no handler");
         Assert
           (Run.Stderr
            = Unknown_Option_Text ("-V", "sub -V", 4, 2)
              & "  = note: option '-V' ('--verbose') belongs to the command 'app'"
              & Integ.LF,
            "sub -V: the unknown option names the root flag it does not reach, got [" & Run.Stderr & "]");
      end;
   end Test_Root_Short_V_Not_Inherited_Is_Unknown;

   --  KI-048 D-h: a user --version declared on the root and inherited binds at
   --  the sub-command: no version text, the flag is set (llr_8_parse.39).
   procedure Test_Root_Long_Version_Inherited_Binds_At_Sub (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39 llr_1_cmd.58
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Version : constant Args.Flag_Access := Switch ("version");
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Version);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --version");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "sub --version runs the sub-command: " & Run.Stderr);
         Assert (Args.Is_Set (Args.To_Argument_Access (Version)), "sub --version sets the inherited root flag");
         Assert (Run.Stdout = "", "no version text, got [" & Run.Stdout & "]");
      end;
   end Test_Root_Long_Version_Inherited_Binds_At_Sub;

   --  KI-048 D-h: a user --version declared on the sub-command binds there
   --  (llr_8_parse.39); no version text is written.
   procedure Test_Sub_User_Version_Flag_Binds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Version : constant Args.Flag_Access := Switch ("version");
   begin
      Root.Add_Flag (App, Sub_Id, Version);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --version");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "sub --version runs the sub-command: " & Run.Stderr);
         Assert (Args.Is_Set (Args.To_Argument_Access (Version)), "sub --version sets the sub-command flag");
         Assert (Run.Stdout = "", "no version text, got [" & Run.Stdout & "]");
      end;
   end Test_Sub_User_Version_Flag_Binds;

   --  KI-048 D-h: a bundle with -V below the root: -V is an unknown option of
   --  the sub-command, the root bundle keeps its answer (llr_1_cmd.58).
   procedure Test_Bundled_Version_At_Sub_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Quiet  : constant Args.Flag_Access := Switch ("quiet", 'q');
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Quiet);
      Check_Unknown_Option (App, "sub -qV", "-V", 6, 1);
   end Test_Bundled_Version_At_Sub_Is_Unknown;

   --  KI-048 D-h: the root-level token before the sub-command word is the
   --  root's: the version is written and no handler runs (llr_8_parse.15).
   procedure Test_Root_Version_Before_Sub_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version sub");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --version sub: the built-in, no handler");
         Assert
           (Run.Stdout = "app 1.0" & Integ.LF, "app --version sub prints the root version, got [" & Run.Stdout & "]");
      end;
   end Test_Root_Version_Before_Sub_Word;

   --  KI-048 D-h: in Permissive mode an unknown option is ignored: the
   --  sub-command runs and no version text is written (llr_8_parse.40).
   procedure Test_Permissive_Version_At_Sub_Is_Ignored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40 llr_1_cmd.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Root.Set_Unknown_Parameter_Mode (App, Aclida.CLI.Parsing.Parser.Mode_Permissive);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --version");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "sub --version: the sub-command runs: " & Run.Stderr);
         Assert (Run.Stdout = "", "no version text, got [" & Run.Stdout & "]");
         Assert (Run.Stderr = "", "the out-of-scope occurrence is ignored, got [" & Run.Stderr & "]");
      end;
   end Test_Permissive_Version_At_Sub_Is_Ignored;

   --  KI-048 D-h: with completion disabled, __complete is a plain word, not a
   --  sub-command: the words of the line are classified at level 1, so the
   --  root --version and the other flags after it reach the level-1 built-in
   --  test (Is_Builtin). The root rejects the unknown command word first:
   --  exit usage, no handler, no version text (llr_8_parse.15).
   procedure Test_Plain_Word_Before_Version_Is_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Root.Disable_Completion (App);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "__complete --version");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "__complete --version: the usage code, got" & Run.Code'Image);
         Assert (No_Handler_Ran, "__complete --version: no handler runs");
         Assert (Run.Stdout = "", "__complete --version: no version text, got [" & Run.Stdout & "]");
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "error: unknown command '__complete'") > 0,
            "__complete --version: the unknown command, got [" & Run.Stderr & "]");
      end;
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "__complete --verbose");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "__complete --verbose: the usage code, got" & Run.Code'Image);
         Assert (No_Handler_Ran, "__complete --verbose: no handler runs");
      end;
   end Test_Plain_Word_Before_Version_Is_Unknown_Command;

   --  KI-048 D-h: a user --help inherited from the root is shadowed by the
   --  built-in at the sub-command (its declaration is at depth 0): the help is
   --  shown, no handler runs.
   procedure Test_Root_User_Help_Inherited_Is_Builtin (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Help   : constant Args.Flag_Access := Switch ("help");
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Help);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --help");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "sub --help shows the help: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, "Usage") > 0, "sub --help prints the help, got [" & Run.Stdout & "]");
      end;
   end Test_Root_User_Help_Inherited_Is_Builtin;

   --  KI-048 D-h: a user --help declared on the sub-command: the help is still
   --  answered at every level (llr_8_parse.15, Step 7.5 Help_Wanted), no
   --  handler runs. The classifier's decision for this flag is the one of the
   --  root-declared case above with the declaration at depth 1 (Path_Depth).
   procedure Test_Sub_User_Help_Still_Answers_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Help   : constant Args.Flag_Access := Switch ("help");
   begin
      Root.Add_Flag (App, Sub_Id, Help);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --help");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "sub --help shows the help: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, "Usage") > 0, "sub --help prints the help, got [" & Run.Stdout & "]");
      end;
   end Test_Sub_User_Help_Still_Answers_Help;

   --  KI-048 D-h: with a root user -V the built-in short -V is gone, and -h at
   --  a sub-command is still the built-in help (llr_8_parse.15).
   procedure Test_Sub_Help_Short_With_Root_User_V (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Verbose : constant Args.Flag_Access := Switch ("verbose", 'V');
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Flag (App, Verbose);
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub -h");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "sub -h shows the help: " & Run.Stderr);
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage") > 0, "sub -h prints the help, got [" & Run.Stdout & "]");
      end;
   end Test_Sub_Help_Short_With_Root_User_V;

   --  KI-048 D-h: the did-you-mean candidates of an unknown option hold
   --  --version at the root only (llr_15_diagnostics.8).
   procedure Test_Did_You_Mean_Version_Is_Root_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.8 llr_1_cmd.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --verison");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "sub --verison: the usage code, got" & Run.Code'Image);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "'--version'") = 0,
            "sub --verison does not suggest --version, got [" & Run.Stderr & "]");
      end;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verison");
      begin
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "'--version'") > 0,
            "app --verison still suggests the root --version, got [" & Run.Stderr & "]");
      end;
   end Test_Did_You_Mean_Version_Is_Root_Only;

   --  FUNC-PARSE-027 AC16: a root flag -x and a sub-command option -x
   procedure Test_Short_Spelling_Two_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39 llr_8_parse.41
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Flag_X : constant Args.Flag_Access := Switch ("root-x", 'x');
      Opt_X  : constant Args.Argument_Access := Value_Option ("sub-x", 'x');
   begin
      Root.Add_Flag (App, Flag_X);
      Root.Add_Option (App, Sub_Id, Opt_X);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub -x v");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "sub -x v runs sub: " & Run.Stderr);
         Assert (Values_Image (Opt_X) = "v", "sub's -x takes v, got " & Values_Image (Opt_X));
         Assert (not Args.Is_Set (Args.To_Argument_Access (Flag_X)), "the root flag is not set");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-x sub");
      begin
         Assert (Run.Code = Root.Exit_Success and then Sub_Ran, "-x sub resolves sub: " & Run.Stderr);
         Assert (Args.Is_Set (Args.To_Argument_Access (Flag_X)), "the root flag is set");
      end;
   end Test_Short_Spelling_Two_Shapes;

   --  FUNC-CMD-006 AC1 (KI-026, W5-Q1): a direct-mode root that declares an
   --  application sub-command resolves it first, and it also registers the
   --  built-in help/version sub-commands; "--" passes the word as a value.
   procedure Test_Direct_Mode_Sub_Command_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_12_help.30 llr_8_parse.7 llr_8_parse.8
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Plain_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "rollback", Sub_Handler'Access);
      Name   : constant Args.Argument_Access := New_Pos ("name");
      pragma Unreferenced (Sub_Id);
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Name);

      --  (b) an application sub-command word resolves before the positional.
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "rollback");
      begin
         Assert
           (Run.Code = Root.Exit_Success and then Sub_Ran and then not Root_Ran,
            "app rollback runs sub: " & Run.Stderr);
      end;

      --  (b) with one application sub-command the built-in help runs.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "help");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app help runs the built-in help");
         Assert (Run.Stdout'Length > 0, "the built-in help prints the help");
      end;

      --  (b) with one application sub-command the built-in version runs.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "version");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app version runs the built-in version");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "version text, got [" & Run.Stdout & "]");
      end;

      --  (b) "--" passes the word as a value.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-- rollback");
      begin
         Assert
           (Run.Code = Root.Exit_Success and then Root_Ran and then not Sub_Ran,
            "app -- rollback runs the root: " & Run.Stderr);
         Assert (Values_Image (Name) = "rollback", "the word is a value, got " & Values_Image (Name));
      end;

      --  (c) --help / --version are unchanged.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --version is the built-in");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "version text, got [" & Run.Stdout & "]");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --help is the built-in");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") > 0, "help text, got [" & Run.Stdout & "]");
      end;
   end Test_Direct_Mode_Sub_Command_Word;

   --  W5-Q1 (llr_1_cmd.6, llr_1_cmd.13, llr_1_cmd.14, llr_12_help.30): a root
   --  WITHOUT application sub-commands does not register the built-in help and
   --  version sub-commands, so those words bind to the positionals; --help and
   --  --version are unchanged.
   procedure Test_Direct_Mode_Builtin_Version_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_1_cmd.13 llr_1_cmd.14 llr_12_help.30
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_Plain_App;
      Name     : constant Args.Argument_Access := New_Pos ("name");
      Greeting : constant Args.Argument_Access := New_Variadic_Pos ("greeting");
   begin
      Root.Disable_Completion (App);
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Name);
      Root.Add_Argument (App, Greeting);

      --  (a) app version binds the positional; no version text.
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "version");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "app version runs the root: " & Run.Stderr);
         Assert (Values_Image (Name) = "version", "version is a value, got " & Values_Image (Name));
         Assert (Run.Stdout = "", "no version text: " & Run.Stdout);
      end;

      --  (a) app help binds the positional; no help text.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "help");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "app help runs the root: " & Run.Stderr);
         Assert (Values_Image (Name) = "help", "help is a value, got " & Values_Image (Name));
         Assert (Run.Stdout = "", "no help text: " & Run.Stdout);
      end;

      --  (a) "--" passes a word as a value.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-- version hi");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "app -- version hi runs the root: " & Run.Stderr);
         Assert (Values_Image (Name) = "version", "the word is a value, got " & Values_Image (Name));
         Assert (Values_Image (Greeting) = "hi", "the next word is a value, got " & Values_Image (Greeting));
      end;

      --  (a) a later word is an operand.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "world version");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "app world version runs the root: " & Run.Stderr);
         Assert (Values_Image (Name) = "world", "world is bound, got " & Values_Image (Name));
         Assert (Values_Image (Greeting) = "version", "a later word is an operand, got " & Values_Image (Greeting));
         Assert (Run.Stdout = "", "no version text: " & Run.Stdout);
      end;

      --  (c) --version and --help are unchanged on a leafless root.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --version is the built-in");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "version text, got [" & Run.Stdout & "]");
      end;

      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --help is the built-in");
         Assert (Ada.Strings.Fixed.Index (Run.Stdout, "Usage:") > 0, "help text, got [" & Run.Stdout & "]");
      end;
   end Test_Direct_Mode_Builtin_Version_Word;

   --  W5-Q1 (llr_12_help.30): with no application sub-command, the completion
   --  command stays reachable on a completion-enabled root: app completion bash
   --  is still the completion command, not a positional.
   procedure Test_Direct_Mode_Completion_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_12_help.30
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_Plain_App;
      Name : constant Args.Argument_Access := New_Pos ("name");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Name);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "completion bash");
      begin
         Assert
           (Run.Code = Root.Exit_Success and then not Root_Ran, "app completion bash runs completion: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, "Bash completion for app") > 0,
            "the bash script is printed, got [" & Run.Stdout & "]");
      end;
   end Test_Direct_Mode_Completion_Word;

   --  FUNC-DIAG-001: argv locations of the tokens
   procedure Test_Token_Locations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: lexer Source_Loc fields have no test-verified LLR; the DIAG-001 span payload is verified in
      --  aclida_diagnostics_rendering_tests
      pragma Unreferenced (T);
      Defs   : constant Lex.Lexer_Option_Def_Array :=
        [(Short_Name => 'v', Requires_Value => False), (Short_Name => 'p', Requires_Value => True)];
      Result : constant Lex.Tokenize_Result :=
        Lex_Seam.Tokenize_Args_With_Options (Text_Argv ("--port=8080 -vp1234 x"), Defs);

      function Loc_At (I : Positive) return Aclida.CLI.Parsing.Source_Loc
      is (Tok.Element (Result.Tokens, I).Loc);
   begin
      Assert (Natural (Tok.Length (Result.Tokens)) = 7, "7 tokens (end of input included)");
      Assert (Loc_At (1) = (Arg => 1, First => 1, Last => 6), "--port: characters 1 .. 6");
      Assert (Loc_At (2) = (Arg => 1, First => 8, Last => 11), "8080: characters 8 .. 11");
      Assert (Loc_At (3) = (Arg => 2, First => 2, Last => 2), "-v: character 2");
      Assert (Loc_At (4) = (Arg => 2, First => 3, Last => 3), "-p: character 3");
      Assert (Loc_At (5) = (Arg => 2, First => 4, Last => 7), "1234: characters 4 .. 7");
      Assert (Loc_At (6) = (Arg => 3, First => 0, Last => 0), "x: the whole element");
   end Test_Token_Locations;

   --  Levels: a token records the level of its element
   procedure Test_Token_Levels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.41
      pragma Unreferenced (T);
      Defs   : constant Lex.Leveled_Option_Def_Array :=
        [(Def => (Short_Name => 'x', Requires_Value => False), Level => 0, Inherited => True),
         (Def => (Short_Name => 'x', Requires_Value => True), Level => 1, Inherited => True)];
      Result : constant Lex.Tokenize_Result := Lex.Tokenize_Args_Leveled (Text_Argv ("-xa sub -xa"), Defs, [0, 0, 1]);
      use type Tok.Token_Kind;
   begin
      --  Level 0: -xa is the flag x and the flag a; level 1: -x with value a
      Assert (Tok.Element (Result.Tokens, 1).Kind = Tok.Short_Option, "-x at level 0");
      Assert (Tok.Element (Result.Tokens, 2).Kind = Tok.Short_Option, "-a at level 0 (cluster)");
      Assert (Tok.Element (Result.Tokens, 4).Kind = Tok.Short_Option, "-x at level 1");
      Assert (Tok.Element (Result.Tokens, 5).Kind = Tok.Option_Value, "a is the value at level 1");
      Assert (Tok.Element (Result.Tokens, 5).Level = 1, "the value token has level 1");
   end Test_Token_Levels;

   --  R2-T (A38): a user root flag and the built-in --help are global (before
   --  or after nested sub-command words); the built-in --version is declared
   --  on the root only and reports the root application's version.
   procedure Test_Global_Flags_Around_Nested_Sub_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.15 llr_1_cmd.58
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_Plain_App;
      Grp_Id  : constant Cmd.Command_Id := Add_Sub (App, "grp", Sub_Handler'Access);
      Leaf_Id : constant Cmd.Command_Id := Add_Nested (App, Grp_Id, "leaf", Sub2_Handler'Access);
      Verbose : constant Args.Flag_Access := Switch ("verbose", 'v');
      pragma Unreferenced (Leaf_Id);

      type Line_List is array (Positive range <>) of String_Type;
      Flag_Lines : constant Line_List := [+"--verbose grp leaf", +"grp leaf --verbose", +"grp --verbose leaf"];
      Help_Lines : constant Line_List := [+"--help grp leaf", +"grp leaf --help", +"grp leaf -h"];

      function Contains (Text, Pattern : String) return Boolean
      is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

      function Verbose_Set return Boolean
      is (Args.Is_Set (Args.To_Argument_Access (Verbose)));
   begin
      Root.Add_Flag (App, Verbose);

      --  A user-declared root flag, before and after the nested words.
      for Line of Flag_Lines loop
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, As_UTF_8 (Line));
         begin
            Assert
              (Run.Code = Root.Exit_Success and then Sub2_Ran and then not Sub_Ran,
               As_UTF_8 (Line) & ": runs grp leaf, stderr [" & Run.Stderr & "]");
            Assert (Verbose_Set, As_UTF_8 (Line) & ": the root flag --verbose is set");
         end;
      end loop;

      --  The built-in --help, before and after the nested words.
      for Line of Help_Lines loop
         Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, As_UTF_8 (Line));
         begin
            Assert
              (Run.Code = Root.Exit_Success and then No_Handler_Ran,
               As_UTF_8 (Line) & ": help is shown, no handler runs, stderr [" & Run.Stderr & "]");
            Assert
              (Contains (Run.Stdout, "Usage"), As_UTF_8 (Line) & ": help text on stdout, got [" & Run.Stdout & "]");
         end;
      end loop;

      --  The built-in --version on the root reports the root application.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--version");
      begin
         Assert (Run.Code = Root.Exit_Success and then No_Handler_Ran, "app --version is the built-in");
         Assert (Run.Stdout = "app 1.0" & Integ.LF, "app --version prints the root version, got [" & Run.Stdout & "]");
      end;

      --  Not redeclared by grp / leaf: the root built-in is root-only, so the
      --  spelling is an unknown option there (KI-048 D-h).
      Check_Unknown_Option (App, "grp leaf --version", "--version", 9, 9);

      --  Root-only declaration: the nested command's help does not list it.
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "grp leaf --help");
      begin
         Assert (Contains (Run.Stdout, "--help"), "grp leaf --help lists --help, got [" & Run.Stdout & "]");
         Assert
           (not Contains (Run.Stdout, "--version"),
            "grp leaf --help does not list the root-only --version, got [" & Run.Stdout & "]");
      end;
      Reset_Spies;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert (Contains (Run.Stdout, "--version"), "the root help lists --version, got [" & Run.Stdout & "]");
      end;
   end Test_Global_Flags_Around_Nested_Sub_Commands;

   overriding
   procedure Register_Tests (T : in out Level_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Sub_Command_Version_Option'Access, "Sub-command --version option (027 AC15)");
      Register_Routine
        (T,
         Test_Version_Spelling_At_Sub_Level_Is_Unknown_Option'Access,
         "--version at a sub level is an unknown option (KI-048 D-h)");
      Register_Routine
        (T, Test_Short_Version_At_Sub_Level_Is_Unknown_Option'Access, "-V at a sub level is an unknown option (D-h)");
      Register_Routine
        (T,
         Test_Version_Spelling_Nested_Is_Unknown_Option'Access,
         "version spellings at nested levels are unknown (D-h)");
      Register_Routine
        (T,
         Test_Root_Short_V_Inherited_Binds_At_Sub'Access,
         "inherited root user -V binds at a sub level; --version stays unknown (D-h)");
      Register_Routine
        (T,
         Test_Root_Short_V_Not_Inherited_Is_Unknown'Access,
         "non-inherited root user -V is unknown at a sub level (D-h)");
      Register_Routine
        (T,
         Test_Root_Long_Version_Inherited_Binds_At_Sub'Access,
         "inherited root user --version binds at a sub level (D-h)");
      Register_Routine (T, Test_Sub_User_Version_Flag_Binds'Access, "sub-command user --version binds there (D-h)");
      Register_Routine
        (T, Test_Bundled_Version_At_Sub_Is_Unknown'Access, "bundled -qV: -V is unknown below the root (D-h)");
      Register_Routine
        (T,
         Test_Root_Version_Before_Sub_Word'Access,
         "app --version before the sub-command word is the built-in (D-h)");
      Register_Routine
        (T, Test_Permissive_Version_At_Sub_Is_Ignored'Access, "Permissive: --version at a sub level is ignored (D-h)");
      Register_Routine
        (T, Test_Did_You_Mean_Version_Is_Root_Only'Access, "did-you-mean offers --version at the root only (D-h)");
      Register_Routine
        (T, Test_Sub_Help_Short_With_Root_User_V'Access, "sub -h stays the built-in help with a root user -V (D-h)");
      Register_Routine
        (T,
         Test_Plain_Word_Before_Version_Is_Unknown_Command'Access,
         "a plain word at the root before --version is an unknown command (D-h)");
      Register_Routine
        (T,
         Test_Root_User_Help_Inherited_Is_Builtin'Access,
         "inherited root user --help is shadowed at a sub level (D-h)");
      Register_Routine
        (T, Test_Sub_User_Help_Still_Answers_Help'Access, "sub-command user --help: the help is still answered (D-h)");
      Register_Routine (T, Test_Short_Spelling_Two_Shapes'Access, "One short spelling, two shapes (027 AC16)");
      Register_Routine (T, Test_Direct_Mode_Sub_Command_Word'Access, "Direct mode sub-command word (CMD-006 AC1)");
      Register_Routine (T, Test_Direct_Mode_Builtin_Version_Word'Access, "Direct mode: built-in version word (W5-Q1)");
      Register_Routine (T, Test_Direct_Mode_Completion_Word'Access, "Direct mode: completion word (W5-Q1)");
      Register_Routine (T, Test_Token_Locations'Access, "Token argv locations (DIAG-001)");
      Register_Routine (T, Test_Token_Levels'Access, "Token levels (027 amended)");
      Register_Routine
        (T,
         Test_Global_Flags_Around_Nested_Sub_Commands'Access,
         "Global root flag and --help around nested sub-commands, root-only --version (013 / A38)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Level_Test));
      return Result;
   end Suite;

end Aclida_Level_Classification_Tests;
