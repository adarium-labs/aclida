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
--    * Define Root_Identity, NO_IDENTITY and MAX_IDENTITY.
--    * Issue identities strictly increasing from 1, never wrapping.
--
--  Design Notes:
--    * Exhaustion is a contract, not an overflow path: Issue requires
--      Last_Issued < MAX_IDENTITY. A SPARK client discharges it from the
--      Initial_Condition and the Post of Issue; a client built with
--      assertions enabled (-gnata) gets Assertion_Error with the message of
--      the precondition, never a reused identity.
--    * Last_Issued is ghost: no program branches on the issuer's state.
--    * Not wired into the root yet (KI-051 sub-lot K3 does it).
--
--  External Effects: Issue updates the package state Issuer_State.
--  Thread Safety: Single task. A root is declared and run in one task
--                 (ADR-0044 § 1.5); the issuer state is not protected.
--  SPARK Status: Verified (SPARK_Mode On, 0 unproved checks)

with Ada.Assertions;

package Aclida.CLI.Identities
  with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State    => Issuer_State,
    Initializes       => Issuer_State,
    Initial_Condition => Last_Issued = NO_IDENTITY
is

   --  The last identity the issuer can deliver.
   MAX_IDENTITY : constant := 2**63 - 1;

   --  The identity of a root; 0 is reserved for "no identity".
   type Root_Identity is range 0 .. MAX_IDENTITY;

   --  The identity of a root that is not live, and of the issuer before the
   --  first Issue.
   NO_IDENTITY : constant Root_Identity := 0;

   --  The last identity issued (NO_IDENTITY before the first Issue).
   --
   --  @return The identity delivered by the last call of Issue
   function Last_Issued return Root_Identity
   with Ghost, Global => Issuer_State;

   --  Issues a fresh identity: one more than the last one issued.
   --
   --  **Preconditions:**
   --    - The issuer is not exhausted (Last_Issued < MAX_IDENTITY).
   --
   --  **Postconditions:**
   --    - Last_Issued grows by one and Id is the new Last_Issued, so no
   --      identity is ever delivered twice.
   --
   --  @param Id The identity issued, never NO_IDENTITY
   procedure Issue (Id : out Root_Identity)
   with
     Global => (In_Out => Issuer_State),
     Pre    =>
       (Last_Issued < MAX_IDENTITY
        or else raise Ada.Assertions.Assertion_Error
                  with "Identities.Issue: the root identities are exhausted (MAX_IDENTITY issued)"),
     Post   => Last_Issued = Last_Issued'Old + 1 and then Id = Last_Issued;

private

   --  The issuer's state. Declared in the private part (not in the body) so
   --  that a test child can drive the issuer to exhaustion.
   Last : Root_Identity := NO_IDENTITY
   with Part_Of => Issuer_State;

   function Last_Issued return Root_Identity
   is (Last);

end Aclida.CLI.Identities;
