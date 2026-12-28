-------------------------------------------------------------------------------
--  Aclida.CLI.Argument_Arena - Owning Table of the Argument Objects (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Unchecked_Deallocation;

package body Aclida.CLI.Argument_Arena
  with SPARK_Mode
is

   --  As in the spec: the 'Old and 'Loop_Entry prefixes after "and then"
   --  are legal at entry (the precondition holds there).
   pragma Unevaluated_Use_Of_Old (Allow);

   --  Deallocation of one argument object.
   procedure Free_Argument is new
     Ada.Unchecked_Deallocation (Aclida.CLI.Arguments.Abstract_Argument'Class, Argument_Ptr);

   --  Deallocation of a table: GNATprove checks that every owning slot is
   --  null, so a table is never freed with an argument object in it.
   procedure Free_Table is new Ada.Unchecked_Deallocation (Slot_Array, Slot_Array_Ptr);

   --  The value state of a slot with no value.
   function Empty_Value return Value_Record
   is ((State   => Aclida.CLI.Value_State.Absent,
        Source  => Aclida.CLI.Value_Source.Unset,
        Numbers => Number_Vectors.Empty_Vector,
        Texts   => Text_Vectors.Empty_Vector,
        Raws    => Raw_Vectors.Empty_Vector))
   with
     Post =>
       Number_Vectors.Length (Empty_Value'Result.Numbers) = 0
       and then Text_Vectors.Length (Empty_Value'Result.Texts) = 0
       and then Raw_Vectors.Length (Empty_Value'Result.Raws) = 0
       and then Empty_Value'Result.State = Aclida.CLI.Value_State.Absent
       and then Empty_Value'Result.Source = Aclida.CLI.Value_Source.Unset;

   ---------------
   -- Move_Slot --
   ---------------

   --  Moves the object, the descriptor and the values of From into the
   --  empty To.
   procedure Move_Slot (From, To : in out Slot)
   with
     Global => null,
     Pre    => To.Item = null,
     Post   =>
       From.Item = null
       and then To.Slot_Descriptor = From.Slot_Descriptor'Old
       and then To.Value = From.Value'Old
       and then (To.Item /= null) = Boolean'(From.Item /= null)'Old;

   procedure Move_Slot (From, To : in out Slot) is
   begin
      To.Slot_Descriptor := From.Slot_Descriptor;
      To.Value := From.Value;
      To.Item := From.Item;
      From.Item := null;
   end Move_Slot;

   ----------
   -- Grow --
   ----------

   --  Makes room for one more slot: allocates the first table, or a table of
   --  Next_Capacity slots for a full one, moving every slot, then frees the
   --  old table.
   procedure Grow (Values : in out Arena)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then Values.Count < MAX_ARGUMENTS
       and then (Values.Table = null or else Values.Count = Values.Table'Last),
     Post   =>
       Is_Valid (Values)
       and then View (Values) = View (Values)'Old
       and then Values.Table /= null
       and then Values.Count < Values.Table'Last
       and then Capacity (Values) = Next_Capacity (Capacity (Values)'Old);

   procedure Grow (Values : in out Arena) is
      Old_Length : constant Argument_Count := Capacity (Values);
      New_Length : constant Argument_Count := Next_Capacity (Old_Length);
      Before     : constant Decl_View := View (Values)
      with Ghost;
      --  Variable, not constant: its slots are written and it is moved into
      --  Values (SPARK makes an owning constant deep-constant). Allocated by
      --  a statement, so the object is assigned and needs no warning waiver.
      Bigger     : Slot_Array_Ptr;
   begin
      Bigger := new Slot_Array (1 .. New_Length);
      if Values.Table /= null then
         for I in 1 .. Values.Count loop
            Move_Slot (Values.Table (I), Bigger (I));
            pragma
              Loop_Invariant
                (Values.Table /= null and then Values.Table'First = 1 and then Values.Table'Last = Old_Length);
            pragma Loop_Invariant (Bigger /= null and then Bigger'First = 1 and then Bigger'Last = New_Length);
            pragma Loop_Invariant (Values.Count = Before.Count and then Values.Identity = Before.Identity);
            pragma Loop_Invariant (for all J in 1 .. I => Values.Table (J).Item = null);
            pragma
              Loop_Invariant
                (for all J in I + 1 .. Values.Table'Last =>
                   Slot_Fits (Values.Table (J), J <= Values.Count)
                   and then Values.Table (J).Slot_Descriptor = Before.Descriptors (J));
            pragma
              Loop_Invariant
                (for all J in 1 .. I =>
                   Slot_Fits (Bigger (J), True) and then Bigger (J).Slot_Descriptor = Before.Descriptors (J));
            pragma Loop_Invariant (for all J in I + 1 .. Bigger'Last => Slot_Fits (Bigger (J), False));
         end loop;
         Free_Table (Values.Table);
      end if;
      Values.Table := Bigger;
   end Grow;

   ----------
   -- Open --
   ----------

   procedure Open (Values : in out Arena) is
      Id : Root_Identity;
   begin
      Issue (Id);
      Values.Identity := Id;
      Values.Count := 0;
   end Open;

   ------------
   -- Insert --
   ------------

   procedure Insert
     (Values   : in out Arena;
      Item     : Aclida.CLI.Arguments.Abstract_Argument'Class;
      Expected : Descriptor;
      Ref      : out Slot_Reference) is
   begin
      if Values.Table = null or else Values.Count = Values.Table'Last then
         Grow (Values);
      end if;
      Values.Count := Values.Count + 1;
      Values.Table (Values.Count) :=
        (Item            => new Aclida.CLI.Arguments.Abstract_Argument'Class'(Item),
         Slot_Descriptor => Expected,
         Value           => Empty_Value);
      Ref := (Identity => Values.Identity, Index => Values.Count);
   end Insert;

   --------------------
   -- Set_Occurrence --
   --------------------

   procedure Set_Occurrence
     (Values     : in out Arena;
      Ref        : Slot_Reference;
      Expected   : Descriptor;
      New_State  : Aclida.CLI.Value_State.Value_State;
      New_Source : Aclida.CLI.Value_Source.Value_Source) is
   begin
      Values.Table (Ref.Index).Value.State := New_State;
      Values.Table (Ref.Index).Value.Source := New_Source;
   end Set_Occurrence;

   -------------------
   -- Append_Number --
   -------------------

   procedure Append_Number (Values : in out Arena; Ref : Slot_Reference; Expected : Descriptor; Value : Number) is
   begin
      Number_Vectors.Append (Values.Table (Ref.Index).Value.Numbers, Value);
   end Append_Number;

   -----------------
   -- Append_Text --
   -----------------

   procedure Append_Text
     (Values   : in out Arena;
      Ref      : Slot_Reference;
      Expected : Descriptor;
      Value    : Aclida.UTF_8.UTF_8_String;
      Raw      : String) is
   begin
      Text_Vectors.Append (Values.Table (Ref.Index).Value.Texts, Aclida.UTF_8_Storage.To_Stored (Value));
      if Value = Raw then
         Raw_Vectors.Append (Values.Table (Ref.Index).Value.Raws, "");
      else
         Raw_Vectors.Append (Values.Table (Ref.Index).Value.Raws, Raw);
      end if;
   end Append_Text;

   -------------
   -- Rebased --
   -------------

   function Rebased (Item : String) return String is
      subtype Result_Range is String (1 .. Item'Length);
   begin
      return Result_Range (Item);
   end Rebased;

   ------------------
   -- Clear_Values --
   ------------------

   procedure Clear_Values (Values : in out Arena; Ref : Slot_Reference; Expected : Descriptor) is
   begin
      Number_Vectors.Clear (Values.Table (Ref.Index).Value.Numbers);
      Text_Vectors.Clear (Values.Table (Ref.Index).Value.Texts);
      Raw_Vectors.Clear (Values.Table (Ref.Index).Value.Raws);
   end Clear_Values;

   ------------------
   -- Reset_Values --
   ------------------

   procedure Reset_Values (Values : in out Arena) is
   begin
      for I in 1 .. Values.Count loop
         Values.Table (I).Value := Empty_Value;
         pragma Loop_Invariant (Is_Valid (Values) and then View (Values) = View (Values)'Loop_Entry);
      end loop;
   end Reset_Values;

   -----------
   -- Clear --
   -----------

   procedure Clear (Values : in out Arena) is
   begin
      if Values.Table /= null then
         declare
            First : constant Argument_Index'Base := Values.Table'First
            with Ghost;
            Last  : constant Argument_Index'Base := Values.Table'Last
            with Ghost;
         begin
            for I in Values.Table'Range loop
               Free_Argument (Values.Table (I).Item);
               pragma
                 Loop_Invariant
                   (Values.Table /= null and then Values.Table'First = First and then Values.Table'Last = Last);
               pragma Loop_Invariant (for all J in First .. I => Values.Table (J).Item = null);
            end loop;
         end;
         Free_Table (Values.Table);
      end if;
      Values.Identity := NO_IDENTITY;
      Values.Count := 0;
   end Clear;

end Aclida.CLI.Argument_Arena;
