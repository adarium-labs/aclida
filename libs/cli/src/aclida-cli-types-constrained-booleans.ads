-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Booleans - Boolean Environment Variable Support
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Types.Constrained.Booleans
--
--  Purpose:
--    Convenience package for Boolean standalone environment variables.
--    Wraps Aclida.CLI.Types.Constrained.Enumerations (Standard.Boolean) and
--    provides two construction modes:
--
--    1. Value-parsing mode (Create_Environment_Variable): the raw env string
--       is parsed as a Boolean.  Canonical literals "true"/"false" are always
--       recognised (case-insensitive) plus three independently-disableable
--       alias groups: numeric (1/0), yes-no (yes/no), on-off (on/off).
--
--    2. Presence-based mode (Create_Presence_Environment_Variable): the
--       variable's existence — not its content — determines the value.
--       Presence_Means => True is FORCE_COLOR-style (present => True);
--       Presence_Means => False is NO_COLOR-style (present => False).
--       In both modes the binding driver synthesizes "true" or "false" and
--       routes it through Add_Value_From_String — no pipeline bypass.
--
--  Responsibilities:
--    * Instantiate Enumerations (Standard.Boolean) as Bool_Enums.
--    * Provide Create_Environment_Variable factory (value-parsing mode) with
--      per-entity alias-group toggles (Enable_Numeric, Enable_Yes_No,
--      Enable_On_Off, all defaulting to True).
--    * Provide Create_Presence_Environment_Variable factory (presence mode);
--      Presence_Means has NO default value — caller must choose explicitly.
--    * Declare Boolean_Presence_Environment_Variable as a concrete subtype of
--      Bool_Enums.Enumeration_Environment_Variable so the binding driver can
--      identify presence-mode entities via class membership and read
--      Presence_Means through Get_Presence_Means.
--
--  Design Notes:
--    Single-character aliases "t"/"f" and "y"/"n" are NOT registered by any
--    default group and are never enabled by default (FUNC-ENV-007).
--    Additional aliases can be registered post-factory via
--    Bool_Enums.Add_Alias_For (FUNC-CE-001).
--    SPARK_Mode is Off: this package calls Enumerations (which has Off regions)
--    and factory bodies use allocators.
--
--  External Effects: None (pure modelling package)
--  Thread Safety:    Not thread-safe
--  SPARK Status:     Not Applicable (SPARK_Mode Off)
--
--  Requirements Coverage:
--    @relation(FUNC-ENV-002)
--    @relation(FUNC-ENV-007)
--    @relation(FUNC-CE-001)

pragma SPARK_Mode (Off);

with Ada.Assertions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Enumerations;

package Aclida.CLI.Types.Constrained.Booleans is

   ---------------------------------------------------------------------------
   --  Boolean Enumerations Instantiation
   ---------------------------------------------------------------------------

   --  Internal instantiation of the constrained Enumerations generic for
   --  Standard.Boolean.  Canonical images "true"/"false" are always recognised
   --  case-insensitively.  Aliases are registered per factory call.
   package Bool_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Boolean);

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Presence-Mode Type  @relation(FUNC-ENV-007)
   ---------------------------------------------------------------------------

   --  Concrete subtype of Bool_Enums.Enumeration_Environment_Variable that
   --  additionally stores the Presence_Means direction.  The binding driver
   --  identifies presence-mode entities via:
   --
   --    Entity.all in Boolean_Presence_Environment_Variable'Class
   --
   --  and reads the direction via Get_Presence_Means before synthesizing the
   --  canonical "true" / "false" string for Add_Value_From_String.
   type Boolean_Presence_Environment_Variable is new Bool_Enums.Enumeration_Environment_Variable with private;

   --  Returns the Presence_Means direction stored on a presence-mode entity.
   --
   --  True  = FORCE_COLOR-style: present/non-empty => True, unset => False.
   --  False = NO_COLOR-style: present/non-empty => False, unset => True.
   --  @relation(FUNC-ENV-007)
   function Get_Presence_Means (Var : Boolean_Presence_Environment_Variable) return Boolean;

   --  Help description: presence-mode entities accept any input (or none); the
   --  resulting Boolean is fully determined by presence/absence and the
   --  Allow_Empty_Env flag. Emits a presence-based summary instead of the
   --  enum-style "true, false" canonical list.
   --  @relation(FUNC-ENV-007) @relation(FUNC-HELP-007)
   overriding
   function Get_Allowed_Values_Description (Var : Boolean_Presence_Environment_Variable) return String_Type;

   --  Typed-value facts: Kind_Boolean_Presence and Presence_Means (the
   --  enumeration values are not listed).  @relation(FUNC-ENV-007) @relation(FUNC-HELP-007)
   overriding
   function Get_Type_Info (Var : Boolean_Presence_Environment_Variable) return Aclida.CLI.Arguments.Type_Info;

   ---------------------------------------------------------------------------
   --  Value-Parsing Mode Factory  @relation(FUNC-ENV-007)
   ---------------------------------------------------------------------------

   --  Creates a Boolean environment variable in value-parsing mode.
   --
   --  The factory registers canonical aliases according to the three
   --  independently-disableable groups:
   --    Enable_Numeric : True => register "1" => True, "0" => False.
   --    Enable_Yes_No  : True => register "yes" => True, "no" => False.
   --    Enable_On_Off  : True => register "on" => True, "off" => False.
   --
   --  Single-character aliases ("t", "f", "y", "n") are NOT registered.
   --  Additional aliases may be registered afterwards via Bool_Enums.Add_Alias_For.
   --
   --  @param Name            Exact POSIX env var name
   --  @param Description     Help text description
   --  @param Arity_In        Required, Optional, or variadic arity
   --  @param Enable_Numeric  True to recognise 1/0 as True/False (default True)
   --  @param Enable_Yes_No   True to recognise yes/no as True/False (default True)
   --  @param Enable_On_Off   True to recognise on/off as True/False (default True)
   --  @param Group_ID        Mutual-exclusion group identifier
   --  @param Category        Help section category header
   --  @param Hidden          True to suppress from help output
   --  @param Sensitive       True to redact value in errors and help
   --  @param Allow_Empty_Env True to accept empty env string as a value
   --  @param Default_Hint    Display-only default text ("[default: <hint>]");
   --                         never bound; only for a non-mandatory entity
   --  @return Capturable Argument_Access handle
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-007) @relation(FUNC-CE-001) @relation(FUNC-HELP-020)
   function Create_Environment_Variable
     (Name            : String_Type;
      Description     : String_Type := Empty_String;
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Enable_Numeric  : Boolean := True;
      Enable_Yes_No   : Boolean := True;
      Enable_On_Off   : Boolean := True;
      Group_ID        : String_Type := Empty_String;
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

   ---------------------------------------------------------------------------
   --  Presence-Based Mode Factory  @relation(FUNC-ENV-007)
   ---------------------------------------------------------------------------

   --  Creates a Boolean environment variable in presence-based mode.
   --
   --  Presence_Means has NO default value: the caller must explicitly choose
   --  the direction.
   --
   --  The binding driver detects presence-mode entities by class membership
   --  (Entity.all in Boolean_Presence_Environment_Variable'Class), reads
   --  Presence_Means via Get_Presence_Means, and synthesizes "true" or "false"
   --  before invoking Add_Value_From_String — no pipeline bypass.
   --
   --  With Presence_Means => True (FORCE_COLOR-style):
   --    Present / non-empty  => synthesize "true".
   --    Unset                => synthesize "false".
   --    Empty + Allow_Empty_Env => synthesize "true".
   --
   --  With Presence_Means => False (NO_COLOR-style):
   --    Present / non-empty  => synthesize "false".
   --    Unset                => synthesize "true".
   --    Empty + Allow_Empty_Env => synthesize "false".
   --
   --  A mandatory arity (Required_Single_Arity) never fails solely from absence
   --  because a synthesized value is always produced (FUNC-ENV-007).
   --
   --  @param Name            Exact POSIX env var name
   --  @param Presence_Means  True = FORCE_COLOR-style; False = NO_COLOR-style
   --  @param Description     Help text description
   --  @param Allow_Empty_Env True to treat empty string as present
   --  @param Group_ID        Mutual-exclusion group identifier
   --  @param Category        Help section category header
   --  @param Hidden          True to suppress from help output
   --  @param Sensitive       True to redact value in errors and help
   --  @return Capturable Argument_Access handle
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-007)
   function Create_Presence_Environment_Variable
     (Name            : String_Type;
      Presence_Means  : Boolean;
      Description     : String_Type := Empty_String;
      Allow_Empty_Env : Boolean := False;
      Group_ID        : String_Type := Empty_String;
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False) return Argument_Access;

private

   ---------------------------------------------------------------------------
   --  Boolean_Presence_Environment_Variable Private Part
   ---------------------------------------------------------------------------

   type Boolean_Presence_Environment_Variable is new Bool_Enums.Enumeration_Environment_Variable with record
      Presence_Means_Flag : Boolean;
   end record;

end Aclida.CLI.Types.Constrained.Booleans;
