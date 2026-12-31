-------------------------------------------------------------------------------
--  Aclida_Unicode_Completion_Tests - Completion script Unicode survival (T8d)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8d (ADR-0019): asserts that a non-Latin-1 app name (carrying U+2026
--  and an emoji ZWJ sequence in its descriptive part) flows byte-for-byte
--  through the bash completion-script generator. Bash is enough: the
--  four shell backends share the same String_Type accumulator pattern
--  (T8 Phase 2a, commits 742e22f and 8559f06), so one cover is
--  representative for the regression test.

with Aclida.UTF_8;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Strings.Fixed;

with Aclida.CLI.Completion.Shells;

package body Aclida_Unicode_Completion_Tests is

   package Shells renames Aclida.CLI.Completion.Shells;

   --  UTF-8 byte sequences. See aclida_unicode_help_tests.adb for the
   --  rationale for the byte-by-byte encoding.
   function Ellipsis_Bytes return String
   is (Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#));

   function Emoji_ZWJ_Bytes return String
   is (Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#91#)
       & Character'Val (16#A8#)
       & Character'Val (16#E2#)
       & Character'Val (16#80#)
       & Character'Val (16#8D#)
       & Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#92#)
       & Character'Val (16#BB#));

   --  App_Name carrying the unicode payload. Real shell binary names
   --  rarely contain such bytes, but Generate_Script embeds the name in
   --  comments and prompts so the bytes should appear verbatim.
   function Unicode_App_Name return Aclida.UTF_8.UTF_8_String is
   begin
      return ("uapp") & (Ellipsis_Bytes) & ("-") & (Emoji_ZWJ_Bytes);
   end Unicode_App_Name;

   ---------------------------------------------------------------------------
   --  Test cases
   ---------------------------------------------------------------------------

   type Unicode_Completion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Unicode_Completion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Unicode_Completion_Test_Case);

   procedure Test_Bash_Script_Carries_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Carries_Emoji_ZWJ (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bash_Script_Is_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Unicode_Completion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Unicode Completion Script Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Unicode_Completion_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Bash_Script_Carries_Ellipsis'Access, AUnit.Format ("U+2026 bytes survive Generate_Script (Bash)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bash_Script_Carries_Emoji_ZWJ'Access, AUnit.Format ("Emoji ZWJ bytes survive Generate_Script (Bash)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Bash_Script_Is_Non_Empty'Access, AUnit.Format ("Generate_Script (Bash) returns non-empty output")));
   end Register_Tests;

   procedure Test_Bash_Script_Carries_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output
      --  determinism, not encoding passthrough
      pragma Unreferenced (T);
      Script  : constant Aclida.UTF_8.UTF_8_String := Shells.Generate_Script (Shells.Bash, Unicode_App_Name);
      Pattern : constant Aclida.UTF_8.UTF_8_String := Ellipsis_Bytes;
   begin
      Assert
        (Ada.Strings.Fixed.Index (Script, Pattern) > 0,
         "Generate_Script (Bash) must preserve the U+2026 byte sequence");
   end Test_Bash_Script_Carries_Ellipsis;

   procedure Test_Bash_Script_Carries_Emoji_ZWJ (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output
      --  determinism, not encoding passthrough
      pragma Unreferenced (T);
      Script  : constant Aclida.UTF_8.UTF_8_String := Shells.Generate_Script (Shells.Bash, Unicode_App_Name);
      Pattern : constant Aclida.UTF_8.UTF_8_String := Emoji_ZWJ_Bytes;
   begin
      Assert
        (Ada.Strings.Fixed.Index (Script, Pattern) > 0,
         "Generate_Script (Bash) must preserve the emoji ZWJ byte sequence");
   end Test_Bash_Script_Carries_Emoji_ZWJ;

   procedure Test_Bash_Script_Is_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that the Bash script is non-empty; no content, shell syntax or TAB-completion
      --  behaviour of llr_20_shell.30 is checked
      pragma Unreferenced (T);
      Script : constant Aclida.UTF_8.UTF_8_String := Shells.Generate_Script (Shells.Bash, Unicode_App_Name);
   begin
      Assert (Script'Length > 0, "Generate_Script (Bash) must return non-empty output");
   end Test_Bash_Script_Is_Non_Empty;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Unicode_Completion_Test_Case));
      return Result;
   end Suite;

end Aclida_Unicode_Completion_Tests;
