package body Ki051.Probe_F
  with SPARK_Mode
is

   procedure Add_Flag (Arena : in out Vector; Name : String_Type; Index : out Positive) is
   begin
      Append (Arena, Flag_Argument'(Name => Name, Present => False, Count => 0));
      Index := Last_Index (Arena);
   end Add_Flag;

   function Get_Flag (Arena : Vector; Index : Positive) return Boolean
   is (Element (Arena, Index).Present);

   procedure Record_Flag (Arena : in out Vector; Index : Positive) is
      Item : Flag_Argument := Flag_Argument (Element (Arena, Index));
   begin
      Item.Present := True;
      Replace_Element (Arena, Index, Item);
   end Record_Flag;

   procedure Destroy (Arena : in out Vector) is
   begin
      Clear (Arena);
   end Destroy;

end Ki051.Probe_F;
