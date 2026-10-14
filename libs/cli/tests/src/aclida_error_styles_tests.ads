-------------------------------------------------------------------------------
--  Aclida_Error_Styles_Tests - Standalone error palette (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Error_Styles_Tests
--
--  Purpose:
--    Verify the standalone error formatter's Error_Styles palette: its
--    defaults, its byte-identical default rendering, its per-role reach and
--    the fixed error msgids.
--
--  Responsibilities:
--    * Verify Default_Error_Styles (llr_19_config.14)
--    * Verify Format_Error_Color reads no process-global style value
--    * Verify each Error_Styles role styles its element
--    * Verify the error msgids are the fixed published ones
--      (llr_19_config.7)
--    * Verify a callback can rename an error msgid (llr_16_i18n.7)
--    * Verify the record stays within 8 KiB

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Error_Styles_Tests is

   --  Test fixture.
   type Error_Styles_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Verifies the four default error roles.
   procedure Test_Default_Error_Styles_Values (T : in out Error_Styles_Test);

   --  Verifies the default palette reproduces the uncoloured text.
   procedure Test_Error_Styles_Default_Byte_Identical (T : in out Error_Styles_Test);

   --  Verifies each role styles its element.
   procedure Test_Error_Styles_Parameter (T : in out Error_Styles_Test);

   --  Verifies Format_Suggestions takes the palette.
   procedure Test_Format_Suggestions_Styles_Parameter (T : in out Error_Styles_Test);

   --  Verifies the error factories use the fixed published msgids.
   procedure Test_Error_Msgids_Are_Fixed (T : in out Error_Styles_Test);

   --  Verifies a callback can rename an error msgid via Compose_Identity.
   procedure Test_Override_Callback_Renames_Error (T : in out Error_Styles_Test);

   --  Verifies the Error_Styles record stays within 8 KiB.
   procedure Test_Error_Styles_Size (T : in out Error_Styles_Test);

   --  Returns the suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Error_Styles_Tests;
