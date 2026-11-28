--  KI-051 spike: a SPARK client of Ki051.Roots. GNATprove proves every
--  precondition (handle membership included) and the absence of leaks at the
--  end of the scope of both roots.
with Ki051.Roots;

package Ki051.Scenario
  with SPARK_Mode, Always_Terminates
is

   --  Builds two roots, simulates a parse on the first, reads it through the
   --  captured handles, destroys both. Verbose_Set, Force_Set, Output_Set and
   --  Rules_Ok are what the handler of the first root read.
   procedure Run (Verbose_Set, Force_Set, Output_Set, Rules_Ok : out Boolean)
   with Global => (In_Out => Roots.Identity_State);

end Ki051.Scenario;
