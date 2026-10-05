-------------------------------------------------------------------------------
--  Aclida_Typed_Relationships_Tests - Tests for Typed Relationship Helpers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-014) @relation(FUNC-VAL-015)

with AUnit.Test_Cases;
with AUnit.Test_Suites;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with String_Types;     use String_Types;

package body Aclida_Typed_Relationships_Tests is

   package Args renames Aclida.CLI.Arguments;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;

   ---------------------------------------------------------------------------
   --  Test Types
   ---------------------------------------------------------------------------

   type Age_Range is range 0 .. 150;
   package Age_Options is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   type Auth_Method is (Basic, OAuth, ApiKey, Certificate);
   package Auth_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Auth_Method);

   ---------------------------------------------------------------------------
   --  Test Case: Relationship Pattern Creation
   ---------------------------------------------------------------------------

   type Pattern_Creation_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Pattern_Creation_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Pattern_Creation_Test);

   procedure Test_Create_Mutually_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Co_Occurring (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Requires_Single (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Implies (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Pattern_Creation_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Relationship Pattern Creation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Pattern_Creation_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Mutually_Exclusive'Access, AUnit.Format ("Create Mutually_Exclusive rule")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_At_Least_One'Access, AUnit.Format ("Create At_Least_One rule")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Exactly_One'Access, AUnit.Format ("Create Exactly_One rule")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Co_Occurring'Access, AUnit.Format ("Create Co_Occurring rule")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Requires_Single'Access, AUnit.Format ("Create Requires (single target)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Requires_Multiple'Access, AUnit.Format ("Create Requires (multiple targets)")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Implies'Access, AUnit.Format ("Create Implies rule")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Conflicts'Access, AUnit.Format ("Create Conflicts rule")));
   end Register_Tests;

   procedure Test_Create_Mutually_Exclusive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Verbose_Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("verbose"));
      Quiet_Flag   : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("quiet"));
      Rule         : TR.Typed_Rule;
   begin
      --  Test that rule creation doesn't raise exceptions
      Rule := TR.Mutually_Exclusive ([Args.Argument_Access (Verbose_Flag), Args.Argument_Access (Quiet_Flag)]);
      Assert (True, "Mutually_Exclusive rule created successfully");
   end Test_Create_Mutually_Exclusive;

   procedure Test_Create_At_Least_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      From_File  : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("from-file"));
      From_Stdin : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("from-stdin"));
      Rule       : TR.Typed_Rule;
   begin
      Rule := TR.At_Least_One ([Args.Argument_Access (From_File), Args.Argument_Access (From_Stdin)]);
      Assert (True, "At_Least_One rule created successfully");
   end Test_Create_At_Least_One;

   procedure Test_Create_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Mode_A : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("mode-a"));
      Mode_B : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("mode-b"));
      Mode_C : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("mode-c"));
      Rule   : TR.Typed_Rule;
   begin
      Rule :=
        TR.Exactly_One ([Args.Argument_Access (Mode_A), Args.Argument_Access (Mode_B), Args.Argument_Access (Mode_C)]);
      Assert (True, "Exactly_One rule created successfully");
   end Test_Create_Exactly_One;

   procedure Test_Create_Co_Occurring (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Encrypt : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("encrypt"));
      Sign    : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("sign"));
      Rule    : TR.Typed_Rule;
   begin
      Rule := TR.Co_Occurring ([Args.Argument_Access (Encrypt), Args.Argument_Access (Sign)]);
      Assert (True, "Co_Occurring rule created successfully");
   end Test_Create_Co_Occurring;

   procedure Test_Create_Requires_Single (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Compress : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("compress"));
      Output   : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("output"));
      Rule     : TR.Typed_Rule;
   begin
      Rule := TR.Requires (Args.Argument_Access (Compress), Args.Argument_Access (Output));
      Assert (True, "Requires (single) rule created successfully");
   end Test_Create_Requires_Single;

   procedure Test_Create_Requires_Multiple (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      SSL  : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("ssl"));
      Cert : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("cert"));
      Key  : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("key"));
      Rule : TR.Typed_Rule;
   begin
      Rule := TR.Requires (Args.Argument_Access (SSL), [Args.Argument_Access (Cert), Args.Argument_Access (Key)]);
      Assert (True, "Requires (multiple) rule created successfully");
   end Test_Create_Requires_Multiple;

   procedure Test_Create_Implies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Debug   : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("debug"));
      Verbose : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("verbose"));
      Rule    : TR.Typed_Rule;
   begin
      Rule := TR.Implies (Args.Argument_Access (Debug), Args.Argument_Access (Verbose));
      Assert (True, "Implies rule created successfully");
   end Test_Create_Implies;

   procedure Test_Create_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Json : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("json"));
      Xml  : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("xml"));
      Rule : TR.Typed_Rule;
   begin
      Rule := TR.Conflicts (Args.Argument_Access (Json), Args.Argument_Access (Xml));
      Assert (True, "Conflicts rule created successfully");
   end Test_Create_Conflicts;

   ---------------------------------------------------------------------------
   --  Test Case: Ergonomic Helper Functions (Integers)
   ---------------------------------------------------------------------------

   type Integer_Helpers_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Integer_Helpers_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Integer_Helpers_Test);

   procedure Test_When_Less_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Less_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Greater_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Greater_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_In_Range_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_In_Range_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Integer_Helpers_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Ergonomic Helper Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Integer_Helpers_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_When_Less_Than_Requires'Access, AUnit.Format ("When_Less_Than_Requires")));
      AUnit.Test_Cases.Add_Routine (T, (Test_When_Less_Than_Forbids'Access, AUnit.Format ("When_Less_Than_Forbids")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Greater_Than_Requires'Access, AUnit.Format ("When_Greater_Than_Requires")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_When_Greater_Than_Forbids'Access, AUnit.Format ("When_Greater_Than_Forbids")));
      AUnit.Test_Cases.Add_Routine (T, (Test_When_In_Range_Requires'Access, AUnit.Format ("When_In_Range_Requires")));
      AUnit.Test_Cases.Add_Routine (T, (Test_When_In_Range_Forbids'Access, AUnit.Format ("When_In_Range_Forbids")));
   end Register_Tests;

   procedure Test_When_Less_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option       : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Parental_Consent : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("parental-consent"));
      Rule             : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_Less_Than_Requires (Age_Option, 18, [Args.Argument_Access (Parental_Consent)]);
      Assert (True, "When_Less_Than_Requires rule created successfully");
   end Test_When_Less_Than_Requires;

   procedure Test_When_Less_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option     : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Alcohol_Access : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("alcohol"));
      Rule           : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_Less_Than_Forbids (Age_Option, 21, [Args.Argument_Access (Alcohol_Access)]);
      Assert (True, "When_Less_Than_Forbids rule created successfully");
   end Test_When_Less_Than_Forbids;

   procedure Test_When_Greater_Than_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option      : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Senior_Discount : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("senior-discount"));
      Rule            : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_Greater_Than_Requires (Age_Option, 65, [Args.Argument_Access (Senior_Discount)]);
      Assert (True, "When_Greater_Than_Requires rule created successfully");
   end Test_When_Greater_Than_Requires;

   procedure Test_When_Greater_Than_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option       : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Student_Discount : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("student-discount"));
      Rule             : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_Greater_Than_Forbids (Age_Option, 25, [Args.Argument_Access (Student_Discount)]);
      Assert (True, "When_Greater_Than_Forbids rule created successfully");
   end Test_When_Greater_Than_Forbids;

   procedure Test_When_In_Range_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option   : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Working_Visa : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("working-visa"));
      Rule         : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_In_Range_Requires (Age_Option, 18, 65, [Args.Argument_Access (Working_Visa)]);
      Assert (True, "When_In_Range_Requires rule created successfully");
   end Test_When_In_Range_Requires;

   procedure Test_When_In_Range_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Age_Option     : constant Age_Options.Argument_Access :=
        Age_Options.Create_Option (Long_Name => To_String_Type ("age"), Description => To_String_Type ("User age"));
      Extreme_Sports : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("extreme-sports"));
      Rule           : TR.Typed_Rule;
   begin
      Rule := Age_Options.When_In_Range_Forbids (Age_Option, 0, 16, [Args.Argument_Access (Extreme_Sports)]);
      Assert (True, "When_In_Range_Forbids rule created successfully");
   end Test_When_In_Range_Forbids;

   ---------------------------------------------------------------------------
   --  Test Case: Ergonomic Helper Functions (Enumerations)
   ---------------------------------------------------------------------------

   type Enum_Helpers_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Enum_Helpers_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Enum_Helpers_Test);

   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Enum_Helpers_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Ergonomic Helper Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Enum_Helpers_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_When_Value_Requires'Access, AUnit.Format ("When_Value_Requires")));
      AUnit.Test_Cases.Add_Routine (T, (Test_When_Value_Forbids'Access, AUnit.Format ("When_Value_Forbids")));
   end Register_Tests;

   procedure Test_When_Value_Requires (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Auth_Option : constant Auth_Options.Argument_Access :=
        Auth_Options.Create_Option
          (Long_Name => To_String_Type ("auth-method"), Description => To_String_Type ("Authentication method"));
      Username    : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("username"));
      Password    : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("password"));
      Rule        : TR.Typed_Rule;
   begin
      Rule :=
        Auth_Options.When_Value_Requires
          (Auth_Option, Basic, [Args.Argument_Access (Username), Args.Argument_Access (Password)]);
      Assert (True, "When_Value_Requires rule created successfully");
   end Test_When_Value_Requires;

   procedure Test_When_Value_Forbids (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.16 llr_9_val.17
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Auth_Option : constant Auth_Options.Argument_Access :=
        Auth_Options.Create_Option
          (Long_Name => To_String_Type ("auth-method"), Description => To_String_Type ("Authentication method"));
      Admin_Flag  : constant Args.Flag_Access := Args.New_Flag (Long_Name => To_String_Type ("admin"));
      Rule        : TR.Typed_Rule;
   begin
      Rule := Auth_Options.When_Value_Forbids (Auth_Option, ApiKey, [Args.Argument_Access (Admin_Flag)]);
      Assert (True, "When_Value_Forbids rule created successfully");
   end Test_When_Value_Forbids;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (new Pattern_Creation_Test);
      Result.Add_Test (new Integer_Helpers_Test);
      Result.Add_Test (new Enum_Helpers_Test);
      return Result;
   end Suite;

end Aclida_Typed_Relationships_Tests;
