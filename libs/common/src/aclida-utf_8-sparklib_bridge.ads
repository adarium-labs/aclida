-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The only Aclida unit that names the vendored SPARKlib UTF-8 package.
--
--  @description
--  Lemma_Equivalent_To_SPARKlib proves that Aclida's predicate
--  Is_Well_Formed has the same meaning as SPARKlib's Is_Valid_UTF_8, so that
--  Aclida operations built on SPARKlib (none yet; planned in lot U2) can call
--  SPARKlib operations, whose preconditions are stated with Is_Valid_UTF_8,
--  on a UTF_8_String and return their results as UTF_8_String (ADR-0045
--  section 2).
--
--  The proof uses only the public contracts of the vendored package: its
--  cursors (First, Has_Element, Next) and Validate. Replacing the vendored
--  copy by a released sparklib changes this unit and nothing a client sees
--  (ADR-0045 section 8, option L3).

with Aclida.UTF_8.Vendored_SPARKlib.Unicode.UTF_8;

private package Aclida.UTF_8.SPARKlib_Bridge
  with SPARK_Mode, Always_Terminates
is

   package SPARKlib_UTF_8 renames Aclida.UTF_8.Vendored_SPARKlib.Unicode.UTF_8;

   procedure Lemma_Equivalent_To_SPARKlib (S : String)
   with Ghost => Static, Global => null, Post => Is_Well_Formed (S) = SPARKlib_UTF_8.Is_Valid_UTF_8 (S);

end Aclida.UTF_8.SPARKlib_Bridge;
