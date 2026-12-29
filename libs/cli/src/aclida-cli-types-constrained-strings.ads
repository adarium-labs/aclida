-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Strings - String Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Types.Constrained.Strings
--
--  Purpose:
--    Full constrained string package for first-class string CLI arguments and
--    options.  This package owns derived String_Argument and String_Option
--    types, typed value storage, default values, built-in mainstream string
--    constraints, custom validator registration, a constraint builder, and
--    strongly-typed relationship helpers.  It is the recommended construction
--    surface for string arguments and options in the Aclida CLI framework.
--
--  Responsibilities:
--    * Define String_Argument and String_Option derived from the base hierarchy
--    * Provide Create_Argument / Create_Option constructors with full metadata
--      coverage (name, description, arity, deprecation, group, category,
--      hidden, inheritable, completion, environment variable, and sensitivity)
--    * Store typed Aclida.UTF_8.UTF_8_String values with multi-value and default support
--    * Provide typed accessors (Has_Value, Value_Count, Get_Value, Get_Values,
--      Get_Value_At) over captured Argument_Access handles
--    * Validate against built-in string predicates (length, character policy,
--      allowed/forbidden values, prefix, suffix, substring containment)
--    * Support type-level and instance-level custom validators receiving
--      Aclida.UTF_8.UTF_8_String values and returning Validation_Result
--    * Provide a Constraint_Builder for composing validation conditions
--    * Provide strongly-typed relationship helpers (Requires / Forbids variants)
--    * Override help primitives to describe active constraints and defaults
--
--  Design Notes:
--    Regex validation is intentionally excluded from all built-in operations.
--    Applications that need regex-based validation supply a custom validator
--    via Add_Validator or Set_Type_Validator and use their chosen regex engine.
--    This keeps aclida_cli free of mandatory regex dependencies.
--
--    All public runtime operations identify arguments through captured
--    Argument_Access handles, not by name, index, or Execution_Context
--    (per ADR-0015 and FUNC-CS-010).
--
--    The package is declared generic with an empty formal list for consistency
--    with the constrained type family.  Generic formals for string policy
--    knobs may be added with backward-compatible defaults in future phases.
--
--  External Effects: None (pure modelling and validation package)
--  Thread Safety:    Not thread-safe; argument handles must not be shared
--                    across tasks without external synchronisation.
--  SPARK Status:     Candidate — spec uses SPARK_Mode => On with preconditions;
--                    body may opt out locally where tagged dispatch or access
--                    types prevent proof.
--
--  Requirements Coverage:
--    - FUNC-CS-001: Full constrained string package (not thin accessor)  @relation(FUNC-CS-001)
--    - FUNC-CS-002: Derived String_Argument and String_Option types        @relation(FUNC-CS-002)
--    - FUNC-CS-003: Constructor metadata coverage                          @relation(FUNC-CS-003)
--    - FUNC-CS-004: Default values and multi-value storage                 @relation(FUNC-CS-004)
--    - FUNC-CS-005: Mainstream built-in string validation                  @relation(FUNC-CS-005)
--    - FUNC-CS-006: Regex via custom validators only (no built-in regex)   @relation(FUNC-CS-006)
--    - FUNC-CS-007: Type-level and instance-level validators               @relation(FUNC-CS-007)
--    - FUNC-CS-008: String constraint builder                              @relation(FUNC-CS-008)
--    - FUNC-CS-009: String relationship helpers                            @relation(FUNC-CS-009)
--    - FUNC-CS-010: Captured-handle-only runtime API                       @relation(FUNC-CS-010)
--    - FUNC-CS-011: Help text descriptions for string constraints           @relation(FUNC-CS-011)
--    - FUNC-CS-012: SPARK candidate annotations                            @relation(FUNC-CS-012)
--    - FUNC-CS-013: Package header documentation                           @relation(FUNC-CS-013)
--
--  @see Aclida.CLI.Types.Constrained for architecture overview
--  @see Aclida.CLI.Arguments for polymorphic argument types
--  @see Aclida.CLI.Validation for Validation_Result and validator chain

with Ada.Containers;
with Ada.Assertions;
with Aclida.CLI.Short_Names;
with Aclida.CLI.Native_Vectors;
with Aclida.Containers.String_Vectors;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.UTF_8;
private with Aclida.CLI.Stored_String_Vectors;
private with Aclida.UTF_8_Storage;
with Aclida.CLI.Arguments; use Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Completion;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.User_Code;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;

generic
package Aclida.CLI.Types.Constrained.Strings with SPARK_Mode => On is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Operator visibility for clients
   ---------------------------------------------------------------------------

   --  Re-expose Count_Type equality so clients can compare Length with literals.
   use type Ada.Containers.Count_Type;

   --  Explicit equality for Argument_Access so clients can use /= null checks
   --  without requiring 'use type' in the client.
   function "=" (Left, Right : Argument_Access) return Boolean
   with Inline;

   ---------------------------------------------------------------------------
   --  Value Vector Type
   ---------------------------------------------------------------------------

   --  Vector of string values for multi-value storage (D-T2, A-T2-1). The
   --  elements are kept as Stored_String (see the private part). The facade
   --  reads and appends them as Aclida.UTF_8.UTF_8_String (ADR-0045 section 4);
   --  UTF-8 text is appended with the "&" operator below.
   type Value_Vector is private;

   package Value_Vectors is

      subtype Vector is Value_Vector;

      function Empty_Vector return Value_Vector;

      function Length (Container : Value_Vector) return Ada.Containers.Count_Type;

      function Is_Empty (Container : Value_Vector) return Boolean;

      function Element (Container : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
      with Pre => Index <= Natural (Length (Container));

      function First_Element (Container : Value_Vector) return Aclida.UTF_8.UTF_8_String
      with Pre => not Is_Empty (Container);

      function Extended_Index (Index : Positive) return Positive
      is (Index);

      procedure Append (Container : in out Value_Vector; Item : Aclida.UTF_8.UTF_8_String)
      with Pre => Aclida.UTF_8.Is_Well_Formed (Item);

      procedure Clear (Container : in out Value_Vector);

   end Value_Vectors;

   --  Appends Right after the last element of a copy of Left, so that
   --  Empty_Vector & "*.tmp" & "*.bak" holds the two texts in order.  Right is
   --  well-formed UTF-8; the empty text is admitted as one element.  The primitive
   --  sits beside the type so that the operator is visible at every call site.
   function "&" (Left : Value_Vector; Right : Aclida.UTF_8.UTF_8_String) return Value_Vector
   with
     Pre  =>
       Aclida.UTF_8.Is_Well_Formed (Right)
       and then Value_Vectors.Length (Left) < Ada.Containers.Count_Type (Positive'Last),
     Post =>
       Value_Vectors.Length ("&"'Result) = Value_Vectors.Length (Left) + 1
       and then (for all I in Positive range 1 .. Natural (Value_Vectors.Length (Left)) =>
                   Value_Vectors.Element ("&"'Result, I) = Value_Vectors.Element (Left, I))
       and then Value_Vectors.Element ("&"'Result, Positive (Value_Vectors.Length ("&"'Result))) = Right;

   --  No implicit value: the implicit-value list of an optional-value option
   --  whose bare occurrence binds nothing (ADR-0043 D16a).
   No_Implicit_Values : constant Value_Vector;

   --  Word_Capture equality in the option factory preconditions.
   use type Aclida.CLI.Arity.Word_Capture_Mode;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Type-level validator: applied to all instances of this instantiation.
   --  Receives a Aclida.UTF_8.UTF_8_String value and returns Validation_Result.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   type Type_Validator_Access is access function (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result;

   --  Instance-level validator: attached to a specific argument or option.
   --  Receives a Aclida.UTF_8.UTF_8_String value and returns Validation_Result.
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   type Validator_Function is access function (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Derived String Argument Type
   ---------------------------------------------------------------------------

   --  @summary
   --  Positional string argument with typed value storage, built-in string
   --  constraints, and custom validator support.
   type String_Argument is new Aclida.CLI.Arguments.Argument with private;

   --  Class-wide access type for String_Argument (internal allocation).
   type String_Argument_Access is access all String_Argument'Class;

   ---------------------------------------------------------------------------
   --  Derived String Option Type
   ---------------------------------------------------------------------------

   --  @summary
   --  Named string option (--long-name / -s) with typed value storage,
   --  built-in string constraints, and custom validator support.
   type String_Option is new Aclida.CLI.Arguments.Option with private;

   --  Class-wide access type for String_Option (internal allocation).
   type String_Option_Access is access all String_Option'Class;

   ---------------------------------------------------------------------------
   --  String Environment Variable Type  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Standalone environment variable entity for string values.
   --  Resolved during the parser binding phase; never matched against CLI tokens.
   --  Built-in string constraints (length, character set, prefix, etc.) and custom
   --  validators apply identically to the CLI-binding path (FUNC-ENV-006).
   type String_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with private;

   ---------------------------------------------------------------------------
   --  String Environment Variable Creation  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Creates a string environment variable with no default value.
   --
   --  Name is stored as the explicit env var name (Set_Env_Name,
   --  Env_Is_Explicit => True).  Any arity is accepted, including
   --  Required_Single_Arity (FUNC-ENV-005).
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

   --  Creates a string environment variable with a single string default.
   --
   --  Pre (documented): Arity_In must allow zero minimum values; providing a
   --  default for a mandatory entity violates FUNC-ENV-005.
   --
   --  @param Default Single string default applied when env var is unset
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
      Default         : Aclida.UTF_8.UTF_8_String) return Argument_Access
   with Pre => Aclida.UTF_8.Is_Well_Formed (Default);

   --  Creates a string environment variable with a default value collection.
   --
   --  Pre (documented): Arity_In must allow zero minimum values.
   --
   --  @param Defaults Vector of string default values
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
      Defaults        : Value_Vector) return Argument_Access;

   ---------------------------------------------------------------------------
   --  Constructor: Argument (positional) — no default              @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   --  Creates a positional string argument with full metadata coverage and no
   --  default value.  Returns a capturable Argument_Access handle.
   --
   --  The returned handle MUST be retained at the registration site and used
   --  inside the command handler body to read the parsed value through
   --  Has_Value / Get_Value (per ADR-0015, FUNC-CS-010).
   --
   --  @param Name                Argument name shown in usage / help text
   --  @param Description         Help description
   --  @param Arity_In            Cardinality constraint (default: exactly 1)
   --  @param Is_Deprecated       True to emit a deprecation notice
   --  @param Deprecation_Message Optional guidance for deprecated arguments
   --  @param Group_ID            Mutual-exclusion group identifier
   --  @param Category            Help grouping category header
   --  @param Hidden              True to suppress from help output
   --  @param Value_Hint          Shell-completion hint kind
   --  @param Completion_Provider Custom completion callback (null = none)
   --  @param Env_Name            Environment variable name (empty = none)
   --  @param Env_Is_Explicit     True if Env_Name was supplied explicitly
   --  @param Sensitive           True to redact value in errors / logs
   --  @param Allow_Empty_Env     True to accept empty env var as a value
   --  @return Capturable Argument_Access handle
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

   ---------------------------------------------------------------------------
   --  Constructor: Argument with single default value               @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   --  Creates a positional string argument with a single default value.
   --
   --  All metadata parameters are identical to the no-default overload.
   --
   --  @param Default Single default Aclida.UTF_8.UTF_8_String value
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
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
   with Pre => Aclida.UTF_8.Is_Well_Formed (Default);

   ---------------------------------------------------------------------------
   --  Constructor: Argument with default value collection           @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   --  Creates a positional string argument with a collection of default
   --  values.  Use when the selected arity permits multiple values.
   --
   --  @param Defaults Vector of default Aclida.UTF_8.UTF_8_String values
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

   ---------------------------------------------------------------------------
   --  Constructor: Option (named) — no default                      @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   --  Creates a named string option with full metadata coverage and no default.
   --
   --  At least one of Long_Name or Short_Name must be non-empty / non-NUL.
   --
   --  @param Long_Name           Long option name (e.g., "output"); may be empty
   --  @param Short_Name          Short character (e.g., 'o'); NUL if none
   --  @param Description         Help description
   --  @param Arity_In            Values per occurrence (Option_Arity; default: exactly 1)
   --  @param Delimiters          Characters splitting each value word ("" = none)
   --  @param Word_Capture        One_Word (default) or Variadic (needs Delimiters)
   --  @param Is_Deprecated       True to emit a deprecation notice
   --  @param Deprecation_Message Optional guidance for deprecated options
   --  @param Group_ID            Mutual-exclusion group identifier
   --  @param Category            Help grouping category header
   --  @param Hidden              True to suppress from help output
   --  @param Inheritable         True if visible in subcommand "Inherited Options"
   --  @param Occurrences         Occurrence policy (Root_Default = root command default)
   --  @param Required            True if the option must be supplied (default does not count)
   --  @param Value_Hint          Shell-completion hint kind
   --  @param Completion_Provider Custom completion callback (null = none)
   --  @param Env_Name            Environment variable name (empty = none)
   --  @param Env_Is_Explicit     True if Env_Name was supplied explicitly
   --  @param Sensitive           True to redact value in errors / logs
   --  @param Allow_Empty_Env     True to accept empty env var as a value
   --  @param Default_Hint        Display-only default text (never bound)
   --  @return Capturable Argument_Access handle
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

   ---------------------------------------------------------------------------
   --  Constructor: Option with single default value                 @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   --  Creates a named string option with a single default value.
   --
   --  At least one of Long_Name or Short_Name must be non-empty / non-NUL.
   --
   --  @param Default Single default Aclida.UTF_8.UTF_8_String value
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
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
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
                           with "Create_Option: Required => True excludes a default (drop the default or Required)")
       and then (Aclida.UTF_8.Is_Well_Formed (Default));

   ---------------------------------------------------------------------------
   --  Constructor: Option with default value collection             @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   --  Creates a named string option with a collection of default values.
   --
   --  At least one of Long_Name or Short_Name must be non-empty / non-NUL.
   --
   --  @param Defaults Vector of default Aclida.UTF_8.UTF_8_String values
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

   --  Creates a named string option whose value is optional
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
      Implicit_Value      : Aclida.UTF_8.UTF_8_String;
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
      Implicit_Value      : Aclida.UTF_8.UTF_8_String;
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
      Default             : Aclida.UTF_8.UTF_8_String) return Argument_Access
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
                             & " excludes a default (drop the default or Required)")
       and then (Aclida.UTF_8.Is_Well_Formed (Default));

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
   --  Typed Value Accessors                                          @relation(FUNC-CS-004)
   ---------------------------------------------------------------------------

   --  Returns True if the captured argument handle holds at least one typed
   --  string value (parsed, or the default while absent: ADR-0043 D16h).
   --
   --  @param Arg Captured Argument_Access handle from Create_Argument/Option
   --  @return True when one or more string values are available
   function Has_Value (Arg : Argument_Access) return Boolean;

   --  Returns the number of typed string values stored on the argument.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return Count of stored string values (0 if none)
   function Value_Count (Arg : Argument_Access) return Natural;

   --  Returns the first (or only) typed string value.
   --
   --  Calling this function when Has_Value returns False is a programming error
   --  caught by the precondition.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return First stored string value
   function Get_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String
   with Pre => Has_Value (Arg), Post => Get_Value'Result'First = 1;

   --  Returns all typed string values as a Value_Vector.
   --
   --  Returns an empty vector when no values have been set.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return All stored string values in insertion order
   function Get_Values (Arg : Argument_Access) return Value_Vector;

   --  Returns the typed string value at the specified 1-based index.
   --
   --  Calling with an index beyond Value_Count is a programming error caught
   --  by the precondition.
   --
   --  @param Arg   Captured Argument_Access handle
   --  @param Index 1-based position (1 .. Value_Count)
   --  @return String value at the given position
   function Get_Value_At (Arg : Argument_Access; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Value_Count (Arg), Post => Get_Value_At'Result'First = 1;

   --  Returns the first (or only) value as its raw value
   --  (ADR-0045 section 4). The octets are the text when nothing was replaced, and may be
   --  ill-formed UTF-8 when something was. From argv (process or explicit Run), the raw value is the
   --  octets of the argument that span the value, by provenance: a value bound from one argument
   --  element keeps the octets of its own range in that element, so a non-ASCII prefix before it, each
   --  field of a split value (empty fields included) and an argument that a shortcut expansion passes
   --  through keep their received octets. A value with no received octets (a literal of a shortcut
   --  expansion, an implicit value, a default, a provider value) has the UTF-8 of its text.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return The raw value of the first stored value (rule: Get_Raw_Value, ADR-0045 section 4)
   function Get_Raw_Value (Arg : Argument_Access) return String
   with Pre => Has_Value (Arg), Post => Get_Raw_Value'Result'First = 1;

   --  Returns the value at the specified 1-based index as its raw value (rule: Get_Raw_Value, ADR-0045 section 4).
   --
   --  @param Arg   Captured Argument_Access handle
   --  @param Index 1-based position (1 .. Value_Count)
   --  @return The raw value of the value at the given position (rule: Get_Raw_Value, ADR-0045 section 4)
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
   --  Built-In String Validation Operations                          @relation(FUNC-CS-005)
   ---------------------------------------------------------------------------
   --
   --  Each operation configures a built-in predicate on the String_Argument
   --  or String_Option identified by the captured Arg handle.  The predicates
   --  are evaluated during Validate in the order shown in §7.3 of the tech
   --  spec.  None of these operations perform regex matching; regex validation
   --  must be supplied via Add_Validator / Set_Type_Validator.

   --  Requires the value length to be at least Min characters (inclusive).
   procedure Length_At_Least (Arg : Argument_Access; Min : Positive);

   --  Requires the value length to be at most Max characters (inclusive).
   procedure Length_At_Most (Arg : Argument_Access; Max : Positive);

   --  Requires the value length to be in [Min .. Max] (both inclusive).
   procedure Length_In_Range (Arg : Argument_Access; Min : Positive; Max : Positive)
   with Pre => Min <= Max;

   --  Requires the value to be non-empty (length > 0 under exact semantics).
   procedure Require_Non_Empty (Arg : Argument_Access);

   --  Restricts the value to the given set of allowed strings (case-sensitive).
   --  Replaces any previously configured allowed-value set on this argument.
   procedure Allow_Values (Arg : Argument_Access; Allowed : Value_Vector);

   --  Forbids the value from appearing in the given set (case-sensitive).
   --  Replaces any previously configured forbidden-value set on this argument.
   procedure Forbid_Values (Arg : Argument_Access; Forbidden : Value_Vector);

   type Case_Sensitivity is (False, Uppercase, Lowercase);

   --  Returns a reusable alphabetic character set for Allow_Only_Characters.
   --
   --  When Case_Sensitive is False, both lowercase and uppercase ASCII letters
   --  are included.
   function Alphabetic_Characters (Case_Sensitive : Case_Sensitivity := False) return Aclida.UTF_8.UTF_8_String;

   --  Returns a reusable alphabetic character set for Allow_Only_Characters.
   --
   --  When Case_Sensitive is False, both lowercase and uppercase ASCII letters
   --  are included. When True, the helper returns the lowercase alphabetic set.
   function Numeric_Characters return Aclida.UTF_8.UTF_8_String
   is ("0123456789");

   --  Returns a reusable alphanumeric character set for Allow_Only_Characters.
   --
   --  When Case_Sensitive is False, both lowercase and uppercase ASCII letters
   --  plus digits are included.
   function Alphanumeric_Characters (Case_Sensitive : Case_Sensitivity := False) return Aclida.UTF_8.UTF_8_String
   is (Alphabetic_Characters (Case_Sensitive) & Numeric_Characters);

   --  Requires every character in the value to be in the given set.
   --  Replaces any previously configured allowed-character set.
   --
   --  @param Allowed_Characters Aclida.UTF_8.UTF_8_String whose characters form the allowed set
   procedure Allow_Only_Characters (Arg : Argument_Access; Allowed_Characters : Aclida.UTF_8.UTF_8_String);

   --  Forbids the value from containing any character in the given set.
   --  Replaces any previously configured forbidden-character set.
   --
   --  @param Forbidden_Characters Aclida.UTF_8.UTF_8_String whose characters form the forbidden set
   procedure Forbid_Characters (Arg : Argument_Access; Forbidden_Characters : Aclida.UTF_8.UTF_8_String);

   --  Requires the value to begin with the given prefix.
   procedure Require_Prefix (Arg : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String);

   --  Requires the value to end with the given suffix.
   procedure Require_Suffix (Arg : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String);

   --  Requires the value to contain the given substring.
   procedure Require_Substring (Arg : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String);

   ---------------------------------------------------------------------------
   --  Validator Registration                                         @relation(FUNC-CS-007)
   ---------------------------------------------------------------------------

   --  Adds a custom instance-level validator to the captured argument.
   --
   --  Instance validators run after built-in string constraints and the
   --  optional type-level validator (see §7.3 of the tech spec for the
   --  full evaluation order).  Multiple validators are called in registration
   --  order.  Use this for custom policies, including regex matching with an
   --  application-chosen regex engine.
   --
   --  @param Arg       Captured Argument_Access handle
   --  @param Validator Non-null validator function receiving Aclida.UTF_8.UTF_8_String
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
         + (if Arg.all in String_Argument'Class
              or else Arg.all in String_Option'Class
              or else Arg.all in String_Environment_Variable'Class
            then 1
            else 0);

   --  Sets the type-level validator applied to all instances of this
   --  generic package instantiation.
   --
   --  The type-level validator runs after built-in string constraints and
   --  before instance-level validators.  Pass null to clear.
   --
   --  @param Arg       Captured Argument_Access handle (used as target)
   --  @param Validator Validator function, or null to clear
   --
   --  Contract (ADR-0041, llr_9_val.33, ADR-0042 § 3): a validator reports a rejected
   --  value by returning a failure result, never by raising.  An exception that escapes
   --  a validator is caught at the dispatch boundary and reported as callback-error
   --  (exit 3); it is not a validation failure.  @relation(llr_9_val.33)
   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Constraint Builder                                             @relation(FUNC-CS-008)
   ---------------------------------------------------------------------------

   --  Typed constraint builder for creating validation conditions over a
   --  captured string argument or option handle.
   --
   --  **Usage Example:**
   --
   --     Format_Arg : Argument_Access := Strings.Create_Option (...);
   --
   --     Constraint : Condition_Interface_Ref :=
   --       Strings.Constraints (Format_Arg).Equals ("json");
   --
   --  The Constraint_Builder does NOT expose a Matches or Matches_Regex
   --  operation.  Regex conditions must be implemented through custom
   --  validators (Add_Validator / Set_Type_Validator).
   type Constraint_Builder is tagged private;

   --  Creates a Constraint_Builder for the given captured argument handle.
   --
   --  @param Option_Instance Captured Argument_Access from Create_Argument/Option
   --  @return Constraint_Builder bound to the given handle
   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder;

   --  Condition: argument value equals Value (case-sensitive).
   function Equals
     (Self : Constraint_Builder; Value : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: argument value does not equal Value (case-sensitive).
   function Not_Equals
     (Self : Constraint_Builder; Value : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: argument value is a member of Allowed (case-sensitive).
   function One_Of
     (Self : Constraint_Builder; Allowed : Value_Vector)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: argument value is not a member of Forbidden (case-sensitive).
   function Not_One_Of
     (Self : Constraint_Builder; Forbidden : Value_Vector)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: code-point length (value) < Max_Length.
   function Length_Less_Than
     (Self : Constraint_Builder; Max_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: code-point length (value) <= Max_Length.
   function Length_Less_Or_Equal
     (Self : Constraint_Builder; Max_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: code-point length (value) > Min_Length.
   function Length_Greater_Than
     (Self : Constraint_Builder; Min_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: code-point length (value) >= Min_Length.
   function Length_Greater_Or_Equal
     (Self : Constraint_Builder; Min_Length : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: Min <= code-point length (value) <= Max.
   function Length_In_Range
     (Self : Constraint_Builder; Min_Len : Positive; Max_Len : Positive)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref
   with Pre => Min_Len <= Max_Len;

   --  Condition: value begins with Prefix.
   function Starts_With
     (Self : Constraint_Builder; Prefix : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: value ends with Suffix.
   function Ends_With
     (Self : Constraint_Builder; Suffix : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: value contains Substring.
   function Contains
     (Self : Constraint_Builder; Substring : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: every character in value belongs to Allowed_Characters.
   function Only_Characters
     (Self : Constraint_Builder; Allowed_Characters : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Condition: no character in value belongs to Forbidden_Characters.
   function Without_Characters
     (Self : Constraint_Builder; Forbidden_Characters : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Strongly-Typed Relationship Helpers                            @relation(FUNC-CS-009)
   ---------------------------------------------------------------------------

   --  Type aliases matching the constrained-family convention.
   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   subtype Argument_Access_Array is Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   --  When_Value_Requires: if value = Expected (case-sensitive), the targets
   --  must all be present.
   --
   --  @param Option_Instance Captured handle to check
   --  @param Expected        Value that triggers the requirement
   --  @param Required_Args   Handles that must be present
   function When_Value_Requires
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Value_Forbids: if value = Expected, the targets must all be absent.
   function When_Value_Forbids
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Not_Value_Requires: if value /= Expected, the targets must be present.
   function When_Not_Value_Requires
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Not_Value_Forbids: if value /= Expected, the targets must be absent.
   function When_Not_Value_Forbids
     (Option_Instance : Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_One_Of_Requires: if value is in Candidates, targets must be present.
   function When_One_Of_Requires
     (Option_Instance : Argument_Access; Candidates : Value_Vector; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_One_Of_Forbids: if value is in Candidates, targets must be absent.
   function When_One_Of_Forbids
     (Option_Instance : Argument_Access; Candidates : Value_Vector; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Length_Less_Than_Requires: if code-point length (value) < Threshold, targets
   --  must be present.
   function When_Length_Less_Than_Requires
     (Option_Instance : Argument_Access; Threshold : Positive; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Length_Less_Than_Forbids: if code-point length (value) < Threshold, targets
   --  must be absent.
   function When_Length_Less_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : Positive; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Length_Greater_Than_Requires: if code-point length (value) > Threshold,
   --  targets must be present.
   function When_Length_Greater_Than_Requires
     (Option_Instance : Argument_Access; Threshold : Positive; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Length_Greater_Than_Forbids: if code-point length (value) > Threshold,
   --  targets must be absent.
   function When_Length_Greater_Than_Forbids
     (Option_Instance : Argument_Access; Threshold : Positive; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Length_In_Range_Requires: Min <= code-point length (value) <= Max, targets
   --  must be present.
   function When_Length_In_Range_Requires
     (Option_Instance : Argument_Access;
      Min_Length      : Positive;
      Max_Length      : Positive;
      Required_Args   : Argument_Access_Array) return Typed_Rule
   with Pre => Min_Length <= Max_Length;

   --  When_Length_In_Range_Forbids: Min <= code-point length (value) <= Max, targets
   --  must be absent.
   function When_Length_In_Range_Forbids
     (Option_Instance : Argument_Access;
      Min_Length      : Positive;
      Max_Length      : Positive;
      Forbidden_Args  : Argument_Access_Array) return Typed_Rule
   with Pre => Min_Length <= Max_Length;

   --  When_Starts_With_Requires: if value begins with Prefix, targets must be
   --  present.
   function When_Starts_With_Requires
     (Option_Instance : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Starts_With_Forbids: if value begins with Prefix, targets must be
   --  absent.
   function When_Starts_With_Forbids
     (Option_Instance : Argument_Access; Prefix : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Ends_With_Requires: if value ends with Suffix, targets must be
   --  present.
   function When_Ends_With_Requires
     (Option_Instance : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Ends_With_Forbids: if value ends with Suffix, targets must be absent.
   function When_Ends_With_Forbids
     (Option_Instance : Argument_Access; Suffix : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Contains_Requires: if value contains Substring, targets must be
   --  present.
   function When_Contains_Requires
     (Option_Instance : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String; Required_Args : Argument_Access_Array)
      return Typed_Rule;

   --  When_Contains_Forbids: if value contains Substring, targets must be
   --  absent.
   function When_Contains_Forbids
     (Option_Instance : Argument_Access; Substring : Aclida.UTF_8.UTF_8_String; Forbidden_Args : Argument_Access_Array)
      return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Internal Typed Accessors (for constraint system)              @relation(FUNC-CS-010)
   ---------------------------------------------------------------------------

   --  Returns True if the argument carries a typed Aclida.UTF_8.UTF_8_String value.
   --  Used internally by the constraint builder and relationship helpers.
   --
   --  @param Arg Captured Argument_Access handle
   function Has_Typed_Value (Arg : Argument_Access) return Boolean;

   --  Returns the typed Aclida.UTF_8.UTF_8_String value for constraint evaluation.
   --
   --  Calling this when Has_Typed_Value is False is a programming error caught
   --  by the precondition.
   --
   --  @param Arg Captured Argument_Access handle
   --  @return Typed string value stored on the argument
   function Get_Typed_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String
   with Pre => Has_Typed_Value (Arg);

private

   type Value_Vector is new Aclida.CLI.Stored_String_Vectors.Vector;

   Empty_Value_Vector : constant Value_Vector := Value_Vector (Aclida.CLI.Stored_String_Vectors.Empty_Vector);

   No_Implicit_Values : constant Value_Vector := Value_Vector (Aclida.CLI.Stored_String_Vectors.Empty_Vector);

   ---------------------------------------------------------------------------
   --  Built-In String Constraint Record
   ---------------------------------------------------------------------------

   --  All fields default to the "no constraint" state.
   --  Length bounds of 0 / Natural'Last represent "not set".
   --  Empty vectors represent "no restriction".
   type String_Constraint_Set is record
      --  Length predicates (0 = not active for Min; Natural'Last = not active for Max)
      Min_Length_Bound  : Natural := 0;
      Max_Length_Bound  : Natural := Natural'Last;
      Require_Non_Empty : Boolean := False;

      --  Character set predicates
      Allowed_Characters       : Aclida.UTF_8_Storage.Stored_String;
      Has_Allowed_Characters   : Boolean := False;
      Forbidden_Characters     : Aclida.UTF_8_Storage.Stored_String;
      Has_Forbidden_Characters : Boolean := False;

      --  Prefix / suffix / substring predicates
      Required_Prefix        : Aclida.UTF_8_Storage.Stored_String;
      Has_Required_Prefix    : Boolean := False;
      Required_Suffix        : Aclida.UTF_8_Storage.Stored_String;
      Has_Required_Suffix    : Boolean := False;
      Required_Substring     : Aclida.UTF_8_Storage.Stored_String;
      Has_Required_Substring : Boolean := False;

      --  Allowed / forbidden value sets
      Allowed_Values       : Value_Vector := Empty_Value_Vector;
      Has_Allowed_Values   : Boolean := False;
      Forbidden_Values     : Value_Vector := Empty_Value_Vector;
      Has_Forbidden_Values : Boolean := False;
   end record;

   Default_String_Constraints : constant String_Constraint_Set :=
     (Min_Length_Bound         => 0,
      Max_Length_Bound         => Natural'Last,
      Require_Non_Empty        => False,
      Allowed_Characters       => Aclida.UTF_8_Storage.To_Stored (""),
      Has_Allowed_Characters   => False,
      Forbidden_Characters     => Aclida.UTF_8_Storage.To_Stored (""),
      Has_Forbidden_Characters => False,
      Required_Prefix          => Aclida.UTF_8_Storage.To_Stored (""),
      Has_Required_Prefix      => False,
      Required_Suffix          => Aclida.UTF_8_Storage.To_Stored (""),
      Has_Required_Suffix      => False,
      Required_Substring       => Aclida.UTF_8_Storage.To_Stored (""),
      Has_Required_Substring   => False,
      Allowed_Values           => Empty_Value_Vector,
      Has_Allowed_Values       => False,
      Forbidden_Values         => Empty_Value_Vector,
      Has_Forbidden_Values     => False);

   ---------------------------------------------------------------------------
   --  Validator Vector
   ---------------------------------------------------------------------------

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
   --  Constraint_Builder Private Part
   ---------------------------------------------------------------------------

   type Constraint_Builder is tagged record
      Option_Ref : Argument_Access;
   end record;

   ---------------------------------------------------------------------------
   --  String_Argument Private Part
   ---------------------------------------------------------------------------

   type String_Argument is new Aclida.CLI.Arguments.Argument with record
      Typed_Values   : Value_Vector := Empty_Value_Vector;
      Default_Values : Value_Vector := Empty_Value_Vector;
      Constraints    : String_Constraint_Set := Default_String_Constraints;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access String_Argument) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out String_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out String_Argument);

   overriding
   procedure Check_Validators
     (Arg : access String_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : String_Argument) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : String_Argument) return Aclida.CLI.Arguments.Type_Info;

   --  The Allow_Values list (FUNC-SHELL-019).
   overriding
   function Get_Completion_Values (Arg : String_Argument) return Aclida.Containers.String_Vectors.Vector;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Argument) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access String_Argument) return Natural;

   overriding
   function Get_Default_Value (Arg : access String_Argument; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  String_Option Private Part
   ---------------------------------------------------------------------------

   type String_Option is new Aclida.CLI.Arguments.Option with record
      Typed_Values   : Value_Vector := Empty_Value_Vector;
      Default_Values : Value_Vector := Empty_Value_Vector;
      Constraints    : String_Constraint_Set := Default_String_Constraints;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access String_Option) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg : in out String_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out String_Option);

   overriding
   procedure Check_Validators
     (Arg : access String_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : String_Option) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : String_Option) return Aclida.CLI.Arguments.Type_Info;

   --  The Allow_Values list (FUNC-SHELL-019).
   overriding
   function Get_Completion_Values (Arg : String_Option) return Aclida.Containers.String_Vectors.Vector;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Option) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access String_Option) return Natural;

   overriding
   function Get_Default_Value (Arg : access String_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  String_Environment_Variable Private Part
   ---------------------------------------------------------------------------

   type String_Environment_Variable is new Aclida.CLI.Arguments.Environment_Variable with record
      Typed_Values   : Value_Vector := Empty_Value_Vector;
      Default_Values : Value_Vector := Empty_Value_Vector;
      Constraints    : String_Constraint_Set := Default_String_Constraints;
      Validators     : Validator_List := Empty_Validators;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access String_Environment_Variable) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out String_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out String_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Arg : in out String_Environment_Variable);

   overriding
   procedure Check_Validators
     (Arg     : access String_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   overriding
   function Get_Allowed_Values_Description (Arg : String_Environment_Variable) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Type_Info (Arg : String_Environment_Variable) return Aclida.CLI.Arguments.Type_Info;

   overriding
   function Get_Default_Value_As_String (Arg : access String_Environment_Variable) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Arg : access String_Environment_Variable) return Natural;

   overriding
   function Get_Default_Value
     (Arg : access String_Environment_Variable; Index : Positive) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Types.Constrained.Strings;
