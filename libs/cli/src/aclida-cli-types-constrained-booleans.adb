-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms;

package body Aclida.CLI.Types.Constrained.Booleans
  with SPARK_Mode => Off
is

   --  I18N-LOCALIZATION (§4.6.X, ctxt "error", D4): the boolean env-var
   --  conversion-failure message is routed through the seam and returned as
   --  the failure outcome (ADR-0041; the source boundary appends it);
   --  slot 2 carries the per-entity allowed-values description AS-IS.
   --  Identity composes exactly today's bytes (FUNC-I18N-003).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  The typed Boolean positional and option factories (llr_40_typed_booleans)
   --  are the Boolean_Forms child of the enumeration instance Bool_Enums.
   package Bool_Forms is new Bool_Enums.Boolean_Forms (False_Value => False, True_Value => True);

   function Invalid_Enum_Message (Value : String_Type; Allowed : String_Type) return String_Type is
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "value '{0}' is not one of the allowed values: {1}",
           Ctxt    => "error",
           Params  => [Value, Allowed],
           Default =>
             To_String_Type ("value '") & Value & To_String_Type ("' is not one of the allowed values: ") & Allowed);
   end Invalid_Enum_Message;

   ---------------------------------------------------------------------------
   --  Body-Local: Per-Entity Alias Flags  @relation(FUNC-ENV-007)
   ---------------------------------------------------------------------------

   --  Replaces the generic-level global Alias_Map with per-entity Boolean flags,
   --  preventing alias state from leaking across independently-configured entities.
   type Boolean_Value_Env_Var is new Bool_Enums.Enumeration_Environment_Variable with record
      Numeric_Enabled : Boolean := False;
      Yes_No_Enabled  : Boolean := False;
      On_Off_Enabled  : Boolean := False;
   end record;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Value_Env_Var; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Value_Env_Var;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   --  Help description: emit canonical "true"/"false" grouped with any enabled
   --  alias forms, e.g. "true/yes/1/on, false/no/0/off" when all three alias
   --  groups are active. Disabled groups are omitted so the displayed values
   --  match what Add_Value_From_String will actually accept.
   --  @relation(FUNC-ENV-007) @relation(FUNC-HELP-007)
   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Value_Env_Var) return String_Type;

   function Forms (Arg : Boolean_Value_Env_Var'Class; Quoted : Boolean) return String_Type;

   --  Typed-value facts: Kind_Boolean and the alias groups in effect.
   --  @relation(FUNC-ENV-007) @relation(FUNC-HELP-007)
   overriding
   function Get_Type_Info (Arg : Boolean_Value_Env_Var) return Aclida.CLI.Arguments.Type_Info;

   --  "true", "false" and the forms in effect (FUNC-DIAG-008).
   overriding
   function Get_Accepted_Values (Arg : Boolean_Value_Env_Var) return Aclida.CLI.Arguments.String_Type_Vectors.Vector;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Boolean_Value_Env_Var; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Lower      : constant String_Type := Simple_To_Lower (Value);
      Translated : String_Type := Value;
   begin
      if Arg.Numeric_Enabled and then (Lower = To_String_Type ("1") or else Lower = To_String_Type ("0")) then
         Translated := (if Lower = To_String_Type ("1") then To_String_Type ("true") else To_String_Type ("false"));
      elsif Arg.Yes_No_Enabled and then (Lower = To_String_Type ("yes") or else Lower = To_String_Type ("no")) then
         Translated := (if Lower = To_String_Type ("yes") then To_String_Type ("true") else To_String_Type ("false"));
      elsif Arg.On_Off_Enabled and then (Lower = To_String_Type ("on") or else Lower = To_String_Type ("off")) then
         Translated := (if Lower = To_String_Type ("on") then To_String_Type ("true") else To_String_Type ("false"));
      end if;

      Bool_Enums.Add_Value_From_String (Bool_Enums.Enumeration_Environment_Variable (Arg), Translated, Outcome);
      if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
         --  Replace the parent's canonical-only "Valid values are: ..." with
         --  one that reflects the per-entity alias groups actually in effect.
         Outcome := Aclida.CLI.Types.Validation_Failure (Invalid_Enum_Message (Value, Forms (Arg, Quoted => True)));
      end if;
   end Add_Value_From_String;

   --  The forms in effect, "true/yes/1/on, false/no/0/off"; with Quoted,
   --  each form is between single quotes, as in the diagnostics
   --  (FUNC-DIAG-010).
   function Forms (Arg : Boolean_Value_Env_Var'Class; Quoted : Boolean) return String_Type is
      function Q (S : String) return String_Type
      is (if Quoted then To_String_Type ("'" & S & "'") else To_String_Type (S));
      Slash       : constant String_Type := To_String_Type ("/");
      True_Forms  : String_Type := Q ("true");
      False_Forms : String_Type := Q ("false");
   begin
      if Arg.Yes_No_Enabled then
         True_Forms := True_Forms & Slash & Q ("yes");
         False_Forms := False_Forms & Slash & Q ("no");
      end if;
      if Arg.Numeric_Enabled then
         True_Forms := True_Forms & Slash & Q ("1");
         False_Forms := False_Forms & Slash & Q ("0");
      end if;
      if Arg.On_Off_Enabled then
         True_Forms := True_Forms & Slash & Q ("on");
         False_Forms := False_Forms & Slash & Q ("off");
      end if;
      return True_Forms & To_String_Type (", ") & False_Forms;
   end Forms;

   overriding
   function Get_Allowed_Values_Description (Arg : Boolean_Value_Env_Var) return String_Type
   is (Forms (Arg, Quoted => False));

   overriding
   function Get_Accepted_Values (Arg : Boolean_Value_Env_Var) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      use Aclida.CLI.Arguments.String_Type_Vectors;
      Values : Vector;

      procedure Pair (T, F : String) is
      begin
         Append (Values, To_String_Type (T));
         Append (Values, To_String_Type (F));
      end Pair;
   begin
      Pair ("true", "false");
      if Arg.Yes_No_Enabled then
         Pair ("yes", "no");
      end if;
      if Arg.Numeric_Enabled then
         Pair ("1", "0");
      end if;
      if Arg.On_Off_Enabled then
         Pair ("on", "off");
      end if;
      return Values;
   end Get_Accepted_Values;

   ---------------------------------------------------------------------------
   --  Boolean Bodies  @relation(FUNC-ENV-002)  @relation(FUNC-ENV-007)
   ---------------------------------------------------------------------------

   --  The facts of the underlying Boolean enumeration (validators, case
   --  insensitivity) recast as Kind, without the enumeration values.
   function Boolean_Type_Info
     (Var : Bool_Enums.Enumeration_Environment_Variable'Class; Kind : Aclida.CLI.Arguments.Value_Type_Kind)
      return Aclida.CLI.Arguments.Type_Info
   is
      Info : Aclida.CLI.Arguments.Type_Info :=
        Bool_Enums.Get_Type_Info (Bool_Enums.Enumeration_Environment_Variable (Var));
   begin
      Info.Kind := Kind;
      Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors.Clear (Info.Values);
      return Info;
   end Boolean_Type_Info;

   overriding
   function Get_Type_Info (Arg : Boolean_Value_Env_Var) return Aclida.CLI.Arguments.Type_Info is
      Info : Aclida.CLI.Arguments.Type_Info := Boolean_Type_Info (Arg, Aclida.CLI.Arguments.Kind_Boolean);
   begin
      Info.Yes_No_Form := Arg.Yes_No_Enabled;
      Info.Numeric_Form := Arg.Numeric_Enabled;
      Info.On_Off_Form := Arg.On_Off_Enabled;
      return Info;
   end Get_Type_Info;

   --  An alias (1, yes, on, ...) is translated to its canonical text; the typed value and the text are stored by the
   --  enumeration's ingress, with the received octets Raw as raw value (ADR-0045 section 4, decision A5). The call
   --  converts the view to the parent type: a static call to the enumeration's ingress, not a dispatching one.
   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Boolean_Value_Env_Var;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Lower      : constant String_Type := Simple_To_Lower (Value);
      Translated : String_Type := Value;
   begin
      if Arg.Numeric_Enabled and then (Lower = To_String_Type ("1") or else Lower = To_String_Type ("0")) then
         Translated := (if Lower = To_String_Type ("1") then To_String_Type ("true") else To_String_Type ("false"));
      elsif Arg.Yes_No_Enabled and then (Lower = To_String_Type ("yes") or else Lower = To_String_Type ("no")) then
         Translated := (if Lower = To_String_Type ("yes") then To_String_Type ("true") else To_String_Type ("false"));
      elsif Arg.On_Off_Enabled and then (Lower = To_String_Type ("on") or else Lower = To_String_Type ("off")) then
         Translated := (if Lower = To_String_Type ("on") then To_String_Type ("true") else To_String_Type ("false"));
      end if;

      Bool_Enums.Add_Value_From_Ingress (Bool_Enums.Enumeration_Environment_Variable (Arg), Translated, Raw, Outcome);
      if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
         Outcome := Aclida.CLI.Types.Validation_Failure (Invalid_Enum_Message (Value, Forms (Arg, Quoted => True)));
      end if;
   end Add_Value_From_Ingress;

   overriding
   function Get_Type_Info (Var : Boolean_Presence_Environment_Variable) return Aclida.CLI.Arguments.Type_Info is
      Info : Aclida.CLI.Arguments.Type_Info := Boolean_Type_Info (Var, Aclida.CLI.Arguments.Kind_Boolean_Presence);
   begin
      Info.Presence_Means := Var.Presence_Means_Flag;
      return Info;
   end Get_Type_Info;

   function Get_Presence_Means (Var : Boolean_Presence_Environment_Variable) return Boolean is
   begin
      return Var.Presence_Means_Flag;
   end Get_Presence_Means;

   overriding
   function Get_Allowed_Values_Description (Var : Boolean_Presence_Environment_Variable) return String_Type is
      Presence    : constant Boolean := Var.Presence_Means_Flag;
      Allow_Empty : constant Boolean :=
        Aclida.CLI.Arguments.Has_Allow_Empty_Env (Aclida.CLI.Arguments.Abstract_Argument'Class (Var));
      T_Val       : constant String_Type := (if Presence then To_String_Type ("true") else To_String_Type ("false"));
      F_Val       : constant String_Type := (if Presence then To_String_Type ("false") else To_String_Type ("true"));
   begin
      if Allow_Empty then
         return To_String_Type ("present => ") & T_Val & To_String_Type (", unset => ") & F_Val;
      else
         return To_String_Type ("non-empty => ") & T_Val & To_String_Type (", empty/unset => ") & F_Val;
      end if;
   end Get_Allowed_Values_Description;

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
   is
      Result : constant Argument_Access := new Boolean_Value_Env_Var;
   begin
      Boolean_Value_Env_Var (Result.all).Numeric_Enabled := Enable_Numeric;
      Boolean_Value_Env_Var (Result.all).Yes_No_Enabled := Enable_Yes_No;
      Boolean_Value_Env_Var (Result.all).On_Off_Enabled := Enable_On_Off;
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Result;
   end Create_Environment_Variable;

   function Create_Presence_Environment_Variable
     (Name            : String_Type;
      Presence_Means  : Boolean;
      Description     : String_Type := Empty_String;
      Allow_Empty_Env : Boolean := False;
      Group_ID        : String_Type := Empty_String;
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False) return Argument_Access
   is
      Result : constant Argument_Access := new Boolean_Presence_Environment_Variable;
   begin
      Boolean_Presence_Environment_Variable (Result.all).Presence_Means_Flag := Presence_Means;
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arguments.Optional_Single_Arity);
      Aclida.CLI.Arguments.Set_Group_ID (Aclida.CLI.Arguments.Abstract_Argument (Result.all), Group_ID);
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      return Result;
   end Create_Presence_Environment_Variable;

   ---------------------------------------------------------------------------
   --  Argument and Option Factories  @relation(llr_40_typed_booleans.1)
   --  Delegated to the Boolean_Forms child (realisation, llr_40_typed_booleans.3..9)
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
      Allow_Empty_Env     : Boolean := False) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Argument
          (Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
      Default             : Boolean) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Argument
          (Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
           Allow_Empty_Env,
           Default);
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
      Defaults            : Bool_Enums.Value_Vector) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Argument
          (Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
           Allow_Empty_Env,
           Defaults);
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
      Default_Hint        : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Option
          (Long_Name,
           Short_Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
           Allow_Empty_Env,
           Default_Hint);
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
      Default             : Boolean) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Option
          (Long_Name,
           Short_Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
           Allow_Empty_Env,
           Default);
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
      Defaults            : Bool_Enums.Value_Vector) return Argument_Access is
   begin
      return
        Bool_Forms.Create_Option
          (Long_Name,
           Short_Name,
           Description,
           Arity_In,
           Enable_Numeric,
           Enable_Yes_No,
           Enable_On_Off,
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
           Allow_Empty_Env,
           Defaults);
   end Create_Option;

end Aclida.CLI.Types.Constrained.Booleans;
