-------------------------------------------------------------------------------
--  Aclida_Diagnostic_Token_Cuts_Tests - the capacity diagnostic text of a
--  token (Aclida.CLI.Diagnostic_Token_Cuts through its test seam; U5c coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Diagnostic_Token_Cuts_Tests is

   package Cuts_Seam renames Aclida.CLI.Diagnostic_Token_Cuts_Test_Seam;

   type Diagnostic_Token_Cuts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Diagnostic_Token_Cuts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Diagnostic_Token_Cuts_Test_Case);

   procedure Test_Capacity_Text_Single_Digit_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Diagnostic_Token_Cuts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostic token cut: capacity text (U5c)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Diagnostic_Token_Cuts_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T,
         Test_Capacity_Text_Single_Digit_Limit'Access,
         "Capacity_Text: a one-digit limit is written without leading zeros");
   end Register_Tests;

   procedure Test_Capacity_Text_Single_Digit_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
   begin
      --  Decimal_Image (1) skips nine leading zeros and stops at the last
      --  octet: the limit reads "1", never "0000000001" nor "".
      Assert
        (Cuts_Seam.Capacity_Text ("tokens", 1) = "too many command-line arguments (limit 1 tokens)",
         "a limit of one token names the limit 1 in the capacity diagnostic");
   end Test_Capacity_Text_Single_Digit_Limit;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Diagnostic_Token_Cuts_Test_Case));
      return Result;
   end Suite;

end Aclida_Diagnostic_Token_Cuts_Tests;
