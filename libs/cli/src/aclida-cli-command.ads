-------------------------------------------------------------------------------
--  Aclida.CLI.Command - Hierarchical Command Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Hierarchical command system with multi-level nesting support.
--
--  @description
--  This package provides the command structure for CLI applications.
--  Commands can have:
--    - Name, description, and aliases
--    - Subcommands (child commands) with unlimited nesting depth
--    - Arguments, options, and flags collections
--    - Parent/child relationships for hierarchy navigation
--
--  The design uses index-based references for SPARK compatibility:
--    - Commands are stored in a Command_Registry
--    - Subcommands are referenced by Command_Id (index)
--    - This avoids recursive types while maintaining hierarchy
--
--  Command Resolution:
--    - Resolves command path from parsed input (e.g., "app cmd1 subcmd2")
--    - Matches command names at each hierarchy level
--    - Supports strict mode (error on unknown subcommand) by default
--
--  Requirements Coverage:
--    - FUNC-CMD-001: Hierarchical model with unlimited nesting depth @relation(FUNC-CMD-001)
--    - FUNC-CMD-002: Command aliases @relation(FUNC-CMD-002)
--    - FUNC-CMD-003: Command categories for organized help @relation(FUNC-CMD-003)
--    - FUNC-CMD-008: Subcommand aliases @relation(FUNC-CMD-008)
--    - FUNC-CMD-006: Direct mode (root command without subcommands) @relation(FUNC-CMD-006)
--    - FUNC-CMD-007: Hybrid mode (root with arguments AND subcommands) @relation(FUNC-CMD-007)
--    - REQ-TOPIC-002: Mode_Topic literal (declared help-only topics) @relation(REQ-TOPIC-002)
--    - REQ-TOPIC-003: Make_Topic factory (no handler slot) @relation(REQ-TOPIC-003)
--    - FUNC-PARSE-006: Ambiguity resolution (subcommand vs argument) @relation(FUNC-PARSE-006)
--
--  Example:
--    Registry : Command_Registry;   --  empty by default initialisation
--    Root_Id : Command_Id;
--    Initialize_Root (Registry, Make_Root_Command ("myapp", "My application"), Root_Id);
--    Sub_Id : Command_Id;
--    Add_Subcommand (Registry, Root_Id,
--                    Make_Command ("serve", "Start server"), Sub_Id);

with Ada.Containers;
with SPARK.Containers.Formal.Unbounded_Vectors;
with SPARK.Containers.Formal.Vectors;
with Aclida_Cli_Config;
with Aclida.CLI.Arguments;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Prerequisites;
with Aclida.Defaults;
with Aclida.Containers.String_Vectors;

package Aclida.CLI.Command
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Arguments.Category_Access;

   package AST renames Aclida.CLI.Parsing.AST;
   package Par renames Aclida.CLI.Parsing.Parser;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of commands in a registry
   Max_Commands : constant := Aclida_Cli_Config.Max_Commands;

   --  Maximum number of aliases per command
   Max_Aliases : constant := Aclida_Cli_Config.Max_Aliases;

   --  Maximum number of subcommand references per command
   Max_Subcommands : constant := Aclida_Cli_Config.Max_Subcommands;

   --  Maximum command path depth (for resolution)
   Max_Path_Depth : constant := Aclida_Cli_Config.Max_Path_Depth;

   --  Maximum number of declared exit codes per command @relation(REQ-EXIT-002)
   Max_Exit_Codes : constant := Aclida_Cli_Config.Max_Exit_Codes;

   ---------------------------------------------------------------------------
   --  Command Mode Types (FUNC-CMD-006, FUNC-CMD-007) @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
   --  @relation(REQ-TOPIC-002)
   ---------------------------------------------------------------------------

   --  Command execution mode determines how arguments are resolved.
   --  Mode_Topic marks a declared help-only topic (REQ-TOPIC-002): the
   --  entry is registered like a subcommand but never executes — no
   --  handler may be attached (handler-taking registration asserts), and
   --  dispatch emits the long description (REQ-TOPIC-004).  Topics are
   --  declared explicitly, never inferred from a missing handler.
   type Command_Mode is
     (Mode_Normal, -- standard hierarchical mode
      Mode_Direct, -- all positional arguments are treated as command arguments
      Mode_Hybrid, -- subcommands are checked first; if no match is found,
      --  the argument is treated as a positional argument
      Mode_Topic); -- declared help-only topic @relation(REQ-TOPIC-002)

   ---------------------------------------------------------------------------
   --  Command Identifier Types
   ---------------------------------------------------------------------------

   --  Extended index including "no command" sentinel
   subtype Command_Id_Extended is Natural range 0 .. Max_Commands;

   --  Unique identifier for a command in the registry
   subtype Command_Id is Command_Id_Extended range 1 .. Max_Commands;

   --  Sentinel for "no command"
   No_Command : constant Command_Id_Extended := 0;

   ---------------------------------------------------------------------------
   --  Alias Vector Type
   ---------------------------------------------------------------------------

   --  Bounded vector of aliases: UTF-8 texts (ADR-0045, O-U5b-3)
   subtype Alias_Vector is Aclida.Containers.String_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Subcommand Reference Vector Type
   ---------------------------------------------------------------------------

   --  Equality for command IDs
   function Ids_Equal (Left, Right : Command_Id) return Boolean
   is (Left = Right);

   --  Bounded vector of subcommand IDs
   package Subcommand_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Command_Id, "=" => Ids_Equal);

   subtype Subcommand_Vector is Subcommand_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Exit Code Declaration Types @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   --  Exit status subtype carried by a declared exit code entry.  This is
   --  the same subtype published by Root_Command and Aclida.Defaults.
   subtype Exit_Code is Aclida.Defaults.Exit_Code;
   use type Exit_Code;

   --  One declared exit code: numeric status plus documentation text.
   --  Declarations are metadata only: they describe the contract a command's
   --  handler documents via Aclida.CLI.Context.Request_Exit /
   --  Set_Exit_Code, and are surfaced by the help system.  @relation(REQ-EXIT-001)
   --  Private: the description is UTF-8 text held in private storage (ADR-0045 A9).
   --  The bundle flag is set by Set_Exit_Code_Style; explicit Add_Exit_Code clears it
   --  and a style change only replaces/removes entries carrying it. @relation(REQ-EXIT-004)
   type Exit_Code_Entry is private;

   function Make_Exit_Code_Entry
     (Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String; From_Style : Boolean := False) return Exit_Code_Entry
   with Post => Entry_Code (Make_Exit_Code_Entry'Result) = Code;

   function Entry_Code (Item : Exit_Code_Entry) return Exit_Code
   with Global => null;

   function Entry_Description (Item : Exit_Code_Entry) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Entry_Description'Result'First = 1;

   function Entry_From_Style (Item : Exit_Code_Entry) return Boolean
   with Global => null;

   --  Equality for exit code entries (code identity only; description and
   --  bundle-flag differences are not discriminated by container equality)
   function Exit_Code_Entries_Equal (Left, Right : Exit_Code_Entry) return Boolean
   is (Entry_Code (Left) = Entry_Code (Right));

   --  Conventional bundle flavour installed by Set_Exit_Code_Style
   --  @relation(REQ-EXIT-004)
   type Exit_Code_Style is
     (Style_None,      --  clear previously installed bundle entries
      Style_Plain,     --  conventional 0/1/2/3/4 set (Exit_Success .. Exit_Hook_Rejected)
      Style_Sysexits); --  BSD sysexits 64..78 conventional description set

   --  Outcome of the never-failing declaration overload (llr_7_exit_codes.16):
   --  Declared when the code was stored; Rejected_Reserved when the code is
   --  part of the reserved framework set; Rejected_Capacity when the table is
   --  full and the code is not already declared.  A rejection changes nothing:
   --  redeclaring an existing non-reserved code on a full table still reports
   --  Declared (last-write-wins consumes no capacity).
   type Exit_Code_Declaration_Status is (Declared, Rejected_Reserved, Rejected_Capacity);

   --  Contiguous result array (ascending by Code) returned by accessors
   type Exit_Code_Entry_Array is array (Natural range <>) of Exit_Code_Entry;

   --  Declared exit codes of one command and the installed bundle style, as
   --  an opaque store.  Its representation is private: the entries and the
   --  style are reached only through the Exit Code subprograms below, so
   --  Add_Exit_Code's validation cannot be bypassed by writing them
   --  field-wise.  Whole-value assignment of a store is permitted and safe:
   --  it copies the entries and the style together, a state that was already
   --  validated and is self-consistent.  @relation(REQ-EXIT-002)
   type Exit_Code_Store is private;

   ---------------------------------------------------------------------------
   --  Command Type
   ---------------------------------------------------------------------------

   --  Represents a CLI command with its metadata and relationships.
   --  Commands can have subcommands (referenced by ID) forming a hierarchy.
   --  The representation is private: the fields are reached through the
   --  accessors below, and the topology (parent, subcommands, root status) is
   --  decided by the registry only (Add_Subcommand, Initialize_Root).
   type Command is private;

   ---------------------------------------------------------------------------
   --  Command Creation
   ---------------------------------------------------------------------------

   --  Create a command with name and description (Normal mode)
   function Make_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   with
     Post =>
       Get_Name (Make_Command'Result) = Name
       and then Get_Description (Make_Command'Result) = Description
       and then not Is_Root_Command (Make_Command'Result)
       and then Get_Mode (Make_Command'Result) = Mode_Normal;

   --  Create a root command (application entry point, Normal mode)
   function Make_Root_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   with
     Post =>
       Get_Name (Make_Root_Command'Result) = Name
       and then Is_Root_Command (Make_Root_Command'Result)
       and then Get_Mode (Make_Root_Command'Result) = Mode_Normal;

   --  Create a direct mode command (FUNC-CMD-006) @relation(FUNC-CMD-006)
   --  No subcommand resolution, all positional args go to handler.
   function Make_Direct_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   with Post => Get_Name (Make_Direct_Command'Result) = Name and then Is_Direct_Mode (Make_Direct_Command'Result);

   --  Create a hybrid mode command (FUNC-CMD-007) @relation(FUNC-CMD-007)
   --  Supports both subcommands and positional arguments.
   function Make_Hybrid_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   with Post => Get_Name (Make_Hybrid_Command'Result) = Name and then Is_Hybrid_Mode (Make_Hybrid_Command'Result);

   --  Create a help-only topic (REQ-TOPIC-002) @relation(REQ-TOPIC-002) @relation(REQ-TOPIC-003)
   --  Declared non-executable, help-only entry: registered like any
   --  subcommand, but no handler may be attached (the handler-taking
   --  registration entry points assert this) and dispatch emits the
   --  long description verbatim (REQ-TOPIC-004).  Description is the
   --  short listing text (REQ-TOPIC-006); Long_Description is the
   --  free-form text emitted on dispatch (REQ-TOPIC-004).  Signature
   --  mirrors the factory family (Make_Command onwards): Name first,
   --  short Description second, Long_Description last.
   function Make_Topic
     (Name             : Aclida.UTF_8.UTF_8_String;
      Description      : Aclida.UTF_8.UTF_8_String := "";
      Long_Description : Aclida.UTF_8.UTF_8_String := "") return Command
   with
     Post =>
       Get_Mode (Make_Topic'Result) = Mode_Topic
       and then Get_Name (Make_Topic'Result) = Name
       and then Get_Description (Make_Topic'Result) = Description
       and then Get_Long_Description (Make_Topic'Result) = Long_Description;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   --  Get command name.
   function Get_Name (Cmd : Command) return Aclida.UTF_8.UTF_8_String;

   --  Get command short description.
   function Get_Description (Cmd : Command) return Aclida.UTF_8.UTF_8_String;

   --  Get command long description (empty if not set).
   function Get_Long_Description (Cmd : Command) return Aclida.UTF_8.UTF_8_String;

   --  Check if command has a long description set
   function Has_Long_Description (Cmd : Command) return Boolean;

   --  Check if command is a root command
   function Is_Root_Command (Cmd : Command) return Boolean;

   --  Get command execution mode
   function Get_Mode (Cmd : Command) return Command_Mode;

   --  Check if command is in direct mode
   function Is_Direct_Mode (Cmd : Command) return Boolean;

   --  Check if command is in hybrid mode
   function Is_Hybrid_Mode (Cmd : Command) return Boolean;

   --  Check if command is a declared help-only topic @relation(REQ-TOPIC-002)
   function Is_Topic_Mode (Cmd : Command) return Boolean;

   --  Check if command is deprecated
   function Is_Deprecated (Cmd : Command) return Boolean;

   --  Check if command is hidden from help output
   function Is_Hidden (Cmd : Command) return Boolean;

   --  Get deprecation message (empty if not deprecated or no message).
   function Get_Deprecation_Message (Cmd : Command) return Aclida.UTF_8.UTF_8_String;

   --  Get command category reference (null if uncategorised).
   --  See Aclida.CLI.Arguments.Category_Description for the record shape.
   function Get_Category (Cmd : Command) return Aclida.CLI.Arguments.Category_Access;

   --  Check if command has a category set
   function Has_Category (Cmd : Command) return Boolean;

   --  Check if command has subcommands
   function Has_Subcommands (Cmd : Command) return Boolean;

   --  Get number of subcommands
   function Subcommand_Count (Cmd : Command) return Natural
   with Post => Subcommand_Count'Result <= Max_Subcommands;

   --  Get subcommand ID by index (1-based)
   function Get_Subcommand_Id (Cmd : Command; Index : Positive) return Command_Id
   with Pre => Index <= Subcommand_Count (Cmd);

   --  Get number of aliases
   function Alias_Count (Cmd : Command) return Natural;

   --  Get alias by index (1-based).
   function Get_Alias (Cmd : Command; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Alias_Count (Cmd);

   ---------------------------------------------------------------------------
   --  Command Modification
   ---------------------------------------------------------------------------

   --  Add an alias to the command
   procedure Add_Alias (Cmd : in out Command; Alias : Aclida.UTF_8.UTF_8_String)
   with Pre => Alias_Count (Cmd) < Max_Aliases, Post => Alias_Count (Cmd) = Alias_Count (Cmd)'Old + 1;

   --  Number of option definitions of the command.
   function Option_Definition_Count (Cmd : Command) return Natural;

   --  Get the option definition at a 1-based index.
   function Get_Option_Definition (Cmd : Command; Index : Positive) return Par.Option_Def
   with Pre => Index <= Option_Definition_Count (Cmd);

   --  Replace the option definition at a 1-based index (the metadata of an option,
   --  e.g. its short name, changes in place).
   procedure Replace_Option_Definition (Cmd : in out Command; Index : Positive; Opt : Par.Option_Def)
   with Pre => Index <= Option_Definition_Count (Cmd);

   --  Add an option definition to the command
   procedure Add_Option (Cmd : in out Command; Opt : Par.Option_Def)
   with Pre => Option_Definition_Count (Cmd) < Par.Max_Options;

   ---------------------------------------------------------------------------
   --  Exit Code Declarations @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   --  Declare an exit code with a description for this command.
   --  Redeclaring an existing non-reserved Code replaces its Description
   --  (last-write-wins) and clears the bundle flag: explicit declarations
   --  take over bundle entries deterministically.  Reserved framework-class
   --  codes are rejected by the caller-proved precondition; use the
   --  Status-carrying overload instead when the code is application-chosen
   --  (llr_7_exit_codes.16).  The capacity precondition (length below
   --  Max_Exit_Codes or the code already declared) is also the overload's
   --  Rejected_Capacity path.
   --  @relation(REQ-EXIT-002)
   procedure Add_Exit_Code (Cmd : in out Command; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       (Get_Exit_Code_Count (Cmd) < Max_Exit_Codes or else Has_Exit_Code (Cmd, Code))
       and then not Aclida.Defaults.Is_Reserved_Exit_Code (Code),
     Post =>
       Get_Exit_Code_Count (Cmd) = Get_Exit_Code_Count (Cmd)'Old + Boolean'Pos (not Has_Exit_Code (Cmd, Code)'Old)
       and then Has_Exit_Code (Cmd, Code);

   --  Never-failing declaration form (llr_7_exit_codes.16): a reserved
   --  framework-class code changes nothing and reports Rejected_Reserved; a
   --  new code on a full table changes nothing and reports Rejected_Capacity;
   --  every other code is declared as by the procedure above and reports
   --  Declared (including a redeclaration on a full table).
   procedure Add_Exit_Code
     (Cmd         : in out Command;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Exit_Code_Declaration_Status);

   --  True if Code is declared on this command.  @relation(REQ-EXIT-002)
   --  Completed in the private part, where the store is visible.
   function Has_Exit_Code (Cmd : Command; Code : Exit_Code) return Boolean;

   --  Number of declared exit codes (bounded by Max_Exit_Codes).
   --  @relation(REQ-EXIT-002)
   --  Completed in the private part, where the store is visible.
   function Get_Exit_Code_Count (Cmd : Command) return Natural;

   --  Declared exit code entry by 1-based internal index.  Internal order is
   --  declaration order; the Help.Builder sorts ascending by Code for all
   --  rendered output.  @relation(REQ-EXIT-002)
   function Get_Exit_Code_Entry (Cmd : Command; Index : Positive) return Exit_Code_Entry
   with Pre => Index <= Get_Exit_Code_Count (Cmd);

   --  The installed conventional bundle flavour (llr_7_exit_codes.16).
   --  Style_None until Set_Exit_Code_Style installs one.  The framework
   --  reads it to select its own usage and hook-rejection codes, so the
   --  guarantee does not depend on which entries happen to be declared.
   --  Set_Exit_Code_Style is the only writer of the installed style.
   --  Completed in the private part, with the store.
   function Get_Exit_Code_Style (Cmd : Command) return Exit_Code_Style;

   --  True when Set_Exit_Code_Style (Cmd, Style) leaves a table within
   --  Max_Exit_Codes.  The style change drops the entries a previous bundle
   --  installed and keeps the explicitly declared ones; it then adds one
   --  entry for each code of the new bundle that no explicit entry declares.
   --  The table that results holds (explicit entries kept) + (bundle codes
   --  not declared explicitly) entries, and that sum is bounded.  It is the
   --  capacity rule of Add_Exit_Code applied to the bundle: Style_None adds
   --  nothing, Style_Plain adds at most 5 codes and Style_Sysexits at most 15
   --  (Max_Exit_Codes is at least 15, so a command with no explicit entry
   --  accepts every style).
   --  Completed in the private part, with the store.
   --  @relation(REQ-EXIT-004)
   function Can_Set_Exit_Code_Style (Cmd : Command; Style : Exit_Code_Style) return Boolean;

   --  Install a conventional exit-code bundle (or clear the previous one).
   --  This is the only writer of reserved framework-class entries
   --  (2/3/4 under Style_Plain, 64/78 under Style_Sysexits).
   --  * Style_Plain installs the conventional codes from Aclida.Defaults
   --    (Exit_Success/Exit_Failure/Exit_Usage_Error/Exit_Internal) with
   --    conventional short descriptions.
   --  * Style_Sysexits installs the BSD sysexits bundle (64..78) with
   --    conventional one-line descriptions (EX_USAGE, EX_DATAERR, ...).
   --  * Style_None removes every still-bundle-installed entry.
   --
   --  Bundle installation behaves like Add_Exit_Code for entries carrying
   --  the From_Style flag: bundle replacement never touches entries that
   --  were declared explicitly (flag cleared), so "bundle then customize"
   --  and "customize then bundle" are both deterministic.
   --
   --  The caller-proved precondition is the capacity rule (llr_7_exit_codes.16):
   --  the table that results must fit in Max_Exit_Codes (Can_Set_Exit_Code_Style).
   --  @relation(REQ-EXIT-004)
   procedure Set_Exit_Code_Style (Cmd : in out Command; Style : Exit_Code_Style)
   with Pre => Can_Set_Exit_Code_Style (Cmd, Style);

   --  Append a prerequisite to the command in evaluation order.
   --  @relation(FUNC-CMD-016)
   procedure Add_Prerequisite (Cmd : in out Command; Item : Aclida.CLI.Prerequisites.Prerequisite_Definition)
   with Pre => Prerequisite_Count (Cmd) < Aclida.CLI.Prerequisites.Max_Prerequisites_Per_Command;

   --  Get the number of registered prerequisites.
   --  @relation(FUNC-CMD-016)
   function Prerequisite_Count (Cmd : Command) return Natural;

   --  Get a prerequisite definition by 1-based index.
   --  @relation(FUNC-CMD-016)
   function Get_Prerequisite (Cmd : Command; Index : Positive) return Aclida.CLI.Prerequisites.Prerequisite_Definition
   with Pre => Index <= Prerequisite_Count (Cmd);

   --  Set command mode
   procedure Set_Mode (Cmd : in out Command; Mode : Command_Mode);

   --  Set direct mode (convenience)
   procedure Set_Direct_Mode (Cmd : in out Command)
   with Post => Is_Direct_Mode (Cmd);

   --  Set hybrid mode (convenience)
   procedure Set_Hybrid_Mode (Cmd : in out Command)
   with Post => Is_Hybrid_Mode (Cmd);

   --  Set long description for detailed help output.
   procedure Set_Long_Description (Cmd : in out Command; Long_Description : Aclida.UTF_8.UTF_8_String)
   with Post => Has_Long_Description (Cmd) or else Long_Description'Length = 0;

   --  Mark command as deprecated with optional message.
   procedure Set_Deprecated (Cmd : in out Command; Message : Aclida.UTF_8.UTF_8_String := "")
   with Post => Is_Deprecated (Cmd);

   --  Mark command as hidden (excluded from help output).
   procedure Set_Hidden (Cmd : in out Command; Hidden : Boolean := True)
   with Post => Is_Hidden (Cmd) = Hidden;

   --  Set category for help output grouping.  Category must point to a
   --  long-lived Aclida.CLI.Arguments.Category_Description constant, or be
   --  null to clear the category.
   procedure Set_Category (Cmd : in out Command; Category : Aclida.CLI.Arguments.Category_Access)
   with Post => (if Category /= null then Has_Category (Cmd));

   --  Unknown-parameter mode of the command (FUNC-PARSE-007).  The override
   --  flag tells whether the mode was set on this command (Set_Unknown_Mode),
   --  or is inherited from the root.
   function Get_Unknown_Mode (Cmd : Command) return Par.Unknown_Parameter_Mode;

   function Has_Unknown_Mode_Override (Cmd : Command) return Boolean;

   procedure Set_Unknown_Mode (Cmd : in out Command; Mode : Par.Unknown_Parameter_Mode)
   with Post => Par."=" (Get_Unknown_Mode (Cmd), Mode) and then Has_Unknown_Mode_Override (Cmd);

   --  Collector-mode warning on a collected surplus argument (FUNC-DIAG-013).
   --  The override flag tells whether it was set on this command.
   function Get_Collected_Warning (Cmd : Command) return Boolean;

   function Has_Collected_Warning_Override (Cmd : Command) return Boolean;

   procedure Set_Collected_Warning (Cmd : in out Command; Enabled : Boolean)
   with Post => Get_Collected_Warning (Cmd) = Enabled and then Has_Collected_Warning_Override (Cmd);

   ---------------------------------------------------------------------------
   --  Command Name Matching
   ---------------------------------------------------------------------------

   --  Check if a name matches this command (name or any alias)
   function Matches_Name (Cmd : Command; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   ---------------------------------------------------------------------------
   --  Command Vector Type (for Registry)
   ---------------------------------------------------------------------------

   --  Equality for commands (by name).  The contract states the definition, so
   --  the ghost lemmas below prove against it without an uncovered body in this spec.
   function Commands_Equal (Left, Right : Command) return Boolean
   with Post => Commands_Equal'Result = (Get_Name (Left) = Get_Name (Right));

   ---------------------------------------------------------------------------
   --  Command Registry
   ---------------------------------------------------------------------------

   --  Container for all commands in an application.
   --  Commands reference each other by ID for SPARK-compatible hierarchy.
   --  A declared object is empty: default initialisation (ADR-0043 D20a). The
   --  registry is about 9 MB under vss, so no function returns it by value (KI-037).
   --  Opaque: the entries are reached only through the accessors below.
   type Command_Registry is private;

   --  Get number of commands in registry
   function Command_Count (Registry : Command_Registry) return Natural;

   --  Get root command ID (No_Command if none)
   function Get_Root_Id (Registry : Command_Registry) return Command_Id_Extended;

   --  Check if registry has a root command
   function Has_Root (Registry : Command_Registry) return Boolean;

   --  Tree invariant (ghost): the command with ID 1 has no parent, and every
   --  other command's parent has a smaller ID.  The registry operations keep it
   --  (Initialize_Root, Add_Subcommand, Update_Command), and it bounds the walk
   --  up the parent chain.  Ghost: the proof uses it, the executable code does not.
   function Is_Tree (Registry : Command_Registry) return Boolean
   with Ghost;

   --  Get command by ID
   function Get_Command (Registry : Command_Registry; Id : Command_Id) return Command
   with Pre => Natural (Id) <= Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Registry Modification
   ---------------------------------------------------------------------------

   --  Empty the registry and create its root: one command, ID 1, no parent,
   --  no subcommand.  Metadata (name, mode, options, ...) is taken from Cmd;
   --  Is_Root, the parent (Command_Registry.Parents) and Subcommands are set here, whatever Cmd carries.
   procedure Initialize_Root (Registry : in out Command_Registry; Cmd : Command; Root_Id : out Command_Id)
   with
     Post =>
       Command_Count (Registry) = 1
       and then Root_Id = 1
       and then Get_Root_Id (Registry) = Command_Id_Extended (Root_Id)
       and then Is_Tree (Registry);

   --  Attach a new command as the last subcommand of Parent_Id.  The only
   --  operation that creates a parent-child edge: Cmd's metadata is kept, its
   --  Is_Root is forced to False, its parent is Parent_Id (kept in Command_Registry.Parents) and it starts with
   --  no subcommand.  The child ID is Command_Count + 1 (always greater than
   --  its parent's), and Cmd is returned holding the normalised copy.
   procedure Add_Subcommand
     (Registry : in out Command_Registry; Parent_Id : Command_Id; Cmd : in out Command; Child_Id : out Command_Id)
   with
     Pre  =>
       Natural (Parent_Id) <= Command_Count (Registry)
       and then Command_Count (Registry) < Max_Commands
       and then Subcommand_Count (Get_Command (Registry, Parent_Id)) < Max_Subcommands
       and then Is_Tree (Registry),
     Post =>
       --  Both counts grow by one (one relation: a use of 'Old after "and then" is not allowed).
       Boolean'Pos (Command_Count (Registry) = Command_Count (Registry)'Old + 1)
       + Boolean'Pos
           (Subcommand_Count (Get_Command (Registry, Parent_Id))
            = Subcommand_Count (Get_Command (Registry, Parent_Id))'Old + 1)
       = 2
       and then Natural (Child_Id) = Command_Count (Registry)
       and then Is_Tree (Registry);

   --  Replace the metadata of command Id.  The topology stored for Id
   --  (parent, Subcommands, Is_Root) is kept whatever Cmd carries, so a
   --  stale or foreign copy cannot detach or re-root a command.
   procedure Update_Command (Registry : in out Command_Registry; Id : Command_Id; Cmd : Command)
   with Pre => Natural (Id) <= Command_Count (Registry) and then Is_Tree (Registry), Post => Is_Tree (Registry);

   ---------------------------------------------------------------------------
   --  Command Navigation
   ---------------------------------------------------------------------------

   --  Find a subcommand of given command by name
   function Find_Subcommand
     (Registry : Command_Registry; Parent_Id : Command_Id; Name : Aclida.UTF_8.UTF_8_String) return Command_Id_Extended
   with Pre => Natural (Parent_Id) <= Command_Count (Registry);

   --  Get parent command (returns No_Command if at root)
   function Get_Parent_Command (Registry : Command_Registry; Id : Command_Id) return Command_Id_Extended
   with Pre => Natural (Id) <= Command_Count (Registry);

   --  Check for circular dependencies (used during subcommand addition)
   function Has_Circular_Dependency
     (Registry : Command_Registry; Parent_Id : Command_Id; New_Child_Id : Command_Id) return Boolean
   with
     Pre =>
       Natural (Parent_Id) <= Command_Count (Registry)
       and then Natural (New_Child_Id) <= Command_Count (Registry)
       and then Is_Tree (Registry);

   ---------------------------------------------------------------------------
   --  Command Path Type (for Resolution)
   ---------------------------------------------------------------------------

   --  Bounded vector of command IDs representing a resolved path
   package Path_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Command_Id, "=" => Ids_Equal);

   subtype Command_Path is Path_Vectors.Vector;

   --  Get path length
   function Path_Length (Path : Command_Path) return Natural
   is (Natural (Path_Vectors.Length (Path)));

   --  Get command ID at path index
   function Path_Element (Path : Command_Path; Index : Positive) return Command_Id
   with Pre => Index <= Path_Length (Path);

   --  Get leaf command (last in path)
   function Path_Leaf (Path : Command_Path) return Command_Id
   with Pre => Path_Length (Path) > 0;

   ---------------------------------------------------------------------------
   --  Command Resolution Types
   ---------------------------------------------------------------------------

   --  Resolution status
   type Resolution_Status is
     (Resolution_Success,      --  Command path fully resolved
      Resolution_Unknown_Cmd,  --  Unknown command/subcommand encountered
      Resolution_No_Root,      --  No root command in registry
      Resolution_Empty_Input); --  No command specified in input

   --  Name of an unknown command, kept as the exact bytes of the input (O-U5b-14).
   --  Private: it has no accessor until U5c types the AST text (Q-U5b-15).
   type Unknown_Command_Name is private;

   --  Resolution result
   type Resolution_Result is record
      Status         : Resolution_Status;
      Path           : Command_Path (Max_Path_Depth);
      Remaining_Args : Natural;  --  Index of first non-command argument
      Error_Name     : Unknown_Command_Name;  --  Name of unknown command (if error)
      Error_Position : Natural;  --  Position where error occurred
   end record;

   --  Create success result
   function Resolution_Success_Result (Path : Command_Path; Remaining_Args : Natural) return Resolution_Result
   with Post => Resolution_Success_Result'Result.Status = Resolution_Success;

   --  Name of the unknown command of a result, as UTF-8 text (lower bound 1).
   --  It is the name of a Resolution_Unknown_Cmd result and the empty text for
   --  every other status (ADR-0045, O-U5c-5).
   function Get_Error_Name (Result : Resolution_Result) return Aclida.UTF_8.UTF_8_String
   with
     Post =>
       Get_Error_Name'Result'First = 1
       and then (if Result.Status /= Resolution_Unknown_Cmd then Get_Error_Name'Result'Length = 0);

   --  Create error result. For Resolution_Unknown_Cmd, Get_Error_Name returns Name.
   function Resolution_Error_Result
     (Status : Resolution_Status; Name : Aclida.UTF_8.UTF_8_String := ""; Position : Natural := 0)
      return Resolution_Result
   with
     Pre  => Status /= Resolution_Success,
     Post =>
       Resolution_Error_Result'Result.Status = Status
       and then (if Status = Resolution_Unknown_Cmd then Get_Error_Name (Resolution_Error_Result'Result) = Name);

   --  Check if resolution succeeded
   function Is_Resolved (Result : Resolution_Result) return Boolean
   is (Result.Status = Resolution_Success);

   ---------------------------------------------------------------------------
   --  Command Resolution from Parse Tree
   ---------------------------------------------------------------------------

   --  Resolve command path from parsed arguments.
   --
   --  Only the leading positional tokens up to AST.Command_Word_Limit (Tree)
   --  are candidate command words: tokens that came after the "--" delimiter
   --  are operands and are never matched against sub-command names. The
   --  result's Remaining_Args is the index of the first unconsumed positional
   --  token, which may be the first operand after "--".
   --  @relation(FUNC-PARSE-006)
   function Resolve_Command
     (Registry : Command_Registry; Tree : AST.Parse_Tree; Implicit_Root : Boolean := True) return Resolution_Result
   with Pre => Has_Root (Registry);

   --  Resolve command path from argument list (convenience)
   function Resolve_Arguments
     (Registry : Command_Registry; Arguments : Alias_Vector; Implicit_Root : Boolean := True) return Resolution_Result
   with Pre => Has_Root (Registry);

private

   --  Full view of an exit code entry: the description is UTF-8 text held in
   --  private storage (ADR-0045 A9).  The accessors declared above are completed here.
   type Exit_Code_Entry is record
      Code        : Exit_Code;
      Description : Aclida.UTF_8_Storage.Stored_String;
      --  True when installed by Set_Exit_Code_Style (bundle entry).
      From_Style  : Boolean := False;
   end record;

   function Make_Exit_Code_Entry
     (Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String; From_Style : Boolean := False) return Exit_Code_Entry
   is (Code => Code, Description => Aclida.UTF_8_Storage.To_Stored (Description), From_Style => From_Style);

   function Entry_Code (Item : Exit_Code_Entry) return Exit_Code
   is (Item.Code);

   function Entry_Description (Item : Exit_Code_Entry) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Description));

   function Entry_From_Style (Item : Exit_Code_Entry) return Boolean
   is (Item.From_Style);

   --  Full view of the unknown command name: the UTF-8 text in private storage
   --  (ADR-0045, O-U5c-5).  Read back by Get_Error_Name.
   type Unknown_Command_Name is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  Storage of the declared exit codes (KI-051, K1b): unbounded.  The bound
   --  is the Max_Exit_Codes precondition of Add_Exit_Code; the public
   --  Exit_Code_Vectors instance is unchanged.  The store never compares its
   --  elements, so the flat code equality Exit_Code_Entries_Equal instantiates it:
   --  the predefined equality of the record would compare the private texts.
   package Exit_Code_Store_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Exit_Code_Entry,
        "="          => Exit_Code_Entries_Equal);

   --  Full view of the opaque exit-code store (see Exit_Code_Store above).
   type Exit_Code_Store is record
      Entries         : Exit_Code_Store_Vectors.Vector;
      --  Installed conventional bundle flavour (llr_7_exit_codes.16).  Written
      --  only by Set_Exit_Code_Style, together with the bundle entries it installs.
      Style_Installed : Exit_Code_Style := Style_None;
   end record;

   --  Storage of the subcommand IDs of a command (KI-051, K1b): unbounded, so a
   --  command holds no capacity it does not use.  The bound is the
   --  Max_Subcommands precondition of Add_Subcommand; the public
   --  Subcommand_Vector is unchanged.
   package Subcommand_Store_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Command_Id);

   --  The bound is part of the subtype: the length of the store never exceeds Max_Subcommands, so
   --  Subcommand_Count proves its postcondition and the count Pre/Post of the registrations need no loop.
   subtype Subcommand_Store is Subcommand_Store_Vectors.Vector
   with Predicate => Subcommand_Store_Vectors.Length (Subcommand_Store) <= Max_Subcommands;

   --  Storage of the aliases of a command (KI-051, K1b): unbounded.  The bound
   --  is the Max_Aliases precondition of Add_Alias; the public Alias_Vector is
   --  unchanged.
   --  Equality of the stored alias texts (octets), for the formal vector.
   function Same_Alias (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Alias_Store_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Alias);

   subtype Alias_Store is Alias_Store_Vectors.Vector;

   --  Storage of the option definitions of a command (KI-051, K1b): unbounded.
   --  The bound is the Par.Max_Options precondition of Add_Option; the public
   --  Par.Option_Vector is unchanged.  The predefined equality of Option_Def is
   --  the one that instantiates the store, so it must be directly visible.
   use type Par.Option_Def;

   --  Field-wise equality of two definitions, the texts compared by their
   --  octets (as Same_Alias does): an equivalence the formal vector proves
   --  from the fields, where the predefined equality hides the stored texts.
   function Same_Option (Left, Right : Par.Option_Def) return Boolean
   is (Left.Short_Name = Right.Short_Name
       and then Left.Requires_Value = Right.Requires_Value
       and then Left.Is_Variadic = Right.Is_Variadic
       and then Left.Max_Values = Right.Max_Values
       and then Left.Level = Right.Level
       and then Left.Inherited = Right.Inherited
       and then Left.Optional_Value = Right.Optional_Value
       and then Left.Tag = Right.Tag
       and then Par.Long_Name (Left) = Par.Long_Name (Right)
       and then Par.Description (Left) = Par.Description (Right)
       and then Par.Delimiters (Left) = Par.Delimiters (Right));

   package Option_Store_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Par.Option_Def,
        "="          => Same_Option);

   subtype Option_Store is Option_Store_Vectors.Vector;

   --  Storage of the prerequisites of a command (KI-051, K1b): unbounded.  The
   --  bound is the Max_Prerequisites_Per_Command precondition of
   --  Add_Prerequisite; the public Prerequisite_Vector is unchanged.  The
   --  predefined equality of Prerequisite_Definition instantiates the store.
   use type Aclida.CLI.Prerequisites.Prerequisite_Definition;
   package Prerequisite_Store_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.CLI.Prerequisites.Prerequisite_Definition);

   subtype Prerequisite_Store is Prerequisite_Store_Vectors.Vector;

   --  Full view of Command.  Fields are private: see the accessors above.
   type Command is record
      --  Command identity
      Name             : Aclida.UTF_8_Storage.Stored_String;  --  Primary command name
      Description      : Aclida.UTF_8_Storage.Stored_String;  --  Short description (for listings)
      Long_Description : Aclida.UTF_8_Storage.Stored_String;  --  Extended description (for own help)
      Aliases          : Alias_Store;  --  Alternative names
      --  Category for help grouping; null = uncategorised.  See
      --  Aclida.CLI.Arguments.Category_Description / Category_Access.
      Category         : Aclida.CLI.Arguments.Category_Access := null;

      --  Hierarchy: the parent is stored in the registry (Command_Registry.Parents)
      Subcommands : Subcommand_Store;  --  Child command IDs

      --  Option definitions (for this command)
      Options : Option_Store;

      --  Declared exit codes for this command.  Scoping is per command: a
      --  command's help shows ONLY its own declared codes (no inheritance
      --  from ancestors).  The installed bundle style is part of the store.
      --  @relation(REQ-EXIT-002) @relation(REQ-EXIT-005)
      Exit_Codes : Exit_Code_Store;

      --  Declarative prerequisite chain evaluated before handler execution.
      --  @relation(FUNC-CMD-016)
      Prerequisites : Prerequisite_Store;

      --  Command state
      Is_Root : Boolean;  --  True if this is a root/application command
      Mode    : Command_Mode;  --  Execution mode (Normal/Direct/Hybrid/Topic)

      --  Deprecation state
      Deprecated     : Boolean;  --  True if this command is deprecated
      Deprecated_Msg : Aclida.UTF_8_Storage.Stored_String;  --  Message explaining deprecation

      --  Hidden state (hidden commands are excluded from help output)
      Hidden : Boolean := False;

      --  Unknown parameter handling mode @relation(FUNC-PARSE-007)
      Unknown_Mode               : Par.Unknown_Parameter_Mode := Par.Mode_Strict;
      --  True if Unknown_Mode was explicitly set on this command @relation(FUNC-PARSE-007)
      Unknown_Mode_Override      : Boolean := False;
      --  Collector mode: warn on a collected surplus argument (FUNC-DIAG-013)
      Collected_Warning          : Boolean := True;
      --  True if Collected_Warning was explicitly set on this command
      Collected_Warning_Override : Boolean := False;
   end record;

   --  Completions of the Command accessors declared above: the record is
   --  visible here, so the bodies read its fields.
   function Prerequisite_Count (Cmd : Command) return Natural
   is (Natural (Prerequisite_Store_Vectors.Length (Cmd.Prerequisites)));

   function Option_Definition_Count (Cmd : Command) return Natural
   is (Natural (Option_Store_Vectors.Length (Cmd.Options)));

   function Get_Unknown_Mode (Cmd : Command) return Par.Unknown_Parameter_Mode
   is (Cmd.Unknown_Mode);

   function Has_Unknown_Mode_Override (Cmd : Command) return Boolean
   is (Cmd.Unknown_Mode_Override);

   function Get_Collected_Warning (Cmd : Command) return Boolean
   is (Cmd.Collected_Warning);

   function Has_Collected_Warning_Override (Cmd : Command) return Boolean
   is (Cmd.Collected_Warning_Override);

   function Get_Name (Cmd : Command) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Cmd.Name));

   function Get_Description (Cmd : Command) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Cmd.Description));

   function Get_Long_Description (Cmd : Command) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Cmd.Long_Description));

   function Has_Long_Description (Cmd : Command) return Boolean
   is (Aclida.UTF_8_Storage.Length (Cmd.Long_Description) > 0);

   function Is_Root_Command (Cmd : Command) return Boolean
   is (Cmd.Is_Root);

   function Get_Mode (Cmd : Command) return Command_Mode
   is (Cmd.Mode);

   function Is_Direct_Mode (Cmd : Command) return Boolean
   is (Cmd.Mode = Mode_Direct);

   function Is_Hybrid_Mode (Cmd : Command) return Boolean
   is (Cmd.Mode = Mode_Hybrid);

   function Is_Topic_Mode (Cmd : Command) return Boolean
   is (Cmd.Mode = Mode_Topic);

   function Is_Deprecated (Cmd : Command) return Boolean
   is (Cmd.Deprecated);

   function Is_Hidden (Cmd : Command) return Boolean
   is (Cmd.Hidden);

   function Get_Deprecation_Message (Cmd : Command) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Cmd.Deprecated_Msg));

   function Get_Category (Cmd : Command) return Aclida.CLI.Arguments.Category_Access
   is (Cmd.Category);

   function Has_Category (Cmd : Command) return Boolean
   is (Cmd.Category /= null);

   function Has_Subcommands (Cmd : Command) return Boolean
   is (Subcommand_Store_Vectors.Length (Cmd.Subcommands) > 0);

   function Subcommand_Count (Cmd : Command) return Natural
   is (Natural (Subcommand_Store_Vectors.Length (Cmd.Subcommands)));

   function Alias_Count (Cmd : Command) return Natural
   is (Natural (Alias_Store_Vectors.Length (Cmd.Aliases)));

   --  Completes the visible declarations.  The store is visible here, so the
   --  proof relates the count to the entries.
   function Get_Exit_Code_Count (Cmd : Command) return Natural
   is (Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries)));

   function Get_Exit_Code_Style (Cmd : Command) return Exit_Code_Style
   is (Cmd.Exit_Codes.Style_Installed);

   --  Exit-code capacity rule of Set_Exit_Code_Style.  The functions below
   --  work on the entries alone and count what the style change keeps and
   --  adds, so the one rule is stated once (Can_Set_Exit_Code_Style) and the
   --  body proves every Append of the bundle installation against it.

   --  True if an entry of Code is in Store.
   function Has_Code (Store : Exit_Code_Store_Vectors.Vector; Code : Exit_Code) return Boolean
   is (for some I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Store)) =>
         Exit_Code_Store_Vectors.Element (Store, I).Code = Code);

   --  True if an entry of Code was declared explicitly (the bundle flag is
   --  clear): the entries a style change keeps.
   function Has_Explicit_Code (Store : Exit_Code_Store_Vectors.Vector; Code : Exit_Code) return Boolean
   is (for some I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Store)) =>
         Exit_Code_Store_Vectors.Element (Store, I).Code = Code
         and then not Exit_Code_Store_Vectors.Element (Store, I).From_Style);

   --  Number of explicit entries among the first Upto entries.
   function Explicit_Count (Store : Exit_Code_Store_Vectors.Vector; Upto : Natural) return Natural
   is (if Upto = 0
       then 0
       else
         Explicit_Count (Store, Upto - 1) + (if Exit_Code_Store_Vectors.Element (Store, Upto).From_Style then 0 else 1))
   with
     Pre                => Upto <= Natural (Exit_Code_Store_Vectors.Last_Index (Store)),
     Post               => Explicit_Count'Result <= Upto,
     Subprogram_Variant => (Decreases => Upto);

   --  Number of codes of a bundle, and the code at a 1-based position of it:
   --  Style_Plain 0/1/2/3/4, Style_Sysexits 64..78, Style_None nothing.
   function Bundle_Size (Style : Exit_Code_Style) return Natural
   is (case Style is
         when Style_None     => 0,
         when Style_Plain    => 5,
         when Style_Sysexits => 15);

   function Bundle_Code (Style : Exit_Code_Style; Position : Positive) return Exit_Code
   is (if Style = Style_Sysexits
       then Exit_Code (63 + Position)
       else
         (case Position is
            when 1      => Aclida.Defaults.Exit_Success,
            when 2      => Aclida.Defaults.Exit_Failure,
            when 3      => Aclida.Defaults.Exit_Usage_Error,
            when 4      => Aclida.Defaults.Exit_Internal,
            when others => Aclida.Defaults.Exit_Hook_Rejected))
   with Pre => Position <= Bundle_Size (Style);

   --  Number of codes of the bundle, from Position on, that no explicit
   --  entry declares: the entries the installation adds.
   function Fresh_Count
     (Store : Exit_Code_Store_Vectors.Vector; Style : Exit_Code_Style; Position : Positive) return Natural
   is (if Position > Bundle_Size (Style)
       then 0
       else
         (if Has_Explicit_Code (Store, Bundle_Code (Style, Position)) then 0 else 1)
         + Fresh_Count (Store, Style, Position + 1))
   with
     Pre                => Position <= Bundle_Size (Style) + 1,
     Post               => Fresh_Count'Result <= Bundle_Size (Style) + 1 - Position,
     Subprogram_Variant => (Decreases => Bundle_Size (Style) - Position);

   function Has_Exit_Code (Cmd : Command; Code : Exit_Code) return Boolean
   is (Has_Code (Cmd.Exit_Codes.Entries, Code));

   function Can_Set_Exit_Code_Style (Cmd : Command; Style : Exit_Code_Style) return Boolean
   is (Explicit_Count (Cmd.Exit_Codes.Entries, Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries)))
       <= Max_Exit_Codes - Fresh_Count (Cmd.Exit_Codes.Entries, Style, 1));

   --  Ghost lemmas: "=" of the registry vector is an equivalence relation
   --  (required by SPARK.Containers.Formal.Unbounded_Vectors).
   procedure Commands_Equal_Reflexive (X : Command)
   with Ghost, Post => Commands_Equal (X, X);

   procedure Commands_Equal_Symmetric (X, Y : Command)
   with Ghost, Post => (if Commands_Equal (X, Y) then Commands_Equal (Y, X));

   procedure Commands_Equal_Transitive (X, Y, Z : Command)
   with Ghost, Post => (if Commands_Equal (X, Y) and then Commands_Equal (Y, Z) then Commands_Equal (X, Z));

   --  Vector of commands; full view of the opaque Command_Registry.  Unbounded:
   --  storage grows with the entries on the heap, the capacity bound is the
   --  Max_Commands precondition of the registry operations (KI-051, K1a).
   package Command_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type    => Command_Id,
        Element_Type  => Command,
        "="           => Commands_Equal,
        Eq_Reflexive  => Commands_Equal_Reflexive,
        Eq_Symmetric  => Commands_Equal_Symmetric,
        Eq_Transitive => Commands_Equal_Transitive);

   subtype Command_Vector is Command_Vectors.Vector;

   --  Parent of each entry, by ID (No_Command for the root).  The topology lives
   --  here, not in the records, so the tree invariant reads it without copying.
   type Parent_Array is array (Command_Id) of Command_Id_Extended;

   type Command_Registry is record
      Commands : Command_Vector;
      Parents  : Parent_Array := [others => No_Command];
      Root_Id  : Command_Id_Extended := No_Command;  --  ID of root command (0 if none)
   end record;

   --  Completions of the visible accessors (see Command_Count above).
   function Command_Count (Registry : Command_Registry) return Natural
   is (Natural (Command_Vectors.Length (Registry.Commands)));

   function Get_Root_Id (Registry : Command_Registry) return Command_Id_Extended
   is (Registry.Root_Id);

   function Has_Root (Registry : Command_Registry) return Boolean
   is (Registry.Root_Id /= No_Command);

   --  Expression completion, so that the prover sees the element read.
   function Get_Command (Registry : Command_Registry; Id : Command_Id) return Command
   is (Command_Vectors.Element (Registry.Commands, Id));

   --  Completion of Get_Parent_Command (see above).
   function Get_Parent_Command (Registry : Command_Registry; Id : Command_Id) return Command_Id_Extended
   is (Registry.Parents (Id));

   --  Completion of the ghost tree invariant (see Is_Tree above).  It reads the
   --  parent array only, so the contract does not copy any Command record.
   function Is_Tree (Registry : Command_Registry) return Boolean
   is (for all I in 1 .. Command_Count (Registry) =>
         (if I = 1
          then Registry.Parents (Command_Id (I)) = No_Command
          else Natural (Registry.Parents (Command_Id (I))) in 1 .. I - 1));

   --  Add subcommand ID to parent's subcommand list
   procedure Link_Subcommand (Parent : in out Command; Child_Id : Command_Id)
   with
     Pre  => Subcommand_Count (Parent) < Max_Subcommands,
     Post => Subcommand_Count (Parent) = Subcommand_Count (Parent)'Old + 1;

end Aclida.CLI.Command;
