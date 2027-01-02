-------------------------------------------------------------------------------
--  Aclida.CLI.Argument_Arena - Owning Table of the Argument Objects of a Root
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Argument_Arena
--
--  Purpose: Holds the argument objects of one root, their declaration data
--           and their parsed values, in a heap table of owning slots that
--           grows on demand (ADR-0044 § 3). A slot reference (the content of
--           a handle) is usable with an arena exactly when the arena owns it
--           (Owns).
--
--  Responsibilities:
--    * Own a copy of every inserted argument object until Clear.
--    * Grow the table on demand: INITIAL_SLOTS slots at the first Insert,
--      then doubling, capped by MAX_ARGUMENTS; nothing is preallocated.
--    * Keep a definite Descriptor per slot (family and bounds) next to the
--      class-wide object: membership of a reference is data, not a tag.
--    * Keep the parsed value state of each slot in its family's
--      representation: the occurrence state and value source (ADR-0043 D1,
--      D11), and one vector of values per slot (the multi-occurrence list
--      of ADR-0043): integers as Number within the descriptor's bounds,
--      enumerations by position within the bounds, strings as UTF-8 text.
--    * Expose the declaration view (Decl_View), the frame of a declaration
--      (Extends) and the public, non-ghost membership test Owns.
--
--  Design Notes:
--    * Open takes the arena's identity from Identities.Issue itself (no
--      identity is passed in), so every life of every arena has its own
--      identity: Issue's postcondition makes the issued identities strictly
--      increasing. Owns requires the reference's identity to be the arena's
--      current one; a reference of another arena, or of an earlier life of
--      the same arena, carries another identity and is not owned.
--    * Every operation that takes a slot reference states Owns in its
--      precondition: a SPARK client proves it, a client built with
--      assertions enabled (-gnata) gets Assertion_Error with
--      NOT_OWNED_MESSAGE. Without assertions the index is still checked
--      against the current table: the read never dangles, but it returns the
--      value at that index of the current arena (ADR-0044 § 4.4).
--    * Every other precondition clause a caller can break also raises its
--      own message constant (*_MESSAGE below) under -gnata.
--    * Owns compares the whole descriptor, so the caller states the
--      descriptor it expects (a typed handle passes its own SLOT_DESCRIPTOR).
--    * The value operations frame the declaration view (View = View'Old):
--      recording values never invalidates a reference.
--    * Reading the argument objects back, and the parser that fills the
--      values, come with the root (KI-051 sub-lots K3 and K4); this unit is
--      not wired into the root yet.
--    * Heap exhaustion during Insert raises Storage_Error, outside the AoRTE
--      claim (SPARK assumes that an allocation succeeds).
--
--  External Effects: Allocates and frees heap memory (the table and the
--                    argument objects); Open updates Identities.Issuer_State.
--  Thread Safety: Single task. A root, and so its arena, is declared and run
--                 in one task (ADR-0044 § 1.5); an arena is not protected.
--  SPARK Status: Verified (SPARK_Mode On, 0 unproved checks)

with Ada.Assertions;
with Aclida_Cli_Config;
with Aclida.CLI.Arguments;
with Aclida.CLI.Identities; use Aclida.CLI.Identities;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;
private with Ada.Containers;
private with SPARK.Containers.Formal.Unbounded_Vectors;

package Aclida.CLI.Argument_Arena
  with SPARK_Mode, Always_Terminates
is

   use type Aclida.CLI.Value_Source.Value_Source;
   use type Aclida.CLI.Value_State.Value_State;

   --  The postconditions name the 'Old value of a read (Value_Count, State,
   --  Source) after "and then"; the precondition makes the read legal at
   --  entry, so evaluating it there unconditionally is safe.
   pragma Unevaluated_Use_Of_Old (Allow);

   ---------------------------------------------------------------------------
   --  Capacities
   ---------------------------------------------------------------------------

   --  The published capacity: the most arguments one root declares
   --  (crate configuration Max_Arguments).
   MAX_ARGUMENTS : constant := Aclida_Cli_Config.Max_Arguments;

   --  Slots allocated by the first Insert.
   INITIAL_SLOTS : constant := 4;

   --  The most values one slot records (crate configuration
   --  Max_Stored_Values, the per-option value capacity).
   MAX_VALUES : constant := Aclida_Cli_Config.Max_Stored_Values;

   subtype Argument_Index is Positive range 1 .. MAX_ARGUMENTS;
   subtype Argument_Count is Natural range 0 .. MAX_ARGUMENTS;

   subtype Value_Position is Positive range 1 .. MAX_VALUES;
   subtype Value_Count_Range is Natural range 0 .. MAX_VALUES;

   --  The representation of the integer families and of enumeration
   --  positions.
   subtype Number is Long_Long_Long_Integer;

   --  The message of the precondition of Next_Capacity.
   CAPACITY_MESSAGE : constant String :=
     "Argument_Arena.Next_Capacity: the capacity is already MAX_ARGUMENTS (no growth step left)";

   --  The capacity of the table after the growth step from Current slots:
   --  INITIAL_SLOTS (at most MAX_ARGUMENTS) for an empty table, then
   --  doubling, capped by MAX_ARGUMENTS.
   --
   --  @param Current The capacity before the growth step
   --  @return The capacity after it, greater than Current
   function Next_Capacity (Current : Argument_Count) return Argument_Count
   is (if Current = 0
       then Natural'Min (INITIAL_SLOTS, MAX_ARGUMENTS)
       elsif Current > MAX_ARGUMENTS / 2
       then MAX_ARGUMENTS
       else 2 * Current)
   with
     Pre  => (Current < MAX_ARGUMENTS or else raise Ada.Assertions.Assertion_Error with CAPACITY_MESSAGE),
     Post => Next_Capacity'Result > Current;

   ---------------------------------------------------------------------------
   --  Precondition messages (raised as Assertion_Error under -gnata)
   ---------------------------------------------------------------------------

   NOT_OWNED_MESSAGE          : constant String :=
     "Argument_Arena: the slot reference is not owned by this arena (stale or foreign handle)";
   FULL_MESSAGE               : constant String :=
     "Argument_Arena.Insert: the arena already holds MAX_ARGUMENTS arguments";
   VALUES_FULL_MESSAGE        : constant String := "Argument_Arena: the slot already holds MAX_VALUES values";
   NOT_RECLAIMED_MESSAGE      : constant String := "Argument_Arena.Open: the arena is not reclaimed (Clear it first)";
   NOT_OPEN_MESSAGE           : constant String := "Argument_Arena.Insert: the arena is not open (Open it first)";
   INVALID_DESCRIPTOR_MESSAGE : constant String :=
     "Argument_Arena.Insert: the descriptor is not valid (see Is_Valid_Descriptor)";
   WRONG_FAMILY_MESSAGE       : constant String :=
     "Argument_Arena: the operation does not apply to the family of the slot";
   OUT_OF_BOUNDS_MESSAGE      : constant String :=
     "Argument_Arena.Append_Number: the value is outside the bounds of the slot's descriptor";
   POSITION_MESSAGE           : constant String := "Argument_Arena: the position is past the value count of the slot";
   INCONSISTENT_STATE_MESSAGE : constant String :=
     "Argument_Arena.Set_Occurrence: the state and the source are inconsistent (see Is_Consistent_State)";

   ---------------------------------------------------------------------------
   --  Descriptors
   ---------------------------------------------------------------------------

   --  The family of a slot: the representation of its values.
   type Family is
     (No_Family,            --  An unused slot
      Flag_Family,          --  No value, only the occurrence state
      Integer_Family,       --  Numbers within the descriptor's bounds
      Enumeration_Family,   --  Positions within the descriptor's bounds
      String_Family);       --  UTF-8 text values

   --  The families whose values are Numbers.
   subtype Number_Family is Family range Integer_Family .. Enumeration_Family;

   --  The definite declaration data of a slot: its family and, for the
   --  number families, the bounds of its values (0 and 0 otherwise).
   type Descriptor is record
      Kind  : Family := No_Family;
      First : Number := 0;
      Last  : Number := 0;
   end record;

   NO_DESCRIPTOR : constant Descriptor := (Kind => No_Family, First => 0, Last => 0);

   --  A descriptor a slot can carry: a family, non-empty bounds for the
   --  number families, the bounds 0 .. 0 for the other families (so that
   --  equal declarations give equal descriptors).
   --
   --  @param Candidate The descriptor checked
   --  @return True when Insert accepts Candidate
   function Is_Valid_Descriptor (Candidate : Descriptor) return Boolean
   is (case Candidate.Kind is
         when No_Family                   => False,
         when Number_Family               => Candidate.First <= Candidate.Last,
         when Flag_Family | String_Family => Candidate.First = 0 and then Candidate.Last = 0);

   --  A consistent occurrence state (ADR-0043 D1, D9, D11, D12): a counted
   --  command-line occurrence has the source CLI and only it; a flag is
   --  either absent or given.
   --
   --  @param Kind The family of the slot
   --  @param State The occurrence state
   --  @param Source The value source
   --  @return True when the slot may hold State and Source
   function Is_Consistent_State
     (Kind : Family; State : Aclida.CLI.Value_State.Value_State; Source : Aclida.CLI.Value_Source.Value_Source)
      return Boolean
   is ((State = Aclida.CLI.Value_State.Absent) = (Source /= Aclida.CLI.Value_Source.CLI)
       and then (if Kind = Flag_Family then State in Aclida.CLI.Value_State.Absent | Aclida.CLI.Value_State.Given));

   type Descriptor_Array is array (Argument_Index) of Descriptor;

   --  The declaration view of an arena: its identity, its count and the
   --  descriptor of every slot (NO_DESCRIPTOR past the count). Membership
   --  depends on it only, and the value operations never change it.
   type Decl_View is record
      Identity    : Root_Identity := NO_IDENTITY;
      Count       : Argument_Count := 0;
      Descriptors : Descriptor_Array := [others => NO_DESCRIPTOR];
   end record;

   --  New_View declares everything Old_View declares: same identity, and the
   --  descriptors of the first Old_View.Count slots unchanged. Every Insert
   --  keeps it, so every older reference stays owned.
   --
   --  @param New_View The view after a change
   --  @param Old_View The view before it
   --  @return True when New_View extends Old_View
   function Extends (New_View, Old_View : Decl_View) return Boolean
   is (New_View.Identity = Old_View.Identity
       and then Old_View.Count <= New_View.Count
       and then (for all I in 1 .. Old_View.Count => New_View.Descriptors (I) = Old_View.Descriptors (I)))
   with Ghost;

   ---------------------------------------------------------------------------
   --  Slot references
   ---------------------------------------------------------------------------

   --  A reference to one slot of one arena: the content of a handle
   --  (ADR-0044 § 4.1). Private: no client branches on its identity or index.
   --  The default value is owned by no arena.
   type Slot_Reference is private;

   --  The arena of View owns Ref with the descriptor Expected: Ref carries the
   --  arena's current identity (not NO_IDENTITY) and an index within its
   --  count, and that slot carries Expected. As Open issues a fresh identity,
   --  only an Insert of this arena since its last Open delivers such a
   --  reference. Public and not ghost (ADR-0044 § 4.4): a non-SPARK caller
   --  may test a reference before using it.
   --
   --  @param View The declaration view of an arena
   --  @param Ref The reference tested
   --  @param Expected The descriptor the caller expects the slot to carry
   --  @return True when the arena owns Ref with Expected
   function Owns (View : Decl_View; Ref : Slot_Reference; Expected : Descriptor) return Boolean
   with Global => null;

   ---------------------------------------------------------------------------
   --  The arena
   ---------------------------------------------------------------------------

   --  The owning table of a root's argument objects. Limited: no copy of an
   --  arena exists. A declared arena is reclaimed and not open.
   type Arena is limited private
   with
     Default_Initial_Condition =>
       Is_Valid (Arena) and then Is_Reclaimed (Arena) and then Identity (Arena) = NO_IDENTITY;

   --  The structural invariant: holds for open, empty and cleared arenas.
   --
   --  @param Values The arena checked
   --  @return True when every used slot holds an object, a valid descriptor
   --          and consistent values, and every other slot is empty
   function Is_Valid (Values : Arena) return Boolean
   with Ghost, Global => null;

   --  The arena owns no heap object (no table, no argument object).
   --
   --  @param Values The arena checked
   --  @return True when nothing is allocated
   function Is_Reclaimed (Values : Arena) return Boolean
   with Global => null;

   --  The declaration view of Values.
   --
   --  @param Values The arena viewed
   --  @return Its identity, count and descriptors
   function View (Values : Arena) return Decl_View
   with Global => null;

   --  The identity Open issued to the arena (NO_IDENTITY when not open).
   --
   --  @param Values The arena queried
   --  @return The identity of View (Values)
   function Identity (Values : Arena) return Root_Identity
   with Global => null, Post => Identity'Result = View (Values).Identity;

   --  The number of arguments inserted since the last Open.
   --
   --  @param Values The arena queried
   --  @return The count of View (Values)
   function Count (Values : Arena) return Argument_Count
   with Global => null, Post => Count'Result = View (Values).Count;

   --  The number of slots allocated (0 when reclaimed).
   --
   --  @param Values The arena queried
   --  @return The length of the table
   function Capacity (Values : Arena) return Argument_Count
   with
     Global => null,
     Pre    => Is_Valid (Values),
     Post   => Count (Values) <= Capacity'Result and then (Capacity'Result = 0) = Is_Reclaimed (Values);

   --  Opens a reclaimed arena under a fresh identity, issued by
   --  Identities.Issue (the identity of the root that owns the arena).
   --  Nothing is allocated until the first Insert.
   --
   --  **Preconditions:**
   --    - The arena is reclaimed (NOT_RECLAIMED_MESSAGE).
   --    - The issuer is not exhausted (Identities.EXHAUSTED_MESSAGE).
   --
   --  **Postconditions:**
   --    - Last_Issued grows by one and is the arena's identity; the arena is
   --      empty.
   --
   --  @param Values The arena opened
   procedure Open (Values : in out Arena)
   with
     Global => (In_Out => Issuer_State),
     Pre    =>
       Is_Valid (Values)
       and then (Is_Reclaimed (Values) or else raise Ada.Assertions.Assertion_Error with NOT_RECLAIMED_MESSAGE)
       and then (Last_Issued < MAX_IDENTITY
                 or else raise Ada.Assertions.Assertion_Error with Aclida.CLI.Identities.EXHAUSTED_MESSAGE),
     --@covers llr_4_handler_captured_arg_access.10
     Post   =>
       Is_Valid (Values)
       and then Is_Reclaimed (Values)
       and then Last_Issued = Last_Issued'Old + 1
       and then View (Values) = (Identity => Last_Issued, Count => 0, Descriptors => [others => NO_DESCRIPTOR]);

   --  Inserts a copy of Item, owned by the arena until Clear, in the next
   --  slot, with the descriptor Expected and no value (state Absent, source
   --  Unset). Grows the table when it is full (moves proved, the old table
   --  freed with no leak).
   --
   --  **Postconditions:**
   --    - The view extends the old one by one slot carrying Expected, so every
   --      older reference stays owned; Ref is owned with Expected.
   --    - The capacity follows Next_Capacity when the table was full.
   --
   --  @param Values The open arena
   --  @param Item The argument object copied into the arena
   --  @param Expected The descriptor of the new slot
   --  @param Ref The reference to the new slot
   procedure Insert
     (Values   : in out Arena;
      Item     : Aclida.CLI.Arguments.Abstract_Argument'Class;
      Expected : Descriptor;
      Ref      : out Slot_Reference)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Identity (Values) /= NO_IDENTITY or else raise Ada.Assertions.Assertion_Error with NOT_OPEN_MESSAGE)
       and then (Count (Values) < MAX_ARGUMENTS or else raise Ada.Assertions.Assertion_Error with FULL_MESSAGE)
       and then (Is_Valid_Descriptor (Expected)
                 or else raise Ada.Assertions.Assertion_Error with INVALID_DESCRIPTOR_MESSAGE),
     Post   =>
       Is_Valid (Values)
       and then Extends (View (Values), View (Values)'Old)
       and then Count (Values) = Count (Values)'Old + 1
       and then View (Values).Descriptors (Count (Values)) = Expected
       and then Owns (View (Values), Ref, Expected)
       and then Capacity (Values)
                = (if Count (Values)'Old < Capacity (Values)'Old
                   then Capacity (Values)'Old
                   else Next_Capacity (Capacity (Values)'Old))
       and then State (Values, Ref, Expected) = Aclida.CLI.Value_State.Absent
       and then Source (Values, Ref, Expected) = Aclida.CLI.Value_Source.Unset
       and then Value_Count (Values, Ref, Expected) = 0;

   ---------------------------------------------------------------------------
   --  Value state (read through the arena, the view a handler receives)
   ---------------------------------------------------------------------------

   --  The occurrence state of the slot of Ref (ADR-0043 D1).
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot
   --  @return The occurrence state recorded last
   function State
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Aclida.CLI.Value_State.Value_State
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE),
     Post   => Is_Consistent_State (Expected.Kind, State'Result, Source (Values, Ref, Expected));

   --  The value source of the slot of Ref (ADR-0043 D11).
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot
   --  @return The value source recorded last
   function Source
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Aclida.CLI.Value_Source.Value_Source
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE);

   --  The number of values the slot of Ref holds (0 for a flag).
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot
   --  @return The length of the slot's value list
   function Value_Count (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Value_Count_Range
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE),
     Post   => (if Expected.Kind = Flag_Family then Value_Count'Result = 0);

   --  The value at Position of an integer or enumeration slot.
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of a number family
   --  @param Position The position in the slot's value list
   --  @return The value, within the bounds of Expected
   function Number_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return Number
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind in Number_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Position <= Value_Count (Values, Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with POSITION_MESSAGE),
     Post   => Number_At'Result in Expected.First .. Expected.Last;

   --  The raw octets the ingress stored for the value at Position of a string slot, before UTF-8
   --  replacement (ADR-0045 section 4): the stored raw copy when one is stored, else the text.
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of the string family
   --  @param Position The position in the slot's value list
   --  @return The raw octets the ingress stored
   function Raw_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return String
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind = String_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Position <= Value_Count (Values, Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with POSITION_MESSAGE),
     Post   => Raw_At'Result'First = 1;

   --  True when a raw copy is stored for the value at Position: the ingress replaced
   --  something, so the raw octets the ingress stored differ from the text (ADR-0045 section 4).
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of the string family
   --  @param Position The position in the slot's value list
   --  @return True when a raw copy is stored
   function Has_Raw_Copy
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return Boolean
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind = String_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Position <= Value_Count (Values, Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with POSITION_MESSAGE);

   --  The value at Position of a string slot.
   --
   --  @param Values The arena read
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of the string family
   --  @param Position The position in the slot's value list
   --  @return The value
   function Text_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position)
      return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind = String_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Position <= Value_Count (Values, Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with POSITION_MESSAGE);

   ---------------------------------------------------------------------------
   --  Value state (written by the parser and the binder)
   ---------------------------------------------------------------------------

   --  Records the occurrence state and the value source of the slot of Ref;
   --  its values are unchanged.
   --
   --  @param Values The arena written
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot
   --  @param New_State The occurrence state
   --  @param New_Source The value source, consistent with New_State
   procedure Set_Occurrence
     (Values     : in out Arena;
      Ref        : Slot_Reference;
      Expected   : Descriptor;
      New_State  : Aclida.CLI.Value_State.Value_State;
      New_Source : Aclida.CLI.Value_Source.Value_Source)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Is_Consistent_State (Expected.Kind, New_State, New_Source)
                 or else raise Ada.Assertions.Assertion_Error with INCONSISTENT_STATE_MESSAGE),
     Post   =>
       Is_Valid (Values)
       and then View (Values) = View (Values)'Old
       and then State (Values, Ref, Expected) = New_State
       and then Source (Values, Ref, Expected) = New_Source
       and then Value_Count (Values, Ref, Expected) = Value_Count (Values, Ref, Expected)'Old;

   --  Appends Value to the value list of an integer or enumeration slot.
   --
   --  @param Values The arena written
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of a number family
   --  @param Value The value, within the bounds of Expected
   procedure Append_Number (Values : in out Arena; Ref : Slot_Reference; Expected : Descriptor; Value : Number)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind in Number_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Value in Expected.First .. Expected.Last
                 or else raise Ada.Assertions.Assertion_Error with OUT_OF_BOUNDS_MESSAGE)
       and then (Value_Count (Values, Ref, Expected) < MAX_VALUES
                 or else raise Ada.Assertions.Assertion_Error with VALUES_FULL_MESSAGE),
     Post   =>
       Is_Valid (Values)
       and then View (Values) = View (Values)'Old
       and then Value_Count (Values, Ref, Expected) = Value_Count (Values, Ref, Expected)'Old + 1
       and then Number_At (Values, Ref, Expected, Value_Count (Values, Ref, Expected)) = Value
       and then State (Values, Ref, Expected) = State (Values, Ref, Expected)'Old
       and then Source (Values, Ref, Expected) = Source (Values, Ref, Expected)'Old;

   --  Appends Value to the value list of a string slot.
   --
   --  @param Values The arena written
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot, of the string family
   --  @param Value The value
   --  Raw is the raw octets the ingress stored for the value, before UTF-8 replacement (ADR-0045
   --  section 4): a raw copy is stored only when Raw differs from the text of Value. An empty
   --  Raw has an empty text (the replacement of nothing is nothing).
   --  @param Raw The raw octets the ingress stored for the value
   procedure Append_Text
     (Values   : in out Arena;
      Ref      : Slot_Reference;
      Expected : Descriptor;
      Value    : Aclida.UTF_8.UTF_8_String;
      Raw      : String)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE)
       and then (Expected.Kind = String_Family or else raise Ada.Assertions.Assertion_Error with WRONG_FAMILY_MESSAGE)
       and then (Value_Count (Values, Ref, Expected) < MAX_VALUES
                 or else raise Ada.Assertions.Assertion_Error with VALUES_FULL_MESSAGE)
       and then (if Raw'Length = 0 then Value'Length = 0),
     Post   =>
       Is_Valid (Values)
       and then View (Values) = View (Values)'Old
       and then Value_Count (Values, Ref, Expected) = Value_Count (Values, Ref, Expected)'Old + 1
       and then Text_At (Values, Ref, Expected, Value_Count (Values, Ref, Expected)) = Value
       and then Raw_At (Values, Ref, Expected, Value_Count (Values, Ref, Expected)) = Raw
       and then State (Values, Ref, Expected) = State (Values, Ref, Expected)'Old
       and then Source (Values, Ref, Expected) = Source (Values, Ref, Expected)'Old;

   --  Empties the value list of the slot of Ref (a Last_Wins replacement,
   --  ADR-0043 D8); its state and source are unchanged.
   --
   --  @param Values The arena written
   --  @param Ref A reference the arena owns with Expected
   --  @param Expected The descriptor of the slot
   procedure Clear_Values (Values : in out Arena; Ref : Slot_Reference; Expected : Descriptor)
   with
     Global => null,
     Pre    =>
       Is_Valid (Values)
       and then (Owns (View (Values), Ref, Expected)
                 or else raise Ada.Assertions.Assertion_Error with NOT_OWNED_MESSAGE),
     Post   =>
       Is_Valid (Values)
       and then View (Values) = View (Values)'Old
       and then Value_Count (Values, Ref, Expected) = 0
       and then State (Values, Ref, Expected) = State (Values, Ref, Expected)'Old
       and then Source (Values, Ref, Expected) = Source (Values, Ref, Expected)'Old;

   --  Starts a new run: every slot has no value (state Absent, source
   --  Unset, empty value list). The declaration view is unchanged.
   --
   --  @param Values The arena reset
   procedure Reset_Values (Values : in out Arena)
   with Global => null, Pre => Is_Valid (Values), Post => Is_Valid (Values) and then View (Values) = View (Values)'Old;

   --  Frees every argument object and the table, and closes the arena.
   --  Total: no precondition; a cleared arena can be opened again.
   --
   --  @param Values The arena cleared
   procedure Clear (Values : in out Arena)
   with
     Global => null,
     --@covers llr_4_handler_captured_arg_access.10
     Post   => Is_Valid (Values) and then Is_Reclaimed (Values) and then Identity (Values) = NO_IDENTITY;

private

   type Slot_Reference is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Argument_Index := Argument_Index'First;
   end record;

   --  The arena of View issued Ref since its last Open (identity and index
   --  only; Owns adds the descriptor).
   function Refers (View : Decl_View; Ref : Slot_Reference) return Boolean
   is (View.Identity /= NO_IDENTITY and then Ref.Identity = View.Identity and then Ref.Index <= View.Count);

   function Owns (View : Decl_View; Ref : Slot_Reference; Expected : Descriptor) return Boolean
   is (Refers (View, Ref) and then View.Descriptors (Ref.Index) = Expected);

   package Number_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Value_Position, Element_Type => Number);

   --  Equality of the stored texts: an equivalence by construction, for the formal vector.
   function Same_Text (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Text_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Value_Position,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Text);

   --  The raw octets the ingress stored before UTF-8 replacement, one per text: the octets for a text the
   --  ingress replaced something in, else empty (no raw copy, ADR-0045 section 4).
   package Raw_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String);

   use type Ada.Containers.Count_Type;

   --  The parsed value state of one slot.
   type Value_Record is record
      State   : Aclida.CLI.Value_State.Value_State := Aclida.CLI.Value_State.Absent;
      Source  : Aclida.CLI.Value_Source.Value_Source := Aclida.CLI.Value_Source.Unset;
      Numbers : Number_Vectors.Vector;
      Texts   : Text_Vectors.Vector;
      Raws    : Raw_Vectors.Vector;
   end record;

   --  The owning access to an argument object: pool-specific, so no client
   --  can obtain one and the arena is its only owner.
   type Argument_Ptr is access Aclida.CLI.Arguments.Abstract_Argument'Class;

   type Slot is record
      Item            : Argument_Ptr;
      Slot_Descriptor : Descriptor := NO_DESCRIPTOR;
      Value           : Value_Record;
   end record;

   type Slot_Array is array (Argument_Index range <>) of Slot;
   type Slot_Array_Ptr is access Slot_Array;

   type Arena is limited record
      Identity : Root_Identity := NO_IDENTITY;
      Count    : Argument_Count := 0;
      Table    : Slot_Array_Ptr;
   end record;

   --  The values of a slot fit its descriptor: a consistent state, numbers
   --  within the bounds for a number family, texts only for the string
   --  family, no value for a flag.
   function Value_Fits (Value : Value_Record; Expected : Descriptor) return Boolean
   is (Is_Consistent_State (Expected.Kind, Value.State, Value.Source)
       and then Raw_Vectors.Length (Value.Raws) = Text_Vectors.Length (Value.Texts)
       and then (if Expected.Kind in Number_Family
                 then
                   Text_Vectors.Length (Value.Texts) = 0
                   and then (for all Position in Value_Position'First .. Number_Vectors.Last_Index (Value.Numbers) =>
                               Number_Vectors.Element (Value.Numbers, Position) in Expected.First .. Expected.Last)
                 elsif Expected.Kind = String_Family
                 then Number_Vectors.Length (Value.Numbers) = 0
                 else Number_Vectors.Length (Value.Numbers) = 0 and then Text_Vectors.Length (Value.Texts) = 0))
   with Ghost;

   function Slot_Fits (Item : Slot; In_Use : Boolean) return Boolean
   is (if In_Use
       then
         Item.Item /= null
         and then Is_Valid_Descriptor (Item.Slot_Descriptor)
         and then Value_Fits (Item.Value, Item.Slot_Descriptor)
       else Item.Item = null and then Item.Slot_Descriptor = NO_DESCRIPTOR)
   with Ghost;

   --  Every used slot holds Slot_Fits, written out here rather than through Slot_Fits: a client of this package
   --  that proves a contract of an arena (the Default_Initial_Condition of a record holding one) unfolds Is_Valid,
   --  and GNATprove 16.1 rejects the access Argument_Ptr when a helper function reads it there (KI-051 K3).
   function Is_Valid (Values : Arena) return Boolean
   is (if Values.Table = null
       then Values.Count = 0
       else
         Values.Table'First = 1
         and then Values.Table'Last >= 1
         and then Values.Count <= Values.Table'Last
         and then (for all I in Values.Table'Range =>
                     (if I <= Values.Count
                      then
                        Values.Table (I).Item /= null
                        and then Is_Valid_Descriptor (Values.Table (I).Slot_Descriptor)
                        and then Value_Fits (Values.Table (I).Value, Values.Table (I).Slot_Descriptor)
                      else Values.Table (I).Item = null and then Values.Table (I).Slot_Descriptor = NO_DESCRIPTOR)));

   function Is_Reclaimed (Values : Arena) return Boolean
   is (Values.Table = null);

   function View (Values : Arena) return Decl_View
   is ((Identity    => Values.Identity,
        Count       => Values.Count,
        Descriptors =>
          [for I in Argument_Index =>
             (if Values.Table /= null and then I in Values.Table'Range
              then Values.Table (I).Slot_Descriptor
              else NO_DESCRIPTOR)]));

   function Identity (Values : Arena) return Root_Identity
   is (Values.Identity);

   function Count (Values : Arena) return Argument_Count
   is (Values.Count);

   function Capacity (Values : Arena) return Argument_Count
   is (if Values.Table = null then 0 else Values.Table'Length);

   function State
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Aclida.CLI.Value_State.Value_State
   is (Values.Table (Ref.Index).Value.State);

   function Source
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Aclida.CLI.Value_Source.Value_Source
   is (Values.Table (Ref.Index).Value.Source);

   function Value_Count (Values : Arena; Ref : Slot_Reference; Expected : Descriptor) return Value_Count_Range
   is (if Expected.Kind in Number_Family
       then Value_Count_Range (Number_Vectors.Length (Values.Table (Ref.Index).Value.Numbers))
       elsif Expected.Kind = String_Family
       then Value_Count_Range (Text_Vectors.Length (Values.Table (Ref.Index).Value.Texts))
       else 0);

   function Number_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return Number
   is (Number_Vectors.Element (Values.Table (Ref.Index).Value.Numbers, Position));

   function Text_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position)
      return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Text_Vectors.Element (Values.Table (Ref.Index).Value.Texts, Position)));

   --  Item with lower bound 1.
   function Rebased (Item : String) return String
   with Global => null, Post => Rebased'Result'First = 1 and then Rebased'Result = Item;

   function Has_Raw_Copy
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return Boolean
   is (Raw_Vectors.Element (Values.Table (Ref.Index).Value.Raws, Position)'Length > 0);

   function Raw_At
     (Values : Arena; Ref : Slot_Reference; Expected : Descriptor; Position : Value_Position) return String
   is (if Has_Raw_Copy (Values, Ref, Expected, Position)
       then Rebased (Raw_Vectors.Element (Values.Table (Ref.Index).Value.Raws, Position))
       else Rebased (Text_At (Values, Ref, Expected, Position)));

end Aclida.CLI.Argument_Arena;
