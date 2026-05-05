-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments - Polymorphic Argument Type Hierarchy
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Defines the abstract base type and polymorphic hierarchy for CLI arguments.
--
--  @description
--  This package provides the foundational argument type hierarchy for the
--  Aclida CLI framework. It defines:
--
--    - Abstract_Argument: Abstract base type for all argument kinds
--    - Argument: Concrete type for positional arguments with string storage
--    - Option: Extends Argument with short/long name support
--    - Flag: Boolean flags with negation and occurrence counting
--    - Argument_Access: Class-wide access type for polymorphic storage
--
--  All argument types can be stored polymorphically via Argument_Access,
--  enabling uniform handling in command definitions and help generation.
--
--  **Environment Variable Binding (FUNC-SHELL-002)**:
--    Each argument optionally maps to an environment variable.  Four new
--    fields on Abstract_Argument control this mapping:
--      Env_Name        — explicit or derived environment variable name
--      Env_Is_Explicit — discriminator; True when set via Set_Env_Name
--      Sensitive       — if True, the value is redacted in errors/logs/help
--      Allow_Empty_Env — if True, an empty env var is accepted as a value
--
--  Requirements Coverage:
--    - FUNC-PARSE-002: Positional arguments (required/optional, type validation, defaults) @relation(FUNC-PARSE-002)
--    - FUNC-PARSE-004: Option handling (short/long forms, defaults) @relation(FUNC-PARSE-004)
--    - FUNC-PARSE-010: Negatable flags (automatic --no- counterparts, occurrence counting) @relation(FUNC-PARSE-010)
--    - FUNC-PARSE-016: Polymorphic argument type hierarchy @relation(FUNC-PARSE-016)
--    - FUNC-VAL-007: Default values for options and arguments @relation(FUNC-VAL-007)
--    - FUNC-HELP-008: Deprecation markers (Is_Deprecated field) @relation(FUNC-HELP-008)
--    - FUNC-HELP-009: Option categories (Category field) @relation(FUNC-HELP-009)
--    - FUNC-SHELL-002: Environment variable backing (umbrella) @relation(FUNC-SHELL-002)
--    - FUNC-SHELL-002-B: Env_Is_Explicit discriminator for name derivation @relation(FUNC-SHELL-002-B)
--    - FUNC-SHELL-002-F: Allow_Empty_Env opt-in for empty-string acceptance @relation(FUNC-SHELL-002-F)
--    - FUNC-SHELL-002-G: Sensitive flag for value redaction @relation(FUNC-SHELL-002-G)
--
--  Architecture:
--    - ADR-0011: Polymorphic Argument Type Hierarchy
--
--  External Effects: None (pure modeling package)
--  Thread Safety: Thread-safe (tagged types with controlled state)
--  SPARK Status: Compatible (tagged types have SPARK limitations)

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Value_Source;
with String_Types; use String_Types;

package Aclida.CLI.Arguments is

   ---------------------------------------------------------------------------
   --  String Vector Type
   ---------------------------------------------------------------------------

   --  Vector type for storing multiple string values
   package String_Type_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String_Type);

   --  Array type for string values (used in some contexts)
   type String_Type_Array is array (Positive range <>) of String_Type;

   ---------------------------------------------------------------------------
   --  Abstract Base Type
   ---------------------------------------------------------------------------

   --  Abstract base type for all argument kinds.
   --  Provides common interface and dispatching operations.
   type Abstract_Argument is abstract tagged private;

   --  Class-wide access type for polymorphic storage.
   --  All factory functions return this type to enable uniform handling.
   type Argument_Access is access all Abstract_Argument'Class;

   ---------------------------------------------------------------------------
   --  Common Arity Constants
   ---------------------------------------------------------------------------

   --  Required single value (exactly 1)
   Required_Single_Arity : constant Aclida.CLI.Arity.Arity := Aclida.CLI.Arity.Exactly (1);

   --  Optional single value (0..1)
   Optional_Single_Arity : constant Aclida.CLI.Arity.Arity := (Kind => Aclida.CLI.Arity.Zero_Or_One);

   --  Flag arity (0..0) - flags take no values
   Flag_Arity_Constant : constant Aclida.CLI.Arity.Arity := Aclida.CLI.Arity.At_Most (0);

   ---------------------------------------------------------------------------
   --  Common Primitives (Non-Abstract)
   ---------------------------------------------------------------------------

   --  Returns the argument name (positional) or long name (option/flag)
   function Get_Name (Argument_Instance : access Abstract_Argument) return String_Type;

   --  Returns the argument description for help text
   function Get_Description (Argument_Instance : access Abstract_Argument) return String_Type;

   --  Returns True if the argument requires at least one value
   function Is_Required (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns True if the argument accepts multiple values
   function Is_Variadic (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns the arity specification for this argument
   function Get_Arity (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Arity.Arity;

   ---------------------------------------------------------------------------
   --  Property Setters (for derived type initialization)
   ---------------------------------------------------------------------------

   --  Sets the argument name
   procedure Set_Name (Argument_Instance : in out Abstract_Argument'Class; Name : String_Type);

   --  Sets the argument description
   procedure Set_Description (Argument_Instance : in out Abstract_Argument'Class; Description : String_Type);

   --  Sets the arity specification
   procedure Set_Arity (Argument_Instance : in out Abstract_Argument'Class; Arity_In : Aclida.CLI.Arity.Arity);

   ---------------------------------------------------------------------------
   --  Group Support
   ---------------------------------------------------------------------------

   --  Sets the group identifier for organizing related arguments
   procedure Set_Group_ID (Argument_Instance : in out Abstract_Argument; Group_ID : String_Type);

   --  Returns the group identifier (Empty_String if not grouped)
   function Get_Group_ID (Argument_Instance : access Abstract_Argument) return String_Type;

   ---------------------------------------------------------------------------
   --  Category Support (for Help Organization)
   ---------------------------------------------------------------------------

   --  Sets the category for grouping in help output.
   --  Arguments with the same category are grouped together under a header.
   --  Use empty string to make an argument uncategorized (default "Options:").
   --
   --  @param Argument_Instance The argument to set category for
   --  @param Category The category name (e.g., "Connection Options:")
   procedure Set_Category (Argument_Instance : in out Abstract_Argument'Class; Category : String_Type);

   --  Returns the category name (Empty_String if uncategorized)
   function Get_Category (Argument_Instance : access Abstract_Argument) return String_Type;

   --  Returns True if the argument has a category set
   function Has_Category (Argument_Instance : access Abstract_Argument) return Boolean;

   ---------------------------------------------------------------------------
   --  Deprecation Support
   ---------------------------------------------------------------------------

   --  Returns True if this argument is deprecated
   function Is_Deprecated (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns the deprecation message (Empty_String if not deprecated)
   function Get_Deprecation_Message (Argument_Instance : access Abstract_Argument) return String_Type;

   ---------------------------------------------------------------------------
   --  Hidden Argument Support
   ---------------------------------------------------------------------------

   --  Returns True if this argument should be hidden from help text
   function Is_Hidden (Argument_Instance : access Abstract_Argument) return Boolean;

   ---------------------------------------------------------------------------
   --  Completion Support
   ---------------------------------------------------------------------------

   --  Sets the value hint for shell-native completion behavior.
   --  Value hints provide a simpler alternative to custom completion providers
   --  for common cases (e.g., file paths, directories, hostnames).
   --
   --  @param Argument_Instance The argument to set hint for
   --  @param Hint The value hint kind
   --  @relation(FUNC-SHELL-007)
   procedure Set_Value_Hint
     (Argument_Instance : in out Abstract_Argument'Class;
      Hint              : Aclida.CLI.Completion.Value_Hint_Kind);

   --  Returns the value hint for this argument
   function Get_Value_Hint
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Completion.Value_Hint_Kind;

   --  Sets a custom completion provider callback.
   --  The provider is called during TAB-completion to generate candidates
   --  dynamically. Takes precedence over value hints when both are set.
   --
   --  @param Argument_Instance The argument to set provider for
   --  @param Provider The completion callback (null to clear)
   --  @relation(FUNC-SHELL-006)
   procedure Set_Completion_Provider
     (Argument_Instance : in out Abstract_Argument'Class;
      Provider          : Aclida.CLI.Completion.Completion_Provider_Access);

   --  Returns the custom completion provider (null if none)
   function Get_Completion_Provider
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Completion.Completion_Provider_Access;

   ---------------------------------------------------------------------------
   --  Environment Variable Binding (FUNC-SHELL-002) @relation(FUNC-SHELL-002)
   ---------------------------------------------------------------------------

   --  Set an explicit environment variable name for this argument.
   --
   --  When called, Env_Is_Explicit is set to True so that automatic prefix
   --  derivation is NOT applied during parsing (FUNC-SHELL-002-B).
   --  Name should satisfy POSIX env-name constraints (uppercase ASCII letters,
   --  digits, and '_', not starting with a digit); validation is the
   --  caller's responsibility.
   --
   --  @param Argument_Instance The argument to configure.
   --  @param Name              Explicit environment variable name.
   --  @relation(FUNC-SHELL-002-B)
   procedure Set_Env_Name
     (Argument_Instance : in out Abstract_Argument'Class;
      Name              : String_Type);

   --  Return the environment variable name stored on this argument.
   --
   --  Returns Empty_String if no name has been set (neither explicit nor
   --  derived).  Use Aclida.CLI.Environment.Resolve_Effective_Name to
   --  obtain the name that should actually be consulted at parse time.
   --
   --  @param Argument_Instance The argument to query.
   --  @return The stored env name, or Empty_String if none.
   --  @relation(FUNC-SHELL-002-B)
   function Get_Env_Name
     (Argument_Instance : access Abstract_Argument) return String_Type;

   --  Return True if the env name was set explicitly via Set_Env_Name.
   --
   --  When False, the framework may derive a name from the argument's long
   --  name and the application prefix.  When True, the explicit name takes
   --  precedence and derivation is skipped.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if Env_Name was set by the application.
   --  @relation(FUNC-SHELL-002-B)
   function Is_Env_Explicit
     (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Mark the argument's value as sensitive.
   --
   --  When True, the framework redacts the argument's value in:
   --    - Error and diagnostic messages (FUNC-SHELL-002-G)
   --    - Log entries covering argument assignment
   --    - Completion script output
   --  Help output still shows the environment variable NAME but never the
   --  runtime value.
   --
   --  @param Argument_Instance The argument to configure.
   --  @param Sensitive         True to enable redaction.
   --  @relation(FUNC-SHELL-002-G)
   procedure Set_Sensitive
     (Argument_Instance : in out Abstract_Argument'Class;
      Sensitive         : Boolean);

   --  Return True if this argument's value must be redacted.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if value redaction is required.
   --  @relation(FUNC-SHELL-002-G)
   function Is_Sensitive
     (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Set whether an empty environment variable is accepted as a value.
   --
   --  By default (False), an empty env var is treated as unset.  When True,
   --  an empty string is accepted as a valid argument value (FUNC-SHELL-002-F).
   --  This check is evaluated during parse-time binding, before required-
   --  option satisfaction is tested.
   --
   --  @param Argument_Instance The argument to configure.
   --  @param Allow              True to accept an empty env var.
   --  @relation(FUNC-SHELL-002-F)
   procedure Set_Allow_Empty_Env
     (Argument_Instance : in out Abstract_Argument'Class;
      Allow             : Boolean);

   --  Return True if an empty environment variable value is accepted.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if empty env var is treated as a valid value.
   --  @relation(FUNC-SHELL-002-F)
   function Has_Allow_Empty_Env
     (Argument_Instance : access Abstract_Argument) return Boolean;

   ---------------------------------------------------------------------------
   --  Value Source Tracking (FUNC-SHELL-002-C) @relation(FUNC-SHELL-002-C)
   ---------------------------------------------------------------------------

   --  Record the source from which this argument's current value was obtained.
   --
   --  Called by the parser's binding phase after a value is resolved.
   --  Clients should treat Value_Source = Unset as "not yet bound".
   --
   --  @param Argument_Instance The argument to update.
   --  @param Source            The resolved value source.
   --  @relation(FUNC-SHELL-002-C)
   procedure Set_Value_Source
     (Argument_Instance : in out Abstract_Argument'Class;
      Source            : Aclida.CLI.Value_Source.Value_Source);

   --  Return the source from which this argument's value was resolved.
   --
   --  Returns Value_Source.Unset when no value has been bound yet.
   --
   --  @param Argument_Instance The argument to query.
   --  @return The current value source.
   --  @relation(FUNC-SHELL-002-C)
   function Get_Value_Source
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Value_Source.Value_Source;

   ---------------------------------------------------------------------------
   --  Inheritance Control (Option and Flag only)
   ---------------------------------------------------------------------------

   --  Returns True if this option/flag can be inherited by subcommands.
   --  When True (default), the option appears in the "Inherited Options:"
   --  section of subcommand help. Set to False for options that should
   --  only appear on the command where they are registered.
   --  For positional arguments (not Option or Flag), always returns True.
   --
   --  @param Argument_Instance The argument to check
   --  @return True if the option can be inherited
   function Is_Inheritable (Argument_Instance : Argument_Access) return Boolean;

   --  Set whether this option/flag can be inherited by subcommands.
   --  Only meaningful for Option and Flag types; no-op for positional arguments.
   --
   --  @param Argument_Instance The option or flag to modify
   --  @param Inheritable True to allow inheritance, False to prevent it
   procedure Set_Inheritable (Argument_Instance : Argument_Access; Inheritable : Boolean);

   ---------------------------------------------------------------------------
   --  Abstract Primitives (Must Be Overridden)
   ---------------------------------------------------------------------------

   --  Returns True if the argument has received at least one value
   function Is_Set (Argument_Instance : access Abstract_Argument) return Boolean is abstract;

   --  Adds a value from string input (parsing/conversion handled by type)
   procedure Add_Value_From_String (Argument_Instance : in out Abstract_Argument; Value : String_Type) is abstract;

   --  Resets the argument to its initial state (clears values)
   procedure Reset (Argument_Instance : in out Abstract_Argument) is abstract;

   --  Validates the argument's current state
   procedure Validate (Argument_Instance : access Abstract_Argument) is abstract;

   ---------------------------------------------------------------------------
   --  Help Generation Primitives (Dispatching)
   ---------------------------------------------------------------------------

   --  Returns a description of allowed values for this argument type.
   --  Examples: "[1..100]", "yes|no", "<file>", "[integer]"
   function Get_Allowed_Values_Description (Argument_Instance : Abstract_Argument) return String_Type;

   --  Returns the default value as a string for help display.
   function Get_Default_Value_As_String (Argument_Instance : access Abstract_Argument) return String_Type
   is (Empty_String);

   ---------------------------------------------------------------------------
   --  Concrete Argument Type (Positional Arguments)
   ---------------------------------------------------------------------------

   --  Concrete type for positional arguments with string value storage.
   type Argument is new Abstract_Argument with private;

   --  Creates a new positional argument.
   function New_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null) return Argument_Access;

   ---------------------------------------------------------------------------
   --  Concrete Option Type (Named Options)
   ---------------------------------------------------------------------------

   --  Concrete type for named options (--long-name / -s).
   type Option is new Argument with private;

   --  Creates a new named option.
   --  At least one of Long_Name or Short_Name must be provided.
   function New_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Optional_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null) return Argument_Access
   with Pre => Length (Long_Name) > 0 or else Short_Name /= Character'Val (0);

   ---------------------------------------------------------------------------
   --  Concrete Flag Type (Boolean Flags)
   ---------------------------------------------------------------------------

   --  Concrete type for boolean flags (--verbose / -v / --no-verbose).
   type Flag is new Abstract_Argument with private;
   type Flag_Access is access all Flag;

   --  Creates a new boolean flag.
   --  At least one of Long_Name or Short_Name must be provided.
   function New_Flag
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character'Val (0);
      Description         : String_Type := Empty_String;
      Default_Value       : Boolean := False;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      No_Negation         : Boolean := False;
      Hide_Default_Value  : Boolean := False;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True) return Flag_Access
   with Pre => Length (Long_Name) > 0 or else Short_Name /= Character'Val (0);

   ---------------------------------------------------------------------------
   --  Value Accessors for Argument/Option
   ---------------------------------------------------------------------------

   --  Returns the first (or only) value.
   function Get_Value (Argument_Instance : Argument_Access) return String_Type;

   --  Returns all values as a vector.
   function Get_Values (Argument_Instance : Argument_Access) return String_Type_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Value Accessors for Flag
   ---------------------------------------------------------------------------

   --  Returns the flag's boolean value.
   function Get_Flag (Flag_Instance : Flag_Access) return Boolean;

   --  Returns the number of times the flag was specified.
   function Get_Flag_Count (Flag_Instance : Flag_Access) return Natural;

   --  Returns the flag's default value.
   function Get_Default_Value (Flag_Instance : Flag_Access) return Boolean;

   --  Sets the flag value directly (for negation support).
   procedure Set_Flag_Value (Flag_Instance : in out Flag; Value : Boolean);

   ---------------------------------------------------------------------------
   --  Name Accessors for Options and Flags
   ---------------------------------------------------------------------------

   --  Returns the long name (same as Get_Name for options/flags).
   function Get_Long_Name (Argument_Instance : Argument_Access) return String_Type;

   --  Returns the short name character (NUL if none).
   function Get_Short_Name (Argument_Instance : Argument_Access) return Character;

   --  Sets the short name for Options (class-wide for derived types).
   procedure Set_Short_Name (Argument_Instance : in out Option'Class; Short_Name : Character_Type);

   --  Convenience overloads for Flag_Access
   function Get_Long_Name (Flag_Instance : Flag_Access) return String_Type
   is (Get_Long_Name (Argument_Access (Flag_Instance)));

   function Get_Short_Name (Flag_Instance : Flag_Access) return Character;

   ---------------------------------------------------------------------------
   --  Type Checking Functions
   ---------------------------------------------------------------------------

   --  Returns True if the argument is a Flag.
   function Is_Flag (Argument_Instance : Argument_Access) return Boolean;

   --  Always returns True for Flag_Access.
   function Is_Flag (Flag_Instance : Flag_Access) return Boolean
   is (True);

   --  Returns True if the argument is a positional Argument (not Option).
   function Is_Argument (Argument_Instance : Argument_Access) return Boolean;

   --  Returns True if the argument is an Option.
   function Is_Option (Argument_Instance : Argument_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Flag Display Control
   ---------------------------------------------------------------------------

   --  Returns True if negation prefix should be suppressed in help text.
   function Has_Negation_Suppressed (Flag_Instance : Flag_Access) return Boolean;

   function Has_Negation_Suppressed (Argument_Instance : Argument_Access) return Boolean;

   --  Returns True if default value should be hidden in help text.
   function Has_Default_Value_Hidden (Flag_Instance : Flag_Access) return Boolean;

   function Has_Default_Value_Hidden (Argument_Instance : Argument_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Conversion Utilities
   ---------------------------------------------------------------------------

   --  Converts Flag_Access to Argument_Access for polymorphic storage.
   function To_Argument_Access (Flag_Instance : Flag_Access) return Argument_Access
   is (Argument_Access (Flag_Instance));

private

   ---------------------------------------------------------------------------
   --  Abstract Base Type - Private Part
   ---------------------------------------------------------------------------

   type Abstract_Argument is abstract tagged record
      --  Name (positional) or Long_Name (option/flag)
      Name : String_Type := Empty_String;

      --  Help text description
      Description : String_Type := Empty_String;

      --  Arity specification
      Argument_Arity : Aclida.CLI.Arity.Arity := (Kind => Aclida.CLI.Arity.Zero_Or_One);

      --  Group identifier for mutual exclusion groups
      Group_ID : String_Type := Empty_String;

      --  Category for help output organization (e.g., "Connection Options:")
      Category : String_Type := Empty_String;

      --  Deprecation flag and message
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;

      --  Hidden from help text
      Hidden : Boolean := False;

      --  Shell completion value hint (FUNC-SHELL-007) @relation(FUNC-SHELL-007)
      Value_Hint : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;

      --  Custom completion provider callback (FUNC-SHELL-006) @relation(FUNC-SHELL-006)
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;

      --  ---------------------------------------------------------------------------
      --  Environment variable binding fields (FUNC-SHELL-002) @relation(FUNC-SHELL-002)
      --  ---------------------------------------------------------------------------

      --  Explicit or derived environment variable name.
      --  Empty_String means "no mapping set yet".
      Env_Name : String_Type := Empty_String;  --  @relation(FUNC-SHELL-002-B)

      --  True when Env_Name was supplied via Set_Env_Name; False when it
      --  should be derived from the long name + prefix at parse time.
      Env_Is_Explicit : Boolean := False;  --  @relation(FUNC-SHELL-002-B)

      --  When True, the value is redacted in errors, logs, and completion.
      Sensitive : Boolean := False;  --  @relation(FUNC-SHELL-002-G)

      --  When True, an empty environment variable is treated as a valid
      --  value rather than being considered unset.
      Allow_Empty_Env : Boolean := False;  --  @relation(FUNC-SHELL-002-F)

      --  Tracks which source ultimately provided the value for this argument.
      --  Initialised to Unset; updated by the parser's binding phase.
      Arg_Value_Source : Aclida.CLI.Value_Source.Value_Source :=
        Aclida.CLI.Value_Source.Unset;  --  @relation(FUNC-SHELL-002-C)
   end record;

   ---------------------------------------------------------------------------
   --  Argument Type - Private Part
   ---------------------------------------------------------------------------

   type Argument is new Abstract_Argument with record
      --  Stored string values
      Values : String_Type_Vectors.Vector;
   end record;

   --  Override abstract primitives for Argument
   overriding
   function Is_Set (Argument_Instance : access Argument) return Boolean;

   overriding
   procedure Add_Value_From_String (Argument_Instance : in out Argument; Value : String_Type);

   overriding
   procedure Reset (Argument_Instance : in out Argument);

   overriding
   procedure Validate (Argument_Instance : access Argument);

   ---------------------------------------------------------------------------
   --  Option Type - Private Part
   ---------------------------------------------------------------------------

   type Option is new Argument with record
      --  Short option name (e.g., 'v' for -v)
      Short_Name : Character_Type := Character'Val (0);

      --  Whether this option can be inherited by subcommands in help
      Inheritable : Boolean := True;
   end record;

   --  Package-level access type for Option allocation.
   --  Using a local access type in New_Option caused field clobbering with
   --  SPARK container initialization; package-level avoids collection issues.
   type Option_Ptr is access all Option;

   ---------------------------------------------------------------------------
   --  Flag Type - Private Part
   ---------------------------------------------------------------------------

   type Flag is new Abstract_Argument with record
      --  Short flag name (e.g., 'v' for -v)
      Short_Name : Character_Type := Character'Val (0);

      --  Whether the flag was explicitly set
      Set : Boolean := False;

      --  Default value when flag is not provided
      Default_Value : Boolean := False;

      --  Suppress --no-X negation form in help
      No_Negation : Boolean := False;

      --  Hide default value in help text
      Hide_Default_Value : Boolean := False;

      --  Number of times flag was specified (-v -v -v = 3)
      Occurrence_Count : Natural := 0;

      --  Whether this flag can be inherited by subcommands in help
      Inheritable : Boolean := True;
   end record;

   --  Override abstract primitives for Flag
   overriding
   function Is_Set (Flag_Instance : access Flag) return Boolean;

   overriding
   procedure Add_Value_From_String (Flag_Instance : in out Flag; Value : String_Type);

   overriding
   procedure Reset (Flag_Instance : in out Flag);

   overriding
   procedure Validate (Flag_Instance : access Flag);

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Flag) return String_Type;

end Aclida.CLI.Arguments;
