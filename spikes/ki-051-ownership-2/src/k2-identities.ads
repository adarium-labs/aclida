--  Oracle a: the identity of a root is never issued twice.
--
--  Identities grow strictly from 1 and never wrap. Exhaustion is a contract
--  transition, not an overflow path: Issue requires Last_Issued < MAX_IDENTITY,
--  a SPARK client discharges it from Initial_Condition and the Post of
--  Issue (monotonicity), and a non-SPARK client gets Assertion_Error under
--  -gnata (Constraint_Error on the range check otherwise), never a reused
--  identity. Single task: declaration and Run happen in one task (the
--  framework already holds process-wide run state, LLR "run in progress").
package K2.Identities
  with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State    => Issuer_State,
    Initializes       => Issuer_State,
    Initial_Condition => Last_Issued = NO_IDENTITY
is

   MAX_IDENTITY : constant := 2 ** 63 - 1;

   type Root_Identity is range 0 .. MAX_IDENTITY;

   NO_IDENTITY : constant Root_Identity := 0;

   --  The last identity issued (NO_IDENTITY before the first Issue).
   function Last_Issued return Root_Identity
   with Ghost, Global => Issuer_State;

   procedure Issue (Id : out Root_Identity)
   with
     Global => (In_Out => Issuer_State),
     Pre    => Last_Issued < MAX_IDENTITY,
     Post   => Last_Issued = Last_Issued'Old + 1 and then Id = Last_Issued;

end K2.Identities;
