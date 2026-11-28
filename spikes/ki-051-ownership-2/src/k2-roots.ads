--  The root: a limited owner of its arena (arguments), its commands and its
--  handler bindings. Initialize issues a fresh identity (oracle a); Destroy
--  frees everything; Run (oracle e) is a function with side effects that
--  parses the tokens into the arena, then calls the selected command's handler
--  through its binding (oracle d).
--
--  Captured handles travel by value: a binding (K2.Roots.Bindings) stores the
--  handler's environment (a record of handles) next to its access-to-subprogram,
--  and Run passes both, with the arena as the read-only Values view. No library
--  variable is read on the callback path (ADR-0042) and the handler still uses
--  captured handles only (ADR-0015). Bind proves that the environment is owned
--  by the root; the call into the handler is the ADR-0042 boundary (the body of
--  Invoke in K2.Roots.Bindings is SPARK_Mode Off), see README.md, "T1".
--  Declarations only extend the view (Extends) and a run leaves it unchanged,
--  so a binding proved valid at Bind stays valid; that last step is not
--  re-proved at the call (a dispatching ghost validity cannot be proved to
--  terminate, and type invariants on tagged types are not supported).
with String_Types; use String_Types;
with K2.Arguments;
with K2.Arenas; use K2.Arenas;
with K2.Handlers; use K2.Handlers;
with K2.Identities; use K2.Identities;

package K2.Roots
  with SPARK_Mode
is

   MAX_COMMANDS : constant := 8;

   subtype Command_Index is Positive range 1 .. MAX_COMMANDS;
   subtype Command_Count_Type is Natural range 0 .. MAX_COMMANDS;

   ---------------------------------------------------------------------------
   --  Root
   ---------------------------------------------------------------------------

   type Root_Command is limited private
   with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);

   type Command_Handle is private;

   function Is_Live (Root : Root_Command) return Boolean
   with Ghost, Global => null;

   function Is_Reclaimed (Root : Root_Command) return Boolean
   with Ghost, Global => null;

   function Values_View (Root : Root_Command) return Decl_View
   with Ghost, Global => null;

   function Identity (Root : Root_Command) return Root_Identity
   is (Values_View (Root).Identity)
   with Ghost;

   function Command_Count (Root : Root_Command) return Command_Count_Type
   with Ghost, Global => null;

   function Identity_Of (Cmd : Command_Handle) return Root_Identity
   with Ghost, Global => null;

   function Index_Of (Cmd : Command_Handle) return Command_Index
   with Ghost, Global => null;

   function Owns (Root : Root_Command; Cmd : Command_Handle) return Boolean
   is (Is_Live (Root) and then Identity_Of (Cmd) = Identity (Root) and then Index_Of (Cmd) <= Command_Count (Root))
   with Ghost;

   --  Slots allocated by the arena (size oracle).
   function Capacity (Root : Root_Command) return Argument_Count
   with Global => null;

   procedure Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle)
   with
     Always_Terminates,
     Global => (In_Out => Issuer_State),
     Pre    => Is_Reclaimed (Root) and then Last_Issued < MAX_IDENTITY,
     Post   =>
       Is_Live (Root)
       and then Last_Issued = Last_Issued'Old + 1
       and then Identity (Root) = Last_Issued
       and then Command_Count (Root) = 1
       and then Values_View (Root).Count = 0
       and then Owns (Root, Main);

   --  Total: frees the arena, the bindings, and forgets the identity.
   procedure Destroy (Root : in out Root_Command)
   with Always_Terminates, Global => null, Post => not Is_Live (Root) and then Is_Reclaimed (Root);

   procedure Add_Subcommand
     (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type; Child : out Command_Handle)
   with
     Always_Terminates,
     Global => null,
     Pre    => Owns (Root, Parent) and then Command_Count (Root) < MAX_COMMANDS,
     Post   =>
       Is_Live (Root)
       and then Command_Count (Root) = Command_Count (Root)'Old + 1
       and then Values_View (Root) = Values_View (Root)'Old
       and then Owns (Root, Child);

   --  Declaration through the root: the root makes and owns the object.
   procedure Add_Flag (Root : in out Root_Command; Owner : Command_Handle; Name : String_Type; Flag : out Flag_Handle)
   with
     Always_Terminates,
     Global => null,
     Pre    => Owns (Root, Owner) and then Values_View (Root).Count < MAX_ARGUMENTS,
     Post   =>
       Is_Live (Root)
       and then Command_Count (Root) = Command_Count (Root)'Old
       and then Extends (Values_View (Root), Values_View (Root)'Old)
       and then Values_View (Root).Count = Values_View (Root)'Old.Count + 1
       and then Owns_Flag (Values_View (Root), Flag)
       and then Index_Of (Flag.Ref) = Values_View (Root).Count;

   --  For the typed generics: Item is copied into the arena with Desc.
   procedure Insert_Argument
     (Root  : in out Root_Command;
      Owner : Command_Handle;
      Item  : Arguments.Abstract_Argument'Class;
      Desc  : Descriptor;
      Ref   : out Slot_Ref)
   with
     Always_Terminates,
     Global => null,
     Pre    => Owns (Root, Owner) and then Values_View (Root).Count < MAX_ARGUMENTS and then Desc.Kind /= No_Family,
     Post   =>
       Is_Live (Root)
       and then Command_Count (Root) = Command_Count (Root)'Old
       and then Extends (Values_View (Root), Values_View (Root)'Old)
       and then Values_View (Root).Count = Values_View (Root)'Old.Count + 1
       and then Values_View (Root).Descs (Values_View (Root).Count) = Desc
       and then Refers (Values_View (Root), Ref)
       and then Index_Of (Ref) = Values_View (Root).Count;

   --  A read outside Run (after it), on the root's values.
   function Get_Flag (Root : Root_Command; Flag : Flag_Handle) return Boolean
   with Global => null, Pre => Is_Live (Root) and then Owns_Flag (Values_View (Root), Flag);

   --  Parses Tokens (a token naming a command selects it), then calls the
   --  selected command's handler, if any, with Context. PARSE_ERROR on a
   --  rejected token. Not Always_Terminates: it calls user code (ADR-0042).
   function Run (Root : in out Root_Command; Tokens : Token_List; Context : in out Execution_Context) return Exit_Code
   with
     Side_Effects,
     Global => null,
     Pre    => Is_Live (Root),
     Post   =>
       Is_Live (Root)
       and then Command_Count (Root) = Command_Count (Root)'Old
       and then Values_View (Root) = Values_View (Root)'Old;

private

   --  The class of bindings, closed: declared here, extended only by the
   --  generic child K2.Roots.Bindings (no client can derive from it).
   type Abstract_Binding is abstract tagged null record;

   --  Calls user code (through an access-to-subprogram): no termination claim.
   --  Concrete (empty body) because an abstract subprogram cannot carry the
   --  aspect; every binding overrides it.
   procedure Invoke (Binding : Abstract_Binding; Values : Arena; Context : in out Execution_Context)
   with
     Always_Terminates => False,
     Global            => null,
     Pre'Class         => Is_Valid (Values);

   type Binding_Ptr is access Abstract_Binding'Class;

   type Command_Handle is record
      Identity : Root_Identity := NO_IDENTITY;
      Index    : Command_Index := Command_Index'First;
   end record;

   function Identity_Of (Cmd : Command_Handle) return Root_Identity
   is (Cmd.Identity);

   function Index_Of (Cmd : Command_Handle) return Command_Index
   is (Cmd.Index);

   type Command_Entry is record
      Name   : String_Type := Null_String_Value;
      Parent : Command_Count_Type := 0;
   end record;

   type Command_Table is array (Command_Index) of Command_Entry;
   type Binding_Table is array (Command_Index) of Binding_Ptr;

   type Root_Command is limited record
      Arena         : Arenas.Arena;
      Commands      : Command_Table;
      Command_Count : Command_Count_Type := 0;
      Bindings      : Binding_Table;
   end record;

   function Values_View (Root : Root_Command) return Decl_View
   is (View (Root.Arena));

   function Command_Count (Root : Root_Command) return Command_Count_Type
   is (Root.Command_Count);

   function Is_Live (Root : Root_Command) return Boolean
   is (Is_Valid (Root.Arena)
       and then View (Root.Arena).Identity /= NO_IDENTITY
       and then Root.Command_Count >= 1
       and then (for all C in Command_Index => (if C > Root.Command_Count then Root.Bindings (C) = null)));

   function Is_Reclaimed (Root : Root_Command) return Boolean
   is (Is_Valid (Root.Arena)
       and then Arenas.Is_Reclaimed (Root.Arena)
       and then (for all C in Command_Index => Root.Bindings (C) = null));

   function Capacity (Root : Root_Command) return Argument_Count
   is (Arenas.Capacity (Root.Arena));

end K2.Roots;
