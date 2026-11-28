--  B-CB-2, the driver of a run (ADR-0042 § 4, E-pull). Its body is
--  SPARK_Mode Off and trusted: it executes the action the proved core
--  requested (K2.Roots.Prepare_Run), calls the dispatch B-CB-1
--  (K2.Roots.Invoke_Handler) for Call_Handler, and reports the actual outcome
--  to the core (K2.Roots.Run_Status). It is the only caller of the dispatch.
--  Its effect on user code is declared (World) and propagates to its callers.
--  Run is a function with side effects (oracle e), the public entry of a run.
with K2.Arenas; use K2.Arenas;
with K2.Handlers; use K2.Handlers;
with K2.Roots;
with K2.User_Code;

package K2.Run_Driver
  with SPARK_Mode
is

   function Run
     (Root : in out Roots.Root_Command; Tokens : Token_List; Context : in out Execution_Context) return Exit_Code
   with
     Side_Effects,
     Global => (In_Out => K2.User_Code.World),
     Pre    => Roots.Is_Live (Root),
     Post   =>
       Roots.Is_Live (Root)
       and then Roots.Command_Count (Root) = Roots.Command_Count (Root)'Old
       and then Roots.Values_View (Root) = Roots.Values_View (Root)'Old;

end K2.Run_Driver;
