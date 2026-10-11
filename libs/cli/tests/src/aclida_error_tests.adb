-------------------------------------------------------------------------------
--  Aclida_Error_Tests - Tests for CLI Error Message System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions;  use AUnit.Assertions;
with Ada.Strings.Fixed;
with String_Types;      use String_Types;
with Aclida.CLI.Errors; use Aclida.CLI.Errors;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Validation;

package body Aclida_Error_Tests is

   package Sug renames Aclida.CLI.Suggestions;
   package Val renames Aclida.CLI.Validation;

   --  Helper for string array creation
   function "+" (S : String) return String_Type renames To_String_Type;

   --  Check if substring exists in string
   function Contains (Source, Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Case: Error Categories
   ---------------------------------------------------------------------------
   type Category_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Category_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Category_Test_Case);

   procedure Test_Make_Basic_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Error_With_Context (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_All_Categories (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Category_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Error Category Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Category_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Make_Basic_Error'Access, AUnit.Format ("Make_Error creates basic error")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Make_Error_With_Context'Access, AUnit.Format ("Make_Error with command path context")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_All_Categories'Access, AUnit.Format ("All error categories produce valid errors")));
   end Register_Tests;

   procedure Test_Make_Basic_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err : constant CLI_Error := Make_Error (Parsing_Error, To_String_Type ("Test message"));
   begin
      Assert (Get_Category (Err) = Parsing_Error, "Category should be Parsing_Error");
      Assert (As_UTF_8 (Get_Message (Err)) = "Test message", "Message should match");
   end Test_Make_Basic_Error;

   procedure Test_Make_Error_With_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Make_Error
          (Invalid_Value, To_String_Type ("Not a number"), To_String_Type ("git commit"), To_String_Type ("--count"));
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "git commit"), "Formatted error should contain command path");
      Assert (Contains (Formatted, "--count"), "Formatted error should contain argument name");
   end Test_Make_Error_With_Context;

   procedure Test_All_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      --  Test each category creates valid error
      for Cat in Error_Category loop
         declare
            Err       : constant CLI_Error := Make_Error (Cat, To_String_Type ("Test"));
            Formatted : constant String := As_UTF_8 (Format_Error (Err));
         begin
            Assert (Get_Category (Err) = Cat, String'("Category should match for ") & Error_Category'Image (Cat));
            Assert
              (Formatted'Length > 0,
               String'("Formatted message should not be empty for ") & Error_Category'Image (Cat));
         end;
      end loop;
   end Test_All_Categories;

   ---------------------------------------------------------------------------
   --  Test Case: Suggestion Integration
   ---------------------------------------------------------------------------
   type Suggestion_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Suggestion_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Suggestion_Test_Case);

   procedure Test_Unknown_Command_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unknown_Command_No_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unknown_Option_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unknown_Option_Multiple_Suggestions (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Suggestion_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Suggestion Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Suggestion_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unknown_Command_With_Suggestion'Access, AUnit.Format ("Unknown command with suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unknown_Command_No_Suggestion'Access, AUnit.Format ("Unknown command without suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unknown_Option_With_Suggestion'Access, AUnit.Format ("Unknown option with suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unknown_Option_Multiple_Suggestions'Access, AUnit.Format ("Unknown option with multiple suggestions")));
   end Register_Tests;

   procedure Test_Unknown_Command_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid     : constant Sug.String_Array := [1 => +"commit", 2 => +"checkout", 3 => +"push"];
      Err       : constant CLI_Error := Unknown_Command_Error (To_String_Type ("comit"), Valid);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Unknown_Command, "Category should be Unknown_Command");
      Assert (Has_Suggestions (Err), "Error should have suggestions");
      Assert
        (Contains (Formatted, "error: unknown command 'comit' (a similar name exists: 'commit'"),
         "Formatted error should read ""error: unknown command 'comit' (a similar name exists: 'commit'"", got: "
         & Formatted);
   end Test_Unknown_Command_With_Suggestion;

   procedure Test_Unknown_Command_No_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid     : constant Sug.String_Array := [1 => +"commit", 2 => +"push"];
      Err       : constant CLI_Error := Unknown_Command_Error (To_String_Type ("xyz123abc"), Valid);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (not Has_Suggestions (Err), "Error should not have suggestions for very different input");
      Assert
        (Formatted = "error: unknown command 'xyz123abc'",
         "Formatted error should carry no suggestion, got: " & Formatted);
   end Test_Unknown_Command_No_Suggestion;

   procedure Test_Unknown_Option_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid     : constant Sug.String_Array := [1 => +"--verbose", 2 => +"--version", 3 => +"--help"];
      Err       : constant CLI_Error := Unknown_Option_Error (To_String_Type ("--verbos"), Valid);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Unknown_Option, "Category should be Unknown_Option");
      Assert (Has_Suggestions (Err), "Error should have suggestions");
      Assert (Contains (Formatted, "--verbose"), "Formatted error should suggest '--verbose'");
   end Test_Unknown_Option_With_Suggestion;

   procedure Test_Unknown_Option_Multiple_Suggestions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Valid     : constant Sug.String_Array := [1 => +"--cat", 2 => +"--bat", 3 => +"--rat", 4 => +"--hat"];
      Err       : constant CLI_Error := Unknown_Option_Error (To_String_Type ("--sat"), Valid);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Suggestion_Count (Err) >= 2, "Error should have multiple suggestions");
      Assert
        (Contains (Formatted, "error: unknown option '--sat' (similar names exist: "),
         "Formatted error should say 'similar names exist', got: " & Formatted);
   end Test_Unknown_Option_Multiple_Suggestions;

   ---------------------------------------------------------------------------
   --  Test Case: Context Formatting
   ---------------------------------------------------------------------------
   type Context_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Context_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Context_Test_Case);

   procedure Test_Command_Path_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Name_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_With_Command_Path_Modifier (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Hint_Toggle (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Context_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Context Formatting Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Context_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Command_Path_In_Error'Access, AUnit.Format ("Command path included in formatted error")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Argument_Name_In_Error'Access, AUnit.Format ("Argument name included in formatted error")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_With_Command_Path_Modifier'Access, AUnit.Format ("With_Command_Path modifier works")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Help_Hint_Toggle'Access, AUnit.Format ("Help hint can be toggled")));
   end Register_Tests;

   procedure Test_Command_Path_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Make_Error (Validation_Error, To_String_Type ("Invalid input"), To_String_Type ("git commit"), Empty_String);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "in command 'git commit'"), "Formatted error should contain command path");
   end Test_Command_Path_In_Error;

   procedure Test_Argument_Name_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Missing_Required_Error (To_String_Type ("--message"), True);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "--message"), "Formatted error should contain argument name");
   end Test_Argument_Name_In_Error;

   procedure Test_With_Command_Path_Modifier (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Base_Err : constant CLI_Error := Make_Error (Parsing_Error, To_String_Type ("Test"));
      Modified : constant CLI_Error := With_Command_Path (Base_Err, To_String_Type ("myapp run"));
   begin
      Assert (As_UTF_8 (Get_Command_Path (Modified)) = "myapp run", "Command path should be set by modifier");
   end Test_With_Command_Path_Modifier;

   procedure Test_Help_Hint_Toggle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: With_Help_Hint is a retained no-op in the formatter; the
      --  test pins its only observable effect (the Show_Help_Hint field) and
      --  the unchanged rendering (API decision, not a requirement)
      pragma Unreferenced (T);
      Err               : constant CLI_Error := Make_Error (Parsing_Error, To_String_Type ("Test"));
      No_Hint           : constant CLI_Error := With_Help_Hint (Err, False);
      Re_Enabled        : constant CLI_Error := With_Help_Hint (No_Hint, True);
      Formatted_With    : constant String := As_UTF_8 (Format_Error (Err));
      Formatted_Without : constant String := As_UTF_8 (Format_Error (No_Hint));
   begin
      --  Observable effect of the toggle: it flips the record field.
      Assert (Err.Show_Help_Hint, "errors default to Show_Help_Hint = True");
      Assert (not No_Hint.Show_Help_Hint, "With_Help_Hint (False) must clear Show_Help_Hint");
      Assert (Re_Enabled.Show_Help_Hint, "With_Help_Hint (True) must set Show_Help_Hint");
      --  The formatter no longer appends a "Use --help" hint: the message
      --  states the failure only, whatever the toggle says.
      Assert (Formatted_With = "error: Test", "Default formatting should be 'error: Test', got: " & Formatted_With);
      Assert
        (Formatted_Without = Formatted_With,
         "The formatter must ignore Show_Help_Hint and render identically, got: " & Formatted_Without);
   end Test_Help_Hint_Toggle;

   ---------------------------------------------------------------------------
   --  Test Case: Factory Functions
   ---------------------------------------------------------------------------
   type Factory_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Factory_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Factory_Test_Case);

   procedure Test_Missing_Required_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arity_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Invalid_Value_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Relationship_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parsing_Error_With_Position (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Factory_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Error Factory Function Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Factory_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Missing_Required_Error'Access, AUnit.Format ("Missing_Required_Error factory")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Arity_Error'Access, AUnit.Format ("Arity_Error factory")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Invalid_Value_Error'Access, AUnit.Format ("Invalid_Value_Error factory")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Relationship_Error'Access, AUnit.Format ("Relationship_Error factory")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parsing_Error_With_Position'Access, AUnit.Format ("Parsing_Error_Create with position")));
   end Register_Tests;

   procedure Test_Missing_Required_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err_Arg : constant CLI_Error := Missing_Required_Error (To_String_Type ("filename"), False);
      Err_Opt : constant CLI_Error := Missing_Required_Error (To_String_Type ("--output"), True);
      Fmt_Arg : constant String := As_UTF_8 (Format_Error (Err_Arg));
      Fmt_Opt : constant String := As_UTF_8 (Format_Error (Err_Opt));
   begin
      Assert (Get_Category (Err_Arg) = Missing_Required, "Category should be Missing_Required");
      Assert (Contains (Fmt_Arg, "argument"), "Argument error should mention 'argument'");
      Assert (Contains (Fmt_Opt, "option"), "Option error should mention 'option'");
   end Test_Missing_Required_Error;

   procedure Test_Arity_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Arity_Error (To_String_Type ("files"), To_String_Type ("1..3"), 5);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Arity_Mismatch, "Category should be Arity_Mismatch");
      Assert (Contains (Formatted, "1..3"), "Should mention expected arity");
      Assert (Contains (Formatted, "5"), "Should mention actual count");
   end Test_Arity_Error;

   procedure Test_Invalid_Value_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Invalid_Value_Error (To_String_Type ("--port"), To_String_Type ("abc"), To_String_Type ("integer"));
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Invalid_Value, "Category should be Invalid_Value");
      Assert (Contains (Formatted, "abc"), "Should mention the invalid value");
      Assert (Contains (Formatted, "integer"), "Should mention expected type");
   end Test_Invalid_Value_Error;

   procedure Test_Relationship_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Relationship_Error
          (To_String_Type ("--quiet and --verbose cannot be used together"), To_String_Type ("--quiet, --verbose"));
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Relationship_Violation, "Category should be Relationship_Violation");
      Assert (Contains (Formatted, "--quiet"), "Should mention first option");
      Assert (Contains (Formatted, "--verbose"), "Should mention second option");
   end Test_Relationship_Error;

   procedure Test_Parsing_Error_With_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Parsing_Error_Create (To_String_Type ("Unexpected token"), 15);
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Parsing_Error, "Category should be Parsing_Error");
      Assert (Contains (Formatted, "position 15"), "Should mention position");
   end Test_Parsing_Error_With_Position;

   ---------------------------------------------------------------------------
   --  Test Case: Validation Conversion
   ---------------------------------------------------------------------------
   type Validation_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validation_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validation_Test_Case);

   procedure Test_From_Validation_Result_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_From_Validation_Result_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_From_Aggregate_Result (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_From_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validation_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validation Conversion Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validation_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_From_Validation_Result_Failure'Access, AUnit.Format ("From_Validation_Result with failure")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_From_Validation_Result_Success'Access, AUnit.Format ("From_Validation_Result with success")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_From_Aggregate_Result'Access, AUnit.Format ("From_Aggregate_Result with multiple errors")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_From_Aggregate_Empty'Access, AUnit.Format ("From_Aggregate_Result with no errors")));
   end Register_Tests;

   procedure Test_From_Validation_Result_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Val_Result : constant Val.Validation_Result := Val.Validation_Failure (To_String_Type ("Value must be positive"));
      Err        : constant CLI_Error :=
        From_Validation_Result (Val_Result, To_String_Type ("count"), To_String_Type ("-5"));
   begin
      Assert (Get_Category (Err) = Validation_Error, "Category should be Validation_Error");
      Assert (As_UTF_8 (Get_Argument_Name (Err)) = "count", "Argument name should be preserved");
      Assert (Contains (As_UTF_8 (Format_Error (Err)), "positive"), "Error message should contain validation message");
   end Test_From_Validation_Result_Failure;

   procedure Test_From_Validation_Result_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Val_Result : constant Val.Validation_Result := Val.Validation_Success;
      Err        : constant CLI_Error :=
        From_Validation_Result (Val_Result, To_String_Type ("count"), To_String_Type ("5"));
   begin
      Assert (Err = No_Error, "Success result should produce No_Error");
   end Test_From_Validation_Result_Success;

   procedure Test_From_Aggregate_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Agg : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Val.Add_Error (Agg, To_String_Type ("Value too small"));
      Val.Add_Error (Agg, To_String_Type ("Value must be even"));

      declare
         Errors : constant CLI_Error_Array :=
           From_Aggregate_Result (Agg, To_String_Type ("number"), To_String_Type ("3"));
      begin
         Assert (Errors'Length = 2, "Should produce two errors");
         Assert (Get_Category (Errors (1)) = Validation_Error, "First error should be Validation_Error");
         Assert (Get_Category (Errors (2)) = Validation_Error, "Second error should be Validation_Error");
      end;
   end Test_From_Aggregate_Result;

   procedure Test_From_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Agg    : constant Val.Aggregate_Result := Val.Create_Aggregate;
      Errors : constant CLI_Error_Array := From_Aggregate_Result (Agg, To_String_Type ("x"), Empty_String);
   begin
      Assert (Errors'Length = 0, "Empty aggregate should produce empty array");
   end Test_From_Aggregate_Empty;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Messages
   ---------------------------------------------------------------------------
   type Custom_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Custom_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Custom_Test_Case);

   procedure Test_Set_Custom_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Single_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Multiple_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Repeated_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Custom_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Message Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Custom_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Set_Custom_Message'Access, AUnit.Format ("Set_Custom_Message overrides default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Single_Placeholder'Access, AUnit.Format ("Template with single placeholder")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Multiple_Placeholders'Access, AUnit.Format ("Template with multiple placeholders")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Repeated_Placeholder'Access, AUnit.Format ("Template with repeated placeholder")));
   end Register_Tests;

   procedure Test_Set_Custom_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Base      : constant CLI_Error := Make_Error (Parsing_Error, To_String_Type ("Default message"));
      Custom    : constant CLI_Error := Set_Custom_Message (Base, To_String_Type ("My custom error"));
      Formatted : constant String := As_UTF_8 (Format_Error (Custom));
   begin
      Assert (Has_Custom_Message (Custom), "Should have custom message flag");
      Assert (Formatted = "My custom error", "Formatted should return custom message exactly");
   end Test_Set_Custom_Message;

   procedure Test_Template_Single_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Template : constant String_Type := To_String_Type ("Invalid value for {name}");
      Subs     : constant Substitution_Array := [1 => Make_Sub (To_String_Type ("{name}"), To_String_Type ("count"))];
      Result   : constant String := As_UTF_8 (Format_With_Template (Template, Subs));
   begin
      Assert (Result = "Invalid value for count", "Template should substitute placeholder");
   end Test_Template_Single_Placeholder;

   procedure Test_Template_Multiple_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Template : constant String_Type := To_String_Type ("Argument {name}: expected {expected}, got {got}");
      Subs     : constant Substitution_Array :=
        [Make_Sub (To_String_Type ("{name}"), To_String_Type ("port")),
         Make_Sub (To_String_Type ("{expected}"), To_String_Type ("1-65_535")),
         Make_Sub (To_String_Type ("{got}"), To_String_Type ("70000"))];
      Result   : constant String := As_UTF_8 (Format_With_Template (Template, Subs));
   begin
      Assert (Contains (Result, "port"), "Should contain name substitution");
      Assert (Contains (Result, "1-65_535"), "Should contain expected substitution");
      Assert (Contains (Result, "70000"), "Should contain got substitution");
   end Test_Template_Multiple_Placeholders;

   procedure Test_Template_Repeated_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Template : constant String_Type := To_String_Type ("{name} is {name}");
      Subs     : constant Substitution_Array := [1 => Make_Sub (To_String_Type ("{name}"), To_String_Type ("foo"))];
      Result   : constant String := As_UTF_8 (Format_With_Template (Template, Subs));
   begin
      Assert (Result = "foo is foo", "Should substitute all occurrences");
   end Test_Template_Repeated_Placeholder;

   ---------------------------------------------------------------------------
   --  Test Case: Edge Cases
   ---------------------------------------------------------------------------
   type Edge_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Edge_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Edge_Test_Case);

   procedure Test_Empty_Context (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Error_Constant (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Colored_Output (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Edge_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Edge Case Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Edge_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Context'Access, AUnit.Format ("Error with empty context")));
      AUnit.Test_Cases.Add_Routine (T, (Test_No_Error_Constant'Access, AUnit.Format ("No_Error constant is valid")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Colored_Output'Access, AUnit.Format ("Colored output contains ANSI codes")));
   end Register_Tests;

   procedure Test_Empty_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Make_Error (Parsing_Error, To_String_Type ("Simple error"));
      Formatted : constant String := As_UTF_8 (Format_Error (Err));
   begin
      Assert (As_UTF_8 (Get_Command_Path (Err)) = "", "Command path should be empty");
      Assert (As_UTF_8 (Get_Argument_Name (Err)) = "", "Argument name should be empty");
      Assert (Contains (Formatted, "Simple error"), "Should still contain error message");
   end Test_Empty_Context;

   procedure Test_No_Error_Constant (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (not Has_Suggestions (No_Error), "No_Error should not have suggestions");
      Assert (not Has_Custom_Message (No_Error), "No_Error should not have custom message");
      Assert (As_UTF_8 (Get_Message (No_Error)) = "", "No_Error message should be empty");
   end Test_No_Error_Constant;

   procedure Test_Colored_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Err     : constant CLI_Error :=
        Make_Error (Invalid_Value, To_String_Type ("Test error"), To_String_Type ("myapp"), To_String_Type ("--opt"));
      Colored : constant String := As_UTF_8 (Format_Error_Color (Err));
      ESC     : constant Character := Character'Val (27);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Colored, [1 => ESC]) > 0,
         "Colored output should contain ESC character for ANSI codes");
   end Test_Colored_Output;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Category_Test_Case);
      Result.Add_Test (new Suggestion_Test_Case);
      Result.Add_Test (new Context_Test_Case);
      Result.Add_Test (new Factory_Test_Case);
      Result.Add_Test (new Validation_Test_Case);
      Result.Add_Test (new Custom_Test_Case);
      Result.Add_Test (new Edge_Test_Case);
      return Result;
   end Suite;

end Aclida_Error_Tests;
