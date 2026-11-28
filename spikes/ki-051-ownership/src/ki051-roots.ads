--  KI-051 spike: a root command as a limited owner of its whole tree.
--
--  * Root_Command is limited private: it cannot be copied, and no public
--    access value designates it or anything it owns.
--  * Initialize gives it an identity; Destroy frees every argument and every
--    rule tree (recursively) and makes it not live. GNATprove checks the
--    absence of leaks in the clients, at the end of the scope of a root.
--  * Command_Handle / Flag_Handle / Value_Handle are opaque values (root
--    identity + arena index). A handle is usable on Root only when
--    Owns (Root, Handle): same identity, index in use, slot of the right
--    kind. After Destroy, or on another root, Owns is False, so every
--    accessor's precondition fails (proved statically in SPARK clients,
--    checked at run time under -gnata elsewhere); never a dangling access.
--  * Owns and the model functions are ghost: a handle cannot be inspected
--    by program code.
pragma Unevaluated_Use_Of_Old (Allow);

with String_Types; use String_Types;
with Ki051.Arguments;
with Ki051.Conditions;

package Ki051.Roots
  with SPARK_Mode, Always_Terminates, Abstract_State => Identity_State, Initializes => Identity_State
is

   use type Conditions.Condition_Ptr;
   use type Conditions.Presence_Array;

   MAX_COMMANDS : constant := 8;
   MAX_RULES    : constant := 8;

   subtype Argument_Index is Conditions.Argument_Index;
   subtype Argument_Count_Type is Natural range 0 .. Conditions.MAX_ARGUMENTS;
   subtype Command_Index is Positive range 1 .. MAX_COMMANDS;
   subtype Command_Count_Type is Natural range 0 .. MAX_COMMANDS;
   subtype Rule_Index is Positive range 1 .. MAX_RULES;
   subtype Rule_Count_Type is Natural range 0 .. MAX_RULES;

   --  Identity of a root: issued by Initialize, NO_IDENTITY when not live.
   type Root_Identity is mod 2 ** 64;
   NO_IDENTITY : constant Root_Identity := 0;

   --  The identity Initialize issues after Id (never Id itself, never 0).
   function Successor (Id : Root_Identity) return Root_Identity
   is (if Id = Root_Identity'Last then 1 else Id + 1);

   type Slot_Kind is (Empty_Slot, Flag_Slot, Value_Slot);
   type Slot_Kinds is array (Argument_Index) of Slot_Kind;
   type Slot_Counts is array (Argument_Index) of Natural;

   type Root_Command is limited private
   with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);

   type Command_Handle is private;
   type Flag_Handle is private;
   type Value_Handle is private;

   ---------------------------------------------------------------------------
   --  Model (ghost)
   ---------------------------------------------------------------------------

   --  Initialized and not destroyed (and the arena invariant holds).
   function Is_Live (Root : Root_Command) return Boolean
   with Ghost, Global => null;

   --  The root owns no heap object.
   function Is_Reclaimed (Root : Root_Command) return Boolean
   with Ghost, Global => null;

   function Identity (Root : Root_Command) return Root_Identity
   with Ghost, Global => null;

   function Kinds (Root : Root_Command) return Slot_Kinds
   with Ghost, Global => null;

   --  Parsed state of every slot (False / 0 for an unused slot).
   function Presences (Root : Root_Command) return Conditions.Presence_Array
   with Ghost, Global => null;

   function Counts (Root : Root_Command) return Slot_Counts
   with Ghost, Global => null;

   function Command_Count (Root : Root_Command) return Command_Count_Type
   with Global => null;

   function Argument_Count (Root : Root_Command) return Argument_Count_Type
   with Global => null;

   function Rule_Count (Root : Root_Command) return Rule_Count_Type
   with Global => null;

   --  Last identity issued (initial value unknown to the clients).
   function Last_Issued return Root_Identity
   with Ghost, Global => Identity_State;

   function Identity_Of (Handle : Command_Handle) return Root_Identity
   with Ghost, Global => null;
   function Identity_Of (Handle : Flag_Handle) return Root_Identity
   with Ghost, Global => null;
   function Identity_Of (Handle : Value_Handle) return Root_Identity
   with Ghost, Global => null;

   function Index_Of (Handle : Command_Handle) return Command_Index
   with Ghost, Global => null;
   function Index_Of (Handle : Flag_Handle) return Argument_Index
   with Ghost, Global => null;
   function Index_Of (Handle : Value_Handle) return Argument_Index
   with Ghost, Global => null;

   --  Membership: the handle was issued by this root, since its last Initialize.
   function Owns (Root : Root_Command; Handle : Command_Handle) return Boolean
   is (Is_Live (Root)
       and then Identity_Of (Handle) = Identity (Root)
       and then Index_Of (Handle) <= Command_Count (Root))
   with Ghost;

   function Owns (Root : Root_Command; Handle : Flag_Handle) return Boolean
   is (Is_Live (Root)
       and then Identity_Of (Handle) = Identity (Root)
       and then Index_Of (Handle) <= Argument_Count (Root)
       and then Kinds (Root) (Index_Of (Handle)) = Flag_Slot)
   with Ghost;

   function Owns (Root : Root_Command; Handle : Value_Handle) return Boolean
   is (Is_Live (Root)
       and then Identity_Of (Handle) = Identity (Root)
       and then Index_Of (Handle) <= Argument_Count (Root)
       and then Kinds (Root) (Index_Of (Handle)) = Value_Slot)
   with Ghost;

   ---------------------------------------------------------------------------
   --  Lifetime
   ---------------------------------------------------------------------------

   procedure Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle)
   with
     Global => (In_Out => Identity_State),
     Pre    => Is_Reclaimed (Root),
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Successor (Last_Issued'Old))
       and then Last_Issued = Identity (Root)
       and then Command_Count (Root) = 1
       and then Argument_Count (Root) = 0
       and then Rule_Count (Root) = 0
       and then Kinds (Root) = [Argument_Index => Empty_Slot]
       and then Owns (Root, Main);

   procedure Destroy (Root : in out Root_Command)
   with Global => null, Post => not Is_Live (Root) and then Is_Reclaimed (Root);

   ---------------------------------------------------------------------------
   --  Declaration (the tree only grows: a handle stays valid until Destroy)
   ---------------------------------------------------------------------------

   procedure Add_Subcommand
     (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type; Child : out Command_Handle)
   with
     Global => null,
     Pre    => Owns (Root, Parent) and then Command_Count (Root) < MAX_COMMANDS,
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old + 1
        and Argument_Count (Root) = Argument_Count (Root)'Old
        and Rule_Count (Root) = Rule_Count (Root)'Old
        and Kinds (Root) = Kinds (Root)'Old
        and Presences (Root) = Presences (Root)'Old
        and Counts (Root) = Counts (Root)'Old)
       and then Owns (Root, Child)
       and then Index_Of (Child) = Command_Count (Root);

   procedure Add_Flag (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Flag : out Flag_Handle)
   with
     Global => null,
     Pre    => Owns (Root, Owner) and then Argument_Count (Root) < Conditions.MAX_ARGUMENTS,
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old
        and Argument_Count (Root) = Argument_Count (Root)'Old + 1
        and Rule_Count (Root) = Rule_Count (Root)'Old
        and Kinds (Root) = (Kinds (Root)'Old with delta Argument_Count (Root) => Flag_Slot)
        and Presences (Root) = Presences (Root)'Old
        and Counts (Root) = Counts (Root)'Old)
       and then Owns (Root, Flag)
       and then Index_Of (Flag) = Argument_Count (Root);

   procedure Add_Value
     (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Value : out Value_Handle)
   with
     Global => null,
     Pre    => Owns (Root, Owner) and then Argument_Count (Root) < Conditions.MAX_ARGUMENTS,
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old
        and Argument_Count (Root) = Argument_Count (Root)'Old + 1
        and Rule_Count (Root) = Rule_Count (Root)'Old
        and Kinds (Root) = (Kinds (Root)'Old with delta Argument_Count (Root) => Value_Slot)
        and Presences (Root) = Presences (Root)'Old
        and Counts (Root) = Counts (Root)'Old)
       and then Owns (Root, Value)
       and then Index_Of (Value) = Argument_Count (Root);

   --  A condition leaf on a declared argument (the caller owns the result
   --  until Add_Rule takes it).
   function Present (Root : Root_Command; Flag : Flag_Handle) return Conditions.Condition_Ptr
   with Global => null, Pre => Owns (Root, Flag), Post => Conditions.Well_Formed (Present'Result);

   function Present (Root : Root_Command; Value : Value_Handle) return Conditions.Condition_Ptr
   with Global => null, Pre => Owns (Root, Value), Post => Conditions.Well_Formed (Present'Result);

   --  Ownership of Rule moves into the root.
   procedure Add_Rule (Root : in out Root_Command; Rule : in out Conditions.Condition_Ptr)
   with
     Global => null,
     Pre    => Is_Live (Root) and then Rule_Count (Root) < MAX_RULES and then Conditions.Well_Formed (Rule),
     Post   =>
       (Rule = null
        and Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old
        and Argument_Count (Root) = Argument_Count (Root)'Old
        and Rule_Count (Root) = Rule_Count (Root)'Old + 1
        and Kinds (Root) = Kinds (Root)'Old
        and Presences (Root) = Presences (Root)'Old
        and Counts (Root) = Counts (Root)'Old);

   ---------------------------------------------------------------------------
   --  Run (what the parser does to the tree) and handler-side reads
   ---------------------------------------------------------------------------

   procedure Record_Flag (Root : in out Root_Command; Flag : Flag_Handle)
   with
     Global => null,
     Pre    => Owns (Root, Flag) and then Flag_Count (Root, Flag) < Natural'Last,
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old
        and Argument_Count (Root) = Argument_Count (Root)'Old
        and Rule_Count (Root) = Rule_Count (Root)'Old
        and Kinds (Root) = Kinds (Root)'Old
        and Presences (Root) = (Presences (Root)'Old with delta Index_Of (Flag) => True)
        and Counts (Root) = (Counts (Root)'Old with delta Index_Of (Flag) => Counts (Root)'Old (Index_Of (Flag)) + 1));

   procedure Record_Value (Root : in out Root_Command; Value : Value_Handle; Text : String_Type)
   with
     Global => null,
     Pre    => Owns (Root, Value),
     Post   =>
       (Is_Live (Root)
        and Identity (Root) = Identity (Root)'Old
        and Command_Count (Root) = Command_Count (Root)'Old
        and Argument_Count (Root) = Argument_Count (Root)'Old
        and Rule_Count (Root) = Rule_Count (Root)'Old
        and Kinds (Root) = Kinds (Root)'Old
        and Presences (Root) = (Presences (Root)'Old with delta Index_Of (Value) => True)
        and Counts (Root) = Counts (Root)'Old);

   function Get_Flag (Root : Root_Command; Flag : Flag_Handle) return Boolean
   with Global => null, Pre => Owns (Root, Flag), Post => Get_Flag'Result = Presences (Root) (Index_Of (Flag));

   function Flag_Count (Root : Root_Command; Flag : Flag_Handle) return Natural
   with Global => null, Pre => Owns (Root, Flag), Post => Flag_Count'Result = Counts (Root) (Index_Of (Flag));

   function Has_Value (Root : Root_Command; Value : Value_Handle) return Boolean
   with Global => null, Pre => Owns (Root, Value), Post => Has_Value'Result = Presences (Root) (Index_Of (Value));

   function Get_Value (Root : Root_Command; Value : Value_Handle) return String_Type
   with Global => null, Pre => Owns (Root, Value) and then Has_Value (Root, Value);

   function Get_Name (Root : Root_Command; Command : Command_Handle) return String_Type
   with Global => null, Pre => Owns (Root, Command);

   --  Every registered rule holds on the current presences.
   function Rules_Hold (Root : Root_Command) return Boolean
   with Global => null, Pre => Is_Live (Root);

private

   use type Arguments.Argument_Ptr;

   type Command_Handle is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Command_Index := Command_Index'First;
   end record;

   type Flag_Handle is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Argument_Index := Argument_Index'First;
   end record;

   type Value_Handle is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Argument_Index := Argument_Index'First;
   end record;

   --  An explicit default: on the private-wrapper backends (uxstring,
   --  wide_wide_string) GNATprove cannot see that String_Type is default
   --  initialized, so the Default_Initial_Condition of Root_Command needs it.
   type Command_Entry is record
      Name   : String_Type := Null_String_Value;
      Parent : Command_Count_Type := 0;
   end record;

   type Command_Table is array (Command_Index) of Command_Entry;
   type Argument_Table is array (Argument_Index) of Arguments.Argument_Ptr;
   type Argument_Owners is array (Argument_Index) of Command_Count_Type;
   type Rule_Table is array (Rule_Index) of Conditions.Condition_Ptr;

   type Root_Command is limited record
      Identity      : Root_Identity := NO_IDENTITY;
      Commands      : Command_Table;
      Command_Count : Command_Count_Type := 0;
      Arguments     : Argument_Table;
      Owners        : Argument_Owners := [others => 0];
      Arg_Count     : Argument_Count_Type := 0;
      Rules         : Rule_Table;
      Rule_Count    : Rule_Count_Type := 0;
   end record;

   function Slot_Kind_Of (Item : access constant Arguments.Abstract_Argument'Class) return Slot_Kind
   is (if Item = null
       then Empty_Slot
       elsif Item.all in Arguments.Flag_Argument'Class
       then Flag_Slot
       elsif Item.all in Arguments.Value_Argument'Class
       then Value_Slot
       else Empty_Slot)
   with Ghost;

   --  Arena invariant of a live root: slots in use hold an object of a known
   --  kind, the other slots are null; every rule in use is well formed.
   function Is_Live (Root : Root_Command) return Boolean
   is (Root.Identity /= NO_IDENTITY
       and then Root.Command_Count >= 1
       and then (for all I in Argument_Index =>
                   (if I <= Root.Arg_Count
                    then Slot_Kind_Of (Root.Arguments (I)) /= Empty_Slot
                    else Root.Arguments (I) = null))
       and then (for all I in Rule_Index =>
                   (if I <= Root.Rule_Count
                    then Conditions.Well_Formed (Root.Rules (I))
                    else Root.Rules (I) = null)));

   function Is_Reclaimed (Root : Root_Command) return Boolean
   is ((for all I in Argument_Index => Root.Arguments (I) = null)
       and then (for all I in Rule_Index => Root.Rules (I) = null));

   function Identity (Root : Root_Command) return Root_Identity
   is (Root.Identity);

   function Kinds (Root : Root_Command) return Slot_Kinds
   is ([for I in Argument_Index => Slot_Kind_Of (Root.Arguments (I))]);

   function Presences (Root : Root_Command) return Conditions.Presence_Array
   is ([for I in Argument_Index => (if Root.Arguments (I) = null then False else Root.Arguments (I).Present)]);

   function Counts (Root : Root_Command) return Slot_Counts
   is ([for I in Argument_Index =>
          (if Slot_Kind_Of (Root.Arguments (I)) = Flag_Slot
           then Arguments.Flag_Argument (Root.Arguments (I).all).Count
           else 0)]);

   function Command_Count (Root : Root_Command) return Command_Count_Type
   is (Root.Command_Count);

   function Argument_Count (Root : Root_Command) return Argument_Count_Type
   is (Root.Arg_Count);

   function Rule_Count (Root : Root_Command) return Rule_Count_Type
   is (Root.Rule_Count);

   function Identity_Of (Handle : Command_Handle) return Root_Identity
   is (Handle.Identity);
   function Identity_Of (Handle : Flag_Handle) return Root_Identity
   is (Handle.Identity);
   function Identity_Of (Handle : Value_Handle) return Root_Identity
   is (Handle.Identity);

   function Index_Of (Handle : Command_Handle) return Command_Index
   is (Handle.Index);
   function Index_Of (Handle : Flag_Handle) return Argument_Index
   is (Handle.Index);
   function Index_Of (Handle : Value_Handle) return Argument_Index
   is (Handle.Index);

   function Get_Flag (Root : Root_Command; Flag : Flag_Handle) return Boolean
   is (Arguments.Flag_Argument (Root.Arguments (Flag.Index).all).Present);

   function Flag_Count (Root : Root_Command; Flag : Flag_Handle) return Natural
   is (Arguments.Flag_Argument (Root.Arguments (Flag.Index).all).Count);

   function Has_Value (Root : Root_Command; Value : Value_Handle) return Boolean
   is (Arguments.Value_Argument (Root.Arguments (Value.Index).all).Present);

   function Get_Value (Root : Root_Command; Value : Value_Handle) return String_Type
   is (Arguments.Value_Argument (Root.Arguments (Value.Index).all).Value);

   function Get_Name (Root : Root_Command; Command : Command_Handle) return String_Type
   is (Root.Commands (Command.Index).Name);

end Ki051.Roots;
