-------------------------------------------------------------------------------
--  Aclida_Help_Examples_Tests - Per-command usage examples in the help and
--  the Command IR (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-019) @relation(FUNC-HELP-003) @relation(REQ-IRJSON-016)
--
--  KI-027: examples declared with Root_Command.Add_Example /
--  Help.Make_Example, read through the Capture sinks byte for byte.

with Ada.Assertions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Help;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Help_Examples_Tests is

   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Help renames Aclida.CLI.Help;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   function Count (S : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Count (S, Pattern));

   --  app (two root examples) with a sub-command `serve` (one example).
   function New_App return Root.Root_Command_Access is
      App   : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
      Serve : Cmd.Command := Cmd.Make_Command (+"serve", +"Serve");
      Id    : Cmd.Command_Id;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Subcommand (App, Serve, Id);
      Root.Add_Example (App, Help.Make_Example (+"Start the server", +"app serve"));
      Root.Add_Example (App, Help.Make_Example (+"Serve on a port", +"app serve --port 9000"));
      Root.Add_Example (App, Id, Help.Make_Example (+"Serve quietly", +"app serve -q"));
      return App;
   end New_App;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Examples_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Examples_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Examples_Test);
   overriding
   procedure Set_Up (T : in out Examples_Test);
   overriding
   procedure Tear_Down (T : in out Examples_Test);

   overriding
   function Name (T : Examples_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help: per-command usage examples (KI-027)");
   end Name;

   overriding
   procedure Set_Up (T : in out Examples_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Examples_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Help_Shows_Examples (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.18 llr_21_command_ir_json_dump.19
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root_Block  : constant String :=
        LF
        & "Examples:"
        & LF
        & "  app serve"
        & (1 .. 14 => ' ')
        & "Start the server"
        & LF
        & "  app serve --port 9000  Serve on a port"
        & LF;
      Serve_Block : constant String := LF & "Examples:" & LF & "  app serve -q  Serve quietly" & LF;
      Root_Run    : constant Captured_Run := Run_Captured (New_App, "--help");
      Serve_Run   : constant Captured_Run := Run_Captured (New_App, "serve --help");
   begin
      Assert (Has (Root_Run.Stdout, Root_Block), "root help: expected" & Root_Block & "got" & LF & Root_Run.Stdout);
      Assert (not Has (Root_Run.Stdout, "Serve quietly"), "the sub-command's example stays on its own help");
      Assert
        (Has (Serve_Run.Stdout, Serve_Block), "serve help: expected" & Serve_Block & "got" & LF & Serve_Run.Stdout);
   end Test_Help_Shows_Examples;

   procedure Test_Get_Examples_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.18 llr_21_command_ir_json_dump.19
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (App);
   begin
      Assert (Root.Example_Count (App, Root_Id) = 2, "two root examples");
      Assert
        (To_UTF_8 (Root.Example_At (App, Root_Id, 1).Command) = "app serve"
         and then To_UTF_8 (Root.Example_At (App, Root_Id, 2).Command) = "app serve --port 9000",
         "declaration order");
   end Test_Get_Examples_In_Order;

   --  llr_12_help.18 (A8): examples are read back one Example_Entry at a
   --  time, and Example_At past the declared count fails its precondition.
   procedure Test_Example_Queries_Count_Order_And_Precondition
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_12_help.18
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (App);
      Raised  : Boolean := False;
   begin
      Root.Clear_Translation_Function (App);
      Assert (Root.Example_Count (App, Root_Id) = 0, "no example yet");
      Root.Add_Example (App, Help.Make_Example (+"One", +"app one"));
      Assert (Root.Example_Count (App, Root_Id) = 1, "one example");
      Root.Add_Example (App, Help.Make_Example (+"Two", +"app two"));
      Assert (Root.Example_Count (App, Root_Id) = 2, "two examples");
      Assert (To_UTF_8 (Root.Example_At (App, Root_Id, 1).Command) = "app one", "first in declaration order");
      Assert (To_UTF_8 (Root.Example_At (App, Root_Id, 2).Command) = "app two", "second in declaration order");
      begin
         declare
            Ignored : constant Help.Example_Entry := Root.Example_At (App, Root_Id, 3);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Example_At past the count fails its precondition");
   end Test_Example_Queries_Count_Order_And_Precondition;

   procedure Test_Builtin_Completion_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.18 llr_21_command_ir_json_dump.19
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Captured_Run := Run_Captured (New_App, "completion --help");
      --  Left column 29 wide ("eval ""$(app completion bash)""").
      Expected : constant String :=
        LF
        & "Examples:"
        & LF
        & "  app completion"
        & (1 .. 17 => ' ')
        & "Emit the script for the current shell"
        & LF
        & "  app completion bash"
        & (1 .. 12 => ' ')
        & "Output the Bash completion script"
        & LF;
   begin
      Assert (not Has (R.Stdout, "<app>"), "no <app> placeholder, got" & LF & R.Stdout);
      Assert (Count (R.Stdout, "Usage:") = 1, "one Usage: line, got" & LF & R.Stdout);
      Assert (Has (R.Stdout, Expected), "examples: expected" & Expected & "got" & LF & R.Stdout);
      Assert
        (Has (R.Stdout, "  eval ""$(app completion bash)""  Enable completions in the current Bash session" & LF),
         "eval example, got" & LF & R.Stdout);
   end Test_Builtin_Completion_Help;

   procedure Test_Builtin_Help_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.18 llr_21_command_ir_json_dump.19
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Captured (New_App, "help --help");
   begin
      Assert (not Has (R.Stdout, "<app>"), "no <app> placeholder, got" & LF & R.Stdout);
      Assert (Count (R.Stdout, "Usage:") = 1, "one Usage: line, got" & LF & R.Stdout);
      Assert (Has (R.Stdout, LF & "  app help COMMAND  "), "help examples, got" & LF & R.Stdout);
   end Test_Builtin_Help_Help;

   procedure Test_Dump_Carries_Examples (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.18 llr_21_command_ir_json_dump.19
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Captured (New_App, "__dump-registry");
   begin
      Assert (Has (R.Stdout, """x-aclida-examples"": ["), "x-aclida-examples member, got" & LF & R.Stdout);
      Assert (not Has (R.Stdout, """examples"": ["), "the base examples member is not emitted (ADR-0033 §3)");
      Assert (Has (R.Stdout, """command"": ""app serve -q""," & LF), "serve example command");
      Assert (Has (R.Stdout, """description"": ""Serve quietly"""), "serve example description");
      Assert (Has (R.Stdout, """command"": ""app completion bash"""), "built-in examples in the dump");
   end Test_Dump_Carries_Examples;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Examples_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Help_Shows_Examples'Access, "FUNC-HELP-019: Examples section, per command");
      Add (Test_Get_Examples_In_Order'Access, "FUNC-HELP-019: Example_Count / Example_At in declaration order");
      Add
        (Test_Example_Queries_Count_Order_And_Precondition'Access,
         "FUNC-HELP-019: Example_Count / Example_At and the count precondition");
      Add (Test_Builtin_Completion_Help'Access, "FUNC-HELP-019: completion --help examples with the program name");
      Add (Test_Builtin_Help_Help'Access, "FUNC-HELP-019: help --help examples with the program name");
      Add (Test_Dump_Carries_Examples'Access, "REQ-IRJSON-016: examples in the Command IR");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Examples_Test);
      return Result;
   end Suite;

end Aclida_Help_Examples_Tests;
