-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-001)
--    @relation(FUNC-VAL-002)
--    @relation(FUNC-VAL-010)

with Aclida.Containers.String_Vectors;
with Aclida.CLI.Ingress;
with Aclida.CLI.Stored_String_Vectors;
with Aclida.UTF_8.Substitution;
with Ada.Exceptions;
with SPARK.Containers.Formal.Ordered_Maps;
with Aclida.CLI.Text_Seam;
with Aclida.UTF_8_Storage;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Validation.Typed_Constraints;

package body Aclida.CLI.Types.Constrained.Enumerations
  with SPARK_Mode => Off
is

   package Seam renames Aclida.CLI.Text_Seam;
   package Storage renames Aclida.UTF_8_Storage;

   Default_Alias_Capacity : constant := 64;

   function "<" (Left, Right : Storage.Stored_String) return Boolean
   is (Storage.Value (Left) < Storage.Value (Right));

   package Alias_Maps is new
     SPARK.Containers.Formal.Ordered_Maps (Key_Type => Storage.Stored_String, Element_Type => T);

   Alias_Map : Alias_Maps.Map (Default_Alias_Capacity);

   type Value_Representation_Array is array (T) of Storage.Stored_String;

   type Value_Description_Array is array (T) of Storage.Stored_String;

   Representation_Prefix    : Storage.Stored_String;
   Representation_Suffix    : Storage.Stored_String;
   Representation_Separator : Storage.Stored_String := Storage.To_Stored (DEFAULT_SEPARATOR);
   Explicit_Representations : Value_Representation_Array := [others => Storage.To_Stored ("")];

   --  Per-value help descriptions for constrained enumerations.  Empty_String
   --  means "no description".  Shared across all entity types created from this
   --  instantiation.  @relation(FUNC-CE-002)
   Value_Descriptions : Value_Description_Array := [others => Storage.To_Stored ("")];

   function Has_Prefix (Text : Aclida.UTF_8.UTF_8_String; Prefix : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      if Prefix'Length = 0 then
         return True;
      end if;
      if Text'Length < Prefix'Length then
         return False;
      end if;
      return Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix;
   end Has_Prefix;

   function Has_Suffix (Text : Aclida.UTF_8.UTF_8_String; Suffix : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      if Suffix'Length = 0 then
         return True;
      end if;
      if Text'Length < Suffix'Length then
         return False;
      end if;
      return Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix;
   end Has_Suffix;

   function Slice_String
     (Text : Aclida.UTF_8.UTF_8_String; First : Positive; Last : Natural) return Aclida.UTF_8.UTF_8_String is
   begin
      if Last < First then
         return "";
      end if;
      --  First and Last are octet positions of a well-formed text, so the
      --  slice starts and ends on code point boundaries.
      return Text (Text'First + First - 1 .. Text'First + Last - 1);
   end Slice_String;

   --  Replaces each octet Old_Char of Input by New_Text. Old_Char is an ASCII
   --  octet, never part of a multi-octet sequence: the pieces between two
   --  occurrences are well formed, and so is the result.
   function Replace_Character
     (Input : Aclida.UTF_8.UTF_8_String; Old_Char : Character; New_Text : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   is
      Result : Storage.Stored_String;
      Start  : Positive := Input'First;
   begin
      for I in Input'Range loop
         if Input (I) = Old_Char then
            Storage.Append (Result, Input (Start .. I - 1));
            Storage.Append (Result, New_Text);
            Start := I + 1;
         end if;
      end loop;
      return Storage.Value (Result) & Input (Start .. Input'Last);
   end Replace_Character;

   function Derived_Representation (Value : T) return Aclida.UTF_8.UTF_8_String is
      Base      : constant Aclida.UTF_8.UTF_8_String :=
        Seam.To_UTF_8_Text (Simple_To_Lower (From_Wide_Wide_String (T'Wide_Wide_Image (Value))));
      Prefix    : constant Aclida.UTF_8.UTF_8_String :=
        Seam.To_UTF_8_Text (Simple_To_Lower (To_String_Type (Storage.Value (Representation_Prefix))));
      Suffix    : constant Aclida.UTF_8.UTF_8_String :=
        Seam.To_UTF_8_Text (Simple_To_Lower (To_String_Type (Storage.Value (Representation_Suffix))));
      First_Idx : Positive := 1;
      Last_Idx  : Natural := Base'Length;
   begin
      if Prefix'Length > 0 and then Has_Prefix (Base, Prefix) then
         First_Idx := Prefix'Length + 1;
      end if;

      if Suffix'Length > 0 and then Has_Suffix (Base, Suffix) then
         Last_Idx := Base'Length - Suffix'Length;
      end if;

      if Last_Idx < First_Idx then
         return "";
      end if;

      declare
         Trimmed : constant Aclida.UTF_8.UTF_8_String := Slice_String (Base, First_Idx, Last_Idx);
      begin
         return Replace_Character (Trimmed, '_', Storage.Value (Representation_Separator));
      end;
   end Derived_Representation;

   function Matches_Representation (Input : Aclida.UTF_8.UTF_8_String; Value : T) return Boolean is
   begin
      return Simple_To_Lower (To_String_Type (Input)) = Simple_To_Lower (To_String_Type (Representation_Of (Value)));
   end Matches_Representation;

   function Try_Parse_Representation (Input : Aclida.UTF_8.UTF_8_String; Parsed_Value : out T) return Boolean is
   begin
      for Value in T'First .. T'Last loop
         if Matches_Representation (Input, Value) then
            Parsed_Value := Value;
            return True;
         end if;
      end loop;

      return False;
   end Try_Parse_Representation;

   --  Ada literal spelling, matched without T'Wide_Wide_Value (ADR-0041: a
   --  rejected value is a result, never an exception). Same acceptance as the
   --  attribute: leading and trailing blanks ignored (not tabs), identifiers matched
   --  case-insensitively, character literals exactly.
   function Try_Literal (Input : Aclida.UTF_8.UTF_8_String; Parsed_Value : out T) return Boolean is
      Text  : constant Wide_Wide_String := To_Wide_Wide_String (To_String_Type (Input));
      First : Positive := Text'First;
      Last  : Natural := Text'Last;

      function Is_Blank (C : Wide_Wide_Character) return Boolean
      is (C = ' ');
   begin
      while First <= Last and then Is_Blank (Text (First)) loop
         First := First + 1;
      end loop;
      while Last >= First and then Is_Blank (Text (Last)) loop
         Last := Last - 1;
      end loop;

      for Value in T'First .. T'Last loop
         declare
            Image : constant Wide_Wide_String := T'Wide_Wide_Image (Value);
            Word  : constant Wide_Wide_String := Text (First .. Last);
         begin
            --  An identifier is compared with simple case folding (one code point to one, the length
            --  kept); a character literal keeps its quotes and is compared exactly.
            if Image'Length = Word'Length
              and then (if Image (Image'First) = '''
                        then Image = Word
                        else
                          Simple_To_Lower (From_Wide_Wide_String (Image))
                          = Simple_To_Lower (From_Wide_Wide_String (Word)))
            then
               Parsed_Value := Value;
               return True;
            end if;
         end;
      end loop;

      return False;
   end Try_Literal;

   function Parse_Enum_Value (Value : Aclida.UTF_8.UTF_8_String; Parsed_Value : out T) return Boolean is
   begin
      if Try_Parse_Representation (Value, Parsed_Value) then
         return True;
      end if;

      if Try_Literal (Value, Parsed_Value) then
         return True;
      end if;

      declare
         Found : Boolean;
      begin
         Find_Registered_Alias (Value, Found, Parsed_Value);
         if Found then
            return True;
         end if;
      end;

      return False;
   end Parse_Enum_Value;

   procedure Find_Registered_Alias (Value : Aclida.UTF_8.UTF_8_String; Found : out Boolean; Target : out T) is
      Key : constant Aclida.UTF_8.UTF_8_String := Seam.To_UTF_8_Text (Simple_To_Lower (To_String_Type (Value)));
   begin
      Found := Alias_Maps.Contains (Alias_Map, Storage.To_Stored (Key));
      if Found then
         Target := Alias_Maps.Element (Alias_Map, Storage.To_Stored (Key));
      end if;
   end Find_Registered_Alias;

   function Registered_Aliases_Of (Target : T) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      Result : Aclida.CLI.Arguments.String_Type_Vectors.Vector;
      Cursor : Alias_Maps.Cursor := Alias_Maps.First (Alias_Map);
   begin
      while Alias_Maps.Has_Element (Alias_Map, Cursor) loop
         if Alias_Maps.Element (Alias_Map, Cursor) = Target then
            Aclida.CLI.Arguments.String_Type_Vectors.Append
              (Result, To_String_Type (Storage.Value (Alias_Maps.Key (Alias_Map, Cursor))));
         end if;
         Alias_Maps.Next (Alias_Map, Cursor);
      end loop;

      return Result;
   end Registered_Aliases_Of;

   procedure Initialize_Argument
     (Result              : Enum_Argument_Access;
      Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String;
      Arity_In            : Aclida.CLI.Arity.Arity;
      Is_Deprecated       : Boolean;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String;
      Group_ID            : Aclida.UTF_8.UTF_8_String;
      Category            : Aclida.CLI.Arguments.Category_Access;
      Hidden              : Boolean;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access;
      Env_Name            : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit     : Boolean;
      Sensitive           : Boolean;
      Allow_Empty_Env     : Boolean) is
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
   end Initialize_Argument;

   procedure Initialize_Option
     (Result              : Enum_Option_Access;
      Long_Name           : Aclida.UTF_8.UTF_8_String;
      Short_Name          : Character_Type;
      Description         : Aclida.UTF_8.UTF_8_String;
      Arity_In            : Aclida.CLI.Arity.Option_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set;
      Word_Capture        : Aclida.CLI.Arity.Word_Capture_Mode;
      Is_Deprecated       : Boolean;
      Deprecation_Message : Aclida.UTF_8.UTF_8_String;
      Group_ID            : Aclida.UTF_8.UTF_8_String;
      Category            : Aclida.CLI.Arguments.Category_Access;
      Hidden              : Boolean;
      Inheritable         : Boolean;
      Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration;
      Required            : Boolean;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access;
      Env_Name            : Aclida.UTF_8.UTF_8_String;
      Env_Is_Explicit     : Boolean;
      Sensitive           : Boolean;
      Allow_Empty_Env     : Boolean) is
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Long_Name));
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Aclida.CLI.Arity.Arity (Arity_In));
      Aclida.CLI.Arguments.Set_Delimiters
        (Result.all, Aclida.CLI.Arguments.Delimiter_String (Delimiters));  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Word_Capture (Result.all, Word_Capture);  --  @relation(FUNC-PARSE-015)
      Aclida.CLI.Arguments.Set_Deprecated (Result.all, Is_Deprecated);
      Aclida.CLI.Arguments.Set_Deprecation_Message (Result.all, To_String_Type (Deprecation_Message));
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Inheritable (Argument_Access (Result), Inheritable);
      Aclida.CLI.Arguments.Set_Occurrences (Result.all, Occurrences);  --  @relation(FUNC-PARSE-025)
      Aclida.CLI.Arguments.Set_Required (Result.all, Required);  --  @relation(FUNC-PARSE-026)
      Aclida.CLI.Arguments.Set_Value_Hint (Result.all, Value_Hint);
      Aclida.CLI.Arguments.Set_Completion_Provider (Result.all, Completion_Provider);
      if Env_Is_Explicit then
         Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Env_Name));
      end if;
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
   end Initialize_Option;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name                : Aclida.UTF_8.UTF_8_String;
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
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
      Result : constant Enum_Argument_Access := new Enum_Argument;
   begin
      Initialize_Argument
        (Result,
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
      Result : constant Enum_Argument_Access := new Enum_Argument;
   begin
      Initialize_Argument
        (Result,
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
      Result : constant Enum_Argument_Access := new Enum_Argument;
   begin
      Initialize_Argument
        (Result,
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
      Result : constant Enum_Option_Access := new Enum_Option;
   begin
      Initialize_Option
        (Result,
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
      Result : constant Enum_Option_Access := new Enum_Option;
   begin
      Initialize_Option
        (Result,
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
      Result : constant Enum_Option_Access := new Enum_Option;
   begin
      Initialize_Option
        (Result,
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

   ---------------------------------------------------------------------------
   --  Typed Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames Enum_Argument'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Enum_Arg.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Enum_Arg.Default_Values) > 0);
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames Enum_Option'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Enum_Opt.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Enum_Opt.Default_Values) > 0);
         end;
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         declare
            Env_Var : Enumeration_Environment_Variable'Class renames Enumeration_Environment_Variable'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Env_Var.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Env_Var.Default_Values) > 0);
         end;
      else
         return False;
      end if;
   end Has_Value;

   function Value_Count (Arg : Argument_Access) return Natural is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Enum_Arg.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Enum_Arg.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Enum_Opt.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Enum_Opt.Default_Values))
                  else 0);
            end if;
         end;
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         declare
            Env_Var : Enumeration_Environment_Variable'Class renames Enumeration_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Env_Var.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Env_Var.Typed_Values));
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Natural (Value_Vectors.Length (Env_Var.Default_Values))
                  else 0);
            end if;
         end;
      else
         return 0;
      end if;
   end Value_Count;

   function Get_Value (Arg : Argument_Access) return T is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Enum_Arg.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Enum_Arg.Default_Values
                    else Enum_Arg.Typed_Values);
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Enum_Opt.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Enum_Opt.Default_Values
                    else Enum_Opt.Typed_Values);
            end if;
         end;
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         declare
            Env_Var : Enumeration_Environment_Variable'Class renames Enumeration_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Env_Var.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Env_Var.Typed_Values);
            else
               return
                 Value_Vectors.First_Element
                   (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                    then Env_Var.Default_Values
                    else Env_Var.Typed_Values);
            end if;
         end;
      else
         raise Constraint_Error with "Not an enumeration argument";
      end if;
   end Get_Value;

   function Get_Values (Arg : Argument_Access) return Value_Vector is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Enum_Arg.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Enum_Arg.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Enum_Opt.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Enum_Opt.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         declare
            Env_Var : Enumeration_Environment_Variable'Class renames Enumeration_Environment_Variable'Class (Arg.all);
         begin
            if Value_Vectors.Length (Env_Var.Typed_Values) > 0 then
               return Env_Var.Typed_Values;
            else
               return
                 (if Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                  then Env_Var.Default_Values
                  else Value_Vectors.Empty_Vector);
            end if;
         end;
      else
         return Value_Vectors.Empty_Vector;
      end if;
   end Get_Values;

   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T is
      Values : constant Value_Vector := Get_Values (Arg);
   begin
      return Value_Vectors.Element (Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System
   ---------------------------------------------------------------------------

   function Has_Typed_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames Enum_Argument'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Enum_Arg.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Enum_Arg.Default_Values) > 0);
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames Enum_Option'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Enum_Opt.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Enum_Opt.Default_Values) > 0);
         end;
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         declare
            Env_Var : Enumeration_Environment_Variable'Class renames Enumeration_Environment_Variable'Class (Arg.all);
         begin
            return
              Value_Vectors.Length (Env_Var.Typed_Values) > 0
              or else (Aclida.CLI.Arguments.Uses_Declared_Default (Arg)
                       and then Value_Vectors.Length (Env_Var.Default_Values) > 0);
         end;
      else
         return False;
      end if;
   end Has_Typed_Value;

   function Get_Typed_Value (Arg : Argument_Access) return T is
   begin
      return Get_Value (Arg);
   end Get_Typed_Value;

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function) is
   begin
      if Arg.all in Enum_Argument'Class then
         Append_Validator (Enum_Argument'Class (Arg.all).Validators, Validator);
      elsif Arg.all in Enum_Option'Class then
         Append_Validator (Enum_Option'Class (Arg.all).Validators, Validator);
      elsif Arg.all in Enumeration_Environment_Variable'Class then
         Append_Validator (Enumeration_Environment_Variable'Class (Arg.all).Validators, Validator);
      end if;
   end Add_Validator;

   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access) is
   begin
      if Arg.all in Enum_Argument'Class then
         Enum_Argument'Class (Arg.all).Type_Validator := Validator;
      elsif Arg.all in Enum_Option'Class then
         Enum_Option'Class (Arg.all).Type_Validator := Validator;
      end if;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Enumeration Representation Configuration
   ---------------------------------------------------------------------------

   procedure Configure_Representation
     (Prefix    : Aclida.UTF_8.UTF_8_String := "";
      Suffix    : Aclida.UTF_8.UTF_8_String := "";
      Separator : Aclida.UTF_8.UTF_8_String := DEFAULT_SEPARATOR) is
   begin
      Representation_Prefix := Storage.To_Stored (Prefix);
      Representation_Suffix := Storage.To_Stored (Suffix);
      Representation_Separator := Storage.To_Stored (Separator);
   end Configure_Representation;

   procedure Set_Value_Representation (Value : T; Representation : Aclida.UTF_8.UTF_8_String) is
   begin
      Explicit_Representations (Value) := Storage.To_Stored (Representation);
   end Set_Value_Representation;

   procedure Clear_Value_Representation (Value : T) is
   begin
      Explicit_Representations (Value) := Storage.To_Stored ("");
   end Clear_Value_Representation;

   procedure Reset_Representation_Configuration is
   begin
      Representation_Prefix := Storage.To_Stored ("");
      Representation_Suffix := Storage.To_Stored ("");
      Representation_Separator := Storage.To_Stored (DEFAULT_SEPARATOR);
      Explicit_Representations := [others => Storage.To_Stored ("")];
   end Reset_Representation_Configuration;

   function Representation_Of (Value : T) return Aclida.UTF_8.UTF_8_String is
   begin
      if Storage.Length (Explicit_Representations (Value)) > 0 then
         return Storage.Value (Explicit_Representations (Value));
      end if;

      return Derived_Representation (Value);
   end Representation_Of;

   ---------------------------------------------------------------------------
   --  Enumeration Value Description Registration  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------

   procedure Set_Value_Description (Value : T; Description : Aclida.UTF_8.UTF_8_String) is
   begin
      Value_Descriptions (Value) := Storage.To_Stored (Description);
   end Set_Value_Description;

   procedure Clear_Value_Description (Value : T) is
   begin
      Value_Descriptions (Value) := Storage.To_Stored ("");
   end Clear_Value_Description;

   function Description_Of (Value : T) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Value_Descriptions (Value));
   end Description_Of;

   procedure Reset_Descriptions is
   begin
      Value_Descriptions := [others => Storage.To_Stored ("")];
   end Reset_Descriptions;

   --  Builds the (label, description) detail list once for the three enum
   --  entity overrides.  Returns an empty vector when no value carries a
   --  description, so the help renderer falls back to the single-line form.
   --  Otherwise appends one entry per value in T'First .. T'Last order, using
   --  Representation_Of as the label.  @relation(FUNC-CE-002)
   function Build_Allowed_Value_Details return Aclida.CLI.Arguments.Allowed_Value_Details is
      Details : Aclida.CLI.Arguments.Allowed_Value_Details :=
        Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Empty_Vector;
      Any     : Boolean := False;
   begin
      for E in T'First .. T'Last loop
         if Storage.Length (Value_Descriptions (E)) > 0 then
            Any := True;
         end if;
      end loop;

      if not Any then
         return Details;
      end if;

      for E in T'First .. T'Last loop
         Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors.Append
           (Details,
            (Label       => To_String_Type (Representation_Of (E)),
             Description => To_String_Type (Storage.Value (Value_Descriptions (E)))));
      end loop;

      return Details;
   end Build_Allowed_Value_Details;

   --  Every canonical value, in declaration order, as completion
   --  candidates (FUNC-SHELL-019).
   function Build_Completion_Values return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      Values : Aclida.CLI.Arguments.String_Type_Vectors.Vector;
   begin
      for E in T'First .. T'Last loop
         Aclida.CLI.Arguments.String_Type_Vectors.Append (Values, To_String_Type (Representation_Of (E)));
      end loop;
      return Values;
   end Build_Completion_Values;

   --  The canonical values, then the registered aliases (FUNC-DIAG-008).
   function Build_Accepted_Values return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      Values : Aclida.CLI.Arguments.String_Type_Vectors.Vector := Build_Completion_Values;
      Cursor : Alias_Maps.Cursor := Alias_Maps.First (Alias_Map);
   begin
      while Alias_Maps.Has_Element (Alias_Map, Cursor) loop
         Aclida.CLI.Arguments.String_Type_Vectors.Append
           (Values, To_String_Type (Storage.Value (Alias_Maps.Key (Alias_Map, Cursor))));
         Alias_Maps.Next (Alias_Map, Cursor);
      end loop;
      return Values;
   end Build_Accepted_Values;

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   function Valid_Values_Description (Quoted : Boolean := False) return Aclida.UTF_8.UTF_8_String is
      --  Build a comma-separated list of valid enumeration values, grouping
      --  each canonical value with any aliases registered via Add_Alias_For.
      --  Format: "canonical/alias1/alias2, next_canonical/...".
      function Q (S : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
      is (if Quoted then "'" & S & "'" else S);
      Result : Storage.Stored_String;
      First  : Boolean := True;
   begin
      for E in T'First .. T'Last loop
         declare
            Cursor : Alias_Maps.Cursor := Alias_Maps.First (Alias_Map);
         begin
            if not First then
               Storage.Append (Result, ", ");
            end if;

            Storage.Append (Result, Q (Representation_Of (E)));

            --  Append "/<alias>" for every alias whose target is E.
            while Alias_Maps.Has_Element (Alias_Map, Cursor) loop
               if Alias_Maps.Element (Alias_Map, Cursor) = E then
                  Storage.Append (Result, "/" & Q (Storage.Value (Alias_Maps.Key (Alias_Map, Cursor))));
               end if;
               Alias_Maps.Next (Alias_Map, Cursor);
            end loop;

            First := False;
         end;
      end loop;

      return Storage.Value (Result);
   end Valid_Values_Description;

   --  Build the error message for an invalid input value. When a close match
   --  (Levenshtein distance <= Sug.Max_Distance) is found among canonical
   --  I18N-LOCALIZATION (§4.6.Y, ctxt "error", D4): the enumeration
   --  conversion-failure messages are routed through the seam (they
   --  surface through the failure outcome (ADR-0041); identity
   --  composes exactly today's bytes (FUNC-I18N-003).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  A custom validator failure is reported with the validator's own text
   --  alone (no framework header around it, KI-029): the text belongs to
   --  the application, which translates it itself.
   function Validation_Failed_Message (Inner : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Inner);

   --  The validator store (ADR-0042 layer 8).  Off: the formal vector of access
   --  values is not in SPARK; the store is declared in the Validator_Store
   --  package of the specification.  A list is copied, changed and copied back.

   function Empty_Validators return Validator_List is
   begin
      return Validator_List (Validator_Store.Vectors.Empty_Vector);
   end Empty_Validators;

   function Count_Of_Validators (List : Validator_List) return Natural is
   begin
      return Natural (Validator_Store.Vectors.Length (Validator_Store.Vectors.Vector (List)));
   end Count_Of_Validators;

   procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function) is
      Vec : Validator_Store.Vectors.Vector := Validator_Store.Vectors.Vector (List);
   begin
      Validator_Store.Vectors.Append (Vec, Validator);
      List := Validator_List (Vec);
   end Append_Validator;

   --  The outcome of a user validator that raised (ADR-0042 § 3).
   function Raised_By (Error : Ada.Exceptions.Exception_Occurrence) return Aclida.CLI.Callback_Outcome.Outcome
   is (Aclida.CLI.Callback_Outcome.Raised_Outcome
         (To_String_Type (Ada.Exceptions.Exception_Name (Error)),
          To_String_Type (Ada.Exceptions.Exception_Message (Error))));

   --  Checks each value: the type-level validator, then the instance validators,
   --  in order, and stops at the first failure or raise.  A failure is wrapped as
   --  the validation diagnostic; a raise is reported as Outcome, with a failure
   --  Result so that the value is never read as valid.
   procedure Check_Values
     (Type_Validator : Type_Validator_Access;
      Validators     : Validator_List;
      Values         : Value_Vectors.Vector;
      Result         : out Validation_Result;
      Outcome        : out Aclida.CLI.Callback_Outcome.Outcome)
   is
      Vec : constant Validator_Store.Vectors.Vector := Validator_Store.Vectors.Vector (Validators);
   begin
      Result := Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;

      for I in 1 .. Natural (Value_Vectors.Length (Values)) loop
         declare
            Value : constant T := Value_Vectors.Element (Values, I);
         begin
            if Type_Validator /= null then
               begin
                  Result := Type_Validator (Value);
               exception
                  when Error : others =>
                     Outcome := Raised_By (Error);
                     Result := Validation_Failure (Outcome.Exception_Message);
                     return;
               end;

               if Validation_Results.Is_Failure (Result) then
                  Result :=
                    Validation_Failure
                      (To_String_Type
                         (Validation_Failed_Message
                            (Seam.To_UTF_8_Text (Seam.Error_Text (Validation_Results.Get_Error (Result))))));
                  return;
               end if;
            end if;

            for J in 1 .. Natural (Validator_Store.Vectors.Length (Vec)) loop
               declare
                  Validator : constant Validator_Function := Validator_Store.Vectors.Element (Vec, J);
               begin
                  Result := Validator (Value);
               exception
                  when Error : others =>
                     Outcome := Raised_By (Error);
                     Result := Validation_Failure (Outcome.Exception_Message);
                     return;
               end;

               if Validation_Results.Is_Failure (Result) then
                  Result :=
                    Validation_Failure
                      (To_String_Type
                         (Validation_Failed_Message
                            (Seam.To_UTF_8_Text (Seam.Error_Text (Validation_Results.Get_Error (Result))))));
                  return;
               end if;
            end loop;
         end;
      end loop;
   end Check_Values;

   --  representations: list the allowed values.  The did-you-mean is a help
   --  line of the diagnostic (FUNC-DIAG-008), never part of this message.
   --  @relation(FUNC-VAL-004)
   function Format_Invalid_Value_Error (Input : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return
        Seam.To_UTF_8_Text
          (I18n_Calls.Tr_Template
             (Msgid   => "value '{0}' is not one of the allowed values: {1}",
              Ctxt    => "error",
              Params  => [To_String_Type (Input), To_String_Type (Valid_Values_Description (Quoted => True))],
              Default =>
                To_String_Type
                  ("value '"
                   & Input
                   & "' is not one of the allowed values: "
                   & Valid_Values_Description (Quoted => True))));
   end Format_Invalid_Value_Error;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Helpers
   ---------------------------------------------------------------------------

   function Value_String (Value : T) return Aclida.UTF_8.UTF_8_String is
   begin
      return Representation_Of (Value);
   end Value_String;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Procedures
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Enum_Argument Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Enum_Argument) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   --  Stores a typed value: the argument's text and raw copy, then the typed value and its raw octets.
   procedure Store_Typed
     (Arg     : in out Enum_Argument;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if To_UTF_8 (To_String_Type (Text))'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Aclida.CLI.Arguments.Argument (Arg), To_String_Type (Text), Raw, Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Store_Typed;

   procedure Store_Typed
     (Arg     : in out Enum_Option;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if To_UTF_8 (To_String_Type (Text))'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress
        (Aclida.CLI.Arguments.Argument (Arg), To_String_Type (Text), Raw, Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Store_Typed;

   procedure Store_Typed
     (Arg     : in out Enumeration_Environment_Variable;
      Parsed  : T;
      Text    : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   with
     Pre =>
       (if To_UTF_8 (To_String_Type (Text))'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
   is
   begin
      Aclida.CLI.Arguments.Store_Environment_Ingress (Arg, To_String_Type (Text), Raw, Outcome);
      if Validation_Results.Is_Ok (Outcome) then
         Value_Vectors.Append (Arg.Typed_Values, Parsed);
         Raw_Strings.Append (Arg.Raws, Raw);
      end if;
   end Store_Typed;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Enum_Argument; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Outcome);
      end if;
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg : in out Enum_Argument; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      --  A rejected value leaves Arg unchanged (ADR-0041): parse before storing
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      declare
         Provided : constant Aclida.UTF_8.UTF_8_String := Value;
      begin
         Store_Typed (Arg, Parsed_Value, Provided, To_UTF_8 (To_String_Type (Provided)), Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Enum_Argument) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Argument (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
      Raw_Strings.Clear (Arg.Raws);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access Enum_Argument; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   function Get_Allowed_Values_Description_Text (Arg : Enum_Argument) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Arg);
   begin
      return Valid_Values_Description;
   end Get_Allowed_Values_Description_Text;

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Argument) return String_Type is
   begin
      return To_String_Type (Get_Allowed_Values_Description_Text (Arg));
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Enum_Argument) return Aclida.CLI.Arguments.Allowed_Value_Details is
      pragma Unreferenced (Arg);
   begin
      return Build_Allowed_Value_Details;
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Enum_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      pragma Unreferenced (Arg);
   begin
      return Build_Completion_Values;
   end Get_Completion_Values;

   function Get_Default_Value_As_String_Text (Arg : access Enum_Argument) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Representation_Of (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return "";
      end if;
   end Get_Default_Value_As_String_Text;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Argument) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_As_String_Text (Arg));
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Enum_Argument) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   function Get_Default_Value_Text (Arg : access Enum_Argument; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Representation_Of (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value_Text;

   overriding
   function Get_Default_Value (Arg : access Enum_Argument; Index : Positive) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_Text (Arg, Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Enum_Option Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Enum_Option) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg : in out Enum_Option; Value : String_Type; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Outcome);
      end if;
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg : in out Enum_Option; Value : Aclida.UTF_8.UTF_8_String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      declare
         Provided : constant Aclida.UTF_8.UTF_8_String := Value;
      begin
         Store_Typed (Arg, Parsed_Value, Provided, To_UTF_8 (To_String_Type (Provided)), Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Enum_Option) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Option (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
      Raw_Strings.Clear (Arg.Raws);
   end Reset;

   overriding
   procedure Check_Validators
     (Arg : access Enum_Option; Result : out Validation_Result; Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   function Get_Allowed_Values_Description_Text (Arg : Enum_Option) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Arg);
   begin
      return Valid_Values_Description;
   end Get_Allowed_Values_Description_Text;

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Option) return String_Type is
   begin
      return To_String_Type (Get_Allowed_Values_Description_Text (Arg));
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed (Arg : Enum_Option) return Aclida.CLI.Arguments.Allowed_Value_Details is
      pragma Unreferenced (Arg);
   begin
      return Build_Allowed_Value_Details;
   end Get_Allowed_Values_Detailed;

   overriding
   function Get_Completion_Values (Arg : Enum_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      pragma Unreferenced (Arg);
   begin
      return Build_Completion_Values;
   end Get_Completion_Values;

   function Get_Default_Value_As_String_Text (Arg : access Enum_Option) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Representation_Of (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return "";
      end if;
   end Get_Default_Value_As_String_Text;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Option) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_As_String_Text (Arg));
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Enum_Option) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   function Get_Default_Value_Text (Arg : access Enum_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Representation_Of (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value_Text;

   overriding
   function Get_Default_Value (Arg : access Enum_Option; Index : Positive) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_Text (Arg, Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Constraint Builder Implementation
   ---------------------------------------------------------------------------

   --  Image function for enum values
   function Image (Value : T) return Aclida.UTF_8.UTF_8_String
   is (Representation_Of (Value));

   --  For enums, we only use Equals and Not_Equals, but we need all comparison
   --  operators for the generic instantiation. We'll provide dummy implementations.
   function Enum_Less_Than (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Less_Than;

   function Enum_Greater_Than (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Greater_Than;

   function Enum_Less_Or_Equal (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Less_Or_Equal;

   function Enum_Greater_Or_Equal (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Greater_Or_Equal;

   function Image_Text (Value : T) return String_Type
   is (To_String_Type (Image (Value)));

   package Enum_Typed_Constraints is new
     Aclida.CLI.Validation.Typed_Constraints
       (T               => T,
        Image           => Image_Text,
        "<"             => Enum_Less_Than,
        ">"             => Enum_Greater_Than,
        "<="            => Enum_Less_Or_Equal,
        ">="            => Enum_Greater_Or_Equal,
        Has_Typed_Value => Has_Typed_Value,
        Get_Typed_Value => Get_Typed_Value);

   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder is
   begin
      return Constraint_Builder'(Option_Ref => Option_Instance);
   end Constraints;

   function Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Enum_Typed_Constraints.Make_Equals_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Equals;

   function Not_Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref is
   begin
      return Enum_Typed_Constraints.Make_Not_Equals_Condition (Option_Instance => Self.Option_Ref, Value => Value);
   end Not_Equals;

   ---------------------------------------------------------------------------
   --  Strongly-Typed Constraint Helpers
   ---------------------------------------------------------------------------

   function When_Value_Requires
     (Option_Instance : Argument_Access; Value : T; Required_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      --  Build the rule: if option = value, then required args must be present
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Enum_Typed_Constraints.Make_Equals_Condition (Option_Instance, Value),
           Eff     => Must_Have (Required_Args),
           Targets => Required_Args);
   end When_Value_Requires;

   function When_Value_Forbids
     (Option_Instance : Argument_Access; Value : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      --  Build the rule: if option = value, then forbidden args must NOT be present
      return
        Value_Rule
          (Source  => Option_Instance,
           Cond    => Enum_Typed_Constraints.Make_Equals_Condition (Option_Instance, Value),
           Eff     => Must_Not_Have (Forbidden_Args),
           Targets => Forbidden_Args);
   end When_Value_Forbids;

   ---------------------------------------------------------------------------
   --  Alias Registration  @relation(FUNC-CE-001)
   ---------------------------------------------------------------------------

   procedure Add_Alias_For (Entity : Aclida.CLI.Arguments.Argument_Access; Value : T; Alias : Aclida.UTF_8.UTF_8_String)
   is
      pragma Unreferenced (Entity);
      Key : constant Aclida.UTF_8.UTF_8_String := Seam.To_UTF_8_Text (Simple_To_Lower (To_String_Type (Alias)));
   begin
      if Alias_Maps.Contains (Alias_Map, Storage.To_Stored (Key)) then
         if Alias_Maps.Element (Alias_Map, Storage.To_Stored (Key)) /= Value then
            raise Ada.Assertions.Assertion_Error
              with ("Alias '" & Alias & "' already registered for a different value");
         end if;
      else
         Alias_Maps.Include (Alias_Map, Storage.To_Stored (Key), Value);
      end if;
   end Add_Alias_For;

   ---------------------------------------------------------------------------
   --  Enumeration_Environment_Variable Creation  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default_Hint    : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
   is
      Result : constant Argument_Access := new Enumeration_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Aclida.CLI.Arguments.Set_Default_Hint
        (Result.all, Aclida.CLI.Arguments.Hint_String (Default_Hint));  --  @relation(FUNC-HELP-020)
      return Result;
   end Create_Environment_Variable;

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Default         : T) return Argument_Access
   is
      Result : constant Argument_Access := new Enumeration_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Value_Vectors.Append (Enumeration_Environment_Variable (Result.all).Default_Values, Default);
      return Result;
   end Create_Environment_Variable;

   function Create_Environment_Variable
     (Name            : Aclida.UTF_8.UTF_8_String;
      Description     : Aclida.UTF_8.UTF_8_String := "";
      Arity_In        : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Group_ID        : Aclida.UTF_8.UTF_8_String := "";
      Category        : Aclida.CLI.Arguments.Category_Access := null;
      Hidden          : Boolean := False;
      Sensitive       : Boolean := False;
      Allow_Empty_Env : Boolean := False;
      Defaults        : Value_Vector) return Argument_Access
   is
      Result : constant Argument_Access := new Enumeration_Environment_Variable;
   begin
      Aclida.CLI.Arguments.Set_Env_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Name (Result.all, To_String_Type (Name));
      Aclida.CLI.Arguments.Set_Description (Result.all, To_String_Type (Description));
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Aclida.CLI.Arguments.Set_Group_ID
        (Aclida.CLI.Arguments.Abstract_Argument (Result.all), To_String_Type (Group_ID));
      Aclida.CLI.Arguments.Set_Category (Result.all, Category);
      Aclida.CLI.Arguments.Set_Hidden (Result.all, Hidden);
      Aclida.CLI.Arguments.Set_Sensitive (Result.all, Sensitive);
      Aclida.CLI.Arguments.Set_Allow_Empty_Env (Result.all, Allow_Empty_Env);
      Enumeration_Environment_Variable (Result.all).Default_Values := Defaults;
      return Result;
   end Create_Environment_Variable;

   ---------------------------------------------------------------------------
   --  Enumeration_Environment_Variable Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Enumeration_Environment_Variable) return Boolean is
   begin
      return not Value_Vectors.Is_Empty (Arg.Typed_Values);
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : String_Type;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_String (Arg, Seam.To_UTF_8_Text (Value), Outcome);
      end if;
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      declare
         Provided : constant Aclida.UTF_8.UTF_8_String := Value;
      begin
         Store_Typed (Arg, Parsed_Value, Provided, To_UTF_8 (To_String_Type (Provided)), Outcome);
      end;
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Enumeration_Environment_Variable) is
   begin
      Arg.Typed_Values := Value_Vectors.Empty_Vector;
      Arg.Raws := Raw_Strings.Empty_Vector;
   --  Default_Values are declaration data: a per-run reset keeps them (KI-009)
   end Reset;

   overriding
   procedure Check_Validators
     (Arg     : access Enumeration_Environment_Variable;
      Result  : out Validation_Result;
      Outcome : out Aclida.CLI.Callback_Outcome.Outcome) is
   begin
      Check_Values (Arg.Type_Validator, Arg.Validators, Arg.Typed_Values, Result, Outcome);
   end Check_Validators;

   function Get_Allowed_Values_Description_Text
     (Arg : Enumeration_Environment_Variable) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Arg);
   begin
      return Valid_Values_Description;
   end Get_Allowed_Values_Description_Text;

   overriding
   function Get_Allowed_Values_Description (Arg : Enumeration_Environment_Variable) return String_Type is
   begin
      return To_String_Type (Get_Allowed_Values_Description_Text (Arg));
   end Get_Allowed_Values_Description;

   overriding
   function Get_Allowed_Values_Detailed
     (Arg : Enumeration_Environment_Variable) return Aclida.CLI.Arguments.Allowed_Value_Details
   is
      pragma Unreferenced (Arg);
   begin
      return Build_Allowed_Value_Details;
   end Get_Allowed_Values_Detailed;

   function Get_Default_Value_As_String_Text
     (Arg : access Enumeration_Environment_Variable) return Aclida.UTF_8.UTF_8_String is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         return Representation_Of (Value_Vectors.First_Element (Arg.Default_Values));
      else
         return "";
      end if;
   end Get_Default_Value_As_String_Text;

   overriding
   function Get_Default_Value_As_String (Arg : access Enumeration_Environment_Variable) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_As_String_Text (Arg));
   end Get_Default_Value_As_String;

   overriding
   function Default_Count (Arg : access Enumeration_Environment_Variable) return Natural is
   begin
      return Natural (Value_Vectors.Length (Arg.Default_Values));
   end Default_Count;

   function Get_Default_Value_Text
     (Arg : access Enumeration_Environment_Variable; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Representation_Of (Value_Vectors.Element (Arg.Default_Values, Value_Vectors.Extended_Index (Index)));
   end Get_Default_Value_Text;

   overriding
   function Get_Default_Value (Arg : access Enumeration_Environment_Variable; Index : Positive) return String_Type is
   begin
      return To_String_Type (Get_Default_Value_Text (Arg, Index));
   end Get_Default_Value;

   ---------------------------------------------------------------------------
   --  Accepted values, aliases included (FUNC-DIAG-008)
   ---------------------------------------------------------------------------

   overriding
   function Get_Accepted_Values (Arg : Enum_Argument) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      pragma Unreferenced (Arg);
   begin
      return Build_Accepted_Values;
   end Get_Accepted_Values;

   overriding
   function Get_Accepted_Values (Arg : Enum_Option) return Aclida.CLI.Arguments.String_Type_Vectors.Vector is
      pragma Unreferenced (Arg);
   begin
      return Build_Accepted_Values;
   end Get_Accepted_Values;

   overriding
   function Get_Accepted_Values
     (Arg : Enumeration_Environment_Variable) return Aclida.CLI.Arguments.String_Type_Vectors.Vector
   is
      pragma Unreferenced (Arg);
   begin
      return Build_Accepted_Values;
   end Get_Accepted_Values;

   ---------------------------------------------------------------------------
   --  Constructor: Optional-Value Option (FUNC-PARSE-029)
   --  Delegates to Create_Option, then records the implicit values as text
   --  (the image used by Get_Default_Value_As_String).
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : T;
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
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Default_Hint        => Default_Hint);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => 1);
   begin
      Aclida.Containers.String_Vectors.Append (Images, Representation_Of (Implicit_Value));
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Value      : T;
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
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Default             => Default);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => 1);
   begin
      Aclida.Containers.String_Vectors.Append (Images, Representation_Of (Implicit_Value));
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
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
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Default_Hint        => Default_Hint);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => Value_Vectors.Length (Implicit_Values));
   begin
      for V of Implicit_Values loop
         Aclida.Containers.String_Vectors.Append (Images, Representation_Of (V));
      end loop;
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   --  @relation(FUNC-PARSE-029)
   function Create_Optional_Value_Option
     (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
      Short_Name          : Character_Type := Character_Type'Val (0);
      Description         : Aclida.UTF_8.UTF_8_String := "";
      Arity_In            : Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
      Delimiters          : Aclida.CLI.Arguments.Delimiter_Set := Aclida.CLI.Arguments.No_Delimiters;
      Implicit_Values     : Value_Vector;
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
      Result : constant Argument_Access :=
        Create_Option
          (Long_Name           => Long_Name,
           Short_Name          => Short_Name,
           Description         => Description,
           Arity_In            => Arity_In,
           Delimiters          => Delimiters,
           Is_Deprecated       => Is_Deprecated,
           Deprecation_Message => Deprecation_Message,
           Group_ID            => Group_ID,
           Category            => Category,
           Hidden              => Hidden,
           Inheritable         => Inheritable,
           Occurrences         => Occurrences,
           Required            => Required,
           Value_Hint          => Value_Hint,
           Completion_Provider => Completion_Provider,
           Env_Name            => Env_Name,
           Env_Is_Explicit     => Env_Is_Explicit,
           Sensitive           => Sensitive,
           Allow_Empty_Env     => Allow_Empty_Env,
           Defaults            => Defaults);
      Images : Aclida.Containers.String_Vectors.Vector (Capacity => Value_Vectors.Length (Implicit_Values));
   begin
      for V of Implicit_Values loop
         Aclida.Containers.String_Vectors.Append (Images, Representation_Of (V));
      end loop;
      Aclida.CLI.Arguments.Set_Optional_Value (Aclida.CLI.Arguments.Option'Class (Result.all), Images);
      return Result;
   end Create_Optional_Value_Option;

   ---------------------------------------------------------------------------
   --  Typed-Value Introspection (ADR-0033 §5)  @relation(FUNC-HELP-007)
   ---------------------------------------------------------------------------

   --  The facts shared by the three entity types: every value (input
   --  spelling, Ada image, aliases, description), case-insensitive input,
   --  the validators.
   function Enumeration_Type_Info
     (Validators : Validator_List; Type_Validator : Type_Validator_Access) return Aclida.CLI.Arguments.Type_Info
   is
      package Info_Vectors renames Aclida.CLI.Arguments.Enumeration_Value_Info_Vectors;
      Info : Aclida.CLI.Arguments.Type_Info :=
        (Kind               => Aclida.CLI.Arguments.Kind_Enumeration,
         Case_Insensitive   => True,
         Validator_Count    => Count_Of_Validators (Validators),
         Has_Type_Validator => Type_Validator /= null,
         others             => <>);
   begin
      for E in T'First .. T'Last loop
         declare
            Item   : Aclida.CLI.Arguments.Enumeration_Value_Info :=
              (Value       => To_String_Type (Representation_Of (E)),
               Image       => From_Wide_Wide_String (T'Wide_Wide_Image (E)),
               Description => To_String_Type (Description_Of (E)),
               others      => <>);
            Cursor : Alias_Maps.Cursor := Alias_Maps.First (Alias_Map);
         begin
            while Alias_Maps.Has_Element (Alias_Map, Cursor) loop
               if Alias_Maps.Element (Alias_Map, Cursor) = E then
                  Aclida.CLI.Arguments.String_Type_Vectors.Append
                    (Item.Aliases, To_String_Type (Storage.Value (Alias_Maps.Key (Alias_Map, Cursor))));
               end if;
               Alias_Maps.Next (Alias_Map, Cursor);
            end loop;
            Info_Vectors.Append (Info.Values, Item);
         end;
      end loop;
      return Info;
   end Enumeration_Type_Info;

   overriding
   function Get_Type_Info (Arg : Enum_Argument) return Aclida.CLI.Arguments.Type_Info
   is (Enumeration_Type_Info (Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : Enum_Option) return Aclida.CLI.Arguments.Type_Info
   is (Enumeration_Type_Info (Arg.Validators, Arg.Type_Validator));

   overriding
   function Get_Type_Info (Arg : Enumeration_Environment_Variable) return Aclida.CLI.Arguments.Type_Info
   is (Enumeration_Type_Info (Arg.Validators, Arg.Type_Validator));

   --  Whether Arg is an argument, an option or an environment variable of this type: the three kinds Raws_Of serves.
   function Is_Raw_Holder (Arg : Argument_Access) return Boolean
   is (Arg.all in Enum_Argument'Class
       or else Arg.all in Enum_Option'Class
       or else Arg.all in Enumeration_Environment_Variable'Class);

   --  The raw octets of the typed values of Arg, which is one of the three kinds (Is_Raw_Holder).
   function Raws_Of (Arg : Argument_Access) return Raw_Strings.Vector with Pre => Is_Raw_Holder (Arg) is
   begin
      if Arg.all in Enum_Argument'Class then
         return Enum_Argument'Class (Arg.all).Raws;
      elsif Arg.all in Enum_Option'Class then
         return Enum_Option'Class (Arg.all).Raws;
      else
         return Enumeration_Environment_Variable'Class (Arg.all).Raws;
      end if;
   end Raws_Of;

   function Get_Raw_Value_At (Arg : Argument_Access; Index : Positive) return String is
      --  1 <= Index <= Value_Count (Arg) implies a holder: Value_Count is 0 outside the three kinds.
      Raws : constant Raw_Strings.Vector := Raws_Of (Arg);
   begin
      if Index <= Natural (Raw_Strings.Length (Raws)) then
         return Aclida.CLI.Stored_String_Vectors.Rebase (Raw_Strings.Element (Raws, Index));
      end if;
      --  Not stored: the value is a default, whose raw value is the text its Get_Default_Value renders.
      if Index <= Aclida.CLI.Arguments.Default_Count (Arg) then
         return
           Aclida.CLI.Stored_String_Vectors.Rebase (To_UTF_8 (Aclida.CLI.Arguments.Get_Default_Value (Arg, Index)));
      end if;
      return "";
   end Get_Raw_Value_At;

   function Get_Raw_Value (Arg : Argument_Access) return String is
   begin
      return Get_Raw_Value_At (Arg, 1);
   end Get_Raw_Value;

   function Get_Raw_Values (Arg : Argument_Access) return Aclida.CLI.Native_Vectors.Vector is
      Result : Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
   begin
      --  A handle of another kind has no raw values: the loop below must not reach Raws_Of.
      if not Is_Raw_Holder (Arg) then
         return Result;
      end if;
      for I in 1 .. Value_Count (Arg) loop
         pragma Loop_Invariant (Aclida.CLI.Native_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
         pragma
           Loop_Invariant
             (for all J in 1 .. I - 1 => Aclida.CLI.Native_Vectors.Element (Result, J) = Get_Raw_Value_At (Arg, J));
         Aclida.CLI.Native_Vectors.Append (Result, Get_Raw_Value_At (Arg, I));
      end loop;
      return Result;
   end Get_Raw_Values;

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Enum_Argument; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_Ingress (Arg, Seam.To_UTF_8_Text (Value), Raw, Outcome);
      end if;
   end Add_Value_From_Ingress;

   procedure Add_Value_From_Ingress
     (Arg     : in out Enum_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      Store_Typed (Arg, Parsed_Value, Value, Raw, Outcome);
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_Ingress
     (Arg : in out Enum_Option; Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_Ingress (Arg, Seam.To_UTF_8_Text (Value), Raw, Outcome);
      end if;
   end Add_Value_From_Ingress;

   procedure Add_Value_From_Ingress
     (Arg     : in out Enum_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      Store_Typed (Arg, Parsed_Value, Value, Raw, Outcome);
   end Add_Value_From_Ingress;

   overriding
   procedure Add_Value_From_Ingress
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      if not Aclida.CLI.Ingress.Length_OK (String_Types.Length (Value), Aclida.CLI.Ingress.Argv_Limit) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
      else
         Add_Value_From_Ingress (Arg, Seam.To_UTF_8_Text (Value), Raw, Outcome);
      end if;
   end Add_Value_From_Ingress;

   procedure Add_Value_From_Ingress
     (Arg     : in out Enumeration_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed_Value : T;
   begin
      if not Parse_Enum_Value (Value, Parsed_Value) then
         Outcome := Aclida.CLI.Types.Validation_Failure (To_String_Type (Format_Invalid_Value_Error (Value)));
         return;
      end if;
      Store_Typed (Arg, Parsed_Value, Value, Raw, Outcome);
   end Add_Value_From_Ingress;

end Aclida.CLI.Types.Constrained.Enumerations;
