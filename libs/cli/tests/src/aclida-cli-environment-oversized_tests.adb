-------------------------------------------------------------------------------
--  Aclida.CLI.Environment.Oversized_Tests - Unit Tests for oversized environment values
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Environment_Variables;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Env_Text;
with Aclida.CLI.Env_Decisions;

package body Aclida.CLI.Environment.Oversized_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  The String holding the given octets, with lower bound 1.
   function Octets (List : Octet_List) return String;

   function Octets (List : Octet_List) return String is
      Result : String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   Replacement : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);

   Len5_Name   : constant String := "ACLIDA_ENV_OVERSIZED_TEST_LEN5";
   Ill_Name    : constant String := "ACLIDA_ENV_OVERSIZED_TEST_ILL";
   E0_Name     : constant String := "ACLIDA_ENV_OVERSIZED_TEST_E0";
   Edge_Name   : constant String := "ACLIDA_ENV_OVERSIZED_TEST_EDGE";
   Empty_Name  : constant String := "ACLIDA_ENV_OVERSIZED_TEST_EMPTY";
   Absent_Name : constant String := "ACLIDA_ENV_OVERSIZED_TEST_ABSENT";

   procedure Set_All;
   procedure Clear_All;

   procedure Set_All is
   begin
      Ada.Environment_Variables.Set (Len5_Name, "abcde");
      Ada.Environment_Variables.Set (Ill_Name, Octets ([16#C3#, 16#28#]));
      Ada.Environment_Variables.Set (E0_Name, Octets ([16#E0#, 16#80#, 16#80#]));
      Ada.Environment_Variables.Set (Edge_Name, Octets ([16#EF#, 16#BF#, 16#BD#, 16#41#, 16#C3#]));
      Ada.Environment_Variables.Set (Empty_Name, "");
      Ada.Environment_Variables.Clear (Absent_Name);
   end Set_All;

   procedure Clear_All is
   begin
      Ada.Environment_Variables.Clear (Len5_Name);
      Ada.Environment_Variables.Clear (Ill_Name);
      Ada.Environment_Variables.Clear (E0_Name);
      Ada.Environment_Variables.Clear (Edge_Name);
      Ada.Environment_Variables.Clear (Empty_Name);
      Ada.Environment_Variables.Clear (Absent_Name);
   end Clear_All;

   type Env_Oversized_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Oversized_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Oversized_Test_Case);

   procedure Test_Classify_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Of_Present_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Equals_And_Presence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Candidates_Skip_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Source_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Binding_Decision (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shell_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Oversized_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Oversized environment values (Q-U3-3, A3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Oversized_Test_Case) is
   begin
      Register_Routine (T, Test_Classify_At_Limit'Access, "Classify: at the limit Present, one above Oversized");
      Register_Routine (T, Test_Text_Of_Present_Value'Access, "Text: a Present value is Algorithm R of its octets");
      Register_Routine (T, Test_Equals_And_Presence'Access, "Equals is false for Oversized; Is_Set counts it");
      Register_Routine (T, Test_Candidates_Skip_Oversized'Access, "Locale candidates skip an oversized value");
      Register_Routine (T, Test_Source_At_Limit'Access, "Source at the limit: Present, Oversized, Empty, Unset");
      Register_Routine (T, Test_Binding_Decision'Access, "Binding: each class has its exact action");
      Register_Routine (T, Test_Completion_Cursor'Access, "Completion cursor: an oversized value keeps the default");
      Register_Routine (T, Test_Shell_Name'Access, "Completion shell: an oversized value selects no backend");
   end Register_Tests;

   procedure Test_Classify_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (a value longer than the limit is rejected, not converted)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Classify (Len5_Name, 5) = Present, "a 5-octet value at the limit 5 is Present");
      Assert (Classify (Len5_Name, 4) = Oversized, "a 5-octet value at the limit 4 is Oversized");
      Assert (Classify (Len5_Name, 0) = Oversized, "a 5-octet value at the limit 0 is Oversized");
      Assert (Classify (Ill_Name, 2) = Present, "C3 28 at the limit 2 is Present");
      Assert (Classify (Ill_Name, 1) = Oversized, "C3 28 at the limit 1 is Oversized");
      Assert (Classify (E0_Name, 3) = Present, "E0 80 80 at the limit 3 is Present");
      Assert (Classify (E0_Name, 2) = Oversized, "E0 80 80 at the limit 2 is Oversized");
      Assert (Classify (Empty_Name, 0) = Empty, "a present-empty value at the limit 0 is Empty");
      Assert (Classify (Absent_Name, 5) = Unset, "an absent variable is Unset");
      Clear_All;
   end Test_Classify_At_Limit;

   procedure Test_Text_Of_Present_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (the text of a raw value is Algorithm R, one U+FFFD per subpart)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Value (Ill_Name, 2) = Replacement & "(", "C3 28 is U+FFFD then '('");
      Assert (Value (E0_Name, 3) = Replacement & Replacement & Replacement, "E0 80 80 is three U+FFFD");
      Assert
        (Value (Edge_Name, 5) = Replacement & "A" & Replacement,
         "EF BF BD 41 C3: the well-formed U+FFFD, A, then the truncated C3 as U+FFFD");
      Assert (Value (Edge_Name, 4) = "", "an oversized value has no text");
      Assert (Value (Empty_Name, 0) = "", "a present-empty value has the empty text");
      Assert (Value (Absent_Name, 5) = "", "an absent variable has the empty text");
      Clear_All;
   end Test_Text_Of_Present_Value;

   procedure Test_Equals_And_Presence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (prerequisites: an oversized value is present and never equal)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Equals (Len5_Name, "abcde", 5), "an exact Present text is equal");
      Assert (not Equals (Len5_Name, "abcde", 4), "an oversized value is not equal");
      Assert (not Equals (Len5_Name, "", 4), "an oversized value is not equal to the empty text either");
      Assert (Equals (Empty_Name, "", 5), "a present-empty value equals the empty text");
      Assert (not Equals (Absent_Name, "", 5), "an absent variable is never equal");
      Assert (Is_Set (Len5_Name), "a set variable is present");
      Assert (Is_Set (Empty_Name), "a present-empty variable is present");
      Assert (not Is_Set (Absent_Name), "an absent variable is not present");
      Clear_All;
   end Test_Equals_And_Presence;

   procedure Test_Candidates_Skip_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (the locale candidates: an oversized one is skipped)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert
        (First_Non_Empty (Value (Len5_Name, 4), "fr_FR", "en_US") = "fr_FR",
         "an oversized LC_ALL is skipped for LC_MESSAGES");
      Assert
        (First_Non_Empty (Value (Len5_Name, 4), Value (Len5_Name, 4), "en_US") = "en_US",
         "two oversized candidates are skipped for LANG");
      Assert (First_Non_Empty ("", "", "") = "", "no candidate gives the empty text");
      Clear_All;
   end Test_Candidates_Skip_Oversized;

   procedure Test_Source_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (Read classifies the raw value against the limit)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Classify (Len5_Name, 5) = Present, "Source at the limit is Present");
      Assert (Classify (Len5_Name, 4) = Oversized, "Source one above the limit is Oversized");
      Assert (Classify (Empty_Name, 0) = Empty, "Source of a present-empty variable is Empty");
      Assert (Classify (Absent_Name, 5) = Unset, "Source of an absent variable is Unset");
      Assert (Aclida.CLI.Env_Text.Value (Len5_Name, 5) = "abcde", "the text of a Present value is its octets");
      Clear_All;
   end Test_Source_At_Limit;

   procedure Test_Binding_Decision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (a value binding rejects an oversized value; presence counts it)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
      use Aclida.CLI.Env_Decisions;
   begin
      Assert (Binding (Unset, False, False) = Aclida.CLI.Env_Decisions.Skip, "Unset is skipped");
      Assert (Binding (Unset, True, True) = Aclida.CLI.Env_Decisions.Skip, "Unset is skipped, presence-only too");
      Assert
        (Binding (Empty, False, False) = Aclida.CLI.Env_Decisions.Skip, "Empty without Allow_Empty_Env is skipped");
      Assert (Binding (Empty, False, True) = Aclida.CLI.Env_Decisions.Bind, "Empty with Allow_Empty_Env is bound");
      Assert
        (Binding (Empty, True, False) = Aclida.CLI.Env_Decisions.Skip,
         "a presence-only Empty without Allow_Empty_Env is skipped");
      Assert (Binding (Present, False, False) = Aclida.CLI.Env_Decisions.Bind, "Present is bound");
      Assert (Binding (Present, True, True) = Aclida.CLI.Env_Decisions.Bind, "Present is bound, presence-only too");
      Assert
        (Binding (Oversized, False, False) = Aclida.CLI.Env_Decisions.Reject_Oversized,
         "an oversized value binding is rejected");
      Assert
        (Binding (Oversized, False, True) = Aclida.CLI.Env_Decisions.Reject_Oversized,
         "an oversized value binding is rejected even with Allow_Empty_Env");
      Assert
        (Binding (Oversized, True, False) = Aclida.CLI.Env_Decisions.Bind,
         "an oversized presence-only binding counts the variable present");
      Assert
        (Binding (Oversized, True, True) = Aclida.CLI.Env_Decisions.Bind,
         "an oversized presence-only binding is bound");
   end Test_Binding_Decision;

   procedure Test_Completion_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (ACLIDA_COMP_CWORD: an oversized value keeps the default cursor)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
      use Aclida.CLI.Env_Decisions;
   begin
      --  Three words after the program name: the default cursor is 4.
      Assert (Cursor_From_Env (Unset, "", 3) = 4, "an unset variable keeps the default cursor 4");
      Assert (Cursor_From_Env (Empty, "", 3) = 4, "an empty variable keeps the default cursor 4");
      Assert (Cursor_From_Env (Present, "2", 3) = 3, "the index 2 gives the cursor 3");
      Assert (Cursor_From_Env (Present, "0", 3) = 1, "the index 0 gives the cursor 1");
      Assert (Cursor_From_Env (Present, "4", 3) = 4, "an index past the words keeps the default");
      Assert (Cursor_From_Env (Present, "x", 3) = 4, "an unparsable value keeps the default");
      Assert
        (Cursor_From_Env (Oversized, "2", 3) = 4, "an oversized variable keeps the default cursor, whatever its text");
   end Test_Completion_Cursor;

   procedure Test_Shell_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (ACLIDA_COMPLETE_SHELL: an oversized value selects no backend)
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
      use Aclida.CLI.Env_Decisions;
   begin
      Assert (Shell_Name_From_Env (Oversized, "") = "", "an oversized ACLIDA_COMPLETE_SHELL names no backend");
      Assert (Shell_Name_From_Env (Present, "zsh") = "zsh", "a present ACLIDA_COMPLETE_SHELL names its backend");
      Assert (Shell_Name_From_Env (Unset, "") = "", "an unset ACLIDA_COMPLETE_SHELL names no backend");
   end Test_Shell_Name;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Oversized_Test_Case));
      return Result;
   end Suite;

end Aclida.CLI.Environment.Oversized_Tests;
