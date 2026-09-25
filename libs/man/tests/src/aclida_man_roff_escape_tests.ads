-------------------------------------------------------------------------------
--  Aclida_Man_Roff_Escape_Tests - Unit Tests for Aclida_Man.Roff_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the two exactly-once escaping passes of aclida-man
--  (Aclida_Man.Roff_Escape).
--
--  @description
--  Reader-side pass (Protect_String + Has_Well_Formed_Escapes, tech spec
--  §3.3 translation table) and render-side pass (Escape_Line universal
--  hyphen rule + Guard_Line_Start, §3.4), plus the Is_Pure_ASCII purity
--  predicate backing REQ-MAN-004 — tech spec §10.2 group 3:
--  - Protect_String: short escapes (LF/HT, CR normalised), \"\/\\,
--    \uXXXX printable pass-through, \uXXXX<0x20/\u007F -> \[uXXXX],
--    non-ASCII BMP \[u00e9] (case-preserved), surrogate-pair folding to
--    one \[u1f600], raw printable pass-through, composition safety.
--  - Has_Well_Formed_Escapes: lowercase-hex discipline, lone high /
--    leading low surrogates rejected (REQ-MAN-001).
--  - Escape_Line: EVERY '-' -> '\-' (universal FUNC-MAN-013 rule),
--    backslashes untouched, NOT idempotent (composition rule).
--  - Guard_Line_Start: '.'/' lines get \&; protected-escape heads do not.
--  - Is_Pure_ASCII: printable + LF + HT only (REQ-MAN-004 byte contract).

with AUnit.Test_Suites;

package Aclida_Man_Roff_Escape_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Man_Roff_Escape_Tests;
