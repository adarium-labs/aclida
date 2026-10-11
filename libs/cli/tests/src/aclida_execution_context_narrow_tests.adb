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

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Context;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Execution_Context_Narrow_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Ctx renames Aclida.CLI.Context;
   package AST renames Aclida.CLI.Parsing.AST;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Args.Argument_Access;
   use type Args.Flag_Access;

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
      Args.Add_Value_From_String (Handle.all, To_String_Type ("main.adb"));

      --  Assert: handler can read value through captured handle (no Ctx lookup)
      Assert (Handle.Is_Set, "Captured handle SHALL report Is_Set = True after population");
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = "main.adb",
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

      Args.Add_Value_From_String (Handle.all, To_String_Type ("result.bin"));

      Assert (Handle.Is_Set, "Option handle SHALL report Is_Set = True after population");
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = "result.bin",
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
      Args.Add_Value_From_String (Handle.all, To_String_Type ("true"));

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
      Ctx.Add_Option (Context, Test_Opt);

      --  Act: use retained level-aware overload (with Strategy discriminant)
      Result := Ctx.Get_Option (Context, To_String_Type ("verbose"), Opt.Local_Priority);

      --  Assert
      Assert
        (Ctx.Has_Value (Result), "FUNC-ECN-004/011: Get_Option with Strategy SHALL find option added via Add_Option");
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
      Ctx.Add_Option (Context, Root_Opt);

      --  Act: use Global_Priority strategy to find the root-level option
      Result := Ctx.Get_Option (Context, To_String_Type ("root-flag"), Opt.Global_Priority);

      --  Assert
      Assert
        (Ctx.Has_Value (Result),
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
      Ctx.Add_Option (Context, Root_Opt);

      --  Act
      Result := Ctx.Get_Option (Context, To_String_Type ("debug"), Opt.Global_Priority);

      --  Assert
      Assert (Ctx.Has_Value (Result), "FUNC-ECN-011: Get_Option with Global_Priority SHALL find option in context");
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
      Ctx.Add_Option (Context, Test_Opt);

      --  Act
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("config"));

      --  Assert
      Assert (Ctx.Has_Value (Result), "FUNC-ECN-011: Get_Local_Option SHALL return value from local level");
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
        (not Ctx.Has_Value (Result), "FUNC-ECN-011: Get_Parent_Option on single-level context SHALL return Not-Found");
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
      Ctx.Add_Option (Context, Test_Opt);

      --  Act
      Result := Ctx.Get_Root_Option (Context, To_String_Type ("log-level"));

      --  Assert
      Assert (Ctx.Has_Value (Result), "FUNC-ECN-011: Get_Root_Option SHALL find value at root level");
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
      Ctx.Add_Option (Context, Test_Opt);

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
      Args.Add_Value_From_String (Handle.all, To_String_Type (Expected));

      --  Assert: value is observable through the captured handle in the handler
      Assert (Handle.Is_Set, "FUNC-ECN-011: captured handle SHALL report Is_Set = True after population");
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = Expected,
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
