-------------------------------------------------------------------------------
--  Aclida.CLI.Environment.Oversized_Tests - Unit Tests for oversized environment values
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Environment_Variables;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.CLI.Completion.Shells.Detect;
with Aclida.CLI.Completion.Shells.Registry;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Commands.Root_Command.Internal;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Env_Decisions;
with Aclida.CLI.Env_Reader;
with Aclida.CLI.Ingress;
with Aclida_Occurrence_Test_Support;
with Aclida.CLI.Arguments;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Value_Source;
with Aclida.UTF_8;
with String_Types;

with Aclida_Test_Terminal;

package body Aclida.CLI.Environment.Oversized_Tests is

   use AUnit.Test_Cases.Registration;

   package Shell_Detect renames Aclida.CLI.Completion.Shells.Detect;
   package Shell_Registry renames Aclida.CLI.Completion.Shells.Registry;
   package Shell_Builtins renames Aclida.CLI.Completion.Shells.Builtins;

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

   --  One read of the variable Name; the lookups of the tests are pure functions of it.
   function Snap (Name : String) return Aclida.OS_Ingress_Value.Environment_Value is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      return Aclida.CLI.Env_Text.Item_Of (Outcome);
   end Snap;

   function Class_Of (Name : String; Limit : Natural) return Aclida.CLI.Env_Text.Env_Class
   is (Aclida.CLI.Env_Text.Classify_Item (Snap (Name), Limit));

   function Text_Of (Name : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.Env_Text.Value_Item (Snap (Name), Limit));

   function Equal_To (Name : String; Expected : Aclida.UTF_8.UTF_8_String; Limit : Natural) return Boolean
   is (Aclida.CLI.Env_Text.Equals_Item (Snap (Name), Expected, Limit));

   function Set_Of (Name : String) return Boolean
   is (Aclida.OS_Ingress_Value.Is_Present (Snap (Name)));

   Bound_Name      : constant String := "ACLIDA_ENV_OVERSIZED_TEST_BOUND";
   Standalone_Name : constant String := "ACLIDA_ENV_OVERSIZED_TEST_STANDALONE";
   Replacement     : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);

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
      --  Start from the absent state: a test that failed before its Clear_All leaves no value behind.
      Clear_All;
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
   procedure Test_Failed_Read_Is_Unset_For_The_Reader (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Failed_Read_Presence_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Failed_Read_Equality_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Failed_Read_Gives_No_Locale_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Failed_Read_Gives_No_Install_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Of_Present_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Equals_And_Presence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Candidates_Skip_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Source_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Binding_Decision (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shell_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shell_Detection_Skips_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reader_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Binding_Stops_The_Run (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Standalone_Env_Stops_The_Run (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_With_Help_One_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_With_Version_One_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Oversized_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Oversized environment values (Q-U3-3, A3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Oversized_Test_Case) is
   begin
      Register_Routine
        (T, Test_Failed_Read_Is_Unset_For_The_Reader'Access, "Failed OS read: the reader class is Unset");
      Register_Routine
        (T, Test_Failed_Read_Presence_Is_False'Access, "Failed OS read: the presence predicate is false");
      Register_Routine
        (T, Test_Failed_Read_Equality_Is_False'Access, "Failed OS read: the equality predicate is false");
      Register_Routine
        (T, Test_Failed_Read_Gives_No_Locale_Text'Access, "Failed OS read: no text for the locale candidates");
      Register_Routine
        (T, Test_Failed_Read_Gives_No_Install_Octets'Access, "Failed OS read: no octets for the install paths");
      Register_Routine (T, Test_Classify_At_Limit'Access, "Classify: at the limit Present, one above Oversized");
      Register_Routine (T, Test_Text_Of_Present_Value'Access, "Text: a Present value is Algorithm R of its octets");
      Register_Routine (T, Test_Equals_And_Presence'Access, "Equals is false for Oversized; Is_Set counts it");
      Register_Routine (T, Test_Candidates_Skip_Oversized'Access, "Locale candidates skip an oversized value");
      Register_Routine (T, Test_Source_At_Limit'Access, "Source at the limit: Present, Oversized, Empty, Unset");
      Register_Routine (T, Test_Binding_Decision'Access, "Binding: each class has its exact action");
      Register_Routine (T, Test_Completion_Cursor'Access, "Completion cursor: an oversized value keeps the default");
      Register_Routine (T, Test_Shell_Name'Access, "Completion shell: an oversized value selects no backend");
      Register_Routine
        (T,
         Test_Shell_Detection_Skips_Oversized'Access,
         "Shell detection: an oversized value reads as empty, next rule or no shell");
      Register_Routine (T, Test_Oversized_Diagnostic'Access, "Rejection line: one usage error, exact text");
      Register_Routine (T, Test_Reader_At_Limit'Access, "Reader at the limit: Present, Oversized");
      Register_Routine
        (T,
         Test_Oversized_Binding_Stops_The_Run'Access,
         "Oversized bound value: usage rejection, no default, no handler");
      Register_Routine
        (T,
         Test_Oversized_Standalone_Env_Stops_The_Run'Access,
         "Oversized standalone environment value: usage rejection, one line");
      Register_Routine
        (T,
         Test_Oversized_With_Help_One_Diagnostic'Access,
         "Oversized bound value with a subcommand help request: one diagnostic, usage code");
      Register_Routine
        (T,
         Test_Oversized_With_Version_One_Diagnostic'Access,
         "Oversized bound value with a bundled version request: one diagnostic, usage code");
   end Register_Tests;

   --  An OS failure of an environment read, built by hand: POSIX never fails, so the failure cannot be
   --  produced by the OS here (code 8 is ERROR_NOT_ENOUGH_MEMORY).
   Failed_Read : constant Aclida.OS_Ingress.Environment_Results.Result :=
     Aclida.OS_Ingress.Environment_Results.Failure (8);

   procedure Test_Failed_Read_Is_Unset_For_The_Reader (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the reader takes an OS failure of the read as an unset variable
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Assert (Classify_Outcome (Failed_Read, Aclida.CLI.Ingress.Argv_Limit) = Unset, "a failed read is Unset");
      Assert (Classify_Outcome (Failed_Read, 0) = Unset, "a failed read is Unset at the limit 0");
   end Test_Failed_Read_Is_Unset_For_The_Reader;

   procedure Test_Failed_Read_Presence_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the presence predicate takes an OS failure of the read as unset
      pragma Unreferenced (T);
   begin
      Assert (not Aclida.CLI.Env_Text.Is_Present_Outcome (Failed_Read), "a failed read is not present");
   end Test_Failed_Read_Presence_Is_False;

   procedure Test_Failed_Read_Equality_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the equality predicate takes an OS failure of the read as unset
      pragma Unreferenced (T);
   begin
      Assert
        (not Aclida.CLI.Env_Text.Equals_Outcome (Failed_Read, "x", Aclida.CLI.Ingress.Argv_Limit),
         "a failed read is not equal to a text");
      Assert
        (not Aclida.CLI.Env_Text.Equals_Outcome (Failed_Read, "", Aclida.CLI.Ingress.Argv_Limit),
         "a failed read is not equal to the empty text either (it is not set)");
   end Test_Failed_Read_Equality_Is_False;

   procedure Test_Failed_Read_Gives_No_Locale_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: locale choice and shell detection take an OS failure as unset
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.CLI.Env_Text.Value_Outcome (Failed_Read, Aclida.CLI.Ingress.Argv_Limit) = "",
         "a failed read has the empty text");
      Assert
        (Aclida.CLI.Env_Text.First_Non_Empty
           (Aclida.CLI.Env_Text.Value_Outcome (Failed_Read, Aclida.CLI.Ingress.Argv_Limit),
            "fr_FR",
            "en_US")
         = "fr_FR",
         "the next candidate is chosen after a failed read");
   end Test_Failed_Read_Gives_No_Locale_Text;

   procedure Test_Failed_Read_Gives_No_Install_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: install paths take an OS failure of the read as an unset variable
      pragma Unreferenced (T);
   begin
      Assert (Aclida.CLI.Env_Text.Raw_Outcome (Failed_Read) = "", "a failed read has no octets");
      Assert (Aclida.CLI.Env_Text.Raw_Outcome (Failed_Read)'First = 1, "the octets are one-based");
   end Test_Failed_Read_Gives_No_Install_Octets;

   procedure Test_Classify_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Class_Of (Len5_Name, 5) = Present, "a 5-octet value at the limit 5 is Present");
      Assert (Class_Of (Len5_Name, 4) = Oversized, "a 5-octet value at the limit 4 is Oversized");
      Assert (Class_Of (Len5_Name, 0) = Oversized, "a 5-octet value at the limit 0 is Oversized");
      Assert (Class_Of (Ill_Name, 2) = Present, "C3 28 at the limit 2 is Present");
      Assert (Class_Of (Ill_Name, 1) = Oversized, "C3 28 at the limit 1 is Oversized");
      Assert (Class_Of (E0_Name, 3) = Present, "E0 80 80 at the limit 3 is Present");
      Assert (Class_Of (E0_Name, 2) = Oversized, "E0 80 80 at the limit 2 is Oversized");
      Assert (Class_Of (Empty_Name, 0) = Empty, "a present-empty value at the limit 0 is Empty");
      Assert (Class_Of (Absent_Name, 5) = Unset, "an absent variable is Unset");
      Clear_All;
   end Test_Classify_At_Limit;

   procedure Test_Text_Of_Present_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
   begin
      Set_All;
      Assert (Text_Of (Ill_Name, 2) = Replacement & "(", "C3 28 is U+FFFD then '('");
      Assert (Text_Of (E0_Name, 3) = Replacement & Replacement & Replacement, "E0 80 80 is three U+FFFD");
      Assert
        (Text_Of (Edge_Name, 5) = Replacement & "A" & Replacement,
         "EF BF BD 41 C3: the well-formed U+FFFD, A, then the truncated C3 as U+FFFD");
      Assert (Text_Of (Edge_Name, 4) = "", "an oversized value has no text");
      Assert (Text_Of (Empty_Name, 0) = "", "a present-empty value has the empty text");
      Assert (Text_Of (Absent_Name, 5) = "", "an absent variable has the empty text");
      Clear_All;
   end Test_Text_Of_Present_Value;

   procedure Test_Equals_And_Presence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36, llr_17_env.43
      pragma Unreferenced (T);
   begin
      Set_All;
      Assert (Equal_To (Len5_Name, "abcde", 5), "an exact Present text is equal");
      Assert (not Equal_To (Len5_Name, "abcde", 4), "an oversized value is not equal");
      Assert (not Equal_To (Len5_Name, "", 4), "an oversized value is not equal to the empty text either");
      Assert (Equal_To (Empty_Name, "", 5), "a present-empty value equals the empty text");
      Assert (not Equal_To (Absent_Name, "", 5), "an absent variable is never equal");
      Assert (Set_Of (Len5_Name), "a set variable is present");
      Assert (Set_Of (Empty_Name), "a present-empty variable is present");
      Assert (not Set_Of (Absent_Name), "an absent variable is not present");
      Clear_All;
   end Test_Equals_And_Presence;

   procedure Test_Candidates_Skip_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.42, llr_17_env.45
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert
        (First_Non_Empty (Text_Of (Len5_Name, 4), "fr_FR", "en_US") = "fr_FR",
         "an oversized LC_ALL is skipped for LC_MESSAGES");
      Assert
        (First_Non_Empty (Text_Of (Len5_Name, 4), Text_Of (Len5_Name, 4), "en_US") = "en_US",
         "two oversized candidates are skipped for LANG");
      Assert (First_Non_Empty ("", "", "") = "", "no candidate gives the empty text");
      Assert (First_Non_Empty ("fr_FR", "", "") = "fr_FR", "a non-empty first candidate wins");
      Clear_All;
   end Test_Candidates_Skip_Oversized;

   procedure Test_Source_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
   begin
      Set_All;
      Assert (Class_Of (Len5_Name, 5) = Present, "Source at the limit is Present");
      Assert (Class_Of (Len5_Name, 4) = Oversized, "Source one above the limit is Oversized");
      Assert (Class_Of (Empty_Name, 0) = Empty, "Source of a present-empty variable is Empty");
      Assert (Class_Of (Absent_Name, 5) = Unset, "Source of an absent variable is Unset");
      Assert (Text_Of (Len5_Name, 5) = "abcde", "the text of a Present value is its octets");
      Clear_All;
   end Test_Source_At_Limit;

   procedure Test_Binding_Decision (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36, llr_17_env.40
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
      --@covers llr_17_env.41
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
      --@covers llr_17_env.41
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text;
      use Aclida.CLI.Env_Decisions;
   begin
      Assert (Shell_Name_From_Env (Oversized, "") = "", "an oversized ACLIDA_COMPLETE_SHELL names no backend");
      Assert (Shell_Name_From_Env (Present, "zsh") = "zsh", "a present ACLIDA_COMPLETE_SHELL names its backend");
      Assert (Shell_Name_From_Env (Unset, "") = "", "an unset ACLIDA_COMPLETE_SHELL names no backend");
   end Test_Shell_Name;

   --  The shell detection reads each variable through Value_Item (detect.adb:261-271): an oversized
   --  value is the empty text, which the pure core treats as an unset variable.
   procedure Test_Shell_Detection_Skips_Oversized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.44
      pragma Unreferenced (T);
      use type Shell_Detect.Detection_Status;
      use type Aclida.CLI.Completion.Shells.Backend.Nullable_Shell_Backend_Access;

      function Binding (Name : String; Value : Aclida.UTF_8.UTF_8_String) return Shell_Detect.Env_Binding
      is (Shell_Detect.Env_Binding'
            (Name => String_Types.To_String_Type (Name), Value => String_Types.To_String_Type (Value)));

      Registry : constant Shell_Registry.Shell_Backend_Registry_Access := new Shell_Registry.Shell_Backend_Registry;
      Ignored  : Shell_Registry.Result_Type;
   begin
      for Kind in Aclida.CLI.Completion.Shells.Shell_Kind loop
         Shell_Registry.Register (Registry.all, Shell_Builtins.Backend (Kind), Ignored);
      end loop;
      Set_All;
      declare
         Oversized_Text : constant Aclida.UTF_8.UTF_8_String := Text_Of (Len5_Name, 4);
         Next_Rule      : constant Shell_Detect.Shell_Detection :=
           Shell_Detect.Detect_Shell_From_Env
             (Registry, [Binding ("ZSH_VERSION", Oversized_Text), Binding ("BASH_VERSION", "5.2")]);
         None_Left      : constant Shell_Detect.Shell_Detection :=
           Shell_Detect.Detect_Shell_From_Env
             (Registry, [Binding ("ZSH_VERSION", Oversized_Text), Binding ("SHELL", Oversized_Text)]);
      begin
         Assert (Oversized_Text = "", "an oversized value is read as the empty text");
         Assert
           (Next_Rule.Status = Shell_Detect.Detected
            and then Next_Rule.Backend = Shell_Builtins.Backend (Aclida.CLI.Completion.Shells.Bash),
            "an oversized ZSH_VERSION is skipped for BASH_VERSION");
         Assert
           (None_Left.Status = Shell_Detect.Not_Detected and then None_Left.Backend = null,
            "when every variable is oversized, no shell is detected");
      end;
      Clear_All;
   end Test_Shell_Detection_Skips_Oversized;

   procedure Test_Oversized_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      use type Aclida.CLI.Diagnostics.Severity_Level;
      D : constant Aclida.CLI.Diagnostics.Diagnostic :=
        Aclida.CLI.Commands.Root_Command.Internal.Oversized_Env_Diagnostic;
   begin
      Assert (Aclida.CLI.Diagnostics.Severity (D) = Aclida.CLI.Diagnostics.Error, "the rejection is an error");
      Assert
        (String_Types.To_UTF_8 (Aclida.CLI.Diagnostics.Code (D)) = "invalid-env-value",
         "the rejection carries the invalid-env-value code");
      Assert
        (String_Types.To_UTF_8 (Aclida.CLI.Diagnostics.Message (D).Text) = "argument value exceeds the length limit",
         "the rejection line is the ingress line, exactly");
      Assert
        (not Aclida.CLI.Diagnostics.Has_Explicit_Exit_Code (D),
         "no explicit exit code: the root maps the error to the usage exit code");
      Assert
        (Integer'Image (Integer (Aclida.CLI.Commands.Root_Command.Exit_Usage_Error)) = " 2",
         "the usage exit code is 2");
   end Test_Oversized_Diagnostic;

   procedure Test_Reader_At_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
   begin
      Set_All;
      Assert
        (Aclida.CLI.Env_Reader.Read_With_Limit (String_Types.To_String_Type (Len5_Name), 5).Source = Present,
         "a 5-octet value at the limit 5 is read Present");
      Assert
        (Aclida.CLI.Env_Reader.Read_With_Limit (String_Types.To_String_Type (Len5_Name), 4).Source = Oversized,
         "a 5-octet value at the limit 4 is read Oversized");
      Clear_All;
   end Test_Reader_At_Limit;

   procedure Test_Oversized_Binding_Stops_The_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      use type Aclida.CLI.Commands.Root_Command.Exit_Code;
      use type Aclida.CLI.Value_Source.Value_Source;
      package Occ renames Aclida_Occurrence_Test_Support;
      App      : constant Aclida.CLI.Commands.Root_Command.Root_Command_Access := Occ.New_App;
      Name_Opt : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "name", Env_Name => Bound_Name, Env_Is_Explicit => True, Default => "dflt");
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Code     : Aclida.CLI.Commands.Root_Command.Exit_Code;
   begin
      Aclida.CLI.Commands.Root_Command.Add_Option (App, Name_Opt);
      Occ.Reset_Spies;
      Occ.Set_Env (Bound_Name, "abcdefghi");
      Code := Aclida.CLI.Commands.Root_Command.Internal.Run_With_Limit (App, Argv, 4, Out_Sink, Err_Sink);
      Occ.Clear_Env (Bound_Name);
      Assert (Code = Aclida.CLI.Commands.Root_Command.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Name_Opt) = Aclida.CLI.Value_Source.Unset,
         "the declared default is not applied to the rejected binding");
      Assert
        (String_Types.To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink))
         = "error: argument value exceeds the length limit" & ASCII.LF,
         "the rejection line is written once, exactly");
   end Test_Oversized_Binding_Stops_The_Run;

   --  A standalone environment variable above the limit: the run ends with the usage code and one rejection line.
   procedure Test_Oversized_Standalone_Env_Stops_The_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      use type Aclida.CLI.Commands.Root_Command.Exit_Code;
      package Occ renames Aclida_Occurrence_Test_Support;
      App      : constant Aclida.CLI.Commands.Root_Command.Root_Command_Access := Occ.New_App;
      Var      : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => Standalone_Name);
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Code     : Aclida.CLI.Commands.Root_Command.Exit_Code;
   begin
      Aclida.CLI.Commands.Root_Command.Add_Environment_Variable (App, Var);
      Occ.Set_Env (Standalone_Name, "abcdefghi");
      Code := Aclida.CLI.Commands.Root_Command.Internal.Run_With_Limit (App, Argv, 4, Out_Sink, Err_Sink);
      Occ.Clear_Env (Standalone_Name);
      Assert (Code = Aclida.CLI.Commands.Root_Command.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert
        (String_Types.To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink))
         = "error: argument value exceeds the length limit" & ASCII.LF,
         "the rejection line is written once, exactly");
   end Test_Oversized_Standalone_Env_Stops_The_Run;

   --  A help or version request that misses the fast path (a subcommand's -h, a bundled -V) is still
   --  handled, and the usage rejection follows its output: once, with the usage exit code, and no
   --  second line for a hook that never ran (review U3A-101).
   procedure Run_Request
     (Line     : String;
      Out_Text : out String_Types.String_Type;
      Err_Text : out String_Types.String_Type;
      Code     : out Aclida.CLI.Commands.Root_Command.Exit_Code)
   is
      package Occ renames Aclida_Occurrence_Test_Support;
      App      : constant Aclida.CLI.Commands.Root_Command.Root_Command_Access := Occ.New_App;
      Name_Opt : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Env_Name => Bound_Name, Env_Is_Explicit => True);
      Sub_Id   : constant Occ.Cmd.Command_Id := Occ.Add_Sub (App, "sub");
      pragma Unreferenced (Sub_Id);
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
   begin
      Aclida.CLI.Commands.Root_Command.Add_Option (App, Name_Opt);
      --  A second short flag, so that "-Vq" is a bundle that misses the fast path.
      Aclida.CLI.Commands.Root_Command.Add_Flag
        (App, Aclida.CLI.Arguments.New_Flag (Long_Name => String_Types.To_String_Type ("quiet"), Short_Name => 'q'));
      Occ.Reset_Spies;
      Occ.Set_Env (Bound_Name, "abcdefghi");
      Code := Aclida.CLI.Commands.Root_Command.Internal.Run_With_Limit (App, Occ.Argv (Line), 4, Out_Sink, Err_Sink);
      Occ.Clear_Env (Bound_Name);
      Out_Text := Aclida_Test_Terminal.Captured (Out_Sink);
      Err_Text := Aclida_Test_Terminal.Captured (Err_Sink);
   end Run_Request;

   --  Precedent: a help request does not hide a binding error; the output is written, then the
   --  diagnostics, and the first failure's code decides (Builtin_Request_Exit, root_command.adb:7062).
   procedure Test_Oversized_With_Help_One_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, help or version request with an oversized value, not stated by an LLR (O-U3-11)
      pragma Unreferenced (T);
      use type Aclida.CLI.Commands.Root_Command.Exit_Code;
      Out_Text : String_Types.String_Type;
      Err_Text : String_Types.String_Type;
      Code     : Aclida.CLI.Commands.Root_Command.Exit_Code;
   begin
      Run_Request ("sub -h", Out_Text, Err_Text, Code);
      Assert (Code = Aclida.CLI.Commands.Root_Command.Exit_Usage_Error, "the usage exit code, not the internal one");
      Assert (String_Types.Length (Out_Text) > 0, "the help output is still written");
      Assert
        (String_Types.To_UTF_8 (Err_Text) = "error: argument value exceeds the length limit" & ASCII.LF,
         "exactly one diagnostic line, no second line for a hook");
   end Test_Oversized_With_Help_One_Diagnostic;

   procedure Test_Oversized_With_Version_One_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, help or version request with an oversized value, not stated by an LLR (O-U3-11)
      pragma Unreferenced (T);
      use type Aclida.CLI.Commands.Root_Command.Exit_Code;
      Out_Text : String_Types.String_Type;
      Err_Text : String_Types.String_Type;
      Code     : Aclida.CLI.Commands.Root_Command.Exit_Code;
   begin
      Run_Request ("-Vq", Out_Text, Err_Text, Code);
      Assert (Code = Aclida.CLI.Commands.Root_Command.Exit_Usage_Error, "the usage exit code, not the internal one");
      Assert (String_Types.Length (Out_Text) > 0, "the version output is still written");
      Assert
        (String_Types.To_UTF_8 (Err_Text) = "error: argument value exceeds the length limit" & ASCII.LF,
         "exactly one diagnostic line, no second line for a hook");
   end Test_Oversized_With_Version_One_Diagnostic;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Oversized_Test_Case));
      return Result;
   end Suite;

end Aclida.CLI.Environment.Oversized_Tests;
