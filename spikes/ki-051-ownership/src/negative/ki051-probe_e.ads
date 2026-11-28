--  KI-051 spike, GNATprove crash probe (e): a SPARK caller of probe (d) that
--  allocates, moves and frees an object holding a String_Type.
package Ki051.Probe_E
  with SPARK_Mode, Always_Terminates
is
   procedure Round_Trip
   with Global => null;
end Ki051.Probe_E;
