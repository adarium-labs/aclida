-------------------------------------------------------------------------------
--  Aclida_Root_Lifecycle_Tests - Life cycle of a limited root command (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Root_Lifecycle_Tests
--
--  Purpose: Unit tests of the life cycle of Aclida.CLI.Commands.Root_Command
--           (ADR-0044 § 1, § 2, § 4; KI-051 sub-lot K3 S1), run with
--           assertions enabled (-gnata): a declared root is not live and is
--           reclaimed; Initialize makes it live under the identity the issuer
--           delivered and gives it its main command; Destroy is total and
--           reclaims; a re-initialized root has a strictly greater identity
--           and rejects the handles of its previous life and of another root;
--           a root created by New_Root_Command is live and not reclaimed, and
--           can be destroyed and initialized again.
--
--  Requirements Coverage: none yet. Each test carries a "K3:" comment naming
--                         the backlog requirement it will cover; they are
--                         promoted in sub-lot S4.
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Root_Lifecycle_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Root_Lifecycle_Tests;
