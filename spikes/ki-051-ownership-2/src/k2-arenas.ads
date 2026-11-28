--  Oracle b: the argument arena, a heap table of owning pointers that grows on
--  demand. MAX_ARGUMENTS is the provable capacity bound (every Insert requires
--  Count < MAX_ARGUMENTS); nothing is preallocated: the first Insert allocates
--  INITIAL_SLOTS slots and the table doubles when full (moves proved, the old
--  table freed with no leak).
--
--  Oracle c: membership of a typed handle is data, not a tag. Each slot has a
--  definite Descriptor (family, bounds) next to its class-wide object. Typed
--  generics extend the class-wide hierarchy freely (K2.Typed_Integers), and
--  their handles are valid when the descriptor of the slot is theirs. The
--  Decl_View of an arena (identity, count, descriptors) is what membership
--  depends on; the parser never changes it, so a run cannot invalidate a
--  handle, and Extends states that a declaration keeps every handle valid.
--  ('Tag is not SPARK, and a ghost model of class-wide elements with logical
--  equality needs ghost code disabled, which would lose the -gnata checks of
--  handles: see README.md, "Open hierarchy".)
--
--  The arena is also the read-only view a handler receives (Values).
with String_Types; use String_Types;
with K2.Arguments;
with K2.Identities; use K2.Identities;

package K2.Arenas
  with SPARK_Mode, Always_Terminates
is

   MAX_ARGUMENTS : constant := 256;
   INITIAL_SLOTS : constant := 4;

   subtype Argument_Index is Positive range 1 .. MAX_ARGUMENTS;
   subtype Argument_Count is Natural range 0 .. MAX_ARGUMENTS;

   subtype Number is Long_Long_Long_Integer;

   type Family is (No_Family, Flag_Family, Integer_Family);

   type Descriptor is record
      Kind : Family := No_Family;
      Lo   : Number := 0;
      Hi   : Number := 0;
   end record;

   NO_DESCRIPTOR : constant Descriptor := (Kind => No_Family, Lo => 0, Hi => 0);

   type Descriptor_Array is array (Argument_Index) of Descriptor;

   type Decl_View is record
      Identity : Root_Identity := NO_IDENTITY;
      Count    : Argument_Count := 0;
      Descs    : Descriptor_Array := [others => NO_DESCRIPTOR];
   end record;

   type Slot_Ref is private;

   function Identity_Of (Ref : Slot_Ref) return Root_Identity
   with Ghost, Global => null;

   function Index_Of (Ref : Slot_Ref) return Argument_Index
   with Ghost, Global => null;

   --  The slot was issued by the arena of View since its last Open.
   function Refers (View : Decl_View; Ref : Slot_Ref) return Boolean
   is (View.Identity /= NO_IDENTITY and then Identity_Of (Ref) = View.Identity and then Index_Of (Ref) <= View.Count)
   with Ghost;

   --  New_View declares everything Old_View declares (same identity).
   function Extends (New_View, Old_View : Decl_View) return Boolean
   is (New_View.Identity = Old_View.Identity
       and then Old_View.Count <= New_View.Count
       and then (for all I in 1 .. Old_View.Count => New_View.Descs (I) = Old_View.Descs (I)))
   with Ghost;

   type Flag_Handle is record
      Ref : Slot_Ref;
   end record;

   function Owns_Flag (View : Decl_View; Flag : Flag_Handle) return Boolean
   is (Refers (View, Flag.Ref) and then View.Descs (Index_Of (Flag.Ref)).Kind = Flag_Family)
   with Ghost;

   --  One argv token, already split (the text-to-number conversion is the
   --  existing parser's job, not ownership's).
   type Token is record
      Name  : String_Type := Null_String_Value;
      Value : Number := 0;
   end record;

   type Token_List is array (Positive range <>) of Token;

   type Arena is limited private
   with
     Default_Initial_Condition =>
       Is_Valid (Arena) and then Is_Reclaimed (Arena) and then View (Arena).Identity = NO_IDENTITY;

   --  Structural invariant (holds for open, empty and cleared arenas).
   function Is_Valid (A : Arena) return Boolean
   with Ghost, Global => null;

   --  The arena owns no heap object.
   function Is_Reclaimed (A : Arena) return Boolean
   with Ghost, Global => null;

   function View (A : Arena) return Decl_View
   with Ghost, Global => null;

   --  The identity the arena was opened with (NO_IDENTITY when not open).
   function Identity (A : Arena) return Root_Identity
   with Global => null, Post => Identity'Result = View (A).Identity;

   --  Slots allocated (for the size oracle; at most MAX_ARGUMENTS).
   function Capacity (A : Arena) return Argument_Count
   with Global => null;

   function Is_Present (A : Arena; Ref : Slot_Ref) return Boolean
   with Global => null, Pre => Is_Valid (A) and then Refers (View (A), Ref);

   function Get_Flag (Values : Arena; Flag : Flag_Handle) return Boolean
   with
     Global => null,
     Pre    => Is_Valid (Values) and then Owns_Flag (View (Values), Flag),
     Post   => Get_Flag'Result = Is_Present (Values, Flag.Ref);

   --  The parsed number of an integer slot; within the slot's bounds.
   function Number_Of (Values : Arena; Ref : Slot_Ref) return Number
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then Refers (View (Values), Ref)
       and then View (Values).Descs (Index_Of (Ref)).Kind = Integer_Family
       and then Is_Present (Values, Ref),
     Post   =>
       Number_Of'Result in View (Values).Descs (Index_Of (Ref)).Lo .. View (Values).Descs (Index_Of (Ref)).Hi;

   procedure Open (A : in out Arena; Id : Root_Identity)
   with
     Global => null,
     Pre    => Is_Valid (A) and then Is_Reclaimed (A) and then Id /= NO_IDENTITY,
     Post   => Is_Valid (A) and then View (A) = (Identity => Id, Count => 0, Descs => [others => NO_DESCRIPTOR]);

   --  The arena takes a copy of Item, owned until Clear.
   procedure Insert (A : in out Arena; Item : Arguments.Abstract_Argument'Class; Desc : Descriptor; Ref : out Slot_Ref)
   with
     Global => null,
     Pre    =>
       Is_Valid (A)
       and then View (A).Identity /= NO_IDENTITY
       and then View (A).Count < MAX_ARGUMENTS
       and then Desc.Kind /= No_Family,
     Post   =>
       Is_Valid (A)
       and then Extends (View (A), View (A)'Old)
       and then View (A).Count = View (A)'Old.Count + 1
       and then View (A).Descs (View (A).Count) = Desc
       and then Refers (View (A), Ref)
       and then Index_Of (Ref) = View (A).Count;

   --  The parser: one token. Accepted is False for an unknown name or a value
   --  outside the slot's bounds (input validation, not a clamp).
   procedure Record_Token (A : in out Arena; Item : Token; Accepted : out Boolean)
   with Global => null, Pre => Is_Valid (A), Post => Is_Valid (A) and then View (A) = View (A)'Old;

   --  A new run starts with no value.
   procedure Reset_Values (A : in out Arena)
   with Global => null, Pre => Is_Valid (A), Post => Is_Valid (A) and then View (A) = View (A)'Old;

   --  Frees every object and the table; total (no precondition).
   procedure Clear (A : in out Arena)
   with
     Global => null,
     Post   => Is_Valid (A) and then Is_Reclaimed (A) and then View (A).Identity = NO_IDENTITY;

private

   type Slot_Ref is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Argument_Index := Argument_Index'First;
   end record;

   function Identity_Of (Ref : Slot_Ref) return Root_Identity
   is (Ref.Identity);

   function Index_Of (Ref : Slot_Ref) return Argument_Index
   is (Ref.Index);

   type Value_State is record
      Present : Boolean := False;
      Value   : Number := 0;
   end record;

   type Slot is record
      Item  : Arguments.Argument_Ptr;
      Desc  : Descriptor := NO_DESCRIPTOR;
      State : Value_State;
   end record;

   type Slot_Array is array (Argument_Index range <>) of Slot;
   type Slot_Array_Ptr is access Slot_Array;

   type Arena is limited record
      Identity : Root_Identity := NO_IDENTITY;
      Count    : Argument_Count := 0;
      Table    : Slot_Array_Ptr;
   end record;

   use type Arguments.Argument_Ptr;

   function Slot_Ok (S : Slot; In_Use : Boolean) return Boolean
   is (if In_Use
       then
         S.Item /= null
         and then S.Desc.Kind /= No_Family
         and then (if S.State.Present and then S.Desc.Kind = Integer_Family
                   then S.State.Value in S.Desc.Lo .. S.Desc.Hi)
       else S.Item = null and then S.Desc = NO_DESCRIPTOR)
   with Ghost;

   function Is_Valid (A : Arena) return Boolean
   is (if A.Table = null
       then A.Count = 0
       else
         A.Table'First = 1
         and then A.Count <= A.Table'Last
         and then (for all I in A.Table'Range => Slot_Ok (A.Table (I), I <= A.Count)));

   function Is_Reclaimed (A : Arena) return Boolean
   is (A.Table = null);

   function View (A : Arena) return Decl_View
   is ((Identity => A.Identity,
        Count    => A.Count,
        Descs    =>
          [for I in Argument_Index =>
             (if A.Table /= null and then I in A.Table'Range then A.Table (I).Desc else NO_DESCRIPTOR)]));

   function Identity (A : Arena) return Root_Identity
   is (A.Identity);

   function Capacity (A : Arena) return Argument_Count
   is (if A.Table = null then 0 else A.Table'Length);

end K2.Arenas;
