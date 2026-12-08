-------------------------------------------------------------------------------
--  Aclida.Style Environment Key Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Aclida.Style.Environment_Key_Test_Seam;

package body Aclida_Style_Environment_Key_Tests is

   package Seam renames Aclida.Style.Environment_Key_Test_Seam;

   --  U+FFFD REPLACEMENT CHARACTER: EF BF BD.
   REPLACEMENT : constant String :=
     [Character'Val (16#EF#), Character'Val (16#BF#), Character'Val (16#BD#)];

   type Key_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Key_Test_Access is access all Key_Test;

   overriding
   function Name (T : Key_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Key_Test);

   procedure Test_Well_Formed_Within_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ill_Formed_Within_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Equal_To_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Above_Limit_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Key_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Environment Key Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Key_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Well_Formed_Within_Limit'Access,
             AUnit.Format ("Environment key: well-formed value within the limit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Ill_Formed_Within_Limit'Access, AUnit.Format ("Environment key: ill-formed octet within the limit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Length_Equal_To_Limit'Access, AUnit.Format ("Environment key: value of exactly the limit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Above_Limit_Is_Empty'Access, AUnit.Format ("Environment key: value above the limit is empty")));
   end Register_Tests;

   procedure Test_Well_Formed_Within_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no LLR states the environment key limit and U+FFFD substitution
      pragma Unreferenced (T);
      Accented : constant Aclida.UTF_8.UTF_8_String := [Character'Val (16#C3#), Character'Val (16#A9#)];
   begin
      Assert (Seam.Key ("abc", 4) = "abc", "a well-formed value within the limit is kept");
      Assert (Seam.Key ("", 4) = "", "an empty value is kept empty");
      Assert (Seam.Key (Accented, 4) = Accented, "a well-formed multi-octet value within the limit is kept");
   end Test_Well_Formed_Within_Limit;

   procedure Test_Ill_Formed_Within_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no LLR states the environment key limit and U+FFFD substitution
      pragma Unreferenced (T);
      Bad : constant String := [Character'Val (16#C3#), '('];
   begin
      Assert (Seam.Key (Bad, 4) = REPLACEMENT & "(", "an ill-formed octet within the limit becomes U+FFFD");
   end Test_Ill_Formed_Within_Limit;

   procedure Test_Length_Equal_To_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no LLR states the environment key limit and U+FFFD substitution
      pragma Unreferenced (T);
      Bad : constant String := [Character'Val (16#C3#), '(', 'x', 'y'];
   begin
      Assert (Seam.Key ("abcd", 4) = "abcd", "a value of exactly the limit is kept");
      Assert (Seam.Key (Bad, 4) = REPLACEMENT & "(xy", "an ill-formed value of exactly the limit is substituted");
   end Test_Length_Equal_To_Limit;

   procedure Test_Above_Limit_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no LLR states the environment key limit and U+FFFD substitution
      pragma Unreferenced (T);
      Bad : constant String := [Character'Val (16#C3#), '(', 'x', 'y', 'z'];
   begin
      Assert (Seam.Key ("abcde", 4) = "", "a value one octet above the limit is keyed as empty");
      Assert (Seam.Key (Bad, 4) = "", "an ill-formed value above the limit is keyed as empty");
   end Test_Above_Limit_Is_Empty;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Key_Test_Access := new Key_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Environment_Key_Tests;
