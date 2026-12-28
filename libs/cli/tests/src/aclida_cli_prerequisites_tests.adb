-------------------------------------------------------------------------------
--  Aclida_CLI_Prerequisites_Tests - Unit Tests for Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CMD-016)
--    @relation(FUNC-CMD-017)
--    @relation(FUNC-CMD-018)
--    @relation(FUNC-CMD-019)
--    @relation(FUNC-CMD-020)
--    @relation(FUNC-CMD-021)

with Aclida_Registry_Test_Support;
with Aclida_Execution_Mirror;
with Ada.Assertions;
with AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.UTF_8;
with Aclida.CLI.Execution;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.CLI.Prerequisites.Vectors;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Hooks;
with Aclida.CLI.Predicate_Handle;
with Aclida.Defaults;
with Aclida_Integration_Support;

package body Aclida_CLI_Prerequisites_Tests is

   use AUnit.Assertions;

   package Fixed renames Ada.Strings.Fixed;

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Exec renames Aclida.CLI.Execution;
   package Pri renames Aclida.CLI.Prerequisites;
   package Vec renames Aclida.CLI.Prerequisites.Vectors;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Diag renames Aclida.CLI.Diagnostics;
   package Hks renames Aclida.CLI.Hooks;

   use type Ctx.Execution_Phase;
   use type Exec.Execution_Status;
   use type Pri.Evaluation_Mode;
   use type Pri.Prerequisite_Kind;

   ---------------------------------------------------------------------------
   --  Test State Tracking
   ---------------------------------------------------------------------------

   Evaluation_Sequence         : Natural := 0;
   First_Predicate_Order       : Natural := 0;
   Second_Predicate_Order      : Natural := 0;
   First_Predicate_Call_Count  : Natural := 0;
   Second_Predicate_Call_Count : Natural := 0;
   Handler_Called              : Boolean := False;
   Pre_Hook_Called             : Boolean := False;
   Bypass_Middleware_Called    : Boolean := False;

   --  Evaluate the whole chain one predicate at a time, in declaration order, stopping at the first failure: the
   --  sequence the execution machine drives (Execute_Command answers each Evaluate_Predicate action).
   procedure Evaluate_Chain
     (Command_Definition : Cmd.Command; Context : Ctx.Execution_Context; Result : out Pri.Evaluation_Result) is
   begin
      Result := Pri.Satisfied_Evaluation;

      for Index in 1 .. Cmd.Prerequisite_Count (Command_Definition) loop
         Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, Index, Result);
         exit when not Pri.Is_Satisfied (Result);
      end loop;
   end Evaluate_Chain;

   procedure Reset_Test_State is
   begin
      Evaluation_Sequence := 0;
      First_Predicate_Order := 0;
      Second_Predicate_Order := 0;
      First_Predicate_Call_Count := 0;
      Second_Predicate_Call_Count := 0;
      Handler_Called := False;
      Pre_Hook_Called := False;
      Bypass_Middleware_Called := False;
   end Reset_Test_State;

   procedure Record_First_Predicate_Call is
   begin
      First_Predicate_Call_Count := First_Predicate_Call_Count + 1;
      Evaluation_Sequence := Evaluation_Sequence + 1;
      First_Predicate_Order := Evaluation_Sequence;
   end Record_First_Predicate_Call;

   procedure Record_Second_Predicate_Call is
   begin
      Second_Predicate_Call_Count := Second_Predicate_Call_Count + 1;
      Evaluation_Sequence := Evaluation_Sequence + 1;
      Second_Predicate_Order := Evaluation_Sequence;
   end Record_Second_Predicate_Call;

   ---------------------------------------------------------------------------
   --  Test Predicates, Hooks, and Middleware
   ---------------------------------------------------------------------------

   function First_Predicate_Succeeds (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      Record_First_Predicate_Call;
      return True;
   end First_Predicate_Succeeds;

   function First_Predicate_Fails (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      Record_First_Predicate_Call;
      return False;
   end First_Predicate_Fails;

   function Second_Predicate_Succeeds (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      Record_Second_Predicate_Call;
      return True;
   end Second_Predicate_Succeeds;

   function Second_Predicate_Must_Not_Run (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      Record_Second_Predicate_Call;
      return True;
   end Second_Predicate_Must_Not_Run;

   --  A predicate that propagates an exception: the case the evaluation must
   --  report as Callback_Raised, not as a plain failed prerequisite (ADR-0042).
   function Raising_Predicate (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return (raise Program_Error with "guard exploded");
   end Raising_Predicate;

   function Spark_Compatible_Guard (Context : Ctx.Execution_Context) return Boolean
   with SPARK_Mode => On;

   function Spark_Compatible_Guard (Context : Ctx.Execution_Context) return Boolean is
   begin
      return Ctx.Has_Metadata (Context, "verified");
   end Spark_Compatible_Guard;

   procedure Recording_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Called := True;
   end Recording_Handler;

   procedure Recording_Pre_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Pre_Hook_Called := True;
   end Recording_Pre_Hook;

   procedure Bypass_Prerequisites_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Bypass_Middleware_Called := True;
      Context.Prerequisites.Mode := Pri.Bypass_All;
      Exec.Proceed (Next, Context);
   end Bypass_Prerequisites_Middleware;

   --  The command a pre-stage middleware installs in place of the run's own, through the public
   --  Context.Command_Definition (E-pull step 6, review P1: the predicates are those of the command the run has
   --  when the predicates start).
   Replacement_Command : Cmd.Command;

   procedure Swap_Command_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Context.Command_Definition := Replacement_Command;
      Exec.Proceed (Next, Context);
   end Swap_Command_Middleware;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Contains_Text (Source : String; Fragment : String) return Boolean is
   begin
      return Fixed.Index (Source, Fragment) > 0;
   end Contains_Text;

   function Create_Context_For (Command_Definition : Cmd.Command) return Ctx.Execution_Context is
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context : Ctx.Execution_Context;
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      Context := Ctx.Create_Context (1, Path);
      Context.Command_Definition := Command_Definition;
      Ctx.Set_Command_Name (Context, Cmd.Get_Name (Command_Definition));
      return Context;
   end Create_Context_For;

   ---------------------------------------------------------------------------
   --  Test Cases - Registration (FUNC-CMD-016)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-016)
   procedure Test_Add_Prerequisite_Registers_In_Order (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.1
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      First              : constant Pri.Prerequisite_Definition := Pri.Require_Metadata ("config_loaded");
      Second             : constant Pri.Prerequisite_Definition := Pri.Require_File ("/tmp/aclida.toml");
   begin
      Cmd.Add_Prerequisite (Command_Definition, First);
      Cmd.Add_Prerequisite (Command_Definition, Second);

      Assert (Cmd.Prerequisite_Count (Command_Definition) = 2, "Two prerequisites should be registered");
      Assert
        (Cmd.Get_Prerequisite (Command_Definition, 1).Kind = Pri.Metadata_Key_Present,
         "First prerequisite should preserve registration order");
      Assert
        (Pri.Metadata_Presence_Key_Of (Cmd.Get_Prerequisite (Command_Definition, 1)) = "config_loaded",
         "First prerequisite should preserve metadata key");
      Assert
        (Cmd.Get_Prerequisite (Command_Definition, 2).Kind = Pri.File_Exists,
         "Second prerequisite should preserve registration order");
      Assert
        (Pri.Path_Of (Cmd.Get_Prerequisite (Command_Definition, 2)) = "/tmp/aclida.toml",
         "Second prerequisite should preserve file path");
   end Test_Add_Prerequisite_Registers_In_Order;

   --  @relation(FUNC-CMD-016)
   procedure Test_Prerequisites_Are_Associated_With_Specific_Commands (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.1
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Command    : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Application");
      Child_Command   : Cmd.Command := Cmd.Make_Command ("publish", "Publish artifacts");
      Root_Id         : Cmd.Command_Id;
      Child_Id        : Cmd.Command_Id;
      Stored_Root     : Cmd.Command;
      Stored_Child    : Cmd.Command;
   begin
      Cmd.Add_Prerequisite (Child_Command, Pri.Require_Metadata ("workspace_ready"));
      Cmd.Initialize_Root (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Child_Command, Child_Id);

      Stored_Root := Cmd.Get_Command (Registry, Root_Id);
      Stored_Child := Cmd.Get_Command (Registry, Child_Id);

      Assert (Cmd.Prerequisite_Count (Stored_Root) = 0, "Root command should not inherit child prerequisites");
      Assert (Cmd.Prerequisite_Count (Stored_Child) = 1, "Subcommand should retain its own prerequisites");
      Assert
        (Pri.Metadata_Presence_Key_Of (Cmd.Get_Prerequisite (Stored_Child, 1)) = "workspace_ready",
         "Registered prerequisite should remain associated with the subcommand");
   end Test_Prerequisites_Are_Associated_With_Specific_Commands;

   ---------------------------------------------------------------------------
   --  Test Cases - Prerequisite Kinds (FUNC-CMD-017)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-017)
   procedure Test_Metadata_Prerequisite_Builders (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Presence_Prerequisite : constant Pri.Prerequisite_Definition :=
        Pri.Require_Metadata ("profile", "profile required");
      Equals_Prerequisite   : constant Pri.Prerequisite_Definition :=
        Pri.Require_Metadata_Value
          (Key => "profile", Expected_Value => "release", Message => "release profile required");
   begin
      Assert
        (Presence_Prerequisite.Kind = Pri.Metadata_Key_Present,
         "Metadata presence builder should select Metadata_Key_Present");
      Assert
        (Pri.Metadata_Presence_Key_Of (Presence_Prerequisite) = "profile",
         "Metadata presence builder should store the key");
      Assert
        (Pri.Failure_Message_Of (Presence_Prerequisite) = "profile required",
         "Metadata presence builder should store custom messages");

      Assert
        (Equals_Prerequisite.Kind = Pri.Metadata_Key_Equals,
         "Metadata equals builder should select Metadata_Key_Equals");
      Assert
        (Pri.Metadata_Equals_Key_Of (Equals_Prerequisite) = "profile", "Metadata equals builder should store the key");
      Assert
        (Pri.Metadata_Equals_Value_Of (Equals_Prerequisite) = "release",
         "Metadata equals builder should store the expected value");
   end Test_Metadata_Prerequisite_Builders;

   --  @relation(FUNC-CMD-017)
   procedure Test_Filesystem_Prerequisite_Builders (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      File_Prerequisite      : constant Pri.Prerequisite_Definition :=
        Pri.Require_File ("/tmp/config.yml", "config file required");
      Directory_Prerequisite : constant Pri.Prerequisite_Definition :=
        Pri.Require_Directory ("/tmp/output", "output directory required");
   begin
      Assert (File_Prerequisite.Kind = Pri.File_Exists, "File builder should select File_Exists");
      Assert (Pri.Path_Of (File_Prerequisite) = "/tmp/config.yml", "File builder should store the path");
      Assert (Directory_Prerequisite.Kind = Pri.Directory_Exists, "Directory builder should select Directory_Exists");
      Assert (Pri.Path_Of (Directory_Prerequisite) = "/tmp/output", "Directory builder should store the path");
   end Test_Filesystem_Prerequisite_Builders;

   --  @relation(FUNC-CMD-017)
   procedure Test_Environment_Prerequisite_Builders (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Presence_Prerequisite : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment ("ACLIDA_TOKEN", "token required");
      Equals_Prerequisite   : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment_Value
          (Variable_Name => "ACLIDA_MODE", Expected_Value => "release", Message => "release mode required");
   begin
      Assert
        (Presence_Prerequisite.Kind = Pri.Environment_Variable_Present,
         "Environment presence builder should select Environment_Variable_Present");
      Assert
        (Pri.Environment_Presence_Name_Of (Presence_Prerequisite) = "ACLIDA_TOKEN",
         "Environment presence builder should store the variable name");

      Assert
        (Equals_Prerequisite.Kind = Pri.Environment_Variable_Equals,
         "Environment equals builder should select Environment_Variable_Equals");
      Assert
        (Pri.Environment_Equals_Name_Of (Equals_Prerequisite) = "ACLIDA_MODE",
         "Environment equals builder should store the variable name");
      Assert
        (Pri.Environment_Equals_Value_Of (Equals_Prerequisite) = "release",
         "Environment equals builder should store the expected value");
   end Test_Environment_Prerequisite_Builders;

   --  @relation(FUNC-CMD-017)
   procedure Test_Predicate_Prerequisite_Builder (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Predicate_Prerequisite : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate
          (Predicate        => First_Predicate_Succeeds'Access,
           Predicate_Name   => "context_ready",
           Message          => "context not ready",
           Spark_Compatible => False);
   begin
      Assert (Predicate_Prerequisite.Kind = Pri.Custom_Predicate, "Predicate builder should select Custom_Predicate");
      Assert
        (not Aclida.CLI.Predicate_Handle.Is_Null (Pri.Predicate_Of (Predicate_Prerequisite)),
         "Predicate builder should store a handle to the predicate");
      Assert
        (Pri.Predicate_Name_Of (Predicate_Prerequisite) = "context_ready",
         "Predicate builder should store the predicate name");
      Assert
        (not Pri.Spark_Compatible_Of (Predicate_Prerequisite),
         "Predicate builder should store the SPARK compatibility flag");
   end Test_Predicate_Prerequisite_Builder;

   --  @relation(FUNC-CMD-017)
   procedure Test_Prerequisite_Equality_Compares_Payload (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.8
      pragma Unreferenced (T);
      Left_Path  : constant Pri.Prerequisite_Definition := Pri.Require_File ("/tmp/aclida-left", "missing");
      Right_Path : constant Pri.Prerequisite_Definition := Pri.Require_File ("/tmp/aclida-right", "missing");
      Same_Path  : constant Pri.Prerequisite_Definition := Pri.Require_File ("/tmp/aclida-left", "missing");
      Registered : Vec.Prerequisite_Vector := Vec.Prerequisite_Vectors.Empty_Vector (Pri.Max_Prerequisites_Per_Command);
   begin
      Assert
        (not Pri.Prerequisites_Equal (Left_Path, Right_Path),
         "two file prerequisites with different paths must not be equal");
      Assert
        (Pri.Prerequisites_Equal (Left_Path, Same_Path),
         "two file prerequisites with the same path and message must be equal");

      Vec.Prerequisite_Vectors.Append (Registered, Left_Path);
      Assert
        (Vec.Prerequisite_Vectors.Contains (Registered, Left_Path), "Contains must find the appended prerequisite");
      Assert
        (not Vec.Prerequisite_Vectors.Contains (Registered, Right_Path),
         "Contains must not report a different-payload prerequisite as present");
   end Test_Prerequisite_Equality_Compares_Payload;

   --  @relation(FUNC-CMD-019)
   procedure Test_Satisfied_Evaluation_Rejects_Failure_Accessors (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.7
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("verify", "Verify state");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;

      procedure Read_Failed_Index is
         Value : Natural;
      begin
         Value := Pri.Failed_Index_Of (Result);
         pragma Unreferenced (Value);
      end Read_Failed_Index;

      procedure Read_Error_Message is
         Value : String_Type;
      begin
         Value := To_String_Type (Pri.Error_Message_Of (Result));
         pragma Unreferenced (Value);
      end Read_Error_Message;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Context.Command_Definition := Command_Definition;
      Evaluate_Chain (Command_Definition, Context, Result);
      Assert (Pri.Is_Satisfied (Result), "The chain must be satisfied");

      begin
         Read_Failed_Index;
         Assert (False, "Reading Failed_Index_Of on a satisfied result must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      begin
         Read_Error_Message;
         Assert (False, "Reading Error_Message_Of on a satisfied result must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
   end Test_Satisfied_Evaluation_Rejects_Failure_Accessors;

   --  Evaluates one prerequisite as the only entry of a fresh command.
   procedure Evaluate_Single
     (Prerequisite : Pri.Prerequisite_Definition; Result : out Pri.Evaluation_Result; Command_Name : String := "deploy")
   is
      Command_Definition : Cmd.Command := Cmd.Make_Command (Command_Name, "Deploy application");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite (Command_Definition, Prerequisite);
      Context.Command_Definition := Command_Definition;
      Evaluate_Chain (Command_Definition, Context, Result);
   end Evaluate_Single;

   --  Non-ASCII test text: the letter e with an acute accent, as its UTF-8 octets.
   function E_Acute return Aclida.UTF_8.UTF_8_String
   is (Character'Val (16#C3#) & Character'Val (16#A9#));

   --  The failure message of a prerequisite state reads back the UTF-8 text it was given;
   --  a later write replaces it.
   procedure Test_Prerequisite_Failure_Message_Round_Trips_UTF_8 (T : in out Prerequisites_Test) is
      --@covers none: accessors of Aclida.CLI.Context.Prerequisite_State (ADR-0045, S4c), no LLR of their own
      pragma Unreferenced (T);
      State : Ctx.Prerequisite_State;
   begin
      Assert
        (Ctx.Get_Prerequisite_Failure_Message (State)'Length = 0,
         "a new prerequisite state shall hold no failure message");

      Ctx.Set_Prerequisite_Failure_Message (State, "cl" & E_Acute & "e requise");
      Assert
        (Ctx.Get_Prerequisite_Failure_Message (State) = "cl" & E_Acute & "e requise",
         "the failure message shall read back the UTF-8 text exactly");

      Ctx.Set_Prerequisite_Failure_Message (State, "");
      Assert
        (Ctx.Get_Prerequisite_Failure_Message (State)'Length = 0,
         "writing an empty text shall clear the failure message");
   end Test_Prerequisite_Failure_Message_Round_Trips_UTF_8;

   --  A non-ASCII custom message is reported verbatim: the octets of the prerequisite message, unchanged.
   --  @relation(FUNC-CMD-019)
   procedure Test_Non_ASCII_Failure_Message_Is_Reported_Verbatim (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      Result : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_Metadata ("config", "cl" & E_Acute & "e requise"), Result);

      Assert (not Pri.Is_Satisfied (Result), "a missing metadata key shall fail the prerequisite");
      Assert
        (Pri.Error_Message_Of (Result) = "cl" & E_Acute & "e requise",
         "the custom non-ASCII message shall be reported verbatim");
   end Test_Non_ASCII_Failure_Message_Is_Reported_Verbatim;

   --  The default message names a non-ASCII metadata key with its UTF-8 octets.
   --  @relation(FUNC-CMD-019)
   procedure Test_Non_ASCII_Default_Failure_Message_Is_Reported (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2 llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      Result : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_Metadata ("cl" & E_Acute & "e"), Result);

      Assert (not Pri.Is_Satisfied (Result), "a missing metadata key shall fail the prerequisite");
      Assert
        (Pri.Error_Message_Of (Result) = "the command 'deploy' requires the metadata key 'cl" & E_Acute & "e'",
         "the default message shall carry the non-ASCII key unchanged");
   end Test_Non_ASCII_Default_Failure_Message_Is_Reported;

   --  A missing file fails the chain at its position, with the default message
   --  naming the command and the path.
   --  @relation(FUNC-CMD-018)
   procedure Test_File_Prerequisite_Missing_Fails_Default_Message (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2 llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      Result : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_File ("/nonexistent/aclida-p7/config.toml"), Result);

      Assert (not Pri.Is_Satisfied (Result), "a missing file shall fail the file prerequisite");
      Assert (Pri.Failed_Index_Of (Result) = 1, "the failing file prerequisite shall be reported at its index");
      Assert
        (To_String_Type (Pri.Error_Message_Of (Result))
         = To_String_Type ("the command 'deploy' requires the file '/nonexistent/aclida-p7/config.toml'"),
         "the default file message shall name the command and the path");
   end Test_File_Prerequisite_Missing_Fails_Default_Message;

   --  A file prerequisite holds for an ordinary file only: a directory is not one.
   --  @relation(FUNC-CMD-018)
   procedure Test_File_Prerequisite_Checks_Ordinary_File (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      --  A scratch directory of this run, removed on every path (see Remove_Scratch_Dir).
      Scratch : constant String := Aclida_Integration_Support.Make_Scratch_Dir;
      Probe   : constant String := Scratch & "/probe.tmp";
      Handle  : Ada.Text_IO.File_Type;
      Result  : Pri.Evaluation_Result;
   begin
      Ada.Text_IO.Create (Handle, Ada.Text_IO.Out_File, Probe);
      Ada.Text_IO.Close (Handle);

      Evaluate_Single (Pri.Require_File (Probe), Result);
      Assert (Pri.Is_Satisfied (Result), "an existing ordinary file shall satisfy the file prerequisite");

      Evaluate_Single (Pri.Require_File (Scratch), Result);
      Assert (not Pri.Is_Satisfied (Result), "a directory shall not satisfy the file prerequisite");

      Aclida_Integration_Support.Remove_Scratch_Dir (Scratch);
   exception
      when others =>
         Aclida_Integration_Support.Remove_Scratch_Dir (Scratch);
         raise;
   end Test_File_Prerequisite_Checks_Ordinary_File;

   --  A directory prerequisite holds for a directory and fails for an ordinary file.
   --  @relation(FUNC-CMD-018)
   procedure Test_Directory_Prerequisite_Checks_Directory (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Scratch : constant String := Aclida_Integration_Support.Make_Scratch_Dir;
      Probe   : constant String := Scratch & "/probe.tmp";
      Handle  : Ada.Text_IO.File_Type;
      Result  : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_Directory (Scratch, "dir required"), Result);
      Assert (Pri.Is_Satisfied (Result), "an existing directory shall satisfy the directory prerequisite");

      Ada.Text_IO.Create (Handle, Ada.Text_IO.Out_File, Probe);
      Ada.Text_IO.Close (Handle);
      Evaluate_Single (Pri.Require_Directory (Probe), Result);
      Assert (not Pri.Is_Satisfied (Result), "an ordinary file shall not satisfy the directory prerequisite");
      Assert
        (To_String_Type (Pri.Error_Message_Of (Result))
         = To_String_Type ("the command 'deploy' requires the directory '" & Probe & "'"),
         "the default directory message shall name the command and the path");

      Aclida_Integration_Support.Remove_Scratch_Dir (Scratch);
   exception
      when others =>
         Aclida_Integration_Support.Remove_Scratch_Dir (Scratch);
         raise;
   end Test_Directory_Prerequisite_Checks_Directory;

   --  An empty path names no file and no directory: both prerequisites fail for it.
   --  @relation(FUNC-CMD-018)
   procedure Test_Filesystem_Prerequisite_Empty_Path_Fails (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Result : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_File (""), Result);
      Assert (not Pri.Is_Satisfied (Result), "an empty path shall not satisfy the file prerequisite");

      Evaluate_Single (Pri.Require_Directory (""), Result);
      Assert (not Pri.Is_Satisfied (Result), "an empty path shall not satisfy the directory prerequisite");
   end Test_Filesystem_Prerequisite_Empty_Path_Fails;

   --  Environment prerequisites: an unset variable fails with the default message;
   --  a variable that is set holds for presence and for equality with its value.
   --  @relation(FUNC-CMD-018)
   procedure Test_Environment_Prerequisites_Evaluated (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2 llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      --  A variable owned by this test: its state is set here, and Restore_Env puts back whatever the
      --  process had (absent or a value) on every path.
      Name   : constant String := "ACLIDA_P7_PROBE_VARIABLE";
      Result : Pri.Evaluation_Result;
   begin
      Aclida_Integration_Support.Clear_Env (Name);
      Evaluate_Single (Pri.Require_Environment (Name), Result);
      Assert (not Pri.Is_Satisfied (Result), "an absent variable shall fail the presence prerequisite");
      Assert
        (To_String_Type (Pri.Error_Message_Of (Result))
         = To_String_Type ("the command 'deploy' requires the environment variable '" & Name & "'"),
         "the default presence message shall name the command and the variable");

      Aclida_Integration_Support.Set_Env (Name, "release");
      Evaluate_Single (Pri.Require_Environment (Name), Result);
      Assert (Pri.Is_Satisfied (Result), "a set variable shall satisfy the presence prerequisite");

      Evaluate_Single (Pri.Require_Environment_Value (Variable_Name => Name, Expected_Value => "release"), Result);
      Assert (Pri.Is_Satisfied (Result), "a variable equal to its expected value shall satisfy the prerequisite");

      Evaluate_Single (Pri.Require_Environment_Value (Variable_Name => Name, Expected_Value => "debug"), Result);
      Assert (not Pri.Is_Satisfied (Result), "a variable with another value shall fail the prerequisite");

      Aclida_Integration_Support.Restore_Env;
   exception
      when others =>
         Aclida_Integration_Support.Restore_Env;
         raise;
   end Test_Environment_Prerequisites_Evaluated;

   --  Layer 2 of llr_17_env.43: a value above the ingress limit: no text is used; fallback
   --  proceeds as for absent/empty (the unit test of Env_Text.Equals_Item, with an injected
   --  limit). A present-empty variable then gives the outcome the requirement states: present,
   --  never equal to a non-empty expected value, and no ingress length diagnostic.
   --  @relation(FUNC-CMD-018)
   procedure Test_Environment_Prerequisites_Empty_Variable (T : in out Prerequisites_Test) is
      --@covers llr_17_env.43
      pragma Unreferenced (T);
      Name   : constant String := "ACLIDA_P7_PROBE_VARIABLE";
      Result : Pri.Evaluation_Result;
   begin
      Aclida_Integration_Support.Set_Env (Name, "");

      Evaluate_Single (Pri.Require_Environment (Name), Result);
      Assert (Pri.Is_Satisfied (Result), "a present-empty variable satisfies the presence prerequisite");

      Evaluate_Single (Pri.Require_Environment_Value (Variable_Name => Name, Expected_Value => "release"), Result);
      Assert (not Pri.Is_Satisfied (Result), "a present-empty variable is not equal to a non-empty expected value");
      Assert (not Pri.Is_Callback_Raised (Result), "the comparison does not raise");
      Assert
        (not Contains_Text (To_Latin_1 (To_String_Type (Pri.Error_Message_Of (Result))), "length limit"),
         "the failure is the prerequisite message, not an ingress length diagnostic");

      Aclida_Integration_Support.Restore_Env;
   exception
      when others =>
         Aclida_Integration_Support.Restore_Env;
         raise;
   end Test_Environment_Prerequisites_Empty_Variable;

   --  Equality compares the variant payload of each kind: equal payloads are equal,
   --  a differing value or predicate is not, and two kinds are never equal.
   --  @relation(FUNC-CMD-017)
   procedure Test_Prerequisite_Equality_Per_Kind (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.8
      pragma Unreferenced (T);
      Meta_Release : constant Pri.Prerequisite_Definition :=
        Pri.Require_Metadata_Value
          (Key => "profile", Expected_Value => "release", Message => "release profile required");
      Meta_Debug   : constant Pri.Prerequisite_Definition :=
        Pri.Require_Metadata_Value (Key => "profile", Expected_Value => "debug", Message => "release profile required");
      Env_Release  : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment_Value
          (Variable_Name => "ACLIDA_MODE", Expected_Value => "release", Message => "release mode required");
      Env_Debug    : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment_Value
          (Variable_Name => "ACLIDA_MODE", Expected_Value => "debug", Message => "release mode required");
      First_Pred   : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first");
      Second_Pred  : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "second");
      Other_Key    : constant Pri.Prerequisite_Definition :=
        Pri.Require_Metadata_Value
          (Key => "channel", Expected_Value => "release", Message => "release profile required");
      Other_Var    : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment_Value
          (Variable_Name => "ACLIDA_CHANNEL", Expected_Value => "release", Message => "release mode required");
      Other_Pred   : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate (Second_Predicate_Succeeds'Access, Predicate_Name => "first");
      Spark_Pred   : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate
          (First_Predicate_Succeeds'Access, Predicate_Name => "first", Spark_Compatible => True);
   begin
      Assert (Pri.Prerequisites_Equal (Meta_Release, Meta_Release), "a metadata-equals prerequisite equals itself");
      --  Each field of the variant decides on its own: a differing key, name or handle, or a differing
      --  SPARK flag, makes the payloads different even when the others agree.
      Assert
        (not Pri.Prerequisites_Equal (Meta_Release, Other_Key),
         "metadata-equals prerequisites with different keys must not be equal");
      Assert
        (not Pri.Prerequisites_Equal (Env_Release, Other_Var),
         "environment-equals prerequisites with different variables must not be equal");
      Assert
        (not Pri.Prerequisites_Equal (First_Pred, Other_Pred),
         "custom predicate prerequisites with different handles must not be equal");
      Assert
        (not Pri.Prerequisites_Equal (First_Pred, Spark_Pred),
         "custom predicate prerequisites with different SPARK flags must not be equal");
      Assert
        (not Pri.Prerequisites_Equal (Meta_Release, Meta_Debug),
         "metadata-equals prerequisites with different expected values must not be equal");
      Assert (Pri.Prerequisites_Equal (Env_Release, Env_Release), "an environment-equals prerequisite equals itself");
      Assert
        (not Pri.Prerequisites_Equal (Env_Release, Env_Debug),
         "environment-equals prerequisites with different expected values must not be equal");
      Assert (Pri.Prerequisites_Equal (First_Pred, First_Pred), "a custom predicate prerequisite equals itself");
      Assert
        (not Pri.Prerequisites_Equal (First_Pred, Second_Pred),
         "custom predicate prerequisites with different names must not be equal");
      Assert
        (not Pri.Prerequisites_Equal (Meta_Release, Env_Release), "prerequisites of different kinds must not be equal");
      --  The predefined "=" of the type is the full-payload equality (the overriding "=" of the spec).
      Assert (Pri."=" (Meta_Release, Meta_Release), "the equality operator holds for a prerequisite and itself");
      Assert
        (not Pri."=" (Meta_Release, Meta_Debug),
         "the equality operator distinguishes two metadata prerequisites by their expected values");
   end Test_Prerequisite_Equality_Per_Kind;

   --  Is_Callback_Raised is true only for a failed chain whose predicate raised:
   --  a satisfied result and a failure that is not a raise both report False.
   --  @relation(FUNC-CMD-018)
   procedure Test_Callback_Raised_Distinguishes_Raise_From_Failure (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Result : Pri.Evaluation_Result;
   begin
      --  A predicate that does not hold is a plain failure, not a raise.
      Evaluate_Single
        (Pri.Predicates.Require_Predicate (First_Predicate_Fails'Access, Predicate_Name => "fails"), Result);
      Assert (not Pri.Is_Satisfied (Result), "a predicate that does not hold shall fail the chain");
      Assert (not Pri.Is_Callback_Raised (Result), "a predicate that does not hold is not a raised predicate");

      --  A real predicate that propagates an exception (ADR-0042): the raise is reported as Callback_Raised,
      --  names the exception and carries its message, and is not folded into a failed prerequisite.
      Evaluate_Single (Pri.Predicates.Require_Predicate (Raising_Predicate'Access, Predicate_Name => "guard"), Result);
      Assert (not Pri.Is_Satisfied (Result), "a raising predicate shall fail the chain");
      Assert (Pri.Is_Callback_Raised (Result), "a predicate that raised shall be reported as Callback_Raised");
      Assert
        (To_String_Type (Pri.Exception_Name_Of (Result))
         = To_String_Type (Ada.Exceptions.Exception_Name (Program_Error'Identity)),
         "the Callback_Raised outcome shall name the propagated exception");
      Assert
        (Contains_Text (To_Latin_1 (To_String_Type (Pri.Error_Message_Of (Result))), "guard exploded"),
         "the Callback_Raised outcome shall carry the exception message");
      Assert (Pri.Failed_Index_Of (Result) = 1, "the raising prerequisite shall be the reported failure");
   end Test_Callback_Raised_Distinguishes_Raise_From_Failure;

   --  The chain stops at the first failing prerequisite in registration order: a later predicate is not
   --  evaluated.
   --  @relation(FUNC-CMD-018)
   procedure Test_Chain_Stops_At_First_Failure (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.3
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite (Command_Definition, Pri.Require_File ("/nonexistent/aclida-p7/first.toml"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Second_Predicate_Must_Not_Run'Access, Predicate_Name => "second"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      Assert (not Pri.Is_Satisfied (Result), "a missing first file shall fail the chain");
      Assert (Pri.Failed_Index_Of (Result) = 1, "the chain shall stop at the first failing prerequisite");
      Assert
        (Second_Predicate_Call_Count = 0,
         "the predicate after a failed prerequisite shall not be evaluated, got"
         & Natural'Image (Second_Predicate_Call_Count));
   end Test_Chain_Stops_At_First_Failure;

   --  A metadata prerequisite holds when the key is set, and a metadata-equals one
   --  when the key carries the expected value; the chain is then satisfied.
   --  @relation(FUNC-CMD-018)
   procedure Test_Metadata_Prerequisites_Hold_When_Present (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Ctx.Set_Metadata (Context, "profile", "release");
      Cmd.Add_Prerequisite (Command_Definition, Pri.Require_Metadata ("profile"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Metadata_Value
           (Key => "profile", Expected_Value => "release", Message => "release profile required"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);
      Assert (Pri.Is_Satisfied (Result), "a set key and a key with its expected value shall satisfy the chain");
   end Test_Metadata_Prerequisites_Hold_When_Present;

   --  The equality prerequisite holds only when the key is set to the expected value: an absent
   --  key fails it, and so does a key set to another value (the key is present, the value differs).
   procedure Test_Metadata_Equals_Differing_Value_Fails (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Absent_Context     : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Other_Context      : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Right_Context      : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Metadata_Value
           (Key => "profile", Expected_Value => "release", Message => "release profile required"));
      Ctx.Set_Metadata (Other_Context, "profile", "debug");
      Ctx.Set_Metadata (Right_Context, "profile", "release");
      Absent_Context.Command_Definition := Command_Definition;
      Other_Context.Command_Definition := Command_Definition;
      Right_Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Absent_Context, Result);
      Assert (not Pri.Is_Satisfied (Result), "an absent key shall fail the equality prerequisite");

      Evaluate_Chain (Command_Definition, Other_Context, Result);
      Assert (not Pri.Is_Satisfied (Result), "a key set to another value shall fail the equality prerequisite");
      Assert
        (To_String_Type (Pri.Error_Message_Of (Result)) = To_String_Type ("release profile required"),
         "the custom message shall report the failure");

      Evaluate_Chain (Command_Definition, Right_Context, Result);
      Assert (Pri.Is_Satisfied (Result), "a key set to the expected value shall satisfy the prerequisite");
   end Test_Metadata_Equals_Differing_Value_Fails;

   --  A path the file system refuses (a name with a NUL character) is not a file and not a
   --  directory: the prerequisite is not met, and no exception reaches the chain.
   procedure Test_Path_With_Nul_Is_Not_Met (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.2
      pragma Unreferenced (T);
      Path   : constant String := "bad" & Character'Val (0);
      Result : Pri.Evaluation_Result;
   begin
      Evaluate_Single (Pri.Require_File (Path), Result);
      Assert (not Pri.Is_Satisfied (Result), "a path with a NUL character shall not satisfy the file prerequisite");

      Evaluate_Single (Pri.Require_Directory (Path), Result);
      Assert
        (not Pri.Is_Satisfied (Result), "a path with a NUL character shall not satisfy the directory prerequisite");
   end Test_Path_With_Nul_Is_Not_Met;

   --  Two prerequisites of the same kind and payload are equal only when their failure messages
   --  agree too: the message is part of the full-payload equality of the formal vector.
   procedure Test_Prerequisite_Equality_Compares_Failure_Message (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.8
      pragma Unreferenced (T);
      Same_Message  : constant Pri.Prerequisite_Definition := Pri.Require_File ("/tmp/aclida-p7b-msg", "first message");
      Other_Message : constant Pri.Prerequisite_Definition :=
        Pri.Require_File ("/tmp/aclida-p7b-msg", "second message");
   begin
      Assert (Pri.Prerequisites_Equal (Same_Message, Same_Message), "a prerequisite shall equal itself");
      Assert
        (not Pri.Prerequisites_Equal (Same_Message, Other_Message),
         "two file prerequisites with the same path and other messages shall not be equal");
   end Test_Prerequisite_Equality_Compares_Failure_Message;

   --  A satisfied chain is never a raised callback; a failure is a raised callback only when the
   --  predicate raised (both outcomes of each condition of the decision are observed).
   procedure Test_Is_Callback_Raised_Per_Outcome (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Satisfied : constant Pri.Evaluation_Result := Pri.Satisfied_Evaluation;
      Raised    : constant Pri.Evaluation_Result :=
        Pri.Raised_Evaluation
          (Failed_Index => 1, Error_Message => "guard failed", Exception_Name => "Constraint_Error");
      Failed    : constant Pri.Evaluation_Result := Pri.Failed_Evaluation (1, "missing");
   begin
      Assert (not Pri.Is_Callback_Raised (Satisfied), "a satisfied chain shall not report a raised callback");
      Assert (Pri.Is_Callback_Raised (Raised), "a predicate that raised shall be reported as raised");
      Assert (not Pri.Is_Callback_Raised (Failed), "a prerequisite that does not hold is not a raised callback");
   end Test_Is_Callback_Raised_Per_Outcome;

   --  The builders, the field accessors and the outcome constructors store the text exactly (ADR-0045 A9):
   --  a multi-octet text comes back octet for octet, with lower bound 1, for each kind that carries it.
   procedure Test_Utf8_Text_Round_Trips_Exactly (T : in out Prerequisites_Test) is
      --@covers none: the private storage of ADR-0045 A9 is not governed by an LLR text of its own
      pragma Unreferenced (T);
      E_Acute      : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arrow        : constant String := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#);
      Smile        : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
      Path_Text    : constant String := "chemin/" & E_Acute & Arrow & Smile;
      Value_Text   : constant String := "valeur" & Arrow & Smile;
      File         : constant Pri.Prerequisite_Definition := Pri.Require_File (Path_Text, "fichier requis " & E_Acute);
      Equals       : constant Pri.Prerequisite_Definition := Pri.Require_Metadata_Value ("cl" & E_Acute, Value_Text);
      Environment  : constant Pri.Prerequisite_Definition :=
        Pri.Require_Environment_Value ("ACLIDA_" & E_Acute, Value_Text);
      Predicate    : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate
          (First_Predicate_Succeeds'Access, Predicate_Name => "pr" & E_Acute, Spark_Compatible => True);
      Unregistered : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Unregistered_Predicate (Predicate_Name => "absent" & E_Acute);
      Failed       : constant Pri.Evaluation_Result := Pri.Failed_Evaluation (2, "chec" & Arrow & Smile);
      Raised       : constant Pri.Evaluation_Result :=
        Pri.Raised_Evaluation
          (Failed_Index => 3, Error_Message => "garde" & Smile, Exception_Name => "Constraint_Error");
   begin
      Assert (File.Kind = Pri.File_Exists, "the file builder should set the File_Exists kind");
      Assert (Pri.Path_Of (File) = Path_Text, "the path should come back octet for octet");
      Assert (Pri.Path_Of (File)'First = 1, "the path should start at index 1");
      Assert
        (Pri.Failure_Message_Of (File) = "fichier requis " & E_Acute,
         "the failure message should come back octet for octet");
      Assert (Pri.Metadata_Equals_Key_Of (Equals) = "cl" & E_Acute, "the metadata key should be stored exactly");
      Assert (Pri.Metadata_Equals_Value_Of (Equals) = Value_Text, "the metadata value should be stored exactly");
      Assert
        (Pri.Environment_Equals_Name_Of (Environment) = "ACLIDA_" & E_Acute,
         "the variable name should be stored exactly");
      Assert
        (Pri.Environment_Equals_Value_Of (Environment) = Value_Text, "the variable value should be stored exactly");
      Assert
        (Pri.Predicate_Name_Of (Predicate) = "pr" & E_Acute, "the predicate name should come back octet for octet");
      Assert (Pri.Spark_Compatible_Of (Predicate), "the SPARK compatibility flag should be stored");
      Assert
        (Aclida.CLI.Predicate_Handle.Is_Null (Pri.Predicate_Of (Unregistered)),
         "an unregistered predicate should carry no handle");
      Assert
        (Pri.Predicate_Name_Of (Unregistered) = "absent" & E_Acute, "an unregistered predicate should keep its name");
      Assert (Pri.Failure_Message_Of (Pri.Require_Metadata ("key")) = "", "no message should be the empty text");
      Assert (not Pri.Is_Satisfied (Failed), "a failed evaluation should not be satisfied");
      Assert (Pri.Failed_Index_Of (Failed) = 2, "the failed index should be stored");
      Assert
        (Pri.Error_Message_Of (Failed) = "chec" & Arrow & Smile,
         "the evaluation message should come back octet for octet");
      Assert (not Pri.Is_Callback_Raised (Failed), "a failed evaluation is not a raised callback");
      Assert (Pri.Is_Callback_Raised (Raised), "a raised evaluation should be a raised callback");
      Assert (Pri.Failed_Index_Of (Raised) = 3, "the raised index should be stored");
      Assert (Pri.Error_Message_Of (Raised) = "garde" & Smile, "the raised message should be stored exactly");
      Assert (Pri.Exception_Name_Of (Raised) = "Constraint_Error", "the exception name should come back exactly");
      Assert (Pri.Is_Satisfied (Pri.Satisfied_Evaluation), "the satisfied evaluation should be satisfied");
   end Test_Utf8_Text_Round_Trips_Exactly;

   ---------------------------------------------------------------------------
   --  Test Cases - Evaluation Order (FUNC-CMD-018)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Chain_Uses_Registration_Order (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.3
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("verify", "Verify state");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Second_Predicate_Succeeds'Access, Predicate_Name => "second"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      --  A satisfied result carries no failure index any more (Track 2 A7 N1);
      --  Test_Satisfied_Evaluation_Rejects_Failure_Accessors pins the guarded
      --  accessor instead of the old "index 0" field value.
      Assert (Pri.Is_Satisfied (Result), "All succeeding prerequisites should satisfy evaluation");
      Assert (First_Predicate_Call_Count = 1, "First predicate should be evaluated exactly once");
      Assert (Second_Predicate_Call_Count = 1, "Second predicate should be evaluated exactly once");
      Assert (First_Predicate_Order = 1, "First registered predicate should run first");
      Assert (Second_Predicate_Order = 2, "Second registered predicate should run second");
   end Test_Evaluate_Chain_Uses_Registration_Order;

   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Chain_Short_Circuits_On_Failure (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.3
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("publish", "Publish artifacts");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate
           (Predicate      => First_Predicate_Fails'Access,
            Predicate_Name => "workspace_clean",
            Message        => "workspace must be clean"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Second_Predicate_Must_Not_Run'Access, Predicate_Name => "never_runs"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      Assert (not Pri.Is_Satisfied (Result), "A failing prerequisite should fail evaluation");
      Assert (Pri.Failed_Index_Of (Result) = 1, "Failure should report the first failing prerequisite index");
      Assert (First_Predicate_Call_Count = 1, "Failing predicate should be evaluated once");
      Assert (Second_Predicate_Call_Count = 0, "Later predicates should not run after short-circuit");
      Assert (First_Predicate_Order = 1, "First predicate should run before short-circuit");
      Assert (Second_Predicate_Order = 0, "Second predicate should not receive an execution order");
   end Test_Evaluate_Chain_Short_Circuits_On_Failure;

   --  A Custom_Predicate record built by hand, without Require_Predicate, holds
   --  No_Handle. It must fail its prerequisite, and no predicate may run
   --  (ADR-0042).
   --  @relation(FUNC-CMD-018)
   procedure Test_Predicate_Record_Without_Registration_Is_Not_Satisfied (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.9
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("probe", "Probe unregistered predicate");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Unregistered       : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Unregistered_Predicate (Predicate_Name => "unregistered");
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite (Command_Definition, Unregistered);
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      Assert (not Pri.Is_Satisfied (Result), "A predicate-less custom record should fail evaluation");
      Assert (Pri.Failed_Index_Of (Result) = 1, "The predicate-less record should be the reported failure");
      Assert (First_Predicate_Call_Count = 0, "No predicate should run for the predicate-less record");
   end Test_Predicate_Record_Without_Registration_Is_Not_Satisfied;

   --  The execution machine asks for one predicate at a time: Evaluate_Predicate calls only the predicate at its
   --  index.
   --  @relation(FUNC-CMD-018)
   procedure Test_Evaluate_Predicate_Calls_Only_The_Named_Predicate (T : in out Prerequisites_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("verify", "Verify state");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Second_Predicate_Succeeds'Access, Predicate_Name => "second"));
      Context.Command_Definition := Command_Definition;

      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 2, Result);

      Assert (Pri.Is_Satisfied (Result), "The second predicate should hold");
      Assert (First_Predicate_Call_Count = 0, "The first predicate must not be called");
      Assert (Second_Predicate_Call_Count = 1, "The second predicate should be called exactly once");
   end Test_Evaluate_Predicate_Calls_Only_The_Named_Predicate;

   ---------------------------------------------------------------------------
   --  Test Cases - Failure Reporting (FUNC-CMD-019)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-019)
   procedure Test_Custom_Failure_Message_Is_Reported (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Metadata (Key => "release_id", Message => "release metadata is required before deployment"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      Assert (not Pri.Is_Satisfied (Result), "Missing metadata should fail the prerequisite chain");
      Assert
        (To_String_Type (Pri.Error_Message_Of (Result))
         = To_String_Type ("release metadata is required before deployment"),
         "Custom failure messages should be returned unchanged");
   end Test_Custom_Failure_Message_Is_Reported;

   --  @relation(FUNC-CMD-019)
   procedure Test_Default_Failure_Message_Is_Informative (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.4
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Cmd.Add_Prerequisite (Command_Definition, Pri.Require_Environment ("ACLIDA_TOKEN"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);
      declare
         Message_Text : constant String := To_Latin_1 (To_String_Type (Pri.Error_Message_Of (Result)));
      begin
         Assert (not Pri.Is_Satisfied (Result), "Missing environment variables should fail evaluation");
         Assert (Message_Text'Length > 0, "Default failure message should not be empty");
         Assert
           (Contains_Text (Message_Text, "ACLIDA_TOKEN"),
            "Default failure message should mention the failing prerequisite target");
      end;
   end Test_Default_Failure_Message_Is_Informative;

   --  @relation(FUNC-CMD-018)
   procedure Test_Raising_Predicate_Is_Callback_Raised (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("probe", "Probe raising predicate");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Predicates.Require_Predicate (Raising_Predicate'Access, Predicate_Name => "guard"));
      Context.Command_Definition := Command_Definition;

      Evaluate_Chain (Command_Definition, Context, Result);

      Assert (not Pri.Is_Satisfied (Result), "A raising predicate should not satisfy the chain");
      Assert (Pri.Is_Callback_Raised (Result), "A raising predicate should be reported as Callback_Raised");
      Assert
        (To_String_Type (Pri.Exception_Name_Of (Result))
         = To_String_Type (Ada.Exceptions.Exception_Name (Program_Error'Identity)),
         "The Callback_Raised outcome should carry the propagated exception name");
      Assert (Pri.Failed_Index_Of (Result) = 1, "The raising prerequisite should be the reported failure");
      Assert
        (Contains_Text (To_Latin_1 (To_String_Type (Pri.Error_Message_Of (Result))), "guard exploded"),
         "The Callback_Raised message should carry the exception message");
   end Test_Raising_Predicate_Is_Callback_Raised;

   --  A raising predicate reaches the caller as an internal error with the
   --  Exit_Internal code, and the handler does not run (ADR-0042).
   --  @relation(FUNC-CMD-020)
   procedure Test_Raising_Predicate_Exits_Internal (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("probe", "Probe internal");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Exec.Execution_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Predicates.Require_Predicate (Raising_Predicate'Access, Predicate_Name => "guard"));
      Context.Command_Definition := Command_Definition;

      Exec.Attach_Handler (Engine, 1, Recording_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raising predicate should report Exec_Callback_Error");
      Assert
        (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal),
         "A raising predicate should exit with the internal-error code");
      Assert (not Handler_Called, "The handler must not run after a raising predicate");
   end Test_Raising_Predicate_Exits_Internal;

   --  A raising predicate reported by the root command: the run exits with the
   --  internal-error code, prints the exception name and message, and runs no
   --  handler. The diagnostic code is "callback-error", not "handler-error"
   --  (ADR-0042).
   --  @relation(FUNC-CMD-020)
   procedure Test_Raising_Predicate_Run_Reports_Callback_Error (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("callapp", "Callback fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Net, Pri.Predicates.Require_Predicate (Raising_Predicate'Access, Predicate_Name => "guard"));
      Root.Add_Subcommand (App, Net, Net_Id, Handler => Recording_Handler'Access);

      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "net");
      begin
         Assert
           (Integer (Run.Code) = Integer (Aclida.Defaults.Exit_Internal),
            "a raising predicate exits with the internal-error code, got" & Integer'Image (Integer (Run.Code)));
         Assert
           (Contains_Text (Run.Stderr, "guard exploded"), "the exception message is printed; stderr: " & Run.Stderr);
         Assert (not Handler_Called, "the handler must not run after a raising predicate");
      end;

      Assert
        (Diag.Code (Root.Callback_Error_Diagnostic (To_String_Type ("guard exploded"))) = "callback-error",
         "the raising-predicate diagnostic carries the callback-error code");
   end Test_Raising_Predicate_Run_Reports_Callback_Error;

   --  What an On_Finalize hook observes after a raising predicate (human
   --  decision 2026-11-06): the error state, exit code 3 and the message.
   Finalizer_Has_Error : Boolean := False;
   Finalizer_Exit      : Integer := 0;
   Finalizer_Message   : String_Type := Empty_String;

   procedure Observe_Predicate_Finalize
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Finalizer_Has_Error := Ctx.Has_Error (Context);
      Finalizer_Exit := Ctx.Get_Exit_Code (Context);
      Finalizer_Message := To_String_Type (Ctx.Get_Error_Message (Context));
      Result := Hks.Hook_Types.Hook_Continue;
   end Observe_Predicate_Finalize;

   --  A raising predicate: the On_Finalize hook of the run observes the
   --  callback error with exit code 3, not a prerequisite failure.
   --  @relation(FUNC-CMD-020)
   procedure Test_Raising_Predicate_Finalizer_Observes_Callback_Error (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.10 llr_3_hooks.8
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("callapp", "Callback fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
   begin
      Reset_Test_State;
      Finalizer_Has_Error := False;
      Finalizer_Exit := 0;
      Finalizer_Message := Empty_String;
      Cmd.Add_Prerequisite
        (Net, Pri.Predicates.Require_Predicate (Raising_Predicate'Access, Predicate_Name => "guard"));
      Root.Add_Subcommand (App, Net, Net_Id, Handler => Recording_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Predicate_Finalize'Access);

      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (App, "net");
      begin
         Assert (Integer (Run.Code) = Integer (Aclida.Defaults.Exit_Internal), "the run exits with 3");
      end;

      Assert (Finalizer_Has_Error, "the finalizer observes the callback error in the run's state");
      Assert
        (Finalizer_Exit = Integer (Aclida.Defaults.Exit_Internal),
         "the finalizer observes exit code 3, got" & Integer'Image (Finalizer_Exit));
      Assert
        (Contains_Text (To_Latin_1 (Finalizer_Message), "guard exploded"),
         "the finalizer observes the exception message");
   end Test_Raising_Predicate_Finalizer_Observes_Callback_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Execution Integration (FUNC-CMD-020)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-020)
   --  @relation(FUNC-CMD-019)
   procedure Test_Execution_Prerequisite_Failure_Stops_Pre_Hooks_And_Handler (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.4 llr_2_cmd_prerequisites.5
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Exec.Execution_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Metadata (Key => "release_approved", Message => "release approval is required"));
      Context.Command_Definition := Command_Definition;

      Exec.Attach_Handler (Engine, 1, Recording_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Recording_Pre_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Prerequisite_Error,
         "Prerequisite failures should use the dedicated execution error status");
      Assert (Exec.Exit_Code_Of (Result) /= 0, "Prerequisite failures should produce a non-zero exit code");
      Assert
        (To_Latin_1 (To_String_Type (Exec.Error_Message_Of (Result))) = "release approval is required",
         "Execution errors should surface the prerequisite failure message");
      Assert (not Pre_Hook_Called, "Pre-run hooks should not execute when prerequisites fail");
      Assert (not Handler_Called, "Handlers should not execute when prerequisites fail");
   end Test_Execution_Prerequisite_Failure_Stops_Pre_Hooks_And_Handler;

   --  @relation(FUNC-CMD-020)
   procedure Test_Phase_Order_Places_Prerequisites_Between_Validation_And_Pre_Hooks (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.5
      pragma Unreferenced (T);
   begin
      Assert
        (Ctx.Execution_Phase'Pos (Ctx.Phase_Validation_Success) < Ctx.Execution_Phase'Pos (Ctx.Phase_Prerequisites),
         "Prerequisite phase should follow validation success");
      Assert
        (Ctx.Execution_Phase'Pos (Ctx.Phase_Prerequisites) < Ctx.Execution_Phase'Pos (Ctx.Phase_Pre_Hooks),
         "Prerequisite phase should precede pre-handler hooks");
      Assert
        (Exec.Middleware_Stage'Pos (Exec.Stage_Pre_Prerequisites) < Exec.Middleware_Stage'Pos (Exec.Stage_Handler),
         "Execution should expose a middleware stage before prerequisite evaluation completes");
   end Test_Phase_Order_Places_Prerequisites_Between_Validation_And_Pre_Hooks;

   --  @relation(FUNC-CMD-020)
   procedure Test_Pre_Prerequisite_Middleware_Can_Bypass_Checks (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.5
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Exec.Execution_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Metadata (Key => "release_approved", Message => "release approval is required"));
      Context.Command_Definition := Command_Definition;

      Exec.Attach_Handler (Engine, 1, Recording_Handler'Access);
      Exec.Register_Middleware
        (Engine     => Engine,
         Command_Id => 1,
         Mw         => Bypass_Prerequisites_Middleware'Access,
         Priority   => 10,
         Stage      => Exec.Stage_Pre_Prerequisites);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Success,
         "Pre-prerequisite middleware should be able to bypass failing prerequisite checks");
      Assert (Bypass_Middleware_Called, "Bypass middleware should execute before handler dispatch");
      Assert (Handler_Called, "Handler should execute when prerequisite checks are bypassed");
      Assert
        (Context.Prerequisites.Mode = Pri.Bypass_All,
         "Middleware should be able to switch the prerequisite mode to Bypass_All");
   end Test_Pre_Prerequisite_Middleware_Can_Bypass_Checks;

   --  A pre-stage middleware swaps in a command with FEWER prerequisites. The predicates are those of the command
   --  the run has when they start: the holding one only, then the handler runs (as on main, where the predicates
   --  were evaluated after the pre stage).
   --  @relation(FUNC-CMD-018)
   procedure Test_Pre_Stage_Command_Swap_To_Fewer_Prerequisites_Uses_Current_Command (T : in out Prerequisites_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Exec.Execution_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Second_Predicate_Must_Not_Run'Access, Predicate_Name => "second"));
      Context.Command_Definition := Command_Definition;

      Replacement_Command := Cmd.Make_Command ("ship", "Ship release");
      Cmd.Add_Prerequisite
        (Replacement_Command,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));

      Exec.Attach_Handler (Engine, 1, Recording_Handler'Access);
      Exec.Register_Middleware
        (Engine     => Engine,
         Command_Id => 1,
         Mw         => Swap_Command_Middleware'Access,
         Stage      => Exec.Stage_Pre_Prerequisites);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Success, "The replacement command's only prerequisite holds: success");
      Assert (Handler_Called, "The handler should run after the replacement command's predicates hold");
      Assert (First_Predicate_Call_Count = 1, "The replacement command's predicate should be evaluated once");
      Assert (Second_Predicate_Call_Count = 0, "The replaced command's second predicate must not run");
   end Test_Pre_Stage_Command_Swap_To_Fewer_Prerequisites_Uses_Current_Command;

   --  A pre-stage middleware swaps in a command with MORE prerequisites: the one that does not hold is evaluated and
   --  the run stops with a prerequisite error, as on main.
   --  @relation(FUNC-CMD-018)
   procedure Test_Pre_Stage_Command_Swap_To_More_Prerequisites_Uses_Current_Command (T : in out Prerequisites_Test) is
      --@covers llr_1_cmd.30
      pragma Unreferenced (T);
      Engine             : Exec.Execution_Engine := Exec.Create_Engine;
      Command_Definition : Cmd.Command := Cmd.Make_Command ("ship", "Ship release");
      Context            : Ctx.Execution_Context := Create_Context_For (Command_Definition);
      Result             : Exec.Execution_Result;
   begin
      Reset_Test_State;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Context.Command_Definition := Command_Definition;

      Replacement_Command := Cmd.Make_Command ("ship", "Ship release");
      Cmd.Add_Prerequisite
        (Replacement_Command,
         Pri.Predicates.Require_Predicate (First_Predicate_Succeeds'Access, Predicate_Name => "first"));
      Cmd.Add_Prerequisite
        (Replacement_Command,
         Pri.Predicates.Require_Predicate (First_Predicate_Fails'Access, Predicate_Name => "workspace_clean"));

      Exec.Attach_Handler (Engine, 1, Recording_Handler'Access);
      Exec.Register_Middleware
        (Engine     => Engine,
         Command_Id => 1,
         Mw         => Swap_Command_Middleware'Access,
         Stage      => Exec.Stage_Pre_Prerequisites);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert
        (Result.Status = Exec.Exec_Prerequisite_Error,
         "The replacement command's second prerequisite does not hold: prerequisite error");
      Assert (not Handler_Called, "The handler must not run when a replacement prerequisite does not hold");
      Assert (First_Predicate_Call_Count = 2, "Both replacement predicates should be evaluated, in order");
   end Test_Pre_Stage_Command_Swap_To_More_Prerequisites_Uses_Current_Command;

   ---------------------------------------------------------------------------
   --  Test Cases - SPARK Compatibility (FUNC-CMD-021)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-021)
   procedure Test_Spark_Compatible_Predicate_Is_Represented (T : in out Prerequisites_Test) is
      --@covers llr_2_cmd_prerequisites.6
      pragma Unreferenced (T);
      Predicate_Prerequisite : constant Pri.Prerequisite_Definition :=
        Pri.Predicates.Require_Predicate
          (Predicate        => Spark_Compatible_Guard'Access,
           Predicate_Name   => "spark_guard",
           Message          => "verification metadata missing",
           Spark_Compatible => True);
   begin
      Assert
        (Predicate_Prerequisite.Kind = Pri.Custom_Predicate,
         "SPARK-compatible predicates should still use the custom predicate kind");
      Assert
        (not Aclida.CLI.Predicate_Handle.Is_Null (Pri.Predicate_Of (Predicate_Prerequisite)),
         "SPARK-compatible predicates should retain the predicate handle");
      Assert
        (Pri.Predicate_Name_Of (Predicate_Prerequisite) = "spark_guard",
         "SPARK-compatible predicates should retain the predicate name");
      Assert
        (Pri.Spark_Compatible_Of (Predicate_Prerequisite),
         "SPARK-compatible predicates should retain the Spark_Compatible flag");
   end Test_Spark_Compatible_Predicate_Is_Represented;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Prerequisites_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test
        (Caller.Create ("Test_Add_Prerequisite_Registers_In_Order", Test_Add_Prerequisite_Registers_In_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisites_Are_Associated_With_Specific_Commands",
            Test_Prerequisites_Are_Associated_With_Specific_Commands'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Prerequisite_Builders", Test_Metadata_Prerequisite_Builders'Access));
      S.Add_Test
        (Caller.Create ("Test_Filesystem_Prerequisite_Builders", Test_Filesystem_Prerequisite_Builders'Access));
      S.Add_Test
        (Caller.Create ("Test_Environment_Prerequisite_Builders", Test_Environment_Prerequisite_Builders'Access));
      S.Add_Test (Caller.Create ("Test_Predicate_Prerequisite_Builder", Test_Predicate_Prerequisite_Builder'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Equality_Compares_Payload", Test_Prerequisite_Equality_Compares_Payload'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Satisfied_Evaluation_Rejects_Failure_Accessors",
            Test_Satisfied_Evaluation_Rejects_Failure_Accessors'Access));
      S.Add_Test
        (Caller.Create
           ("Test_File_Prerequisite_Missing_Fails_Default_Message",
            Test_File_Prerequisite_Missing_Fails_Default_Message'Access));
      S.Add_Test
        (Caller.Create
           ("Test_File_Prerequisite_Checks_Ordinary_File", Test_File_Prerequisite_Checks_Ordinary_File'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Directory_Prerequisite_Checks_Directory", Test_Directory_Prerequisite_Checks_Directory'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Filesystem_Prerequisite_Empty_Path_Fails", Test_Filesystem_Prerequisite_Empty_Path_Fails'Access));
      S.Add_Test
        (Caller.Create ("Test_Environment_Prerequisites_Evaluated", Test_Environment_Prerequisites_Evaluated'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Environment_Prerequisites_Empty_Variable", Test_Environment_Prerequisites_Empty_Variable'Access));
      S.Add_Test (Caller.Create ("Test_Prerequisite_Equality_Per_Kind", Test_Prerequisite_Equality_Per_Kind'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Raised_Distinguishes_Raise_From_Failure",
            Test_Callback_Raised_Distinguishes_Raise_From_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Metadata_Prerequisites_Hold_When_Present", Test_Metadata_Prerequisites_Hold_When_Present'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Metadata_Equals_Differing_Value_Fails", Test_Metadata_Equals_Differing_Value_Fails'Access));
      S.Add_Test (Caller.Create ("Test_Path_With_Nul_Is_Not_Met", Test_Path_With_Nul_Is_Not_Met'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Equality_Compares_Failure_Message",
            Test_Prerequisite_Equality_Compares_Failure_Message'Access));
      S.Add_Test (Caller.Create ("Test_Is_Callback_Raised_Per_Outcome", Test_Is_Callback_Raised_Per_Outcome'Access));
      S.Add_Test (Caller.Create ("Test_Utf8_Text_Round_Trips_Exactly", Test_Utf8_Text_Round_Trips_Exactly'Access));
      S.Add_Test (Caller.Create ("Test_Chain_Stops_At_First_Failure", Test_Chain_Stops_At_First_Failure'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Evaluate_Chain_Uses_Registration_Order", Test_Evaluate_Chain_Uses_Registration_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Evaluate_Chain_Short_Circuits_On_Failure", Test_Evaluate_Chain_Short_Circuits_On_Failure'Access));
      S.Add_Test
        (Caller.Create ("Test_Custom_Failure_Message_Is_Reported", Test_Custom_Failure_Message_Is_Reported'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Default_Failure_Message_Is_Informative", Test_Default_Failure_Message_Is_Informative'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Execution_Prerequisite_Failure_Stops_Pre_Hooks_And_Handler",
            Test_Execution_Prerequisite_Failure_Stops_Pre_Hooks_And_Handler'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Phase_Order_Places_Prerequisites_Between_Validation_And_Pre_Hooks",
            Test_Phase_Order_Places_Prerequisites_Between_Validation_And_Pre_Hooks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Prerequisite_Middleware_Can_Bypass_Checks",
            Test_Pre_Prerequisite_Middleware_Can_Bypass_Checks'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Spark_Compatible_Predicate_Is_Represented", Test_Spark_Compatible_Predicate_Is_Represented'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Predicate_Record_Without_Registration_Is_Not_Satisfied",
            Test_Predicate_Record_Without_Registration_Is_Not_Satisfied'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Predicate_Is_Callback_Raised", Test_Raising_Predicate_Is_Callback_Raised'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Evaluate_Predicate_Calls_Only_The_Named_Predicate",
            Test_Evaluate_Predicate_Calls_Only_The_Named_Predicate'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Command_Swap_To_Fewer_Prerequisites_Uses_Current_Command",
            Test_Pre_Stage_Command_Swap_To_Fewer_Prerequisites_Uses_Current_Command'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pre_Stage_Command_Swap_To_More_Prerequisites_Uses_Current_Command",
            Test_Pre_Stage_Command_Swap_To_More_Prerequisites_Uses_Current_Command'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Predicate_Exits_Internal", Test_Raising_Predicate_Exits_Internal'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raising_Predicate_Run_Reports_Callback_Error",
            Test_Raising_Predicate_Run_Reports_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Raising_Predicate_Finalizer_Observes_Callback_Error",
            Test_Raising_Predicate_Finalizer_Observes_Callback_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Failure_Message_Round_Trips_UTF_8",
            Test_Prerequisite_Failure_Message_Round_Trips_UTF_8'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Non_ASCII_Failure_Message_Is_Reported_Verbatim",
            Test_Non_ASCII_Failure_Message_Is_Reported_Verbatim'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Non_ASCII_Default_Failure_Message_Is_Reported",
            Test_Non_ASCII_Default_Failure_Message_Is_Reported'Access));
      return S;
   end Suite;

end Aclida_CLI_Prerequisites_Tests;
