-------------------------------------------------------------------------------
--  Aclida_Boundary_Cuts_Tests - the UTF-8 sequence boundary predicate
--  (Aclida.CLI.Boundary_Cuts through its test seam; U5c coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Boundary_Cuts_Test_Seam;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Boundary_Cuts_Tests is

   package Boundary_Seam renames Aclida.CLI.Boundary_Cuts_Test_Seam;

   --  U+00E9 written with its two octets C3 A9 (Ada strings are byte strings here).
   E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   type Boundary_Cuts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Boundary_Cuts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Boundary_Cuts_Test_Case);

   procedure Test_Boundary_At_Start (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boundary_At_Sequence_End (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Continuation_Octet_Is_Not_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Boundary_Cuts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF-8 sequence boundary: Is_Boundary (U5c)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Boundary_Cuts_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Boundary_At_Start'Access, "Is_Boundary: offset 0 starts a sequence");
      Register_Routine
        (T, Test_Boundary_At_Sequence_End'Access, "Is_Boundary: the end of a two-octet sequence is a boundary");
      Register_Routine
        (T,
         Test_Continuation_Octet_Is_Not_Boundary'Access,
         "Is_Boundary: a continuation octet inside a sequence is not a boundary");
   end Register_Tests;

   procedure Test_Boundary_At_Start (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: private Is_Boundary: no test-verified LLR; llr_8_parse.68 (constrains it) proof-verified
      pragma Unreferenced (T);
   begin
      Assert (Boundary_Seam.Is_Boundary (E_Acute, 0), "offset 0 of C3 A9 starts the two-octet sequence");
   end Test_Boundary_At_Start;

   procedure Test_Boundary_At_Sequence_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sequence end; private Is_Boundary: no test-verified LLR; llr_8_parse.68 proof-verified
      pragma Unreferenced (T);
   begin
      Assert (Boundary_Seam.Is_Boundary (E_Acute, 2), "offset 2, the end of C3 A9, is a boundary: the text ends there");
   end Test_Boundary_At_Sequence_End;

   procedure Test_Continuation_Octet_Is_Not_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: continuation octet; private Is_Boundary: no test-verified LLR; llr_8_parse.68 proof-verified
      pragma Unreferenced (T);
   begin
      Assert
        (not Boundary_Seam.Is_Boundary (E_Acute, 1),
         "offset 1 of C3 A9 holds the continuation octet A9: it is not a boundary");
   end Test_Continuation_Octet_Is_Not_Boundary;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Boundary_Cuts_Test_Case));
      return Result;
   end Suite;

end Aclida_Boundary_Cuts_Tests;
