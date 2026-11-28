--  ADR-0042 § 1-2: everything user code (a handler) may read or write, as one
--  External abstract state. A SPARK subprogram that calls user code, or calls
--  a subprogram that does, declares Global => (In_Out => K2.User_Code.World);
--  the effect propagates to every caller (here: K2.Run_Driver, K2.Scenario,
--  K2.Report, the main). Trusted premise of boundary B-CB-1: a handler affects
--  only its parameters and World.
package K2.User_Code
  with SPARK_Mode, Abstract_State => (World with External)
is
end K2.User_Code;
