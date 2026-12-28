-------------------------------------------------------------------------------
--  Aclida.CLI.Help.List_Layout - Private Definition-List Layout (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @relation(FUNC-HELP-001)
--  @relation(FUNC-HELP-005)
--  @relation(FUNC-HELP-006)
--  @relation(FUNC-HELP-007)
--  @relation(FUNC-HELP-008)

--  The definition-list primitives (Measure_Definition_Width,
--  Render_Definition_List) and the annotation helpers only they use moved
--  here from Aclida.CLI.Help.Layout by the help extension contract v2
--  (ADR-0036, design-gate answer A2, llr_12_help.28).  Aclida.CLI.Help.Layout
--  keeps the public UTF-8 wrapping primitives (Percent_Of, Word_Wrap,
--  Hanging_Wrap, Wrap_Lines, Pad_Right).  The code is moved verbatim:
--  llr_12_help.4-.7 .14-.16 .20 behaviour is unchanged.
--
--  UTF-8 text end-to-end (ADR-0045, utf8-u5d P1b).  The definition-list
--  fields of Aclida.CLI.Help (Entry_Texts columns, Annotation_Texts text) are
--  private UTF-8 Stored_String values (ADR-0045 A9), written by their
--  constructors and read through Left_Column_Of, Right_Column_Of, Text_Of and
--  Env_Name_Of, which return UTF_8_String; no string-type conversion happens
--  here.  Annotations accumulate in Aclida.UTF_8_Storage.Stored_String
--  (a UTF_8_String variable cannot grow: its bounds are fixed by its initial
--  value).  Cuts happen only at ASCII characters, so every slice is
--  well-formed UTF-8.
--
--  The body is SPARK_Mode => On so that Measure_Definition_Width is proved
--  (absence of run-time errors and its Post); the styled rendering helpers
--  and Render_Definition_List, which reach the termicap capability cache and
--  the style background-detection cache, are SPARK_Mode => Off islands
--  (KI-039).

with Ada.Strings.Fixed;
with Aclida.CLI.Arguments;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.Style;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;
with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Storage;
with Termicap.Capabilities;

package body Aclida.CLI.Help.List_Layout
  with SPARK_Mode
is

   package Lay renames Aclida.CLI.Help.Layout;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Store renames Aclida.UTF_8_Storage;

   subtype UTF8_Text is Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Module-level constants
   ---------------------------------------------------------------------------

   LF_S : constant UTF8_Text := [ASCII.LF];

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Count ASCII spaces, as UTF-8 text.
   function Spaces (Count : Natural) return UTF8_Text is
   begin
      return [1 .. Count => ' '];
   end Spaces;

   --  The concatenation of two well-formed texts is well formed: the join lemma on lengths that fit the bounds
   --  of Quote.
   procedure Lemma_Wrap (Left, Right : Aclida.UTF_8.UTF_8_String)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Left'First = 1 and then Left'Length <= 13 and then Right'Length <= 13,
     Post   => Aclida.UTF_8.Is_Well_Formed (Left & Right)
   is
   begin
      Aclida.UTF_8.Lemma_Concatenation (Left, Right);
   end Lemma_Wrap;

   --  The code point C quoted between apostrophes: ' & its UTF-8 & '.
   --  Pure (no translation), so it stays in the SPARK On part of the body.
   --  The encoding of a scalar value is well-formed, so To_Well_Formed returns it unchanged.
   function Quote (C : Wide_Wide_Character) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Wide_Wide_Character'Pos (C) <= 16#10_FFFF#,
     Post   => Quote'Result (Quote'Result'First) = ''' and then Quote'Result (Quote'Result'Last) = '''
   is
      Raw     : constant String := Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (C));
      pragma Assert (Raw'Length <= 4);
      Encoded : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8.Substitution.To_Well_Formed (Raw);
      Mark    : constant Aclida.UTF_8.UTF_8_String := "'";
   begin
      Lemma_Wrap (Mark, Encoded);
      declare
         Opened : constant Aclida.UTF_8.UTF_8_String := Mark & Encoded;
      begin
         Lemma_Wrap (Opened, Mark);
         return Opened & Mark;
      end;
   end Quote;

   --  Append an annotation line to Buf, indented by Indent spaces and
   --  terminated by an LF code point.
   procedure Append_Annotation_Line (Buf : in out Store.Stored_String; Indent : Natural; Text : UTF8_Text)
   with SPARK_Mode => Off
   is
   begin
      Store.Append (Buf, Spaces (Indent) & Text & LF_S);
   end Append_Annotation_Line;

   --  Render the Allowed_Values annotation body. Two shapes are accepted:
   --    "[A .. B]"   -- numeric range, A and B styled as Num
   --    "a, b/c, d"  -- comma- and slash-separated values, each chunk
   --                   styled as Num if it begins with a digit/+/-,
   --                   otherwise as Str_S. Separators get the Dim style.
   procedure Render_Allowed_Values
     (Buf : in out Store.Stored_String; Ann_Indent : Natural; Text : UTF8_Text; Context : Rendering_Context)
   with SPARK_Mode => Off
   is
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Dim   : constant Aclida.Style.Style_Type := Context.Styles.Allowed_Annotation;
      Num   : constant Aclida.Style.Style_Type := Context.Styles.Number_Value;
      Str_S : constant Aclida.Style.Style_Type := Context.Styles.String_Value;

      Text_Len : constant Natural := Text'Length;

      --  Position of the first Pattern in Source at or after From, 0 if none.
      --  The slice Source (From .. Source'Last) is null when From is past the
      --  end, and Index then returns 0.
      function Index_From (Source : UTF8_Text; Pattern : UTF8_Text; From : Positive) return Natural is
      begin
         return Ada.Strings.Fixed.Index (Source (From .. Source'Last), Pattern);
      end Index_From;

      --  Style classification for a value fragment: numeric-looking
      --  fragments (start with a digit / '+' / '-') use Num, everything
      --  else uses Str_S.
      function Style_For (Fragment : UTF8_Text) return Aclida.Style.Style_Type is
      begin
         if Fragment'Length = 0 then
            return Str_S;
         end if;
         declare
            First : constant Character := Fragment (Fragment'First);
         begin
            if First in '0' .. '9' or else First = '-' or else First = '+' then
               return Num;
            else
               return Str_S;
            end if;
         end;
      end Style_For;
   begin
      --  Range detection: "[A .. B]" with at least one char on each side
      --  of the separator and the opening / closing brackets present.
      if Text_Len >= 7 and then Text (Text'First) = '[' and then Text (Text'Last) = ']' then
         declare
            Inner  : constant UTF8_Text := Text (Text'First + 1 .. Text'Last - 1);
            DD_Pos : constant Natural := Index_From (Inner, " .. ", Inner'First);
         begin
            if DD_Pos > 0 then
               Append_Annotation_Line
                 (Buf,
                  Ann_Indent,
                  "Allowed: "
                  & Aclida.Style.Render (Dim, "[", Caps)
                  & Aclida.Style.Render (Num, Inner (Inner'First .. DD_Pos - 1), Caps)
                  & Aclida.Style.Render (Dim, " .. ", Caps)
                  & Aclida.Style.Render (Num, Inner (DD_Pos + 4 .. Inner'Last), Caps)
                  & Aclida.Style.Render (Dim, "]", Caps));
               return;
            end if;
         end;
      end if;

      --  Non-range path: tokenise on "," (followed by space) and "/".
      declare
         Pos    : Positive := Text'First;
         Styled : Store.Stored_String;
      begin
         while Pos <= Text'Last loop
            declare
               Comma_Pos : constant Natural := Index_From (Text, ", ", Pos);
               Slash_Pos : constant Natural := Index_From (Text, "/", Pos);
               Next      : Natural := 0;
               Sep_Len   : Natural := 0;
            begin
               if Comma_Pos > 0 and then (Slash_Pos = 0 or else Comma_Pos <= Slash_Pos) then
                  Next := Comma_Pos;
                  Sep_Len := 2;
               elsif Slash_Pos > 0 then
                  Next := Slash_Pos;
                  Sep_Len := 1;
               end if;

               if Next = 0 then
                  declare
                     Frag : constant UTF8_Text := Text (Pos .. Text'Last);
                  begin
                     Store.Append (Styled, Aclida.Style.Render (Style_For (Frag), Frag, Caps));
                  end;
                  Pos := Text'Last + 1;
               else
                  if Next > Pos then
                     declare
                        Frag : constant UTF8_Text := Text (Pos .. Next - 1);
                     begin
                        Store.Append (Styled, Aclida.Style.Render (Style_For (Frag), Frag, Caps));
                     end;
                  end if;
                  declare
                     Sep : constant UTF8_Text := Text (Next .. Next + Sep_Len - 1);
                  begin
                     Store.Append (Styled, Aclida.Style.Render (Dim, Sep, Caps));
                  end;
                  Pos := Next + Sep_Len;
               end if;
            end;
         end loop;

         Append_Annotation_Line (Buf, Ann_Indent, "Allowed: " & Store.Value (Styled));
      end;
   end Render_Allowed_Values;

   --  Render the aligned per-value "Allowed:" block for a detailed annotation
   --  (constrained enumerations with registered value descriptions). Mirrors
   --  the legacy Render_Allowed_Block layout: an "Allowed:" header line, then
   --  one line per value whose label is padded to the longest label plus a
   --  three-space gutter, followed by the description. Labels use the
   --  Placeholder style; descriptions use the Allowed_Annotation style. One
   --  line per value; descriptions are not re-wrapped.
   --  @relation(FUNC-CE-002)
   procedure Render_Allowed_Detailed
     (Buf        : in out Store.Stored_String;
      Ann_Indent : Natural;
      Details    : Aclida.CLI.Arguments.Allowed_Value_Details;
      Context    : Rendering_Context)
   with SPARK_Mode => Off
   is
      package AVD renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
      Count     : constant Natural := Natural (AVD.Length (Details));
      Label_Col : Natural := 0;
   begin
      if Count = 0 then
         return;
      end if;

      --  §4.6.E: detailed-block header is a published literal (ctxt
      --  "annotation"); identity returns it unchanged.
      Append_Annotation_Line
        (Buf,
         Ann_Indent,
         Aclida.Style.Render (Context.Styles.Allowed_Annotation, I18n_Calls.Tr ("Allowed:", "annotation"), Caps));

      --  §4.6.J: labels/descriptions are application-owned text (ctxt
      --  "app-text"); the gutter is measured over the (translated) labels,
      --  mirroring Help.Renderer.Render_Detailed_Block.
      for I in 1 .. Count loop
         declare
            Detail  : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Details, I);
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
            Detail    : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Details, I);
            Label     : constant UTF8_Text := I18n_Calls.Tr (Aclida.CLI.Arguments.Label_Of (Detail), "app-text");
            Desc      : constant UTF8_Text := I18n_Calls.Tr (Aclida.CLI.Arguments.Description_Of (Detail), "app-text");
            Lbl_Len   : constant Natural := Aclida.Style.Visible_Width (Label);
            Desc_Part : constant UTF8_Text :=
              (if Desc'Length > 0
               then
                 Spaces (Label_Col - Lbl_Len + 3) & Aclida.Style.Render (Context.Styles.Allowed_Annotation, Desc, Caps)
               else "");
            Line      : constant UTF8_Text := Aclida.Style.Render (Context.Styles.Placeholder, Label, Caps) & Desc_Part;
         begin
            Append_Annotation_Line (Buf, Ann_Indent + 2, Line);
         end;
      end loop;
   end Render_Allowed_Detailed;

   --  Dispatch on Annotation_Kind. Field values of the Help types are
   --  converted to UTF-8 at the point of use; capability-aware styling
   --  delegates to Aclida.Style.Render.
   procedure Render_Annotation
     (Buf        : in out Store.Stored_String;
      Ann_Indent : Natural;
      Ann        : Aclida.CLI.Help.Annotation;
      Context    : Rendering_Context)
   with SPARK_Mode => Off
   is
   begin
      case Ann.Kind is
         when Aclida.CLI.Help.Annot_Default_Value           =>
            Append_Annotation_Line (Buf, Ann_Indent, "[default: " & Text_Of (Ann) & "]");

         when Aclida.CLI.Help.Annot_Arity                   =>
            Append_Annotation_Line (Buf, Ann_Indent, Text_Of (Ann));

         when Aclida.CLI.Help.Annot_Repeatable              =>
            --  msgid "(repeatable)", ctxt "annotation" @relation(FUNC-HELP-015)
            Append_Annotation_Line (Buf, Ann_Indent, I18n_Calls.Tr (Text_Of (Ann), "annotation"));

         when Aclida.CLI.Help.Annot_Delimiters              =>
            --  "(values separated by ',', ';' or ':')": each declared
            --  delimiter quoted, joined through the "{0}, {1}" / "{0} or {1}"
            --  msgids, wrapped in the translated "values separated by {0}"
            --  (ctxt "annotation"); the parentheses stay outside the catalogue
            --  (FUNC-HELP-021, tech spec §4.13).  Code-point based: the code
            --  points are the Decode_Run of the UTF-8 delimiters.
            --  @relation(FUNC-HELP-021)
            declare
               Wide   : constant Wide_Wide_String := Aclida.UTF_8.Case_Mapping.Decode_Run (Text_Of (Ann));
               Joined : Aclida.UTF_8_Storage.Stored_String;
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
               Append_Annotation_Line
                 (Buf,
                  Ann_Indent,
                  "("
                  & I18n_Calls.Tr_Template
                      (Msgid   => "values separated by {0}",
                       Ctxt    => "annotation",
                       Params  => [1 => I18n_Calls.To_Param (Aclida.UTF_8_Storage.Value (Joined))],
                       Default => "values separated by " & Aclida.UTF_8_Storage.Value (Joined))
                  & ")");
            end;

         when Aclida.CLI.Help.Annot_Allowed_Values          =>
            Render_Allowed_Values (Buf, Ann_Indent, Text_Of (Ann), Context);

         when Aclida.CLI.Help.Annot_Allowed_Values_Detailed =>
            Render_Allowed_Detailed (Buf, Ann_Indent, Ann.Details, Context);

         when Aclida.CLI.Help.Annot_Env                     =>
            if Ann.Hide_Name then
               --  Suppress env name in Environment_Variables section
               --  (already shown in the left column).
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  Append_Annotation_Line (Buf, Ann_Indent, "[sensitive, empty value accepted]");
               elsif Ann.Is_Sensitive then
                  Append_Annotation_Line (Buf, Ann_Indent, "[sensitive]");
               elsif Ann.Allow_Empty then
                  Append_Annotation_Line (Buf, Ann_Indent, "[empty value accepted]");
               end if;
            else
               declare
                  Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
                  Attrs : constant UTF8_Text :=
                    (if Ann.Is_Sensitive then ", sensitive" else "")
                    & (if Ann.Allow_Empty then ", empty value accepted" else "");
               begin
                  Append_Annotation_Line
                    (Buf,
                     Ann_Indent,
                     "[env: " & Aclida.Style.Render (Context.Styles.Literal, Env_Name_Of (Ann), Caps) & Attrs & "]");
               end;
            end if;

         when Aclida.CLI.Help.Annot_Deprecated              =>
            declare
               Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Context.Caps;
               Text  : constant UTF8_Text := Text_Of (Ann);
               Label : constant UTF8_Text := "DEPRECATED";
               Inner : constant UTF8_Text := (if Text'Length > 0 then Label & ": " & Text else Label);
            begin
               Append_Annotation_Line
                 (Buf, Ann_Indent, "(" & Aclida.Style.Render (Context.Styles.Deprecated_Annotation, Inner, Caps) & ")");
            end;

         when Aclida.CLI.Help.Annot_Sensitive               =>
            Append_Annotation_Line (Buf, Ann_Indent, "[sensitive]");
      end case;
   end Render_Annotation;

   ---------------------------------------------------------------------------
   --  Measure_Definition_Width
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Measure_Definition_Width
     (Entries : Aclida.CLI.Help.Definition_List; Width : Positive; Cap_Percent : Help_Cap_Percent) return Natural
   is
      Max_Left : Natural := 0;
      Cap      : constant Natural := Lay.Percent_Of (Width, Cap_Percent);
      Count    : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         declare
            E   : constant Aclida.CLI.Help.Definition_Entry := Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Len : constant Natural := Aclida.Style.Visible_Width (Left_Column_Of (E));
         begin
            if not E.Is_Hidden and then Len > Max_Left then
               Max_Left := Len;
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
   end Measure_Definition_Width;

   ---------------------------------------------------------------------------
   --  Render_Definition_List
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Render_Definition_List
     (Entries     : Aclida.CLI.Help.Definition_List;
      Left_Width  : Natural;
      Total_Width : Positive;
      Context     : Rendering_Context;
      Indent      : Natural) return UTF8_Text
   with SPARK_Mode => Off
   is
      Result : Store.Stored_String;
      Count  : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));

      --  The gap between left and right columns.
      Gap         : constant Natural := Context.Layout.Column_Gap;
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Indent_S    : constant UTF8_Text := Spaces (Indent);
   begin
      for I in 1 .. Count loop
         declare
            E      : constant Aclida.CLI.Help.Definition_Entry :=
              Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Left   : constant UTF8_Text := Left_Column_Of (E);
            Right  : constant UTF8_Text := Right_Column_Of (E);
            Left_W : constant Natural := Aclida.Style.Visible_Width (Left);
            Desc_S : constant UTF8_Text := Lay.Hanging_Wrap (Right, Total_Width, Right_Start);
         begin
            if not E.Is_Hidden then
               Store.Append (Result, Indent_S);

               if Left_W <= Left_Width then
                  --  Pad left column to Left_Width display columns, then Gap.
                  Store.Append (Result, Left & Spaces (Left_Width - Left_W + Gap) & Desc_S & LF_S);
               else
                  --  Left column overflows: put it on its own line, then
                  --  the right column indented by Indent + Left_Width + Gap.
                  Store.Append (Result, Left & LF_S & Spaces (Right_Start) & Desc_S & LF_S);
               end if;

               --  Render annotations.
               declare
                  Ann_Count  : constant Natural := Natural (Aclida.CLI.Help.Annotation_Vectors.Length (E.Annotations));
                  Ann_Indent : constant Natural := Indent + Left_Width + Gap;
               begin
                  for J in 1 .. Ann_Count loop
                     declare
                        Ann : constant Aclida.CLI.Help.Annotation :=
                          Aclida.CLI.Help.Annotation_Vectors.Element (E.Annotations, J);
                     begin
                        Render_Annotation (Result, Ann_Indent, Ann, Context);
                     end;
                  end loop;
               end;
            end if;
         end;
      end loop;

      return Store.Value (Result);
   end Render_Definition_List;

end Aclida.CLI.Help.List_Layout;
