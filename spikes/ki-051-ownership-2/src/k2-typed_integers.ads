--  Oracle c: a typed argument family, open to any number of instances (the
--  shape of libs/cli Aclida.CLI.Types.Constrained.Integers). Each instance
--  extends the class-wide hierarchy with its own Integer_Option and has its own
--  Option_Handle type: a handle of one instance cannot be passed to another
--  (compile-time). Ownership of a handle is "the slot's descriptor is this
--  instance's" (Integer_Family, T'First, T'Last): it is preserved by every
--  declaration (Extends) and every run, and it is what makes the conversion to
--  T provable.
with String_Types; use String_Types;
with K2.Arguments;
with K2.Arenas; use K2.Arenas;
with K2.Roots;

generic
   type T is range <>;
package K2.Typed_Integers
  with SPARK_Mode, Always_Terminates
is

   type Integer_Option is new Arguments.Abstract_Argument with record
      Default : T := T'First;
   end record;

   type Option_Handle is private;

   SLOT_DESCRIPTOR : constant Descriptor := (Kind => Integer_Family, Lo => Number (T'First), Hi => Number (T'Last));

   function Ref_Of (Option : Option_Handle) return Slot_Ref
   with Ghost, Global => null;

   function Owns (View : Decl_View; Option : Option_Handle) return Boolean
   is (Refers (View, Ref_Of (Option)) and then View.Descs (Index_Of (Ref_Of (Option))) = SLOT_DESCRIPTOR)
   with Ghost;

   procedure Add_Option
     (Root   : in out Roots.Root_Command;
      Owner  : Roots.Command_Handle;
      Name   : String_Type;
      Option : out Option_Handle)
   with
     Global => null,
     Pre    => Roots.Owns (Root, Owner) and then Roots.Values_View (Root).Count < MAX_ARGUMENTS,
     Post   =>
       Roots.Is_Live (Root)
       and then Roots.Command_Count (Root) = Roots.Command_Count (Root)'Old
       and then Extends (Roots.Values_View (Root), Roots.Values_View (Root)'Old)
       and then Roots.Values_View (Root).Count = Roots.Values_View (Root)'Old.Count + 1
       and then (if Roots.Bindings_Valid (Root)'Old then Roots.Bindings_Valid (Root))
       and then Owns (Roots.Values_View (Root), Option);

   function Has_Value (Values : Arena; Option : Option_Handle) return Boolean
   with Global => null, Pre => Is_Valid (Values) and then Owns (View (Values), Option);

   function Get_Value (Values : Arena; Option : Option_Handle) return T
   with
     Global => null,
     Pre    => Is_Valid (Values) and then Owns (View (Values), Option) and then Has_Value (Values, Option);

private

   type Option_Handle is record
      Ref : Slot_Ref;
   end record;

   function Ref_Of (Option : Option_Handle) return Slot_Ref
   is (Option.Ref);

end K2.Typed_Integers;
