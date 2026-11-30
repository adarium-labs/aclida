-------------------------------------------------------------------------------
--  Aclida_Argument_Arena_Tests - Identities and argument arena (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Argument_Arena_Tests
--
--  Purpose: Unit tests of Aclida.CLI.Identities and Aclida.CLI.Argument_Arena
--           (ADR-0044 § 2, § 3, § 4; KI-051 sub-lot K2), run with assertions
--           enabled (-gnata): identities strictly increasing, an exhausted
--           issuer, the growth of the table (INITIAL_SLOTS, then doubling,
--           capped by MAX_ARGUMENTS), membership kept across growth, a stale
--           reference after re-initialization, a foreign reference, and the
--           value state of each family (flag, integer, enumeration position,
--           string, multi-occurrence lists).
--
--  Requirements Coverage: none. The units are not wired into the root yet;
--                         their statements are traced when the root uses
--                         them (KI-051 sub-lots K3, K4).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Argument_Arena_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Argument_Arena_Tests;
