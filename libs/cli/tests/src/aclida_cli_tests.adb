-------------------------------------------------------------------------------
--  Aclida_Cli_Tests - Test Runner for Aclida CLI Library
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;
with Aclida_Types_Constrained_Integers_Tests;
with Aclida_Types_Constrained_Raw_Tests;
with Aclida_Raw_Values_Tests;
with Aclida_Types_Constrained_Floats_Tests;
with Aclida_Types_Constrained_Fixed_Point_Tests;
with Aclida_Types_Constrained_Enumerations_Tests;
with Aclida_Types_Constrained_Modular_Tests;
with Aclida_CLI_Parsing_Lexer_Tests;
with Aclida_CLI_Parsing_Parser_Tests;
with Aclida_Validation_Tests;
with Aclida_Typed_Constraints_Tests;
with Aclida_Typed_Relationships_Tests;
with Aclida_Suggestions_Tests;
with Aclida_Damerau_Levenshtein_Tests;
with Aclida_Completion_Tests;
with Aclida_Arity_Tests;
with Aclida_Short_Names_Tests;
with Aclida_Delimited_Boundary_Tests;
with Aclida_Conversion_Golden_Tests;
with Aclida_Code_Point_Slice_Tests;
with Aclida_Value_Slices_Tests;
with Aclida_Command_Tests;
with Aclida_Command_Options_Tests;
with Aclida_Execution_Tests;
with Aclida_Execution_Machine_Tests;
with Aclida_Middleware_Outcome_Tests;
with Aclida_Help_Tests;
with Aclida_Error_Tests;
with Aclida_Integration_Tests;
with Aclida_Root_Command_Tests;
with Aclida_POSIX_Compliance_Tests;
with Aclida_Concrete_Conditions_Effects_Tests;
with Aclida_Arguments_Tests;
with Test_Category_Descriptions;
with Aclida_Unknown_Parameter_Tests;
with Aclida_Conflict_Resolution_Tests;
with Aclida_Environment_Tests;
with Aclida_Env_Mapping_Tests;
with Aclida_Help_Pipeline_Tests;
with Aclida_Handler_Captured_Arg_Access_Tests;
with Aclida_Validation_Callback_Arg_Ref_Tests;
with Aclida_Execution_Context_Narrow_Tests;
with Aclida_Failure_Text_Bound_Tests;
with Aclida_Types_Constrained_Strings_Tests;
with Aclida_Argv_Ingress_Tests;
with Aclida_Types_Ingress_Seam_Tests;
with Aclida_Failure_Cut_Tests;
with Aclida_Boundary_Cuts_Tests;
with Aclida_Diagnostic_Token_Cuts_Tests;
with Aclida_Metadata_Table_Tests;
with Aclida_Negated_Flag_Tests;
with Aclida_Env_Raw_Tests;
with Aclida_Unified_Defaults_Tests;
with Aclida_CLI_Hooks_Tests;
with Aclida_CLI_Prerequisites_Tests;
with Aclida_Env_Tests;
with Aclida.CLI.Environment.Oversized_Tests;
with Aclida_Typed_Env_Vars_Tests;
with Aclida_Constrained_Enum_Alias_Tests;
with Aclida_Constrained_Enum_Description_Tests;
with Aclida_Value_Vectors_Tests;
with Aclida_Enum_Description_Help_Tests;
with Aclida_Value_Providers_Tests;
with Aclida_Shortcuts_Tests;
with Aclida_Unicode_Help_Tests;
with Aclida_Exit_Code_Tests;
with Aclida.CLI.Ingress_Tests;
with Aclida_Help_Topic_Tests;
with Aclida_Unicode_Error_Tests;
with Aclida_Unicode_Completion_Tests;
with Aclida_Command_Serialization_Tests;
with Aclida_Command_Serialization_Authors_Tests;
with Aclida_Dump_Capacity_Tests;
with Aclida_Validator_Capacity_Tests;
with Aclida_Command_Serialization_Aclida2_Tests;
with Aclida_Env_Prefix_Runtime_Tests;
with Aclida_I18n_Failure_Tests;
with Aclida_I18n_Tests;
with Aclida_Utf8_Argv_Tests;
with Aclida_UTF8_Test_Text_Tests;
with Aclida_Delimiter_Dispatch_Tests;
with Aclida_Occurrence_Policy_Tests;
with Aclida_Option_Arity_Tests;
with Aclida_Option_Delimiter_Tests;
with Aclida_Optional_Value_Tests;
with Aclida_Option_Level_Binding_Tests;
with Aclida_Occurrence_Help_IR_Tests;
with Aclida_Run_Reset_Tests;
with Aclida_Short_Name_Switch_Tests;
with Aclida_Value_State_Tests;
with Aclida_Argument_Arena_Tests;
with Aclida_Doc_Facts_Tests;
with Aclida_Scoped_Constraints_Tests;
with Aclida_Scoped_Env_Tests;
with Aclida_Typed_Booleans_Tests;
with Aclida_Declaration_Checks_Tests;
with Aclida_Radix_Literal_Tests;
with Aclida_Help_Encoding_Tests;
with Aclida_Captured_Run_Tests;
with Aclida_Emergency_Exit_Tests;
with Aclida_Lost_Reader_Tests;
with Aclida_Diagnostics_Rendering_Tests;
with Aclida_Level_Classification_Tests;
with Aclida_Parse_Diagnostics_Tests;
with Aclida_Constraint_Diagnostics_Tests;
with Aclida_Condition_Explain_Tests;
with Aclida_Conversion_Failure_Tests;
with Aclida_Predicate_Handle_Tests;
with Aclida_Constraint_Introspection_Tests;
with Aclida_Type_Info_Tests;
with Aclida_Application_Diagnostics_Tests;
with Aclida_Run_Core_Tests;
with Aclida_Root_Command_Branch_Tests;
with Aclida_Constraint_Shapes_Tests;
with Aclida_Help_Layout_Tests;
with Aclida_Inherited_Help_Tests;
with Aclida_Completion_Runtime_Tests;
with Aclida_Shell_Backend_Tests;
with Aclida_Help_Examples_Tests;
with Aclida_Help_Facade_Tests;
with Aclida_Help_Stack_Probe_Tests;
with Aclida_Help_Configuration_Tests;
with Aclida_Suggestion_Policy_Tests;
with Aclida_Error_Styles_Tests;
with Aclida_Compose_Identity_Tests;
with Aclida_Static_Default_Value_Tests;

use type AUnit.Status;

procedure Aclida_Cli_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida.CLI.Ingress_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Integers_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Raw_Tests.Suite);
      Result.Add_Test (Aclida_Raw_Values_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Floats_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Fixed_Point_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Enumerations_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Modular_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Parsing_Lexer_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Parsing_Parser_Tests.Suite);
      Result.Add_Test (Aclida_Delimited_Boundary_Tests.Suite);
      Result.Add_Test (Aclida_Conversion_Golden_Tests.Suite);
      Result.Add_Test (Aclida_Code_Point_Slice_Tests.Suite);
      Result.Add_Test (Aclida_Value_Slices_Tests.Suite);
      Result.Add_Test (Aclida_Validation_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Constraints_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Relationships_Tests.Suite);
      Result.Add_Test (Aclida_Suggestions_Tests.Suite);
      Result.Add_Test (Aclida_Damerau_Levenshtein_Tests.Suite);
      Result.Add_Test (Aclida_Completion_Tests.Suite);
      Result.Add_Test (Aclida_Arity_Tests.Suite);
      Result.Add_Test (Aclida_Short_Names_Tests.Suite);
      Result.Add_Test (Aclida_Command_Tests.Suite);
      Result.Add_Test (Aclida_Command_Options_Tests.Suite);
      Result.Add_Test (Aclida_Execution_Tests.Suite);
      Result.Add_Test (Aclida_Execution_Machine_Tests.Suite);
      Result.Add_Test (Aclida_Middleware_Outcome_Tests.Suite);
      Result.Add_Test (Aclida_Help_Tests.Suite);
      Result.Add_Test (Aclida_Error_Tests.Suite);
      Result.Add_Test (Aclida_Integration_Tests.Suite);
      Result.Add_Test (Aclida_Root_Command_Tests.Suite);
      Result.Add_Test (Aclida_POSIX_Compliance_Tests.Suite);
      Result.Add_Test (Aclida_Concrete_Conditions_Effects_Tests.Suite);
      Result.Add_Test (Aclida_Arguments_Tests.Suite);
      Result.Add_Test (Test_Category_Descriptions.Suite);
      Result.Add_Test (Aclida_Unknown_Parameter_Tests.Suite);
      Result.Add_Test (Aclida_Conflict_Resolution_Tests.Suite);
      Result.Add_Test (Aclida_Environment_Tests.Suite);
      Result.Add_Test (Aclida_Env_Mapping_Tests.Suite);
      Result.Add_Test (Aclida_Help_Pipeline_Tests.Suite);
      Result.Add_Test (Aclida_Handler_Captured_Arg_Access_Tests.Suite);
      Result.Add_Test (Aclida_Validation_Callback_Arg_Ref_Tests.Suite);
      Result.Add_Test (Aclida_Execution_Context_Narrow_Tests.Suite);
      Result.Add_Test (Aclida_Failure_Text_Bound_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Strings_Tests.Suite);
      Result.Add_Test (Aclida_Argv_Ingress_Tests.Suite);
      Result.Add_Test (Aclida_Types_Ingress_Seam_Tests.Suite);
      Result.Add_Test (Aclida_Failure_Cut_Tests.Suite);
      Result.Add_Test (Aclida_Diagnostic_Token_Cuts_Tests.Suite);
      Result.Add_Test (Aclida_Boundary_Cuts_Tests.Suite);
      Result.Add_Test (Aclida_Metadata_Table_Tests.Suite);
      Result.Add_Test (Aclida_Negated_Flag_Tests.Suite);
      Result.Add_Test (Aclida_Env_Raw_Tests.Suite);
      Result.Add_Test (Aclida_Unified_Defaults_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Hooks_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Prerequisites_Tests.Suite);
      Result.Add_Test (Aclida_Env_Tests.Suite);
      Result.Add_Test (Aclida.CLI.Environment.Oversized_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Env_Vars_Tests.Suite);
      Result.Add_Test (Aclida_Constrained_Enum_Alias_Tests.Suite);
      Result.Add_Test (Aclida_Constrained_Enum_Description_Tests.Suite);
      Result.Add_Test (Aclida_Value_Vectors_Tests.Suite);
      Result.Add_Test (Aclida_Enum_Description_Help_Tests.Suite);
      Result.Add_Test (Aclida_Value_Providers_Tests.Suite);
      Result.Add_Test (Aclida_Shortcuts_Tests.Suite);
      Result.Add_Test (Aclida_Unicode_Help_Tests.Suite);
      Result.Add_Test (Aclida_Unicode_Error_Tests.Suite);
      Result.Add_Test (Aclida_Unicode_Completion_Tests.Suite);
      Result.Add_Test (Aclida_Exit_Code_Tests.Suite);
      Result.Add_Test (Aclida_Help_Topic_Tests.Suite);
      Result.Add_Test (Aclida_Command_Serialization_Tests.Suite);
      Result.Add_Test (Aclida_Command_Serialization_Authors_Tests.Suite);
      Result.Add_Test (Aclida_Dump_Capacity_Tests.Suite);
      Result.Add_Test (Aclida_Validator_Capacity_Tests.Suite);
      Result.Add_Test (Aclida_Command_Serialization_Aclida2_Tests.Suite);
      Result.Add_Test (Aclida_Env_Prefix_Runtime_Tests.Suite);
      Result.Add_Test (Aclida_I18n_Tests.Suite);
      Result.Add_Test (Aclida_I18n_Failure_Tests.Suite);
      Result.Add_Test (Aclida_Utf8_Argv_Tests.Suite);
      Result.Add_Test (Aclida_UTF8_Test_Text_Tests.Suite);
      Result.Add_Test (Aclida_Delimiter_Dispatch_Tests.Suite);
      Result.Add_Test (Aclida_Occurrence_Policy_Tests.Suite);
      Result.Add_Test (Aclida_Option_Arity_Tests.Suite);
      Result.Add_Test (Aclida_Option_Delimiter_Tests.Suite);
      Result.Add_Test (Aclida_Optional_Value_Tests.Suite);
      Result.Add_Test (Aclida_Option_Level_Binding_Tests.Suite);
      Result.Add_Test (Aclida_Occurrence_Help_IR_Tests.Suite);
      Result.Add_Test (Aclida_Run_Reset_Tests.Suite);
      Result.Add_Test (Aclida_Short_Name_Switch_Tests.Suite);
      Result.Add_Test (Aclida_Value_State_Tests.Suite);
      Result.Add_Test (Aclida_Argument_Arena_Tests.Suite);
      Result.Add_Test (Aclida_Scoped_Env_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Booleans_Tests.Suite);
      Result.Add_Test (Aclida_Scoped_Constraints_Tests.Suite);
      Result.Add_Test (Aclida_Doc_Facts_Tests.Suite);
      Result.Add_Test (Aclida_Declaration_Checks_Tests.Suite);
      Result.Add_Test (Aclida_Radix_Literal_Tests.Suite);
      Result.Add_Test (Aclida_Help_Encoding_Tests.Suite);
      Result.Add_Test (Aclida_Captured_Run_Tests.Suite);
      Result.Add_Test (Aclida_Emergency_Exit_Tests.Suite);
      Result.Add_Test (Aclida_Lost_Reader_Tests.Suite);
      Result.Add_Test (Aclida_Diagnostics_Rendering_Tests.Suite);
      Result.Add_Test (Aclida_Level_Classification_Tests.Suite);
      Result.Add_Test (Aclida_Parse_Diagnostics_Tests.Suite);
      Result.Add_Test (Aclida_Constraint_Diagnostics_Tests.Suite);
      Result.Add_Test (Aclida_Condition_Explain_Tests.Suite);
      Result.Add_Test (Aclida_Conversion_Failure_Tests.Suite);
      Result.Add_Test (Aclida_Predicate_Handle_Tests.Suite);
      Result.Add_Test (Aclida_Application_Diagnostics_Tests.Suite);
      Result.Add_Test (Aclida_Run_Core_Tests.Suite);
      Result.Add_Test (Aclida_Root_Command_Branch_Tests.Suite);
      Result.Add_Test (Aclida_Constraint_Shapes_Tests.Suite);
      Result.Add_Test (Aclida_Help_Layout_Tests.Suite);
      Result.Add_Test (Aclida_Inherited_Help_Tests.Suite);
      Result.Add_Test (Aclida_Completion_Runtime_Tests.Suite);
      Result.Add_Test (Aclida_Shell_Backend_Tests.Suite);
      Result.Add_Test (Aclida_Help_Examples_Tests.Suite);
      Result.Add_Test (Aclida_Help_Facade_Tests.Suite);
      Result.Add_Test (Aclida_Help_Stack_Probe_Tests.Suite);
      Result.Add_Test (Aclida_Help_Configuration_Tests.Suite);
      Result.Add_Test (Aclida_Suggestion_Policy_Tests.Suite);
      Result.Add_Test (Aclida_Error_Styles_Tests.Suite);
      Result.Add_Test (Aclida_Compose_Identity_Tests.Suite);
      Result.Add_Test (Aclida_Static_Default_Value_Tests.Suite);
      Result.Add_Test (Aclida_Constraint_Introspection_Tests.Suite);
      Result.Add_Test (Aclida_Type_Info_Tests.Suite);
      return Result;
   end All_Tests;

   --  Report the AUnit status so a failed assertion or an unexpected error
   --  reaches the process exit code: Test_Runner discards it and the binary
   --  always exits 0, which let a red suite pass `gmake test` and CI.
   function Run is new AUnit.Run.Test_Runner_With_Status (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

   --  The Root_Command record and the transient Cmd.Command temporaries used
   --  inside New_Root_Command default-initialise large inline SPARK formal
   --  containers (Metadata_Map of 50 String_Type pairs, Option_Vector of 100
   --  entries, ...). On Unicode-aware string backends (e.g. VSS, UXString)
   --  each String_Type occupies ~256 bytes instead of the ~16 bytes a
   --  Standard.Unbounded_String uses, multiplying the stack pressure roughly
   --  16x. The default Linux main-thread stack of 8 MiB is then insufficient
   --  for the AUnit harness because every test re-creates a fresh fixture
   --  through Make_*_Root. Running the harness on a dedicated task with an
   --  explicit Storage_Size shields the binary from the system rlimit and
   --  keeps the suite green regardless of the chosen backend.
   --  The run status crosses the task boundary: a task's result is not the
   --  main program's, and Set_Exit_Status has to be called from the main.
   protected Status_Box is
      procedure Set (Value : AUnit.Status);
      --  Blocks until the run has finished: the status and the peak memory
      --  are read once the suite is over, not while it still runs.
      entry Get (Value : out AUnit.Status);
   private
      Seen : AUnit.Status := AUnit.Success;
      Done : Boolean := False;
   end Status_Box;

   protected body Status_Box is
      procedure Set (Value : AUnit.Status) is
      begin
         Seen := Value;
         Done := True;
      end Set;

      entry Get (Value : out AUnit.Status) when Done is
      begin
         Value := Seen;
      end Get;
   end Status_Box;

   task Test_Runner_Task
     with Storage_Size => 64 * 1024 * 1024;
   task body Test_Runner_Task is
   begin
      Status_Box.Set (Run (Reporter));
   end Test_Runner_Task;

   --  Peak resident set size of the whole run (KI-051 K1b, vss protocol step 1).
   procedure Print_Peak_Memory is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "/proc/self/status");
      while not Ada.Text_IO.End_Of_File (File) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (File);
         begin
            if Line'Length >= 6 and then Line (Line'First .. Line'First + 5) = "VmHWM:" then
               Ada.Text_IO.Put_Line (Line);
            end if;
         end;
      end loop;
      Ada.Text_IO.Close (File);
   end Print_Peak_Memory;

   Run_Status : AUnit.Status;
begin
   Status_Box.Get (Run_Status);
   Print_Peak_Memory;
   Ada.Command_Line.Set_Exit_Status
     (if Run_Status = AUnit.Success then Ada.Command_Line.Success else Ada.Command_Line.Failure);
end Aclida_Cli_Tests;
