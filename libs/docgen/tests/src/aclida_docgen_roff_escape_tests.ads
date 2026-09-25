-------------------------------------------------------------------------------
--  Aclida_Docgen_Roff_Escape_Tests - Unit Tests for Aclida_Docgen.Roff_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the render-side ROFF protection pass of aclida-doc
--  (Aclida_Docgen.Roff_Escape).
--
--  @description
--  Tech spec section 10.2 group 3 / section 3.4.  Model text is format-neutral
--  decoded UTF-8 (section 3.2), so the inputs below are UTF-8 byte sequences
--  and the outputs are the man golden form:
--  - Protect_Output_Line: ASCII 0x20..0x7E literal except '\' -> "\\" and
--    '-' -> "\-"; LF/HT structural; 0x7F/other C0 controls -> "\[uXXXX]"
--    (4-digit zero-padded); non-ASCII BMP -> "\[uXXXX]" (4-digit); astral ->
--    "\[uXXXXX]" (minimal width); the '.'/''' line-start guard is applied as
--    the last step (composed order, exactly-once);
--  - Guard_Line_Start: the groff control-character guard;
--  - Is_Pure_ASCII: printable + LF + HT only (REQ-MAN-004 byte contract).
--
--  The reader-side Protect_String / Has_Well_Formed_Escapes surface is gone
--  (JSON escapes are decoded to UTF-8 in Aclida_Docgen.Json_Reader); its
--  escape-inventory assertions now live in Aclida_Docgen_Json_Reader_Tests.

with AUnit.Test_Suites;

package Aclida_Docgen_Roff_Escape_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Roff_Escape_Tests;
