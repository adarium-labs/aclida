-------------------------------------------------------------------------------
--  Aclida.CLI.Context - Execution Context for Command Handlers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Execution context providing parsed command information to handlers.
--
--  @description
--  This package provides the Context type that is passed to command handlers
--  during execution. The context contains:
--
--    - Reference to the resolved command
--    - Parsed positional arguments (as string values)
--    - Parsed option values
--    - Flag states
--    - Execution metadata
--
--  **Recommended Handler Pattern — Captured Handles (FUNC-HCAA-001..005)**:
--
--    The preferred way to read argument, option, and flag values inside a
--    handler is to capture the access value returned by the factory function
--    (New_Argument / New_Option / New_Flag) at registration time and read
--    runtime state through that captured handle in the handler body.  This
--    eliminates runtime string resolution and the risk of name/index mismatch.
--
--    Example:
--
--       --  Registration site (library-level or enclosing record)
--       Name_Arg     : constant Arguments.Argument_Access :=
--         Arguments.New_Argument (To_String_Type ("name"), ...);
--       Verbose_Flag : constant Arguments.Flag_Access     :=
--         Arguments.New_Flag (Long_Name => To_String_Type ("verbose"), ...);
--
--       --  Handler body — no Ctx lookups needed for registered items
--       procedure My_Handler (Ctx : Execution_Context) is
--       begin
--          if Name_Arg.Is_Set then
--             Ada.Text_IO.Put_Line (To_Latin_1 (Arguments.Get_Value (Name_Arg)));
--          end if;
--          if Verbose_Flag.Is_Set then
--             ...
--          end if;
--       end My_Handler;
--
--    See also:
--      libs/cli/examples/advanced_parsing/  (canonical working example)
--      docs/adr/0015-ban-name-and-index-lookups-in-handlers.md
--      docs/tech-specs/handler-captured-arg-access.md
--
--  **Legacy Compatibility Surface (scheduled for removal)**:
--
--    The name-based and index-based lookup accessors below remain present as
--    a temporary compatibility surface for existing call sites.  They are NOT
--    the preferred pattern for new handler code and are scheduled for removal
--    in downstream feature EXECUTION-CONTEXT-NARROW (see ADR-0015, Section 6.3).
--    Affected accessors:
--
--      Get_Argument (Ctx, Name)       — name-based lookup (legacy)
--      Get_Argument (Ctx, Index)      — index-based lookup (legacy)
--      Get_Argument_Or (...)          — name-based with default (legacy)
--      Get_Option (Ctx, Name)         — name-based lookup (legacy)
--      Get_Option_Or (...)            — name-based with default (legacy)
--      Get_Option_Values (Ctx, Name)  — name-based multi-value (legacy)
--      Get_Flag (Ctx, Name)           — name-based flag lookup (legacy)
--      Get_Argument_Ref (Ctx, Name)   — indirect ref lookup (legacy)
--
--    Do not introduce NEW call sites using these accessors.  Capture the
--    handle at registration time instead (FUNC-HCAA-005).
--
--  Requirements Coverage:
--    - FUNC-HCAA-001: Capturable registration handles @relation(FUNC-HCAA-001)
--    - FUNC-HCAA-002: Typed value access via captured handles @relation(FUNC-HCAA-002)
--    - FUNC-HCAA-003: Flag state via captured Flag_Access @relation(FUNC-HCAA-003)
--    - FUNC-HCAA-004: Registration-to-execution handle identity @relation(FUNC-HCAA-004)
--    - FUNC-HCAA-005: No new name/index lookups in handlers @relation(FUNC-HCAA-005)
--    - FUNC-CMD-004: Pre/post-run hooks (context for handlers) @relation(FUNC-CMD-004)
--    - FUNC-CMD-005: Middleware (context threading) @relation(FUNC-CMD-005)
--    - FUNC-CMD-009: Command callbacks (handler context) @relation(FUNC-CMD-009)
--    - FUNC-VAL-008: Type-safe handler value access (Get_Argument_Ref) @relation(FUNC-VAL-008)
--    - FUNC-VAL-009: Validation before handler invocation (context populated after validation) @relation(FUNC-VAL-009)

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Arguments;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with String_Types; use String_Types;

package Aclida.CLI.Context
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Command.Command_Id_Extended;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Args renames Aclida.CLI.Arguments;
   package Par renames Aclida.CLI.Parsing.Parser;
   package AST renames Aclida.CLI.Parsing.AST;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of positional arguments
   Max_Arguments : constant := 64;

   --  Maximum number of parsed options
   Max_Options : constant := 64;

   --  Maximum metadata entries
   Max_Metadata : constant := 16;

   --  Maximum number of typed argument references
   Max_Typed_Args : constant := 64;

   ---------------------------------------------------------------------------
   --  Argument Entry Type
   ---------------------------------------------------------------------------

   --  Named argument with its parsed value
   type Argument_Entry is record
      Name  : String_Type;  --  Argument name (for named args)
      Value : String_Type;  --  Parsed string value
      Index : Positive;     --  Position index (1-based)
   end record;

   function Arguments_Equal (Left, Right : Argument_Entry) return Boolean
   is (Left.Name = Right.Name);

   package Argument_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Argument_Entry, "=" => Arguments_Equal);

   subtype Argument_Vector is Argument_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Metadata Entry Type
   ---------------------------------------------------------------------------

   --  Key-value metadata for execution
   type Metadata_Entry is record
      Key   : String_Type;
      Value : String_Type;
   end record;

   function Metadata_Equal (Left, Right : Metadata_Entry) return Boolean
   is (Left.Key = Right.Key);

   package Metadata_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Metadata_Entry, "=" => Metadata_Equal);

   subtype Metadata_Vector is Metadata_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Execution State
   ---------------------------------------------------------------------------

   --  Execution phase tracking
   type Execution_Phase is
     (Phase_Not_Started,   --  Context created, execution not begun
      Phase_Pre_Hooks,     --  Running pre-execution hooks
      Phase_Middleware,    --  Running middleware chain
      Phase_Handler,       --  Running command handler
      Phase_Post_Hooks,    --  Running post-execution hooks
      Phase_Completed,     --  Execution completed successfully
      Phase_Error);        --  Execution terminated with error

   --  Execution state record
   type Execution_State is record
      Phase       : Execution_Phase;
      Error_Msg   : String_Type;  --  Error message if Phase = Phase_Error
      Exit_Code   : Integer;      --  Requested exit code (0 = success)
      Should_Exit : Boolean;      --  True if execution should terminate
   end record;

   ---------------------------------------------------------------------------
   --  Typed Argument Reference Storage
   ---------------------------------------------------------------------------
   --  Storage for polymorphic Argument_Access references, allowing handlers
   --  to retrieve typed arguments directly. SPARK_Mode is disabled for these
   --  declarations since they involve class-wide access types.

   type Typed_Arg_Entry is record
      Name : String_Type;              --  Argument/option name for lookup
      Ref  : Args.Argument_Access := null;  --  Reference to typed argument
   end record;

   type Typed_Arg_Array is array (1 .. Max_Typed_Args) of Typed_Arg_Entry;

   type Typed_Args_Storage is record
      Count : Natural := 0;
      Refs  : Typed_Arg_Array;
   end record;

   ---------------------------------------------------------------------------
   --  Execution Context Type
   ---------------------------------------------------------------------------

   --  Full execution context passed to handlers
   type Execution_Context is record
      --  Command reference
      Command_Id   : Cmd.Command_Id_Extended;                   --  Resolved command ID
      Command_Name : String_Type;                               --  Resolved command name
      Command_Path : Cmd.Command_Path (Cmd.Max_Path_Depth);    --  Full path

      --  Parsed values
      Arguments : Argument_Vector (Max_Arguments);  --  Positional args
      Options   : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);

      --  Typed argument references (for type-safe handler access)
      Typed_Args : Typed_Args_Storage;

      --  Unknown parameters collected in Collector mode @relation(FUNC-PARSE-007)
      Unknown_Params : AST.Unknown_Parameter_Vector (AST.MAX_UNKNOWN_PARAMETERS);

      --  Execution state
      State : Execution_State;

      --  Metadata
      Metadata : Metadata_Vector (Max_Metadata);

      --  Conflict resolution strategy (copied from Root_Command at Run time)
      --  @relation(FUNC-PARSE-005)
      Conflict_Strategy : Opt.Conflict_Strategy := Opt.Local_Priority;
   end record;

   ---------------------------------------------------------------------------
   --  Context Creation
   ---------------------------------------------------------------------------

   --  Create an empty execution context
   function Create_Context return Execution_Context
   with
     Post =>
       Get_Command_Id (Create_Context'Result) = Cmd.No_Command
       and then Get_Phase (Create_Context'Result) = Phase_Not_Started;

   --  Create context with command reference
   function Create_Context (Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path) return Execution_Context
   with
     Pre  => Cmd.Path_Length (Path) > 0,
     Post =>
       Get_Command_Id (Create_Context'Result) = Cmd.Command_Id_Extended (Command_Id)
       and then Get_Phase (Create_Context'Result) = Phase_Not_Started;

   ---------------------------------------------------------------------------
   --  Context State Accessors
   ---------------------------------------------------------------------------

   --  Get the resolved command ID
   function Get_Command_Id (Ctx : Execution_Context) return Cmd.Command_Id_Extended
   is (Ctx.Command_Id);

   --  Get the resolved command name
   function Get_Command_Name (Ctx : Execution_Context) return String
   is (To_Latin_1 (Ctx.Command_Name));

   --  Check if context has a command
   function Has_Command (Ctx : Execution_Context) return Boolean
   is (Ctx.Command_Id /= Cmd.No_Command);

   --  Get the full command path (e.g., [root, remote, add])
   function Get_Command_Path (Ctx : Execution_Context) return Cmd.Command_Path
   is (Ctx.Command_Path);

   --  Get command path depth (1 = root only, 2 = root + subcommand, etc.)
   function Get_Path_Depth (Ctx : Execution_Context) return Natural
   is (Cmd.Path_Length (Ctx.Command_Path));

   --  Get command ID at specific path index (1-based)
   --  Index 1 = root, Index 2 = first subcommand, etc.
   function Get_Path_Command_Id (Ctx : Execution_Context; Index : Positive) return Cmd.Command_Id
   with Pre => Index <= Get_Path_Depth (Ctx);

   --  Get current execution phase
   function Get_Phase (Ctx : Execution_Context) return Execution_Phase
   is (Ctx.State.Phase);

   --  Check if execution should exit
   function Should_Exit (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Should_Exit);

   --  Get exit code
   function Get_Exit_Code (Ctx : Execution_Context) return Integer
   is (Ctx.State.Exit_Code);

   --  Get error message
   function Get_Error_Message (Ctx : Execution_Context) return String
   is (To_Latin_1 (Ctx.State.Error_Msg));

   --  Check if execution had error
   function Has_Error (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Phase = Phase_Error);

   ---------------------------------------------------------------------------
   --  Argument Access
   ---------------------------------------------------------------------------

   --  Argument lookup result
   type Argument_Result is record
      Found : Boolean;
      Value : String_Type;
   end record;

   No_Argument : constant Argument_Result := (Found => False, Value => Empty_String);

   --  Check if lookup found an argument
   function Has_Value (Result : Argument_Result) return Boolean
   is (Result.Found);

   --  Get argument value as string
   function Get_Value (Result : Argument_Result) return String
   with Pre => Has_Value (Result);

   --  Get number of arguments
   function Argument_Count (Ctx : Execution_Context) return Natural
   is (Natural (Argument_Vectors.Length (Ctx.Arguments)));

   --  Get argument by name.
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   --  For new handler code, capture the Argument_Access returned by
   --  New_Argument at registration time and call Is_Set / Get_Value on the
   --  handle directly (FUNC-HCAA-002, FUNC-HCAA-005).
   function Get_Argument (Ctx : Execution_Context; Name : String_Type) return Argument_Result;

   --  Get argument by position (1-based).
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   --  For new handler code, capture the Argument_Access at registration time
   --  and read state through that handle instead (FUNC-HCAA-002, FUNC-HCAA-005).
   function Get_Argument (Ctx : Execution_Context; Index : Positive) return Argument_Result
   with Pre => Index <= Argument_Count (Ctx);

   --  Get argument value or default.
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   function Get_Argument_Or (Ctx : Execution_Context; Name : String_Type; Default : String_Type) return String;

   ---------------------------------------------------------------------------
   --  Option Access
   ---------------------------------------------------------------------------

   --  Option lookup result
   type Option_Result is record
      Found : Boolean;
      Value : String_Type;
   end record;

   No_Option : constant Option_Result := (Found => False, Value => Empty_String);

   --  Check if lookup found an option
   function Has_Value (Result : Option_Result) return Boolean
   is (Result.Found);

   --  Get option value as string
   function Get_Value (Result : Option_Result) return String
   with Pre => Has_Value (Result);

   --  Get number of options
   function Option_Count (Ctx : Execution_Context) return Natural
   is (Natural (Opt.Extended_Option_Vectors.Length (Ctx.Options)));

   --  Get option by name (short or long).
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   --  For new handler code, capture the Argument_Access returned by
   --  New_Option at registration time and call Is_Set / Get_Value on the
   --  handle directly (FUNC-HCAA-002, FUNC-HCAA-005).
   function Get_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;

   --  Get option value or default.
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   function Get_Option_Or (Ctx : Execution_Context; Name : String_Type; Default : String_Type) return String;

   --  Get all values for multi-value option.
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   function Get_Option_Values (Ctx : Execution_Context; Name : String_Type) return Opt.Value_Vector;

   ---------------------------------------------------------------------------
   --  Level-Aware Option Access (FUNC-PARSE-005) @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Get option using the configured conflict resolution strategy.
   --  Searches the command hierarchy according to the active strategy.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Ctx The execution context
   --  @param Name Option name (short or long)
   --  @param Strategy The conflict resolution strategy to apply
   --  @return Option_Result with the resolved value
   function Get_Option
     (Ctx : Execution_Context; Name : String_Type; Strategy : Opt.Conflict_Strategy) return Option_Result;

   --  Get option from the local (leaf) command only.
   --  Ignores options from parent commands.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Ctx The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at local level
   function Get_Local_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;

   --  Get option from the immediate parent command only.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Ctx The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at parent level
   function Get_Parent_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;

   --  Get option from the root command only.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Ctx The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at root level
   function Get_Root_Option (Ctx : Execution_Context; Name : String_Type) return Option_Result;

   --  Get all values for an option from every level in the command path,
   --  ordered from root to leaf. Useful for merge scenarios or debugging.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Ctx The execution context
   --  @param Name Option name (short or long)
   --  @return Value vector containing all values from root to leaf
   function Get_Option_Chain (Ctx : Execution_Context; Name : String_Type) return Opt.Value_Vector;

   ---------------------------------------------------------------------------
   --  Flag Access
   ---------------------------------------------------------------------------

   --  Get flag state by name (False if not found).
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   --  For new handler code, capture the Flag_Access returned by New_Flag at
   --  registration time and call Is_Set on that handle directly
   --  (FUNC-HCAA-003, FUNC-HCAA-005).  Example:
   --
   --     Verbose : constant Arguments.Flag_Access :=
   --       Arguments.New_Flag (Long_Name => To_String_Type ("verbose"));
   --     ...
   --     --  In the handler:
   --     if Verbose.Is_Set then ... end if;
   function Get_Flag (Ctx : Execution_Context; Name : String_Type) return Boolean;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Access (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Get the number of unknown parameters collected during parsing.
   --  Returns 0 unless the command uses Collector mode.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Ctx The execution context
   --  @return Number of unknown parameters
   function Unknown_Parameter_Count (Ctx : Execution_Context) return Natural
   is (Natural (AST.Unknown_Parameter_Vectors.Length (Ctx.Unknown_Params)));

   --  Get unknown parameter by index (1-based).
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Ctx The execution context
   --  @param Index The 1-based index
   --  @return The unknown parameter record
   function Get_Unknown_Parameter (Ctx : Execution_Context; Index : Positive) return AST.Unknown_Parameter
   with Pre => Index <= Unknown_Parameter_Count (Ctx);

   --  Check if any unknown parameters were collected.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Ctx The execution context
   --  @return True if at least one unknown parameter was collected
   function Has_Unknown_Parameters (Ctx : Execution_Context) return Boolean
   is (Unknown_Parameter_Count (Ctx) > 0);

   --  Add an unknown parameter to the context (called by Run during parsing).
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Ctx The execution context
   --  @param Param The unknown parameter to add
   procedure Add_Unknown_Parameter (Ctx : in out Execution_Context; Param : AST.Unknown_Parameter)
   with Pre => Unknown_Parameter_Count (Ctx) < AST.MAX_UNKNOWN_PARAMETERS;

   ---------------------------------------------------------------------------
   --  Typed Argument Access
   ---------------------------------------------------------------------------
   --  Access to polymorphic Argument_Access for type-safe value retrieval.
   --  Handlers use the appropriate typed package's Get_Value function.

   --  Get typed argument reference by name (returns null if not found).
   --
   --  LEGACY — scheduled for removal in EXECUTION-CONTEXT-NARROW (ADR-0015).
   --  For new handler code, capture the Argument_Access at registration time
   --  and use it directly; do not call this function (FUNC-HCAA-005).
   function Get_Argument_Ref (Ctx : Execution_Context; Name : String_Type) return Args.Argument_Access
   with SPARK_Mode => Off;

   --  Check if a typed argument reference exists
   function Has_Typed_Arg (Ctx : Execution_Context; Name : String_Type) return Boolean
   with SPARK_Mode => Off;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   --  Get metadata by key
   function Get_Metadata (Ctx : Execution_Context; Key : String_Type) return String;

   --  Check if metadata key exists
   function Has_Metadata (Ctx : Execution_Context; Key : String_Type) return Boolean;

   ---------------------------------------------------------------------------
   --  Context Modification
   ---------------------------------------------------------------------------

   --  Add a positional argument
   procedure Add_Argument (Ctx : in out Execution_Context; Name : String_Type; Value : String_Type; Index : Positive)
   with Pre => Argument_Count (Ctx) < Max_Arguments, Post => Argument_Count (Ctx) = Argument_Count (Ctx)'Old + 1;

   --  Add an option (copies from Extended_Option)
   procedure Add_Option (Ctx : in out Execution_Context; Opt : Aclida.CLI.Command.Options.Extended_Option)
   with Pre => Option_Count (Ctx) < Max_Options, Post => Option_Count (Ctx) = Option_Count (Ctx)'Old + 1;

   --  Add a typed argument reference for type-safe handler access.
   --  The Argument_Access must remain valid for the lifetime of the context.
   procedure Add_Typed_Arg_Ref (Ctx : in out Execution_Context; Name : String_Type; Ref : Args.Argument_Access)
   with SPARK_Mode => Off;

   --  Set metadata value
   procedure Set_Metadata (Ctx : in out Execution_Context; Key : String_Type; Value : String_Type);

   --  Set execution phase
   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase);

   --  Set error state
   procedure Set_Error (Ctx : in out Execution_Context; Message : String_Type);

   --  Request exit with code (sets Should_Exit = True)
   procedure Request_Exit (Ctx : in out Execution_Context; Exit_Code : Integer := 0);

   --  Set exit code without requesting exit.
   --  Use this when handler completes but wants non-zero exit code.
   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer);

   --  Set the command name (for context population)
   procedure Set_Command_Name (Ctx : in out Execution_Context; Name : String_Type);

   --  Clear error state
   procedure Clear_Error (Ctx : in out Execution_Context);

end Aclida.CLI.Context;
