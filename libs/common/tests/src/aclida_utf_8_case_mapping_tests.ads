-------------------------------------------------------------------------------
--  Aclida_UTF_8_Case_Mapping_Tests - Unit Tests for Aclida.UTF_8.Case_Mapping
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the case mapping of UTF-8 text and the Unicode version of its
--  tables (UCD 18.0.0).
--
--  @description
--  The expectations of anystrings' case mapping suite (ported with the unit)
--  are kept: ASCII, sharp s, dotted I, Greek, Cyrillic, supplementary planes,
--  the Final_Sigma rule and the round trip. The mappings that the tables gained
--  between UCD 15.1.0 and 18.0.0 are checked with their exact octets, including
--  two that change the byte length, and a special upper mapping. Canonical
--  sequences are mapped; ill-formed, overlong, surrogate and out-of-range
--  sequences are copied unchanged.

with AUnit.Test_Suites;

package Aclida_UTF_8_Case_Mapping_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_UTF_8_Case_Mapping_Tests;
