-------------------------------------------------------------------------------
--  Aclida_Env_Mapping_Tests - Tests for Environment Variable Mapping API (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-SHELL-002)
--    @relation(FUNC-SHELL-002-A)
--    @relation(FUNC-SHELL-002-B)
--    @relation(FUNC-SHELL-002-C)
--    @relation(FUNC-SHELL-002-D)
--    @relation(FUNC-SHELL-002-F)
--    @relation(FUNC-SHELL-002-G)
--    @relation(FUNC-SHELL-002-H)

with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Errors;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Env_Mapping_Tests is

   package Args renames Aclida.CLI.Arguments;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package VS renames Aclida.CLI.Value_Source;
   package Errs renames Aclida.CLI.Errors;
   package RC renames Aclida.CLI.Commands.Root_Command;
   use type VS.Value_Source;
   use type Errs.Error_Category;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  Helper: check if a plain string contains a substring
   function Contains (Source, Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Case: Arguments Env fields (FUNC-SHELL-002-A, -B, -G, -F)
   ---------------------------------------------------------------------------

   type Argument_Env_Fields_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Env_Fields_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Env_Fields_Test);

   --  @relation(FUNC-SHELL-002-A)
   procedure Test_Set_Env_Name_Stores_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Set_Env_Name_Sets_Explicit_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Default_Env_Is_Not_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-G)
   procedure Test_Default_Sensitive_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-G)
   procedure Test_Set_Sensitive_True (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Default_Allow_Empty_Env_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Set_Allow_Empty_Env_True (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Argument_Env_Fields_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Argument Env Fields Tests (FUNC-SHELL-002-A/B/G/F)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Env_Fields_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Env_Name_Stores_Name'Access,
          AUnit.Format ("Set_Env_Name: stored name is retrievable"))); --  @relation(FUNC-SHELL-002-A)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Env_Name_Sets_Explicit_Flag'Access,
          AUnit.Format ("Set_Env_Name: marks Env_Is_Explicit as True"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Env_Is_Not_Explicit'Access,
          AUnit.Format ("New argument: Is_Env_Explicit defaults to False"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Sensitive_Is_False'Access,
          AUnit.Format ("New argument: Is_Sensitive defaults to False"))); --  @relation(FUNC-SHELL-002-G)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Sensitive_True'Access,
          AUnit.Format ("Set_Sensitive True: Is_Sensitive returns True"))); --  @relation(FUNC-SHELL-002-G)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Allow_Empty_Env_Is_False'Access,
          AUnit.Format ("New argument: Has_Allow_Empty_Env defaults to False"))); --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Allow_Empty_Env_True'Access,
          AUnit.Format ("Set_Allow_Empty_Env True: Has_Allow_Empty_Env returns True"))); --  @relation(FUNC-SHELL-002-F)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Env_Name_Stores_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set_Env_Name/Get_Env_Name storage round-trip; the explicit-name API is review-verified
      --  llr_20_shell.2 and no precedence over derivation (llr_18_env_prefix_binding.4) is exercised
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"token", Description => +"API token");
   begin
      Args.Set_Env_Name (Opt.all, +"APP_TOKEN");
      Assert
        (To_Latin_1 (Args.Get_Env_Name (Opt)) = "APP_TOKEN",
         "Get_Env_Name should return 'APP_TOKEN' after Set_Env_Name");
   end Test_Set_Env_Name_Stores_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Env_Name_Sets_Explicit_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Is_Env_Explicit marker storage; no precedence over derivation (llr_18_env_prefix_binding.4) is
      --  exercised
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"token", Description => +"API token");
   begin
      Args.Set_Env_Name (Opt.all, +"APP_TOKEN");
      Assert (Args.Is_Env_Explicit (Opt), "Is_Env_Explicit must be True after calling Set_Env_Name");
   end Test_Set_Env_Name_Sets_Explicit_Flag;

   --  -------------------------------------------------------------------------

   procedure Test_Default_Env_Is_Not_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: default of the Is_Env_Explicit marker is not stated by any test-verified LLR
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"port", Description => +"Port number");
   begin
      Assert (not Args.Is_Env_Explicit (Opt), "Is_Env_Explicit must default to False for newly created options");
   end Test_Default_Env_Is_Not_Explicit;

   --  -------------------------------------------------------------------------

   procedure Test_Default_Sensitive_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the not-sensitive default is not stated by any test-verified LLR; no redaction asserted
      --  (llr_20_shell.7)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"password", Description => +"Password");
   begin
      Assert (not Args.Is_Sensitive (Opt), "Is_Sensitive must default to False for newly created options");
   end Test_Default_Sensitive_Is_False;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Sensitive_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.7
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"password", Description => +"Password");
   begin
      Args.Set_Sensitive (Opt.all, True);
      Assert (Args.Is_Sensitive (Opt), "Is_Sensitive must be True after Set_Sensitive (True)");
   end Test_Set_Sensitive_True;

   --  -------------------------------------------------------------------------

   procedure Test_Default_Allow_Empty_Env_Is_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Allow_Empty_Env storage default; no empty-value binding exercised (llr_18_env_prefix_binding.3)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name", Description => +"Name");
   begin
      Assert (not Args.Has_Allow_Empty_Env (Opt), "Has_Allow_Empty_Env must default to False");
   end Test_Default_Allow_Empty_Env_Is_False;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Allow_Empty_Env_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Allow_Empty_Env setter storage; no empty-value binding exercised (llr_18_env_prefix_binding.3)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name", Description => +"Name");
   begin
      Args.Set_Allow_Empty_Env (Opt.all, True);
      Assert (Args.Has_Allow_Empty_Env (Opt), "Has_Allow_Empty_Env must be True after Set_Allow_Empty_Env (True)");
   end Test_Set_Allow_Empty_Env_True;

   ---------------------------------------------------------------------------
   --  Test Case: Value_Source precedence enum (FUNC-SHELL-002-C)
   ---------------------------------------------------------------------------

   type Value_Source_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_Source_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Value_Source_Test);

   --  @relation(FUNC-SHELL-002-C)
   procedure Test_Default_Value_Source_Is_Unset (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-C)
   procedure Test_Set_Value_Source_CLI (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-C)
   procedure Test_Set_Value_Source_Environment (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-C)
   procedure Test_Set_Value_Source_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-C)
   procedure Test_CLI_Enum_Ordinal_Before_Environment (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Value_Source_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Value_Source Precedence Tests (FUNC-SHELL-002-C)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Value_Source_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Value_Source_Is_Unset'Access,
          AUnit.Format ("Default Value_Source is Unset"))); --  @relation(FUNC-SHELL-002-C)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Value_Source_CLI'Access,
          AUnit.Format ("Set_Value_Source: CLI is stored"))); --  @relation(FUNC-SHELL-002-C)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Value_Source_Environment'Access,
          AUnit.Format ("Set_Value_Source: Environment is stored"))); --  @relation(FUNC-SHELL-002-C)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Value_Source_Default'Access,
          AUnit.Format ("Set_Value_Source: Default is stored"))); --  @relation(FUNC-SHELL-002-C)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_CLI_Enum_Ordinal_Before_Environment'Access,
          AUnit.Format ("CLI enum literal precedes Environment in precedence order"))); --  @relation(FUNC-SHELL-002-C)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Default_Value_Source_Is_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Unset Value_Source default is not stated by any test-verified LLR
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"port", Description => +"Port");
   begin
      Assert (Args.Get_Value_Source (Opt) = VS.Unset, "Freshly created option must have Value_Source = Unset");
   end Test_Default_Value_Source_Is_Unset;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Value_Source_CLI (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set/Get_Value_Source storage round-trip; no precedence resolution (llr_20_shell.3)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"port", Description => +"Port");
   begin
      Args.Set_Value_Source (Opt.all, VS.CLI);
      Assert (Args.Get_Value_Source (Opt) = VS.CLI, "Value_Source must be CLI after Set_Value_Source (CLI)");
   end Test_Set_Value_Source_CLI;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Value_Source_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set/Get_Value_Source storage round-trip; no precedence resolution (llr_20_shell.3)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"port", Description => +"Port");
   begin
      Args.Set_Value_Source (Opt.all, VS.Environment);
      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "Value_Source must be Environment after Set_Value_Source (Environment)");
   end Test_Set_Value_Source_Environment;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Value_Source_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set/Get_Value_Source storage round-trip; no precedence resolution (llr_20_shell.3)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"port", Description => +"Port");
   begin
      Args.Set_Value_Source (Opt.all, VS.Default);
      Assert
        (Args.Get_Value_Source (Opt) = VS.Default, "Value_Source must be Default after Set_Value_Source (Default)");
   end Test_Set_Value_Source_Default;

   --  -------------------------------------------------------------------------

   --  Verifies the enumeration order in Value_Source (FUNC-SHELL-002-C requires
   --  CLI > Environment > Default in precedence, which maps to CLI < Environment
   --  in Ada enumeration order — lower position = higher priority).
   procedure Test_CLI_Enum_Ordinal_Before_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Value_Source literal order only; no value is resolved, so the precedence of llr_20_shell.3 is not
      --  exercised
      pragma Unreferenced (T);
   begin
      Assert
        (VS.Value_Source'Pos (VS.CLI) < VS.Value_Source'Pos (VS.Environment),
         "CLI enum literal must have a lower ordinal than Environment (higher priority)");
      Assert
        (VS.Value_Source'Pos (VS.Environment) < VS.Value_Source'Pos (VS.Default),
         "Environment enum literal must have a lower ordinal than Default (higher priority)");
   end Test_CLI_Enum_Ordinal_Before_Environment;

   ---------------------------------------------------------------------------
   --  Test Case: Error categories for env-related failures (FUNC-SHELL-002-D, -F)
   ---------------------------------------------------------------------------

   type Env_Error_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Error_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Error_Test);

   --  @relation(FUNC-SHELL-002-D)
   procedure Test_Invalid_Env_Value_Error_Has_Correct_Category (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-D) @relation(FUNC-SHELL-002-G)
   procedure Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-D)
   procedure Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Missing_Required_With_Env_Hint_Has_Correct_Category (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Missing_Required_With_Env_Hint_Includes_Env_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-F)
   procedure Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Error_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env Error Category Tests (FUNC-SHELL-002-D/F)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Error_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Invalid_Env_Value_Error_Has_Correct_Category'Access,
          AUnit.Format ("Invalid_Env_Value_Error: category is Invalid_Env_Value"))); --  @relation(FUNC-SHELL-002-D)
      --  @relation(FUNC-SHELL-002-D) @relation(FUNC-SHELL-002-G)
      --  @relation(FUNC-SHELL-002-D) @relation(FUNC-SHELL-002-G)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value'Access,
          AUnit.Format ("Invalid_Env_Value_Error: Sensitive=True redacts the value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value'Access,
          AUnit.Format ("Invalid_Env_Value_Error: Sensitive=False shows the value"))); --  @relation(FUNC-SHELL-002-D)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Missing_Required_With_Env_Hint_Has_Correct_Category'Access,
          AUnit.Format ("Missing_Required_With_Env_Hint: category is Missing_Required_With_Env_Hint")));
      --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Missing_Required_With_Env_Hint_Includes_Env_Name'Access,
          AUnit.Format ("Missing_Required_With_Env_Hint: formatted message contains env name")));
      --  @relation(FUNC-SHELL-002-F)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully'Access,
          AUnit.Format ("Missing_Required_With_Env_Hint: empty env name degrades to basic message")));
   --  @relation(FUNC-SHELL-002-F)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Invalid_Env_Value_Error_Has_Correct_Category (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Invalid_Env_Value error category is stated by review-verified llr_20_shell.4
      pragma Unreferenced (T);
      Err : constant Errs.CLI_Error :=
        Errs.Invalid_Env_Value_Error
          (Argument_Name => +"port",
           Env_Name      => +"MYAPP_PORT",
           Value         => +"abc",
           Expected_Type => +"integer",
           Sensitive     => False);
   begin
      Assert (Errs.Get_Category (Err) = Errs.Invalid_Env_Value, "Category must be Invalid_Env_Value");
   end Test_Invalid_Env_Value_Error_Has_Correct_Category;

   --  -------------------------------------------------------------------------

   procedure Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.7
      pragma Unreferenced (T);
      Err       : constant Errs.CLI_Error :=
        Errs.Invalid_Env_Value_Error
          (Argument_Name => +"token",
           Env_Name      => +"MYAPP_TOKEN",
           Value         => +"super-secret-value",
           Expected_Type => +"string",
           Sensitive     => True);
      Formatted : constant String := As_UTF_8 (Errs.Format_Error (Err));
   begin
      Assert
        (not Contains (Formatted, "super-secret-value"),
         "Sensitive error message must NOT contain the raw value 'super-secret-value'");
      Assert
        (Contains (Formatted, "redacted") or else Contains (Formatted, "<redacted>"),
         "Sensitive error message should indicate the value was redacted");
   end Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value;

   --  -------------------------------------------------------------------------

   procedure Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a non-sensitive env error naming its source is stated by review-verified llr_20_shell.4
      pragma Unreferenced (T);
      Err       : constant Errs.CLI_Error :=
        Errs.Invalid_Env_Value_Error
          (Argument_Name => +"port",
           Env_Name      => +"MYAPP_PORT",
           Value         => +"abc",
           Expected_Type => +"integer",
           Sensitive     => False);
      Formatted : constant String := As_UTF_8 (Errs.Format_Error (Err));
   begin
      --  The error must reference the env var name as source
      Assert (Contains (Formatted, "MYAPP_PORT"), "Non-sensitive error must contain the env var name 'MYAPP_PORT'");
   end Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value;

   --  -------------------------------------------------------------------------

   procedure Test_Missing_Required_With_Env_Hint_Has_Correct_Category (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: error-category accessor of the constructor; neither the env-hinted message nor the
      --  required-satisfaction rule of llr_20_shell.6 is asserted
      pragma Unreferenced (T);
      Err : constant Errs.CLI_Error :=
        Errs.Missing_Required_With_Env_Hint_Error
          (Argument_Name => +"token", Is_Option => True, Effective_Env_Name => +"MYAPP_TOKEN");
   begin
      Assert
        (Errs.Get_Category (Err) = Errs.Missing_Required_With_Env_Hint,
         "Category must be Missing_Required_With_Env_Hint");
   end Test_Missing_Required_With_Env_Hint_Has_Correct_Category;

   --  -------------------------------------------------------------------------

   procedure Test_Missing_Required_With_Env_Hint_Includes_Env_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.6
      pragma Unreferenced (T);
      Err       : constant Errs.CLI_Error :=
        Errs.Missing_Required_With_Env_Hint_Error
          (Argument_Name => +"token", Is_Option => True, Effective_Env_Name => +"MYAPP_TOKEN");
      Formatted : constant String := As_UTF_8 (Errs.Format_Error (Err));
   begin
      Assert
        (Contains (Formatted, "MYAPP_TOKEN"),
         "Formatted missing-required error must include env var name hint 'MYAPP_TOKEN'");
   end Test_Missing_Required_With_Env_Hint_Includes_Env_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers none: degradation with an empty env name is not stated by any test-verified LLR
      pragma Unreferenced (T);
      Err       : constant Errs.CLI_Error :=
        Errs.Missing_Required_With_Env_Hint_Error
          (Argument_Name => +"token", Is_Option => True, Effective_Env_Name => Empty_String);
      Formatted : constant String := As_UTF_8 (Errs.Format_Error (Err));
   begin
      --  Must not crash; must still mention the argument name
      Assert
        (Contains (Formatted, "token"), "Degraded missing-required error must still mention argument name 'token'");
   end Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully;

   ---------------------------------------------------------------------------
   --  Test Case: Root_Command Env_Prefix (FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   type Root_Prefix_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Root_Prefix_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Root_Prefix_Test);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Default_Env_Prefix_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Set_Env_Prefix_Is_Retrievable (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-B)
   procedure Test_Set_Env_Prefix_Empty_Disables_Auto_Naming (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Root_Prefix_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Root_Command Env_Prefix Tests (FUNC-SHELL-002-B)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Root_Prefix_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Env_Prefix_Is_Empty'Access,
          AUnit.Format ("Root_Command: Env_Prefix defaults to empty string"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Env_Prefix_Is_Retrievable'Access,
          AUnit.Format
            ("Root_Command: Set_Env_Prefix value is returned by Get_Env_Prefix"))); --  @relation(FUNC-SHELL-002-B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Env_Prefix_Empty_Disables_Auto_Naming'Access,
          AUnit.Format ("Root_Command: empty prefix disables auto naming (Get_Env_Prefix = empty)")));
   --  @relation(FUNC-SHELL-002-B)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Default_Env_Prefix_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"myapp", Description => +"test app");
   begin
      Assert (Length (RC.Get_Env_Prefix (Root)) = 0, "Env_Prefix must default to empty string on a new Root_Command");
   end Test_Default_Env_Prefix_Is_Empty;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Env_Prefix_Is_Retrievable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"myapp", Description => +"test app");
   begin
      RC.Set_Env_Prefix (Root, +"MYAPP");
      Assert
        (To_Latin_1 (RC.Get_Env_Prefix (Root)) = "MYAPP", "Get_Env_Prefix should return 'MYAPP' after Set_Env_Prefix");
   end Test_Set_Env_Prefix_Is_Retrievable;

   --  -------------------------------------------------------------------------

   procedure Test_Set_Env_Prefix_Empty_Disables_Auto_Naming (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Env_Prefix after a reset to empty; no derivation is attempted, so the disabling of
      --  llr_18_env_prefix_binding.4 is not exercised
      pragma Unreferenced (T);
      Root : constant RC.Root_Command_Access := RC.New_Root_Command (Name => +"myapp", Description => +"test app");
   begin
      RC.Set_Env_Prefix (Root, +"MYAPP");
      RC.Set_Env_Prefix (Root, Empty_String);
      Assert
        (Length (RC.Get_Env_Prefix (Root)) = 0, "Setting prefix to empty string must return empty from Get_Env_Prefix");
   end Test_Set_Env_Prefix_Empty_Disables_Auto_Naming;

   ---------------------------------------------------------------------------
   --  Test Case: Sensitive argument env-sourced values (FUNC-SHELL-002-G)
   ---------------------------------------------------------------------------

   type Sensitive_Value_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Sensitive_Value_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Sensitive_Value_Test);

   --  @relation(FUNC-SHELL-002-G)
   procedure Test_Sensitive_Flag_On_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-G)
   procedure Test_Non_Sensitive_Flag_On_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-G)
   procedure Test_Sensitive_Does_Not_Affect_Env_Name_Storage (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Sensitive_Value_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Sensitive Value Tests (FUNC-SHELL-002-G)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Sensitive_Value_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Flag_On_Argument'Access,
          AUnit.Format ("Is_Sensitive returns True after Set_Sensitive(True)"))); --  @relation(FUNC-SHELL-002-G)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_Sensitive_Flag_On_Argument'Access,
          AUnit.Format ("Is_Sensitive returns False after Set_Sensitive(False)"))); --  @relation(FUNC-SHELL-002-G)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Does_Not_Affect_Env_Name_Storage'Access,
          AUnit.Format ("Sensitive flag does not affect Env_Name storage"))); --  @relation(FUNC-SHELL-002-G)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Sensitive_Flag_On_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.7
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"api-key", Description => +"API key");
   begin
      Args.Set_Sensitive (Opt.all, True);
      Assert (Args.Is_Sensitive (Opt), "Is_Sensitive must be True after Set_Sensitive (True)");
   end Test_Sensitive_Flag_On_Argument;

   --  -------------------------------------------------------------------------

   procedure Test_Non_Sensitive_Flag_On_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: un-marking via Set_Sensitive (False) is not stated by any test-verified LLR; no redaction asserted
      --  (llr_20_shell.7)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name", Description => +"Name");
   begin
      Args.Set_Sensitive (Opt.all, True);
      Args.Set_Sensitive (Opt.all, False);
      Assert (not Args.Is_Sensitive (Opt), "Is_Sensitive must be False after Set_Sensitive (False)");
   end Test_Non_Sensitive_Flag_On_Argument;

   --  -------------------------------------------------------------------------

   procedure Test_Sensitive_Does_Not_Affect_Env_Name_Storage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: env-name storage independent of the sensitive marker is not stated by any test-verified LLR
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"api-key", Description => +"API key");
   begin
      Args.Set_Env_Name (Opt.all, +"MYAPP_API_KEY");
      Args.Set_Sensitive (Opt.all, True);
      --  Env name must be unaffected by the sensitive flag
      Assert
        (To_Latin_1 (Args.Get_Env_Name (Opt)) = "MYAPP_API_KEY",
         "Env name must remain 'MYAPP_API_KEY' after setting sensitive flag");
   end Test_Sensitive_Does_Not_Affect_Env_Name_Storage;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Env_Fields_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_Source_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Error_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Root_Prefix_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Sensitive_Value_Test));
      return Result;
   end Suite;

end Aclida_Env_Mapping_Tests;
