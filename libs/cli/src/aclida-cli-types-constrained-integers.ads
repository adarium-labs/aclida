-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Integers - Integer Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Generic package for creating type-safe integer CLI arguments with
--  automatic range validation.
--
--  @description
--  This package provides a boilerplate-free API for creating integer
--  arguments/options with automatic constraint validation. Given a user-
--  defined integer subtype (e.g., `type Port is range 0 .. 65_535`), this
--  package:
--
--  - Validates parsed values against the type's range constraints
--  - Supports optional type-level and instance-level custom validators
--  - Stores multiple values using SPARK-compatible unbounded vectors
--  - Returns Argument_Access for polymorphic command registration
--
--  Usage Example:
--  --------------
--     type Port_Number is range 0 .. 65_535;
--
--     package Port_Args is new Aclida.CLI.Types.Constrained.Integers
--       (T => Port_Number);
--
--     Port_Option : Argument_Access := Port_Args.Create_Option
--       (Long_Name   => "port",
--        Short_Name  => 'p',
--        Description => "Server port number",
--        Default     => 8080);
--
--     --  After parsing:
--     if Port_Args.Has_Value (Port_Option) then
--        Put_Line ("Port: " & Port_Args.Get_Value (Port_Option)'Image);
--     end if;
--
--  Requirements Coverage:
--    - FUNC-VAL-001: Type-based validation (automatic range validation) @relation(FUNC-VAL-001)
--    - FUNC-VAL-002: Custom validators (type-level and instance-level) @relation(FUNC-VAL-002)
--    - FUNC-VAL-010: Typed constraint API (Constraint_Builder for Integer types) @relation(FUNC-VAL-010)
--    - FUNC-VAL-011: Value-based conditional constraints (When_Less_Than_Requires, etc.) @relation(FUNC-VAL-011)
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.CLI.Arguments for polymorphic argument types

with Ada.Assertions;
with Ada.Containers;
with Aclida.CLI.Native_Vectors;
with Aclida.UTF_8.Substitution;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Completion;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.User_Code;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.Conversion;
with Aclida.UTF_8;
with String_Types; use String_Types;

generic
   --  The bounded integer type provided by the user.
   --  Range constraints are automatically used for validation.
   type T is range <>;
package Aclida.CLI.Types.Constrained.Integers with SPARK_Mode => On is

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

   package Integer_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Integer_Parse_Results.Result;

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
   --  Integer Argument Type (extends Argument)
   ---------------------------------------------------------------------------

   type Integer_Argument is new Aclida.CLI.Arguments.Argument with private;
   type Integer_Argument_Access is access all Integer_Argument'Class;

   ---------------------------------------------------------------------------
   --  Integer Option Type (extends Option)
   ---------------------------------------------------------------------------

   type Integer_Option is new Aclida.CLI.Arguments.Option with private;
   type Integer_Option_Access is access all Integer_Option'Class;

   ---------------------------------------------------------------------------
   --  Integer Environment Variable Type  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Standalone environment variable entity for integer-constrained values.
   --  Resolved during the parser binding phase; never matched against CLI tokens.
   type Integer_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with private;

   ---------------------------------------------------------------------------
   --  Integer Environment Variable Creation  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Creates an integer environment variable with no default value.
   --
   --  Name is stored as the explicit env var name (Set_Env_Name,
   --  Env_Is_Explicit => True).  Any arity is accepted, including
   --  Required_Single_Arity (FUNC-ENV-005).
   --
   --  @param Name            Exact POSIX env var name (e.g., "SERVER_PORT")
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

   --  Creates an integer environment variable with a single typed default value.
   --
   --  Arity_In MUST allow zero minimum values (optional semantics); providing
   --  a default for a mandatory entity violates FUNC-ENV-005.
   --
   --  @param Default Single typed default applied when env var is unset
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

   --  Creates an integer environment variable with a default value collection.
   --
   --  For multi-value variadic entities.  Arity_In MUST allow zero minimum values.
   --
   --  @param Defaults Vector of typed default values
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

   --  Creates an integer argument (positional) with no default value and full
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
      Allow_Empty_Env     : Boolean := False) return Argument_Access;

   --  Creates an integer argument with a single default value and full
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

   --  Creates an integer argument with a default value collection and full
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

   --  Creates an integer option (named) with no default value and full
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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

   --  Creates an integer option with a single default value and full metadata
   --  coverage.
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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

   --  Creates an integer option with a default value collection and full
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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

   --  Creates a named integer option whose value is optional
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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
      Short_Name          : Character_Type := Character_Type'Val (0);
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
       (Aclida.CLI.Arguments.Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)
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
   function Get_Values (Arg : Argument_Access) return Value_Vector;

   --  Gets a specific typed value by index (1-based).
   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T
   with Pre => Index <= Value_Count (Arg);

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

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   --  Adds a custom validator to this argument.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function);

   --  Sets the type-level validator.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Range Information
   ---------------------------------------------------------------------------

   --  Returns the minimum valid value for this type.
   function Min_Value return T
   is (T'First)
   with Inline;

   --  Returns the maximum valid value for this type.
   function Max_Value return T
   is (T'Last)
   with Inline;

   --  Returns a human-readable range description (e.g., "0 .. 65_535").
   function Range_Description return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  NEW: Constraint Builder for Type-Safe Constraints
   ---------------------------------------------------------------------------

   --  Constraint builder for creating type-safe constraint conditions.
   --
   --  This type provides methods to create typed comparison conditions that
   --  work with the polymorphic constraint system while preserving compile-time
   --  type safety for constraint values.
   --
   --  **Usage Example:**
   --
   --     type Age_Range is range 0 .. 150;
   --     package Age_Options is new Integers (T => Age_Range);
   --
   --     Age_Option : Argument_Access := Age_Options.Create_Option(...);
   --
   --     --  Create typed constraint
   --     Constraint : Condition_Interface_Ref :=
   --       Age_Options.Constraints(Age_Option).Less_Than(18);
   --
   type Constraint_Builder is tagged private;

   --  Creates a constraint builder for the given option.
   --
   --  @param Option_Instance The option to create constraints for
   --  @return A constraint builder instance
   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder;

   --  Creates a "less than" condition: option < value
   --
   --  @param Self The constraint builder
   --  @param Value The threshold value (compile-time type-checked)
   --  @return A polymorphic condition for use in rules
   function Less_Than
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "less than or equal" condition: option <= value
   function Less_Or_Equal
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "greater than" condition: option > value
   function Greater_Than
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "greater than or equal" condition: option >= value
   function Greater_Or_Equal
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates an "equals" condition: option = value
   function Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "not equals" condition: option /= value
   function Not_Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates an "in range" condition: min <= option <= max
   function In_Range
     (Self : Constraint_Builder; Min_Value : T; Max_Value : T)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Strongly-Typed Constraint Helpers
   ---------------------------------------------------------------------------

   --  Type aliases for better readability
   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   subtype Argument_Access_Array is Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   --  When_Less_Than_Requires: If option < threshold, then targets must be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Age_Options.When_Less_Than_Requires(
   --         Age_Option, 18,
   --         [Parent_Consent_Flag]));
   --
   --  @param Option_Instance The integer option to check
   --  @param Threshold The threshold value
   --  @param Required_Args Array of argument references that must be present
   --  @return A typed rule ready for Add_Constraint
   function When_Less_Than_Requires
     (Option_Instance : Argument_Access; Threshold : T; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Less_Than_Forbids: If option < threshold, then targets must NOT be present.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Age_Options.When_Less_Than_Forbids(
   --         Age_Option, 18,
   --         [Alcohol_Flag]));
   function When_Less_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Greater_Than_Requires: If option > threshold, then targets must be present.
   function When_Greater_Than_Requires
     (Option_Instance : Argument_Access; Threshold : T; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Greater_Than_Forbids: If option > threshold, then targets must NOT be present.
   function When_Greater_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule;

   --  When_In_Range_Requires: If min <= option <= max, then targets must be present.
   function When_In_Range_Requires
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_In_Range_Forbids: If min <= option <= max, then targets must NOT be present.
   function When_In_Range_Forbids
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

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

   --  Ingress-limit seams, private: the overriding Add_Value_From_String of each
   --  kind passes Aclida.CLI.Ingress.Argv_Limit.  Tests reach the Limit overloads
   --  through the generic child Aclida.CLI.Types.Constrained.Integers.Internal
   --  (FRAMEWORK-INTERNAL).  Limit cannot exceed Argv_Limit, so the conversions
   --  keep the length bound they are proved under.
   procedure Add_Value_From_String
     (Arg     : in out Integer_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Value_From_String
     (Arg     : in out Integer_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Value_From_String
     (Arg     : in out Integer_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   --  The String_Type ingress of each kind: the length check, then the conversion and the call of the overload
   --  above.  The overriding primitives pass Aclida.CLI.Ingress.Argv_Limit; the tests of the length boundary pass
   --  a small Limit (through the test-crate children).
   procedure Add_Ingress_Within_Limit
     (Arg     : in out Integer_Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Integer_Option;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Integer_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Text_Within_Limit
     (Arg     : in out Integer_Argument;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Text_Within_Limit
     (Arg     : in out Integer_Option;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Text_Within_Limit
     (Arg     : in out Integer_Environment_Variable;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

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
   --  Integer_Argument Private Part
   ---------------------------------------------------------------------------

   --  The raw octets of each typed value, parallel to Typed_Values; an empty entry is no raw copy (the text).
   package Raw_Strings is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String);

   type Integer_Argument is new Aclida.CLI.Arguments.Argument with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Integer_Argument) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Integer_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Integer_Argument);

   overriding
   procedure Check_Validators
     (Arg : access Integer_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Integer_Argument) return String_Type;

   overriding
   function Get_Type_Info (Arg : Integer_Argument) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Default_Value_As_String (Arg : access Integer_Argument) return String_Type;

   overriding
   function Default_Count (Arg : access Integer_Argument) return Natural;

   overriding
   function Get_Default_Value (Arg : access Integer_Argument; Index : Positive) return String_Type;

   ---------------------------------------------------------------------------
   --  Integer_Option Private Part
   ---------------------------------------------------------------------------

   type Integer_Option is new Aclida.CLI.Arguments.Option with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Integer_Option) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Integer_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Integer_Option);

   overriding
   procedure Check_Validators
     (Arg : access Integer_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Integer_Option) return String_Type;

   overriding
   function Get_Type_Info (Arg : Integer_Option) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Default_Value_As_String (Arg : access Integer_Option) return String_Type;

   overriding
   function Default_Count (Arg : access Integer_Option) return Natural;

   overriding
   function Get_Default_Value (Arg : access Integer_Option; Index : Positive) return String_Type;

   ---------------------------------------------------------------------------
   --  Integer_Environment_Variable Private Part
   ---------------------------------------------------------------------------

   type Integer_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Raws           : Raw_Strings.Vector := Raw_Strings.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Integer_Environment_Variable) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Integer_Environment_Variable; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out Integer_Environment_Variable);

   overriding
   procedure Check_Validators
     (Arg     : access Integer_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : Integer_Environment_Variable) return String_Type;

   overriding
   function Get_Type_Info (Arg : Integer_Environment_Variable) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Default_Value_As_String (Arg : access Integer_Environment_Variable) return String_Type;

   overriding
   function Default_Count (Arg : access Integer_Environment_Variable) return Natural;

   overriding
   function Get_Default_Value (Arg : access Integer_Environment_Variable; Index : Positive) return String_Type;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Integer_Argument;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Integer_Option; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Integer_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  Stores a typed value with its text and raw octets in the argument's stored values (the raw copy of
   --  ADR-0045 section 4). Text is the stored text; Raw the raw octets (its UTF-8 for a value that is not from the
   --  ingress). Same contract as Add_Value_From_Ingress.
   procedure Store_Typed
     (Arg     : in out Integer_Argument;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Text'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   procedure Store_Typed
     (Arg     : in out Integer_Option;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Text'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   procedure Store_Typed
     (Arg     : in out Integer_Environment_Variable;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Text'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   --  The ingress of each kind: parses Value, then stores it with its raw octets Raw.
   procedure Add_Raw
     (Arg     : in out Integer_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   procedure Add_Raw
     (Arg     : in out Integer_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   procedure Add_Raw
     (Arg     : in out Integer_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

end Aclida.CLI.Types.Constrained.Integers;
