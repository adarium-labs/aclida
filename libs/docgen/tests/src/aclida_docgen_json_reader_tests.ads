-------------------------------------------------------------------------------
--  Aclida_Docgen_Json_Reader_Tests - Unit Tests for Aclida_Docgen.Json_Reader
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the strict schema-only dump reader (Aclida_Docgen
--  .Json_Reader) of the aclida-doc tool crate.
--
--  @description
--  Reader test groups per tech spec §10.2 group 2 (REQ-MAN-001):
--  - Nominal full-document parse of a hand-authored valid aclida-1 dump
--    (envelope echo, info block incl. x-aclida-authors, command tree with
--    options / arguments / exitCodes / env facets, registration order).
--  - Envelope gate (missing/misvalued "opencli" / "schema" markers).
--  - Tolerance policy: unknown x-aclida-* members silently tolerated;
--    unknown non-x members tolerated WITH an Unknown_Member_Warnings entry;
--    duplicate keys last-wins + warning (tech spec §3.5).
--  - Escape corpus through Read (short escapes, printable pass-through,
--    \uXXXX decode to UTF-8 bytes, surrogate-pair folding, CR
--    normalisation, escaped-literal backslash -> one backslash) per the
--    format-neutral shared core (tech spec §3.4, FUNC-MKDN-017).
--  - Malformed corpus (~12 cases): truncations, bad escapes (missing hex,
--    lone high/low surrogate), wrong-typed known members, missing envelope
--    markers, trailing garbage, raw control byte — each asserting a
--    K_Invalid_Dump Result error carrying the expected $.path fragment
--    (and a non-empty Path for every failure, §7.1).  No exceptions.
--
--  All documents are authored INSIDE this suite as plain ASCII JSON text
--  (the tool has a single string representation by design; REQ-MAN-004 / tech spec §11).

with AUnit.Test_Suites;

package Aclida_Docgen_Json_Reader_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Json_Reader_Tests;
