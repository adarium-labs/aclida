-------------------------------------------------------------------------------
--  Aclida_Handler_Captured_Arg_Access_Tests - Test Suite Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HCAA-001)
--    @relation(FUNC-HCAA-002)
--    @relation(FUNC-HCAA-003)
--    @relation(FUNC-HCAA-004)
--    @relation(FUNC-HCAA-005)

with Aclida_Execution_Mirror;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.Types.Constrained.Strings;

with Aclida_Value_Support;

package body Aclida_Handler_Captured_Arg_Access_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Exe renames Aclida.CLI.Execution;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Args.Argument_Access;
   use type Args.Flag_Access;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Captured_Handle_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Captured_Handle_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test_Case);

   type Captured_Handle_Test_Case_Access is access all Captured_Handle_Test_Case;

   ---------------------------------------------------------------------------
   ---------------------------------------------------------------------------

   --  FUNC-HCAA-001: registration constructors return a non-null capturable handle
   procedure Test_Create_Argument_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Flag_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-HCAA-002: captured handles reflect values after population
   procedure Test_Captured_Argument_Value_Access (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Captured_Option_Value_Access (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-HCAA-003: captured flag handle reflects Is_Set state
   procedure Test_Captured_Flag_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-HCAA-004: handle identity from registration to execution
   procedure Test_Handle_Identity_Registration_To_Execution (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-HCAA-005: handler reads via captured handle, not context lookup
   procedure Test_Handler_Uses_Captured_Handle_Not_Context_Lookup (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Package-Level Shared State (handler closure variables)
   ---------------------------------------------------------------------------

   Shared_Name_Arg     : Args.Nullable_Argument_Access := null;
   Shared_Port_Option  : Args.Nullable_Argument_Access := null;
   Shared_Verbose_Flag : Args.Flag_Access := null;

   Handler_Was_Called        : Boolean := False;
   Handler_Arg_Is_Set        : Boolean := False;
   Handler_Arg_Value_Seen    : String_Type := Empty_String;
   Handler_Opt_Is_Set        : Boolean := False;
   Handler_Opt_Value_Seen    : String_Type := Empty_String;
   Handler_Flag_Is_Set       : Boolean := False;
   Handler_Handle_Is_Nonnull : Boolean := False;

   procedure Reset_Shared_State is
   begin
      Handler_Was_Called := False;
      Handler_Arg_Is_Set := False;
      Handler_Arg_Value_Seen := Empty_String;
      Handler_Opt_Is_Set := False;
      Handler_Opt_Value_Seen := Empty_String;
      Handler_Flag_Is_Set := False;
      Handler_Handle_Is_Nonnull := False;
   end Reset_Shared_State;

   ---------------------------------------------------------------------------
   --  Handler (uses only captured handles — no Ctx.Get_* name/index lookups)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HCAA-005)
   procedure Captured_Handle_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Was_Called := True;
      Handler_Handle_Is_Nonnull := (Shared_Name_Arg /= null);
      if Shared_Name_Arg /= null then
         Handler_Arg_Is_Set := Shared_Name_Arg.Is_Set;
         if Shared_Name_Arg.Is_Set then
            Handler_Arg_Value_Seen := String_Args.Get_Value (Shared_Name_Arg);
         end if;
      end if;
      if Shared_Port_Option /= null then
         Handler_Opt_Is_Set := Shared_Port_Option.Is_Set;
         if Shared_Port_Option.Is_Set then
            Handler_Opt_Value_Seen := String_Args.Get_Value (Shared_Port_Option);
         end if;
      end if;
      if Shared_Verbose_Flag /= null then
         Handler_Flag_Is_Set := Shared_Verbose_Flag.Is_Set;
      end if;
   end Captured_Handle_Handler;

   ---------------------------------------------------------------------------
   --  Helper: Build Minimal Execution Context with a valid Command_Id
   ---------------------------------------------------------------------------

   function Make_Minimal_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Id   : constant Cmd.Command_Id := Cmd.Command_Id'First;
   begin
      Cmd.Path_Vectors.Append (Path, Id);
      return Ctx.Create_Context (Id, Path);
   end Make_Minimal_Context;

   ---------------------------------------------------------------------------
   --  Test Procedure Bodies
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HCAA-001)
   procedure Test_Create_Argument_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.1
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Argument (To_String_Type ("filename"), To_String_Type ("Input file name"));
   begin
      Assert (Handle /= null, "Create_Argument SHALL return a non-null capturable Argument_Access");
   end Test_Create_Argument_Returns_Capturable_Handle;

   --  @relation(FUNC-HCAA-001)
   procedure Test_Create_Option_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.1
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Server port"));
   begin
      Assert (Handle /= null, "Create_Option SHALL return a non-null capturable Argument_Access");
   end Test_Create_Option_Returns_Capturable_Handle;

   --  @relation(FUNC-HCAA-001)
   procedure Test_New_Flag_Returns_Capturable_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.1
      pragma Unreferenced (T);
      Handle : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"));
   begin
      Assert (Handle /= null, "New_Flag SHALL return a non-null capturable Flag_Access");
   end Test_New_Flag_Returns_Capturable_Handle;

   --  @relation(FUNC-HCAA-002)
   procedure Test_Captured_Argument_Value_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.2
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Argument (To_String_Type ("src"), To_String_Type ("Source path"));
   begin
      --  Pre-condition: not yet populated
      Assert (not Handle.Is_Set, "Captured argument handle SHALL report Is_Set = False before population");

      --  Act: simulate parser populating the argument through the captured handle
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("main.adb"));

      --  Assert
      Assert (Handle.Is_Set, "Captured argument handle SHALL report Is_Set = True after value population");
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = "main.adb",
         "Get_Value on captured handle SHALL return the populated string value");
   end Test_Captured_Argument_Value_Access;

   --  @relation(FUNC-HCAA-002)
   procedure Test_Captured_Option_Value_Access (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.2
      pragma Unreferenced (T);
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("output"), Short_Name => 'o', Description => To_String_Type ("Output file"));
   begin
      Assert (not Handle.Is_Set, "Captured option handle SHALL report Is_Set = False before population");

      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("result.txt"));

      Assert (Handle.Is_Set, "Captured option handle SHALL report Is_Set = True after value population");
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = "result.txt",
         "Get_Value on captured option handle SHALL return the populated value");
   end Test_Captured_Option_Value_Access;

   --  @relation(FUNC-HCAA-003)
   procedure Test_Captured_Flag_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.3
      pragma Unreferenced (T);
      Handle : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("debug"),
           Short_Name  => 'd',
           Description => To_String_Type ("Enable debug mode"));
   begin
      Assert (not Handle.Is_Set, "Captured flag handle SHALL report Is_Set = False before being set");

      --  Simulate parser activating the flag
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("true"));

      Assert (Handle.Is_Set, "Captured Flag_Access handle SHALL report Is_Set = True after activation");
   end Test_Captured_Flag_Is_Set;

   --  @relation(FUNC-HCAA-004)
   procedure Test_Handle_Identity_Registration_To_Execution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.4
      pragma Unreferenced (T);
      --  Capture the handle at "registration time"
      Handle : constant Args.Argument_Access :=
        String_Args.Create_Argument (To_String_Type ("target"), To_String_Type ("Build target"));
   begin
      --  Populate at "execution time" — same object, same reference
      Aclida_Value_Support.Add_Accepted (Handle.all, To_String_Type ("release"));

      Assert
        (Handle.Is_Set,
         "The captured handle SHALL refer to the same object whose runtime state "
         & String'("reflects the value set during execution"));
      Assert
        (To_Latin_1 (String_Args.Get_Value (Handle)) = "release",
         "Registration-to-execution handle identity: value written to the object "
         & String'("SHALL be visible through the captured handle"));
   end Test_Handle_Identity_Registration_To_Execution;

   --  @relation(FUNC-HCAA-005)
   procedure Test_Handler_Uses_Captured_Handle_Not_Context_Lookup (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.5
      pragma Unreferenced (T);
      Engine   : Exe.Execution_Engine := Exe.Create_Engine;
      Exec_Res : Exe.Execution_Result;
   begin
      Reset_Shared_State;

      --  Register fresh handles (as application code would at startup)
      Shared_Name_Arg := String_Args.Create_Argument (To_String_Type ("name"), To_String_Type ("Entity name"));
      Shared_Port_Option :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Port number"));
      Shared_Verbose_Flag :=
        Args.New_Flag
          (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Verbose mode"));

      --  Simulate parser populating the handles
      Aclida_Value_Support.Add_Accepted (Shared_Name_Arg.all, To_String_Type ("myapp"));
      Aclida_Value_Support.Add_Accepted (Shared_Port_Option.all, To_String_Type ("8080"));
      Aclida_Value_Support.Add_Accepted (Shared_Verbose_Flag.all, To_String_Type ("true"));

      --  Attach handler to engine and execute
      Exe.Attach_Handler (Engine, Cmd.Command_Id'First, Captured_Handle_Handler'Access);

      declare
         Ctx_Obj : Ctx.Execution_Context := Make_Minimal_Context;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Exec_Res);
      end;

      --  All assertions use values observed inside the handler via captured handles
      Assert (Handler_Was_Called, "Handler SHALL be called during execution");
      Assert (Handler_Handle_Is_Nonnull, "Captured handle SHALL be non-null inside the handler");
      Assert (Handler_Arg_Is_Set, "Captured argument handle SHALL report Is_Set = True inside handler");
      Assert
        (To_Latin_1 (Handler_Arg_Value_Seen) = "myapp",
         "Handler SHALL read argument value 'myapp' via captured handle");
      Assert (Handler_Opt_Is_Set, "Captured option handle SHALL report Is_Set = True inside handler");
      Assert
        (To_Latin_1 (Handler_Opt_Value_Seen) = "8080", "Handler SHALL read option value '8080' via captured handle");
      Assert (Handler_Flag_Is_Set, "Captured flag handle SHALL report Is_Set = True inside handler");
      Assert (Exe.Is_Success (Exec_Res), "Execution SHALL succeed when handler uses only captured handles");
   end Test_Handler_Uses_Captured_Handle_Not_Context_Lookup;

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Captured_Handle_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Handler Captured Argument Access Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Captured_Handle_Test_Case) is
   begin
      --  @relation(FUNC-HCAA-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Argument_Returns_Capturable_Handle'Access,
          AUnit.Format ("Create_Argument returns non-null capturable handle")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Create_Option_Returns_Capturable_Handle'Access,
          AUnit.Format ("Create_Option returns non-null capturable handle")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_New_Flag_Returns_Capturable_Handle'Access,
          AUnit.Format ("New_Flag returns non-null capturable handle")));

      --  @relation(FUNC-HCAA-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Captured_Argument_Value_Access'Access,
          AUnit.Format ("Captured argument handle provides typed value access")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Captured_Option_Value_Access'Access,
          AUnit.Format ("Captured option handle provides typed value access")));

      --  @relation(FUNC-HCAA-003)
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Captured_Flag_Is_Set'Access, AUnit.Format ("Captured flag handle provides Is_Set state access")));

      --  @relation(FUNC-HCAA-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Handle_Identity_Registration_To_Execution'Access,
          AUnit.Format ("Handle identity preserved from registration to execution")));

      --  @relation(FUNC-HCAA-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Handler_Uses_Captured_Handle_Not_Context_Lookup'Access,
          AUnit.Format ("Handler accesses values via captured handles, not context lookups")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      TC  : constant Captured_Handle_Test_Case_Access := new Captured_Handle_Test_Case;
   begin
      Ret.Add_Test (TC);
      return Ret;
   end Suite;

end Aclida_Handler_Captured_Arg_Access_Tests;
