-------------------------------------------------------------------------------
--  Aclida.CLI.Identities - Root Identity Issuer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Identities
--
--  Purpose: Issues the identity of a root command. An identity is never
--           issued twice, so a handle captured from one root, or from an
--           earlier life of the same root object, never matches another
--           (ADR-0044 § 2).
--
--  Responsibilities:
--    * Root_Identity (0 .. 2 ** 63 - 1), NO_IDENTITY = 0,
--      MAX_IDENTITY = Root_Identity'Last.
--    * Issue with Pre Last_Issued < MAX_IDENTITY (EXHAUSTED_MESSAGE under
--      -gnata) and Post Last_Issued = Last_Issued'Old + 1 and then
--      Id = Last_Issued; Initial_Condition Last_Issued = NO_IDENTITY;
--      the ghost Last_Issued; the state Issuer_State.
--
--  Design Notes:
--    * The library-level instance of Aclida.CLI.Generic_Identities with the
--      limit 2 ** 63 - 1. Its state is in the generic's body, out of reach
--      of every other unit (child units included).
--    * Not wired into the root yet (KI-051 sub-lot K3 does it).
--
--  External Effects: Issue updates the package state Issuer_State.
--  Thread Safety: Single task. A root is declared and run in one task
--                 (ADR-0044 § 1.5); the issuer state is not protected.
--  SPARK Status: Verified (SPARK_Mode On, 0 unproved checks)

pragma SPARK_Mode (On);

with Aclida.CLI.Generic_Identities;

package Aclida.CLI.Identities is new Aclida.CLI.Generic_Identities (Last_Identity => 2**63 - 1);
