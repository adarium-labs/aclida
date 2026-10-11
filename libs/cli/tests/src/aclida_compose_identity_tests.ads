-------------------------------------------------------------------------------
--  Aclida_Compose_Identity_Tests - Compose_Identity helper (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Compose_Identity_Tests
--
--  Purpose:
--    Verify Aclida.CLI.I18n.Compose_Identity: the plural pick, the
--    {k} substitution of in-range tokens, and verbatim copying of every
--    other character (out-of-range and malformed tokens included).
--
--  Responsibilities:
--    * Verify the substitution and malformed-token rules (llr_16_i18n.7)
--    * Verify Compose_Identity is opt-in: a callback that does not call it
--      sees the raw template (llr_16_i18n.4)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Compose_Identity_Tests is

   --  Test fixture.
   type Compose_Identity_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  A template with no parameters is returned unchanged.
   procedure Test_Compose_Identity_No_Params (T : in out Compose_Identity_Test);

   --  Two in-range tokens substitute in order.
   procedure Test_Compose_Identity_Substitutes_In_Order (T : in out Compose_Identity_Test);

   --  A repeated token substitutes at every occurrence.
   procedure Test_Compose_Identity_Repeated_Token (T : in out Compose_Identity_Test);

   --  An out-of-range token is copied verbatim.
   procedure Test_Compose_Identity_Out_Of_Range_Token_Verbatim (T : in out Compose_Identity_Test);

   --  Malformed tokens are copied verbatim.
   procedure Test_Compose_Identity_Malformed_Tokens_Verbatim (T : in out Compose_Identity_Test);

   --  The plural pick uses N = 1 vs otherwise.
   procedure Test_Compose_Identity_Plural_Selection (T : in out Compose_Identity_Test);

   --  Non-ASCII parameters survive the scan.
   procedure Test_Compose_Identity_Non_ASCII_Params (T : in out Compose_Identity_Test);

   --  A callback sees the raw template unless it calls Compose_Identity.
   procedure Test_Compose_Identity_Is_Opt_In (T : in out Compose_Identity_Test);

   --  Returns the suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Compose_Identity_Tests;
