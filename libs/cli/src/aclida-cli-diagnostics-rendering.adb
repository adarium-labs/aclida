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

with Ada.Containers.Indefinite_Vectors;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.UTF_8.Case_Mapping;
with Aclida.UTF_8.Simple_Case;
with String_Types;
with Aclida.Defaults;
with Aclida.Style;
with Umwi;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Diagnostics.Rendering is

   use String_Types;

   package Term renames Aclida.CLI.Terminal_Seam;
   package Calls renames Aclida.CLI.I18n.Call_Sites;
   package Sty renames Aclida.Style;

   use type Term.Terminal_Buffer;

   subtype WWS is Wide_Wide_String;
   subtype WWC is Wide_Wide_Character;

   ELLIPSIS : constant WWC := WWC'Val (16#2026#);

   function Cat (Left, Right : String_Type) return String_Type renames String_Types."&";

   --  The code points of a UTF-8 text: one Wide_Wide_Character per scalar
   --  value (the input is well formed, so every sequence is canonical).
   function Code_Points (S : Aclida.UTF_8.UTF_8_String) return WWS
   is (Aclida.UTF_8.Case_Mapping.Decode_Run (S));

   --  The UTF-8 text of a sequence of code points: the bytes of each code
   --  point, in order, with no byte-order mark and no normalisation.
   function Encode (W : WWS) return Aclida.UTF_8.UTF_8_String is
      Total : Natural := 0;
   begin
      for C of W loop
         Total := Total + Aclida.UTF_8.Simple_Case.UTF_8_Of (WWC'Pos (C))'Length;
      end loop;
      declare
         Result : String (1 .. Total);
         Pos    : Natural := 0;
      begin
         for C of W loop
            declare
               Bytes : constant String := Aclida.UTF_8.Simple_Case.UTF_8_Of (WWC'Pos (C));
            begin
               Result (Pos + 1 .. Pos + Bytes'Length) := Bytes;
               Pos := Pos + Bytes'Length;
            end;
         end loop;
         return Result;
      end;
   end Encode;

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

   function Quote_Token (Token : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is (Encode (Quote_WW (Code_Points (Token))));

   --  A89: terminal display width, via umwi (the project's Unicode width
   --  facility, also used by Aclida.Style / Aclida.Reflow).  A zero-width
   --  character (combining mark) advances no column; a wide character
   --  (CJK, emoji) advances two.
   function Char_Cell_Width (C : WWC) return Natural is
      Counts : constant Umwi.Counts := Umwi.Count (WWS'([1 => C]), Umwi.Default);
   begin
      return Counts.Width;
   end Char_Cell_Width;

   function Cell_Width (T : WWS) return Natural is
      Result : Natural := 0;
   begin
      for C of T loop
         Result := Result + Char_Cell_Width (C);
      end loop;
      return Result;
   end Cell_Width;

   --  Columns (1-based, relative to the token start) of the raw characters
   --  First .. Last of T in its quoted form.
   procedure Char_Columns (T : WWS; First, Last : Positive; C1, C2 : out Positive; Quoted : Boolean) is
      Col : Positive := (if Quoted then 2 else 1);
   begin
      C1 := Col;
      C2 := Col;
      for K in T'Range loop
         declare
            Rank  : constant Positive := K - T'First + 1;
            Width : constant Natural :=
              (if Quoted and then (T (K) = ''' or else Is_Control (T (K)))
               then Natural (Image_Length (T (K)))
               else Char_Cell_Width (T (K)));
         begin
            if Rank = First then
               C1 := Col;
            end if;
            if Rank = Last then
               C2 := Col + Natural'Max (1, Width) - 1;
            end if;
            Col := Col + Width;
         end;
      end loop;
   end Char_Columns;

   ---------------------------------------------------------------------------
   --  Command-line layout (FUNC-DIAG-004)
   ---------------------------------------------------------------------------

   --  The argv tokens of a diagnostic as code points, each converted once per
   --  rendering (KI-046 L6).  Index 0 is the program name, as in Argv (D).
   package Wide_Token_Vectors is new Ada.Containers.Indefinite_Vectors (Natural, WWS);
   subtype Wide_Tokens is Wide_Token_Vectors.Vector;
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

   --  The rendered text of a translated text, as the String_Type the renderer works on
   --  (the same octets, A-U5c: the renderer keeps its String_Type helpers).
   function Label_Text (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.CLI.I18n.Text (Item));

   function WW_Length (S : Aclida.UTF_8.UTF_8_String) return Natural
   is (Code_Points (S)'Length);

   --  The shown line: the kept tokens separated by one space, each run of
   --  dropped tokens replaced by one ELLIPSIS item.  Starts receives the
   --  column of every kept token (0 for a dropped one).
   function Build_Line (Q : Wide_Tokens; Keep : Bool_Array; Starts : out Col_Array) return WWS is
      DCol       : Positive := 1;
      Points     : Natural := 0;
      First_Item : Boolean := True;
      In_Gap     : Boolean := False;
   begin
      Starts := [others => 0];
      --  Pass 1: display-column start of every kept token, plus the
      --  code-point length of the line (A89: columns use terminal width).
      for I in Keep'Range loop
         if Keep (I) then
            if not First_Item then
               DCol := DCol + 1;
               Points := Points + 1;
            end if;
            Starts (I) := DCol;
            declare
               Text : constant WWS := Q (I);
            begin
               DCol := DCol + Cell_Width (Text);
               Points := Points + Text'Length;
            end;
            First_Item := False;
            In_Gap := False;
         elsif not In_Gap then
            if not First_Item then
               DCol := DCol + 1;
               Points := Points + 1;
            end if;
            DCol := DCol + 1;
            Points := Points + 1;
            First_Item := False;
            In_Gap := True;
         end if;
      end loop;

      declare
         Line       : WWS (1 .. Points) := [others => ' '];
         PCol       : Positive := 1;
         First_Item : Boolean := True;
         In_Gap     : Boolean := False;
      begin
         --  Pass 2: the code-point line; the terminal advances by display
         --  width, which the marker rows take from Starts above.
         for I in Keep'Range loop
            if Keep (I) then
               declare
                  Text : constant WWS := Q (I);
               begin
                  if not First_Item then
                     PCol := PCol + 1;
                  end if;
                  Line (PCol .. PCol + Text'Length - 1) := Text;
                  PCol := PCol + Text'Length;
                  First_Item := False;
                  In_Gap := False;
               end;
            elsif not In_Gap then
               if not First_Item then
                  PCol := PCol + 1;
               end if;
               Line (PCol) := ELLIPSIS;
               PCol := PCol + 1;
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
      Result : Natural := Cell_Width (Line);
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
            Max_Label := Natural'Max (Max_Label, WW_Length (Label_Text (S.Label)));
            if Label_Text (S.Label)'Length > 0 then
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
                     Code_Points (Label_Text (Labeled (Count).Label)),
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
                 (Label, Labeled (K).C1, Code_Points (Label_Text (Labeled (K).Label)), Cell_Of (Labeled (K).Kind));
               Result := Result & Row_Buffer (Bars, Severity) & Row_Buffer (Label, Severity);
            end;
         end loop;
         return Result;
      end;
   end Marker_Rows;

   ---------------------------------------------------------------------------
   --  Blocks
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Highlights (the clap styles): in the message and the help / note
   --  lines, a quoted name is bold, the rejected value yellow, an allowed
   --  or suggested value green; the quotes stay plain.
   --  @relation(FUNC-DIAG-002)
   ---------------------------------------------------------------------------

   type Mark_Kind is (No_Mark, Name_Mark, Invalid_Mark, Valid_Mark);

   function Mark_Style (K : Mark_Kind; Bold : Boolean) return Sty.Style_Type is
      Base : constant Sty.Style_Type := (if Bold then Bold_Style else Sty.New_Style);
   begin
      case K is
         when No_Mark      =>
            return Base;

         when Name_Mark    =>
            return Bold_Style;

         when Invalid_Mark =>
            return Base.With_Foreground (Sty.Yellow);

         when Valid_Mark   =>
            return Base.With_Foreground (Sty.Green);
      end case;
   end Mark_Style;

   --  The argv tokens of D as code points: each token is converted once for
   --  the whole rendering of D (KI-046 L6), not once per span or per line.
   function Wide_Argv (D : Diagnostic) return Wide_Tokens is
      Args   : constant String_List := Diagnostics.Argv (D);
      Result : Wide_Tokens;
   begin
      for I in 1 .. Natural (Args.Length) loop
         Result.Append (Code_Points (Args.Element (I)));
      end loop;
      return Result;
   end Wide_Argv;

   --  Text styled by its highlights; Bold for the message line.
   function Highlighted
     (D : Diagnostic; Argv_Wide : Wide_Tokens; Text : Aclida.UTF_8.UTF_8_String; Bold : Boolean)
      return Term.Terminal_Buffer
   is
      W      : constant WWS := Code_Points (Text);
      Marks  : array (W'Range) of Mark_Kind := [others => No_Mark];
      Quote  : constant Wide_Wide_Character := ''';
      Result : Term.Terminal_Buffer := Term.Empty_Buffer;

      --  Mark the occurrences of 'Needle' whose characters have no mark yet.
      procedure Mark (Needle : WWS; K : Mark_Kind) is
         Pattern : constant WWS := Quote & Needle & Quote;
         P       : Integer := W'First;
      begin
         if Needle'Length = 0 then
            return;
         end if;
         while P + Pattern'Length - 1 <= W'Last loop
            if W (P .. P + Pattern'Length - 1) = Pattern
              and then (for all I in P + 1 .. P + Needle'Length => Marks (I) = No_Mark)
            then
               for I in P + 1 .. P + Needle'Length loop
                  Marks (I) := K;
               end loop;
               P := P + Pattern'Length;
            else
               P := P + 1;
            end if;
         end loop;
      end Mark;
   begin
      --  1. The highlights of the producer
      for K in 1 .. Highlight_Count (D) loop
         declare
            H : constant Highlight := Highlight_At (D, K);
         begin
            Mark
              (Code_Points (Get_Text (H)),
               (case Get_Role (H) is
                  when Highlight_Name    => Name_Mark,
                  when Highlight_Invalid => Invalid_Mark,
                  when Highlight_Valid   => Valid_Mark));
         end;
      end loop;

      --  2. The text of the primary spans: the rejected token or value
      for K in 1 .. Span_Count (D) loop
         declare
            S : constant Span := Span_At (D, K);
         begin
            if S.Kind = Primary
              and then not S.Insertion
              and then S.Token >= 1
              and then S.Token < Natural (Argv_Wide.Length)
            then
               declare
                  Tok : constant WWS := Argv_Wide (S.Token);
               begin
                  if S.First = 0 then
                     Mark (Tok, Invalid_Mark);
                  elsif S.First <= Tok'Length then
                     Mark
                       (Tok (Tok'First + S.First - 1 .. Tok'First + Natural'Min (S.Last, Tok'Length) - 1),
                        Invalid_Mark);
                  end if;
               end;
            end if;
         end;
      end loop;

      --  3. The other quoted names: options ('-x', '--x') and arguments ('<x>')
      declare
         P : Integer := W'First;
      begin
         while P < W'Last loop
            if W (P) = Quote and then (W (P + 1) = '-' or else W (P + 1) = '<') then
               declare
                  Q : Integer := P + 1;
               begin
                  while Q <= W'Last and then W (Q) /= Quote loop
                     Q := Q + 1;
                  end loop;
                  exit when Q > W'Last;
                  if (for all I in P + 1 .. Q - 1 => Marks (I) = No_Mark) then
                     for I in P + 1 .. Q - 1 loop
                        Marks (I) := Name_Mark;
                     end loop;
                  end if;
                  P := Q + 1;
               end;
            else
               P := P + 1;
            end if;
         end loop;
      end;

      --  Runs of one mark
      declare
         I : Integer := W'First;
         J : Integer;
      begin
         while I <= W'Last loop
            J := I;
            while J < W'Last and then Marks (J + 1) = Marks (I) loop
               J := J + 1;
            end loop;
            declare
               Piece : constant String_Type := From_Wide_Wide_String (W (I .. J));
            begin
               if Marks (I) = No_Mark and then not Bold then
                  Result := Result & Term.Plain (Piece);
               else
                  Result := Result & Term.Styled (Mark_Style (Marks (I), Bold), Piece);
               end if;
            end;
            I := J + 1;
         end loop;
      end;
      return Result;
   end Highlighted;

   function Line_Of
     (D : Diagnostic; Argv_Wide : Wide_Tokens; Word : String_Type; Text : Translated_Text) return Term.Terminal_Buffer
   is (Term.Append_Newline
         (Term.Plain (To_String_Type ("  = "))
          & Term.Styled (Bold_Style, Word)
          & Term.Plain (To_String_Type (": "))
          & Highlighted (D, Argv_Wide, Label_Text (Text), Bold => False)));

   --  The command-line rows of D.  Dropped receives the notes of the
   --  secondary spans that the window leaves out.
   function Snippet
     (D : Diagnostic; Argv_Wide : Wide_Tokens; Width : Positive; Dropped : in out Text_Vectors.Vector)
      return Term.Terminal_Buffer
   is
      N     : constant Natural := Natural (Argv_Wide.Length);
      Avail : constant Positive := Positive'Max (MIN_LINE_WIDTH, Width - GUTTER_WIDTH);
      Q     : Wide_Tokens;   --  each token as shown, quoted
      Raw   : Wide_Tokens;   --  each token as shown, unquoted (the marker when redacted)
      Spans : Placed_Array (1 .. Span_Count (D));
   begin
      for I in 0 .. N - 1 loop
         if Is_Redacted (D, I) then
            --  A86/llr_15_diagnostics.14: an effectively sensitive value
            --  token is shown as a fixed marker.  The geometry below reads
            --  Raw, so span carets and underlines stay aligned with the
            --  redacted excerpt.
            declare
               Marker : constant WWS := Code_Points (Redacted_Marker);
            begin
               Raw.Append (Marker);
               Q.Append (Marker);
            end;
         else
            Raw.Append (Argv_Wide (I));
            Q.Append (Quote_WW (Argv_Wide (I)));
         end if;
      end loop;

      --  Geometry of every span, relative to its token
      for K in Spans'Range loop
         declare
            Sp    : constant Span := Span_At (D, K);
            T     : constant Natural := Natural'Min (Sp.Token, N - 1);
            Shown : constant WWS := Q (T);
            QL    : constant Natural := Shown'Length;
            Txt   : constant WWS := Raw (T);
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
                  --  A redacted token is shown unquoted, so the geometry must
                  --  not assume the quoting Needs_Quotes would apply to the raw
                  --  text (A86).
                  Char_Columns (Txt, F, L, C1, C2, Quoted => Needs_Quotes (Txt) and then not Is_Redacted (D, T));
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
         --  A89/A91: window in DISPLAY columns over a code-point prefix map,
         --  so a wide or zero-width character can never push an index out of
         --  range and combining input cannot raise.
         declare
            Total      : constant Natural := Needed_Width (Line_0, Spans);
            Col_Prefix : array (0 .. Line_0'Length) of Natural := [others => 0];
            Prim       : Positive := Spans'First;
            Center     : Natural;
            Start      : Natural;
            Stop       : Natural;
         begin
            for K in 1 .. Line_0'Length loop
               Col_Prefix (K) := Col_Prefix (K - 1) + Char_Cell_Width (Line_0 (K));
            end loop;
            for K in Spans'Range loop
               if Spans (K).Kind = Primary then
                  Prim := K;
                  exit;
               end if;
            end loop;
            Center := (Spans (Prim).C1 + Spans (Prim).C2) / 2;
            Start := (if Center > Avail / 2 then Center - Avail / 2 else 1);
            Stop := Start + Avail - 1;
            if Total > 0 and then Stop > Total then
               Stop := Total;
               Start := (if Stop > Avail then Stop - Avail + 1 else 1);
            end if;

            declare
               Lo        : Natural := 1;
               Hi        : Natural := Line_0'Length;
               Cut_Left  : constant Boolean := Start > 1;
               Cut_Right : constant Boolean := Total > Stop;
               Inner_Lo  : constant Natural := Start + (if Cut_Left then 1 else 0);
               Inner_Hi  : constant Natural := Stop - (if Cut_Right then 1 else 0);
            begin
               while Lo <= Line_0'Length and then Col_Prefix (Lo) < Start loop
                  Lo := Lo + 1;
               end loop;
               while Hi >= Lo and then Col_Prefix (Hi) > Stop loop
                  Hi := Hi - 1;
               end loop;
               declare
                  Shown : WWS := (if Hi >= Lo then Line_0 (Lo .. Hi) else [1 .. 0 => ' ']);
               begin
                  if Cut_Left and then Shown'Length > 0 then
                     Shown (Shown'First) := ELLIPSIS;
                  end if;
                  if Cut_Right and then Shown'Length > 0 then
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
                           Lbl : constant Aclida.UTF_8.UTF_8_String :=
                             (if Label_Text (S.Label)'Length > 0
                              then Label_Text (S.Label)
                              else Calls.Tr ("related token", "label"));
                        begin
                           Dropped.Append
                             (Calls.Tr_Text
                                (Msgid   => "{0}: {1}",
                                 Ctxt    => "note",
                                 Params  => [1 => Calls.To_Param (Lbl), 2 => Calls.To_Param (Encode (Q (S.Token)))],
                                 Default => Lbl & ": " & Encode (Q (S.Token))));
                        end;
                     end if;
                  end loop;
                  return Rows (Shown, Spans);
               end;
            end;
         end;
      end;
   end Snippet;

   function Render (D : Diagnostic; Width : Positive := Termicap.Dimensions.DEFAULT_COLUMNS) return Term.Terminal_Buffer
   is
      Word      : constant String_Type :=
        (case Severity (D) is
           when Error   => To_String_Type (Calls.Tr ("error", "severity")),
           when Warning => To_String_Type (Calls.Tr ("warning", "severity")));
      --  The argv tokens of D, each converted once for this rendering.
      Argv_Wide : constant Wide_Tokens := Wide_Argv (D);
      Result    : Term.Terminal_Buffer :=
        Term.Append_Newline
          (Term.Styled (Severity_Style (Severity (D)), Word)
           & Highlighted (D, Argv_Wide, ": " & Label_Text (Message (D)), Bold => True));
      Dropped   : Text_Vectors.Vector;
   begin
      if Span_Count (D) > 0 and then not Diagnostics.Argv (D).Is_Empty then
         Result := Result & Snippet (D, Argv_Wide, Width, Dropped);
      end if;

      for K in 1 .. Help_Count (D) loop
         Result := Result & Line_Of (D, Argv_Wide, To_String_Type (Calls.Tr ("help", "severity")), Help_At (D, K));
      end loop;
      for K in 1 .. Note_Count (D) loop
         Result := Result & Line_Of (D, Argv_Wide, To_String_Type (Calls.Tr ("note", "severity")), Note_At (D, K));
      end loop;
      for T of Dropped loop
         Result := Result & Line_Of (D, Argv_Wide, To_String_Type (Calls.Tr ("note", "severity")), T);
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
      Sink : Aclida.CLI.Terminal_Seam.Terminal := Aclida.CLI.Terminal_Seam.Open (Aclida.CLI.Terminal_Seam.Stderr);
   begin
      Aclida.CLI.Terminal_Seam.Emit (Sink, Render (D, Aclida.Defaults.Resolved_Terminal_Width));
   end Emit_On_Stderr;

end Aclida.CLI.Diagnostics.Rendering;
