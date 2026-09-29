-------------------------------------------------------------------------------
--  Aclida_Completion_Runtime_Tests - __complete context and value
--  candidates (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-019) @relation(FUNC-SHELL-014)
--
--  KI-027: the hidden `__complete` sub-command run in process through the
--  Capture sinks; its stdout (directive line, then one candidate per line,
--  bash format) is compared byte for byte.

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Completion_Runtime_Tests is

   package Occ renames Aclida_Occurrence_Test_Support;
   package Args renames Occ.Args;
   package Cmd renames Occ.Cmd;
   package Strs renames Occ.String_Args;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  app
   --    project           --project-dir <PROJECT_DIR> (inheritable)
   --      build           -t/--tag (Repeatable; quick, slow, debug)
   --                      -m/--mode (Single; fast, safe)
   function New_Tree return Root.Root_Command_Access is
      App        : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
      Project    : Cmd.Command := Cmd.Make_Command (+"project", +"Project commands");
      Build      : Cmd.Command := Cmd.Make_Command (+"build", +"Build the project");
      Project_Id : Cmd.Command_Id;
      Build_Id   : Cmd.Command_Id;
      Tag        : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name => +"tag", Short_Name => 't', Description => +"Tag", Occurrences => Args.Repeatable);
      Mode       : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => +"mode", Short_Name => 'm', Description => +"Mode");
      Tags       : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
      Modes      : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Subcommand (App, Project, Project_Id);
      Root.Add_Option
        (App, Project_Id, Strs.Create_Option (Long_Name => +"project-dir", Description => +"Project directory"));
      Root.Add_Subcommand (App, Project_Id, Build, Build_Id);
      Strs.Value_Vectors.Append (Tags, +"quick");
      Strs.Value_Vectors.Append (Tags, +"slow");
      Strs.Value_Vectors.Append (Tags, +"debug");
      Strs.Allow_Values (Tag, Tags);
      Strs.Value_Vectors.Append (Modes, +"fast");
      Strs.Value_Vectors.Append (Modes, +"safe");
      Strs.Allow_Values (Mode, Modes);
      Root.Add_Option (App, Build_Id, Tag);
      Root.Add_Option (App, Build_Id, Mode);
      return App;
   end New_Tree;

   --  `app __complete -- <Line> ''`: Line's words, then an empty cursor word
   --  when Empty_Cursor.
   function Complete (Line : String; Empty_Cursor : Boolean := True) return Captured_Run is
      Argv : Occ.Str_Vec.Vector := Occ.Argv ("__complete -- " & Line);
   begin
      if Empty_Cursor then
         Occ.Str_Vec.Append (Argv, +"");
      end if;
      return Run_Captured (New_Tree, Argv);
   end Complete;

   procedure Assert_Output (Line : String; Expected : String; Empty_Cursor : Boolean := True) is
      R : constant Captured_Run := Complete (Line, Empty_Cursor);
   begin
      Assert
        (R.Stdout = Expected,
         "__complete -- " & Line & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & R.Stdout & "]");
   end Assert_Output;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Runtime_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Runtime_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Runtime_Test);
   overriding
   procedure Set_Up (T : in out Runtime_Test);
   overriding
   procedure Tear_Down (T : in out Runtime_Test);

   overriding
   function Name (T : Runtime_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion: __complete context and value candidates (KI-027)");
   end Name;

   overriding
   procedure Set_Up (T : in out Runtime_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
      Clear_Env ("ACLIDA_COMP_CWORD");
      Clear_Env ("ACLIDA_COMPLETE_SHELL");
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Runtime_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Leaf_After_Parent_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  /x is the value of --project-dir: `build` is still resolved, its
      --  options are offered and the used --project-dir is not.
      Assert_Output
        ("project --project-dir /x build",
         "0" & LF & "--tag" & LF & "-t" & LF & "--mode" & LF & "-m" & LF & "--help" & LF & "-h" & LF);
   end Test_Leaf_After_Parent_Option_Value;

   procedure Test_Used_Single_Option_Not_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  Long and short forms both count; the Repeatable --tag stays.
      --  The leaf's options (built-in help included) come first, then the
      --  inherited ones.
      Assert_Output
        ("project build --mode fast --tag quick",
         "0" & LF & "--tag" & LF & "-t" & LF & "--help" & LF & "-h" & LF & "--project-dir" & LF);
      Assert_Output
        ("project build -m fast",
         "0" & LF & "--tag" & LF & "-t" & LF & "--help" & LF & "-h" & LF & "--project-dir" & LF);
   end Test_Used_Single_Option_Not_Offered;

   procedure Test_Allowed_Values_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert_Output ("project build --tag", "6" & LF & "quick" & LF & "slow" & LF & "debug" & LF);
      Assert_Output ("project build --tag q", "6" & LF & "quick" & LF, Empty_Cursor => False);
      Assert_Output ("project build -m", "6" & LF & "fast" & LF & "safe" & LF);
   end Test_Allowed_Values_Offered;

   procedure Test_Positional_Values_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert_Output
        ("completion",
         "6"
         & LF
         & "bash"
         & LF
         & "zsh"
         & LF
         & "fish"
         & LF
         & "powershell"
         & LF
         & "--install"
         & LF
         & "--help"
         & LF
         & "-h"
         & LF);
      Assert_Output ("completion z", "6" & LF & "zsh" & LF, Empty_Cursor => False);
   end Test_Positional_Values_Offered;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Runtime_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Leaf_After_Parent_Option_Value'Access, "FUNC-SHELL-019: option value skipped, leaf resolved");
      Add (Test_Used_Single_Option_Not_Offered'Access, "FUNC-SHELL-014/019: used option not offered, long or short");
      Add (Test_Allowed_Values_Offered'Access, "FUNC-SHELL-019: Allow_Values offered, prefix filtered");
      Add (Test_Positional_Values_Offered'Access, "FUNC-SHELL-019: positional values offered (completion SHELL)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Runtime_Test);
      return Result;
   end Suite;

end Aclida_Completion_Runtime_Tests;
