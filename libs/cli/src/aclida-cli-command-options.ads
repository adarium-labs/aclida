-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Options - Extended Option and Flag Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Extended option system with aliases, special flags, global propagation,
--  multiple values, and hidden options.
--
--  @description
--  This package extends the basic option definitions with:
--
--  **Option Aliases**:
--    - Primary short (-v) and long (--verbose) names
--    - Additional aliases for both forms
--    - Alias resolution during option lookup
--
--  **Flag Types**:
--    - Standard flags (boolean on/off)
--    - Negatable flags (--flag/--no-flag pattern)
--    - Version flag (--version, -V) - auto-display version
--    - Help flag (--help, -h) - trigger help output
--
--  **Global Flags**:
--    - Flags propagated to all subcommands
--    - Hierarchical option access (current, parent, root, chain)
--
--  **Hidden Options**:
--    - Options not shown in help but still functional
--    - Useful for deprecated or internal options
--
--  **Multiple Values**:
--    - Repeated options: --file f1.txt --file f2.txt
--    - Integration with arity system for validation
--
--  **Texts** (ADR-0045 A9): the long name, default value, description,
--  deprecation message and aliases of an option are private. They are stored
--  as UTF-8 and read through the accessors of this package, which return
--  Aclida.UTF_8.UTF_8_String. The short name stays a public component.
--
--  Requirements Coverage:
--    - FUNC-CMD-002: Command and option aliases @relation(FUNC-CMD-002)
--    - FUNC-CMD-010: Version flag @relation(FUNC-CMD-010)
--    - FUNC-PARSE-003: Multiple values (repeated options) @relation(FUNC-PARSE-003)
--    - FUNC-PARSE-008: Global flags and option access @relation(FUNC-PARSE-008)
--    - FUNC-PARSE-009: Option aliases (multiple aliases for single option) @relation(FUNC-PARSE-009)
--    - FUNC-PARSE-011: Multiple values for options (repeated specification) @relation(FUNC-PARSE-011)
--    - FUNC-PARSE-012: Hidden options (visibility levels) @relation(FUNC-PARSE-012)
--    - FUNC-PARSE-013: Global and persistent flags (propagation to subcommands) @relation(FUNC-PARSE-013)
--
--  Example:
--    Verbose_Opt : Extended_Option := Make_Option
--      (Short => 'v', Long => "verbose",
--       Kind  => Flag_Standard,
--       Desc  => "Enable verbose output");
--    Add_Alias (Verbose_Opt, "debug");  -- --debug also works

with SPARK.Containers.Formal.Vectors;
with Aclida_Cli_Config;
with Aclida.CLI.Short_Names;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Arity;
with Aclida.CLI.Value_State;
with Aclida.UTF_8;
with String_Types; use String_Types;

private with Aclida.UTF_8_Storage;
private with Aclida.CLI.Stored_String_Vectors;

package Aclida.CLI.Command.Options
  with SPARK_Mode
is

   package Par renames Aclida.CLI.Parsing.Parser;
   package Vs renames Aclida.CLI.Value_State;
   use type Vs.Value_State;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of aliases per option (in addition to primary short/long)
   Max_Option_Aliases : constant := Aclida_Cli_Config.Max_Option_Aliases;

   --  Maximum number of extended options per command
   Max_Extended_Options : constant := Aclida_Cli_Config.Max_Extended_Options;

   --  Maximum number of stored values per option (for repeated options)
   Max_Stored_Values : constant := Aclida_Cli_Config.Max_Stored_Values;

   --  No short option marker
   No_Short : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;

   ---------------------------------------------------------------------------
   --  Conflict Resolution Strategy
   ---------------------------------------------------------------------------

   --  Strategy for resolving option conflicts when the same option name
   --  appears at multiple levels of the command hierarchy.
   --  @relation(FUNC-PARSE-005)
   type Conflict_Strategy is
     (Local_Priority,   --  Default: local (subcommand) overrides parent/root
      Global_Priority,  --  Parent/root overrides local
      Strict_Error,     --  Raise error on any conflict
      Merge_Values);    --  Combine values into list

   ---------------------------------------------------------------------------
   --  Flag Kind Enumeration
   ---------------------------------------------------------------------------

   type Flag_Kind is
     (Flag_Standard,    --  Standard boolean flag (--flag sets to True)
      Flag_Negatable,   --  Negatable flag (--flag/--no-flag pattern)
      Flag_Version,     --  Built-in version flag (--version, -V)
      Flag_Help,        --  Built-in help flag (--help, -h)
      Option_Single,    --  Option accepting single value
      Option_Multiple); --  Option accepting multiple values (repeatable)

   ---------------------------------------------------------------------------
   --  Option Visibility
   ---------------------------------------------------------------------------

   type Option_Visibility is
     (Visible,    --  Shown in help output
      Hidden,     --  Not shown in help but still functional
      Deprecated, --  Shown with deprecation warning
      Internal);  --  Hidden and for internal use only

   ---------------------------------------------------------------------------
   --  Option Scope
   ---------------------------------------------------------------------------

   type Option_Scope is
     (Scope_Local,   --  Only applies to defining command
      Scope_Global); --  Propagates to all subcommands

   ---------------------------------------------------------------------------
   --  Stored Values (ADR-0045 section 4, decision A7)
   ---------------------------------------------------------------------------

   --  A value stored by an option: its text and the octets it was received as.
   --  The representation is private; the text and the raw octets are read
   --  through Text and Raw, so one index names both.
   package Option_Values is

      type Stored_Value is private;

      --  The text of a stored value (well-formed UTF-8, lower bound 1).
      function Text (Item : Stored_Value) return Aclida.UTF_8.UTF_8_String
      with Post => Text'Result'First = 1;

      --  The octets a stored value was received as (lower bound 1).
      function Raw (Item : Stored_Value) return String
      with Post => Raw'Result'First = 1;

      --  The stored value of Value, received as the octets Octets.
      function Make (Value : Aclida.UTF_8.UTF_8_String; Octets : String) return Stored_Value
      with
        --@covers llr_8_parse.63
        Post => Text (Make'Result) = Value and then Raw (Make'Result) = Octets;

      --  Equal when both the text and the raw octets are equal.
      function Equal (Left, Right : Stored_Value) return Boolean
      with Global => null, Post => Equal'Result = (Text (Left) = Text (Right) and then Raw (Left) = Raw (Right));

   private

      --  The text, well-formed by the Stored_String invariant, and the octets it
      --  was received as (possibly ill-formed, kept exactly)
      type Stored_Value is record
         Text_Value : Aclida.UTF_8_Storage.Stored_String;
         Raw_Value  : String_Types.String_Type := String_Types.Empty_String;
      end record;

      --  The octets of a text, with lower bound 1
      function Text_Octets (Text : String_Types.String_Type) return String
      is (String_Types.To_UTF_8 (Text))
      with Post => Text_Octets'Result'First = 1 and then Text_Octets'Result = String_Types.To_UTF_8 (Text);

      --  The completions of the accessors above, as expression functions, so that the proof sees the structure
      function Text (Item : Stored_Value) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Text_Value));

      function Raw (Item : Stored_Value) return String
      is (Text_Octets (Item.Raw_Value));

      function Equal (Left, Right : Stored_Value) return Boolean
      is (Text (Left) = Text (Right) and then Raw (Left) = Raw (Right));

   end Option_Values;

   --  Bounded vector of stored values: the element type of Extended_Option.Values
   package Stored_Value_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Option_Values.Stored_Value,
        "="          => Option_Values.Equal);

   subtype Stored_Value_Vector is Stored_Value_Vectors.Vector;

   --  Bounded vector of stored values read back by Get_Option_Chain (text and raw octets)
   package Value_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Option_Values.Stored_Value,
        "="          => Option_Values.Equal);

   subtype Value_Vector is Value_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Option Texts (ADR-0045 A9, decision O-U5b-10)
   ---------------------------------------------------------------------------

   --  The texts of an option and its aliases: the representation is private
   --  and stored as UTF-8. The type is declared in a nested package, as
   --  Option_Values is: a private component of a visible record cannot be
   --  instantiated in the visible part before its full view, and the vector
   --  instances of Extended_Option must stay in the visible part.
   package Option_Text is

      type Texts is private;

      --  No long name, no default, no description, no alias
      Empty_Texts : constant Texts;

      --  Long name (lower bound 1)
      function Long_Name (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Long_Name'Result'First = 1;

      --  Default value (lower bound 1)
      function Default_Value (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Default_Value'Result'First = 1;

      --  Description (lower bound 1)
      function Description (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Description'Result'First = 1;

      --  Deprecation message (lower bound 1)
      function Deprecated_Message (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Deprecated_Message'Result'First = 1;

      --  Number of long-form aliases
      function Long_Alias_Count (Item : Texts) return Natural;

      --  Long-form alias at Index (lower bound 1)
      function Long_Alias (Item : Texts; Index : Positive) return Aclida.UTF_8.UTF_8_String
      with Pre => Index <= Long_Alias_Count (Item), Post => Long_Alias'Result'First = 1;

      --  Number of short-form aliases
      function Short_Alias_Count (Item : Texts) return Natural;

      --  Check if one of the short-form aliases is Name
      function Has_Short_Alias (Item : Texts; Name : Wide_Wide_Character) return Boolean;

      procedure Set_Long_Name (Item : in out Texts; Value : Aclida.UTF_8.UTF_8_String);

      procedure Set_Default_Value (Item : in out Texts; Value : Aclida.UTF_8.UTF_8_String);

      procedure Set_Description (Item : in out Texts; Value : Aclida.UTF_8.UTF_8_String);

      procedure Set_Deprecated_Message (Item : in out Texts; Value : Aclida.UTF_8.UTF_8_String);

      procedure Add_Long_Alias (Item : in out Texts; Alias : Aclida.UTF_8.UTF_8_String)
      with Pre => Long_Alias_Count (Item) < Max_Option_Aliases;

      procedure Add_Short_Alias (Item : in out Texts; Alias : Aclida.CLI.Short_Names.Short_Name)
      with Pre => Short_Alias_Count (Item) < Max_Option_Aliases;

   private

      --  The texts (UTF-8 storage) and the aliases; short aliases keep one
      --  code point per element, as before.
      --  Short aliases are one Short_Name each, the domain of the short option name
      --  (frozen for U5c, A-U5b-17): a formal vector of Short_Name, private.
      package Short_Alias_Vectors is new
        SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Aclida.CLI.Short_Names.Short_Name);

      type Texts is record
         Long_Name      : Aclida.UTF_8_Storage.Stored_String;
         Default_Value  : Aclida.UTF_8_Storage.Stored_String;
         Description    : Aclida.UTF_8_Storage.Stored_String;
         Deprecated_Msg : Aclida.UTF_8_Storage.Stored_String;
         Short_Aliases  : Short_Alias_Vectors.Vector (Max_Option_Aliases);
         Long_Aliases   : Aclida.CLI.Stored_String_Vectors.Vector;
      end record;

      Empty_Texts : constant Texts :=
        (Long_Name      => Aclida.UTF_8_Storage.To_Stored (""),
         Default_Value  => Aclida.UTF_8_Storage.To_Stored (""),
         Description    => Aclida.UTF_8_Storage.To_Stored (""),
         Deprecated_Msg => Aclida.UTF_8_Storage.To_Stored (""),
         Short_Aliases  => Short_Alias_Vectors.Empty_Vector (Max_Option_Aliases),
         Long_Aliases   => Aclida.CLI.Stored_String_Vectors.Empty_Vector);

      --  Completions of the accessors declared above, as expression functions (see Option_Values)
      function Long_Name (Item : Texts) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Long_Name));

      function Default_Value (Item : Texts) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Default_Value));

      function Description (Item : Texts) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Description));

      function Deprecated_Message (Item : Texts) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Deprecated_Msg));

      function Long_Alias_Count (Item : Texts) return Natural
      is (Natural (Aclida.CLI.Stored_String_Vectors.Length (Item.Long_Aliases)));

      function Long_Alias (Item : Texts; Index : Positive) return Aclida.UTF_8.UTF_8_String
      is (Aclida.CLI.Stored_String_Vectors.Text_At (Item.Long_Aliases, Index));

      function Short_Alias_Count (Item : Texts) return Natural
      is (Natural (Short_Alias_Vectors.Length (Item.Short_Aliases)));

   end Option_Text;

   ---------------------------------------------------------------------------
   --  Extended Option Definition
   ---------------------------------------------------------------------------

   --  Extended option definition with all features
   type Extended_Option is record
      --  Primary short identifier
      Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name;  --  Primary short option (NUL if none)

      --  Long name, default value, description, deprecation message and
      --  aliases (private; read through the accessors of this package)
      Texts : Option_Text.Texts;

      --  Option type and behavior
      Kind       : Flag_Kind;         --  What kind of option this is
      Visibility : Option_Visibility; --  How to display in help
      Scope      : Option_Scope;      --  Local or global

      --  Value handling
      Value_Arity : Arity.Arity;  --  How many values accepted

      --  Runtime state (for parsed values)
      Is_Present : Boolean;                          --  Was option provided?
      Is_Negated : Boolean;                          --  For negatable: was --no-X used?
      Values     : Stored_Value_Vector (Max_Stored_Values); --  Stored values (text and raw octets)

      --  Origin tracking: which command defined/parsed this option.
      --  Set during option resolution in Run().
      --  No_Command means "unknown origin" (backward compat).
      --  @relation(FUNC-PARSE-005)
      Origin_Command_Id : Command_Id_Extended := No_Command;

      --  Context entries only (ADR-0043 D2, D13): the state of the counted
      --  occurrence the entry belongs to, and whether the entry is one of its
      --  continuations (values 2..n, later delimiter fields, later implicit
      --  values) rather than its first entry.  Absent and False for every
      --  option definition.
      Occurrence      : Vs.Value_State := Vs.Absent;
      Is_Continuation : Boolean := False;
   end record;

   ---------------------------------------------------------------------------
   --  Extended Option Constructors
   ---------------------------------------------------------------------------

   --  Create a standard flag option.
   --  At least one of Short or Long must be provided.
   function Make_Flag
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long        : Aclida.UTF_8.UTF_8_String := "";
      Description : Aclida.UTF_8.UTF_8_String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   with
     Pre  => Long'Length > 0 or else Short /= No_Short,
     Post =>
       Make_Flag'Result.Kind = Flag_Standard
       and then Make_Flag'Result.Short_Name = Short
       and then Make_Flag'Result.Scope = Scope
       and then Stored_Value_Vectors.Length (Make_Flag'Result.Values) = 0;

   --  Create a negatable flag option (--flag/--no-flag).
   --  At least one of Short or Long must be provided.
   function Make_Negatable_Flag
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long        : Aclida.UTF_8.UTF_8_String := "";
      Description : Aclida.UTF_8.UTF_8_String := "";
      Default     : Boolean := False;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   with
     Pre  => Long'Length > 0 or else Short /= No_Short,
     Post => Make_Negatable_Flag'Result.Kind = Flag_Negatable and then Make_Negatable_Flag'Result.Short_Name = Short;

   --  Create the built-in version flag
   function Make_Version_Flag
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name := 'V';
      Long        : Aclida.UTF_8.UTF_8_String := "version";
      Description : Aclida.UTF_8.UTF_8_String := "Display version information") return Extended_Option
   with Post => Make_Version_Flag'Result.Kind = Flag_Version;

   --  Create the built-in help flag
   function Make_Help_Flag
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name := 'h';
      Long        : Aclida.UTF_8.UTF_8_String := "help";
      Description : Aclida.UTF_8.UTF_8_String := "Display help information") return Extended_Option
   with Post => Make_Help_Flag'Result.Kind = Flag_Help;

   --  Create a single-value option.
   --  At least one of Short or Long must be provided.
   function Make_Option
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long        : Aclida.UTF_8.UTF_8_String := "";
      Description : Aclida.UTF_8.UTF_8_String := "";
      Default     : Aclida.UTF_8.UTF_8_String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   with
     Pre  => Long'Length > 0 or else Short /= No_Short,
     Post =>
       Make_Option'Result.Kind = Option_Single
       and then Make_Option'Result.Short_Name = Short
       and then Stored_Value_Vectors.Length (Make_Option'Result.Values) = 0;

   --  Create a long-only option (no short form)
   function Make_Long_Option
     (Long        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Default     : Aclida.UTF_8.UTF_8_String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   with Post => Make_Long_Option'Result.Kind = Option_Single and then Make_Long_Option'Result.Short_Name = No_Short;

   --  Create a multi-value option (repeatable: --opt a --opt b).
   --  At least one of Short or Long must be provided.
   --  Value_Arity is an Option_Arity (minimum >= 1, ADR-0031): it is stored
   --  as Arity.Arity (Value_Arity).
   --  @relation(FUNC-PARSE-024)
   function Make_Multi_Option
     (Short       : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long        : Aclida.UTF_8.UTF_8_String := "";
      Description : Aclida.UTF_8.UTF_8_String := "";
      Value_Arity : Arity.Option_Arity := Arity.One_Plus;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   with
     Pre  => Long'Length > 0 or else Short /= No_Short,
     Post => Make_Multi_Option'Result.Kind = Option_Multiple and then Make_Multi_Option'Result.Short_Name = Short;

   ---------------------------------------------------------------------------
   --  Option Property Accessors
   ---------------------------------------------------------------------------

   --  Get primary short name
   function Get_Short (Opt : Extended_Option) return Aclida.CLI.Short_Names.Optional_Short_Name
   is (Opt.Short_Name);

   --  Get primary long name (lower bound 1)
   function Get_Long (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Long'Result'First = 1;

   --  Check if option has short form
   function Has_Short (Opt : Extended_Option) return Boolean
   is (Opt.Short_Name /= No_Short);

   --  Check if option has long form
   function Has_Long (Opt : Extended_Option) return Boolean;

   --  Get option kind
   function Get_Kind (Opt : Extended_Option) return Flag_Kind
   is (Opt.Kind);

   --  Check if option is a flag (no value required)
   function Is_Flag (Opt : Extended_Option) return Boolean
   is (Opt.Kind in Flag_Standard | Flag_Negatable | Flag_Version | Flag_Help);

   --  Check if option is negatable
   function Is_Negatable (Opt : Extended_Option) return Boolean
   is (Opt.Kind = Flag_Negatable);

   --  Check if option is global
   function Is_Global (Opt : Extended_Option) return Boolean
   is (Opt.Scope = Scope_Global);

   --  Check if option is hidden
   function Is_Hidden (Opt : Extended_Option) return Boolean
   is (Opt.Visibility in Hidden | Internal);

   --  Check if option is deprecated
   function Is_Deprecated (Opt : Extended_Option) return Boolean
   is (Opt.Visibility = Deprecated);

   --  Check if option accepts multiple values
   function Accepts_Multiple (Opt : Extended_Option) return Boolean
   is (Opt.Kind = Option_Multiple);

   --  Get description (lower bound 1)
   function Get_Description (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Description'Result'First = 1;

   --  Get default value (lower bound 1)
   function Get_Default (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Default'Result'First = 1;

   --  Number of long-form aliases
   function Long_Alias_Count (Opt : Extended_Option) return Natural;

   --  Number of short-form aliases
   function Short_Alias_Count (Opt : Extended_Option) return Natural;

   ---------------------------------------------------------------------------
   --  Option Modification
   ---------------------------------------------------------------------------

   --  Add a long-form alias
   procedure Add_Long_Alias (Opt : in out Extended_Option; Alias : Aclida.UTF_8.UTF_8_String)
   with Pre => Long_Alias_Count (Opt) < Max_Option_Aliases;

   --  Add a short-form alias
   procedure Add_Short_Alias (Opt : in out Extended_Option; Alias : Aclida.CLI.Short_Names.Short_Name)
   with Pre => Short_Alias_Count (Opt) < Max_Option_Aliases;

   --  Set option as deprecated with message
   procedure Set_Deprecated (Opt : in out Extended_Option; Message : Aclida.UTF_8.UTF_8_String);

   --  Set option visibility
   procedure Set_Visibility (Opt : in out Extended_Option; Visibility : Option_Visibility);

   --  Set option scope
   procedure Set_Scope (Opt : in out Extended_Option; Scope : Option_Scope);

   ---------------------------------------------------------------------------
   --  Option Name Matching
   ---------------------------------------------------------------------------

   --  Check if short option matches (primary or alias)
   function Matches_Short (Opt : Extended_Option; Name : Wide_Wide_Character) return Boolean;

   --  Check if long option matches (primary or alias, case-insensitive)
   function Matches_Long (Opt : Extended_Option; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Check if long option matches negated form (--no-X)
   function Matches_Negated (Opt : Extended_Option; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Check if any form matches (short, long, or alias)
   function Matches_Any (Opt : Extended_Option; Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   ---------------------------------------------------------------------------
   --  Option Value State
   ---------------------------------------------------------------------------

   --  Check if option was provided on command line
   function Was_Provided (Opt : Extended_Option) return Boolean
   is (Opt.Is_Present);

   --  Check if negatable flag was negated (--no-X form used)
   function Was_Negated (Opt : Extended_Option) return Boolean
   is (Opt.Is_Negated);

   --  Get flag value (True if present, or negatable state)
   function Get_Flag_Value (Opt : Extended_Option) return Boolean
   with Pre => Is_Flag (Opt);

   --  Get single option value (first value or default)
   function Get_Value (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   with Pre => not Is_Flag (Opt), Post => Get_Value'Result'First = 1;

   --  Get number of stored values
   function Value_Count (Opt : Extended_Option) return Natural
   is (Natural (Stored_Value_Vectors.Length (Opt.Values)));

   --  Get value by index (1-based)
   function Get_Value_At (Opt : Extended_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Value_Count (Opt), Post => Get_Value_At'Result'First = 1;

   --  Get the raw value of the option (ADR-0045 section 4): the octets its first value was received
   --  as, or the UTF-8 of Default_Value when no value is stored.
   function Get_Raw_Value (Opt : Extended_Option) return String
   with Pre => not Is_Flag (Opt), Post => Get_Raw_Value'Result'First = 1;

   --  Get the raw value at the given index (1-based): the octets that value was received as.
   function Get_Raw_Value_At (Opt : Extended_Option; Index : Positive) return String
   is (Option_Values.Raw (Stored_Value_Vectors.Element (Opt.Values, Index)))
   with Pre => Index <= Value_Count (Opt), Post => Get_Raw_Value_At'Result'First = 1;

   ---------------------------------------------------------------------------
   --  Option Value Modification (for parser integration)
   ---------------------------------------------------------------------------

   --  Mark option as present
   procedure Set_Present (Opt : in out Extended_Option);

   --  Mark negatable option as negated
   procedure Set_Negated (Opt : in out Extended_Option)
   with Pre => Is_Negatable (Opt);

   --  Add a value to the option
   procedure Add_Value (Opt : in out Extended_Option; Value : Aclida.UTF_8.UTF_8_String)
   with Pre => not Is_Flag (Opt) and then Value_Count (Opt) < Max_Stored_Values;

   --  Clear all stored values and state
   procedure Clear_State (Opt : in out Extended_Option);

   ---------------------------------------------------------------------------
   --  Extended Option Vector Type
   ---------------------------------------------------------------------------

   --  First stored value of an entry, or the empty string when it stores none
   function First_Text (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   with Post => First_Text'Result'First = 1;

   --  Equality for extended options (by long name; by short name when neither has a long name). A flat conjunction:
   --  the long names are equal, and when they are empty the short names are equal too.
   function Extended_Options_Equal (Left, Right : Extended_Option) return Boolean
   is (Get_Long (Left) = Get_Long (Right) and then (Get_Long (Left) /= "" or else Left.Short_Name = Right.Short_Name));

   --  Bounded vector of extended options
   package Extended_Option_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Extended_Option,
        "="          => Extended_Options_Equal);

   subtype Extended_Option_Vector is Extended_Option_Vectors.Vector;

   --  Get number of options in vector
   function Option_Count (Opts : Extended_Option_Vector) return Natural
   is (Natural (Extended_Option_Vectors.Length (Opts)));

   ---------------------------------------------------------------------------
   --  Recorded Occurrences (ADR-0043 D2, D13, D14)
   --
   --  The context vector holds only well-formed entries: every element is a
   --  Recorded_Option, so the facts below hold for every element by type.
   --  Nothing about the vector contents has to be proved after the fact.
   ---------------------------------------------------------------------------

   --  An entry of the context: a counted command-line occurrence (or one of
   --  its continuations).  A flag is Given with no value.  An Empty entry
   --  holds an empty first value unless it is a continuation.  A Bare
   --  entry holds no clause on its values: it does not know whether implicit
   --  values were declared (ADR-0043 D1, D8, D10).
   function Is_Recorded (Opt : Extended_Option) return Boolean
   is (Opt.Is_Present
       and then Opt.Occurrence /= Vs.Absent
       and then (if Is_Flag (Opt)
                 then Opt.Occurrence = Vs.Given and then Value_Count (Opt) = 0 and then not Opt.Is_Continuation
                 else
                   (if Opt.Is_Continuation then Value_Count (Opt) >= 1)
                   and then (if Opt.Occurrence = Vs.Empty
                             then Value_Count (Opt) >= 1 and then (Opt.Is_Continuation or else First_Text (Opt) = "")
                             elsif Opt.Occurrence = Vs.Given
                             then Value_Count (Opt) >= 1)));

   --  The element type of the context vector
   subtype Recorded_Option is Extended_Option with Dynamic_Predicate => Is_Recorded (Recorded_Option);

   package Recorded_Option_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Recorded_Option,
        "="          => Extended_Options_Equal);

   subtype Recorded_Option_Vector is Recorded_Option_Vectors.Vector;

   --  Consistent inputs of one occurrence entry.  Every (flag, state, value
   --  token, continuation) combination outside this set is rejected by the
   --  constructor's precondition.  An Empty entry is not Bare, so Has_Value holds by the first clause.
   function Consistent_Occurrence
     (Is_Flag_Node    : Boolean;
      State           : Vs.Value_State;
      Has_Value       : Boolean;
      Value           : Aclida.UTF_8.UTF_8_String;
      Is_Continuation : Boolean) return Boolean
   is (State /= Vs.Absent
       and then (if Is_Flag_Node
                 then State = Vs.Given and then not Is_Continuation
                 else
                   (Has_Value or else State = Vs.Bare)
                   and then (if Is_Continuation then Has_Value)
                   and then (if State = Vs.Empty then Is_Continuation or else Value'Length = 0)));

   --  Total classifier: the state is derived from the token the parser owns
   --  (no token = Bare, empty token = Empty, any other token or a flag = Given)
   function Classify_Occurrence
     (Is_Flag_Node, Has_Token : Boolean; Token : Aclida.UTF_8.UTF_8_String) return Vs.Value_State
   with
     Post =>
       Consistent_Occurrence
         (Is_Flag_Node, Classify_Occurrence'Result, Has_Token, (if Token'Length = 0 then "" else "x"), False);

   --  The one constructor of recorded entries.  A negated flag occurrence (--no-X) is a Flag_Negatable entry with
   --  Is_Negated True, so that its boolean value reads False (A28); Is_Negated is ignored for an option.
   function Make_Occurrence
     (Short           : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long            : Aclida.UTF_8.UTF_8_String;
      Is_Flag_Node    : Boolean;
      State           : Vs.Value_State;
      Has_Value       : Boolean;
      Value           : Aclida.UTF_8.UTF_8_String;
      Raw             : String;
      Origin_Id       : Command_Id_Extended;
      Is_Continuation : Boolean;
      Is_Negated      : Boolean) return Recorded_Option
   with
     Pre =>
       (Long'Length > 0 or else Short /= No_Short)
       and then Consistent_Occurrence (Is_Flag_Node, State, Has_Value, Value, Is_Continuation);

   ---------------------------------------------------------------------------
   --  Option Collection Operations
   ---------------------------------------------------------------------------

   --  Find option by short name in collection
   function Find_By_Short (Opts : Extended_Option_Vector; Name : Wide_Wide_Character) return Natural;
   --  Returns 0 if not found, otherwise 1-based index

   --  Find option by long name in collection
   function Find_By_Long (Opts : Extended_Option_Vector; Name : Aclida.UTF_8.UTF_8_String) return Natural;
   --  Returns 0 if not found, otherwise 1-based index

   --  Find option by any name in collection
   function Find_By_Name (Opts : Extended_Option_Vector; Name : Aclida.UTF_8.UTF_8_String) return Natural;
   --  Returns 0 if not found, otherwise 1-based index

   --  Get all global options from collection
   function Get_Global_Options (Opts : Extended_Option_Vector) return Extended_Option_Vector;

   --  Get all visible options (for help display)
   function Get_Visible_Options (Opts : Extended_Option_Vector) return Extended_Option_Vector;

   ---------------------------------------------------------------------------
   --  Hierarchical Option Access
   --  (Used with Command_Registry from parent package)
   ---------------------------------------------------------------------------

   --  Option lookup result
   type Option_Lookup_Result is record
      Found     : Boolean;
      Option    : Extended_Option;
      Source_Id : Command_Id_Extended;  --  Command where option was found
   end record;

   --  No option found sentinel
   No_Option_Found : constant Option_Lookup_Result;

   --  Check if lookup found an option
   function Has_Option (Result : Option_Lookup_Result) return Boolean
   is (Result.Found);

   ---------------------------------------------------------------------------
   --  Option Access Functions
   --  These search through the command hierarchy for options
   ---------------------------------------------------------------------------

   --  Get option searching current command and all parents (global propagation)
   --  Searches from leaf to root, returns first match
   function Get_Option
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : Aclida.UTF_8.UTF_8_String;
      Options  : Extended_Option_Vector) return Option_Lookup_Result;

   --  Get option from current command only (no parent search)
   function Get_Local_Option
     (Options : Extended_Option_Vector; Name : Aclida.UTF_8.UTF_8_String) return Option_Lookup_Result;

   --  Get option from parent command only
   function Get_Parent_Option
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : Aclida.UTF_8.UTF_8_String;
      Options  : Extended_Option_Vector) return Option_Lookup_Result;

   --  Get option from root command only
   function Get_Root_Option
     (Registry : Command_Registry; Name : Aclida.UTF_8.UTF_8_String; Options : Extended_Option_Vector)
      return Option_Lookup_Result;

   --  Get all values for an option from root to current command
   --  Useful for options that accumulate values through hierarchy
   function Get_Option_Chain
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : Aclida.UTF_8.UTF_8_String;
      Options  : Extended_Option_Vector) return Value_Vector;

   ---------------------------------------------------------------------------
   --  Conversion to Basic Option_Def (for parser compatibility)
   ---------------------------------------------------------------------------

   --  Convert Extended_Option to basic Option_Def
   function To_Basic_Option (Opt : Extended_Option) return Par.Option_Def;

   --  Convert Extended_Option_Vector to basic Option_Vector
   function To_Basic_Options (Opts : Extended_Option_Vector) return Par.Option_Vector;

private

   --  Completions of the option text accessors and of the value accessors declared above, as expression
   --  functions over the stored fields: the proof sees the structure (the equality of extended options, the
   --  predicate of recorded options and the element preconditions all depend on it)
   function Has_Long (Opt : Extended_Option) return Boolean
   is (Option_Text.Long_Name (Opt.Texts) /= "");

   function Get_Long (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   is (Option_Text.Long_Name (Opt.Texts));

   function Get_Description (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   is (Option_Text.Description (Opt.Texts));

   function Get_Default (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   is (Option_Text.Default_Value (Opt.Texts));

   function Long_Alias_Count (Opt : Extended_Option) return Natural
   is (Option_Text.Long_Alias_Count (Opt.Texts));

   function Short_Alias_Count (Opt : Extended_Option) return Natural
   is (Option_Text.Short_Alias_Count (Opt.Texts));

   function Get_Value_At (Opt : Extended_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is (Option_Values.Text (Stored_Value_Vectors.Element (Opt.Values, Index)));

   function First_Text (Opt : Extended_Option) return Aclida.UTF_8.UTF_8_String
   is (if Value_Count (Opt) >= 1 then Get_Value_At (Opt, 1) else "");

   No_Option_Found : constant Option_Lookup_Result :=
     (Found     => False,
      Option    =>
        (Short_Name        => No_Short,
         Texts             => Option_Text.Empty_Texts,
         Kind              => Flag_Standard,
         Visibility        => Hidden,
         Scope             => Scope_Local,
         Value_Arity       => Arity.Optional,
         Is_Present        => False,
         Is_Negated        => False,
         Values            => Stored_Value_Vectors.Empty_Vector (Max_Stored_Values),
         Origin_Command_Id => No_Command,
         Occurrence        => Vs.Absent,
         Is_Continuation   => False),
      Source_Id => No_Command);

end Aclida.CLI.Command.Options;
