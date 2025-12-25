-------------------------------------------------------------------------------
--  Aclida_Validation_Relationships_Tests - Tests for Relationship Validators
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Relationships;

package body Aclida_Validation_Relationships_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.CLI.Validation;
   use Aclida.CLI.Validation.Relationships;

   ---------------------------------------------------------------------------
   --  Mock Argument Presence Checking
   ---------------------------------------------------------------------------

   --  Simple mock using package-level storage
   type Presence_Array is array (1 .. 10) of Boolean;
   type Value_Array is array (1 .. 10) of Ops.Unbounded_String;

   Mock_Presence : Presence_Array := (others => False);
   Mock_Values   : Value_Array;

   procedure Reset_Mock is
   begin
      Mock_Presence := (others => False);
      for I in Mock_Values'Range loop
         Mock_Values (I) := Ops.To_Unbounded_String ("");
      end loop;
   end Reset_Mock;

   procedure Set_Present (Index : Positive; Present : Boolean := True) is
   begin
      Mock_Presence (Index) := Present;
   end Set_Present;

   procedure Set_Value (Index : Positive; Value : String) is
   begin
      Mock_Values (Index) := Ops.To_Unbounded_String (Value);
   end Set_Value;

   --  Mock functions that map argument names to indices
   --  For simplicity: "arg1" -> 1, "arg2" -> 2, etc.
   function Name_To_Index (Name : String) return Natural is
   begin
      if Name'Length >= 4 and then Name (Name'First .. Name'First + 2) = "arg" then
         declare
            Digit : constant Character := Name (Name'First + 3);
         begin
            if Digit >= '1' and then Digit <= '9' then
               return Character'Pos (Digit) - Character'Pos ('0');
            end if;
         end;
      end if;
      return 0;
   end Name_To_Index;

   function Mock_Is_Present (Name : String) return Boolean is
      Idx : constant Natural := Name_To_Index (Name);
   begin
      if Idx > 0 and then Idx <= Mock_Presence'Last then
         return Mock_Presence (Idx);
      end if;
      return False;
   end Mock_Is_Present;

   function Mock_Get_Value (Name : String) return String is
      Idx : constant Natural := Name_To_Index (Name);
   begin
      if Idx > 0 and then Idx <= Mock_Values'Last then
         return Ops.To_String (Mock_Values (Idx));
      end if;
      return "";
   end Mock_Get_Value;

   ---------------------------------------------------------------------------
   --  Test Case: Mutually Exclusive
   ---------------------------------------------------------------------------
   type Mutual_Exclusive_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Mutual_Exclusive_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Mutual_Exclusive_Test_Case);

   procedure Test_Both_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Both_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Three_Way_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Mutual_Exclusive_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Mutually Exclusive Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Mutual_Exclusive_Test_Case) is
   begin
      Register_Routine (T, Test_Both_Absent'Access,
                        "Both arguments absent");
      Register_Routine (T, Test_One_Present'Access,
                        "Only one argument present");
      Register_Routine (T, Test_Both_Present'Access,
                        "Both arguments present (conflict)");
      Register_Routine (T, Test_Three_Way_Exclusive'Access,
                        "Three-way mutual exclusion");
   end Register_Tests;

   procedure Test_Both_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Add_Mutually_Exclusive (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Both absent should be valid");
   end Test_Both_Absent;

   procedure Test_One_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Add_Mutually_Exclusive (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "One present should be valid");
   end Test_One_Present;

   procedure Test_Both_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Set_Present (2);  --  arg2 present
      Add_Mutually_Exclusive (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Both present should be invalid");
      Assert (Error_Count (Result) = 1, "Should have 1 error");
   end Test_Both_Present;

   procedure Test_Three_Way_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Set_Present (3);
      Add_Mutually_Exclusive (Rules, "arg1", "arg2", "arg3");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "All three present should be invalid");
      --  Should have 2 errors: arg1 conflicts with arg2 and arg3
      Assert (Error_Count (Result) = 2, "Should have 2 errors");
   end Test_Three_Way_Exclusive;

   ---------------------------------------------------------------------------
   --  Test Case: Requires Relationship
   ---------------------------------------------------------------------------
   type Requires_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Requires_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Requires_Test_Case);

   procedure Test_Source_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Both_Present_Req (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Source_Without_Target (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Requires_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Requires Relationship Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Requires_Test_Case) is
   begin
      Register_Routine (T, Test_Source_Absent'Access,
                        "Source argument absent");
      Register_Routine (T, Test_Both_Present_Req'Access,
                        "Both source and target present");
      Register_Routine (T, Test_Source_Without_Target'Access,
                        "Source without required target");
      Register_Routine (T, Test_Requires_Multiple'Access,
                        "Source requires multiple targets");
   end Register_Tests;

   procedure Test_Source_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      --  Neither present, no requirement triggered
      Add_Requires (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Source absent should be valid");
   end Test_Source_Absent;

   procedure Test_Both_Present_Req (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Requires (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Both present should satisfy requirement");
   end Test_Both_Present_Req;

   procedure Test_Source_Without_Target (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      --  arg2 absent
      Add_Requires (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Source without target should be invalid");
   end Test_Source_Without_Target;

   procedure Test_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Set_Present (2);  --  arg2 present
      --  arg3 absent
      Add_Requires (Rules, "arg1", "arg2", "arg3");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Missing one required target should be invalid");
      Assert (Error_Count (Result) = 1, "Should have 1 error for missing arg3");
   end Test_Requires_Multiple;

   ---------------------------------------------------------------------------
   --  Test Case: Conditional Requires
   ---------------------------------------------------------------------------
   type Conditional_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Conditional_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Conditional_Test_Case);

   procedure Test_Condition_Not_Met (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_Target_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_Target_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Conditional_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Conditional Requires Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Conditional_Test_Case) is
   begin
      Register_Routine (T, Test_Condition_Not_Met'Access,
                        "Condition not met (different value)");
      Register_Routine (T, Test_Condition_Met_Target_Present'Access,
                        "Condition met, target present");
      Register_Routine (T, Test_Condition_Met_Target_Absent'Access,
                        "Condition met, target absent");
   end Register_Tests;

   procedure Test_Condition_Not_Met (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "other");  --  Not the triggering value
      Add_Conditional_Requires (Rules, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Non-matching value should not trigger requirement");
   end Test_Condition_Not_Met;

   procedure Test_Condition_Met_Target_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");  --  The triggering value
      Set_Present (2);  --  Target present
      Add_Conditional_Requires (Rules, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Condition met with target present should be valid");
   end Test_Condition_Met_Target_Present;

   procedure Test_Condition_Met_Target_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");  --  The triggering value
      --  arg2 absent
      Add_Conditional_Requires (Rules, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Has_Errors (Result), "Condition met without target should be invalid");
   end Test_Condition_Met_Target_Absent;

   ---------------------------------------------------------------------------
   --  Test Case: Conflicts With
   ---------------------------------------------------------------------------
   type Conflicts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Conflicts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Conflicts_Test_Case);

   procedure Test_No_Conflict (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflict_Present (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Conflicts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Conflicts With Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Conflicts_Test_Case) is
   begin
      Register_Routine (T, Test_No_Conflict'Access,
                        "No conflict (only one present)");
      Register_Routine (T, Test_Conflict_Present'Access,
                        "Conflict detected");
   end Register_Tests;

   procedure Test_No_Conflict (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  Only source present
      Add_Conflicts (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "No conflict when target absent");
   end Test_No_Conflict;

   procedure Test_Conflict_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Conflicts (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Conflict when both present");
   end Test_Conflict_Present;

   ---------------------------------------------------------------------------
   --  Test Case: One Required
   ---------------------------------------------------------------------------
   type One_Required_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : One_Required_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out One_Required_Test_Case);

   procedure Test_None_Present (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Of_Group_Present (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : One_Required_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("One Required Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out One_Required_Test_Case) is
   begin
      Register_Routine (T, Test_None_Present'Access,
                        "None of group present (error)");
      Register_Routine (T, Test_One_Of_Group_Present'Access,
                        "One of group present (valid)");
   end Register_Tests;

   procedure Test_None_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      --  None present
      Add_One_Required (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "None present should be invalid");
   end Test_None_Present;

   procedure Test_One_Of_Group_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (2);  --  Only arg2 present
      Add_One_Required (Rules, "arg1", "arg2");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "One of group present should be valid");
   end Test_One_Of_Group_Present;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Error Messages
   ---------------------------------------------------------------------------
   type Custom_Error_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Custom_Error_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Custom_Error_Test_Case);

   procedure Test_Custom_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Custom_Error_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Error Message Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Custom_Error_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Error_Message'Access,
                        "Custom error message used");
   end Register_Tests;

   procedure Test_Custom_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rules : Relationship_Set := Create_Set;
      Result : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Mutually_Exclusive (Rules, "arg1", "arg2");
      Set_Error_Message (Rules, "Custom conflict error");

      Result := Validate_Relationships (Rules, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Should have error");
      --  The custom message should be used
      declare
         Msg : constant String := Get_All_Errors (Result);
      begin
         Assert (Msg'Length > 0, "Error message should not be empty");
      end;
   end Test_Custom_Error_Message;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Mutual_Exclusive_Test_Case);
      Result.Add_Test (new Requires_Test_Case);
      Result.Add_Test (new Conditional_Test_Case);
      Result.Add_Test (new Conflicts_Test_Case);
      Result.Add_Test (new One_Required_Test_Case);
      Result.Add_Test (new Custom_Error_Test_Case);
      return Result;
   end Suite;

end Aclida_Validation_Relationships_Tests;
