-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @relation(FUNC-HELP-001)
--  @relation(FUNC-HELP-005)
--  @relation(FUNC-HELP-006)
--  @relation(FUNC-HELP-007)
--  @relation(FUNC-HELP-008)

--  T7 migration (ADR-0006, ADR-0019):
--  This body operates on String_Type end-to-end. It no longer round-trips
--  user-facing content through To_Latin_1, which previously corrupted
--  non-Latin-1 codepoints under the wide_string / wide_wide_string /
--  uxstring anystrings backends. Width tracking uses
--  Aclida.Style.Visible_Width: terminal display columns, ANSI escapes
--  ignored, wide characters counted by umwi (FUNC-HELP-016, KI-020).

with Aclida.CLI.I18n.Call_Sites;
with Aclida.Defaults;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help.Layout
  with SPARK_Mode => Off
is

   --  I18N-LOCALIZATION (§4.6.E coordination): only the detailed
   --  allowed-values block is composed HERE on the live renderer path
   --  (Render_Entries_With_Annotations keeps Annot_Allowed_Values_Detailed
   --  annotations and delegates the list to Render_Definition_List) —
   --  those bytes are routed below (ctxt "annotation" header, "app-text"
   --  labels/descriptions, mirroring Help.Renderer).  All other envelope
   --  compositions in this body ([default: …], [env: …], [sensitive…],
   --  ", sensitive", ", empty value accepted", deprecation) are DEAD on
   --  the live path: the renderer pre-translates envelope fragments
   --  (§4.6.E) and drops inline annotations before delegating, so routing
   --  them here would never be consulted (and must not be, to avoid a
   --  double-translation hazard if a future caller passes raw
   --  annotations).
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Module-level constants
   ---------------------------------------------------------------------------

   --  ASCII-range Character_Type constants. Character literals are safe
   --  across all anystrings backends thanks to Ada literal resolution.
   --  ASCII.LF is Standard.Character, so we convert via 'Val ('Pos (...))
   --  to obtain the matching Character_Type code point.
   Space_CT : constant Character_Type := ' ';
   LF_CT    : constant Character_Type := Character_Type'Val (Character'Pos (ASCII.LF));
   LF_S     : constant String_Type := From_Character (LF_CT);

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Build a String_Type of Count ASCII spaces using anystrings.Head,
   --  which "truncates or right-pads Source to exactly Count characters".
   --  With an empty source it degenerates to producing Count Pad chars.
   function Spaces (Count : Natural) return String_Type
   is (Head (Empty_String, Count, Space_CT));

   --  Append an annotation line to Buf, indented by Indent spaces and
   --  terminated by an LF code point. No Latin-1 round-trip: the input
   --  Text flows through unmodified.
   procedure Append_Annotation_Line (Buf : in out String_Type; Indent : Natural; Text : String_Type) is
   begin
      Buf := Buf & Spaces (Indent) & Text & LF_S;
   end Append_Annotation_Line;

   --  Render the Allowed_Values annotation body. Two shapes are accepted:
   --    "[A .. B]"   -- numeric range, A and B styled as Num
   --    "a, b/c, d"  -- comma- and slash-separated values, each chunk
   --                   styled as Num if it begins with a digit/+/-,
   --                   otherwise as Str_S. Separators get the Dim style.
   --  All scanning is done on String_Type via Index_From + Slice; no
   --  Latin-1 byte-buffer pass.
   procedure Render_Allowed_Values (Buf : in out String_Type; Ann_Indent : Natural; Text : String_Type) is
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Dim   : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.Allowed_Annotation;
      Num   : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.Number_Value;
      Str_S : constant Aclida.Style.Style_Type := Aclida.Defaults.Help_Styles.String_Value;

      Text_Len : constant Natural := Length (Text);

      --  Style classification for a value fragment: numeric-looking
      --  fragments (start with a digit / '+' / '-') use Num, everything
      --  else uses Str_S. Re-implements the original byte-level
      --  Looks_Like_Number test using Is_Digit on the first code point
      --  per the T7 prompt's "MUST NOT" guidance.
      function Style_For (Fragment : String_Type) return Aclida.Style.Style_Type is
      begin
         if Length (Fragment) = 0 then
            return Str_S;
         end if;
         declare
            First : constant Character_Type := Element (Fragment, 1);
         begin
            if Is_Digit (First) or else First = '-' or else First = '+' then
               return Num;
            else
               return Str_S;
            end if;
         end;
      end Style_For;
   begin
      --  Range detection: "[A .. B]" with at least one char on each side
      --  of the separator and the opening / closing brackets present.
      if Text_Len >= 7 and then Element (Text, 1) = '[' and then Element (Text, Text_Len) = ']' then
         declare
            Inner     : constant String_Type := Slice (Text, 2, Text_Len - 1);
            Inner_Len : constant Natural := Length (Inner);
            DD_Pos    : constant Natural := Index_From (Inner, To_String_Type (" .. "), 1);
         begin
            if DD_Pos > 0 then
               Append_Annotation_Line
                 (Buf,
                  Ann_Indent,
                  To_String_Type ("Allowed: ")
                  & Aclida.Style.Render (Dim, To_String_Type ("["), Caps)
                  & Aclida.Style.Render (Num, Slice (Inner, 1, DD_Pos - 1), Caps)
                  & Aclida.Style.Render (Dim, To_String_Type (" .. "), Caps)
                  & Aclida.Style.Render (Num, Slice (Inner, DD_Pos + 4, Inner_Len), Caps)
                  & Aclida.Style.Render (Dim, To_String_Type ("]"), Caps));
               return;
            end if;
         end;
      end if;

      --  Non-range path: tokenise on "," (followed by space) and "/".
      declare
         Pos    : Positive := 1;
         Styled : String_Type := Empty_String;
      begin
         while Pos <= Text_Len loop
            declare
               Comma_Pos : constant Natural := Index_From (Text, To_String_Type (", "), Pos);
               Slash_Pos : constant Natural := Index_From (Text, To_String_Type ("/"), Pos);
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
                     Frag : constant String_Type := Slice (Text, Pos, Text_Len);
                  begin
                     Styled := Styled & Aclida.Style.Render (Style_For (Frag), Frag, Caps);
                  end;
                  Pos := Text_Len + 1;
               else
                  if Next > Pos then
                     declare
                        Frag : constant String_Type := Slice (Text, Pos, Next - 1);
                     begin
                        Styled := Styled & Aclida.Style.Render (Style_For (Frag), Frag, Caps);
                     end;
                  end if;
                  declare
                     Sep : constant String_Type := Slice (Text, Next, Next + Sep_Len - 1);
                  begin
                     Styled := Styled & Aclida.Style.Render (Dim, Sep, Caps);
                  end;
                  Pos := Next + Sep_Len;
               end if;
            end;
         end loop;

         Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("Allowed: ") & Styled);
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
     (Buf : in out String_Type; Ann_Indent : Natural; Details : Aclida.CLI.Arguments.Allowed_Value_Details)
   is
      package AVD renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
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
         Aclida.Style.Render
           (Aclida.Defaults.Help_Styles.Allowed_Annotation,
            I18n_Calls.Tr (To_String_Type ("Allowed:"), "annotation"),
            Caps));

      --  §4.6.J: labels/descriptions are application-owned text (ctxt
      --  "app-text"); the gutter is measured over the (translated) labels,
      --  mirroring Help.Renderer.Render_Detailed_Block.
      for I in 1 .. Count loop
         declare
            Detail  : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Details, I);
            Lbl_Len : constant Natural := Aclida.Style.Visible_Width (I18n_Calls.Tr (Detail.Label, "app-text"));
         begin
            if Lbl_Len > Label_Col then
               Label_Col := Lbl_Len;
            end if;
         end;
      end loop;

      for I in 1 .. Count loop
         declare
            Detail  : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Details, I);
            Label   : constant String_Type := I18n_Calls.Tr (Detail.Label, "app-text");
            Desc    : constant String_Type := I18n_Calls.Tr (Detail.Description, "app-text");
            Lbl_Len : constant Natural := Aclida.Style.Visible_Width (Label);
            Line    : String_Type := Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, Label, Caps);
         begin
            if Length (Desc) > 0 then
               Line :=
                 Line
                 & Spaces (Label_Col - Lbl_Len + 3)
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Allowed_Annotation, Desc, Caps);
            end if;
            Append_Annotation_Line (Buf, Ann_Indent + 2, Line);
         end;
      end loop;
   end Render_Allowed_Detailed;

   --  "(values separated by ',', ';' or ':')": each declared delimiter
   --  quoted, joined through the "{0}, {1}" / "{0} or {1}" msgids, wrapped
   --  in the translated "values separated by {0}" (ctxt
   --  "annotation"); the parentheses stay outside the catalogue
   --  (FUNC-HELP-021, tech spec §4.13).  Code-point based.
   --  @relation(FUNC-HELP-021)
   function Delimiters_Annotation (Delimiters : String_Type) return String_Type is
      Wide   : constant Wide_Wide_String := To_Wide_Wide_String (Delimiters);
      Joined : String_Type := Empty_String;

      function Quote (C : Wide_Wide_Character) return String_Type
      is (To_String_Type ("'") & From_Wide_Wide_String ([1 => C]) & To_String_Type ("'"));
   begin
      for K in Wide'Range loop
         if K = Wide'First then
            Joined := Quote (Wide (K));
         elsif K < Wide'Last then
            Joined :=
              I18n_Calls.Tr_Template
                (Msgid   => "{0}, {1}",
                 Ctxt    => "annotation",
                 Params  => [1 => Joined, 2 => Quote (Wide (K))],
                 Default => Joined & To_String_Type (", ") & Quote (Wide (K)));
         else
            Joined :=
              I18n_Calls.Tr_Template
                (Msgid   => "{0} or {1}",
                 Ctxt    => "annotation",
                 Params  => [1 => Joined, 2 => Quote (Wide (K))],
                 Default => Joined & To_String_Type (" or ") & Quote (Wide (K)));
         end if;
      end loop;
      return
        To_String_Type ("(")
        & I18n_Calls.Tr_Template
            (Msgid   => "values separated by {0}",
             Ctxt    => "annotation",
             Params  => [1 => Joined],
             Default => To_String_Type ("values separated by ") & Joined)
        & To_String_Type (")");
   end Delimiters_Annotation;

   --  Dispatch on Annotation_Kind. All branches stay in String_Type;
   --  capability-aware styling delegates to Aclida.Style.Render which
   --  itself returns String_Type.
   procedure Render_Annotation (Buf : in out String_Type; Ann_Indent : Natural; Ann : Aclida.CLI.Help.Annotation) is
   begin
      case Ann.Kind is
         when Aclida.CLI.Help.Annot_Default_Value           =>
            Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("[default: ") & Ann.Text & To_String_Type ("]"));

         when Aclida.CLI.Help.Annot_Arity                   =>
            Append_Annotation_Line (Buf, Ann_Indent, Ann.Text);

         when Aclida.CLI.Help.Annot_Repeatable              =>
            --  msgid "(repeatable)", ctxt "annotation" @relation(FUNC-HELP-015)
            Append_Annotation_Line (Buf, Ann_Indent, I18n_Calls.Tr (Ann.Text, "annotation"));

         when Aclida.CLI.Help.Annot_Delimiters              =>
            --  @relation(FUNC-HELP-021)
            Append_Annotation_Line (Buf, Ann_Indent, Delimiters_Annotation (Ann.Text));

         when Aclida.CLI.Help.Annot_Allowed_Values          =>
            Render_Allowed_Values (Buf, Ann_Indent, Ann.Text);

         when Aclida.CLI.Help.Annot_Allowed_Values_Detailed =>
            Render_Allowed_Detailed (Buf, Ann_Indent, Ann.Details);

         when Aclida.CLI.Help.Annot_Env                     =>
            if Ann.Hide_Name then
               --  Suppress env name in Environment_Variables section
               --  (already shown in the left column).
               if Ann.Is_Sensitive and then Ann.Allow_Empty then
                  Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("[sensitive, empty value accepted]"));
               elsif Ann.Is_Sensitive then
                  Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("[sensitive]"));
               elsif Ann.Allow_Empty then
                  Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("[empty value accepted]"));
               end if;
            else
               declare
                  Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
                  Attrs : String_Type := Empty_String;
               begin
                  if Ann.Is_Sensitive then
                     Attrs := Attrs & To_String_Type (", sensitive");
                  end if;
                  if Ann.Allow_Empty then
                     Attrs := Attrs & To_String_Type (", empty value accepted");
                  end if;
                  Append_Annotation_Line
                    (Buf,
                     Ann_Indent,
                     To_String_Type ("[env: ")
                     & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, Ann.Env_Name, Caps)
                     & Attrs
                     & To_String_Type ("]"));
               end;
            end if;

         when Aclida.CLI.Help.Annot_Deprecated              =>
            declare
               Caps  : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
               Label : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
               Inner : constant String_Type :=
                 (if Length (Ann.Text) > 0 then Label & To_String_Type (": ") & Ann.Text else Label);
            begin
               Append_Annotation_Line
                 (Buf,
                  Ann_Indent,
                  To_String_Type ("(")
                  & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
                  & To_String_Type (")"));
            end;

         when Aclida.CLI.Help.Annot_Sensitive               =>
            Append_Annotation_Line (Buf, Ann_Indent, To_String_Type ("[sensitive]"));
      end case;
   end Render_Annotation;

   ---------------------------------------------------------------------------
   --  Pad_Right
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Right-pad Text with spaces to exactly Width code points. Delegates
   --  to anystrings.Head, which both pads (when the source is shorter)
   --  and truncates (defensively, if the precondition is violated) to
   --  exactly Count characters. Postcondition Length (Result) = Width
   --  is therefore preserved structurally.
   function Pad_Right (Text : String_Type; Width : Positive) return String_Type
   is (Head (Text, Width, Space_CT));

   ---------------------------------------------------------------------------
   --  Measure_Definition_Width
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Percent_Of (Width : Positive; Percent : Natural) return Natural
   is (Width / 100 * Percent + Width mod 100 * Percent / 100);

   function Measure_Definition_Width (Entries : Aclida.CLI.Help.Definition_List; Width : Positive) return Natural is
      Max_Left : Natural := 0;
      Cap      : constant Natural := Percent_Of (Width, 40);
      Count    : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         declare
            E   : constant Aclida.CLI.Help.Definition_Entry := Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Len : constant Natural := Aclida.Style.Visible_Width (E.Left_Column);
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
   --  Word_Wrap
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Code-point aware word-wrapping. Breaks lines at ASCII space or LF,
   --  preserves embedded LFs as hard breaks, and uses Display_Width for
   --  width tracking so the v1 -> v2 width metric upgrade in
   --  Aclida.Terminal is transparent to this code path. No Latin-1
   --  round-trip: input and output flow as String_Type end-to-end.
   function Word_Wrap (Text : String_Type; Width : Positive; Indent : Natural := 0) return String_Type is
      Text_Len        : constant Natural := Length (Text);
      Indent_S        : constant String_Type := Spaces (Indent);
      Space_S         : constant String_Type := From_Character (Space_CT);
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);

      Result      : String_Type := Empty_String;
      Line_Length : Natural := 0;
      Word_Start  : Positive := 1;
      In_Word     : Boolean := False;
   begin
      if Text_Len = 0 then
         return Empty_String;
      end if;

      for I in 1 .. Text_Len loop
         declare
            C : constant Character_Type := Element (Text, I);
         begin
            if C = Space_CT or else C = LF_CT then
               if In_Word then
                  declare
                     Word     : constant String_Type := Slice (Text, Word_Start, I - 1);
                     Word_Len : constant Natural := Aclida.Style.Visible_Width (Word);
                  begin
                     if Line_Length = 0 then
                        Result := Result & Indent_S & Word;
                        Line_Length := Word_Len;
                     elsif Line_Length + 1 + Word_Len <= Effective_Width then
                        Result := Result & Space_S & Word;
                        Line_Length := Line_Length + 1 + Word_Len;
                     else
                        --  Break before this word.
                        Result := Result & LF_S & Indent_S & Word;
                        Line_Length := Word_Len;
                     end if;
                  end;
                  In_Word := False;
               end if;
               if C = LF_CT then
                  Result := Result & LF_S;
                  Line_Length := 0;
               end if;
            else
               if not In_Word then
                  Word_Start := I;
                  In_Word := True;
               end if;
            end if;
         end;
      end loop;

      --  Flush trailing word (if the text did not end on whitespace).
      if In_Word then
         declare
            Word     : constant String_Type := Slice (Text, Word_Start, Text_Len);
            Word_Len : constant Natural := Aclida.Style.Visible_Width (Word);
         begin
            if Line_Length = 0 then
               Result := Result & Indent_S & Word;
            elsif Line_Length + 1 + Word_Len <= Effective_Width then
               Result := Result & Space_S & Word;
            else
               Result := Result & LF_S & Indent_S & Word;
            end if;
         end;
      end if;

      return Result;
   end Word_Wrap;

   ---------------------------------------------------------------------------
   --  Hanging_Wrap
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Hanging_Wrap (Text : String_Type; Width : Positive; Indent : Natural) return String_Type is
      Wrapped  : constant String_Type := Word_Wrap (Text, (if Indent < Width then Width - Indent else 1));
      Last     : constant Natural := Length (Wrapped);
      Indent_S : constant String_Type := Spaces (Indent);
      Result   : String_Type := Empty_String;
   begin
      for I in 1 .. Last loop
         declare
            C : constant Character_Type := Element (Wrapped, I);
         begin
            Result := Result & From_Character (C);
            --  Continuation lines start at the cell column; blank lines stay
            --  empty.
            if C = LF_CT and then I < Last and then Element (Wrapped, I + 1) /= LF_CT then
               Result := Result & Indent_S;
            end if;
         end;
      end loop;
      return Result;
   end Hanging_Wrap;

   ---------------------------------------------------------------------------
   --  Wrap_Lines
   --  @relation(FUNC-HELP-016)
   ---------------------------------------------------------------------------

   function Wrap_Lines (Text : String_Type; Width : Positive) return String_Type is
      Text_Len   : constant Natural := Length (Text);
      Result     : String_Type := Empty_String;
      Line_Start : Positive := 1;

      --  One source line (no LF): verbatim when it fits, else wrapped with
      --  its continuation lines indented like the line itself.
      function Wrap_One (Line : String_Type) return String_Type is
         Line_Len : constant Natural := Length (Line);
         Lead     : Natural := 0;
      begin
         if Aclida.Style.Visible_Width (Line) <= Width then
            return Line;
         end if;
         while Lead < Line_Len and then Element (Line, Lead + 1) = Space_CT loop
            Lead := Lead + 1;
         end loop;
         return Spaces (Lead) & Hanging_Wrap (Slice (Line, Lead + 1, Line_Len), Width, Lead);
      end Wrap_One;
   begin
      for I in 1 .. Text_Len loop
         if Element (Text, I) = LF_CT then
            Result := Result & Wrap_One (Slice (Text, Line_Start, I - 1)) & LF_S;
            Line_Start := I + 1;
         end if;
      end loop;
      if Line_Start <= Text_Len then
         Result := Result & Wrap_One (Slice (Text, Line_Start, Text_Len));
      end if;
      return Result;
   end Wrap_Lines;

   ---------------------------------------------------------------------------
   --  Render_Definition_List
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)
   ---------------------------------------------------------------------------

   function Render_Definition_List
     (Entries : Aclida.CLI.Help.Definition_List; Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type
   is
      Result : String_Type := Empty_String;
      Count  : constant Natural := Natural (Aclida.CLI.Help.Definition_Vectors.Length (Entries));

      --  The gap between left and right columns.
      Gap         : constant Natural := 2;
      Right_Start : constant Natural := Indent + Left_Width + Gap;
      Indent_S    : constant String_Type := Spaces (Indent);
   begin
      for I in 1 .. Count loop
         declare
            E      : constant Aclida.CLI.Help.Definition_Entry :=
              Aclida.CLI.Help.Definition_Vectors.Element (Entries, I);
            Left   : constant String_Type := E.Left_Column;
            Right  : constant String_Type := E.Right_Column;
            Left_W : constant Natural := Aclida.Style.Visible_Width (Left);
            Desc_S : constant String_Type := Hanging_Wrap (Right, Total_Width, Right_Start);
         begin
            if not E.Is_Hidden then
               Result := Result & Indent_S;

               if Left_W <= Left_Width then
                  --  Pad left column to Left_Width display columns, then Gap.
                  Result := Result & Left & Spaces (Left_Width - Left_W + Gap) & Desc_S & LF_S;
               else
                  --  Left column overflows: put it on its own line, then
                  --  the right column indented by Indent + Left_Width + Gap.
                  Result := Result & Left & LF_S & Spaces (Right_Start) & Desc_S & LF_S;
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
                        Render_Annotation (Result, Ann_Indent, Ann);
                     end;
                  end loop;
               end;
            end if;
         end;
      end loop;

      return Result;
   end Render_Definition_List;

end Aclida.CLI.Help.Layout;
