-------------------------------------------------------------------------------
--  Aclida_I18n_Failure_Tests - Unit Tests for Translator Failure Containment (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;

with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.I18n.Failure_Test_Seam;

package body Aclida_I18n_Failure_Tests is

   use AUnit.Assertions;

   package Seam renames Aclida.CLI.I18n.Failure_Test_Seam;
   package Sites renames Aclida.CLI.I18n.Call_Sites;

   --  The translator under test raises this; the observer records its message.
   Spy_Failure : exception;

   Spy_Calls        : Natural := 0;
   Observed_Calls   : Natural := 0;
   Observed_Message : String_Type := Empty_String;

   --  Raises on every call, counting the calls it receives.
   function Raising (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with "boom";
      return Empty_String;  --  not reached; GNAT requires a return on every path
   end Raising;

   --  Raises with a message far longer than the bounded observer text.
   function Raising_Long (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with [1 .. 300 => 'x'];
      return Empty_String;  --  not reached; GNAT requires a return on every path
   end Raising_Long;

   procedure Observe (Name : String_Type; Message : String_Type) is
      pragma Unreferenced (Name);
   begin
      Observed_Calls := Observed_Calls + 1;
      Observed_Message := Message;
   end Observe;

   --  Process-wide reset: nothing installed, Propagate, no observer, guard clear.
   procedure Reset is
   begin
      Aclida.CLI.I18n.Deactivate;
      Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
      Seam.Set_Observer (null);
      Seam.Clear_Translator_Disabled;
      Spy_Calls := 0;
      Observed_Calls := 0;
      Observed_Message := Empty_String;
   end Reset;

   --  A run under Fallback with a translator that raises.
   procedure Arm (Translator : Aclida.CLI.I18n.Translation_Func) is
   begin
      Reset;
      Seam.Set_Policy (Aclida.CLI.I18n.Fallback);
      Aclida.CLI.I18n.Activate (Translator, To_String_Type ("fr"));
   end Arm;

   overriding procedure Tear_Down (T : in out I18n_Failure_Test) is
      pragma Unreferenced (T);
   begin
      Reset;
   end Tear_Down;

   --  @relation(FUNC-I18N-003)
   procedure Test_Fallback_Defaults_Per_Helper (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      pragma Unreferenced (T);
      One_Param : constant Sites.Param_Array := [1 => To_String_Type ("x")];
      One       : constant Sites.Param_Array := [1 => To_String_Type ("1")];
      Two       : constant Sites.Param_Array := [1 => To_String_Type ("2")];
      Text      : Aclida.CLI.I18n.Translated_Text;
   begin
      --  Tr: the msgid is the default.
      Arm (Raising'Access);
      Assert (To_Latin_1 (Sites.Tr (To_String_Type ("Hello"), "error")) = "Hello", "Tr shall fall back to the msgid");
      Assert (Spy_Calls = 1, "Tr: the translator shall be called once");

      --  Tr_Template: the expanded Default, never the {0} template.
      Arm (Raising'Access);
      Assert
        (To_Latin_1 (Sites.Tr_Template ("Unit {0} is bad", "error", One_Param, To_String_Type ("Unit x is bad")))
         = "Unit x is bad",
         "Tr_Template shall fall back to the expanded Default");

      --  Tr_Template_ST: same contract for a String_Type template.
      Arm (Raising'Access);
      Assert
        (To_Latin_1
           (Sites.Tr_Template_ST
              (To_String_Type ("Unit {0} is bad"), "error", One_Param, To_String_Type ("Unit x is bad")))
         = "Unit x is bad",
         "Tr_Template_ST shall fall back to the expanded Default");

      --  Tr_Plural: the count-driven Default for N = 1 and N = 2.
      Arm (Raising'Access);
      Assert
        (To_Latin_1 (Sites.Tr_Plural ("{0} file", "{0} files", "ctx", 1, One, To_String_Type ("1 file")))
         = "1 file",
         "Tr_Plural shall fall back to the singular Default for N = 1");
      Arm (Raising'Access);
      Assert
        (To_Latin_1 (Sites.Tr_Plural ("{0} file", "{0} files", "ctx", 2, Two, To_String_Type ("2 files")))
         = "2 files",
         "Tr_Plural shall fall back to the plural Default for N = 2");

      --  Tr_Text and Tr_Text_Plural carry the Default text.
      Arm (Raising'Access);
      Text := Sites.Tr_Text ("Unit {0} is bad", "error", One_Param, To_String_Type ("Unit x is bad"));
      Assert (To_Latin_1 (Text.Text) = "Unit x is bad", "Tr_Text shall carry the Default text");
      Assert (To_Latin_1 (Text.Msgid) = "Unit {0} is bad", "Tr_Text shall keep the msgid");

      Arm (Raising'Access);
      Text := Sites.Tr_Text_Plural ("{0} file", "{0} files", "ctx", 2, Two, To_String_Type ("2 files"));
      Assert (To_Latin_1 (Text.Text) = "2 files", "Tr_Text_Plural shall carry the plural Default text");
   end Test_Fallback_Defaults_Per_Helper;

   --  @relation(FUNC-I18N-003)
   procedure Test_Fallback_Failure_Disables_Later_Calls (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.9
      --@covers llr_16_i18n.10
      pragma Unreferenced (T);
   begin
      Arm (Raising'Access);
      Seam.Set_Observer (Observe'Access);

      Assert
        (To_Latin_1 (Sites.Tr (To_String_Type ("First"), "error")) = "First",
         "first failure shall return the default");
      Assert (Seam.Translator_Disabled, "the first failure shall disable the translator for the run");
      Assert (Spy_Calls = 1, "the translator shall be called once");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert (To_Latin_1 (Observed_Message) = "boom", "the observer shall receive the exception message");

      Assert
        (To_Latin_1 (Sites.Tr (To_String_Type ("Second"), "error")) = "Second",
         "a later call shall return the default");
      Assert (Spy_Calls = 1, "after the first failure the translator shall not be called again");
      Assert (Observed_Calls = 1, "the observer shall not be told again");
   end Test_Fallback_Failure_Disables_Later_Calls;

   --  @relation(FUNC-I18N-003)
   procedure Test_Fallback_Observer_Message_Is_Bounded (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.10
      pragma Unreferenced (T);
   begin
      Arm (Raising_Long'Access);
      Seam.Set_Observer (Observe'Access);

      Assert (To_Latin_1 (Sites.Tr (To_String_Type ("Hello"), "error")) = "Hello", "the default shall be returned");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert (Length (Observed_Message) = 200, "the observed message shall be bounded to 200 characters");
   end Test_Fallback_Observer_Message_Is_Bounded;

   --  @relation(FUNC-I18N-003)
   procedure Test_Propagate_Reraises_Translator_Failure (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      pragma Unreferenced (T);
      Raised : Boolean := False;
      Text   : String_Type := Empty_String;
   begin
      Reset;
      Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
      Aclida.CLI.I18n.Activate (Raising'Access, To_String_Type ("fr"));

      begin
         Text := Sites.Tr (To_String_Type ("Hello"), "error");
      exception
         when Spy_Failure =>
            Raised := True;
      end;

      Assert (Raised, "under Propagate the translator's exception shall reach the caller");
      Assert (not Seam.Translator_Disabled, "under Propagate the guard shall not be set");
      Assert (Observed_Calls = 0, "under Propagate the observer shall not be told");
      Assert (Length (Text) = 0, "the failed call shall not return a value");
   end Test_Propagate_Reraises_Translator_Failure;

   --  @relation(FUNC-I18N-003)
   procedure Test_Activate_Does_Not_Reset_Guard (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.9
      pragma Unreferenced (T);
   begin
      Arm (Raising'Access);
      Assert
        (To_Latin_1 (Sites.Tr (To_String_Type ("First"), "error")) = "First",
         "first failure shall return the default");
      Assert (Seam.Translator_Disabled, "the guard shall be set after the failure");

      --  A later install in the same run (as an in-run help request does).
      Aclida.CLI.I18n.Activate (Raising'Access, To_String_Type ("fr"));
      Assert (Seam.Translator_Disabled, "Activate shall not reset the guard");
      Assert (To_Latin_1 (Sites.Tr (To_String_Type ("Again"), "error")) = "Again", "the guard shall keep the default");
      Assert (Spy_Calls = 1, "a re-installed translator shall not be called after a failure in the run");
   end Test_Activate_Does_Not_Reset_Guard;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (I18n_Failure_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test
        (Caller.Create
           ("Test_Fallback_Defaults_Per_Helper", Test_Fallback_Defaults_Per_Helper'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Fallback_Failure_Disables_Later_Calls", Test_Fallback_Failure_Disables_Later_Calls'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Fallback_Observer_Message_Is_Bounded", Test_Fallback_Observer_Message_Is_Bounded'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Propagate_Reraises_Translator_Failure", Test_Propagate_Reraises_Translator_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Activate_Does_Not_Reset_Guard", Test_Activate_Does_Not_Reset_Guard'Access));
      return S;
   end Suite;

end Aclida_I18n_Failure_Tests;
