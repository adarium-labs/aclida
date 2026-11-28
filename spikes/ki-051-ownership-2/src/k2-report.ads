--  Output of the spike main, and the run-time probes (-gnata): a stale handle
--  after Destroy, and an old handle after a re-initialization at the same
--  place, are precondition failures (Assertion_Error), never dangling reads.
--  The body is SPARK_Mode Off (Text_IO, exception handlers).
with K2.Identities; use K2.Identities;
with K2.Scenario;

package K2.Report
  with SPARK_Mode, Abstract_State => Console, Initializes => Console
is

   procedure Show (R : K2.Scenario.Results)
   with Global => (In_Out => Console);

   procedure Runtime_Probes
   with
     Global => (In_Out => (Console, Issuer_State)),
     Pre    => Last_Issued <= MAX_IDENTITY - 4;

end K2.Report;
