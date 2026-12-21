-------------------------------------------------------------------------------
--  Aclida_Metadata_Table_Tests - the lookup of a metadata entry (U5b coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Metadata_Table_Test_Seam;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Metadata_Table_Tests is

   package Seam renames Aclida.CLI.Metadata_Table_Test_Seam;

   type Metadata_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Metadata_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Metadata_Test_Case);

   procedure Test_Value_Of_Present_And_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Metadata_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Metadata table: lookup of present and absent keys (U5b)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Metadata_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Value_Of_Present_And_Absent'Access, "Value_Of: present key, absent key");
   end Register_Tests;

   procedure Test_Value_Of_Present_And_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: lookup helper of the help metadata; no LLR names the lookup of a metadata entry
      pragma Unreferenced (T);
   begin
      Assert
        (Seam.Value_After_Set ("Release", "1.0.0", "release") = "1.0.0",
         "a key matches its entry whatever the letter case");
      Assert
        (Seam.Value_After_Set ("Release", "1.0.0", "debug") = "",
         "a key with no entry reads the empty text");
   end Test_Value_Of_Present_And_Absent;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Metadata_Test_Case));
      return Result;
   end Suite;

end Aclida_Metadata_Table_Tests;
