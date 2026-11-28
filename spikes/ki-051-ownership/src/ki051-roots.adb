package body Ki051.Roots
  with SPARK_Mode, Refined_State => (Identity_State => Last)
is

   Last : Root_Identity := NO_IDENTITY;

   function Last_Issued return Root_Identity
   is (Last)
   with Refined_Global => Last;

   procedure Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle) is
   begin
      Last := Successor (Last);
      Root.Identity := Last;
      Root.Commands (Command_Index'First) := (Name => Name, Parent => 0);
      Root.Command_Count := 1;
      Root.Owners := [others => 0];
      Root.Arg_Count := 0;
      Root.Rule_Count := 0;
      Main := (Identity => Last, Index => Command_Index'First);
   end Initialize;

   procedure Destroy (Root : in out Root_Command) is
   begin
      for I in Argument_Index loop
         Arguments.Free (Root.Arguments (I));
         pragma Loop_Invariant (for all J in Argument_Index'First .. I => Root.Arguments (J) = null);
      end loop;
      for I in Rule_Index loop
         Conditions.Destroy (Root.Rules (I));
         pragma Loop_Invariant (for all J in Rule_Index'First .. I => Root.Rules (J) = null);
         pragma Loop_Invariant (for all J in Argument_Index => Root.Arguments (J) = null);
      end loop;
      Root.Identity := NO_IDENTITY;
      Root.Command_Count := 0;
      Root.Arg_Count := 0;
      Root.Rule_Count := 0;
   end Destroy;

   procedure Add_Subcommand
     (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type; Child : out Command_Handle) is
   begin
      Root.Command_Count := Root.Command_Count + 1;
      Root.Commands (Root.Command_Count) := (Name => Name, Parent => Parent.Index);
      Child := (Identity => Root.Identity, Index => Root.Command_Count);
   end Add_Subcommand;

   procedure Add_Flag (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Flag : out Flag_Handle)
   is
   begin
      Root.Arg_Count := Root.Arg_Count + 1;
      Root.Arguments (Root.Arg_Count) := new Arguments.Flag_Argument'(Name => Name, Present => False, Count => 0);
      Root.Owners (Root.Arg_Count) := Owner.Index;
      Flag := (Identity => Root.Identity, Index => Root.Arg_Count);
   end Add_Flag;

   procedure Add_Value
     (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Value : out Value_Handle) is
   begin
      Root.Arg_Count := Root.Arg_Count + 1;
      Root.Arguments (Root.Arg_Count) :=
        new Arguments.Value_Argument'(Name => Name, Present => False, Value => Null_String_Value);
      Root.Owners (Root.Arg_Count) := Owner.Index;
      Value := (Identity => Root.Identity, Index => Root.Arg_Count);
   end Add_Value;

   function Present (Root : Root_Command; Flag : Flag_Handle) return Conditions.Condition_Ptr is
      pragma Unreferenced (Root);
   begin
      return Conditions.New_Present (Flag.Index);
   end Present;

   function Present (Root : Root_Command; Value : Value_Handle) return Conditions.Condition_Ptr is
      pragma Unreferenced (Root);
   begin
      return Conditions.New_Present (Value.Index);
   end Present;

   procedure Add_Rule (Root : in out Root_Command; Rule : in out Conditions.Condition_Ptr) is
   begin
      Root.Rule_Count := Root.Rule_Count + 1;
      Root.Rules (Root.Rule_Count) := Rule;
      Rule := null;
   end Add_Rule;

   procedure Record_Flag (Root : in out Root_Command; Flag : Flag_Handle) is
   begin
      Arguments.Flag_Argument (Root.Arguments (Flag.Index).all).Present := True;
      Arguments.Flag_Argument (Root.Arguments (Flag.Index).all).Count :=
        Arguments.Flag_Argument (Root.Arguments (Flag.Index).all).Count + 1;
   end Record_Flag;

   procedure Record_Value (Root : in out Root_Command; Value : Value_Handle; Text : String_Type) is
   begin
      Arguments.Value_Argument (Root.Arguments (Value.Index).all).Present := True;
      Arguments.Value_Argument (Root.Arguments (Value.Index).all).Value := Text;
   end Record_Value;

   function Rules_Hold (Root : Root_Command) return Boolean is
      Presence : Conditions.Presence_Array := [others => False];
   begin
      for I in 1 .. Root.Arg_Count loop
         Presence (I) := Root.Arguments (I).Present;
      end loop;
      for I in 1 .. Root.Rule_Count loop
         if not Conditions.Evaluate (Root.Rules (I), Presence) then
            return False;
         end if;
      end loop;
      return True;
   end Rules_Hold;

end Ki051.Roots;
