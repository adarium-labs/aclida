-------------------------------------------------------------------------------
--  Aclida_Utf8_Argv_Tests - Non-ASCII argv values through the Run pipeline
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Utf8_Argv_Tests
--
--  Purpose: AUnit regression suite for non-ASCII argv values dispatched
--           through Root_Command.Run: an option value, an attached
--           "--opt=value" value and a positional after "--" must reach the
--           captured handle as the SAME code points on every anystrings
--           backend.  Guards the former Tokenize_Args UTF-8 byte round-trip
--           (To_String_Type re-read the bytes as Latin-1 on the wide
--           backends, double-encoding every non-ASCII argument).
--
--  Requirements Coverage:
--    * FUNC-CMD-011 - Root command entry point (explicit-argv Run seam).
--      @relation(FUNC-CMD-011)

with AUnit.Test_Suites;

package Aclida_Utf8_Argv_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Utf8_Argv_Tests;
