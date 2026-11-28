package body K2.Typed_Integers
  with SPARK_Mode
is

   procedure Add_Option
     (Root   : in out Roots.Root_Command;
      Owner  : Roots.Command_Handle;
      Name   : String_Type;
      Option : out Option_Handle) is
   begin
      Roots.Insert_Argument
        (Root, Owner, Integer_Option'(Name => Name, Owner => 0, Default => T'First), SLOT_DESCRIPTOR, Option.Ref);
   end Add_Option;

   function Has_Value (Values : Arena; Option : Option_Handle) return Boolean
   is (Is_Present (Values, Option.Ref));

   function Get_Value (Values : Arena; Option : Option_Handle) return T
   is (T (Number_Of (Values, Option.Ref)));

end K2.Typed_Integers;
