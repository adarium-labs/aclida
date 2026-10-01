-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostics.Rendering - Terminal Rendering of Diagnostics
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-DIAG-002)
--    @relation(FUNC-DIAG-003)
--    @relation(FUNC-DIAG-004)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.Defaults;
with Aclida.Style;

package body Aclida.CLI.Diagnostics.Rendering is

   package Term renames Aclida.Terminal;
   package Calls renames Aclida.CLI.I18n.Call_Sites;
   package Sty renames Aclida.Style;

   use type Term.Terminal_Buffer;

   subtype WWS is Wide_Wide_String;
   subtype WWC is Wide_Wide_Character;

   ELLIPSIS : constant WWC := WWC'Val (16#2026#);

   function Cat (Left, Right : String_Type) return String_Type renames String_Types."&";

   ---------------------------------------------------------------------------
   --  Styles
   ---------------------------------------------------------------------------

   function Bold_Style return Sty.Style_Type
   is (Sty.New_Style.With_Bold);

   function Severity_Style (Severity : Severity_Level) return Sty.Style_Type
   is (case Severity is
         when Error   => Sty.New_Style.With_Foreground (Sty.Red).With_Bold,
         when Warning => Sty.New_Style.With_Foreground (Sty.Yellow).With_Bold);

   function Secondary_Style return Sty.Style_Type
   is (Sty.New_Style.With_Attribute (Sty.Dim));

   ---------------------------------------------------------------------------
   --  Re-quoting (FUNC-DIAG-003)
   ---------------------------------------------------------------------------

   function Is_Control (C : WWC) return Boolean
   is (WWC'Pos (C) < 32 or else WWC'Pos (C) in 127 .. 159);

   function Is_Safe (C : WWC) return Boolean is
   begin
      if WWC'Pos (C) >= 160 then
         return True;
      end if;
      case C is
         when 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.' | '/' | ':' | '=' | ',' | '+' | '@' | '%' | '^' =>
            return True;

         when others                                                                                                 =>
            return False;
      end case;
   end Is_Safe;

   function Needs_Quotes (T : WWS) return Boolean
   is (T'Length = 0 or else (for some C of T => not Is_Safe (C)));

   HEX : constant WWS := "0123456789ABCDEF";

   --  Width of one character in the quoted form.
   function Image_Length (C : WWC) return Positive
   is (if C = ''' or else Is_Control (C) then 4 else 1);

   function Char_Image (C : WWC) return WWS is
   begin
      if C = ''' then
         return "'\''";
      elsif Is_Control (C) then
         return "\x" & HEX (WWC'Pos (C) / 16 + 1) & HEX (WWC'Pos (C) mod 16 + 1);
      else
         return [1 => C];
      end if;
   end Char_Image;

   function Quote_WW (T : WWS) return WWS is
   begin
      if not Needs_Quotes (T) then
         return T;
      end if;
      declare
         Len : Natural := 2;
      begin
         for C of T loop
            Len := Len + Image_Length (C);
         end loop;
         declare
            Result : WWS (1 .. Len) := [others => '''];
            Pos    : Positive := 2;
         begin
            for C of T loop
               declare
                  Img : constant WWS := Char_Image (C);
               begin
                  Result (Pos .. Pos + Img'Length - 1) := Img;
                  Pos := Pos + Img'Length;
               end;
            end loop;
            return Result;
         end;
      end;
   end Quote_WW;

   function Quote_Token (Token : String_Type) return String_Type
   is (From_Wide_Wide_String (Quote_WW (To_Wide_Wide_String (Token))));

   --  Columns (1-based, relative to the token start) of the raw characters
   --  First .. Last of T in its quoted form.
   procedure Char_Columns (T : WWS; First, Last : Positive; C1, C2 : out Positive) is
      Quoted : constant Boolean := Needs_Quotes (T);
      Col    : Positive := (if Quoted then 2 else 1);
   begin
      C1 := Col;
      C2 := Col;
      for K in T'Range loop
         declare
            Rank  : constant Positive := K - T'First + 1;
            Width : constant Positive := (if Quoted then Image_Length (T (K)) else 1);
         begin
            if Rank = First then
               C1 := Col;
            end if;
            if Rank = Last then
               C2 := Col + Width - 1;
            end if;
            Col := Col + Width;
         end;
      end loop;
   end Char_Columns;

   ---------------------------------------------------------------------------
   --  Command-line layout (FUNC-DIAG-004)
   ---------------------------------------------------------------------------

   type ST_Array is array (Natural range <>) of String_Type;
   type Bool_Array is array (Natural range <>) of Boolean;
   type Col_Array is array (Natural range <>) of Natural;

   --  One span placed on the shown line.
   type Placed is record
      Token   : Natural := 0;
      R1, R2  : Natural := 0;           --  columns relative to the token start (0-based)
      C1, C2  : Positive := 1;          --  absolute columns on the shown line
      Kind    : Span_Kind := Primary;
      Label   : Translated_Text := No_Text;
      Visible : Boolean := True;
   end record;

   type Placed_Array is array (Positive range <>) of Placed;

   function WW_Length (S : String_Type) return Natural
   is (To_Wide_Wide_String (S)'Length);

   --  The shown line: the kept tokens separated by one space, each run of
   --  dropped tokens replaced by one ELLIPSIS item.  Starts receives the
   --  column of every kept token (0 for a dropped one).
   function Build_Line (Q : ST_Array; Keep : Bool_Array; Starts : out Col_Array) return WWS is
      Col        : Positive := 1;
      First_Item : Boolean := True;
      In_Gap     : Boolean := False;
   begin
      Starts := [others => 0];
      for I in Q'Range loop
         if Keep (I) then
            if not First_Item then
               Col := Col + 1;
            end if;
            Starts (I) := Col;
            Col := Col + WW_Length (Q (I));
            First_Item := False;
            In_Gap := False;
         elsif not In_Gap then
            if not First_Item then
               Col := Col + 1;
            end if;
            Col := Col + 1;
            First_Item := False;
            In_Gap := True;
         end if;
      end loop;

      declare
         Line : WWS (1 .. Col - 1) := [others => ' '];
      begin
         Col := 1;
         First_Item := True;
         In_Gap := False;
         for I in Q'Range loop
            if Keep (I) then
               declare
                  Text : constant WWS := To_Wide_Wide_String (Q (I));
               begin
                  if not First_Item then
                     Col := Col + 1;
                  end if;
                  Line (Col .. Col + Text'Length - 1) := Text;
                  Col := Col + Text'Length;
                  First_Item := False;
                  In_Gap := False;
               end;
            elsif not In_Gap then
               if not First_Item then
                  Col := Col + 1;
               end if;
               Line (Col) := ELLIPSIS;
               Col := Col + 1;
               First_Item := False;
               In_Gap := True;
            end if;
         end loop;
         return Line;
      end;
   end Build_Line;

   procedure Place (Spans : in out Placed_Array; Starts : Col_Array) is
   begin
      for S of Spans loop
         S.C1 := Starts (S.Token) + S.R1;
         S.C2 := Starts (S.Token) + S.R2;
         S.Visible := True;
      end loop;
   end Place;

   function Needed_Width (Line : WWS; Spans : Placed_Array) return Natural is
      Result : Natural := Line'Length;
   begin
      for S of Spans loop
         Result := Natural'Max (Result, S.C2);
      end loop;
      return Result;
   end Needed_Width;

   ---------------------------------------------------------------------------
   --  Marker rows
   ---------------------------------------------------------------------------

   type Cell_Style is (Plain_Cell, Primary_Cell, Secondary_Cell);

   type Cell is record
      C : WWC := ' ';
      S : Cell_Style := Plain_Cell;
   end record;

   type Row is array (Positive range <>) of Cell;

   function Cell_Of (Kind : Span_Kind) return Cell_Style
   is (case Kind is
         when Primary   => Primary_Cell,
         when Secondary => Secondary_Cell);

   procedure Put_Text (R : in out Row; Col : Positive; Text : WWS; S : Cell_Style) is
   begin
      for K in Text'Range loop
         declare
            Target : constant Positive := Col + (K - Text'First);
         begin
            if Target <= R'Last then
               R (Target) := (C => Text (K), S => S);
            end if;
         end;
      end loop;
   end Put_Text;

   --  "  | " & the row, trailing blanks removed, one styled run per style.
   function Row_Buffer (R : Row; Severity : Severity_Level) return Term.Terminal_Buffer is
      Last   : Natural := 0;
      Result : Term.Terminal_Buffer := Term.Plain (To_String_Type ("  | "));
      Pos    : Positive := R'First;
   begin
      for K in R'Range loop
         if R (K).C /= ' ' then
            Last := K;
         end if;
      end loop;
      if Last = 0 then
         return Term.Append_Newline (Term.Plain (To_String_Type ("  |")));
      end if;

      while Pos <= Last loop
         declare
            Style : constant Cell_Style := R (Pos).S;
            Stop  : Positive := Pos;
         begin
            while Stop < Last and then R (Stop + 1).S = Style loop
               Stop := Stop + 1;
            end loop;
            declare
               Run  : WWS (1 .. Stop - Pos + 1);
               Text : String_Type;
            begin
               for K in Run'Range loop
                  Run (K) := R (Pos + K - 1).C;
               end loop;
               Text := From_Wide_Wide_String (Run);
               case Style is
                  when Plain_Cell     =>
                     Result := Result & Term.Plain (Text);

                  when Primary_Cell   =>
                     Result := Result & Term.Styled (Severity_Style (Severity), Text);

                  when Secondary_Cell =>
                     Result := Result & Term.Styled (Secondary_Style, Text);
               end case;
            end;
            Pos := Stop + 1;
         end;
      end loop;
      return Term.Append_Newline (Result);
   end Row_Buffer;

   --  The marker row and the hanging label rows (rustc layout).
   function Marker_Rows (Spans : Placed_Array; Severity : Severity_Level) return Term.Terminal_Buffer is
      Max_C2    : Natural := 0;
      Max_Label : Natural := 0;
      Labeled   : Placed_Array (1 .. Spans'Length);
      Count     : Natural := 0;
   begin
      for S of Spans loop
         if S.Visible then
            Max_C2 := Natural'Max (Max_C2, S.C2);
            Max_Label := Natural'Max (Max_Label, WW_Length (S.Label.Text));
            if Length (S.Label.Text) > 0 then
               --  Insertion sort by C1 (stable)
               declare
                  J : Natural := Count;
               begin
                  while J >= 1 and then Labeled (J).C1 > S.C1 loop
                     Labeled (J + 1) := Labeled (J);
                     J := J - 1;
                  end loop;
                  Labeled (J + 1) := S;
                  Count := Count + 1;
               end;
            end if;
         end if;
      end loop;

      declare
         Width   : constant Positive := Max_C2 + Max_Label + 3;
         Marker  : Row (1 .. Width);
         Hanging : Natural := 0;
         Result  : Term.Terminal_Buffer;
      begin
         --  Secondary markers first, so that a primary span wins an overlap.
         for Pass in reverse Span_Kind loop
            for S of Spans loop
               if S.Visible and then S.Kind = Pass then
                  for C in S.C1 .. S.C2 loop
                     Marker (C) := (C => (if S.Kind = Primary then '^' else '-'), S => Cell_Of (S.Kind));
                  end loop;
               end if;
            end loop;
         end loop;

         --  The rightmost label goes on the marker row only when its span is
         --  the rightmost one; otherwise every label hangs.
         if Count > 0 then
            declare
               Max_C1 : Positive := 1;
            begin
               for S of Spans loop
                  if S.Visible then
                     Max_C1 := Positive'Max (Max_C1, S.C1);
                  end if;
               end loop;
               if Labeled (Count).C1 >= Max_C1 then
                  Put_Text
                    (Marker,
                     Max_C2 + 2,
                     To_Wide_Wide_String (Labeled (Count).Label.Text),
                     Cell_Of (Labeled (Count).Kind));
                  Hanging := Count - 1;
               else
                  Hanging := Count;
               end if;
            end;
         end if;
         Result := Row_Buffer (Marker, Severity);

         --  Hanging labels, right to left.
         for K in reverse 1 .. Hanging loop
            declare
               Bars  : Row (1 .. Width);
               Label : Row (1 .. Width);
            begin
               for J in 1 .. K loop
                  Bars (Labeled (J).C1) := (C => '|', S => Cell_Of (Labeled (J).Kind));
               end loop;
               for J in 1 .. K - 1 loop
                  Label (Labeled (J).C1) := (C => '|', S => Cell_Of (Labeled (J).Kind));
               end loop;
               Put_Text
                 (Label, Labeled (K).C1, To_Wide_Wide_String (Labeled (K).Label.Text), Cell_Of (Labeled (K).Kind));
               Result := Result & Row_Buffer (Bars, Severity) & Row_Buffer (Label, Severity);
            end;
         end loop;
         return Result;
      end;
   end Marker_Rows;

   ---------------------------------------------------------------------------
   --  Blocks
   ---------------------------------------------------------------------------

   function Line_Of (Word : String_Type; Text : Translated_Text) return Term.Terminal_Buffer
   is (Term.Append_Newline
         (Term.Plain (To_String_Type ("  = "))
          & Term.Styled (Bold_Style, Word)
          & Term.Plain (Cat (To_String_Type (": "), Text.Text))));

   --  The command-line rows of D.  Dropped receives the notes of the
   --  secondary spans that the window leaves out.
   function Snippet (D : Diagnostic; Width : Positive; Dropped : in out Text_Vectors.Vector) return Term.Terminal_Buffer
   is
      Args  : constant String_List := Diagnostics.Argv (D);
      N     : constant Natural := Natural (Args.Length);
      Avail : constant Positive := Positive'Max (MIN_LINE_WIDTH, Width - GUTTER_WIDTH);
      Q     : ST_Array (0 .. N - 1);
      Raw   : ST_Array (0 .. N - 1);
      Spans : Placed_Array (1 .. Span_Count (D));
   begin
      for I in Q'Range loop
         Raw (I) := Args.Element (I + 1);
         Q (I) := Quote_Token (Raw (I));
      end loop;

      --  Geometry of every span, relative to its token
      for K in Spans'Range loop
         declare
            Sp  : constant Span := Span_At (D, K);
            T   : constant Natural := Natural'Min (Sp.Token, N - 1);
            QL  : constant Natural := WW_Length (Q (T));
            Txt : constant WWS := To_Wide_Wide_String (Raw (T));
         begin
            Spans (K).Token := T;
            Spans (K).Kind := Sp.Kind;
            Spans (K).Label := Sp.Label;
            if Sp.Insertion or else Sp.Token > N - 1 then
               Spans (K).R1 := QL;
               Spans (K).R2 := QL;
            elsif Sp.First = 0 or else Txt'Length = 0 then
               Spans (K).R1 := 0;
               Spans (K).R2 := QL - 1;
            else
               declare
                  F      : constant Positive := Natural'Min (Sp.First, Txt'Length);
                  L      : constant Positive := Natural'Max (F, Natural'Min (Sp.Last, Txt'Length));
                  C1, C2 : Positive;
               begin
                  Char_Columns (Txt, F, L, C1, C2);
                  Spans (K).R1 := C1 - 1;
                  Spans (K).R2 := C2 - 1;
               end;
            end if;
         end;
      end loop;

      --  An insertion point right after a marked token keeps one blank
      --  column, so its marker does not touch the other one ("^^^^ -").
      for K in Spans'Range loop
         if Span_At (D, K).Insertion
           and then (for some J in Spans'Range =>
                       J /= K
                       and then not Span_At (D, J).Insertion
                       and then Spans (J).Token = Spans (K).Token
                       and then Spans (J).R2 + 1 = Spans (K).R1)
         then
            Spans (K).R1 := Spans (K).R1 + 1;
            Spans (K).R2 := Spans (K).R2 + 1;
         end if;
      end loop;

      declare
         All_Keep : constant Bool_Array (0 .. N - 1) := [others => True];
         Starts_0 : Col_Array (0 .. N - 1);
         Line_0   : constant WWS := Build_Line (Q, All_Keep, Starts_0);
         Header   : constant Term.Terminal_Buffer := Term.Append_Newline (Term.Plain (To_String_Type ("  |")));

         function Rows (Line : WWS; Placed_Spans : Placed_Array) return Term.Terminal_Buffer
         is (Header
             & Term.Append_Newline (Term.Plain (Cat (To_String_Type ("  | "), From_Wide_Wide_String (Line))))
             & Marker_Rows (Placed_Spans, Severity (D)));
      begin
         Place (Spans, Starts_0);
         if Needed_Width (Line_0, Spans) <= Avail then
            return Rows (Line_0, Spans);
         end if;

         --  Stage 1: keep the program name, the span tokens and one token
         --  on each side; each gap becomes an ellipsis.
         declare
            Keep     : Bool_Array (0 .. N - 1) := [others => False];
            Starts_1 : Col_Array (0 .. N - 1);
            Spans_1  : Placed_Array := Spans;
         begin
            Keep (0) := True;
            for S of Spans loop
               Keep (S.Token) := True;
               if S.Token > 0 then
                  Keep (S.Token - 1) := True;
               end if;
               if S.Token < N - 1 then
                  Keep (S.Token + 1) := True;
               end if;
            end loop;
            declare
               Line_1 : constant WWS := Build_Line (Q, Keep, Starts_1);
            begin
               Place (Spans_1, Starts_1);
               if Needed_Width (Line_1, Spans_1) <= Avail then
                  return Rows (Line_1, Spans_1);
               end if;
            end;
         end;

         --  Stage 2: a window of the full line centred on the primary span.
         declare
            Total  : constant Positive := Needed_Width (Line_0, Spans);
            Full   : WWS (1 .. Total) := [others => ' '];
            Prim   : Positive := Spans'First;
            Center : Positive;
            Start  : Positive;
            Stop   : Positive;
         begin
            Full (1 .. Line_0'Length) := Line_0;
            for K in Spans'Range loop
               if Spans (K).Kind = Primary then
                  Prim := K;
                  exit;
               end if;
            end loop;
            Center := (Spans (Prim).C1 + Spans (Prim).C2) / 2;
            Start := (if Center > Avail / 2 then Center - Avail / 2 else 1);
            Stop := Start + Avail - 1;
            if Stop > Total then
               Stop := Total;
               Start := (if Stop > Avail then Stop - Avail + 1 else 1);
            end if;

            declare
               Cut_Left  : constant Boolean := Start > 1;
               Cut_Right : constant Boolean := Stop < Line_0'Length;
               Inner_Lo  : constant Positive := Start + (if Cut_Left then 1 else 0);
               Inner_Hi  : constant Positive := Stop - (if Cut_Right then 1 else 0);
               Shown     : WWS := Full (Start .. Stop);
            begin
               if Cut_Left then
                  Shown (Shown'First) := ELLIPSIS;
               end if;
               if Cut_Right then
                  Shown (Shown'Last) := ELLIPSIS;
               end if;
               for S of Spans loop
                  if S.C1 >= Inner_Lo and then S.C2 <= Inner_Hi then
                     S.C1 := S.C1 - Start + 1;
                     S.C2 := S.C2 - Start + 1;
                  elsif S.Kind = Primary and then S.C2 >= Inner_Lo and then S.C1 <= Inner_Hi then
                     S.C1 := Positive'Max (S.C1, Inner_Lo) - Start + 1;
                     S.C2 := Positive'Min (S.C2, Inner_Hi) - Start + 1;
                  else
                     S.Visible := False;
                     declare
                        Lbl : constant String_Type :=
                          (if Length (S.Label.Text) > 0
                           then S.Label.Text
                           else Calls.Tr (To_String_Type ("related token"), "label"));
                     begin
                        Dropped.Append
                          (Calls.Tr_Text
                             (Msgid   => "{0}: {1}",
                              Ctxt    => "note",
                              Params  => [1 => Lbl, 2 => Q (S.Token)],
                              Default => Cat (Lbl, Cat (To_String_Type (": "), Q (S.Token)))));
                     end;
                  end if;
               end loop;
               return Rows (Shown, Spans);
            end;
         end;
      end;
   end Snippet;

   function Render (D : Diagnostic; Width : Positive := Termicap.Dimensions.DEFAULT_COLUMNS) return Term.Terminal_Buffer
   is
      Word    : constant String_Type :=
        (case Severity (D) is
           when Error   => Calls.Tr (To_String_Type ("error"), "severity"),
           when Warning => Calls.Tr (To_String_Type ("warning"), "severity"));
      Result  : Term.Terminal_Buffer :=
        Term.Append_Newline
          (Term.Styled (Severity_Style (Severity (D)), Word)
           & Term.Styled (Bold_Style, Cat (To_String_Type (": "), Message (D).Text)));
      Dropped : Text_Vectors.Vector;
   begin
      if Span_Count (D) > 0 and then not Diagnostics.Argv (D).Is_Empty then
         Result := Result & Snippet (D, Width, Dropped);
      end if;

      for K in 1 .. Help_Count (D) loop
         Result := Result & Line_Of (Calls.Tr (To_String_Type ("help"), "severity"), Help_At (D, K));
      end loop;
      for K in 1 .. Note_Count (D) loop
         Result := Result & Line_Of (Calls.Tr (To_String_Type ("note"), "severity"), Note_At (D, K));
      end loop;
      for T of Dropped loop
         Result := Result & Line_Of (Calls.Tr (To_String_Type ("note"), "severity"), T);
      end loop;
      return Result;
   end Render;

   function Render_All
     (List : Diagnostic_List; Width : Positive := Termicap.Dimensions.DEFAULT_COLUMNS) return Term.Terminal_Buffer
   is
      Result : Term.Terminal_Buffer := Term.Empty_Buffer;
   begin
      for K in 1 .. Length (List) loop
         if K > 1 then
            Result := Term.Append_Newline (Result);
         end if;
         Result := Result & Render (Element (List, K), Width);
      end loop;
      return Result;
   end Render_All;

   procedure Emit_On_Stderr (D : Diagnostic) is
      Sink : Aclida.Terminal.Terminal := Aclida.Terminal.Open (Aclida.Terminal.Stderr);
   begin
      Aclida.Terminal.Emit (Sink, Render (D, Aclida.Defaults.Resolved_Terminal_Width));
   end Emit_On_Stderr;

end Aclida.CLI.Diagnostics.Rendering;
