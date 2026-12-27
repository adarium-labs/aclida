-------------------------------------------------------------------------------
--  Aclida_Suggestion_Policy_Tests - Per-root suggestion policy (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.Containers.String_Vectors;
with Aclida_Candidate_Words;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Strings.Fixed;

with Aclida.Defaults;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Errors;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Types.Constrained.Strings;

with Aclida_Integration_Support;

package body Aclida_Suggestion_Policy_Tests is

   package Arg renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Errs renames Aclida.CLI.Errors;
   package Integ renames Aclida_Integration_Support;
   package Sug renames Aclida.CLI.Suggestions;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Suggestion_Policy_Test);

   LF : constant String := Integ.LF;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   function Equidistant_Commands return Aclida.Containers.String_Vectors.Vector
   is (Aclida_Candidate_Words.Words ("stat1 stat2 stat3 stat4"));

   --  A root "app" with four equidistant sub-commands.
   function Root_With_Commands return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Suggestion policy");
      --  No Natural'Image here: its sign slot would yield "stat 1".
      function Stat_Name (I : Positive) return Aclida.UTF_8.UTF_8_String
      is (case I is
            when 1      => "stat1",
            when 2      => "stat2",
            when 3      => "stat3",
            when others => "stat4");
   begin
      for I in 1 .. 4 loop
         declare
            Id  : Cmd.Command_Id;
            Sub : Cmd.Command := Cmd.Make_Command (Stat_Name (I), "sub");
         begin
            Root.Add_Subcommand (Root => App, Cmd => Sub, Child_Id => Id);
         end;
      end loop;
      return App;
   end Root_With_Commands;

   --  A root "app" with one option --verbose.
   function Root_With_Option return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Suggestion policy");
      Opt : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => "verbose", Description => "Verbose");
   begin
      Root.Add_Option (App, Opt);
      return App;
   end Root_With_Option;

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   procedure Test_Default_Suggestion_Policy_Values (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
   begin
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Default_Max_Levenshtein_Distance = 3), "Default_Max_Levenshtein_Distance should be 3");
      pragma
        Compile_Time_Error (not (Aclida.Defaults.Default_Max_Suggestions = 3), "Default_Max_Suggestions should be 3");
      Assert
        (Sug.Default_Suggestion_Policy.Max_Distance = 3 and then Sug.Default_Suggestion_Policy.Max_Count = 3,
         "Default_Suggestion_Policy should be (3, 3)");
      Assert (Sug.Suggestion_Distance'Last = 8, "Suggestion_Distance'Last should be 8");
      Assert (Sug.Suggestion_Count'Last = 16, "Suggestion_Count'Last should be 16");
   end Test_Default_Suggestion_Policy_Values;

   procedure Test_Suggest_Respects_Max_Count (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
      Valid : constant Aclida.Containers.String_Vectors.Vector := Equidistant_Commands;
   begin
      declare
         S : constant Sug.Suggestion_Array := Sug.Suggest_Command ("stat", Valid, (Max_Count => 0, others => <>));
      begin
         Assert (S'Length = 0, "Max_Count 0 yields no candidate, got" & S'Length'Image);
      end;
      declare
         S : constant Sug.Suggestion_Array := Sug.Suggest_Command ("stat", Valid, (Max_Count => 2, others => <>));
      begin
         Assert (S'Length = 2, "Max_Count 2 yields two candidates, got" & S'Length'Image);
         Assert (S'First = 1, "the result is indexed from 1");
      end;
      declare
         S : constant Sug.Suggestion_Array := Sug.Suggest_Command ("stat", Valid, (Max_Count => 16, others => <>));
      begin
         Assert (S'Length = 4, "Max_Count 16 keeps all four candidates, got" & S'Length'Image);
         Assert (S'First = 1, "the result is indexed from 1");
      end;
   end Test_Suggest_Respects_Max_Count;

   procedure Test_Suggest_Max_Distance_Zero_Yields_None (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8 llr_9_val.5
      pragma Unreferenced (T);
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("status start");
   begin
      declare
         S : constant Sug.Suggestion_Array := Sug.Suggest_Command ("statuz", Valid, (Max_Distance => 0, others => <>));
      begin
         Assert (S'Length = 0, "distance 0 yields no suggestion for a typo");
      end;
      declare
         S : constant Sug.Suggestion_Array := Sug.Suggest_Command ("status", Valid, (Max_Distance => 0, others => <>));
      begin
         Assert (S'Length = 0, "distance 0 yields no suggestion even for an exact match");
      end;
   end Test_Suggest_Max_Distance_Zero_Yields_None;

   procedure Test_Suggest_Respects_Max_Distance (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8 llr_9_val.5
      pragma Unreferenced (T);
      --  "abcdefghijkl" (L = 12, L / 3 = 4); the candidate differs in four
      --  positions, so it sits exactly at distance 4.
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("aXcXeXgXijkl");
   begin
      declare
         Kept : constant Sug.Suggestion_Array :=
           Sug.Suggest_Command ("abcdefghijkl", Valid, (Max_Distance => 4, others => <>));
      begin
         Assert (Kept'Length = 1, "a distance-4 candidate is kept with Max_Distance 4");
         Assert (Sug.Name_Of (Kept (Kept'First)) = "aXcXeXgXijkl", "the kept candidate is the distance-4 one");
      end;
      declare
         Dropped : constant Sug.Suggestion_Array := Sug.Suggest_Command ("abcdefghijkl", Valid, (others => <>));
      begin
         Assert (Dropped'Length = 0, "the same candidate is dropped with the default distance 3");
      end;
   end Test_Suggest_Respects_Max_Distance;

   procedure Test_Suggestion_Policy_Distance_Reaches_Report (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8 llr_9_val.5 llr_15_diagnostics.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root_With_Commands;
   begin
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "statuz");
      begin
         Assert (Has (Run.Stderr, "help:"), "the default policy renders a help suggestion line, got" & LF & Run.Stderr);
      end;
      Root.Set_Suggestion_Policy (App, (Max_Distance => 0, others => <>));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "statuz");
      begin
         --  The unknown-command fallback ("to list the commands, run
         --  'app --help'") is a generic help line, not a suggestion: it stays.
         Assert
           (not Has (Run.Stderr, "'stat1'")
            and then not Has (Run.Stderr, "'stat2'")
            and then not Has (Run.Stderr, "'stat3'")
            and then not Has (Run.Stderr, "'stat4'"),
            "distance 0 renders no candidate suggestion, got" & LF & Run.Stderr);
         Assert (Has (Run.Stderr, "help:"), "the generic help fallback is still rendered");
      end;
   end Test_Suggestion_Policy_Distance_Reaches_Report;

   procedure Test_Suggestion_Policy_Count_Reaches_Report (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8 llr_9_val.5 llr_15_diagnostics.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root_With_Commands;
   begin
      Root.Set_Suggestion_Policy (App, (Max_Count => 2, others => <>));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "stat0");
      begin
         --  Sorted by name, the first two of stat1..stat4 are stat1, stat2.
         Assert (Has (Run.Stderr, "'stat1'"), "the first candidate is rendered");
         Assert (Has (Run.Stderr, "'stat2'"), "the second candidate is rendered");
         Assert (not Has (Run.Stderr, "'stat3'"), "the third candidate is beyond Max_Count");
         Assert (not Has (Run.Stderr, "'stat4'"), "the fourth candidate is beyond Max_Count");
      end;
   end Test_Suggestion_Policy_Count_Reaches_Report;

   procedure Test_Suggestion_Policy_Option_Reaches_Report (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8 llr_15_diagnostics.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root_With_Option;
   begin
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verbos");
      begin
         Assert (Has (Run.Stderr, "--verbose"), "the default policy suggests --verbose");
      end;
      Root.Set_Suggestion_Policy (App, (Max_Distance => 0, others => <>));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verbos");
      begin
         Assert (not Has (Run.Stderr, "--verbose"), "distance 0 suppresses the option suggestion");
      end;
   end Test_Suggestion_Policy_Option_Reaches_Report;

   procedure Test_Suggestion_Policy_Roots_Isolated (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
      Off : constant Root.Root_Command_Access := Root_With_Commands;
      On  : constant Root.Root_Command_Access := Root_With_Commands;
   begin
      Root.Set_Suggestion_Policy (Off, (Max_Distance => 0, others => <>));
      declare
         Run_Off : constant Integ.Captured_Run := Integ.Run_Captured (Off, "statuz");
         Run_On  : constant Integ.Captured_Run := Integ.Run_Captured (On, "statuz");
      begin
         Assert
           (not Has (Run_Off.Stderr, "'stat1'"), "the distance-0 root carries no candidate, got" & LF & Run_Off.Stderr);
         Assert (Has (Run_On.Stderr, "'stat1'"), "the default root keeps its suggestion");
      end;
   end Test_Suggestion_Policy_Roots_Isolated;

   procedure Test_Errors_Factories_Use_Default_Policy (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
      One : constant Errs.CLI_Error := Errs.Unknown_Command_Error ("statuz", Aclida_Candidate_Words.Words ("status"));
   begin
      Assert (Errs.Get_Suggestion_Count (One) = 1, "unknown command 'statuz' suggests 'status'");
      declare
         E : constant Errs.CLI_Error := Errs.Unknown_Command_Error ("stat", Equidistant_Commands);
      begin
         Assert
           (Errs.Get_Suggestion_Count (E) = 3,
            "the factory caps candidates at the default Max_Count, got" & Errs.Get_Suggestion_Count (E)'Image);
      end;
   end Test_Errors_Factories_Use_Default_Policy;

   procedure Test_Suggestion_Policy_Size (T : in out Suggestion_Policy_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
   begin
      Assert (Sug.Suggestion_Policy'Size / 8 <= 8192, "Suggestion_Policy at most 8 KiB");
   end Test_Suggestion_Policy_Size;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test
        (Caller.Create ("Test_Default_Suggestion_Policy_Values", Test_Default_Suggestion_Policy_Values'Access));
      S.Add_Test (Caller.Create ("Test_Suggest_Respects_Max_Count", Test_Suggest_Respects_Max_Count'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Suggest_Max_Distance_Zero_Yields_None", Test_Suggest_Max_Distance_Zero_Yields_None'Access));
      S.Add_Test (Caller.Create ("Test_Suggest_Respects_Max_Distance", Test_Suggest_Respects_Max_Distance'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Suggestion_Policy_Distance_Reaches_Report", Test_Suggestion_Policy_Distance_Reaches_Report'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Suggestion_Policy_Count_Reaches_Report", Test_Suggestion_Policy_Count_Reaches_Report'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Suggestion_Policy_Option_Reaches_Report", Test_Suggestion_Policy_Option_Reaches_Report'Access));
      S.Add_Test
        (Caller.Create ("Test_Suggestion_Policy_Roots_Isolated", Test_Suggestion_Policy_Roots_Isolated'Access));
      S.Add_Test
        (Caller.Create ("Test_Errors_Factories_Use_Default_Policy", Test_Errors_Factories_Use_Default_Policy'Access));
      S.Add_Test (Caller.Create ("Test_Suggestion_Policy_Size", Test_Suggestion_Policy_Size'Access));
      return S;
   end Suite;

end Aclida_Suggestion_Policy_Tests;
