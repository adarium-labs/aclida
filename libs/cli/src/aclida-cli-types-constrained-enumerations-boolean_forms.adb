-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Ingress;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Text_Seam;
with Aclida.UTF_8_Storage;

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
   package Aclida_Storage renames Aclida.UTF_8_Storage;
   package Seam renames Aclida.CLI.Text_Seam;

   ---------------------------------------------------------------------------
   --  Declaration Types  @relation(llr_40_typed_booleans.3)
   ---------------------------------------------------------------------------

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
     (Arg     : in out Boolean_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  The framework dispatches the String_Type primitives (Abstract_Argument profile); these
   --  override them so that the form translation of Boolean_Argument runs, not Enum_Argument's.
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
     (Arg : in out Boolean_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  String_Type primitives, as for Boolean_Argument above.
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
   function Parse_Form (Value : Aclida.UTF_8.UTF_8_String; Set : Toggle_Set; Parsed : out T) return Boolean is
      Lower : constant Aclida.UTF_8.UTF_8_String := To_UTF_8 (Simple_To_Lower (To_String_Type (Value)));
      Found : Boolean;
   begin
      if Lower = "true" then
         Parsed := True_Value;
         return True;
      elsif Lower = "false" then
         Parsed := False_Value;
         return True;
      elsif Set.Numeric_On and then Lower = "1" then
         Parsed := True_Value;
         return True;
      elsif Set.Numeric_On and then Lower = "0" then
         Parsed := False_Value;
         return True;
      elsif Set.Yes_No_On and then Lower = "yes" then
         Parsed := True_Value;
         return True;
      elsif Set.Yes_No_On and then Lower = "no" then
         Parsed := False_Value;
         return True;
      elsif Set.On_Off_On and then Lower = "on" then
         Parsed := True_Value;
         return True;
      elsif Set.On_Off_On and then Lower = "off" then
         Parsed := False_Value;
         return True;
      end if;

      Find_Registered_Alias (Value, Found, Parsed);
      return Found;
   end Parse_Form;

   procedure Append_Word
     (Words : in out Aclida.CLI.Arguments.String_Type_Vectors.Vector; Text : Aclida.UTF_8.UTF_8_String) is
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
   function Joined
     (Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector; Quoted : Boolean) return Aclida.UTF_8.UTF_8_String
   is
      Result : Aclida_Storage.Stored_String;
      First  : Boolean := True;
   begin
      for Word of Words loop
         if not First then
            Aclida_Storage.Append (Result, "/");
         end if;
         if Quoted then
            Aclida_Storage.Append (Result, "'");
         end if;
         Aclida_Storage.Append (Result, To_UTF_8 (Word));
         if Quoted then
            Aclida_Storage.Append (Result, "'");
         end if;
         First := False;
      end loop;
      return Aclida_Storage.Value (Result);
   end Joined;

   --  "true/yes/1/on, false/no/0/off" (the enumeration list convention).
   function Forms (Set : Toggle_Set; Quoted : Boolean; With_Aliases : Boolean) return Aclida.UTF_8.UTF_8_String is
      True_Words  : constant Aclida.CLI.Arguments.String_Type_Vectors.Vector := Spellings (Set, True, With_Aliases);
      False_Words : constant Aclida.CLI.Arguments.String_Type_Vectors.Vector := Spellings (Set, False, With_Aliases);
   begin
      return Joined (True_Words, Quoted) & (", ") & Joined (False_Words, Quoted);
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

   function Contains_Word
     (Words : Aclida.CLI.Arguments.String_Type_Vectors.Vector; Word : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      for Item of Words loop
         if To_UTF_8 (Item) = Word then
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
         if not Contains_Word (Words, To_UTF_8 (Item)) then
            Aclida.CLI.Arguments.String_Type_Vectors.Append (Words, Item);
         end if;
      end loop;
      return Words;
   end Accepted_Words;

   function Invalid_Message
     (Value : Aclida.UTF_8.UTF_8_String; Allowed : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return
        Seam.To_UTF_8_Text
          (I18n_Calls.Tr_Template
             (Msgid   => "value '{0}' is not one of the allowed values: {1}",
              Ctxt    => "error",
              Params  => [To_String_Type (Value), To_String_Type (Allowed)],
              Default => To_String_Type ("value '" & Value & "' is not one of the allowed values: " & Allowed)));
   end Invalid_Message;

   ---------------------------------------------------------------------------
   --  Boolean_Argument Overrides  @relation(llr_40_typed_booleans.5)
   ---------------------------------------------------------------------------

   procedure Parse_And_Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Toggles : Toggle_Set;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Form_Text_Limit;
      Parsed  : out T;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Parse_Form (Value, Toggles, Parsed) then
         Outcome :=
           Aclida.CLI.Types.Validation_Failure
             (To_String_Type (Invalid_Message (Value, Forms (Toggles, Quoted => True, With_Aliases => True))));
         return;
      end if;
      if Value'Length > Limit then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type ("argument value exceeds the length limit"));
         return;
      end if;
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg, To_String_Type (Value), Raw, Outcome);
   end Parse_And_Store;

   procedure Parse_Text_And_Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Toggles : Toggle_Set;
      Value   : String_Type;
      Limit   : Natural;
      Parsed  : out T;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Seam.To_UTF_8_Text (Value);
         begin
            Parse_And_Store (Arg, Toggles, Text, Text, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, Parsed, Outcome);
         end;
      else
         Parsed := T'First;
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      end if;
   end Parse_Text_And_Store;

   procedure Parse_Ingress_And_Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Toggles : Toggle_Set;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Parsed  : out T;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Limit) then
         Parse_And_Store
           (Arg, Toggles, Seam.To_UTF_8_Text (Value), Raw, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, Parsed, Outcome);
      else
         Parsed := T'First;
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      end if;
   end Parse_Ingress_And_Store;

   --  A rejected token leaves the argument unchanged (ADR-0041).  The
   --  rejection names the effective set, registered aliases included.
   overriding
   procedure Add_Value_From_String
     (Arg     : in out Boolean_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      --  The value's text is the canonical form of the parsed value; its raw copy is that text.
      Parse_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Value,
         Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Value);
      end if;
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Raw,
         Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_Text_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Aclida.CLI.Ingress.Argv_Limit,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Seam.To_UTF_8_Text (Value));
      end if;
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
      Parse_Ingress_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Raw,
         Aclida.CLI.Ingress.Argv_Limit,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Argument) return String_Type is
   begin
      return To_String_Type (Forms (Arg.Toggles, Quoted => False, With_Aliases => False));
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
     (Arg : in out Boolean_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Value,
         Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Value);
      end if;
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Raw,
         Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_Text_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Aclida.CLI.Ingress.Argv_Limit,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Seam.To_UTF_8_Text (Value));
      end if;
   end Add_Value_From_String;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Option;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed : T;
   begin
      Parse_Ingress_And_Store
        (Aclida.CLI.Arguments.Argument (Arg),
         Arg.Toggles,
         Value,
         Raw,
         Aclida.CLI.Ingress.Argv_Limit,
         Parsed,
         Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Add_Value_From_Ingress;

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Option) return String_Type is
   begin
      return To_String_Type (Forms (Arg.Toggles, Quoted => False, With_Aliases => False));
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
