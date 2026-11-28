--  KI-051 spike 2 main, in SPARK. The precondition of the scenario on the
--  identity issuer is to be discharged from Initial_Condition of K2.Identities
--  (README.md, oracle a, records whether GNATprove assumes it here).
with K2.Identities; use type K2.Identities.Root_Identity;
with K2.Report;
with K2.Scenario;

procedure Ki051_Ownership2
  with SPARK_Mode, Pre => K2.Identities.Last_Issued = K2.Identities.NO_IDENTITY
is
   R : K2.Scenario.Results;
begin
   K2.Scenario.Run (R);
   K2.Report.Show (R);
   K2.Report.Runtime_Probes;
end Ki051_Ownership2;
