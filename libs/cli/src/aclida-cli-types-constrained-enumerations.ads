-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Enumeration Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Generic package for creating type-safe enumeration CLI arguments with
--  automatic string-to-enum conversion.
--
--  @description
--  This package provides a boilerplate-free API for creating enumeration
--  arguments/options with automatic string-to-enum conversion. Given a user-
--  defined enumeration type (e.g., `type Log_Level is (Debug, Info, Warning,
--  Error)`), this package:
--
--  - Converts string input to enumeration values (case-insensitive)
--  - Supports optional type-level and instance-level custom validators
--  - Stores multiple values using SPARK-compatible unbounded vectors
--  - Returns Argument_Access for polymorphic command registration
--
--  Usage Example:
--  --------------
--     type Log_Level is (Debug, Info, Warning, Error);
--
--     package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations
--       (T => Log_Level);
--
--     Level_Option : Argument_Access := Log_Args.Create_Option
--       (Long_Name   => ("log-level"),
--        Short_Name  => 'l',
--        Description => "Logging verbosity level",
--        Default     => Info);
--
--  Requirements Coverage:
--    - FUNC-VAL-001: Type-based validation (enumeration validation) @relation(FUNC-VAL-001)
--    - FUNC-VAL-002: Custom validators (type-level and instance-level) @relation(FUNC-VAL-002)
--    - FUNC-VAL-010: Typed constraint API (Constraint_Builder for Enumeration types) @relation(FUNC-VAL-010)
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.CLI.Arguments for polymorphic argument types

with Aclida.CLI.Short_Names;
with Aclida.UTF_8;
with Ada.Assertions;
with Ada.Containers;
with Aclida.CLI.Native_Vectors;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Arguments;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Arity;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Completion;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.User_Code;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;

generic
   --  The enumeration type provided by the user.
   type T is (<>);
package Aclida.CLI.Types.Constrained.Enumerations with SPARK_Mode => On is

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Re-exports for convenience
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Value Vector Type
   ---------------------------------------------------------------------------

   package Value_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => T);

   subtype Value_Vector is Value_Vectors.Vector;

   --  No implicit value: the implicit-value list of an optional-value option
   --  whose bare occurrence binds nothing (ADR-0043 D16a).
   No_Implicit_Values : constant Value_Vector := Value_Vectors.Empty_Vector;

   --  Word_Capture equality in the option factory preconditions.
   use type Aclida.CLI.Arity.Word_Capture_Mode;

   ---------------------------------------------------------------------------
   --  Parse Result Type
   ---------------------------------------------------------------------------

   package Enum_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Enum_Parse_Results.Result;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Type-level validator applied to all values of this type.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   type Type_Validator_Access is access function (Value : T) return Validation_Result;

   --  Instance-level validator function type.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   type Validator_Function is access function (Value : T) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Enum Argument Type (extends Argument)
   ---------------------------------------------------------------------------

   type Enum_Argument is new Aclida.CLI.Arguments.Argument with private;
   type Enum_Argument_Access is access all Enum_Argument'Class;

   ---------------------------------------------------------------------------
   --  Enum Option Type (extends Option)
   ---------------------------------------------------------------------------

   type Enum_Option is new Aclida.CLI.Arguments.Option with private;
   type Enum_Option_Access is access all Enum_Option'Class;

   ---------------------------------------------------------------------------
   --  Enumeration Environment Variable Type  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Standalone environment variable entity for enumeration-constrained values.
   --  Resolved during the parser binding phase; never matched against CLI tokens.
   --  String-to-enum conversion reuses Add_Value_From_String / Parse_Results
   --  including any configured representation and registered aliases (FUNC-CE-001).
   type Enumeration_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with private;

   ---------------------------------------------------------------------------
   --  Enumeration Environment Variable Creation  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Creates an enumeration environment variable with no default value.
   --
   --  @param Name            Exact POSIX env var name
   --  @param Description     Help text description
   --  @param Arity_In        Required, Optional, or variadic arity
   --  @param Group_ID        Mutual-exclusion group identifier
   --  @param Category        Help section category header
   --  @param Hidden          True to suppress from help output
   --  @param Sensitive       True to redact value in errors and help (FUNC-ENV-011)
   --  @param Allow_Empty_Env True to accept empty env string as a value
   --  @param Default_Hint    Display-only default text ("[default: <hint>]");
   --                         never bound; only for a non-mandatory entity
   --  @return Capturable Argument_Access handle
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-005) @relation(FUNC-HELP-020)
   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default_Hint    : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Empty (Default_Hint)
        or else Aclida.CLI.Arity.Minimum_Required (Arity_In) = 0
        or else raise Ada.Assertions.Assertion_Error
                  with
                    "Create_Environment_Variable: Default_Hint needs an arity minimum of 0 (a mandatory variable"
                    & " shows no default)");

   --  Creates an enumeration environment variable with a single typed default.
   --
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-004) @relation(FUNC-ENV-005)
   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default         : T) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arity.Minimum_Required (Arity_In) = 0
        or else raise Ada.Assertions.Assertion_Error
                  with
                    "Create_Environment_Variable: a default needs an"
                    & " arity minimum of 0 (a mandatory variable never uses it)");

   --  Creates an enumeration environment variable with a default value collection.
   --
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-005) @relation(FUNC-ENV-009)
   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Defaults        : Value_Vector) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arity.Minimum_Required (Arity_In) = 0
        or else raise Ada.Assertions.Assertion_Error
                  with
                    "Create_Environment_Variable: a default needs an"
                    & " arity minimum of 0 (a mandatory variable never uses it)");

   ---------------------------------------------------------------------------
   --  Argument/Option Creation (returning polymorphic Argument_Access)
   ---------------------------------------------------------------------------

   --  Creates an enumeration argument (positional) with no default value and
   --  full metadata coverage.
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False) return Argument_Access;

   --  Creates an enumeration argument with a single default value and full
   --  metadata coverage.
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access;

   --  Creates an enumeration argument with a default value collection and full
   --  metadata coverage.
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access;

   --  Creates an enumeration option (named) with no default value and full
   --  metadata coverage.
   --
   --  Option semantics (ADR-0029): Arity_In is the value count of ONE
   --  occurrence (default exactly 1; a minimum of 0 is rejected by the
   --  precondition).  Occurrences declares how often the option may appear
   --  (Root_Default = the root command's default policy, Single unless
   --  changed).  Required makes the option mandatory: a value from the command
   --  line, the environment or a provider satisfies it, a default does not.
   --
   --  Value surface (ADR-0031): Arity_In is an Option_Arity, so the
   --  positional-only Optional / Any_Count / At_Most do not compile here.
   --  Delimiters declares the characters that split each value word (first
   --  = canonical, others = alternatives; empty fields kept; needs an arity
   --  maximum > 1).  Word_Capture decides whether one occurrence takes one
   --  word (One_Word, default) or also the following bare words (Variadic,
   --  needs Delimiters).
   --  Default_Hint is a display-only default text, rendered as
   --  "[default: <hint>]" and never bound; a required option takes none.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-026)
   --  @relation(FUNC-PARSE-015) @relation(FUNC-HELP-020)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) > 1
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)")
       and then (Word_Capture = Aclida.CLI.Arity.One_Word
                 or else not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Option: Word_Capture => Variadic"
                             & " needs Delimiters (declare them, or keep One_Word)")
       and then (not Required
                 or else Aclida.CLI.Arguments.Is_Empty (Default_Hint)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Required => True excludes a Default_Hint (drop one of them)");

   --  Creates an enumeration option with a single default value and full
   --  metadata coverage.
   --
   --  Option semantics (ADR-0029): Arity_In is the value count of ONE
   --  occurrence (default exactly 1; a minimum of 0 is rejected by the
   --  precondition).  Occurrences declares how often the option may appear
   --  (Root_Default = the root command's default policy, Single unless
   --  changed).  Required makes the option mandatory: a value from the command
   --  line, the environment or a provider satisfies it, a default does not.
   --  A default combined with Required => True is rejected by the
   --  precondition (a required option's default could never apply).
   --
   --  Value surface (ADR-0031): Arity_In is an Option_Arity, so the
   --  positional-only Optional / Any_Count / At_Most do not compile here.
   --  Delimiters declares the characters that split each value word (first
   --  = canonical, others = alternatives; empty fields kept; needs an arity
   --  maximum > 1).  Word_Capture decides whether one occurrence takes one
   --  word (One_Word, default) or also the following bare words (Variadic,
   --  needs Delimiters).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-026)
   --  @relation(FUNC-PARSE-015)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) > 1
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)")
       and then (Word_Capture = Aclida.CLI.Arity.One_Word
                 or else not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Option: Word_Capture => Variadic"
                             & " needs Delimiters (declare them, or keep One_Word)")
       and then (not Required
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Required => True excludes a default (drop the default or Required)");

   --  Creates an enumeration option with a default value collection and full
   --  metadata coverage.
   --
   --  Option semantics (ADR-0029): Arity_In is the value count of ONE
   --  occurrence (default exactly 1; a minimum of 0 is rejected by the
   --  precondition).  Occurrences declares how often the option may appear
   --  (Root_Default = the root command's default policy, Single unless
   --  changed).  Required makes the option mandatory: a value from the command
   --  line, the environment or a provider satisfies it, a default does not.
   --  A default combined with Required => True is rejected by the
   --  precondition (a required option's default could never apply).
   --
   --  Value surface (ADR-0031): Arity_In is an Option_Arity, so the
   --  positional-only Optional / Any_Count / At_Most do not compile here.
   --  Delimiters declares the characters that split each value word (first
   --  = canonical, others = alternatives; empty fields kept; needs an arity
   --  maximum > 1).  Word_Capture decides whether one occurrence takes one
   --  word (One_Word, default) or also the following bare words (Variadic,
   --  needs Delimiters).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-026)
   --  @relation(FUNC-PARSE-015)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) > 1
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)")
       and then (Word_Capture = Aclida.CLI.Arity.One_Word
                 or else not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Option: Word_Capture => Variadic"
                             & " needs Delimiters (declare them, or keep One_Word)")
       and then (not Required
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Option: Required => True excludes a default (drop the default or Required)");

   ---------------------------------------------------------------------------
   --  Constructor: Optional-Value Option (FUNC-PARSE-029)          @relation(FUNC-PARSE-029)
   ---------------------------------------------------------------------------

   --  Creates a named enumeration option whose value is optional
   --  (--color / --color=never).  Only an ATTACHED value is a value
   --  (--name=v, -nv, -n=v); a bare occurrence binds the implicit value(s),
   --  with the command line as source; the next word is never consumed.
   --  There is no Word_Capture: the value is always the single attached word.
   --
   --  Four overloads, resolved by named association:
   --    A  Implicit_Value             (no default, optional Default_Hint)
   --    B  Implicit_Value  + Default
   --    C  Implicit_Values            (no default, optional Default_Hint)
   --    D  Implicit_Values + Defaults
   --  No two overloads accept the same set of named actuals, so Default and
   --  Default_Hint together do not compile (FUNC-HELP-020 AC3).
   --
   --  **Preconditions:**
   --    - a long or a short name;
   --    - Delimiters are declared exactly when the arity maximum is > 1
   --      (FUNC-PARSE-029 AC10, FUNC-PARSE-015 AC6);
   --    - the implicit value count satisfies the arity, or is 0 (No_Implicit_Values);
   --    - a required option takes no default and no default hint.
   --
   --  @param Implicit_Value(s) Value(s) bound by a bare occurrence (A, B: mandatory; C, D: No_Implicit_Values for none)
   --  @param Delimiters        Declared delimiter set ("" = none)
   --  @param Default_Hint      Display-only default text (A, C)
   --  @return Capturable Argument_Access handle

   --  Overload A: one implicit value, no default.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024) @relation(FUNC-HELP-020)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : T;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Optional_Value_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) /= 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Delimiters need an arity maximum > 1 (use Arity_In =>"
                             & " Args.One_Plus)")
       and then (not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) = 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: an arity maximum > 1 needs Delimiters (only the attached"
                             & " word carries values)")
       and then (Aclida.CLI.Arity.Satisfies_Arity (Arity_In, 1)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Arity_In must accept one value for Implicit_Value (use"
                             & " Implicit_Values for more)")
       and then (not Required
                 or else Aclida.CLI.Arguments.Is_Empty (Default_Hint)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Required =>"
                             & " True excludes a Default_Hint (drop one of them)");

   --  Overload B: one implicit value, single default.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : T;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Optional_Value_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) /= 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Delimiters need an arity maximum > 1 (use Arity_In =>"
                             & " Args.One_Plus)")
       and then (not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) = 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: an arity maximum > 1 needs Delimiters (only the attached"
                             & " word carries values)")
       and then (Aclida.CLI.Arity.Satisfies_Arity (Arity_In, 1)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Arity_In must accept one value for Implicit_Value (use"
                             & " Implicit_Values for more)")
       and then (not Required
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Required => True"
                             & " excludes a default (drop the default or Required)");

   --  Overload C: implicit value collection, no default.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024) @relation(FUNC-HELP-020)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Optional_Value_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) /= 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Delimiters need an arity maximum > 1 (use Arity_In =>"
                             & " Args.One_Plus)")
       and then (not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) = 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: an arity maximum > 1 needs Delimiters (only the attached"
                             & " word carries values)")
       and then (Value_Vectors.Is_Empty (Implicit_Values)
                 or else Aclida.CLI.Arity.Satisfies_Arity (Arity_In, Natural (Value_Vectors.Length (Implicit_Values)))
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Optional_Value_Option: the number of Implicit_Values must satisfy Arity_In")
       and then (not Required
                 or else Aclida.CLI.Arguments.Is_Empty (Default_Hint)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Required =>"
                             & " True excludes a Default_Hint (drop one of them)");

   --  Overload D: implicit value collection, default collection.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : Aclida.UTF_8.UTF_8_String := "";
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   with
     Pre =>
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "Create_Optional_Value_Option: an option needs a non-dash name (give Long_Name or Short_Name)")
       and then (Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) /= 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Delimiters need an arity maximum > 1 (use Arity_In =>"
                             & " Args.One_Plus)")
       and then (not Aclida.CLI.Arguments.Is_Empty (Delimiters)
                 or else Aclida.CLI.Arity.Maximum_Allowed (Arity_In) = 1
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: an arity maximum > 1 needs Delimiters (only the attached"
                             & " word carries values)")
       and then (Value_Vectors.Is_Empty (Implicit_Values)
                 or else Aclida.CLI.Arity.Satisfies_Arity (Arity_In, Natural (Value_Vectors.Length (Implicit_Values)))
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Optional_Value_Option: the number of Implicit_Values must satisfy Arity_In")
       and then (not Required
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Create_Optional_Value_Option: Required => True"
                             & " excludes a default (drop the default or Required)");

   ---------------------------------------------------------------------------
   --  Typed Value Access (for Argument_Access holding our types)
   ---------------------------------------------------------------------------

   --  Returns True if the argument has at least one typed value.
   function Has_Value (Arg : Argument_Access) return Boolean;

   --  Returns the number of typed values stored.
   function Value_Count (Arg : Argument_Access) return Natural;

   --  Gets the first (or only) typed value.
   function Get_Value (Arg : Argument_Access) return T
   with Pre => Has_Value (Arg);

   --  Gets all typed values as a vector.
   --  Returns the raw value of the first typed value: the octets the ingress received for it (ADR-0045 section 4);
   --  otherwise the UTF-8 of the text Get_Value returns.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return The raw value of the first typed value (lower bound 1)
   function Get_Raw_Value (Arg : Argument_Access) return String
   with Pre => Has_Value (Arg), Post => Get_Raw_Value'Result'First = 1;

   --  Returns the raw value of the typed value at the specified 1-based index (ADR-0045 section 4: the octets the
   --  ingress received for it, otherwise the UTF-8 of the text Get_Value returns).
   --
   --  @param Arg Captured Argument_Access handle
   --  @param Index The position of the value, 1-based
   --  @return The raw value of the value at Index (lower bound 1)
   function Get_Raw_Value_At (Arg : Argument_Access; Index : Positive) return String
   with Pre => Index <= Value_Count (Arg), Post => Get_Raw_Value_At'Result'First = 1;

   --  Returns the raw values of all typed values, in order: the octets the ingress received for each value
   --  (ADR-0045 section 4), otherwise the UTF-8 of the text Get_Value returns (see Get_Raw_Value_At).
   --
   --  @param Arg Captured Argument_Access handle
   --  @return The raw values, element i being the raw value of the i-th value (lower bound 1)
   function Get_Raw_Values (Arg : Argument_Access) return Aclida.CLI.Native_Vectors.Vector
   with
     Post =>
       Aclida.CLI.Native_Vectors.Length (Get_Raw_Values'Result) = Ada.Containers.Count_Type (Value_Count (Arg))
       and then (for all I in 1 .. Value_Count (Arg) =>
                   Aclida.CLI.Native_Vectors.Element (Get_Raw_Values'Result, I) = Get_Raw_Value_At (Arg, I));

   function Get_Values (Arg : Argument_Access) return Value_Vector;

   --  Gets a specific typed value by index (1-based).
   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T
   with Pre => Index <= Value_Count (Arg);

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   --  Adds a custom validator to this argument.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   --
   --  Capacity (A-U5e-17): the argument holds fewer than Max_Validators validators.  The count of an argument of
   --  this instantiation grows by one; a handle of another instantiation is left unchanged.
   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function)
   with
     Pre  => Aclida.CLI.Arguments.Get_Type_Info (Arg.all).Validator_Count < Max_Validators,
     Post =>
       Aclida.CLI.Arguments.Get_Type_Info (Arg.all).Validator_Count
       = Aclida.CLI.Arguments.Get_Type_Info (Arg.all)'Old.Validator_Count
         + (if Arg.all in Enum_Argument'Class
              or else Arg.all in Enum_Option'Class
              or else Arg.all in Enumeration_Environment_Variable'Class
            then 1
            else 0);

   --  Sets the type-level validator.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Enumeration Representation Configuration
   ---------------------------------------------------------------------------

   DEFAULT_SEPARATOR : constant Aclida.UTF_8.UTF_8_String := "-";

   --  Configures derived enum string representations for this package
   --  instantiation.
   procedure Configure_Representation
     (Prefix    : Aclida.UTF_8.UTF_8_String := "";
      Suffix    : Aclida.UTF_8.UTF_8_String := "";
      Separator : Aclida.UTF_8.UTF_8_String := DEFAULT_SEPARATOR)
   with Pre => Separator'Length > 0 and then Aclida.UTF_8.Sequence_Width_At (Separator, 0) = Separator'Length;

   --  Sets an explicit user-facing representation for a single enum value.
   --  Explicit representations override prefix/suffix/separator derivation.
   procedure Set_Value_Representation (Value : T; Representation : Aclida.UTF_8.UTF_8_String);

   --  Clears the explicit representation for a single enum value.
   procedure Clear_Value_Representation (Value : T);

   --  Resets all representation customization for this package instantiation.
   procedure Reset_Representation_Configuration;

   --  Returns the user-facing representation for an enum value.
   function Representation_Of (Value : T) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Enumeration Value Description Registration  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------

   --  Associates a human-readable description with a single enumeration value
   --  for display in generated --help output.  A later call for the same
   --  Value replaces the previous description.  Description storage is per-
   --  package-instantiation and shared across all entity types created from
   --  this instantiation.  Display-only: has no effect on parsing, conversion,
   --  validation, alias resolution, or representation resolution.
   --  @relation(FUNC-CE-002)
   procedure Set_Value_Description (Value : T; Description : Aclida.UTF_8.UTF_8_String);

   --  Clears any description registered for a single enumeration value.
   --  @relation(FUNC-CE-002)
   procedure Clear_Value_Description (Value : T);

   --  Returns the registered description for an enumeration value, or
   --  Empty_String when none is registered.
   --  @relation(FUNC-CE-002)
   function Description_Of (Value : T) return Aclida.UTF_8.UTF_8_String;

   --  Resets all per-value descriptions for this package instantiation.
   --  Independent of Reset_Representation_Configuration and of alias state.
   --  @relation(FUNC-CE-002)
   procedure Reset_Descriptions;

   ---------------------------------------------------------------------------
   --  Enumeration Value Alias Registration  @relation(FUNC-CE-001)
   ---------------------------------------------------------------------------

   --  Registers an alternative string representation (alias) for a specific
   --  enumeration value on the given entity.
   --
   --  Resolution order in Add_Value_From_String:
   --    1. Representation_Of (configured representation) — case-insensitive.
   --    2. Canonical Ada image — case-insensitive.
   --    3. Registered aliases — case-insensitive.
   --
   --  Multiple aliases MAY be registered for the same value.  An alias that
   --  differs only in case from an existing alias for the SAME value is a
   --  no-op.  An alias that would bind to a DIFFERENT value than an existing
   --  registration violates the precondition and must not be called.
   --
   --  Capacity (A-U5e-26): the table holds at most Max_Aliases aliases.  The
   --  precondition accepts a compatible redeclaration, or a new alias while the
   --  table has room; the postcondition adds one alias for a new key and leaves
   --  the count unchanged for a redeclaration.  Keys are compared under simple
   --  lowercase folding, as in Find_Registered_Alias.
   --
   --  Alias storage is per-package-instantiation and shared across all entity
   --  types (Enum_Argument, Enum_Option, Enumeration_Environment_Variable)
   --  created from the same instantiation.  Entity is not used.
   --
   --  @param Entity Capturable Argument_Access handle (ignored)
   --  @param Value  The enumeration value to alias
   --  @param Alias  The alternative string representation (non-empty)
   --  @relation(FUNC-CE-001)

   --  Capacity of the alias table of this instantiation.
   Max_Aliases : constant := 64;

   --  Number of aliases registered on this instantiation.
   function Alias_Count return Natural;

   --  1 when Alias (under simple lowercase folding) is registered on this
   --  instantiation, else 0.
   function Alias_Count (Alias : Aclida.UTF_8.UTF_8_String) return Natural;

   --  True when Alias is registered and bound to Value.
   function Is_Alias_Compatible (Alias : Aclida.UTF_8.UTF_8_String; Value : T) return Boolean;

   procedure Add_Alias_For (Entity : Aclida.CLI.Arguments.Argument_Access; Value : T; Alias : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Alias'Length > 0
       and then (Is_Alias_Compatible (Alias, Value)
                 or else (Alias_Count (Alias) = 0 and then Alias_Count < Max_Aliases)),
     Post => Alias_Count = Alias_Count'Old + (1 - Alias_Count (Alias)'Old) and then Is_Alias_Compatible (Alias, Value);

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   --  Returns the first enumeration literal.
   function First_Value return T
   is (T'First)
   with Inline;

   --  Returns the last enumeration literal.
   function Last_Value return T
   is (T'Last)
   with Inline;

   --  Returns a comma-separated list of valid enumeration values; with
   --  Quoted, each value is between single quotes, as in the diagnostics
   --  (FUNC-DIAG-010): 'text', 'json', 'yaml'/'yml'.
   function Valid_Values_Description (Quoted : Boolean := False) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Helpers
   ---------------------------------------------------------------------------

   --  Returns the enum value as a lowercase string suitable for relationship
   --  rules.
   function Value_String (Value : T) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  NEW: Constraint Builder for Type-Safe Constraints
   ---------------------------------------------------------------------------

   --  Constraint builder for creating type-safe constraint conditions.
   --
   --  For enumerations, this provides Equals and Not_Equals operations.
   --
   --  **Usage Example:**
   --
   --     type Login_Method is (None, Basic, Bearer, OAuth);
   --     package Login_Options is new Enumerations (T => Login_Method);
   --
   --     Method_Option : Argument_Access := Login_Options.Create_Option(...);
   --
   --     --  Create typed constraint
   --     Constraint : Condition_Interface_Ref :=
   --       Login_Options.Constraints(Method_Option).Equals(Basic);
   --
   type Constraint_Builder is tagged private;

   --  Creates a constraint builder for the given option.
   --
   --  @param Option_Instance The option to create constraints for
   --  @return A constraint builder instance
   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder;

   --  Creates an "equals" condition: option = value
   --
   --  @param Self The constraint builder
   --  @param Value The enum value to compare against
   --  @return A polymorphic condition for use in rules
   function Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "not equals" condition: option /= value
   function Not_Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  NEW: Strongly-Typed Constraint Helpers
   ---------------------------------------------------------------------------

   --  Type aliases for better readability
   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   subtype Argument_Access_Array is Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   --  When_Value_Requires: If option=value (typed), then targets must be present.
   --
   --  This is a strongly-typed version of the relationship API's When_Value_Requires.
   --  The enum value is type-checked at compile time.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Login_Method_Options.When_Value_Requires(
   --         Method_Option, Basic,
   --         [Username_Flag, Password_Flag]));
   --
   --  @param Option_Instance The enum option to check
   --  @param Value The enum value that triggers the requirement
   --  @param Required_Args Array of argument references that must be present
   --  @return A typed rule ready for Add_Constraint
   function When_Value_Requires
     (Option_Instance : Argument_Access; Value : T; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Value_Forbids: If option=value (typed), then targets must NOT be present.
   --
   --  This is a strongly-typed version of the relationship API's When_Value_Forbids.
   --  The enum value is type-checked at compile time.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Access_Mode_Options.When_Value_Forbids(
   --         Mode_Option, Restricted,
   --         [Admin_Flag]));
   --
   --  @param Option_Instance The enum option to check
   --  @param Value The enum value that triggers the restriction
   --  @param Forbidden_Args Array of argument references that must NOT be present
   --  @return A typed rule ready for Add_Constraint
   function When_Value_Forbids
     (Option_Instance : Argument_Access; Value : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System (Internal Use)
   ---------------------------------------------------------------------------

   --  Returns True if the argument has a typed value (for constraint evaluation).
   --  This is used internally by the constraint system.
   function Has_Typed_Value (Arg : Argument_Access) return Boolean;

   --  Gets the typed value for constraint evaluation.
   --  Raises Constraint_Error if the argument doesn't have a value.
   function Get_Typed_Value (Arg : Argument_Access) return T
   with Pre => Has_Typed_Value (Arg);

private

   --  The validators are an opaque list (ADR-0042 layer 8).  A formal vector of
   --  access-to-function values is not in SPARK (equality on access types), so
   --  the only instance lives in an Off package; SPARK code sees Validator_List
   --  and the operations below, whose bodies are Off.
   package Validator_Store
     with SPARK_Mode => Off
   is
      package Vectors is new
        SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Validator_Function);
   end Validator_Store;

   type Validator_List is new Validator_Store.Vectors.Vector;

   function Empty_Validators return Validator_List;

   function Count_Of_Validators (List : Validator_List) return Natural;

   procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function);

   ---------------------------------------------------------------------------
   --  Constraint Builder Private Part
   ---------------------------------------------------------------------------

   --  Constraint builder holds a reference to the option instance
   type Constraint_Builder is tagged record
      Option_Ref : Argument_Access;
   end record;

   ---------------------------------------------------------------------------
   --  Enum_Argument Private Part
   ---------------------------------------------------------------------------

   --  The raw octets of each typed value, parallel to Typed_Values; an empty entry is no raw copy (the text).
   package Raw_Strings is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String);

   type Enum_Argument is new Aclida.CLI.Arguments.Argument with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Enum_Argument) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Enum_Argument; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Enum_Argument);

   overriding
   procedure Check_Validators
     (Arg : access Enum_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Argument) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : Enum_Argument) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Enum_Argument) return Aclida.CLI.Arguments.Allowed_Value_Details;

   --  Every canonical value, in declaration order (FUNC-SHELL-019).
   overriding
   function Get_Completion_Values (Arg : Enum_Argument) return Aclida.Containers.String_Vectors.Vector;

   --  The canonical values and the aliases (FUNC-DIAG-008).
   overriding
   function Get_Accepted_Values (Arg : Enum_Argument) return Aclida.Containers.String_Vectors.Vector;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Argument) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access Enum_Argument) return Natural;

   overriding
   function Get_Default_Value (Arg : access Enum_Argument; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Enum_Option Private Part
   ---------------------------------------------------------------------------

   type Enum_Option is new Aclida.CLI.Arguments.Option with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Enum_Option) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Enum_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Enum_Option);

   overriding
   procedure Check_Validators
     (Arg : access Enum_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Option) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : Enum_Option) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Enum_Option) return Aclida.CLI.Arguments.Allowed_Value_Details;

   --  Every canonical value, in declaration order (FUNC-SHELL-019).
   overriding
   function Get_Completion_Values (Arg : Enum_Option) return Aclida.Containers.String_Vectors.Vector;

   --  The canonical values and the aliases (FUNC-DIAG-008).
   overriding
   function Get_Accepted_Values (Arg : Enum_Option) return Aclida.Containers.String_Vectors.Vector;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Option) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access Enum_Option) return Natural;

   overriding
   function Get_Default_Value (Arg : access Enum_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Enumeration_Environment_Variable Private Part
   ---------------------------------------------------------------------------

   type Enumeration_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Enumeration_Environment_Variable) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Enumeration_Environment_Variable);

   overriding
   procedure Check_Validators
     (Arg     : access Enumeration_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Enumeration_Environment_Variable) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : Enumeration_Environment_Variable) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Accepted_Values (Arg : Enumeration_Environment_Variable) return Aclida.Containers.String_Vectors.Vector;

   overriding
   function Get_Allowed_Values_Detailed
     (Arg : Enumeration_Environment_Variable) return Aclida.CLI.Arguments.Allowed_Value_Details;

   overriding
   function Get_Default_Value_As_String
     (Arg : access Enumeration_Environment_Variable) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access Enumeration_Environment_Variable) return Natural;

   overriding
   function Get_Default_Value
     (Arg : access Enumeration_Environment_Variable; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Child-Unit Support (Boolean_Forms; not part of the public interface)
   ---------------------------------------------------------------------------

   --  Declaration metadata of a fresh Enum_Argument, set in the order the
   --  parent factories always used.  The factories and the Boolean_Forms child
   --  share it, so the child allocates its own tagged extension.
   procedure Initialize_Argument
     (Result              : Enum_Argument_Access;
      Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String;
      Arity_In            : Aclida.CLI.Arity.Arity;
      Is_Deprecated       : Boolean;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String;
      Group_ID            : Aclida.UTF_8.UTF_8_String;
      Category            : Aclida.CLI.Arguments.Category_Access;
      Hidden              : Boolean;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access;
      Env_Name            : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit     : Boolean;
      Sensitive           : Boolean;
      Allow_Empty_Env     : Boolean);

   --  Declaration metadata of a fresh Enum_Option; the default hint is left to
   --  the caller (only the plain factory sets one).
   procedure Initialize_Option
     (Result              : Enum_Option_Access;
      Long_Name           : Aclida.UTF_8.UTF_8_String;
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Description         : Aclida.UTF_8.UTF_8_String;
      Arity_In            : Aclida.CLI.Arity.Option_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode;
      Is_Deprecated       : Boolean;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String;
      Group_ID            : Aclida.UTF_8.UTF_8_String;
      Category            : Aclida.CLI.Arguments.Category_Access;
      Hidden              : Boolean;
      Inheritable         : Boolean;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration;
      Required            : Boolean;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access;
      Env_Name            : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit     : Boolean;
      Sensitive           : Boolean;
      Allow_Empty_Env     : Boolean);

   --  Registered-alias lookup (FUNC-CE-001): the alias registered on this
   --  instantiation for Value, compared under simple lowercase folding.
   procedure Find_Registered_Alias (Value : Aclida.UTF_8.UTF_8_String; Found : out Boolean; Target : out T);

   --  Every alias registered on this instantiation whose target is Target.
   function Registered_Aliases_Of (Target : T) return Aclida.Containers.String_Vectors.Vector;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Enum_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Enum_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  The representation of a value: the text its Get_Default_Value renders (declared default values only).
   function Image (Value : T) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Types.Constrained.Enumerations;
