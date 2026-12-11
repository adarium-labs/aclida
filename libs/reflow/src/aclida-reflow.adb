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
--  Internal organisation (all nested inside this body — no separate .ads/.adb):
--    Ansi_Helper  — CSI/Fe tokeniser, active-style stack, reset detection.
--    Tokeniser    — Word / Whitespace_Run / Ansi_Escape token stream with tab
--                   expansion and CRLF normalisation.
--    Greedy_Wrap  — Per-line accumulator, indent application, line assembly.

with Ada.Characters.Latin_1;
with Aclida.UTF_8_Storage;
with Umwi;

use Aclida.UTF_8_Storage;

package body Aclida.Reflow is

   ---------------------------------------------------------------------------
   --  Shared constants
   ---------------------------------------------------------------------------

   ESC_CHAR : constant Character := Ada.Characters.Latin_1.ESC;
   LF_CHAR  : constant Character := Ada.Characters.Latin_1.LF;

   --  Octet concatenation: the body works on UTF-8 octets end to end.
   function Concat (Left, Right : String) return String
   is (Left & Right);

   function Is_Empty (Item : String) return Boolean
   is (Item'Length = 0);

   --  Builds the record of Make_Wrap_Options; the indents are stored as octets.
   function Make_Wrap_Options
     (Width             : Positive := 80;
      Initial_Indent    : Aclida.UTF_8.UTF_8_String := "";
      Subsequent_Indent : Aclida.UTF_8.UTF_8_String := "";
      Tab_Width         : Positive := 8;
      Break_On_Hyphens  : Boolean := True;
      Preserve_Ansi     : Boolean := True;
      Ambiguous_Wide    : Boolean := False;
      Long_Word_Policy  : Long_Word_Mode := Overflow) return Wrap_Options is
   begin
      return
        (Width             => Width,
         Initial_Indent    => To_Stored (Initial_Indent),
         Subsequent_Indent => To_Stored (Subsequent_Indent),
         Tab_Width         => Tab_Width,
         Break_On_Hyphens  => Break_On_Hyphens,
         Preserve_Ansi     => Preserve_Ansi,
         Ambiguous_Wide    => Ambiguous_Wide,
         Long_Word_Policy  => Long_Word_Policy);
   end Make_Wrap_Options;

   function Width (Options : Wrap_Options) return Positive
   is (Options.Width);
   function Initial_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String
   is (Value (Options.Initial_Indent));
   function Subsequent_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String
   is (Value (Options.Subsequent_Indent));
   function Tab_Width (Options : Wrap_Options) return Positive
   is (Options.Tab_Width);
   function Break_On_Hyphens (Options : Wrap_Options) return Boolean
   is (Options.Break_On_Hyphens);
   function Preserve_Ansi (Options : Wrap_Options) return Boolean
   is (Options.Preserve_Ansi);
   function Ambiguous_Wide (Options : Wrap_Options) return Boolean
   is (Options.Ambiguous_Wide);
   function Long_Word_Policy (Options : Wrap_Options) return Long_Word_Mode
   is (Options.Long_Word_Policy);

   --  The octets of an accumulator (Aclida.UTF_8_Storage: UTF-8 text with a type invariant).
   function Octets (Item : Stored_String) return String
   is (Value (Item));

   --  ESC [ 0 m  (4 bytes)
   SGR_RESET : constant String := [ESC_CHAR, '[', '0', 'm'];

   ---------------------------------------------------------------------------
   --  Visible_Width helpers
   --  @relation(FUNC-REFLOW-050)
   --  @relation(FUNC-REFLOW-051)
   --  @relation(FUNC-REFLOW-052)
   ---------------------------------------------------------------------------

   --  Visible_Width — best-effort, cluster-summing measurement.
   --  Uses Umwi.Clusters rather than Umwi.Count (UTF8_String) because the
   --  legacy Count overload raises Encoding_Error on malformed UTF-8 even
   --  with Reject_Illegal=False (preserved in umwi for backward compat).
   --  The cluster iterator is best-effort and never raises. The umwi
   --  invariant sum(C.Width) = Count(T).Width guarantees byte-for-byte
   --  agreement with the prior measurement on well-formed input.
   function Visible_Width (Raw_Str : String; Ambiguous_Wide : Boolean) return Natural is
      Config : constant Umwi.Configuration :=
        (Context               => (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
         Honor_Emoji_Selectors => True,
         Honor_Emoji_Modifiers => True,
         Reject_Illegal        => False);
      W      : Natural := 0;
   begin
      if Raw_Str'Length = 0 then
         return 0;
      end if;
      for C of Umwi.Clusters (Umwi.UTF8_String (Raw_Str), Config) loop
         W := W + C.Width;
      end loop;
      return W;
   end Visible_Width;

   --  Narrow-only variant for Truncate (FUNC-REFLOW-030, §4.4, OQ-3)
   function Visible_Width_Narrow (Raw_Str : String) return Natural is
   begin
      return Visible_Width (Raw_Str, False);
   end Visible_Width_Narrow;

   --  Cluster_Split: longest cluster-prefix of Word_Bytes whose width <= Budget.
   --  Returns Word_Bytes'First - 1 if no cluster fits.
   function Cluster_Split (Word_Bytes : String; Budget : Natural; Conf : Umwi.Configuration) return Natural is
      Acc  : Natural := 0;
      Last : Natural := Word_Bytes'First - 1;
   begin
      if Word_Bytes'Length = 0 then
         return Last;
      end if;
      for C of Umwi.Clusters (Umwi.UTF8_String (Word_Bytes), Conf) loop
         exit when Acc + C.Width > Budget;
         Last := C.Last_Byte;
         Acc := Acc + C.Width;
      end loop;
      return Last;
   end Cluster_Split;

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
   type Ansi_Stack_Array is array (Ansi_Stack_Index range 1 .. Max_Stack_Depth) of Ansi_Stack_Entry;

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
         Stack.Data (Stack.Top).Bytes (1 .. Len) := Seq (Seq'First .. Seq'First + Len - 1);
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
      --  ESC[m — empty params → reset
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
            --  Empty token or "0…" token
            if Is_Zero and then (not Has_Digit or else J > I) then
               return True;
            end if;
            I := J + 1;
         end;
      end loop;
      return False;
   end Is_Sgr_Reset;

   function Replay_Stack (Stack : Ansi_Stack) return String is
      Result : Stored_String;
   begin
      for K in 1 .. Stack.Top loop
         declare
            E : constant Ansi_Stack_Entry := Stack.Data (K);
         begin
            Append (Result, (E.Bytes (1 .. E.Len)));
         end;
      end loop;
      return Octets (Result);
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
      Pad   : Natural := 0;  --  Tk_Space: spaces of a tab expansion, not written to Expanded
   end record;

   Max_Tokens : constant := 65_536;
   type Token_Array is array (Positive range 1 .. Max_Tokens) of Token;
   type Token_Count is range 0 .. Max_Tokens;

   --  Tokenise Raw into Tokens_Out.  Tabs are expanded in place.  With Write
   --  False only B_Last_Out (the exact expanded length) is computed and
   --  Expanded is not touched; with Write True Expanded (1 .. B_Last_Out) holds
   --  the expanded bytes and token Start/Stop index into it.  Both passes take
   --  the same path, so the length measured first is the length filled.
   --  Ambiguous_Wide controls whether U+xxxx ambiguous-width chars count as 2.
   --  Wide (≥ 2 col) code points are emitted as standalone word tokens so that
   --  adjacent wide clusters are individually breakable (tech-spec §3 / §6.5).
   procedure Tokenise
     (Raw            : String;
      Tab_Width      : Positive;
      Ambiguous_Wide : Boolean;
      Write          : Boolean;
      Tokens_Out     : out Token_Array;
      N_Tokens       : out Token_Count;
      Expanded       : out String;
      B_Last_Out     : out Natural;
      High_Water     : out Natural)
   is
      B_Last : Natural := 0;
      I      : Positive := Raw'First;
      Col    : Natural := 0;
      N      : Token_Count := 0;

      procedure Push (Kind : Token_Kind; S : Positive; E : Natural; Pad : Natural := 0) is
      begin
         if N < Max_Tokens then
            N := N + 1;
            Tokens_Out (Positive (N)) := (Kind => Kind, Start => S, Stop => E, Pad => Pad);
         end if;
      end Push;

      procedure Emit_Char (C : Character) is
      begin
         B_Last := B_Last + 1;
         if B_Last > High_Water then
            High_Water := B_Last;
         end if;
         if Write then
            Expanded (B_Last) := C;
         end if;
      end Emit_Char;

      --  Per-Tokenise umwi configuration (FUNC-REFLOW-051..052).
      Cfg : constant Umwi.Configuration :=
        (Context               => (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
         Honor_Emoji_Selectors => True,
         Honor_Emoji_Modifiers => True,
         Reject_Illegal        => False);

   begin
      N := 0;
      B_Last := 0;
      High_Water := 0;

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
                        --  Unterminated CSI — roll back and drop ESC.
                        B_Last := Seq_Start - 1;
                        I := I + 1;
                     end if;
                  end;
               elsif I < Raw'Last and then Raw (I + 1) in ']' | 'P' | 'X' | '^' | '_' then
                  --  String sequence: OSC (ESC ]), DCS (ESC P), SOS (ESC X),
                  --  PM (ESC ^) or APC (ESC _).  The sequence ends at ST
                  --  (ESC \) and, for OSC only, also at BEL.  The whole
                  --  sequence is one opaque zero-width ANSI token.
                  declare
                     Is_Osc     : constant Boolean := Raw (I + 1) = ']';
                     Seq_Start  : constant Positive := B_Last + 1;
                     J          : Positive := I + 2;
                     Term_Found : Boolean := False;
                  begin
                     Emit_Char (ESC_CHAR);
                     Emit_Char (Raw (I + 1));
                     while J <= Raw'Last loop
                        if Raw (J) = ESC_CHAR and then J < Raw'Last and then Raw (J + 1) = '\' then
                           Emit_Char (ESC_CHAR);
                           Emit_Char ('\');
                           J := J + 2;
                           Term_Found := True;
                           exit;
                        elsif Is_Osc and then Raw (J) = Character'Val (7) then
                           Emit_Char (Character'Val (7));
                           J := J + 1;
                           Term_Found := True;
                           exit;
                        else
                           Emit_Char (Raw (J));
                           J := J + 1;
                        end if;
                     end loop;
                     if Term_Found then
                        Push (Tk_Ansi, Seq_Start, B_Last);
                        I := J;
                     else
                        --  Unterminated string sequence -- roll back and drop ESC.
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
                  --  Stray ESC — drop.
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
                  Pad      : constant Natural := Tab_Width - (Col mod Tab_Width);
                  Ws_Start : constant Positive := B_Last + 1;
               begin
                   --  The pad is counted, not written: the token is empty and carries Pad.
                   --  The column after the tab is a multiple of Tab_Width, so Col = 0.
                   Col := 0;
                   Push (Tk_Space, Ws_Start, B_Last, Pad);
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
                        else
                           --  Non-ASCII byte: delegate to Umwi grapheme cluster
                           --  iterator (handles ZWJ, flags, combining marks,
                           --  ambiguous-wide via Cfg.Context). Lone continuation
                           --  and malformed UTF-8 absorbed as width-1 clusters
                           --  because Cfg.Reject_Illegal = False.
                           declare
                              Cluster   : constant Umwi.UTF8_Grapheme_Cluster :=
                                Umwi.Next_Cluster (Umwi.UTF8_String (Raw), I, Cfg);
                              W         : constant Natural := Cluster.Width;
                              Seq_Start : constant Positive := B_Last + 1;
                           begin
                              if W >= 2 and then B_Last >= Wd_Start then
                                 Col := Col + Wd_Width;
                                 Push (Tk_Word, Wd_Start, B_Last);
                                 for J in Cluster.First_Byte .. Cluster.Last_Byte loop
                                    Emit_Char (Raw (J));
                                 end loop;
                                 I := Cluster.Last_Byte + 1;
                                 Col := Col + W;
                                 Push (Tk_Word, Seq_Start, B_Last);
                                 Already_Pushed := True;
                                 exit;
                              end if;
                              for J in Cluster.First_Byte .. Cluster.Last_Byte loop
                                 Emit_Char (Raw (J));
                              end loop;
                              I := Cluster.Last_Byte + 1;
                              Wd_Width := Wd_Width + W;
                              if W >= 2 then
                                 Col := Col + Wd_Width;
                                 Push (Tk_Word, Wd_Start, B_Last);
                                 Already_Pushed := True;
                                 exit;
                              end if;
                           end;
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
   --  Output sink (B5 capacity).  Wrap_Core and Fill_Core write every output
   --  fragment through Emit.  An emitting sink keeps the text; a counting sink
   --  only adds the length and turns Fits False as soon as the total would
   --  exceed Natural'Last.  Wrap_Fits, Wrap_Bytes, Fill_Fits and Fill_Bytes run
   --  the same traversal as Wrap and Fill, so the measured length is exact by
   --  construction and the result is never allocated while measuring.
   ---------------------------------------------------------------------------

   function Spaces (Count : Long_Long_Integer) return String is (1 .. Natural (Count) => ' ');

   type Out_Sink is record
      Counting : Boolean := False;
      Fits     : Boolean := True;
      Total    : Natural := 0;
      Last     : Character := ' ';
      Buf      : Stored_String;
   end record;

   procedure Emit (Sink : in out Out_Sink; Item : String) is
   begin
      if Item'Length = 0 or else not Sink.Fits then
         return;
      end if;
      if Sink.Counting then
         if Item'Length > Natural'Last - Sink.Total then
            Sink.Fits := False;
            return;
         end if;
      else
         Append (Sink.Buf, Item);
      end if;
      Sink.Total := Sink.Total + Item'Length;
      Sink.Last := Item (Item'Last);
   end Emit;

   --  Emit Count copies of C in one run.  Count is Long_Long_Integer: pending
   --  whitespace (tab pads included) and blank-line runs may exceed Natural'Last,
   --  and a counting sink then turns Fits False without building the run.  One
   --  Append per run keeps the cost linear: each Append checks the whole buffer.
   procedure Emit_Run (Sink : in out Out_Sink; C : Character; Count : Long_Long_Integer) is
   begin
      if Count = 0 or else not Sink.Fits then
         return;
      end if;
      if Sink.Counting then
         if Count > Long_Long_Integer (Natural'Last - Sink.Total) then
            Sink.Fits := False;
            return;
         end if;
      else
         Append (Sink.Buf, (1 .. Natural (Count) => C));
      end if;
      Sink.Total := Sink.Total + Natural (Count);
      Sink.Last := C;
   end Emit_Run;

   ---------------------------------------------------------------------------
   --  Wrap_Core: single-paragraph greedy wrap, written to Sink.
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-011)
   --  @relation(FUNC-REFLOW-012)
   --  @relation(FUNC-REFLOW-013)
   --  @relation(FUNC-REFLOW-014)
   --  @relation(FUNC-REFLOW-015)
   ---------------------------------------------------------------------------

   procedure Wrap_Core
     (Text : String; Options : Wrap_Options; Is_First_Paragraph : Boolean; Sink : in out Out_Sink)
   is
      Init_Indent       : constant String := Octets (Options.Initial_Indent);
      Subs_Indent       : constant String := Octets (Options.Subsequent_Indent);
      First_Line_Indent : constant String := (if Is_First_Paragraph then Init_Indent else Subs_Indent);
      Raw               : constant String (1 .. Text'Length) := Text;

      --  Widths of the indents, measured on the exact indent octets.
      Init_Width : constant Natural := Visible_Width (First_Line_Indent, Options.Ambiguous_Wide);
      Subs_Width : constant Natural := Visible_Width (Subs_Indent, Options.Ambiguous_Wide);

      Toks  : Token_Array;
      N_Tok : Token_Count;

      Is_First_Line : Boolean;

      --  Accumulated visible word content for the current line (excluding indent).
      Line_Buf   : Stored_String;
      --  Visible width of the line; Long_Long_Integer, as leading whitespace (tab pads
      --  included) is counted and not stored.
      Line_Width : Long_Long_Integer;

      --  Pending whitespace between the last word and the next word: a count of
      --  spaces (tab pads included), written only when the next word is placed.
      --  Before the first word it is the leading whitespace of the line.
      Pend_Ws_N : Long_Long_Integer;

      --  Leading part of the line, placed before the first word: the ANSI tokens
      --  seen before the leading whitespace, then that whitespace as a count.
      Head_Buf  : Stored_String;
      Head_Ws_N : Long_Long_Integer;

      --  Pending ANSI sequences that arrived after the last whitespace token.
      Pend_Ansi_Str : Stored_String;

      --  True if we have at least one word already on the current line.
      Has_Word : Boolean;

      Style          : Ansi_Stack;
      Need_Replay    : Boolean;
      Style_In_Line  : Boolean;
      Indent_Emitted : Boolean;
      Pending_Reset_Break : Boolean;

      function Current_Indent_Width return Natural is
      begin
         if Is_First_Line then
            return Init_Width;
         else
            return Subs_Width;
         end if;
      end Current_Indent_Width;

      --  Emit the indent for the current line, then replay style if needed.
      --  Idempotent per line — guarded by Indent_Emitted.
      procedure Emit_Indent_And_Replay is
      begin
         if Indent_Emitted then
            return;
         end if;
         Indent_Emitted := True;
         if Is_First_Line then
            Emit (Sink, First_Line_Indent);
         else
            Emit (Sink, Subs_Indent);
         end if;
         if Need_Replay and then Options.Preserve_Ansi and then Style.Top > 0 then
            Emit (Sink, Replay_Stack (Style));
            Need_Replay := False;
         end if;
      end Emit_Indent_And_Replay;

      --  Flush the current line (no trailing LF).
      procedure Flush_Line is
      begin
         Emit_Indent_And_Replay;
         Emit (Sink, Octets (Head_Buf));
         Emit_Run (Sink, ' ', Head_Ws_N);
         Emit (Sink, Octets (Line_Buf));
         Emit_Run (Sink, ' ', Pend_Ws_N);
         Emit (Sink, Octets (Pend_Ansi_Str));
      end Flush_Line;

      --  Break the current line: emit it, append reset if active-style, add LF.
      procedure Break_Line is
      begin
         Emit_Indent_And_Replay;
         Emit (Sink, Octets (Head_Buf));
         Emit_Run (Sink, ' ', Head_Ws_N);
         Emit (Sink, Octets (Line_Buf));
         if Options.Preserve_Ansi and then Style_In_Line then
            Emit (Sink, SGR_RESET);
         end if;
         Emit (Sink, [1 => LF_CHAR]);
         Is_First_Line := False;
         Line_Buf := To_Stored ("");
         Line_Width := 0;
         Has_Word := False;
         Pend_Ws_N := 0;
         Pend_Ansi_Str := To_Stored ("");
         Head_Buf := To_Stored ("");
         Head_Ws_N := 0;
         Need_Replay := True;
         Style_In_Line := False;
         Indent_Emitted := False;
         Pending_Reset_Break := False;
      end Break_Line;

   begin
      if Raw'Length = 0 then
         return;
      end if;

      --  Two tokenisations of the same text: the first measures the exact
      --  number of expanded octets, the second fills a buffer of that size.
      declare
         No_Text        : String (1 .. 0);
         Count_Last    : Natural;
         Expanded_Peak : Natural;
         Expanded_Last : Natural;
         Write_Peak    : Natural;
      begin
         --  The peak of the write cursor sizes the buffer: a rolled-back
         --  sequence is written before it is dropped (ESC left as text).
         Tokenise
           (Raw, Options.Tab_Width, Options.Ambiguous_Wide, False, Toks, N_Tok, No_Text, Count_Last,
            Expanded_Peak);
         declare
            Exp : String (1 .. Expanded_Peak);
         begin
            Tokenise
              (Raw, Options.Tab_Width, Options.Ambiguous_Wide, True, Toks, N_Tok, Exp, Expanded_Last,
               Write_Peak);

            Is_First_Line := True;
            Line_Buf := To_Stored ("");
            Line_Width := 0;
            Has_Word := False;
            Pend_Ws_N := 0;
            Pend_Ansi_Str := To_Stored ("");
            Head_Buf := To_Stored ("");
            Head_Ws_N := 0;
            Need_Replay := False;
            Style_In_Line := False;
            Indent_Emitted := False;
            Pending_Reset_Break := False;
            Style := (Data => [others => (Bytes => [others => ' '], Len => 0)], Top => 0);

            for Ti in 1 .. Positive (N_Tok) loop
               declare
                  Tok     : constant Token := Toks (Ti);
                  Tok_Str : constant String := (if Tok.Stop >= Tok.Start then Exp (Tok.Start .. Tok.Stop) else "");
               begin
                  case Tok.Kind is

                     when Tk_Ansi =>
                        --  Update style stack.
                        if Options.Preserve_Ansi then
                           if Is_Sgr_Reset (Tok_Str) then
                              Clear_Stack (Style);
                           elsif Tok_Str'Length >= 3 and then Tok_Str (Tok_Str'Last) = 'm' then
                              Push_Style (Style, Tok_Str);
                           end if;
                        end if;
                        --  If we already have a pending whitespace (leading whitespace
                        --  included), this ANSI token goes into the pending-ANSI buffer
                        --  (it travels with the next word).  Otherwise, append directly
                        --  to Line_Buf.
                        if Pend_Ws_N > 0 then
                           Append (Pend_Ansi_Str, (Tok_Str));
                        else
                           Append (Line_Buf, (Tok_Str));
                        end if;
                        --  Mark that a style is now rendered into this line, unless the
                        --  token travels with a later word (pending whitespace after a word).
                        if Options.Preserve_Ansi
                          and then not (Has_Word and then Pend_Ws_N > 0)
                          and then not Is_Sgr_Reset (Tok_Str)
                          and then Tok_Str'Length >= 3
                          and then Tok_Str (Tok_Str'Last) = 'm'
                        then
                           Style_In_Line := True;
                        end if;
                        --  A full SGR reset that closes an active styled span in the
                        --  current line defers an implicit line break until the next
                        --  word arrives.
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
                        if Has_Word then
                           Pend_Ws_N := Pend_Ws_N + Long_Long_Integer (Tok_Str'Length) + Long_Long_Integer (Tok.Pad);
                        elsif Pending_Reset_Break then
                           --  Leading whitespace right after a deferred reset-break:
                           --  discard (it was the separator before the next word).
                           null;
                        else
                           --  No word yet on this line and no deferred break: leading whitespace (tab pads
                           --  included) is counted as pending whitespace; it is written ahead of the first word.
                           Pend_Ws_N := Pend_Ws_N + Long_Long_Integer (Tok_Str'Length) + Long_Long_Integer (Tok.Pad);
                        end if;

                     when Tk_Word =>
                        --  Fire any deferred line break set by a full SGR reset.
                        if Pending_Reset_Break then
                           Pending_Reset_Break := False;
                           Break_Line;
                        end if;
                        declare
                           W        : constant Natural := Visible_Width (Tok_Str, Options.Ambiguous_Wide);
                           Indent_W : constant Natural := Current_Indent_Width;
                           Avail    : constant Natural :=
                             (if Options.Width > Indent_W then Options.Width - Indent_W else 0);
                        begin
                           if not Has_Word then
                              --  First word on this line.  The ANSI tokens before the leading whitespace and the
                              --  whitespace itself (a count) go to Head_Buf and Head_Ws_N, written ahead of the word.
                              Head_Buf := Line_Buf;
                              Head_Ws_N := Pend_Ws_N;
                              Line_Buf := To_Stored (Concat (Octets (Pend_Ansi_Str), (Tok_Str)));
                              Pend_Ws_N := 0;
                              Pend_Ansi_Str := To_Stored ("");
                              Line_Width := Head_Ws_N + Long_Long_Integer (W);
                              Has_Word := True;
                           elsif Long_Long_Integer (Line_Width) + Pend_Ws_N + Long_Long_Integer (W)
                              <= Long_Long_Integer (Avail)
                            then
                               --  Word fits on current line.  Here the pending whitespace is at most
                               --  Avail, so its octets are bounded by the width.
                               Append
                                 (Line_Buf, Concat (Spaces (Pend_Ws_N), Concat (Octets (Pend_Ansi_Str), (Tok_Str))));
                               Line_Width := Line_Width + Pend_Ws_N + Long_Long_Integer (W);
                               Pend_Ws_N := 0;
                              Pend_Ansi_Str := To_Stored ("");
                           else
                              --  Does not fit: dispatch on Long_Word_Policy (FUNC-REFLOW-015).
                              if Options.Long_Word_Policy = Break_Anywhere and then W > Avail then
                                 declare
                                    Word_Cfg       : constant Umwi.Configuration :=
                                      (Context               =>
                                         (if Options.Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
                                       Honor_Emoji_Selectors => True,
                                       Honor_Emoji_Modifiers => True,
                                       Reject_Illegal        => False);
                                    Pos            : Positive := Tok_Str'First;
                                    On_Line_Budget : constant Natural :=
                                      Natural
                                         (Long_Long_Integer'Max
                                            (0,
                                             Long_Long_Integer (Avail) - Long_Long_Integer (Line_Width) - Pend_Ws_N));
                                    First_Split    : constant Natural :=
                                      Cluster_Split (Tok_Str, On_Line_Budget, Word_Cfg);
                                 begin
                                    if Has_Word and then First_Split >= Tok_Str'First then
                                       Append
                                         (Line_Buf,
                                          Concat
                                            (Spaces (Pend_Ws_N),
                                              Concat
                                                (Octets (Pend_Ansi_Str), (Tok_Str (Tok_Str'First .. First_Split)))));
                                        Line_Width :=
                                           Line_Width + Pend_Ws_N
                                           + Long_Long_Integer
                                               (Visible_Width
                                                  (Tok_Str (Tok_Str'First .. First_Split), Options.Ambiguous_Wide));
                                        Pend_Ws_N := 0;
                                       Pend_Ansi_Str := To_Stored ("");
                                       Pos := First_Split + 1;
                                    end if;
                                    while Pos <= Tok_Str'Last loop
                                       Break_Line;
                                       declare
                                          Sub_Split : Natural :=
                                            Cluster_Split (Tok_Str (Pos .. Tok_Str'Last), Avail, Word_Cfg);
                                       begin
                                          if Sub_Split < Pos then
                                             declare
                                                C : constant Umwi.UTF8_Grapheme_Cluster :=
                                                  Umwi.Next_Cluster (Umwi.UTF8_String (Tok_Str), Pos, Word_Cfg);
                                             begin
                                                Sub_Split := C.Last_Byte;
                                             end;
                                          end if;
                                          Emit_Indent_And_Replay;
                                          Line_Buf := To_Stored (Tok_Str (Pos .. Sub_Split));
                                          Line_Width :=
                                             Long_Long_Integer
                                               (Visible_Width (Tok_Str (Pos .. Sub_Split), Options.Ambiguous_Wide));
                                          Has_Word := True;
                                          Pos := Sub_Split + 1;
                                       end;
                                    end loop;
                                 end;
                              else
                                 declare
                                    Saved_Ansi : constant String := Octets (Pend_Ansi_Str);
                                 begin
                                    Break_Line;
                                    if not Indent_Emitted then
                                       Indent_Emitted := True;
                                       if Is_First_Line then
                                          Emit (Sink, First_Line_Indent);
                                       else
                                          Emit (Sink, Subs_Indent);
                                       end if;
                                    end if;
                                    if Options.Preserve_Ansi and then not Is_Empty (Saved_Ansi) then
                                       Emit (Sink, Saved_Ansi);
                                       Need_Replay := False;
                                       Style_In_Line := True;
                                    elsif Options.Preserve_Ansi and then Need_Replay and then Style.Top > 0 then
                                       Emit (Sink, Replay_Stack (Style));
                                       Need_Replay := False;
                                    end if;
                                    Line_Buf := To_Stored (Tok_Str);
                                 end;
                                 Line_Width := Long_Long_Integer (W);
                                 Has_Word := True;
                              end if;
                           end if;
                        end;

                  end case;
               end;
            end loop;

            --  Flush the last (or only) line.
            if Has_Word or else Pend_Ws_N > 0 or else not Is_Empty (Octets (Line_Buf)) then
               --  Trailing whitespace (Pend_Ws_N) gets emitted verbatim.
               Flush_Line;
            end if;
         end;
      end;
   end Wrap_Core;

   ---------------------------------------------------------------------------
   --  Measuring runs (B5 capacity): same traversal as Wrap and Fill.
   ---------------------------------------------------------------------------

   function Measure_Wrap (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Out_Sink is
      Sink : Out_Sink;
   begin
      Sink.Counting := True;
      Wrap_Core (Text, Options, True, Sink);
      return Sink;
   end Measure_Wrap;

   ---------------------------------------------------------------------------
   --  Wrap_Fits, Wrap_Bytes, Wrap
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-017)
   ---------------------------------------------------------------------------

   function Wrap_Fits (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Boolean is
     (Measure_Wrap (Text, Options).Fits);

   function Wrap_Bytes (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Natural is
     (Measure_Wrap (Text, Options).Total);

   function Wrap
     (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options := Make_Wrap_Options) return Aclida.UTF_8.UTF_8_String
   is
      Sink : Out_Sink;
   begin
      Wrap_Core (Text, Options, True, Sink);
      return Value (Sink.Buf);
   end Wrap;

   ---------------------------------------------------------------------------
   --  Fill_Core: multi-paragraph wrap, written to Sink.
   --  @relation(FUNC-REFLOW-020)
   --  @relation(FUNC-REFLOW-021)
   --  @relation(FUNC-REFLOW-022)
   --  @relation(FUNC-REFLOW-024)
   ---------------------------------------------------------------------------

   procedure Fill_Core (Text : String; Options : Wrap_Options; Sink : in out Out_Sink) is
      Raw : constant String (1 .. Text'Length) := Text;
   begin
      if Raw'Length = 0 then
         return;
      end if;

      declare
         --  Lines are read one at a time, in place: Raw (Start .. Stop) is a line
         --  without its LF and without the CR that ends it.  Positions are
         --  Long_Long_Integer, so the index past a final LF cannot overflow.  More
         --  tells whether a line follows the current one; Have whether a line is loaded.
         Pos           : Long_Long_Integer := Long_Long_Integer (Raw'First);
         Start         : Long_Long_Integer := Pos;
         Stop          : Long_Long_Integer := Pos - 1;
         More          : Boolean := False;
         Have          : Boolean := True;
         Is_First_Para : Boolean := True;

         LF_STR : constant String := [1 => LF_CHAR];

         procedure Read_Line is
            K : Long_Long_Integer := Pos;
         begin
            while K <= Long_Long_Integer (Raw'Last) and then Raw (Integer (K)) /= LF_CHAR loop
               K := K + 1;
            end loop;
            Start := Pos;
            Stop := K - 1;
            if Stop >= Start and then Raw (Integer (Stop)) = Character'Val (16#0D#) then
               Stop := Stop - 1;
            end if;
            More := K <= Long_Long_Integer (Raw'Last);
            Pos := K + 1;
         end Read_Line;

         function Is_Blank_Line return Boolean is
         begin
            for K in Start .. Stop loop
               if Raw (Integer (K)) /= ' '
                 and then Raw (Integer (K)) /= Character'Val (16#09#)
                 and then Raw (Integer (K)) /= Character'Val (16#0D#)
               then
                  return False;
               end if;
            end loop;
            return True;
         end Is_Blank_Line;
      begin
         Read_Line;
         while Have loop
            if Is_Blank_Line then
               --  A run of blank lines: one LF per line, emitted as one run.
               declare
                  Blank_Count : Long_Long_Integer := 0;
               begin
                  while Have and then Is_Blank_Line loop
                     Blank_Count := Blank_Count + 1;
                     if More then
                        Read_Line;
                     else
                        Have := False;
                     end if;
                  end loop;
                  Emit_Run (Sink, LF_CHAR, Blank_Count);
               end;
            else
               --  A paragraph: consecutive nonblank lines, joined by LF.  Have is still
               --  True after it when a blank line follows.
               declare
                  Para_Str   : Stored_String;
                  First_Line : Boolean := True;
               begin
                  loop
                     if not First_Line then
                        Append (Para_Str, (LF_STR));
                     end if;
                     First_Line := False;
                     if Start <= Stop then
                        Append (Para_Str, (Raw (Integer (Start) .. Integer (Stop))));
                     end if;
                     if not More then
                        Have := False;
                        exit;
                     end if;
                     Read_Line;
                     exit when Is_Blank_Line;
                  end loop;

                  declare
                     Para_Text : constant String := Octets (Para_Str);
                     Probe     : Out_Sink;
                  begin
                     --  Probe: does the wrapped paragraph emit anything?
                     Probe.Counting := True;
                     Wrap_Core (Para_Text, Options, Is_First_Para, Probe);
                     declare
                        Wrapped_Any : constant Boolean := Probe.Total > 0;
                     begin
                        --  Paragraph separator when the output does not already end with LF.
                        if Wrapped_Any and then Sink.Total > 0 and then Sink.Last /= LF_CHAR then
                           Emit (Sink, LF_STR);
                        end if;
                        Wrap_Core (Para_Text, Options, Is_First_Para, Sink);
                        --  Trailing LF after this paragraph when more lines follow.
                        if Wrapped_Any and then Have then
                           Emit (Sink, LF_STR);
                        end if;
                     end;
                  end;
                  Is_First_Para := False;
               end;
            end if;
         end loop;
      end;
   end Fill_Core;

   function Measure_Fill (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Out_Sink is
      Sink : Out_Sink;
   begin
      Sink.Counting := True;
      Fill_Core (Text, Options, Sink);
      return Sink;
   end Measure_Fill;

   ---------------------------------------------------------------------------
   --  Fill_Fits, Fill_Bytes, Fill
   --  @relation(FUNC-REFLOW-020)
   --  @relation(FUNC-REFLOW-024)
   ---------------------------------------------------------------------------

   function Fill_Fits (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Boolean is
     (Measure_Fill (Text, Options).Fits);

   function Fill_Bytes (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Natural is
     (Measure_Fill (Text, Options).Total);

   function Fill
     (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options := Make_Wrap_Options) return Aclida.UTF_8.UTF_8_String
   is
      Sink : Out_Sink;
   begin
      Fill_Core (Text, Options, Sink);
      return Value (Sink.Buf);
   end Fill;

   ---------------------------------------------------------------------------
   --  Nonblank_Count (llr_34_reflow_indent_dedent.5)
   ---------------------------------------------------------------------------

   function Nonblank_Count (Text : Aclida.UTF_8.UTF_8_String) return Natural is
      Count    : Natural := 0;
      Has_Char : Boolean := False;
   begin
      for C of Text loop
         if C = LF_CHAR then
            if Has_Char then
               Count := Count + 1;
            end if;
            Has_Char := False;
         elsif C /= ' ' and then C /= Character'Val (16#09#) and then C /= Character'Val (16#0D#) then
            Has_Char := True;
         end if;
      end loop;
      if Has_Char then
         Count := Count + 1;
      end if;
      return Count;
   end Nonblank_Count;

   ---------------------------------------------------------------------------
   --  Indent
   --  @relation(FUNC-REFLOW-025)
   ---------------------------------------------------------------------------

   function Indent
     (Text : Aclida.UTF_8.UTF_8_String; Prefix : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      Raw      : constant String (1 .. Text'Length) := Text;
      Pfx_Raw  : constant String (1 .. Prefix'Length) := Prefix;
      Result   : Stored_String;
      I        : Positive := Raw'First;
   begin
      if Raw'Length = 0 then
         return "";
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
                  Append (Result, (Pfx_Raw));
               end if;
            end;

            if L_End >= L_Start then
               Append (Result, (Raw (L_Start .. L_End)));
            end if;

            if I <= Raw'Last and then Raw (I) = LF_CHAR then
               Append (Result, ([1 => LF_CHAR]));
               I := I + 1;
            end if;
         end;

         exit when I > Raw'Last;
      end loop;

      return Octets (Result);
   end Indent;

   ---------------------------------------------------------------------------
   --  Dedent
   --  @relation(FUNC-REFLOW-026)
   --  @relation(FUNC-REFLOW-027)
   --  @relation(FUNC-REFLOW-028)
   ---------------------------------------------------------------------------

   function Dedent (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Raw        : constant String (1 .. Text'Length) := Text;
      Common_Len : Natural := Natural'Last;
      Found_Any  : Boolean := False;
      I          : Positive := Raw'First;
   begin
      if Raw'Length = 0 then
         return "";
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
                        if Raw (K) = ' ' or else Raw (K) = Character'Val (16#09#) then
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
         return Raw;
      end if;

      --  Pass 2: strip Common_Len bytes from each non-empty line.
      declare
         Result : Stored_String;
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
                        Append (Result, (Raw (L_Start .. L_End)));
                     end if;
                  else
                     declare
                        Strip_End : constant Natural := L_Start + Common_Len - 1;
                     begin
                        if Strip_End < L_End then
                           Append (Result, (Raw (Strip_End + 1 .. L_End)));
                        end if;
                     end;
                  end if;
               end;

               if J <= Raw'Last and then Raw (J) = LF_CHAR then
                  Append (Result, ([1 => LF_CHAR]));
                  J := J + 1;
               end if;
            end;

            exit when J > Raw'Last;
         end loop;

         return Octets (Result);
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

   --  Truncate — O(N) cluster-pass implementation (Phase C, tech-spec §4.4 / §12).
   --  Single forward scan interleaves an ANSI tokeniser (for CSI/Fe) with the
   --  umwi grapheme-cluster iterator on visible bytes.  Visible_W is an
   --  incremental accumulator: no per-step re-measurement.  Complexity is
   --  linear in input bytes.
   function Truncate
     (Text : Aclida.UTF_8.UTF_8_String; Width : Positive; Ellipsis : Aclida.UTF_8.UTF_8_String := Default_Ellipsis)
      return Aclida.UTF_8.UTF_8_String
   is
      Raw_Text : constant String (1 .. Text'Length) := Text;
      Raw_Ell  : constant String (1 .. Ellipsis'Length) := Ellipsis;
      Conf     : constant Umwi.Configuration :=
        (Context => Umwi.Narrow, Honor_Emoji_Selectors => True, Honor_Emoji_Modifiers => True, Reject_Illegal => False);
   begin
      if Raw_Text'Length = 0 then
         return "";
      end if;

      declare
         W_Text : constant Natural := Visible_Width_Narrow (Raw_Text);
      begin
         if W_Text <= Width then
            return Raw_Text;
         end if;

         declare
            W_Ell : constant Natural := Visible_Width_Narrow (Raw_Ell);
         begin
            if W_Ell >= Width then
               --  Ellipsis itself is too wide; return the longest cluster-
               --  prefix of the ellipsis whose visible width <= Width.
               --  O(N) via cluster iterator.
               declare
                  Acc        : Natural := 0;
                  Prefix_End : Natural := Raw_Ell'First - 1;
               begin
                  if Raw_Ell'Length = 0 then
                     return "";
                  end if;
                  for C of Umwi.Clusters (Umwi.UTF8_String (Raw_Ell), Conf) loop
                     exit when Acc + C.Width > Width;
                     Prefix_End := C.Last_Byte;
                     Acc := Acc + C.Width;
                  end loop;
                  if Prefix_End >= Raw_Ell'First then
                     return (Raw_Ell (Raw_Ell'First .. Prefix_End));
                  else
                     return "";
                  end if;
               end;
            end if;

            declare
               Budget     : constant Natural := Width - W_Ell;
               Style      : Ansi_Stack;
               Prefix_End : Natural := Raw_Text'First - 1;
               Visible_W  : Natural := 0;
               II         : Positive := Raw_Text'First;
            begin
               Style := (Data => [others => (Bytes => [others => ' '], Len => 0)], Top => 0);

               while II <= Raw_Text'Last loop
                  declare
                     C : constant Character := Raw_Text (II);
                  begin
                     if C = ESC_CHAR then
                        if II < Raw_Text'Last and then Raw_Text (II + 1) = '[' then
                           declare
                              J           : Positive := II + 2;
                              Final_Found : Boolean := False;
                              Seq_Start   : constant Positive := II;
                           begin
                              while J <= Raw_Text'Last loop
                                 declare
                                    Bv : constant Natural := Character'Pos (Raw_Text (J));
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
                                    Seq : constant String := Raw_Text (Seq_Start .. J - 1);
                                 begin
                                    if Is_Sgr_Reset (Seq) then
                                       Clear_Stack (Style);
                                    elsif Seq'Length >= 3 and then Seq (Seq'Last) = 'm' then
                                       Push_Style (Style, Seq);
                                    end if;
                                 end;
                                 Prefix_End := J - 1;
                                 II := J;
                              else
                                 II := II + 1;
                              end if;
                           end;
                        elsif II < Raw_Text'Last and then Raw_Text (II + 1) in ']' | 'P' | 'X' | '^' | '_' then
                           --  String sequence (OSC/DCS/SOS/PM/APC): one opaque
                           --  zero-width token ending at ST (ESC \) or, for
                           --  OSC only, BEL.  Never pushed on the style stack.
                           declare
                              Is_Osc     : constant Boolean := Raw_Text (II + 1) = ']';
                              J          : Positive := II + 2;
                              Term_Found : Boolean := False;
                           begin
                              while J <= Raw_Text'Last loop
                                 if Raw_Text (J) = ESC_CHAR and then J < Raw_Text'Last and then Raw_Text (J + 1) = '\'
                                 then
                                    J := J + 2;
                                    Term_Found := True;
                                    exit;
                                 elsif Is_Osc and then Raw_Text (J) = Character'Val (7) then
                                    J := J + 1;
                                    Term_Found := True;
                                    exit;
                                 else
                                    J := J + 1;
                                 end if;
                              end loop;
                              if Term_Found then
                                 Prefix_End := J - 1;
                                 II := J;
                              else
                                 --  Unterminated string sequence -- drop ESC.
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
                        --  Visible byte: take next cluster, add its width.
                        declare
                           Cl : constant Umwi.UTF8_Grapheme_Cluster :=
                             Umwi.Next_Cluster (Umwi.UTF8_String (Raw_Text), II, Conf);
                        begin
                           exit when Visible_W + Cl.Width > Budget;
                           Visible_W := Visible_W + Cl.Width;
                           Prefix_End := Cl.Last_Byte;
                           II := Cl.Last_Byte + 1;
                        end;
                     end if;
                  end;
               end loop;

               declare
                  Kept   : constant String :=
                    (if Prefix_End >= Raw_Text'First then (Raw_Text (Raw_Text'First .. Prefix_End)) else "");
                  Result : Stored_String := To_Stored (Concat (Kept, Ellipsis));
               begin
                  if Style.Top > 0 then
                     Append (Result, (SGR_RESET));
                  end if;
                  return Octets (Result);
               end;
            end;
         end;
      end;
   end Truncate;

end Aclida.Reflow;
