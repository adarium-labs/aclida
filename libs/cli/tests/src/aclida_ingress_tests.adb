-------------------------------------------------------------------------------
--  Aclida_Ingress_Tests - the length check of the process ingress (A-U2-5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Ingress;
with Aclida.UTF_8.Substitution;

package body Aclida_Ingress_Tests is

   package Ingress renames Aclida.CLI.Ingress;

   use AUnit.Test_Cases.Registration;

   --  A non-static identity: the comparisons below are not static, so the
   --  boundary is checked at run time (no always-true warning).
   function Same (N : Natural) return Natural
   is (N);

   --  The same identity on the message, for the same reason.
   function Oversized (Text : String) return String
   is (Text);

   type Ingress_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case);

   procedure Test_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Message_And_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Process ingress length check (A-U2-5)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case) is
   begin
      Register_Routine (T, Test_Boundary'Access, "Test length check at MAX_INPUT_LENGTH and +1");
      Register_Routine (T, Test_Small_Limit'Access, "Test length check against a small limit");
      Register_Routine (T, Test_Message_And_Limit'Access, "Test the U0 message and the limit");
   end Register_Tests;

   --  The bound of the value seams: a value of exactly the bound is accepted, one
   --  octet more is rejected (the U0 check is "Length > MAX_INPUT_LENGTH").
   procedure Test_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: a value above the length limit, A-U2-5)
      pragma Unreferenced (T);
      Limit : constant Natural := Same (Ingress.Argv_Limit);
   begin
      Assert (Ingress.Length_OK (Same (Limit), Limit), "a value of MAX_INPUT_LENGTH octets is accepted");
      Assert (not Ingress.Length_OK (Same (Limit) + 1, Limit), "a value of MAX_INPUT_LENGTH + 1 octets is rejected");
      Assert (Ingress.Length_OK (Same (Limit) - 1, Limit), "a value of MAX_INPUT_LENGTH - 1 octets is accepted");
   end Test_Boundary;

   --  The same decision at a small limit: 10 octets against 9 is rejected, 9 is accepted.
   procedure Test_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: a value above the length limit, A-U2-5)
      pragma Unreferenced (T);
   begin
      Assert (not Ingress.Length_OK (Same (10), Same (9)), "10 octets against a limit of 9 is rejected");
      Assert (Ingress.Length_OK (Same (9), Same (9)), "9 octets against a limit of 9 is accepted");
      Assert (Ingress.Length_OK (Same (0), Same (0)), "an empty value against a limit of 0 is accepted");
   end Test_Small_Limit;

   --  The message and the limit are the U0 text and the U0 bound.
   procedure Test_Message_And_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: a value above the length limit, A-U2-5)
      pragma Unreferenced (T);
   begin
      Assert
        (Oversized (Ingress.Oversized_Message) = "argument value exceeds the length limit",
         "the message is the U0 text, exactly");
      Assert
        (Same (Ingress.Argv_Limit) = Same (Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH),
         "the limit is the bound of the value seams");
   end Test_Message_And_Limit;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test_Case));
      return Result;
   end Suite;

end Aclida_Ingress_Tests;
