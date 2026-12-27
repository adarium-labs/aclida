with Aclida.UTF_8;
with Aclida.Containers.String_Vectors;
-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Enumerations_Tests - Tests for Enumeration Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Wide_Wide_Characters.Handling;
with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Arguments;
with Aclida.CLI.Callback_Outcome;
with Aclida.Errors;
with String_Types;          use String_Types;

with Aclida_Value_Support;

package body Aclida_Types_Constrained_Enumerations_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Enumeration Types for Testing
   ---------------------------------------------------------------------------

   --  Log level enumeration
   type Log_Level is (Debug, Info, Warning, Error, Critical);

   --  Output format enumeration
   type Output_Format is (JSON, XML, CSV, Plain_Text);

   --  Compression type enumeration
   type Compression is (None, Gzip, Bzip2, Lzma);

   --  Instantiate the generic for each test type
   package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);
   package Comp_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Compression);

   type Run_Mode is (Dry_Run, Full_Run);
   package Run_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Run_Mode);

   --  Two-octet code point U+00B7 (MIDDLE DOT): the multi-octet separator of the tests below.
   Middle_Dot : constant String := Character'Val (16#C2#) & Character'Val (16#B7#);

   type Letter is ('a', 'B', 'c');
   package Letter_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Letter);

   --  Two literals, Kilo and Mega, for the simple-folding test (library level: the instance's options
   --  are accessed after the test procedure returns the value only).
   type Unit_Scale is (Kilo, Mega);
   package Scale_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Unit_Scale);

   type Verbosity is (Quiet, Normal, Loud);
   package Verb_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Verbosity);

   use type Aclida.CLI.Arguments.Category_Access;

   --  Test category constant (Category_Access references long-lived storage).
   Logging_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category (Name => "Logging Options", Description => "");

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result;

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result ("info", "Informational logging");
   end Static_Completion_Provider;

   function Make_Log_Vector (A, B : Log_Level) return Log_Args.Value_Vector is
      Result : Log_Args.Value_Vector;
   begin
      Log_Args.Value_Vectors.Append (Result, A);
      Log_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Log_Vector;

   function Make_Compression_Vector (A, B : Compression) return Comp_Args.Value_Vector is
      Result : Comp_Args.Value_Vector;
   begin
      Comp_Args.Value_Vectors.Append (Result, A);
      Comp_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Compression_Vector;

   ---------------------------------------------------------------------------
   --  Test Case: Log Level Operations
   ---------------------------------------------------------------------------
   type Log_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Log_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Log_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Literal_Spelling_Matches_Attribute (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Literal_Simple_Folding_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Values_Exact_Representations_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Collection_Preserves_Representations (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Log_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Log Level Enumeration Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Log_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Literal_Spelling_Matches_Attribute'Access,
          AUnit.Format ("Literal spelling accepted as T'Wide_Wide_Value does")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Enum'Access, AUnit.Format ("Parse valid enumeration")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Case_Insensitive'Access, AUnit.Format ("Parse case-insensitive enumeration")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Literal_Simple_Folding_Non_ASCII'Access,
          AUnit.Format ("Parse enumeration literal with simple case folding (non-ASCII)")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Invalid_Enum'Access, AUnit.Format ("Parse invalid enumeration")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata_Parity'Access, AUnit.Format ("Create option with full metadata parity")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Default_Collection'Access, AUnit.Format ("Create argument with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completion_Values_Exact_Representations_In_Order'Access,
          AUnit.Format ("Get_Completion_Values lists the exact representations in order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create option with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Collection_Preserves_Representations'Access,
          AUnit.Format ("Default collections preserve representation behavior")));
   end Register_Tests;

   --  ADR-0041 differential: the spelling fallback no longer calls
   --  T'Wide_Wide_Value. Over a corpus, a text the attribute accepts must be
   --  accepted with the same value; a text it rejects may only be accepted
   --  through the derived representation (lowercase image, '_' written '-').
   --  The attribute is the reference here, in test code only.
   Corpus_Size : constant := 39;

   function Corpus_Entry (Index : Positive) return Wide_Wide_String is
      Tab : constant Wide_Wide_String := [Wide_Wide_Character'Val (9)];
      LF  : constant Wide_Wide_String := [Wide_Wide_Character'Val (10)];
   begin
      case Index is
         when 1      =>
            return "";

         when 2      =>
            return " ";

         when 3      =>
            return "json";

         when 4      =>
            return "JSON";

         when 5      =>
            return "JsOn";

         when 6      =>
            return "  json";

         when 7      =>
            return "json  ";

         when 8      =>
            return " json ";

         when 9      =>
            return Tab & "json" & Tab;

         when 10     =>
            return "json" & LF;

         when 11     =>
            return "js on";

         when 12     =>
            return "plain_text";

         when 13     =>
            return "PLAIN_TEXT";

         when 14     =>
            return " Plain_Text ";

         when 15     =>
            return "plain-text";

         when 16     =>
            return "plain text";

         when 17     =>
            return "plain__text";

         when 18     =>
            return "_plain_text";

         when 19     =>
            return "plain_text_";

         when 20     =>
            return "1";

         when 21     =>
            return "0";

         when 22     =>
            return "+1";

         when 23     =>
            return "xml!";

         when 24     =>
            return "'a'";

         when 25     =>
            return "'A'";

         when 26     =>
            return "'b'";

         when 27     =>
            return "'B'";

         when 28     =>
            return " 'c' ";

         when 29     =>
            return "a";

         when 30     =>
            return "B";

         when 31     =>
            return "''";

         when 32     =>
            return "'";

         when 33     =>
            return "''''";

         when 34     =>
            return "[""41""]";

         when 35     =>
            return "js" & [Wide_Wide_Character'Val (16#F3#)] & "n";

         when 36     =>
            return [Wide_Wide_Character'Val (16#1F600#)];

         when 37     =>
            return "csv" & [Wide_Wide_Character'Val (0)];

         when 38     =>
            return Tab & LF & "xml";

         when others =>
            return "'" & [Wide_Wide_Character'Val (16#F3#)] & "'";
      end case;
   end Corpus_Entry;

   generic
      type E is (<>);
      with package Args is new Aclida.CLI.Types.Constrained.Enumerations (T => E);
   procedure Compare_With_Attribute (Label : String);

   procedure Compare_With_Attribute (Label : String) is
      function Lower_Representation (V : E) return Wide_Wide_String is
         Image : Wide_Wide_String := Ada.Wide_Wide_Characters.Handling.To_Lower (E'Wide_Wide_Image (V));
      begin
         for C of Image loop
            if C = '_' then
               C := '-';
            end if;
         end loop;
         return Image;
      end Lower_Representation;
   begin
      for Index in 1 .. Corpus_Size loop
         declare
            Text         : constant Wide_Wide_String := Corpus_Entry (Index);
            Where        : constant String := Label & ", corpus entry" & Index'Image;
            Attribute    : E := E'First;
            By_Attribute : Boolean := True;
            By_Rep       : Boolean := False;
            Option       : constant Args.Argument_Access := Args.Create_Option (Long_Name => "x");
            Message      : constant String :=
              Aclida_Value_Support.Rejection_Message (Option.all'Access, To_UTF_8 (From_Wide_Wide_String (Text)));
         begin
            begin
               Attribute := E'Wide_Wide_Value (Text);
            exception
               when Constraint_Error =>
                  By_Attribute := False;
            end;

            for V in E loop
               if Ada.Wide_Wide_Characters.Handling.To_Lower (Text) = Lower_Representation (V) then
                  By_Rep := True;
                  Attribute := V;
               end if;
            end loop;

            Assert ((Message = "") = (By_Attribute or else By_Rep), Where & ": acceptance differs, message " & Message);
            if Message = "" then
               Assert (Args.Get_Value (Option) = Attribute, Where & ": value differs");
            end if;
         end;
      end loop;
   end Compare_With_Attribute;

   procedure Compare_Format is new Compare_With_Attribute (Output_Format, Format_Args);
   procedure Compare_Letter is new Compare_With_Attribute (Letter, Letter_Args);

   procedure Test_Literal_Spelling_Matches_Attribute (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
   begin
      Compare_Format ("Output_Format");
      Compare_Letter ("Letter");
   end Test_Literal_Spelling_Matches_Attribute;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "log-level", Short_Name => 'l', Description => "Logging verbosity");
   begin
      Assert (not Log_Args.Has_Value (Log_Opt), "Option without default should have no value");
      Assert (Log_Args.Value_Count (Log_Opt) = 0, "Value count should be 0");
      Assert (Aclida.CLI.Arguments.Get_Name (Log_Opt) = "log-level", "Name should be 'log-level'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Log_Opt) = 'l', "Short name should be 'l'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option
          (Long_Name => "log-level", Short_Name => 'l', Description => "Logging verbosity", Default => Info);
   begin
      Assert (Log_Args.Has_Value (Log_Opt), "Option with default should have a value");
      Assert (Log_Args.Value_Count (Log_Opt) = 1, "Value count should be 1");
      Assert (Log_Args.Get_Value (Log_Opt) = Info, "Default value should be Info");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "Warning");
      Assert (Log_Args.Has_Value (Log_Opt), "Should have a value after successful parse");
      Assert (Log_Args.Get_Value (Log_Opt) = Warning, "Parsed value should be Warning");
   end Test_Parse_Valid_Enum;

   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      --  Test lowercase
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "debug");
      Assert (Log_Args.Get_Value (Log_Opt) = Debug, "Parsed value should be Debug");

      --  Test uppercase
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "ERROR");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Error, "Parsed value should be Error");

      --  Test mixed case
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "CrItIcAl");
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Critical, "Parsed value should be Critical");
   end Test_Parse_Case_Insensitive;

   --  Simple case folding of an identifier literal: the KELVIN SIGN (U+212A, simple lower-case k)
   --  folds to k, so the spelling K + "ILO" (KELVIN SIGN first) is a spelling of the literal Kilo on the back ends
   --  that count code points.
   --  The standard back end counts bytes (the mapping shrinks the UTF-8 form, so it is not applied
   --  there, as documented): the same input is rejected there. The ASCII spellings are always accepted.
   procedure Test_Literal_Simple_Folding_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      K_Sign : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#212A#);
      Kelvin : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'(K_Sign & "ILO"));
      Upper  : constant Scale_Args.Argument_Access := Scale_Args.Create_Option (Long_Name => "upper");
      Folded : constant Scale_Args.Argument_Access := Scale_Args.Create_Option (Long_Name => "folded");
   begin
      Aclida_Value_Support.Add_Accepted (Upper.all, "KILO");
      Assert (Scale_Args.Get_Value (Upper) = Kilo, "the ASCII spelling shall parse to Kilo");

      if Length (From_Wide_Wide_String (Wide_Wide_String'(1 => K_Sign))) = 1 then
         Aclida_Value_Support.Add_Accepted (Folded.all, To_UTF_8 (Kelvin));
         Assert (Scale_Args.Get_Value (Folded) = Kilo, "the folded spelling shall parse to Kilo");
      else
         Assert
           (Aclida_Value_Support.Rejection_Message (Folded.all'Access, To_UTF_8 (Kelvin)) /= "",
            "standard back end: the KELVIN SIGN is not folded and the spelling is rejected");
      end if;
   end Test_Literal_Simple_Folding_Non_ASCII;

   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Log_Opt.all'Access, "verbose")
         = "value 'verbose' is not one of the allowed values: 'debug', 'info', 'warning', 'error', 'critical'",
         "Parsing 'verbose' should fail (not a valid enum)");
   end Test_Parse_Invalid_Enum;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained enumeration package is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "debug");
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "info");
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "error");

      Assert (Log_Args.Value_Count (Log_Opt) = 3, "Should have 3 values");
      Assert (Log_Args.Get_Value_At (Log_Opt, 1) = Debug, "First value should be Debug");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Info, "Second value should be Info");
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Error, "Third value should be Error");
   end Test_Multiple_Values;

   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option metadata-parity surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option
          (Long_Name           => "log-level",
           Short_Name          => 'l',
           Description         => "Logging verbosity",
           Is_Deprecated       => True,
           Deprecation_Message => "Use --verbosity instead",
           Group_ID            => "logging",
           Category            => Logging_Options_Cat'Access,
           Hidden              => True,
           Inheritable         => False,
           Value_Hint          => File_Path,
           Completion_Provider => Static_Completion_Provider'Access,
           Env_Name            => "APP_LOG_LEVEL",
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Allow_Empty_Env     => True,
           Default             => Info);
   begin
      Assert (Aclida.CLI.Arguments.Get_Description (Log_Opt) = "Logging verbosity", "Description should match");
      Assert (Aclida.CLI.Arguments.Is_Deprecated (Log_Opt), "Option should be deprecated");
      Assert
        (Aclida.CLI.Arguments.Get_Deprecation_Message (Log_Opt) = "Use --verbosity instead",
         "Deprecation message should match");
      Assert (Aclida.CLI.Arguments.Get_Group_ID (Log_Opt) = "logging", "Group ID should match");
      Assert (Aclida.CLI.Arguments.Get_Category (Log_Opt) = Logging_Options_Cat'Access, "Category should match");
      Assert (Aclida.CLI.Arguments.Is_Hidden (Log_Opt), "Option should be hidden");
      Assert (Aclida.CLI.Arguments.Is_Inheritable (Log_Opt) = False, "Option should not be inheritable");
      Assert (Aclida.CLI.Arguments.Get_Value_Hint (Log_Opt) = File_Path, "Value hint should match");
      Assert
        (Aclida.CLI.Arguments.Get_Completion_Provider (Log_Opt) = Static_Completion_Provider'Access,
         "Completion provider should match");
      Assert (Aclida.CLI.Arguments.Get_Env_Name (Log_Opt) = "APP_LOG_LEVEL", "Env name should match");
      Assert (Aclida.CLI.Arguments.Is_Env_Explicit (Log_Opt), "Env should be explicit");
      Assert (Aclida.CLI.Arguments.Is_Sensitive (Log_Opt), "Sensitive flag should match");
      Assert (Aclida.CLI.Arguments.Has_Allow_Empty_Env (Log_Opt), "Allow_Empty_Env should match");
   end Test_Create_Option_With_Metadata_Parity;

   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Log_Args.Value_Vector := Make_Log_Vector (Debug, Info);
      Log_Arg  : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "levels", Defaults => Defaults);
   begin
      Assert (Log_Args.Has_Value (Log_Arg), "Argument with defaults should have value");
      Assert (Log_Args.Value_Count (Log_Arg) = 2, "Argument should expose both default values");
      Assert (Log_Args.Get_Value_At (Log_Arg, 1) = Debug, "First default should match");
      Assert (Log_Args.Get_Value_At (Log_Arg, 2) = Info, "Second default should match");
   end Test_Create_Argument_Default_Collection;

   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Log_Args.Value_Vector := Make_Log_Vector (Debug, Info);
      Log_Opt  : constant Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => "levels", Defaults => Defaults);
   begin
      Assert (Log_Args.Has_Value (Log_Opt), "Option with defaults should have value");
      Assert (Log_Args.Value_Count (Log_Opt) = 2, "Option should expose both default values");
      Assert (Log_Args.Get_Value_At (Log_Opt, 1) = Debug, "First default should match");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Info, "Second default should match");
   end Test_Create_Option_Default_Collection;

   procedure Test_Default_Collection_Preserves_Representations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Default_Value_As_String spelling only; no help output (llr_9_val.9) is rendered
      pragma Unreferenced (T);
      Defaults : constant Comp_Args.Value_Vector := Make_Compression_Vector (Gzip, Bzip2);
      Comp_Opt : constant Comp_Args.Argument_Access :=
        Comp_Args.Create_Option (Long_Name => "compression", Defaults => Defaults);
   begin
      Comp_Args.Reset_Representation_Configuration;
      Comp_Args.Set_Value_Representation (Gzip, "gz");
      Comp_Args.Set_Value_Representation (Bzip2, "bz2");
      Assert
        (Aclida.CLI.Arguments.Get_Default_Value_As_String (Comp_Opt) = "gz",
         "Default string should continue to use enum representation");
      Comp_Args.Reset_Representation_Configuration;
   end Test_Default_Collection_Preserves_Representations;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validators
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raising_Validator_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Enumeration Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raising_Validator_Is_Callback_Error'Access,
          AUnit.Format ("Raising custom validator fails closed, outcome carries the exception")));
   end Register_Tests;

   --  Custom validator: Only allow production-safe log levels (no Debug)
   function Validate_Production_Safe (Value : Log_Level) return Validation_Result is
   begin
      if Value = Debug then
         return Validation_Failure ("Debug level not allowed in production");
      end if;
      return Validation_Success;
   end Validate_Production_Safe;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "info");
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Log_Opt)),
         "Info level should pass production-safe validation");
      Assert (Log_Args.Get_Value (Log_Opt) = Info, "Value should be Info");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
      Result  : Validation_Result;
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "debug");
      Result := Aclida.CLI.Arguments.Validate (Log_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Debug level should fail production-safe validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Debug level not allowed in production",
         "the validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");
   end Test_Custom_Validator_Failure;

   --  A raising validator fails closed and its outcome carries the exception
   --  (ADR-0042 layer 8, llr_9_val.33).
   function Raise_On_Debug (Value : Log_Level) return Validation_Result is
   begin
      if Value = Debug then
         raise Program_Error with "debug check";
      end if;
      return Validation_Success;
   end Raise_On_Debug;

   procedure Test_Raising_Validator_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Log_Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "log-level");
   begin
      Log_Args.Add_Validator (Log_Opt, Raise_On_Debug'Access);
      Aclida_Value_Support.Add_Accepted (Log_Opt.all, "debug");
      Assert
        (Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Log_Opt)),
         "a raising validator fails closed: the value is not read as valid");
      declare
         Outcome : constant Aclida.CLI.Callback_Outcome.Outcome :=
           Aclida.CLI.Arguments.Last_Validator_Outcome (Log_Opt);
      begin
         Assert (not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome), "the raise is recorded on the argument");
         Assert
           (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome) = "debug check",
            "the outcome carries the exception message, got "
            & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome));
         --  A non-ASCII message given to Raised_Outcome comes back as the same octets (ADR-0045).
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := "d" & Character'Val (16#C3#) & Character'Val (16#A9#);
         begin
            Assert
              (Aclida.CLI.Callback_Outcome.Exception_Message_Of
                 (Aclida.CLI.Callback_Outcome.Raised_Outcome ("PROGRAM_ERROR", Text))
               = Text,
               "a non-ASCII outcome message must round-trip");
         end;
      end;
   end Test_Raising_Validator_Is_Callback_Error;

   ---------------------------------------------------------------------------
   --  Test Case: Output Format Type
   ---------------------------------------------------------------------------
   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case);

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Prefix_And_Suffix_Are_Removed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multibyte_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Large_Description_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Explicit_Value_Representation_Is_Used (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Output Format Enumeration Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Valid_Values_Description'Access, AUnit.Format ("Valid values description")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Underscore_Enum'Access, AUnit.Format ("Parse enum with underscore")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Prefix_And_Suffix_Are_Removed'Access, AUnit.Format ("Trim prefix and suffix from enum values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Separator_Is_Configurable'Access, AUnit.Format ("Configure enum separator")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multibyte_Separator_Is_Configurable'Access,
          AUnit.Format ("Configure a multi-octet enum separator (dry" & Middle_Dot & "run)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Large_Description_Round_Trips'Access, AUnit.Format ("Enum description above 100 000 octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Explicit_Value_Representation_Is_Used'Access, AUnit.Format ("Use explicit enum representations")));
   end Register_Tests;

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Valid_Values_Description is non-empty; no help output (llr_12_help.5) is rendered
      pragma Unreferenced (T);
      Desc : constant String_Type := To_String_Type (Format_Args.Valid_Values_Description);
   begin
      Assert (Length (Desc) > 0, "Valid values description should not be empty");
   end Test_Valid_Values_Description;

   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Format_Opt : constant Format_Args.Argument_Access := Format_Args.Create_Option (Long_Name => "format");
   begin
      --  Test parsing enum with underscore
      Aclida_Value_Support.Add_Accepted (Format_Opt.all, "plain_text");
      Assert (Format_Args.Get_Value (Format_Opt) = Plain_Text, "Parsed value should be Plain_Text");

      --  Test uppercase with underscore
      Aclida_Value_Support.Add_Accepted (Format_Opt.all, "PLAIN_TEXT");
      Assert (Format_Args.Value_Count (Format_Opt) = 2, "Should have 2 values after second parse");
   end Test_Underscore_Enum;

   type Protocol_Type is (Proto_HTTP_Enum_T, Proto_GRPC_Enum_T, Proto_UDP_Enum_T);
   package Protocol_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Protocol_Type);

   procedure Test_Prefix_And_Suffix_Are_Removed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: representation prefix/suffix configuration is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Protocol_Opt : constant Protocol_Args.Argument_Access := Protocol_Args.Create_Option (Long_Name => "protocol");
      Desc         : String_Type;
   begin
      Protocol_Args.Reset_Representation_Configuration;
      Protocol_Args.Configure_Representation (Prefix => "proto_", Suffix => "_enum_t");

      Aclida_Value_Support.Add_Accepted (Protocol_Opt.all, "grpc");
      Assert (Protocol_Args.Get_Value (Protocol_Opt) = Proto_GRPC_Enum_T, "Should parse trimmed representation");

      Desc := To_String_Type (Protocol_Args.Valid_Values_Description);
      Assert (Desc = To_String_Type ("http, grpc, udp"), "Description should use trimmed representations");

      Protocol_Args.Reset_Representation_Configuration;
   end Test_Prefix_And_Suffix_Are_Removed;

   procedure Test_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: representation separator configuration is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Format_Opt : constant Format_Args.Argument_Access := Format_Args.Create_Option (Long_Name => "format");
   begin
      Format_Args.Reset_Representation_Configuration;
      Format_Args.Configure_Representation (Separator => "_");

      Aclida_Value_Support.Add_Accepted (Format_Opt.all, "plain_text");
      Assert
        (Format_Args.Get_Value (Format_Opt) = Plain_Text, "Underscore separator should be accepted when configured");
      Assert
        (To_String_Type (Format_Args.Valid_Values_Description) = To_String_Type ("json, xml, csv, plain_text"),
         "Description should preserve underscore separator when configured");

      Format_Args.Reset_Representation_Configuration;
   end Test_Separator_Is_Configurable;

   procedure Test_Multibyte_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: representation separator configuration is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Mode_Opt : constant Run_Args.Argument_Access := Run_Args.Create_Option (Long_Name => "mode");
   begin
      Run_Args.Reset_Representation_Configuration;
      Run_Args.Configure_Representation (Separator => Middle_Dot);
      Assert
        (Run_Args.Representation_Of (Dry_Run) = "dry" & Middle_Dot & "run",
         "the separator is a code point: Dry_Run must be represented dry" & Middle_Dot & "run");
      Aclida_Value_Support.Add_Accepted (Mode_Opt.all, "dry" & Middle_Dot & "run");
      Assert
        (Run_Args.Get_Value (Mode_Opt) = Dry_Run,
         "dry" & Middle_Dot & "run must be accepted when the multi-octet separator is configured");
      Run_Args.Reset_Representation_Configuration;
   end Test_Multibyte_Separator_Is_Configurable;

   --  A description above the 100 000-octet threshold is stored and returned byte for byte.
   procedure Test_Large_Description_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: enumeration description storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Big : String (1 .. 120_000);
   begin
      for I in 1 .. 60_000 loop
         Big (2 * I - 1) := Character'Val (16#C3#);
         Big (2 * I) := Character'Val (16#A9#);
      end loop;
      Log_Args.Set_Value_Description (Debug, Big);
      Assert (Log_Args.Description_Of (Debug) = Big, "a description above 100 000 octets must come back byte for byte");
      Log_Args.Clear_Value_Description (Debug);
   end Test_Large_Description_Round_Trips;

   procedure Test_Explicit_Value_Representation_Is_Used (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: explicit value representations (Set_Value_Representation) are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Comp_Opt : constant Comp_Args.Argument_Access :=
        Comp_Args.Create_Option (Long_Name => "compression", Default => Gzip);
   begin
      Comp_Args.Reset_Representation_Configuration;
      Comp_Args.Set_Value_Representation (None, "off");
      Comp_Args.Set_Value_Representation (Gzip, "gz");
      Comp_Args.Set_Value_Representation (Bzip2, "bz2");
      Comp_Args.Set_Value_Representation (Lzma, "lzma2");

      Aclida_Value_Support.Add_Accepted (Comp_Opt.all, "bz2");
      Assert (Comp_Args.Get_Value_At (Comp_Opt, 1) = Bzip2, "Explicit representation should parse to enum value");
      Assert
        (Aclida.CLI.Arguments.Get_Default_Value_As_String (Comp_Opt) = "gz",
         "Default string should use explicit representation");
      Assert
        (To_String_Type (Comp_Args.Valid_Values_Description) = To_String_Type ("off, gz, bz2, lzma2"),
         "Allowed values should use explicit representations");

      Comp_Args.Reset_Representation_Configuration;
   end Test_Explicit_Value_Representation_Is_Used;

   ---------------------------------------------------------------------------
   --  Test Case: Enum Argument (Positional) Operations
   ---------------------------------------------------------------------------
   type Argument_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Test_Case);

   procedure Test_Argument_Value_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Invalid_Value_Raises (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Argument_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Argument Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Argument_Value_Lifecycle'Access, AUnit.Format ("Argument value lifecycle and defaults")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Argument_Invalid_Value_Raises'Access, AUnit.Format ("Argument rejects an invalid value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Argument_Validators'Access, AUnit.Format ("Argument applies validators")));
   end Register_Tests;

   function Reject_Critical (Value : Log_Level) return Validation_Result is
   begin
      if Value = Critical then
         return Validation_Failure ("Critical not allowed");
      end if;
      return Validation_Success;
   end Reject_Critical;

   procedure Test_Argument_Value_Lifecycle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the positional Enum_Argument factory, default, reset and value accessors are generic
      --  enum plumbing; no test-verified LLR governs these accessors
      pragma Unreferenced (T);
      Arg     : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "level");
      Default : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "level", Default => Info);
   begin
      Assert (not Log_Args.Has_Value (Arg), "A fresh argument must have no value");
      Assert (not Aclida.CLI.Arguments.Is_Set (Arg), "A fresh argument must be unset");
      Assert (Log_Args.Value_Count (Arg) = 0, "A fresh argument must have zero values");
      Assert (Aclida.CLI.Arguments.Default_Count (Arg) = 0, "A fresh argument must have no default");
      Assert
        (Aclida.CLI.Arguments.Get_Default_Value_As_String (Arg) = "",
         "A fresh argument's default string must be empty");
      Assert
        (Aclida.CLI.Arguments.Get_Allowed_Values_Description (Arg.all)'Length > 0,
         "The allowed-values description must be non-empty");
      declare
         Completion_Values : constant Aclida.Containers.String_Vectors.Vector :=
           Aclida.CLI.Arguments.Get_Completion_Values (Arg.all);
      begin
         Assert
           (Natural (Aclida.Containers.String_Vectors.Length (Completion_Values)) > 0,
            "The completion values must be non-empty");
      end;
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Arg)),
         "Validating an argument with no values must succeed");

      Aclida_Value_Support.Add_Accepted (Arg.all, "warning");
      Assert (Log_Args.Has_Value (Arg), "A converted argument must report a value");
      Assert (Aclida.CLI.Arguments.Is_Set (Arg), "A converted argument must be set");
      Assert (Log_Args.Value_Count (Arg) = 1, "One conversion must store one typed value");
      Assert (Log_Args.Get_Value (Arg) = Warning, "The stored typed value must be Warning");

      Aclida.CLI.Arguments.Reset (Arg.all);
      Assert (not Aclida.CLI.Arguments.Is_Set (Arg), "Reset must clear the typed values");
      Assert (Log_Args.Value_Count (Arg) = 0, "Reset must leave zero values");

      Assert (Aclida.CLI.Arguments.Default_Count (Default) = 1, "The declared default must be counted");
      Assert
        (Aclida.CLI.Arguments.Get_Default_Value_As_String (Default) = "info",
         "The default string must use the value representation");
      Assert (Log_Args.Has_Value (Default), "A default-only argument must report a value");

      declare
         Info : constant Aclida.CLI.Arguments.Type_Info := Aclida.CLI.Arguments.Get_Type_Info (Arg.all);
      begin
         Assert
           (Natural (Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors.Length (Info.Values)) = 5,
            "Get_Type_Info must list every enumeration literal");
      end;
   end Test_Argument_Value_Lifecycle;

   procedure Test_Argument_Invalid_Value_Raises (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Arg : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "level");
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Arg.all'Access, "verbose")
         = "value 'verbose' is not one of the allowed values: 'debug', 'info', 'warning', 'error', 'critical'",
         "Converting an unknown value must be reported as a rejection");
   end Test_Argument_Invalid_Value_Raises;

   procedure Test_Argument_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Instance_Only : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "instance");
      Unvalidated   : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "plain");
      Typed         : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "typed");
      Result        : Validation_Result;
   begin
      --  Instance validator only: the type-validator branch is skipped.
      Log_Args.Add_Validator (Instance_Only, Reject_Critical'Access);
      Aclida_Value_Support.Add_Accepted (Instance_Only.all, "info");
      Result := Aclida.CLI.Arguments.Validate (Instance_Only);
      Assert (not Validation_Results.Is_Failure (Result), "Info must pass the instance validator");
      Aclida_Value_Support.Add_Accepted (Instance_Only.all, "critical");
      Result := Aclida.CLI.Arguments.Validate (Instance_Only);
      Assert (Validation_Results.Is_Failure (Result), "Critical must fail the instance validator");

      --  No validators: the validator loop does not run.
      Aclida_Value_Support.Add_Accepted (Unvalidated.all, "info");
      Result := Aclida.CLI.Arguments.Validate (Unvalidated);
      Assert (not Validation_Results.Is_Failure (Result), "An argument without validators must pass");

      --  Type validator and instance validator: both paths run.
      Log_Args.Set_Type_Validator (Typed, Reject_Critical'Access);
      Log_Args.Add_Validator (Typed, Reject_Critical'Access);
      Aclida_Value_Support.Add_Accepted (Typed.all, "info");
      Result := Aclida.CLI.Arguments.Validate (Typed);
      Assert (not Validation_Results.Is_Failure (Result), "Info must pass the type and instance validators");
      Aclida_Value_Support.Add_Accepted (Typed.all, "critical");
      Result := Aclida.CLI.Arguments.Validate (Typed);
      Assert (Validation_Results.Is_Failure (Result), "Critical must fail the type validator");
   end Test_Argument_Validators;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   ---------------------------------------------------------------------------
   --  Test Case: Raw Values by Kind, Defaults and Ingress Rejection
   ---------------------------------------------------------------------------
   type Raw_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case);

   procedure Test_Raw_Values_By_Kind (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Defaults_To_Rendered_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ingress_Rejects_Unknown_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Enumeration Raw Values, Defaults and Ingress Rejection");
   end Name;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Raw_Values_By_Kind'Access, AUnit.Format ("Raw values of an option and an environment variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Defaults_To_Rendered_Text'Access,
          AUnit.Format ("Raw value of a default is its rendered text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ingress_Rejects_Unknown_Literal'Access,
          AUnit.Format ("Ingress rejects an unknown literal without storing it")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Raw_Is_Not_Absence'Access,
          AUnit.Format ("An empty received raw value is kept, not replaced by the default text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Values_Of_Foreign_Handle_Is_Empty'Access,
          AUnit.Format ("Raw values of a handle of another kind are empty")));
   end Register_Tests;

   --  The raw octets of an option and of an environment variable are the received text (llr_8_parse.58, llr_17_env.35).
   procedure Test_Raw_Values_By_Kind (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58 llr_17_env.35
      pragma Unreferenced (T);
      Opt     : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "level");
      Env     : constant Log_Args.Argument_Access := Log_Args.Create_Environment_Variable (Name => "LEVEL");
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Opt.all, "error", "Error", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option literal must be accepted");
      Assert (Log_Args.Get_Value (Opt) = Log_Level'(Error), "The option must store Error");
      Assert (Log_Args.Get_Raw_Value (Opt) = "Error", "The raw value must keep the received octets");
      declare
         Raws : constant Aclida.CLI.Native_Vectors.Vector := Log_Args.Get_Raw_Values (Opt);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 1, "One raw value must be stored");
         Assert (Aclida.CLI.Native_Vectors.Element (Raws, 1) = "Error", "The stored raw value must be Error");
      end;

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env.all, "critical", "critical", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment literal must be accepted");
      Assert (Log_Args.Get_Value (Env) = Log_Level'(Critical), "The environment variable must store Critical");
      Assert (Log_Args.Get_Raw_Value (Env) = "critical", "The environment raw value must keep the received text");
   end Test_Raw_Values_By_Kind;

   --  A default has no received octets: its raw value is the text its default renders (llr_8_parse.60).
   procedure Test_Raw_Value_Defaults_To_Rendered_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Opt : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "level", Default => Info);
   begin
      Assert (Log_Args.Get_Raw_Value (Opt) = "info", "The raw value of a default must be its rendered text");
   end Test_Raw_Value_Defaults_To_Rendered_Text;

   --  An unknown literal fails the ingress and stores no value (llr_11_constrained_enumerations.2).
   procedure Test_Ingress_Rejects_Unknown_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_11_constrained_enumerations.2
      pragma Unreferenced (T);
      Arg     : constant Log_Args.Argument_Access := Log_Args.Create_Argument (Name => "level");
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "verbose", "verbose", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), "An unknown literal must fail the ingress");
      Assert (Log_Args.Value_Count (Arg) = 0, "A rejected literal must store no value");
   end Test_Ingress_Rejects_Unknown_Literal;

   --  A stored raw value that is empty is a received value: the default does not replace it (llr_8_parse.58).
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Option_Arg : constant Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => "level", Default => Info);
      Outcome    : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Arg.all, "error", "", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Log_Args.Get_Raw_Value (Option_Arg) = "", "An empty received raw value must not become the default text");
      declare
         Raw_Values : constant Aclida.CLI.Native_Vectors.Vector := Log_Args.Get_Raw_Values (Option_Arg);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raw_Values)) = 1, "Get_Raw_Values must hold one raw value");
         Assert (Aclida.CLI.Native_Vectors.Element (Raw_Values, 1) = "", "Get_Raw_Values must hold an empty raw value");
      end;
   end Test_Empty_Raw_Is_Not_Absence;

   --  A handle of another kind has no raw values of this type: Get_Raw_Values is empty.
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a flag is not a value-bearing handle; no LLR states this boundary, it is not a clause
      pragma Unreferenced (T);
      Flag : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Arguments.To_Argument_Access (Aclida.CLI.Arguments.New_Flag (Long_Name => "verbose"));
      Raws : constant Aclida.CLI.Native_Vectors.Vector := Log_Args.Get_Raw_Values (Flag);
   begin
      Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 0, "A handle of another kind has no raw values");
   end Test_Raw_Values_Of_Foreign_Handle_Is_Empty;

   procedure Test_Completion_Values_Exact_Representations_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: exact completion representations of an enumeration; the completion LLR is covered elsewhere
      pragma Unreferenced (T);
      Arg    : constant Verb_Args.Argument_Access := Verb_Args.Create_Argument (Name => "verbosity");
      Values : constant Aclida.Containers.String_Vectors.Vector := Aclida.CLI.Arguments.Get_Completion_Values (Arg.all);
   begin
      Assert (Natural (Aclida.Containers.String_Vectors.Length (Values)) = 3, "three completion values expected");
      Assert (Aclida.Containers.String_Vectors.Element (Values, 1) = "quiet", "first completion value must be quiet");
      Assert
        (Aclida.Containers.String_Vectors.Element (Values, 2) = "normal", "second completion value must be normal");
      Assert (Aclida.Containers.String_Vectors.Element (Values, 3) = "loud", "third completion value must be loud");
   end Test_Completion_Values_Exact_Representations_In_Order;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Log_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Format_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Enumerations_Tests;
