-------------------------------------------------------------------------------
--  Aclida_Docgen_Options_Tests - Unit Tests for Aclida_Docgen.Options
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The tests exercise Parse through its test-friendly seam: Arguments is
--  one token per element WITHOUT the program name (Options spec note).
--  SOURCE_DATE_EPOCH is passed as Parse's policy parameter — no
--  environment access happens in this unit (spec External Effects note).

with Ada.Containers;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Man_Renderer;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Options_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Options;
   use type Aclida_Docgen.Errors.Error_Kind;
   use type Ada.Containers.Count_Type;
   use type Aclida_Docgen.Options.Output_Format;

   ---------------------------------------------------------------------------
   --  Fixture helpers
   ---------------------------------------------------------------------------

   --  Builds an Argument_Array from up to 6 tokens ("" skips a slot).
   function Args
     (T1 : String := "";
      T2 : String := "";
      T3 : String := "";
      T4 : String := "";
      T5 : String := "";
      T6 : String := "";
      T7 : String := "";
      T8 : String := "") return Argument_Array
   is
      Tokens : constant array (1 .. 8) of Boolean :=
        [T1 /= "", T2 /= "", T3 /= "", T4 /= "", T5 /= "", T6 /= "", T7 /= "", T8 /= ""];
      Count  : Natural := 0;
   begin
      for K in Tokens'Range loop
         if Tokens (K) then
            Count := Count + 1;
         end if;
      end loop;
      declare
         Result : Argument_Array (1 .. Count) := [others => Null_Unbounded_String];
         Next   : Positive := 1;
      begin
         if T1 /= "" then
            Result (Next) := To_Unbounded_String (T1);
            Next := Next + 1;
         end if;
         if T2 /= "" then
            Result (Next) := To_Unbounded_String (T2);
            Next := Next + 1;
         end if;
         if T3 /= "" then
            Result (Next) := To_Unbounded_String (T3);
            Next := Next + 1;
         end if;
         if T4 /= "" then
            Result (Next) := To_Unbounded_String (T4);
            Next := Next + 1;
         end if;
         if T5 /= "" then
            Result (Next) := To_Unbounded_String (T5);
            Next := Next + 1;
         end if;
         if T6 /= "" then
            Result (Next) := To_Unbounded_String (T6);
            Next := Next + 1;
         end if;
         if T7 /= "" then
            Result (Next) := To_Unbounded_String (T7);
            Next := Next + 1;
         end if;
         if T8 /= "" then
            Result (Next) := To_Unbounded_String (T8);
         end if;
         return Result;
      end;
   end Args;

   --  Failure text of R for an Assert message; "" on a success.  A Result stores its error only in the failure
   --  variant (functional-result.ads), so the error is read only after Is_Success is tested: an Assert message
   --  is evaluated on success too, and an unconditional read of the inactive variant is undefined (CONSTRAINT_ERROR
   --  "invalid data" under -gnatVa, depending on stack contents).
   function Error_Text (R : Options_Results.Result) return String
   is (if Options_Results.Is_Success (R)
       then ""
       else Aclida_Docgen.Errors.Message_Image (Options_Results.Get_Error (R)));

   --  Parses Arguments and asserts the documented non-help success state:
   --  required output dir present, separator valid, date well-formed.
   function Must_Parse (Arguments : Argument_Array; Epoch : String := "") return Tool_Options is
      R : constant Options_Results.Result := Parse (Arguments, Epoch);
   begin
      Assert (Options_Results.Is_Success (R), "valid argv must parse; error was: " & Error_Text (R));
      declare
         V : constant Tool_Options := Options_Results.Get_Value (R);
      begin
         Assert (not V.Help_Requested, "no --help in this argv: the help branch must not trigger");
         Assert (Length (V.Output_Directory) > 0, "a successful parse always has an output dir");
         Assert
           (Is_Well_Formed_Date (To_String (V.Resolved_Date)),
            "Resolved_Date is a well-formed YYYY-MM-DD after every successful parse");
         Assert
           (Is_Well_Formed_Separator (To_String (V.Separator)),
            "Separator satisfies the charset rule after every successful parse");
         return V;
      end;
   end Must_Parse;

   --  Local substring helper (worded distinctly from anystrings-like
   --  Contains helpers in other suites).
   function Text_Contains_Full (Text : String; Pattern : String) return Boolean
   is (Text'Length >= Pattern'Length
       and then (for some I in Text'First .. Text'Last - Pattern'Length + 1 =>
                   Text (I .. I + Pattern'Length - 1) = Pattern));

   --  Parses Arguments and asserts a usage failure (Kind K_Usage).
   procedure Assert_Usage (Arguments : Argument_Array; Context : String; Epoch : String := "") is
      R : constant Options_Results.Result := Parse (Arguments, Epoch);
   begin
      Assert (not Options_Results.Is_Success (R), Context & ": expected a usage failure, got success");
      Assert
        (Options_Results.Get_Error (R).Kind = Aclida_Docgen.Errors.K_Usage,
         Context & ": options failures carry Kind K_Usage (exit-code mapping 1)");
   end Assert_Usage;

   ---------------------------------------------------------------------------
   --  Test case group: Defaults and basic surface
   ---------------------------------------------------------------------------

   type Defaults_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Defaults_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Defaults_Test_Case);

   --  @relation(FUNC-MAN-003)
   procedure Test_Missing_Output_Directory_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-011)
   procedure Test_Parse_Document_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Unknown_Flag_And_Positional_Are_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Help_Branch_Always_Wins (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Usage_Text_Lists_Surface (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Input_Path_And_Verbose (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Framework_Early_Exit_Is_Not_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Repeated_Single_Option_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   --  @relation(FUNC-MAN-023)
   procedure Test_Repeatable_Options_Take_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   procedure Test_Long_Argv_Parses (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Harness_Reads_Error_Only_On_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-003)
   procedure Test_Utf_8_Arguments_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   procedure Test_Usage_Text_Descriptions_Carry_Meaning_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Defaults_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Defaults and basic surface (section 4.7)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Defaults_Test_Case) is
   begin
      Register_Routine (T, Test_Missing_Output_Directory_Is_Usage'Access, "Missing --output-dir is a usage error");
      Register_Routine
        (T, Test_Parse_Document_Defaults'Access, "Defaults: section 1, separator '-', stdin input, nothing suppressed");
      Register_Routine
        (T, Test_Unknown_Flag_And_Positional_Are_Usage'Access, "Unknown flags and bare positionals are usage errors");
      Register_Routine
        (T, Test_Help_Branch_Always_Wins'Access, "--help parses to the exit-0 usage path (even with other bad flags)");
      Register_Routine (T, Test_Usage_Text_Lists_Surface'Access, "Usage_Text names the documented flags");
      Register_Routine (T, Test_Input_Path_And_Verbose'Access, "--input switches source; --verbose requests warnings");
      Register_Routine
        (T,
         Test_Framework_Early_Exit_Is_Not_Help'Access,
         "A framework early exit (--version) is exit 0 without a second usage text");
      Register_Routine
        (T, Test_Repeated_Single_Option_Is_Usage'Access, "A repeated single-valued option is a usage error (ADR-0029)");
      Register_Routine
        (T,
         Test_Repeatable_Options_Take_One_Value'Access,
         "--see-also / --no-section take one value per occurrence (not greedy)");
      Register_Routine (T, Test_Long_Argv_Parses'Access, "An argv longer than the default vector capacity parses");
      Register_Routine
        (T,
         Test_Harness_Reads_Error_Only_On_Failure'Access,
         "Harness guard: Must_Parse never reads the error variant of a successful result");
      Register_Routine
        (T,
         Test_Utf_8_Arguments_Round_Trip'Access,
         "UTF-8 argv bytes round-trip verbatim; invalid UTF-8 is a usage error");
      Register_Routine
        (T,
         Test_Usage_Text_Descriptions_Carry_Meaning_Only'Access,
         "Usage_Text descriptions repeat no constraint the framework renders (REQ-MAN-011 AC-1)");
   end Register_Tests;

   procedure Test_Missing_Output_Directory_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--verbose", "--section", "3"), "an argv without --output-dir");
      Assert_Usage (Args (""), "an EMPTY argv");
   end Test_Missing_Output_Directory_Is_Usage;

   procedure Test_Parse_Document_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "man/"));
   begin
      Assert (To_String (V.Output_Directory) = "man/", "output dir carried verbatim");
      Assert (Length (V.Input_Path) = 0, "empty input path = standard input (pipe recipe)");
      Assert
        (V.Format = Default_Format and then V.Format = Format_Man,
         "with no --format selector the default is man (opt-in Markdown, REQ-MKDN-006)");
      Assert (V.Section = 1, "section defaults to 1 (user commands)");
      Assert (To_String (V.Separator) = "-", "separator defaults to hyphen");
      Assert
        (Length (V.Title_Override) = 0 and then Length (V.Source_Override) = 0 and then Length (V.Manual_Override) = 0,
         "no .TH overrides by default");
      Assert (V.See_Also_Extras.Is_Empty, "no caller SEE ALSO extras by default");
      Assert (V.Suppress_Section = Nothing_Suppressed, "nothing suppressed by default");
      Assert (not V.Verbose and then not V.Help_Requested, "quiet, non-help run");
   end Test_Parse_Document_Defaults;

   procedure Test_Unknown_Flag_And_Positional_Are_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--future-flag"), "an unknown flag today must be REJECTED, not accepted");
      Assert_Usage (Args ("positional"), "bare positionals are usage errors");
      Assert_Usage (Args ("--output-dir"), "a flag missing its value fails");
   end Test_Unknown_Flag_And_Positional_Are_Usage;

   procedure Test_Help_Branch_Always_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R1 : constant Options_Results.Result := Parse (Args ("--help"));
      R2 : constant Options_Results.Result := Parse (Args ("--bogus", "--help"));
      R3 : constant Options_Results.Result := Parse (Args ("--help", "--bogus"));
   begin
      Assert
        (Options_Results.Is_Success (R1) and then Options_Results.Get_Value (R1).Help_Requested,
         "--help alone parses to the usage path");
      Assert
        (Options_Results.Is_Success (R2) and then Options_Results.Get_Value (R2).Help_Requested,
         "help wins even when an unknown flag PRECEDES it");
      Assert
        (Options_Results.Is_Success (R3) and then Options_Results.Get_Value (R3).Help_Requested,
         "help wins even when an unknown flag FOLLOWS it");
   end Test_Help_Branch_Always_Wins;

   procedure Test_Usage_Text_Lists_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      U : constant String := Usage_Text;
   begin
      Assert (U /= "", "the usage text is non-empty");
      Assert (Text_Contains_Full (U, "--format"), "usage documents --format (REQ-MKDN-006)");
      Assert (Text_Contains_Full (U, "--output-dir"), "usage documents --output-dir");
      Assert (Text_Contains_Full (U, "--section"), "usage documents --section");
      Assert (Text_Contains_Full (U, "--separator"), "usage documents --separator");
      Assert (Text_Contains_Full (U, "--see-also"), "usage documents --see-also");
      Assert (Text_Contains_Full (U, "--no-section"), "usage documents --no-section");
      Assert (Text_Contains_Full (U, "--help"), "usage documents --help");
   end Test_Usage_Text_Lists_Surface;

   procedure Test_Input_Path_And_Verbose (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "man/", "--input", "dump.json", "--verbose"));
   begin
      Assert (To_String (V.Input_Path) = "dump.json", "--input sets the dump file path");
      Assert (V.Verbose, "--verbose requests tolerated-content warnings");
   end Test_Input_Path_And_Verbose;

   procedure Test_Framework_Early_Exit_Is_Not_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R : constant Options_Results.Result := Parse (Args ("--version"));
   begin
      --  The framework has already printed the version: main must exit 0
      --  WITHOUT printing Usage_Text on top of it.
      Assert (Options_Results.Is_Success (R), "--version is an exit-0 path");
      Assert (Options_Results.Get_Value (R).Early_Exit, "--version is reported as a framework early exit");
      Assert
        (not Options_Results.Get_Value (R).Help_Requested,
         "a framework early exit never requests the usage text again");
   end Test_Framework_Early_Exit_Is_Not_Help;

   procedure Test_Repeated_Single_Option_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      --  Every option but --see-also / --no-section keeps the framework's
      --  default Single occurrence policy (ADR-0029): a second occurrence is
      --  a usage error, never a silent "last one wins".
      Assert_Usage (Args ("--output-dir", "first", "--output-dir", "last"), "a repeated --output-dir is a usage error");
      Assert_Usage
        (Args ("--output-dir", "out", "--section", "3", "--section", "5"), "a repeated --section is a usage error");
      Assert_Usage
        (Args ("--output-dir", "out", "--separator", "_", "--separator", "+"),
         "a repeated --separator is a usage error");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "man", "--format", "markdown"),
         "a repeated --format is a usage error");
      Assert_Usage (Args ("--output-dir", "out", "--verbose", "--verbose"), "a repeated --verbose is a usage error");
   end Test_Repeated_Single_Option_Is_Usage;

   procedure Test_Repeatable_Options_Take_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "EXAMPLES", "AUTHORS"),
         "--no-section takes ONE value per occurrence (no greedy positional capture)");
      Assert_Usage
        (Args ("--output-dir", "out", "--see-also", "foo", "bar"),
         "--see-also takes ONE value per occurrence (no greedy positional capture)");
   end Test_Repeatable_Options_Take_One_Value;

   --  Harness guard (not a product behaviour).  Every Assert message of this file that shows a Result error goes
   --  through Error_Text (Must_Parse has no direct Get_Error call), and Error_Text is "" on a success, so the
   --  inactive error variant is never read.  The check below is deterministic: it calls Error_Text directly on a
   --  success and requires "".  It cannot detect a new direct Get_Error call elsewhere: that rule is kept by
   --  review (git grep Get_Error in libs/docgen/tests/src), not by this test.
   procedure Test_Harness_Reads_Error_Only_On_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: harness guard against reading the inactive Result variant
      pragma Unreferenced (T);
      R : constant Options_Results.Result := Parse (Args ("--output-dir", "out"), "");
   begin
      Assert (Options_Results.Is_Success (R), "valid argv parses");
      Assert (Error_Text (R) = "", "Error_Text is empty on a success: the error variant is not read");
      for Round in 1 .. 8 loop
         Assert
           (Length (Must_Parse (Args ("--output-dir", "out")).Output_Directory) > 0, "Must_Parse stays on success");
      end loop;
   end Test_Harness_Reads_Error_Only_On_Failure;

   procedure Test_Long_Argv_Parses (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Extras : constant := 12;
      Argv   : Argument_Array (1 .. 2 + 2 * Extras);
   begin
      --  More tokens than the bounded vector's default capacity (10).
      Argv (1) := To_Unbounded_String ("--output-dir");
      Argv (2) := To_Unbounded_String ("out");
      for K in 1 .. Extras loop
         Argv (1 + 2 * K) := To_Unbounded_String ("--see-also");
         Argv (2 + 2 * K) := To_Unbounded_String ("page" & Character'Val (Character'Pos ('a') + K));
      end loop;
      declare
         V : constant Tool_Options := Must_Parse (Argv);
      begin
         Assert
           (Natural (V.See_Also_Extras.Length) = Extras,
            "a 26-token argv parses and keeps every --see-also occurrence");
      end;
   end Test_Long_Argv_Parses;

   procedure Test_Utf_8_Arguments_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  "é" as raw UTF-8 bytes, exactly as the OS hands argv over.
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      V       : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "caf" & E_Acute, "--title", E_Acute & "t" & E_Acute));
   begin
      Assert
        (To_String (V.Output_Directory) = "caf" & E_Acute,
         "non-ASCII --output-dir bytes are carried verbatim (no Latin-1 double encoding), got """
         & To_String (V.Output_Directory)
         & """");
      Assert (To_String (V.Title_Override) = E_Acute & "t" & E_Acute, "non-ASCII --title bytes are carried verbatim");
      Assert_Usage
        (Args ("--output-dir", "bad" & Character'Val (16#FF#)), "an argument that is not valid UTF-8 is a usage error");
   end Test_Utf_8_Arguments_Round_Trip;

   procedure Test_Usage_Text_Descriptions_Carry_Meaning_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      U : constant String := Usage_Text;
   begin
      --  The positive annotations of AC-1 ([default: ...], (required), the
      --  delimiter annotation) are pinned on the real --help output by the
      --  e2e scenario (tests/e2e/aclida_doc.md); here the descriptions must
      --  not repeat a constraint by hand.
      Assert
        (not Text_Contains_Full (U, "(REQUIRED)"), "REQ-MAN-011 AC-1: no hand-written (REQUIRED) in a description");
      Assert
        (not Text_Contains_Full (U, "comma-separated"),
         "REQ-MAN-011 AC-1: --no-section no longer describes the comma list by hand");
      Assert
        (not Text_Contains_Full (U, "man | markdown"),
         "REQ-MAN-011 AC-1: --format takes its allowed values from the enumeration");
   end Test_Usage_Text_Descriptions_Carry_Meaning_Only;

   ---------------------------------------------------------------------------
   --  Test case group: --section (FUNC-MAN-009)
   ---------------------------------------------------------------------------

   type Section_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Section_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Section_Test_Case);

   --  @relation(FUNC-MAN-009)
   procedure Test_Section_Accepts_1_To_9 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-009)
   procedure Test_Section_Rejects_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Section_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("--section: typed 1..9 domain (FUNC-MAN-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Section_Test_Case) is
   begin
      Register_Routine (T, Test_Section_Accepts_1_To_9'Access, "Sections 2, 3, 8 and 9 parse");
      Register_Routine
        (T, Test_Section_Rejects_Out_Of_Range'Access, "0, 10, negatives, non-integers and missing values rejected");
   end Register_Tests;

   procedure Test_Section_Accepts_1_To_9 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--section", "8"));
   begin
      Assert (V.Section = 8, "--section 8 accepted (daemons live in section 8)");
      Assert (Must_Parse (Args ("--output-dir", "out", "--section", "2")).Section = 2, "--section 2 accepted");
      Assert (Must_Parse (Args ("--output-dir", "out", "--section", "3")).Section = 3, "--section 3 accepted");
      Assert
        (Must_Parse (Args ("--output-dir", "out", "--section", "9")).Section = 9,
         "--section 9 accepted (the domain's top)");
   end Test_Section_Accepts_1_To_9;

   procedure Test_Section_Rejects_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--output-dir", "out", "--section", "0"), "section 0 is below the 1..9 domain");
      Assert_Usage (Args ("--output-dir", "out", "--section", "10"), "section 10 is above the 1..9 domain");
      Assert_Usage (Args ("--output-dir", "out", "--section", "-1"), "negative sections are rejected");
      Assert_Usage
        (Args ("--output-dir", "out", "--section", "3pm"),
         "platform-specific extended sections are intentionally out of scope");
      Assert_Usage (Args ("--output-dir", "out", "--section"), "--section without a value is a usage error");
   end Test_Section_Rejects_Out_Of_Range;

   ---------------------------------------------------------------------------
   --  Test case group: --separator (FUNC-MAN-011 / FUNC-MAN-021)
   ---------------------------------------------------------------------------

   type Separator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Separator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Separator_Test_Case);

   --  @relation(FUNC-MAN-021)
   procedure Test_Separator_Accepts_Method_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-011)
   procedure Test_Separator_Rejects_Reserved_Charset (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-021)
   procedure Test_Separator_Predicate_Direct (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Separator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("--separator: charset validation (FUNC-MAN-011/021)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Separator_Test_Case) is
   begin
      Register_Routine
        (T, Test_Separator_Accepts_Method_Values'Access, "'_', '====' (4 chars), and two-char separators parse");
      Register_Routine
        (T,
         Test_Separator_Rejects_Reserved_Charset'Access,
         "'/' '.' '\\' space, control chars, 5+ chars and empty rejected");
      Register_Routine
        (T, Test_Separator_Predicate_Direct'Access, "Is_Well_Formed_Separator pins the charset at the seam");
   end Register_Tests;

   procedure Test_Separator_Accepts_Method_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--separator", "_"));
   begin
      Assert (To_String (V.Separator) = "_", "underscore separator accepted");
      Assert
        (To_String (Must_Parse (Args ("--output-dir", "out", "--separator", "||")).Separator) = "||",
         "a two-character separator is legal");
      Assert
        (To_String (Must_Parse (Args ("--output-dir", "out", "--separator", "~~~~")).Separator) = "~~~~",
         "the four-character maximum is legal");
   end Test_Separator_Accepts_Method_Values;

   procedure Test_Separator_Rejects_Reserved_Charset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--output-dir", "out", "--separator", "/"), "path separators are reserved");
      Assert_Usage (Args ("--output-dir", "out", "--separator", "."), "'.' collides with the section-suffix dot");
      Assert_Usage (Args ("--output-dir", "out", "--separator", "\"), "backslash is reserved");
      Assert_Usage (Args ("--output-dir", "out", "--separator", " "), "space is reserved");
      Assert_Usage
        (Args ("--output-dir", "out", "--separator", "-----"), "separators longer than four characters are rejected");
   end Test_Separator_Rejects_Reserved_Charset;

   procedure Test_Separator_Predicate_Direct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Is_Well_Formed_Separator ("-" & ""), "the default separator is well-formed");
      Assert (Is_Well_Formed_Separator ("ab1"), "printable-alphanumeric separators are well-formed");
      Assert (Is_Well_Formed_Separator ("~~~" & "~"), "four printable chars: still well-formed");
      Assert (not Is_Well_Formed_Separator (""), "empty separators are rejected");
      Assert (not Is_Well_Formed_Separator ([1 => Character'Val (16#01#)]), "control characters are rejected");
      Assert (not Is_Well_Formed_Separator ("a b"), "interior space is rejected");
   end Test_Separator_Predicate_Direct;

   ---------------------------------------------------------------------------
   --  Test case group: .TH fields + date (FUNC-MAN-012)
   ---------------------------------------------------------------------------

   type Th_Fields_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Th_Fields_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Th_Fields_Test_Case);

   --  @relation(FUNC-MAN-012)
   procedure Test_Th_Overrides_Carried (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   procedure Test_Explicit_Date_Used (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   procedure Test_Bad_Date_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   procedure Test_Date_Predicate_Direct (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   --  @relation(FUNC-MAN-012)
   procedure Test_Th_Fields_Computed_When_Hinted_Options_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   --  @relation(REQ-MKDN-006)
   procedure Test_Section_Default_Is_Not_A_Man_Only_Use (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Th_Fields_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format (".TH fields and date policy (FUNC-MAN-012)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Th_Fields_Test_Case) is
   begin
      Register_Routine (T, Test_Th_Overrides_Carried'Access, "--title/--source/--manual are carried as overrides");
      Register_Routine (T, Test_Explicit_Date_Used'Access, "--date pins the .TH date");
      Register_Routine (T, Test_Bad_Date_Is_Usage'Access, "malformed --date images are usage errors");
      Register_Routine (T, Test_Date_Predicate_Direct'Access, "Is_Well_Formed_Date pins structural YYYY-MM-DD");
      Register_Routine
        (T,
         Test_Th_Fields_Computed_When_Hinted_Options_Absent'Access,
         "Without --source/--manual the .TH fields still come from the dump (REQ-MAN-011 AC-3)");
      Register_Routine
        (T,
         Test_Section_Default_Is_Not_A_Man_Only_Use'Access,
         "The declared --section default 1 does not trip the markdown man-only rule (REQ-MAN-011)");
   end Register_Tests;

   procedure Test_Th_Overrides_Carried (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse
          (Args ("--output-dir", "out", "--title", "My App", "--source", "Release Build", "--manual", "My App Manual"));
   begin
      Assert (To_String (V.Title_Override) = "My App", "--title carried");
      Assert (To_String (V.Source_Override) = "Release Build", "--source carried");
      Assert (To_String (V.Manual_Override) = "My App Manual", "--manual carried");
   end Test_Th_Overrides_Carried;

   procedure Test_Explicit_Date_Used (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--date", "2026-09-24"));
   begin
      Assert (To_String (V.Resolved_Date) = "2026-09-24", "--date is the resolved date");
   end Test_Explicit_Date_Used;

   procedure Test_Bad_Date_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--date", "2026-9-24"), "single-digit month violates the YYYY-MM-DD shape");
      Assert_Usage
        (Args ("--output-dir", "out", "--date", "2026-13-01"), "month 13 violates the structural month band");
      Assert_Usage (Args ("--output-dir", "out", "--date", "24-09-2026"), "a non-ISO shape is rejected");
      Assert_Usage (Args ("--output-dir", "out", "--date", "2026-09-24x"), "trailing garbage is rejected");
   end Test_Bad_Date_Is_Usage;

   procedure Test_Date_Predicate_Direct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Is_Well_Formed_Date ("2026-09-24"), "a calendar-fine date is well-formed");
      Assert
        (Is_Well_Formed_Date ("2024-02-30"),
         "calendar-exactness is NOT required at the --date level (structural check only)");
      Assert (Is_Well_Formed_Date ("2024-02-31"), "structural day band 01..31 only (same structural rule)");
      Assert (not Is_Well_Formed_Date ("2026-00-10"), "month 00 is out of band");
      Assert (not Is_Well_Formed_Date ("2026-09-00"), "day 00 is out of band");
      Assert (not Is_Well_Formed_Date ("2026-09"), "truncated shape rejected");
      Assert (not Is_Well_Formed_Date ("202a-09-24"), "non-digit year rejected");
   end Test_Date_Predicate_Direct;

   procedure Test_Th_Fields_Computed_When_Hinted_Options_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--date", "2026-09-24"));
   begin
      --  --source / --manual declare a Default_Hint (display text only,
      --  FUNC-HELP-020): absent, they bind no value, so the overrides stay
      --  empty and the renderer derives the fields from the dump.
      Assert
        (Length (V.Source_Override) = 0,
         "REQ-MAN-011 AC-3: the --source hint is not a value (no override when absent)");
      Assert
        (Length (V.Manual_Override) = 0,
         "REQ-MAN-011 AC-3: the --manual hint is not a value (no override when absent)");
      Assert
        (To_String (V.Source_Override) /= "<title> <version>" and then To_String (V.Manual_Override) /= "<title>",
         "REQ-MAN-011 AC-3: the hint text never leaks into the .TH overrides");
      declare
         Root : constant Aclida_Docgen.Model.Command_Ptr := new Aclida_Docgen.Model.Command_Node'(others => <>);
         D    : Aclida_Docgen.Model.Document := (Root => Root, others => <>);
         R    : Aclida_Docgen.Renderer.Render_Results.Result;
      begin
         Root.all.Name := To_Unbounded_String ("myapp");
         Root.all.Description := To_Unbounded_String ("Test application");
         D.Title := To_Unbounded_String ("myapp");
         D.Version := To_Unbounded_String ("1.2.0");
         R := Aclida_Docgen.Man_Renderer.Render_Man_Tree (D, V);
         Assert (Aclida_Docgen.Renderer.Render_Results.Is_Success (R), "REQ-MAN-011 AC-3: the page renders");
         declare
            Page_Text : constant String :=
              To_String
                (Aclida_Docgen.Renderer.Page_Vectors.Element (Aclida_Docgen.Renderer.Render_Results.Get_Value (R), 1)
                   .Body_Text);
         begin
            Assert
              (Text_Contains_Full (Page_Text, ".TH MYAPP 1 ""2026-09-24"" ""myapp 1.2.0"" ""myapp""" & ASCII.LF),
               "REQ-MAN-011 AC-3: the .TH source and manual are computed from the dump (<title> <version>, <title>),"
               & " got"
               & ASCII.LF
               & Page_Text);
         end;
      end;
   end Test_Th_Fields_Computed_When_Hinted_Options_Absent;

   procedure Test_Section_Default_Is_Not_A_Man_Only_Use (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Man_Run      : constant Tool_Options := Must_Parse (Args ("--output-dir", "out"));
      Markdown_Run : constant Tool_Options := Must_Parse (Args ("--output-dir", "docs", "--format", "markdown"));
   begin
      --  REQ-MAN-011 / tech spec 4.12: --section now declares Default => 1.
      --  The "--format markdown excludes --section" rule looks at source
      --  presence (command line / env / provider), never at the default.
      Assert (Man_Run.Section = 1, "REQ-MAN-011: --section defaults to 1 through the declared Default");
      Assert
        (Markdown_Run.Format = Format_Markdown,
         "REQ-MAN-011: a markdown run without --section parses (the default is not a man-only use)");
      Assert_Usage
        (Args ("--output-dir", "docs", "--format", "markdown", "--section", "1"),
         "REQ-MAN-011: an explicit --section 1 (equal to the default) is still a man-only use under markdown");
   end Test_Section_Default_Is_Not_A_Man_Only_Use;

   ---------------------------------------------------------------------------
   --  Test case group: SOURCE_DATE_EPOCH (FUNC-MAN-012 date policy)
   ---------------------------------------------------------------------------

   type Epoch_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Epoch_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Epoch_Test_Case);

   --  @relation(FUNC-MAN-012)
   procedure Test_Epoch_Converted_To_Utc_Date (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   procedure Test_Epoch_Invalid_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-012)
   procedure Test_Explicit_Date_Beats_Epoch (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Epoch_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("SOURCE_DATE_EPOCH policy input (FUNC-MAN-012)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Epoch_Test_Case) is
   begin
      Register_Routine
        (T, Test_Epoch_Converted_To_Utc_Date'Access, "Seconds convert to the exact UTC date (reproducible builds)");
      Register_Routine
        (T, Test_Epoch_Invalid_Is_Usage'Access, "A non-integer epoch is a usage error (no silent fallback)");
      Register_Routine (T, Test_Explicit_Date_Beats_Epoch'Access, "--date outranks SOURCE_DATE_EPOCH");
   end Register_Tests;

   procedure Test_Epoch_Converted_To_Utc_Date (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out"), Epoch => "1727136000");
   begin
      Assert
        (To_String (V.Resolved_Date) = "2024-09-24",
         "1727136000 seconds since the epoch = 2024-09-24 UTC (pinned conversion)");
   end Test_Epoch_Converted_To_Utc_Date;

   procedure Test_Epoch_Invalid_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--output-dir", "out"), "a non-integer SOURCE_DATE_EPOCH", Epoch => "reproducible?");
   end Test_Epoch_Invalid_Is_Usage;

   procedure Test_Explicit_Date_Beats_Epoch (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--date", "2026-09-24"), Epoch => "1727136000");
   begin
      Assert
        (To_String (V.Resolved_Date) = "2026-09-24", "the explicit --date outranks the epoch (documented precedence)");
   end Test_Explicit_Date_Beats_Epoch;

   ---------------------------------------------------------------------------
   --  Test case group: --see-also (FUNC-MAN-019)
   ---------------------------------------------------------------------------

   type See_Also_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : See_Also_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out See_Also_Test_Case);

   --  @relation(FUNC-MAN-019)
   procedure Test_See_Also_Repeats_Kept_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   procedure Test_See_Also_Dedupe_At_Parse_Time (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   --  @relation(FUNC-MAN-009)
   procedure Test_See_Also_Binds_To_Final_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   procedure Test_See_Also_Rejects_Bad_Forms (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : See_Also_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("--see-also extras (FUNC-MAN-019)");
   end Name;

   overriding
   procedure Register_Tests (T : in out See_Also_Test_Case) is
   begin
      Register_Routine
        (T, Test_See_Also_Repeats_Kept_In_Order'Access, "Repeated --see-also entries kept in argument order");
      Register_Routine
        (T, Test_See_Also_Dedupe_At_Parse_Time'Access, "Duplicates collapse by name+section (idempotent invocations)");
      Register_Routine
        (T,
         Test_See_Also_Binds_To_Final_Section'Access,
         "A section-less extra binds to the FINAL --section of the run");
      Register_Routine
        (T, Test_See_Also_Rejects_Bad_Forms'Access, "Empty names, empty/dangling/extra sections rejected");
   end Register_Tests;

   procedure Test_See_Also_Repeats_Kept_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "git(1)", "--see-also", "ssh(8)"));
   begin
      Assert (V.See_Also_Extras.Length = 2, "two distinct extras survive");
      Assert
        (To_String (V.See_Also_Extras.First_Element.Name) = "git" and then V.See_Also_Extras.First_Element.Section = 1,
         "the first extra is git(1)");
      Assert
        (To_String (V.See_Also_Extras.Last_Element.Name) = "ssh" and then V.See_Also_Extras.Last_Element.Section = 8,
         "the second extra is ssh(8): argument order preserved");
   end Test_See_Also_Repeats_Kept_In_Order;

   procedure Test_See_Also_Dedupe_At_Parse_Time (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "git(1)", "--see-also", "git(1)"));
      W : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "git", "--see-also", "git(1)"));
   begin
      Assert (V.See_Also_Extras.Length = 1, "identical name(sect) extras dedupe to one entry");
      Assert (W.See_Also_Extras.Length = 1, "a bare name binds to the default section, so git + git(1) collapse too");
      Assert (W.See_Also_Extras.First_Element.Section = 1, "the surviving entry keeps the explicit section");
   end Test_See_Also_Dedupe_At_Parse_Time;

   procedure Test_See_Also_Binds_To_Final_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "man-pages", "--section", "7"));
   begin
      Assert (V.See_Also_Extras.First_Element.Section = 7, "end-of-parse resolution: --section may FOLLOW --see-also");
      Assert (V.Section = 7, "the run's section was set by the later flag");
   end Test_See_Also_Binds_To_Final_Section;

   procedure Test_See_Also_Rejects_Bad_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--output-dir", "out", "--see-also", "git()"), "an empty section in the parens is malformed");
      Assert_Usage (Args ("--output-dir", "out", "--see-also", "(1)"), "an empty name is malformed");
      Assert_Usage (Args ("--output-dir", "out", "--see-also", "git(1x)"), "a non-digit section is malformed");
      Assert_Usage (Args ("--output-dir", "out", "--see-also", "git(10)"), "a section outside 1..9 is malformed");
      Assert_Usage (Args ("--output-dir", "out", "--see-also", "git("), "an unbalanced paren is malformed");
   end Test_See_Also_Rejects_Bad_Forms;

   ---------------------------------------------------------------------------
   --  Test case group: --no-section (FUNC-MAN-023)
   ---------------------------------------------------------------------------

   type No_Section_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : No_Section_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out No_Section_Test_Case);

   --  @relation(FUNC-MAN-023) @relation(REQ-MAN-012) @relation(REQ-MAN-015)
   procedure Test_No_Section_New_Names (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-023)
   procedure Test_No_Section_Suppresses_Optional (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-023)
   --  @relation(REQ-MAN-011)
   procedure Test_No_Section_Comma_Repeat (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-023)
   procedure Test_No_Section_Rejects_Mandatory (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-023)
   procedure Test_No_Section_Rejects_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   --  @relation(FUNC-PARSE-015)
   procedure Test_No_Section_Split_By_Framework (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   --  @relation(FUNC-PARSE-023)
   procedure Test_No_Section_Space_Separated_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-011)
   --  @relation(FUNC-MAN-023)
   procedure Test_No_Section_Each_Field_Validated (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : No_Section_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("--no-section suppressions (FUNC-MAN-023)");
   end Name;

   overriding
   procedure Register_Tests (T : in out No_Section_Test_Case) is
   begin
      Register_Routine
        (T, Test_No_Section_Suppresses_Optional'Access, "Every documented optional-section name is suppressible");
      Register_Routine (T, Test_No_Section_Comma_Repeat'Access, "Comma-separated and repeated names both accumulate");
      Register_Routine
        (T, Test_No_Section_New_Names'Access, "CONSTRAINTS, SHORTCUTS, NOTES and METADATA are suppressible");
      Register_Routine
        (T, Test_No_Section_Rejects_Mandatory'Access, "NAME/SYNOPSIS/DESCRIPTION/OPTIONS are NOT suppressible");
      Register_Routine
        (T, Test_No_Section_Rejects_Unknown'Access, "Unknown section names are usage errors, not silent no-ops");
      Register_Routine
        (T,
         Test_No_Section_Split_By_Framework'Access,
         "A,B / --opt=A,B / two occurrences give the same two values (REQ-MAN-011 AC-2)");
      Register_Routine
        (T,
         Test_No_Section_Space_Separated_Is_Usage'Access,
         "--no-section EXAMPLES AUTHORS is a usage error (REQ-MAN-011 AC-2)");
      Register_Routine
        (T,
         Test_No_Section_Each_Field_Validated'Access,
         "Every field of a delimited value is validated; ';' is not a delimiter (REQ-MAN-011)");
   end Register_Tests;
   procedure Test_No_Section_New_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V        : constant Tool_Options :=
        Must_Parse
          (Args ("--output-dir", "out", "--no-section", "CONSTRAINTS,SHORTCUTS", "--no-section", "NOTES,METADATA"));
      Expected : constant Section_Suppressions :=
        [Sec_Constraints => True, Sec_Shortcuts => True, Sec_Notes => True, Sec_Metadata => True, others => False];
   begin
      Assert (V.Suppress_Section = Expected, "CONSTRAINTS, SHORTCUTS, NOTES and METADATA are suppressible");
   end Test_No_Section_New_Names;

   procedure Test_No_Section_Suppresses_Optional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--no-section", "ENVIRONMENT"));
   begin
      Assert (V.Suppress_Section (Sec_Environment), "ENVIRONMENT suppressed");
      declare
         Expected_Suppression : constant Section_Suppressions := [Sec_Environment => True, others => False];
      begin
         Assert (V.Suppress_Section = Expected_Suppression, "only the requested section is suppressed");
      end;
   end Test_No_Section_Suppresses_Optional;

   procedure Test_No_Section_Comma_Repeat (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--no-section", "ENVIRONMENT,EXAMPLES", "--no-section", "SEE_ALSO"));
   begin
      Assert
        (V.Suppress_Section (Sec_Environment)
         and then V.Suppress_Section (Sec_Examples)
         and then V.Suppress_Section (Sec_See_Also),
         "comma-separated AND repeated names accumulate into the suppression set");
      Assert (not V.Suppress_Section (Sec_Authors), "unrequested sections stay present");
   end Test_No_Section_Comma_Repeat;

   procedure Test_No_Section_Rejects_Mandatory (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage (Args ("--output-dir", "out", "--no-section", "NAME"), "NAME can never be suppressed");
      Assert_Usage (Args ("--output-dir", "out", "--no-section", "SYNOPSIS"), "SYNOPSIS can never be suppressed");
      Assert_Usage (Args ("--output-dir", "out", "--no-section", "DESCRIPTION"), "DESCRIPTION can never be suppressed");
      Assert_Usage (Args ("--output-dir", "out", "--no-section", "OPTIONS"), "OPTIONS can never be suppressed");
   end Test_No_Section_Rejects_Mandatory;

   procedure Test_No_Section_Rejects_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "NOT_A_SECTION"), "an unknown section name is a usage error");
   end Test_No_Section_Rejects_Unknown;

   procedure Test_No_Section_Split_By_Framework (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Expected  : constant Section_Suppressions := [Sec_Examples | Sec_Authors => True, others => False];
      Delimited : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--no-section", "EXAMPLES,AUTHORS"));
      Attached  : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--no-section=EXAMPLES,AUTHORS"));
      Repeated  : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--no-section", "EXAMPLES", "--no-section", "AUTHORS"));
   begin
      --  REQ-MAN-011 / tech spec 4.12: --no-section declares
      --  Delimiters => "," (FUNC-PARSE-015); the tool no longer splits the
      --  value itself (Split_On_Comma removed), it iterates the values the
      --  framework bound.
      Assert
        (Delimited.Suppress_Section = Expected,
         "REQ-MAN-011 AC-2: --no-section EXAMPLES,AUTHORS suppresses exactly both sections");
      Assert
        (Attached.Suppress_Section = Expected,
         "REQ-MAN-011 AC-2: the attached form --no-section=EXAMPLES,AUTHORS splits the same way");
      Assert
        (Repeated.Suppress_Section = Expected,
         "REQ-MAN-011 AC-2: two occurrences give the same two values as the delimited form");
   end Test_No_Section_Split_By_Framework;

   procedure Test_No_Section_Space_Separated_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      --  One_Word capture: the delimited value is ONE argv word; AUTHORS is
      --  a surplus positional (the framework's "unexpected argument" with
      --  the '--no-section EXAMPLES,AUTHORS' hint, pinned by the e2e).
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "EXAMPLES", "AUTHORS"),
         "REQ-MAN-011 AC-2: --no-section EXAMPLES AUTHORS is a usage error");
   end Test_No_Section_Space_Separated_Is_Usage;

   procedure Test_No_Section_Each_Field_Validated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "EXAMPLES,NAME"),
         "REQ-MAN-011: a mandatory section inside the delimited list is still rejected");
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "EXAMPLES,NOT_A_SECTION"),
         "REQ-MAN-011: an unknown name inside the delimited list is still rejected");
      Assert_Usage
        (Args ("--output-dir", "out", "--no-section", "EXAMPLES;AUTHORS"),
         "REQ-MAN-011: only ',' is declared: 'EXAMPLES;AUTHORS' is one unknown section name");
   end Test_No_Section_Each_Field_Validated;

   ---------------------------------------------------------------------------
   --  Test case group: --format selector (REQ-MKDN-006)
   ---------------------------------------------------------------------------

   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case);

   --  @relation(REQ-MKDN-006)
   procedure Test_Format_Explicit_Man (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Format_Markdown_Selected (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Unknown_Format_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Man_Only_Flags_Rejected_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Date_Accepted_No_Op_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Separator_Shared_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Format_Image_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("--format selector: default man, opt-in markdown (REQ-MKDN-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case) is
   begin
      Register_Routine (T, Test_Format_Explicit_Man'Access, "--format man selects the man renderer explicitly");
      Register_Routine (T, Test_Format_Markdown_Selected'Access, "--format markdown selects the Markdown renderer");
      Register_Routine (T, Test_Unknown_Format_Is_Usage'Access, "An unknown --format value is a usage error (exit 1)");
      Register_Routine
        (T,
         Test_Man_Only_Flags_Rejected_Under_Markdown'Access,
         "Man-only flags under --format markdown are usage errors");
      Register_Routine
        (T, Test_Date_Accepted_No_Op_Under_Markdown'Access, "--date is accepted (no output effect) under markdown");
      Register_Routine (T, Test_Separator_Shared_Under_Markdown'Access, "--separator stays shared under markdown");
      Register_Routine (T, Test_Format_Image_Spellings'Access, "Format_Image pins the man/markdown spellings");
   end Register_Tests;

   procedure Test_Format_Explicit_Man (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--format", "man"));
   begin
      Assert (V.Format = Format_Man, "--format man selects the man renderer");
   end Test_Format_Explicit_Man;

   procedure Test_Format_Markdown_Selected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--format", "markdown"));
   begin
      Assert (V.Format = Format_Markdown, "--format markdown selects the Markdown renderer");
   end Test_Format_Markdown_Selected;

   procedure Test_Unknown_Format_Is_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "html"),
         "an unknown format value is a usage error, never a silent default");
      Assert_Usage (Args ("--output-dir", "out", "--format"), "--format without a value is a usage error");
      --  Enum matching is case-insensitive in the framework (ADR-0028): a
      --  differently-cased KNOWN value is accepted, not rejected.
      declare
         V : constant Tool_Options := Must_Parse (Args ("--output-dir", "out", "--format", "MAN"));
      begin
         Assert (V.Format = Format_Man, "enum matching is case-insensitive: MAN selects man");
      end;
   end Test_Unknown_Format_Is_Usage;

   procedure Test_Man_Only_Flags_Rejected_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--section", "3"),
         "--section is man-only and rejected under markdown");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--title", "T"),
         "--title is man-only and rejected under markdown");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--source", "S"),
         "--source is man-only and rejected under markdown");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--manual", "M"),
         "--manual is man-only and rejected under markdown");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--see-also", "git(1)"),
         "--see-also is man-only and rejected under markdown");
      Assert_Usage
        (Args ("--output-dir", "out", "--format", "markdown", "--no-section", "ENVIRONMENT"),
         "--no-section is man-only and rejected under markdown");
   end Test_Man_Only_Flags_Rejected_Under_Markdown;

   procedure Test_Date_Accepted_No_Op_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "docs", "--format", "markdown", "--date", "2026-09-24"));
   begin
      Assert (V.Format = Format_Markdown, "the run still selects Markdown");
      Assert
        (To_String (V.Resolved_Date) = "2026-09-24",
         "--date is accepted and resolved under Markdown (no output effect)");
   end Test_Date_Accepted_No_Op_Under_Markdown;

   procedure Test_Separator_Shared_Under_Markdown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      V : constant Tool_Options :=
        Must_Parse (Args ("--output-dir", "docs", "--format", "markdown", "--separator", "_"));
   begin
      Assert
        (To_String (V.Separator) = "_", "--separator is shared: the Markdown filenames use the configured separator");
   end Test_Separator_Shared_Under_Markdown;

   procedure Test_Format_Image_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Format_Image (Format_Man) = "man", "the man value spelling");
      Assert (Format_Image (Format_Markdown) = "markdown", "the markdown value spelling");
   end Test_Format_Image_Spellings;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Defaults_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Section_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Separator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Th_Fields_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Epoch_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new See_Also_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new No_Section_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Format_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Options_Tests;
