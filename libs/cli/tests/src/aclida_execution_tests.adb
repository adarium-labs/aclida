-------------------------------------------------------------------------------
--  Aclida_Execution_Tests - Unit Tests for Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-008) @relation(FUNC-VAL-009)

with AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Strings.Unbounded;
with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.Types.Constrained.Integers;

package body Aclida_Execution_Tests is

   use AUnit.Assertions;

   package UB renames Ada.Strings.Unbounded;

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Ctx renames Aclida.CLI.Context;
   package Exec renames Aclida.CLI.Execution;

   use type Args.Argument_Access;
   use type Cmd.Command_Id_Extended;
   use type Ctx.Execution_Phase;
   use type Exec.Execution_Status;
   use type Exec.Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Test State Tracking
   ---------------------------------------------------------------------------

   --  Global state for tracking execution order in tests
   Execution_Log : UB.Unbounded_String;

   procedure Clear_Log is
   begin
      Execution_Log := UB.Null_Unbounded_String;
   end Clear_Log;

   procedure Append_Log (Msg : String) is
   begin
      if UB.Length (Execution_Log) > 0 then
         UB.Append (Execution_Log, ",");
      end if;
      UB.Append (Execution_Log, Msg);
   end Append_Log;

   function Get_Log return String is
   begin
      return UB.To_String (Execution_Log);
   end Get_Log;

   ---------------------------------------------------------------------------
   --  Test Handlers
   ---------------------------------------------------------------------------

   procedure Simple_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler");
   end Simple_Handler;

   procedure Modify_Context_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Metadata (Context, To_String_Type ("handler_ran"), To_String_Type ("true"));
      Append_Log ("handler");
   end Modify_Context_Handler;

   procedure Error_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Handler error"));
      Append_Log ("handler_error");
   end Error_Handler;

   procedure Exit_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Request_Exit (Context, 42);
      Append_Log ("handler_exit");
   end Exit_Handler;

   ---------------------------------------------------------------------------
   --  Test Hooks
   ---------------------------------------------------------------------------

   procedure Pre_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre1");
   end Pre_Hook_1;

   procedure Pre_Hook_2 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre2");
   end Pre_Hook_2;

   procedure Pre_Hook_Global (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre_global");
   end Pre_Hook_Global;

   procedure Pre_Hook_Abort (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Pre-hook abort"));
      Append_Log ("pre_abort");
   end Pre_Hook_Abort;

   procedure Post_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post1");
   end Post_Hook_1;

   procedure Post_Hook_2 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post2");
   end Post_Hook_2;

   procedure Post_Hook_Global (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post_global");
   end Post_Hook_Global;

   procedure Post_Hook_Error (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Post-hook error"));
      Append_Log ("post_error");
   end Post_Hook_Error;

   ---------------------------------------------------------------------------
   --  Test Middleware
   ---------------------------------------------------------------------------

   procedure Middleware_Log (Context : in out Ctx.Execution_Context; Next : Exec.Next_Procedure) is
   begin
      Append_Log ("mw_before");
      Next (Context);
      Append_Log ("mw_after");
   end Middleware_Log;

   procedure Middleware_A (Context : in out Ctx.Execution_Context; Next : Exec.Next_Procedure) is
   begin
      Append_Log ("mw_a_before");
      Next (Context);
      Append_Log ("mw_a_after");
   end Middleware_A;

   procedure Middleware_B (Context : in out Ctx.Execution_Context; Next : Exec.Next_Procedure) is
   begin
      Append_Log ("mw_b_before");
      Next (Context);
      Append_Log ("mw_b_after");
   end Middleware_B;

   procedure Middleware_Global (Context : in out Ctx.Execution_Context; Next : Exec.Next_Procedure) is
   begin
      Append_Log ("mw_global_before");
      Next (Context);
      Append_Log ("mw_global_after");
   end Middleware_Global;

   procedure Middleware_Error (Context : in out Ctx.Execution_Context; Next : Exec.Next_Procedure) is
      pragma Unreferenced (Next);
   begin
      Ctx.Set_Error (Context, To_String_Type ("Middleware error"));
      Append_Log ("mw_error");
   end Middleware_Error;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Create a test registry with one command
   function Create_Test_Registry return Cmd.Command_Registry is
      Registry : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Cmd : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("test"), To_String_Type ("Test app"));
      Root_Id  : Cmd.Command_Id;
   begin
      Cmd.Add_Command (Registry, Root_Cmd, Root_Id);
      return Registry;
   end Create_Test_Registry;

   --  Create context for command ID 1
   function Create_Test_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      return Ctx.Create_Context (1, Path);
   end Create_Test_Context;

   ---------------------------------------------------------------------------
   --  Test Cases - Context Creation
   ---------------------------------------------------------------------------

   procedure Test_Create_Empty_Context (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Ctx.Create_Context;
   begin
      Assert (Ctx.Get_Command_Id (Context) = Cmd.No_Command, "Empty context should have no command");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Not_Started, "Empty context should be in not started phase");
      Assert (not Ctx.Has_Command (Context), "Empty context should not have command");
      Assert (not Ctx.Should_Exit (Context), "Empty context should not request exit");
      Assert (Ctx.Get_Exit_Code (Context) = 0, "Empty context exit code should be 0");
   end Test_Create_Empty_Context;

   procedure Test_Create_Context_With_Command (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Create_Test_Context;
   begin
      Assert (Ctx.Has_Command (Context), "Context should have command");
      Assert (Ctx.Get_Command_Id (Context) = Cmd.Command_Id_Extended (1), "Command ID should be 1");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Not_Started, "Context should be in not started phase");
   end Test_Create_Context_With_Command;

   procedure Test_Context_State_Accessors (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Test set/get phase
      Ctx.Set_Phase (Context, Ctx.Phase_Handler);
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Handler, "Phase should be Handler");

      --  Test error state
      Ctx.Set_Error (Context, To_String_Type ("Test error"));
      Assert (Ctx.Has_Error (Context), "Should have error");
      Assert (Ctx.Get_Error_Message (Context) = "Test error", "Error message should match");
      Assert (Ctx.Should_Exit (Context), "Should request exit on error");

      --  Test clear error
      Ctx.Clear_Error (Context);
      Assert (not Ctx.Has_Error (Context), "Error should be cleared");

      --  Test request exit
      Ctx.Request_Exit (Context, 42);
      Assert (Ctx.Should_Exit (Context), "Should request exit");
      Assert (Ctx.Get_Exit_Code (Context) = 42, "Exit code should be 42");
   end Test_Context_State_Accessors;

   procedure Test_Context_Command_Name (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Initially empty
      Assert (Ctx.Get_Command_Name (Context) = "", "Initial command name should be empty");

      --  Test set/get command name
      Ctx.Set_Command_Name (Context, To_String_Type ("test-command"));
      Assert (Ctx.Get_Command_Name (Context) = "test-command", "Command name should be 'test-command'");

      --  Test update
      Ctx.Set_Command_Name (Context, To_String_Type ("new-command"));
      Assert (Ctx.Get_Command_Name (Context) = "new-command", "Command name should be updated to 'new-command'");
   end Test_Context_Command_Name;

   procedure Test_Set_Exit_Code (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Initially zero
      Assert (Ctx.Get_Exit_Code (Context) = 0, "Initial exit code should be 0");

      --  Test set exit code without requesting exit
      Ctx.Set_Exit_Code (Context, 5);
      Assert (Ctx.Get_Exit_Code (Context) = 5, "Exit code should be 5");
      Assert (not Ctx.Should_Exit (Context), "Set_Exit_Code should not set Should_Exit");

      --  Test negative exit code
      Ctx.Set_Exit_Code (Context, -1);
      Assert (Ctx.Get_Exit_Code (Context) = -1, "Exit code should allow negative values");
   end Test_Set_Exit_Code;

   ---------------------------------------------------------------------------
   --  Test Cases - Argument Access
   ---------------------------------------------------------------------------

   procedure Test_Argument_By_Name (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Ctx.Argument_Result;
   begin
      Ctx.Add_Argument (Context, To_String_Type ("file"), To_String_Type ("test.txt"), 1);
      Ctx.Add_Argument (Context, To_String_Type ("output"), To_String_Type ("out.txt"), 2);

      Assert (Ctx.Argument_Count (Context) = 2, "Should have 2 arguments");

      Result := Ctx.Get_Argument (Context, To_String_Type ("file"));
      Assert (Ctx.Has_Value (Result), "Should find 'file' argument");
      Assert (Ctx.Get_Value (Result) = "test.txt", "Value should be 'test.txt'");

      Result := Ctx.Get_Argument (Context, To_String_Type ("output"));
      Assert (Ctx.Has_Value (Result), "Should find 'output' argument");
      Assert (Ctx.Get_Value (Result) = "out.txt", "Value should be 'out.txt'");
   end Test_Argument_By_Name;

   procedure Test_Argument_By_Index (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Ctx.Argument_Result;
   begin
      Ctx.Add_Argument (Context, To_String_Type ("first"), To_String_Type ("value1"), 1);
      Ctx.Add_Argument (Context, To_String_Type ("second"), To_String_Type ("value2"), 2);

      Result := Ctx.Get_Argument (Context, 1);
      Assert (Ctx.Has_Value (Result), "Should find argument at index 1");
      Assert (Ctx.Get_Value (Result) = "value1", "Value should be 'value1'");

      Result := Ctx.Get_Argument (Context, 2);
      Assert (Ctx.Has_Value (Result), "Should find argument at index 2");
      Assert (Ctx.Get_Value (Result) = "value2", "Value should be 'value2'");
   end Test_Argument_By_Index;

   procedure Test_Argument_Not_Found (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Ctx.Argument_Result;
   begin
      Result := Ctx.Get_Argument (Context, To_String_Type ("nonexistent"));
      Assert (not Ctx.Has_Value (Result), "Should not find nonexistent argument");
   end Test_Argument_Not_Found;

   procedure Test_Argument_With_Default (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Add_Argument (Context, To_String_Type ("exists"), To_String_Type ("found"), 1);

      declare
         V : constant String := Ctx.Get_Argument_Or (Context, To_String_Type ("exists"), To_String_Type ("default"));
      begin
         Assert (V = "found", "Should return found value");
      end;

      declare
         V : constant String := Ctx.Get_Argument_Or (Context, To_String_Type ("missing"), To_String_Type ("default"));
      begin
         Assert (V = "default", "Should return default value");
      end;
   end Test_Argument_With_Default;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Access
   ---------------------------------------------------------------------------

   procedure Test_Option_Access (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      Test_Opt := Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output file"));
      Opt.Add_Value (Test_Opt, To_String_Type ("result.txt"));
      Ctx.Add_Option (Context, Test_Opt);

      Assert (Ctx.Option_Count (Context) = 1, "Should have 1 option");

      Result := Ctx.Get_Option (Context, To_String_Type ("output"));
      Assert (Ctx.Has_Value (Result), "Should find 'output' option");
      Assert (Ctx.Get_Value (Result) = "result.txt", "Value should match");

      --  Test short name lookup
      Result := Ctx.Get_Option (Context, To_String_Type ("o"));
      Assert (Ctx.Has_Value (Result), "Should find option by short name");
   end Test_Option_Access;

   procedure Test_Flag_Access (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Flag    : Opt.Extended_Option;
   begin
      Flag := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose mode"));
      Opt.Set_Present (Flag);
      Ctx.Add_Option (Context, Flag);

      Assert (Ctx.Get_Flag (Context, To_String_Type ("verbose")) = True, "Verbose flag should be true");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("v")) = True, "Short flag lookup should work");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("nonexistent")) = False, "Nonexistent flag should be false");
   end Test_Flag_Access;

   procedure Test_Short_Flag_Lookup_By_Long_Name (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Flag    : Opt.Extended_Option;
   begin
      --  Create a flag with both short 'd' and long "debug" names
      Flag := Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Enable debug mode"));
      Opt.Set_Present (Flag);
      Ctx.Add_Option (Context, Flag);

      --  Lookup by long name should work
      Assert
        (Ctx.Get_Flag (Context, To_String_Type ("debug")) = True,
         "Flag lookup by long name 'debug' should return true");
   end Test_Short_Flag_Lookup_By_Long_Name;

   procedure Test_Short_Flag_Lookup_By_Char (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Flag    : Opt.Extended_Option;
   begin
      --  Create a flag with both short 'd' and long "debug" names
      Flag := Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Enable debug mode"));
      Opt.Set_Present (Flag);
      Ctx.Add_Option (Context, Flag);

      --  Lookup by single character short name should work
      Assert (Ctx.Get_Flag (Context, To_String_Type ("d")) = True, "Flag lookup by short name 'd' should return true");
   end Test_Short_Flag_Lookup_By_Char;

   procedure Test_Flag_Long_Name_Only (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Flag    : Opt.Extended_Option;
   begin
      --  Create a flag with only a long name (no short name)
      Flag := Opt.Make_Flag (Opt.No_Short, To_String_Type ("config-file"), To_String_Type ("Configuration file"));
      Opt.Set_Present (Flag);
      Ctx.Add_Option (Context, Flag);

      --  Lookup by long name should work
      Assert
        (Ctx.Get_Flag (Context, To_String_Type ("config-file")) = True, "Flag with only long name should be found");

      --  Lookup by non-existent short name should not work
      Assert (Ctx.Get_Flag (Context, To_String_Type ("c")) = False, "Non-existent short name should return false");
   end Test_Flag_Long_Name_Only;

   procedure Test_Multiple_Flags_Short_Long (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context      : Ctx.Execution_Context := Create_Test_Context;
      Debug_Flag   : Opt.Extended_Option;
      Verbose_Flag : Opt.Extended_Option;
      Force_Flag   : Opt.Extended_Option;
      Quiet_Flag   : Opt.Extended_Option;
   begin
      --  Create multiple flags with different short/long combinations
      Debug_Flag := Opt.Make_Flag ('d', To_String_Type ("debug"), To_String_Type ("Debug mode"));
      Verbose_Flag := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose mode"));
      Force_Flag := Opt.Make_Flag ('f', To_String_Type ("force"), To_String_Type ("Force operation"));
      Quiet_Flag := Opt.Make_Flag ('q', To_String_Type ("quiet"), To_String_Type ("Quiet mode"));

      --  Set some flags as present
      Opt.Set_Present (Debug_Flag);
      Opt.Set_Present (Verbose_Flag);
      --  Force and Quiet are NOT set

      Ctx.Add_Option (Context, Debug_Flag);
      Ctx.Add_Option (Context, Verbose_Flag);
      Ctx.Add_Option (Context, Force_Flag);
      Ctx.Add_Option (Context, Quiet_Flag);

      --  Test lookups by long name
      Assert (Ctx.Get_Flag (Context, To_String_Type ("debug")) = True, "Debug flag by long name should be true");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("verbose")) = True, "Verbose flag by long name should be true");
      Assert
        (Ctx.Get_Flag (Context, To_String_Type ("force")) = False, "Force flag by long name should be false (not set)");
      Assert
        (Ctx.Get_Flag (Context, To_String_Type ("quiet")) = False, "Quiet flag by long name should be false (not set)");

      --  Test lookups by short name
      Assert (Ctx.Get_Flag (Context, To_String_Type ("d")) = True, "Debug flag by short name 'd' should be true");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("v")) = True, "Verbose flag by short name 'v' should be true");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("f")) = False, "Force flag by short name 'f' should be false");
      Assert (Ctx.Get_Flag (Context, To_String_Type ("q")) = False, "Quiet flag by short name 'q' should be false");
   end Test_Multiple_Flags_Short_Long;

   procedure Test_Option_Not_Found (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Ctx.Option_Result;
   begin
      Result := Ctx.Get_Option (Context, To_String_Type ("nonexistent"));
      Assert (not Ctx.Has_Value (Result), "Should not find nonexistent option");
   end Test_Option_Not_Found;

   procedure Test_Option_With_Default (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Test_Opt : Opt.Extended_Option;
   begin
      Test_Opt := Opt.Make_Option ('c', To_String_Type ("config"), To_String_Type ("Config file"));
      Opt.Add_Value (Test_Opt, To_String_Type ("app.conf"));
      Ctx.Add_Option (Context, Test_Opt);

      declare
         V : constant String := Ctx.Get_Option_Or (Context, To_String_Type ("config"), To_String_Type ("default.conf"));
      begin
         Assert (V = "app.conf", "Should return option value");
      end;

      declare
         V : constant String :=
           Ctx.Get_Option_Or (Context, To_String_Type ("missing"), To_String_Type ("default.conf"));
      begin
         Assert (V = "default.conf", "Should return default value");
      end;
   end Test_Option_With_Default;

   procedure Test_Multi_Value_Option (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context   : Ctx.Execution_Context := Create_Test_Context;
      Multi_Opt : Opt.Extended_Option;
      Values    : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Multi_Opt := Opt.Make_Multi_Option ('f', To_String_Type ("file"), To_String_Type ("Input files"));
      Opt.Add_Value (Multi_Opt, To_String_Type ("file1.txt"));
      Opt.Add_Value (Multi_Opt, To_String_Type ("file2.txt"));
      Opt.Add_Value (Multi_Opt, To_String_Type ("file3.txt"));
      Ctx.Add_Option (Context, Multi_Opt);

      Values := Ctx.Get_Option_Values (Context, To_String_Type ("file"));
      Assert (Natural (Opt.Value_Vectors.Length (Values)) = 3, "Should have 3 values");
   end Test_Multi_Value_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Typed Argument Access
   ---------------------------------------------------------------------------

   --  Typed integer package for tests
   type Test_Port is range 0 .. 65_535;
   package Test_Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Test_Port);

   procedure Test_Typed_Arg_Access (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;

      --  Create a typed option
      Port_Opt : constant Args.Argument_Access :=
        Test_Port_Options.Create_Option
          (Long_Name   => To_String_Type ("port"),
           Short_Name  => 'p',
           Description => To_String_Type ("Port number"),
           Default     => 8080);

      Retrieved : Args.Argument_Access;
   begin
      --  Add typed argument reference to context
      Ctx.Add_Typed_Arg_Ref (Context, To_String_Type ("port"), Port_Opt);

      --  Retrieve it
      Retrieved := Ctx.Get_Argument_Ref (Context, To_String_Type ("port"));

      Assert (Retrieved /= null, "Should retrieve typed arg reference");
      Assert (Retrieved = Port_Opt, "Should be the same reference");

      --  Verify we can get the typed value (default)
      Assert (Test_Port_Options.Has_Value (Retrieved), "Should have value (default)");
      Assert (Test_Port_Options.Get_Value (Retrieved) = 8080, "Default value should be 8080");
   end Test_Typed_Arg_Access;

   procedure Test_Typed_Arg_Default_Value (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;

      --  Create a typed option with default
      Port_Opt : constant Args.Argument_Access :=
        Test_Port_Options.Create_Option
          (Long_Name   => To_String_Type ("port"),
           Short_Name  => 'p',
           Description => To_String_Type ("Port number"),
           Default     => 3000);

      Port_Value : Test_Port;
   begin
      --  Add to context (simulating what Run() does for unparsed options)
      Ctx.Add_Typed_Arg_Ref (Context, To_String_Type ("port"), Port_Opt);

      --  Get value through typed accessor - should return default
      Port_Value := Test_Port_Options.Get_Value (Ctx.Get_Argument_Ref (Context, To_String_Type ("port")));

      Assert (Port_Value = 3000, "Should get default value 3000");
   end Test_Typed_Arg_Default_Value;

   procedure Test_Has_Typed_Arg (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;

      Port_Opt : constant Args.Argument_Access :=
        Test_Port_Options.Create_Option
          (Long_Name   => To_String_Type ("port"),
           Short_Name  => 'p',
           Description => To_String_Type ("Port number"),
           Default     => 8080);
   begin
      --  Initially should not have it
      Assert (not Ctx.Has_Typed_Arg (Context, To_String_Type ("port")), "Should not have 'port' initially");

      --  Add it
      Ctx.Add_Typed_Arg_Ref (Context, To_String_Type ("port"), Port_Opt);

      --  Now should have it
      Assert (Ctx.Has_Typed_Arg (Context, To_String_Type ("port")), "Should have 'port' after adding");

      --  Case-insensitive lookup
      Assert (Ctx.Has_Typed_Arg (Context, To_String_Type ("PORT")), "Should find 'PORT' (case-insensitive)");
   end Test_Has_Typed_Arg;

   procedure Test_Typed_Arg_Not_Found (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context   : Ctx.Execution_Context := Create_Test_Context;
      Retrieved : Args.Argument_Access;
   begin
      --  Try to get non-existent typed arg
      Retrieved := Ctx.Get_Argument_Ref (Context, To_String_Type ("nonexistent"));

      Assert (Retrieved = null, "Should return null for non-existent arg");
   end Test_Typed_Arg_Not_Found;

   ---------------------------------------------------------------------------
   --  Test Cases - Metadata
   ---------------------------------------------------------------------------

   procedure Test_Metadata_Access (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Metadata (Context, To_String_Type ("version"), To_String_Type ("1.0.0"));
      Ctx.Set_Metadata (Context, To_String_Type ("author"), To_String_Type ("Test"));

      Assert (Ctx.Has_Metadata (Context, To_String_Type ("version")), "Should have 'version' metadata");
      Assert (Ctx.Get_Metadata (Context, To_String_Type ("version")) = "1.0.0", "Version should be '1.0.0'");
      Assert (Ctx.Get_Metadata (Context, To_String_Type ("author")) = "Test", "Author should be 'Test'");
      Assert (not Ctx.Has_Metadata (Context, To_String_Type ("missing")), "Should not have 'missing' metadata");
   end Test_Metadata_Access;

   procedure Test_Metadata_Update (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Metadata (Context, To_String_Type ("key"), To_String_Type ("value1"));
      Assert (Ctx.Get_Metadata (Context, To_String_Type ("key")) = "value1", "Initial value");

      Ctx.Set_Metadata (Context, To_String_Type ("key"), To_String_Type ("value2"));
      Assert (Ctx.Get_Metadata (Context, To_String_Type ("key")) = "value2", "Updated value");
   end Test_Metadata_Update;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   procedure Test_Create_Engine (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine : constant Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Assert (Exec.Handler_Count (Engine) = 0, "Should have 0 handlers");
      Assert (Exec.Pre_Hook_Count (Engine) = 0, "Should have 0 pre-hooks");
      Assert (Exec.Post_Hook_Count (Engine) = 0, "Should have 0 post-hooks");
      Assert (Exec.Middleware_Count (Engine) = 0, "Should have 0 middleware");
   end Test_Create_Engine;

   procedure Test_Attach_Handler (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);

      Assert (Exec.Handler_Count (Engine) = 1, "Should have 1 handler");
      Assert (Exec.Has_Handler (Engine, 1), "Should have handler for command 1");
      Assert (Exec.Get_Handler (Engine, 1) = Simple_Handler'Access, "Handler should match");
   end Test_Attach_Handler;

   procedure Test_Handler_Replacement (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Assert (Exec.Get_Handler (Engine, 1) = Simple_Handler'Access, "First handler should be Simple_Handler");

      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Assert (Exec.Get_Handler (Engine, 1) = Error_Handler'Access, "Handler should be replaced");
      Assert (Exec.Handler_Count (Engine) = 1, "Count should still be 1");
   end Test_Handler_Replacement;

   procedure Test_Has_Handler (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Assert (not Exec.Has_Handler (Engine, 1), "Should not have handler initially");

      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Assert (Exec.Has_Handler (Engine, 1), "Should have handler after attach");
      Assert (not Exec.Has_Handler (Engine, 2), "Should not have handler for other cmd");
   end Test_Has_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Execution
   ---------------------------------------------------------------------------

   procedure Test_Handler_Execution (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler", "Handler should have run");
   end Test_Handler_Execution;

   procedure Test_Handler_Modifies_Context (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Modify_Context_Handler'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Ctx.Has_Metadata (Context, To_String_Type ("handler_ran")), "Handler should have set metadata");
      Assert (Ctx.Get_Metadata (Context, To_String_Type ("handler_ran")) = "true", "Metadata value should be 'true'");
   end Test_Handler_Modifies_Context;

   procedure Test_Execution_No_Handler (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Result := Exec.Execute_Command (Engine, Context);
      Assert (Result.Status = Exec.Exec_No_Handler, "Should return no handler error");
   end Test_Execution_No_Handler;

   procedure Test_Handler_Error (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error");
      Assert (Get_Log = "handler_error", "Error handler should have run");
   end Test_Handler_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Pre-Run Hooks
   ---------------------------------------------------------------------------

   procedure Test_Pre_Hook_Execution (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,handler", "Pre-hook should run before handler");
   end Test_Pre_Hook_Execution;

   procedure Test_Pre_Hook_Order (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Lower priority runs first
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_2'Access, Priority => 200);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,pre2,handler", "Hooks should run in priority order");
   end Test_Pre_Hook_Order;

   procedure Test_Global_Pre_Hook (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre_global,handler", "Global pre-hook should run");
   end Test_Global_Pre_Hook;

   procedure Test_Pre_Hook_Abort (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_Abort'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Pre_Hook_Error, "Should return pre-hook error");
      Assert (Get_Log = "pre_abort", "Only abort hook should run");
   end Test_Pre_Hook_Abort;

   ---------------------------------------------------------------------------
   --  Test Cases - Post-Run Hooks
   ---------------------------------------------------------------------------

   procedure Test_Post_Hook_Execution (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post1", "Post-hook should run after handler");
   end Test_Post_Hook_Execution;

   procedure Test_Post_Hook_Order (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_2'Access, Priority => 200);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post1,post2", "Post-hooks should run in priority order");
   end Test_Post_Hook_Order;

   procedure Test_Global_Post_Hook (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post_global", "Global post-hook should run");
   end Test_Global_Post_Hook;

   procedure Test_Post_Hook_After_Error (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Exec.Execute_Command (Engine, Context);

      --  Post-hook should still run after handler error (for cleanup)
      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error");
      Assert (Get_Log = "handler_error,post1", "Post-hook should run even after error");
   end Test_Post_Hook_After_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Execution Order
   ---------------------------------------------------------------------------

   procedure Test_Full_Hook_Order (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,handler,post1", "Order: pre -> handler -> post");
   end Test_Full_Hook_Order;

   procedure Test_Mixed_Hook_Order (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Global hooks
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access, Priority => 50);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access, Priority => 50);
      --  Command-specific hooks
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);

      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre_global,pre1,handler,post_global,post1", "Mixed hooks should run in correct order");
   end Test_Mixed_Hook_Order;

   ---------------------------------------------------------------------------
   --  Test Cases - Middleware
   ---------------------------------------------------------------------------

   procedure Test_Single_Middleware (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_before,handler,mw_after", "Middleware should wrap handler");
   end Test_Single_Middleware;

   procedure Test_Middleware_Chain (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Priority 100 runs first (outermost)
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      --  Priority 200 runs second (inner)
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 200);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  A wraps B wraps handler
      Assert
        (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Middleware chain should nest correctly");
   end Test_Middleware_Chain;

   procedure Test_Middleware_Wrapping (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  Pre-hooks run before middleware chain
      Assert (Get_Log = "pre1,mw_before,handler,mw_after,post1", "Full execution order should be correct");
   end Test_Middleware_Wrapping;

   procedure Test_Global_Middleware (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Middleware (Engine, Middleware_Global'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_global_before,handler,mw_global_after", "Global middleware should wrap");
   end Test_Global_Middleware;

   procedure Test_Middleware_Error (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error");
      Assert (Get_Log = "mw_error", "Middleware error should stop chain");
   end Test_Middleware_Error;

   procedure Test_Middleware_Priority (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Add in reverse priority order to verify sorting
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 50);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 25);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  Lower priority = outermost (runs first/last)
      Assert (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Priority should determine order");
   end Test_Middleware_Priority;

   ---------------------------------------------------------------------------
   --  Test Cases - Error Propagation
   ---------------------------------------------------------------------------

   procedure Test_Error_From_Handler (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error status");
      Assert (Result.Exit_Code /= 0, "Exit code should be non-zero");
   end Test_Error_From_Handler;

   procedure Test_Error_From_Middleware (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error status");
   end Test_Error_From_Middleware;

   procedure Test_Error_From_Post_Hook (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_Error'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Result.Status = Exec.Exec_Post_Hook_Error, "Should return post-hook error status");
      Assert (Get_Log = "handler,post_error", "Handler should run before post-hook error");
   end Test_Error_From_Post_Hook;

   ---------------------------------------------------------------------------
   --  Test Cases - Integration
   ---------------------------------------------------------------------------

   procedure Test_Full_Execution_Flow (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Setup full execution chain
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access, Priority => 10);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access, Priority => 10);

      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Full execution should succeed");
      Assert
        (Get_Log = "pre_global,pre1,mw_a_before,handler,mw_a_after,post_global,post1",
         "Full execution order should be correct");
   end Test_Full_Execution_Flow;

   procedure Test_Execution_Phases (T : in out Execution_Test) is
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Result := Exec.Execute_Command (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Completed, "Final phase should be Completed");
   end Test_Execution_Phases;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Execution_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Context creation tests
      S.Add_Test (Caller.Create ("Test_Create_Empty_Context", Test_Create_Empty_Context'Access));
      S.Add_Test (Caller.Create ("Test_Create_Context_With_Command", Test_Create_Context_With_Command'Access));
      S.Add_Test (Caller.Create ("Test_Context_State_Accessors", Test_Context_State_Accessors'Access));
      S.Add_Test (Caller.Create ("Test_Context_Command_Name", Test_Context_Command_Name'Access));
      S.Add_Test (Caller.Create ("Test_Set_Exit_Code", Test_Set_Exit_Code'Access));

      --  Argument access tests
      S.Add_Test (Caller.Create ("Test_Argument_By_Name", Test_Argument_By_Name'Access));
      S.Add_Test (Caller.Create ("Test_Argument_By_Index", Test_Argument_By_Index'Access));
      S.Add_Test (Caller.Create ("Test_Argument_Not_Found", Test_Argument_Not_Found'Access));
      S.Add_Test (Caller.Create ("Test_Argument_With_Default", Test_Argument_With_Default'Access));

      --  Option access tests
      S.Add_Test (Caller.Create ("Test_Option_Access", Test_Option_Access'Access));
      S.Add_Test (Caller.Create ("Test_Flag_Access", Test_Flag_Access'Access));
      S.Add_Test (Caller.Create ("Test_Short_Flag_Lookup_By_Long_Name", Test_Short_Flag_Lookup_By_Long_Name'Access));
      S.Add_Test (Caller.Create ("Test_Short_Flag_Lookup_By_Char", Test_Short_Flag_Lookup_By_Char'Access));
      S.Add_Test (Caller.Create ("Test_Flag_Long_Name_Only", Test_Flag_Long_Name_Only'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Flags_Short_Long", Test_Multiple_Flags_Short_Long'Access));
      S.Add_Test (Caller.Create ("Test_Option_Not_Found", Test_Option_Not_Found'Access));
      S.Add_Test (Caller.Create ("Test_Option_With_Default", Test_Option_With_Default'Access));
      S.Add_Test (Caller.Create ("Test_Multi_Value_Option", Test_Multi_Value_Option'Access));

      --  Typed argument access tests
      S.Add_Test (Caller.Create ("Test_Typed_Arg_Access", Test_Typed_Arg_Access'Access));
      S.Add_Test (Caller.Create ("Test_Typed_Arg_Default_Value", Test_Typed_Arg_Default_Value'Access));
      S.Add_Test (Caller.Create ("Test_Has_Typed_Arg", Test_Has_Typed_Arg'Access));
      S.Add_Test (Caller.Create ("Test_Typed_Arg_Not_Found", Test_Typed_Arg_Not_Found'Access));

      --  Metadata tests
      S.Add_Test (Caller.Create ("Test_Metadata_Access", Test_Metadata_Access'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Update", Test_Metadata_Update'Access));

      --  Handler registration tests
      S.Add_Test (Caller.Create ("Test_Create_Engine", Test_Create_Engine'Access));
      S.Add_Test (Caller.Create ("Test_Attach_Handler", Test_Attach_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Replacement", Test_Handler_Replacement'Access));
      S.Add_Test (Caller.Create ("Test_Has_Handler", Test_Has_Handler'Access));

      --  Handler execution tests
      S.Add_Test (Caller.Create ("Test_Handler_Execution", Test_Handler_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Modifies_Context", Test_Handler_Modifies_Context'Access));
      S.Add_Test (Caller.Create ("Test_Execution_No_Handler", Test_Execution_No_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Error", Test_Handler_Error'Access));

      --  Pre-hook tests
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Execution", Test_Pre_Hook_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Order", Test_Pre_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Global_Pre_Hook", Test_Global_Pre_Hook'Access));
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Abort", Test_Pre_Hook_Abort'Access));

      --  Post-hook tests
      S.Add_Test (Caller.Create ("Test_Post_Hook_Execution", Test_Post_Hook_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Post_Hook_Order", Test_Post_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Global_Post_Hook", Test_Global_Post_Hook'Access));
      S.Add_Test (Caller.Create ("Test_Post_Hook_After_Error", Test_Post_Hook_After_Error'Access));

      --  Hook order tests
      S.Add_Test (Caller.Create ("Test_Full_Hook_Order", Test_Full_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Hook_Order", Test_Mixed_Hook_Order'Access));

      --  Middleware tests
      S.Add_Test (Caller.Create ("Test_Single_Middleware", Test_Single_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Chain", Test_Middleware_Chain'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Wrapping", Test_Middleware_Wrapping'Access));
      S.Add_Test (Caller.Create ("Test_Global_Middleware", Test_Global_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Error", Test_Middleware_Error'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Priority", Test_Middleware_Priority'Access));

      --  Error propagation tests
      S.Add_Test (Caller.Create ("Test_Error_From_Handler", Test_Error_From_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Error_From_Middleware", Test_Error_From_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Error_From_Post_Hook", Test_Error_From_Post_Hook'Access));

      --  Integration tests
      S.Add_Test (Caller.Create ("Test_Full_Execution_Flow", Test_Full_Execution_Flow'Access));
      S.Add_Test (Caller.Create ("Test_Execution_Phases", Test_Execution_Phases'Access));

      return S;
   end Suite;

end Aclida_Execution_Tests;
