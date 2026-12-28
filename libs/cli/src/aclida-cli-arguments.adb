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

with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;

package body Aclida.CLI.Arguments is

   ---------------------------------------------------------------------------
   --  Declarative records with private UTF-8 texts (ADR-0045 A9)
   ---------------------------------------------------------------------------

   package body Type_Info_Text is

      function Text (Item : Texts; Name : Field) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item (Name));
      end Text;

      procedure Set_Text (Item : in out Texts; Name : Field; Value : Aclida.UTF_8.UTF_8_String) is
      begin
         Item (Name) := Aclida.UTF_8_Storage.To_Stored (Value);
      end Set_Text;

      function Make
        (Min_Text, Max_Text, Modulus_Text, Delta_Text : Aclida.UTF_8.UTF_8_String := "";
         Charset_Text, Forbidden_Charset_Text         : Aclida.UTF_8.UTF_8_String := "";
         Prefix_Text, Suffix_Text, Contains_Text      : Aclida.UTF_8.UTF_8_String := "") return Texts
      is
         Result : Texts := Empty_Texts;
      begin
         Set_Text (Result, Minimum, Min_Text);
         Set_Text (Result, Maximum, Max_Text);
         Set_Text (Result, Modulus, Modulus_Text);
         Set_Text (Result, Delta_Image, Delta_Text);
         Set_Text (Result, Charset, Charset_Text);
         Set_Text (Result, Forbidden_Charset, Forbidden_Charset_Text);
         Set_Text (Result, Prefix, Prefix_Text);
         Set_Text (Result, Suffix, Suffix_Text);
         Set_Text (Result, Contains, Contains_Text);
         return Result;
      end Make;

   end Type_Info_Text;

   package body Category_Text is

      function Make (Name_Value, Description_Value : Aclida.UTF_8.UTF_8_String) return Texts is
      begin
         return
           (Name_Text        => Aclida.UTF_8_Storage.To_Stored (Name_Value),
            Description_Text => Aclida.UTF_8_Storage.To_Stored (Description_Value));
      end Make;

      function Name (Item : Texts) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Name_Text);
      end Name;

      function Description (Item : Texts) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Description_Text);
      end Description;

   end Category_Text;

   function Make_Category
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Category_Description is
   begin
      return (Texts => Category_Text.Make (Name, Description));
   end Make_Category;

   function Name_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String is
   begin
      return Category_Text.Name (Category.Texts);
   end Name_Of;

   function Description_Of (Category : Category_Description) return Aclida.UTF_8.UTF_8_String is
   begin
      return Category_Text.Description (Category.Texts);
   end Description_Of;

   package body Text_Lists is

      use type Stored.Vector;

      function Length (Container : List) return Ada.Containers.Count_Type is
      begin
         return Stored.Length (Container.Items);
      end Length;

      function Element (Container : List; Index : Positive) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Stored.Element (Container.Items, Index));
      end Element;

      procedure Append (Container : in out List; Item : Aclida.UTF_8.UTF_8_String) is
      begin
         Stored.Append (Container.Items, Aclida.UTF_8_Storage.To_Stored (Item));
      end Append;

      function Same (Left, Right : List) return Boolean is
      begin
         return Left.Items = Right.Items;
      end Same;

      function To_Vector (Container : List) return Aclida.Containers.String_Vectors.Vector is
         Count  : constant Ada.Containers.Count_Type := Length (Container);
         Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (Count);
      begin
         for I in 1 .. Natural (Count) loop
            pragma
              Loop_Invariant (Aclida.Containers.String_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
            Aclida.Containers.String_Vectors.Append (Result, Element (Container, I));
         end loop;
         return Result;
      end To_Vector;

      function To_List (Items : Aclida.Containers.String_Vectors.Vector) return List is
         Result : List := Empty_List;
      begin
         for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Items)) loop
            pragma Loop_Invariant (Length (Result) = Ada.Containers.Count_Type (I - 1));
            Append (Result, Aclida.Containers.String_Vectors.Element (Items, I));
         end loop;
         return Result;
      end To_List;

   end Text_Lists;

   package body Value_Texts is

      use type Aclida.UTF_8_Storage.Stored_String;

      function Make_Allowed_Value_Detail
        (Label : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Allowed_Value_Detail
      is
      begin
         return
           (Label       => Aclida.UTF_8_Storage.To_Stored (Label),
            Description => Aclida.UTF_8_Storage.To_Stored (Description));
      end Make_Allowed_Value_Detail;

      function Label_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Detail.Label);
      end Label_Of;

      function Description_Of (Detail : Allowed_Value_Detail) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Detail.Description);
      end Description_Of;

      function Make_Enumeration_Value_Info
        (Value       : Aclida.UTF_8.UTF_8_String;
         Image       : Aclida.UTF_8.UTF_8_String;
         Aliases     : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (0);
         Description : Aclida.UTF_8.UTF_8_String := "") return Enumeration_Value_Info is
      begin
         return
           (Value       => Aclida.UTF_8_Storage.To_Stored (Value),
            Image       => Aclida.UTF_8_Storage.To_Stored (Image),
            Aliases     => Text_Lists.To_List (Aliases),
            Description => Aclida.UTF_8_Storage.To_Stored (Description));
      end Make_Enumeration_Value_Info;

      function Value_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Info.Value);
      end Value_Of;

      function Image_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Info.Image);
      end Image_Of;

      function Aliases_Of (Info : Enumeration_Value_Info) return Aclida.Containers.String_Vectors.Vector is
      begin
         return Text_Lists.To_Vector (Info.Aliases);
      end Aliases_Of;

      function Description_Of (Info : Enumeration_Value_Info) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Info.Description);
      end Description_Of;

      function Same_Allowed_Value_Detail (Left, Right : Allowed_Value_Detail) return Boolean
      is (Left.Label = Right.Label and then Left.Description = Right.Description);

      function Same_Enumeration_Value_Info (Left, Right : Enumeration_Value_Info) return Boolean
      is (Left.Value = Right.Value
          and then Left.Image = Right.Image
          and then Text_Lists.Same (Left.Aliases, Right.Aliases)
          and then Left.Description = Right.Description);

   end Value_Texts;

   ---------------------------------------------------------------------------
   --  Common Primitives (Non-Abstract) for Abstract_Argument
   ---------------------------------------------------------------------------

   function Get_Name (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Name);
   end Get_Name;

   function Get_Description (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Description);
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

   procedure Set_Name (Argument_Instance : in out Abstract_Argument'Class; Name : Declarable_Name) is
   begin
      Argument_Instance.Name := Aclida.UTF_8_Storage.To_Stored (Name);
   end Set_Name;

   function Is_Declarable_Name (Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      if Name'Length = 0 then
         return True;
      end if;
      for Index in Name'Range loop
         if Name (Index) /= '-' then
            return True;
         end if;
      end loop;
      return False;
   end Is_Declarable_Name;

   function Is_Declarable_Option_Name
     (Long_Name : Aclida.UTF_8.UTF_8_String; Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name) return Boolean is
   begin
      if Long_Name'Length = 0 then
         return Short_Name /= Aclida.CLI.Short_Names.No_Short;
      end if;
      return Is_Declarable_Name (Long_Name);
   end Is_Declarable_Option_Name;

   procedure Set_Description
     (Argument_Instance : in out Abstract_Argument'Class; Description : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Description := Aclida.UTF_8_Storage.To_Stored (Description);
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

   procedure Set_Group_ID (Argument_Instance : in out Abstract_Argument; Group_ID : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Group_ID := Aclida.UTF_8_Storage.To_Stored (Group_ID);
   end Set_Group_ID;

   function Get_Group_ID (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Group_ID);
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

   function Get_Deprecation_Message (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Deprecation_Message);
   end Get_Deprecation_Message;

   procedure Set_Deprecated (Argument_Instance : in out Abstract_Argument'Class; Value : Boolean) is
   begin
      Argument_Instance.Is_Deprecated := Value;
   end Set_Deprecated;

   procedure Set_Deprecation_Message
     (Argument_Instance : in out Abstract_Argument'Class; Message : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Deprecation_Message := Aclida.UTF_8_Storage.To_Stored (Message);
   end Set_Deprecation_Message;

   --  @relation(FUNC-HELP-020)
   procedure Set_Default_Hint (Argument_Instance : in out Abstract_Argument'Class; Hint : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Default_Hint := Aclida.UTF_8_Storage.To_Stored (Hint);
   end Set_Default_Hint;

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

   function Get_Allowed_Values_Description (Argument_Instance : Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base implementation returns generic placeholder.
      --  Derived types override to provide type-specific descriptions.
      return "";
   end Get_Allowed_Values_Description;

   function Get_Allowed_Values_Detailed (Argument_Instance : Abstract_Argument) return Allowed_Value_Details is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base implementation returns an empty vector, so the help renderer
      --  falls back to the single-line Get_Allowed_Values_Description form.
      --  Constrained enumeration entity types override this.  @relation(FUNC-CE-002)
      return Allowed_Value_Detail_Vectors.Empty_Vector;
   end Get_Allowed_Values_Detailed;

   function Get_Type_Info (Argument_Instance : Abstract_Argument) return Type_Info is
      pragma Unreferenced (Argument_Instance);
   begin
      return (Kind => Kind_Untyped, others => <>);
   end Get_Type_Info;

   overriding
   function Get_Type_Info (Flag_Instance : Flag) return Type_Info is
      pragma Unreferenced (Flag_Instance);
   begin
      return (Kind => Kind_Flag, others => <>);
   end Get_Type_Info;

   function Get_Completion_Values (Argument_Instance : Abstract_Argument) return Aclida.Containers.String_Vectors.Vector
   is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Constrained strings override this with their Allow_Values list.
      --  @relation(FUNC-SHELL-019)
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Get_Completion_Values;

   function Get_Accepted_Values (Argument_Instance : Abstract_Argument) return Aclida.Containers.String_Vectors.Vector
   is
   begin
      return Abstract_Argument'Class (Argument_Instance).Get_Completion_Values;
   end Get_Accepted_Values;

   ---------------------------------------------------------------------------
   --  Argument Type Implementation
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Argument_Instance : access Argument) return Boolean is
   begin
      return Stored_String_Vectors.Length (Argument_Instance.Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Argument_Instance : in out Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Outcome           : out Aclida.CLI.Types.Validation_Result) is
   begin
      Stored_String_Vectors.Append_Text (Argument_Instance.Values, Value);
      Outcome := Aclida.CLI.Types.Validation_Success;
   end Add_Value_From_String;

   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Abstract_Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   is
      pragma Unreferenced (Raw);
   begin
      Add_Value_From_String (Abstract_Argument'Class (Argument_Instance), Value, Outcome);
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Argument;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result) is
   begin
      --  Stores the text and the raw octets the ingress received (ADR-0045 section 4). Not dispatching: the typed
      --  families store their own values and call this for the raw copy.
      Stored_String_Vectors.Append_Ingress (Argument_Instance.Values, Value, Raw);
      Outcome := Aclida.CLI.Types.Validation_Success;
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_Ingress
     (Argument_Instance : in out Environment_Variable;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result) is
   begin
      Store_Environment_Ingress (Argument_Instance, Value, Raw, Outcome);
   end Add_Value_From_Ingress;

   procedure Store_Environment_Ingress
     (Argument_Instance : in out Environment_Variable'Class;
      Value             : Aclida.UTF_8.UTF_8_String;
      Raw               : String;
      Outcome           : out Aclida.CLI.Types.Validation_Result) is
   begin
      Stored_String_Vectors.Append_Ingress (Argument_Instance.Values, Value, Raw);
      Outcome := Aclida.CLI.Types.Validation_Success;
   end Store_Environment_Ingress;

   overriding
   procedure Reset (Argument_Instance : in out Environment_Variable) is
   begin
      Stored_String_Vectors.Clear (Argument_Instance.Values);
   end Reset;

   overriding
   procedure Reset (Argument_Instance : in out Argument) is
   begin
      Stored_String_Vectors.Clear (Argument_Instance.Values);
      Argument_Instance.Occurrence := Aclida.CLI.Value_State.Absent;
      Argument_Instance.Arg_Value_Source := Aclida.CLI.Value_Source.Unset;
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

   ---------------------------------------------------------------------------
   --  Option Value Surface (ADR-0031)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-015)
   procedure Set_Delimiters (Argument_Instance : in out Option'Class; Delimiters : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Delimiters := Aclida.UTF_8_Storage.To_Stored (Delimiters);
   end Set_Delimiters;

   --  @relation(FUNC-PARSE-015)
   function Get_Delimiters (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      if Argument_Instance.all in Option'Class then
         return Aclida.UTF_8_Storage.Value (Option'Class (Argument_Instance.all).Delimiters);
      end if;
      return "";
   end Get_Delimiters;

   --  @relation(FUNC-PARSE-015)
   function Has_Delimiters (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Get_Delimiters (Argument_Instance)'Length > 0;
   end Has_Delimiters;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029)
   function Has_Delimiters (Argument_Instance : Option'Class) return Boolean is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Delimiters)'Length > 0;
   end Has_Delimiters;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-023)
   function Canonical_Delimiter (Argument_Instance : Argument_Access) return Character_Type is
      Delimiters : constant Aclida.UTF_8.UTF_8_String := Get_Delimiters (Argument_Instance);
      Code_Point : constant Natural := Aclida.UTF_8.Case_Mapping.Decode (Delimiters, Delimiters'First).Code_Point;
   begin
      --  The code point itself (not a UTF-8 byte): exact whenever the
      --  backend's Character_Type can hold it.  The test is static under
      --  the backends whose Character_Type covers every code point
      --  (wide_wide_string, uxstring, vss), where GNAT flags it.
      pragma Warnings (Off, "condition is always True");
      pragma Warnings (Off, "condition can only be False if invalid values present");
      if Code_Point <= Character_Type'Pos (Character_Type'Last) then
         return Character_Type'Val (Code_Point);
      end if;
      pragma Warnings (On, "condition is always True");
      pragma Warnings (On, "condition can only be False if invalid values present");
      return '?';
   end Canonical_Delimiter;

   --  @relation(FUNC-PARSE-015)
   procedure Set_Word_Capture (Argument_Instance : in out Option'Class; Mode : Aclida.CLI.Arity.Word_Capture_Mode) is
   begin
      Argument_Instance.Word_Capture := Mode;
   end Set_Word_Capture;

   --  @relation(FUNC-PARSE-015)
   function Get_Word_Capture (Argument_Instance : Argument_Access) return Aclida.CLI.Arity.Word_Capture_Mode is
   begin
      if Argument_Instance.all in Option'Class then
         return Option'Class (Argument_Instance.all).Word_Capture;
      end if;
      return Aclida.CLI.Arity.One_Word;
   end Get_Word_Capture;

   --  @relation(FUNC-PARSE-029)
   procedure Set_Optional_Value
     (Argument_Instance : in out Option'Class; Values : Aclida.Containers.String_Vectors.Vector) is
   begin
      Argument_Instance.Optional_Value := True;
      Stored_String_Vectors.Clear (Argument_Instance.Implicit_Values);
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Values)) loop
         Stored_String_Vectors.Append_Text
           (Argument_Instance.Implicit_Values, Aclida.Containers.String_Vectors.Element (Values, I));
      end loop;
   end Set_Optional_Value;

   --  @relation(FUNC-PARSE-029)
   function Implicit_Count (Argument_Instance : Argument_Access) return Natural is
   begin
      if Argument_Instance.all in Option'Class then
         return Natural (Stored_String_Vectors.Length (Option'Class (Argument_Instance.all).Implicit_Values));
      end if;
      return 0;
   end Implicit_Count;

   --  @relation(FUNC-PARSE-029)
   function Implicit_Count (Argument_Instance : Option'Class) return Natural is
   begin
      return Natural (Stored_String_Vectors.Length (Argument_Instance.Implicit_Values));
   end Implicit_Count;

   --  @relation(FUNC-PARSE-029)
   function Is_Optional_Value (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Option'Class and then Option'Class (Argument_Instance.all).Optional_Value;
   end Is_Optional_Value;

   --  @relation(FUNC-PARSE-029)
   function Get_Implicit_Value (Argument_Instance : Argument_Access; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is
   begin
      return Stored_String_Vectors.Text_At (Option'Class (Argument_Instance.all).Implicit_Values, Index);
   end Get_Implicit_Value;

   --  @relation(FUNC-PARSE-029, REQ-IRJSON-018)
   function Get_Implicit_Value_As_String (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
      Count      : constant Natural := Implicit_Count (Argument_Instance);
      Delimiters : constant Aclida.UTF_8.UTF_8_String := Get_Delimiters (Argument_Instance);
      --  The canonical delimiter: the octets of its first code point
      Width      : constant Natural := (if Count > 1 then Aclida.UTF_8.Sequence_Width_At (Delimiters, 0) else 0);
      Total      : Natural := 0;
   begin
      for I in 1 .. Count loop
         Total := Total + Get_Implicit_Value (Argument_Instance, I)'Length;
      end loop;
      if Count > 1 then
         Total := Total + (Count - 1) * Width;
      end if;
      declare
         Result   : String (1 .. Total);
         Position : Natural := 0;
      begin
         for I in 1 .. Count loop
            if I > 1 then
               Result (Position + 1 .. Position + Width) :=
                 Delimiters (Delimiters'First .. Delimiters'First + Width - 1);
               Position := Position + Width;
            end if;
            declare
               Value : constant Aclida.UTF_8.UTF_8_String := Get_Implicit_Value (Argument_Instance, I);
            begin
               --  An empty value copies nothing: its slice would start at Position + 1, past Natural'Last
               --  when the previous values fill the result.
               if Value'Length > 0 then
                  Result (Position + 1 .. Position + Value'Length) := Value;
                  Position := Position + Value'Length;
               end if;
            end;
         end loop;
         return Result;
      end;
   end Get_Implicit_Value_As_String;

   --  @relation(FUNC-HELP-020)
   function Get_Default_Hint (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Default_Hint);
   end Get_Default_Hint;

   --  @relation(FUNC-HELP-020)
   function Get_Default_Display (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
      Count : constant Natural := Default_Count (Argument_Instance);
   begin
      --  Several declared defaults: every value, in declaration order,
      --  joined by ", " (the documentation tool prints the same text).
      if Count > 1 then
         declare
            Total : Natural := (Count - 1) * 2;
         begin
            for I in 1 .. Count loop
               Total := Total + Get_Default_Value (Argument_Instance, I)'Length;
            end loop;
            declare
               Result   : String (1 .. Total);
               Position : Natural := 0;
            begin
               for I in 1 .. Count loop
                  if I > 1 then
                     Result (Position + 1 .. Position + 2) := ", ";
                     Position := Position + 2;
                  end if;
                  declare
                     Value : constant Aclida.UTF_8.UTF_8_String := Get_Default_Value (Argument_Instance, I);
                  begin
                     --  An empty value copies nothing: see Get_Implicit_Value_As_String.
                     if Value'Length > 0 then
                        Result (Position + 1 .. Position + Value'Length) := Value;
                        Position := Position + Value'Length;
                     end if;
                  end;
               end loop;
               return Result;
            end;
         end;
      end if;
      declare
         Default : constant Aclida.UTF_8.UTF_8_String := Get_Default_Value_As_String (Argument_Instance);
      begin
         if Default'Length > 0 then
            return Default;
         end if;
      end;
      return Get_Default_Hint (Argument_Instance);
   end Get_Default_Display;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029)
   function Captures_Following_Words (Argument_Instance : Argument_Access) return Boolean is
      use type Aclida.CLI.Arity.Word_Capture_Mode;
   begin
      return
        Is_Option (Argument_Instance)
        and then Is_Variadic (Argument_Instance)
        and then not Is_Optional_Value (Argument_Instance)
        and then (not Has_Delimiters (Argument_Instance)
                  or else Get_Word_Capture (Argument_Instance) = Aclida.CLI.Arity.Variadic);
   end Captures_Following_Words;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-030, FUNC-SHELL-002-H, FUNC-SHELL-003-F)

   function Split_Option_Value
     (Argument_Instance : Argument_Access; Raw : Aclida.UTF_8.UTF_8_String)
      return Aclida.Containers.String_Vectors.Vector
   is
      Delimiters : constant Aclida.UTF_8.UTF_8_String := Get_Delimiters (Argument_Instance);
   begin
      if Delimiters'Length = 0 then
         declare
            Whole : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (1);
         begin
            Aclida.Containers.String_Vectors.Append (Whole, Raw);
            return Whole;
         end;
      end if;
      declare
         Pieces : constant Aclida.CLI.Arity.Delimited_Split :=
           Aclida.CLI.Arity.Split_Delimited (Raw, Delimiters, Limit => Positive'Last);
         Count  : constant Natural := Natural (Aclida.CLI.Arity.Delimited_Field_Vectors.Length (Pieces.Fields));
         Result : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Count));
      begin
         for I in 1 .. Count loop
            pragma
              Loop_Invariant (Aclida.Containers.String_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
            Aclida.Containers.String_Vectors.Append
              (Result,
               Aclida.CLI.Arity.Delimited_Fields.Value_Of
                 (Aclida.CLI.Arity.Delimited_Field_Vectors.Element (Pieces.Fields, I)));
         end loop;
         return Result;
      end;
   end Split_Option_Value;

   --  @relation(FUNC-PARSE-015, FUNC-PARSE-029, FUNC-HELP-020)
   function Has_Consistent_Value_Surface (Argument_Instance : Argument_Access) return Boolean is
      use type Aclida.CLI.Arity.Word_Capture_Mode;
      Hint_Ok : constant Boolean :=
        not Is_Required (Argument_Instance) or else Get_Default_Hint (Argument_Instance)'Length = 0;
   begin
      if not Is_Option (Argument_Instance) then
         return Hint_Ok;
      end if;
      declare
         Spec      : constant Aclida.CLI.Arity.Arity := Get_Arity (Argument_Instance);
         Max       : constant Natural := Aclida.CLI.Arity.Maximum_Allowed (Spec);
         Delimited : constant Boolean := Has_Delimiters (Argument_Instance);
      begin
         if Delimited and then Max <= 1 then
            return False;
         end if;
         if Get_Word_Capture (Argument_Instance) = Aclida.CLI.Arity.Variadic and then not Delimited then
            return False;
         end if;
         if Is_Optional_Value (Argument_Instance) then
            if Max > 1 and then not Delimited then
               return False;
            end if;
            --  No implicit value (ADR-0043 D16a): nothing to check against the arity
            if Implicit_Count (Argument_Instance) > 0
              and then not Aclida.CLI.Arity.Satisfies_Arity (Spec, Implicit_Count (Argument_Instance))
            then
               return False;
            end if;
         end if;
         return Hint_Ok;
      end;
   end Has_Consistent_Value_Surface;

   overriding
   procedure Check_Validators
     (Argument_Instance : access Argument;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Base validation is a no-op.  Typed arguments override with
      --  type-specific validation.
      Result := Aclida.CLI.Types.Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;
   end Check_Validators;

   function Validate (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Types.Validation_Result is
      Result  : Aclida.CLI.Types.Validation_Result;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Argument_Access (Argument_Instance).Check_Validators (Result, Outcome);
      Record_Validator_Outcome (Argument_Instance, Outcome);
      return Result;
   end Validate;

   function Last_Validator_Outcome
     (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Callback_Outcome.Outcome is
   begin
      return Argument_Instance.Validator_Outcome;
   end Last_Validator_Outcome;

   procedure Record_Validator_Outcome
     (Argument_Instance : access Abstract_Argument'Class; Outcome : Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Argument_Instance.Validator_Outcome := Outcome;
   end Record_Validator_Outcome;

   ---------------------------------------------------------------------------
   --  Flag Type Implementation
   ---------------------------------------------------------------------------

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
   is
      Result : constant Flag_Access := new Flag;
   begin
      Set_Name (Result.all, Long_Name);
      Set_Description (Result.all, Description);
      Result.Argument_Arity := Flag_Arity_Constant;
      Result.Is_Deprecated := Is_Deprecated;
      Set_Deprecation_Message (Result.all, Deprecation_Message);
      Set_Group_ID (Result.all, Group_ID);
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
   procedure Add_Value_From_String
     (Flag_Instance : in out Flag; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      pragma Unreferenced (Value);
   begin
      --  For flags, adding a value means the flag was specified.
      --  The Value parameter is ignored (flags don't take values).
      Flag_Instance.Set := True;
      Flag_Instance.Value := True;
      Flag_Instance.Occurrence_Count := Flag_Instance.Occurrence_Count + 1;
      Outcome := Aclida.CLI.Types.Validation_Success;
   end Add_Value_From_String;

   overriding
   procedure Reset (Flag_Instance : in out Flag) is
   begin
      Flag_Instance.Set := False;
      Flag_Instance.Value := False;
      Flag_Instance.Occurrence_Count := 0;
      Flag_Instance.Occurrence := Aclida.CLI.Value_State.Absent;
      Flag_Instance.Arg_Value_Source := Aclida.CLI.Value_Source.Unset;
   end Reset;

   overriding
   procedure Check_Validators
     (Argument_Instance : access Flag;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   is
      pragma Unreferenced (Argument_Instance);
   begin
      --  Flags don't require validation - they're always valid.
      Result := Aclida.CLI.Types.Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;
   end Check_Validators;

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Flag) return Aclida.UTF_8.UTF_8_String is
   begin
      if Flag_Instance.Default_Value then
         return "true";
      else
         return "false";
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

   function Get_Value (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      if Argument_Instance.all in Argument'Class then
         declare
            Arg : constant access Argument'Class := Argument'Class (Argument_Instance.all)'Access;
         begin
            if Stored_String_Vectors.Is_Empty (Arg.Values) then
               return "";
            else
               return Stored_String_Vectors.First_Text (Arg.Values);
            end if;
         end;
      else
         return "";
      end if;
   end Get_Value;

   function Get_Values (Argument_Instance : Argument_Access) return Aclida.Containers.String_Vectors.Vector is
   begin
      if Argument_Instance.all in Argument'Class then
         declare
            Arg    : constant access Argument'Class := Argument'Class (Argument_Instance.all)'Access;
            Count  : constant Natural := Natural (Stored_String_Vectors.Length (Arg.Values));
            Result : Aclida.Containers.String_Vectors.Vector :=
              Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Count));
         begin
            --  Copy for the callers; the stored form stays in Arg.Values.
            for I in 1 .. Count loop
               pragma
                 Loop_Invariant (Aclida.Containers.String_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
               Aclida.Containers.String_Vectors.Append (Result, Stored_String_Vectors.Text_At (Arg.Values, I));
            end loop;
            return Result;
         end;
      end if;
      return Aclida.Containers.String_Vectors.Empty_Vector (0);
   end Get_Values;

   function Get_Raw_Value (Argument_Instance : Argument_Access) return String is
   begin
      if Argument_Instance.all in Argument'Class
        and then not Stored_String_Vectors.Is_Empty (Argument'Class (Argument_Instance.all).Values)
      then
         return Stored_String_Vectors.Raw_At (Argument'Class (Argument_Instance.all).Values, 1);
      elsif Argument_Instance.all in Environment_Variable'Class
        and then not Stored_String_Vectors.Is_Empty (Environment_Variable'Class (Argument_Instance.all).Values)
      then
         return Stored_String_Vectors.Raw_At (Environment_Variable'Class (Argument_Instance.all).Values, 1);
      elsif Uses_Declared_Default (Argument_Instance) and then Default_Count (Argument_Instance) > 0 then
         return Stored_String_Vectors.Rebase (Get_Default_Value (Argument_Instance, 1));
      else
         return "";
      end if;
   end Get_Raw_Value;

   function Get_Raw_Values (Argument_Instance : Argument_Access) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      if Argument_Instance.all in Argument'Class
        and then not Stored_String_Vectors.Is_Empty (Argument'Class (Argument_Instance.all).Values)
      then
         for I in 1 .. Natural (Stored_String_Vectors.Length (Argument'Class (Argument_Instance.all).Values)) loop
            Aclida.CLI.Native_Vectors.Append
              (Result, Stored_String_Vectors.Raw_At (Argument'Class (Argument_Instance.all).Values, I));
         end loop;
      elsif Argument_Instance.all in Environment_Variable'Class
        and then not Stored_String_Vectors.Is_Empty (Environment_Variable'Class (Argument_Instance.all).Values)
      then
         declare
            Env : Environment_Variable'Class renames Environment_Variable'Class (Argument_Instance.all);
         begin
            for I in 1 .. Natural (Stored_String_Vectors.Length (Env.Values)) loop
               Aclida.CLI.Native_Vectors.Append (Result, Stored_String_Vectors.Raw_At (Env.Values, I));
            end loop;
         end;
      elsif Uses_Declared_Default (Argument_Instance) then
         for I in 1 .. Default_Count (Argument_Instance) loop
            Aclida.CLI.Native_Vectors.Append
              (Result, Stored_String_Vectors.Rebase (Get_Default_Value (Argument_Instance, I)));
         end loop;
      end if;
      return Result;
   end Get_Raw_Values;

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

   function Get_Long_Name (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Name);
   end Get_Long_Name;

   function Get_Short_Name (Argument_Instance : Argument_Access) return Aclida.CLI.Short_Names.Optional_Short_Name is
   begin
      if Argument_Instance.all in Option'Class then
         return Option'Class (Argument_Instance.all).Short_Name;
      elsif Argument_Instance.all in Flag'Class then
         return Flag'Class (Argument_Instance.all).Short_Name;
      else
         return Aclida.CLI.Short_Names.No_Short;
      end if;
   end Get_Short_Name;

   function Get_Short_Name (Flag_Instance : Flag_Access) return Aclida.CLI.Short_Names.Optional_Short_Name is
   begin
      return Flag_Instance.Short_Name;
   end Get_Short_Name;

   procedure Set_Short_Name
     (Argument_Instance : in out Option'Class; Short_Name : Aclida.CLI.Short_Names.Optional_Short_Name) is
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

   function Is_Flag (Flag_Instance : Flag_Access) return Boolean is
      pragma Unreferenced (Flag_Instance);
   begin
      return True;
   end Is_Flag;

   function Is_Argument (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Argument'Class and then Argument_Instance.all not in Option'Class;
   end Is_Argument;

   function Is_Option (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.all in Option'Class;
   end Is_Option;

   function Get_Display_Name (Argument_Instance : Argument_Access) return Aclida.UTF_8.UTF_8_String is
      Name : constant Aclida.UTF_8.UTF_8_String := Get_Name (Argument_Instance);
   begin
      if Is_Argument (Argument_Instance) then
         return "<" & Name & ">";
      elsif Name'Length > 0 then
         return "--" & Name;
      else
         return "-" & Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Get_Short_Name (Argument_Instance)));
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

   function Get_Flag_Default (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Flag'Class (Argument_Instance.all).Default_Value;
   end Get_Flag_Default;

   ---------------------------------------------------------------------------
   --  Environment Variable Binding — Stub bodies (FUNC-SHELL-002)
   --  Full implementations are added in the body phase.
   ---------------------------------------------------------------------------

   procedure Set_Env_Name (Argument_Instance : in out Abstract_Argument'Class; Name : Aclida.UTF_8.UTF_8_String) is
   begin
      Argument_Instance.Env_Name := Aclida.UTF_8_Storage.To_Stored (Name);
      Argument_Instance.Env_Is_Explicit := True;
   end Set_Env_Name;

   function Get_Env_Name (Argument_Instance : access Abstract_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Argument_Instance.Env_Name);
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

   procedure Set_Value_State
     (Argument_Instance : in out Abstract_Argument'Class; New_State : Aclida.CLI.Value_State.Value_State) is
   begin
      Argument_Instance.Occurrence := New_State;
   end Set_Value_State;

   function State (Argument_Instance : Argument_Access) return Aclida.CLI.Value_State.Value_State is
   begin
      return Argument_Instance.Occurrence;
   end State;

   function State (Flag_Instance : Flag_Access) return Aclida.CLI.Value_State.Value_State is
   begin
      return Flag_Instance.Occurrence;
   end State;

   --  @relation(FUNC-CS-004)
   function Uses_Declared_Default (Argument_Instance : Argument_Access) return Boolean is
   begin
      return Argument_Instance.Occurrence = Aclida.CLI.Value_State.Absent;
   end Uses_Declared_Default;

end Aclida.CLI.Arguments;
