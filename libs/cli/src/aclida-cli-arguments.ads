-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments - Polymorphic Argument Type Hierarchy
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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
--    - Flag_Access: Concrete access type for boolean flags
--
--  All argument types can be stored polymorphically via Argument_Access,
--  enabling uniform handling in command definitions and help generation.
--
--  **Captured-Handle Pattern — Recommended Usage (FUNC-HCAA-001..005)**:
--
--    The preferred way to read argument, option, and flag values inside a
--    command handler is to capture the access value returned by the factory
--    function (New_Flag, or constrained-package Create_Argument /
--    Create_Option constructors) at registration time and
--    read runtime state through that handle inside the handler body.  The
--    string-based name lookups and index-based lookups on the execution
--    context were removed by EXECUTION-CONTEXT-NARROW (see ADR-0015).
--
--    Pattern summary:
--
--       --  Registration site (library-level or record field)
--       package String_Args is new Aclida.CLI.Types.Constrained.Strings;
--       My_Name_Arg   : constant Argument_Access := String_Args.Create_Argument (...);
--       My_Verbose    : constant Flag_Access     := New_Flag (...);
--
--       --  Handler body
--       procedure My_Handler (Context : in out Execution_Context) is
--       begin
--          if String_Args.Has_Value (My_Name_Arg) then
--             Put_Line (To_Latin_1 (String_Args.Get_Value (My_Name_Arg)));
--          end if;
--          if Get_Flag (My_Verbose) then   --  the value; Is_Set = given
--             ...
--          end if;
--       end My_Handler;
--
--    For typed constrained-value access (integers, floats, enumerations,
--    modular, fixed-point) use the typed package's Has_Value / Get_Value
--    pair instead of the raw string Get_Value defined here.
--
--    The canonical example is libs/cli/examples/hello_world/.
--
--    See also: docs/adr/0015-ban-name-and-index-lookups-in-handlers.md
--              docs/tech-specs/handler-captured-arg-access.md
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
--    - FUNC-HCAA-001: Capturable registration handles
--      (Create_Argument / Create_Option / New_Flag) @relation(FUNC-HCAA-001)
--    - FUNC-HCAA-002: Typed value access through captured handles (Get_Value / Is_Set) @relation(FUNC-HCAA-002)
--    - FUNC-HCAA-003: Flag state access through captured Flag_Access (Is_Set) @relation(FUNC-HCAA-003)
--    - FUNC-HCAA-004: Registration-to-execution handle identity @relation(FUNC-HCAA-004)
--    - FUNC-HCAA-005: Handler access via captured handle, not context name/index lookup @relation(FUNC-HCAA-005)
--    - FUNC-PARSE-002: Positional arguments (required/optional, type validation, defaults) @relation(FUNC-PARSE-002)
--    - FUNC-PARSE-004: Option handling (short/long forms, defaults) @relation(FUNC-PARSE-004)
--    - FUNC-PARSE-010: Negatable flags (automatic --no- counterparts, occurrence counting) @relation(FUNC-PARSE-010)
--    - FUNC-PARSE-016: Polymorphic argument type hierarchy @relation(FUNC-PARSE-016)
--    - FUNC-PARSE-024: Option arity is per occurrence (Single_Value_Arity,
--      the default arity of option factories) @relation(FUNC-PARSE-024)
--    - FUNC-PARSE-015: Declared delimiters and word capture (Set_Delimiters,
--      Get_Delimiters, Canonical_Delimiter, Word_Capture re-exports,
--      Split_Option_Value, Captures_Following_Words) @relation(FUNC-PARSE-015)
--    - FUNC-PARSE-029: Optional-value options (implicit values,
--      Is_Optional_Value) @relation(FUNC-PARSE-029)
--    - FUNC-PARSE-030: Empty values are values (Split_Option_Value of "")
--      @relation(FUNC-PARSE-030)
--    - FUNC-HELP-020: Display-only default hint (Set_Default_Hint,
--      Get_Default_Hint, Get_Default_Display) @relation(FUNC-HELP-020)
--    - FUNC-PARSE-025: Occurrence policy declared per option and flag
--      (Occurrences field, Set_Occurrences, Effective_Occurrences, policy
--      re-exports Occurrence_Declaration / Root_Default / Single /
--      Repeatable / Last_Wins) @relation(FUNC-PARSE-025)
--    - FUNC-PARSE-026: Required options (declaration flag, Set_Required,
--      Is_Required for options) @relation(FUNC-PARSE-026)
--    - FUNC-SHELL-014: Repeatable options/flags remain completion candidates
--      (Is_Repeatable by occurrence policy) @relation(FUNC-SHELL-014)
--    - FUNC-VAL-007: Default values for options and arguments @relation(FUNC-VAL-007)
--    - FUNC-HELP-008: Deprecation markers (Is_Deprecated field) @relation(FUNC-HELP-008)
--    - FUNC-HELP-009: Option categories (Category field) @relation(FUNC-HELP-009)
--    - FUNC-SHELL-002: Environment variable backing (umbrella) @relation(FUNC-SHELL-002)
--    - FUNC-SHELL-002-B: Env_Is_Explicit discriminator for name derivation @relation(FUNC-SHELL-002-B)
--    - FUNC-SHELL-002-F: Allow_Empty_Env opt-in for empty-string acceptance @relation(FUNC-SHELL-002-F)
--    - FUNC-SHELL-002-G: Sensitive flag for value redaction @relation(FUNC-SHELL-002-G)
--    - FUNC-ENV-002: Environment_Variable abstract type for standalone env entities @relation(FUNC-ENV-002)
--
--  Architecture:
--    - ADR-0011: Polymorphic Argument Type Hierarchy
--    - ADR-0015: Ban Name and Index Lookups in Handlers
--
--  External Effects: None (pure modeling package)
--  Thread Safety: Thread-safe (tagged types with controlled state)
--  SPARK Status: Compatible (tagged types have SPARK limitations)

with Ada.Assertions;
with Ada.Containers;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Short_Names;
with Aclida.UTF_8;
with Aclida.Conversion;
with Aclida.UTF_8.Substitution;
with Aclida.CLI.Native_Vectors;
private with Aclida.CLI.Stored_String_Vectors;
private with Aclida.UTF_8_Storage;
private with Aclida.CLI.Text_Seam;
with Aclida.CLI.Arity;
with Aclida.CLI.Callback_Outcome;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Completion;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Types;
with Aclida.CLI.User_Code;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;
with String_Types; use String_Types;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

package Aclida.CLI.Arguments is

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Text Collections (ADR-0045, O-U5b-3)
   ---------------------------------------------------------------------------

   --  The texts an argument stores (allowed values, aliases): private, so the
   --  storage holds Stored_String elements and no String_Types text is visible (A9).
   --  Read with Length and Element (UTF-8 texts, lower bound 1), filled with
   --  Append, and handed out as a bounded Aclida.Containers.String_Vectors.Vector
   --  by To_Vector, whose capacity is the length at the time of the call.
   package Text_Lists is

      type List is private;

      Empty_List : constant List;

      function Length (Container : List) return Ada.Containers.Count_Type
      with Global => null;

      --  The text at Index, with lower bound 1.
      function Element (Container : List; Index : Positive) return Aclida.UTF_8.UTF_8_String
      with Global => null, Pre => Index <= Natural (Length (Container)), Post => Element'Result'First = 1;

      --  Appends Item to the end of the list.
      procedure Append (Container : in out List; Item : Aclida.UTF_8.UTF_8_String)
      with Global => null, Pre => Length (Container) < Ada.Containers.Count_Type (Positive'Last);

      --  Element-wise equality of the texts.
      function Same (Left, Right : List) return Boolean
      with Global => null;

      --  The same texts, in order, as a bounded vector of that length.
      function To_Vector (Container : List) return Aclida.Containers.String_Vectors.Vector
      with Global => null, Post => Aclida.Containers.String_Vectors.Length (To_Vector'Result) = Length (Container);

      --  The list of the texts of Items, in order.
      function To_List (Items : Aclida.Containers.String_Vectors.Vector) return List
      with Global => null, Post => Length (To_List'Result) = Aclida.Containers.String_Vectors.Length (Items);

   private

      --  The formal vector compares its elements with the equality of the stored texts (the octets), which
      --  Aclida.UTF_8_Storage provides for the formal containers.
      package Stored is new
        SPARK.Containers.Formal.Unbounded_Vectors
          (Index_Type   => Positive,
           Element_Type => Aclida.UTF_8_Storage.Stored_String,
           "="          => Aclida.UTF_8_Storage."=");

      type List is record
         Items : Stored.Vector;
      end record;

      Empty_List : constant List := (Items => Stored.Empty_Vector);

   end Text_Lists;

   ---------------------------------------------------------------------------
   --  Abstract Base Type
   ---------------------------------------------------------------------------

   --  Abstract base type for all argument kinds.
   --  Provides common interface and dispatching operations.
   type Abstract_Argument is abstract tagged private;

   --  Nullable class-wide access type — only for sites that genuinely require a
   --  "no handle yet" sentinel (lookup misses, deferred captured globals, AST
   --  -> handle resolution temporaries). The captured-handle pattern
   --  (ADR-0015, FUNC-HCAA-*) defaults to the not-null subtype below.
   type Nullable_Argument_Access is access all Abstract_Argument'Class;

   --  Default, recommended class-wide access type for polymorphic storage.
   --  All factory functions return this type. Stored handles, record fields,
   --  and validation callbacks assume non-null by default.
   subtype Argument_Access is not null Nullable_Argument_Access;

   ---------------------------------------------------------------------------
   --  Category Type — Help Organisation
   ---------------------------------------------------------------------------

   --  A category groups related arguments into a labelled section of help
   --  output (e.g., "Network Options:", "Output Options:").  The record
   --  carries the section header text (Name) and an optional Description
   --  rendered with the header.  Arguments reference long-lived aliased
   --  constants of this type via Category_Access; this prevents typos from
   --  silently creating new sections.
   --
   --  Applications declare their own long-lived aliased constants of this
   --  type (built by Make_Category, ADR-0045 A9: the texts are private UTF-8)
   --  and reference them via Category_Access:
   --
   --     My_Cat_Storage : aliased constant Args.Category_Description :=
   --       Args.Make_Category (Name        => "Network Options:",
   --                           Description => "Configure network settings");
   --     My_Cat : constant Args.Category_Access := My_Cat_Storage'Access;
   --  The two texts are a private component (ADR-0045 A9, decision O-U5b-10
   --  pattern, A-U5b-26): the record stays public and complete before
   --  Category_Access.
   package Category_Text is

      type Texts is private;

      --  Section header text (lower bound 1)
      function Name (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Name'Result'First = 1;

      --  Explanatory text (lower bound 1)
      function Description (Item : Texts) return Aclida.UTF_8.UTF_8_String
      with Post => Description'Result'First = 1;

      function Make (Name_Value, Description_Value : Aclida.UTF_8.UTF_8_String) return Texts;

   private

      type Texts is record
         Name_Text        : Aclida.UTF_8_Storage.Stored_String;
         Description_Text : Aclida.UTF_8_Storage.Stored_String;
      end record;

   end Category_Text;

   type Category_Description is record
      Texts : Category_Text.Texts;
   end record;

   --  A category with the section header Name (e.g., "Network Options:") and
   --  the optional explanatory text Description ("" = none).  Trailing colon
   --  of the header is conventional but not enforced.  Multi-line text is
   --  allowed and preserved by the help renderer.
   function Make_Category
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Category_Description;

   --  Section header text rendered by the help builder
   function Name_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String;

   --  Explanatory text rendered with the header ("" = no description)
   function Description_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String;

   --  Pointer to a long-lived Category_Description constant.  null means
   --  the argument has no category (uncategorised section in help output).
   type Category_Access is access constant Category_Description;

   ---------------------------------------------------------------------------
   --  Common Arity Constants
   ---------------------------------------------------------------------------

   --  Required single value (exactly 1) - positional arguments
   Required_Single_Arity : constant Aclida.CLI.Arity.Arity := Aclida.CLI.Arity.Exactly (1);

   --  One value per occurrence (exactly 1) - the default arity of every
   --  option factory (Create_Option).  An option's arity counts the values of
   --  ONE occurrence and never makes the option required (ADR-0029).
   --
   --  Typed Option_Arity (ADR-0031 §1): the inherited Exactly is chosen by
   --  the expected type, and the predicate (minimum >= 1) holds statically.
   --
   --  @relation(FUNC-PARSE-024)
   Single_Value_Arity : constant Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arity.Exactly (1);

   --  Optional single value (0..1)
   Optional_Single_Arity : constant Aclida.CLI.Arity.Arity := (Kind => Aclida.CLI.Arity.Zero_Or_One);

   --  Flag arity (0..0) - flags take no values
   Flag_Arity_Constant : constant Aclida.CLI.Arity.Arity := Aclida.CLI.Arity.At_Most (0);

   ---------------------------------------------------------------------------
   --  Word Capture Re-exports (FUNC-PARSE-015)
   ---------------------------------------------------------------------------

   --  The word capture modes of Aclida.CLI.Arity, re-exported so that option
   --  declarations only need this package (Word_Capture => Args.Variadic),
   --  following the occurrence-policy precedent below.
   --
   --  @relation(FUNC-PARSE-015)
   subtype Word_Capture_Mode is Aclida.CLI.Arity.Word_Capture_Mode;

   --  One occurrence of a delimited option takes exactly one word (default)
   function One_Word return Word_Capture_Mode renames Aclida.CLI.Arity.One_Word;

   --  One occurrence of a delimited option also captures the following bare
   --  words until the arity maximum is reached (fields counted)
   function Variadic return Word_Capture_Mode renames Aclida.CLI.Arity.Variadic;

   ---------------------------------------------------------------------------
   --  Option Arity Re-exports (FUNC-PARSE-024)
   ---------------------------------------------------------------------------

   --  The option arity constructors of Aclida.CLI.Arity (the primitives
   --  Option_Arity inherits), re-exported so that option declarations only
   --  need this package: Arity_In => Args.One_Plus.  The positional-only
   --  Optional, Any_Count and At_Most have no Option_Arity version.
   --
   --  @relation(FUNC-PARSE-024)
   subtype Option_Arity is Aclida.CLI.Arity.Option_Arity;

   --  Exactly N values per occurrence
   function Exactly (N : Positive) return Option_Arity renames Aclida.CLI.Arity.Exactly;

   --  At least N values per occurrence
   function At_Least (N : Positive) return Option_Arity renames Aclida.CLI.Arity.At_Least;

   --  Between Min and Max values per occurrence (Min >= 1 for an option)
   function In_Range (Min : Natural; Max : Positive) return Option_Arity renames Aclida.CLI.Arity.In_Range;

   --  One or more values per occurrence (the arity of a delimited option)
   function One_Plus return Option_Arity renames Aclida.CLI.Arity.One_Plus;

   ---------------------------------------------------------------------------
   --  Literal Parameter Types (ADR-0031, ergonomics)
   ---------------------------------------------------------------------------

   --  Display-only default text of an option or environment entity
   --  (FUNC-HELP-020).  A string literal is a Hint_Text
   --  (Default_Hint => "<title> <version>"); runtime text goes through Hint.
   --  A distinct type, so that the Default_Hint overloads are never
   --  homographs of the Default overloads of the Strings generic (T =
   --  the string type of the generic).  Unbounded storage; every operation is total.
   --
   --  @relation(FUNC-HELP-020)
   type Hint_Text is private with String_Literal => To_Hint_Text;

   --  The hint holding the literal S (any backend, any code point)
   function To_Hint_Text (S : Wide_Wide_String) return Hint_Text;

   --  The hint holding the runtime text S (UTF-8)
   function Hint (S : Aclida.UTF_8.UTF_8_String) return Hint_Text;

   --  No hint (the default of every Default_Hint parameter).  A function,
   --  not a constant: it stays overloadable next to the Value_Hint_Kind
   --  literal Aclida.CLI.Completion.No_Hint when both packages are used.
   function No_Hint return Hint_Text;

   --  True when H holds no text
   function Is_Empty (H : Hint_Text) return Boolean;

   --  The text of H ("" for No_Hint).  Not named To_String_Type: an overload
   --  taking a literal-capable type would make To_String_Type ("...")
   --  ambiguous.
   function Hint_String (H : Hint_Text) return Aclida.UTF_8.UTF_8_String;

   --  The delimiter characters of an option (FUNC-PARSE-015): the first is
   --  canonical, the others are accepted alternatives.  A string literal is
   --  a Delimiter_Set (Delimiters => ",;"); runtime text goes through
   --  Delimiters.  Unbounded storage; every operation is total.
   --
   --  @relation(FUNC-PARSE-015)
   type Delimiter_Set is private with String_Literal => To_Delimiter_Set;

   --  The set holding the characters of the literal S
   function To_Delimiter_Set (S : Wide_Wide_String) return Delimiter_Set;

   --  The set holding the characters of the runtime text S (UTF-8). A
   --  multi-octet character is one delimiter.
   function Delimiters (S : Aclida.UTF_8.UTF_8_String) return Delimiter_Set;

   --  No delimiter (the default of every Delimiters parameter)
   function No_Delimiters return Delimiter_Set;

   --  True when D holds no character
   function Is_Empty (D : Delimiter_Set) return Boolean;

   --  The characters of D ("" for No_Delimiters); see Hint_String for the
   --  name.
   function Delimiter_String (D : Delimiter_Set) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Occurrence Policy Re-exports (FUNC-PARSE-025)
   ---------------------------------------------------------------------------

   --  The occurrence policy values of Aclida.CLI.Occurrences, re-exported so
   --  that option and flag declarations only need this package:
   --
   --     Tag : constant Args.Argument_Access :=
   --       String_Args.Create_Option (Long_Name => ..., Occurrences => Args.Repeatable);
   --
   --  The literals are re-exported as renaming functions (overloadable, like
   --  the enumeration literals themselves).  They denote the same values as
   --  the core literals of Aclida.CLI.Occurrences.
   --
   --  @relation(FUNC-PARSE-025)
   subtype Occurrence_Declaration is Aclida.CLI.Occurrences.Occurrence_Declaration;

   --  No explicit policy: the root command's default policy applies
   function Root_Default return Occurrence_Declaration renames Aclida.CLI.Occurrences.Root_Default;

   --  At most one occurrence; a repeat is a usage error
   function Single return Occurrence_Declaration renames Aclida.CLI.Occurrences.Single;

   --  Each occurrence accumulates (flags: count)
   function Repeatable return Occurrence_Declaration renames Aclida.CLI.Occurrences.Repeatable;

   --  A later occurrence replaces all earlier values
   function Last_Wins return Occurrence_Declaration renames Aclida.CLI.Occurrences.Last_Wins;

   ---------------------------------------------------------------------------
   --  Common Primitives (Non-Abstract)
   ---------------------------------------------------------------------------

   --  Returns the argument name (positional) or long name (option/flag)
   function Get_Name (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Name'Result'First = 1;

   --  Returns the argument description for help text
   function Get_Description (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String;

   --  Returns True if the argument must be supplied.
   --
   --  Options: the Required declaration (FUNC-PARSE-026; set by the typed
   --  Create_Option factories or Set_Required), independent of the arity.
   --  Positional arguments and environment entities: the arity minimum is
   --  greater than 0.  Flags: False.
   --
   --  @param Argument_Instance The argument to check
   --  @return True if the argument is required
   --  @relation(FUNC-PARSE-026)
   function Is_Required (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns True if the argument accepts multiple values
   function Is_Variadic (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns the arity specification for this argument
   function Get_Arity (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Arity.Arity;

   --  Returns True if a further occurrence of the argument is legal on the
   --  command line, i.e. the argument is an option or a flag and its
   --  effective occurrence policy (declared policy resolved against
   --  Root_Default) is Repeatable or Last_Wins.  A repeatable option remains a
   --  valid completion candidate even after it has already been matched;
   --  non-repeatable arguments are excluded once used.
   --
   --  Repetition no longer derives from the arity (ADR-0029): the arity is
   --  the value count of ONE occurrence.  Positional arguments and
   --  environment entities always return False.
   --
   --  The root parameter has no default so that every caller supplies the
   --  root command's policy (Root_Command.Get_Default_Occurrence_Policy).
   --
   --  @param Argument_Instance The argument to check
   --  @param Root_Default      The root command's default occurrence policy
   --  @return True if the argument can legitimately recur on the command line
   --  @relation(FUNC-SHELL-014) @relation(FUNC-PARSE-025)
   function Is_Repeatable
     (Argument_Instance : Argument_Access; Root_Default : Aclida.CLI.Occurrences.Occurrence_Policy) return Boolean;

   ---------------------------------------------------------------------------
   --  Property Setters (for derived type initialization)
   ---------------------------------------------------------------------------

   --  Whether a name is acceptable as a stored argument name: the empty name
   --  (a short-only option) or a name with at least one character other than
   --  '-'. A name made only of dashes has no name after its prefix.
   --  @relation(FUNC-PARSE-004)
   function Is_Declarable_Name (Name : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  The name contract of every argument name, enforced at the one place
   --  that stores a name (Set_Name, llr_8_parse.5; New_Flag stores through
   --  it too). Not a precondition: a type contract, so it holds for every
   --  caller of Set_Name.
   subtype Declarable_Name is Aclida.UTF_8.UTF_8_String with Dynamic_Predicate => Is_Declarable_Name (Declarable_Name);

   --  Sets the argument name. The parameter subtype Declarable_Name refuses a
   --  name made only of dashes (human decision 2026-11-24, KI-048 P7e-2a).
   procedure Set_Name (Argument_Instance : in out Abstract_Argument'Class; Name : Declarable_Name);

   --  Whether an option may be declared with these names: an empty Long_Name
   --  needs a Short_Name; a non-empty Long_Name needs at least one character
   --  other than '-' (a long name made only of dashes has no name after its
   --  prefix). The single source of the name contract of every option factory
   --  (llr_8_parse.5).
   --  @relation(FUNC-PARSE-004)
   function Is_Declarable_Option_Name
     (Long_Name : Aclida.UTF_8.UTF_8_String; Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name) return Boolean;

   --  Sets the argument description
   procedure Set_Description
     (Argument_Instance : in out Abstract_Argument'Class; Description : Aclida.UTF_8.UTF_8_String);

   --  Sets the arity specification
   procedure Set_Arity (Argument_Instance : in out Abstract_Argument'Class; Arity_In : Aclida.CLI.Arity.Arity);

   ---------------------------------------------------------------------------
   --  Occurrence Policy (FUNC-PARSE-025) @relation(FUNC-PARSE-025)
   ---------------------------------------------------------------------------

   --  Sets the declared occurrence policy of an option or flag.
   --
   --  Root_Default (the initial value) means "no explicit policy": the root
   --  command's default occurrence policy applies at resolution time.  The
   --  typed Create_Option factories and New_Flag call this setter from their
   --  Occurrences parameter.  Positional arguments and environment entities
   --  store the value but ignore it (they are never repeated occurrences).
   --
   --  @param Argument_Instance The option or flag to configure
   --  @param Declared          The declared occurrence policy
   --  @relation(FUNC-PARSE-025)
   procedure Set_Occurrences
     (Argument_Instance : in out Abstract_Argument'Class; Declared : Aclida.CLI.Occurrences.Occurrence_Declaration);

   --  Returns the declared occurrence policy (Root_Default when none was
   --  declared explicitly).
   --
   --  @param Argument_Instance The argument to query
   --  @return The declared occurrence policy
   --  @relation(FUNC-PARSE-025)
   function Get_Declared_Occurrences
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Occurrences.Occurrence_Declaration;

   --  Returns the effective occurrence policy of the argument.
   --
   --  Options and flags: Aclida.CLI.Occurrences.Effective (declared policy,
   --  Root_Default).  Positional arguments and environment entities: Single
   --  (they have no occurrence semantics).
   --
   --  **Postconditions:**
   --    - An explicit (non-Root_Default) declaration on an option or flag is
   --      returned unchanged; otherwise options and flags resolve to
   --      Root_Default.
   --
   --  @param Argument_Instance The argument to query
   --  @param Root_Default      The root command's default occurrence policy
   --  @return The effective occurrence policy
   --  @relation(FUNC-PARSE-025)
   function Effective_Occurrences
     (Argument_Instance : Argument_Access; Root_Default : Aclida.CLI.Occurrences.Occurrence_Policy)
      return Aclida.CLI.Occurrences.Occurrence_Policy;

   ---------------------------------------------------------------------------
   --  Group Support
   ---------------------------------------------------------------------------

   --  Sets the group identifier for organizing related arguments
   procedure Set_Group_ID (Argument_Instance : in out Abstract_Argument; Group_ID : Aclida.UTF_8.UTF_8_String);

   --  Returns the group identifier (Empty_String if not grouped)
   function Get_Group_ID (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Category Support (for Help Organization)
   ---------------------------------------------------------------------------

   --  Sets the category for grouping in help output.
   --  Arguments referencing the same Category_Access (or one with the same
   --  Name) are grouped together under a single section header.
   --  Pass null to leave the argument uncategorised (default "Options:").
   --
   --  Category must point to a long-lived aliased Category_Description
   --  constant.
   --
   --  @param Argument_Instance The argument to set category for
   --  @param Category          Pointer to a Category_Description constant,
   --                           or null to clear the category.
   procedure Set_Category (Argument_Instance : in out Abstract_Argument'Class; Category : Category_Access);

   --  Returns the category reference (null if uncategorised)
   function Get_Category (Argument_Instance : access Abstract_Argument) return Category_Access;

   --  Returns True if the argument has a category set
   function Has_Category (Argument_Instance : access Abstract_Argument) return Boolean;

   ---------------------------------------------------------------------------
   --  Deprecation Support
   ---------------------------------------------------------------------------

   --  Returns True if this argument is deprecated
   function Is_Deprecated (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Returns the deprecation message (Empty_String if not deprecated)
   function Get_Deprecation_Message (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String;

   --  Marks this argument as deprecated.
   --
   --  When True, the help text and diagnostic output emit a deprecation notice.
   --  Constrained-type package constructors use this setter to initialise the
   --  Is_Deprecated field without requiring direct field access.
   --
   --  @param Argument_Instance The argument to mark as deprecated
   --  @param Value             True to enable deprecation notice
   procedure Set_Deprecated (Argument_Instance : in out Abstract_Argument'Class; Value : Boolean);

   --  Sets the deprecation message displayed when this argument is used.
   --
   --  An empty string means no message; only the generic "deprecated" notice
   --  is shown.  Set_Deprecated must also be called with True for the message
   --  to appear.
   --
   --  @param Argument_Instance The argument to update
   --  @param Message           Human-readable deprecation guidance
   procedure Set_Deprecation_Message
     (Argument_Instance : in out Abstract_Argument'Class; Message : Aclida.UTF_8.UTF_8_String);

   ---------------------------------------------------------------------------
   --  Default Hint (FUNC-HELP-020) @relation(FUNC-HELP-020)
   ---------------------------------------------------------------------------

   --  Sets the display-only default text of an option or a standalone
   --  environment entity (KI-012).  The hint is rendered as
   --  "[default: <hint>]" by help, man and Markdown, and emitted as
   --  x-aclida-default-hint in the Command IR.  It never binds a value and
   --  is never translated.  The typed factories call this setter from their
   --  Default_Hint parameter (no-default overloads only).
   --
   --  @param Argument_Instance The option or environment entity to update
   --  @param Hint              The display text, stored verbatim ("" = none)
   --  @relation(FUNC-HELP-020)
   procedure Set_Default_Hint (Argument_Instance : in out Abstract_Argument'Class; Hint : Aclida.UTF_8.UTF_8_String);

   ---------------------------------------------------------------------------
   --  Hidden Argument Support
   ---------------------------------------------------------------------------

   --  Returns True if this argument should be hidden from help text
   function Is_Hidden (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Sets whether this argument is suppressed from help text.
   --
   --  Hidden arguments are still accepted at the command line; only the help
   --  output is suppressed.  Constrained-type package constructors use this
   --  setter to initialise the Hidden field without requiring direct field
   --  access on the private record.
   --
   --  @param Argument_Instance The argument to configure
   --  @param Value             True to hide from help output
   procedure Set_Hidden (Argument_Instance : in out Abstract_Argument'Class; Value : Boolean);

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
     (Argument_Instance : in out Abstract_Argument'Class; Hint : Aclida.CLI.Completion.Value_Hint_Kind);

   --  Returns the value hint for this argument
   function Get_Value_Hint (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Completion.Value_Hint_Kind;

   --  Sets a custom completion provider callback.
   --  The provider is called during TAB-completion to generate candidates
   --  dynamically. Takes precedence over value hints when both are set.
   --
   --  @param Argument_Instance The argument to set provider for
   --  @param Provider The completion callback (null to clear)
   --  @relation(FUNC-SHELL-006)
   procedure Set_Completion_Provider
     (Argument_Instance : in out Abstract_Argument'Class; Provider : Aclida.CLI.Completion.Completion_Provider_Access);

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
   procedure Set_Env_Name (Argument_Instance : in out Abstract_Argument'Class; Name : Aclida.UTF_8.UTF_8_String);

   --  Return the environment variable name stored on this argument.
   --
   --  Returns Empty_String if no name has been set (neither explicit nor
   --  derived).  Use Aclida.CLI.Environment.Resolve_Effective_Name to
   --  obtain the name that should actually be consulted at parse time.
   --
   --  @param Argument_Instance The argument to query.
   --  @return The stored env name, or Empty_String if none.
   --  @relation(FUNC-SHELL-002-B)
   function Get_Env_Name (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String;

   --  Return True if the env name was set explicitly via Set_Env_Name.
   --
   --  When False, the framework may derive a name from the argument's long
   --  name and the application prefix.  When True, the explicit name takes
   --  precedence and derivation is skipped.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if Env_Name was set by the application.
   --  @relation(FUNC-SHELL-002-B)
   function Is_Env_Explicit (Argument_Instance : access Abstract_Argument) return Boolean;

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
   procedure Set_Sensitive (Argument_Instance : in out Abstract_Argument'Class; Sensitive : Boolean);

   --  Return True if this argument's value must be redacted.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if value redaction is required.
   --  @relation(FUNC-SHELL-002-G)
   function Is_Sensitive (Argument_Instance : access Abstract_Argument) return Boolean;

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
   procedure Set_Allow_Empty_Env (Argument_Instance : in out Abstract_Argument'Class; Allow : Boolean);

   --  Return True if an empty environment variable value is accepted.
   --
   --  @param Argument_Instance The argument to query.
   --  @return True if empty env var is treated as a valid value.
   --  @relation(FUNC-SHELL-002-F)
   function Has_Allow_Empty_Env (Argument_Instance : access Abstract_Argument) return Boolean;

   --  Class-wide overload accepting Abstract_Argument'Class by reference.
   --  Useful when callers hold a value (not an access) of a descendant type
   --  and converting to access would require unsafe attribute use.
   --  @relation(FUNC-SHELL-002-F)
   function Has_Allow_Empty_Env (Argument_Instance : Abstract_Argument'Class) return Boolean;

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
     (Argument_Instance : in out Abstract_Argument'Class; Source : Aclida.CLI.Value_Source.Value_Source);

   --  Return the source from which this argument's value was resolved.
   --
   --  Returns Value_Source.Unset when no value has been bound yet.
   --
   --  @param Argument_Instance The argument to query.
   --  @return The current value source.
   --  @relation(FUNC-SHELL-002-C)
   function Get_Value_Source (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Value_Source.Value_Source;

   use type Aclida.CLI.Value_Source.Value_Source;
   use type Aclida.CLI.Value_State.Value_State;

   --  Record the state of the counted command-line occurrence (ADR-0043 D1).
   --  Called by the parser's binding phase once per occurrence, after the
   --  occurrence is bound; Reset clears it.
   --
   --  @param Argument_Instance The argument to update.
   --  @param New_State        The occurrence state.
   --  @relation(llr_4_handler_captured_arg_access.6)
   procedure Set_Value_State
     (Argument_Instance : in out Abstract_Argument'Class; New_State : Aclida.CLI.Value_State.Value_State);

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

   --  Returns True if the argument has received at least one value.
   --
   --  For the captured-handle pattern, this is the primary predicate used
   --  by handler code to determine whether a positional argument, option,
   --  or flag was supplied on the command line (FUNC-HCAA-002, FUNC-HCAA-003).
   --  @relation(FUNC-HCAA-002)
   function Is_Set (Argument_Instance : access Abstract_Argument) return Boolean is abstract;

   --  Return the state of the counted command-line occurrence held by an
   --  option or positional (ADR-0043 D1, D15).  Absent when no command-line
   --  occurrence counted; the last occurrence under Last_Wins, the first
   --  under Repeatable.  Bare is possible for an option with no value token,
   --  whether or not it declares implicit values.
   --
   --  The postconditions tie the state to the value source (D11, D12):
   --    * a counted occurrence stamps Source = CLI;
   --    * a bound CLI value implies a counted occurrence;
   --    * an uncounted handle with a bound value took it from a lower source.
   --
   --  @param Argument_Instance The argument to query.
   --  @return The occurrence state.
   --  @relation(llr_4_handler_captured_arg_access.6)
   function State (Argument_Instance : Argument_Access) return Aclida.CLI.Value_State.Value_State
   with
     Post =>
       (if State'Result /= Aclida.CLI.Value_State.Absent
        then Get_Value_Source (Argument_Instance) = Aclida.CLI.Value_Source.CLI)
       and then (if Is_Set (Argument_Instance)
                   and then Get_Value_Source (Argument_Instance) = Aclida.CLI.Value_Source.CLI
                 then State'Result /= Aclida.CLI.Value_State.Absent)
       and then (if State'Result = Aclida.CLI.Value_State.Absent and then Is_Set (Argument_Instance)
                 then
                   Get_Value_Source (Argument_Instance)
                   in Aclida.CLI.Value_Source.Environment
                    | Aclida.CLI.Value_Source.Configuration_Provider
                    | Aclida.CLI.Value_Source.Default);

   --  True when the typed accessors (Has_Value, Value_Count, Get_Value,
   --  Get_Values, Has_Typed_Value) may read the declared default (ADR-0043 D16h).
   --  The declared default applies only while no command-line occurrence is
   --  counted (State = Absent), so an absent option keeps its default (KI-009).
   --  A counted occurrence, bare included, binds what it binds and never the
   --  default, as clap does: a default applies to an absent argument only.
   --  Get_Default_Value* and Default_Count are unaffected: they report the
   --  declaration whatever the state.
   --
   --  @param Argument_Instance The argument of a typed accessor.
   --  @return True when no command-line occurrence is counted.
   --  @relation(FUNC-CS-004)
   function Uses_Declared_Default (Argument_Instance : Argument_Access) return Boolean;

   --  Converts and stores a value from string input (conversion handled by
   --  type). On success the value is stored and Outcome is Ok; on failure
   --  Argument_Instance is unchanged and Outcome carries the translated
   --  diagnostic (ADR-0041). Conversion never raises for caller data. Value is well-formed UTF-8
   --  text (ADR-0045) of at most Aclida.Conversion.MAX_INPUT_LENGTH octets, the bound the argv
   --  ingress guarantees on repaired text (decision A-U5b-1); no body checks the length.
   procedure Add_Value_From_String
     (Argument_Instance : in out Abstract_Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   is abstract
   with Pre'Class => Value'Length <= Aclida.Conversion.MAX_INPUT_LENGTH;

   --  Framework ingress hook, not meant for clients: stores a value read from the
   --  command line or the environment, with Raw, the raw value it was read as (ADR-0045 section 4,
   --  decision A5 of the U3 lot: the octets received). Value is the text the argument stores; it can be a
   --  translation of the received octets (an alias such as yes or 1 is stored as its canonical text, true),
   --  so Raw and Value may differ. Value is well-formed UTF-8 text of at most
   --  Aclida.Conversion.MAX_INPUT_LENGTH octets (decision A-U5b-1). The default forwards to
   --  Add_Value_From_String and ignores Raw (no raw storage); the
   --  constrained-string arguments and the typed kinds override it to keep the raw copy.
   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Abstract_Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   with
     Pre'Class =>
       Value'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
       and then (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
                 then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);

   --  Resets the argument to its initial state (clears values)
   procedure Reset (Argument_Instance : in out Abstract_Argument) is abstract;

   --  Runs the argument's validators (built-in and user) and returns the
   --  outcome: the validation result, and whether a user validator raised.
   --  The typed families override it; the base overrides have no validator.
   --
   --  A user validator that raises is caught at the validator dispatch
   --  boundary (ADR-0042 § 3, layer 8): the result is a failure carrying the
   --  exception name and message, and the outcome is Callback_Raised.  Clients
   --  call Validate, which records the outcome; they do not call this
   --  procedure to read or set the outcome.  @relation(llr_9_val.33)
   procedure Check_Validators
     (Argument_Instance : access Abstract_Argument;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   is abstract
   with Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Validates the argument's current state and reports the outcome through
   --  Aclida.CLI.Types.Validation_Result instead of raising (CONOPS §7.1: no
   --  exception as control flow).  It records the outcome of the call on the
   --  argument (see Last_Validator_Outcome).  A user validator that raises is
   --  a failure result, reported by the run as callback-error, not as a
   --  validation failure (ADR-0042 § 3, llr_9_val.33).
   --
   --  Side_Effects: the call records the outcome on the argument, and it runs
   --  user validators; SPARK code calls it only as the right-hand side of an
   --  assignment.
   function Validate (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Types.Validation_Result
   with Side_Effects, Global => (In_Out => Aclida.CLI.User_Code.World);

   --  The outcome of the last Validate call on the argument: Ok when no
   --  validator raised (also before any call), Callback_Raised with the
   --  exception name and message otherwise.  @relation(llr_9_val.33)
   function Last_Validator_Outcome
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Callback_Outcome.Outcome
   with Global => null;

   ---------------------------------------------------------------------------
   --  Value Acceptance (Dispatching)
   ---------------------------------------------------------------------------

   --  Returns the rejection message for Value when this argument's closed set
   --  of allowed values does not accept it, or Empty_String when Value is
   --  acceptable.  The parser consults this dispatching query BEFORE
   --  Add_Value_From_String, so an argument with a closed value set (for
   --  example the registry-aware shell selector) rejects a value through the
   --  standard invalid-value diagnostic WITHOUT raising an exception
   --  (CONOPS §7.1: no exception as control flow).  The BASE implementation
   --  accepts every value.
   --
   --  Contract: Rejection_Message (Arg, Value) = Empty_String exactly when
   --  Add_Value_From_String (Arg, Value) accepts Value, so the caller may
   --  rely on the empty result and call Add_Value_From_String safely.  (A
   --  `Pre` on the overriding Add_Value_From_String cannot express this: an
   --  override may not strengthen the inherited precondition.)
   --
   --  @param Argument_Instance The argument to query
   --  @param Value             The candidate value
   --  @return The invalid-value message, or Empty_String when accepted
   --  @relation(FUNC-DIAG-008)
   function Rejection_Message
     (Argument_Instance : Abstract_Argument; Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is ("");

   ---------------------------------------------------------------------------
   --  Help Generation Primitives (Dispatching)
   ---------------------------------------------------------------------------

   --  Returns a description of allowed values for this argument type.
   --  Examples: "[1..100]", "yes|no", "<file>", "[integer]"
   function Get_Allowed_Values_Description (Argument_Instance : Abstract_Argument) return Aclida.UTF_8.UTF_8_String;

   --  One allowed value together with its optional help description, for the
   --  detailed --help rendering of constrained enumeration entities.
   --  @relation(FUNC-CE-002)
   --  The texts are private UTF-8 (ADR-0045 A9), in the nested package
   --  Value_Texts (as Option_Values): the vector instances below need the
   --  complete type.
   package Value_Texts is

      type Allowed_Value_Detail is private;

      --  Label: user-facing label for the value (Representation_Of for enums).
      --  Description: optional per-value help text ("" = no text).
      function Make_Allowed_Value_Detail
        (Label : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Allowed_Value_Detail;

      function Label_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String;

      function Description_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String;

      type Enumeration_Value_Info is private;

      --  Value: the input spelling (Representation_Of), as the help shows it.
      --  Image: the Ada literal image (T'Image, e.g. "JSON").
      --  Aliases: the aliases registered for the value (lower case, as stored).
      --  Description: the per-value help text ("" = none).
      function Make_Enumeration_Value_Info
        (Value       : Aclida.UTF_8.UTF_8_String;
         Image       : Aclida.UTF_8.UTF_8_String;
         Aliases     : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (0);
         Description : Aclida.UTF_8.UTF_8_String := "") return Enumeration_Value_Info;

      function Value_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String;

      function Image_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String;

      function Aliases_Of (Info : Enumeration_Value_Info) return Aclida.Containers.String_Vectors.Vector;

      function Description_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String;

      --  Equality of the texts and the aliases (the element equality of the
      --  vector instances)
      function Same_Allowed_Value_Detail (Left, Right : Allowed_Value_Detail) return Boolean;

      function Same_Enumeration_Value_Info (Left, Right : Enumeration_Value_Info) return Boolean;

   private

      type Allowed_Value_Detail is record
         Label       : Aclida.UTF_8_Storage.Stored_String;
         Description : Aclida.UTF_8_Storage.Stored_String;
      end record;

      type Enumeration_Value_Info is record
         Value       : Aclida.UTF_8_Storage.Stored_String;
         Image       : Aclida.UTF_8_Storage.Stored_String;
         Aliases     : Text_Lists.List;
         Description : Aclida.UTF_8_Storage.Stored_String;
      end record;

   end Value_Texts;

   subtype Allowed_Value_Detail is Value_Texts.Allowed_Value_Detail;

   function Make_Allowed_Value_Detail
     (Label : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Allowed_Value_Detail
   is (Value_Texts.Make_Allowed_Value_Detail (Label, Description));

   function Label_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String
   is (Value_Texts.Label_Of (Detail));

   function Description_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String
   is (Value_Texts.Description_Of (Detail));

   --  Vector of (label, description) pairs carrying per-value help text.
   --  @relation(FUNC-CE-002)
   package Allowed_Value_Detail_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Allowed_Value_Detail,
        "="          => Value_Texts.Same_Allowed_Value_Detail);

   subtype Allowed_Value_Details is Allowed_Value_Detail_Vectors.Vector;

   --  Returns a structured (label, description) list for entities whose allowed
   --  values carry per-value help text (constrained enumerations with at least
   --  one registered description).  The BASE implementation returns an EMPTY
   --  vector; every non-enum argument type inherits that empty default, so the
   --  help renderer falls back to the single-line Get_Allowed_Values_Description
   --  form.  Enum entity types override this to return one entry per allowed
   --  value, in declaration order, using Representation_Of as the label.
   --  @relation(FUNC-CE-002)
   function Get_Allowed_Values_Detailed (Argument_Instance : Abstract_Argument) return Allowed_Value_Details;

   ---------------------------------------------------------------------------
   --  Typed-Value Introspection (ADR-0033 §5)
   ---------------------------------------------------------------------------

   --  The value family of an entity: Kind_Untyped for a plain argument or
   --  option (no constrained type), Kind_Flag for a flag, then one kind per
   --  constrained-type generic (Kind_Text: Constrained.Strings; Kind_Boolean
   --  and Kind_Boolean_Presence: Constrained.Booleans).
   --  @relation(FUNC-HELP-007)
   type Value_Type_Kind is
     (Kind_Untyped,
      Kind_Flag,
      Kind_Integer,
      Kind_Modular,
      Kind_Float,
      Kind_Fixed_Point,
      Kind_Enumeration,
      Kind_Text,
      Kind_Boolean,
      Kind_Boolean_Presence);

   --  One value of a constrained enumeration.
   subtype Enumeration_Value_Info is Value_Texts.Enumeration_Value_Info;

   function Make_Enumeration_Value_Info
     (Value       : Aclida.UTF_8.UTF_8_String;
      Image       : Aclida.UTF_8.UTF_8_String;
      Aliases     : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (0);
      Description : Aclida.UTF_8.UTF_8_String := "") return Enumeration_Value_Info
   is (Value_Texts.Make_Enumeration_Value_Info (Value, Image, Aliases, Description));

   function Value_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String
   is (Value_Texts.Value_Of (Info));

   function Image_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String
   is (Value_Texts.Image_Of (Info));

   function Aliases_Of (Info : Enumeration_Value_Info) return Aclida.Containers.String_Vectors.Vector
   is (Value_Texts.Aliases_Of (Info));

   function Description_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String
   is (Value_Texts.Description_Of (Info));

   package Enumeration_Value_Info_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Enumeration_Value_Info,
        "="          => Value_Texts.Same_Enumeration_Value_Info);

   --  The facts of a typed value (ADR-0033 §5).  Only the members of the
   --  entity's Kind are meaningful; the others keep their defaults.
   --  Numeric images are in the decimal form the help prints ("[lo .. hi]").
   --  @relation(FUNC-HELP-007)
   --  The texts of Type_Info (ADR-0045 A9): a private component, read with
   --  Type_Info_Text.Text and written with Type_Info_Text.Set_Text.
   package Type_Info_Text is

      type Texts is private;

      --  Every text member of Type_Info
      type Field is (Minimum, Maximum, Modulus, Delta_Image, Charset, Forbidden_Charset, Prefix, Suffix, Contains);

      --  All members empty
      Empty_Texts : constant Texts;

      --  The text of Name ("" when not set); lower bound 1
      function Text (Item : Texts; Name : Field) return Aclida.UTF_8.UTF_8_String
      with Post => Text'Result'First = 1;

      procedure Set_Text (Item : in out Texts; Name : Field; Value : Aclida.UTF_8.UTF_8_String);

      --  The texts with the given members ("" for the others), for aggregates
      function Make
        (Min_Text, Max_Text, Modulus_Text, Delta_Text : Aclida.UTF_8.UTF_8_String := "";
         Charset_Text, Forbidden_Charset_Text         : Aclida.UTF_8.UTF_8_String := "";
         Prefix_Text, Suffix_Text, Contains_Text      : Aclida.UTF_8.UTF_8_String := "") return Texts;

   private

      type Texts is array (Field) of Aclida.UTF_8_Storage.Stored_String;

      Empty_Texts : constant Texts := [others => Aclida.UTF_8_Storage.To_Stored ("")];

   end Type_Info_Text;

   type Type_Info is record
      Kind : Value_Type_Kind := Kind_Untyped;

      --  The UTF-8 texts: the bounds (Minimum, Maximum), Modulus, Delta_Image
      --  and the string constraints (Charset, Forbidden_Charset, Prefix,
      --  Suffix, Contains)
      Texts : Type_Info_Text.Texts := Type_Info_Text.Empty_Texts;

      --  Float: T'Digits, at least 1 (1 for the other kinds, not emitted).
      Float_Digits : Positive := 1;

      --  Integer, Modular: the value accepts radix literals (0x.., 0b..,
      --  16#..#).
      Accepts_Radix : Boolean := False;

      --  Enumeration: every value, in declaration order.
      Values : Enumeration_Value_Info_Vectors.Vector := Enumeration_Value_Info_Vectors.Empty_Vector;

      --  Enumeration, Boolean: the input is matched case-insensitively.
      Case_Insensitive : Boolean := False;

      --  Text: the built-in string constraints (Constrained.Strings).
      Has_Min_Length        : Boolean := False;
      Min_Length            : Natural := 0;
      Has_Max_Length        : Boolean := False;
      Max_Length            : Natural := 0;
      Non_Empty             : Boolean := False;
      Has_Charset           : Boolean := False;
      Has_Forbidden_Charset : Boolean := False;
      Has_Prefix            : Boolean := False;
      Has_Suffix            : Boolean := False;
      Has_Contains          : Boolean := False;
      Has_Allowed_Values    : Boolean := False;
      Allowed_Values        : Text_Lists.List := Text_Lists.Empty_List;
      Has_Forbidden_Values  : Boolean := False;
      Forbidden_Values      : Text_Lists.List := Text_Lists.Empty_List;

      --  Boolean: the alias groups accepted besides true/false.
      Yes_No_Form  : Boolean := False;
      Numeric_Form : Boolean := False;
      On_Off_Form  : Boolean := False;

      --  Boolean_Presence: the value a present variable means.
      Presence_Means : Boolean := False;

      --  Every constrained kind: the custom validators (they have no
      --  identity in the API, only a count) and the type-level validator.
      Validator_Count    : Natural := 0;
      Has_Type_Validator : Boolean := False;
   end record;

   --  The typed-value facts of this entity.  The BASE implementation
   --  returns Kind => Kind_Untyped (every other member at its default); a
   --  flag returns Kind_Flag; each constrained-type generic overrides it
   --  for its Argument, Option and Environment_Variable types.  No
   --  behaviour change: a read-only view of the registered constraints.
   --  @relation(FUNC-HELP-007)
   function Get_Type_Info (Argument_Instance : Abstract_Argument) return Type_Info;

   --  The values the completion engine offers for this argument when it has
   --  neither a completion provider nor a value hint: its declared list of
   --  allowed values, in declaration order.  The BASE implementation returns
   --  an EMPTY vector; constrained strings override it with their
   --  Allow_Values list.
   --  @relation(FUNC-SHELL-019)
   function Get_Completion_Values
     (Argument_Instance : Abstract_Argument) return Aclida.Containers.String_Vectors.Vector;

   --  The values the argument accepts, aliases included, for the
   --  diagnostics (highlights and suggestions of a rejected value).  The
   --  BASE implementation returns Get_Completion_Values; enumeration and
   --  boolean entities add their aliases.  @relation(FUNC-DIAG-008)
   function Get_Accepted_Values (Argument_Instance : Abstract_Argument) return Aclida.Containers.String_Vectors.Vector;

   --  Returns the default value as a string for help display.
   function Get_Default_Value_As_String (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String
   is ("");

   --  Returns the number of declared default values for this argument.
   --
   --  This read-only accessor lets the resolution pipeline copy declared
   --  defaults into the value chain (Default precedence slot, FUNC-SHELL-002-C
   --  position 4) through the public API, without reaching into the private
   --  per-type Default_Values storage.  The base value is 0 (no defaults);
   --  constrained types override it to report their stored default count.
   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   function Default_Count (Argument_Instance : access Abstract_Argument) return Natural
   is (0);

   --  Returns the Index-th declared default value rendered as UTF-8 text, so
   --  it re-enters the standard Add_Value_From_String coercion path.
   --
   --  Defaults are 1-based and ordered as declared.  The base value is the
   --  empty string; constrained types override it to render their stored
   --  defaults.
   --
   --  **Preconditions:**
   --    - Index <= Default_Count (Argument_Instance)
   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003)
   function Get_Default_Value
     (Argument_Instance : access Abstract_Argument; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is ("")
   with Pre'Class => Index <= Default_Count (Argument_Instance);

   ---------------------------------------------------------------------------
   --  Concrete Argument Type (Positional Arguments)
   ---------------------------------------------------------------------------

   --  Concrete type for positional arguments with string value storage.
   type Argument is new Abstract_Argument with private;

   --  Keeps the raw octets of a value read from the command line or the environment.
   overriding
   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   with Post => Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome);

   ---------------------------------------------------------------------------
   --  Concrete Option Type (Named Options)
   ---------------------------------------------------------------------------

   --  Concrete type for named options (--long-name / -s).
   type Option is new Argument with private;

   --  Declares whether the option must be supplied (FUNC-PARSE-026).
   --
   --  A required option is satisfied by a value from the command line, the
   --  environment or a value provider; its declared default does NOT satisfy
   --  it.  The requirement is independent of the per-occurrence arity (whose
   --  minimum is always >= 1 for options).  Is_Required returns this
   --  declaration for options.  The typed Create_Option factories call this
   --  setter from their Required parameter.
   --
   --  @param Argument_Instance The option to configure
   --  @param Required          True to make the option mandatory
   --  @relation(FUNC-PARSE-026)
   procedure Set_Required (Argument_Instance : in out Option'Class; Required : Boolean);

   ---------------------------------------------------------------------------
   --  Option Value Surface (ADR-0031)
   ---------------------------------------------------------------------------
   --  Declared facts read by the parser, the binder, help, the Command IR and
   --  completion (none of them re-derives these facts from the arity).
   --  Getters return the neutral value ("" / One_Word / 0 / False) for
   --  arguments that are not options.

   --  Returns the number of implicit values of the option itself (the same
   --  answer as for its access, without the access).
   --  @relation(FUNC-PARSE-029)
   function Implicit_Count (Argument_Instance : Option'Class) return Natural;

   --  Sets the declared delimiter set of an option (FUNC-PARSE-015).  The
   --  first character is canonical, the others are alternatives; the order
   --  is kept.  Called by the typed factories from their Delimiters
   --  parameter.
   --
   --  @param Argument_Instance The option to update
   --  @param Delimiters        The delimiter characters ("" = none)
   --  @relation(FUNC-PARSE-015)
   --  An option that holds several implicit values keeps a delimiter: they
   --  are joined by the canonical delimiter (A-U5c-13).
   procedure Set_Delimiters (Argument_Instance : in out Option'Class; Delimiters : Aclida.UTF_8.UTF_8_String)
   with Pre => Delimiters'Length > 0 or else Implicit_Count (Argument_Instance) <= 1;

   --  Returns the declared delimiter set, canonical first ("" when none or
   --  not an option).
   --  @relation(FUNC-PARSE-015)
   function Get_Delimiters (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   --  Returns True when the option declares at least one delimiter
   --  (Length (Get_Delimiters) > 0).
   --  @relation(FUNC-PARSE-015)
   function Has_Delimiters (Argument_Instance : Argument_Access) return Boolean;

   --  Same answer for the option itself: the precondition of
   --  Set_Optional_Value takes the option by reference, not as an access.
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029)
   function Has_Delimiters (Argument_Instance : Option'Class) return Boolean;

   --  Returns the canonical delimiter: the first code point of the declared
   --  set.  Used to join values (surplus hint, x-aclida-implicit-value).
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-023)
   function Canonical_Delimiter (Argument_Instance : Argument_Access) return Character_Type
   with Pre => Has_Delimiters (Argument_Instance);

   --  Sets how many words one occurrence of a delimited option takes
   --  (FUNC-PARSE-015).  Called by the typed Create_Option factories.
   --
   --  @param Argument_Instance The option to update
   --  @param Mode              One_Word (default) or Variadic
   --  @relation(FUNC-PARSE-015)
   procedure Set_Word_Capture (Argument_Instance : in out Option'Class; Mode : Aclida.CLI.Arity.Word_Capture_Mode);

   --  Returns the declared word capture mode (One_Word by default and for
   --  non-options).
   --  @relation(FUNC-PARSE-015)
   function Get_Word_Capture (Argument_Instance : Argument_Access) return Aclida.CLI.Arity.Word_Capture_Mode;

   --  Makes the option an optional-value option and sets its implicit values,
   --  rendered as text in declaration order (FUNC-PARSE-029, ADR-0043 D16a).
   --  The empty vector is legal: the option then takes its value only attached,
   --  and a bare occurrence binds nothing.  Called by the typed
   --  Create_Optional_Value_Option factories only.  Several values are joined
   --  by the canonical delimiter, so they need a declared delimiter.
   --
   --  @param Argument_Instance The option to update
   --  @param Values            The implicit values as text ([] for none)
   --  @relation(FUNC-PARSE-029)
   procedure Set_Optional_Value
     (Argument_Instance : in out Option'Class; Values : Aclida.Containers.String_Vectors.Vector)
   with
     Pre =>
       Natural (Aclida.Containers.String_Vectors.Length (Values)) < Positive'Last
       and then (Aclida.Containers.String_Vectors.Length (Values) <= 1 or else Has_Delimiters (Argument_Instance));

   --  Returns True for an optional-value option, whatever its number of
   --  implicit values (only an attached value is a value; a bare occurrence
   --  binds the implicit values, if any).  Stored, not derived from the
   --  implicit count (ADR-0043 D16a).
   --  @relation(FUNC-PARSE-029)
   function Is_Optional_Value (Argument_Instance : Argument_Access) return Boolean;

   --  Returns the number of implicit values (0 when not an optional-value
   --  option).
   --  @relation(FUNC-PARSE-029)
   function Implicit_Count (Argument_Instance : Argument_Access) return Natural;

   --  Returns the Index-th implicit value as text (1-based, declaration
   --  order).  It re-enters the standard Add_Value_From_String path.
   --  @relation(FUNC-PARSE-029)
   function Get_Implicit_Value (Argument_Instance : Argument_Access; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Index <= Implicit_Count (Argument_Instance), Post => Get_Implicit_Value'Result'First = 1;

   --  Returns the implicit values joined with the canonical delimiter (one
   --  value: its text; none: "").  This is the attached spelling that would
   --  bind the same values ("a,b" for --tags=a,b).
   --  @relation(FUNC-PARSE-029, REQ-IRJSON-018)
   function Get_Implicit_Value_As_String (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   --  Returns the display-only default text ("" when none).
   --  @relation(FUNC-HELP-020)
   function Get_Default_Hint (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   --  Returns the default text to display: every declared default joined by
   --  ", " in declaration order (several values) or Get_Default_Value_As_String
   --  (one value), when non-empty, else Get_Default_Hint.  The single display
   --  source for help, legacy help and the environment-entity feed.
   --  @relation(FUNC-HELP-020) @relation(FUNC-HELP-007)
   function Get_Default_Display (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   --  Returns True when one occurrence of the option captures the following
   --  bare words: an option whose arity maximum is > 1, which is not an
   --  optional-value option, and which either declares no delimiter or is
   --  Variadic.  Feeds Option_Def.Is_Variadic of the parser.
   --
   --  **Postconditions:**
   --    - Result = Is_Option and then Is_Variadic and then not
   --      Is_Optional_Value and then (not Has_Delimiters or else
   --      Get_Word_Capture = Variadic)
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029)
   function Captures_Following_Words (Argument_Instance : Argument_Access) return Boolean;

   --  Splits one raw value word on the declared delimiters
   --  (Aclida.CLI.Arity.Split_Delimited).  Without delimiters the result is
   --  [Raw]; "" gives [""] (FUNC-PARSE-030).  Empty fields are kept.  Used
   --  for every source: command line, environment, providers.
   --
   --  @param Argument_Instance The option the value belongs to
   --  @param Raw               The raw value word
   --  @return The fields, at least one
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030, FUNC-SHELL-002-H, FUNC-SHELL-003-F)
   function Split_Option_Value
     (Argument_Instance : Argument_Access; Raw : Aclida.UTF_8.UTF_8_String)
      return Aclida.Containers.String_Vectors.Vector
   with Post => not Aclida.Containers.String_Vectors.Is_Empty (Split_Option_Value'Result);

   --  Returns True when the declared value surface of the argument is
   --  consistent: delimiters imply an arity maximum > 1; Variadic implies
   --  delimiters; for an optional-value option, a maximum > 1 implies
   --  delimiters and a non-empty implicit list satisfies the arity (an empty
   --  one is legal, ADR-0043 D16a); a required
   --  option has no default hint.  Always True for non-options except the
   --  hint rule.  Used by the Add_Option precondition, because Set_Arity /
   --  Set_Required remain public and can break a factory-checked
   --  declaration afterwards.
   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029, FUNC-HELP-020)
   function Has_Consistent_Value_Surface (Argument_Instance : Argument_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Concrete Flag Type (Boolean Flags)
   ---------------------------------------------------------------------------

   --  Concrete type for boolean flags (--verbose / -v / --no-verbose).
   type Flag is new Abstract_Argument with private;
   type Flag_Access is access all Flag;

   --  State of a flag (ADR-0043 D9): Given when a counted occurrence set the
   --  flag, in either spelling (--x or --no-x); Absent otherwise.  Only
   --  Absent and Given occur for a flag.
   --
   --  @param Flag_Instance The flag to query.
   --  @return The occurrence state.
   --  @relation(llr_4_handler_captured_arg_access.6)
   function State (Flag_Instance : Flag_Access) return Aclida.CLI.Value_State.Value_State
   with Post => State'Result in Aclida.CLI.Value_State.Absent | Aclida.CLI.Value_State.Given;

   --  Creates a new boolean flag and returns a capturable handle.
   --
   --  The returned Flag_Access MUST be captured by the caller and retained
   --  for use inside the command handler body.  The handler reads the flag
   --  state by calling Is_Set on that captured handle rather than looking up
   --  the flag by name through the execution context (see ADR-0015,
   --  FUNC-HCAA-001, FUNC-HCAA-003, FUNC-HCAA-005).
   --
   --  At least one of Long_Name or Short_Name must be non-empty / non-NUL, and
   --  a Long_Name made only of dashes is refused (see Is_Declarable_Option_Name).
   --
   --  **Usage Example:**
   --
   --     Verbose_Flag : constant Flag_Access :=
   --       New_Flag (Long_Name => To_String_Type ("verbose"), ...);
   --     ...
   --     --  Inside the handler:
   --     if Verbose_Flag.Is_Set then
   --        Put_Line ("Verbose mode enabled.");
   --     end if;
   --
   --  See also: libs/cli/examples/advanced_parsing/
   --
   --  @param Long_Name           Long flag name (e.g., "verbose")
   --  @param Short_Name          Short flag character (e.g., 'v'); NUL if none
   --  @param Description         Help text description
   --  @param Default_Value       Initial boolean state when flag is absent
   --  @param Is_Deprecated       True if flag is deprecated
   --  @param Deprecation_Message Message shown when deprecated
   --  @param Group_ID            Mutual-exclusion group identifier
   --  @param Category            Help grouping category (Category_Access;
   --                             null means uncategorised).
   --  @param No_Negation         If True, suppress the automatic --no-X form
   --  @param Hide_Default_Value  If True, omit default from help text
   --  @param Hidden              If True, suppress from help output
   --  @param Inheritable         If True, visible in subcommand "Inherited Options"
   --                             and in scope for occurrences typed below the
   --                             declaring command (FUNC-PARSE-027)
   --  @param Occurrences         Occurrence policy (Root_Default = the root
   --                             command's default policy, Single unless
   --                             changed).  Repeatable counts occurrences
   --                             (-vvv = 3); Last_Wins lets the last spelling
   --                             (--x / --no-x) decide.
   --  @return Capturable Flag_Access handle; retain for handler use
   --  @relation(FUNC-HCAA-001) @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-010)
   function New_Flag
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Default_Value       : Boolean := False;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
      Group_ID            : Aclida.UTF_8.UTF_8_String := "";
      Category            : Category_Access := null;
      No_Negation         : Boolean := False;
      Hide_Default_Value  : Boolean := False;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default)
      return Flag_Access
   with
     Pre =>
       (Is_Declarable_Option_Name (Long_Name, Short_Name)
        or else raise Ada.Assertions.Assertion_Error
                  with "New_Flag: an option needs a non-dash name (give Long_Name or Short_Name)");

   ---------------------------------------------------------------------------
   --  Standalone Environment Variable Type
   ---------------------------------------------------------------------------

   --  Abstract root type for standalone environment variable entities.
   --
   --  Carries a distinct tag enabling the binding phase and help builder to
   --  dispatch on Environment_Variable'Class without marker inspection.
   --  All env-relevant metadata (Env_Name stored via Set_Env_Name with
   --  Env_Is_Explicit => True, Sensitive, Allow_Empty_Env, Arity, Group_ID,
   --  Category, Hidden, Description) is inherited from Abstract_Argument.
   --  No new fields are introduced at this level.
   --
   --  Get_Name returns the env var name.  The entity is never matched against
   --  command-line tokens; it has no CLI short or long name.
   --
   --  Concrete per-family subtypes:
   --    Integer_Environment_Variable     (Aclida.CLI.Types.Constrained.Integers)
   --    Float_Environment_Variable       (Aclida.CLI.Types.Constrained.Floats)
   --    Fixed_Point_Environment_Variable (Aclida.CLI.Types.Constrained.Fixed_Point)
   --    Modular_Environment_Variable     (Aclida.CLI.Types.Constrained.Modular)
   --    Enumeration_Environment_Variable (Aclida.CLI.Types.Constrained.Enumerations)
   --    String_Environment_Variable      (Aclida.CLI.Types.Constrained.Strings)
   --  @relation(FUNC-ENV-002)
   type Environment_Variable is abstract new Abstract_Argument with private;

   ---------------------------------------------------------------------------
   --  Value Accessors for Argument/Option
   ---------------------------------------------------------------------------

   --  Returns the first (or only) string value from a captured handle.
   --
   --  This is the string-layer accessor for the captured-handle pattern
   --  (FUNC-HCAA-002).  Call Is_Set (or the typed package's Has_Value) before
   --  calling Get_Value to confirm that a value was provided.  For
   --  constrained typed access (integers, floats, enumerations, modular,
   --  fixed-point) prefer the Has_Value / Get_Value pair in the corresponding
   --  Aclida.CLI.Types.Constrained.* package instead.
   --
   --  @param Argument_Instance Captured Argument_Access handle
   --  @return First parsed string value (empty string if none)
   --  @relation(FUNC-HCAA-002)
   function Get_Value (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Value'Result'First = 1;

   --  Returns all values as a vector (for variadic arguments/options).
   --
   --  @param Argument_Instance Captured Argument_Access handle
   --  @return All parsed string values in order
   --  @relation(FUNC-HCAA-002)
   function Get_Values (Argument_Instance : Argument_Access) return Aclida.Containers.String_Vectors.Vector;

   --  Returns the raw value of the first value, the value Get_Value returns (same selection rule: the first stored
   --  value, else the declared default when the argument takes it). For a value received from the ingress, the raw
   --  value is the octets received (ADR-0045 section 4). For a value that is not from the ingress (a default, a
   --  provider value), it is the UTF-8 of the text Get_Value renders, byte for byte. Empty when there is no value.
   --  A typed handle (integers, enumerations, ...) returns the same raw value as its own Get_Raw_Value.
   --
   --  @param Argument_Instance Captured Argument_Access handle
   --  @return The raw value of the first value (lower bound 1)
   function Get_Raw_Value (Argument_Instance : Argument_Access) return String
   with Post => Get_Raw_Value'Result'First = 1;

   --  Returns the raw values of all stored values, in order: the octets received for each value (ADR-0045 section 4);
   --  a value that is not from the ingress has the UTF-8 of its text. Without a stored value, the raw values of the
   --  declared defaults, as Get_Raw_Value. Empty when there is no value.
   --
   --  @param Argument_Instance Captured Argument_Access handle
   --  @return The raw values, element i being the raw value of the i-th value (lower bound 1)
   function Get_Raw_Values (Argument_Instance : Argument_Access) return Aclida.CLI.Native_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Value Accessors for Flag
   ---------------------------------------------------------------------------

   --  Returns the flag's boolean value: the value of the last applied
   --  spelling when the flag was set (True for --x / -x, False for --no-x),
   --  the declared default otherwise.
   --  @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-025)
   function Get_Flag (Flag_Instance : Flag_Access) return Boolean;

   --  Returns the number of effective positive occurrences of the flag
   --  (-v -v -v = 3 under Repeatable).  A negated occurrence resets the count
   --  to 0 under every occurrence policy (FUNC-PARSE-025).
   --  @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-025)
   function Get_Flag_Count (Flag_Instance : Flag_Access) return Natural;

   --  Returns the flag's default value.
   function Get_Default_Value (Flag_Instance : Flag_Access) return Boolean;

   --  Sets the flag value directly (for negation support).
   --
   --  Marks the flag as set and records Value as the value of the last
   --  applied spelling (Get_Flag then returns Value).  The occurrence count is
   --  incremented only when Value is True.  Resetting the count on a negated
   --  occurrence is the binding phase's job (Reset then Set_Flag_Value
   --  (False)), so this primitive keeps its unit contract.
   --
   --  @param Flag_Instance The flag to update
   --  @param Value         The value of the applied spelling
   --  @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-025)
   procedure Set_Flag_Value (Flag_Instance : in out Flag; Value : Boolean);

   ---------------------------------------------------------------------------
   --  Name Accessors for Options and Flags
   ---------------------------------------------------------------------------

   --  Returns the long name (same as Get_Name for options/flags).
   function Get_Long_Name (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String
   with Post => Get_Long_Name'Result'First = 1;

   --  Returns the short name character (NUL if none).
   function Get_Short_Name (Argument_Instance : Argument_Access) return Aclida.CLI.Short_Names.Optional_Short_Name;

   --  Sets the short name for Options (class-wide for derived types).
   procedure Set_Short_Name
     (Argument_Instance : in out Option'Class; Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name);

   --  Convenience overloads for Flag_Access
   function Get_Long_Name (Flag_Instance : Flag_Access) return Aclida.UTF_8.UTF_8_String
   is (Get_Long_Name (Argument_Access (Flag_Instance)));

   function Get_Short_Name (Flag_Instance : Flag_Access) return Aclida.CLI.Short_Names.Optional_Short_Name;

   ---------------------------------------------------------------------------
   --  Type Checking Functions
   ---------------------------------------------------------------------------

   --  Returns True if the argument is a Flag.
   function Is_Flag (Argument_Instance : Argument_Access) return Boolean;

   --  Always returns True for Flag_Access.
   function Is_Flag (Flag_Instance : Flag_Access) return Boolean
   with Post => Is_Flag'Result;

   --  Returns True if the argument is a positional Argument (not Option).
   function Is_Argument (Argument_Instance : Argument_Access) return Boolean;

   --  Returns True if the argument is an Option.
   function Is_Option (Argument_Instance : Argument_Access) return Boolean;

   --  How a message names the argument: "--long" for an option or a flag
   --  ("-c" when it has no long name), "<name>" for a positional argument.
   function Get_Display_Name (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Flag Display Control
   ---------------------------------------------------------------------------

   --  Returns True if negation prefix should be suppressed in help text.
   function Has_Negation_Suppressed (Flag_Instance : Flag_Access) return Boolean;

   function Has_Negation_Suppressed (Argument_Instance : Argument_Access) return Boolean;

   --  Returns True if default value should be hidden in help text.
   function Has_Default_Value_Hidden (Flag_Instance : Flag_Access) return Boolean;

   function Has_Default_Value_Hidden (Argument_Instance : Argument_Access) return Boolean;

   --  The boolean default of a flag, read from the flag itself (not through
   --  the dispatching Get_Default_Value_As_String).  Requires a flag.
   function Get_Flag_Default (Argument_Instance : Argument_Access) return Boolean
   with Pre => Is_Flag (Argument_Instance);

   ---------------------------------------------------------------------------
   --  Conversion Utilities
   ---------------------------------------------------------------------------

   --  Converts Flag_Access to Argument_Access for polymorphic storage.
   function To_Argument_Access (Flag_Instance : Flag_Access) return Argument_Access
   is (Argument_Access (Flag_Instance));

   --  Keeps the raw octets of a value bound from the environment (non-dispatching, as Argument).
   overriding
   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Environment_Variable;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   with Post => Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome);

   --  Stores a value read from the environment with Raw, the raw octets it was read as, for any
   --  Environment_Variable'Class (decision A27 of the U3 lot). Not primitive: the typed families
   --  call it statically on their environment variable, where the dispatching
   --  Add_Value_From_Ingress would fall under the non-static Pre'Class of Abstract_Argument.
   --  The Pre and the Post are those of the override, which forwards here.
   procedure Store_Environment_Ingress
     (Argument_Instance : in out Environment_Variable'Class;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   with
     Pre  =>
       Value'Length <= Aclida.Conversion.MAX_INPUT_LENGTH
       and then (if Value'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
                 then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH),
     Post => Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome);

private

   ---------------------------------------------------------------------------
   --  Literal Parameter Types - Private Part
   ---------------------------------------------------------------------------

   --  Stored UTF-8 text (ADR-0045): any literal or runtime text fits.
   type Hint_Text is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function No_Hint return Hint_Text
   is ((Text => Aclida.UTF_8_Storage.To_Stored ("")));

   function To_Hint_Text (S : Wide_Wide_String) return Hint_Text
   is ((Text =>
          Aclida.UTF_8_Storage.To_Stored
            (Aclida.CLI.Text_Seam.Message_Text
               (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (S), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH))));

   function Hint (S : Aclida.UTF_8.UTF_8_String) return Hint_Text
   is ((Text => Aclida.UTF_8_Storage.To_Stored (S)));

   function Is_Empty (H : Hint_Text) return Boolean
   is (Aclida.UTF_8_Storage.Length (H.Text) = 0);

   function Hint_String (H : Hint_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (H.Text));

   type Delimiter_Set is record
      Characters : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function No_Delimiters return Delimiter_Set
   is ((Characters => Aclida.UTF_8_Storage.To_Stored ("")));

   function To_Delimiter_Set (S : Wide_Wide_String) return Delimiter_Set
   is ((Characters =>
          Aclida.UTF_8_Storage.To_Stored
            (Aclida.CLI.Text_Seam.Message_Text
               (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (S), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH))));

   function Delimiters (S : Aclida.UTF_8.UTF_8_String) return Delimiter_Set
   is ((Characters => Aclida.UTF_8_Storage.To_Stored (S)));

   function Is_Empty (D : Delimiter_Set) return Boolean
   is (Aclida.UTF_8_Storage.Length (D.Characters) = 0);

   function Delimiter_String (D : Delimiter_Set) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (D.Characters));

   ---------------------------------------------------------------------------
   --  Abstract Base Type - Private Part
   ---------------------------------------------------------------------------

   type Abstract_Argument is abstract tagged record
      --  Name (positional) or Long_Name (option/flag)
      Name : Aclida.UTF_8_Storage.Stored_String;

      --  Help text description
      Description : Aclida.UTF_8_Storage.Stored_String;

      --  Arity specification
      Argument_Arity : Aclida.CLI.Arity.Arity := (Kind => Aclida.CLI.Arity.Zero_Or_One);

      --  Group identifier for mutual exclusion groups
      Group_ID : Aclida.UTF_8_Storage.Stored_String;

      --  Category for help output organization (points to a long-lived
      --  Category_Description constant; null means uncategorised).
      Category : Category_Access := null;

      --  Deprecation flag and message
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : Aclida.UTF_8_Storage.Stored_String;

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
      Env_Name : Aclida.UTF_8_Storage.Stored_String;  --  @relation(FUNC-SHELL-002-B)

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

      --  State of the counted command-line occurrence that the handle holds
      --  (ADR-0043 D1, D9, D15).  Written only by the binder, once per
      --  occurrence; cleared by Reset.  Absent for environment, provider and
      --  default values.
      Occurrence : Aclida.CLI.Value_State.Value_State := Aclida.CLI.Value_State.Absent;

      --  Declared occurrence policy (options and flags; ignored by
      --  positionals and environment entities).  Root_Default = no explicit
      --  policy: resolved lazily against the root default.
      Occurrences : Aclida.CLI.Occurrences.Occurrence_Declaration :=
        Aclida.CLI.Occurrences.Root_Default;  --  @relation(FUNC-PARSE-025)

      --  Display-only default text (options and environment entities);
      --  never binds a value.  Replaces the removed List_Delimiter
      --  (ADR-0031 §3).
      Default_Hint : Aclida.UTF_8_Storage.Stored_String;  --  @relation(FUNC-HELP-020)

      --  Outcome of the last Validate call (ADR-0042 layer 8): Callback_Raised
      --  when a user validator raised.  Written only by Record_Validator_Outcome.
      Validator_Outcome : Aclida.CLI.Callback_Outcome.Outcome := Aclida.CLI.Callback_Outcome.Success;
   end record;

   --  Records the outcome of a Validate call. Private: only Validate (this
   --  package's body) records; no client and no typed family can set it.
   --  Not a primitive (class-wide access), so it is not inherited either.
   procedure Record_Validator_Outcome
     (Argument_Instance : access Abstract_Argument'Class; Outcome : Aclida.CLI.Callback_Outcome.Outcome);

   ---------------------------------------------------------------------------
   --  Argument Type - Private Part
   ---------------------------------------------------------------------------

   type Argument is new Abstract_Argument with record
      --  Stored string values, with the raw copies the ingress kept (ADR-0045 section 4, D-T2, A-T2-1)
      Values : Aclida.CLI.Stored_String_Vectors.Vector := Aclida.CLI.Stored_String_Vectors.Empty_Vector;
   end record;

   --  Override abstract primitives for Argument
   overriding
   function Is_Set (Argument_Instance : access Argument) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Argument_Instance : in out Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Outcome           : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Argument_Instance : in out Argument);

   overriding
   procedure Check_Validators
     (Argument_Instance : access Argument;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => null;

   ---------------------------------------------------------------------------
   --  Option Type - Private Part
   ---------------------------------------------------------------------------

   type Option is new Argument with record
      --  Short option name (e.g., 'v' for -v)
      Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;

      --  Whether this option can be inherited by subcommands in help
      Inheritable : Boolean := True;

      --  Whether the option must be supplied (CLI, environment or provider;
      --  a default does not satisfy it) @relation(FUNC-PARSE-026)
      Required : Boolean := False;

      --  Declared delimiters, canonical first; "" = none
      Delimiters : Aclida.UTF_8_Storage.Stored_String;  --  @relation(FUNC-PARSE-015)

      --  Words per occurrence of a delimited option
      Word_Capture : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;  --  @relation(FUNC-PARSE-015)

      --  Whether the option is an optional-value option (its value is optional
      --  on the command line): set by the factories, whatever the number of
      --  implicit values (ADR-0043 D16a); not derived from Implicit_Values.
      Optional_Value : Boolean := False;  --  @relation(FUNC-PARSE-029)

      --  Implicit values of an optional-value option, rendered as text in
      --  declaration order; empty = a bare occurrence binds no value
      Implicit_Values : Stored_String_Vectors.Vector;  --  @relation(FUNC-PARSE-029)
   end record;

   --  Options report their Required declaration rather than the arity
   --  minimum (FUNC-PARSE-026).
   --  @relation(FUNC-PARSE-026)
   overriding
   function Is_Required (Argument_Instance : access Option) return Boolean;

   ---------------------------------------------------------------------------
   --  Flag Type - Private Part
   ---------------------------------------------------------------------------

   type Flag is new Abstract_Argument with record
      --  Short flag name (e.g., 'v' for -v)
      Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;

      --  Whether the flag was explicitly set
      Set : Boolean := False;

      --  Value of the last applied spelling (True for --x / -x, False for
      --  --no-x); meaningful only when Set.  Get_Flag returns it when Set.
      --  @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-025)
      Value : Boolean := False;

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
   procedure Add_Value_From_String
     (Flag_Instance : in out Flag; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Reset (Flag_Instance : in out Flag);

   overriding
   procedure Check_Validators
     (Argument_Instance : access Flag;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   with Global => null;

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Flag) return Aclida.UTF_8.UTF_8_String;

   --  Kind => Kind_Flag.  @relation(FUNC-HELP-007)
   overriding
   function Get_Type_Info (Flag_Instance : Flag) return Type_Info;

   ---------------------------------------------------------------------------
   --  Environment_Variable Type - Private Part
   ---------------------------------------------------------------------------

   type Environment_Variable is abstract new Abstract_Argument with record
      --  The raw store of the values bound from the environment (ADR-0045 section 4), as Argument.Values
      Values : Aclida.CLI.Stored_String_Vectors.Vector := Aclida.CLI.Stored_String_Vectors.Empty_Vector;
   end record;

   overriding
   procedure Reset (Argument_Instance : in out Environment_Variable);

end Aclida.CLI.Arguments;
