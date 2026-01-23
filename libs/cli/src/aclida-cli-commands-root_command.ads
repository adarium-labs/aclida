-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command - Application Entry Point Command
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Defines the root command type for CLI applications with built-in features.
--
--  @description
--  This package provides the Root_Command type that serves as the main entry
--  point for CLI applications. It extends the base command functionality with:
--
--    - Automatic --help/-h flag for displaying help text
--    - Automatic --version/-V flag for displaying version information
--    - Version and author metadata support
--    - Extensible metadata key-value storage
--    - Run function as unified entry point
--
--  The Root_Command type wraps a Command_Registry and Execution_Engine,
--  providing a simplified API for building CLI applications.
--
--  Built-in flags use No_Negation => True and Hide_Default_Value => True
--  to ensure clean help text without --no-help or (default: False) displays.
--
--  Requirements Coverage:
--    - FUNC-CMD-010: Version flag (--version/-V)
--    - FUNC-CMD-011: Root command entry point with Run()
--    - FUNC-CMD-012: Built-in help and version flags
--    - FUNC-CMD-013: Built-in help subcommand
--    - FUNC-CMD-014: Built-in version subcommand
--    - FUNC-CMD-015: Deferred help/version flag conflict resolution
--    - FUNC-CMD-016: Command categories for organized help
--    - FUNC-HELP-010: Epilogue text at bottom of help
--    - FUNC-HELP-011: Long description for commands
--
--  Architecture:
--    - ADR-0013: Root Command Entry Point Pattern
--
--  Example:
--    Root : Root_Command_Access := New_Root_Command
--      (Name        => To_String_Type ("myapp"),
--       Description => To_String_Type ("My application"));
--    Set_Version (Root, To_String_Type ("1.0.0"));
--    Add_Subcommand (Root, Cmd);
--    Exit_Code := Run (Root);
--
--  External Effects: Reads Ada.Command_Line, writes to stdout/stderr
--  Thread Safety: Not thread-safe (single main entry point expected)

with SPARK.Containers.Formal.Unbounded_Vectors;
with SPARK.Containers.Formal.Ordered_Maps;
with Ada.Containers.Indefinite_Vectors;
with Aclida.String_Types; use Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.Validation.Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with Ada.Command_Line;

package Aclida.CLI.Commands.Root_Command is

   --  Package rename for convenience in public API
   package Rel renames Aclida.CLI.Validation.Relationships;

   ---------------------------------------------------------------------------
   --  Forward Declarations and Access Types
   ---------------------------------------------------------------------------

   type Root_Command is tagged private;
   type Root_Command_Access is access all Root_Command'Class;

   ---------------------------------------------------------------------------
   --  Exit Code Type
   ---------------------------------------------------------------------------

   --  Exit code returned by Run function
   subtype Exit_Code is Ada.Command_Line.Exit_Status;

   --  Standard exit codes
   Exit_Success       : constant Exit_Code := Ada.Command_Line.Success;
   Exit_Failure       : constant Exit_Code := Ada.Command_Line.Failure;
   Exit_Usage_Error   : constant Exit_Code := 2;
   Exit_Internal      : constant Exit_Code := 3;

   ---------------------------------------------------------------------------
   --  Root Command Creation
   ---------------------------------------------------------------------------

   --  Create a new root command with automatic built-in flags.
   --
   --  Automatically adds:
   --    - --help / -h flag: Display help and exit
   --    - --version / -V flag: Display version and exit
   --
   --  Both flags use No_Negation => True and Hide_Default_Value => True.
   --
   --  @param Name Primary command name (application name)
   --  @param Description Brief description for help text
   --  @param Handler Optional handler procedure invoked when command executes
   --  @return Access to newly created root command
   function New_Root_Command
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Handler     : Aclida.CLI.Execution.Command_Handler := null)
      return Root_Command_Access;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   --  Get the root command name
   function Get_Name (Root : Root_Command_Access) return String_Type;

   --  Get the root command short description
   function Get_Description (Root : Root_Command_Access) return String_Type;

   --  Get the root command long description (empty if not set)
   function Get_Long_Description (Root : Root_Command_Access) return String_Type;

   --  Set the root command long description for detailed help output.
   --  The long description is shown when the root command's own help is displayed.
   --  Multi-line descriptions are supported and line breaks are preserved.
   procedure Set_Long_Description
     (Root             : Root_Command_Access;
      Long_Description : String_Type);

   --  Set the execution mode for the root command (FUNC-CMD-006, FUNC-CMD-007).
   --  This determines how arguments are resolved.
   --  See Command_Mode for details.
   procedure Set_Mode (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode);

   --  Set direct mode for the root command (FUNC-CMD-006).
   --  In direct mode, all positional arguments are treated as command arguments,
   --  not as potential subcommands. Use for simple commands like: ls dir1 dir2
   procedure Set_Direct_Mode (Root : Root_Command_Access);

   --  Set hybrid mode for the root command (FUNC-CMD-007).
   --  In hybrid mode, subcommands are checked first, but if no match is found,
   --  the argument is treated as a positional argument.
   --  Supports both: git status (subcommand) and git ./path (argument)
   procedure Set_Hybrid_Mode (Root : Root_Command_Access);

   --  Get the command ID in the registry
   function Get_Command_Id
     (Root : Root_Command_Access) return Aclida.CLI.Command.Command_Id;

   --  Get read-only access to the command registry
   function Get_Registry
     (Root : Root_Command_Access) return Aclida.CLI.Command.Command_Registry;

   --  Get read-only access to the execution engine
   function Get_Engine
     (Root : Root_Command_Access) return Aclida.CLI.Execution.Execution_Engine;

   ---------------------------------------------------------------------------
   --  Built-in Flag Accessors
   ---------------------------------------------------------------------------

   --  Get the built-in help flag
   function Get_Help_Flag
     (Root : Root_Command_Access) return Aclida.CLI.Arguments.Flag_Access;

   --  Get the built-in version flag
   function Get_Version_Flag
     (Root : Root_Command_Access) return Aclida.CLI.Arguments.Flag_Access;

   ---------------------------------------------------------------------------
   --  Flag and Option Management
   ---------------------------------------------------------------------------

   --  Add a custom flag to the root command.
   --  The flag will appear in help output and be accessible via Get_Flag.
   --
   --  @param Root The root command
   --  @param Flag The flag to add (from Arguments.New_Flag)
   procedure Add_Flag
     (Root : Root_Command_Access;
      Flag : Aclida.CLI.Arguments.Flag_Access);

   --  Add a custom option to the root command.
   --  The option will appear in help output and be accessible via Get_Option.
   --
   --  @param Root The root command
   --  @param Opt The option to add (from Arguments.New_Option or typed options)
   procedure Add_Option
     (Root : Root_Command_Access;
      Opt  : Aclida.CLI.Arguments.Argument_Access);

   ---------------------------------------------------------------------------
   --  Option Relationship Constraints (FUNC-VAL-003)
   ---------------------------------------------------------------------------
   --
   --  CONSTRAINT SYSTEM OVERVIEW:
   --
   --  Aclida provides TWO complementary constraint APIs:
   --
   --  1. **Relationship API** (string-based, below + Add_Constraint(Constraint_Rule))
   --     - Best for: Flag-only constraints, complex boolean logic
   --     - Examples: Add_Mutually_Exclusive, Add_Requires, Mutually_Exclusive()
   --     - Trade-off: No compile-time type checking, but flexible
   --
   --  2. **Typed Constraint API** (Add_Constraint(Typed_Rule))
   --     - Best for: Value-based constraints on typed options
   --     - Examples: When_Value_Requires, When_Less_Than_Forbids
   --     - Trade-off: Requires typed options, but compile-time safe
   --
   --  Both APIs work together! Use the right tool for each constraint.
   --
   ---------------------------------------------------------------------------

   --  Add a mutually exclusive constraint between two options.
   --  If both options are present, validation will fail.
   --
   --  Example:
   --    Add_Mutually_Exclusive (Root, "verbose", "quiet");
   --    -- Error: Options '--verbose' and '--quiet' cannot be used together.
   --
   --  @param Root The root command
   --  @param Option1 First option name (without --)
   --  @param Option2 Second option name (without --)
   procedure Add_Mutually_Exclusive
     (Root    : Root_Command_Access;
      Option1 : String;
      Option2 : String);

   --  Add a mutually exclusive constraint between three options.
   --
   --  @param Root The root command
   --  @param Option1 First option name (without --)
   --  @param Option2 Second option name (without --)
   --  @param Option3 Third option name (without --)
   procedure Add_Mutually_Exclusive
     (Root    : Root_Command_Access;
      Option1 : String;
      Option2 : String;
      Option3 : String);

   --  Add a dependency constraint: Option requires Required_Option.
   --  If Option is present but Required_Option is not, validation will fail.
   --
   --  Example:
   --    Add_Requires (Root, "output-file", "format");
   --    -- Error: Option '--output-file' requires '--format' to be specified.
   --
   --  @param Root The root command
   --  @param Option The option that has the requirement (without --)
   --  @param Required_Option The option that must be present (without --)
   procedure Add_Requires
     (Root            : Root_Command_Access;
      Option          : String;
      Required_Option : String);

   --  Add a "one required" group: at least one of the options must be present.
   --
   --  Example:
   --    Add_One_Required (Root, "input", "stdin");
   --    -- Error: At least one of these options is required: --input, --stdin
   --
   --  @param Root The root command
   --  @param Option1 First option name (without --)
   --  @param Option2 Second option name (without --)
   procedure Add_One_Required
     (Root    : Root_Command_Access;
      Option1 : String;
      Option2 : String);

   --  Add a co-occurring group: all options must be specified together, or none.
   --
   --  Example:
   --    Add_Co_Occurring (Root, "user", "password");
   --    -- Error: Options must be used together. Missing: --password
   --
   --  @param Root The root command
   --  @param Option1 First option name (without --)
   --  @param Option2 Second option name (without --)
   procedure Add_Co_Occurring
     (Root    : Root_Command_Access;
      Option1 : String;
      Option2 : String);

   --  Add a conflicts constraint: options cannot be used together (bidirectional).
   --
   --  Example:
   --    Add_Conflicts (Root, "json", "xml");
   --    -- Error: Options '--json' and '--xml' cannot be used together.
   --
   --  @param Root The root command
   --  @param Option1 First option name (without --)
   --  @param Option2 Second option name (without --)
   procedure Add_Conflicts
     (Root    : Root_Command_Access;
      Option1 : String;
      Option2 : String);

   --  Add a conditional requires: if Option=Value, then Required_Option is needed.
   --
   --  **DEPRECATED:** Use typed constraint API instead for better type safety:
   --    Add_Constraint(Root, Type_Options.When_Value_Requires(...))
   --
   --  Example:
   --    Add_Requires_If (Root, "compress", "gzip", "output");
   --    -- Error: Option '--compress=gzip' requires '--output' to be specified.
   --
   --  @param Root The root command
   --  @param Option The option that triggers the requirement (without --)
   --  @param Value The value that triggers the requirement
   --  @param Required_Option The option that must be present (without --)
   procedure Add_Requires_If
     (Root            : Root_Command_Access;
      Option          : String;
      Value           : String;
      Required_Option : String);

   --  Add a conditional requires-all: if Option=Value, all targets are required.
   --
   --  **DEPRECATED:** Use typed constraint API instead for better type safety:
   --    Add_Constraint(Root, Type_Options.When_Value_Requires(...))
   --
   --  Example:
   --    Add_Requires_If_All (Root, "login-method", "Basic",
   --                         Rel.To_Targets ("username", "password"));
   --    -- Error: Option '--login-method=Basic' requires: --username, --password
   --
   --  @param Root The root command
   --  @param Option The option that triggers the requirement (without --)
   --  @param Value The value that triggers the requirement
   --  @param Targets Array of required option names (without --)
   procedure Add_Requires_If_All
     (Root    : Root_Command_Access;
      Option  : String;
      Value   : String;
      Targets : Rel.Target_Array);

   --  Add a conditional conflicts: if Option=Value, target is forbidden.
   --
   --  **DEPRECATED:** Use typed constraint API instead for better type safety:
   --    Add_Constraint(Root, Type_Options.When_Value_Forbids(...))
   --
   --  Example:
   --    Add_Conflicts_If (Root, "age", "17", "nightclub");
   --    -- Error: Option '--age=17' cannot be used with '--nightclub'.
   --
   --  @param Root The root command
   --  @param Option The option that triggers the prohibition (without --)
   --  @param Value The value that triggers the prohibition
   --  @param Forbidden The option that is forbidden (without --)
   procedure Add_Conflicts_If
     (Root      : Root_Command_Access;
      Option    : String;
      Value     : String;
      Forbidden : String);

   --  Add a custom validator function for complex validation logic.
   --  The validator receives presence/value callbacks and can add any errors.
   --
   --  Example:
   --    procedure My_Validator
   --      (Is_Present : not null Rel.Argument_Present_Function;
   --       Get_Value  : Rel.Argument_Value_Function;
   --       Result     : in out Rel.Aggregate_Result);
   --
   --    Add_Custom_Validator (Root, My_Validator'Access);
   --
   --  @param Root The root command
   --  @param Validator The custom validation procedure
   procedure Add_Custom_Validator
     (Root      : Root_Command_Access;
      Validator : Rel.Custom_Validator_Function);

   ---------------------------------------------------------------------------
   --  Constraint API Level 1: Relationship API (String-Based Declarative)
   ---------------------------------------------------------------------------
   --
   --  The Relationship API provides powerful string-based declarative constraints:
   --    - Pattern helpers: Mutually_Exclusive, At_Least_One, Co_Occurring
   --    - Complex boolean logic (AND/OR/NOT)
   --    - String value comparisons (<, >, <=, >=, =, ≠, ∈)
   --    - Cardinality constraints (at_least_n, at_most_n, exactly_n)
   --    - Composite effects (multiple requirements + forbiddens)
   --    - Fluent API for customization
   --
   --  **Best for:**
   --    ✅ Flag-only constraints (presence/absence)
   --    ✅ Complex boolean logic
   --    ✅ When compile-time type checking is not needed
   --
   --  See Aclida.CLI.Validation.Relationships for condition/effect builders
   ---------------------------------------------------------------------------

   --  Add a declarative constraint rule to the root command.
   --
   --  This is the RELATIONSHIP API (string-based declarative constraints).
   --  Best for flag-only constraints and complex boolean logic.
   --
   --  Example (pattern helper):
   --    use Aclida.CLI.Validation.Relationships;
   --    Add_Constraint (Root, Mutually_Exclusive ([
   --        To_Unbounded ("verbose"),
   --        To_Unbounded ("quiet")
   --    ]));
   --
   --  Example (complex logic):
   --    use Aclida.CLI.Validation.Relationships;
   --    Add_Constraint (Root,
   --      Rule (Cond => Present ("age") and Less_Than ("age", "18"),
   --            Eff  => Must_Not_Have ([To_Unbounded ("alcohol")]),
   --            Message => "Must be 18+ for alcohol"));
   --
   --  @param Root The root command
   --  @param Rule The declarative constraint rule to add
   procedure Add_Constraint
     (Root : Root_Command_Access;
      Rule : Rel.Constraint_Rule);

   ---------------------------------------------------------------------------
   --  Constraint API Level 2: Typed Constraint API (Compile-Time Type Safety)
   ---------------------------------------------------------------------------

   --  Add a typed constraint rule to the root command.
   --
   --  This is the TYPED CONSTRAINT API for value-based constraints with
   --  compile-time type checking. It accepts Typed_Rule instances from:
   --
   --  1. **Ergonomic helpers** (recommended):
   --    - Enumerations: When_Value_Requires, When_Value_Forbids
   --    - Integers: When_Less_Than_Requires/Forbids, When_Greater_Than_*, When_In_Range_*
   --    - Floats: Same as integers
   --    - Fixed_Point: Same as integers
   --    - Modular: Same as integers
   --
   --  2. **Constraint builder** (manual):
   --    - Age_Options.Constraints(Age_Option).Less_Than(18)
   --    - Login_Options.Constraints(Login_Option).Equals(Basic)
   --
   --  **Example (ergonomic helper - recommended):**
   --    Add_Constraint (Root,
   --      Age_Options.When_Less_Than_Forbids(
   --        Age_Option, 18, [To_String_Type("nightclub")]));
   --    -- Concise, type-safe, auto-generated message!
   --
   --  **Example (manual builder):**
   --    use Aclida.CLI.Validation.Constraints;
   --    Add_Constraint (Root,
   --      Rule (Cond => Present(Age_Option) and
   --                    Age_Options.Constraints(Age_Option).Less_Than(18),
   --            Eff  => Must_Not_Have([To_String_Type("nightclub")])));
   --
   --  **When to use:**
   --    - ✅ Value-based constraints on typed options
   --    - ✅ Compile-time type safety required
   --    - ✅ Automatic error message generation desired
   --
   --  **When NOT to use:**
   --    - ❌ Simple flag-only constraints → Use Relationship API instead
   --    - ❌ (Mutually_Exclusive, At_Least_One, etc. are cleaner for flags)
   --
   --  @param Root The root command
   --  @param Rule The typed constraint rule to add
   procedure Add_Constraint
     (Root : Root_Command_Access;
      Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule);

   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------

   --  Add a subcommand to the root command.
   --  The subcommand will automatically receive a help flag.
   procedure Add_Subcommand
     (Root : Root_Command_Access;
      Cmd  : in out Aclida.CLI.Command.Command);

   --  Add a subcommand with an optional handler.
   --  This is the preferred way to add subcommands with handlers in one call.
   --
   --  @param Root The root command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root    : Root_Command_Access;
      Cmd     : in out Aclida.CLI.Command.Command;
      Handler : Aclida.CLI.Execution.Command_Handler);

   --  Add a subcommand and return its Command_Id for advanced use.
   --  Use this when you need to register hooks or middleware for the subcommand.
   --
   --  @param Root The root command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Child_Id Output: The assigned Command_Id for this subcommand
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root     : Root_Command_Access;
      Cmd      : in out Aclida.CLI.Command.Command;
      Child_Id : out Aclida.CLI.Command.Command_Id;
      Handler  : Aclida.CLI.Execution.Command_Handler := null);

   ---------------------------------------------------------------------------
   --  Nested Subcommand Management
   ---------------------------------------------------------------------------

   --  Add a subcommand to a specific parent command (enables nesting).
   --  Use this to create multi-level command hierarchies like:
   --    app remote add    (add is a subcommand of remote)
   --    app stash push    (push is a subcommand of stash)
   --
   --  @param Root The root command (provides registry and engine access)
   --  @param Parent_Id The parent command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Handler   : Aclida.CLI.Execution.Command_Handler := null);

   --  Add a subcommand to a specific parent and return its Command_Id.
   --  Use this when building deep hierarchies where you need the child's ID
   --  to add further nested subcommands.
   --
   --  Example:
   --    Add_Subcommand (App, Remote_Cmd, Remote_Id);  -- remote under root
   --    Add_Subcommand (App, Remote_Id, Add_Cmd);     -- add under remote
   --
   --  @param Root The root command (provides registry and engine access)
   --  @param Parent_Id The parent command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Child_Id Output: The assigned Command_Id for this subcommand
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Child_Id  : out Aclida.CLI.Command.Command_Id;
      Handler   : Aclida.CLI.Execution.Command_Handler := null);

   --  Find a subcommand of root by name (returns No_Command if not found)
   function Find_Subcommand
     (Root : Root_Command_Access;
      Name : String_Type) return Aclida.CLI.Command.Command_Id_Extended;

   --  Find a subcommand of a specific parent command by name.
   --  This enables navigation in nested subcommand hierarchies.
   --
   --  @param Root The root command (provides registry access)
   --  @param Parent_Id The parent command to search within
   --  @param Name The subcommand name to find
   --  @return Command_Id of the subcommand, or No_Command if not found
   function Find_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Name      : String_Type) return Aclida.CLI.Command.Command_Id_Extended;

   --  Get number of subcommands of root
   function Subcommand_Count (Root : Root_Command_Access) return Natural;

   --  Get number of subcommands of a specific command
   function Subcommand_Count
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id) return Natural;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   --  Attach a handler to the root command itself
   procedure Set_Handler
     (Root    : Root_Command_Access;
      Handler : Aclida.CLI.Execution.Handler_Procedure);

   --  Attach a handler to a subcommand by ID
   procedure Set_Handler
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Handler    : Aclida.CLI.Execution.Handler_Procedure);

   ---------------------------------------------------------------------------
   --  Command Category Management
   ---------------------------------------------------------------------------

   --  Set category for a command by ID.
   --  Commands with the same category are grouped together in help output.
   --  Use empty string to make a command uncategorized (default).
   --
   --  @param Root The root command (provides registry access)
   --  @param Command_Id The command to set category for
   --  @param Category The category name (e.g., "Package Commands:")
   procedure Set_Category
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Category   : String_Type);

   --  Get category for a command by ID.
   --  Returns empty string if command has no category set.
   --
   --  @param Root The root command (provides registry access)
   --  @param Command_Id The command to get category for
   --  @return The category name, or empty string if uncategorized
   function Get_Category
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id) return String_Type;

   ---------------------------------------------------------------------------
   --  Version Metadata
   ---------------------------------------------------------------------------

   --  Set the application version string
   procedure Set_Version
     (Root    : Root_Command_Access;
      Version : String_Type);

   --  Get the application version string
   function Get_Version (Root : Root_Command_Access) return String_Type;

   ---------------------------------------------------------------------------
   --  Author Metadata
   ---------------------------------------------------------------------------

   --  Set the full list of authors (replaces any existing authors)
   procedure Set_Authors
     (Root    : Root_Command_Access;
      Authors : Aclida.CLI.Arguments.String_Type_Array);

   --  Add a single author to the list
   procedure Add_Author
     (Root   : Root_Command_Access;
      Author : String_Type);

   --  Get all authors as an array
   function Get_Authors
     (Root : Root_Command_Access) return Aclida.CLI.Arguments.String_Type_Array;

   ---------------------------------------------------------------------------
   --  Extensible Metadata (Key-Value Store)
   ---------------------------------------------------------------------------

   --  Set a custom metadata value by key
   procedure Set_Metadata
     (Root  : Root_Command_Access;
      Key   : String_Type;
      Value : String_Type);

   --  Get a metadata value by key (returns Empty_String if not found)
   function Get_Metadata
     (Root : Root_Command_Access;
      Key  : String_Type) return String_Type;

   --  Check if a metadata key exists
   function Has_Metadata
     (Root : Root_Command_Access;
      Key  : String_Type) return Boolean;

   ---------------------------------------------------------------------------
   --  Epilogue (Bottom-of-Help Text)
   ---------------------------------------------------------------------------

   --  Set the epilogue text displayed at the bottom of help output.
   --  The epilogue appears after all other sections (options, commands).
   --  Multi-line text is supported; line breaks are preserved as-is.
   --  Common uses: examples, documentation links, copyright, contact info.
   --
   --  Example:
   --    Set_Epilogue (Root, To_String_Type
   --      ("Examples:" & LF &
   --       "  myapp install alire" & LF &
   --       "  myapp remove --force pkg" & LF & LF &
   --       "For more info: https://example.com/docs"));
   --
   --  @param Root The root command
   --  @param Epilogue The epilogue text (empty string to disable)
   procedure Set_Epilogue
     (Root     : Root_Command_Access;
      Epilogue : String_Type);

   --  Get the epilogue text for help output.
   --  Returns empty string if no epilogue is set.
   --
   --  @param Root The root command
   --  @return The epilogue text, or empty string if not set
   function Get_Epilogue (Root : Root_Command_Access) return String_Type;

   ---------------------------------------------------------------------------
   --  Main Entry Point
   ---------------------------------------------------------------------------

   --  Run the CLI application with command-line arguments.
   --
   --  This is the main entry point that handles everything:
   --    1. Reads arguments from Ada.Command_Line
   --    2. Checks for --version early exit before full parsing
   --    3. Adds help flags recursively to all subcommands
   --    4. Tokenizes and parses command-line input
   --    5. Resolves command path
   --    6. Dispatches to appropriate handler
   --    7. Handles exceptions with formatted error messages
   --
   --  @param Root_Cmd The root command for the application
   --  @return Exit code (0 for success, non-zero for errors)
   function Run (Root_Cmd : Root_Command_Access) return Exit_Code;

   ---------------------------------------------------------------------------
   --  Command Path Utilities
   ---------------------------------------------------------------------------

   --  Get the full command path as a space-separated string.
   --  Useful for help text and error messages.
   --
   --  Example: For path [root, remote, add], returns "myapp remote add"
   --
   --  @param Root_Cmd The root command (provides registry for name lookup)
   --  @param Path The command path to convert
   --  @return Space-separated command names
   function Get_Path_String
     (Root_Cmd : Root_Command_Access;
      Path     : Aclida.CLI.Command.Command_Path) return String;

   --  Get the full command path from a context as a string.
   --  Convenience wrapper around Get_Path_String.
   --
   --  @param Root_Cmd The root command
   --  @param Context The execution context containing the path
   --  @return Space-separated command names
   function Get_Path_String
     (Root_Cmd : Root_Command_Access;
      Context  : Aclida.CLI.Context.Execution_Context) return String;

   ---------------------------------------------------------------------------
   --  Help Generation
   ---------------------------------------------------------------------------

   --  Generate help text for the root command with version/authors metadata.
   --  The output includes version and authors at the top of the help text.
   --
   --  @param Root_Cmd The root command
   --  @return Formatted help text string
   function Generate_Help (Root_Cmd : Root_Command_Access) return String;

   --  Generate help text for a specific command in the hierarchy.
   --  Includes version/authors metadata when the command is the root.
   --  Usage line shows only the command name (use path overload for full path).
   --
   --  @param Root_Cmd The root command (provides registry and metadata)
   --  @param Command_Id The command to generate help for
   --  @return Formatted help text string
   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id) return String;

   --  Generate help text with full command path in usage line.
   --  Use this for nested subcommands to show "Usage: myapp remote add [OPTIONS]"
   --  instead of just "Usage: add [OPTIONS]".
   --
   --  @param Root_Cmd The root command (provides registry and metadata)
   --  @param Command_Id The command to generate help for
   --  @param Path The full command path for the usage line
   --  @return Formatted help text string
   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Path       : Aclida.CLI.Command.Command_Path) return String;

private

   ---------------------------------------------------------------------------
   --  String Vector for Authors
   ---------------------------------------------------------------------------

   package String_Type_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors
     (Index_Type   => Positive,
      Element_Type => String_Type);

   ---------------------------------------------------------------------------
   --  Typed Rule Vector
   ---------------------------------------------------------------------------

   --  Note: Using Ada.Containers.Indefinite_Vectors instead of SPARK formal
   --  containers because Typed_Rule contains access types, which SPARK formal
   --  containers don't support well. The Typed_Rule evaluation logic itself
   --  can still be SPARK-proven separately.
   package Typed_Rule_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type   => Positive,
      Element_Type => Aclida.CLI.Validation.Typed_Rules.Typed_Rule,
      "="          => Aclida.CLI.Validation.Typed_Rules."=");

   ---------------------------------------------------------------------------
   --  Metadata Map
   ---------------------------------------------------------------------------

   Default_Metadata_Capacity : constant := 50;

   package Metadata_Maps is new SPARK.Containers.Formal.Ordered_Maps
     (Key_Type     => String_Type,
      Element_Type => String_Type);

   ---------------------------------------------------------------------------
   --  Custom Argument Storage
   ---------------------------------------------------------------------------

   Max_Custom_Args : constant := 64;

   type Argument_Access_Array is
     array (Positive range <>) of Aclida.CLI.Arguments.Argument_Access;

   type Custom_Args_Record is record
      Args  : Argument_Access_Array (1 .. Max_Custom_Args);
      Count : Natural := 0;
   end record;

   ---------------------------------------------------------------------------
   --  Root Command Type - Private Part
   ---------------------------------------------------------------------------

   type Root_Command is tagged record
      --  Command infrastructure
      Registry     : Aclida.CLI.Command.Command_Registry;
      Engine       : Aclida.CLI.Execution.Execution_Engine;
      Root_Id      : Aclida.CLI.Command.Command_Id;

      --  Built-in flags (stored for later access)
      Help_Flag    : Aclida.CLI.Arguments.Flag_Access;
      Version_Flag : Aclida.CLI.Arguments.Flag_Access;

      --  Custom flags and options
      Custom_Args  : Custom_Args_Record;

      --  Option relationship constraints (FUNC-VAL-003)
      Relationships : Aclida.CLI.Validation.Relationships.Relationship_Registry :=
        Aclida.CLI.Validation.Relationships.Create_Registry;

      --  Typed constraint rules (new typed constraint system)
      Typed_Rules : Typed_Rule_Vectors.Vector;

      --  Metadata
      Version      : String_Type := Empty_String;
      Authors      : String_Type_Vectors.Vector;
      Metadata_Map : Metadata_Maps.Map (Default_Metadata_Capacity);

      --  Epilogue text displayed at bottom of help output
      Epilogue     : String_Type := Empty_String;
   end record;

   ---------------------------------------------------------------------------
   --  Internal Helpers
   ---------------------------------------------------------------------------

   --  Create the built-in help flag with proper settings
   function Create_Help_Flag return Aclida.CLI.Arguments.Flag_Access;

   --  Create the built-in help flag using -? as fallback (when -h is taken)
   function Create_Help_Flag_Fallback return Aclida.CLI.Arguments.Flag_Access;

   --  Create the built-in version flag with proper settings
   function Create_Version_Flag return Aclida.CLI.Arguments.Flag_Access;

   --  Create the built-in version flag without short form (when -V is taken)
   function Create_Version_Flag_Long_Only return Aclida.CLI.Arguments.Flag_Access;

   --  Recursively add help flag to all subcommands in the command tree
   procedure Add_Builtin_Help_Arg_Recursive
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id);

   ---------------------------------------------------------------------------
   --  Built-in Subcommand IDs
   ---------------------------------------------------------------------------

   --  ID of the built-in help subcommand (0 if not yet added)
   Help_Subcommand_Id : Aclida.CLI.Command.Command_Id_Extended := 0;

   --  ID of the built-in version subcommand (0 if not yet added)
   Version_Subcommand_Id : Aclida.CLI.Command.Command_Id_Extended := 0;

   ---------------------------------------------------------------------------
   --  Built-in Handlers
   ---------------------------------------------------------------------------

   --  Handler for the built-in 'help' subcommand
   --  Takes optional positional arguments: command path (e.g., "remote add")
   --  If no argument: shows root help
   --  If argument: resolves command path and shows its help
   procedure Handle_Help
     (Context : in out Aclida.CLI.Context.Execution_Context);

   --  Handler for the built-in 'version' subcommand
   --  Prints version information and exits
   procedure Handle_Version
     (Context : in out Aclida.CLI.Context.Execution_Context);

   --  Add built-in help subcommand to root
   procedure Add_Builtin_Help_Subcommand (Root : Root_Command_Access);

   --  Add built-in version subcommand to root
   procedure Add_Builtin_Version_Subcommand (Root : Root_Command_Access);

end Aclida.CLI.Commands.Root_Command;
