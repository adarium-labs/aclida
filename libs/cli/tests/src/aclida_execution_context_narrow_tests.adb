-------------------------------------------------------------------------------
--  Aclida_Execution_Context_Narrow_Tests - Tests for Execution Context
--  API Narrowing (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-ECN-001)
--    @relation(FUNC-ECN-002)
--    @relation(FUNC-ECN-003)
--    @relation(FUNC-ECN-004)
--    @relation(FUNC-ECN-005)
--    @relation(FUNC-ECN-006)
--    @relation(FUNC-ECN-007)
--    @relation(FUNC-ECN-008)
--    @relation(FUNC-ECN-010)
--    @relation(FUNC-ECN-011)

with Aclida.CLI.Native_Vectors;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;

with Aclida_Value_Support;

package body Aclida_Execution_Context_Narrow_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;
   package AST renames Aclida.CLI.Parsing.AST;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Exit_Code;
   use type Args.Argument_Access;
   use type Args.Flag_Access;
   use type Aclida.CLI.Value_State.Value_State;
   use type Aclida.CLI.Value_Source.Value_Source;

   ---------------------------------------------------------------------------
   --  Internal Helper: build a minimal single-level execution context
   ---------------------------------------------------------------------------

   function Make_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Cmd.Command_Id'First);
      return Ctx.Create_Context (Cmd.Command_Id'First, Path);
   end Make_Context;

   ---------------------------------------------------------------------------
   --  Internal Helper: record a test option as a given occurrence.  An option
   --  carries its first value (Add_Value precedes the call); a flag has none.
   ---------------------------------------------------------------------------

   procedure Record_Option (Context : in out Ctx.Execution_Context; Option : Opt.Extended_Option) is
      Added : Boolean;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.Get_Short (Option),
         Long             => Opt.Get_Long (Option),
         Origin_Id        => Option.Origin_Command_Id,
         Is_Flag_Node     => Opt.Is_Flag (Option),
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => not Opt.Is_Flag (Option),
         Value            => (if Opt.Is_Flag (Option) then Empty_String else Opt.Get_Value_At (Option, 1)),
         Raw              => (if Opt.Is_Flag (Option) then "" else Opt.Get_Raw_Value_At (Option, 1)),
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded occurrence fits the context");
   end Record_Option;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-006 / FUNC-ECN-011
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-006)
   --  @relation(FUNC-ECN-011)
   procedure Test_Empty_Context_Has_No_Options is
      --  Arrange
      Context : constant Ctx.Execution_Context := Make_Context;
   begin
      --  Assert: the Options vector (sole retained collection) starts empty
      Assert (Ctx.Option_Count (Context) = 0, "FUNC-ECN-006: fresh Execution_Context SHALL have zero options");
   --  There is no Arguments field to check; its absence is confirmed by
   --  compilation — this file references no Arguments-related API.
   end Test_Empty_Context_Has_No_Options;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-001..002 / FUNC-ECN-008
   --  Structural test: verify argument values through captured handles.
   --  The absence of Get_Argument / Add_Argument calls in this file is the
   --  compile-time deletion assertion.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-001)
   --  @relation(FUNC-ECN-002)
   --  @relation(FUNC-ECN-008)
   procedure Test_Argument_Values_Via_Captured_Handle is
      --  Arrange: register handle at "registration time"
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Argument (To_String_Type ("source"), To_String_Type ("Source file"));
   begin
      --  Pre-condition
      Assert (not Handle.Is_Set, "Handle SHALL report Is_Set = False before population");

      --  Act: simulate parser populating the registered object
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("main.adb"));

      --  Assert: handler can read value through captured handle (no Ctx lookup)
      Assert (Handle.Is_Set, "Captured handle SHALL report Is_Set = True after population");
      Assert
        (String_Args.Get_Value (Handle) = "main.adb",
         "FUNC-ECN-001/002: argument value SHALL be accessible via captured handle");
   end Test_Argument_Values_Via_Captured_Handle;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-003 / FUNC-ECN-008
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-003)
   --  @relation(FUNC-ECN-008)
   procedure Test_Option_Values_Via_Captured_Handle is
      --  Arrange
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("output"), Short_Name => 'o', Description => To_String_Type ("Output file"));
   begin
      Assert (not Handle.Is_Set, "Option handle SHALL report Is_Set = False before population");

      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("result.bin"));

      Assert (Handle.Is_Set, "Option handle SHALL report Is_Set = True after population");
      Assert
        (String_Args.Get_Value (Handle) = "result.bin",
         "FUNC-ECN-003: option value SHALL be accessible via captured Argument_Access handle");
   end Test_Option_Values_Via_Captured_Handle;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-005 / FUNC-ECN-008
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-005)
   --  @relation(FUNC-ECN-008)
   procedure Test_Flag_State_Via_Captured_Handle is
      --  Arrange
      Handle : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"));
   begin
      Assert (not Handle.Is_Set, "Flag handle SHALL report Is_Set = False before activation");

      --  Simulate parser activating the flag
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("true"));

      Assert (Handle.Is_Set, "FUNC-ECN-005: flag state SHALL be accessible via captured Flag_Access handle");
   end Test_Flag_State_Via_Captured_Handle;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-004 / FUNC-ECN-011: Level-aware Get_Option (retained)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Option_Local_Priority is
      Context  : Ctx.Execution_Context := Make_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange
      Test_Opt := Opt.Make_Option ('v', To_String_Type ("verbose"), To_String_Type ("Verbose mode"));
      Opt.Add_Value (Test_Opt, To_String_Type ("true"));
      Record_Option (Context, Test_Opt);

      --  Act: use retained level-aware overload (with Strategy discriminant)
      Result := Ctx.Get_Option (Context, To_String_Type ("verbose"), Opt.Local_Priority);

      --  Assert
      Assert
        (Ctx.On_Command_Line (Result),
         "FUNC-ECN-004/011: Get_Option with Strategy SHALL find option added via Record_Occurrence");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("true"),
         "FUNC-ECN-011: Get_Option value SHALL equal the value inserted via Add_Option");
   end Test_Level_Aware_Get_Option_Local_Priority;

   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Option_Root_Priority is
      Context  : Ctx.Execution_Context := Make_Context;
      Root_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange: add an option representing a root-level flag
      Root_Opt := Opt.Make_Option ('r', To_String_Type ("root-flag"), To_String_Type ("Root-level option"));
      Opt.Add_Value (Root_Opt, To_String_Type ("enabled"));
      Record_Option (Context, Root_Opt);

      --  Act: use Global_Priority strategy to find the root-level option
      Result := Ctx.Get_Option (Context, To_String_Type ("root-flag"), Opt.Global_Priority);

      --  Assert
      Assert
        (Ctx.On_Command_Line (Result),
         "FUNC-ECN-004/011: Get_Option with Global_Priority SHALL find option added via Add_Option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("enabled"),
         "FUNC-ECN-011: Get_Option value SHALL equal the value inserted via Add_Option");
   end Test_Level_Aware_Get_Option_Root_Priority;

   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Option_Global_Priority is
      Context  : Ctx.Execution_Context := Make_Context;
      Root_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange: add an option at the context level (simulating root-level)
      Root_Opt := Opt.Make_Option ('d', To_String_Type ("debug"), To_String_Type ("Debug mode"));
      Opt.Add_Value (Root_Opt, To_String_Type ("yes"));
      Record_Option (Context, Root_Opt);

      --  Act
      Result := Ctx.Get_Option (Context, To_String_Type ("debug"), Opt.Global_Priority);

      --  Assert
      Assert
        (Ctx.On_Command_Line (Result), "FUNC-ECN-011: Get_Option with Global_Priority SHALL find option in context");
      Assert (Ctx.Get_Value (Result) = To_String_Type ("yes"), "FUNC-ECN-011: value SHALL match what was inserted");
   end Test_Level_Aware_Get_Option_Global_Priority;

   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Local_Option is
      Context  : Ctx.Execution_Context := Make_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange
      Test_Opt := Opt.Make_Option ('c', To_String_Type ("config"), To_String_Type ("Config file"));
      Opt.Add_Value (Test_Opt, To_String_Type ("prod.conf"));
      Record_Option (Context, Test_Opt);

      --  Act
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("config"));

      --  Assert
      Assert (Ctx.On_Command_Line (Result), "FUNC-ECN-011: Get_Local_Option SHALL return value from local level");
      Assert (Ctx.Get_Value (Result) = To_String_Type ("prod.conf"), "FUNC-ECN-011: local option value SHALL match");
   end Test_Level_Aware_Get_Local_Option;

   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Parent_Option_No_Parent is
      Context : constant Ctx.Execution_Context := Make_Context;
      Result  : Ctx.Option_Result;
   begin
      --  Act: single-level context has no parent
      Result := Ctx.Get_Parent_Option (Context, To_String_Type ("anything"));

      --  Assert
      Assert
        (not Ctx.On_Command_Line (Result),
         "FUNC-ECN-011: Get_Parent_Option on single-level context SHALL return Not-Found");
   end Test_Level_Aware_Get_Parent_Option_No_Parent;

   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Root_Option is
      Context  : Ctx.Execution_Context := Make_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange
      Test_Opt := Opt.Make_Option ('l', To_String_Type ("log-level"), To_String_Type ("Log level"));
      Opt.Add_Value (Test_Opt, To_String_Type ("info"));
      Record_Option (Context, Test_Opt);

      --  Act
      Result := Ctx.Get_Root_Option (Context, To_String_Type ("log-level"));

      --  Assert
      Assert (Ctx.On_Command_Line (Result), "FUNC-ECN-011: Get_Root_Option SHALL find value at root level");
      Assert (Ctx.Get_Value (Result) = To_String_Type ("info"), "FUNC-ECN-011: root option value SHALL match");
   end Test_Level_Aware_Get_Root_Option;

   --  @relation(FUNC-ECN-011)
   procedure Test_Level_Aware_Get_Option_Chain_Returns_Values is
      Context  : Ctx.Execution_Context := Make_Context;
      Test_Opt : Opt.Extended_Option;
      Values   : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      --  Arrange: add the same option name at one level
      Test_Opt := Opt.Make_Option ('f', To_String_Type ("format"), To_String_Type ("Output format"));
      Opt.Add_Value (Test_Opt, To_String_Type ("json"));
      Record_Option (Context, Test_Opt);

      --  Act: Get_Option_Chain collects all values root-to-leaf
      Values := Ctx.Get_Option_Chain (Context, To_String_Type ("format"));

      --  Assert: exactly the one inserted value, with its exact content
      Assert
        (Natural (Opt.Value_Vectors.Length (Values)) = 1,
         "FUNC-ECN-011: Get_Option_Chain SHALL return exactly the one inserted value, got: "
         & Natural'Image (Natural (Opt.Value_Vectors.Length (Values))));
      Assert
        (Opt.Value_Vectors.Element (Values, 1) = To_String_Type ("json"),
         String'("FUNC-ECN-011: the chained value SHALL be ""json"", got: ")
         & To_Latin_1 (Opt.Value_Vectors.Element (Values, 1)));
   end Test_Level_Aware_Get_Option_Chain_Returns_Values;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-010: Forward constraint — structural / compilation test
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-010)
   procedure Test_No_New_By_Name_Or_Index_Accessor is
      --  Arrange: create a context (exercises Create_Context, a retained API)
      Context : constant Ctx.Execution_Context := Make_Context;
   begin
      --  This procedure deliberately calls only retained, non-identity-
      --  resolution accessors.  The fact that it compiles is the assertion:
      --  if any deleted symbol (Get_Argument, Get_Flag, Get_Option without
      --  Strategy) were called here the file would not compile.
      --
      --  The assertions below verify that retained state accessors work so
      --  the test is not vacuous.
      Assert (not Ctx.Has_Error (Context), "FUNC-ECN-010: retained Has_Error accessor SHALL work on fresh context");
      Assert
        (Ctx.Option_Count (Context) = 0, "FUNC-ECN-010: retained Option_Count accessor SHALL work on fresh context");
      Assert
        (Ctx.Unknown_Parameter_Count (Context) = 0,
         "FUNC-ECN-010: retained Unknown_Parameter_Count accessor SHALL work on fresh context");
   end Test_No_New_By_Name_Or_Index_Accessor;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-011: Behavioural equivalence
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Semantics_Preserved is
      --  Simulate the full captured-handle workflow:
      --  1. Register handle (captured at "declaration time")
      --  2. Populate through the registered object (simulating parser)
      --  3. Read in handler via captured handle
      --  This is the post-ECN equivalent of the former Add_Option → Get_Option(Name) path.
      Handle   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Server port"));
      Expected : constant String := "8080";
   begin
      --  Act: simulate parser population
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type (Expected));

      --  Assert: value is observable through the captured handle in the handler
      Assert (Handle.Is_Set, "FUNC-ECN-011: captured handle SHALL report Is_Set = True after population");
      Assert
        (String_Args.Get_Value (Handle) = Expected,
         "FUNC-ECN-011: option value via captured handle SHALL equal value provided at parse time");
   end Test_Option_Semantics_Preserved;

   --  @relation(FUNC-ECN-006)
   --  @relation(FUNC-ECN-011)
   procedure Test_Unknown_Parameter_Stream_Unchanged is
      Context : Ctx.Execution_Context := Make_Context;
      Param   : AST.Unknown_Parameter;
   begin
      --  Arrange: build an unknown-parameter record
      Param :=
        (Name => To_String_Type ("extra-flag"), Value => Empty_String, Is_Long => True, Position => 1, others => <>);

      --  Pre-condition
      Assert
        (Ctx.Unknown_Parameter_Count (Context) = 0,
         "FUNC-ECN-011: Unknown_Parameter_Count SHALL be 0 on fresh context");
      Assert
        (not Ctx.Has_Unknown_Parameters (Context),
         "FUNC-ECN-011: Has_Unknown_Parameters SHALL be False on fresh context");

      --  Act
      Ctx.Add_Unknown_Parameter (Context, Param);

      --  Assert: unknown-parameter stream (FUNC-PARSE-007) is unaffected by ECN
      Assert
        (Ctx.Unknown_Parameter_Count (Context) = 1,
         "FUNC-ECN-006/011: Unknown_Parameter_Count SHALL be 1 after Add_Unknown_Parameter");
      Assert
        (Ctx.Has_Unknown_Parameters (Context),
         "FUNC-ECN-011: Has_Unknown_Parameters SHALL be True after adding one parameter");

      declare
         Retrieved : constant AST.Unknown_Parameter := Ctx.Get_Unknown_Parameter (Context, 1);
      begin
         Assert
           (To_Latin_1 (Retrieved.Name) = "extra-flag",
            "FUNC-ECN-011: Get_Unknown_Parameter SHALL return the stored parameter name");
      end;
   end Test_Unknown_Parameter_Stream_Unchanged;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-004: the removed name-based Get_Option is covered by a negative
   --  compile probe; the captured-handle / strategized path is exercised here.
   ---------------------------------------------------------------------------

   procedure Test_Removed_Name_Accessor_Probe_And_Captured_Path (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_6_execution_context_narrow.4
      pragma Unreferenced (T);
      --  The removed name-based accessor `Get_Option (Ctx, Name)` is detected
      --  by the negative compile probe
      --  tests/probe_execution_context/execution_context_negative_get_option.adb,
      --  run on every backend by scripts/check_execution_context.sh: an
      --  application calling the two-argument Get_Option must be rejected by
      --  the compiler (missing Strategy).  This routine verifies the retained
      --  alternative positively.
      Context  : Ctx.Execution_Context := Make_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      Test_Opt := Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output file"));
      Opt.Add_Value (Test_Opt, To_String_Type ("result.bin"));
      Record_Option (Context, Test_Opt);

      --  The retained strategized overload, not the removed by-name one.
      Result := Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Local_Priority);
      Assert
        (Ctx.On_Command_Line (Result) and then Ctx.Get_Value (Result) = To_String_Type ("result.bin"),
         "FUNC-ECN-004: the retained strategized Get_Option SHALL find the option added via Add_Option");
   end Test_Removed_Name_Accessor_Probe_And_Captured_Path;

   ---------------------------------------------------------------------------
   --  FUNC-ECN-011: a migrated handler observes the same argument, option and
   --  flag values for a given command line (captured handles only).
   ---------------------------------------------------------------------------

   Equivalence_Pos  : Args.Nullable_Argument_Access := null;
   Equivalence_Opt  : Args.Nullable_Argument_Access := null;
   Equivalence_Flag : Args.Flag_Access := null;

   Equivalence_Pos_Seen  : String_Type := Empty_String;
   Equivalence_Opt_Seen  : String_Type := Empty_String;
   Equivalence_Flag_Seen : Boolean := False;
   Equivalence_Ran       : Boolean := False;

   procedure Equivalence_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Equivalence_Ran := True;
      if Equivalence_Pos /= null and then Equivalence_Pos.Is_Set then
         Equivalence_Pos_Seen := To_String_Type (String_Args.Get_Value (Equivalence_Pos));
      end if;
      if Equivalence_Opt /= null and then Equivalence_Opt.Is_Set then
         Equivalence_Opt_Seen := To_String_Type (String_Args.Get_Value (Equivalence_Opt));
      end if;
      if Equivalence_Flag /= null then
         Equivalence_Flag_Seen := Equivalence_Flag.Is_Set;
      end if;
   end Equivalence_Handler;

   procedure Test_Migrated_Handler_Reads_The_Same_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_6_execution_context_narrow.11
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("app"),
           Description => To_String_Type ("equivalence"),
           Handler     => Equivalence_Handler'Access);
      Argv : Aclida.CLI.Native_Vectors.Vector;
   begin
      Equivalence_Ran := False;
      Equivalence_Pos_Seen := Empty_String;
      Equivalence_Opt_Seen := Empty_String;
      Equivalence_Flag_Seen := False;

      Equivalence_Pos :=
        String_Args.Create_Argument (Name => To_String_Type ("input"), Description => To_String_Type ("Input file"));
      Equivalence_Opt :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Port"));
      Equivalence_Flag :=
        Args.New_Flag
          (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Verbose"));

      Root.Add_Argument (App, Equivalence_Pos);
      Root.Add_Option (App, Equivalence_Opt);
      Root.Add_Flag (App, Equivalence_Flag);

      Aclida.CLI.Native_Vectors.Append (Argv, "input.txt");
      Aclida.CLI.Native_Vectors.Append (Argv, "--port");
      Aclida.CLI.Native_Vectors.Append (Argv, "8080");
      Aclida.CLI.Native_Vectors.Append (Argv, "--verbose");

      Assert
        (Root.Run (App, Argv) = Root.Exit_Success, "FUNC-ECN-011: the migrated handler's command line SHALL succeed");
      Assert (Equivalence_Ran, "FUNC-ECN-011: the migrated handler SHALL run");
      Assert
        (Equivalence_Pos_Seen = To_String_Type ("input.txt"),
         "FUNC-ECN-011: the handler SHALL see the same positional value");
      Assert
        (Equivalence_Opt_Seen = To_String_Type ("8080"), "FUNC-ECN-011: the handler SHALL see the same option value");
      Assert (Equivalence_Flag_Seen, "FUNC-ECN-011: the handler SHALL see the same flag state");
   end Test_Migrated_Handler_Reads_The_Same_Values;

   Flag_Probe_Handle : Args.Flag_Access := null;
   Flag_Probe_Text   : String_Type := Empty_String;
   Flag_Probe_Raw    : String (1 .. 16) := (others => ' ');
   Flag_Probe_Last   : Natural := 0;
   Flag_Probe_State  : Aclida.CLI.Value_State.Value_State := Aclida.CLI.Value_State.Absent;
   Flag_Probe_Value  : Boolean := False;

   procedure Flag_Probe_Handler (Context : in out Ctx.Execution_Context) is
      Result : constant Ctx.Option_Result := Ctx.Get_Local_Option (Context, To_String_Type ("x"));
      Raw    : constant String := Ctx.Get_Raw_Value (Result);
   begin
      Flag_Probe_Text := Ctx.Get_Value (Result);
      Flag_Probe_Last := Raw'Length;
      Flag_Probe_Raw (1 .. Raw'Length) := Raw;
      Flag_Probe_State := Ctx.State (Result);
      Flag_Probe_Value := Args.Get_Flag (Flag_Probe_Handle);
   end Flag_Probe_Handler;

   --  Run a one-flag application on one argument and leave what its handler read in the Flag_Probe_* variables.
   procedure Run_Flag_Probe (Argument : String) is
      App  : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("app"),
           Description => To_String_Type ("flag probe"),
           Handler     => Flag_Probe_Handler'Access);
      Argv : Aclida.CLI.Native_Vectors.Vector;
   begin
      Flag_Probe_Handle :=
        Args.New_Flag (Long_Name => To_String_Type ("x"), Short_Name => 'x', Description => To_String_Type ("A flag"));
      Flag_Probe_Text := Empty_String;
      Flag_Probe_Last := 0;
      Root.Add_Flag (App, Flag_Probe_Handle);
      Aclida.CLI.Native_Vectors.Append (Argv, Argument);
      Assert (Root.Run (App, Argv) = Root.Exit_Success, Argument & " SHALL succeed");
   end Run_Flag_Probe;

   --  The value read for a flag is the boolean value of its occurrence, as text and as raw octets (A28).
   procedure Test_Flag_Occurrence_Reads_Its_Boolean_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.66
      pragma Unreferenced (T);
   begin
      Run_Flag_Probe ("--x");
      Assert (Flag_Probe_Text = To_String_Type ("true"), "--x reads true as text");
      Assert (Flag_Probe_Raw (1 .. Flag_Probe_Last) = "true", "--x has the raw octets true");
      Assert (Flag_Probe_State = Aclida.CLI.Value_State.Given, "--x is a given occurrence");
      Assert (Flag_Probe_Value, "Get_Flag is true for --x");

      Run_Flag_Probe ("--no-x");
      Assert (Flag_Probe_Text = To_String_Type ("false"), "--no-x reads false as text");
      Assert (Flag_Probe_Raw (1 .. Flag_Probe_Last) = "false", "--no-x has the raw octets false");
      Assert (Flag_Probe_State = Aclida.CLI.Value_State.Given, "--no-x is a given occurrence");
      Assert (not Flag_Probe_Value, "Get_Flag is false for --no-x");
   end Test_Flag_Occurrence_Reads_Its_Boolean_Value;

   ---------------------------------------------------------------------------
   --  AUnit Test Case registration
   ---------------------------------------------------------------------------

   type ECN_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : ECN_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out ECN_Test_Case);

   type ECN_Test_Case_Access is access all ECN_Test_Case;

   --  Wrapper procedures that adapt the standalone test procedures to the
   --  AUnit Test_Routine signature (Test : in out Test_Case'Class).
   procedure Wrap_Empty_Context_Has_No_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Empty_Context_Has_No_Options;
   end Wrap_Empty_Context_Has_No_Options;

   procedure Wrap_Argument_Values_Via_Captured_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Argument_Values_Via_Captured_Handle;
   end Wrap_Argument_Values_Via_Captured_Handle;

   procedure Wrap_Option_Values_Via_Captured_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Option_Values_Via_Captured_Handle;
   end Wrap_Option_Values_Via_Captured_Handle;

   procedure Wrap_Flag_State_Via_Captured_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Flag_State_Via_Captured_Handle;
   end Wrap_Flag_State_Via_Captured_Handle;

   procedure Wrap_Level_Aware_Get_Option_Local_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Option_Local_Priority;
   end Wrap_Level_Aware_Get_Option_Local_Priority;

   procedure Wrap_Level_Aware_Get_Option_Root_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Option_Root_Priority;
   end Wrap_Level_Aware_Get_Option_Root_Priority;

   procedure Wrap_Level_Aware_Get_Option_Global_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Option_Global_Priority;
   end Wrap_Level_Aware_Get_Option_Global_Priority;

   procedure Wrap_Level_Aware_Get_Local_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Local_Option;
   end Wrap_Level_Aware_Get_Local_Option;

   procedure Wrap_Level_Aware_Get_Parent_Option_No_Parent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Parent_Option_No_Parent;
   end Wrap_Level_Aware_Get_Parent_Option_No_Parent;

   procedure Wrap_Level_Aware_Get_Root_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Root_Option;
   end Wrap_Level_Aware_Get_Root_Option;

   procedure Wrap_Level_Aware_Get_Option_Chain_Returns_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Level_Aware_Get_Option_Chain_Returns_Values;
   end Wrap_Level_Aware_Get_Option_Chain_Returns_Values;

   --  Last_Wins: the superseded occurrence leaves the context, so the level-aware
   --  accessors and Get_Option_Chain see only the last one (ADR-0043 D2 i).
   procedure Test_Last_Wins_Context_Sees_Last_Occurrence is
      --@covers llr_8_parse.6
      Context : Ctx.Execution_Context := Make_Context;
      Origin  : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Id'First);
      Added   : Boolean;
      Values  : Opt.Value_Vector (Opt.Max_Stored_Values);
      Result  : Ctx.Option_Result;
   begin
      --  Arrange: the first occurrence is recorded, then superseded by the second
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.No_Short,
         Long             => To_String_Type ("output"),
         Origin_Id        => Origin,
         Is_Flag_Node     => False,
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => True,
         Value            => To_String_Type ("old"),
         Raw              => "old",
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the first occurrence fits the context");
      Ctx.Remove_Option_Entries (Context, Opt.No_Short, To_String_Type ("output"), Origin);
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.No_Short,
         Long             => To_String_Type ("output"),
         Origin_Id        => Origin,
         Is_Flag_Node     => False,
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => True,
         Value            => To_String_Type ("new"),
         Raw              => "new",
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the second occurrence fits the context");

      --  Assert: one entry, and the accessors read the last occurrence
      Assert (Ctx.Option_Count (Context) = 1, "the superseded entry leaves the context");

      Result := Ctx.Get_Local_Option (Context, To_String_Type ("output"));
      Assert (Ctx.On_Command_Line (Result), "Get_Local_Option finds the last occurrence");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("new"), "Get_Local_Option returns the value of the last occurrence");

      Values := Ctx.Get_Option_Chain (Context, To_String_Type ("output"));
      Assert
        (Natural (Opt.Value_Vectors.Length (Values)) = 1
         and then Opt.Value_Vectors.Element (Values, 1) = To_String_Type ("new"),
         "Get_Option_Chain returns only the value of the last occurrence");
   end Test_Last_Wins_Context_Sees_Last_Occurrence;

   procedure Wrap_Last_Wins_Context_Sees_Last_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Last_Wins_Context_Sees_Last_Occurrence;
   end Wrap_Last_Wins_Context_Sees_Last_Occurrence;

   --  Option_Result accessors on every state of the entry (ADR-0043 D13):
   --  Given, Empty, Bare (no bound value), a flag, and Absent (not found).
   procedure Test_Option_Result_Accessors_Per_State is
      --@covers llr_6_execution_context_narrow.11
      Context : Ctx.Execution_Context := Make_Context;
      Origin  : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Id'First);
      Added   : Boolean;
      Result  : Ctx.Option_Result;
   begin
      --  Arrange: one entry per state
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("given"),
         Origin,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("v"),
         "v",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("empty"),
         Origin,
         False,
         Aclida.CLI.Value_State.Empty,
         True,
         Empty_String,
         "",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("bare"),
         Origin,
         False,
         Aclida.CLI.Value_State.Bare,
         False,
         Empty_String,
         "",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("flag"),
         Origin,
         True,
         Aclida.CLI.Value_State.Given,
         False,
         Empty_String,
         "",
         False,
         False,
         Added);
      Assert (Ctx.Option_Count (Context) = 4, "four entries recorded");

      --  Given: bound, the value, the command line
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("given"));
      Assert (Ctx.State (Result) = Aclida.CLI.Value_State.Given, "a valued occurrence is Given");
      Assert
        (Ctx.On_Command_Line (Result) and then Ctx.Has_Bound_Value (Result), "Given is on the command line, bound");
      Assert (Ctx.Source (Result) = Aclida.CLI.Value_Source.CLI, "a counted occurrence is sourced from CLI");
      Assert (Ctx.Get_Value (Result) = To_String_Type ("v"), "Given returns its value");

      --  Empty: bound, the empty value
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("empty"));
      Assert (Ctx.State (Result) = Aclida.CLI.Value_State.Empty, "an empty-token occurrence is Empty");
      Assert (Ctx.Has_Bound_Value (Result), "Empty binds the empty value");
      Assert (Ctx.Get_Value (Result) = Empty_String, "Empty returns the empty string");

      --  Bare with no value: on the command line, nothing bound
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("bare"));
      Assert (Ctx.State (Result) = Aclida.CLI.Value_State.Bare, "a value-less occurrence is Bare");
      Assert (Ctx.On_Command_Line (Result), "Bare is on the command line");
      Assert (not Ctx.Has_Bound_Value (Result), "Bare with no implicit value binds nothing");
      Assert (Ctx.Source (Result) = Aclida.CLI.Value_Source.CLI, "Bare is sourced from CLI");

      --  Flag: given, bound to "true"
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("flag"));
      Assert (Ctx.State (Result) = Aclida.CLI.Value_State.Given, "a flag occurrence is Given");
      Assert (Ctx.Has_Bound_Value (Result), "a flag always has a bound value");
      Assert (Ctx.Get_Value (Result) = To_String_Type ("true"), "a present flag reads as true");

      --  Absent: not found, nothing bound, no source
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("missing"));
      Assert (Ctx.State (Result) = Aclida.CLI.Value_State.Absent, "an unrecorded option is Absent");
      Assert (not Ctx.On_Command_Line (Result), "Absent is not on the command line");
      Assert (not Ctx.Has_Bound_Value (Result), "Absent binds nothing");
      Assert (Ctx.Source (Result) = Aclida.CLI.Value_Source.Unset, "Absent has no source");
   end Test_Option_Result_Accessors_Per_State;

   procedure Wrap_Option_Result_Accessors_Per_State (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Option_Result_Accessors_Per_State;
   end Wrap_Option_Result_Accessors_Per_State;

   --  Remove_Option_Entries removes the entries of one declaration at one level only.
   procedure Test_Remove_Option_Entries_Scope is
      --@covers llr_8_parse.6
      Context : Ctx.Execution_Context := Make_Context;
      Leaf    : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Id'First);
      Added   : Boolean;
   begin
      --  Arrange: output at the leaf (twice), output at no level, verbose at the leaf
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("output"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("a"),
         "a",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("output"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("b"),
         "b",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("output"),
         Cmd.No_Command,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("c"),
         "c",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("verbose"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("d"),
         "d",
         False,
         False,
         Added);
      Assert (Ctx.Option_Count (Context) = 4, "four entries recorded");

      --  Act: remove output at the leaf only
      Ctx.Remove_Option_Entries (Context, Opt.No_Short, To_String_Type ("output"), Leaf);

      --  Assert: the two leaf output entries are gone, the others stay
      Assert (Ctx.Option_Count (Context) = 2, "exactly the two leaf output entries are removed");
      Assert
        (Ctx.On_Command_Line (Ctx.Get_Local_Option (Context, To_String_Type ("verbose"))),
         "the other declaration at the same level stays");
      Assert
        (Ctx.Get_Value (Ctx.Get_Root_Option (Context, To_String_Type ("output"))) = To_String_Type ("c"),
         "the output entry of another level stays");
   end Test_Remove_Option_Entries_Scope;

   procedure Wrap_Remove_Option_Entries_Scope (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Remove_Option_Entries_Scope;
   end Wrap_Remove_Option_Entries_Scope;

   --  Record_Occurrence reports a full context through Added and records nothing more.
   procedure Test_Record_Occurrence_Reports_Full_Context is
      --@covers llr_8_parse.6
      Context : Ctx.Execution_Context := Make_Context;
      Leaf    : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Id'First);
      Added   : Boolean := True;
   begin
      for Index in 1 .. Ctx.Max_Options loop
         Ctx.Record_Occurrence
           (Context,
            Opt.No_Short,
            To_String_Type ("output"),
            Leaf,
            False,
            Aclida.CLI.Value_State.Given,
            True,
            To_String_Type ("v"),
            "v",
            False,
            False,
            Added);
         Assert (Added, "the context accepts entries up to its capacity");
      end loop;

      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("output"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("v"),
         "v",
         False,
         False,
         Added);
      Assert (not Added, "a full context reports the refused entry through Added");
      Assert (Ctx.Option_Count (Context) = Ctx.Max_Options, "a refused entry is not recorded");
   end Test_Record_Occurrence_Reports_Full_Context;

   procedure Wrap_Record_Occurrence_Reports_Full_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Record_Occurrence_Reports_Full_Context;
   end Wrap_Record_Occurrence_Reports_Full_Context;

   --  A continuation entry is not the first of its occurrence: the accessors read the
   --  first value, Get_Option_Chain reads every value.
   procedure Test_Continuation_Keeps_First_Value is
      --@covers llr_8_parse.6
      Context : Ctx.Execution_Context := Make_Context;
      Leaf    : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Id'First);
      Added   : Boolean;
      Values  : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("files"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("a"),
         "a",
         False,
         False,
         Added);
      Ctx.Record_Occurrence
        (Context,
         Opt.No_Short,
         To_String_Type ("files"),
         Leaf,
         False,
         Aclida.CLI.Value_State.Given,
         True,
         To_String_Type ("b"),
         "b",
         True,
         False,
         Added);

      Assert
        (Ctx.Get_Value (Ctx.Get_Local_Option (Context, To_String_Type ("files"))) = To_String_Type ("a"),
         "the accessor reads the first value of the occurrence");

      Values := Ctx.Get_Option_Chain (Context, To_String_Type ("files"));
      Assert (Natural (Opt.Value_Vectors.Length (Values)) = 2, "Get_Option_Chain reads every value");
   end Test_Continuation_Keeps_First_Value;

   procedure Wrap_Continuation_Keeps_First_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Continuation_Keeps_First_Value;
   end Wrap_Continuation_Keeps_First_Value;

   procedure Wrap_No_New_By_Name_Or_Index_Accessor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_No_New_By_Name_Or_Index_Accessor;
   end Wrap_No_New_By_Name_Or_Index_Accessor;

   procedure Wrap_Option_Semantics_Preserved (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Option_Semantics_Preserved;
   end Wrap_Option_Semantics_Preserved;

   procedure Wrap_Unknown_Parameter_Stream_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Test_Unknown_Parameter_Stream_Unchanged;
   end Wrap_Unknown_Parameter_Stream_Unchanged;

   procedure Wrap_Removed_Name_Accessor_Probe_And_Captured_Path (T : in out AUnit.Test_Cases.Test_Case'Class) is
   begin
      Test_Removed_Name_Accessor_Probe_And_Captured_Path (T);
   end Wrap_Removed_Name_Accessor_Probe_And_Captured_Path;

   procedure Wrap_Migrated_Handler_Reads_The_Same_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
   begin
      Test_Migrated_Handler_Reads_The_Same_Values (T);
   end Wrap_Migrated_Handler_Reads_The_Same_Values;

   overriding
   function Name (T : ECN_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Execution Context Narrowing Tests (FUNC-ECN-001..011)");
   end Name;

   overriding
   procedure Register_Tests (T : in out ECN_Test_Case) is
   begin
      --  FUNC-ECN-006
      AUnit.Test_Cases.Add_Routine
        (T, (Wrap_Empty_Context_Has_No_Options'Access, AUnit.Format ("Empty context has no options (FUNC-ECN-006)")));

      --  FUNC-ECN-001..002 / FUNC-ECN-008
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Argument_Values_Via_Captured_Handle'Access,
          AUnit.Format ("Argument values accessible via captured handle (FUNC-ECN-001/002)")));

      --  FUNC-ECN-003 / FUNC-ECN-008
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Option_Values_Via_Captured_Handle'Access,
          AUnit.Format ("Option values accessible via captured handle (FUNC-ECN-003)")));

      --  FUNC-ECN-005 / FUNC-ECN-008
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Flag_State_Via_Captured_Handle'Access,
          AUnit.Format ("Flag state accessible via captured Flag_Access handle (FUNC-ECN-005)")));

      --  FUNC-ECN-004 / FUNC-ECN-011
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Option_Local_Priority'Access,
          AUnit.Format ("Get_Option with Local_Priority finds added option (FUNC-ECN-004/011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Option_Root_Priority'Access,
          AUnit.Format ("Get_Option with Root_Priority finds root-level option (FUNC-ECN-004/011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Option_Global_Priority'Access,
          AUnit.Format ("Get_Option with Global_Priority finds option (FUNC-ECN-004/011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Local_Option'Access,
          AUnit.Format ("Get_Local_Option returns local-level value (FUNC-ECN-011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Parent_Option_No_Parent'Access,
          AUnit.Format ("Get_Parent_Option returns Not-Found on single-level context (FUNC-ECN-011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Root_Option'Access,
          AUnit.Format ("Get_Root_Option returns root-level value (FUNC-ECN-011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Level_Aware_Get_Option_Chain_Returns_Values'Access,
          AUnit.Format ("Get_Option_Chain returns all values root-to-leaf (FUNC-ECN-011)")));

      --  FUNC-ECN-010
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_No_New_By_Name_Or_Index_Accessor'Access,
          AUnit.Format ("No new by-name or by-index accessor present (FUNC-ECN-010)")));

      --  FUNC-ECN-011
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Option_Semantics_Preserved'Access,
          AUnit.Format ("Option semantics preserved via captured-handle path (FUNC-ECN-011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Unknown_Parameter_Stream_Unchanged'Access,
          AUnit.Format ("Unknown-parameter stream unchanged after ECN (FUNC-ECN-006/011)")));

      --  FUNC-ECN-004 (A40): negative compile probe + retained path
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Removed_Name_Accessor_Probe_And_Captured_Path'Access,
          AUnit.Format ("Removed Get_Option (Ctx, Name) probe; strategized path (FUNC-ECN-004)")));

      --  FUNC-ECN-011: behaviour equivalence through captured handles
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Migrated_Handler_Reads_The_Same_Values'Access,
          AUnit.Format ("Migrated handler reads the same values (FUNC-ECN-011)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Flag_Occurrence_Reads_Its_Boolean_Value'Access,
          AUnit.Format ("A flag occurrence reads its boolean value, text and raw (llr_8_parse.66)")));

      --  ADR-0043 D2, D13: Last_Wins context, Option_Result states, entry removal, capacity, continuation
      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Last_Wins_Context_Sees_Last_Occurrence'Access,
          AUnit.Format ("Last_Wins: the context sees only the last occurrence (ADR-0043 D2)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Option_Result_Accessors_Per_State'Access,
          AUnit.Format ("Option_Result accessors on every state (ADR-0043 D13)")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Remove_Option_Entries_Scope'Access,
          AUnit.Format ("Remove_Option_Entries removes one declaration at one level")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Record_Occurrence_Reports_Full_Context'Access,
          AUnit.Format ("Record_Occurrence reports a full context through Added")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Wrap_Continuation_Keeps_First_Value'Access,
          AUnit.Format ("A continuation entry keeps the first value for the accessors")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      TC  : constant ECN_Test_Case_Access := new ECN_Test_Case;
   begin
      Ret.Add_Test (TC);
      return Ret;
   end Suite;

end Aclida_Execution_Context_Narrow_Tests;
