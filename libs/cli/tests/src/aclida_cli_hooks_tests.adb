--------------------------------------------------------------------------------
--  Aclida_CLI_Hooks_Tests - Unit Tests for Expanded Hook Points (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HOOK-001) -- Parse-time hooks (On_Pre_Parse)
--    @relation(FUNC-HOOK-002) -- Validation-time hooks (On_Validation_Success)
--    @relation(FUNC-HOOK-003) -- Named hook points
--    @relation(FUNC-HOOK-004) -- Hook result propagation
--    @relation(FUNC-HOOK-005) -- SPARK-compatible hook state
--    @relation(FUNC-HOOK-006) -- Global lifecycle hooks
--    @relation(FUNC-HOOK-007) -- Hook composition and deterministic ordering

with Aclida.UTF_8;
with Aclida.CLI.Hook_Types;
with Aclida_Execution_Mirror;
with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;

with Aclida.CLI.Hook_Handle.Callbacks;
with Aclida.CLI.Legacy_Pre_Hook_Handle.Callbacks;
with Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;
with Aclida.CLI.Hooks;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Execution;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_CLI_Hooks_Tests is

   use AUnit.Assertions;

   package Hks renames Aclida.CLI.Hooks;
   package Exec renames Aclida.CLI.Execution;
   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Integ renames Aclida_Integration_Support;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Hook_Cbk renames Aclida.CLI.Hook_Handle.Callbacks;
   package Pre_Cbk renames Aclida.CLI.Legacy_Pre_Hook_Handle.Callbacks;
   package Post_Cbk renames Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;

   use type Aclida.CLI.Hook_Handle.Invocation_Status;

   use type Hks.Hook_Result;
   use type Hks.Hook_Outcome;
   use type Hks.Hook_Point_Name;
   use type Hks.Hook_Point_Category;
   use type Cmd.Exit_Code_Declaration_Status;
   use type Root.Exit_Code;
   use type Exec.Pre_Run_Hook;
   use type Exec.Post_Run_Hook;
   use type Exec.Execution_Status;

   ---------------------------------------------------------------------------
   --  Test Hook Procedures
   --
   --  Simple hook procedures that set flags or record calls for testing
   --  hook registration, ordering, and execution semantics.
   ---------------------------------------------------------------------------

   --  Global counter for tracking hook invocations
   Hook_Call_Count : Natural := 0;

   procedure Reset_Hook_Call_Count is
   begin
      Hook_Call_Count := 0;
   end Reset_Hook_Call_Count;

   --  Hook that increments call count and returns Continue
   procedure Continue_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Hook_Call_Count := Hook_Call_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Continue_Hook;

   --  Hook that increments call count and returns Short_Circuit
   procedure Short_Circuit_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Hook_Call_Count := Hook_Call_Count + 1;
      Result := Hks.Hook_Types.Hook_Short_Circuit;
   end Short_Circuit_Hook;

   --  Hook that increments call count and returns Error
   procedure Error_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Hook_Call_Count := Hook_Call_Count + 1;
      Ctx.Set_Error (Context, To_String_Type ("hook error"));
      Result := Hks.Hook_Types.Hook_Error;
   end Error_Hook;

   --  Second continue hook (distinct access value for testing global
   --  vs per-command detection)
   procedure Continue_Hook_2
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Hook_Call_Count := Hook_Call_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Continue_Hook_2;

   --  Track execution order via a String_Type log
   Execution_Order_Log : String_Type := Empty_String;

   procedure Clear_Order_Log is
   begin
      Execution_Order_Log := Empty_String;
   end Clear_Order_Log;

   procedure Append_Order_Log (Name : String) is
   begin
      if Length (Execution_Order_Log) > 0 then
         Execution_Order_Log := Execution_Order_Log & Character_Type'(',');
      end if;
      Execution_Order_Log := Execution_Order_Log & Name;
   end Append_Order_Log;

   function Get_Order_Log return String is
   begin
      return As_UTF_8 (Execution_Order_Log);
   end Get_Order_Log;

   --  Priority-1 hook (lower number = runs first)
   procedure Priority_One_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("p1");
      Result := Hks.Hook_Types.Hook_Continue;
   end Priority_One_Hook;

   --  Priority-10 hook
   procedure Priority_Ten_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("p10");
      Result := Hks.Hook_Types.Hook_Continue;
   end Priority_Ten_Hook;

   --  Priority-100 hook (default)
   procedure Priority_Hundred_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("p100");
      Result := Hks.Hook_Types.Hook_Continue;
   end Priority_Hundred_Hook;

   --  Legacy-style hook procedures for backward compatibility tests
   procedure Legacy_Pre_Run_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end Legacy_Pre_Run_Hook;

   procedure Legacy_Post_Run_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end Legacy_Post_Run_Hook;

   --  One distinguishable callback per registry entry kind (llr_3_hooks.17):
   --  each counts only its own calls, so a test can tell which handle ran.
   Named_Entry_Calls       : Natural := 0;
   Legacy_Pre_Entry_Calls  : Natural := 0;
   Legacy_Post_Entry_Calls : Natural := 0;

   procedure Reset_Entry_Kind_Calls is
   begin
      Named_Entry_Calls := 0;
      Legacy_Pre_Entry_Calls := 0;
      Legacy_Post_Entry_Calls := 0;
   end Reset_Entry_Kind_Calls;

   procedure Named_Entry_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Named_Entry_Calls := Named_Entry_Calls + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Named_Entry_Hook;

   procedure Legacy_Pre_Entry_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Legacy_Pre_Entry_Calls := Legacy_Pre_Entry_Calls + 1;
   end Legacy_Pre_Entry_Hook;

   procedure Legacy_Post_Entry_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Legacy_Post_Entry_Calls := Legacy_Post_Entry_Calls + 1;
   end Legacy_Post_Entry_Hook;

   --  Create an empty Hook_Vector with proper capacity for testing
   function Create_Test_Hook_Vector return Hks.Hook_Vector
   is (Hks.Empty_Hook_Vector);

   --  Create an Execution_Context with command ID for testing hooks
   --  that require Has_Command to be True
   function Create_Test_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      return Ctx.Create_Context (1, Path);
   end Create_Test_Context;

   ---------------------------------------------------------------------------
   --  Hook procedures for the W2-RA remediation tests
   ---------------------------------------------------------------------------

   --  C1 (llr_3_hooks.5): two hooks at one point communicate through the
   --  single Hook_Context shared by the point.  The writer stores
   --  "shared"/"payload"; the reader records what it found.
   Hook_Context_Seen : String_Type := Empty_String;

   procedure Shared_Context_Writer_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
   begin
      Hks.Hook_Context_Vectors.Append (Hook_Ctx, Aclida.CLI.Hook_Types.Make_Entry ("shared", "payload"));
      Result := Hks.Hook_Types.Hook_Continue;
   end Shared_Context_Writer_Hook;

   procedure Shared_Context_Reader_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
   begin
      Hook_Context_Seen := Empty_String;
      for I in 1 .. Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) loop
         declare
            Found_Entry : constant Hks.Hook_Context_Entry := Hks.Hook_Context_Vectors.Element (Hook_Ctx, I);
         begin
            if Aclida.CLI.Hook_Types.Key_Of (Found_Entry) = "shared" then
               Hook_Context_Seen := To_String_Type (Aclida.CLI.Hook_Types.Value_Of (Found_Entry));
            end if;
         end;
      end loop;
      Result := Hks.Hook_Types.Hook_Continue;
   end Shared_Context_Reader_Hook;

   --  N5 (llr_3_hooks.5): the Hook_Context is scoped to one point.  The
   --  writer stores a payload and some execution metadata; the reader records
   --  what it sees of both.
   Hook_Metadata_Seen : String_Type := Empty_String;

   procedure Context_Scope_Writer_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result) is
   begin
      Hks.Hook_Context_Vectors.Append (Hook_Ctx, Aclida.CLI.Hook_Types.Make_Entry ("shared", "payload"));
      Ctx.Set_Metadata (Context, "persisted", "meta");
      Result := Hks.Hook_Types.Hook_Continue;
   end Context_Scope_Writer_Hook;

   procedure Context_Scope_Reader_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result) is
   begin
      Hook_Context_Seen := Empty_String;
      for I in 1 .. Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) loop
         declare
            Found_Entry : constant Hks.Hook_Context_Entry := Hks.Hook_Context_Vectors.Element (Hook_Ctx, I);
         begin
            if Aclida.CLI.Hook_Types.Key_Of (Found_Entry) = "shared" then
               Hook_Context_Seen := To_String_Type (Aclida.CLI.Hook_Types.Value_Of (Found_Entry));
            end if;
         end;
      end loop;
      Hook_Metadata_Seen := To_String_Type (Ctx.Get_Metadata (Context, "persisted"));
      Result := Hks.Hook_Types.Hook_Continue;
   end Context_Scope_Reader_Hook;

   --  C4/C8: legacy-profile hooks and a handler, recording their order in
   --  the shared Execution_Order_Log.
   procedure Legacy_Order_Priority_Zero_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Order_Log ("legacy0");
   end Legacy_Order_Priority_Zero_Hook;

   procedure Legacy_Order_Priority_Last_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Order_Log ("legacy_last");
   end Legacy_Order_Priority_Last_Hook;

   procedure Legacy_Order_Priority_Tail_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Order_Log ("legacy_tail");
   end Legacy_Order_Priority_Tail_Hook;

   procedure Order_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Order_Log ("handler");
   end Order_Handler;

   procedure Order_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Order_Log ("middleware");
      Exec.Proceed (Next, Context);
   end Order_Middleware;

   --  C11 (llr_3_hooks.14): a named hook that returns Hook_Error without
   --  calling Set_Error.  The outcome channel must still classify it as an
   --  Error (and not infer Short_Circuit from the empty message).
   procedure Error_Without_Message_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Result := Hks.Hook_Types.Hook_Error;
   end Error_Without_Message_Hook;

   --  C9 (llr_3_hooks.9): On_Initialize hooks scoped to global, root and a
   --  subcommand, counting their invocations.
   Global_Init_Count : Natural := 0;
   Root_Init_Count   : Natural := 0;
   Sub_Init_Count    : Natural := 0;

   procedure Global_Init_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Global_Init_Count := Global_Init_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Global_Init_Hook;

   procedure Root_Init_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Root_Init_Count := Root_Init_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Root_Init_Hook;

   procedure Sub_Init_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Sub_Init_Count := Sub_Init_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Sub_Init_Hook;

   ---------------------------------------------------------------------------
   --  Hook procedures for the W2-RA2 remediation tests
   ---------------------------------------------------------------------------

   --  Q11-a: a terminating Short_Circuit may carry its own message through
   --  the existing context error channel; the framework shows it verbatim.
   procedure Short_Circuit_With_Message_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, To_String_Type ("custom hook stop"));
      Result := Hks.Hook_Types.Hook_Short_Circuit;
   end Short_Circuit_With_Message_Hook;

   --  A terminating Short_Circuit whose hook wrote an empty error: the write count moves, the message is empty.
   procedure Short_Circuit_With_Empty_Message_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, To_String_Type (""));
      Result := Hks.Hook_Types.Hook_Short_Circuit;
   end Short_Circuit_With_Empty_Message_Hook;

   --  T3: reads what an On_Parse_Error / On_Command_Not_Found hook can see.
   Error_Hook_Diagnostic      : String_Type := Empty_String;
   Error_Hook_Argument_Vector : String_Type := Empty_String;
   Error_Hook_Command_Name    : String_Type := Empty_String;

   procedure Error_Context_Reader_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Error_Hook_Diagnostic := To_String_Type (Ctx.Get_Error_Message (Context));
      Error_Hook_Argument_Vector := To_String_Type (Ctx.Get_Metadata (Context, "argument-vector"));
      Error_Hook_Command_Name := To_String_Type (Ctx.Get_Command_Name (Context));
      Result := Hks.Hook_Types.Hook_Continue;
   end Error_Context_Reader_Hook;

   --  F3: an Event hook that fails; a later hook at the same point must still
   --  run and the run's exit code must not change.
   Event_Error_Count        : Natural := 0;
   Event_Follow_Up_Count    : Natural := 0;
   Second_Event_Error_Count : Natural := 0;

   procedure Event_Error_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Event_Error_Count := Event_Error_Count + 1;
      Ctx.Set_Error (Context, To_String_Type ("event hook failure"));
      Result := Hks.Hook_Types.Hook_Error;
   end Event_Error_Hook;

   procedure Event_Follow_Up_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Event_Follow_Up_Count := Event_Follow_Up_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Event_Follow_Up_Hook;

   --  A second event hook that fails without recording a message.
   procedure Second_Event_Error_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Second_Event_Error_Count := Second_Event_Error_Count + 1;
      Result := Hks.Hook_Types.Hook_Error;
   end Second_Event_Error_Hook;

   --  A legacy pre hook that requests an exit with code 7 and no failure.
   procedure Legacy_Exit_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Request_Exit (Context, 7);
      Append_Order_Log ("legacy_exit");
   end Legacy_Exit_Hook;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Point Enumeration (FUNC-HOOK-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_Count (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3 llr_3_hooks.13
      pragma Unreferenced (T);
      Count : constant Natural := Hks.Get_Hook_Point_Count;
   begin
      Assert (Count = 10, String'("Expected Get_Hook_Point_Count = 10, got") & Natural'Image (Count));
   end Test_Hook_Point_Name_Count;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006)
   --  Verify On_Initialize exists in the enumeration at position 0
   procedure Test_Hook_Point_Name_On_Initialize (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Initialize;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 0, "On_Initialize should be at position 0");
   end Test_Hook_Point_Name_On_Initialize;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-001)
   procedure Test_Hook_Point_Name_On_Pre_Parse (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Pre_Parse;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 1, "On_Pre_Parse should be at position 1");
   end Test_Hook_Point_Name_On_Pre_Parse;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Post_Parse (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Post_Parse;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 2, "On_Post_Parse should be at position 2");
   end Test_Hook_Point_Name_On_Post_Parse;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-002)
   procedure Test_Hook_Point_Name_On_Validation_Success (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Validation_Success;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 3, "On_Validation_Success should be at position 3");
   end Test_Hook_Point_Name_On_Validation_Success;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Validation_Failure (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Validation_Failure;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 4, "On_Validation_Failure should be at position 4");
   end Test_Hook_Point_Name_On_Validation_Failure;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Command_Not_Found (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Command_Not_Found;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 5, "On_Command_Not_Found should be at position 5");
   end Test_Hook_Point_Name_On_Command_Not_Found;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Parse_Error (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Parse_Error;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 6, "On_Parse_Error should be at position 6");
   end Test_Hook_Point_Name_On_Parse_Error;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Pre_Handler (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Pre_Handler;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 7, "On_Pre_Handler should be at position 7");
   end Test_Hook_Point_Name_On_Pre_Handler;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Hook_Point_Name_On_Post_Handler (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Post_Handler;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 8, "On_Post_Handler should be at position 8");
   end Test_Hook_Point_Name_On_Post_Handler;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006)
   procedure Test_Hook_Point_Name_On_Finalize (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
      Point : constant Hks.Hook_Point_Name := Hks.On_Finalize;
   begin
      Assert (Hks.Hook_Point_Name'Pos (Point) = 9, "On_Finalize should be at position 9");
   end Test_Hook_Point_Name_On_Finalize;

   --  @relation(FUNC-HOOK-003)
   --  The enumeration order must reflect the execution pipeline:
   --  On_Initialize < On_Pre_Parse < On_Post_Parse < On_Validation_Success
   --  < On_Validation_Failure < On_Command_Not_Found < On_Parse_Error
   --  < On_Pre_Handler < On_Post_Handler < On_Finalize
   procedure Test_Hook_Point_Name_Pipeline_Order (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3
      pragma Unreferenced (T);
   begin
      Assert (Hks.Hook_Point_Name'Pos (Hks.On_Initialize) = 0, "On_Initialize should be at position 0");
      Assert
        (Hks.Hook_Point_Name'Pos (Hks.On_Pre_Parse) > Hks.Hook_Point_Name'Pos (Hks.On_Initialize),
         "On_Pre_Parse should come after On_Initialize");
      Assert
        (Hks.Hook_Point_Name'Pos (Hks.On_Validation_Success) > Hks.Hook_Point_Name'Pos (Hks.On_Post_Parse),
         "On_Validation_Success should come after On_Post_Parse");
      Assert
        (Hks.Hook_Point_Name'Pos (Hks.On_Pre_Handler) > Hks.Hook_Point_Name'Pos (Hks.On_Parse_Error),
         "On_Pre_Handler should come after On_Parse_Error");
      Assert
        (Hks.Hook_Point_Name'Pos (Hks.On_Post_Handler) > Hks.Hook_Point_Name'Pos (Hks.On_Pre_Handler),
         "On_Post_Handler should come after On_Pre_Handler");
      Assert (Hks.Hook_Point_Name'Pos (Hks.On_Finalize) = 9, "On_Finalize should be at position 9");
   end Test_Hook_Point_Name_Pipeline_Order;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Get_Hook_Point_Count (T : in out Hooks_Test) is
      --@covers llr_3_hooks.3 llr_3_hooks.13
      pragma Unreferenced (T);
   begin
      Assert (Hks.Get_Hook_Point_Count = 10, "Get_Hook_Point_Count must return 10");
   end Test_Get_Hook_Point_Count;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Result (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Continue (T : in out Hooks_Test) is
      --@covers none: tautological self-equality of the Hook_Continue literal; no propagation between hooks
      --  (llr_3_hooks.4) is exercised
      pragma Unreferenced (T);
      R : constant Hks.Hook_Result := Hks.Hook_Types.Hook_Continue;
   begin
      pragma Compile_Time_Error (not (R = Hks.Hook_Types.Hook_Continue), "Hook_Continue should equal itself");
   end Test_Hook_Result_Continue;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Short_Circuit (T : in out Hooks_Test) is
      --@covers none: tautological self-equality of the Hook_Short_Circuit literal; no propagation between hooks
      --  (llr_3_hooks.4) is exercised
      pragma Unreferenced (T);
      R : constant Hks.Hook_Result := Hks.Hook_Types.Hook_Short_Circuit;
   begin
      pragma Compile_Time_Error (not (R = Hks.Hook_Types.Hook_Short_Circuit), "Hook_Short_Circuit should equal itself");
   end Test_Hook_Result_Short_Circuit;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Result_Error (T : in out Hooks_Test) is
      --@covers none: tautological self-equality of the Hook_Error literal; no propagation between hooks (llr_3_hooks.4)
      --  is exercised
      pragma Unreferenced (T);
      R : constant Hks.Hook_Result := Hks.Hook_Types.Hook_Error;
   begin
      pragma Compile_Time_Error (not (R = Hks.Hook_Types.Hook_Error), "Hook_Error should equal itself");
   end Test_Hook_Result_Error;

   --  @relation(FUNC-HOOK-004)
   --  Hook_Result shall have exactly 3 enumeration values
   procedure Test_Hook_Result_Enumerations (T : in out Hooks_Test) is
      --@covers none: counts the three Hook_Result literals only; no hook runs, so the result propagation of
      --  llr_3_hooks.4 is not exercised
      pragma Unreferenced (T);
      Count : constant Natural :=
        Hks.Hook_Result'Pos (Hks.Hook_Result'Last) - Hks.Hook_Result'Pos (Hks.Hook_Result'First) + 1;
   begin
      pragma Compile_Time_Error (not (Count = 3), "Hook_Result shall have exactly 3 enumeration values");
   end Test_Hook_Result_Enumerations;

   -------------------------------------------------------------------------
   --  Test Cases - Hook Context (FUNC-HOOK-004)
   -------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Empty (T : in out Hooks_Test) is
      --@covers none: empty Hook_Context container length; the per-point scope of llr_3_hooks.5 is not exercised
      pragma Unreferenced (T);
      HC : constant Hks.Hook_Context := Hks.Hook_Context_Vectors.Empty_Vector (Hks.Max_Hook_Context_Entries);
   begin
      Assert (Natural (Hks.Hook_Context_Vectors.Length (HC)) = 0, "Empty Hook_Context should have length 0");
   end Test_Hook_Context_Empty;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Context_Insert_And_Retrieve (T : in out Hooks_Test) is
      --@covers none: Hook_Context container append/element round-trip; the per-point scope of llr_3_hooks.5 is not
      --  exercised
      pragma Unreferenced (T);
      HC      : Hks.Hook_Context := Hks.Hook_Context_Vectors.Empty_Vector (Hks.Max_Hook_Context_Entries);
      Entry_1 : Hks.Hook_Context_Entry;
   begin
      Hks.Hook_Context_Vectors.Append (HC, Aclida.CLI.Hook_Types.Make_Entry ("my_key", "my_value"));
      Assert
        (Natural (Hks.Hook_Context_Vectors.Length (HC)) = 1, "Hook_Context should have length 1 after one insertion");
      Entry_1 := Hks.Hook_Context_Vectors.Element (HC, 1);
      Assert (Aclida.CLI.Hook_Types.Key_Of (Entry_1) = "my_key", "Hook_Context entry key should be 'my_key'");
      Assert (Aclida.CLI.Hook_Types.Value_Of (Entry_1) = "my_value", "Hook_Context entry value should be 'my_value'");
      --  A non-ASCII key and value come back as the same octets (ADR-0045).
      declare
         Key   : constant Aclida.UTF_8.UTF_8_String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
         Value : constant Aclida.UTF_8.UTF_8_String := "d" & Character'Val (16#C3#) & Character'Val (16#A8#) & "s";
         Item  : constant Hks.Hook_Context_Entry := Aclida.CLI.Hook_Types.Make_Entry (Key, Value);
      begin
         Assert (Aclida.CLI.Hook_Types.Key_Of (Item) = Key, "a non-ASCII key must round-trip");
         Assert (Aclida.CLI.Hook_Types.Value_Of (Item) = Value, "a non-ASCII value must round-trip");
      end;
   end Test_Hook_Context_Insert_And_Retrieve;

   --  @relation(FUNC-HOOK-004)
   --  Hook_Context_Equal compares by key only (value-agnostic equality)
   procedure Test_Hook_Context_Equal_By_Key (T : in out Hooks_Test) is
      --@covers none: key-only equality of Hook_Context entries; no test-verified statement specifies it
      pragma Unreferenced (T);
      Entry_A          : constant Hks.Hook_Context_Entry := Aclida.CLI.Hook_Types.Make_Entry ("same_key", "value_a");
      Entry_B_Same_Key : constant Hks.Hook_Context_Entry := Aclida.CLI.Hook_Types.Make_Entry ("same_key", "value_b");
      Entry_C_Diff_Key : constant Hks.Hook_Context_Entry :=
        Aclida.CLI.Hook_Types.Make_Entry ("different_key", "value_a");
   begin
      Assert
        (Hks.Hook_Types.Hook_Context_Equal (Entry_A, Entry_B_Same_Key),
         "Entries with same key should be equal (key-based)");
      Assert
        (not Hks.Hook_Types.Hook_Context_Equal (Entry_A, Entry_C_Diff_Key),
         "Entries with different keys should not be equal");
   end Test_Hook_Context_Equal_By_Key;

   ---------------------------------------------------------------------------
   --  Non-ASCII round trips of the callback boundary (ADR-0045)
   --
   --  The text is "caf" + U+00E9 (C3 A9) + " " + U+2713 (E2 9C 93), compared
   --  octet by octet.
   ---------------------------------------------------------------------------

   Non_ASCII_Text : constant Aclida.UTF_8.UTF_8_String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   Hook_Context_Carried : Boolean := False;

   --  Writes a non-ASCII entry into the Hook_Context of its point.
   procedure Writer_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
   begin
      Hks.Hook_Context_Vectors.Append (Hook_Ctx, Aclida.CLI.Hook_Types.Make_Entry (Non_ASCII_Text, Non_ASCII_Text));
      Result := Hks.Hook_Types.Hook_Continue;
   end Writer_Hook;

   --  Reads the entry that the previous hook of the point wrote.
   procedure Reader_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
   begin
      if Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) = 1 then
         declare
            Item : constant Hks.Hook_Context_Entry := Hks.Hook_Context_Vectors.Element (Hook_Ctx, 1);
         begin
            Hook_Context_Carried :=
              Aclida.CLI.Hook_Types.Key_Of (Item) = Non_ASCII_Text
              and then Aclida.CLI.Hook_Types.Value_Of (Item) = Non_ASCII_Text;
         end;
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Reader_Hook;

   --  A hook that raises with a non-ASCII message.
   procedure Raising_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Result := Hks.Hook_Types.Hook_Continue;
      if Result = Hks.Hook_Types.Hook_Continue then
         raise Program_Error with Non_ASCII_Text;
      end if;
   end Raising_Hook;

   procedure Raising_Pre_Run_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      raise Program_Error with Non_ASCII_Text;
   end Raising_Pre_Run_Hook;

   procedure Raising_Post_Run_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      raise Program_Error with Non_ASCII_Text;
   end Raising_Post_Run_Hook;

   --  @relation(FUNC-HOOK-004)
   --  A non-ASCII entry written by one hook is read, octet for octet, by the
   --  next hook of the same point.
   procedure Test_Hook_Context_Carries_Non_ASCII_Between_Hooks (T : in out Hooks_Test) is
      --@covers llr_3_hooks.5
      pragma Unreferenced (T);
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Hook_Context_Carried := False;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Writer_Hook'Access, Priority => 1);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Reader_Hook'Access, Priority => 2);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert (Outcome = Hks.Outcome_Continue, "both hooks should continue");
      Assert (Hook_Context_Carried, "the next hook must read the non-ASCII key and value octet for octet");
   end Test_Hook_Context_Carries_Non_ASCII_Between_Hooks;

   --  @relation(FUNC-HOOK-004)
   --  The callback-error text of a hook that raises with a non-ASCII message
   --  keeps the message octets (Hooks.Value).
   procedure Test_Hook_Error_Text_Keeps_Non_ASCII_Message (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Raising_Hook'Access, Priority => 1);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert (Outcome = Hks.Outcome_Callback_Raised, "a raising hook is reported as Callback_Raised");
      Assert
        (Ada.Strings.Fixed.Index (Hks.Value (Err_Msg), Non_ASCII_Text) > 0,
         "the callback-error text must carry the non-ASCII message octets");
   end Test_Hook_Error_Text_Keeps_Non_ASCII_Message;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Hook_Handle_Callback_Text_Non_ASCII (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Hook_Ctx : Hks.Hook_Context := Hks.Hook_Context_Vectors.Empty_Vector (Hks.Max_Hook_Context_Entries);
      Item     : constant Aclida.CLI.Hook_Handle.Handle := Hook_Cbk.To_Handle (Raising_Hook'Access);
      Result   : Hks.Hook_Result;
      Status   : Aclida.CLI.Hook_Handle.Invocation_Status;
      Name     : Hook_Cbk.Callback_Text;
      Message  : Hook_Cbk.Callback_Text;
   begin
      Hook_Cbk.Invoke (Item, Exec_Ctx, Hook_Ctx, Result, Status, Name, Message);

      Assert (Status = Aclida.CLI.Hook_Handle.Raised, "a raising hook is reported as Raised");
      Assert
        (Hook_Cbk.Value (Name) = Ada.Exceptions.Exception_Name (Program_Error'Identity),
         "the exception name round-trips");
      Assert (Hook_Cbk.Value (Message) = Non_ASCII_Text, "the non-ASCII message must round-trip octet for octet");
   end Test_Hook_Handle_Callback_Text_Non_ASCII;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Legacy_Pre_Hook_Callback_Text_Non_ASCII (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Item     : constant Aclida.CLI.Legacy_Pre_Hook_Handle.Handle := Pre_Cbk.To_Handle (Raising_Pre_Run_Hook'Access);
      Raised   : Boolean;
      Name     : Pre_Cbk.Callback_Text;
      Message  : Pre_Cbk.Callback_Text;
   begin
      Pre_Cbk.Run (Item, Exec_Ctx, Raised, Name, Message);

      Assert (Raised, "a raising legacy pre-run hook is reported as raised");
      Assert
        (Pre_Cbk.Value (Name) = Ada.Exceptions.Exception_Name (Program_Error'Identity),
         "the exception name round-trips");
      Assert (Pre_Cbk.Value (Message) = Non_ASCII_Text, "the non-ASCII message must round-trip octet for octet");
   end Test_Legacy_Pre_Hook_Callback_Text_Non_ASCII;

   --  @relation(FUNC-HOOK-004)
   procedure Test_Legacy_Post_Hook_Callback_Text_Non_ASCII (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Item     : constant Aclida.CLI.Legacy_Post_Hook_Handle.Handle :=
        Post_Cbk.To_Handle (Raising_Post_Run_Hook'Access);
      Raised   : Boolean;
      Name     : Post_Cbk.Callback_Text;
      Message  : Post_Cbk.Callback_Text;
   begin
      Post_Cbk.Run (Item, Exec_Ctx, Raised, Name, Message);

      Assert (Raised, "a raising legacy post-run hook is reported as raised");
      Assert
        (Post_Cbk.Value (Name) = Ada.Exceptions.Exception_Name (Program_Error'Identity),
         "the exception name round-trips");
      Assert (Post_Cbk.Value (Message) = Non_ASCII_Text, "the non-ASCII message must round-trip octet for octet");
   end Test_Legacy_Post_Hook_Callback_Text_Non_ASCII;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Registration (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-007)
   procedure Test_Register_Hook_In_Vector_Increments_Count (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Pre_Parse) = 0, "Initial hook count should be 0");
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Parse,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 100);
      Assert
        (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Pre_Parse) = 1, "Hook count should be 1 after registering one hook");
   end Test_Register_Hook_In_Vector_Increments_Count;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Register_Global_Hook_In_Vector_Increments_Count (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Initialize) = 0, "Initial hook count should be 0");
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Initialize, Hook => Continue_Hook'Access, Priority => 50);
      Assert
        (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Initialize) = 1,
         "Hook count should be 1 after registering global hook");
   end Test_Register_Global_Hook_In_Vector_Increments_Count;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Hook_Count_Empty_Vector (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : constant Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      for Point in Hks.Hook_Point_Name loop
         Assert (Hks.Hook_Count_In_Vector (Hooks, Point) = 0, "Empty vector should have 0 hooks at all points");
      end loop;
   end Test_Hook_Count_Empty_Vector;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Multiple_Hooks_Same_Point (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 10);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Continue_Hook_2'Access, Priority => 20);
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Pre_Handler) = 2, "Two hooks at same point should give count 2");
   end Test_Multiple_Hooks_Same_Point;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Hooks_Different_Points_Counted_Separately (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Parse,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 100);
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Post_Parse,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 100);
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Pre_Parse) = 1, "On_Pre_Parse should have 1 hook");
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Post_Parse) = 1, "On_Post_Parse should have 1 hook");
      Assert (Hks.Hook_Count_In_Vector (Hooks, Hks.On_Pre_Handler) = 0, "On_Pre_Handler should have 0 hooks");
   end Test_Hooks_Different_Points_Counted_Separately;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Is_Global_Hook_Registered_True (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Initialize, Hook => Continue_Hook'Access, Priority => 50);
      Assert
        (Hks.Is_Global_Hook_Registered_In_Vector (Hooks, Hks.On_Initialize, Continue_Hook'Access),
         "Global hook should be found");
   end Test_Is_Global_Hook_Registered_True;

   --  @relation(FUNC-HOOK-007)
   procedure Test_Is_Global_Hook_Registered_False_For_Per_Command (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 100);
      Assert
        (not Hks.Is_Global_Hook_Registered_In_Vector (Hooks, Hks.On_Pre_Handler, Continue_Hook'Access),
         "Per-command hook should not be found as global");
   end Test_Is_Global_Hook_Registered_False_For_Per_Command;

   -------------------------------------------------------------------------
   --  Test Cases - Deterministic Ordering (FUNC-HOOK-007)
   -------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-007)
   --  Hooks with lower priority numbers execute first (ascending order)
   procedure Test_Hook_Priority_Ordering (T : in out Hooks_Test) is
      --@covers llr_3_hooks.11
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Clear_Order_Log;
      --  Register hooks with priorities 10, 1, 100
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Priority_Ten_Hook'Access, Priority => 10);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Priority_One_Hook'Access, Priority => 1);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Priority_Hundred_Hook'Access, Priority => 100);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Get_Order_Log = "p1,p10,p100",
         String'("Hooks should execute in ascending priority order,") & String'(" got: ") & Get_Order_Log);
      Assert (Outcome = Hks.Outcome_Continue, "Should continue on all Continue results");
   end Test_Hook_Priority_Ordering;

   --  @relation(FUNC-HOOK-007)
   --  Hooks with equal priority execute in registration order
   procedure Test_Hook_Registration_Order_Tiebreaking (T : in out Hooks_Test) is
      --@covers llr_3_hooks.11 llr_3_hooks.15
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Clear_Order_Log;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Post_Handler, Hook => Priority_One_Hook'Access, Priority => 50);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Post_Handler, Hook => Priority_Ten_Hook'Access, Priority => 50);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Post_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Get_Order_Log = "p1,p10",
         String'("Equal-priority hooks should execute in registration order,") & String'(" got: ") & Get_Order_Log);
   end Test_Hook_Registration_Order_Tiebreaking;

   --  @relation(FUNC-HOOK-007)
   --  Verify Lifecycle category for On_Pre_Handler
   procedure Test_Global_Before_Per_Command_Same_Priority (T : in out Hooks_Test) is
      --@covers llr_3_hooks.11
      pragma Unreferenced (T);
      Hooks_A  : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Hooks_B  : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      --  Global after per-command, same priority: the global hook must be
      --  inserted before the already-registered per-command hook.
      Clear_Order_Log;
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks_A,
         Hook_Point => Hks.On_Pre_Handler,
         Hook       => Priority_Ten_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 50);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks_A, Hook_Point => Hks.On_Pre_Handler, Hook => Priority_One_Hook'Access, Priority => 50);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks_A,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Get_Order_Log = "p1,p10",
         "a global hook registered after a per-command hook at equal priority must still run first; got "
         & Get_Order_Log);

      --  Global before per-command: the global stays first regardless of
      --  registration order (registration order is the fallback only).
      Clear_Order_Log;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks_B, Hook_Point => Hks.On_Pre_Handler, Hook => Priority_One_Hook'Access, Priority => 50);
      Hks.Register_Hook_In_Vector
        (Hooks      => Hooks_B,
         Hook_Point => Hks.On_Pre_Handler,
         Hook       => Priority_Ten_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 50);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks_B,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Get_Order_Log = "p1,p10",
         "a global hook registered before a per-command hook at equal priority must run first; got " & Get_Order_Log);
   end Test_Global_Before_Per_Command_Same_Priority;

   ---------------------------------------------------------------------------
   --  Test Cases - Short-Circuit Semantics (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-007)
   --  Lifecycle points stop executing remaining hooks on Hook_Error
   procedure Test_Lifecycle_Stops_On_Error (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Reset_Hook_Call_Count;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Error_Hook'Access, Priority => 10);
      --  This hook should NOT be reached after the error
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Continue_Hook'Access, Priority => 20);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Hook_Call_Count = 1,
         String'("Lifecycle should stop after error hook; got ") & Natural'Image (Hook_Call_Count) & String'(" calls"));
      Assert (Outcome = Hks.Outcome_Error, "Lifecycle point should be in Error on Hook_Error");
   end Test_Lifecycle_Stops_On_Error;

   --  @relation(FUNC-HOOK-007)
   --  Lifecycle points stop executing on Hook_Short_Circuit
   procedure Test_Lifecycle_Stops_On_Short_Circuit (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.12
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Reset_Hook_Call_Count;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Post_Parse, Hook => Short_Circuit_Hook'Access, Priority => 10);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Post_Parse, Hook => Continue_Hook'Access, Priority => 20);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Post_Parse,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Hook_Call_Count = 1,
         String'("Lifecycle should stop after Short_Circuit; got ")
         & Natural'Image (Hook_Call_Count)
         & String'(" calls"));
      Assert (Outcome = Hks.Outcome_Short_Circuit, "Lifecycle point reports Short_Circuit on Hook_Short_Circuit");
   end Test_Lifecycle_Stops_On_Short_Circuit;

   --  @relation(FUNC-HOOK-007)
   --  Event points run all hooks regardless of individual results
   procedure Test_Event_Runs_All_Hooks (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Reset_Hook_Call_Count;
      --  On_Validation_Failure is an Event point
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Validation_Failure, Hook => Error_Hook'Access, Priority => 10);
      --  Even after error, this hook should still be called
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Validation_Failure, Hook => Continue_Hook'Access, Priority => 20);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Validation_Failure,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Hook_Call_Count = 2,
         String'("Event point should run all hooks; got ") & Natural'Image (Hook_Call_Count) & String'(" calls"));
   end Test_Event_Runs_All_Hooks;

   --  @relation(FUNC-HOOK-007)
   --  Guaranteed points stop only on Error; Short_Circuit = Continue
   procedure Test_Guaranteed_Stops_Only_On_Error (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Reset_Hook_Call_Count;
      --  On_Initialize is Guaranteed: Short_Circuit = Continue
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Initialize, Hook => Short_Circuit_Hook'Access, Priority => 10);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Initialize, Hook => Continue_Hook'Access, Priority => 20);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Initialize,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Hook_Call_Count = 2,
         "Guaranteed point should continue after Short_Circuit;"
         & String'(" got ")
         & Natural'Image (Hook_Call_Count)
         & String'(" calls"));
      Assert (Outcome = Hks.Outcome_Continue, "Guaranteed point stays Continue on Short_Circuit");
   end Test_Guaranteed_Stops_Only_On_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Global Lifecycle Hooks (FUNC-HOOK-006)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Test_On_Initialize_Descriptor_Category (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      Descriptor : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Initialize);
   begin
      Assert (Descriptor.Category = Hks.Guaranteed, "On_Initialize should be Guaranteed category");
   end Test_On_Initialize_Descriptor_Category;

   --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Test_On_Finalize_Descriptor_Category (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      Descriptor : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Finalize);
   begin
      --  Q11-c (A8): the finalizer runs every hook even after an Error, so
      --  its category is Finalizer (was Guaranteed, which stopped on Error).
      Assert (Descriptor.Category = Hks.Finalizer, "On_Finalize should be Finalizer category");
   end Test_On_Finalize_Descriptor_Category;

   --  @relation(FUNC-HOOK-006)
   procedure Test_On_Initialize_Descriptor_No_Error (T : in out Hooks_Test) is
      --@covers none: Runs_On_Error descriptor flag of On_Initialize; no test-verified statement states it and no hook
      --  runs
      pragma Unreferenced (T);
      Descriptor : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Initialize);
   begin
      Assert (not Descriptor.Runs_On_Error, "On_Initialize should not run on error paths");
   end Test_On_Initialize_Descriptor_No_Error;

   --  @relation(FUNC-HOOK-006)
   --  On_Finalize SHALL execute even on error paths
   procedure Test_On_Finalize_Descriptor_Runs_On_Error (T : in out Hooks_Test) is
      --@covers llr_3_hooks.8
      pragma Unreferenced (T);
      Descriptor : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Finalize);
   begin
      Assert (Descriptor.Runs_On_Error, "On_Finalize should run on error paths (guaranteed teardown)");
   end Test_On_Finalize_Descriptor_Runs_On_Error;

   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-007)
   procedure Test_On_Pre_Parse_Receives_Raw_Args (T : in out Hooks_Test) is
      --@covers llr_3_hooks.1
      pragma Unreferenced (T);
      Descriptor : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Pre_Parse);
   begin
      Assert (Descriptor.Receives_Raw_Args, "On_Pre_Parse should receive raw args (FUNC-HOOK-001)");
   end Test_On_Pre_Parse_Receives_Raw_Args;

   --  @relation(FUNC-HOOK-007)
   --  Error-condition points (On_Parse_Error, On_Validation_Failure,
   --  On_Command_Not_Found) are Event category
   procedure Test_Error_Points_Are_Event_Category (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      Pe_Desc  : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Parse_Error);
      Vf_Desc  : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Validation_Failure);
      Cnf_Desc : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Command_Not_Found);
   begin
      Assert (Pe_Desc.Category = Hks.Event, "On_Parse_Error should be Event category");
      Assert (Vf_Desc.Category = Hks.Event, "On_Validation_Failure should be Event category");
      Assert (Cnf_Desc.Category = Hks.Event, "On_Command_Not_Found should be Event category");
   end Test_Error_Points_Are_Event_Category;

   --  @relation(FUNC-HOOK-007)
   --  On_Post_Parse, On_Validation_Success, On_Pre_Handler, On_Post_Handler
   --  are Lifecycle category
   procedure Test_Lifecycle_Points_Category (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      Pp_Desc   : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Post_Parse);
      Vs_Desc   : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Validation_Success);
      Pre_Desc  : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Pre_Handler);
      Post_Desc : constant Hks.Hook_Point_Descriptor := Hks.Hook_Point_Descriptors (Hks.On_Post_Handler);
   begin
      Assert (Pp_Desc.Category = Hks.Lifecycle, "On_Post_Parse should be Lifecycle");
      Assert (Vs_Desc.Category = Hks.Lifecycle, "On_Validation_Success should be Lifecycle");
      Assert (Pre_Desc.Category = Hks.Lifecycle, "On_Pre_Handler should be Lifecycle");
      Assert (Post_Desc.Category = Hks.Lifecycle, "On_Post_Handler should be Lifecycle");
   end Test_Lifecycle_Points_Category;

   ---------------------------------------------------------------------------
   --  Test Cases - SPARK Compatibility (FUNC-HOOK-005)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-005)
   --  llr_3_hooks.15: the registry is closed.  A legacy pre entry registered
   --  globally at On_Pre_Handler is an entry of another kind: it is not
   --  reported as a global named hook, and the query does not read its
   --  (absent) named handle.
   procedure Test_Legacy_Global_Entry_Is_Not_Named_Global (T : in out Hooks_Test) is
      --@covers llr_3_hooks.15
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Legacy_Pre_Hook_In_Vector
        (Hooks => Hooks, Hook => Legacy_Pre_Run_Hook'Access, Command_Id => Cmd.No_Command);
      Assert (Hks.Hook_Total_Count (Hooks) = 1, "the legacy pre entry must be registered");
      Assert
        (not Hks.Is_Global_Hook_Registered_In_Vector (Hooks, Hks.On_Pre_Handler, Continue_Hook'Access),
         "a legacy pre entry must not be reported as a global named hook");
   end Test_Legacy_Global_Entry_Is_Not_Named_Global;

   --  llr_3_hooks.17: "each named hook, legacy pre hook and legacy post hook
   --  is stored in its registry entry as an opaque handle ... the entry is a
   --  private type whose discriminant selects the one handle of its kind."
   --  One entry of each kind is registered, and each point is executed through
   --  Execute_Hooks_At_Point: each callback runs there, and only its own.
   procedure Test_Entry_Handle_Selected_By_Kind (T : in out Hooks_Test) is
      --@covers llr_3_hooks.17
      pragma Unreferenced (T);
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Exec_Ctx : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Reset_Entry_Kind_Calls;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Named_Entry_Hook'Access, Priority => 100);
      Hks.Register_Legacy_Pre_Hook_In_Vector
        (Hooks => Hooks, Hook => Legacy_Pre_Entry_Hook'Access, Command_Id => Cmd.No_Command);
      Hks.Register_Legacy_Post_Hook_In_Vector
        (Hooks => Hooks, Hook => Legacy_Post_Entry_Hook'Access, Command_Id => Cmd.No_Command);
      Assert (Hks.Hook_Total_Count (Hooks) = 3, "one entry per kind must be registered");

      --  On_Pre_Handler: the named entry and the legacy pre entry run; the legacy post entry does not.
      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);
      Assert
        (Named_Entry_Calls = 1 and then Legacy_Pre_Entry_Calls = 1 and then Legacy_Post_Entry_Calls = 0,
         "On_Pre_Handler must call the named and legacy pre callbacks, and no other");

      --  On_Post_Handler: only the legacy post entry runs.
      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Post_Handler,
         Command_Id => 1,
         Context    => Exec_Ctx,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);
      Assert
        (Named_Entry_Calls = 1 and then Legacy_Pre_Entry_Calls = 1 and then Legacy_Post_Entry_Calls = 1,
         "On_Post_Handler must call only the legacy post callback");
      Assert (Outcome = Hks.Outcome_Continue, "the kind-selected entries must all continue");
   end Test_Entry_Handle_Selected_By_Kind;

   --  @relation(FUNC-HOOK-005)
   --  Hook_Vector uses SPARK.Containers.Formal.Vectors
   procedure Test_Hook_Vector_Is_Formal_Container (T : in out Hooks_Test) is
      --@covers none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1
      pragma Unreferenced (T);
      Hooks : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Assert (Hks.Hook_Total_Count (Hooks) = 0, "Empty Hook_Vector should have length 0");
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Continue_Hook'Access, Priority => 100);
      Assert (Hks.Hook_Total_Count (Hooks) = 1, "Hook_Vector should have length 1 after registration");
   end Test_Hook_Vector_Is_Formal_Container;

   --  @relation(FUNC-HOOK-005)
   --  Hook_Context uses SPARK.Containers.Formal.Vectors
   procedure Test_Hook_Context_Is_Formal_Container (T : in out Hooks_Test) is
      --@covers none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1
      pragma Unreferenced (T);
      HC : Hks.Hook_Context := Hks.Hook_Context_Vectors.Empty_Vector (Hks.Max_Hook_Context_Entries);
   begin
      Assert (Natural (Hks.Hook_Context_Vectors.Length (HC)) = 0, "Empty Hook_Context should have length 0");
      Hks.Hook_Context_Vectors.Append (HC, Aclida.CLI.Hook_Types.Make_Entry ("key", "value"));
      Assert (Natural (Hks.Hook_Context_Vectors.Length (HC)) = 1, "Hook_Context should have length 1 after append");
   end Test_Hook_Context_Is_Formal_Container;

   ---------------------------------------------------------------------------
   --  Test Cases - Backward Compatibility
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-003) @relation(FUNC-CMD-004)
   --  Verify that Pre_Run_Hook type exists in Execution package
   procedure Test_Pre_Run_Hook_Subtype_Exists (T : in out Hooks_Test) is
      --@covers none: Pre_Run_Hook access type is non-null; no hook is registered or run, so neither llr_1_cmd.4 nor the
      --  On_Pre_Handler mapping of llr_3_hooks.3 is exercised
      pragma Unreferenced (T);
      Hook_Val : constant Exec.Pre_Run_Hook := Legacy_Pre_Run_Hook'Access;
   begin
      pragma Compile_Time_Error (not (Hook_Val /= null), "Pre_Run_Hook should be a valid access type");
   end Test_Pre_Run_Hook_Subtype_Exists;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-CMD-004)
   --  Verify that Post_Run_Hook type exists in Execution package
   procedure Test_Post_Run_Hook_Subtype_Exists (T : in out Hooks_Test) is
      --@covers none: Post_Run_Hook access type is non-null; no hook is registered or run, so neither llr_1_cmd.4 nor
      --  the On_Post_Handler mapping of llr_3_hooks.3 is exercised
      pragma Unreferenced (T);
      Hook_Val : constant Exec.Post_Run_Hook := Legacy_Post_Run_Hook'Access;
   begin
      pragma Compile_Time_Error (not (Hook_Val /= null), "Post_Run_Hook should be a valid access type");
   end Test_Post_Run_Hook_Subtype_Exists;

   ---------------------------------------------------------------------------
   --  Hook Rejection Exit Status (llr_3_hooks.14)
   ---------------------------------------------------------------------------

   --  A fresh root command with the identity translation, so the hook
   --  messages and diagnostics read as the framework emits them.
   function New_Rejection_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Occ.New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Rejection_App;

   function Stderr_Contains (Source : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Source, Pattern) > 0);

   procedure Test_Hook_Rejection_On_Initialize (T : in out Hooks_Test) is
      --@covers llr_3_hooks.14 llr_3_hooks.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Initialize, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "On_Initialize hook rejection exits 4, got" & Run.Code'Image);
         Assert (Stderr_Contains (Run.Stderr, "hook error"), "the On_Initialize Error message reaches stderr");
      end;
   end Test_Hook_Rejection_On_Initialize;

   procedure Test_Hook_Rejection_On_Pre_Parse_Prints_Message (T : in out Hooks_Test) is
      --@covers llr_3_hooks.1 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "On_Pre_Parse hook rejection exits 4, got" & Run.Code'Image);
         Assert (Stderr_Contains (Run.Stderr, "hook error"), "the On_Pre_Parse Error message reaches stderr");
      end;
   end Test_Hook_Rejection_On_Pre_Parse_Prints_Message;

   procedure Test_Hook_Rejection_On_Post_Parse (T : in out Hooks_Test) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "On_Post_Parse hook rejection exits 4, got" & Run.Code'Image);
         Assert (Stderr_Contains (Run.Stderr, "hook error"), "the On_Post_Parse Error message reaches stderr");
      end;
   end Test_Hook_Rejection_On_Post_Parse;

   procedure Test_Hook_Rejection_On_Validation_Success (T : in out Hooks_Test) is
      --@covers llr_3_hooks.2 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Validation_Success, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Hook_Rejected, "On_Validation_Success hook rejection exits 4, got" & Run.Code'Image);
         Assert (Stderr_Contains (Run.Stderr, "hook error"), "the On_Validation_Success message reaches stderr");
      end;
   end Test_Hook_Rejection_On_Validation_Success;

   procedure Test_Hook_Rejection_On_Pre_Handler (T : in out Hooks_Test) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "On_Pre_Handler hook rejection exits 4, got" & Run.Code'Image);
         Assert (not Occ.Root_Ran, "the handler must not run after an On_Pre_Handler rejection");
      end;
   end Test_Hook_Rejection_On_Pre_Handler;

   procedure Test_Hook_Rejection_On_Post_Handler (T : in out Hooks_Test) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "On_Post_Handler hook rejection exits 4, got" & Run.Code'Image);
         Assert (Occ.Root_Ran, "the handler runs before an On_Post_Handler rejection");
      end;
   end Test_Hook_Rejection_On_Post_Handler;

   procedure Test_Hook_Rejection_Sysexits_Is_78 (T : in out Hooks_Test) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Cmd.Style_Sysexits);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = 78, "a hook rejection under Style_Sysexits exits 78 (EX_CONFIG), got" & Run.Code'Image);
      end;
   end Test_Hook_Rejection_Sysexits_Is_78;

   procedure Test_Explicit_78_Then_Hook_Still_Exits_78 (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Cmd.Style_Sysexits);
      --  RR0-F1: the application tries to redeclare the framework's 78.
      declare
         Status : Cmd.Exit_Code_Declaration_Status;
      begin
         Root.Add_Exit_Code (App, 78, "Custom config error", Status);
         Assert (Status = Cmd.Rejected_Reserved, "an explicit 78 must be rejected as reserved");
      end;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = 78, "an explicit 78 must not defeat the sysexits hook-rejection code, got" & Run.Code'Image);
      end;
   end Test_Explicit_78_Then_Hook_Still_Exits_78;

   procedure Test_Explicit_64_Then_Usage_Still_Exits_64 (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Cmd.Style_Sysexits);
      --  UC-F1: the application tries to redeclare the framework's 64.
      declare
         Status : Cmd.Exit_Code_Declaration_Status;
      begin
         Root.Add_Exit_Code (App, 64, "Custom usage", Status);
         Assert (Status = Cmd.Rejected_Reserved, "an explicit 64 must be rejected as reserved");
      end;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Run.Code = 64, "an explicit 64 must not defeat the sysexits usage-error code, got" & Run.Code'Image);
      end;
   end Test_Explicit_64_Then_Usage_Still_Exits_64;

   procedure Test_Style_Switch_Usage_And_Hook_Codes (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16 llr_3_hooks.14
      pragma Unreferenced (T);
      Hook_App : constant Root.Root_Command_Access := New_Rejection_App;
      Use_App  : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (Hook_App, Hks.On_Pre_Parse, Error_Hook'Access);

      Root.Set_Exit_Code_Style (Use_App, Cmd.Style_Plain);
      Root.Set_Exit_Code_Style (Hook_App, Cmd.Style_Plain);
      declare
         Use_Run : constant Integ.Captured_Run := Integ.Run_Captured (Use_App, "--bogus");
         Err_Run : constant Integ.Captured_Run := Integ.Run_Captured (Hook_App, "");
      begin
         Assert (Use_Run.Code = Root.Exit_Usage_Error, "Style_Plain usage error must be 2, got" & Use_Run.Code'Image);
         Assert
           (Err_Run.Code = Root.Exit_Hook_Rejected, "Style_Plain hook rejection must be 4, got" & Err_Run.Code'Image);
      end;

      Root.Set_Exit_Code_Style (Use_App, Cmd.Style_Sysexits);
      Root.Set_Exit_Code_Style (Hook_App, Cmd.Style_Sysexits);
      declare
         Use_Run : constant Integ.Captured_Run := Integ.Run_Captured (Use_App, "--bogus");
         Err_Run : constant Integ.Captured_Run := Integ.Run_Captured (Hook_App, "");
      begin
         Assert (Use_Run.Code = 64, "Style_Sysexits usage error must be 64, got" & Use_Run.Code'Image);
         Assert (Err_Run.Code = 78, "Style_Sysexits hook rejection must be 78, got" & Err_Run.Code'Image);
      end;

      Root.Set_Exit_Code_Style (Use_App, Cmd.Style_None);
      Root.Set_Exit_Code_Style (Hook_App, Cmd.Style_None);
      declare
         Use_Run : constant Integ.Captured_Run := Integ.Run_Captured (Use_App, "--bogus");
         Err_Run : constant Integ.Captured_Run := Integ.Run_Captured (Hook_App, "");
      begin
         Assert (Use_Run.Code = Root.Exit_Usage_Error, "Style_None usage error must be 2, got" & Use_Run.Code'Image);
         Assert
           (Err_Run.Code = Root.Exit_Hook_Rejected, "Style_None hook rejection must be 4, got" & Err_Run.Code'Image);
      end;
   end Test_Style_Switch_Usage_And_Hook_Codes;

   --  A fresh rejection app with a `sub` subcommand; Sub_Id receives its
   --  registry id.  The root's style stays at the default Style_None.
   function New_Sub_App (Sub_Id : out Cmd.Command_Id) return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Sub_Id := Occ.Add_Sub (App, "sub");
      return App;
   end New_Sub_App;

   --  RR02-F1: after the path resolves, the resolved command's installed
   --  style selects the framework's usage-error code.  Root Style_None,
   --  subcommand Style_Sysexits -> the subcommand's usage error exits 64.
   procedure Test_Subcommand_Sysexits_Usage_Exits_64 (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App (Sub_Id);
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Sub_Id, Cmd.Style_Sysexits);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --bogus");
      begin
         Assert
           (Run.Code = 64, "a Sysexits subcommand's usage error must exit 64 under a plain root, got" & Run.Code'Image);
      end;
   end Test_Subcommand_Sysexits_Usage_Exits_64;

   --  RR02-F1: a hook rejection after resolution uses the resolved
   --  command's style (the subcommand's Style_Sysexits -> 78).
   procedure Test_Subcommand_Sysexits_Hook_Rejection_Exits_78 (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16 llr_3_hooks.14
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App (Sub_Id);
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Sub_Id, Cmd.Style_Sysexits);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub");
      begin
         Assert (Run.Code = 78, "a hook rejection on a Sysexits subcommand must exit 78, got" & Run.Code'Image);
      end;
   end Test_Subcommand_Sysexits_Hook_Rejection_Exits_78;

   --  RR02-F1: before the path is known the root's style applies.  The
   --  On_Pre_Parse rejection of a run whose root is Style_None exits 4
   --  even though the target subcommand installs Style_Sysexits.
   procedure Test_Pre_Parse_Hook_Rejection_Uses_Root_Code (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16 llr_3_hooks.14
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App (Sub_Id);
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Sub_Id, Cmd.Style_Sysexits);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Error_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub");
      begin
         Assert
           (Run.Code = Root.Exit_Hook_Rejected,
            "an On_Pre_Parse rejection uses the root's Style_None code 4, got" & Run.Code'Image);
      end;
   end Test_Pre_Parse_Hook_Rejection_Uses_Root_Code;

   --  RR02-F1: no inheritance.  A sysexits root with a Style_None (then
   --  Style_Plain) subcommand: the subcommand's usage error exits 2.
   procedure Test_Root_Sysexits_Subcommand_Plain_Usage_Exits_2 (T : in out Hooks_Test) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App (Sub_Id);
   begin
      Occ.Reset_Spies;
      Root.Set_Exit_Code_Style (App, Cmd.Style_Sysexits);
      Root.Set_Exit_Code_Style (App, Sub_Id, Cmd.Style_None);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --bogus");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a Style_None subcommand under a Sysexits root must exit 2, got" & Run.Code'Image);
      end;
      Root.Set_Exit_Code_Style (App, Sub_Id, Cmd.Style_Plain);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub --bogus");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a Style_Plain subcommand under a Sysexits root must exit 2, got" & Run.Code'Image);
      end;
   end Test_Root_Sysexits_Subcommand_Plain_Usage_Exits_2;

   --  Q11-a: a terminating Short_Circuit always prints a diagnostic.  With
   --  no message set by the hook, the framework emits the generic message
   --  naming the point (this test used to assert the R1-era silence).
   procedure Test_Hook_Rejection_Short_Circuit_No_Message (T : in out Hooks_Test) is
      --@covers llr_3_hooks.1 llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Short_Circuit_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "a parse-point Short_Circuit still exits 4, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Pre_Parse"),
            "a terminating Short_Circuit must name its hook point on stderr");
      end;
   end Test_Hook_Rejection_Short_Circuit_No_Message;

   procedure Test_Hook_Short_Circuit_Pre_Handler_Proceeds (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Short_Circuit_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "a Short_Circuit at On_Pre_Handler still succeeds");
         Assert (Occ.Root_Ran, "a Short_Circuit at On_Pre_Handler still runs the handler");
      end;
   end Test_Hook_Short_Circuit_Pre_Handler_Proceeds;

   ---------------------------------------------------------------------------
   --  W2-RA Remediation tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-004)
   --  llr_3_hooks.5: the Hook_Context is created once per point, so the
   --  second hook reads what the first stored.
   procedure Test_Hook_Context_Shared_Per_Point (T : in out Hooks_Test) is
      --@covers llr_3_hooks.5
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Hook_Context_Seen := Empty_String;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Hook
        (Engine, Hks.On_Pre_Handler, Shared_Context_Writer_Hook'Access, Cmd.No_Command, Priority => 10);
      Exec.Register_Hook
        (Engine, Hks.On_Pre_Handler, Shared_Context_Reader_Hook'Access, Cmd.No_Command, Priority => 20);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "execution should succeed");
      Assert
        (Hook_Context_Seen = To_String_Type ("payload"), "the second hook at a point must read what the first stored");
   end Test_Hook_Context_Shared_Per_Point;

   --  @relation(FUNC-HOOK-004)
   --  llr_3_hooks.5: the Hook_Context is discarded once the point completes.
   --  A reader at a later point, and a repeated invocation of a point whose
   --  writer does not run, see no payload; execution-context metadata stored
   --  at the first point survives.
   procedure Test_Hook_Context_Discarded_Between_Points (T : in out Hooks_Test) is
      --@covers llr_3_hooks.5 llr_3_hooks.6
      pragma Unreferenced (T);
      Hooks    : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Repeated : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Outcome  : Hks.Hook_Outcome;
      Err_Msg  : Hks.Callback_Text;
   begin
      Hook_Context_Seen := To_String_Type ("sentinel");
      Hook_Metadata_Seen := Empty_String;
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Pre_Handler, Hook => Context_Scope_Writer_Hook'Access, Priority => 10);
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Hooks, Hook_Point => Hks.On_Post_Handler, Hook => Context_Scope_Reader_Hook'Access, Priority => 10);

      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Context,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);
      Hks.Execute_Hooks_At_Point
        (Hooks      => Hooks,
         Hook_Point => Hks.On_Post_Handler,
         Command_Id => 1,
         Context    => Context,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);

      Assert
        (Hook_Context_Seen = Empty_String,
         "a reader at a later point must not see the previous point's payload, got '"
         & As_UTF_8 (Hook_Context_Seen)
         & "'");
      Assert
        (Hook_Metadata_Seen = To_String_Type ("meta"),
         "execution-context metadata must survive the point, got '" & As_UTF_8 (Hook_Metadata_Seen) & "'");

      --  A fresh point invocation must build a fresh Hook_Context even when
      --  the writer that populated the first one is not reached again.
      Hook_Context_Seen := To_String_Type ("sentinel");
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Repeated, Hook_Point => Hks.On_Pre_Handler, Hook => Context_Scope_Reader_Hook'Access, Priority => 10);
      Hks.Execute_Hooks_At_Point
        (Hooks      => Repeated,
         Hook_Point => Hks.On_Pre_Handler,
         Command_Id => 1,
         Context    => Context,
         Outcome    => Outcome,
         Error_Msg  => Err_Msg);
      Assert
        (Hook_Context_Seen = Empty_String,
         "a repeated point invocation without a writer must not see an earlier payload, got '"
         & As_UTF_8 (Hook_Context_Seen)
         & "'");
      Assert
        (Hook_Metadata_Seen = To_String_Type ("meta"),
         "execution-context metadata must still be readable after a repeated point");
   end Test_Hook_Context_Discarded_Between_Points;

   --  @relation(FUNC-HOOK-003)
   --  llr_3_hooks.3/.11: a legacy Pre_Run_Hook is an On_Pre_Handler entry,
   --  so its priority orders against the named hooks in one sequence.
   procedure Test_Legacy_And_Named_Hooks_Compose_By_Priority (T : in out Hooks_Test) is
      --@covers llr_1_cmd.4 llr_3_hooks.3 llr_3_hooks.11
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Zero_Hook'Access, Priority => 0);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Priority_Hundred_Hook'Access, Cmd.No_Command, Priority => 100);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "execution should succeed");
      Assert
        (Get_Order_Log = "legacy0,p100,handler",
         "legacy priority 0 must run before named priority 100; got " & Get_Order_Log);
   end Test_Legacy_And_Named_Hooks_Compose_By_Priority;

   --  @relation(FUNC-HOOK-004)
   --  llr_3_hooks.4/.11: a Short_Circuit at On_Pre_Handler stops the
   --  remaining hooks (legacy ones included) at its position, then the
   --  handler still runs.
   procedure Test_Named_Short_Circuit_Stops_Merged_Chain (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.12
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Zero_Hook'Access, Priority => 0);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Short_Circuit_Hook'Access, Cmd.No_Command, Priority => 100);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Tail_Hook'Access, Priority => 200);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "a pre-handler Short_Circuit still runs the handler");
      Assert
        (Get_Order_Log = "legacy0,handler",
         "a Short_Circuit must stop the merged chain at its position; got " & Get_Order_Log);
   end Test_Named_Short_Circuit_Stops_Merged_Chain;

   --  @relation(FUNC-HOOK-007)
   --  llr_3_hooks.11: mixed legacy/named priorities execute in one stable
   --  ascending order; ties keep registration order.
   procedure Test_Mixed_Priorities_Stable (T : in out Hooks_Test) is
      --@covers llr_3_hooks.11
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Priority_Ten_Hook'Access, Cmd.No_Command, Priority => 10);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Zero_Hook'Access, Priority => 10);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Priority_Hundred_Hook'Access, Cmd.No_Command, Priority => 100);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "execution should succeed");
      Assert
        (Get_Order_Log = "p10,legacy0,p100,handler",
         "mixed priorities must be one stable ascending order; got " & Get_Order_Log);
   end Test_Mixed_Priorities_Stable;

   --  A legacy pre hook that raises: the run fails at its position, the handler
   --  does not run, and the hooks after it at the point are not reached.
   Legacy_Raise_Boom : exception;

   --  Sets an exit code, then raises: the effect is discarded with the raise.
   procedure Legacy_Raising_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Append_Order_Log ("legacy_raise");
      Ctx.Set_Exit_Code (Context, 7);
      raise Legacy_Raise_Boom with "legacy boom";
   end Legacy_Raising_Hook;

   --  Sets a distinctive error message, then raises: the message is discarded with the raise.
   procedure Legacy_Set_Error_Then_Raise_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Append_Order_Log ("legacy_set_error_raise");
      Ctx.Set_Error (Context, To_String_Type ("leaked hook message"));
      raise Legacy_Raise_Boom with "error boom";
   end Legacy_Set_Error_Then_Raise_Hook;

   --  Sets exit code 5 and returns normally: the state a later raise must keep.
   procedure Legacy_Exit_Five_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Append_Order_Log ("legacy_exit5");
      Ctx.Set_Exit_Code (Context, 5);
   end Legacy_Exit_Five_Hook;

   --  Whether Fragment occurs in the message of a run result.
   function Message_Has (Message : String_Type; Fragment : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (To_Latin_1 (Message), Fragment) > 0;
   end Message_Has;

   --  A named hook that raises, at the pre-handler point.
   procedure Named_Raising_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      Append_Order_Log ("named_raise");
      raise Legacy_Raise_Boom with "named boom";
   end Named_Raising_Hook;

   --  @relation(FUNC-HOOK-003)
   procedure Test_Legacy_Pre_Hook_Raise_Fails_Run (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Raising_Hook'Access, Priority => 0);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Tail_Hook'Access, Priority => 200);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Callback_Error, "a raising legacy pre hook shall report the callback-error outcome");
      --  llr_3_hooks.18: exit code 3, the callback-error diagnostic names the point, the exception and its
      --  message; the hook's own exit code 7 is discarded with the raise.
      Assert
        (Exec.Exit_Code_Of (Result) = Integer (Root.Exit_Internal),
         "a raising legacy pre hook shall exit with the callback-error code 3");
      Assert
        (Message_Has
           (To_String_Type (Exec.Error_Message_Of (Result)), "the hook at On_Pre_Handler raised the exception"),
         "the callback-error text shall name the point and the raised exception");
      Assert
        (Message_Has (To_String_Type (Exec.Error_Message_Of (Result)), "legacy boom"),
         "the callback-error text shall carry the exception message");
      Assert
        (Get_Order_Log = "legacy_raise",
         "a raising legacy pre hook stops the point: no later hook and no handler; got " & Get_Order_Log);
   end Test_Legacy_Pre_Hook_Raise_Fails_Run;

   --  llr_3_hooks.18: a raise keeps the exit code the run had before the hook ran (5 here) and does not
   --  change the run into a callback-error.
   --  @relation(FUNC-HOOK-003)
   procedure Test_Raising_Hook_Keeps_Exit_Code_Set_Before (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Exit_Five_Hook'Access, Priority => 0);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Raising_Hook'Access, Priority => 100);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status /= Exec.Exec_Callback_Error,
         "a raise after a non-zero exit code shall not become a callback-error outcome");
      Assert
        (Exec.Exit_Code_Of (Result) = 5,
         "the raise shall keep the exit code 5 the run had before the hook ran, got"
         & Integer'Image (Exec.Exit_Code_Of (Result)));
      Assert
        (Get_Order_Log = "legacy_exit5,legacy_raise",
         "the raising hook stops the point after its own entry; got " & Get_Order_Log);
   end Test_Raising_Hook_Keeps_Exit_Code_Set_Before;

   --  llr_3_hooks.18: the error state a raising hook set before raising is discarded with the raise, so neither
   --  the callback-error outcome nor the run's context carries the message the hook set.
   --  @relation(FUNC-HOOK-003)
   procedure Test_Raising_Hook_Does_Not_Leak_Error_State (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Set_Error_Then_Raise_Hook'Access, Priority => 0);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Tail_Hook'Access, Priority => 200);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Callback_Error,
         "a raising legacy pre hook that set an error shall report the callback-error outcome");
      Assert
        (Exec.Exit_Code_Of (Result) = Integer (Root.Exit_Internal),
         "a raising legacy pre hook that set an error shall exit with the callback-error code 3");
      Assert
        (Message_Has
           (To_String_Type (Exec.Error_Message_Of (Result)), "the hook at On_Pre_Handler raised the exception"),
         "the callback-error text shall name the point and the raised exception");
      Assert
        (Message_Has (To_String_Type (Exec.Error_Message_Of (Result)), "error boom"),
         "the callback-error text shall carry the exception message");
      Assert
        (Message_Has
           (To_String_Type (Exec.Error_Message_Of (Result)),
            Ada.Exceptions.Exception_Name (Legacy_Raise_Boom'Identity)),
         "the callback-error text shall carry the exception name");
      Assert
        (not Message_Has (To_String_Type (Exec.Error_Message_Of (Result)), "leaked hook message"),
         "the error message the raising hook set shall not reach the callback-error outcome");
      Assert
        (Ctx.Get_Exit_Code (Context) = Integer (Root.Exit_Internal),
         "the run's context shall carry the callback-error exit code 3, got"
         & Integer'Image (Ctx.Get_Exit_Code (Context)));
      Assert
        (Message_Has
           (To_String_Type (Ctx.Get_Error_Message (Context)), "the hook at On_Pre_Handler raised the exception"),
         "the run's context error message shall be the callback-error diagnostic");
      Assert
        (Message_Has
           (To_String_Type (Ctx.Get_Error_Message (Context)),
            Ada.Exceptions.Exception_Name (Legacy_Raise_Boom'Identity)),
         "the run's context error message shall carry the exception name");
      Assert
        (Message_Has (To_String_Type (Ctx.Get_Error_Message (Context)), "error boom"),
         "the run's context error message shall carry the exception message");
      Assert
        (not Message_Has (To_String_Type (Ctx.Get_Error_Message (Context)), "leaked hook message"),
         "the error message the raising hook set shall not remain in the run's context");
      Assert
        (Get_Order_Log = "legacy_set_error_raise",
         "a raising legacy pre hook stops the point: no later hook and no handler; got " & Get_Order_Log);
   end Test_Raising_Hook_Does_Not_Leak_Error_State;

   --  llr_3_hooks.18 for a named hook: the same callback-error outcome, exit code 3 and text as a legacy hook;
   --  the handler and the later hooks do not run.
   --  @relation(FUNC-HOOK-003)
   procedure Test_Named_Hook_Raise_Is_Callback_Error (T : in out Hooks_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Hook (Engine, Hks.On_Pre_Handler, Named_Raising_Hook'Access, Cmd.No_Command, Priority => 100);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Tail_Hook'Access, Priority => 200);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "a raising named hook shall report the callback-error outcome");
      Assert
        (Exec.Exit_Code_Of (Result) = Integer (Root.Exit_Internal),
         "a raising named hook shall exit with the callback-error code 3");
      Assert
        (Message_Has
           (To_String_Type (Exec.Error_Message_Of (Result)), "the hook at On_Pre_Handler raised the exception"),
         "the callback-error text shall name the point and the raised exception");
      Assert
        (Message_Has (To_String_Type (Exec.Error_Message_Of (Result)), "named boom"),
         "the callback-error text shall carry the exception message");
      Assert
        (Get_Order_Log = "named_raise",
         "a raising named hook stops the point: no later hook and no handler; got " & Get_Order_Log);
   end Test_Named_Hook_Raise_Is_Callback_Error;

   --  @relation(FUNC-HOOK-007)
   --  llr_3_hooks.11: a legacy hook and a middleware registered at
   --  Natural'Last run, and nothing overflows scanning for them.
   procedure Test_Natural_Last_Priority_Does_Not_Overflow (T : in out Hooks_Test) is
      --@covers none: robustness of a Natural'Last priority scan (one hook, one middleware); no ordering among hooks of
      --  llr_3_hooks.11 is discriminated
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Order_Log;
      Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Last_Hook'Access, Priority => Natural'Last);
      Exec.Register_Middleware (Engine, 1, Order_Middleware'Access, Priority => Natural'Last);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "execution should succeed");
      Assert
        (Get_Order_Log = "legacy_last,middleware,handler",
         "Natural'Last entries must run without an integer scan; got " & Get_Order_Log);
   end Test_Natural_Last_Priority_Does_Not_Overflow;

   --  @relation(FUNC-HOOK-006)
   --  llr_3_hooks.14: a named Hook_Error without Set_Error is an Error, not
   --  a Short_Circuit: the handler does not run, the declared hook-rejection
   --  code is returned, and stderr carries a diagnostic naming the point.
   procedure Test_Hook_Error_Without_Message_Rejects_Run (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Error_Without_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (not Occ.Root_Ran, "a Hook_Error without Set_Error must not run the handler");
         Assert
           (Run.Code = Root.Exit_Hook_Rejected,
            "a Hook_Error without a message still rejects the run, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Pre_Handler"),
            "the rejection must name the hook point on stderr");
      end;
   end Test_Hook_Error_Without_Message_Rejects_Run;

   --  A fresh rejection app with a handled `sub` subcommand.
   function New_Sub_App_With_Handler (Sub_Id : out Cmd.Command_Id) return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Sub_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      return App;
   end New_Sub_App_With_Handler;

   --  @relation(FUNC-HOOK-006)
   --  llr_3_hooks.9: an On_Initialize hook registered on a subcommand runs
   --  only when that subcommand is resolved; global and root-scoped hooks
   --  run exactly once, before resolution.
   procedure Test_Subcommand_On_Initialize_Scope (T : in out Hooks_Test) is
      --@covers llr_3_hooks.9
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App_With_Handler (Sub_Id);
   begin
      Occ.Reset_Spies;
      Global_Init_Count := 0;
      Root_Init_Count := 0;
      Sub_Init_Count := 0;
      Root.Register_Global_Hook (App, Hks.On_Initialize, Global_Init_Hook'Access);
      Root.Register_Hook (App, Hks.On_Initialize, Root_Init_Hook'Access, Root.Get_Command_Id (App));
      Root.Register_Hook (App, Hks.On_Initialize, Sub_Init_Hook'Access, Sub_Id);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "sub");
         pragma Unreferenced (Run);
      begin
         Assert (Occ.Sub_Ran, "the subcommand handler must run");
         Assert
           (Sub_Init_Count = 1,
            "the subcommand On_Initialize hook runs once when resolved, got" & Sub_Init_Count'Image);
      end;
      Assert (Global_Init_Count = 1, "the global On_Initialize hook runs exactly once");
      Assert (Root_Init_Count = 1, "the root-scoped On_Initialize hook runs exactly once");

      --  A root invocation does not resolve `sub`, so its hook must not run.
      Sub_Init_Count := 0;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
         pragma Unreferenced (Run);
      begin
         Assert (Occ.Root_Ran, "the root handler must run");
         Assert
           (Sub_Init_Count = 0,
            "the subcommand On_Initialize hook must not run for the root, got" & Sub_Init_Count'Image);
      end;
   end Test_Subcommand_On_Initialize_Scope;

   ---------------------------------------------------------------------------
   --  W2-RA2 remediation tests (Q11 / A8, absorbs W2-RF T3 + T5)
   ---------------------------------------------------------------------------

   --  Q11-a (llr_3_hooks.4/.14): every terminating Short_Circuit prints a
   --  diagnostic naming its hook point.
   procedure Test_Short_Circuit_Pre_Parse_Prints_Generic (T : in out Hooks_Test) is
      --@covers llr_3_hooks.1 llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Short_Circuit_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "a Pre_Parse Short_Circuit exits 4, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Pre_Parse"),
            "a Pre_Parse Short_Circuit names its point on stderr");
      end;
   end Test_Short_Circuit_Pre_Parse_Prints_Generic;

   --  Q11-a: the hook's own message (set through the context error channel)
   --  is shown instead of the generic one.
   procedure Test_Short_Circuit_Post_Parse_Prints_Hook_Message (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.6 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Short_Circuit_With_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "a Post_Parse Short_Circuit exits 4, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "custom hook stop"), "a Short_Circuit with a hook message shows that message");
      end;
   end Test_Short_Circuit_Post_Parse_Prints_Hook_Message;

   --  A hook that wrote an empty error supplied no message: the default text of the point is shown.
   procedure Test_Short_Circuit_Empty_Hook_Message_Prints_Generic (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Short_Circuit_With_Empty_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Hook_Rejected, "a Post_Parse Short_Circuit exits 4, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Post_Parse"),
            "an empty hook message falls back to the generic text naming the point");
      end;
   end Test_Short_Circuit_Empty_Hook_Message_Prints_Generic;

   --  Q11-a: the same rule at On_Validation_Success.
   procedure Test_Short_Circuit_Validation_Success_Prints_Generic (T : in out Hooks_Test) is
      --@covers llr_3_hooks.2 llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Validation_Success, Short_Circuit_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Hook_Rejected, "a Validation_Success Short_Circuit exits 4, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Validation_Success"),
            "a Validation_Success Short_Circuit names its point on stderr");
      end;
   end Test_Short_Circuit_Validation_Success_Prints_Generic;

   --  Q11-b / T5 / RRA3-F1 (llr_3_hooks.16): the contract inventory.  Each of
   --  the eight public registration subprograms rejects, by its OWN
   --  precondition, the hook beyond the per-point capacity and the hook beyond
   --  the total capacity: the failed precondition must name the public spec,
   --  not the inner Hooks vector routine (which carries both terms too, so a
   --  bare Assertion_Error would pass without the public terms).
   procedure Test_Public_Registration_Capacity_Contracts (T : in out Hooks_Test) is
      --@covers llr_3_hooks.16
      pragma Unreferenced (T);
      EXEC_SPEC : constant String := "aclida-cli-execution.ads";
      ROOT_SPEC : constant String := "aclida-cli-commands-root_command.ads";

      Engine : Exec.Execution_Engine := Exec.Create_Engine;
      App    : Root.Root_Command_Access;
      Target : Hks.Hook_Point_Name := Hks.On_Initialize;

      procedure Fill_Engine_Point (P : Hks.Hook_Point_Name) is
      begin
         while Exec.Hook_Count_For_Point (Engine, P) < Hks.Max_Hooks_Per_Point loop
            Exec.Register_Hook (Engine, P, Continue_Hook'Access, Cmd.No_Command);
         end loop;
      end Fill_Engine_Point;

      procedure Fill_Root_Point (P : Hks.Hook_Point_Name) is
      begin
         while Root.Get_Hook_Count (App, P) < Hks.Max_Hooks_Per_Point loop
            Root.Register_Global_Hook (App, P, Continue_Hook'Access);
         end loop;
      end Fill_Root_Point;

      --  Fill the total capacity on every point except On_Pre_Handler and
      --  On_Post_Handler, which stay below their per-point capacity.
      procedure Fill_Engine_Total is
      begin
         for P in Hks.Hook_Point_Name loop
            if P not in Hks.On_Pre_Handler | Hks.On_Post_Handler then
               Fill_Engine_Point (P);
            end if;
         end loop;
         Assert
           (Exec.Total_Hook_Count (Engine) = Hks.Max_Total_Hooks,
            "fixture: eight full points make the total capacity, got" & Exec.Total_Hook_Count (Engine)'Image);
      end Fill_Engine_Total;

      procedure Fill_Root_Total is
      begin
         for P in Hks.Hook_Point_Name loop
            if P not in Hks.On_Pre_Handler | Hks.On_Post_Handler then
               Fill_Root_Point (P);
            end if;
         end loop;
         Assert
           (Root.Total_Hook_Count (App) = Hks.Max_Total_Hooks,
            "fixture: eight full points make the total capacity, got" & Root.Total_Hook_Count (App)'Image);
      end Fill_Root_Total;

      procedure Reg_Pre is
      begin
         Exec.Register_Pre_Hook (Engine, 1, Legacy_Pre_Run_Hook'Access);
      end Reg_Pre;

      procedure Reg_Global_Pre is
      begin
         Exec.Register_Global_Pre_Hook (Engine, Legacy_Pre_Run_Hook'Access);
      end Reg_Global_Pre;

      procedure Reg_Post is
      begin
         Exec.Register_Post_Hook (Engine, 1, Legacy_Post_Run_Hook'Access);
      end Reg_Post;

      procedure Reg_Global_Post is
      begin
         Exec.Register_Global_Post_Hook (Engine, Legacy_Post_Run_Hook'Access);
      end Reg_Global_Post;

      procedure Reg_Named is
      begin
         Exec.Register_Hook (Engine, Target, Continue_Hook'Access, Cmd.No_Command);
      end Reg_Named;

      procedure Reg_Global_Named is
      begin
         Exec.Register_Global_Hook (Engine, Target, Continue_Hook'Access);
      end Reg_Global_Named;

      procedure Root_Reg is
      begin
         Root.Register_Hook (App, Target, Continue_Hook'Access, Root.Get_Command_Id (App));
      end Root_Reg;

      procedure Root_Reg_Global is
      begin
         Root.Register_Global_Hook (App, Target, Continue_Hook'Access);
      end Root_Reg_Global;

      function Engine_Total return Natural
      is (Exec.Total_Hook_Count (Engine));

      function Root_Total return Natural
      is (Root.Total_Hook_Count (App));

      --  Register must fail a precondition declared in Spec, leaving Count
      --  unchanged.
      procedure Expect_Rejected
        (Label    : String;
         Spec     : String;
         Register : not null access procedure;
         Count    : not null access function return Natural)
      is
         Before : constant Natural := Count.all;
      begin
         Register.all;
         Assert (False, Label & ": the registration must fail its contract");
      exception
         when E : Ada.Assertions.Assertion_Error =>
            declare
               Msg : constant String := Ada.Exceptions.Exception_Message (E);
            begin
               Assert
                 (Ada.Strings.Fixed.Index (Msg, "precondition") > 0 and then Ada.Strings.Fixed.Index (Msg, Spec) > 0,
                  Label & ": rejected by the public " & Spec & " precondition, got '" & Msg & "'");
               Assert (Count.all = Before, Label & ": the rejected registration must not change the count");
            end;
      end Expect_Rejected;

      --  Aclida.CLI.Execution: per-point capacity, then total capacity at a
      --  point that is still below its per-point capacity.
      procedure Engine_Case (Label : String; Register : not null access procedure; Point : Hks.Hook_Point_Name) is
      begin
         Engine := Exec.Create_Engine;
         Target := Point;
         Fill_Engine_Point (Point);
         Expect_Rejected (Label & " (per point)", EXEC_SPEC, Register, Engine_Total'Access);

         Engine := Exec.Create_Engine;
         Target := (if Point = Hks.On_Initialize then Hks.On_Pre_Handler else Point);
         Fill_Engine_Total;
         Expect_Rejected (Label & " (total)", EXEC_SPEC, Register, Engine_Total'Access);
      end Engine_Case;

      --  Aclida.CLI.Commands.Root_Command: the same two terms on the root.
      procedure Root_Case (Label : String; Register : not null access procedure) is
      begin
         App := New_Rejection_App;
         Target := Hks.On_Initialize;
         Fill_Root_Point (Target);
         Expect_Rejected (Label & " (per point)", ROOT_SPEC, Register, Root_Total'Access);

         App := New_Rejection_App;
         Target := Hks.On_Pre_Handler;
         Fill_Root_Total;
         Expect_Rejected (Label & " (total)", ROOT_SPEC, Register, Root_Total'Access);
      end Root_Case;
   begin
      Engine_Case ("Execution.Register_Pre_Hook", Reg_Pre'Access, Hks.On_Pre_Handler);
      Engine_Case ("Execution.Register_Global_Pre_Hook", Reg_Global_Pre'Access, Hks.On_Pre_Handler);
      Engine_Case ("Execution.Register_Post_Hook", Reg_Post'Access, Hks.On_Post_Handler);
      Engine_Case ("Execution.Register_Global_Post_Hook", Reg_Global_Post'Access, Hks.On_Post_Handler);
      Engine_Case ("Execution.Register_Hook", Reg_Named'Access, Hks.On_Initialize);
      Engine_Case ("Execution.Register_Global_Hook", Reg_Global_Named'Access, Hks.On_Initialize);
      Root_Case ("Root_Command.Register_Hook", Root_Reg'Access);
      Root_Case ("Root_Command.Register_Global_Hook", Root_Reg_Global'Access);
   end Test_Public_Registration_Capacity_Contracts;

   --  llr_1_cmd.4: a legacy pre-run hook and a legacy post-run hook run around
   --  the handler (pre, handler, post). llr_1_cmd.44: when the legacy pre hook
   --  requests an exit with no failure, the run is a success with the
   --  requested code and the handler is skipped. The propagation of that code
   --  to the process (llr_7_exit_codes.13, review-verified) is not asserted.
   procedure Test_Legacy_Pre_Exit_Request_Short_Circuits (T : in out Hooks_Test) is
      --@covers llr_1_cmd.4 llr_1_cmd.44
      pragma Unreferenced (T);
   begin
      declare
         Engine  : Exec.Execution_Engine := Exec.Create_Engine;
         Context : Ctx.Execution_Context := Create_Test_Context;
         Result  : Exec.Execution_Result;
      begin
         Clear_Order_Log;
         Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
         Exec.Register_Pre_Hook (Engine, 1, Legacy_Order_Priority_Zero_Hook'Access, Priority => 0);
         Exec.Register_Post_Hook (Engine, 1, Legacy_Order_Priority_Tail_Hook'Access, Priority => 0);
         Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
         Assert (Exec.Is_Success (Result), "a run with legacy pre and post hooks succeeds");
         Assert
           (Get_Order_Log = "legacy0,handler,legacy_tail",
            "the legacy pre hook runs before the handler and the post hook after it; got " & Get_Order_Log);
      end;

      declare
         Engine  : Exec.Execution_Engine := Exec.Create_Engine;
         Context : Ctx.Execution_Context := Create_Test_Context;
         Result  : Exec.Execution_Result;
      begin
         Clear_Order_Log;
         Exec.Attach_Handler (Engine, 1, Order_Handler'Access);
         Exec.Register_Pre_Hook (Engine, 1, Legacy_Exit_Hook'Access, Priority => 0);
         Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
         Assert (Exec.Is_Success (Result), "an exit requested with no failure is a success");
         Assert
           (Exec.Exit_Code_Of (Result) = 7,
            "the exit code requested by a legacy pre hook shall be the run's exit code");
         Assert
           (Get_Order_Log = "legacy_exit",
            "a short-circuiting legacy pre hook shall stop the point before the handler; got " & Get_Order_Log);
      end;
   end Test_Legacy_Pre_Exit_Request_Short_Circuits;

   --  llr_3_hooks.4 and .14: an On_Initialize Error with no message rejects the
   --  run, and the generic diagnostic names the point.
   procedure Test_On_Initialize_Rejection_Names_Point (T : in out Hooks_Test) is
      --@covers llr_3_hooks.4 llr_3_hooks.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Initialize, Error_Without_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (not Occ.Root_Ran, "a Hook_Error on On_Initialize must not run the handler");
         Assert
           (Run.Code = Root.Exit_Hook_Rejected,
            "an On_Initialize rejection shall exit with the hook-rejection code, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook stopped the run at On_Initialize"),
            "the rejection shall name On_Initialize on stderr");
      end;
   end Test_On_Initialize_Rejection_Names_Point;

   --  llr_3_hooks.12: an event Error with no message is a warning that
   --  names its point; the event never rejects the run.
   procedure Test_Event_Error_Without_Message_Warns_With_Point (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_Rejection_App;
      --  The unknown-command check needs a user subcommand to be in effect.
      Deploy : constant Cmd.Command_Id := Occ.Add_Sub (App, "deploy");
      pragma Unreferenced (Deploy);
   begin
      Occ.Reset_Spies;
      Root.Register_Global_Hook (App, Hks.On_Command_Not_Found, Error_Without_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "nosuchcommand");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "an event Error never rejects the run: it keeps the unknown-command usage code, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook at On_Command_Not_Found reported an error"),
            "the event Error shall be reported as a warning naming On_Command_Not_Found");
      end;
   end Test_Event_Error_Without_Message_Warns_With_Point;

   package Req_Str_Args is new Aclida.CLI.Types.Constrained.Strings;

   --  llr_3_hooks.12: a validation failure runs the On_Validation_Failure
   --  event; an Error with no message is a warning naming the point, and the
   --  event never rejects the run.
   procedure Test_Validation_Failure_Event_Warns_With_Point (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Root.Add_Option (App, Req_Str_Args.Create_Option (Long_Name => "name", Required => True));
      Root.Register_Global_Hook (App, Hks.On_Validation_Failure, Error_Without_Message_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "an event Error never rejects the run: it keeps the validation usage code, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook at On_Validation_Failure reported an error"),
            "the event Error shall be reported as a warning naming On_Validation_Failure");
      end;
   end Test_Validation_Failure_Event_Warns_With_Point;

   --  llr_3_hooks.12: at an event point every registered hook runs even when
   --  one returns Error; the run keeps its usage code, and the warning names
   --  the point and the failing hook's message. How many warnings a point
   --  emits for several Errors is not stated by the LLR and not asserted.
   procedure Test_Event_Errors_Run_Every_Hook (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Event_Error_Count := 0;
      Second_Event_Error_Count := 0;
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Event_Error_Hook'Access, Priority => 10);
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Second_Event_Error_Hook'Access, Priority => 20);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Event_Error_Count = 1, "the first failing event hook runs once, got" & Event_Error_Count'Image);
         Assert
           (Second_Event_Error_Count = 1,
            "the second failing event hook still runs, got" & Second_Event_Error_Count'Image);
         Assert
           (Run.Code = Root.Exit_Usage_Error, "event Errors do not change the usage-error code, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook at On_Parse_Error reported an error: event hook failure"),
            "the warning names the point and the hook's message; got " & Run.Stderr);
      end;
   end Test_Event_Errors_Run_Every_Hook;

   --  llr_3_hooks.13: a hook is global only at its own point and only when it
   --  is not scoped to a command.
   procedure Test_Global_Registration_Needs_Point_And_Unscoped (T : in out Hooks_Test) is
      --@covers llr_3_hooks.13 llr_3_hooks.15
      pragma Unreferenced (T);
      Global : Hks.Hook_Vector := Create_Test_Hook_Vector;
      Scoped : Hks.Hook_Vector := Create_Test_Hook_Vector;
   begin
      Hks.Register_Global_Hook_In_Vector (Global, Hks.On_Pre_Handler, Continue_Hook'Access);
      Hks.Register_Hook_In_Vector
        (Hooks      => Scoped,
         Hook_Point => Hks.On_Pre_Handler,
         Hook       => Continue_Hook'Access,
         Command_Id => Cmd.Command_Id_Extended (1),
         Priority   => 100);
      Assert
        (Hks.Is_Global_Hook_Registered_In_Vector (Global, Hks.On_Pre_Handler, Continue_Hook'Access),
         "a global hook at its own point is registered as global");
      Assert
        (not Hks.Is_Global_Hook_Registered_In_Vector (Global, Hks.On_Post_Handler, Continue_Hook'Access),
         "a global hook is not registered as global at another point");
      Assert
        (not Hks.Is_Global_Hook_Registered_In_Vector (Scoped, Hks.On_Pre_Handler, Continue_Hook'Access),
         "a per-command hook is not registered as global");
      Assert
        (not Hks.Is_Global_Hook_Registered_In_Vector (Global, Hks.On_Pre_Handler, Continue_Hook_2'Access),
         "another procedure at the same point is not registered as this hook");
   end Test_Global_Registration_Needs_Point_And_Unscoped;

   --  F3 (llr_3_hooks.12): an Event hook returning Error is reported as a
   --  warning naming the point and the hook's message; every hook still runs
   --  and the exit code is unchanged.
   procedure Test_Event_Hook_Error_Warns_And_Continues (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Event_Error_Count := 0;
      Event_Follow_Up_Count := 0;
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Event_Error_Hook'Access, Priority => 10);
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Event_Follow_Up_Hook'Access, Priority => 20);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Event_Error_Count = 1, "the failing hook runs once, got" & Event_Error_Count'Image);
         Assert (Event_Follow_Up_Count = 1, "a later event hook still runs after an Error");
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "an event hook Error does not change the usage-error code, got" & Run.Code'Image);
         Assert
           (Stderr_Contains (Run.Stderr, "a hook at On_Parse_Error reported an error: event hook failure"),
            "the event hook Error is reported as a warning naming the point and message");
      end;
   end Test_Event_Hook_Error_Warns_And_Continues;

   --  F3 (llr_3_hooks.12): the same rule at On_Finalize, whose Error outcome
   --  was discarded; the run's exit code is unchanged.
   procedure Test_Finalize_Hook_Error_Warns (T : in out Hooks_Test) is
      --@covers llr_3_hooks.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Event_Follow_Up_Count := 0;
      --  Error first, then a follower: the finalizer must not stop on Error.
      Root.Register_Global_Hook (App, Hks.On_Finalize, Error_Without_Message_Hook'Access, Priority => 10);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Event_Follow_Up_Hook'Access, Priority => 20);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "a finalize hook Error keeps the run's exit code, got" & Run.Code'Image);
         Assert (Event_Follow_Up_Count = 1, "a later finalize hook still runs after an Error");
         Assert
           (Stderr_Contains (Run.Stderr, "a hook at On_Finalize reported an error:"),
            "a finalize hook Error is reported as a warning naming the point");
      end;
   end Test_Finalize_Hook_Error_Warns;

   --  T3 (llr_3_hooks.10): an On_Parse_Error hook reads the failing diagnostic
   --  text, the run's argv and the command name from its context.
   procedure Test_Parse_Error_Hook_Reads_Diagnostic_And_Argv (T : in out Hooks_Test) is
      --@covers llr_3_hooks.10
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Rejection_App;
   begin
      Occ.Reset_Spies;
      Error_Hook_Diagnostic := Empty_String;
      Error_Hook_Argument_Vector := Empty_String;
      Error_Hook_Command_Name := Empty_String;
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Error_Context_Reader_Hook'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
         pragma Unreferenced (Run);
      begin
         Assert
           (Stderr_Contains (As_UTF_8 (Error_Hook_Diagnostic), "unknown option"),
            "the error hook reads the failing diagnostic text, got '" & As_UTF_8 (Error_Hook_Diagnostic) & "'");
         Assert
           (Stderr_Contains (As_UTF_8 (Error_Hook_Argument_Vector), "--bogus"),
            "the error hook reads the run's argv, got '" & As_UTF_8 (Error_Hook_Argument_Vector) & "'");
         Assert
           (Error_Hook_Command_Name = To_String_Type ("app"),
            "the error hook reads the command name, got '" & As_UTF_8 (Error_Hook_Command_Name) & "'");
      end;
   end Test_Parse_Error_Hook_Reads_Diagnostic_And_Argv;

   ---------------------------------------------------------------------------
   --  R2-T: On_Initialize ordering spies (llr_3_hooks.7)
   --
   --  Each spy appends its point to the execution-order log, so one run's log
   --  is the sequence of hook points it reached.
   ---------------------------------------------------------------------------

   procedure Initialize_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("init");
      Result := Hks.Hook_Types.Hook_Continue;
   end Initialize_Order_Hook;

   procedure Pre_Parse_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("pre_parse");
      Result := Hks.Hook_Types.Hook_Continue;
   end Pre_Parse_Order_Hook;

   procedure Post_Parse_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("post_parse");
      Result := Hks.Hook_Types.Hook_Continue;
   end Post_Parse_Order_Hook;

   procedure Parse_Error_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("parse_error");
      Result := Hks.Hook_Types.Hook_Continue;
   end Parse_Error_Order_Hook;

   procedure Not_Found_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("not_found");
      Result := Hks.Hook_Types.Hook_Continue;
   end Not_Found_Order_Hook;

   procedure Validation_Success_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("validated");
      Result := Hks.Hook_Types.Hook_Continue;
   end Validation_Success_Order_Hook;

   procedure Pre_Handler_Order_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Order_Log ("pre_handler");
      Result := Hks.Hook_Types.Hook_Continue;
   end Pre_Handler_Order_Hook;

   --  Number of occurrences of Item in the comma-separated order log.
   function Order_Log_Count (Item : String) return Natural is
   begin
      return Ada.Strings.Fixed.Count ("," & Get_Order_Log & ",", "," & Item & ",");
   end Order_Log_Count;

   --  True when the order log starts with the two entries First, Second.
   function Order_Log_Starts_With (First, Second : String) return Boolean is
      Log    : constant String := Get_Order_Log & ",";
      Prefix : constant String := First & "," & Second & ",";
   begin
      return Log'Length >= Prefix'Length and then Log (Log'First .. Log'First + Prefix'Length - 1) = Prefix;
   end Order_Log_Starts_With;

   procedure Test_On_Initialize_Runs_First_Once_Even_On_Invalid_Line (T : in out Hooks_Test) is
      --@covers llr_3_hooks.7
      pragma Unreferenced (T);
      Sub_Id : Cmd.Command_Id;
      App    : constant Root.Root_Command_Access := New_Sub_App_With_Handler (Sub_Id);

      --  Run App on Line and check the On_Initialize contract on the log;
      --  Then_Point is a hook point the run must reach after initialization
      --  (so the order is observed, not vacuous); Alternative, when not
      --  empty, is accepted in its place.
      procedure Check (Line, Then_Point : String; Alternative : String := ""; Expect_Success : Boolean) is
      begin
         Clear_Order_Log;
         Occ.Reset_Spies;
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
         begin
            Assert
              (Order_Log_Count ("init") = 1,
               "'" & Line & "': On_Initialize runs exactly once, log '" & Get_Order_Log & "'");
            Assert
              (Order_Log_Starts_With ("init", "pre_parse"),
               "'" & Line & "': On_Initialize runs first, before On_Pre_Parse, log '" & Get_Order_Log & "'");
            Assert
              (Order_Log_Count (Then_Point) = 1 or else (Alternative /= "" and then Order_Log_Count (Alternative) = 1),
               "'" & Line & "': the run reaches " & Then_Point & " after On_Initialize, log '" & Get_Order_Log & "'");
            if Expect_Success then
               Assert (Run.Code = 0, "'" & Line & "' is a valid line and exits 0, got" & Run.Code'Image);
            else
               Assert (Run.Code /= 0, "'" & Line & "' is an invalid line and exits non-zero");
               Assert (Occ.No_Handler_Ran, "'" & Line & "': no handler runs on an invalid line");
            end if;
         end;
      end Check;
   begin
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Pre_Handler_Order_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Validation_Success, Validation_Success_Order_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Command_Not_Found, Not_Found_Order_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Parse_Error_Order_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Post_Parse_Order_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Pre_Parse_Order_Hook'Access);
      --  Registered last and at the lowest priority value of all: its first
      --  place in the log comes from the pipeline, not from the registration.
      Root.Register_Global_Hook (App, Hks.On_Initialize, Initialize_Order_Hook'Access, Priority => 1_000);

      --  A valid line: the parse, validation and pre-handler points follow.
      Check ("sub", Then_Point => "pre_handler", Expect_Success => True);
      Assert (Occ.Sub_Ran, "the valid line runs the subcommand handler");
      Assert
        (Order_Log_Count ("post_parse") = 1 and then Order_Log_Count ("validated") = 1,
         "the valid line parses and validates after On_Initialize, log '" & Get_Order_Log & "'");

      --  An empty line still initializes first.
      Check ("", Then_Point => "pre_handler", Expect_Success => True);
      Assert (Occ.Root_Ran, "the empty line runs the root handler");

      --  An unknown option: parsing fails after On_Initialize.
      Check ("--bogus", Then_Point => "parse_error", Expect_Success => False);

      --  An unknown subcommand word: resolution fails after On_Initialize.
      Check ("nosuchcmd", Then_Point => "not_found", Alternative => "parse_error", Expect_Success => False);
   end Test_On_Initialize_Runs_First_Once_Even_On_Invalid_Line;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Hooks_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Hook Point Enumeration tests (FUNC-HOOK-003)
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_Count", Test_Hook_Point_Name_Count'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Initialize", Test_Hook_Point_Name_On_Initialize'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Pre_Parse", Test_Hook_Point_Name_On_Pre_Parse'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Post_Parse", Test_Hook_Point_Name_On_Post_Parse'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Point_Name_On_Validation_Success", Test_Hook_Point_Name_On_Validation_Success'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Point_Name_On_Validation_Failure", Test_Hook_Point_Name_On_Validation_Failure'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Point_Name_On_Command_Not_Found", Test_Hook_Point_Name_On_Command_Not_Found'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Parse_Error", Test_Hook_Point_Name_On_Parse_Error'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Pre_Handler", Test_Hook_Point_Name_On_Pre_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Post_Handler", Test_Hook_Point_Name_On_Post_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_On_Finalize", Test_Hook_Point_Name_On_Finalize'Access));
      S.Add_Test (Caller.Create ("Test_Get_Hook_Point_Count", Test_Get_Hook_Point_Count'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Point_Name_Pipeline_Order", Test_Hook_Point_Name_Pipeline_Order'Access));

      --  Hook Result tests (FUNC-HOOK-004)
      S.Add_Test (Caller.Create ("Test_Hook_Result_Continue", Test_Hook_Result_Continue'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Result_Short_Circuit", Test_Hook_Result_Short_Circuit'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Result_Error", Test_Hook_Result_Error'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Result_Enumerations", Test_Hook_Result_Enumerations'Access));

      --  Hook Context tests (FUNC-HOOK-004)
      S.Add_Test (Caller.Create ("Test_Hook_Context_Empty", Test_Hook_Context_Empty'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Context_Insert_And_Retrieve", Test_Hook_Context_Insert_And_Retrieve'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Context_Equal_By_Key", Test_Hook_Context_Equal_By_Key'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Context_Carries_Non_ASCII_Between_Hooks",
            Test_Hook_Context_Carries_Non_ASCII_Between_Hooks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Error_Text_Keeps_Non_ASCII_Message", Test_Hook_Error_Text_Keeps_Non_ASCII_Message'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Handle_Callback_Text_Non_ASCII", Test_Hook_Handle_Callback_Text_Non_ASCII'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Legacy_Pre_Hook_Callback_Text_Non_ASCII", Test_Legacy_Pre_Hook_Callback_Text_Non_ASCII'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Legacy_Post_Hook_Callback_Text_Non_ASCII", Test_Legacy_Post_Hook_Callback_Text_Non_ASCII'Access));

      --  Hook Registration tests (FUNC-HOOK-007)
      S.Add_Test
        (Caller.Create
           ("Test_Register_Hook_In_Vector_Increments_Count", Test_Register_Hook_In_Vector_Increments_Count'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Register_Global_Hook_In_Vector_Increments_Count",
            Test_Register_Global_Hook_In_Vector_Increments_Count'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Count_Empty_Vector", Test_Hook_Count_Empty_Vector'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Hooks_Same_Point", Test_Multiple_Hooks_Same_Point'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hooks_Different_Points_Counted_Separately", Test_Hooks_Different_Points_Counted_Separately'Access));
      S.Add_Test (Caller.Create ("Test_Is_Global_Hook_Registered_True", Test_Is_Global_Hook_Registered_True'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Is_Global_Hook_Registered_False_For_Per_Command",
            Test_Is_Global_Hook_Registered_False_For_Per_Command'Access));

      --  Deterministic Ordering tests (FUNC-HOOK-007)
      S.Add_Test (Caller.Create ("Test_Hook_Priority_Ordering", Test_Hook_Priority_Ordering'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Registration_Order_Tiebreaking", Test_Hook_Registration_Order_Tiebreaking'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Global_Before_Per_Command_Same_Priority", Test_Global_Before_Per_Command_Same_Priority'Access));

      --  Short-Circuit Semantics tests (FUNC-HOOK-007)
      S.Add_Test (Caller.Create ("Test_Lifecycle_Stops_On_Error", Test_Lifecycle_Stops_On_Error'Access));
      S.Add_Test
        (Caller.Create ("Test_Lifecycle_Stops_On_Short_Circuit", Test_Lifecycle_Stops_On_Short_Circuit'Access));
      S.Add_Test (Caller.Create ("Test_Event_Runs_All_Hooks", Test_Event_Runs_All_Hooks'Access));
      S.Add_Test (Caller.Create ("Test_Guaranteed_Stops_Only_On_Error", Test_Guaranteed_Stops_Only_On_Error'Access));

      --  Global Lifecycle Hooks tests (FUNC-HOOK-006)
      S.Add_Test
        (Caller.Create ("Test_On_Initialize_Descriptor_Category", Test_On_Initialize_Descriptor_Category'Access));
      S.Add_Test (Caller.Create ("Test_On_Finalize_Descriptor_Category", Test_On_Finalize_Descriptor_Category'Access));
      S.Add_Test
        (Caller.Create ("Test_On_Initialize_Descriptor_No_Error", Test_On_Initialize_Descriptor_No_Error'Access));
      S.Add_Test
        (Caller.Create ("Test_On_Finalize_Descriptor_Runs_On_Error", Test_On_Finalize_Descriptor_Runs_On_Error'Access));
      S.Add_Test (Caller.Create ("Test_On_Pre_Parse_Receives_Raw_Args", Test_On_Pre_Parse_Receives_Raw_Args'Access));
      S.Add_Test (Caller.Create ("Test_Error_Points_Are_Event_Category", Test_Error_Points_Are_Event_Category'Access));
      S.Add_Test (Caller.Create ("Test_Lifecycle_Points_Category", Test_Lifecycle_Points_Category'Access));

      --  SPARK Compatibility tests (FUNC-HOOK-005)
      S.Add_Test
        (Caller.Create
           ("Test_Legacy_Global_Entry_Is_Not_Named_Global", Test_Legacy_Global_Entry_Is_Not_Named_Global'Access));
      S.Add_Test (Caller.Create ("Test_Entry_Handle_Selected_By_Kind", Test_Entry_Handle_Selected_By_Kind'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Vector_Is_Formal_Container", Test_Hook_Vector_Is_Formal_Container'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Context_Is_Formal_Container", Test_Hook_Context_Is_Formal_Container'Access));

      --  Backward Compatibility tests
      S.Add_Test (Caller.Create ("Test_Pre_Run_Hook_Subtype_Exists", Test_Pre_Run_Hook_Subtype_Exists'Access));
      S.Add_Test (Caller.Create ("Test_Post_Run_Hook_Subtype_Exists", Test_Post_Run_Hook_Subtype_Exists'Access));

      --  Hook Rejection Exit Status tests (llr_3_hooks.14)
      S.Add_Test (Caller.Create ("Test_Hook_Rejection_On_Initialize", Test_Hook_Rejection_On_Initialize'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Rejection_On_Pre_Parse_Prints_Message", Test_Hook_Rejection_On_Pre_Parse_Prints_Message'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Rejection_On_Post_Parse", Test_Hook_Rejection_On_Post_Parse'Access));
      S.Add_Test
        (Caller.Create ("Test_Hook_Rejection_On_Validation_Success", Test_Hook_Rejection_On_Validation_Success'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Rejection_On_Pre_Handler", Test_Hook_Rejection_On_Pre_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Rejection_On_Post_Handler", Test_Hook_Rejection_On_Post_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Hook_Rejection_Sysexits_Is_78", Test_Hook_Rejection_Sysexits_Is_78'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Rejection_Short_Circuit_No_Message", Test_Hook_Rejection_Short_Circuit_No_Message'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Short_Circuit_Empty_Hook_Message_Prints_Generic",
            Test_Short_Circuit_Empty_Hook_Message_Prints_Generic'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Short_Circuit_Pre_Handler_Proceeds", Test_Hook_Short_Circuit_Pre_Handler_Proceeds'Access));
      S.Add_Test
        (Caller.Create ("Test_Explicit_78_Then_Hook_Still_Exits_78", Test_Explicit_78_Then_Hook_Still_Exits_78'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Explicit_64_Then_Usage_Still_Exits_64", Test_Explicit_64_Then_Usage_Still_Exits_64'Access));
      S.Add_Test
        (Caller.Create ("Test_Style_Switch_Usage_And_Hook_Codes", Test_Style_Switch_Usage_And_Hook_Codes'Access));
      S.Add_Test
        (Caller.Create ("Test_Subcommand_Sysexits_Usage_Exits_64", Test_Subcommand_Sysexits_Usage_Exits_64'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Subcommand_Sysexits_Hook_Rejection_Exits_78",
            Test_Subcommand_Sysexits_Hook_Rejection_Exits_78'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Parse_Hook_Rejection_Uses_Root_Code", Test_Pre_Parse_Hook_Rejection_Uses_Root_Code'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Sysexits_Subcommand_Plain_Usage_Exits_2",
            Test_Root_Sysexits_Subcommand_Plain_Usage_Exits_2'Access));

      --  W2-RA remediation tests (C1, C4, C8, C9, C11)
      S.Add_Test (Caller.Create ("Test_Hook_Context_Shared_Per_Point", Test_Hook_Context_Shared_Per_Point'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Context_Discarded_Between_Points", Test_Hook_Context_Discarded_Between_Points'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Legacy_And_Named_Hooks_Compose_By_Priority", Test_Legacy_And_Named_Hooks_Compose_By_Priority'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Named_Short_Circuit_Stops_Merged_Chain", Test_Named_Short_Circuit_Stops_Merged_Chain'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Priorities_Stable", Test_Mixed_Priorities_Stable'Access));
      S.Add_Test (Caller.Create ("Test_Legacy_Pre_Hook_Raise_Fails_Run", Test_Legacy_Pre_Hook_Raise_Fails_Run'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raising_Hook_Keeps_Exit_Code_Set_Before", Test_Raising_Hook_Keeps_Exit_Code_Set_Before'Access));
      S.Add_Test
        (Caller.Create ("Test_Named_Hook_Raise_Is_Callback_Error", Test_Named_Hook_Raise_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raising_Hook_Does_Not_Leak_Error_State", Test_Raising_Hook_Does_Not_Leak_Error_State'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hook_Error_Without_Message_Rejects_Run", Test_Hook_Error_Without_Message_Rejects_Run'Access));
      S.Add_Test (Caller.Create ("Test_Subcommand_On_Initialize_Scope", Test_Subcommand_On_Initialize_Scope'Access));
      --  Caution: hangs (and overflows) on the unfixed numeric priority
      --  scan; kept last so the faster W2-RA tests still report first.
      S.Add_Test
        (Caller.Create
           ("Test_Natural_Last_Priority_Does_Not_Overflow", Test_Natural_Last_Priority_Does_Not_Overflow'Access));

      --  W2-RA2 remediation tests (Q11 / A8, T3 + T5)
      S.Add_Test
        (Caller.Create
           ("Test_Short_Circuit_Pre_Parse_Prints_Generic", Test_Short_Circuit_Pre_Parse_Prints_Generic'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Short_Circuit_Post_Parse_Prints_Hook_Message",
            Test_Short_Circuit_Post_Parse_Prints_Hook_Message'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Short_Circuit_Validation_Success_Prints_Generic",
            Test_Short_Circuit_Validation_Success_Prints_Generic'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Public_Registration_Capacity_Contracts", Test_Public_Registration_Capacity_Contracts'Access));
      S.Add_Test
        (Caller.Create ("Test_Event_Hook_Error_Warns_And_Continues", Test_Event_Hook_Error_Warns_And_Continues'Access));
      S.Add_Test (Caller.Create ("Test_Finalize_Hook_Error_Warns", Test_Finalize_Hook_Error_Warns'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Legacy_Pre_Exit_Request_Short_Circuits", Test_Legacy_Pre_Exit_Request_Short_Circuits'Access));
      S.Add_Test
        (Caller.Create ("Test_On_Initialize_Rejection_Names_Point", Test_On_Initialize_Rejection_Names_Point'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Event_Error_Without_Message_Warns_With_Point",
            Test_Event_Error_Without_Message_Warns_With_Point'Access));
      S.Add_Test (Caller.Create ("Test_Event_Errors_Run_Every_Hook", Test_Event_Errors_Run_Every_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Validation_Failure_Event_Warns_With_Point", Test_Validation_Failure_Event_Warns_With_Point'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Global_Registration_Needs_Point_And_Unscoped",
            Test_Global_Registration_Needs_Point_And_Unscoped'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Parse_Error_Hook_Reads_Diagnostic_And_Argv", Test_Parse_Error_Hook_Reads_Diagnostic_And_Argv'Access));

      --  R2-T (A37): On_Initialize ordering on valid, empty and invalid lines
      S.Add_Test
        (Caller.Create
           ("Test_On_Initialize_Runs_First_Once_Even_On_Invalid_Line",
            Test_On_Initialize_Runs_First_Once_Even_On_Invalid_Line'Access));

      return S;
   end Suite;

end Aclida_CLI_Hooks_Tests;
