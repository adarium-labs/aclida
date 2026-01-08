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
   --  Test Case: Mutually Exclusive (Group)
   ---------------------------------------------------------------------------
   type Mutual_Exclusive_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Mutual_Exclusive_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Mutual_Exclusive_Test_Case);

   procedure Test_Both_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Both_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Three_Way_Exclusive (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Mutual_Exclusive_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Mutually Exclusive Group Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Mutual_Exclusive_Test_Case) is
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

   procedure Test_Both_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Add_Mutually_Exclusive (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Both absent should be valid");
   end Test_Both_Absent;

   procedure Test_One_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Add_Mutually_Exclusive (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "One present should be valid");
   end Test_One_Present;

   procedure Test_Both_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Set_Present (2);  --  arg2 present
      Add_Mutually_Exclusive (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Both present should be invalid");
      Assert (Error_Count (Result) = 1, "Should have 1 error");
   end Test_Both_Present;

   procedure Test_Three_Way_Exclusive (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Set_Present (3);
      Add_Mutually_Exclusive (Registry, "arg1", "arg2", "arg3");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "All three present should be invalid");
      --  Group validation reports just one error for mutex violation
      Assert (Error_Count (Result) >= 1, "Should have at least 1 error");
   end Test_Three_Way_Exclusive;

   ---------------------------------------------------------------------------
   --  Test Case: Requires Relationship (Rule)
   ---------------------------------------------------------------------------
   type Requires_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Requires_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Requires_Test_Case);

   procedure Test_Source_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Both_Present_Req (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Source_Without_Target (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Requires_Multiple (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Requires_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Requires Relationship Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Requires_Test_Case) is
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

   procedure Test_Source_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      --  Neither present, no requirement triggered
      Add_Requires (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Source absent should be valid");
   end Test_Source_Absent;

   procedure Test_Both_Present_Req (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Requires (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "Both present should satisfy requirement");
   end Test_Both_Present_Req;

   procedure Test_Source_Without_Target (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      --  arg2 absent
      Add_Requires (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Source without target should be invalid");
   end Test_Source_Without_Target;

   procedure Test_Requires_Multiple (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Set_Present (2);  --  arg2 present
      --  arg3 absent
      Add_Requires (Registry, "arg1", "arg2", "arg3");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Missing one required target should be invalid");
      Assert (Error_Count (Result) = 1, "Should have 1 error for missing arg3");
   end Test_Requires_Multiple;

   ---------------------------------------------------------------------------
   --  Test Case: Requires_If (Conditional) Rule
   ---------------------------------------------------------------------------
   type Requires_If_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Requires_If_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Requires_If_Test_Case);

   procedure Test_Condition_Not_Met (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_Target_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_Target_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Requires_If_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Requires_If Rule Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Requires_If_Test_Case) is
   begin
      Register_Routine (T, Test_Condition_Not_Met'Access,
                        "Condition not met (different value)");
      Register_Routine (T, Test_Condition_Met_Target_Present'Access,
                        "Condition met, target present");
      Register_Routine (T, Test_Condition_Met_Target_Absent'Access,
                        "Condition met, target absent");
   end Register_Tests;

   procedure Test_Condition_Not_Met (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "other");  --  Not the triggering value
      Add_Requires_If (Registry, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Non-matching value should not trigger requirement");
   end Test_Condition_Not_Met;

   procedure Test_Condition_Met_Target_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");  --  The triggering value
      Set_Present (2);  --  Target present
      Add_Requires_If (Registry, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Condition met with target present should be valid");
   end Test_Condition_Met_Target_Present;

   procedure Test_Condition_Met_Target_Absent (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");  --  The triggering value
      --  arg2 absent
      Add_Requires_If (Registry, "arg1", "trigger", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access,
                                        Mock_Get_Value'Access);
      Assert (Has_Errors (Result), "Condition met without target should be invalid");
   end Test_Condition_Met_Target_Absent;

   ---------------------------------------------------------------------------
   --  Test Case: Conflicts Rule (Bidirectional)
   ---------------------------------------------------------------------------
   type Conflicts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Conflicts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Conflicts_Test_Case);

   procedure Test_No_Conflict (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflict_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Conflicts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Conflicts Rule Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Conflicts_Test_Case) is
   begin
      Register_Routine (T, Test_No_Conflict'Access,
                        "No conflict (only one present)");
      Register_Routine (T, Test_Conflict_Present'Access,
                        "Conflict detected (bidirectional)");
   end Register_Tests;

   procedure Test_No_Conflict (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  Only source present
      Add_Conflicts (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "No conflict when target absent");
   end Test_No_Conflict;

   procedure Test_Conflict_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Conflicts (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Conflict when both present");
   end Test_Conflict_Present;

   ---------------------------------------------------------------------------
   --  Test Case: One Required (Group)
   ---------------------------------------------------------------------------
   type One_Required_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : One_Required_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out One_Required_Test_Case);

   procedure Test_None_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_One_Of_Group_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : One_Required_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("One Required Group Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out One_Required_Test_Case) is
   begin
      Register_Routine (T, Test_None_Present'Access,
                        "None of group present (error)");
      Register_Routine (T, Test_One_Of_Group_Present'Access,
                        "One of group present (valid)");
   end Register_Tests;

   procedure Test_None_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      --  None present
      Add_One_Required (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "None present should be invalid");
   end Test_None_Present;

   procedure Test_One_Of_Group_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (2);  --  Only arg2 present
      Add_One_Required (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "One of group present should be valid");
   end Test_One_Of_Group_Present;

   ---------------------------------------------------------------------------
   --  Test Case: Co-Occurring (Group)
   ---------------------------------------------------------------------------
   type Co_Occurring_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Co_Occurring_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Co_Occurring_Test_Case);

   procedure Test_All_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_None_Present_Co (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Partial_Present (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Co_Occurring_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Co-Occurring Group Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Co_Occurring_Test_Case) is
   begin
      Register_Routine (T, Test_All_Present'Access,
                        "All of group present (valid)");
      Register_Routine (T, Test_None_Present_Co'Access,
                        "None of group present (valid)");
      Register_Routine (T, Test_Partial_Present'Access,
                        "Partial group present (error)");
   end Register_Tests;

   procedure Test_All_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Co_Occurring (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "All present should be valid");
   end Test_All_Present;

   procedure Test_None_Present_Co (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      --  None present
      Add_Co_Occurring (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Is_Valid (Result), "None present should be valid for co-occurring");
   end Test_None_Present_Co;

   procedure Test_Partial_Present (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  Only arg1 present, arg2 missing
      Add_Co_Occurring (Registry, "arg1", "arg2");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Partial present should be invalid");
   end Test_Partial_Present;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Error Messages
   ---------------------------------------------------------------------------
   type Custom_Error_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Custom_Error_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Custom_Error_Test_Case);

   procedure Test_Custom_Group_Error (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Rule_Error (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Custom_Error_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Error Message Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Custom_Error_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Group_Error'Access,
                        "Custom group error message");
      Register_Routine (T, Test_Custom_Rule_Error'Access,
                        "Custom rule error message");
   end Register_Tests;

   procedure Test_Custom_Group_Error (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Present (2);
      Add_Mutually_Exclusive (Registry, "arg1", "arg2");
      Set_Group_Error_Message (Registry, "Custom conflict error");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Should have error");
      declare
         Msg : constant String := Get_All_Errors (Result);
      begin
         Assert (Msg'Length > 0, "Error message should not be empty");
      end;
   end Test_Custom_Group_Error;

   procedure Test_Custom_Rule_Error (T : in Out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      --  arg2 absent
      Add_Requires (Registry, "arg1", "arg2");
      Set_Rule_Error_Message (Registry, "Custom requires error");

      Result := Validate_Relationships (Registry, Mock_Is_Present'Access);
      Assert (Has_Errors (Result), "Should have error");
      declare
         Msg : constant String := Get_All_Errors (Result);
      begin
         Assert (Msg'Length > 0, "Error message should not be empty");
      end;
   end Test_Custom_Rule_Error;

   ---------------------------------------------------------------------------
   --  Test Case: Requires_If_All (Extended Rule)
   ---------------------------------------------------------------------------
   type Requires_If_All_Test_Case is new AUnit.Test_Cases.Test_Case
     with null record;

   overriding
   function Name (T : Requires_If_All_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Requires_If_All_Test_Case);

   procedure Test_Condition_Not_Met_All (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_All_Present
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Condition_Met_Some_Missing
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Requires_If_All_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Requires_If_All Extended Rule Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Requires_If_All_Test_Case) is
   begin
      Register_Routine (T, Test_Condition_Not_Met_All'Access,
                        "Condition not met (different value)");
      Register_Routine (T, Test_Condition_Met_All_Present'Access,
                        "Condition met, all targets present");
      Register_Routine (T, Test_Condition_Met_Some_Missing'Access,
                        "Condition met, some targets missing");
   end Register_Tests;

   procedure Test_Condition_Not_Met_All
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "other");  --  Not "trigger"
      --  arg2, arg3 absent
      Add_Requires_If_All (Registry, "arg1", "trigger",
                           To_Targets ("arg2", "arg3"));

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Different value should not trigger rule");
   end Test_Condition_Not_Met_All;

   procedure Test_Condition_Met_All_Present
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");
      Set_Present (2);  --  arg2 present
      Set_Present (3);  --  arg3 present
      Add_Requires_If_All (Registry, "arg1", "trigger",
                           To_Targets ("arg2", "arg3"));

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "All targets present should be valid");
   end Test_Condition_Met_All_Present;

   procedure Test_Condition_Met_Some_Missing
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "trigger");
      Set_Present (2);  --  arg2 present
      --  arg3 absent
      Add_Requires_If_All (Registry, "arg1", "trigger",
                           To_Targets ("arg2", "arg3"));

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Has_Errors (Result), "Missing targets should be invalid");
   end Test_Condition_Met_Some_Missing;

   ---------------------------------------------------------------------------
   --  Test Case: Conflicts_If (Extended Rule)
   ---------------------------------------------------------------------------
   type Conflicts_If_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Conflicts_If_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Conflicts_If_Test_Case);

   procedure Test_Conflicts_If_Not_Triggered
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflicts_If_No_Conflict
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Conflicts_If_Conflict
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Conflicts_If_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Conflicts_If Extended Rule Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Conflicts_If_Test_Case) is
   begin
      Register_Routine (T, Test_Conflicts_If_Not_Triggered'Access,
                        "Condition not met (rule not triggered)");
      Register_Routine (T, Test_Conflicts_If_No_Conflict'Access,
                        "Condition met, forbidden absent (valid)");
      Register_Routine (T, Test_Conflicts_If_Conflict'Access,
                        "Condition met, forbidden present (conflict)");
   end Register_Tests;

   procedure Test_Conflicts_If_Not_Triggered
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "other");  --  Not "restrict"
      Set_Present (2);  --  arg2 present but should not matter
      Add_Conflicts_If (Registry, "arg1", "restrict", "arg2");

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Different value should not trigger conflict");
   end Test_Conflicts_If_Not_Triggered;

   procedure Test_Conflicts_If_No_Conflict
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "restrict");
      --  arg2 absent
      Add_Conflicts_If (Registry, "arg1", "restrict", "arg2");

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Forbidden absent should be valid");
   end Test_Conflicts_If_No_Conflict;

   procedure Test_Conflicts_If_Conflict
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);
      Set_Value (1, "restrict");
      Set_Present (2);  --  arg2 present - conflict!
      Add_Conflicts_If (Registry, "arg1", "restrict", "arg2");

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Has_Errors (Result), "Forbidden present should be invalid");
   end Test_Conflicts_If_Conflict;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validator
   ---------------------------------------------------------------------------
   type Custom_Validator_Test_Case is new AUnit.Test_Cases.Test_Case
     with null record;

   overriding
   function Name (T : Custom_Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Custom_Validator_Test_Case);

   procedure Test_Custom_Validator_Pass
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Fail
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   --  Sample custom validator for testing
   procedure Sample_Validator
     (Is_Present_Fn : not null Argument_Present_Function;
      Get_Value_Fn  : Argument_Value_Function;
      Result        : in Out Aggregate_Result)
   is
      pragma Unreferenced (Get_Value_Fn);
   begin
      --  Rule: If arg1 present and arg2 present, add error
      if Is_Present_Fn ("arg1") and then Is_Present_Fn ("arg2") then
         Add_Error (Result, "Custom validator: arg1 and arg2 both present");
      end if;
   end Sample_Validator;

   overriding
   function Name (T : Custom_Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Custom_Validator_Test_Case) is
   begin
      Register_Routine (T, Test_Custom_Validator_Pass'Access,
                        "Custom validator passes");
      Register_Routine (T, Test_Custom_Validator_Fail'Access,
                        "Custom validator fails");
   end Register_Tests;

   procedure Test_Custom_Validator_Pass
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      --  arg2 absent
      Add_Custom_Validator (Registry, Sample_Validator'Access);

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Is_Valid (Result), "Validator should pass");
   end Test_Custom_Validator_Pass;

   procedure Test_Custom_Validator_Fail
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Registry : Relationship_Registry := Create_Registry;
      Result   : Aggregate_Result := Create_Aggregate;
   begin
      Reset_Mock;
      Set_Present (1);  --  arg1 present
      Set_Present (2);  --  arg2 present
      Add_Custom_Validator (Registry, Sample_Validator'Access);

      Result := Validate_Relationships
        (Registry, Mock_Is_Present'Access, Mock_Get_Value'Access);
      Assert (Has_Errors (Result), "Validator should fail");
      declare
         Msg : constant String := Get_All_Errors (Result);
      begin
         Assert (Msg'Length > 0, "Should have error message");
      end;
   end Test_Custom_Validator_Fail;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Mutual_Exclusive_Test_Case);
      Result.Add_Test (new Requires_Test_Case);
      Result.Add_Test (new Requires_If_Test_Case);
      Result.Add_Test (new Conflicts_Test_Case);
      Result.Add_Test (new One_Required_Test_Case);
      Result.Add_Test (new Co_Occurring_Test_Case);
      Result.Add_Test (new Custom_Error_Test_Case);
      Result.Add_Test (new Requires_If_All_Test_Case);
      Result.Add_Test (new Conflicts_If_Test_Case);
      Result.Add_Test (new Custom_Validator_Test_Case);
      return Result;
   end Suite;

end Aclida_Validation_Relationships_Tests;
