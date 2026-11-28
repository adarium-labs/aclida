with Ada.Unchecked_Deallocation;

package body K2.Arenas
  with SPARK_Mode
is

   --  Deallocation of a table: GNATprove checks that every owning slot is null.
   procedure Free_Table is new Ada.Unchecked_Deallocation (Slot_Array, Slot_Array_Ptr);

   --  Moves the object of From into the empty To.
   procedure Move_Slot (From, To : in out Slot)
   with
     Global => null,
     Pre    => To.Item = null,
     Post   =>
       From.Item = null
       and then To.Desc = From.Desc'Old
       and then To.State = From.State'Old
       and then (To.Item /= null) = Boolean'(From.Item /= null)'Old;

   procedure Move_Slot (From, To : in out Slot) is
   begin
      To.Desc := From.Desc;
      To.State := From.State;
      To.Item := From.Item;
      From.Item := null;
   end Move_Slot;

   --  Makes room for one more slot: allocates the first table, or doubles a
   --  full one (up to MAX_ARGUMENTS), moving every object.
   procedure Grow (A : in out Arena)
   with
     Global => null,
     Pre    =>
       Is_Valid (A) and then A.Count < MAX_ARGUMENTS and then (A.Table = null or else A.Count = A.Table'Last),
     Post   => Is_Valid (A) and then View (A) = View (A)'Old and then A.Table /= null and then A.Count < A.Table'Last;

   procedure Grow (A : in out Arena) is
      Old_Length : constant Argument_Count := Capacity (A);
      New_Length : constant Argument_Count :=
        (if Old_Length = 0
         then INITIAL_SLOTS
         elsif Old_Length > MAX_ARGUMENTS / 2
         then MAX_ARGUMENTS
         else 2 * Old_Length);
      Before     : constant Decl_View := View (A)
      with Ghost;
      --  Variable, not constant: its slots are written and it is moved into A
      --  (SPARK makes an owning constant deep-constant).
      pragma Warnings (Off, "could be declared constant");
      Bigger     : Slot_Array_Ptr := new Slot_Array (1 .. New_Length);
      pragma Warnings (On, "could be declared constant");
   begin
      if A.Table /= null then
         for I in 1 .. A.Count loop
            Move_Slot (A.Table (I), Bigger (I));
            pragma Loop_Invariant (A.Table /= null and then A.Table'First = 1 and then A.Table'Last = Old_Length);
            pragma Loop_Invariant (Bigger /= null and then Bigger'First = 1 and then Bigger'Last = New_Length);
            pragma Loop_Invariant (A.Count = Before.Count and then A.Identity = Before.Identity);
            pragma Loop_Invariant (for all J in 1 .. I => A.Table (J).Item = null);
            pragma Loop_Invariant
              (for all J in I + 1 .. A.Table'Last =>
                 Slot_Ok (A.Table (J), J <= A.Count) and then A.Table (J).Desc = Before.Descs (J));
            pragma Loop_Invariant
              (for all J in 1 .. I => Slot_Ok (Bigger (J), True) and then Bigger (J).Desc = Before.Descs (J));
            pragma Loop_Invariant (for all J in I + 1 .. Bigger'Last => Slot_Ok (Bigger (J), False));
         end loop;
         Free_Table (A.Table);
      end if;
      A.Table := Bigger;
   end Grow;

   function Is_Present (A : Arena; Ref : Slot_Ref) return Boolean
   is (A.Table (Ref.Index).State.Present);

   function Get_Flag (Values : Arena; Flag : Flag_Handle) return Boolean
   is (Is_Present (Values, Flag.Ref));

   function Number_Of (Values : Arena; Ref : Slot_Ref) return Number
   is (Values.Table (Ref.Index).State.Value);

   procedure Open (A : in out Arena; Id : Root_Identity) is
   begin
      A.Identity := Id;
      A.Count := 0;
   end Open;

   procedure Insert (A : in out Arena; Item : Arguments.Abstract_Argument'Class; Desc : Descriptor; Ref : out Slot_Ref)
   is
   begin
      if A.Table = null or else A.Count = A.Table'Last then
         Grow (A);
      end if;
      A.Count := A.Count + 1;
      A.Table (A.Count) :=
        (Item  => new Arguments.Abstract_Argument'Class'(Item),
         Desc  => Desc,
         State => (Present => False, Value => 0));
      Ref := (Identity => A.Identity, Index => A.Count);
   end Insert;

   procedure Record_Token (A : in out Arena; Item : Token; Accepted : out Boolean) is
   begin
      Accepted := False;
      for I in 1 .. A.Count loop
         pragma Loop_Invariant (Is_Valid (A) and then View (A) = View (A)'Loop_Entry and then not Accepted);
         if A.Table (I).Item.Name = Item.Name then
            if A.Table (I).Desc.Kind = Flag_Family then
               A.Table (I).State.Present := True;
               Accepted := True;
            elsif Item.Value in A.Table (I).Desc.Lo .. A.Table (I).Desc.Hi then
               A.Table (I).State := (Present => True, Value => Item.Value);
               Accepted := True;
            end if;
            return;
         end if;
      end loop;
   end Record_Token;

   procedure Reset_Values (A : in out Arena) is
   begin
      if A.Table /= null then
         for I in A.Table'Range loop
            A.Table (I).State := (Present => False, Value => 0);
            pragma Loop_Invariant (Is_Valid (A) and then View (A) = View (A)'Loop_Entry);
         end loop;
      end if;
   end Reset_Values;

   procedure Clear (A : in out Arena) is
   begin
      if A.Table /= null then
         declare
            First : constant Argument_Index'Base := A.Table'First
            with Ghost;
            Last  : constant Argument_Index'Base := A.Table'Last
            with Ghost;
         begin
            for I in A.Table'Range loop
               Arguments.Free (A.Table (I).Item);
               pragma Loop_Invariant (A.Table /= null and then A.Table'First = First and then A.Table'Last = Last);
               pragma Loop_Invariant (for all J in First .. I => A.Table (J).Item = null);
            end loop;
         end;
         Free_Table (A.Table);
      end if;
      A.Identity := NO_IDENTITY;
      A.Count := 0;
   end Clear;

end K2.Arenas;
