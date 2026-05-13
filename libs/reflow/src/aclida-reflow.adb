--------------------------------------------------------------------------------
--  Aclida.Reflow - Text Reflow Companion Crate for Aclida
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package body: Aclida.Reflow
--
--  SPARK Status: Off (body, Phase 6)
--
--  Internal organisation (all nested inside this body â no separate .ads/.adb):
--    Ansi_Helper  â CSI/Fe tokeniser, active-style stack, reset detection.
--    Tokeniser    â Word / Whitespace_Run / Ansi_Escape token stream with tab
--                   expansion and CRLF normalisation.
--    Greedy_Wrap  â Per-line accumulator, indent application, line assembly.

with Ada.Characters.Latin_1;
with Umwi;

package body Aclida.Reflow is

   ---------------------------------------------------------------------------
   --  Shared constants
   ---------------------------------------------------------------------------

   ESC_CHAR : constant Character := Ada.Characters.Latin_1.ESC;
   LF_CHAR  : constant Character := Ada.Characters.Latin_1.LF;

   --  ESC [ 0 m  (4 bytes)
   SGR_RESET : constant String := [ESC_CHAR, '[', '0', 'm'];

   ---------------------------------------------------------------------------
   --  Visible_Width helpers
   --  @relation(FUNC-REFLOW-050)
   --  @relation(FUNC-REFLOW-051)
   --  @relation(FUNC-REFLOW-052)
   ---------------------------------------------------------------------------

   function Visible_Width
     (Raw_Str : String; Ambiguous_Wide : Boolean) return Natural
   is
      Config : constant Umwi.Configuration :=
        (Context               =>
           (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
         Honor_Emoji_Selectors => True,
         Honor_Emoji_Modifiers => True,
         Reject_Illegal        => False);
      Counts : constant Umwi.Counts :=
        Umwi.Count (Umwi.UTF8_String (Raw_Str), Config);
   begin
      return Counts.Width;
   end Visible_Width;

   --  Narrow-only variant for Truncate (FUNC-REFLOW-030, Â§4.4, OQ-3)
   function Visible_Width_Narrow (Raw_Str : String) return Natural is
   begin
      return Visible_Width (Raw_Str, False);
   end Visible_Width_Narrow;

   ---------------------------------------------------------------------------
   --  ANSI stack types and operations
   --  @relation(FUNC-REFLOW-040)
   --  @relation(FUNC-REFLOW-044)
   --  @relation(FUNC-REFLOW-045)
   --  @relation(FUNC-REFLOW-046)
   ---------------------------------------------------------------------------

   Max_Stack_Depth : constant := 64;

   type Ansi_Stack_Entry is record
      Bytes : String (1 .. 64);
      Len   : Natural := 0;
   end record;

   type Ansi_Stack_Index is range 0 .. Max_Stack_Depth;
   type Ansi_Stack_Array is
     array (Ansi_Stack_Index range 1 .. Max_Stack_Depth) of Ansi_Stack_Entry;

   type Ansi_Stack is record
      Data : Ansi_Stack_Array;
      Top  : Ansi_Stack_Index := 0;
   end record;

   procedure Push_Style (Stack : in out Ansi_Stack; Seq : String) is
      Len : constant Natural := (if Seq'Length > 64 then 64 else Seq'Length);
   begin
      if Stack.Top < Max_Stack_Depth then
         Stack.Top := Stack.Top + 1;
         Stack.Data (Stack.Top).Len := Len;
         Stack.Data (Stack.Top).Bytes (1 .. Len) :=
           Seq (Seq'First .. Seq'First + Len - 1);
      end if;
   end Push_Style;

   procedure Clear_Stack (Stack : in out Ansi_Stack) is
   begin
      Stack.Top := 0;
   end Clear_Stack;

   --  @relation(FUNC-REFLOW-046)
   function Is_Sgr_Reset (Seq : String) return Boolean is
      I : Positive;
   begin
      if Seq'Length < 3 then
         return False;
      end if;
      if Seq (Seq'First) /= ESC_CHAR then
         return False;
      end if;
      if Seq (Seq'First + 1) /= '[' then
         return False;
      end if;
      if Seq (Seq'Last) /= 'm' then
         return False;
      end if;
      --  ESC[m â empty params â reset
      if Seq'Last = Seq'First + 2 then
         return True;
      end if;
      --  Scan parameter tokens separated by ';'
      I := Seq'First + 2;
      while I <= Seq'Last - 1 loop
         declare
            J         : Positive := I;
            Is_Zero   : Boolean := True;
            Has_Digit : Boolean := False;
         begin
            while J <= Seq'Last - 1 and then Seq (J) /= ';' loop
               if Seq (J) /= '0' then
                  Is_Zero := False;
               end if;
               Has_Digit := True;
               J := J + 1;
            end loop;
            --  Empty token or "0â¦" token
            if Is_Zero and then (not Has_Digit or else J > I) then
               return True;
            end if;
            I := J + 1;
         end;
      end loop;
      return False;
   end Is_Sgr_Reset;

   function Replay_Stack (Stack : Ansi_Stack) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for K in 1 .. Stack.Top loop
         declare
            E : constant Ansi_Stack_Entry := Stack.Data (K);
         begin
            Result := Concat (Result, To_String_Type (E.Bytes (1 .. E.Len)));
         end;
      end loop;
      return Result;
   end Replay_Stack;

   ---------------------------------------------------------------------------
   --  Tokeniser
   --  @relation(FUNC-REFLOW-060)
   --  @relation(FUNC-REFLOW-061)
   --  @relation(FUNC-REFLOW-062)
   ---------------------------------------------------------------------------

   type Token_Kind is (Tk_Word, Tk_Space, Tk_Ansi);

   type Token is record
      Kind  : Token_Kind;
      Start : Positive;
      Stop  : Natural;
   end record;

   Max_Tokens : constant := 65_536;
   type Token_Array is array (Positive range 1 .. Max_Tokens) of Token;
   type Token_Count is range 0 .. Max_Tokens;

   --  Tokenise Raw into Tokens_Out.  Tabs are expanded in place; results in
   --  Expanded (1 .. B_Last_Out) hold the expanded bytes; token Start/Stop
   --  index into Expanded.
   --  Ambiguous_Wide controls whether U+xxxx ambiguous-width chars count as 2.
   --  Wide (â¥ 2 col) code points are emitted as standalone word tokens so that
   --  adjacent wide clusters are individually breakable (tech-spec Â§3 / Â§6.5).
   procedure Tokenise
     (Raw            : String;
      Tab_Width      : Positive;
      Ambiguous_Wide : Boolean;
      Tokens_Out     : out Token_Array;
      N_Tokens       : out Token_Count;
      Expanded       : out String;
      B_Last_Out     : out Natural)
   is
      B_Last : Natural := 0;
      I      : Positive := Raw'First;
      Col    : Natural := 0;
      N      : Token_Count := 0;

      procedure Push (Kind : Token_Kind; S : Positive; E : Natural) is
      begin
         if N < Max_Tokens then
            N := N + 1;
            Tokens_Out (Positive (N)) := (Kind => Kind, Start => S, Stop => E);
         end if;
      end Push;

      procedure Emit_Char (C : Character) is
      begin
         if B_Last < Expanded'Last then
            B_Last := B_Last + 1;
            Expanded (B_Last) := C;
         end if;
      end Emit_Char;

      --  Return the display width of a single code point given by its first
      --  byte's value and the Ambiguous_Wide flag.  We only need W=1 vs W=2.
      function Cp_Display_Width (First_Bv : Natural) return Natural is
         Config : constant Umwi.Configuration :=
           (Context               =>
              (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
            Honor_Emoji_Selectors => True,
            Honor_Emoji_Modifiers => True,
            Reject_Illegal        => False);
      begin
         --  ASCII code points are always 1 col.
         if First_Bv < 16#80# then
            return 1;
         end if;
         --  For multi-byte sequences:
         --  â¢ When Ambiguous_Wide=True we treat ALL non-ASCII code points as
         --    potentially wide (return 2) so they become standalone tokens and
         --    their actual width is measured by Visible_Width at wrap time.
         --    This covers 2-byte ambiguous chars such as U+00A1.
         --  â¢ When Ambiguous_Wide=False, 2-byte sequences (U+0080..U+07FF) are
         --    always narrow (w=1); only 3/4-byte sequences may be wide.
         if Ambiguous_Wide then
            return 2;
         end if;
         if First_Bv < 16#E0# then
            --  2-byte sequence: U+0080..U+07FF â always narrow (w=1).
            return 1;
         end if;
         --  3-byte (U+0800..) or 4-byte sequence: may be wide.
         pragma Unreferenced (Config);
         return 2;
      end Cp_Display_Width;

   begin
      N := 0;
      B_Last := 0;

      while I <= Raw'Last loop
         declare
            C : constant Character := Raw (I);
         begin
            --  ANSI escape detection
            if C = ESC_CHAR then
               if I < Raw'Last and then Raw (I + 1) = '[' then
                  --  CSI: ESC [ <params> <final>
                  declare
                     J           : Positive := I + 2;
                     Final_Found : Boolean := False;
                     Seq_Start   : constant Positive := B_Last + 1;
                  begin
                     Emit_Char (ESC_CHAR);
                     Emit_Char ('[');
                     while J <= Raw'Last loop
                        declare
                           B  : constant Character := Raw (J);
                           Bv : constant Natural := Character'Pos (B);
                        begin
                           Emit_Char (B);
                           if Bv >= 16#40# and then Bv <= 16#7E# then
                              Final_Found := True;
                              J := J + 1;
                              exit;
                           end if;
                           J := J + 1;
                        end;
                     end loop;
                     if Final_Found then
                        Push (Tk_Ansi, Seq_Start, B_Last);
                        I := J;
                     else
                        --  Unterminated CSI â roll back and drop ESC.
                        B_Last := Seq_Start - 1;
                        I := I + 1;
                     end if;
                  end;
               elsif I < Raw'Last
                 and then Character'Pos (Raw (I + 1)) >= 16#40#
                 and then Character'Pos (Raw (I + 1)) <= 16#5F#
               then
                  --  Fe escape: ESC <byte>
                  declare
                     Seq_Start : constant Positive := B_Last + 1;
                  begin
                     Emit_Char (ESC_CHAR);
                     Emit_Char (Raw (I + 1));
                     Push (Tk_Ansi, Seq_Start, B_Last);
                  end;
                  I := I + 2;
               else
                  --  Stray ESC â drop.
                  I := I + 1;
               end if;

            --  Space
            elsif C = ' ' then
               declare
                  Ws_Start : constant Positive := B_Last + 1;
               begin
                  Emit_Char (' ');
                  Col := Col + 1;
                  I := I + 1;
                  while I <= Raw'Last and then Raw (I) = ' ' loop
                     Emit_Char (' ');
                     Col := Col + 1;
                     I := I + 1;
                  end loop;
                  Push (Tk_Space, Ws_Start, B_Last);
               end;

            --  Tab expansion
            elsif C = Character'Val (16#09#) then
               declare
                  Pad      : constant Natural :=
                    Tab_Width - (Col mod Tab_Width);
                  Ws_Start : constant Positive := B_Last + 1;
               begin
                  for K in 1 .. Pad loop
                     Emit_Char (' ');
                  end loop;
                  Col := Col + Pad;
                  Push (Tk_Space, Ws_Start, B_Last);
               end;
               I := I + 1;

            --  LF
            elsif C = LF_CHAR then
               declare
                  Ws_Start : constant Positive := B_Last + 1;
               begin
                  Emit_Char (' ');
                  Col := 0;
                  Push (Tk_Space, Ws_Start, B_Last);
               end;
               I := I + 1;

            --  CR (or CRLF)
            elsif C = Character'Val (16#0D#) then
               declare
                  Ws_Start : constant Positive := B_Last + 1;
               begin
                  Emit_Char (' ');
                  Col := 0;
                  I := I + 1;
                  if I <= Raw'Last and then Raw (I) = LF_CHAR then
                     I := I + 1;
                  end if;
                  Push (Tk_Space, Ws_Start, B_Last);
               end;

            --  Word characters
            else
               declare
                  Wd_Start       : constant Positive := B_Last + 1;
                  Wd_Width       : Natural := 0;
                  Already_Pushed : Boolean := False;
               begin
                  while I <= Raw'Last loop
                     declare
                        D  : constant Character := Raw (I);
                        Dv : constant Natural := Character'Pos (D);
                     begin
                        exit when
                          D = ESC_CHAR
                          or else D = ' '
                          or else D = Character'Val (16#09#)
                          or else D = LF_CHAR
                          or else D = Character'Val (16#0D#);

                        if Dv < 16#80# then
                           --  ASCII: always narrow; accumulate.
                           Emit_Char (D);
                           Wd_Width := Wd_Width + 1;
                           I := I + 1;
                        elsif Dv >= 16#C0# then
                           --  Multi-byte UTF-8 sequence.
                           declare
                              N_Cont    : Natural;
                              Cp_W      : constant Natural :=
                                Cp_Display_Width (Dv);
                              Seq_Start : constant Positive := B_Last + 1;
                           begin
                              if Dv >= 16#F0# then
                                 N_Cont := 3;
                              elsif Dv >= 16#E0# then
                                 N_Cont := 2;
                              else
                                 N_Cont := 1;
                              end if;
                              --  If this code point is wide (Cp_W=2) and we
                              --  already have word content, close the current
                              --  word first so the wide char is standalone.
                              if Cp_W >= 2 and then B_Last >= Wd_Start then
                                 Col := Col + Wd_Width;
                                 Push (Tk_Word, Wd_Start, B_Last);
                                 --  Start a new standalone word for this char.
                                 Emit_Char (D);
                                 I := I + 1;
                                 for K in 1 .. N_Cont loop
                                    exit when I > Raw'Last;
                                    declare
                                       E  : constant Character := Raw (I);
                                       Ev : constant Natural :=
                                         Character'Pos (E);
                                    begin
                                       exit when
                                         Ev < 16#80# or else Ev > 16#BF#;
                                       Emit_Char (E);
                                       I := I + 1;
                                    end;
                                 end loop;
                                 Col := Col + 1;
                                 Push (Tk_Word, Seq_Start, B_Last);
                                 Already_Pushed := True;
                                 --  Exit word loop so outer loop can restart.
                                 exit;
                              end if;
                              Emit_Char (D);
                              I := I + 1;
                              for K in 1 .. N_Cont loop
                                 exit when I > Raw'Last;
                                 declare
                                    E  : constant Character := Raw (I);
                                    Ev : constant Natural := Character'Pos (E);
                                 begin
                                    exit when Ev < 16#80# or else Ev > 16#BF#;
                                    Emit_Char (E);
                                    I := I + 1;
                                 end;
                              end loop;
                              Wd_Width := Wd_Width + Cp_W;
                              --  If this was a wide char, close immediately so
                              --  the next char starts its own token.
                              if Cp_W >= 2 then
                                 Col := Col + Wd_Width;
                                 Push (Tk_Word, Wd_Start, B_Last);
                                 Already_Pushed := True;
                                 exit;
                              end if;
                           end;
                        else
                           --  Lone continuation byte â pass through.
                           Emit_Char (D);
                           I := I + 1;
                           Wd_Width := Wd_Width + 1;
                        end if;
                     end;
                  end loop;
                  --  Push any remaining narrow-only word content.
                  if not Already_Pushed and then B_Last >= Wd_Start then
                     Col := Col + Wd_Width;
                     Push (Tk_Word, Wd_Start, B_Last);
                  end if;
               end;
            end if;
         end;
      end loop;

      N_Tokens := N;
      B_Last_Out := B_Last;
   end Tokenise;

   ---------------------------------------------------------------------------
   --  Wrap_Core â single-paragraph greedy wrap.
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-011)
   --  @relation(FUNC-REFLOW-012)
   --  @relation(FUNC-REFLOW-013)
   --  @relation(FUNC-REFLOW-014)
   --  @relation(FUNC-REFLOW-015)
   ---------------------------------------------------------------------------

   --  UTF-8 code-point length of the code point starting at S (I).
   function UTF8_Cp_Len (S : String; I : Positive) return Positive is
      Bv : constant Natural := Character'Pos (S (I));
   begin
      if Bv < 16#80# then
         return 1;
      elsif Bv < 16#C0# then
         --  Continuation byte â treat as 1.
         return 1;
      elsif Bv < 16#E0# then
         return 2;
      elsif Bv < 16#F0# then
         return 3;
      else
         return 4;
      end if;
   end UTF8_Cp_Len;

   function Wrap_Core
     (Text : String_Type; Options : Wrap_Options; Is_First_Paragraph : Boolean)
      return String_Type
   is
      Raw     : constant String := To_Latin_1 (Text);
      Max_Exp : constant Natural := Raw'Length * (Options.Tab_Width + 1) + 2;

      Toks     : Token_Array;
      N_Tok    : Token_Count;
      Exp      : String (1 .. Max_Exp);
      Exp_Last : Natural;

      Init_Raw  : String (1 .. Raw'Length * 4 + 4);
      Init_Last : Natural;
      Subs_Raw  : String (1 .. Raw'Length * 4 + 4);
      Subs_Last : Natural;

      Init_Width : Natural;
      Subs_Width : Natural;

      Result        : String_Type;
      Is_First_Line : Boolean;

      --  Accumulated visible word content for the current line (excluding indent).
      Line_Buf   : String_Type;
      Line_Width : Natural;

      --  Pending whitespace between the last word and the next word.
      --  Not yet appended to Line_Buf; will be appended with the next word or
      --  flushed at EOI if no following word arrives.
      Pend_Ws_Str : String_Type;
      Pend_Ws_W   : Natural;

      --  Pending ANSI sequences that arrived after the last whitespace token
      --  (between the whitespace and the next word). These travel with the next
      --  word â either staying on the current line or moving to the next.
      Pend_Ansi_Str : String_Type;

      --  True if we have at least one word already on the current line
      --  (so Pend_Ws_Str is a separator, not leading whitespace).
      Has_Word : Boolean;

      Style               : Ansi_Stack;
      Need_Replay         : Boolean;
      --  True when at least one non-reset ANSI sequence has been committed
      --  to Line_Buf for the current line (i.e. an active style is rendered).
      Style_In_Line       : Boolean;
      --  True after Emit_Indent_And_Replay has been called for the current
      --  line (prevents double-emit when we call it eagerly in the overflow
      --  branch and again lazily inside Flush_Line/Break_Line).
      Indent_Emitted      : Boolean;
      --  True when a full SGR reset was seen that closed an active styled span
      --  mid-line.  The line break is deferred until the next word arrives so
      --  that trailing resets at end-of-input do not produce a spurious empty
      --  last line.
      Pending_Reset_Break : Boolean;

      procedure Fill_Indent_Buffers is
         Tmp_Init : constant String :=
           To_Latin_1
             ((if Is_First_Paragraph
               then Options.Initial_Indent
               else Options.Subsequent_Indent));
         Tmp_Subs : constant String := To_Latin_1 (Options.Subsequent_Indent);
      begin
         Init_Last := Tmp_Init'Length;
         Init_Raw (1 .. Init_Last) := Tmp_Init;
         Subs_Last := Tmp_Subs'Length;
         Subs_Raw (1 .. Subs_Last) := Tmp_Subs;
         Init_Width := Visible_Width (Tmp_Init, Options.Ambiguous_Wide);
         Subs_Width := Visible_Width (Tmp_Subs, Options.Ambiguous_Wide);
      end Fill_Indent_Buffers;

      function Current_Indent_Width return Natural is
      begin
         if Is_First_Line then
            return Init_Width;
         else
            return Subs_Width;
         end if;
      end Current_Indent_Width;

      --  Emit the indent for the current line into Result, then replay style
      --  if needed.  Idempotent per line â guarded by Indent_Emitted.
      procedure Emit_Indent_And_Replay is
      begin
         if Indent_Emitted then
            return;
         end if;
         Indent_Emitted := True;
         if Is_First_Line then
            Result :=
              Concat (Result, To_String_Type (Init_Raw (1 .. Init_Last)));
         else
            Result :=
              Concat (Result, To_String_Type (Subs_Raw (1 .. Subs_Last)));
         end if;
         if Need_Replay and then Options.Preserve_Ansi and then Style.Top > 0
         then
            Result := Concat (Result, Replay_Stack (Style));
            Need_Replay := False;
         end if;
      end Emit_Indent_And_Replay;

      --  Flush the current line to Result (no trailing LF).
      --  Emits indent + optional replay + line content + optional trailing ws.
      procedure Flush_Line (Trailing_Ws : String_Type := Empty_String) is
      begin
         Emit_Indent_And_Replay;
         Result := Concat (Result, Line_Buf);
         if not Is_Empty (Trailing_Ws) then
            Result := Concat (Result, Trailing_Ws);
         end if;
      end Flush_Line;

      --  Break the current line: emit it, append reset if active-style, add LF.
      procedure Break_Line is
      begin
         Emit_Indent_And_Replay;
         Result := Concat (Result, Line_Buf);
         if Options.Preserve_Ansi and then Style_In_Line then
            Result := Concat (Result, To_String_Type (SGR_RESET));
         end if;
         Result := Concat (Result, To_String_Type ([1 => LF_CHAR]));
         Is_First_Line := False;
         Line_Buf := Empty_String;
         Line_Width := 0;
         Has_Word := False;
         Pend_Ws_Str := Empty_String;
         Pend_Ws_W := 0;
         Pend_Ansi_Str := Empty_String;
         Need_Replay := True;
         Style_In_Line := False;
         Indent_Emitted := False;
         Pending_Reset_Break := False;
      end Break_Line;

   begin
      if Raw'Length = 0 then
         return Empty_String;
      end if;

      Fill_Indent_Buffers;

      Tokenise
        (Raw,
         Options.Tab_Width,
         Options.Ambiguous_Wide,
         Toks,
         N_Tok,
         Exp,
         Exp_Last);

      Result := Empty_String;
      Is_First_Line := True;
      Line_Buf := Empty_String;
      Line_Width := 0;
      Has_Word := False;
      Pend_Ws_Str := Empty_String;
      Pend_Ws_W := 0;
      Pend_Ansi_Str := Empty_String;
      Need_Replay := False;
      Style_In_Line := False;
      Indent_Emitted := False;
      Pending_Reset_Break := False;
      Style :=
        (Data => [others => (Bytes => [others => ' '], Len => 0)], Top => 0);

      for Ti in 1 .. Positive (N_Tok) loop
         declare
            Tok     : constant Token := Toks (Ti);
            Tok_Str : constant String :=
              (if Tok.Stop >= Tok.Start
               then Exp (Tok.Start .. Tok.Stop)
               else "");
         begin
            case Tok.Kind is

               when Tk_Ansi  =>
                  --  Update style stack.
                  if Options.Preserve_Ansi then
                     if Is_Sgr_Reset (Tok_Str) then
                        Clear_Stack (Style);
                     elsif Tok_Str'Length >= 3
                       and then Tok_Str (Tok_Str'Last) = 'm'
                     then
                        Push_Style (Style, Tok_Str);
                     end if;
                  end if;
                  --  If we already have a pending whitespace, this ANSI token
                  --  goes into the pending-ANSI buffer (it travels with the next
                  --  word).  Otherwise, append directly to Line_Buf.
                  if Has_Word and then not Is_Empty (Pend_Ws_Str) then
                     Pend_Ansi_Str :=
                       Concat (Pend_Ansi_Str, To_String_Type (Tok_Str));
                  else
                     Line_Buf := Concat (Line_Buf, To_String_Type (Tok_Str));
                     --  Mark that a style is now rendered into this line.
                     if Options.Preserve_Ansi
                       and then not Is_Sgr_Reset (Tok_Str)
                       and then Tok_Str'Length >= 3
                       and then Tok_Str (Tok_Str'Last) = 'm'
                     then
                        Style_In_Line := True;
                     end if;
                  end if;
                  --  A full SGR reset that closes an active styled span in the
                  --  current line defers an implicit line break until the next
                  --  word arrives (the reset ends the styled unit; subsequent
                  --  unstyled text starts a fresh line).  We defer rather than
                  --  breaking immediately so that a trailing reset at end-of-
                  --  input does not produce a spurious empty last line.
                  if Options.Preserve_Ansi
                    and then Is_Sgr_Reset (Tok_Str)
                    and then Style_In_Line
                    and then Has_Word
                  then
                     Style_In_Line := False;
                     Pending_Reset_Break := True;
                  end if;

               when Tk_Space =>
                  --  Record pending whitespace for the next word.
                  --  Only the last whitespace run before a word matters for
                  --  line-break decisions; earlier ones are trailing on the
                  --  previous word and can accumulate.
                  if Has_Word then
                     --  There is a previous word; this whitespace is a separator.
                     --  Accumulate into Pend_Ws (may be multiple tokens).
                     Pend_Ws_Str :=
                       Concat (Pend_Ws_Str, To_String_Type (Tok_Str));
                     Pend_Ws_W :=
                       Pend_Ws_W
                       + Visible_Width (Tok_Str, Options.Ambiguous_Wide);
                  elsif Pending_Reset_Break then
                     --  Leading whitespace right after a deferred reset-break:
                     --  discard (it was the separator before the next word and
                     --  should not appear at the start of the new line).
                     null;
                  else
                     --  No word yet on this line and no deferred break: leading
                     --  whitespace (e.g. expanded tab).  Emit into line buffer.
                     Line_Buf := Concat (Line_Buf, To_String_Type (Tok_Str));
                     Line_Width :=
                       Line_Width
                       + Visible_Width (Tok_Str, Options.Ambiguous_Wide);
                  end if;

               when Tk_Word  =>
                  --  Fire any deferred line break that was set when a full SGR
                  --  reset closed an active styled span earlier on this line.
                  if Pending_Reset_Break then
                     Pending_Reset_Break := False;
                     Break_Line;
                  end if;
                  declare
                     W        : constant Natural :=
                       Visible_Width (Tok_Str, Options.Ambiguous_Wide);
                     Indent_W : constant Natural := Current_Indent_Width;
                     Avail    : constant Natural :=
                       (if Options.Width > Indent_W
                        then Options.Width - Indent_W
                        else 0);
                  begin
                     if not Has_Word then
                        --  First word on this line.
                        --  Prepend any pending ANSI (can't be set yet).
                        Line_Buf :=
                          Concat
                            (Line_Buf,
                             Concat (Pend_Ansi_Str, To_String_Type (Tok_Str)));
                        Pend_Ansi_Str := Empty_String;
                        Line_Width := Line_Width + W;
                        Has_Word := True;
                     elsif Line_Width + Pend_Ws_W + W <= Avail then
                        --  Word fits on current line.
                        Line_Buf :=
                          Concat
                            (Line_Buf,
                             Concat
                               (Pend_Ws_Str,
                                Concat
                                  (Pend_Ansi_Str, To_String_Type (Tok_Str))));
                        Line_Width := Line_Width + Pend_Ws_W + W;
                        Pend_Ws_Str := Empty_String;
                        Pend_Ws_W := 0;
                        Pend_Ansi_Str := Empty_String;
                     else
                        --  Does not fit â break line, then place word.
                        --  Save Pend_Ansi_Str before Break_Line clears it.
                        declare
                           Saved_Ansi : constant String_Type := Pend_Ansi_Str;
                        begin
                           Break_Line;
                           --  Emit indent for the new line (never the replay â
                           --  we handle the style prefix ourselves below).
                           if not Indent_Emitted then
                              Indent_Emitted := True;
                              if Is_First_Line then
                                 Result :=
                                   Concat
                                     (Result,
                                      To_String_Type
                                        (Init_Raw (1 .. Init_Last)));
                              else
                                 Result :=
                                   Concat
                                     (Result,
                                      To_String_Type
                                        (Subs_Raw (1 .. Subs_Last)));
                              end if;
                           end if;
                           --  If there is a pending ANSI that was between the
                           --  whitespace and this word, emit it directly (it IS
                           --  the style replay for this line).  Otherwise rely
                           --  on the stack replay.
                           if Options.Preserve_Ansi
                             and then not Is_Empty (Saved_Ansi)
                           then
                              Result := Concat (Result, Saved_Ansi);
                              Need_Replay := False;
                              Style_In_Line := True;
                           elsif Options.Preserve_Ansi
                             and then Need_Replay
                             and then Style.Top > 0
                           then
                              Result := Concat (Result, Replay_Stack (Style));
                              Need_Replay := False;
                           end if;
                           Line_Buf := To_String_Type (Tok_Str);
                        end;
                        Line_Width := W;
                        Has_Word := True;
                     end if;
                  end;

            end case;
         end;
      end loop;

      --  Flush the last (or only) line.
      if Has_Word or else not Is_Empty (Line_Buf) then
         --  Trailing whitespace (Pend_Ws_Str) gets emitted verbatim.
         Flush_Line (Concat (Pend_Ws_Str, Pend_Ansi_Str));
      end if;

      return Result;
   end Wrap_Core;

   ---------------------------------------------------------------------------
   --  Wrap
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-017)
   ---------------------------------------------------------------------------

   function Wrap
     (Text : String_Type; Options : Wrap_Options := Default_Wrap_Options)
      return String_Type is
   begin
      if Is_Empty (Text) then
         return Empty_String;
      end if;
      return Wrap_Core (Text, Options, True);
   end Wrap;

   ---------------------------------------------------------------------------
   --  Fill
   --  @relation(FUNC-REFLOW-020)
   --  @relation(FUNC-REFLOW-021)
   --  @relation(FUNC-REFLOW-022)
   --  @relation(FUNC-REFLOW-024)
   ---------------------------------------------------------------------------

   function Fill
     (Text : String_Type; Options : Wrap_Options := Default_Wrap_Options)
      return String_Type
   is
      Raw : constant String := To_Latin_1 (Text);
   begin
      if Raw'Length = 0 then
         return Empty_String;
      end if;

      declare
         Max_Lines   : constant Natural := Raw'Length + 1;
         Line_Starts : array (1 .. Max_Lines) of Positive;
         Line_Ends   : array (1 .. Max_Lines) of Natural;
         N_Lines     : Natural := 0;
         I           : Positive := Raw'First;

         LF_STR : constant String := [1 => LF_CHAR];

         function Is_Blank_Line (LN : Positive) return Boolean is
            S : constant Positive := Line_Starts (LN);
            E : constant Natural := Line_Ends (LN);
         begin
            for K in S .. E loop
               if Raw (K) /= ' '
                 and then Raw (K) /= Character'Val (16#09#)
                 and then Raw (K) /= Character'Val (16#0D#)
               then
                  return False;
               end if;
            end loop;
            return True;
         end Is_Blank_Line;

         Result        : String_Type := Empty_String;
         Is_First_Para : Boolean := True;
         LN            : Positive := 1;

      begin
         --  Build line table.
         loop
            declare
               L_Start : constant Positive := I;
               L_End   : Natural;
            begin
               while I <= Raw'Last and then Raw (I) /= LF_CHAR loop
                  I := I + 1;
               end loop;
               L_End := I - 1;
               if L_End >= L_Start
                 and then Raw (L_End) = Character'Val (16#0D#)
               then
                  L_End := L_End - 1;
               end if;
               N_Lines := N_Lines + 1;
               Line_Starts (N_Lines) := L_Start;
               Line_Ends (N_Lines) := L_End;
               exit when I > Raw'Last;
               I := I + 1;
            end;
         end loop;

         while LN <= N_Lines loop
            if Is_Blank_Line (LN) then
               --  Count and emit blank lines.
               declare
                  Blank_Count : Natural := 0;
               begin
                  while LN <= N_Lines and then Is_Blank_Line (LN) loop
                     Blank_Count := Blank_Count + 1;
                     LN := LN + 1;
                  end loop;
                  --  Emit the blank-line separator.  When preceded by a paragraph
                  --  we already emitted the paragraph's trailing LF; so we need
                  --  Blank_Count additional LFs.  When at the very start (no
                  --  preceding paragraph) we still emit them verbatim.
                  for K in 1 .. Blank_Count loop
                     Result := Concat (Result, To_String_Type (LF_STR));
                  end loop;
               end;
            else
               --  Non-blank paragraph: collect consecutive non-blank lines.
               declare
                  Para_Start : constant Positive := LN;
                  Para_End   : Natural := LN;
               begin
                  LN := LN + 1;
                  while LN <= N_Lines and then not Is_Blank_Line (LN) loop
                     Para_End := LN;
                     LN := LN + 1;
                  end loop;

                  declare
                     Para_Str : String_Type := Empty_String;
                  begin
                     for PL in Para_Start .. Para_End loop
                        if PL > Para_Start then
                           Para_Str :=
                             Concat (Para_Str, To_String_Type (LF_STR));
                        end if;
                        declare
                           S : constant Positive := Line_Starts (PL);
                           E : constant Natural := Line_Ends (PL);
                        begin
                           if E >= S then
                              Para_Str :=
                                Concat
                                  (Para_Str, To_String_Type (Raw (S .. E)));
                           end if;
                        end;
                     end loop;

                     declare
                        Wrapped : constant String_Type :=
                          Wrap_Core (Para_Str, Options, Is_First_Para);
                     begin
                        if not Is_Empty (Result)
                          and then not Is_Empty (Wrapped)
                        then
                           --  If Result does not already end with a LF, add one
                           --  as the paragraph-ending newline.
                           declare
                              Res_Raw : constant String := To_Latin_1 (Result);
                           begin
                              if Res_Raw'Length = 0
                                or else Res_Raw (Res_Raw'Last) /= LF_CHAR
                              then
                                 Result :=
                                   Concat (Result, To_String_Type (LF_STR));
                              end if;
                           end;
                        end if;
                        Result := Concat (Result, Wrapped);
                        --  Emit a trailing LF after this paragraph so that any
                        --  following blank-run (or next paragraph) is properly
                        --  separated.  We strip this if it turns out to be the
                        --  very last thing emitted (handled after the loop).
                        if not Is_Empty (Wrapped) and then LN <= N_Lines then
                           Result := Concat (Result, To_String_Type (LF_STR));
                        end if;
                     end;
                     Is_First_Para := False;
                  end;
               end;
            end if;
         end loop;

         return Result;
      end;
   end Fill;

   ---------------------------------------------------------------------------
   --  Indent
   --  @relation(FUNC-REFLOW-025)
   ---------------------------------------------------------------------------

   function Indent
     (Text : String_Type; Prefix : String_Type) return String_Type
   is
      Raw     : constant String := To_Latin_1 (Text);
      Pfx_Raw : constant String := To_Latin_1 (Prefix);
      Result  : String_Type := Empty_String;
      I       : Positive := Raw'First;
   begin
      if Raw'Length = 0 then
         return Empty_String;
      end if;

      loop
         declare
            L_Start : constant Positive := I;
            L_End   : Natural;
         begin
            while I <= Raw'Last and then Raw (I) /= LF_CHAR loop
               I := I + 1;
            end loop;
            L_End := I - 1;

            declare
               Is_Non_Empty : Boolean := False;
            begin
               for K in L_Start .. L_End loop
                  if Raw (K) /= ' '
                    and then Raw (K) /= Character'Val (16#09#)
                    and then Raw (K) /= Character'Val (16#0D#)
                  then
                     Is_Non_Empty := True;
                     exit;
                  end if;
               end loop;

               if Is_Non_Empty and then Pfx_Raw'Length > 0 then
                  Result := Concat (Result, To_String_Type (Pfx_Raw));
               end if;
            end;

            if L_End >= L_Start then
               Result :=
                 Concat (Result, To_String_Type (Raw (L_Start .. L_End)));
            end if;

            if I <= Raw'Last and then Raw (I) = LF_CHAR then
               Result := Concat (Result, To_String_Type ([1 => LF_CHAR]));
               I := I + 1;
            end if;
         end;

         exit when I > Raw'Last;
      end loop;

      return Result;
   end Indent;

   ---------------------------------------------------------------------------
   --  Dedent
   --  @relation(FUNC-REFLOW-026)
   --  @relation(FUNC-REFLOW-027)
   --  @relation(FUNC-REFLOW-028)
   ---------------------------------------------------------------------------

   function Dedent (Text : String_Type) return String_Type is
      Raw        : constant String := To_Latin_1 (Text);
      Common_Len : Natural := Natural'Last;
      Found_Any  : Boolean := False;
      I          : Positive := Raw'First;
   begin
      if Raw'Length = 0 then
         return Empty_String;
      end if;

      --  Pass 1: compute common leading whitespace length.
      loop
         declare
            L_Start : constant Positive := I;
            L_End   : Natural;
         begin
            while I <= Raw'Last and then Raw (I) /= LF_CHAR loop
               I := I + 1;
            end loop;
            L_End := I - 1;

            declare
               Is_Blank : Boolean := True;
            begin
               for K in L_Start .. L_End loop
                  if Raw (K) /= ' '
                    and then Raw (K) /= Character'Val (16#09#)
                    and then Raw (K) /= Character'Val (16#0D#)
                  then
                     Is_Blank := False;
                     exit;
                  end if;
               end loop;

               if not Is_Blank then
                  declare
                     WS_Len : Natural := 0;
                  begin
                     for K in L_Start .. L_End loop
                        if Raw (K) = ' '
                          or else Raw (K) = Character'Val (16#09#)
                        then
                           WS_Len := WS_Len + 1;
                        else
                           exit;
                        end if;
                     end loop;
                     if not Found_Any or else WS_Len < Common_Len then
                        Common_Len := WS_Len;
                        Found_Any := True;
                     end if;
                  end;
               end if;
            end;

            if I <= Raw'Last and then Raw (I) = LF_CHAR then
               I := I + 1;
            end if;
         end;

         exit when I > Raw'Last;
      end loop;

      if not Found_Any or else Common_Len = 0 then
         return Text;
      end if;

      --  Pass 2: strip Common_Len bytes from each non-empty line.
      declare
         Result : String_Type := Empty_String;
         J      : Positive := Raw'First;
      begin
         loop
            declare
               L_Start : constant Positive := J;
               L_End   : Natural;
            begin
               while J <= Raw'Last and then Raw (J) /= LF_CHAR loop
                  J := J + 1;
               end loop;
               L_End := J - 1;

               declare
                  Is_Blank : Boolean := True;
               begin
                  for K in L_Start .. L_End loop
                     if Raw (K) /= ' '
                       and then Raw (K) /= Character'Val (16#09#)
                       and then Raw (K) /= Character'Val (16#0D#)
                     then
                        Is_Blank := False;
                        exit;
                     end if;
                  end loop;

                  if Is_Blank then
                     --  Blank line: emit as-is (FUNC-REFLOW-027).
                     if L_End >= L_Start then
                        Result :=
                          Concat
                            (Result, To_String_Type (Raw (L_Start .. L_End)));
                     end if;
                  else
                     declare
                        Strip_End : constant Natural :=
                          L_Start + Common_Len - 1;
                     begin
                        if Strip_End < L_End then
                           Result :=
                             Concat
                               (Result,
                                To_String_Type (Raw (Strip_End + 1 .. L_End)));
                        end if;
                     end;
                  end if;
               end;

               if J <= Raw'Last and then Raw (J) = LF_CHAR then
                  Result := Concat (Result, To_String_Type ([1 => LF_CHAR]));
                  J := J + 1;
               end if;
            end;

            exit when J > Raw'Last;
         end loop;

         return Result;
      end;
   end Dedent;

   ---------------------------------------------------------------------------
   --  Truncate
   --  @relation(FUNC-REFLOW-030)
   --  @relation(FUNC-REFLOW-031)
   --  @relation(FUNC-REFLOW-032)
   --  @relation(FUNC-REFLOW-033)
   --  @relation(FUNC-REFLOW-034)
   ---------------------------------------------------------------------------

   function Truncate
     (Text     : String_Type;
      Width    : Positive;
      Ellipsis : String_Type := Default_Ellipsis) return String_Type
   is
      Raw_Text : constant String := To_Latin_1 (Text);
      Raw_Ell  : constant String := To_Latin_1 (Ellipsis);
   begin
      if Raw_Text'Length = 0 then
         return Empty_String;
      end if;

      declare
         W_Text : constant Natural := Visible_Width_Narrow (Raw_Text);
      begin
         if W_Text <= Width then
            return Text;
         end if;

         declare
            W_Ell : constant Natural := Visible_Width_Narrow (Raw_Ell);
         begin
            if W_Ell >= Width then
               --  Ellipsis itself is too wide; return the longest prefix of it
               --  that fits.  Walk by code point to avoid partial UTF-8.
               declare
                  Prefix_End : Natural := Raw_Ell'First - 1;
                  K          : Positive := Raw_Ell'First;
               begin
                  while K <= Raw_Ell'Last loop
                     declare
                        Cp_Len      : constant Positive :=
                          UTF8_Cp_Len (Raw_Ell, K);
                        Next        : constant Positive :=
                          (if K + Cp_Len - 1 <= Raw_Ell'Last
                           then K + Cp_Len - 1
                           else Raw_Ell'Last);
                        Candidate_W : constant Natural :=
                          Visible_Width_Narrow
                            (Raw_Ell (Raw_Ell'First .. Next));
                     begin
                        if Candidate_W <= Width then
                           Prefix_End := Next;
                           K := Next + 1;
                        else
                           exit;
                        end if;
                     end;
                  end loop;
                  if Prefix_End >= Raw_Ell'First then
                     return
                       To_String_Type (Raw_Ell (Raw_Ell'First .. Prefix_End));
                  else
                     return Empty_String;
                  end if;
               end;
            end if;

            declare
               Budget        : constant Natural := Width - W_Ell;
               Style         : Ansi_Stack;
               --  Prefix_End: byte index of the last byte to include in Kept.
               --  This includes ANSI bytes but only advances on visible clusters.
               Prefix_End    : Natural := Raw_Text'First - 1;
               --  Visible_Start: first byte of the visible substring (set when
               --  the first non-ANSI byte is encountered).
               Visible_Start : Positive := Raw_Text'First;
               Has_Visible   : Boolean := False;
               II            : Positive := Raw_Text'First;
            begin
               Style :=
                 (Data => [others => (Bytes => [others => ' '], Len => 0)],
                  Top  => 0);

               while II <= Raw_Text'Last loop
                  declare
                     C : constant Character := Raw_Text (II);
                  begin
                     if C = ESC_CHAR then
                        if II < Raw_Text'Last and then Raw_Text (II + 1) = '['
                        then
                           declare
                              J           : Positive := II + 2;
                              Final_Found : Boolean := False;
                              Seq_Start   : constant Positive := II;
                           begin
                              while J <= Raw_Text'Last loop
                                 declare
                                    Bv : constant Natural :=
                                      Character'Pos (Raw_Text (J));
                                 begin
                                    if Bv >= 16#40# and then Bv <= 16#7E# then
                                       Final_Found := True;
                                       J := J + 1;
                                       exit;
                                    end if;
                                    J := J + 1;
                                 end;
                              end loop;
                              if Final_Found then
                                 declare
                                    Seq : constant String :=
                                      Raw_Text (Seq_Start .. J - 1);
                                 begin
                                    if Is_Sgr_Reset (Seq) then
                                       Clear_Stack (Style);
                                    elsif Seq'Length >= 3
                                      and then Seq (Seq'Last) = 'm'
                                    then
                                       Push_Style (Style, Seq);
                                    end if;
                                 end;
                                 --  ANSI bytes extend Prefix_End but do not
                                 --  count toward visible width.
                                 Prefix_End := J - 1;
                                 II := J;
                              else
                                 II := II + 1;
                              end if;
                           end;
                        elsif II < Raw_Text'Last
                          and then Character'Pos (Raw_Text (II + 1)) >= 16#40#
                          and then Character'Pos (Raw_Text (II + 1)) <= 16#5F#
                        then
                           Prefix_End := II + 1;
                           II := II + 2;
                        else
                           II := II + 1;
                        end if;
                     else
                        --  Visible byte: compute width up to end of this code point.
                        declare
                           Cp_Len      : constant Positive :=
                             UTF8_Cp_Len (Raw_Text, II);
                           Next        : constant Positive :=
                             (if II + Cp_Len - 1 <= Raw_Text'Last
                              then II + Cp_Len - 1
                              else Raw_Text'Last);
                           --  Compute width of just the visible portion from
                           --  Visible_Start to Next.
                           Vis_Str     : constant String :=
                             (if Has_Visible
                              then Raw_Text (Visible_Start .. Next)
                              else Raw_Text (II .. Next));
                           Candidate_W : constant Natural :=
                             Visible_Width_Narrow (Vis_Str);
                        begin
                           if Candidate_W <= Budget then
                              if not Has_Visible then
                                 Visible_Start := II;
                                 Has_Visible := True;
                              end if;
                              Prefix_End := Next;
                              II := Next + 1;
                           else
                              exit;
                           end if;
                        end;
                     end if;
                  end;
               end loop;

               declare
                  Kept   : constant String_Type :=
                    (if Prefix_End >= Raw_Text'First
                     then
                       To_String_Type (Raw_Text (Raw_Text'First .. Prefix_End))
                     else Empty_String);
                  Result : String_Type := Concat (Kept, Ellipsis);
               begin
                  if Style.Top > 0 then
                     Result := Concat (Result, To_String_Type (SGR_RESET));
                  end if;
                  return Result;
               end;
            end;
         end;
      end;
   end Truncate;

end Aclida.Reflow;
