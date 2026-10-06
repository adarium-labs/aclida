-------------------------------------------------------------------------------
--  Aclida_Constrained_Enum_Description_Tests - Unit Tests (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CE-002)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Enumerations;

package body Aclida_Constrained_Enum_Description_Tests is

   package Args renames Aclida.CLI.Arguments;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Generic instantiation — a single enum instantiation whose description
   --  table is shared across every entity created from it (FUNC-CE-002).
   ---------------------------------------------------------------------------

   type Log_Level is (Debug, Info, Warning, Error);

   package Log_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);

   ---------------------------------------------------------------------------
   --  Test Case: Description_Test (FUNC-CE-002)
   ---------------------------------------------------------------------------

   type Description_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Description_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Description_Test);
   overriding
   procedure Set_Up (T : in out Description_Test);
   overriding
   procedure Tear_Down (T : in out Description_Test);

   --  @relation(FUNC-CE-002)
   procedure Test_Description_Of_Empty_Baseline (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Set_Then_Description_Of_Returns_Exact (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Reset_Same_Value_Replaces (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Clear_Value_Description_Removes (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Reset_Descriptions_Clears_All (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Description_Is_Display_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Facets_Are_Independent (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Detailed_Empty_When_No_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Detailed_Non_Empty_Labels_And_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(FUNC-CE-002)
   procedure Test_Descriptions_Shared_Across_Entity_Types (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Description_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enum Value Description Tests (FUNC-CE-002)");
   end Name;

   --  Clean per-value state before and after every routine so cases stay
   --  isolated regardless of ordering (both facets get their own reset).
   overriding
   procedure Set_Up (T : in out Description_Test) is
      pragma Unreferenced (T);
   begin
      Log_Enums.Reset_Descriptions;
      Log_Enums.Reset_Representation_Configuration;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Description_Test) is
      pragma Unreferenced (T);
   begin
      Log_Enums.Reset_Descriptions;
      Log_Enums.Reset_Representation_Configuration;
   end Tear_Down;

   overriding
   procedure Register_Tests (T : in out Description_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Description_Of_Empty_Baseline'Access,
          AUnit.Format
            ("Description: Description_Of is Empty_String when none registered"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Then_Description_Of_Returns_Exact'Access,
          AUnit.Format
            ("Description: Set_Value_Description then Description_Of returns exact text"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Reset_Same_Value_Replaces'Access,
          AUnit.Format ("Description: re-setting the same value replaces the description"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Clear_Value_Description_Removes'Access,
          AUnit.Format ("Description: Clear_Value_Description removes the description"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Reset_Descriptions_Clears_All'Access,
          AUnit.Format
            ("Description: Reset_Descriptions clears every registered description"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Description_Is_Display_Only'Access,
          AUnit.Format ("Description: descriptions do not affect parsing/validation"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Facets_Are_Independent'Access,
          AUnit.Format
            ("Description: description and representation facets are independent"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Detailed_Empty_When_No_Descriptions'Access,
          AUnit.Format
            ("Description: Get_Allowed_Values_Detailed is empty when no descriptions"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Detailed_Non_Empty_Labels_And_Descriptions'Access,
          AUnit.Format
            ("Description: Get_Allowed_Values_Detailed carries labels + descriptions in order"))); --  @relation(FUNC-CE-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Descriptions_Shared_Across_Entity_Types'Access,
          AUnit.Format
            ("Description: descriptions shared across option and argument entities"))); --  @relation(FUNC-CE-002)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Aspect 1: Baseline — no description registered yields Empty_String.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Description_Of_Empty_Baseline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert
        (Log_Enums.Description_Of (Debug) = Empty_String,
         "Description_Of must return Empty_String for a value with no description");
      Assert (Length (Log_Enums.Description_Of (Error)) = 0, "Unregistered description length must be 0");
   end Test_Description_Of_Empty_Baseline;

   ---------------------------------------------------------------------------
   --  Aspect 2: Set then read returns the exact registered text.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Set_Then_Description_Of_Returns_Exact (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Text : constant String_Type := +"Verbose diagnostic tracing";
   begin
      Log_Enums.Set_Value_Description (Debug, Text);
      Assert
        (Log_Enums.Description_Of (Debug) = Text,
         "Description_Of must return the exact string passed to Set_Value_Description");
   end Test_Set_Then_Description_Of_Returns_Exact;

   ---------------------------------------------------------------------------
   --  Aspect 3: Re-setting the same value replaces the previous description.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Reset_Same_Value_Replaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Log_Enums.Set_Value_Description (Warning, +"first text");
      Log_Enums.Set_Value_Description (Warning, +"second text");
      Assert
        (Log_Enums.Description_Of (Warning) = +"second text",
         "A later Set_Value_Description call must replace the previous description");
   end Test_Reset_Same_Value_Replaces;

   ---------------------------------------------------------------------------
   --  Aspect 4: Clear removes a single value's description.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Clear_Value_Description_Removes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Log_Enums.Set_Value_Description (Info, +"Informational messages");
      Assert
        (Log_Enums.Description_Of (Info) = +"Informational messages",
         "Precondition: description must be set before clearing");
      Log_Enums.Clear_Value_Description (Info);
      Assert
        (Log_Enums.Description_Of (Info) = Empty_String,
         "Clear_Value_Description must reset Description_Of to Empty_String");
   end Test_Clear_Value_Description_Removes;

   ---------------------------------------------------------------------------
   --  Aspect 5: Reset_Descriptions clears every registered description.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Reset_Descriptions_Clears_All (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Log_Enums.Set_Value_Description (Debug, +"d");
      Log_Enums.Set_Value_Description (Info, +"i");
      Log_Enums.Set_Value_Description (Warning, +"w");
      Log_Enums.Set_Value_Description (Error, +"e");

      Log_Enums.Reset_Descriptions;

      Assert (Log_Enums.Description_Of (Debug) = Empty_String, "Reset must clear Debug description");
      Assert (Log_Enums.Description_Of (Info) = Empty_String, "Reset must clear Info description");
      Assert (Log_Enums.Description_Of (Warning) = Empty_String, "Reset must clear Warning description");
      Assert (Log_Enums.Description_Of (Error) = Empty_String, "Reset must clear Error description");
   end Test_Reset_Descriptions_Clears_All;

   ---------------------------------------------------------------------------
   --  Aspect 6: Descriptions are display-only; parsing/validation unaffected.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Description_Is_Display_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Entity : constant Args.Argument_Access :=
        Log_Enums.Create_Option (Long_Name => +"log-level", Description => +"Logging verbosity level");
   begin
      Log_Enums.Set_Value_Description (Warning, +"Recoverable problems only");

      --  A registered canonical image still resolves normally, and the parsed
      --  typed value is exactly the value whose description was set.
      Args.Add_Value_From_String (Entity.all, +"warning");
      Assert (Log_Enums.Has_Value (Entity), "Has_Value must be True after parsing a value that carries a description");
      Assert
        (Log_Enums.Get_Value (Entity) = Warning,
         "Get_Value must resolve 'warning' to Warning regardless of any registered description");

      --  A value without any description parses just the same.
      declare
         Other : constant Args.Argument_Access := Log_Enums.Create_Option (Long_Name => +"other-level");
      begin
         Args.Add_Value_From_String (Other.all, +"debug");
         Assert
           (Log_Enums.Has_Value (Other) and then Log_Enums.Get_Value (Other) = Debug,
            "Parsing a value with no description must still succeed and resolve correctly");
      end;
   end Test_Description_Is_Display_Only;

   ---------------------------------------------------------------------------
   --  Aspect 7: Description and representation facets are independent.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Facets_Are_Independent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Rep_Before : constant String_Type := Log_Enums.Representation_Of (Debug);
   begin
      --  Setting a description does NOT change the representation.
      Log_Enums.Set_Value_Description (Debug, +"Verbose diagnostic tracing");
      Assert
        (Log_Enums.Representation_Of (Debug) = Rep_Before, "Set_Value_Description must not alter Representation_Of");

      --  Setting a representation does NOT change the description.
      Log_Enums.Set_Value_Representation (Debug, +"trace-mode");
      Assert
        (Log_Enums.Description_Of (Debug) = +"Verbose diagnostic tracing",
         "Set_Value_Representation must not alter Description_Of");
      Assert
        (Log_Enums.Representation_Of (Debug) = +"trace-mode",
         "Representation_Of must reflect the explicitly set representation");
   end Test_Facets_Are_Independent;

   ---------------------------------------------------------------------------
   --  Aspect 8: Get_Allowed_Values_Detailed empty when no descriptions set.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Detailed_Empty_When_No_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Entity  : constant Args.Argument_Access := Log_Enums.Create_Option (Long_Name => +"log-level");
      Details : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Entity.all);
   begin
      Assert
        (Args.Allowed_Value_Detail_Vectors.Is_Empty (Details),
         "Get_Allowed_Values_Detailed must return an EMPTY vector when no value has a description "
         & "(so help falls back to the single-line form)");
   end Test_Detailed_Empty_When_No_Descriptions;

   ---------------------------------------------------------------------------
   --  Aspect 9: Get_Allowed_Values_Detailed carries one entry per value in
   --  declaration order; Label = Representation_Of, Description = set text
   --  (empty for values without a description).
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Detailed_Non_Empty_Labels_And_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      use type Args.Allowed_Value_Detail_Vectors.Extended_Index;
      Entity  : constant Args.Argument_Access := Log_Enums.Create_Option (Long_Name => +"log-level");
      Details : Args.Allowed_Value_Details;
      Count   : Natural;
   begin
      --  Custom representation on one value; descriptions on a subset.
      Log_Enums.Set_Value_Representation (Warning, +"warn");
      Log_Enums.Set_Value_Description (Debug, +"Verbose diagnostic tracing");
      Log_Enums.Set_Value_Description (Warning, +"Recoverable problems only");

      Details := Args.Get_Allowed_Values_Detailed (Entity.all);
      Count := Natural (Args.Allowed_Value_Detail_Vectors.Length (Details));

      Assert
        (Count = Log_Level'Pos (Log_Level'Last) - Log_Level'Pos (Log_Level'First) + 1,
         "Detailed vector must carry exactly one entry per enum value (all values listed)");

      --  Entries must be in enum declaration order T'First .. T'Last, with the
      --  label equal to Representation_Of and the description equal to the set
      --  text (Empty_String for values with no description).
      declare
         Idx : Positive := 1;
      begin
         for V in Log_Level'First .. Log_Level'Last loop
            declare
               Detail : constant Args.Allowed_Value_Detail := Args.Allowed_Value_Detail_Vectors.Element (Details, Idx);
            begin
               Assert
                 (Detail.Label = Log_Enums.Representation_Of (V),
                  "Entry" & Positive'Image (Idx) & " Label must equal Representation_Of of the value in order");
               Assert
                 (Detail.Description = Log_Enums.Description_Of (V),
                  "Entry" & Positive'Image (Idx) & " Description must equal Description_Of of the value");
            end;
            Idx := Idx + 1;
         end loop;
      end;

      --  Explicitly assert the custom representation surfaces as the label and
      --  that a value with no description carries an empty description column.
      Assert
        (Args.Allowed_Value_Detail_Vectors.Element (Details, Log_Level'Pos (Warning) + 1).Label = +"warn",
         "Warning label must be its custom representation 'warn', never the raw Ada image");
      Assert
        (Args.Allowed_Value_Detail_Vectors.Element (Details, Log_Level'Pos (Info) + 1).Description = Empty_String,
         "Info has no description, so its Description column must be Empty_String");
   end Test_Detailed_Non_Empty_Labels_And_Descriptions;

   ---------------------------------------------------------------------------
   --  Aspect 10: Descriptions are shared per instantiation, observed via both
   --  an Enum_Option and an Enum_Argument from the same instantiation.
   --  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------
   procedure Test_Descriptions_Shared_Across_Entity_Types (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Opt_Entity : constant Args.Argument_Access := Log_Enums.Create_Option (Long_Name => +"log-level");
      Arg_Entity : constant Args.Argument_Access := Log_Enums.Create_Argument (Name => +"level");
   begin
      --  Set the description once (on the package instantiation, not an entity).
      Log_Enums.Set_Value_Description (Error, +"Unrecoverable failures");

      declare
         Opt_Details : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Opt_Entity.all);
         Arg_Details : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Arg_Entity.all);
      begin
         Assert
           (not Args.Allowed_Value_Detail_Vectors.Is_Empty (Opt_Details),
            "Enum_Option must observe the shared description (non-empty detailed list)");
         Assert
           (not Args.Allowed_Value_Detail_Vectors.Is_Empty (Arg_Details),
            "Enum_Argument must observe the shared description (non-empty detailed list)");
         Assert
           (Args.Allowed_Value_Detail_Vectors.Element (Opt_Details, Log_Level'Pos (Error) + 1).Description
            = +"Unrecoverable failures",
            "Option's detailed entry for Error must carry the shared description");
         Assert
           (Args.Allowed_Value_Detail_Vectors.Element (Arg_Details, Log_Level'Pos (Error) + 1).Description
            = +"Unrecoverable failures",
            "Argument's detailed entry for Error must carry the same shared description");
      end;
   end Test_Descriptions_Shared_Across_Entity_Types;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Description_Test);
      return Result;
   end Suite;

end Aclida_Constrained_Enum_Description_Tests;
