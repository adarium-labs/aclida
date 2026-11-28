--  The SPARK client of spike 2: every positive oracle in one proved procedure.
with K2.Arenas;
with K2.Identities; use K2.Identities;
with K2.Handlers;
with K2.User_Code;

--  Not Always_Terminates: it calls Run, which calls user code.
package K2.Scenario
  with SPARK_Mode
is

   ROOTS_IN_LOOP : constant := 32;

   type Results is record
      Serve_Status : Handlers.Exit_Code := 0;
      Port         : Arenas.Number := 0;
      Verbose      : Boolean := False;
      Bad_Status   : Handlers.Exit_Code := 0;
      After_Add    : Handlers.Exit_Code := 0;
      Capacity     : Arenas.Argument_Count := 0;
   end record;

   procedure Run (R : out Results)
   with
     Global => (In_Out => (Issuer_State, K2.User_Code.World)),
     Pre    => Last_Issued <= MAX_IDENTITY - (ROOTS_IN_LOOP + 4),
     Post   => Last_Issued <= Last_Issued'Old + (ROOTS_IN_LOOP + 4);

end K2.Scenario;
