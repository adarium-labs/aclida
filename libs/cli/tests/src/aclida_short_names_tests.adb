-------------------------------------------------------------------------------
--  Aclida_Short_Names_Tests - Tests for the short option name domain (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;       use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Short_Names; use Aclida.CLI.Short_Names;

package body Aclida_Short_Names_Tests is

   type Short_Names_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Short_Names_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Short_Names_Test_Case);

   procedure Test_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Refused (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Sentinel (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Short_Names_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Short Names Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Short_Names_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Accepted'Access, AUnit.Format ("Letters and decimal digits")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Refused'Access, AUnit.Format ("Other code points")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Sentinel'Access, AUnit.Format ("No_Short sentinel")));
   end Register_Tests;

   --  Non ASCII code points are written by position, never as source literals.
   function Code (Position : Natural) return Wide_Wide_Character
   is (Wide_Wide_Character'Val (Position));

   procedure Test_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
   begin
      Assert (Is_Valid_Short_Name ('a'), "a is Ll");
      Assert (Is_Valid_Short_Name ('Z'), "Z is Lu");
      Assert (Is_Valid_Short_Name ('0'), "0 is Nd");
      Assert (Is_Valid_Short_Name ('9'), "9 is Nd");
      Assert (Is_Valid_Short_Name (Code (16#00E9#)), "U+00E9 is Ll");
      Assert (Is_Valid_Short_Name (Code (16#01C5#)), "U+01C5 is Lt");
      Assert (Is_Valid_Short_Name (Code (16#02B0#)), "U+02B0 is Lm");
      Assert (Is_Valid_Short_Name (Code (16#4E00#)), "U+4E00 is Lo (first of the range)");
      Assert (Is_Valid_Short_Name (Code (16#9FFF#)), "U+9FFF is Lo (last of the range)");
      Assert (Is_Valid_Short_Name (Code (16#0660#)), "U+0660 is Nd");
      Assert (Is_Valid_Short_Name (Code (16#FF10#)), "U+FF10 is Nd");
      Assert (Code (16#00E9#) in Short_Name, "U+00E9 is a Short_Name");
      Assert (Code (16#00E9#) in Optional_Short_Name, "U+00E9 is an Optional_Short_Name");
   end Test_Accepted;

   procedure Test_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
   begin
      Assert (not Is_Valid_Short_Name ('-'), "- is Pd");
      Assert (not Is_Valid_Short_Name ('@'), "@ is Po");
      Assert (not Is_Valid_Short_Name ('='), "= is Sm");
      Assert (not Is_Valid_Short_Name ('?'), "? is Po");
      Assert (not Is_Valid_Short_Name (':'), ": is Po");
      Assert (not Is_Valid_Short_Name (';'), "; is Po");
      Assert (not Is_Valid_Short_Name (' '), "space is Zs");
      Assert (not Is_Valid_Short_Name (','), ", is Po");
      Assert (not Is_Valid_Short_Name (Code (16#0300#)), "U+0300 is Mn");
      Assert (not Is_Valid_Short_Name (Code (16#00B2#)), "U+00B2 is No");
      Assert (not Is_Valid_Short_Name (Code (16#2160#)), "U+2160 is Nl");
      Assert (not Is_Valid_Short_Name (Code (16#00A0#)), "U+00A0 is Zs");
      Assert (not Is_Valid_Short_Name (Code (16#10_FFFF#)), "U+10FFFF is Cn");
      Assert (not Is_Valid_Short_Name (Code (16#4DFF#)), "U+4DFF is So, below the U+4E00 range");
      Assert (not Is_Valid_Short_Name (Code (16#A48D#)), "U+A48D is Cn, above the U+A48C range");
      Assert (not Is_Valid_Short_Name (Code (16#D800#)), "U+D800 is a surrogate");
      Assert (not (Code (16#00B2#) in Short_Name), "U+00B2 is not a Short_Name");
   end Test_Refused;

   procedure Test_Sentinel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.22
      pragma Unreferenced (T);
   begin
      Assert (not Is_Valid_Short_Name (No_Short), "No_Short is not in the domain");
      Assert (No_Short in Optional_Short_Name, "No_Short is an Optional_Short_Name");
      Assert (not (No_Short in Short_Name), "No_Short is not a Short_Name");
   end Test_Sentinel;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Short_Names_Test_Case));
      return Result;
   end Suite;

end Aclida_Short_Names_Tests;
