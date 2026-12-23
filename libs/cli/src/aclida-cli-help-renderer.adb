-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Renderer - Help IR to Plain Text Renderer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8b migration (ADR-0019):
--    Accumulators are String_Type. The legacy byte-buffer plus Latin-1
--    round-trip that masked the U+2026 bug class on Unicode-aware
--    backends is gone. Styled fragments still flow through
--    Aclida.Style.Render (capability-aware) and are concatenated as
--    String_Type, so colour gating is preserved.
--
--  Requirements Implementation:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-012)

with Ada.Characters.Latin_1;
with Ada.Unchecked_Deallocation;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.Help.List_Layout;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Style_Seam;
with Aclida.CLI.Text_Seam;
with Aclida.Style;
with Aclida.UTF_8;
with Aclida.UTF_8.Case_Mapping;
with Termicap.Capabilities;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Help.Renderer
  with SPARK_Mode => Off
is

   package Root_RC renames Aclida.CLI.Commands.Root_Command;
   package Lay renames Aclida.CLI.Help.Layout;
   package List_Lay renames Aclida.CLI.Help.List_Layout;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Term renames Aclida.CLI.Terminal_Seam;
   package Seam renames Aclida.CLI.Text_Seam;

   use type Root_RC.Root_Command_Access;
   use type Root_RC.Options_Format_Config;

   LF_CT : constant Character_Type := Character_Type'Val (Character'Pos (Ada.Characters.Latin_1.LF));

   LF_S : constant String_Type := From_Character (LF_CT);

   Space_CT : constant Character_Type := Character_Type'Val (Character'Pos (' '));

   function Spaces (Count : Natural) return String_Type is
   begin
      if Count = 0 then
         return Empty_String;
      end if;
      return Head (Empty_String, Count, Space_CT);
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

   --  Inspect the first code point only — used to gate the Number_Value
   --  styling on Allowed values and defaults. ASCII-only check, so reading
   --  Character_Type'Pos is sound on every anystrings backend.
   function Looks_Like_Number (S : String_Type) return Boolean is
      First_Pos : Natural;
   begin
      if Length (S) = 0 then
         return False;
      end if;
      First_Pos := Character_Type'Pos (Element (S, 1));
      return
        First_Pos = Character'Pos ('-')
        or else First_Pos = Character'Pos ('+')
        or else (First_Pos >= Character'Pos ('0') and then First_Pos <= Character'Pos ('9'));
   end Looks_Like_Number;

   function Style_Allowed_Text (S : String_Type; Context : Rendering_Context) return String_Type is
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Dim   : constant Aclida.Style.Style_Type := Context.Styles.Allowed_Annotation;
      Num   : constant Aclida.Style.Style_Type := Context.Styles.Number_Value;
      Str_S : constant Aclida.Style.Style_Type := Context.Styles.String_Value;

      function Token_Style (T : String_Type) return Aclida.Style.Style_Type is
         First_Pos : Natural;
      begin
         if Length (T) = 0 then
            return Str_S;
         end if;
         First_Pos := Character_Type'Pos (Element (T, 1));
         if First_Pos = Character'Pos ('-')
           or else First_Pos = Character'Pos ('+')
           or else (First_Pos >= Character'Pos ('0') and then First_Pos <= Character'Pos ('9'))
         then
            return Num;
         end if;
         return Str_S;
      end Token_Style;

      function Split_And_Style (Text : String_Type) return String_Type is
         Text_Len : constant Natural := Length (Text);
         Pos      : Natural := 1;
         Result   : String_Type := Empty_String;
      begin
         while Pos <= Text_Len loop
            declare
               Rest  : constant String_Type := Slice (Text, Pos, Text_Len);
               C_Pos : constant Natural := Index (Rest, To_String_Type (", "));
               S_Pos : constant Natural := Index (Rest, To_String_Type ("/"));
               Next  : Natural := 0;
               S_Len : Natural := 0;
            begin
               if C_Pos > 0 and then (S_Pos = 0 or else C_Pos <= S_Pos) then
                  Next := Pos + C_Pos - 1;
                  S_Len := 2;
               elsif S_Pos > 0 then
                  Next := Pos + S_Pos - 1;
                  S_Len := 1;
               end if;
               if Next = 0 then
                  Result := Result & Aclida.CLI.Style_Seam.Render (Token_Style (Rest), Rest, Caps);
                  Pos := Text_Len + 1;
               else
                  if Next > Pos then
                     declare
                        Token : constant String_Type := Slice (Text, Pos, Next - 1);
                     begin
                        Result := Result & Aclida.CLI.Style_Seam.Render (Token_Style (Token), Token, Caps);
                     end;
                  end if;
                  declare
                     Sep : constant String_Type := Slice (Text, Next, Next + S_Len - 1);
                  begin
                     Result := Result & Aclida.CLI.Style_Seam.Render (Dim, Sep, Caps);
                  end;
                  Pos := Next + S_Len;
               end if;
            end;
         end loop;
         return Result;
      end Split_And_Style;

      S_Len : constant Natural := Length (S);
   begin
      if S_Len >= 7
        and then Character_Type'Pos (Element (S, 1)) = Character'Pos ('[')
        and then Character_Type'Pos (Element (S, S_Len)) = Character'Pos (']')
      then
         declare
            Inner     : constant String_Type := Slice (S, 2, S_Len - 1);
            Inner_Len : constant Natural := Length (Inner);
            DD_Pos    : constant Natural := Index (Inner, To_String_Type (" .. "));
         begin
            if DD_Pos > 0 then
               return
                 Aclida.CLI.Style_Seam.Render (Dim, To_String_Type ("["), Caps)
                 & Aclida.CLI.Style_Seam.Render (Num, Slice (Inner, 1, DD_Pos - 1), Caps)
                 & Aclida.CLI.Style_Seam.Render (Dim, To_String_Type (" .. "), Caps)
                 & Aclida.CLI.Style_Seam.Render (Num, Slice (Inner, DD_Pos + 4, Inner_Len), Caps)
                 & Aclida.CLI.Style_Seam.Render (Dim, To_String_Type ("]"), Caps);
            end if;
         end;
      end if;
      if Looks_Like_Number (S) then
         return Aclida.CLI.Style_Seam.Render (Num, S, Caps);
      end if;
      return Split_And_Style (S);
   end Style_Allowed_Text;

   --  "(values separated by ',', ';' or ':')": each declared delimiter
   --  quoted, joined through the "{0}, {1}" / "{0} or {1}" msgids, wrapped
   --  in the translated "values separated by {0}" (ctxt
   --  "annotation"); the parentheses stay outside the catalogue
   --  (FUNC-HELP-021, tech spec §4.13).  Code-point based.
   --  @relation(FUNC-HELP-021)
   function Delimiters_Annotation (Delimiters : String_Type) return String_Type is
      Wide   : constant Wide_Wide_String := Aclida.UTF_8.Case_Mapping.Decode_Run (Seam.Message_Text_Of (Delimiters));
      Joined : String_Type := Empty_String;

      function Quote (C : Wide_Wide_Character) return String_Type
      is (To_String_Type ("'") & From_Wide_Wide_String ([1 => C]) & To_String_Type ("'"));
   begin
      for K in Wide'Range loop
         if K = Wide'First then
            Joined := Quote (Wide (K));
         elsif K < Wide'Last then
            Joined :=
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "{0}, {1}",
                    Ctxt    => "annotation",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Joined)),
                       2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Quote (Wide (K))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of (Joined & To_String_Type (", ") & Quote (Wide (K)))));
         else
            Joined :=
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "{0} or {1}",
                    Ctxt    => "annotation",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Joined)),
                       2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Quote (Wide (K))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of (Joined & To_String_Type (" or ") & Quote (Wide (K)))));
         end if;
      end loop;
      return
        To_String_Type ("(")
        & String_Types.To_String_Type
            (I18n_Calls.Tr_Template
               (Msgid   => "values separated by {0}",
                Ctxt    => "annotation",
                Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Joined))],
                Default => Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type ("values separated by ") & Joined)))
        & To_String_Type (")");
   end Delimiters_Annotation;

   ---------------------------------------------------------------------------
   --  Internal: render annotation text (canonical format).
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Annotation_Text (Ann : Annotation; Context : Rendering_Context) return String_Type is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
   begin
      case Ann.Kind is
         when Annot_Arity                   =>
            --  Already translated at build time (Help.Get_Arity_Description /
            --  Get_Option_Arity_Description, §4.6.D); the renderer needs no
            --  seam for it.
            return Ann.Text;

         when Annot_Repeatable              =>
            --  msgid "(repeatable)", ctxt "annotation" (FUNC-HELP-015),
            --  translated at render time.  @relation(FUNC-HELP-015)
            return To_String_Type (I18n_Calls.Tr (Aclida.CLI.Text_Seam.Message_Text_Of (Ann.Text), "annotation"));

         when Annot_Delimiters              =>
            --  Same style as the Repeatable annotation (FUNC-HELP-021)
            return Delimiters_Annotation (Ann.Text);

         when Annot_Default_Value           =>
            --  §4.6.E (D4): with no callback the historical per-fragment
            --  styling is kept byte-identical; with a callback the whole
            --  envelope template (derived from the active Config fragments)
            --  is translated and its result rendered verbatim in the
            --  envelope style (FUNC-I18N-004).
            if Aclida.CLI.I18n.Active_Translation_Installed then
               return
                 Aclida.CLI.Style_Seam.Render
                   (Context.Styles.Default_Annotation,
                    String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "[default: {0}]",
                          Ctxt    => "annotation",
                          Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Ann.Text))],
                          Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))),
                    Caps);
            end if;
            declare
               Value_Style : constant Aclida.Style.Style_Type :=
                 (if Looks_Like_Number (Ann.Text) then Context.Styles.Number_Value else Context.Styles.String_Value);
            begin
               return
                 Aclida.CLI.Style_Seam.Render (Context.Styles.Default_Annotation, To_String_Type ("[default: "), Caps)
                 & Aclida.CLI.Style_Seam.Render (Value_Style, Ann.Text, Caps)
                 & Aclida.CLI.Style_Seam.Render (Context.Styles.Default_Annotation, To_String_Type ("]"), Caps);
            end;

         when Annot_Allowed_Values          =>
            --  §4.6.E (D4): envelope template from the active
            --  Annotation_Allowed_Prefix Config fragment.
            if Aclida.CLI.I18n.Active_Translation_Installed then
               return
                 Aclida.CLI.Style_Seam.Render
                   (Context.Styles.Allowed_Annotation,
                    String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "Allowed: {0}",
                          Ctxt    => "annotation",
                          Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Ann.Text))],
                          Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))),
                    Caps);
            end if;
            return
              Aclida.CLI.Style_Seam.Render (Context.Styles.Allowed_Annotation, To_String_Type ("Allowed: "), Caps)
              & Style_Allowed_Text (Ann.Text, Context);

         when Annot_Allowed_Values_Detailed =>
            --  The detailed (aligned, multi-line) form is rendered separately
            --  on its own lines by Render_Allowed_Detailed_Block so that the
            --  per-value list is not smuggled into the inline annotation join.
            --  Returning Empty_String here keeps it out of that join.
            return Empty_String;

         when Annot_Env                     =>
            if Ann.Hide_Name then
               --  Suppress the env name in the Environment_Variables section
               --  (already shown in the left column). Only emit attributes.
               --  §4.6.E: attribute-only variants are published literals
               --  (ctxt "annotation"); identity returns them unchanged.
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  return To_String_Type (I18n_Calls.Tr ("[sensitive, empty value accepted]", "annotation"));
               elsif Ann.Is_Sensitive then
                  return To_String_Type (I18n_Calls.Tr ("[sensitive]", "annotation"));
               elsif Ann.Allow_Empty then
                  return To_String_Type (I18n_Calls.Tr ("[empty value accepted]", "annotation"));
               else
                  return Empty_String;
               end if;
            end if;
            declare
               --  §4.6.E fragments: ", sensitive" / ", empty value accepted"
               --  are translated individually and concatenated part-by-part
               --  (the combined variant composes to the same bytes).
               Attrs : String_Type := Empty_String;
            begin
               if Ann.Is_Sensitive then
                  Attrs := To_String_Type (I18n_Calls.Tr (", sensitive", "annotation"));
               end if;
               if Ann.Allow_Empty then
                  Attrs := Attrs & To_String_Type (I18n_Calls.Tr (", empty value accepted", "annotation"));
               end if;

               if Aclida.CLI.I18n.Active_Translation_Installed then
                  return
                    Aclida.CLI.Style_Seam.Render
                      (Context.Styles.Env_Annotation,
                       String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "[env: {0}{1}]",
                             Ctxt    => "annotation",
                             Params  =>
                               [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Ann.Env_Name)),
                                2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Attrs))],
                             Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))),
                       Caps);
               end if;

               return
                 Aclida.CLI.Style_Seam.Render (Context.Styles.Env_Annotation, To_String_Type ("[env: "), Caps)
                 & Aclida.CLI.Style_Seam.Render (Context.Styles.Literal, Ann.Env_Name, Caps)
                 & Aclida.CLI.Style_Seam.Render (Context.Styles.Env_Annotation, Attrs & To_String_Type ("]"), Caps);
            end;

         when Annot_Deprecated              =>
            declare
               --  §4.6.E: the label ("DEPRECATED" by default — msgid = the
               --  active Config value, §4.4) and the "({0})" envelope are
               --  published literals (ctxt "annotation").
               Raw_Label : constant String_Type := To_String_Type ("DEPRECATED");
               Label     : constant String_Type :=
                 To_String_Type (I18n_Calls.Tr (Aclida.CLI.Text_Seam.Message_Text_Of (Raw_Label), "annotation"));
               Inner     : constant String_Type :=
                 (if Length (Ann.Text) > 0 then Label & To_String_Type (": ") & Ann.Text else Label);
            begin
               if Aclida.CLI.I18n.Active_Translation_Installed then
                  return
                    Aclida.CLI.Style_Seam.Render
                      (Context.Styles.Deprecated_Annotation,
                       String_Types.To_String_Type
                         (I18n_Calls.Tr_Template
                            (Msgid   => "({0})",
                             Ctxt    => "annotation",
                             Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Inner))],
                             Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))),
                       Caps);
               end if;
               return
                 To_String_Type ("(")
                 & Aclida.CLI.Style_Seam.Render (Context.Styles.Deprecated_Annotation, Inner, Caps)
                 & To_String_Type (")");
            end;

         when Annot_Sensitive               =>
            return To_String_Type (I18n_Calls.Tr ("[sensitive]", "annotation"));
      end case;
   end Annotation_Text;

   function Deprecated_Annotation_Text (Annotations : Annotation_List; Context : Rendering_Context) return String_Type
   is
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind = Annot_Deprecated then
               return Annotation_Text (Ann, Context);
            end if;
         end;
      end loop;

      return Empty_String;
   end Deprecated_Annotation_Text;

   function Join_Non_Deprecated_Annotations
     (Annotations : Annotation_List; Context : Rendering_Context) return String_Type
   is
      Result    : String_Type := Empty_String;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind /= Annot_Deprecated then
               Append_With_Separator (Result, To_String_Type ("  "), Annotation_Text (Ann, Context));
            end if;
         end;
      end loop;

      return Result;
   end Join_Non_Deprecated_Annotations;

   --  Render the aligned per-value "Allowed:" block for a detailed annotation.
   --  Layout mirrors the legacy Render_Allowed_Block in aclida-cli-help.adb:
   --    <indent>Allowed:
   --    <indent+2><label padded to longest+3 gutter><description>
   --  Labels use the Placeholder style; descriptions use Allowed_Annotation.
   --  Each emitted line (including the trailing one) ends with LF.
   --  @relation(FUNC-CE-002)
   function Render_Detailed_Block
     (Details : Args.Allowed_Value_Details; Indent : Natural; Context : Rendering_Context) return String_Type
   is
      package AVD renames Args.Allowed_Value_Detail_Vectors;
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Count     : constant Natural := Natural (AVD.Length (Details));
      Result    : String_Type := Empty_String;
      Label_Col : Natural := 0;
   begin
      if Count = 0 then
         return Empty_String;
      end if;

      --  §4.6.E: the detailed-block header is a published literal (ctxt
      --  "annotation"); identity returns it unchanged.
      Result :=
        Spaces (Indent)
        & Aclida.CLI.Style_Seam.Render
            (Context.Styles.Allowed_Annotation, To_String_Type (I18n_Calls.Tr ("Allowed:", "annotation")), Caps)
        & LF_S;

      --  §4.6.J: allowed-value detail labels/descriptions are
      --  application-owned text (ctxt "app-text"); identity returns them
      --  unchanged.  The gutter is measured over the (translated) labels.
      for I in 1 .. Count loop
         declare
            Detail  : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
            Lbl_Len : constant Natural :=
              Aclida.Style.Visible_Width
                (I18n_Calls.Tr (Aclida.CLI.Arguments.Label_Of (Detail), "app-text"));
         begin
            if Lbl_Len > Label_Col then
               Label_Col := Lbl_Len;
            end if;
         end;
      end loop;

      for I in 1 .. Count loop
         declare
            Detail  : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
            Label   : constant String_Type :=
              To_String_Type (I18n_Calls.Tr (Aclida.CLI.Arguments.Label_Of (Detail), "app-text"));
            Desc    : constant String_Type :=
              To_String_Type (I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Detail), "app-text"));
            Lbl_Len : constant Natural := Aclida.Style.Visible_Width (Seam.Message_Text_Of (Label));
         begin
            Result :=
              Result & Spaces (Indent + 2) & Aclida.CLI.Style_Seam.Render (Context.Styles.Placeholder, Label, Caps);
            if Length (Desc) > 0 then
               Result :=
                 Result
                 & Spaces (Label_Col - Lbl_Len + 3)
                 & Aclida.CLI.Style_Seam.Render (Context.Styles.Allowed_Annotation, Desc, Caps);
            end if;
            Result := Result & LF_S;
         end;
      end loop;

      return Result;
   end Render_Detailed_Block;

   --  Emit the detailed "Allowed:" block(s) carried by an entry's annotations,
   --  each indented by Indent.  Returns Empty_String when the entry has no
   --  Annot_Allowed_Values_Detailed annotation.
   --  @relation(FUNC-CE-002)
   function Detailed_Allowed_Block
     (Annotations : Annotation_List; Indent : Natural; Context : Rendering_Context) return String_Type
   is
      Result    : String_Type := Empty_String;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind = Annot_Allowed_Values_Detailed then
               Result := Result & Render_Detailed_Block (Ann.Details, Indent, Context);
            end if;
         end;
      end loop;

      return Result;
   end Detailed_Allowed_Block;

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
      Comma_Pos : constant Natural := Index (Left_Column, To_String_Type (", "));
      Cursor    : Natural := 1;

      function Char_At (Pos : Positive) return Character
      is (if Pos <= Len then Character'Val (Character_Type'Pos (Element (Left_Column, Pos))) else ASCII.NUL);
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
            Tail_Space     : constant Natural := Index (Tail, To_String_Type (" "));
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

   function Annotation_For_Field
     (Def_Entry : Definition_Entry; Field : Root_RC.Option_Field; Context : Rendering_Context) return String_Type
   is
      use type Root_RC.Option_Field;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Def_Entry.Annotations));
   begin
      --  The arity field also carries the (repeatable) annotation that
      --  follows the arity one, so the public Option_Field enumeration is
      --  unchanged (FUNC-HELP-015).  @relation(FUNC-HELP-015)
      if Field = Root_RC.Field_Arity then
         declare
            Result : String_Type := Empty_String;
         begin
            for I in 1 .. Ann_Count loop
               declare
                  Ann : constant Annotation := Annotation_Vectors.Element (Def_Entry.Annotations, I);
               begin
                  if Ann.Kind = Annot_Arity or else Ann.Kind = Annot_Repeatable then
                     if Length (Result) > 0 then
                        Result := Result & To_String_Type (" ");
                     end if;
                     Result := Result & Annotation_Text (Ann, Context);
                  end if;
               end;
            end loop;
            return Result;
         end;
      end if;

      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Def_Entry.Annotations, I);
         begin
            case Field is
               when Root_RC.Field_Arity      =>
                  if Ann.Kind = Annot_Arity then
                     return Annotation_Text (Ann, Context);
                  end if;

               when Root_RC.Field_Default    =>
                  if Ann.Kind = Annot_Default_Value then
                     return Annotation_Text (Ann, Context);
                  end if;

               when Root_RC.Field_Allowed    =>
                  if Ann.Kind = Annot_Allowed_Values then
                     return Annotation_Text (Ann, Context);
                  end if;

               when Root_RC.Field_Env        =>
                  if Ann.Kind = Annot_Env then
                     return Annotation_Text (Ann, Context);
                  end if;

               when Root_RC.Field_Deprecated =>
                  if Ann.Kind = Annot_Deprecated then
                     return Annotation_Text (Ann, Context);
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

   function Format_Entry
     (Def_Entry : Definition_Entry; Config : Root_RC.Options_Format_Config; Context : Rendering_Context)
      return Formatted_Entry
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
                  Text := Annotation_For_Field (Def_Entry, Spec.Field, Context);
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
     (Entries : Definition_List; Config : Root_RC.Options_Format_Config; Width : Positive; Context : Rendering_Context)
      return Natural
   is
      Max_Left : Natural := 0;
      Cap      : constant Natural := Lay.Percent_Of (Width, Context.Layout.Left_Column_Cap_Percent);
      Count    : constant Natural := Natural (Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry  : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_Width : constant Natural :=
              Aclida.Style.Visible_Width (Seam.Message_Text_Of (Format_Entry (Def_Entry, Config, Context).Left_Text));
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

   --  Append Prefix, then Text wrapped with a hanging indent at
   --  Continuation_Indent (FUNC-HELP-016), then a trailing LF.
   procedure Append_Wrapped_Line
     (Acc                 : in out String_Type;
      Prefix              : String_Type;
      Text                : String_Type;
      Total_Width         : Positive;
      Continuation_Indent : Natural) is
   begin
      --  Frontière U5c : Text est un String_Type, Lay travaille en UTF-8.
      Acc :=
        Acc
        & Prefix
        & To_String_Type (Lay.Hanging_Wrap (Seam.Message_Text_Of (Text), Total_Width, Continuation_Indent))
        & LF_S;
   end Append_Wrapped_Line;

   --  Append one two-column row: Left_Styled (Left_W display columns) padded
   --  to Left_Width, then Right_Text and the joined annotations, both wrapped
   --  with a hanging indent at the description column (FUNC-HELP-016).  The
   --  annotations follow the text on its line when the whole row fits, else
   --  start a new line.  A left column wider than Left_Width sits on its own
   --  line.
   --  @relation(FUNC-HELP-016)
   procedure Append_Row
     (Acc                : in out String_Type;
      Indent             : Natural;
      Left_Styled        : String_Type;
      Left_W             : Natural;
      Left_Width         : Natural;
      Width              : Positive;
      Right_Text         : String_Type;
      Joined_Annotations : String_Type;
      Context            : Rendering_Context)
   is
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : constant Positive := (if Right_Start < Width then Width - Right_Start else 1);
      Text_W      : constant Natural := Aclida.Style.Visible_Width (Seam.Message_Text_Of (Right_Text));
      Annot_W     : constant Natural := Aclida.Style.Visible_Width (Seam.Message_Text_Of (Joined_Annotations));

      function Wrapped (Text : String_Type) return String_Type
      is (To_String_Type (Lay.Hanging_Wrap (Seam.Message_Text_Of (Text), Width, Right_Start)));
   begin
      Acc := Acc & Spaces (Indent) & Left_Styled;
      if Left_W <= Left_Width then
         Acc := Acc & Spaces (Left_Width - Left_W + Gap);
      elsif Text_W > 0 or else Annot_W > 0 then
         Acc := Acc & LF_S & Spaces (Right_Start);
      end if;

      Acc := Acc & Wrapped (Right_Text);
      if Annot_W > 0 then
         if Text_W = 0 then
            Acc := Acc & Wrapped (Joined_Annotations);
         elsif Text_W + 2 + Annot_W <= Right_Width then
            Acc := Acc & To_String_Type ("  ") & Joined_Annotations;
         else
            Acc := Acc & LF_S & Spaces (Right_Start) & Wrapped (Joined_Annotations);
         end if;
      end if;
      Acc := Acc & LF_S;
   end Append_Row;

   function Render_Configured_Entries
     (Entries : Definition_List;
      Config  : Root_RC.Options_Format_Config;
      Width   : Positive;
      Indent  : Natural := 2;
      Context : Rendering_Context) return String_Type
   is
      Result      : String_Type := Empty_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural := Measure_Configured_Left_Width (Entries, Config, Width, Context);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Formatted : constant Formatted_Entry := Format_Entry (Def_Entry, Config, Context);
            Left_W    : constant Natural := Aclida.Style.Visible_Width (Seam.Message_Text_Of (Formatted.Left_Text));
         begin
            if not Def_Entry.Is_Hidden then
               if Length (Formatted.Right_Text) > 0 then
                  if Left_W <= Left_Width then
                     Append_Wrapped_Line
                       (Result,
                        Spaces (Indent) & Formatted.Left_Text & Spaces (Left_Width - Left_W + Gap),
                        Formatted.Right_Text,
                        Width,
                        Right_Start);
                  else
                     Append_Wrapped_Line
                       (Result, Spaces (Indent) & Formatted.Left_Text, Empty_String, Width, Right_Start);
                     Append_Wrapped_Line (Result, Spaces (Right_Start), Formatted.Right_Text, Width, Right_Start);
                  end if;
               else
                  Append_Wrapped_Line (Result, Spaces (Indent) & Formatted.Left_Text, Empty_String, Width, Right_Start);
               end if;

               for J in 1 .. Formatted.New_Line_Count loop
                  Append_Wrapped_Line (Result, Spaces (Right_Start), Formatted.New_Line_Texts (J), Width, Right_Start);
               end loop;
            end if;
         end;
      end loop;

      return Result;
   end Render_Configured_Entries;

   ---------------------------------------------------------------------------
   --  Internal: apply Placeholder_Delimiter style to bracket characters and
   --  Placeholder style to the inner content of a single token like <META>
   --  or [name...].  Used by both option value placeholders and positional
   --  argument names.
   ---------------------------------------------------------------------------

   function Style_Placeholder_Token (S : String_Type; Context : Rendering_Context) return String_Type is
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      --  Inspect/slice via String_Type so multi-byte content (e.g. the
      --  U+2026 variadic ellipsis) is preserved on Unicode backends.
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
              Aclida.CLI.Style_Seam.Render (Context.Styles.Placeholder_Delimiter, Open, Caps)
              & Aclida.CLI.Style_Seam.Render (Context.Styles.Placeholder, Content, Caps)
              & Aclida.CLI.Style_Seam.Render (Context.Styles.Placeholder_Delimiter, Close, Caps);
         end;
      else
         return Aclida.CLI.Style_Seam.Render (Context.Styles.Placeholder, S, Caps);
      end if;
   end Style_Placeholder_Token;

   --  Internal: style an Environment-variables left column.  The builder emits
   --  it as "NAME <NAME>" (required entity) or "NAME [TYPE]" (optional): the
   --  variable name keeps the Command_Name role and the trailing placeholder
   --  follows the option/argument convention through Style_Placeholder_Token
   --  (Placeholder_Delimiter brackets, Placeholder content), so the type marker
   --  is not rendered in the name's blue (llr_17_env.21, llr_19_config.13).
   --
   --  The column always carries its placeholder, because the only producer is
   --  Aclida.CLI.Help.Builder's Build_Env_Left_Column, which appends
   --  " <NAME>" or " [TYPE]": the separating space is therefore neither first
   --  nor last, and no name-only form reaches this function.
   function Style_Env_Left_Column (Left_Column : String_Type; Context : Rendering_Context) return String_Type
   with
     Pre =>
       (Length (Left_Column) > 2
        and then Index (Left_Column, To_String_Type (" ")) > 1
        and then Index (Left_Column, To_String_Type (" ")) < Length (Left_Column))
   is
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Len       : constant Natural := Length (Left_Column);
      Space_Pos : constant Natural := Index (Left_Column, To_String_Type (" "));
   begin
      return
        Aclida.CLI.Style_Seam.Render (Context.Styles.Command_Name, Slice (Left_Column, 1, Space_Pos - 1), Caps)
        & To_String_Type (" ")
        & Style_Placeholder_Token (Slice (Left_Column, Space_Pos + 1, Len), Context);
   end Style_Env_Left_Column;

   ---------------------------------------------------------------------------
   --  Internal: build styled option/flag left column from unstyled text.
   --  Name token (short + long flags) gets Literal style; value placeholder
   --  gets Placeholder style.  Falls back to the raw left column when parsing
   --  yields no recognised parts.
   ---------------------------------------------------------------------------

   function Style_Left_Column (Left_Column : String_Type; Context : Rendering_Context) return String_Type is
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Parsed : constant Parsed_Left_Column := Parse_Left_Column (Left_Column);

      function Style_Flag (S : String_Type) return String_Type
      is (Aclida.CLI.Style_Seam.Render (Context.Styles.Literal, S, Caps));

      Result : String_Type := Empty_String;
   begin
      if Length (Parsed.Short_Flag) = 0 and then Length (Parsed.Long_Flag) = 0 then
         return Left_Column;
      end if;

      if Length (Parsed.Short_Flag) > 0 then
         Result := Result & Style_Flag (Parsed.Short_Flag);
         if Length (Parsed.Long_Flag) > 0 then
            Result := Result & To_String_Type (", ");
         end if;
      end if;

      if Length (Parsed.Long_Flag) > 0 then
         Result := Result & Style_Flag (Parsed.Long_Flag);
      end if;

      if Length (Parsed.Value_Placeholder) > 0 then
         Result := Result & To_String_Type (" ") & Style_Placeholder_Token (Parsed.Value_Placeholder, Context);
      end if;

      return Result;
   end Style_Left_Column;

   --  Min_Left: a left-column width shared with other option groups (the
   --  Options and Inherited Options sections align, FUNC-HELP-018).
   function Render_Canonical_Entries
     (Entries  : Definition_List;
      Width    : Positive;
      Indent   : Natural := 2;
      Min_Left : Natural := 0;
      Context  : Rendering_Context) return String_Type
   is
      Result      : String_Type := Empty_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural :=
        Natural'Max
          (List_Lay.Measure_Definition_Width (Entries, Width, Context.Layout.Left_Column_Cap_Percent), Min_Left);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_W             : constant Natural :=
              Aclida.Style.Visible_Width (Seam.Message_Text_Of (Def_Entry.Left_Column));
            Left_Styled        : constant String_Type := Style_Left_Column (Def_Entry.Left_Column, Context);
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant String_Type :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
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

               Append_Row
                 (Result, Indent, Left_Styled, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Result := Result & Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context);
            end if;
         end;
      end loop;

      return Result;
   end Render_Canonical_Entries;

   ---------------------------------------------------------------------------
   --  Render definition entries, appending annotation text to Right_Column.
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render_Entries_With_Annotations
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2; Context : Rendering_Context)
      return String_Type
   is
      type Merged_List_Ptr is access Definition_List;

      --  Release the temporary merged list exactly once (normal and
      --  exceptional paths).  It is heap-allocated because it is group-sized
      --  (Max_Entries_Per_Section Definition_Entry records, tens of KB):
      --  a stack object would be within budget but the heap keeps the
      --  renderer's stack frame small, and the release is proven by the
      --  live-list counter (Track 2 / A23, W2-RL3 R3).
      procedure Free_Merged_List is new Ada.Unchecked_Deallocation (Definition_List, Merged_List_Ptr);

      Merged_Ptr : Merged_List_Ptr := new Definition_List (Max_Entries_Per_Section);
      E_Count    : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Result     : String_Type := Empty_String;

      function Render_Merged return String_Type is
         LW : constant Natural :=
           List_Lay.Measure_Definition_Width (Merged_Ptr.all, Width, Context.Layout.Left_Column_Cap_Percent);
      begin
         --  Frontière U5c : List_Lay rend de l'UTF-8.
         return To_String_Type (List_Lay.Render_Definition_List (Merged_Ptr.all, LW, Width, Context, Indent));
      end Render_Merged;
   begin
      Aclida.CLI.Help.Note_Merged_List_Allocated;

      for I in 1 .. E_Count loop
         declare
            Src                      : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Dst                      : Definition_Entry := Src;
            Empty_Annotations        : Annotation_List (Max_Annotations_Per_Entry);
            Deprecated_Text          : constant String_Type := Deprecated_Annotation_Text (Src.Annotations, Context);
            Joined_Other_Annotations : constant String_Type :=
              Join_Non_Deprecated_Annotations (Src.Annotations, Context);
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
            --  Drop inline annotations (already merged into Right_Column) but
            --  preserve any detailed per-value allowed-values annotation so the
            --  layout renders its aligned block on its own lines (FUNC-CE-002).
            Dst.Annotations := Empty_Annotations;
            declare
               Src_Count : constant Natural := Natural (Annotation_Vectors.Length (Src.Annotations));
            begin
               for J in 1 .. Src_Count loop
                  declare
                     Ann : constant Annotation := Annotation_Vectors.Element (Src.Annotations, J);
                  begin
                     if Ann.Kind = Annot_Allowed_Values_Detailed
                       and then Natural (Annotation_Vectors.Length (Dst.Annotations)) < Max_Annotations_Per_Entry
                     then
                        Annotation_Vectors.Append (Dst.Annotations, Ann);
                     end if;
                  end;
               end loop;
            end;
            Definition_Vectors.Append (Merged_Ptr.all, Dst);
         end;
      end loop;

      Result := Render_Merged;

      Free_Merged_List (Merged_Ptr);
      Aclida.CLI.Help.Note_Merged_List_Freed;
      return Result;
   exception
      when others =>
         if Merged_Ptr /= null then
            Free_Merged_List (Merged_Ptr);
            Aclida.CLI.Help.Note_Merged_List_Freed;
         end if;
         raise;
   end Render_Entries_With_Annotations;

   ---------------------------------------------------------------------------
   --  Internal: render subcommand entries with Command_Name style on left.
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render_Subcommand_Entries
     (Entries     : Definition_List;
      Width       : Positive;
      Indent      : Natural := 2;
      Context     : Rendering_Context;
      Env_Section : Boolean := False) return String_Type
   is
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Result      : String_Type := Empty_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural :=
        List_Lay.Measure_Definition_Width (Entries, Width, Context.Layout.Left_Column_Cap_Percent);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_W             : constant Natural :=
              Aclida.Style.Visible_Width (Seam.Message_Text_Of (Def_Entry.Left_Column));
            --  Sub-command names take the whole Command_Name role; an
            --  Environment-variables entry keeps it on the name only and styles
            --  its trailing type/value placeholder with the option/argument
            --  roles (Style_Env_Left_Column).
            Styled_Name        : constant String_Type :=
              (if Env_Section
               then Style_Env_Left_Column (Def_Entry.Left_Column, Context)
               else Aclida.CLI.Style_Seam.Render (Context.Styles.Command_Name, Def_Entry.Left_Column, Caps));
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant String_Type :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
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

               Append_Row
                 (Result, Indent, Styled_Name, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Result := Result & Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context);
            end if;
         end;
      end loop;

      return Result;
   end Render_Subcommand_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render positional argument entries with styled placeholders.
   --  Left column (<name> / [name...]) gets Placeholder_Delimiter + Placeholder
   --  coloring; right column and annotations are rendered as normal.
   ---------------------------------------------------------------------------

   function Render_Positional_Entries
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2; Context : Rendering_Context)
      return String_Type
   is
      Result      : String_Type := Empty_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural :=
        List_Lay.Measure_Definition_Width (Entries, Width, Context.Layout.Left_Column_Cap_Percent);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_W             : constant Natural :=
              Aclida.Style.Visible_Width (Seam.Message_Text_Of (Def_Entry.Left_Column));
            Left_Styled        : constant String_Type := Style_Placeholder_Token (Def_Entry.Left_Column, Context);
            Deprecated_Text    : constant String_Type := Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant String_Type :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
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

               Append_Row
                 (Result, Indent, Left_Styled, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Result := Result & Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context);
            end if;
         end;
      end loop;

      return Result;
   end Render_Positional_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render one section to the accumulator.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Append_Default_Section
     (Acc          : in out String_Type;
      Sec          : not null access constant Help_Section;
      Width        : Positive;
      Root         : Aclida.CLI.Commands.Root_Command.Root_Command_Access := null;
      Options_Left : Natural := 0;
      Context      : Rendering_Context)
   is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
   begin
      if not Sec.Visible then
         return;
      end if;

      case Sec.Content.Kind is

         when Content_Free_Text       =>
            if Length (Sec.Title) > 0 then
               Acc := Acc & Aclida.CLI.Style_Seam.Render (Context.Styles.Section_Header, Sec.Title, Caps);
               Acc := Acc & LF_S;
            end if;
            if Sec.Content.Wrap_On_Render then
               --  Frontière U5c : Lay travaille en UTF-8.
               Acc := Acc & To_String_Type (Lay.Wrap_Lines (Seam.Message_Text_Of (Sec.Content.Text), Width));
            else
               Acc := Acc & Sec.Content.Text;
            end if;
            Acc := Acc & LF_S;
            Acc := Acc & LF_S;

         when Content_Definition_List =>
            if Length (Sec.Title) > 0 then
               Acc := Acc & Aclida.CLI.Style_Seam.Render (Context.Styles.Section_Header, Sec.Title, Caps);
               Acc := Acc & LF_S;
            end if;
            if Sec.Kind = Section_Positional_Arguments then
               Acc := Acc & Render_Positional_Entries (Sec.Content.Entries, Width, Context => Context);
            else
               Acc := Acc & Render_Entries_With_Annotations (Sec.Content.Entries, Width, Context => Context);
            end if;
            Acc := Acc & LF_S;

         when Content_Group_List      =>
            if Length (Sec.Title) > 0 then
               Acc := Acc & Aclida.CLI.Style_Seam.Render (Context.Styles.Section_Header, Sec.Title, Caps);
               Acc := Acc & LF_S;
            end if;
            declare
               G_Count : constant Natural := Natural (Group_Vectors.Length (Sec.Content.Groups));
            begin
               for GI in 1 .. G_Count loop
                  declare
                     Grp          : constant not null access constant Section_Group :=
                       Group_Vectors.Constant_Reference (Sec.Content.Groups, GI); --  a reference: no group copy
                     E_Count      : constant Natural := Natural (Definition_Vectors.Length (Grp.Entries));
                     Has_Title    : constant Boolean := Length (Grp.Title) > 0;
                     Has_Desc     : constant Boolean := Length (Grp.Description) > 0;
                     --  Entries inside a titled (named-category) group are
                     --  indented one extra level so the visual hierarchy
                     --  "section > category > entry" is obvious. Uncategorised
                     --  groups stay at the section-level indent.
                     Entry_Indent : constant Natural :=
                       (if Has_Title then Context.Layout.Indent * 2 else Context.Layout.Indent);
                  begin
                     if Has_Title then
                        Acc := Acc & Spaces (Context.Layout.Indent);
                        Acc := Acc & Aclida.CLI.Style_Seam.Render (Context.Styles.Section_Header, Grp.Title, Caps);
                        Acc := Acc & LF_S;
                     end if;

                     if Has_Desc then
                        --  Frontière U5c : Lay travaille en UTF-8.
                        Acc :=
                          Acc
                          & To_String_Type
                              (Lay.Word_Wrap
                                 (Seam.Message_Text_Of (Grp.Description), Width, Indent => Context.Layout.Indent));
                        Acc := Acc & LF_S;
                     end if;

                     if Has_Title and then Has_Desc then
                        Acc := Acc & LF_S;
                     end if;

                     if E_Count > 0 then
                        if Sec.Kind = Section_Options or else Sec.Kind = Section_Inherited_Options then
                           declare
                              Config         : constant Root_RC.Options_Format_Config :=
                                (if Root = null
                                 then Root_RC.Default_Options_Format_Config
                                 else Root_RC.Get_Options_Format_Config (Root));
                              Default_Config : constant Root_RC.Options_Format_Config :=
                                Root_RC.Default_Options_Format_Config;
                           begin
                              if Config = Default_Config then
                                 Acc :=
                                   Acc
                                   & Render_Canonical_Entries (Grp.Entries, Width, Entry_Indent, Options_Left, Context);
                              else
                                 Acc :=
                                   Acc & Render_Configured_Entries (Grp.Entries, Config, Width, Entry_Indent, Context);
                              end if;
                           end;
                        elsif Sec.Kind = Section_Subcommands then
                           Acc := Acc & Render_Subcommand_Entries (Grp.Entries, Width, Entry_Indent, Context);
                        elsif Sec.Kind = Section_Environment_Variables then
                           Acc :=
                             Acc
                             & Render_Subcommand_Entries
                                 (Grp.Entries, Width, Entry_Indent, Context, Env_Section => True);
                        else
                           Acc := Acc & Render_Entries_With_Annotations (Grp.Entries, Width, Entry_Indent, Context);
                        end if;
                     end if;

                     if GI < G_Count then
                        Acc := Acc & LF_S;
                     end if;
                  end;
               end loop;
            end;
            Acc := Acc & LF_S;

      end case;
   end Append_Default_Section;

   ---------------------------------------------------------------------------
   --  Render (with Root — applies section renderer overrides)
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  Left-column width shared by the Options and Inherited Options groups
   --  when the document has a visible Inherited Options section, else 0
   --  (each group keeps its own width).
   --  @relation(FUNC-HELP-018)
   function Shared_Options_Left_Width (Doc : Aclida.CLI.Help.Help_Document; Context : Rendering_Context) return Natural
   is
      Count       : constant Natural := Natural (Section_Vectors.Length (Doc.IR.Sections));
      Has_Section : Boolean := False;
      Result      : Natural := 0;
   begin
      for I in 1 .. Count loop
         declare
            Sec : constant not null access constant Help_Section :=
              Section_Vectors.Constant_Reference (Doc.IR.all.Sections, I);
         begin
            if Sec.Visible and then Sec.Kind = Section_Inherited_Options then
               Has_Section := True;
            end if;
            if Sec.Visible
              and then (Sec.Kind = Section_Options or else Sec.Kind = Section_Inherited_Options)
              and then Sec.Content.Kind = Content_Group_List
            then
               for GI in 1 .. Natural (Group_Vectors.Length (Sec.Content.Groups)) loop
                  declare
                     Grp : constant not null access constant Section_Group :=
                       Group_Vectors.Constant_Reference (Sec.Content.Groups, GI);
                  begin
                     Result :=
                       Natural'Max
                         (Result,
                          List_Lay.Measure_Definition_Width
                            (Grp.Entries, Doc.IR.Width, Context.Layout.Left_Column_Cap_Percent));
                  end;
               end loop;
            end if;
         end;
      end loop;
      return (if Has_Section then Result else 0);
   end Shared_Options_Left_Width;

   function Render
     (Doc : Aclida.CLI.Help.Help_Document; Root : Aclida.CLI.Commands.Root_Command.Root_Command_Access)
      return String_Type
   is
      Context      : constant Rendering_Context := Context_Of (Doc);
      Acc          : String_Type := Empty_String;
      Count        : constant Natural := Natural (Section_Vectors.Length (Doc.IR.Sections));
      Options_Left : constant Natural := Shared_Options_Left_Width (Doc, Context);
      Caps         : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
   begin
      for I in 1 .. Count loop
         declare
            Sec      : constant not null access constant Help_Section :=
              Section_Vectors.Constant_Reference (Doc.IR.all.Sections, I);
            Override : constant Renderer_Func := Root_RC.Get_Section_Renderer (Root, Sec.Kind);
         begin
            if Sec.Visible then
               if Override /= null then
                  declare
                     B : constant Term.Terminal_Buffer := Override (Doc, I);
                  begin
                     Acc := Acc & Term.Render_To_String_Type (B, Caps, Term.Resolve_Background_Mode (B, Caps));
                  end;
               else
                  Append_Default_Section (Acc, Sec, Doc.IR.Width, Root, Options_Left, Context);
               end if;
            end if;
         end;
      end loop;
      return Acc;
   end Render;

   ---------------------------------------------------------------------------
   --  Render (no overrides — uses default layout for every section)
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render (Doc : Aclida.CLI.Help.Help_Document) return String_Type is
      Context      : constant Rendering_Context := Context_Of (Doc);
      Acc          : String_Type := Empty_String;
      Count        : constant Natural := Natural (Section_Vectors.Length (Doc.IR.Sections));
      Options_Left : constant Natural := Shared_Options_Left_Width (Doc, Context);
   begin
      for I in 1 .. Count loop
         declare
            Sec : constant not null access constant Help_Section :=
              Section_Vectors.Constant_Reference (Doc.IR.all.Sections, I);
         begin
            Append_Default_Section (Acc, Sec, Doc.IR.Width, null, Options_Left, Context);
         end;
      end loop;
      return Acc;
   end Render;

   ---------------------------------------------------------------------------
   --  Render_Section  @relation(FUNC-HELP-002) @relation(FUNC-HELP-004)
   --
   --  Default rendering of one section, without override dispatch, as a
   --  styled buffer.  Renders with the default options format and the
   --  document's shared options column width; the text is the default
   --  rendering with colour disabled (no style span until the ADR-0019
   --  renderer migration).
   ---------------------------------------------------------------------------

   function Render_Section (Doc : Help_Document; Section : Section_Index) return Term.Terminal_Buffer is
      Context : constant Rendering_Context := Context_Of (Doc);
      Acc     : String_Type := Empty_String;
      Sec     : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Doc.IR.Sections, Section);
   begin
      Append_Default_Section (Acc, Sec, Doc.IR.Width, null, Shared_Options_Left_Width (Doc, Context), Context);
      return Term.Plain (Aclida.CLI.Style_Seam.Strip_Ansi (Acc));
   end Render_Section;

end Aclida.CLI.Help.Renderer;
