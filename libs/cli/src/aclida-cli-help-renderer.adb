-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Renderer - Help IR to Plain Text Renderer
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8b migration (ADR-0019):
--    Accumulators are Aclida.UTF_8.UTF_8_String. The legacy byte-buffer plus Latin-1
--    round-trip that masked the U+2026 bug class on Unicode-aware
--    backends is gone. Styled fragments still flow through
--    Aclida.Style.Render (capability-aware) and are concatenated as
--    Aclida.UTF_8.UTF_8_String, so colour gating is preserved.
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
with Aclida.CLI.Style_Seam;
with Aclida.Style;
with Aclida.UTF_8;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;
with Aclida.UTF_8_Storage;
with Aclida.CLI.Text_Seam;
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
   use type Root_RC.Root_Command_Access;
   use type Root_RC.Options_Format_Config;

   LF_S : constant Aclida.UTF_8.UTF_8_String := (1 => Ada.Characters.Latin_1.LF);

   --  Octets of the text Pattern in Haystack, 1-based within Haystack; 0 when
   --  Pattern does not occur (the Index of the former anystrings helper).
   function Find (Haystack : Aclida.UTF_8.UTF_8_String; Pattern : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      if Pattern'Length = 0 or else Pattern'Length > Haystack'Length then
         return 0;
      end if;
      for Offset in 0 .. Haystack'Length - Pattern'Length loop
         if Haystack (Haystack'First + Offset .. Haystack'First + Offset + Pattern'Length - 1) = Pattern then
            return Offset + 1;
         end if;
      end loop;
      return 0;
   end Find;

   function Spaces (Count : Natural) return Aclida.UTF_8.UTF_8_String is
      Result : constant Aclida.UTF_8.UTF_8_String (1 .. Count) := (others => ' ');
   begin
      return Result;
   end Spaces;

   procedure Append_With_Separator
     (Target    : in out Aclida.UTF_8_Storage.Stored_String;
      Separator : Aclida.UTF_8.UTF_8_String;
      Text      : Aclida.UTF_8.UTF_8_String) is
   begin
      if Text'Length = 0 then
         return;
      end if;

      if Aclida.UTF_8_Storage.Length (Target) = 0 then
         Aclida.UTF_8_Storage.Append (Target, Text);
      else
         Aclida.UTF_8_Storage.Append (Target, Separator & Text);
      end if;
   end Append_With_Separator;

   --  Inspect the first code point only — used to gate the Number_Value
   --  styling on Allowed values and defaults. ASCII-only check, so reading
   --  the first octet is sound.
   function Looks_Like_Number (S : Aclida.UTF_8.UTF_8_String) return Boolean is
      First_Pos : Natural;
   begin
      if S'Length = 0 then
         return False;
      end if;
      First_Pos := Character'Pos (S (S'First));
      return
        First_Pos = Character'Pos ('-')
        or else First_Pos = Character'Pos ('+')
        or else (First_Pos >= Character'Pos ('0') and then First_Pos <= Character'Pos ('9'));
   end Looks_Like_Number;

   function Style_Allowed_Text
     (S : Aclida.UTF_8.UTF_8_String; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Dim   : constant Aclida.Style.Style_Type := Context.Styles.Allowed_Annotation;
      Num   : constant Aclida.Style.Style_Type := Context.Styles.Number_Value;
      Str_S : constant Aclida.Style.Style_Type := Context.Styles.String_Value;

      function Token_Style (T : Aclida.UTF_8.UTF_8_String) return Aclida.Style.Style_Type is
         First_Pos : Natural;
      begin
         if T'Length = 0 then
            return Str_S;
         end if;
         First_Pos := Character'Pos (T (T'First));
         if First_Pos = Character'Pos ('-')
           or else First_Pos = Character'Pos ('+')
           or else (First_Pos >= Character'Pos ('0') and then First_Pos <= Character'Pos ('9'))
         then
            return Num;
         end if;
         return Str_S;
      end Token_Style;

      function Split_And_Style (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
         Text_Len : constant Natural := Text'Length;
         Pos      : Natural := 1;
         Result   : Aclida.UTF_8_Storage.Stored_String;
      begin
         while Pos <= Text_Len loop
            declare
               Rest  : constant Aclida.UTF_8.UTF_8_String := Text (Text'First + Pos - 1 .. Text'Last);
               C_Pos : constant Natural := Find (Rest, ", ");
               S_Pos : constant Natural := Find (Rest, "/");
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
                  Aclida.UTF_8_Storage.Append (Result, Aclida.Style.Render (Token_Style (Rest), Rest, Caps));
                  Pos := Text_Len + 1;
               else
                  if Next > Pos then
                     declare
                        Token : constant Aclida.UTF_8.UTF_8_String :=
                          Text (Text'First + Pos - 1 .. Text'First + Next - 2);
                     begin
                        Aclida.UTF_8_Storage.Append (Result, Aclida.Style.Render (Token_Style (Token), Token, Caps));
                     end;
                  end if;
                  declare
                     Sep : constant Aclida.UTF_8.UTF_8_String :=
                       Text (Text'First + Next - 1 .. Text'First + Next + S_Len - 2);
                  begin
                     Aclida.UTF_8_Storage.Append (Result, Aclida.Style.Render (Dim, Sep, Caps));
                  end;
                  Pos := Next + S_Len;
               end if;
            end;
         end loop;
         return Aclida.UTF_8_Storage.Value (Result);
      end Split_And_Style;

      S_Len : constant Natural := S'Length;
   begin
      if S_Len >= 7 and then S (S'First) = '[' and then S (S'Last) = ']' then
         declare
            Inner  : constant Aclida.UTF_8.UTF_8_String := S (S'First + 1 .. S'Last - 1);
            DD_Pos : constant Natural := Find (Inner, " .. ");
         begin
            if DD_Pos > 0 then
               return
                 Aclida.Style.Render (Dim, "[", Caps)
                 & Aclida.Style.Render (Num, Inner (Inner'First .. Inner'First + DD_Pos - 2), Caps)
                 & Aclida.Style.Render (Dim, " .. ", Caps)
                 & Aclida.Style.Render (Num, Inner (Inner'First + DD_Pos + 3 .. Inner'Last), Caps)
                 & Aclida.Style.Render (Dim, "]", Caps);
            end if;
         end;
      end if;
      if Looks_Like_Number (S) then
         return Aclida.Style.Render (Num, S, Caps);
      end if;
      return Split_And_Style (S);
   end Style_Allowed_Text;

   --  "(values separated by ',', ';' or ':')": each declared delimiter
   --  quoted, joined through the "{0}, {1}" / "{0} or {1}" msgids, wrapped
   --  in the translated "values separated by {0}" (ctxt
   --  "annotation"); the parentheses stay outside the catalogue
   --  (FUNC-HELP-021, tech spec §4.13).  Code-point based.
   --  @relation(FUNC-HELP-021)
   function Delimiters_Annotation (Delimiters : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Wide   : constant Wide_Wide_String := Aclida.UTF_8.Case_Mapping.Decode_Run (Delimiters);
      Joined : Aclida.UTF_8_Storage.Stored_String;

      function Quote (C : Wide_Wide_Character) return Aclida.UTF_8.UTF_8_String
      is ("'" & Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (C)) & "'");
   begin
      for K in Wide'Range loop
         if K = Wide'First then
            Joined := Aclida.UTF_8_Storage.To_Stored (Quote (Wide (K)));
         elsif K < Wide'Last then
            Joined :=
              Aclida.UTF_8_Storage.To_Stored
                (I18n_Calls.Tr_Template
                   (Msgid   => "{0}, {1}",
                    Ctxt    => "annotation",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.UTF_8_Storage.Value (Joined)),
                       2 => I18n_Calls.To_Param (Quote (Wide (K)))],
                    Default => Aclida.UTF_8_Storage.Value (Joined) & ", " & Quote (Wide (K))));
         else
            Joined :=
              Aclida.UTF_8_Storage.To_Stored
                (I18n_Calls.Tr_Template
                   (Msgid   => "{0} or {1}",
                    Ctxt    => "annotation",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.UTF_8_Storage.Value (Joined)),
                       2 => I18n_Calls.To_Param (Quote (Wide (K)))],
                    Default => Aclida.UTF_8_Storage.Value (Joined) & " or " & Quote (Wide (K))));
         end if;
      end loop;
      return
        "("
        & I18n_Calls.Tr_Template
            (Msgid   => "values separated by {0}",
             Ctxt    => "annotation",
             Params  => [1 => I18n_Calls.To_Param (Aclida.UTF_8_Storage.Value (Joined))],
             Default => "values separated by " & Aclida.UTF_8_Storage.Value (Joined))
        & ")";
   end Delimiters_Annotation;

   ---------------------------------------------------------------------------
   --  Internal: render annotation text (canonical format).
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Annotation_Text (Ann : Annotation; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
   begin
      case Ann.Kind is
         when Annot_Arity                   =>
            --  Already translated at build time (Help.Get_Arity_Description /
            --  Get_Option_Arity_Description, §4.6.D); the renderer needs no
            --  seam for it.
            return Text_Of (Ann);

         when Annot_Repeatable              =>
            --  msgid "(repeatable)", ctxt "annotation" (FUNC-HELP-015),
            --  translated at render time.  @relation(FUNC-HELP-015)
            return (I18n_Calls.Tr ((Text_Of (Ann)), "annotation"));

         when Annot_Delimiters              =>
            --  Same style as the Repeatable annotation (FUNC-HELP-021)
            return Delimiters_Annotation (Text_Of (Ann));

         when Annot_Default_Value           =>
            --  §4.6.E (D4): with no callback the historical per-fragment
            --  styling is kept byte-identical; with a callback the whole
            --  envelope template (derived from the active Config fragments)
            --  is translated and its result rendered verbatim in the
            --  envelope style (FUNC-I18N-004).
            if Aclida.CLI.I18n.Active_Translation_Installed then
               return
                 Aclida.Style.Render
                   (Context.Styles.Default_Annotation,

                    (I18n_Calls.Tr_Template
                       (Msgid   => "[default: {0}]",
                        Ctxt    => "annotation",
                        Params  => [1 => I18n_Calls.To_Param ((Text_Of (Ann)))],
                        Default => (""))),
                    Caps);
            end if;
            declare
               Value_Style : constant Aclida.Style.Style_Type :=
                 (if Looks_Like_Number (Text_Of (Ann))
                  then Context.Styles.Number_Value
                  else Context.Styles.String_Value);
            begin
               return
                 Aclida.Style.Render (Context.Styles.Default_Annotation, ("[default: "), Caps)
                 & Aclida.Style.Render (Value_Style, Text_Of (Ann), Caps)
                 & Aclida.Style.Render (Context.Styles.Default_Annotation, ("]"), Caps);
            end;

         when Annot_Allowed_Values          =>
            --  §4.6.E (D4): envelope template from the active
            --  Annotation_Allowed_Prefix Config fragment.
            if Aclida.CLI.I18n.Active_Translation_Installed then
               return
                 Aclida.Style.Render
                   (Context.Styles.Allowed_Annotation,

                    (I18n_Calls.Tr_Template
                       (Msgid   => "Allowed: {0}",
                        Ctxt    => "annotation",
                        Params  => [1 => I18n_Calls.To_Param ((Text_Of (Ann)))],
                        Default => (""))),
                    Caps);
            end if;
            return
              Aclida.Style.Render (Context.Styles.Allowed_Annotation, ("Allowed: "), Caps)
              & Style_Allowed_Text (Text_Of (Ann), Context);

         when Annot_Allowed_Values_Detailed =>
            --  The detailed (aligned, multi-line) form is rendered separately
            --  on its own lines by Render_Allowed_Detailed_Block so that the
            --  per-value list is not smuggled into the inline annotation join.
            --  Returning "" here keeps it out of that join.
            return "";

         when Annot_Env                     =>
            if Ann.Hide_Name then
               --  Suppress the env name in the Environment_Variables section
               --  (already shown in the left column). Only emit attributes.
               --  §4.6.E: attribute-only variants are published literals
               --  (ctxt "annotation"); identity returns them unchanged.
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  return (I18n_Calls.Tr ("[sensitive, empty value accepted]", "annotation"));
               elsif Ann.Is_Sensitive then
                  return (I18n_Calls.Tr ("[sensitive]", "annotation"));
               elsif Ann.Allow_Empty then
                  return (I18n_Calls.Tr ("[empty value accepted]", "annotation"));
               else
                  return "";
               end if;
            end if;
            declare
               --  §4.6.E fragments: ", sensitive" / ", empty value accepted"
               --  are translated individually and concatenated part-by-part
               --  (the combined variant composes to the same bytes).
               Attrs : constant Aclida.UTF_8.UTF_8_String :=
                 (if Ann.Is_Sensitive then I18n_Calls.Tr (", sensitive", "annotation") else "")
                 & (if Ann.Allow_Empty then I18n_Calls.Tr (", empty value accepted", "annotation") else "");
            begin
               if Aclida.CLI.I18n.Active_Translation_Installed then
                  return
                    Aclida.Style.Render
                      (Context.Styles.Env_Annotation,

                       (I18n_Calls.Tr_Template
                          (Msgid   => "[env: {0}{1}]",
                           Ctxt    => "annotation",
                           Params  =>
                             [1 => I18n_Calls.To_Param ((Env_Name_Of (Ann))), 2 => I18n_Calls.To_Param ((Attrs))],
                           Default => (""))),
                       Caps);
               end if;

               return
                 Aclida.Style.Render (Context.Styles.Env_Annotation, ("[env: "), Caps)
                 & Aclida.Style.Render (Context.Styles.Literal, Env_Name_Of (Ann), Caps)
                 & Aclida.Style.Render (Context.Styles.Env_Annotation, Attrs & ("]"), Caps);
            end;

         when Annot_Deprecated              =>
            declare
               --  §4.6.E: the label ("DEPRECATED" by default — msgid = the
               --  active Config value, §4.4) and the "({0})" envelope are
               --  published literals (ctxt "annotation").
               Raw_Label : constant Aclida.UTF_8.UTF_8_String := ("DEPRECATED");
               Label     : constant Aclida.UTF_8.UTF_8_String := (I18n_Calls.Tr ((Raw_Label), "annotation"));
               Inner     : constant Aclida.UTF_8.UTF_8_String :=
                 (if Text_Of (Ann)'Length > 0 then Label & (": ") & Text_Of (Ann) else Label);
            begin
               if Aclida.CLI.I18n.Active_Translation_Installed then
                  return
                    Aclida.Style.Render
                      (Context.Styles.Deprecated_Annotation,

                       (I18n_Calls.Tr_Template
                          (Msgid   => "({0})",
                           Ctxt    => "annotation",
                           Params  => [1 => I18n_Calls.To_Param ((Inner))],
                           Default => (""))),
                       Caps);
               end if;
               return ("(") & Aclida.Style.Render (Context.Styles.Deprecated_Annotation, Inner, Caps) & (")");
            end;

         when Annot_Sensitive               =>
            return (I18n_Calls.Tr ("[sensitive]", "annotation"));
      end case;
   end Annotation_Text;

   function Deprecated_Annotation_Text
     (Annotations : Annotation_List; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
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

      return "";
   end Deprecated_Annotation_Text;

   function Join_Non_Deprecated_Annotations
     (Annotations : Annotation_List; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Result    : Aclida.UTF_8_Storage.Stored_String;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind /= Annot_Deprecated then
               Append_With_Separator (Result, "  ", Annotation_Text (Ann, Context));
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Join_Non_Deprecated_Annotations;

   --  Render the aligned per-value "Allowed:" block for a detailed annotation.
   --  Layout mirrors the legacy Render_Allowed_Block in aclida-cli-help.adb:
   --    <indent>Allowed:
   --    <indent+2><label padded to longest+3 gutter><description>
   --  Labels use the Placeholder style; descriptions use Allowed_Annotation.
   --  Each emitted line (including the trailing one) ends with LF.
   --  @relation(FUNC-CE-002)
   function Render_Detailed_Block
     (Details : Args.Allowed_Value_Details; Indent : Natural; Context : Rendering_Context)
      return Aclida.UTF_8.UTF_8_String
   is
      package AVD renames Args.Allowed_Value_Detail_Vectors;
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Count     : constant Natural := Natural (AVD.Length (Details));
      Result    : Aclida.UTF_8_Storage.Stored_String;
      Label_Col : Natural := 0;
   begin
      if Count = 0 then
         return "";
      end if;

      --  §4.6.E: the detailed-block header is a published literal (ctxt
      --  "annotation"); identity returns it unchanged.
      Aclida.UTF_8_Storage.Append
        (Result,
         Spaces (Indent)
         & Aclida.Style.Render (Context.Styles.Allowed_Annotation, (I18n_Calls.Tr ("Allowed:", "annotation")), Caps)
         & LF_S);

      --  §4.6.J: allowed-value detail labels/descriptions are
      --  application-owned text (ctxt "app-text"); identity returns them
      --  unchanged.  The gutter is measured over the (translated) labels.
      for I in 1 .. Count loop
         declare
            Detail  : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
            Lbl_Len : constant Natural :=
              Aclida.Style.Visible_Width (I18n_Calls.Tr (Aclida.CLI.Arguments.Label_Of (Detail), "app-text"));
         begin
            if Lbl_Len > Label_Col then
               Label_Col := Lbl_Len;
            end if;
         end;
      end loop;

      for I in 1 .. Count loop
         declare
            Detail  : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
            Label   : constant Aclida.UTF_8.UTF_8_String :=
              (I18n_Calls.Tr (Aclida.CLI.Arguments.Label_Of (Detail), "app-text"));
            Desc    : constant Aclida.UTF_8.UTF_8_String :=
              (I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Detail), "app-text"));
            Lbl_Len : constant Natural := Aclida.Style.Visible_Width ((Label));
         begin
            Aclida.UTF_8_Storage.Append
              (Result, Spaces (Indent + 2) & Aclida.Style.Render (Context.Styles.Placeholder, Label, Caps));
            if Desc'Length > 0 then
               Aclida.UTF_8_Storage.Append
                 (Result,
                  Spaces (Label_Col - Lbl_Len + 3)
                  & Aclida.Style.Render (Context.Styles.Allowed_Annotation, Desc, Caps));
            end if;
            Aclida.UTF_8_Storage.Append (Result, LF_S);
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Render_Detailed_Block;

   --  Emit the detailed "Allowed:" block(s) carried by an entry's annotations,
   --  each indented by Indent.  Returns "" when the entry has no
   --  Annot_Allowed_Values_Detailed annotation.
   --  @relation(FUNC-CE-002)
   function Detailed_Allowed_Block
     (Annotations : Annotation_List; Indent : Natural; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Result    : Aclida.UTF_8_Storage.Stored_String;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Annotations));
   begin
      for I in 1 .. Ann_Count loop
         declare
            Ann : constant Annotation := Annotation_Vectors.Element (Annotations, I);
         begin
            if Ann.Kind = Annot_Allowed_Values_Detailed then
               Aclida.UTF_8_Storage.Append (Result, Render_Detailed_Block (Ann.Details, Indent, Context));
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Detailed_Allowed_Block;

   type Parsed_Left_Column is record
      Short_Flag        : Aclida.UTF_8_Storage.Stored_String;
      Long_Flag         : Aclida.UTF_8_Storage.Stored_String;
      Value_Placeholder : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function Parse_Left_Column (Left_Column : Aclida.UTF_8.UTF_8_String) return Parsed_Left_Column is
      --  The parts are cut on octets: the structural separators (",", " ",
      --  "-") are ASCII, so a cut never splits a multi-byte sequence, and the
      --  placeholder keeps its multi-byte content (e.g. the U+2026 ellipsis).
      Len       : constant Natural := Left_Column'Length;
      Result    : Parsed_Left_Column;
      Comma_Pos : constant Natural := Find (Left_Column, ", ");
      Cursor    : Natural := 1;

      function Char_At (Pos : Positive) return Character
      is (if Pos <= Len then Left_Column (Left_Column'First + Pos - 1) else ASCII.NUL);
   begin
      if Len = 0 then
         return Result;
      end if;

      if Len >= 2 and then Char_At (1) = '-' and then Char_At (2) /= '-' then
         if Comma_Pos > 0 then
            Result.Short_Flag :=
              Aclida.UTF_8_Storage.To_Stored (Left_Column (Left_Column'First .. Left_Column'First + Comma_Pos - 2));
            Cursor := Comma_Pos + 2;
         else
            Result.Short_Flag := Aclida.UTF_8_Storage.To_Stored (Left_Column);
            return Result;
         end if;
      end if;

      if Cursor <= Len and then Char_At (Cursor) = '-' then
         declare
            Rest_First     : constant Positive := Cursor;
            --  Find a space starting from Cursor by cutting the tail.
            Tail           : constant Aclida.UTF_8.UTF_8_String :=
              Left_Column (Left_Column'First + Rest_First - 1 .. Left_Column'Last);
            Tail_Space     : constant Natural := Find (Tail, " ");
            Long_Last      : Natural := Len;
            Placeholder_At : Natural := 0;
         begin
            if Tail_Space > 0 then
               Long_Last := Rest_First + Tail_Space - 2;
               Placeholder_At := Rest_First + Tail_Space;
            end if;

            if Long_Last >= Rest_First then
               Result.Long_Flag :=
                 Aclida.UTF_8_Storage.To_Stored
                   (Left_Column (Left_Column'First + Rest_First - 1 .. Left_Column'First + Long_Last - 1));
            end if;

            if Placeholder_At in 1 .. Len then
               Result.Value_Placeholder :=
                 Aclida.UTF_8_Storage.To_Stored
                   (Left_Column (Left_Column'First + Placeholder_At - 1 .. Left_Column'Last));
            end if;
         end;
      end if;

      return Result;
   end Parse_Left_Column;

   function Annotation_For_Field
     (Def_Entry : Definition_Entry; Field : Root_RC.Option_Field; Context : Rendering_Context)
      return Aclida.UTF_8.UTF_8_String
   is
      use type Root_RC.Option_Field;
      Ann_Count : constant Natural := Natural (Annotation_Vectors.Length (Def_Entry.Annotations));
   begin
      --  The arity field also carries the (repeatable) annotation that
      --  follows the arity one, so the public Option_Field enumeration is
      --  unchanged (FUNC-HELP-015).  @relation(FUNC-HELP-015)
      if Field = Root_RC.Field_Arity then
         declare
            Result : Aclida.UTF_8_Storage.Stored_String;
         begin
            for I in 1 .. Ann_Count loop
               declare
                  Ann : constant Annotation := Annotation_Vectors.Element (Def_Entry.Annotations, I);
               begin
                  if Ann.Kind = Annot_Arity or else Ann.Kind = Annot_Repeatable then
                     if Aclida.UTF_8_Storage.Length (Result) > 0 then
                        Aclida.UTF_8_Storage.Append (Result, " ");
                     end if;
                     Aclida.UTF_8_Storage.Append (Result, Annotation_Text (Ann, Context));
                  end if;
               end;
            end loop;
            return Aclida.UTF_8_Storage.Value (Result);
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

      return "";
   end Annotation_For_Field;

   type New_Line_Text_Array is
     array (Positive range 1 .. Root_RC.Max_Option_Field_Specs) of Aclida.UTF_8_Storage.Stored_String;

   --  The texts of a formatted entry are stored UTF-8 (ADR-0045 A9).
   type Formatted_Entry is record
      Left_Text      : Aclida.UTF_8_Storage.Stored_String;
      Right_Text     : Aclida.UTF_8_Storage.Stored_String;
      New_Line_Count : Natural := 0;
      New_Line_Texts : New_Line_Text_Array;
   end record;

   function Format_Entry
     (Def_Entry : Definition_Entry; Config : Root_RC.Options_Format_Config; Context : Rendering_Context)
      return Formatted_Entry
   is
      Left_Parts : constant Parsed_Left_Column := Parse_Left_Column (Left_Column_Of (Def_Entry));
      Result     : Formatted_Entry;
   begin
      for I in 1 .. Config.Length loop
         declare
            Spec : constant Root_RC.Option_Field_Spec := Config.Fields (I);
            Text : constant Aclida.UTF_8.UTF_8_String :=
              (case Spec.Field is
                 when Root_RC.Field_Short_Flag        => Aclida.UTF_8_Storage.Value (Left_Parts.Short_Flag),
                 when Root_RC.Field_Long_Flag         => Aclida.UTF_8_Storage.Value (Left_Parts.Long_Flag),
                 when Root_RC.Field_Value_Placeholder => Aclida.UTF_8_Storage.Value (Left_Parts.Value_Placeholder),
                 when Root_RC.Field_Description       => Right_Column_Of (Def_Entry),
                 when Root_RC.Field_Arity
                    | Root_RC.Field_Default
                    | Root_RC.Field_Allowed
                    | Root_RC.Field_Env
                    | Root_RC.Field_Deprecated        => Annotation_For_Field (Def_Entry, Spec.Field, Context));
         begin
            if Text'Length > 0 then
               case Spec.Placement is
                  when Root_RC.Placement_Left     =>
                     Append_With_Separator
                       (Result.Left_Text, Aclida.CLI.Text_Seam.Message_Text_Of (Spec.Separator), Text);

                  when Root_RC.Placement_Right    =>
                     Append_With_Separator
                       (Result.Right_Text, Aclida.CLI.Text_Seam.Message_Text_Of (Spec.Separator), Text);

                  when Root_RC.Placement_New_Line =>
                     Result.New_Line_Count := Result.New_Line_Count + 1;
                     Result.New_Line_Texts (Result.New_Line_Count) := Aclida.UTF_8_Storage.To_Stored (Text);
               end case;
            end if;
         end;
      end loop;

      if Aclida.UTF_8_Storage.Length (Result.Left_Text) = 0 then
         Result.Left_Text := Aclida.UTF_8_Storage.To_Stored (Left_Column_Of (Def_Entry));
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
              Aclida.Style.Visible_Width
                (Aclida.UTF_8_Storage.Value (Format_Entry (Def_Entry, Config, Context).Left_Text));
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
     (Acc                 : in out Aclida.UTF_8_Storage.Stored_String;
      Prefix              : Aclida.UTF_8.UTF_8_String;
      Text                : Aclida.UTF_8.UTF_8_String;
      Total_Width         : Positive;
      Continuation_Indent : Natural) is
   begin
      Aclida.UTF_8_Storage.Append (Acc, Prefix & Lay.Hanging_Wrap (Text, Total_Width, Continuation_Indent) & LF_S);
   end Append_Wrapped_Line;

   --  Append one two-column row: Left_Styled (Left_W display columns) padded
   --  to Left_Width, then Right_Text and the joined annotations, both wrapped
   --  with a hanging indent at the description column (FUNC-HELP-016).  The
   --  annotations follow the text on its line when the whole row fits, else
   --  start a new line.  A left column wider than Left_Width sits on its own
   --  line.
   --  @relation(FUNC-HELP-016)
   procedure Append_Row
     (Acc                : in out Aclida.UTF_8_Storage.Stored_String;
      Indent             : Natural;
      Left_Styled        : Aclida.UTF_8.UTF_8_String;
      Left_W             : Natural;
      Left_Width         : Natural;
      Width              : Positive;
      Right_Text         : Aclida.UTF_8.UTF_8_String;
      Joined_Annotations : Aclida.UTF_8.UTF_8_String;
      Context            : Rendering_Context)
   is
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Right_Width : constant Positive := (if Right_Start < Width then Width - Right_Start else 1);
      Text_W      : constant Natural := Aclida.Style.Visible_Width ((Right_Text));
      Annot_W     : constant Natural := Aclida.Style.Visible_Width ((Joined_Annotations));

      function Wrapped (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
      is ((Lay.Hanging_Wrap ((Text), Width, Right_Start)));
   begin
      Aclida.UTF_8_Storage.Append (Acc, Spaces (Indent) & Left_Styled);
      if Left_W <= Left_Width then
         Aclida.UTF_8_Storage.Append (Acc, Spaces (Left_Width - Left_W + Gap));
      elsif Text_W > 0 or else Annot_W > 0 then
         Aclida.UTF_8_Storage.Append (Acc, LF_S & Spaces (Right_Start));
      end if;

      Aclida.UTF_8_Storage.Append (Acc, Wrapped (Right_Text));
      if Annot_W > 0 then
         if Text_W = 0 then
            Aclida.UTF_8_Storage.Append (Acc, Wrapped (Joined_Annotations));
         elsif Text_W + 2 + Annot_W <= Right_Width then
            Aclida.UTF_8_Storage.Append (Acc, ("  ") & Joined_Annotations);
         else
            Aclida.UTF_8_Storage.Append (Acc, LF_S & Spaces (Right_Start) & Wrapped (Joined_Annotations));
         end if;
      end if;
      Aclida.UTF_8_Storage.Append (Acc, LF_S);
   end Append_Row;

   function Render_Configured_Entries
     (Entries : Definition_List;
      Config  : Root_RC.Options_Format_Config;
      Width   : Positive;
      Indent  : Natural := 2;
      Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Result      : Aclida.UTF_8_Storage.Stored_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural := Measure_Configured_Left_Width (Entries, Config, Width, Context);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Formatted : constant Formatted_Entry := Format_Entry (Def_Entry, Config, Context);
            Left_W    : constant Natural :=
              Aclida.Style.Visible_Width ((Aclida.UTF_8_Storage.Value (Formatted.Left_Text)));
         begin
            if not Def_Entry.Is_Hidden then
               if Aclida.UTF_8_Storage.Length (Formatted.Right_Text) > 0 then
                  if Left_W <= Left_Width then
                     Append_Wrapped_Line
                       (Result,
                        Spaces (Indent)
                        & Aclida.UTF_8_Storage.Value (Formatted.Left_Text)
                        & Spaces (Left_Width - Left_W + Gap),
                        Aclida.UTF_8_Storage.Value (Formatted.Right_Text),
                        Width,
                        Right_Start);
                  else
                     Append_Wrapped_Line
                       (Result,
                        Spaces (Indent) & Aclida.UTF_8_Storage.Value (Formatted.Left_Text),
                        "",
                        Width,
                        Right_Start);
                     Append_Wrapped_Line
                       (Result,
                        Spaces (Right_Start),
                        Aclida.UTF_8_Storage.Value (Formatted.Right_Text),
                        Width,
                        Right_Start);
                  end if;
               else
                  Append_Wrapped_Line
                    (Result,
                     Spaces (Indent) & Aclida.UTF_8_Storage.Value (Formatted.Left_Text),
                     "",
                     Width,
                     Right_Start);
               end if;

               for J in 1 .. Formatted.New_Line_Count loop
                  Append_Wrapped_Line
                    (Result,
                     Spaces (Right_Start),
                     Aclida.UTF_8_Storage.Value (Formatted.New_Line_Texts (J)),
                     Width,
                     Right_Start);
               end loop;
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Render_Configured_Entries;

   ---------------------------------------------------------------------------
   --  Internal: apply Placeholder_Delimiter style to bracket characters and
   --  Placeholder style to the inner content of a single token like <META>
   --  or [name...].  Used by both option value placeholders and positional
   --  argument names.
   ---------------------------------------------------------------------------

   function Style_Placeholder_Token
     (S : Aclida.UTF_8.UTF_8_String; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      --  Inspect/slice via Aclida.UTF_8.UTF_8_String so multi-byte content (e.g. the
      --  U+2026 variadic ellipsis) is preserved on Unicode backends.
      Len      : constant Natural := S'Length;
      Is_Open  : constant Boolean := Len > 0 and then (S (S'First) = '<' or else S (S'First) = '[');
      Is_Close : constant Boolean := Len > 0 and then (S (S'Last) = '>' or else S (S'Last) = ']');
   begin
      if Len >= 2 and then Is_Open and then Is_Close then
         declare
            Open    : constant Aclida.UTF_8.UTF_8_String := S (S'First .. S'First);
            Content : constant Aclida.UTF_8.UTF_8_String := S (S'First + 1 .. S'Last - 1);
            Close   : constant Aclida.UTF_8.UTF_8_String := S (S'Last .. S'Last);
         begin
            return
              Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, Open, Caps)
              & Aclida.Style.Render (Context.Styles.Placeholder, Content, Caps)
              & Aclida.Style.Render (Context.Styles.Placeholder_Delimiter, Close, Caps);
         end;
      else
         return Aclida.Style.Render (Context.Styles.Placeholder, S, Caps);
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
   function Style_Env_Left_Column
     (Left_Column : Aclida.UTF_8.UTF_8_String; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   with
     Pre =>
       (Left_Column'Length > 2
        and then Find (Left_Column, " ") > 1
        and then Find (Left_Column, " ") < Left_Column'Length)
   is
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Space_Pos : constant Natural := Find (Left_Column, " ");
   begin
      return
        Aclida.Style.Render
          (Context.Styles.Command_Name, Left_Column (Left_Column'First .. Left_Column'First + Space_Pos - 2), Caps)
        & " "
        & Style_Placeholder_Token (Left_Column (Left_Column'First + Space_Pos .. Left_Column'Last), Context);
   end Style_Env_Left_Column;

   ---------------------------------------------------------------------------
   --  Internal: build styled option/flag left column from unstyled text.
   --  Name token (short + long flags) gets Literal style; value placeholder
   --  gets Placeholder style.  Falls back to the raw left column when parsing
   --  yields no recognised parts.
   ---------------------------------------------------------------------------

   function Style_Left_Column
     (Left_Column : Aclida.UTF_8.UTF_8_String; Context : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Parsed : constant Parsed_Left_Column := Parse_Left_Column (Left_Column);

      function Style_Flag (S : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
      is (Aclida.Style.Render (Context.Styles.Literal, S, Caps));

      Result : Aclida.UTF_8_Storage.Stored_String;
   begin
      if Aclida.UTF_8_Storage.Length (Parsed.Short_Flag) = 0 and then Aclida.UTF_8_Storage.Length (Parsed.Long_Flag) = 0
      then
         return Left_Column;
      end if;

      if Aclida.UTF_8_Storage.Length (Parsed.Short_Flag) > 0 then
         Aclida.UTF_8_Storage.Append (Result, Style_Flag (Aclida.UTF_8_Storage.Value (Parsed.Short_Flag)));
         if Aclida.UTF_8_Storage.Length (Parsed.Long_Flag) > 0 then
            Aclida.UTF_8_Storage.Append (Result, ", ");
         end if;
      end if;

      if Aclida.UTF_8_Storage.Length (Parsed.Long_Flag) > 0 then
         Aclida.UTF_8_Storage.Append (Result, Style_Flag (Aclida.UTF_8_Storage.Value (Parsed.Long_Flag)));
      end if;

      if Aclida.UTF_8_Storage.Length (Parsed.Value_Placeholder) > 0 then
         Aclida.UTF_8_Storage.Append (Result, " ");
         Aclida.UTF_8_Storage.Append
           (Result, Style_Placeholder_Token (Aclida.UTF_8_Storage.Value (Parsed.Value_Placeholder), Context));
      end if;

      return Aclida.UTF_8_Storage.Value (Result);
   end Style_Left_Column;

   --  Min_Left: a left-column width shared with other option groups (the
   --  Options and Inherited Options sections align, FUNC-HELP-018).
   function Render_Canonical_Entries
     (Entries  : Definition_List;
      Width    : Positive;
      Indent   : Natural := 2;
      Min_Left : Natural := 0;
      Context  : Rendering_Context) return Aclida.UTF_8.UTF_8_String
   is
      Result      : Aclida.UTF_8_Storage.Stored_String;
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
            Left_W             : constant Natural := Aclida.Style.Visible_Width ((Left_Column_Of (Def_Entry)));
            Left_Styled        : constant Aclida.UTF_8.UTF_8_String :=
              Style_Left_Column (Left_Column_Of (Def_Entry), Context);
            Deprecated_Text    : constant Aclida.UTF_8.UTF_8_String :=
              Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant Aclida.UTF_8.UTF_8_String :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
            Right_Plain        : constant Aclida.UTF_8.UTF_8_String := Right_Column_Of (Def_Entry);
            Right_Text         : constant Aclida.UTF_8.UTF_8_String :=
              (if Deprecated_Text'Length = 0
               then Right_Plain
               elsif Right_Plain'Length = 0
               then Deprecated_Text
               else Deprecated_Text & ("  ") & Right_Plain);
         begin
            if not Def_Entry.Is_Hidden then
               Append_Row
                 (Result, Indent, Left_Styled, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Aclida.UTF_8_Storage.Append
                 (Result, Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context));
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Render_Canonical_Entries;

   ---------------------------------------------------------------------------
   --  Render definition entries, appending annotation text to Right_Column.
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render_Entries_With_Annotations
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2; Context : Rendering_Context)
      return Aclida.UTF_8.UTF_8_String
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
      Result     : Aclida.UTF_8_Storage.Stored_String;

      function Render_Merged return Aclida.UTF_8.UTF_8_String is
         LW : constant Natural :=
           List_Lay.Measure_Definition_Width (Merged_Ptr.all, Width, Context.Layout.Left_Column_Cap_Percent);
      begin
         --  Frontière U5c : List_Lay rend de l'UTF-8.
         return (List_Lay.Render_Definition_List (Merged_Ptr.all, LW, Width, Context, Indent));
      end Render_Merged;
   begin
      Aclida.CLI.Help.Note_Merged_List_Allocated;

      for I in 1 .. E_Count loop
         declare
            Src                      : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Dst                      : Definition_Entry := Src;
            Empty_Annotations        : Annotation_List (Max_Annotations_Per_Entry);
            Deprecated_Text          : constant Aclida.UTF_8.UTF_8_String :=
              Deprecated_Annotation_Text (Src.Annotations, Context);
            Joined_Other_Annotations : constant Aclida.UTF_8.UTF_8_String :=
              Join_Non_Deprecated_Annotations (Src.Annotations, Context);
         begin
            declare
               Right_Plain : constant Aclida.UTF_8.UTF_8_String := Right_Column_Of (Src);
               Right_Dep   : constant Aclida.UTF_8.UTF_8_String :=
                 (if Deprecated_Text'Length = 0
                  then Right_Plain
                  elsif Right_Plain'Length = 0
                  then Deprecated_Text
                  else Deprecated_Text & ("  ") & Right_Plain);
               Right_Final : constant Aclida.UTF_8.UTF_8_String :=
                 (if Joined_Other_Annotations'Length = 0
                  then Right_Dep
                  elsif Right_Dep'Length = 0
                  then Joined_Other_Annotations
                  else Right_Dep & ("  ") & Joined_Other_Annotations);
            begin
               Dst.Columns := Entry_Texts.Make_Columns (Left_Column_Of (Src), Right_Final);
            end;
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

      Result := Aclida.UTF_8_Storage.To_Stored (Render_Merged);

      Free_Merged_List (Merged_Ptr);
      Aclida.CLI.Help.Note_Merged_List_Freed;
      return Aclida.UTF_8_Storage.Value (Result);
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
      Env_Section : Boolean := False) return Aclida.UTF_8.UTF_8_String
   is
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Result      : Aclida.UTF_8_Storage.Stored_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural :=
        List_Lay.Measure_Definition_Width (Entries, Width, Context.Layout.Left_Column_Cap_Percent);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_W             : constant Natural := Aclida.Style.Visible_Width ((Left_Column_Of (Def_Entry)));
            --  Sub-command names take the whole Command_Name role; an
            --  Environment-variables entry keeps it on the name only and styles
            --  its trailing type/value placeholder with the option/argument
            --  roles (Style_Env_Left_Column).
            Styled_Name        : constant Aclida.UTF_8.UTF_8_String :=
              (if Env_Section
               then Style_Env_Left_Column (Left_Column_Of (Def_Entry), Context)
               else Aclida.Style.Render (Context.Styles.Command_Name, Left_Column_Of (Def_Entry), Caps));
            Deprecated_Text    : constant Aclida.UTF_8.UTF_8_String :=
              Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant Aclida.UTF_8.UTF_8_String :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
            Right_Text         : Aclida.UTF_8.UTF_8_String := Right_Column_Of (Def_Entry);
         begin
            if not Def_Entry.Is_Hidden then
               if Deprecated_Text'Length > 0 then
                  if Right_Text'Length = 0 then
                     Right_Text := Deprecated_Text;
                  else
                     Right_Text := Deprecated_Text & ("  ") & Right_Text;
                  end if;
               end if;

               Append_Row
                 (Result, Indent, Styled_Name, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Aclida.UTF_8_Storage.Append
                 (Result, Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context));
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Render_Subcommand_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render positional argument entries with styled placeholders.
   --  Left column (<name> / [name...]) gets Placeholder_Delimiter + Placeholder
   --  coloring; right column and annotations are rendered as normal.
   ---------------------------------------------------------------------------

   function Render_Positional_Entries
     (Entries : Definition_List; Width : Positive; Indent : Natural := 2; Context : Rendering_Context)
      return Aclida.UTF_8.UTF_8_String
   is
      Result      : Aclida.UTF_8_Storage.Stored_String;
      Count       : constant Natural := Natural (Definition_Vectors.Length (Entries));
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Left_Width  : constant Natural :=
        List_Lay.Measure_Definition_Width (Entries, Width, Context.Layout.Left_Column_Cap_Percent);
      Right_Start : constant Natural := Indent + Left_Width + Gap;
   begin
      for I in 1 .. Count loop
         declare
            Def_Entry          : constant Definition_Entry := Definition_Vectors.Element (Entries, I);
            Left_W             : constant Natural := Aclida.Style.Visible_Width ((Left_Column_Of (Def_Entry)));
            Left_Styled        : constant Aclida.UTF_8.UTF_8_String :=
              Style_Placeholder_Token (Left_Column_Of (Def_Entry), Context);
            Deprecated_Text    : constant Aclida.UTF_8.UTF_8_String :=
              Deprecated_Annotation_Text (Def_Entry.Annotations, Context);
            Joined_Annotations : constant Aclida.UTF_8.UTF_8_String :=
              Join_Non_Deprecated_Annotations (Def_Entry.Annotations, Context);
            Right_Text         : Aclida.UTF_8.UTF_8_String := Right_Column_Of (Def_Entry);
         begin
            if not Def_Entry.Is_Hidden then
               if Deprecated_Text'Length > 0 then
                  if Right_Text'Length = 0 then
                     Right_Text := Deprecated_Text;
                  else
                     Right_Text := Deprecated_Text & ("  ") & Right_Text;
                  end if;
               end if;

               Append_Row
                 (Result, Indent, Left_Styled, Left_W, Left_Width, Width, Right_Text, Joined_Annotations, Context);

               --  Detailed per-value allowed-values block (FUNC-CE-002).
               Aclida.UTF_8_Storage.Append
                 (Result, Detailed_Allowed_Block (Def_Entry.Annotations, Right_Start, Context));
            end if;
         end;
      end loop;

      return Aclida.UTF_8_Storage.Value (Result);
   end Render_Positional_Entries;

   ---------------------------------------------------------------------------
   --  Internal: render one section to the accumulator.
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Append_Default_Section
     (Acc          : in out Aclida.UTF_8_Storage.Stored_String;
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
            if Aclida.UTF_8_Storage.Length (Sec.Title) > 0 then
               Aclida.UTF_8_Storage.Append
                 (Acc,
                  Aclida.Style.Render (Context.Styles.Section_Header, Aclida.UTF_8_Storage.Value (Sec.Title), Caps));
               Aclida.UTF_8_Storage.Append (Acc, LF_S);
            end if;
            if Sec.Content.Wrap_On_Render then
               --  Frontière U5c : Lay travaille en UTF-8.
               Aclida.UTF_8_Storage.Append (Acc, Lay.Wrap_Lines (Aclida.UTF_8_Storage.Value (Sec.Content.Text), Width));
            else
               Aclida.UTF_8_Storage.Append (Acc, Aclida.UTF_8_Storage.Value (Sec.Content.Text));
            end if;
            Aclida.UTF_8_Storage.Append (Acc, LF_S);
            Aclida.UTF_8_Storage.Append (Acc, LF_S);

         when Content_Definition_List =>
            if Aclida.UTF_8_Storage.Length (Sec.Title) > 0 then
               Aclida.UTF_8_Storage.Append
                 (Acc,
                  Aclida.Style.Render (Context.Styles.Section_Header, Aclida.UTF_8_Storage.Value (Sec.Title), Caps));
               Aclida.UTF_8_Storage.Append (Acc, LF_S);
            end if;
            if Sec.Kind = Section_Positional_Arguments then
               Aclida.UTF_8_Storage.Append
                 (Acc, Render_Positional_Entries (Sec.Content.Entries, Width, Context => Context));
            else
               Aclida.UTF_8_Storage.Append
                 (Acc, Render_Entries_With_Annotations (Sec.Content.Entries, Width, Context => Context));
            end if;
            Aclida.UTF_8_Storage.Append (Acc, LF_S);

         when Content_Group_List      =>
            if Aclida.UTF_8_Storage.Length (Sec.Title) > 0 then
               Aclida.UTF_8_Storage.Append
                 (Acc,
                  Aclida.Style.Render (Context.Styles.Section_Header, Aclida.UTF_8_Storage.Value (Sec.Title), Caps));
               Aclida.UTF_8_Storage.Append (Acc, LF_S);
            end if;
            declare
               G_Count : constant Natural := Natural (Group_Vectors.Length (Sec.Content.Groups));
            begin
               for GI in 1 .. G_Count loop
                  declare
                     Grp          : constant not null access constant Section_Group :=
                       Group_Vectors.Constant_Reference (Sec.Content.Groups, GI); --  a reference: no group copy
                     E_Count      : constant Natural := Natural (Definition_Vectors.Length (Grp.Entries));
                     Has_Title    : constant Boolean := Aclida.UTF_8_Storage.Length (Grp.Title) > 0;
                     Has_Desc     : constant Boolean := Aclida.UTF_8_Storage.Length (Grp.Description) > 0;
                     --  Entries inside a titled (named-category) group are
                     --  indented one extra level so the visual hierarchy
                     --  "section > category > entry" is obvious. Uncategorised
                     --  groups stay at the section-level indent.
                     Entry_Indent : constant Natural :=
                       (if Has_Title then Context.Layout.Indent * 2 else Context.Layout.Indent);
                  begin
                     if Has_Title then
                        Aclida.UTF_8_Storage.Append (Acc, Spaces (Context.Layout.Indent));
                        Aclida.UTF_8_Storage.Append
                          (Acc,
                           Aclida.Style.Render
                             (Context.Styles.Section_Header, Aclida.UTF_8_Storage.Value (Grp.Title), Caps));
                        Aclida.UTF_8_Storage.Append (Acc, LF_S);
                     end if;

                     if Has_Desc then
                        --  Frontière U5c : Lay travaille en UTF-8.
                        Aclida.UTF_8_Storage.Append
                          (Acc,
                           Lay.Word_Wrap
                             (Aclida.UTF_8_Storage.Value (Grp.Description), Width, Indent => Context.Layout.Indent));
                        Aclida.UTF_8_Storage.Append (Acc, LF_S);
                     end if;

                     if Has_Title and then Has_Desc then
                        Aclida.UTF_8_Storage.Append (Acc, LF_S);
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
                                 Aclida.UTF_8_Storage.Append
                                   (Acc,
                                    Render_Canonical_Entries (Grp.Entries, Width, Entry_Indent, Options_Left, Context));
                              else
                                 Aclida.UTF_8_Storage.Append
                                   (Acc, Render_Configured_Entries (Grp.Entries, Config, Width, Entry_Indent, Context));
                              end if;
                           end;
                        elsif Sec.Kind = Section_Subcommands then
                           Aclida.UTF_8_Storage.Append
                             (Acc, Render_Subcommand_Entries (Grp.Entries, Width, Entry_Indent, Context));
                        elsif Sec.Kind = Section_Environment_Variables then
                           Aclida.UTF_8_Storage.Append
                             (Acc,
                              Render_Subcommand_Entries
                                (Grp.Entries, Width, Entry_Indent, Context, Env_Section => True));
                        else
                           Aclida.UTF_8_Storage.Append
                             (Acc, Render_Entries_With_Annotations (Grp.Entries, Width, Entry_Indent, Context));
                        end if;
                     end if;

                     if GI < G_Count then
                        Aclida.UTF_8_Storage.Append (Acc, LF_S);
                     end if;
                  end;
               end loop;
            end;
            Aclida.UTF_8_Storage.Append (Acc, LF_S);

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
      return Aclida.UTF_8.UTF_8_String
   is
      Context      : constant Rendering_Context := Context_Of (Doc);
      Acc          : Aclida.UTF_8_Storage.Stored_String;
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
                     Aclida.UTF_8_Storage.Append
                       (Acc, Aclida.Terminal.Render_To_Text (B, Caps, Term.Resolve_Background_Mode (B, Caps)));
                  end;
               else
                  Append_Default_Section (Acc, Sec, Doc.IR.Width, Root, Options_Left, Context);
               end if;
            end if;
         end;
      end loop;
      return Aclida.UTF_8_Storage.Value (Acc);
   end Render;

   ---------------------------------------------------------------------------
   --  Render (no overrides — uses default layout for every section)
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Render (Doc : Aclida.CLI.Help.Help_Document) return Aclida.UTF_8.UTF_8_String is
      Context      : constant Rendering_Context := Context_Of (Doc);
      Acc          : Aclida.UTF_8_Storage.Stored_String;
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
      return Aclida.UTF_8_Storage.Value (Acc);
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
      Acc     : Aclida.UTF_8_Storage.Stored_String;
      Sec     : constant not null access constant Help_Section :=
        Section_Vectors.Constant_Reference (Doc.IR.Sections, Section);
   begin
      Append_Default_Section (Acc, Sec, Doc.IR.Width, null, Shared_Options_Left_Width (Doc, Context), Context);
      return Aclida.Terminal.Plain (Aclida.Style.Strip_Ansi (Aclida.UTF_8_Storage.Value (Acc)));
   end Render_Section;

end Aclida.CLI.Help.Renderer;
