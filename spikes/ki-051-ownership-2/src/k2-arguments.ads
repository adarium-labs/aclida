--  The open argument hierarchy (ADR-0011 shape): a class-wide tagged tree that
--  the framework and its typed generics extend (K2.Typed_Integers adds one
--  extension per instance). The arena owns every object through the
--  pool-specific Argument_Ptr, which no client can obtain.
with String_Types; use String_Types;

package K2.Arguments
  with SPARK_Mode, Always_Terminates
is

   type Abstract_Argument is abstract tagged record
      Name  : String_Type := Null_String_Value;
      Owner : Natural := 0;
   end record;

   type Flag_Argument is new Abstract_Argument with null record;

   type Argument_Ptr is access Abstract_Argument'Class;

   procedure Free (Item : in out Argument_Ptr)
   with Global => null, Depends => (Item => null, null => Item), Post => Item = null;

end K2.Arguments;
