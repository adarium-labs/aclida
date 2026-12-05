-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;

--  SPARK_Mode Off boundary (human decision A5, lot 3, 2026-11-30). The body
--  allocates the tagged extensions of the parent's private Enum_Argument and
--  Enum_Option that carry the Enable_* toggles, as the body of Booleans does
--  (booleans.adb:10); the parent body is Off too (enumerations.adb:21). The
--  specification is SPARK On. This body is entry B-BOOL-1 of
--  docs/proof/boundaries.md, and it is proved together with the enumerations
--  body in the Track 3 (T3) follow-up.

package body Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms
  with SPARK_Mode => Off
is

   --  The conversion-failure message is routed through the I18n seam, as the
   --  enumeration messages are (ADR-0041, ctxt "error").
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Declaration Types  @relation(llr_40_typed_booleans.3)
   ---------------------------------------------------------------------------

   --  The three toggles of one declaration.  Each declaration carries its own
   --  copy, so the pairs enabled for one declaration do not leak to another.
   type Toggle_Set is record
      Numeric_On : Boolean;
      Yes_No_On  : Boolean;
      On_Off_On  : Boolean;
   end record;

   type Boolean_Argument is new Enum_Argument with record
      Toggles : Toggle_Set;
   end record;

   type Boolean_Argument_Access is access all Boolean_Argument;

   type Boolean_Option is new Enum_Option with record
      Toggles : Toggle_Set;
   end record;

   type Boolean_Option_Access is access all Boolean_Option;

   ---------------------------------------------------------------------------
   --  Primitive Declarations (must follow the types directly)
   ---------------------------------------------------------------------------

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Argument;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Argument) return String_Type;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Boolean_Argument) return Aclida.CLI.Arguments.Allowed_Value_Details;

   overriding
   function Get_Completion_Values (Arg : Boolean_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector;

   overriding
   function Get_Accepted_Values (Arg : Boolean_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector;

   overriding
   function Get_Type_Info (Arg : Boolean_Argument) return Aclida.CLI.Arguments.Type_Info;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Boolean_Option; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Option) return String_Type;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Boolean_Option) return Aclida.CLI.Arguments.Allowed_Value_Details;

   overriding
   function Get_Completion_Values (Arg : Boolean_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector;

   overriding
   function Get_Accepted_Values (Arg : Boolean_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector;

   overriding
   function Get_Type_Info (Arg : Boolean_Option) return Aclida.CLI.Arguments.Type_Info;

   ---------------------------------------------------------------------------
   --  Spellings  @relation(llr_40_typed_booleans.3)  @relation(llr_40_typed_booleans.4)
   ---------------------------------------------------------------------------

   --  Explicit match of one raw token: "true"/"false" always, then each
   --  enabled built-in pair, then a registered alias.  The token is never
   --  handed to the parent parse, which would also accept enumeration
   --  representations and literals.  The match is case-insensitive under the
   --  simple lowercase folding (llr_40_typed_booleans.4).
   function Parse_Form (Value : String_Type; Set : Toggle_Set; Parsed : out T) return Boolean is
      Lower : constant String_Type := Simple_To_Lower (Value);
      Found : Boolean;
   begin
      if Lower = To_String_Type ("true") then
         Parsed := True_Value;
         return True;
      elsif Lower = To_String_Type ("false") then
         Parsed := False_Value;
         return True;
      elsif Set.Numeric_On and then Lower = To_String_Type ("1") then
         Parsed := True_Value;
         return True;
      elsif Set.Numeric_On and then Lower = To_String_Type ("0") then
         Parsed := False_Value;
         return True;
      elsif Set.Yes_No_On and then Lower = To_String_Type ("yes") then
         Parsed := True_Value;
         return True;
      elsif Set.Yes_No_On and then Lower = To_String_Type ("no") then
         Parsed := False_Value;
         return True;
      elsif Set.On_Off_On and then Lower = To_String_Type ("on") then
         Parsed := True_Value;
         return True;
      elsif Set.On_Off_On and then Lower = To_String_Type ("off") then
         Parsed := False_Value;
         return True;
      end if;

      Find_Registered_Alias (Value, Found, Parsed);
      return Found;
   end Parse_Form;

   procedure Append_Word (Words : in out Aclida.CLI.Arguments.String_Type_Vectors.Vector; Text : String) is
   begin
      Aclida.CLI.Arguments.String_Type_Vectors.Append (Words, To_String_Type (Text));
   end Append_Word;

   --  One value group, in order: its canonical word, the enabled pair word,
   --  then (when asked) the registered aliases whose target is this value.
   function Spellings
     (Set : Toggle_Set; Is_True : Boolean; With_Aliases : Boolean)
      return Aclida.CLI.Arguments.String_Type_Vectors.Vector
   is
      Words   : Aclida.CLI.Arguments.String_Type_Vectors.Vector;
      Target  : constant T := (if Is_True then True_Value else False_Value);
      Aliases : Aclida.CLI.Arguments.String_Type_Vectors.Vector;
   begin
      Append_Word (Words, (if Is_True then "true" else "false"));
      if Set.Yes_No_On then
         Append_Word (Words, (if Is_True then "yes" else "no"));
      end if;
      if Set.Numeric_On then
         Append_Word (Words, (if Is_True then "1" else "0"));
      end if;
      if Set.On_Off_On then
         Append_Word (Words, (if Is_True then "on" else "off"));
      end if;
      if With_Aliases then
         Aliases := Registered_Aliases_Of (Target);
         for Alias of Aliases loop
            Aclida.CLI.Arguments.String_Type_Vectors.Append (Words, Alias);
         end loop;
      end if;
      return Words;
   end Spellings;

   --  The words joined as "a/b/c", each single-quoted when Quoted.
   function Joined (Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector; Quoted : Boolean) return String_Type is
      Result : String_Type := Empty_String;
      First  : Boolean := True;
   begin
      for Word of Words loop
         if not First then
            Result := Result & To_String_Type ("/");
         end if;
         if Quoted then
            Result := Result & To_String_Type ("'") & Word & To_String_Type ("'");
         else
            Result := Result & Word;
         end if;
         First := False;
      end loop;
      return Result;
   end Joined;

   --  "true/yes/1/on, false/no/0/off" (the enumeration list convention).
   function Forms (Set : Toggle_Set; Quoted : Boolean; With_Aliases : Boolean) return String_Type is
      True_Words  : constant Aclida.CLI.Arguments.String_Type_Vectors.Vector := Spellings (Set, True, With_Aliases);
      False_Words : constant Aclida.CLI.Arguments.String_Type_Vectors.Vector := Spellings (Set, False, With_Aliases);
   begin
      return Joined (True_Words, Quoted) & To_String_Type (", ") & Joined (False_Words, Quoted);
   end Forms;

   --  The canonical and built-in words only: help, completion and the
   --  allowed-values list (the per-surface rule, decision D3).
   function Built_In_Words (Set : Toggle_Set) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector := Spellings (Set, True, False);
   begin
      for Word of Spellings (Set, False, False) loop
         Aclida.CLI.Arguments.String_Type_Vectors.Append (Words, Word);
      end loop;
      return Words;
   end Built_In_Words;

   function Contains_Word (Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector; Word : String_Type) return Boolean
   is
   begin
      for Item of Words loop
         if Item = Word then
            return True;
         end if;
      end loop;
      return False;
   end Contains_Word;

   --  Diagnostic word list: the built-in words, then every registered alias
   --  of the enumeration (the parent's accepted list), without repeats.
   function Accepted_Words
     (Set : Toggle_Set; Parent_Accepted : Aclida.CLI.Arguments.String_Type_Vectors.Vector)
      return Aclida.CLI.Arguments.String_Type_Vectors.Vector
   is
      Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector := Built_In_Words (Set);
   begin
      for Item of Parent_Accepted loop
         if not Contains_Word (Words, Item) then
            Aclida.CLI.Arguments.String_Type_Vectors.Append (Words, Item);
         end if;
      end loop;
      return Words;
   end Accepted_Words;

   function Invalid_Message (Value : String_Type; Allowed : String_Type) return String_Type is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not one of the allowed values: {1}",
           Ctxt    => "error",
           Params  => [Value, Allowed],
           Default =>
             To_String_Type ("value '") & Value & To_String_Type ("' is not one of the allowed values: ") & Allowed);
   end Invalid_Message;

   ---------------------------------------------------------------------------
   --  Boolean_Argument Overrides  @relation(llr_40_typed_booleans.5)
   ---------------------------------------------------------------------------

   --  A rejected token leaves the argument unchanged (ADR-0041).  The
   --  rejection names the effective set, registered aliases included.
   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      if not Parse_Form (Value, Arg.Toggles, Parsed) then
         Outcome :=
           Aclida.CLI.Types.Validation_Failure
             (Invalid_Message (Value, Forms (Arg.Toggles, Quoted => True, With_Aliases => True)));
         return;
      end if;
      --  The value's text is the canonical form of the parsed value; its raw copy is that text.
      declare
         Text : constant String_Type := To_String_Type (T'Image (Parsed));
      begin
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Aclida.CLI.Arguments.Argument (Arg), Text, To_UTF_8 (Text), Outcome);
         if Validation_Results.Is_Ok (Outcome) then
            Value_Vectors.Append (Arg.Typed_Values, Parsed);
            Raw_Strings.Append (Arg.Raws, To_UTF_8 (Text));
         end if;
      end;
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Argument;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      if not Parse_Form (Value, Arg.Toggles, Parsed) then
         Outcome :=
           Aclida.CLI.Types.Validation_Failure
             (Invalid_Message (Value, Forms (Arg.Toggles, Quoted => True, With_Aliases => True)));
         return;
      end if;
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Aclida.CLI.Arguments.Argument (Arg), Value, Raw, Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Argument) return String_Type is
   begin
      return Forms (Arg.Toggles, Quoted => False, With_Aliases => False);
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Boolean_Argument) return Aclida.CLI.Arguments.Allowed_Value_Details is
   begin
      return Get_Allowed_Values_Detailed (Enum_Argument (Arg));
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Boolean_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
   begin
      return Built_In_Words (Arg.Toggles);
   end Get_Completion_Values;

   overriding
   function Get_Accepted_Values (Arg : Boolean_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
   begin
      return Accepted_Words (Arg.Toggles, Get_Accepted_Values (Enum_Argument (Arg)));
   end Get_Accepted_Values;

   overriding
   function Get_Type_Info (Arg : Boolean_Argument) return Aclida.CLI.Arguments.Type_Info is
      Info : Aclida.CLI.Arguments.Type_Info := Get_Type_Info (Enum_Argument (Arg));
   begin
      Info.Kind := Aclida.CLI.Arguments.Kind_Boolean;
      Info.Yes_No_Form := Arg.Toggles.Yes_No_On;
      Info.Numeric_Form := Arg.Toggles.Numeric_On;
      Info.On_Off_Form := Arg.Toggles.On_Off_On;
      return Info;
   end Get_Type_Info;

   ---------------------------------------------------------------------------
   --  Boolean_Option Overrides  @relation(llr_40_typed_booleans.5)
   ---------------------------------------------------------------------------

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      if not Parse_Form (Value, Arg.Toggles, Parsed) then
         Outcome :=
           Aclida.CLI.Types.Validation_Failure
             (Invalid_Message (Value, Forms (Arg.Toggles, Quoted => True, With_Aliases => True)));
         return;
      end if;
      declare
         Text : constant String_Type := To_String_Type (T'Image (Parsed));
      begin
         Aclida.CLI.Arguments.Add_Value_From_Ingress
           (Aclida.CLI.Arguments.Argument (Arg), Text, To_UTF_8 (Text), Outcome);
         if Validation_Results.Is_Ok (Outcome) then
            Value_Vectors.Append (Arg.Typed_Values, Parsed);
            Raw_Strings.Append (Arg.Raws, To_UTF_8 (Text));
         end if;
      end;
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Boolean_Option; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      if not Parse_Form (Value, Arg.Toggles, Parsed) then
         Outcome :=
           Aclida.CLI.Types.Validation_Failure
             (Invalid_Message (Value, Forms (Arg.Toggles, Quoted => True, With_Aliases => True)));
         return;
      end if;
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Aclida.CLI.Arguments.Argument (Arg), Value, Raw, Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Option) return String_Type is
   begin
      return Forms (Arg.Toggles, Quoted => False, With_Aliases => False);
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Boolean_Option) return Aclida.CLI.Arguments.Allowed_Value_Details is
   begin
      return Get_Allowed_Values_Detailed (Enum_Option (Arg));
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Boolean_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
   begin
      return Built_In_Words (Arg.Toggles);
   end Get_Completion_Values;

   overriding
   function Get_Accepted_Values (Arg : Boolean_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
   begin
      return Accepted_Words (Arg.Toggles, Get_Accepted_Values (Enum_Option (Arg)));
   end Get_Accepted_Values;

   overriding
   function Get_Type_Info (Arg : Boolean_Option) return Aclida.CLI.Arguments.Type_Info is
      Info : Aclida.CLI.Arguments.Type_Info := Get_Type_Info (Enum_Option (Arg));
   begin
      Info.Kind := Aclida.CLI.Arguments.Kind_Boolean;
      Info.Yes_No_Form := Arg.Toggles.Yes_No_On;
      Info.Numeric_Form := Arg.Toggles.Numeric_On;
      Info.On_Off_Form := Arg.Toggles.On_Off_On;
      return Info;
   end Get_Type_Info;

   ---------------------------------------------------------------------------
   --  Factories  @relation(llr_40_typed_booleans.1)  @relation(llr_40_typed_booleans.3)
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False) return Argument_Access
   is
      Result : constant Boolean_Argument_Access := new Boolean_Argument;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Argument
        (Enum_Argument_Access (Result),
         Name,
         Description,
         Arity_In,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      return Argument_Access (Result);
   end Create_Argument;

   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access
   is
      Result : constant Boolean_Argument_Access := new Boolean_Argument;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Argument
        (Enum_Argument_Access (Result),
         Name,
         Description,
         Arity_In,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Argument;

   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   is
      Result : constant Boolean_Argument_Access := new Boolean_Argument;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Argument
        (Enum_Argument_Access (Result),
         Name,
         Description,
         Arity_In,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Argument;

   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant Boolean_Option_Access := new Boolean_Option;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Option
        (Enum_Option_Access (Result),
         Long_Name,
         Short_Name,
         Description,
         Arity_In,
         Delimiters,
         Word_Capture,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Inheritable,
         Occurrences,
         Required,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Argument_Access (Result);
   end Create_Option;

   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access
   is
      Result : constant Boolean_Option_Access := new Boolean_Option;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Option
        (Enum_Option_Access (Result),
         Long_Name,
         Short_Name,
         Description,
         Arity_In,
         Delimiters,
         Word_Capture,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Inheritable,
         Occurrences,
         Required,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Option;

   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Enable_Numeric      : Boolean := True;
      Enable_Yes_No       : Boolean := True;
      Enable_On_Off       : Boolean := True;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Aclida.CLI.Arguments.Category_Access := null;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
      Required            : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   is
      Result : constant Boolean_Option_Access := new Boolean_Option;
   begin
      Result.Toggles := (Numeric_On => Enable_Numeric, Yes_No_On => Enable_Yes_No, On_Off_On => Enable_On_Off);
      Initialize_Option
        (Enum_Option_Access (Result),
         Long_Name,
         Short_Name,
         Description,
         Arity_In,
         Delimiters,
         Word_Capture,
         Is_Deprecated,
         Deprecation_Message,
         Group_ID,
         Category,
         Hidden,
         Inheritable,
         Occurrences,
         Required,
         Value_Hint,
         Completion_Provider,
         Env_Name,
         Env_Is_Explicit,
         Sensitive,
         Allow_Empty_Env);
      Result.Default_Values := Defaults;
      return Argument_Access (Result);
   end Create_Option;

end Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms;
