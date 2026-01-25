-------------------------------------------------------------------------------
--  Aclida.CLI.Command - Hierarchical Command Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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
--    - FUNC-CMD-001: Hierarchical model with unlimited nesting depth
--    - FUNC-CMD-002: Command aliases
--    - FUNC-CMD-003: Command categories for organized help
--    - FUNC-CMD-008: Subcommand aliases
--    - FUNC-CMD-006: Direct mode (root command without subcommands)
--    - FUNC-CMD-007: Hybrid mode (root with arguments AND subcommands)
--    - FUNC-PARSE-006: Ambiguity resolution (subcommand vs argument)
--
--  Example:
--    Registry : Command_Registry := Create_Registry;
--    Root_Id : Command_Id;
--    Add_Command (Registry, Make_Command ("myapp", "My application"), Root_Id);
--    Sub_Id : Command_Id;
--    Add_Subcommand (Registry, Root_Id,
--                    Make_Command ("serve", "Start server"), Sub_Id);

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.Standard_String_Operations;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;

package Aclida.CLI.Command with SPARK_Mode is

   use type Ada.Containers.Count_Type;

   package Ops renames Aclida.Standard_String_Operations;
   package AST renames Aclida.CLI.Parsing.AST;
   package Par renames Aclida.CLI.Parsing.Parser;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of commands in a registry
   Max_Commands : constant := 256;

   --  Maximum number of aliases per command
   Max_Aliases : constant := 8;

   --  Maximum number of subcommand references per command
   Max_Subcommands : constant := 64;

   --  Maximum command path depth (for resolution)
   Max_Path_Depth : constant := 16;

   ---------------------------------------------------------------------------
   --  Command Mode Types (FUNC-CMD-006, FUNC-CMD-007)
   ---------------------------------------------------------------------------

   --  Command execution mode determines how arguments are resolved.
   --
   --  Mode_Normal (default):
   --    Standard hierarchical mode. First positional arguments are matched
   --    against subcommands. When no subcommand matches, remaining args
   --    become positional arguments.
   --
   --  Mode_Direct (FUNC-CMD-006):
   --    Direct execution mode. No subcommand resolution is performed.
   --    All positional arguments are treated as command arguments.
   --    Use for simple commands like: cat file.txt, echo hello
   --
   --  Mode_Hybrid (FUNC-CMD-007):
   --    Hybrid mode with priority-based resolution.
   --    Subcommands are checked first, but if no match is found,
   --    the argument is treated as a positional argument.
   --    Supports both: git status (subcommand) and git ./path (argument)
   --
   type Command_Mode is (
      Mode_Normal, -- standard hierarchical mode
      Mode_Direct, -- all positional arguments are treated as command arguments
      Mode_Hybrid); -- subcommands are checked first, but if no match is found, the argument is treated as a positional argument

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

   --  Equality for unbounded strings (for vector instantiation)
   function Strings_Equal (Left, Right : Ops.Unbounded_String) return Boolean
     renames Ops."=";

   --  Bounded vector of aliases
   package Alias_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Ops.Unbounded_String,
      "="          => Strings_Equal);

   subtype Alias_Vector is Alias_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Subcommand Reference Vector Type
   ---------------------------------------------------------------------------

   --  Equality for command IDs
   function Ids_Equal (Left, Right : Command_Id) return Boolean is (Left = Right);

   --  Bounded vector of subcommand IDs
   package Subcommand_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Command_Id,
      "="          => Ids_Equal);

   subtype Subcommand_Vector is Subcommand_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Command Type
   ---------------------------------------------------------------------------

   --  Represents a CLI command with its metadata and relationships.
   --  Commands can have subcommands (referenced by ID) forming a hierarchy.
   type Command is record
      --  Command identity
      Name             : Ops.Unbounded_String;  --  Primary command name
      Description      : Ops.Unbounded_String;  --  Short description (for listings)
      Long_Description : Ops.Unbounded_String;  --  Extended description (for own help)
      Aliases          : Alias_Vector (Max_Aliases);  --  Alternative names
      Category         : Ops.Unbounded_String;  --  Category for help grouping (empty = uncategorized)

      --  Hierarchy references (IDs into registry)
      Parent_Id   : Command_Id_Extended;   --  Parent command (0 if root)
      Subcommands : Subcommand_Vector (Max_Subcommands);  --  Child command IDs

      --  Option definitions (for this command)
      Options     : Par.Option_Vector (Par.Max_Options);

      --  Command state
      Is_Root     : Boolean;  --  True if this is a root/application command
      Mode        : Command_Mode;  --  Execution mode (Normal/Direct/Hybrid)

      --  Deprecation state
      Deprecated     : Boolean;  --  True if this command is deprecated
      Deprecated_Msg : Ops.Unbounded_String;  --  Message explaining deprecation
   end record;

   ---------------------------------------------------------------------------
   --  Command Creation
   ---------------------------------------------------------------------------

   --  Create a command with name and description (Normal mode)
   function Make_Command
     (Name        : String;
      Description : String := "") return Command
   with
     Post => Get_Name (Make_Command'Result) = Name
             and then Get_Parent (Make_Command'Result) = No_Command
             and then not Is_Root_Command (Make_Command'Result)
             and then Get_Mode (Make_Command'Result) = Mode_Normal;

   --  Create a root command (application entry point, Normal mode)
   function Make_Root_Command
     (Name        : String;
      Description : String := "") return Command
   with
     Post => Get_Name (Make_Root_Command'Result) = Name
             and then Is_Root_Command (Make_Root_Command'Result)
             and then Get_Mode (Make_Root_Command'Result) = Mode_Normal;

   --  Create a direct mode command (FUNC-CMD-006)
   --  No subcommand resolution, all positional args go to handler.
   function Make_Direct_Command
     (Name        : String;
      Description : String := "") return Command
   with
     Post => Get_Name (Make_Direct_Command'Result) = Name
             and then Is_Direct_Mode (Make_Direct_Command'Result);

   --  Create a hybrid mode command (FUNC-CMD-007)
   --  Supports both subcommands and positional arguments.
   function Make_Hybrid_Command
     (Name        : String;
      Description : String := "") return Command
   with
     Post => Get_Name (Make_Hybrid_Command'Result) = Name
             and then Is_Hybrid_Mode (Make_Hybrid_Command'Result);

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   --  Get command name as string
   function Get_Name (Cmd : Command) return String
   is (Ops.To_String (Cmd.Name));

   --  Get command short description as string
   function Get_Description (Cmd : Command) return String
   is (Ops.To_String (Cmd.Description));

   --  Get command long description as string (empty if not set)
   function Get_Long_Description (Cmd : Command) return String
   is (Ops.To_String (Cmd.Long_Description));

   --  Check if command has a long description set
   function Has_Long_Description (Cmd : Command) return Boolean
   is (Ops.Length (Cmd.Long_Description) > 0);

   --  Get parent command ID (No_Command if root)
   function Get_Parent (Cmd : Command) return Command_Id_Extended
   is (Cmd.Parent_Id);

   --  Check if command is a root command
   function Is_Root_Command (Cmd : Command) return Boolean
   is (Cmd.Is_Root);

   --  Get command execution mode
   function Get_Mode (Cmd : Command) return Command_Mode
   is (Cmd.Mode);

   --  Check if command is in direct mode
   function Is_Direct_Mode (Cmd : Command) return Boolean
   is (Cmd.Mode = Mode_Direct);

   --  Check if command is in hybrid mode
   function Is_Hybrid_Mode (Cmd : Command) return Boolean
   is (Cmd.Mode = Mode_Hybrid);

   --  Check if command is deprecated
   function Is_Deprecated (Cmd : Command) return Boolean
   is (Cmd.Deprecated);

   --  Get deprecation message (empty if not deprecated or no message)
   function Get_Deprecation_Message (Cmd : Command) return String
   is (Ops.To_String (Cmd.Deprecated_Msg));

   --  Get command category (empty string = uncategorized)
   function Get_Category (Cmd : Command) return String
   is (Ops.To_String (Cmd.Category));

   --  Check if command has a category set
   function Has_Category (Cmd : Command) return Boolean
   is (Ops.Length (Cmd.Category) > 0);

   --  Check if command has subcommands
   function Has_Subcommands (Cmd : Command) return Boolean
   is (Subcommand_Vectors.Length (Cmd.Subcommands) > 0);

   --  Get number of subcommands
   function Subcommand_Count (Cmd : Command) return Natural
   is (Natural (Subcommand_Vectors.Length (Cmd.Subcommands)));

   --  Get subcommand ID by index (1-based)
   function Get_Subcommand_Id (Cmd : Command; Index : Positive) return Command_Id
   with
     Pre => Index <= Natural (Subcommand_Vectors.Length (Cmd.Subcommands));

   --  Get number of aliases
   function Alias_Count (Cmd : Command) return Natural
   is (Natural (Alias_Vectors.Length (Cmd.Aliases)));

   --  Get alias by index (1-based)
   function Get_Alias (Cmd : Command; Index : Positive) return String
   with
     Pre => Index <= Natural (Alias_Vectors.Length (Cmd.Aliases));

   ---------------------------------------------------------------------------
   --  Command Modification
   ---------------------------------------------------------------------------

   --  Add an alias to the command
   procedure Add_Alias
     (Cmd   : in out Command;
      Alias : String)
   with
     Pre  => Natural (Alias_Vectors.Length (Cmd.Aliases)) < Max_Aliases,
     Post => Alias_Count (Cmd) = Alias_Count (Cmd)'Old + 1;

   --  Add an option definition to the command
   procedure Add_Option
     (Cmd : in out Command;
      Opt : Par.Option_Def)
   with
     Pre => Par.Option_Length (Cmd.Options) < Par.Max_Options;

   --  Set parent ID (internal use)
   procedure Set_Parent
     (Cmd       : in out Command;
      Parent_Id : Command_Id_Extended);

   --  Set command mode
   procedure Set_Mode
     (Cmd  : in out Command;
      Mode : Command_Mode);

   --  Set direct mode (convenience)
   procedure Set_Direct_Mode (Cmd : in out Command)
   with
     Post => Is_Direct_Mode (Cmd);

   --  Set hybrid mode (convenience)
   procedure Set_Hybrid_Mode (Cmd : in out Command)
   with
     Post => Is_Hybrid_Mode (Cmd);

   --  Set long description for detailed help output.
   --  The long description is shown when the command's own help is displayed.
   --  Multi-line descriptions are supported and line breaks are preserved.
   procedure Set_Long_Description
     (Cmd              : in Out Command;
      Long_Description : String)
   with
     Post => Has_Long_Description (Cmd) or else Long_Description'Length = 0;

   --  Mark command as deprecated with optional message.
   --  Deprecated commands are shown with a (DEPRECATED) marker in help.
   procedure Set_Deprecated
     (Cmd     : in Out Command;
      Message : String := "")
   with
     Post => Is_Deprecated (Cmd);

   --  Set category for help output grouping.
   --  Commands with the same category are grouped together in help output.
   --  Empty string means uncategorized (appears under "Commands:" header).
   procedure Set_Category
     (Cmd      : in Out Command;
      Category : String)
   with
     Post => (if Category'Length > 0 then Has_Category (Cmd));

   ---------------------------------------------------------------------------
   --  Command Name Matching
   ---------------------------------------------------------------------------

   --  Check if a name matches this command (name or any alias)
   function Matches_Name (Cmd : Command; Name : String) return Boolean;

   ---------------------------------------------------------------------------
   --  Command Vector Type (for Registry)
   ---------------------------------------------------------------------------

   --  Equality for commands (by name)
   function Commands_Equal (Left, Right : Command) return Boolean;

   --  Bounded vector of commands
   package Command_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Command_Id,
      Element_Type => Command,
      "="          => Commands_Equal);

   subtype Command_Vector is Command_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Command Registry
   ---------------------------------------------------------------------------

   --  Container for all commands in an application.
   --  Commands reference each other by ID for SPARK-compatible hierarchy.
   type Command_Registry is record
      Commands    : Command_Vector (Max_Commands);
      Root_Id     : Command_Id_Extended;  --  ID of root command (0 if none)
   end record;

   --  Create an empty command registry
   function Create_Registry return Command_Registry
   with
     Post => Command_Count (Create_Registry'Result) = 0
             and then Get_Root_Id (Create_Registry'Result) = No_Command;

   --  Get number of commands in registry
   function Command_Count (Registry : Command_Registry) return Natural
   is (Natural (Command_Vectors.Length (Registry.Commands)));

   --  Get root command ID (No_Command if none)
   function Get_Root_Id (Registry : Command_Registry) return Command_Id_Extended
   is (Registry.Root_Id);

   --  Check if registry has a root command
   function Has_Root (Registry : Command_Registry) return Boolean
   is (Registry.Root_Id /= No_Command);

   --  Get command by ID
   function Get_Command (Registry : Command_Registry; Id : Command_Id) return Command
   with
     Pre => Natural (Id) <= Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Registry Modification
   ---------------------------------------------------------------------------

   --  Add a command to the registry, returns its ID.
   --  If this is the first command and it's a root command, sets it as root.
   procedure Add_Command
     (Registry : in out Command_Registry;
      Cmd      : Command;
      Id       : out Command_Id)
   with
     Pre  => Command_Count (Registry) < Max_Commands,
     Post => Command_Count (Registry) = Command_Count (Registry)'Old + 1
             and then Natural (Id) = Command_Count (Registry);

   --  Add a subcommand to an existing command
   procedure Add_Subcommand
     (Registry  : in out Command_Registry;
      Parent_Id : Command_Id;
      Cmd       : in out Command;
      Child_Id  : out Command_Id)
   with
     Pre  => Natural (Parent_Id) <= Command_Count (Registry)
             and then Command_Count (Registry) < Max_Commands
             and then Subcommand_Count (Get_Command (Registry, Parent_Id)) <
                      Max_Subcommands,
     Post => Command_Count (Registry) = Command_Count (Registry)'Old + 1
             and then Natural (Child_Id) = Command_Count (Registry);

   --  Update a command in the registry
   procedure Update_Command
     (Registry : in out Command_Registry;
      Id       : Command_Id;
      Cmd      : Command)
   with
     Pre => Natural (Id) <= Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Command Navigation
   ---------------------------------------------------------------------------

   --  Find a subcommand of given command by name
   function Find_Subcommand
     (Registry  : Command_Registry;
      Parent_Id : Command_Id;
      Name      : String) return Command_Id_Extended
   with
     Pre => Natural (Parent_Id) <= Command_Count (Registry);

   --  Get parent command (returns No_Command if at root)
   function Get_Parent_Command
     (Registry : Command_Registry;
      Id       : Command_Id) return Command_Id_Extended
   with
     Pre => Natural (Id) <= Command_Count (Registry);

   --  Check for circular dependencies (used during subcommand addition)
   function Has_Circular_Dependency
     (Registry     : Command_Registry;
      Parent_Id    : Command_Id;
      New_Child_Id : Command_Id) return Boolean
   with
     Pre => Natural (Parent_Id) <= Command_Count (Registry)
            and then Natural (New_Child_Id) <= Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Command Path Type (for Resolution)
   ---------------------------------------------------------------------------

   --  Bounded vector of command IDs representing a resolved path
   package Path_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Command_Id,
      "="          => Ids_Equal);

   subtype Command_Path is Path_Vectors.Vector;

   --  Get path length
   function Path_Length (Path : Command_Path) return Natural
   is (Natural (Path_Vectors.Length (Path)));

   --  Get command ID at path index
   function Path_Element (Path : Command_Path; Index : Positive) return Command_Id
   with
     Pre => Index <= Path_Length (Path);

   --  Get leaf command (last in path)
   function Path_Leaf (Path : Command_Path) return Command_Id
   with
     Pre => Path_Length (Path) > 0;

   ---------------------------------------------------------------------------
   --  Command Resolution Types
   ---------------------------------------------------------------------------

   --  Resolution status
   type Resolution_Status is
     (Resolution_Success,      --  Command path fully resolved
      Resolution_Unknown_Cmd,  --  Unknown command/subcommand encountered
      Resolution_No_Root,      --  No root command in registry
      Resolution_Empty_Input); --  No command specified in input

   --  Resolution result
   type Resolution_Result is record
      Status         : Resolution_Status;
      Path           : Command_Path (Max_Path_Depth);
      Remaining_Args : Natural;  --  Index of first non-command argument
      Error_Name     : Ops.Unbounded_String;  --  Name of unknown command (if error)
      Error_Position : Natural;  --  Position where error occurred
   end record;

   --  Create success result
   function Resolution_Success_Result
     (Path           : Command_Path;
      Remaining_Args : Natural) return Resolution_Result
   with
     Post => Resolution_Success_Result'Result.Status = Resolution_Success;

   --  Create error result
   function Resolution_Error_Result
     (Status   : Resolution_Status;
      Name     : String := "";
      Position : Natural := 0) return Resolution_Result
   with
     Pre  => Status /= Resolution_Success,
     Post => Resolution_Error_Result'Result.Status = Status;

   --  Check if resolution succeeded
   function Is_Resolved (Result : Resolution_Result) return Boolean
   is (Result.Status = Resolution_Success);

   ---------------------------------------------------------------------------
   --  Command Resolution from Parse Tree
   ---------------------------------------------------------------------------

   --  Resolve command path from parsed arguments.
   --
   --  Takes positional arguments from a Parse_Tree and resolves them
   --  against the command hierarchy. The first positional argument should
   --  match the root command (or be omitted if using implicit root mode).
   --
   --  Resolution continues until:
   --    - A positional argument doesn't match any subcommand (strict mode: error)
   --    - No more positional arguments
   --    - Maximum depth reached
   --
   --  @param Registry Command registry to resolve against
   --  @param Tree Parse tree containing positional arguments
   --  @param Implicit_Root If True, skip root matching (root is implicit)
   --  @return Resolution result with path and status
   function Resolve_Command
     (Registry      : Command_Registry;
      Tree          : AST.Parse_Tree;
      Implicit_Root : Boolean := True) return Resolution_Result
   with
     Pre => Has_Root (Registry);

   --  Resolve command path from argument list (convenience)
   --  Arguments are expected as: [cmd [subcmd [subsubcmd ...]]]
   function Resolve_Arguments
     (Registry      : Command_Registry;
      Arguments     : Alias_Vector;
      Implicit_Root : Boolean := True) return Resolution_Result
   with
     Pre => Has_Root (Registry);

private

   --  Add subcommand ID to parent's subcommand list
   procedure Link_Subcommand
     (Parent   : in out Command;
      Child_Id : Command_Id)
   with
     Pre  => Subcommand_Count (Parent) < Max_Subcommands,
     Post => Subcommand_Count (Parent) = Subcommand_Count (Parent)'Old + 1;

end Aclida.CLI.Command;
