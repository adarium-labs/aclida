--  KI-051 spike, GNATprove crash probe (a): Free of a plain record holding a String_Type.
with String_Types; use String_Types;

package Ki051.Probe_A
  with SPARK_Mode, Always_Terminates
is
   pragma Warnings (Off, "use clause for package ""String_Types"" has no effect");
   type Item is record
      Text : String_Type;
   end record;
   type Item_Ptr is access Item;

   procedure Free (Ptr : in out Item_Ptr)
   with Global => null, Post => Ptr = null;
end Ki051.Probe_A;
