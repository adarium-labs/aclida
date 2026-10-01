-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-PARSE-002)
--    @relation(FUNC-PARSE-004)
--    @relation(FUNC-PARSE-010)
--    @relation(FUNC-PARSE-016)
--    @relation(FUNC-PARSE-024)
--    @relation(FUNC-PARSE-025)
--    @relation(FUNC-PARSE-026)
--    @relation(FUNC-SHELL-014)
--    @relation(FUNC-VAL-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)

with Ada.Containers;

package body Aclida.CLI.Arguments is

   ---------------------------------------------------------------------------
   --  Common Primitives (Non-Abstract) for Abstract_Argument
   ---------------------------------------------------------------------------

   function Get_Name (Argument_Instance : access Abstract_Argument) return String_Type is
   begin
      return Argument_Instance.Name;
   end Get_Name;

   function Get_Description (Argument_Instance : access Abstract_Argument) return String_Type is
   begin
      return Argument_Instance.Description;
   end Get_Description;

   function Is_Required (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Aclida.CLI.Arity.Minimum_Required (Argument_Instance.Argument_Arity) > 0;
   end Is_Required;

   function Is_Variadic (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Aclida.CLI.Arity.Maximum_Allowed (Argument_Instance.Argument_Arity) > 1;
   end Is_Variadic;

   function Get_Arity (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Arity.Arity is
   begin
      return Argument_Instance.Argument_Arity;
   end Get_Arity;

   --  @relation(FUNC-SHELL-014) @relation(FUNC-PARSE-025)
   function Is_Repeatable
     (Argument_Instance : Argument_Access; Root_Default : Aclida.CLI.Occurrences.Occurrence_Policy) return Boolean
   is
      use type Aclida.CLI.Occurrences.Occurrence_Declaration;
   begin
      return
        (Is_Option (Argument_Instance) or else Is_Flag (Argument_Instance))
        and then Effective_Occurrences (Argument_Instance, Root_Default) /= Aclida.CLI.Occurrences.Single;
   end Is_Repeatable;

   ---------------------------------------------------------------------------
   --  Property Setters (for derived type initialization)
   ---------------------------------------------------------------------------

   procedure Set_Name (Argument_Instance : in out Abstract_Argument'Class; Name : String_Type) is
   begin
      Argument_Instance.Name := Name;
   end Set_Name;

   procedure Set_Description (Argument_Instance : in out Abstract_Argument'Class; Description : String_Type) is
   begin
      Argument_Instance.Description := Description;
   end Set_Description;

   procedure Set_Arity (Argument_Instance : in out Abstract_Argument'Class; Arity_In : Aclida.CLI.Arity.Arity) is
   begin
      Argument_Instance.Argument_Arity := Arity_In;
   end Set_Arity;

   ---------------------------------------------------------------------------
   --  Occurrence Policy (FUNC-PARSE-025)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-025)
   procedure Set_Occurrences
     (Argument_Instance : in out Abstract_Argument'Class; Declared : Aclida.CLI.Occurrences.Occurrence_Declaration) is
   begin
      Argument_Instance.Occurrences := Declared;
   end Set_Occurrences;

   --  @relation(FUNC-PARSE-025)
   function Get_Declared_Occurrences
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Occurrences.Occurrence_Declaration is
   begin
      return Argument_Instance.Occurrences;
   end Get_Declared_Occurrences;

   --  @relation(FUNC-PARSE-025)
   function Effective_Occurrences
     (Argument_Instance : Argument_Access; Root_Default : Aclida.CLI.Occurrences.Occurrence_Policy)
      return Aclida.CLI.Occurrences.Occurrence_Policy is
   begin
      if Is_Option (Argument_Instance) or else Is_Flag (Argument_Instance) then
         return Aclida.CLI.Occurrences.Effective (Argument_Instance.Occurrences, Root_Default);
      else
         return Aclida.CLI.Occurrences.Single;
      end if;
   end Effective_Occurrences;

   ---------------------------------------------------------------------------
   --  Group Support
   ---------------------------------------------------------------------------

   procedure Set_Group_ID (Argument_Instance : in out Abstract_Argument; Group_ID : String_Type) is
   begin
      Argument_Instance.Group_ID := Group_ID;
   end Set_Group_ID;

   function Get_Group_ID (Argument_Instance : access Abstract_Argument) return String_Type is
   begin
      return Argument_Instance.Group_ID;
   end Get_Group_ID;

   ---------------------------------------------------------------------------
   --  Category Support (for Help Organization)
   ---------------------------------------------------------------------------

   procedure Set_Category (Argument_Instance : in out Abstract_Argument'Class; Category : Category_Access) is
   begin
      Argument_Instance.Category := Category;
   end Set_Category;

   function Get_Category (Argument_Instance : access Abstract_Argument) return Category_Access is
   begin
      return Argument_Instance.Category;
   end Get_Category;

   function Has_Category (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Category /= null;
   end Has_Category;

   ---------------------------------------------------------------------------
   --  Deprecation Support
   ---------------------------------------------------------------------------

   function Is_Deprecated (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Is_Deprecated;
   end Is_Deprecated;

   function Get_Deprecation_Message (Argument_Instance : access Abstract_Argument) return String_Type is
   begin
      return Argument_Instance.Deprecation_Message;
   end Get_Deprecation_Message;

   procedure Set_Deprecated (Argument_Instance : in out Abstract_Argument'Class; Value : Boolean) is
   begin
      Argument_Instance.Is_Deprecated := Value;
   end Set_Deprecated;

   procedure Set_Deprecation_Message (Argument_Instance : in out Abstract_Argument'Class; Message : String_Type) is
   begin
      Argument_Instance.Deprecation_Message := Message;
   end Set_Deprecation_Message;

   procedure Set_List_Delimiter (Argument_Instance : in out Abstract_Argument'Class; Delimiter : Character_Type) is
   begin
      Argument_Instance.List_Delimiter := Delimiter;
   end Set_List_Delimiter;

   function Get_List_Delimiter (Argument_Instance : access Abstract_Argument) return Character_Type is
   begin
      return Argument_Instance.List_Delimiter;
   end Get_List_Delimiter;

   ---------------------------------------------------------------------------
   --  Hidden Argument Support
   ---------------------------------------------------------------------------

   function Is_Hidden (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Hidden;
   end Is_Hidden;

   procedure Set_Hidden (Argument_Instance : in out Abstract_Argument'Class; Value : Boolean) is
   begin
      Argument_Instance.Hidden := Value;
   end Set_Hidden;

   function Is_Inheritable (Argument_Instance : Argument_Access) return Boolean is
   begin
      if Argument_Instance.all in Option'Class then
         return Option'Class (Argument_Instance.all).Inheritable;
      elsif Argument_Instance.all in Flag'Class then
         return Flag'Class (Argument_Instance.all).Inheritable;
      else
         --  Positional arguments: always inheritable (no-op for help filtering)
         return True;
      end if;
   end Is_Inheritable;

   procedure Set_Inheritable (Argument_Instance : Argument_Access; Inheritable : Boolean) is
   begin
      if Argument_Instance.all in Option'Class then
         Option'Class (Argument_Instance.all).Inheritable := Inheritable;
      elsif Argument_Instance.all in Flag'Class then
         Flag'Class (Argument_Instance.all).Inheritable := Inheritable;
      end if;
   --  No-op for positional arguments
   end Set_Inheritable;

   ---------------------------------------------------------------------------
   --  Completion Support
   ---------------------------------------------------------------------------

   procedure Set_Value_Hint
     (Argument_Instance : in out Abstract_Argument'Class; Hint : Aclida.CLI.Completion.Value_Hint_Kind) is
   begin
      Argument_Instance.Value_Hint := Hint;
   end Set_Value_Hint;

   function Get_Value_Hint (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Completion.Value_Hint_Kind
   is
   begin
      return Argument_Instance.Value_Hint;
   end Get_Value_Hint;

   procedure Set_Completion_Provider
     (Argument_Instance : in out Abstract_Argument'Class; Provider : Aclida.CLI.Completion.Completion_Provider_Access)
   is
   begin
      Argument_Instance.Completion_Provider := Provider;
   end Set_Completion_Provider;

   function Get_Completion_Provider
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Completion.Completion_Provider_Access is
   begin
      return Argument_Instance.Completion_Provider;
   end Get_Completion_Provider;

   ---------------------------------------------------------------------------
   --  Help Generation Primitives
   ---------------------------------------------------------------------------

   function Get_Allowed_Values_Description (Argument_Instance : Abstract_Argument) return String_Type is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base implementation returns generic placeholder.
      --  Derived types override to provide type-specific descriptions.
      return To_String_Type ("");
   end Get_Allowed_Values_Description;

   function Get_Allowed_Values_Detailed (Argument_Instance : Abstract_Argument) return Allowed_Value_Details is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base implementation returns an empty vector, so the help renderer
      --  falls back to the single-line Get_Allowed_Values_Description form.
      --  Constrained enumeration entity types override this.  @relation(FUNC-CE-002)
      return Allowed_Value_Detail_Vectors.Empty_Vector;
   end Get_Allowed_Values_Detailed;

   function Get_Completion_Values (Argument_Instance : Abstract_Argument) return String_Type_Vectors.Vector is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Constrained strings override this with their Allow_Values list.
      --  @relation(FUNC-SHELL-019)
      return String_Type_Vectors.Empty_Vector;
   end Get_Completion_Values;

   function Get_Accepted_Values (Argument_Instance : Abstract_Argument) return String_Type_Vectors.Vector is
   begin
      return Abstract_Argument'Class (Argument_Instance).Get_Completion_Values;
   end Get_Accepted_Values;

   ---------------------------------------------------------------------------
   --  Argument Type Implementation
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Argument_Instance : access Argument) return Boolean is
      use type Ada.Containers.Count_Type;
   begin
      return String_Type_Vectors.Length (Argument_Instance.Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String (Argument_Instance : in out Argument; Value : String_Type) is
   begin
      String_Type_Vectors.Append (Argument_Instance.Values, Value);
   end Add_Value_From_String;

   overriding
   procedure Reset (Argument_Instance : in out Argument) is
   begin
      String_Type_Vectors.Clear (Argument_Instance.Values);
   end Reset;

   ---------------------------------------------------------------------------
   --  Option Type Implementation
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-026)
   procedure Set_Required (Argument_Instance : in out Option'Class; Required : Boolean) is
   begin
      Argument_Instance.Required := Required;
   end Set_Required;

   --  @relation(FUNC-PARSE-026)
   overriding
   function Is_Required (Argument_Instance : access Option) return Boolean is
   begin
      return Argument_Instance.Required;
   end Is_Required;

   overriding
   procedure Validate (Argument_Instance : access Argument) is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base validation is a no-op.
      --  Typed arguments override with type-specific validation.
      null;
   end Validate;

   ---------------------------------------------------------------------------
   --  Flag Type Implementation
   ---------------------------------------------------------------------------

   function New_Flag
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : String_Type := Empty_String;
      Default_Value       : Boolean := False;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : Category_Access := null;
      No_Negation         : Boolean := False;
      Hide_Default_Value  : Boolean := False;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default)
      return Flag_Access
   is
      Result : constant Flag_Access := new Flag;
   begin
      Result.Name := Long_Name;
      Result.Description := Description;
      Result.Argument_Arity := Flag_Arity_Constant;
      Result.Is_Deprecated := Is_Deprecated;
      Result.Deprecation_Message := Deprecation_Message;
      Result.Group_ID := Group_ID;
      Result.Category := Category;
      Result.Hidden := Hidden;
      Result.Inheritable := Inheritable;
      Result.Short_Name := Short_Name;
      Result.Default_Value := Default_Value;
      Result.No_Negation := No_Negation;
      Result.Hide_Default_Value := Hide_Default_Value;
      Result.Occurrences := Occurrences;
      return Result;
   end New_Flag;

   overriding
   function Is_Set (Flag_Instance : access Flag) return Boolean is
   begin
      return Flag_Instance.Set;
   end Is_Set;

   overriding
   procedure Add_Value_From_String (Flag_Instance : in out Flag; Value : String_Type) is
      pragma Unreferenced (Value);
   begin
      --  For flags, adding a value means the flag was specified.
      --  The Value parameter is ignored (flags don't take values).
      Flag_Instance.Set := True;
      Flag_Instance.Value := True;
      Flag_Instance.Occurrence_Count := Flag_Instance.Occurrence_Count + 1;
   end Add_Value_From_String;

   overriding
   procedure Reset (Flag_Instance : in out Flag) is
   begin
      Flag_Instance.Set := False;
      Flag_Instance.Value := False;
      Flag_Instance.Occurrence_Count := 0;
   end Reset;

   overriding
   procedure Validate (Flag_Instance : access Flag) is
      pragma Unreferenced (Flag_Instance);
   begin
      --  Flags don't require validation - they're always valid.
      null;
   end Validate;

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Flag) return String_Type is
   begin
      if Flag_Instance.Default_Value then
         return To_String_Type ("true");
      else
         return To_String_Type ("false");
      end if;
   end Get_Default_Value_As_String;

   --  @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-025)
   procedure Set_Flag_Value (Flag_Instance : in out Flag; Value : Boolean) is
   begin
      Flag_Instance.Set := True;
      Flag_Instance.Value := Value;
      if Value then
         Flag_Instance.Occurrence_Count := Flag_Instance.Occurrence_Count + 1;
      end if;
   end Set_Flag_Value;

   ---------------------------------------------------------------------------
   --  Value Accessors for Argument/Option
   ---------------------------------------------------------------------------

   function Get_Value (Argument_Instance : Argument_Access) return String_Type is
   begin
      if Argument_Instance.all in Argument'Class then
         declare
            Arg : constant access Argument'Class := Argument'Class (Argument_Instance.all)'Access;
         begin
            if String_Type_Vectors.Is_Empty (Arg.Values) then
               return Empty_String;
            else
               return String_Type_Vectors.First_Element (Arg.Values);
            end if;
         end;
      else
         return Empty_String;
      end if;
   end Get_Value;

   function Get_Values (Argument_Instance : Argument_Access) return String_Type_Vectors.Vector is
   begin
      if Argument_Instance.all in Argument'Class then
         declare
            Arg : constant access Argument'Class := Argument'Class (Argument_Instance.all)'Access;
         begin
            return Arg.Values;
         end;
      else
         return String_Type_Vectors.Empty_Vector;
      end if;
   end Get_Values;

   ---------------------------------------------------------------------------
   --  Value Accessors for Flag
   ---------------------------------------------------------------------------

   function Get_Flag (Flag_Instance : Flag_Access) return Boolean is
   begin
      if Flag_Instance.Set then
         --  Flag was explicitly set: value of the last applied spelling
         --  (True for --x / -x, False for --no-x)
         return Flag_Instance.Value;
      else
         --  Return default value
         return Flag_Instance.Default_Value;
      end if;
   end Get_Flag;

   function Get_Flag_Count (Flag_Instance : Flag_Access) return Natural is
   begin
      return Flag_Instance.Occurrence_Count;
   end Get_Flag_Count;

   function Get_Default_Value (Flag_Instance : Flag_Access) return Boolean is
   begin
      return Flag_Instance.Default_Value;
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Name Accessors for Options and Flags
   ---------------------------------------------------------------------------

   function Get_Long_Name (Argument_Instance : Argument_Access) return String_Type is
   begin
      return Argument_Instance.Name;
   end Get_Long_Name;

   function Get_Short_Name (Argument_Instance : Argument_Access) return Character_Type is
   begin
      if Argument_Instance.all in Option'Class then
         return Option'Class (Argument_Instance.all).Short_Name;
      elsif Argument_Instance.all in Flag'Class then
         return Flag'Class (Argument_Instance.all).Short_Name;
      else
         return Character_Type'Val (0);
      end if;
   end Get_Short_Name;

   function Get_Short_Name (Flag_Instance : Flag_Access) return Character_Type is
   begin
      return Flag_Instance.Short_Name;
   end Get_Short_Name;

   procedure Set_Short_Name (Argument_Instance : in out Option'Class; Short_Name : Character_Type) is
   begin
      Argument_Instance.Short_Name := Short_Name;
   end Set_Short_Name;

   ---------------------------------------------------------------------------
   --  Type Checking Functions
   ---------------------------------------------------------------------------

   function Is_Flag (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Flag'Class;
   end Is_Flag;

   function Is_Argument (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Argument'Class and then Argument_Instance.all not in Option'Class;
   end Is_Argument;

   function Is_Option (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Option'Class;
   end Is_Option;

   function Get_Display_Name (Argument_Instance : Argument_Access) return String_Type is
      Name : constant String_Type := Get_Name (Argument_Instance);
   begin
      if Is_Argument (Argument_Instance) then
         return To_String_Type ("<") & Name & To_String_Type (">");
      elsif Length (Name) > 0 then
         return To_String_Type ("--") & Name;
      else
         return To_String_Type ("-") & From_Character (Get_Short_Name (Argument_Instance));
      end if;
   end Get_Display_Name;

   ---------------------------------------------------------------------------
   --  Flag Display Control
   ---------------------------------------------------------------------------

   function Has_Negation_Suppressed (Flag_Instance : Flag_Access) return Boolean is
   begin
      return Flag_Instance.No_Negation;
   end Has_Negation_Suppressed;

   function Has_Negation_Suppressed (Argument_Instance : Argument_Access) return Boolean is
   begin
      if Argument_Instance.all in Flag'Class then
         return Flag'Class (Argument_Instance.all).No_Negation;
      else
         return False;
      end if;
   end Has_Negation_Suppressed;

   function Has_Default_Value_Hidden (Flag_Instance : Flag_Access) return Boolean is
   begin
      return Flag_Instance.Hide_Default_Value;
   end Has_Default_Value_Hidden;

   function Has_Default_Value_Hidden (Argument_Instance : Argument_Access) return Boolean is
   begin
      if Argument_Instance.all in Flag'Class then
         return Flag'Class (Argument_Instance.all).Hide_Default_Value;
      else
         return False;
      end if;
   end Has_Default_Value_Hidden;

   ---------------------------------------------------------------------------
   --  Environment Variable Binding — Stub bodies (FUNC-SHELL-002)
   --  Full implementations are added in the body phase.
   ---------------------------------------------------------------------------

   procedure Set_Env_Name (Argument_Instance : in out Abstract_Argument'Class; Name : String_Type) is
   begin
      Argument_Instance.Env_Name := Name;
      Argument_Instance.Env_Is_Explicit := True;
   end Set_Env_Name;

   function Get_Env_Name (Argument_Instance : access Abstract_Argument) return String_Type is
   begin
      return Argument_Instance.Env_Name;
   end Get_Env_Name;

   function Is_Env_Explicit (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Env_Is_Explicit;
   end Is_Env_Explicit;

   procedure Set_Sensitive (Argument_Instance : in out Abstract_Argument'Class; Sensitive : Boolean) is
   begin
      Argument_Instance.Sensitive := Sensitive;
   end Set_Sensitive;

   function Is_Sensitive (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Sensitive;
   end Is_Sensitive;

   procedure Set_Allow_Empty_Env (Argument_Instance : in out Abstract_Argument'Class; Allow : Boolean) is
   begin
      Argument_Instance.Allow_Empty_Env := Allow;
   end Set_Allow_Empty_Env;

   function Has_Allow_Empty_Env (Argument_Instance : access Abstract_Argument) return Boolean is
   begin
      return Argument_Instance.Allow_Empty_Env;
   end Has_Allow_Empty_Env;

   function Has_Allow_Empty_Env (Argument_Instance : Abstract_Argument'Class) return Boolean is
   begin
      return Argument_Instance.Allow_Empty_Env;
   end Has_Allow_Empty_Env;

   procedure Set_Value_Source
     (Argument_Instance : in out Abstract_Argument'Class; Source : Aclida.CLI.Value_Source.Value_Source) is
   begin
      Argument_Instance.Arg_Value_Source := Source;
   end Set_Value_Source;

   function Get_Value_Source (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Value_Source.Value_Source
   is
   begin
      return Argument_Instance.Arg_Value_Source;
   end Get_Value_Source;

end Aclida.CLI.Arguments;
