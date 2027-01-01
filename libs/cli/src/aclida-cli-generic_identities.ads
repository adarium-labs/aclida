-------------------------------------------------------------------------------
--  Aclida.CLI.Generic_Identities - Identity Issuer, Generic Over Its Limit
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Generic_Identities
--
--  Purpose: The issuer of Aclida.CLI.Identities (ADR-0044 § 2), generic over
--           the last identity it delivers. The framework's issuer is the
--           library-level instance Aclida.CLI.Identities (limit
--           2 ** 63 - 1); a test instantiates a small limit to reach
--           exhaustion.
--
--  Responsibilities:
--    * Define Root_Identity, NO_IDENTITY and MAX_IDENTITY of the instance.
--    * Issue identities strictly increasing from 1, never wrapping.
--
--  Design Notes:
--    * The issuer's state is declared in the package body, so no other unit,
--      a child unit included, can read or write it: an identity of an
--      instance is never delivered twice.
--    * Each instance has its own Root_Identity type and its own state.
--    * Exhaustion is a contract, not an overflow path: Issue requires
--      Last_Issued < MAX_IDENTITY. A SPARK client discharges it from the
--      Initial_Condition and the Post of Issue; a client built with
--      assertions enabled (-gnata) gets Assertion_Error with
--      EXHAUSTED_MESSAGE, never a reused identity.
--    * Last_Issued is ghost: no program branches on the issuer's state.
--
--  External Effects: Issue updates the state Issuer_State of the instance.
--  Thread Safety: Single task. A root is declared and run in one task
--                 (ADR-0044 § 1.5); the issuer state is not protected.
--  SPARK Status: Verified per instance (SPARK_Mode On, 0 unproved checks)

with Ada.Assertions;

generic
   --  The last identity the instance delivers: a value of at least 1 known
   --  at compile time (a static expression). Any other actual (0, a negative
   --  value, a value computed at run time) makes the instance illegal: see
   --  the Compile_Time_Error pragma below and the range of MAX_IDENTITY.
   Last_Identity : Long_Long_Integer;
package Aclida.CLI.Generic_Identities with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State    => Issuer_State,
    Initializes       => Issuer_State,
    Initial_Condition => Last_Issued = NO_IDENTITY
is

   --  Rejects at compile time an instance whose Last_Identity is below 1 or
   --  not known at compile time: the compiler reports an error when the condition is True
   --  and when it is not known at compile time, so an issuer that can never
   --  issue (0) or whose elaboration would raise (negative) is not built.
   --  GNATprove takes the condition as False, which the compiler guarantees.
   pragma
     Compile_Time_Error
       (Last_Identity < 1, "Generic_Identities: Last_Identity must be known at compile time and at least 1");

   --  The identity of a root; 0 is reserved for "no identity".
   type Root_Identity is range 0 .. 2**63 - 1;

   --  The last identity the issuer can deliver, at least 1. The range is a
   --  second rejection of a static actual below 1, raised by the compiler's
   --  front end also when GNATprove analyses the instance.
   MAX_IDENTITY : constant Root_Identity range 1 .. Root_Identity'Last := Root_Identity (Last_Identity);

   --  The identity of a root that is not live, and of the issuer before the
   --  first Issue.
   NO_IDENTITY : constant Root_Identity := 0;

   --  The message of the precondition of Issue (Assertion_Error under -gnata).
   EXHAUSTED_MESSAGE : constant String := "Identities.Issue: the root identities are exhausted (MAX_IDENTITY issued)";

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
     Pre    => (Last_Issued < MAX_IDENTITY or else raise Ada.Assertions.Assertion_Error with EXHAUSTED_MESSAGE),
     --@covers llr_4_handler_captured_arg_access.8
     Post   => Last_Issued = Last_Issued'Old + 1 and then Id = Last_Issued;

end Aclida.CLI.Generic_Identities;
