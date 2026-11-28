with Ada.Unchecked_Deallocation;

package body K2.Roots
  with SPARK_Mode
is

   procedure Invoke (Binding : Abstract_Binding; Values : Arena; Context : in out Execution_Context) is
      pragma Unreferenced (Binding, Values, Context);
   begin
      null;
   end Invoke;

   procedure Free_Binding is new Ada.Unchecked_Deallocation (Abstract_Binding'Class, Binding_Ptr);

   procedure Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle) is
      Id : Root_Identity;
   begin
      Issue (Id);
      Arenas.Open (Root.Arena, Id);
      Root.Commands (Command_Index'First) := (Name => Name, Parent => 0);
      Root.Command_Count := 1;
      Main := (Identity => Id, Index => Command_Index'First);
   end Initialize;

   procedure Destroy (Root : in out Root_Command) is
   begin
      Arenas.Clear (Root.Arena);
      for C in Command_Index loop
         Free_Binding (Root.Bindings (C));
         pragma Loop_Invariant (for all J in Command_Index'First .. C => Root.Bindings (J) = null);
         pragma Loop_Invariant (Is_Valid (Root.Arena) and then Arenas.Is_Reclaimed (Root.Arena));
         pragma Loop_Invariant (View (Root.Arena).Identity = NO_IDENTITY);
      end loop;
      Root.Command_Count := 0;
   end Destroy;

   procedure Add_Subcommand
     (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type; Child : out Command_Handle) is
   begin
      Root.Command_Count := Root.Command_Count + 1;
      Root.Commands (Root.Command_Count) := (Name => Name, Parent => Parent.Index);
      Child := (Identity => Arenas.Identity (Root.Arena), Index => Root.Command_Count);
   end Add_Subcommand;

   procedure Insert_Argument
     (Root  : in out Root_Command;
      Owner : Command_Handle;
      Item  : Arguments.Abstract_Argument'Class;
      Desc  : Descriptor;
      Ref   : out Slot_Ref)
   is
      pragma Unreferenced (Owner);
   begin
      Arenas.Insert (Root.Arena, Item, Desc, Ref);
   end Insert_Argument;

   procedure Add_Flag (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Flag : out Flag_Handle)
   is
   begin
      Insert_Argument
        (Root,
         Owner,
         Arguments.Flag_Argument'(Name => Name, Owner => Owner.Index),
         (Kind => Flag_Family, Lo => 0, Hi => 0),
         Flag.Ref);
   end Add_Flag;

   function Get_Flag (Root : Root_Command; Flag : Flag_Handle) return Boolean
   is (Arenas.Get_Flag (Root.Arena, Flag));

   --  The command named Name, or 0.
   function Command_Named (Root : Root_Command; Name : String_Type) return Command_Count_Type
   with Global => null, Post => Command_Named'Result <= Root.Command_Count;

   function Command_Named (Root : Root_Command; Name : String_Type) return Command_Count_Type is
   begin
      for C in 1 .. Root.Command_Count loop
         if Root.Commands (C).Name = Name then
            return C;
         end if;
      end loop;
      return 0;
   end Command_Named;

   function Run (Root : in out Root_Command; Tokens : Token_List; Context : in out Execution_Context) return Exit_Code
   is
      Entry_View : constant Decl_View := View (Root.Arena)
      with Ghost;
      Selected   : Command_Index := Command_Index'First;
      Accepted   : Boolean := True;
      Status     : Exit_Code := 0;
   begin
      Arenas.Reset_Values (Root.Arena);
      for I in Tokens'Range loop
         declare
            Named : constant Command_Count_Type := Command_Named (Root, Tokens (I).Name);
         begin
            if Named /= 0 then
               Selected := Named;
            else
               Arenas.Record_Token (Root.Arena, Tokens (I), Accepted);
            end if;
         end;
         pragma Loop_Invariant (Is_Live (Root) and then View (Root.Arena) = Entry_View);
         pragma Loop_Invariant (Root.Command_Count = Root.Command_Count'Loop_Entry);
         pragma Loop_Invariant (Selected <= Root.Command_Count);
         exit when not Accepted;
      end loop;
      if not Accepted then
         Status := PARSE_ERROR;
      elsif Root.Bindings (Selected) /= null then
         Invoke (Root.Bindings (Selected).all, Root.Arena, Context);
         Status := Context.Status;
      end if;
      return Status;
   end Run;

end K2.Roots;
