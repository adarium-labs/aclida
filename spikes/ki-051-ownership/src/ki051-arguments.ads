--  KI-051 spike: the argument hierarchy, in the shape of libs/cli (ADR-0011):
--  a class-wide tagged tree whose leaves carry their parsed state. The typed
--  generics of libs/cli (Constrained.Integers, ...) extend it the same way.
--
--  Argument_Ptr is pool-specific: only the root's arena holds values of it,
--  so every argument has exactly one owner and Free can reclaim it.
with String_Types; use String_Types;

package Ki051.Arguments
  with SPARK_Mode, Always_Terminates
is

   type Abstract_Argument is abstract tagged record
      Name    : String_Type;
      Present : Boolean := False;
   end record;

   type Flag_Argument is new Abstract_Argument with record
      Count : Natural := 0;
   end record;

   type Value_Argument is new Abstract_Argument with record
      Value : String_Type;
   end record;

   type Argument_Ptr is access Abstract_Argument'Class;

   procedure Free (Item : in out Argument_Ptr)
   with Global => null, Depends => (Item => null, null => Item), Post => Item = null;

end Ki051.Arguments;
