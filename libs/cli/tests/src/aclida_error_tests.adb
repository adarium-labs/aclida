-------------------------------------------------------------------------------
--  Aclida_Error_Tests - Tests for CLI Error Message System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with Aclida_Candidate_Words;
with Aclida.Containers.String_Vectors;
with AUnit.Assertions;  use AUnit.Assertions;
with Ada.Strings.Fixed;
with Aclida.CLI.Errors; use Aclida.CLI.Errors;
with Aclida.UTF_8;
with Aclida.CLI.Validation;

package body Aclida_Error_Tests is

   package Val renames Aclida.CLI.Validation;

   --  The UTF-8 text of a literal (the octets are unchanged).
   function Utf8 (S : String) return Aclida.UTF_8.UTF_8_String
   is (S);

   --  A UTF-8 text as a Standard.String (the octets are unchanged).
   function Plain (S : String) return String
   is (S);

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
      --@covers none: Make_Error/Get_Category/Get_Message round-trip; no test-verified LLR states this legacy API
      pragma Unreferenced (T);
      Err : constant CLI_Error := Make_Error (Parsing_Error, Utf8 ("Test message"));
   begin
      Assert (Get_Category (Err) = Parsing_Error, "Category should be Parsing_Error");
      Assert (Plain (Get_Message (Err)) = "Test message", "Message should match");
   end Test_Make_Basic_Error;

   procedure Test_Make_Error_With_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Make_Error/Format_Error carry context; no test-verified LLR states this legacy formatting
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Make_Error (Invalid_Value, Utf8 ("Not a number"), Utf8 ("git commit"), Utf8 ("--count"));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "git commit"), "Formatted error should contain command path");
      Assert (Contains (Formatted, "--count"), "Formatted error should contain argument name");
   end Test_Make_Error_With_Context;

   procedure Test_All_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: loops Error_Category constructing/formatting each; no test-verified LLR states that enumeration
      pragma Unreferenced (T);
   begin
      --  Test each category creates valid error
      for Cat in Error_Category loop
         declare
            Err       : constant CLI_Error := Make_Error (Cat, Utf8 ("Test"));
            Formatted : constant String := Plain (Format_Error (Err));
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
   procedure Test_Suggest_Max_Count_Default_Policy (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Suggest_Order_Distance_Then_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Suggest_Equal_Distance_Ordered_By_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Suggest_Distance_Limit_From_Input_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Suggest_Case_Insensitive_Match (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Suggest_Deduplicates_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class);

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
        (T, (Test_Suggest_Max_Count_Default_Policy'Access, AUnit.Format ("Default count cap of 3")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Suggest_Order_Distance_Then_Name'Access, AUnit.Format ("Distance then name order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Suggest_Equal_Distance_Ordered_By_Name'Access, AUnit.Format ("Equal distance name order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Suggest_Distance_Limit_From_Input_Length'Access, AUnit.Format ("Length-derived distance limit")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Suggest_Case_Insensitive_Match'Access, AUnit.Format ("Case-insensitive match")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Suggest_Deduplicates_Candidates'Access, AUnit.Format ("Duplicate candidate deduplicated")));
   end Register_Tests;

   procedure Test_Unknown_Command_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid     : constant Aclida.Containers.String_Vectors.Vector :=
        Aclida_Candidate_Words.Words ("commit checkout push");
      Err       : constant CLI_Error := Unknown_Command_Error (Utf8 ("comit"), Valid);
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Unknown_Command, "Category should be Unknown_Command");
      Assert (Has_Suggestions (Err), "Error should have suggestions");
      Assert
        (Contains (Formatted, "error: unknown command 'comit' (a similar name exists: 'commit'"),
         "Formatted error should read ""error: unknown command 'comit' (a similar name exists: 'commit'"", got: "
         & Formatted);
   end Test_Unknown_Command_With_Suggestion;

   procedure Test_Unknown_Command_No_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid     : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("commit push");
      Err       : constant CLI_Error := Unknown_Command_Error (Utf8 ("xyz123abc"), Valid);
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (not Has_Suggestions (Err), "Error should not have suggestions for very different input");
      Assert
        (Formatted = "error: unknown command 'xyz123abc'",
         "Formatted error should carry no suggestion, got: " & Formatted);
   end Test_Unknown_Command_No_Suggestion;

   procedure Test_Unknown_Option_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid     : constant Aclida.Containers.String_Vectors.Vector :=
        Aclida_Candidate_Words.Words ("--verbose --version --help");
      Err       : constant CLI_Error := Unknown_Option_Error (Utf8 ("--verbos"), Valid);
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Unknown_Option, "Category should be Unknown_Option");
      Assert (Has_Suggestions (Err), "Error should have suggestions");
      Assert (Contains (Formatted, "--verbose"), "Formatted error should suggest '--verbose'");
   end Test_Unknown_Option_With_Suggestion;

   procedure Test_Suggest_Max_Count_Default_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  "test" (L = 4, length-derived limit 1): all four candidates are at
      --  distance 1; the default policy keeps at most Max_Count = 3.
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("tests text best rest");
      Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("test"), Valid);
   begin
      Assert
        (Get_Suggestion_Count (Err) = 3,
         "the default policy keeps exactly Max_Count = 3, got" & Get_Suggestion_Count (Err)'Image);
      Assert
        (Contains (Plain (Format_Error (Err)), "similar names exist:"),
         "three kept candidates render the plural suggestion prefix");
   end Test_Suggest_Max_Count_Default_Policy;

   procedure Test_Suggest_Order_Distance_Then_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  "abcdef" (L = 6, limit 2): distances 0/1/2 while the name order is the
      --  reverse of the distance order, so only a distance-then-name sort
      --  yields the asserted list.
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("abcd abcde abcdef");
      Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("abcdef"), Valid);
   begin
      Assert (Get_Suggestion_Count (Err) = 3, "all three candidates are kept");
      Assert (Plain (Name (Get_Suggestion (Err, 1))) = "abcdef", "nearest candidate first");
      Assert (Plain (Name (Get_Suggestion (Err, 2))) = "abcde", "then the distance-1 candidate");
      Assert (Plain (Name (Get_Suggestion (Err, 3))) = "abcd", "then the distance-2 candidate");
      Assert
        (Distance (Get_Suggestion (Err, 1)) = 0
         and then Distance (Get_Suggestion (Err, 2)) = 1
         and then Distance (Get_Suggestion (Err, 3)) = 2,
         "the returned distances are ascending");
   end Test_Suggest_Order_Distance_Then_Name;

   procedure Test_Suggest_Equal_Distance_Ordered_By_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  "abcd" (L = 4, limit 1): the three candidates are all at distance 1
      --  and are supplied in reverse name order, so "then by name" must yield
      --  abce, abcf, bbcd.  The names are all lower case, so the comparison's
      --  case sensitivity is irrelevant.
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("bbcd abcf abce");
      Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("abcd"), Valid);
   begin
      Assert (Get_Suggestion_Count (Err) = 3, "all three equal-distance candidates are kept");
      Assert (Plain (Name (Get_Suggestion (Err, 1))) = "abce", "equal distances ordered by name (1st)");
      Assert (Plain (Name (Get_Suggestion (Err, 2))) = "abcf", "equal distances ordered by name (2nd)");
      Assert (Plain (Name (Get_Suggestion (Err, 3))) = "bbcd", "equal distances ordered by name (3rd)");
      Assert
        (Distance (Get_Suggestion (Err, 1)) = 1
         and then Distance (Get_Suggestion (Err, 2)) = 1
         and then Distance (Get_Suggestion (Err, 3)) = 1,
         "the three returned candidates share the same distance");
   end Test_Suggest_Equal_Distance_Ordered_By_Name;

   procedure Test_Suggest_Distance_Limit_From_Input_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
   begin
      --  "ab" (L = 2): limit = max (1, 2 / 3) = 1; distance 1 kept, 2 dropped.
      declare
         Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("abc abcd");
         Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("ab"), Valid);
      begin
         Assert (Get_Suggestion_Count (Err) = 1, "the short input keeps only the distance-1 candidate");
         Assert (Plain (Name (Get_Suggestion (Err, 1))) = "abc", "the kept short-input candidate is 'abc'");
      end;
      --  "abcdef" (L = 6): limit = 2, below the policy maximum 3; distance 2
      --  kept, distance 3 dropped.
      declare
         Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("abcd abc");
         Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("abcdef"), Valid);
      begin
         Assert (Get_Suggestion_Count (Err) = 1, "the long input keeps only the distance-2 candidate");
         Assert (Plain (Name (Get_Suggestion (Err, 1))) = "abcd", "the kept long-input candidate is 'abcd'");
      end;
   end Test_Suggest_Distance_Limit_From_Input_Length;

   procedure Test_Suggest_Case_Insensitive_Match (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("commit");
      Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("COMMIT"), Valid);
   begin
      Assert (Get_Suggestion_Count (Err) = 1, "a case-only difference is still a suggestion");
      Assert (Plain (Name (Get_Suggestion (Err, 1))) = "commit", "the candidate is suggested as declared");
   end Test_Suggest_Case_Insensitive_Match;

   procedure Test_Suggest_Deduplicates_Candidates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      --  "stats" (L = 5, limit 1): "status" is at distance 1 and is listed
      --  twice, so deduplication must yield exactly one candidate.
      Valid : constant Aclida.Containers.String_Vectors.Vector := Aclida_Candidate_Words.Words ("status status");
      Err   : constant CLI_Error := Unknown_Command_Error (Utf8 ("stats"), Valid);
   begin
      Assert (Get_Suggestion_Count (Err) = 1, "a duplicated valid name yields one candidate");
      Assert (Plain (Name (Get_Suggestion (Err, 1))) = "status", "the kept candidate is 'status'");
   end Test_Suggest_Deduplicates_Candidates;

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
   end Register_Tests;

   procedure Test_Command_Path_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Format_Error embeds the command path; no test-verified LLR states this legacy inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Make_Error (Validation_Error, Utf8 ("Invalid input"), Utf8 ("git commit"), "");
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "in command 'git commit'"), "Formatted error should contain command path");
   end Test_Command_Path_In_Error;

   procedure Test_Argument_Name_In_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Missing_Required_Error's text names the argument; no test-verified LLR states this inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Missing_Required_Error (Utf8 ("--message"), True);
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Contains (Formatted, "--message"), "Formatted error should contain argument name");
   end Test_Argument_Name_In_Error;

   procedure Test_With_Command_Path_Modifier (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: With_Command_Path sets Get_Command_Path; no test-verified LLR states this legacy modifier
      pragma Unreferenced (T);
      Base_Err : constant CLI_Error := Make_Error (Parsing_Error, Utf8 ("Test"));
      Modified : constant CLI_Error := With_Command_Path (Base_Err, Utf8 ("myapp run"));
   begin
      Assert (Plain (Get_Command_Path (Modified)) = "myapp run", "Command path should be set by modifier");
   end Test_With_Command_Path_Modifier;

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
      --@covers none: Missing_Required_Error category and wording; no test-verified LLR states this inline text
      pragma Unreferenced (T);
      Err_Arg : constant CLI_Error := Missing_Required_Error (Utf8 ("filename"), False);
      Err_Opt : constant CLI_Error := Missing_Required_Error (Utf8 ("--output"), True);
      Fmt_Arg : constant String := Plain (Format_Error (Err_Arg));
      Fmt_Opt : constant String := Plain (Format_Error (Err_Opt));
   begin
      Assert (Get_Category (Err_Arg) = Missing_Required, "Category should be Missing_Required");
      Assert (Contains (Fmt_Arg, "argument"), "Argument error should mention 'argument'");
      Assert (Contains (Fmt_Opt, "option"), "Option error should mention 'option'");
   end Test_Missing_Required_Error;

   procedure Test_Arity_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Arity_Error category and expected/actual text; no test-verified LLR states this inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Arity_Error (Utf8 ("files"), Utf8 ("1..3"), 5);
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Arity_Mismatch, "Category should be Arity_Mismatch");
      Assert (Contains (Formatted, "1..3"), "Should mention expected arity");
      Assert (Contains (Formatted, "5"), "Should mention actual count");
   end Test_Arity_Error;

   procedure Test_Invalid_Value_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Invalid_Value_Error names value and expected type; no test-verified LLR states this inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Invalid_Value_Error (Utf8 ("--port"), Utf8 ("abc"), Utf8 ("integer"));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Invalid_Value, "Category should be Invalid_Value");
      Assert (Contains (Formatted, "abc"), "Should mention the invalid value");
      Assert (Contains (Formatted, "integer"), "Should mention expected type");
   end Test_Invalid_Value_Error;

   procedure Test_Relationship_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Relationship_Error names both options; no test-verified LLR states this legacy inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error :=
        Relationship_Error (Utf8 ("--quiet and --verbose cannot be used together"), Utf8 ("--quiet, --verbose"));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Category (Err) = Relationship_Violation, "Category should be Relationship_Violation");
      Assert (Contains (Formatted, "--quiet"), "Should mention first option");
      Assert (Contains (Formatted, "--verbose"), "Should mention second option");
   end Test_Relationship_Error;

   procedure Test_Parsing_Error_With_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Parsing_Error_Create embeds 'position 15'; no test-verified LLR states this legacy inline text
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Parsing_Error_Create (Utf8 ("Unexpected token"), 15);
      Formatted : constant String := Plain (Format_Error (Err));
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
      --@covers none: From_Validation_Result maps a Validation_Failure; no test-verified LLR states this conversion
      pragma Unreferenced (T);
      Val_Result : constant Val.Validation_Result := Val.Validation_Failure ("Value must be positive");
      Err        : constant CLI_Error := From_Validation_Result (Val_Result, Utf8 ("count"), Utf8 ("-5"));
   begin
      Assert (Get_Category (Err) = Validation_Error, "Category should be Validation_Error");
      Assert (Plain (Get_Argument_Name (Err)) = "count", "Argument name should be preserved");
      Assert (Contains (Plain (Format_Error (Err)), "positive"), "Error message should contain validation message");
   end Test_From_Validation_Result_Failure;

   procedure Test_From_Validation_Result_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: From_Validation_Result maps success to No_Error; no test-verified LLR states this conversion
      pragma Unreferenced (T);
      Val_Result : constant Val.Validation_Result := Val.Validation_Success;
      Err        : constant CLI_Error := From_Validation_Result (Val_Result, Utf8 ("count"), Utf8 ("5"));
   begin
      Assert (Err = No_Error, "Success result should produce No_Error");
   end Test_From_Validation_Result_Success;

   procedure Test_From_Aggregate_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: From_Aggregate_Result maps two aggregate errors; no test-verified LLR states this conversion
      pragma Unreferenced (T);
      Agg : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Val.Add_Error (Agg, "Value too small");
      Val.Add_Error (Agg, "Value must be even");

      declare
         Errors : constant CLI_Error_Array := From_Aggregate_Result (Agg, Utf8 ("number"), Utf8 ("3"));
      begin
         Assert (Errors'Length = 2, "Should produce two errors");
         Assert (Get_Category (Errors (1)) = Validation_Error, "First error should be Validation_Error");
         Assert (Get_Category (Errors (2)) = Validation_Error, "Second error should be Validation_Error");
      end;
   end Test_From_Aggregate_Result;

   procedure Test_From_Aggregate_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: From_Aggregate_Result of an empty aggregate is empty; no test-verified LLR states this conversion
      pragma Unreferenced (T);
      Agg    : constant Val.Aggregate_Result := Val.Create_Aggregate;
      Errors : constant CLI_Error_Array := From_Aggregate_Result (Agg, Utf8 ("x"), "");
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
   procedure Test_Error_Text_Accessors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Single_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Multiple_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Repeated_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Template_Placeholder_At_End (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Substitution_Readers_Keep_UTF_8 (T : in out AUnit.Test_Cases.Test_Case'Class);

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
        (T, (Test_Error_Text_Accessors'Access, AUnit.Format ("Error text accessors return the stored texts")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Single_Placeholder'Access, AUnit.Format ("Template with single placeholder")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Multiple_Placeholders'Access, AUnit.Format ("Template with multiple placeholders")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Repeated_Placeholder'Access, AUnit.Format ("Template with repeated placeholder")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Template_Placeholder_At_End'Access, AUnit.Format ("Template with placeholder at its end")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Substitution_Readers_Keep_UTF_8'Access, AUnit.Format ("Substitution readers keep UTF-8 text")));
   end Register_Tests;

   procedure Test_Set_Custom_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set_Custom_Message/Has_Custom_Message round-trip; llr_9_val.6 (custom messages) is review
      pragma Unreferenced (T);
      Base      : constant CLI_Error := Make_Error (Parsing_Error, Utf8 ("Default message"));
      Custom    : constant CLI_Error := Set_Custom_Message (Base, Utf8 ("My custom error"));
      Formatted : constant String := Plain (Format_Error (Custom));
   begin
      Assert (Has_Custom_Message (Custom), "Should have custom message flag");
      Assert (Formatted = "My custom error", "Formatted should return custom message exactly");
   end Test_Set_Custom_Message;

   procedure Test_Error_Text_Accessors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the stored-text accessors of CLI_Error return what the factories stored; no LLR states them
      pragma Unreferenced (T);
      Arity     : constant CLI_Error := Arity_Error (Utf8 ("files"), Utf8 ("1..3"), 5);
      Invalid   : constant CLI_Error := Invalid_Value_Error (Utf8 ("--port"), Utf8 ("abc"), Utf8 ("integer"));
      Custom    : constant CLI_Error := Set_Custom_Message (Invalid, Utf8 ("My custom error"));
      Unrelated : constant CLI_Error := Relationship_Error (Utf8 ("a excludes b"));
      Related   : constant CLI_Error := Relationship_Error (Utf8 ("a excludes b"), Utf8 ("a, b"));
   begin
      Assert (Plain (Get_Expected (Arity)) = "1..3", "Arity: the expected arity is stored");
      Assert (Plain (Get_Got (Arity)) = "5", "Arity: the actual count is stored");
      Assert (Plain (Get_Provided_Value (Invalid)) = "abc", "Invalid value: the provided value is stored");
      Assert (Plain (Get_Expected (Invalid)) = "integer", "Invalid value: the expected type is stored");
      Assert (Plain (Get_Custom_Message (Custom)) = "My custom error", "the custom message is stored");
      Assert (Plain (Get_Argument_Name (Unrelated)) = "", "no involved argument: the name stays empty");
      Assert (Plain (Get_Argument_Name (Related)) = "a, b", "the involved arguments are stored");
   end Test_Error_Text_Accessors;

   procedure Test_Template_Single_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Format_With_Template substitutes {name}; no test-verified LLR states this legacy template helper
      pragma Unreferenced (T);
      Template : constant Aclida.UTF_8.UTF_8_String := "Invalid value for {name}";
      Subs     : constant Substitution_Array := [1 => Make_Sub ("{name}", "count")];
      Result   : constant String := Format_With_Template (Template, Subs);
   begin
      Assert (Result = "Invalid value for count", "Template should substitute placeholder");
   end Test_Template_Single_Placeholder;

   procedure Test_Template_Multiple_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Format_With_Template substitutes several placeholders; no test-verified LLR states this helper
      pragma Unreferenced (T);
      Template : constant Aclida.UTF_8.UTF_8_String := "Argument {name}: expected {expected}, got {got}";
      Subs     : constant Substitution_Array :=
        [Make_Sub ("{name}", "port"), Make_Sub ("{expected}", "1-65_535"), Make_Sub ("{got}", "70000")];
      Result   : constant String := Format_With_Template (Template, Subs);
   begin
      Assert (Contains (Result, "port"), "Should contain name substitution");
      Assert (Contains (Result, "1-65_535"), "Should contain expected substitution");
      Assert (Contains (Result, "70000"), "Should contain got substitution");
   end Test_Template_Multiple_Placeholders;

   procedure Test_Template_Repeated_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Format_With_Template substitutes every occurrence; no test-verified LLR states this helper
      pragma Unreferenced (T);
      Template : constant Aclida.UTF_8.UTF_8_String := "{name} is {name}";
      Subs     : constant Substitution_Array := [1 => Make_Sub ("{name}", "foo")];
      Result   : constant String := Format_With_Template (Template, Subs);
   begin
      Assert (Result = "foo is foo", "Should substitute all occurrences");
   end Test_Template_Repeated_Placeholder;

   procedure Test_Template_Placeholder_At_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Format_With_Template substitutes a placeholder at the end; no test-verified LLR states it
      pragma Unreferenced (T);
      Template : constant Aclida.UTF_8.UTF_8_String := "Invalid value: {got}";
      Subs     : constant Substitution_Array := [1 => Make_Sub ("{got}", "70000")];
      Result   : constant String := Format_With_Template (Template, Subs);
      Only     : constant String := Format_With_Template ("{got}", Subs);
   begin
      Assert (Result = "Invalid value: 70000", "A placeholder at the end of the template should be replaced");
      Assert (Only = "70000", "A template made of the placeholder alone should be replaced");
   end Test_Template_Placeholder_At_End;

   procedure Test_Substitution_Readers_Keep_UTF_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Make_Sub, Placeholder and Value keep the UTF-8 text; no test-verified LLR states them
      pragma Unreferenced (T);
      --  "café" as explicit UTF-8 octets (C3 A9 for e-acute), independent of the source encoding
      Cafe : constant Aclida.UTF_8.UTF_8_String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Sub  : constant Substitution := Make_Sub ("{nom}", Cafe);
   begin
      Assert (Placeholder (Sub) = "{nom}", "Placeholder should return the placeholder text");
      Assert (Value (Sub) = Cafe, "Value should return the UTF-8 replacement text");
      Assert (Placeholder (Sub)'First = 1 and then Value (Sub)'First = 1, "Readers should start at 1");
   end Test_Substitution_Readers_Keep_UTF_8;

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
      --@covers none: Make_Error defaults path/argument name to empty; no test-verified LLR states these legacy defaults
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Make_Error (Parsing_Error, Utf8 ("Simple error"));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Plain (Get_Command_Path (Err)) = "", "Command path should be empty");
      Assert (Plain (Get_Argument_Name (Err)) = "", "Argument name should be empty");
      Assert (Contains (Formatted, "Simple error"), "Should still contain error message");
   end Test_Empty_Context;

   procedure Test_No_Error_Constant (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: No_Error sentinel's empty fields; no test-verified LLR states this legacy sentinel
      pragma Unreferenced (T);
   begin
      Assert (not Has_Suggestions (No_Error), "No_Error should not have suggestions");
      Assert (not Has_Custom_Message (No_Error), "No_Error should not have custom message");
      Assert (Plain (Get_Message (No_Error)) = "", "No_Error message should be empty");
   end Test_No_Error_Constant;

   procedure Test_Colored_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
      Err     : constant CLI_Error := Make_Error (Invalid_Value, Utf8 ("Test error"), Utf8 ("myapp"), Utf8 ("--opt"));
      Colored : constant String := Plain (Format_Error_Color (Err));
      ESC     : constant Character := Character'Val (27);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Colored, [1 => ESC]) > 0,
         "Colored output should contain ESC character for ANSI codes");
   end Test_Colored_Output;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Test Case: non-ASCII names in the unknown-name errors
   ---------------------------------------------------------------------------
   type UTF_8_Names_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : UTF_8_Names_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out UTF_8_Names_Test_Case);

   procedure Test_Non_ASCII_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : UTF_8_Names_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Error UTF-8 Name Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out UTF_8_Names_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Unknown_Command'Access, AUnit.Format ("an unknown command names a non-ASCII candidate")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Unknown_Option'Access, AUnit.Format ("an unknown option names a non-ASCII candidate")));
   end Register_Tests;

   --  One candidate, as the vector the error takes.
   function One_Candidate (Text : String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (1);
   begin
      Aclida.Containers.String_Vectors.Append (Result, Utf8 (Text));
      return Result;
   end One_Candidate;

   --  "cafè" (C3 A8) is the typed name, "café" (C3 A9) the candidate: one code point apart.
   Accented : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   Grave    : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A8#);

   procedure Test_Non_ASCII_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Unknown_Command_Error (Utf8 (Grave), One_Candidate (Accented));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Suggestion_Count (Err) = 1, "the candidate one code point away is suggested");
      Assert
        (Ada.Strings.Fixed.Index (Formatted, Accented) > 0, "the message names the candidate with its octets C3 A9");
   end Test_Non_ASCII_Unknown_Command;

   procedure Test_Non_ASCII_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.5
      pragma Unreferenced (T);
      Err       : constant CLI_Error := Unknown_Option_Error (Utf8 ("--" & Grave), One_Candidate ("--" & Accented));
      Formatted : constant String := Plain (Format_Error (Err));
   begin
      Assert (Get_Suggestion_Count (Err) = 1, "the option one code point away is suggested");
      Assert (Ada.Strings.Fixed.Index (Formatted, "--" & Accented) > 0, "the message names --café with its octets");
   end Test_Non_ASCII_Unknown_Option;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Category_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Suggestion_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Context_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Factory_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validation_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Custom_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Edge_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new UTF_8_Names_Test_Case));
      return Result;
   end Suite;

end Aclida_Error_Tests;
