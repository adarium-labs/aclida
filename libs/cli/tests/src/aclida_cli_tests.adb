-------------------------------------------------------------------------------
--  Aclida_Cli_Tests - Test Runner for Aclida CLI Library
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;
with Aclida_Types_Constrained_Integers_Tests;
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
with Aclida_Completion_Tests;
with Aclida_Arity_Tests;
with Aclida_Command_Tests;
with Aclida_Command_Options_Tests;
with Aclida_Execution_Tests;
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
with Aclida_Types_Constrained_Strings_Tests;
with Aclida_Defaults_Help_Tests;
with Aclida_Defaults_Errors_Tests;
with Aclida_Defaults_Completion_Tests;
with Aclida_Defaults_Parsing_Tests;
with Aclida_Defaults_Commands_Tests;
with Aclida_CLI_Hooks_Tests;
with Aclida_CLI_Prerequisites_Tests;

procedure Aclida_Cli_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Types_Constrained_Integers_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Floats_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Fixed_Point_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Enumerations_Tests.Suite);
      Result.Add_Test (Aclida_Types_Constrained_Modular_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Parsing_Lexer_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Parsing_Parser_Tests.Suite);
      Result.Add_Test (Aclida_Validation_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Constraints_Tests.Suite);
      Result.Add_Test (Aclida_Typed_Relationships_Tests.Suite);
      Result.Add_Test (Aclida_Suggestions_Tests.Suite);
      Result.Add_Test (Aclida_Completion_Tests.Suite);
      Result.Add_Test (Aclida_Arity_Tests.Suite);
      Result.Add_Test (Aclida_Command_Tests.Suite);
      Result.Add_Test (Aclida_Command_Options_Tests.Suite);
      Result.Add_Test (Aclida_Execution_Tests.Suite);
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
      Result.Add_Test (Aclida_Types_Constrained_Strings_Tests.Suite);
      Result.Add_Test (Aclida_Defaults_Help_Tests.Suite);
      Result.Add_Test (Aclida_Defaults_Errors_Tests.Suite);
      Result.Add_Test (Aclida_Defaults_Completion_Tests.Suite);
      Result.Add_Test (Aclida_Defaults_Parsing_Tests.Suite);
      Result.Add_Test (Aclida_Defaults_Commands_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Hooks_Tests.Suite);
      Result.Add_Test (Aclida_CLI_Prerequisites_Tests.Suite);
      return Result;
   end All_Tests;

   procedure Run is new AUnit.Run.Test_Runner (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   Run (Reporter);
end Aclida_Cli_Tests;
