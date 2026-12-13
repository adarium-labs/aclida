-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms - Typed Boolean
--  Arguments and Options Over an Enumeration Instance
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms
--
--  Purpose:
--    Opt-in generic child of Aclida.CLI.Types.Constrained.Enumerations that
--    declares Boolean-shaped positional arguments and named options over the
--    enumeration type T.  The two literals that stand for False and True are
--    the generic formals False_Value and True_Value; the Boolean convenience
--    package Aclida.CLI.Types.Constrained.Booleans instantiates this package
--    over Standard.Boolean and delegates its Create_Argument and Create_Option
--    factories here.
--
--  Instantiation:
--    This is a child of the generic Enumerations, so it is instantiated
--    through an instance of its parent, never through the bare generic name
--    (GNAT: "prefix must not be a generic package"):
--
--      package Bool_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Boolean);
--      package Bool_Forms is new Bool_Enums.Boolean_Forms
--        (False_Value => False, True_Value => True);
--
--    Aliases are meant to be registered on Bool_Enums (Add_Alias_For) and to
--    apply to every declaration made through Bool_Forms; the body must keep
--    that property (llr_40_typed_booleans.9), checked by the tests.
--
--  Opt-in nature:
--    Nothing in Enumerations depends on this package.  A client that does not
--    instantiate it pays nothing and sees no new spelling.  Programs that use
--    Booleans get the default spellings described below.
--
--  Accepted spellings (per declaration):
--    * "true" and "false" are always accepted (case-insensitive, as every
--      enumeration's canonical images).
--    * The pair "1" / "0" is accepted unless Enable_Numeric is False.
--    * The pair "yes" / "no" is accepted unless Enable_Yes_No is False.
--    * The pair "on" / "off" is accepted unless Enable_On_Off is False.
--    * Any other spelling registered with Add_Alias_For on the instantiation
--      (for example the single characters "t" / "f" and "y" / "n") is
--      accepted by every declaration of that instantiation.  No toggle enables
--      a single-character spelling.
--
--  Per-surface rule (enumeration convention, decision D3):
--    * The rejection diagnostic lists the effective accepted set, registered
--      aliases included.
--    * Help, shell completion and acceptedValues list "true", "false" and the
--      built-in pairs enabled for that declaration.  Registered aliases are
--      not listed there.
--    * The command IR dump carries registered aliases in x-aclida-type.values.
--
--  Realisation:
--    The two concrete types that carry the three Enable_* toggles are
--    tagged extensions of the parent's Enum_Argument and Enum_Option.  They
--    override Add_Value_From_String, Get_Allowed_Values_Description,
--    Get_Allowed_Values_Detailed, Get_Completion_Values, Get_Accepted_Values
--    and Get_Type_Info.  Both types are declared in the body of this package,
--    so they are not part of the public interface.  The body may see the full
--    views of Enum_Argument and Enum_Option because this package is a child
--    unit of the parent.
--
--  Design Notes:
--    The factory parameter lists and Pre clauses mirror the enumeration
--    factories of Enumerations (the plain, Default and Defaults overloads of
--    Create_Argument and Create_Option), with the Enable_* toggles added after
--    Arity_In.  The optional-value option variants are not provided.
--
--  External Effects: None (pure modelling package)
--  Thread Safety:    Not thread-safe
--  SPARK Status:     Specification On, body Off (as the parent Enumerations)
--
--  The specification is SPARK On like the parent's; the body is SPARK Off:
--  the factory bodies allocate the tagged extensions of Enum_Argument and
--  Enum_Option (their Enable_* toggles must live with the value, so a plain
--  instance of the parent cannot carry them).
--
--  Requirements Coverage:
--    @relation(llr_40_typed_booleans.1)
--    @relation(llr_40_typed_booleans.3)
--    @relation(llr_40_typed_booleans.4)
--    @relation(llr_40_typed_booleans.5)
--    @relation(llr_40_typed_booleans.6)
--    @relation(llr_40_typed_booleans.7)
--    @relation(llr_40_typed_booleans.8)

pragma SPARK_Mode (On);

with Aclida.Conversion;
with Aclida.UTF_8;
with Ada.Assertions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Occurrences;
with Aclida.UTF_8.Substitution;

generic
   False_Value : T;
   True_Value : T;
package Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Argument Factories  @relation(llr_40_typed_booleans.1)
   ---------------------------------------------------------------------------

   --  Creates a Boolean argument (positional) with no default value.
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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

   --  Creates a Boolean argument (positional) with a single default value.
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @param Default         Value bound when the argument is absent
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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

   --  Creates a Boolean argument (positional) with a default value collection.
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @param Defaults        Values bound when the argument is absent
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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
   --  Option Factories  @relation(llr_40_typed_booleans.1)
   ---------------------------------------------------------------------------

   --  Creates a Boolean option (named) with no default value.
   --
   --  Option semantics are those of Enumerations.Create_Option (ADR-0029,
   --  ADR-0031).  The optional-value variant (a bare occurrence with no value)
   --  is not provided here.
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   --  @relation(llr_40_typed_booleans.4) @relation(llr_40_typed_booleans.5)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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

   --  Creates a Boolean option (named) with a single default value.
   --
   --  A default combined with Required => True is rejected by the precondition
   --  (a required option's default could never apply).
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @param Default         Value bound when the option is absent
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   --  @relation(llr_40_typed_booleans.4) @relation(llr_40_typed_booleans.5)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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

   --  Creates a Boolean option (named) with a default value collection.
   --
   --  A default combined with Required => True is rejected by the precondition
   --  (a required option's default could never apply).
   --
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @param Defaults        Values bound when the option is absent
   --  @return Capturable Argument_Access handle
   --  @relation(llr_40_typed_booleans.1) @relation(llr_40_typed_booleans.3)
   --  @relation(llr_40_typed_booleans.4) @relation(llr_40_typed_booleans.5)
   function Create_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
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

private

   --  The three toggles of one declaration.  Each declaration carries its own copy, so the pairs enabled for one
   --  declaration do not leak to another.
   type Toggle_Set is record
      Numeric_On : Boolean;
      Yes_No_On  : Boolean;
      On_Off_On  : Boolean;
   end record;

   --  The octet limit of a value a form is parsed from: at most the seam bound.
   subtype Form_Text_Limit is Natural range 0 .. Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   --  Parses Value as a form of Toggles, then stores it in Arg with its raw octets Raw.  An unrecognised form keeps
   --  its diagnostic; a recognised form above Limit octets fails on its length before anything is stored.  Parsed
   --  is meaningful only when Outcome is a success.
   procedure Parse_And_Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Toggles : Toggle_Set;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Form_Text_Limit;
      Parsed  : out T;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  The String_Type ingress of the boolean argument and option: a text above Limit octets fails on its length
   --  before it is converted; otherwise its UTF-8 text is dispatched to the UTF-8 Add_Value_From_String (or
   --  Add_Value_From_Ingress, with its raw octets Raw) of the boolean kind.  The overriding primitives pass
   --  Aclida.CLI.Ingress.Argv_Limit; Limit cannot exceed it, so the conversion keeps the length bound it is proved
   --  under.
   procedure Add_Text_Within_Limit
     (Arg     : in out Enum_Argument'Class;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Text_Within_Limit
     (Arg     : in out Enum_Option'Class;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Enum_Argument'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   procedure Add_Ingress_Within_Limit
     (Arg     : in out Enum_Option'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3;

end Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms;
