-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Renderer - Help IR to Plain Text Renderer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-012)

with Ada.Characters.Latin_1;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help.Layout;
with Aclida.Defaults;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help.Renderer
  with SPARK_Mode => Off
is

   package UB renames Ada.Strings.Unbounded;
   package Root_RC renames Aclida.CLI.Commands.Root_Command;
   package Lay renames Aclida.CLI.Help.Layout;

   use type Root_RC.Root_Command_Access;
   use type Root_RC.Options_Format_Config;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   procedure App (R : in out UB.Unbounded_String; S : String) renames UB.Append;

   procedure App (R : in out UB.Unbounded_String; S : String_Type) is
   begin
      UB.Append (R, As_UTF_8 (S));
   end App;

   --  The internal buffer carries UTF-8 bytes so multi-byte placeholders
   --  (e.g. the U+2026 variadic ellipsis) survive on Unicode-aware backends.
   --  We decode it back to a String_Type, falling back to a Latin-1
   --  interpretation if the produced bytes are not valid UTF-8.
   function Buffer_To_ST (Bytes : String) return String_Type is
     (Get_Value_Or (Decode_UTF_8 (Bytes), To_String_Type (Bytes)));

   function Spaces (Count : Natural) return String is
   begin
      if Count = 0 then
         return "";
      else
         return (1 .. Count => ' ');
      end if;
   end Spaces;

   procedure Append_With_Separator (Target : in out String_Type; Separator : String_Type; Text : String_Type) is
   begin
      if Length (Text) = 0 then
         return;
      end if;

      if Length (Target) = 0 then
         Target := Text;
      else
         Target := Target & Separator & Text;
      end if;
   end Append_With_Separator;

   function Looks_Like_Number (S : String_Type) return Boolean is
      S_Lat : constant String := As_UTF_8 (S);
   begin
      return S_Lat'Length > 0 and then S_Lat (S_Lat'First) in '0' .. '9' | '-' | '+';
   end Looks_Like_Number;

   function Style_Allowed_Text (S : String_Type; Caps : Termicap.Capabilities.Terminal_Capabilities) return String_Type
   is
      S_Lat : constant String := As_UTF_8 (S);
      Dim   : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.Allowed_Annotation;
      Num   : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.Number_Value;
      Str_S : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.String_Value;

      function Token_Style (T : String) return Aclida.Style.Style_Type is
      begin
         if T'Length > 0 and then T (T'First) in '0' .. '9' | '-' | '+' then
            return Num;
         else
            return Str_S;
         end if;
      end Token_Style;

      function Split_And_Style (Text : String) return String_Type is
         Pos    : Natural := Text'First;
         Result : String_Type := To_String_Type ("");
      begin
         while Pos <= Text'Last loop
            declare
               Rest  : constant String := Text (Pos .. Text'Last);
               C_Pos : constant Natural := Ada.Strings.Fixed.Index (Rest, ", ");
               S_Pos : constant Natural := Ada.Strings.Fixed.Index (Rest, "/");
               Next  : Natural := 0;
               S_Len : Natural := 0;
            begin
               if C_Pos > 0 and then (S_Pos = 0 or else C_Pos <= S_Pos) then
                  Next := C_Pos;
                  S_Len := 2;
               elsif S_Pos > 0 then
                  Next := S_Pos;
                  S_Len := 1;
               end if;
               if Next = 0 then
                  Result := Result & Aclida.Style.Render (Token_Style (Rest), To_String_Type (Rest), Caps);
                  Pos := Text'Last + 1;
               else
                  if Next > Pos then
                     Result :=
                       Result
                       & Aclida.Style.Render
                           (Token_Style (Text (Pos .. Next - 1)), To_String_Type (Text (Pos .. Next - 1)), Caps);
                  end if;
                  Result := Result & Aclida.Style.Render (Dim, To_String_Type (Text (Next .. Next + S_Len - 1)), Caps);
                  Pos := Next + S_Len;
               end if;
            end;
         end loop;
         return Result;
      end Split_And_Style;

   begin
      if S_Lat'Length >= 7 and then S_Lat (S_Lat'First) = '[' and then S_Lat (S_Lat'Last) = ']' then
         declare
            Inner  : constant String := S_Lat (S_Lat'First + 1 .. S_Lat'Last - 1);
            DD_Pos : constant Natural := Ada.Strings.Fixed.Index (Inner, " .. ");
         begin
            if DD_Pos > 0 then
               return
                 Aclida.Style.Render (Dim, To_String_Type ("["), Caps)
                 & Aclida.Style.Render (Num, To_String_Type (Inner (Inner'First .. DD_Pos - 1)), Caps)
                 & Aclida.Style.Render (Dim, To_String_Type (" .. "), Caps)
                 & Aclida.Style.Render (Num, To_String_Type (Inner (DD_Pos + 4 .. Inner'Last)), Caps)
                 & Aclida.Style.Render (Dim, To_String_Type ("]"), Caps);
            end if;
         end;
      end if;
      if Looks_Like_Number (S) then
         return Aclida.Style.Render (Num, S, Caps);
      end if;
      return Split_And_Style (S_Lat);
   end Style_Allowed_Text;

   ---------------------------------------------------------------------------
   --  Internal: render annotation text (canonical format).
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Annotation_Text (Ann : Annotation) return String_Type is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      case Ann.Kind is
         when Annot_Arity          =>
            return Ann.Text;

         when Annot_Default_Value  =>
            declare
               Value_Style : constant Aclida.Style.Style_Type :=
                 (if Looks_Like_Number (Ann.Text)
                  then Aclida.Defaults.Help_Styles.Number_Value
                  else Aclida.Defaults.Help_Styles.String_Value);
            begin
               return
                 Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Default_Annotation, To_String_Type ("[default: "), Caps)
                 & Aclida.Style.Render (Value_Style, Ann.Text, Caps)
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Default_Annotation, To_String_Type ("]"), Caps);
            end;

         when Annot_Allowed_Values =>
            return
              Aclida.Style.Render (Aclida.Defaults.Help_Styles.Allowed_Annotation, To_String_Type ("Allowed: "), Caps)
              & Style_Allowed_Text (Ann.Text, Caps);

         when Annot_Env            =>
            if Ann.Hide_Name then
               --  Suppress the env name in the Environment_Variables section
               --  (already shown in the left column). Only emit attributes.
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  return To_String_Type ("[sensitive, empty value accepted]");
               elsif Ann.Is_Sensitive then
                  return To_String_Type ("[sensitive]");
               elsif Ann.Allow_Empty then
                  return To_String_Type ("[empty value accepted]");
               else
                  return Empty_String;
               end if;
            end if;
            declare
               Attrs : String_Type := Empty_String;
            begin
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  Attrs := To_String_Type (", sensitive, empty value accepted");
               elsif Ann.Is_Sensitive then
                  Attrs := To_String_Type (", sensitive");
               elsif Ann.Allow_Empty then
                  Attrs := To_String_Type (", empty value accepted");
               end if;
               return
                 Aclida.Style.Render (Aclida.Defaults.Help_Styles.Env_Annotation, To_String_Type ("[env: "), Caps)
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, Ann.Env_Name, Caps)
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Env_Annotation, Attrs & To_String_Type ("]"), Caps);
            end;

         when Annot_Deprecated     =>
            declare
               Label : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
               Inner : constant String_Type :=
                 (if Length (Ann.Text) > 0 then Label & To_String_Type (": ") & Ann.Text else Label);
            begin
               return
                 To_String_Type ("(")
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
                 & To_String_Type (")");
            end;

         when Annot_Sensitive      =>
            return To_String_Type ("[sensitive]");
      end case;
   end Annotation_Text;

   function Deprecated_Annotation_Text (Annotations : Annotation_List) return String_Type is
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind = Annot_Deprecated then
               return Annotation_Text (Ann);
            end if;
         end;
      end loop;

      return Empty_String;
   end Deprecated_Annotation_Text;

   function Join_Non_Deprecated_Annotations (Annotations : Annotation_List) return String_Type is
      Result    : String_Type := Empty_String;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind /= Annot_Deprecated then
               Append_With_Separator (Result, To_String_Type ("  "), Annotation_Text (Ann));
            end if;
         end;
      end loop;

      return Result;
   end Join_Non_Deprecated_Annotations;

   type Parsed_Left_Column is record
      Short_Flag        : String_Type := Empty_String;
      Long_Flag         : String_Type := Empty_String;
      Value_Placeholder : String_Type := Empty_String;
   end record;

   function Parse_Left_Column (Left_Column : String_Type) return Parsed_Left_Column is
      --  Use String_Type slicing so multi-byte content inside the value
      --  placeholder (e.g. the U+2026 variadic ellipsis) is preserved on
      --  Unicode-aware backends. Structural separators (",", " ", "-") are
      --  pure ASCII so Index_Latin_1 byte/char lookup is sound.
      Len       : constant Natural := Length (Left_Column);
      Result    : Parsed_Left_Column;
      Comma_Pos : constant Natural := Index (Left_Column, String'(", "));
      Cursor    : Natural := 1;

      function Char_At (Pos : Positive) return Character is
        (if Pos <= Len then Character'Val (Character_Type'Pos (Element (Left_Column, Pos)))
         else ASCII.NUL);
   begin
      if Len = 0 then
         return Result;
      end if;

      if Len >= 2 and then Char_At (1) = '-' and then Char_At (2) /= '-' then
         if Comma_Pos > 0 then
            Result.Short_Flag := Slice (Left_Column, 1, Comma_Pos - 1);
            Cursor := Comma_Pos + 2;
         else
            Result.Short_Flag := Left_Column;
            return Result;
         end if;
      end if;

      if Cursor <= Len and then Char_At (Cursor) = '-' then
         declare
            Rest_First     : constant Positive := Cursor;
            --  Find a space starting from Cursor by slicing the tail.
            Tail           : constant String_Type := Slice (Left_Column, Rest_First, Len);
            Tail_Space     : constant Natural := Index (Tail, String'(" "));
            Long_Last      : Natural := Len;
            Placeholder_At : Natural := 0;
         begin
            if Tail_Space > 0 then
               Long_Last := Rest_First + Tail_Space - 2;
               Placeholder_At := Rest_First + Tail_Space;
            end if;

            if Long_Last >= Rest_First then
               Result.Long_Flag := Slice (Left_Column, Rest_First, Long_Last);
            end if;

            if Placeholder_At in 1 .. Len then
               Result.Value_Placeholder := Slice (Left_Column, Placeholder_At, Len);
            end if;
         end;
      end if;

      return Result;
   end Parse_Left_Column;

   function Annotation_For_Field (Def_Entry : Definition_Entry; Field : Root_RC.Option_Field) return String_Type is
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Def_Entry.Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Def_Entry.Annotations, I);
         begin
            case Field is
               when Root_RC.Field_Arity      =>
                  if Ann.Kind = Annot_Arity then
                     return Annotation_Text (Ann);
                  end if;

               when Root_RC.Field_Default    =>
                  if Ann.Kind = Annot_Default_Value then
                     return Annotation_Text (Ann);
                  end if;

               when Root_RC.Field_Allowed    =>
                  if Ann.Kind = Annot_Allowed_Values then
                     return Annotation_Text (Ann);
                  end if;

               when Root_RC.Field_Env        =>
                  if Ann.Kind = Annot_Env then
                     return Annotation_Text (Ann);
                  end if;

               when Root_RC.Field_Deprecated =>
                  if Ann.Kind = Annot_Deprecated then
                     return Annotation_Text (Ann);
                  end if;

               when others                   =>
                  null;
            end case;
         end;
      end loop;

      return Empty_String;
   end Annotation_For_Field;

   type New_Line_Text_Array is array (Positive range 1 .. Root_RC.Max_Option_Field_Specs) of String_Type;

   type Formatted_Entry is record
      Left_Text      : String_Type := Empty_String;
      Right_Text     : String_Type := Empty_String;
      New_Line_Count : Natural := 0;
      New_Line_Texts : New_Line_Text_Array := [others => Empty_String];
   end record;

   function Format_Entry (Def_Entry : Definition_Entry; Config : Root_RC.Options_Format_Config) return Formatted_Entry
   is
      Left_Parts : constant Parsed_Left_Column := Parse_Left_Column (Def_Entry.Left_Column);
      Result     : Formatted_Entry;
   begin
      for I in 1 .. Config.Length loop
         declare
            Spec : constant Root_RC.Option_Field_Spec := Config.Fields (I);
            Text : String_Type := Empty_String;
         begin
            case Spec.Field is
               when Root_RC.Field_Short_Flag        =>
                  Text := Left_Parts.Short_Flag;

               when Root_RC.Field_Long_Flag         =>
                  Text := Left_Parts.Long_Flag;

               when Root_RC.Field_Value_Placeholder =>
                  Text := Left_Parts.Value_Placeholder;

               when Root_RC.Field_Description       =>
                  Text := Def_Entry.Right_Column;

               when Root_RC.Field_Arity
                  | Root_RC.Field_Default
                  | Root_RC.Field_Allowed
                  | Root_RC.Field_Env
                  | Root_RC.Field_Deprecated        =>
                  Text := Annotation_For_Field (Def_Entry, Spec.Field);
            end case;

            if Length (Text) > 0 then
               case Spec.Placement is
                  when Root_RC.Placement_Left     =>
                     Append_With_Separator (Result.Left_Text, Spec.Separator, Text);

                  when Root_RC.Placement_Right    =>
                     Append_With_Separator (Result.Right_Text, Spec.Separator, Text);

                  when Root_RC.Placement_New_Line =>
                     Result.New_Line_Count := Result.New_Line_Count + 1;
                     Result.New_Line_Texts (Result.New_Line_Count) := Text;
               end case;
            end if;
         end;
      end loop;

      if Length (Result.Left_Text) = 0 then
         Result.Left_Text := Def_Entry.Left_Column;
      end if;

      return Result;
   end Format_Entry;

   function Measure_Configured_Left_Width
     (Entries : Definition_List; Config : Root_RC.Options_Format_Config; Width : Positive) return Natural
   is
      Max_Left : Natural := 0;
      Cap      : constant Natural := Width * 40 / 100;
      Count    : constant Natural := Natural (Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry  : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_Width : constant Natural := Length (Format_Entry (Def_Entry, Config).Left_Text);
         begin
            if not Def_Entry.Is_Hidden and then Left_Width > Max_Left then
               Max_Left := Left_Width;
            end if;
         end;
      end loop;

      if Max_Left > Cap then
         Max_Left := Cap;
      end if;

      if Max_Left > Width then
         Max_Left := Width;
      end if;

      return Max_Left;
   end Measure_Configured_Left_Width;

   procedure Append_Wrapped_Line
     (Acc                 : in out UB.Unbounded_String;
      Prefix              : String;
      Text                : String_Type;
      Total_Width         : Positive;
      Continuation_Indent : Natural)
   is
      Effective_Width : constant Positive :=
        (if Continuation_Indent < Total_Width then Total_Width - Continuation_Indent else 1);
      Wrapped         : constant String := As_UTF_8 (Lay.Word_Wrap (Text, Effective_Width, Indent => 0));
   begin
      App (Acc, Prefix);
      if Length (Text) > 0 then
         for I in Wrapped'Range loop
            App (Acc, String'(1 => Wrapped (I)));
            if Wrapped (I) = LF and then I < Wrapped'Last then
               App (Acc, Spaces (Continuation_Indent));
            end if;
         end loop;
      end if;
      App (Acc, String'(1 => LF));
   end Append_Wrapped_Line;

   function Render_Configured_Entries
     (Entries : Definition_List; Config : Root_RC.Options_Format_Config; Width : Positive; Indent : Natural := 2)
      return String_Type
   is
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := 2;
      Left_Width  : constant Natural := Measure_Configured_Left_Width (Entries, Config, Width);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Formatted : constant Formatted_Entry := Format_Entry (Def_Entry, Config);
            Left_S    : constant String := As_UTF_8 (Formatted.Left_Text);
         begin
            if not Def_Entry.Is_Hidden then
               if Length (Formatted.Right_Text) > 0 then
                  if Left_S'Length <= Left_Width then
                     Append_Wrapped_Line
                       (Result,
                        Spaces (Indent) & Left_S & Spaces (Left_Width - Left_S'Length + Gap),
                        Formatted.Right_Text,
                        Width,
                        Right_Start);
                  else
                     Append_Wrapped_Line (Result, Spaces (Indent) & Left_S, Empty_String, Width, Right_Start);
                     Append_Wrapped_Line (Result, Spaces (Right_Start), Formatted.Right_Text, Width, Right_Start);
                  end if;
               else
                  Append_Wrapped_Line (Result, Spaces (Indent) & Left_S, Empty_String, Width, Right_Start);
               end if;

               for J in 1 .. Formatted.New_Line_Count loop
                  Append_Wrapped_Line (Result, Spaces (Right_Start), Formatted.New_Line_Texts (J), Width, Right_Start);
               end loop;
            end if;
         end;
      end loop;

      return Buffer_To_ST (UB.To_String (Result));
   end Render_Configured_Entries;

   ---------------------------------------------------------------------------
   --  Internal: apply Placeholder_Delimiter style to bracket characters and
   --  Placeholder style to the inner content of a single token like <META>
   --  or [name...].  Used by both option value placeholders and positional
   --  argument names.
   ---------------------------------------------------------------------------

   function Style_Placeholder_Token (S : String_Type; Caps : Termicap.Capabilities.Terminal_Capabilities) return String
   is
      --  Inspect/slice via String_Type so multi-byte content (e.g. the
      --  U+2026 variadic ellipsis) is preserved on Unicode backends. Going
      --  through As_UTF_8 + To_String_Type would re-decode the UTF-8 bytes
      --  as Latin-1 and double-encode the ellipsis.
      Len      : constant Natural := Length (S);
      Is_Open  : constant Boolean :=
        Len > 0
        and then (Character_Type'Pos (Element (S, 1)) = Character'Pos ('<')
                  or else Character_Type'Pos (Element (S, 1)) = Character'Pos ('['));
      Is_Close : constant Boolean :=
        Len > 0
        and then (Character_Type'Pos (Element (S, Len)) = Character'Pos ('>')
                  or else Character_Type'Pos (Element (S, Len)) = Character'Pos (']'));
   begin
      if Len >= 2 and then Is_Open and then Is_Close then
         declare
            Open    : constant String_Type := Slice (S, 1, 1);
            Content : constant String_Type := Slice (S, 2, Len - 1);
            Close   : constant String_Type := Slice (S, Len, Len);
         begin
            return
              As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, Open, Caps))
              & As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, Content, Caps))
              & As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder_Delimiter, Close, Caps));
         end;
      else
         return As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, S, Caps));
      end if;
   end Style_Placeholder_Token;

   ---------------------------------------------------------------------------
   --  Internal: build styled option/flag left column from unstyled text.
   --  Name token (short + long flags) gets Literal style; value placeholder
   --  gets Placeholder style.  Falls back to raw Latin-1 when parsing yields
   --  no recognised parts.
   ---------------------------------------------------------------------------

   function Style_Left_Column
     (Left_Column : String_Type; Caps : Termicap.Capabilities.Terminal_Capabilities) return String
   is
      Parsed : constant Parsed_Left_Column := Parse_Left_Column (Left_Column);

      function Style_Flag (S : String_Type) return String
      is (As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, S, Caps)));

      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      if Length (Parsed.Short_Flag) = 0 and then Length (Parsed.Long_Flag) = 0 then
         return As_UTF_8 (Left_Column);
      end if;

      if Length (Parsed.Short_Flag) > 0 then
         UB.Append (Result, Style_Flag (Parsed.Short_Flag));
         if Length (Parsed.Long_Flag) > 0 then
            UB.Append (Result, ", ");
         end if;
      end if;

      if Length (Parsed.Long_Flag) > 0 then
         UB.Append (Result, Style_Flag (Parsed.Long_Flag));
      end if;

      if Length (Parsed.Value_Placeholder) > 0 then
         UB.Append (Result, " " & Style_Placeholder_Token (Parsed.Value_Placeholder, Caps));
      end if;

      return UB.To_String (Result);
   end Style_Left_Column;

   function Render_Canonical_Entries
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2) return String_Type
   is
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := 2;
      Left_Width  : constant Natural := Lay.Measure_Definition_Width (Entries, Width);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : constant Positive := (if Right_Start < Width then Width - Right_Start else 1);
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_S             : constant String := As_UTF_8 (Def_Entry.Left_Column);
            Left_Styled        : constant String := Style_Left_Column (Def_Entry.Left_Column, Caps);
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations);
            Joined_Annotations : constant String_Type := Join_Non_Deprecated_Annotations (Def_Entry.Annotations);
            Right_Text         : String_Type := Def_Entry.Right_Column;
         begin
            if not Def_Entry.Is_Hidden then
               if Length (Deprecated_Text) > 0 then
                  if Length (Right_Text) = 0 then
                     Right_Text := Deprecated_Text;
                  else
                     Right_Text := Deprecated_Text & To_String_Type ("  ") & Right_Text;
                  end if;
               end if;

               if Left_S'Length <= Left_Width then
                  declare
                     Prefix : constant String :=
                       Spaces (Indent) & Left_Styled & Spaces (Left_Width - Left_S'Length + Gap);
                     Desc_S : constant String := As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0));
                  begin
                     App (Result, Prefix);
                     App (Result, Desc_S);

                     if Length (Joined_Annotations) > 0 then
                        if Length (Right_Text) = 0 then
                           App (Result, As_UTF_8 (Joined_Annotations));
                        elsif Length (Right_Text) + 2 + Length (Joined_Annotations) <= Right_Width then
                           App (Result, String'("  "));
                           App (Result, As_UTF_8 (Joined_Annotations));
                        else
                           App (Result, String'(1 => LF));
                           App (Result, Spaces (Right_Start));
                           App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                        end if;
                     end if;

                     App (Result, String'(1 => LF));
                  end;
               else
                  App (Result, Spaces (Indent));
                  App (Result, Left_Styled);
                  App (Result, String'(1 => LF));
                  if Length (Right_Text) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
                  if Length (Joined_Annotations) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
               end if;
            end if;
         end;
      end loop;

      return Buffer_To_ST (UB.To_String (Result));
   end Render_Canonical_Entries;

   ---------------------------------------------------------------------------
   --  Render definition entries, appending annotation text to Right_Column.
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render_Entries_With_Annotations
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2) return String_Type
   is
      type Merged_List_Ptr is access Definition_List;
      Merged_Ptr : constant Merged_List_Ptr := new Definition_List (Max_Entries_Per_Section);
      E_Count    : constant Natural := Natural (Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. E_Count loop
         declare
            Src                      : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Dst                      : Definition_Entry := Src;
            Empty_Annotations        : Annotation_List (Max_Annotations_Per_Entry);
            Deprecated_Text          : constant String_Type := Deprecated_Annotation_Text (Src.Annotations);
            Joined_Other_Annotations : constant String_Type := Join_Non_Deprecated_Annotations (Src.Annotations);
         begin
            if Length (Deprecated_Text) > 0 then
               if Length (Dst.Right_Column) = 0 then
                  Dst.Right_Column := Deprecated_Text;
               else
                  Dst.Right_Column := Deprecated_Text & To_String_Type ("  ") & Dst.Right_Column;
               end if;
            end if;

            if Length (Joined_Other_Annotations) > 0 then
               Append_With_Separator (Dst.Right_Column, To_String_Type ("  "), Joined_Other_Annotations);
            end if;
            Dst.Annotations := Empty_Annotations;
            Definition_Vectors.Append (Merged_Ptr.all, Dst);
         end;
      end loop;

      declare
         LW : constant Natural := Lay.Measure_Definition_Width (Merged_Ptr.all, Width);
      begin
         return Lay.Render_Definition_List (Merged_Ptr.all, LW, Width, Indent);
      end;
   end Render_Entries_With_Annotations;

   ---------------------------------------------------------------------------
   --  Internal: render subcommand entries with Command_Name style on left.
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render_Subcommand_Entries
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2) return String_Type
   is
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := 2;
      Left_Width  : constant Natural := Lay.Measure_Definition_Width (Entries, Width);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : constant Positive := (if Right_Start < Width then Width - Right_Start else 1);
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_S_Unstyled    : constant String := As_UTF_8 (Def_Entry.Left_Column);
            Styled_Name        : constant String :=
              As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Command_Name, Def_Entry.Left_Column, Caps));
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations);
            Joined_Annotations : constant String_Type := Join_Non_Deprecated_Annotations (Def_Entry.Annotations);
            Right_Text         : String_Type := Def_Entry.Right_Column;
         begin
            if not Def_Entry.Is_Hidden then
               if Length (Deprecated_Text) > 0 then
                  if Length (Right_Text) = 0 then
                     Right_Text := Deprecated_Text;
                  else
                     Right_Text := Deprecated_Text & To_String_Type ("  ") & Right_Text;
                  end if;
               end if;

               if Left_S_Unstyled'Length <= Left_Width then
                  declare
                     Padding : constant Natural := Left_Width - Left_S_Unstyled'Length;
                     Desc_S  : constant String := As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0));
                  begin
                     App (Result, Spaces (Indent));
                     App (Result, Styled_Name);
                     App (Result, Spaces (Padding + Gap));
                     App (Result, Desc_S);
                     if Length (Joined_Annotations) > 0 then
                        if Length (Right_Text) = 0 then
                           App (Result, As_UTF_8 (Joined_Annotations));
                        elsif Length (Right_Text) + 2 + Length (Joined_Annotations) <= Right_Width then
                           App (Result, String'("  "));
                           App (Result, As_UTF_8 (Joined_Annotations));
                        else
                           App (Result, String'(1 => LF));
                           App (Result, Spaces (Right_Start));
                           App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                        end if;
                     end if;
                     App (Result, String'(1 => LF));
                  end;
               else
                  App (Result, Spaces (Indent));
                  App (Result, Styled_Name);
                  App (Result, String'(1 => LF));
                  if Length (Right_Text) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
                  if Length (Joined_Annotations) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
               end if;
            end if;
         end;
      end loop;

      return Buffer_To_ST (UB.To_String (Result));
   end Render_Subcommand_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render positional argument entries with styled placeholders.
   --  Left column (<name> / [name...]) gets Placeholder_Delimiter + Placeholder
   --  coloring; right column and annotations are rendered as normal.
   ---------------------------------------------------------------------------

   function Render_Positional_Entries
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2) return String_Type
   is
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := 2;
      Left_Width  : constant Natural := Lay.Measure_Definition_Width (Entries, Width);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : constant Positive := (if Right_Start < Width then Width - Right_Start else 1);
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_S             : constant String := As_UTF_8 (Def_Entry.Left_Column);
            Left_Styled        : constant String := Style_Placeholder_Token (Def_Entry.Left_Column, Caps);
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations);
            Joined_Annotations : constant String_Type := Join_Non_Deprecated_Annotations (Def_Entry.Annotations);
            Right_Text         : String_Type := Def_Entry.Right_Column;
         begin
            if not Def_Entry.Is_Hidden then
               if Length (Deprecated_Text) > 0 then
                  if Length (Right_Text) = 0 then
                     Right_Text := Deprecated_Text;
                  else
                     Right_Text := Deprecated_Text & To_String_Type ("  ") & Right_Text;
                  end if;
               end if;

               if Left_S'Length <= Left_Width then
                  declare
                     Prefix : constant String :=
                       Spaces (Indent) & Left_Styled & Spaces (Left_Width - Left_S'Length + Gap);
                     Desc_S : constant String := As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0));
                  begin
                     App (Result, Prefix);
                     App (Result, Desc_S);

                     if Length (Joined_Annotations) > 0 then
                        if Length (Right_Text) = 0 then
                           App (Result, As_UTF_8 (Joined_Annotations));
                        elsif Length (Right_Text) + 2 + Length (Joined_Annotations) <= Right_Width then
                           App (Result, String'("  "));
                           App (Result, As_UTF_8 (Joined_Annotations));
                        else
                           App (Result, String'(1 => LF));
                           App (Result, Spaces (Right_Start));
                           App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                        end if;
                     end if;

                     App (Result, String'(1 => LF));
                  end;
               else
                  App (Result, Spaces (Indent));
                  App (Result, Left_Styled);
                  App (Result, String'(1 => LF));
                  if Length (Right_Text) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Right_Text, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
                  if Length (Joined_Annotations) > 0 then
                     App (Result, Spaces (Right_Start));
                     App (Result, As_UTF_8 (Lay.Word_Wrap (Joined_Annotations, Right_Width, Indent => 0)));
                     App (Result, String'(1 => LF));
                  end if;
               end if;
            end if;
         end;
      end loop;

      return Buffer_To_ST (UB.To_String (Result));
   end Render_Positional_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render one section to the accumulator.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Render_Section
     (Acc   : in out UB.Unbounded_String;
      Sec   : Help_Section;
      Width : Positive;
      Root  : Aclida.CLI.Commands.Root_Command.Root_Command_Access := null)
   is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if not Sec.Visible then
         return;
      end if;

      case Sec.Content.Kind is

         when Content_Free_Text       =>
            if Length (Sec.Title) > 0 then
               App
                 (Acc, As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, Sec.Title, Caps)));
               App (Acc, String'(1 => LF));
            end if;
            if Sec.Content.Wrap_On_Render then
               App (Acc, Lay.Word_Wrap (Sec.Content.Text, Width, Indent => 0));
            else
               App (Acc, Sec.Content.Text);
            end if;
            App (Acc, String'(1 => LF));
            App (Acc, String'(1 => LF));

         when Content_Definition_List =>
            if Length (Sec.Title) > 0 then
               App
                 (Acc, As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, Sec.Title, Caps)));
               App (Acc, String'(1 => LF));
            end if;
            if Sec.Kind = Section_Positional_Arguments then
               App (Acc, Render_Positional_Entries (Sec.Content.Entries, Width));
            else
               App (Acc, Render_Entries_With_Annotations (Sec.Content.Entries, Width));
            end if;
            App (Acc, String'(1 => LF));

         when Content_Group_List      =>
            if Length (Sec.Title) > 0 then
               App
                 (Acc, As_UTF_8 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, Sec.Title, Caps)));
               App (Acc, String'(1 => LF));
            end if;
            declare
               G_Count : constant Natural := Natural (Group_Vectors.Length (Sec.Content.Groups));
            begin
               for GI in 1 .. G_Count loop
                  declare
                     Grp          : constant Section_Group := Group_Vectors.Element (Sec.Content.Groups, GI);
                     E_Count      : constant Natural := Natural (Definition_Vectors.Length (Grp.Entries));
                     Has_Title    : constant Boolean := Length (Grp.Title) > 0;
                     Has_Desc     : constant Boolean := Length (Grp.Description) > 0;
                     --  Entries inside a titled (named-category) group are
                     --  indented one extra level so the visual hierarchy
                     --  "section > category > entry" is obvious. Uncategorised
                     --  groups stay at the section-level indent.
                     Entry_Indent : constant Natural := (if Has_Title then 4 else 2);
                  begin
                     if Has_Title then
                        App (Acc, String'("  "));
                        App
                          (Acc,
                           As_UTF_8
                             (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, Grp.Title, Caps)));
                        App (Acc, String'(1 => LF));
                     end if;

                     if Has_Desc then
                        App (Acc, Lay.Word_Wrap (Grp.Description, Width, Indent => 2));
                        App (Acc, String'(1 => LF));
                     end if;

                     if Has_Title and then Has_Desc then
                        App (Acc, String'(1 => LF));
                     end if;

                     if E_Count > 0 then
                        if Sec.Kind = Section_Options or else Sec.Kind = Section_Inherited_Options then
                           declare
                              Config         : constant Root_RC.Options_Format_Config :=
                                (if Root_RC.Root_Command_Access (Root) = null
                                 then Root_RC.Default_Options_Format_Config
                                 else Root_RC.Get_Options_Format_Config (Root));
                              Default_Config : constant Root_RC.Options_Format_Config :=
                                Root_RC.Default_Options_Format_Config;
                           begin
                              if Config = Default_Config then
                                 App (Acc, Render_Canonical_Entries (Grp.Entries, Width, Entry_Indent));
                              else
                                 App (Acc, Render_Configured_Entries (Grp.Entries, Config, Width, Entry_Indent));
                              end if;
                           end;
                        elsif Sec.Kind = Section_Subcommands then
                           App (Acc, Render_Subcommand_Entries (Grp.Entries, Width, Entry_Indent));
                        elsif Sec.Kind = Section_Environment_Variables then
                           App (Acc, Render_Subcommand_Entries (Grp.Entries, Width, Entry_Indent));
                        else
                           App (Acc, Render_Entries_With_Annotations (Grp.Entries, Width, Entry_Indent));
                        end if;
                     end if;

                     if GI < G_Count then
                        App (Acc, String'(1 => LF));
                     end if;
                  end;
               end loop;
            end;
            App (Acc, String'(1 => LF));

      end case;
   end Render_Section;

   ---------------------------------------------------------------------------
   --  Render (with Root — applies section renderer overrides)
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   function Render
     (Doc : Aclida.CLI.Help.Help_Document; Root : Aclida.CLI.Commands.Root_Command.Root_Command_Access)
      return String_Type
   is
      Acc   : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count : constant Natural := Natural (Section_Vectors.Length (Doc.Sections));
   begin
      for I in 1 .. Count loop
         declare
            Sec      : constant Help_Section := Section_Vectors.Element (Doc.Sections, I);
            Override : constant Renderer_Func := Root_RC.Get_Section_Renderer (Root, Sec.Kind);
         begin
            if Sec.Visible then
               if Override /= null then
                  App (Acc, As_UTF_8 (Override (Sec, Doc.Width)));
               else
                  Render_Section (Acc, Sec, Doc.Width, Root);
               end if;
            end if;
         end;
      end loop;
      return Buffer_To_ST (UB.To_String (Acc));
   end Render;

   ---------------------------------------------------------------------------
   --  Render (no overrides — uses default layout for every section)
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render (Doc : Aclida.CLI.Help.Help_Document) return String_Type is
      Acc   : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count : constant Natural := Natural (Section_Vectors.Length (Doc.Sections));
   begin
      for I in 1 .. Count loop
         declare
            Sec : constant Help_Section := Section_Vectors.Element (Doc.Sections, I);
         begin
            Render_Section (Acc, Sec, Doc.Width, null);
         end;
      end loop;
      return Buffer_To_ST (UB.To_String (Acc));
   end Render;

end Aclida.CLI.Help.Renderer;
