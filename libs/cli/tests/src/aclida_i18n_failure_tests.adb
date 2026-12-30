-------------------------------------------------------------------------------
--  Aclida_I18n_Failure_Tests - Unit Tests for Translator Failure Containment (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida_Parse_Support;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;

with Aclida.CLI.Context;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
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

   --  The guard as the observer saw it: it must be set before the observer runs.
   Observed_Disabled : Boolean := False;

   --  Raises on every call, counting the calls it receives.
   function Raising (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with "boom";
      return "";  --  not reached; GNAT requires a return on every path
   end Raising;

   --  Raises with a message far longer than the bounded observer text.
   function Raising_Long (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with [1 .. 300 => 'x'];
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Long;

   --  A message of 200 characters: "a a a ... a " (the GNAT runtime cap). Redacting the value "a"
   --  replaces each whole word by the 10-character marker, so the redacted text outgrows the bound.
   Spaced_Words : constant String := [for I in 1 .. 200 => (if I mod 2 = 1 then 'a' else ' ')];

   function Raising_Words (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with Spaced_Words;
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Words;

   --  Raises with an empty message (GNAT fills in a location for a bare raise).
   function Raising_Empty (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with "";
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Empty;

   procedure Observe (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) is
      pragma Unreferenced (Name);
   begin
      Observed_Calls := Observed_Calls + 1;
      Observed_Message := To_String_Type (Message);
      Observed_Disabled := Seam.Translator_Disabled;
   end Observe;

   --  An observer that raises: the failure must be ignored, not propagated.
   procedure Observe_And_Raise (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) is
      pragma Unreferenced (Name, Message);
   begin
      Observed_Calls := Observed_Calls + 1;
      Observed_Disabled := Seam.Translator_Disabled;
      raise Spy_Failure with "observer failed";
   end Observe_And_Raise;

   --  Process-wide reset: nothing installed, Propagate, no observer, guard clear.
   procedure Reset is
   begin
      Aclida.CLI.I18n.Deactivate;
      Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
      Seam.Set_Observer (null);
      Seam.Clear_Translator_Disabled;
      Seam.Clear_Sensitive_Values;
      Spy_Calls := 0;
      Observed_Calls := 0;
      Observed_Message := Empty_String;
      Observed_Disabled := False;
   end Reset;

   --  A run under Fallback with a translator that raises.
   procedure Arm (Translator : Aclida.CLI.I18n.Translation_Func) is
   begin
      Reset;
      Seam.Set_Policy (Aclida.CLI.I18n.Fallback);
      Aclida.CLI.I18n.Activate (Translator, "fr");
   end Arm;

   overriding
   procedure Tear_Down (T : in out I18n_Failure_Test) is
      pragma Unreferenced (T);
   begin
      Reset;
   end Tear_Down;

   --  @relation(FUNC-I18N-003)
   procedure Test_Fallback_Defaults_Per_Helper (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      pragma Unreferenced (T);
      One_Param : constant Sites.Param_Array := [1 => Sites.To_Param ("x")];
      One       : constant Sites.Param_Array := [1 => Sites.To_Param ("1")];
      Two       : constant Sites.Param_Array := [1 => Sites.To_Param ("2")];
      Text      : Aclida.CLI.I18n.Translated_Text;
   begin
      --  Tr: the msgid is the default.
      Arm (Raising'Access);
      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello", "Tr shall fall back to the msgid");
      Assert (Spy_Calls = 1, "Tr: the translator shall be called once");

      --  Tr_Template: the expanded Default, never the {0} template.
      Arm (Raising'Access);
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Template
                 (Msgid => "Unit {0} is bad", Ctxt => "error", Params => One_Param, Default => "Unit x is bad")))
         = "Unit x is bad",
         "Tr_Template shall fall back to the expanded Default");

      --  Tr_Template: same contract for a String_Type template.
      Arm (Raising'Access);
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Template
                 (Msgid => "Unit {0} is bad", Ctxt => "error", Params => One_Param, Default => "Unit x is bad")))
         = "Unit x is bad",
         "Tr_Template shall fall back to the expanded Default");

      --  Tr_Plural: the count-driven Default for N = 1 and N = 2.
      Arm (Raising'Access);
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Plural
                 (Msgid        => "{0} file",
                  Msgid_Plural => "{0} files",
                  Ctxt         => "ctx",
                  N            => 1,
                  Params       => One,
                  Default      => "1 file")))
         = "1 file",
         "Tr_Plural shall fall back to the singular Default for N = 1");
      Arm (Raising'Access);
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Plural
                 (Msgid        => "{0} file",
                  Msgid_Plural => "{0} files",
                  Ctxt         => "ctx",
                  N            => 2,
                  Params       => Two,
                  Default      => "2 files")))
         = "2 files",
         "Tr_Plural shall fall back to the plural Default for N = 2");

      --  Tr_Text and Tr_Text_Plural carry the Default text.
      Arm (Raising'Access);
      Text :=
        Sites.Tr_Text (Msgid => "Unit {0} is bad", Ctxt => "error", Params => One_Param, Default => "Unit x is bad");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Text (Text))) = "Unit x is bad",
         "Tr_Text shall carry the Default text");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Msgid (Text))) = "Unit {0} is bad",
         "Tr_Text shall keep the msgid");

      Arm (Raising'Access);
      Text :=
        Sites.Tr_Text_Plural
          (Msgid        => "{0} file",
           Msgid_Plural => "{0} files",
           Ctxt         => "ctx",
           N            => 2,
           Params       => Two,
           Default      => "2 files");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Text (Text))) = "2 files",
         "Tr_Text_Plural shall carry the plural Default text");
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
        (To_Latin_1 (To_String_Type (Sites.Tr ("First", "error"))) = "First", "first failure shall return the default");
      Assert (Seam.Translator_Disabled, "the first failure shall disable the translator for the run");
      Assert (Spy_Calls = 1, "the translator shall be called once");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert (To_Latin_1 (Observed_Message) = "boom", "the observer shall receive the exception message");

      Assert
        (To_Latin_1 (To_String_Type (Sites.Tr ("Second", "error"))) = "Second",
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

      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello", "the default shall be returned");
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
      Aclida.CLI.I18n.Activate (Raising'Access, "fr");

      begin
         Text := To_String_Type (Sites.Tr ("Hello", "error"));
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
        (To_Latin_1 (To_String_Type (Sites.Tr ("First", "error"))) = "First", "first failure shall return the default");
      Assert (Seam.Translator_Disabled, "the guard shall be set after the failure");

      --  A later install in the same run (as an in-run help request does).
      Aclida.CLI.I18n.Activate (Raising'Access, "fr");
      Assert (Seam.Translator_Disabled, "Activate shall not reset the guard");
      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("Again", "error"))) = "Again", "the guard shall keep the default");
      Assert (Spy_Calls = 1, "a re-installed translator shall not be called after a failure in the run");
   end Test_Activate_Does_Not_Reset_Guard;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  An exception with no message reaches the observer as an empty text, and
   --  the call still returns its default (Contain never raises).
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Empty_Exception_Message (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      --@covers llr_16_i18n.10
      pragma Unreferenced (T);
   begin
      Arm (Raising_Empty'Access);
      Seam.Set_Observer (Observe'Access);

      Assert
        (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello",
         "an empty exception message shall still return the default");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert (Length (Observed_Message) = 0, "an empty exception message shall reach the observer as empty text");
   end Test_Contain_Empty_Exception_Message;

   --  A message of 199 'a', one two-octet character (E9, U+00E9 written as its UTF-8 octets C3 A9) and 'z':
   --  202 octets.  The observer keeps the longest complete UTF-8 prefix within 200 octets, so it gets
   --  the 199 'a' only: the character that would be cut in two is dropped whole (A-U5c-5).
   function Raising_Utf8_Boundary (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
      Message : constant String := String'(1 .. 199 => 'a') & Character'Val (16#C3#) & Character'Val (16#A9#) & 'z';
   begin
      Spy_Calls := Spy_Calls + 1;
      raise Spy_Failure with Message;
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Utf8_Boundary;

   --  The observer receives the bounded message, cut on a character boundary, with no marker.
   --  @relation(FUNC-I18N-003)
   procedure Test_Observer_Cut_At_Character_Boundary (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      pragma Unreferenced (T);
   begin
      Arm (Raising_Utf8_Boundary'Access);
      Seam.Set_Observer (Observe'Access);

      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello", "the call shall return its default");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert
        (To_Latin_1 (Observed_Message) = String'(1 .. 199 => 'a'),
         "the observer shall receive the 199 'a' only: the two-octet character is not split");
   end Test_Observer_Cut_At_Character_Boundary;

   --  The bound: Bounded_Message keeps at most 200 characters, its prefix, and
   --  the observer gets at most that many even when the translator raises a
   --  very long message.
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Bounds_Long_Message (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.10
      pragma Unreferenced (T);
      Long  : constant String := [1 .. 300 => 'y'];
      Exact : constant String := [1 .. 200 => 'z'];
   begin
      Assert (Seam.Bounded_Message (Long)'Length = 200, "a 300-character message shall be bounded to 200");
      Assert (Seam.Bounded_Message (Long) = Long (1 .. 200), "the bound shall keep the prefix");
      Assert (Seam.Bounded_Message (Exact) = Exact, "a message of exactly the bound shall be kept whole");
      Assert (Seam.Bounded_Message ("") = "", "an empty message shall stay empty");

      Arm (Raising_Long'Access);
      Seam.Set_Observer (Observe'Access);
      Assert
        (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello",
         "the default shall be returned for a long message");
      Assert (Length (Observed_Message) <= 200, "the observed message shall be bounded to 200 characters");
   end Test_Contain_Bounds_Long_Message;

   --  The bound applies to the redacted text: a registered value that the
   --  redaction expands past the bound is replaced before the observer gets
   --  its first 200 characters (the marker starts the text).
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Bounds_Redacted_Expansion (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.10 llr_16_i18n.11
      pragma Unreferenced (T);
      --  Every one of the 100 words is replaced, then the text is cut at 200:
      --  18 whole "<redacted> " units and the first two characters of the 19th.
      Unit     : constant String := "<redacted> ";
      Expected : constant String := [for I in 1 .. 200 => Unit ((I - 1) mod Unit'Length + 1)];
   begin
      Arm (Raising_Words'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("a"));
      Seam.Set_Observer (Observe'Access);

      Assert
        (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello",
         "the default shall be returned when the redacted text is bounded");
      Assert (Observed_Calls = 1, "the observer shall be told once");
      Assert (Length (Observed_Message) = 200, "the redacted text shall be bounded to 200 characters");
      Assert
        (To_Latin_1 (Observed_Message) = Expected,
         "the observer shall receive the text with every occurrence redacted, then cut; got ["
         & To_Latin_1 (Observed_Message)
         & "]");
   end Test_Contain_Bounds_Redacted_Expansion;

   --  An observer that raises is ignored: the call returns its default, the
   --  guard is set before the observer runs and stays set, and no later call
   --  reaches the translator.
   --  @relation(FUNC-I18N-003)
   procedure Test_Observer_That_Raises_Is_Ignored (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      --@covers llr_16_i18n.9
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Raising'Access);
      Seam.Set_Observer (Observe_And_Raise'Access);

      Result := To_String_Type (Sites.Tr ("Hello", "error"));
      Assert (To_Latin_1 (Result) = "Hello", "the default shall be returned when the observer raises");
      Assert (Observed_Calls = 1, "the observer shall be called once");
      Assert (Observed_Disabled, "the guard shall be set before the observer runs");
      Assert (Seam.Translator_Disabled, "the guard shall stay set when the observer raises");

      Result := To_String_Type (Sites.Tr ("Again", "error"));
      Assert (To_Latin_1 (Result) = "Again", "a later call shall return its default");
      Assert (Spy_Calls = 1, "after the failure the translator shall not be called again");
   end Test_Observer_That_Raises_Is_Ignored;

   --  With no observer installed the failure is contained silently: the default
   --  is returned, the guard is set, and no observer is called.
   --  @relation(FUNC-I18N-003)
   procedure Test_No_Observer_Installed_Contains_Silently (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.8
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Raising'Access);

      Result := To_String_Type (Sites.Tr ("Hello", "error"));
      Assert (To_Latin_1 (Result) = "Hello", "the default shall be returned with no observer");
      Assert (Seam.Translator_Disabled, "the guard shall be set with no observer");
      Assert (Observed_Calls = 0, "no observer shall be called when none is installed");
      Assert (Spy_Calls = 1, "the translator shall be called once");
   end Test_No_Observer_Installed_Contains_Silently;

   --  What the translator under test was handed, parameters joined with '|'.
   Seen_Params : String_Type := Empty_String;

   --  Records its parameters and answers with the msgid.
   function Recording (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      Seen_Params := Empty_String;
      for I in 1 .. Aclida.CLI.I18n.Param_Count (Request) loop
         Seen_Params := Seen_Params & Aclida.CLI.I18n.Param (Request, I) & To_String_Type ("|");
      end loop;
      return Aclida.CLI.I18n.Msgid (Request);
   end Recording;

   --  Records its parameters, then raises.
   function Recording_And_Raising (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Ignored : constant Aclida.UTF_8.UTF_8_String := Recording (Request);
      pragma Unreferenced (Ignored);
   begin
      raise Spy_Failure with "secret-in-message";
      return "";  --  not reached; GNAT requires a return on every path
   end Recording_And_Raising;

   --  llr_16_i18n.11: a parameter that holds a registered sensitive value reaches
   --  the translator as the marker; the others, the msgid and the caller's default
   --  are untouched.
   --  @relation(FUNC-I18N-004)
   procedure Test_Sensitive_Value_Is_Redacted_Before_Translator (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("hunter2"));

      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "value '{0}' of {1}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("hunter2"), 2 => Sites.To_Param ("--password")],
              Default => "value 'hunter2' of --password"));
      Assert
        (To_Latin_1 (Seen_Params) = "<redacted>|--password|",
         "the translator sees the marker: " & To_Latin_1 (Seen_Params));
      Assert (To_Latin_1 (Result) = "value '{0}' of {1}", "the translated text stands, got " & To_Latin_1 (Result));

      --  A parameter that only contains the value is redacted whole.
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("the value hunter2 is wrong")],
              Default => "default"));
      Assert
        (To_Latin_1 (Seen_Params) = "<redacted>|",
         "a parameter that embeds the value is redacted: " & To_Latin_1 (Seen_Params));

      --  Every helper goes through the same consultation.
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Plural
             (Msgid        => "one {0}",
              Msgid_Plural => "many {0}",
              Ctxt         => "error",
              N            => 2,
              Params       => [1 => Sites.To_Param ("hunter2")],
              Default      => "default"));
      Assert (To_Latin_1 (Seen_Params) = "<redacted>|", "Tr_Plural redacts: " & To_Latin_1 (Seen_Params));
      declare
         Text : constant Aclida.CLI.I18n.Translated_Text :=
           Sites.Tr_Text
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("hunter2")],
              Default => "default hunter2");
      begin
         Assert (To_Latin_1 (Seen_Params) = "<redacted>|", "Tr_Text redacts: " & To_Latin_1 (Seen_Params));
         Assert
           (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Param (Text, 1))) = "hunter2",
            "the diagnostic text keeps the caller's own parameter (the framework masks it where it did)");
      end;

      --  A parameter without the value is passed as it is.
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("--password")],
              Default => "default"));
      Assert
        (To_Latin_1 (Seen_Params) = "--password|", "an unrelated parameter is untouched: " & To_Latin_1 (Seen_Params));
   end Test_Sensitive_Value_Is_Redacted_Before_Translator;

   --  The report of a failure of a consultation that carried a sensitive value
   --  masks the exception message, and the translator was never given the value.
   procedure Test_Sensitive_Value_Failure_Report_Is_Masked (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Recording_And_Raising'Access);
      Seam.Set_Observer (Observe'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("hunter2"));

      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid => "text {0}", Ctxt => "error", Params => [1 => Sites.To_Param ("hunter2")], Default => "default"));
      Assert (To_Latin_1 (Result) = "default", "the default stands for the failing call");
      Assert (Observed_Calls = 1, "the failure is observed once");
      Assert
        (To_Latin_1 (Observed_Message) = "<redacted>",
         "the report masks the exception message: " & To_Latin_1 (Observed_Message));
      Assert (To_Latin_1 (Seen_Params) = "<redacted>|", "the translator saw the marker only");

      --  A consultation without a sensitive value reports the message as it is.
      Seam.Clear_Translator_Disabled;
      Seam.Clear_Sensitive_Values;
      Observed_Calls := 0;
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid => "text {0}", Ctxt => "error", Params => [1 => Sites.To_Param ("plain")], Default => "default"));
      Assert (Observed_Calls = 1, "the second failure is observed");
      Assert
        (To_Latin_1 (Observed_Message) = "secret-in-message",
         "an unredacted consultation keeps the message: " & To_Latin_1 (Observed_Message));
   end Test_Sensitive_Value_Failure_Report_Is_Masked;

   --  Raises with a message that is not UTF-8: a lone 16#FF# octet before the value "hunter2".
   function Raising_Ill_Formed (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      raise Spy_Failure with "pre" & Character'Val (16#FF#) & "hunter2";
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Ill_Formed;

   --  The masking is applied to the octets of the exception message as they are, THEN the ill-formed
   --  subpart becomes U+FFFD: the value is masked, and a registered value that equals U+FFFD does not
   --  mask the substitute of an octet it never matched.
   procedure Test_Failure_Report_Masks_Original_Octets (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
   begin
      Arm (Raising_Ill_Formed'Access);
      Seam.Set_Observer (Observe'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("hunter2"));
      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("text", "error"))) = "text", "the call returns its default");
      Assert (Observed_Calls = 1, "the failure is observed once");
      Assert
        (To_UTF_8 (Observed_Message) = "pre" & Replacement & "<redacted>",
         "the value is masked on the original octets, the lone octet becomes U+FFFD: " & To_UTF_8 (Observed_Message));

      Seam.Clear_Translator_Disabled;
      Seam.Clear_Sensitive_Values;
      Seam.Add_Sensitive_Value (To_String_Type (Replacement));
      Observed_Calls := 0;
      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("text", "error"))) = "text", "the call returns its default");
      Assert (Observed_Calls = 1, "the second failure is observed");
      Assert
        (To_UTF_8 (Observed_Message) = "pre" & Replacement & "hunter2",
         "the substitute is not masked by a value it was never equal to: " & To_UTF_8 (Observed_Message));
   end Test_Failure_Report_Masks_Original_Octets;

   function Raising_Single_Character_Last
     (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Request);
   begin
      raise Spy_Failure with "pin 7";
      return "";  --  not reached; GNAT requires a return on every path
   end Raising_Single_Character_Last;

   --  A one-character sensitive value that is the last character of the exception message: its
   --  occurrence starts at the last place of the text, and the message is still masked.
   procedure Test_Failure_Report_Masks_Last_Character (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
   begin
      Arm (Raising_Single_Character_Last'Access);
      Seam.Set_Observer (Observe'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("7"));
      Assert (To_Latin_1 (To_String_Type (Sites.Tr ("text", "error"))) = "text", "the call returns its default");
      Assert (Observed_Calls = 1, "the failure is observed once");
      Assert
        (To_UTF_8 (Observed_Message) = "pin <redacted>",
         "the last character is masked: " & To_UTF_8 (Observed_Message));
   end Test_Failure_Report_Masks_Last_Character;

   --  An empty value registers nothing (it would redact every parameter), and
   --  clearing the registry restores the pass-through.
   procedure Test_Sensitive_Registry_Ignores_Empty_And_Clears (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (Empty_String);
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("anything")],
              Default => "default"));
      Assert (To_Latin_1 (Result) = "text {0}", "the translator answered");
      Assert
        (To_Latin_1 (Seen_Params) = "anything|",
         "an empty sensitive value redacts nothing: " & To_Latin_1 (Seen_Params));

      Seam.Add_Sensitive_Value (To_String_Type ("anything"));
      Seam.Clear_Sensitive_Values;
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param ("anything")],
              Default => "default"));
      Assert
        (To_Latin_1 (Seen_Params) = "anything|", "a cleared registry redacts nothing: " & To_Latin_1 (Seen_Params));
   end Test_Sensitive_Registry_Ignores_Empty_And_Clears;

   --  A short secret masks a parameter only where it is the value: a parameter that is
   --  the value, or holds it as a whole delimited occurrence, is replaced; one that
   --  merely contains the letter inside a word is not.
   procedure Test_Short_Secret_Masks_Only_Where_It_Is_The_Value (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;

      procedure Check (Param : String; Masked : Boolean) is
      begin
         Result :=
           String_Types.To_String_Type
             (Sites.Tr_Template
                (Msgid   => "text {0}",
                 Ctxt    => "error",
                 Params  => [1 => Sites.To_Param (Aclida_Parse_Support.To_UTF (Param))],
                 Default => "default"));
         Assert (To_Latin_1 (Result) = "text {0}", "the translator answered");
         Assert
           ((To_Latin_1 (Seen_Params) = "<redacted>|") = Masked,
            "parameter '" & Param & "' expected masked =" & Boolean'Image (Masked) & ": " & To_Latin_1 (Seen_Params));
      end Check;
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("a"));
      Check ("a", True);
      Check ("A", True);
      Check ("'a'", True);
      Check ("--name=a", True);
      Check ("x a y", True);
      Check ("b,a,c", True);
      Check ("alpha", False);
      Check ("--max-age", False);
      Check ("banana", False);
      Check ("1 .. 16", False);
      Check ("--bogus", False);
   end Test_Short_Secret_Masks_Only_Where_It_Is_The_Value;

   --  A quoted, case-folded or joined occurrence is recognised; a value inside a
   --  longer word is another word.
   procedure Test_Quoted_Folded_And_Joined_Values_Are_Masked (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;

      procedure Check (Param : String; Masked : Boolean) is
      begin
         Result :=
           String_Types.To_String_Type
             (Sites.Tr_Template
                (Msgid   => "text {0}",
                 Ctxt    => "error",
                 Params  => [1 => Sites.To_Param (Aclida_Parse_Support.To_UTF (Param))],
                 Default => "default"));
         Assert (To_Latin_1 (Result) = "text {0}", "the translator answered");
         Assert
           ((To_Latin_1 (Seen_Params) = "<redacted>|") = Masked,
            "parameter '" & Param & "' expected masked =" & Boolean'Image (Masked) & ": " & To_Latin_1 (Seen_Params));
      end Check;
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("Hunter2"));
      Check ("Hunter2", True);
      Check ("hunter2", True);
      Check ("HUNTER2", True);
      Check ("value 'hunter2' is not valid", True);
      Check ("--pin=HuNtEr2", True);
      Check ("first,hunter2,last", True);
      Check ("--pin hunter2", True);
      Check ("hunter2x", False);
      Check ("xhunter2", False);
      Check ("hunter", False);
   end Test_Quoted_Folded_And_Joined_Values_Are_Masked;

   --  A non-ASCII sensitive value is masked in an opaque text, and a non-ASCII text without it comes
   --  back octet for octet (UTF-8 round trip of Redact_Text through Opaque).
   procedure Test_Opaque_Text_Keeps_Non_ASCII_Octets (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      --  "café ✓": C3 A9 20 E2 9C 93.
      Cafe_Check : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & ' '
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
   begin
      Reset;
      Assert (Sites.Opaque (Cafe_Check) = Cafe_Check, "no value registered: the octets are unchanged");
      Seam.Add_Sensitive_Value (To_String_Type (Cafe_Check));
      Assert (Sites.Opaque (Cafe_Check) = "<redacted>", "the whole value is masked");
      Assert (Sites.Opaque ("a " & Cafe_Check & " b") = "a <redacted> b", "the value inside a text is masked");
      Assert
        (Sites.Opaque ("caf" & Character'Val (16#C3#) & Character'Val (16#A9#) & " ok")
         = "caf" & Character'Val (16#C3#) & Character'Val (16#A9#) & " ok",
         "a text that only starts like the value is unchanged");
   end Test_Opaque_Text_Keeps_Non_ASCII_Octets;

   --  An opaque text loses every occurrence of a value, inside words and whatever the
   --  case, and a text cut at its bound loses the beginning of a value at the cut.
   procedure Test_Opaque_Text_Loses_Every_Occurrence (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Marker : constant String := "<redacted>";
      Secret : constant String_Type := To_String_Type ("s3cr3t");
      Kept   : constant := Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH - Aclida.CLI.Context.TRUNCATION_MARKER'Length;
   begin
      Reset;
      Seam.Add_Sensitive_Value (Secret);
      Assert (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("a,s3cr3t,b"))) = "a," & Marker & ",b", "joined");
      Assert
        (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("xS3CR3Ty"))) = "x" & Marker & "y",
         "inside a word, folded");
      Assert
        (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("s3cr3t and s3CR3T"))) = Marker & " and " & Marker,
         "every occurrence");
      Assert (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("nothing here"))) = "nothing here", "untouched");

      --  The bound of a failure text cuts the secret after "s3c": the remnant goes too.
      declare
         Octets   : constant Aclida.UTF_8.UTF_8_String :=
           String'(1 .. Kept - 3 => 'z') & "s3cr3t" & String'(1 .. 40 => 'y');
         Cut_Text : constant String_Type := To_String_Type (Aclida.CLI.Context.Bounded_Failure_Text (Octets));
         Opaque   : constant String_Type :=
           String_Types.To_String_Type (Sites.Opaque (Aclida_Parse_Support.To_UTF (String_Types.To_UTF_8 (Cut_Text))));
         Latin    : constant String := To_Latin_1 (Opaque);
      begin
         Assert (Length (Cut_Text) = Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH, "the text was cut at its bound");
         Assert
           (Latin (Latin'Last - Aclida.CLI.Context.TRUNCATION_MARKER'Length - Marker'Length + 1 .. Latin'Last)
            = Marker & Aclida.CLI.Context.TRUNCATION_MARKER,
            "the cut remnant of the value is masked");
      end;
      Seam.Clear_Sensitive_Values;
      Assert (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("a s3cr3t"))) = "a s3cr3t", "no value, no change");
   end Test_Opaque_Text_Loses_Every_Occurrence;

   --  The exception message of a failing translator is masked when it holds a value,
   --  even when no parameter did.
   procedure Test_Failure_Report_Masks_A_Value_In_The_Message (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      Arm (Raising'Access);
      Seam.Set_Observer (Observe'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("boom"));
      Result := To_String_Type (Sites.Tr ("Hello", "error"));
      Assert (To_Latin_1 (Result) = "Hello", "the default stands");
      Assert
        (To_Latin_1 (Observed_Message) = "<redacted>",
         "the value in the exception message is masked: " & To_Latin_1 (Observed_Message));
   end Test_Failure_Report_Masks_A_Value_In_The_Message;

   --  Values that contain or overlap one another leave no remnant of either, whatever the
   --  order of their registration, and a value that lies in the truncation marker neither
   --  hides the cut remnant of another value nor mangles the marker.
   procedure Test_Opaque_Text_Handles_Overlapping_And_Marker_Values (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Marker : constant String := "<redacted>";
      Kept   : constant := Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH - Aclida.CLI.Context.TRUNCATION_MARKER'Length;
   begin
      Reset;
      Seam.Add_Sensitive_Value (To_String_Type ("ab"));
      Seam.Add_Sensitive_Value (To_String_Type ("abcdef"));
      Assert
        (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("id=abcdef;"))) = "id=" & Marker & ";",
         "a value inside another leaves no remnant: "
         & To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("id=abcdef;"))));

      Reset;
      Seam.Add_Sensitive_Value (To_String_Type ("abc"));
      Seam.Add_Sensitive_Value (To_String_Type ("cde"));
      Assert
        (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque ("abcde"))) = Marker,
         "overlapping values leave no remnant");

      Reset;
      Seam.Add_Sensitive_Value (To_String_Type ("e"));
      Seam.Add_Sensitive_Value (To_String_Type ("xyzzy"));
      declare
         Octets   : constant Aclida.UTF_8.UTF_8_String :=
           String'(1 .. Kept - 3 => 'q') & "xyzzy" & String'(1 .. 40 => 'q');
         Cut_Text : constant String_Type := To_String_Type (Aclida.CLI.Context.Bounded_Failure_Text (Octets));
         Latin    : constant String :=
           To_Latin_1
             (String_Types.To_String_Type
                (Sites.Opaque (Aclida_Parse_Support.To_UTF (String_Types.To_UTF_8 (Cut_Text)))));
      begin
         Assert
           (Latin (Latin'Last - Aclida.CLI.Context.TRUNCATION_MARKER'Length - Marker'Length + 1 .. Latin'Last)
            = Marker & Aclida.CLI.Context.TRUNCATION_MARKER,
            "the remnant is masked and the truncation marker is intact: " & Latin (Latin'Last - 40 .. Latin'Last));
      end;
   end Test_Opaque_Text_Handles_Overlapping_And_Marker_Values;

   --  Boundaries: the empty text, the empty parameter, a value as long as the text or longer, a value
   --  at either end, a text that is only the truncation marker, and a bound at the top of the
   --  index range of a constrained String (no sum of a position and a length may pass Positive'Last).
   procedure Test_Redaction_Boundaries (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Marker : constant String := "<redacted>";
      Cut    : constant String := Aclida.CLI.Context.TRUNCATION_MARKER;
      Result : String_Type;

      procedure Check_Param (Param : String; Masked : Boolean) is
      begin
         Result :=
           String_Types.To_String_Type
             (Sites.Tr_Template
                (Msgid   => "text {0}",
                 Ctxt    => "error",
                 Params  => [1 => Sites.To_Param (Aclida_Parse_Support.To_UTF (Param))],
                 Default => "default"));
         Assert
           ((To_Latin_1 (Seen_Params) = Marker & "|") = Masked,
            "parameter '" & Param & "' expected masked =" & Boolean'Image (Masked) & ": " & To_Latin_1 (Seen_Params));
      end Check_Param;

      function Opaque (Text : String) return String
      is (To_Latin_1 (String_Types.To_String_Type (Sites.Opaque (Aclida_Parse_Support.To_UTF (Text)))));
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (Empty_String);
      Check_Param ("", False);
      Seam.Add_Sensitive_Value (To_String_Type ("abc"));
      Check_Param ("", False);
      Check_Param ("a", False);
      Check_Param ("ab", False);
      Check_Param ("abc", True);
      Check_Param ("abc def", True);
      Check_Param ("def abc", True);
      Check_Param ("abcd", False);
      Check_Param ("zabc", False);
      Check_Param ("abcabc", False);
      Check_Param ("abc abc", True);

      --  A request without parameters is left alone.
      Result := To_String_Type (Sites.Tr ("Hello", "error"));
      Assert (To_Latin_1 (Result) = "Hello", "no parameter, nothing to mask");

      Reset;
      Assert (Opaque ("") = "", "the empty text, no value");
      Seam.Add_Sensitive_Value (To_String_Type ("abc"));
      Assert (Opaque ("") = "", "the empty text");
      Assert (Opaque ("a") = "a", "a text shorter than the value");
      Assert (Opaque ("ab") = "ab", "a text shorter than the value, a prefix of it");
      Assert (Opaque ("abc") = Marker, "the text is the value");
      Assert (Opaque ("abcabc") = Marker, "adjacent occurrences share one marker");
      Assert (Opaque ("abc-abc") = Marker & "-" & Marker, "separate occurrences");
      Assert (Opaque ("xabc") = "x" & Marker, "at the end");
      Assert (Opaque ("abcx") = Marker & "x", "at the start");
      Assert (Opaque (Cut) = Cut, "a text that is only the truncation marker is not a cut text");
      Assert (Opaque ("ab" & Cut) = Marker & Cut, "a cut text that ends with the start of the value");
      Assert (Opaque ("a" & Cut) = Marker & Cut, "a cut text that ends with a shorter start of the value");
      Assert (Opaque ("zz" & Cut) = "zz" & Cut, "a cut text that does not end with the start of a value");
      Assert (Opaque ("x" & Cut) = "x" & Cut, "one kept character that is not a start");

      --  The bound of the report at the top of the index range of a constrained String.
      declare
         Last_Index : constant Positive := Positive'Last;
         Top_250    : constant String (Last_Index - 249 .. Last_Index) := [others => 'x'];
         Top_201    : constant String (Last_Index - 200 .. Last_Index) := [others => 'y'];
         Top_200    : constant String (Last_Index - 199 .. Last_Index) := [others => 'z'];
         Top_Empty  : constant String (Last_Index .. Last_Index - 1) := "";
      begin
         Assert (Seam.Bounded_Message (Top_250)'Length = 200, "250 characters at the top are cut to 200");
         Assert (Seam.Bounded_Message (Top_250) = String'[1 .. 200 => 'x'], "the kept part is the beginning");
         Assert (Seam.Bounded_Message (Top_201)'Length = 200, "201 characters at the top are cut to 200");
         Assert (Seam.Bounded_Message (Top_200)'Length = 200, "200 characters at the top are kept");
         Assert (Seam.Bounded_Message (Top_Empty)'Length = 0, "the empty message at the top stays empty");
      end;
   end Test_Redaction_Boundaries;

   subtype WWS is Wide_Wide_String;

   --  Param goes through the translator: Masked says whether the translator received the
   --  marker in its place (Seen_Params holds what it received). Label names the case.
   procedure Check_Param_Masked (Label : String; Param : String_Type; Masked : Boolean) is
      Result : String_Type;
   begin
      Result :=
        String_Types.To_String_Type
          (Sites.Tr_Template
             (Msgid   => "text {0}",
              Ctxt    => "error",
              Params  => [1 => Sites.To_Param (Aclida_Parse_Support.To_UTF (String_Types.To_UTF_8 (Param)))],
              Default => "default"));
      Assert (To_Latin_1 (Result) = "text {0}", Label & ": the translator answered");
      Assert
        ((To_Latin_1 (Seen_Params) = "<redacted>|") = Masked,
         Label & ": expected masked =" & Boolean'Image (Masked) & ": " & To_Latin_1 (Seen_Params));
   end Check_Param_Masked;

   --  The word boundary decides a whole-word match (the decision of the value scan): the
   --  neighbours of an occurrence on both sides must be delimiters. A letter on either side
   --  makes it another word; the end of the text is a delimiter on that side.
   procedure Test_Word_Boundary_Decides_Masking (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("abc"));
      Check_Param_Masked ("delimiters on both sides", To_String_Type (" abc "), True);
      Check_Param_Masked ("a delimiter before, the end after", To_String_Type (" abc"), True);
      Check_Param_Masked ("the start of the text, a delimiter after", To_String_Type ("abc d"), True);
      Check_Param_Masked ("the value alone", To_String_Type ("abc"), True);
      Check_Param_Masked ("a letter after", To_String_Type (" abcd"), False);
      Check_Param_Masked ("a letter before", To_String_Type ("xabc"), False);
      Check_Param_Masked ("letters on both sides", To_String_Type ("xabcx"), False);

      --  The last character of the value decides on its own: a value that ends with a delimiter is
      --  masked where the same text, with a letter after the value, is not.
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("-x-"));
      Check_Param_Masked ("a value ending with a delimiter", To_String_Type ("-x-d"), True);
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (To_String_Type ("-x"));
      Check_Param_Masked ("a value ending with a letter", To_String_Type ("-xd"), False);
   end Test_Word_Boundary_Decides_Masking;

   --  A value longer than the kept part of a cut text has no occurrence in it: the remnant
   --  of the value at the cut is masked, and the truncation marker stays intact.
   procedure Test_Secret_Longer_Than_Kept_Text (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Marker   : constant String := "<redacted>";
      Kept     : constant := Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH - Aclida.CLI.Context.TRUNCATION_MARKER'Length;
      Cut_Text : constant String_Type :=
        To_String_Type (Aclida.CLI.Context.Bounded_Failure_Text (String'(1 .. Kept + 100 => 'q')));
   begin
      Reset;
      Seam.Add_Sensitive_Value (To_String_Type (String'(1 .. Kept + 1 => 'q')));
      Assert (Length (Cut_Text) = Aclida.CLI.Context.MAX_FAILURE_TEXT_LENGTH, "the text was cut at its bound");
      Assert
        (To_Latin_1
           (String_Types.To_String_Type (Sites.Opaque (Aclida_Parse_Support.To_UTF (String_Types.To_UTF_8 (Cut_Text)))))
         = Marker & Aclida.CLI.Context.TRUNCATION_MARKER,
         "the kept part is masked, the marker is intact: "
         & To_Latin_1
             (String_Types.To_String_Type
                (Sites.Opaque (Aclida_Parse_Support.To_UTF (String_Types.To_UTF_8 (Cut_Text))))));
   end Test_Secret_Longer_Than_Kept_Text;

   --  The lower case of the scan keeps the length of the text, so a position in the lower-cased
   --  text is a position in the text. Simple mapping only: U+0130 lower-cases to 'i' where the
   --  length counts code points, and "Straße" does not fold to "strasse", so "STRASSE" is another word.
   procedure Test_Length_Preserving_Lower_Case_Matches_Values (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Sharp_S  : constant WWS := [1 => Wide_Wide_Character'Val (16#DF#)];
      Dotted_I : constant WWS := [1 => Wide_Wide_Character'Val (16#130#)];
   begin
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (From_Wide_Wide_String ("Stra" & Sharp_S & "e"));
      Check_Param_Masked ("the value itself", From_Wide_Wide_String ("Stra" & Sharp_S & "e"), True);
      Check_Param_Masked ("the value in capitals", From_Wide_Wide_String ("STRA" & Sharp_S & "E"), True);
      Check_Param_Masked ("the value in lower case", From_Wide_Wide_String ("stra" & Sharp_S & "e"), True);
      Check_Param_Masked ("a full fold is not a simple fold", From_Wide_Wide_String ("STRASSE"), False);

      --  Where the length counts code points, U+0130 lower-cases to 'i'. The standard back end counts
      --  bytes: the mapping would shrink the UTF-8 form of U+0130, so Simple_To_Lower keeps it there (the
      --  anystrings decision), and a value with U+0130 matches its own occurrences only.
      Arm (Recording'Access);
      Seam.Add_Sensitive_Value (From_Wide_Wide_String (Dotted_I & "stanbul"));
      if Length (From_Wide_Wide_String (Dotted_I)) = 1 then
         Check_Param_Masked ("U+0130 lower-cases to i", From_Wide_Wide_String ("istanbul"), True);
         Check_Param_Masked ("U+0130 in capitals", From_Wide_Wide_String (Dotted_I & "STANBUL"), True);
         Check_Param_Masked ("U+0130 inside a word", From_Wide_Wide_String ("x" & Dotted_I & "stanbul"), False);
      else
         Check_Param_Masked ("U+0130 kept, the value itself", From_Wide_Wide_String (Dotted_I & "stanbul"), True);
         Check_Param_Masked ("U+0130 kept, not lower-cased to i", From_Wide_Wide_String ("istanbul"), False);
      end if;
   end Test_Length_Preserving_Lower_Case_Matches_Values;

   --  A translator that returns the empty string: an empty translation is not a translation (llr_16_i18n.3).
   function Empty_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      Spy_Calls := Spy_Calls + 1;
      return "";
   end Empty_Translation;

   --  A run with the empty-returning translator installed, nothing failed.
   procedure Arm_Empty is
   begin
      Reset;
      Aclida.CLI.I18n.Activate (Empty_Translation'Access, "fr");
   end Arm_Empty;

   --  @relation(FUNC-I18N-003)
   procedure Test_Empty_Translation_Tr_Uses_Msgid (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
   begin
      Arm_Empty;
      Assert
        (To_Latin_1 (To_String_Type (Sites.Tr ("Hello", "error"))) = "Hello",
         "Tr shall render the msgid when the translation is empty");
      Assert (Spy_Calls = 1, "Tr: the translator shall be called once");
   end Test_Empty_Translation_Tr_Uses_Msgid;

   --  @relation(FUNC-I18N-003)
   procedure Test_Empty_Translation_Tr_Template_Uses_Default (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      One_Param : constant Sites.Param_Array := [1 => Sites.To_Param ("x")];
   begin
      Arm_Empty;
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Template
                 (Msgid => "Unit {0} is bad", Ctxt => "error", Params => One_Param, Default => "Unit x is bad")))
         = "Unit x is bad",
         "Tr_Template shall render the expanded Default when the translation is empty");
      Assert (Spy_Calls = 1, "Tr_Template: the translator shall be called once");
   end Test_Empty_Translation_Tr_Template_Uses_Default;

   --  @relation(FUNC-I18N-003)
   procedure Test_Empty_Translation_Tr_Text_Carries_Default (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      One_Param : constant Sites.Param_Array := [1 => Sites.To_Param ("x")];
      Text      : Aclida.CLI.I18n.Translated_Text;
   begin
      Arm_Empty;
      Text :=
        Sites.Tr_Text (Msgid => "Unit {0} is bad", Ctxt => "error", Params => One_Param, Default => "Unit x is bad");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Text (Text))) = "Unit x is bad",
         "Tr_Text shall carry the Default when the translation is empty");
      Assert
        (To_Latin_1 (To_String_Type (Aclida.CLI.I18n.Msgid (Text))) = "Unit {0} is bad",
         "Tr_Text shall keep the msgid");
      Assert (Spy_Calls = 1, "Tr_Text: the translator shall be called once");
   end Test_Empty_Translation_Tr_Text_Carries_Default;

   --  @relation(FUNC-I18N-003)
   procedure Test_Empty_Translation_Tr_Plural_Uses_Default (T : in out I18n_Failure_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Two : constant Sites.Param_Array := [1 => Sites.To_Param ("2")];
   begin
      Arm_Empty;
      Assert
        (To_Latin_1
           (String_Types.To_String_Type
              (Sites.Tr_Plural
                 (Msgid        => "{0} file",
                  Msgid_Plural => "{0} files",
                  Ctxt         => "ctx",
                  N            => 2,
                  Params       => Two,
                  Default      => "2 files")))
         = "2 files",
         "Tr_Plural shall render the plural Default when the translation is empty");
      Assert (Spy_Calls = 1, "Tr_Plural: the translator shall be called once");
   end Test_Empty_Translation_Tr_Plural_Uses_Default;

   package Caller is new AUnit.Test_Caller (I18n_Failure_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Fallback_Defaults_Per_Helper", Test_Fallback_Defaults_Per_Helper'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Fallback_Failure_Disables_Later_Calls", Test_Fallback_Failure_Disables_Later_Calls'Access));
      S.Add_Test
        (Caller.Create ("Test_Fallback_Observer_Message_Is_Bounded", Test_Fallback_Observer_Message_Is_Bounded'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Propagate_Reraises_Translator_Failure", Test_Propagate_Reraises_Translator_Failure'Access));
      S.Add_Test (Caller.Create ("Test_Activate_Does_Not_Reset_Guard", Test_Activate_Does_Not_Reset_Guard'Access));
      S.Add_Test (Caller.Create ("Test_Contain_Empty_Exception_Message", Test_Contain_Empty_Exception_Message'Access));
      S.Add_Test
        (Caller.Create ("Test_Observer_Cut_At_Character_Boundary", Test_Observer_Cut_At_Character_Boundary'Access));
      S.Add_Test (Caller.Create ("Test_Contain_Bounds_Long_Message", Test_Contain_Bounds_Long_Message'Access));
      S.Add_Test
        (Caller.Create ("Test_Contain_Bounds_Redacted_Expansion", Test_Contain_Bounds_Redacted_Expansion'Access));
      S.Add_Test (Caller.Create ("Test_Observer_That_Raises_Is_Ignored", Test_Observer_That_Raises_Is_Ignored'Access));
      S.Add_Test
        (Caller.Create
           ("Test_No_Observer_Installed_Contains_Silently", Test_No_Observer_Installed_Contains_Silently'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Sensitive_Value_Is_Redacted_Before_Translator",
            Test_Sensitive_Value_Is_Redacted_Before_Translator'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Sensitive_Value_Failure_Report_Is_Masked", Test_Sensitive_Value_Failure_Report_Is_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Failure_Report_Masks_Original_Octets", Test_Failure_Report_Masks_Original_Octets'Access));
      S.Add_Test
        (Caller.Create ("Test_Failure_Report_Masks_Last_Character", Test_Failure_Report_Masks_Last_Character'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Sensitive_Registry_Ignores_Empty_And_Clears",
            Test_Sensitive_Registry_Ignores_Empty_And_Clears'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Short_Secret_Masks_Only_Where_It_Is_The_Value",
            Test_Short_Secret_Masks_Only_Where_It_Is_The_Value'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Quoted_Folded_And_Joined_Values_Are_Masked", Test_Quoted_Folded_And_Joined_Values_Are_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Opaque_Text_Loses_Every_Occurrence", Test_Opaque_Text_Loses_Every_Occurrence'Access));
      S.Add_Test
        (Caller.Create ("Test_Opaque_Text_Keeps_Non_ASCII_Octets", Test_Opaque_Text_Keeps_Non_ASCII_Octets'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Opaque_Text_Handles_Overlapping_And_Marker_Values",
            Test_Opaque_Text_Handles_Overlapping_And_Marker_Values'Access));
      S.Add_Test (Caller.Create ("Test_Redaction_Boundaries", Test_Redaction_Boundaries'Access));
      S.Add_Test (Caller.Create ("Test_Word_Boundary_Decides_Masking", Test_Word_Boundary_Decides_Masking'Access));
      S.Add_Test (Caller.Create ("Test_Secret_Longer_Than_Kept_Text", Test_Secret_Longer_Than_Kept_Text'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Length_Preserving_Lower_Case_Matches_Values",
            Test_Length_Preserving_Lower_Case_Matches_Values'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Failure_Report_Masks_A_Value_In_The_Message",
            Test_Failure_Report_Masks_A_Value_In_The_Message'Access));
      S.Add_Test (Caller.Create ("Test_Empty_Translation_Tr_Uses_Msgid", Test_Empty_Translation_Tr_Uses_Msgid'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Empty_Translation_Tr_Template_Uses_Default", Test_Empty_Translation_Tr_Template_Uses_Default'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Empty_Translation_Tr_Text_Carries_Default", Test_Empty_Translation_Tr_Text_Carries_Default'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Empty_Translation_Tr_Plural_Uses_Default", Test_Empty_Translation_Tr_Plural_Uses_Default'Access));
      return S;
   end Suite;

end Aclida_I18n_Failure_Tests;
