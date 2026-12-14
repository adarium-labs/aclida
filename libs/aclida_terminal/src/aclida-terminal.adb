--  Aclida.Terminal - Terminal Output Abstraction (Body)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Body implementation per ADR-0019 ("Terminal Output Abstraction with
--  Deferred-Style Buffer"). The standard streams are written by
--  Aclida.Terminal.Platform (a C helper), the Capture sink to memory; this
--  body never uses Ada.Text_IO nor any other text-IO facade, so no output sits in
--  an Ada buffer where a failed write could not report itself. ANSI escape
--  bytes are produced via Aclida.Style.Prefix_For / Suffix_For and reach the
--  sink as ordinary content; they never enter a user-composed
--  Terminal_Buffer.Content.
--
--  Text is UTF-8 (Aclida.UTF_8.UTF_8_String) at every public boundary and is
--  stored as Aclida.UTF_8_Storage.Stored_String. Span offsets and lengths are
--  code-point counts (ADR-0019, decision O-U4-2): the helpers below move
--  between code points and octets with a monotone cursor.

with Ada.Characters.Latin_1;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Termicap.Color;

with Aclida.Terminal.Platform;

package body Aclida.Terminal
  with SPARK_Mode => Off
is

   use type Termicap.Color.Color_Level;

   package Storage renames Aclida.UTF_8_Storage;

   --  The sinks this package owns are the process's standard streams (plus
   --  the in-memory Capture buffer). A failed write to a standard stream has
   --  two very different meanings (llr_39_nfr.8, .9):
   --    * EPIPE: the reader is gone (`prog | head -1`). Unix convention: stop
   --      quietly, no diagnostic, and let the run report 128 + SIGPIPE.
   --    * any other errno (ENOSPC on `prog > out.json`, EIO, EBADF, ...): the
   --      output was NOT delivered and the user must be told, so the handle
   --      records the failure and the caller turns it into a diagnostic plus
   --      the failure status.
   --  Standard Ada cannot tell them apart, so the write itself goes through
   --  Aclida.Terminal.Platform, whose single C call performs the write and
   --  captures the errno before returning.
   --
   --  No exception is raised on either path (AoRTE). The Capture sink writes
   --  to memory and cannot fail.

   ---------------------------------------------------------------------------
   --  Internal helpers
   ---------------------------------------------------------------------------

   LF_Char : constant Character := Ada.Characters.Latin_1.LF;

   LF_Text : constant Aclida.UTF_8.UTF_8_String := [1 => LF_Char];

   --  Number of code points of a well-formed text.
   function Scalar_Count (S : Aclida.UTF_8.UTF_8_String) return Natural is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      while Offset < S'Length loop
         Offset := Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset);
         Count := Count + 1;
      end loop;
      return Count;
   end Scalar_Count;

   --  Moves Offset (a zero-based octet offset into S) forward over Count code
   --  points of S.
   procedure Skip_Scalars (S : Aclida.UTF_8.UTF_8_String; Offset : in out Natural; Count : Natural) is
   begin
      for I in 1 .. Count loop
         Offset := Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset);
      end loop;
   end Skip_Scalars;

   --  Moves the cursor (Offset zero-based octets, Scalars code points) forward
   --  to Target code points, counting in Lines the LF code points passed. An
   --  LF octet is never part of a multi-octet sequence.
   procedure Advance
     (S       : Aclida.UTF_8.UTF_8_String;
      Offset  : in out Natural;
      Scalars : in out Natural;
      Lines   : in out Natural;
      Target  : Natural) is
   begin
      while Scalars < Target loop
         if S (S'First + Offset) = LF_Char then
            Lines := Lines + 1;
         end if;
         Offset := Offset + Aclida.UTF_8.Sequence_Width_At (S, Offset);
         Scalars := Scalars + 1;
      end loop;
   end Advance;

   --  The SGR prefix and suffix of a style: Aclida.Style returns them as
   --  UTF-8 (sub-lot U4-S), so they are renamings with no conversion.
   function Style_Prefix
     (Style      : Aclida.Style.Style_Type;
      Caps_Snap  : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String
   renames Aclida.Style.Prefix_For;

   function Style_Suffix
     (Style      : Aclida.Style.Style_Type;
      Caps_Snap  : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String
   renames Aclida.Style.Suffix_For;

   --  Read NO_COLOR per the spec at https://no-color.org/ (presence with
   --  a non-empty value disables color). ADR-0019 adopts the "non-empty"
   --  variant so callers can effectively unset NO_COLOR via NO_COLOR=.
   function NO_COLOR_Disabled return Boolean is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      --  @relation(llr_17_env.51)
      --  One read through the ingress seam (A-U3w-4). An absent variable, or an OS failure of the read
      --  read as absent (A-U3w-10), does not disable colour.
      Aclida.OS_Ingress.Read_Environment ("NO_COLOR", Outcome);
      return
        Aclida.OS_Ingress.Environment_Results.Is_Success (Outcome)
        and then Aclida.OS_Ingress_Value.Length (Aclida.OS_Ingress.Environment_Results.Get_Value (Outcome)) > 0;
   end NO_COLOR_Disabled;

   --  Resolve the effective Color_Enabled flag for a sink kind given the
   --  user-supplied policy and the Termicap snapshot. See ADR-0019
   --  "Capability Handling".
   function Resolve_Color_Enabled
     (Kind : Sink_Kind; Color : Color_Mode; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
   begin
      if NO_COLOR_Disabled then
         return False;
      end if;
      case Color is
         when Never  =>
            return False;

         when Always =>
            return True;

         when Auto   =>
            --  Capture sinks are never TTYs and resolve to off under Auto.
            if Kind = Capture then
               return False;
            end if;
            --  Termicap.Capabilities.Get inspects isatty + COLORTERM /
            --  TERM, so a non-TTY sink already gives Caps.Color = None.
            --  Using that as the gate avoids duplicating Termicap's logic.
            return Caps.Color /= Termicap.Color.None;
      end case;
   end Resolve_Color_Enabled;

   --  Record a real (non-EPIPE) write failure together with the facts the
   --  C writer captured inside the failing call: the number and the text are
   --  already saved there, so nothing here depends on the live errno.
   procedure Capture_Write_Failure (T : in out Terminal) is
      Text : constant String := Platform.OS_Text;
   begin
      T.Write_Failure := True;
      T.Error_Number := Platform.OS_Error;
      T.Error_Length := Natural'Min (Text'Length, T.Error_Text'Length);
      --  An empty slice assignment is a no-op: no guard for "no text".
      T.Error_Text (1 .. T.Error_Length) := Text (Text'First .. Text'First + T.Error_Length - 1);
   end Capture_Write_Failure;

   --  Write already-encoded bytes to the handle's stream through the platform
   --  writer, which performs the write and captures the errno in the SAME C
   --  call (see Aclida.Terminal.Platform). Returns True when the stream is
   --  still usable.
   --
   --  A flush that lost application bytes is only benign if the stream is
   --  gone: then the write fails with EPIPE and nothing needs reporting. When
   --  the write succeeds despite it, those bytes were dropped on a live
   --  stream and the loss is recorded for the run to report (llr_39_nfr.9).
   function Write_Bytes (T : in out Terminal; Bytes : String) return Boolean is
      Fd : constant Platform.Stream_Fd :=
        (if T.Kind = Stdout then Platform.Stream_Fd'First else Platform.Stream_Fd'Last);
      use type Platform.Write_Outcome, Platform.Flush_Outcome;
   begin
      case Platform.Write_All (Fd, Bytes) is
         when Platform.Write_Ok          =>
            --  The stream still works, so the output goes on whole; the
            --  application's lost bytes are reported by the run.
            if Platform.Flush_Result (Fd) = Platform.Flush_Lost_Bytes then
               T.Flush_Lost := True;
            end if;
            return True;

         when Platform.Write_Lost_Reader =>
            T.Lost_Reader := True;
            return False;

         when Platform.Write_Error       =>
            Capture_Write_Failure (T);
            return False;
      end case;
   end Write_Bytes;

   --  Upper bound on one write() to a standard stream. Small enough that a
   --  large value is not copied whole into a second buffer and that a
   --  vanished reader is noticed promptly, large enough to stay cheap.
   Write_Chunk_Size : constant := 4096;

   --  Single-point sink write. Routes Item to stdout, stderr, or the
   --  Capture buffer based on T.Kind.
   --
   --  The standard streams go through the platform writer: the octets of
   --  Item are already the exact byte sequence to emit (UTF-8, embedded LFs
   --  included), written by one C call per chunk that captures the errno of
   --  a failure before returning. Nothing else holds buffered
   --  standard-stream output, so the ordering between stdout and stderr and
   --  between the framework and the application is preserved.
   --
   --  EPIPE stops the stream quietly (llr_39_nfr.8); any other errno records
   --  a real write failure (llr_39_nfr.9). Both stop this call, and later
   --  writes on a failed handle return at once.
   procedure Put_To_Sink (T : in out Terminal; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      --  No test for an empty Item: the standard-stream loop below writes
      --  nothing for it and a Capture append is a no-op.
      if T.Lost_Reader or else T.Write_Failure then
         return;
      end if;
      case T.Kind is
         when Stdout | Stderr =>
            --  Written in bounded chunks: a dump larger than the pipe buffer
            --  must reach the OS in several writes so a reader that stops
            --  early is noticed. Chunking keeps the byte order, which is what
            --  the goldens and the interleaving with other streams depend on.
            --  The writes read the result of the flush Emit / New_Line ran
            --  before this call; chunking does not flush again.
            declare
               First : Natural := Item'First;
               Done  : Boolean := False;
            begin
               while not Done and then First <= Item'Last loop
                  declare
                     Last  : constant Natural := Natural'Min (First + Write_Chunk_Size - 1, Item'Last);
                     Alive : constant Boolean := Write_Bytes (T, Item (First .. Last));
                  begin
                     Done := not Alive;
                     First := Last + 1;
                  end;
               end loop;
            end;

         when Capture         =>
            Storage.Append (T.Buffer, Item);
      end case;
   end Put_To_Sink;

   ---------------------------------------------------------------------------
   --  Pure constructors and combinators
   ---------------------------------------------------------------------------

   function Text (B : Terminal_Buffer) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (B.Content);
   end Text;

   function Byte_Length (B : Terminal_Buffer) return Natural is
   begin
      return Storage.Length (B.Content);
   end Byte_Length;

   function Indent_Count (B : Terminal_Buffer) return Positive is
      Text_Value : constant Aclida.UTF_8.UTF_8_String := Storage.Value (B.Content);
      Count      : Positive := 1;
   begin
      for Octet in Text_Value'Range loop
         if Text_Value (Octet) = LF_Char and then Octet < Text_Value'Last then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Indent_Count;

   function Span_Count (B : Terminal_Buffer) return Natural is
   begin
      return Natural (Style_Span_Vectors.Length (B.Spans));
   end Span_Count;

   function Span_At (B : Terminal_Buffer; I : Positive) return Style_Span is
   begin
      return Style_Span_Vectors.Element (B.Spans, I);
   end Span_At;

   function Plain (S : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer is
   begin
      return (Content => Storage.To_Stored (S), Spans => Style_Span_Vectors.Empty_Vector);
   end Plain;

   function Styled (Style : Aclida.Style.Style_Type; Text : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer is
      Result   : Terminal_Buffer := (Content => Storage.To_Stored (Text), Spans => Style_Span_Vectors.Empty_Vector);
      Text_Len : constant Natural := Scalar_Count (Text);
   begin
      if Text_Len > 0 then
         Style_Span_Vectors.Append (Result.Spans, Style_Span'(Start_Offset => 1, Length => Text_Len, Style => Style));
      end if;
      return Result;
   end Styled;

   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer is
      L_Len   : constant Natural := Scalar_Count (Storage.Value (L.Content));
      R_Count : constant Natural := Natural (Style_Span_Vectors.Length (R.Spans));
      Result  : Terminal_Buffer := (Content => L.Content, Spans => L.Spans);
   begin
      Storage.Append (Result.Content, Storage.Value (R.Content));
      for I in 1 .. R_Count loop
         declare
            Span : Style_Span := Style_Span_Vectors.Element (R.Spans, I);
         begin
            Span.Start_Offset := Span.Start_Offset + L_Len;
            Style_Span_Vectors.Append (Result.Spans, Span);
         end;
      end loop;
      return Result;
   end Concat;

   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer is
      Result : Terminal_Buffer := B;
   begin
      Storage.Append (Result.Content, LF_Text);
      return Result;
   end Append_Newline;

   --  Indent: prepend By spaces, insert By spaces after every internal LF.
   --  Spans are shifted to compensate for the inserted spaces. Inserted
   --  spaces carry no style.
   --
   --  A span start moves by By for the leading indent and by By for each LF
   --  before it: the LF octets before the span, counted while the cursor
   --  walks the spans in order.
   function Indent (B : Terminal_Buffer; By : Natural) return Terminal_Buffer is
      Text_Value : constant Aclida.UTF_8.UTF_8_String := Storage.Value (B.Content);
      Pad        : constant Aclida.UTF_8.UTF_8_String := [1 .. By => ' '];
      Result     : Terminal_Buffer := (Content => Storage.To_Stored (Pad), Spans => Style_Span_Vectors.Empty_Vector);
      Run        : Natural := 0;
      Offset     : Natural := 0;
      Scalars    : Natural := 0;
      Lines      : Natural := 0;
   begin
      if By = 0 then
         return B;
      end if;
      if Text_Value'Length = 0 then
         --  Empty buffer becomes a single indent.
         return Result;
      end if;

      --  Text: the pending run is appended whole, up to and including each
      --  LF that is not the last octet, then the indent. Slices end on LF
      --  octets, so every piece is well-formed UTF-8.
      for Octet in 0 .. Text_Value'Length - 1 loop
         if Text_Value (Text_Value'First + Octet) = LF_Char and then Octet < Text_Value'Length - 1 then
            Storage.Append (Result.Content, Text_Value (Text_Value'First + Run .. Text_Value'First + Octet));
            Storage.Append (Result.Content, Pad);
            Run := Octet + 1;
         end if;
      end loop;
      Storage.Append (Result.Content, Text_Value (Text_Value'First + Run .. Text_Value'Last));

      --  Spans: sorted, so the cursor only moves forward. A span is cut after
      --  each LF it contains, so the indent inserted there stays unstyled and
      --  the text after it is styled again. A piece starting at code point P
      --  moves by By for the leading indent and by By for each LF before P.
      for I in 1 .. Natural (Style_Span_Vectors.Length (B.Spans)) loop
         declare
            Span        : constant Style_Span := Style_Span_Vectors.Element (B.Spans, I);
            Span_End    : constant Natural := Span.Start_Offset + Span.Length - 1;
            Piece_Start : Natural := Span.Start_Offset;
            Piece_Lines : Natural;

            procedure Append_Piece (First, Last, Lines_Before : Natural) is
            begin
               Style_Span_Vectors.Append
                 (Result.Spans,
                  Style_Span'
                    (Start_Offset => First + By * (1 + Lines_Before), Length => Last - First + 1, Style => Span.Style));
            end Append_Piece;
         begin
            Advance (Text_Value, Offset, Scalars, Lines, Span.Start_Offset - 1);
            Piece_Lines := Lines;
            for K in Span.Start_Offset .. Span_End loop
               declare
                  Is_LF : constant Boolean := Text_Value (Text_Value'First + Offset) = LF_Char;
               begin
                  Advance (Text_Value, Offset, Scalars, Lines, K);
                  if Is_LF then
                     Append_Piece (Piece_Start, K, Piece_Lines);
                     Piece_Start := K + 1;
                     Piece_Lines := Lines;
                  end if;
               end;
            end loop;
            if Piece_Start <= Span_End then
               Append_Piece (Piece_Start, Span_End, Piece_Lines);
            end if;
         end;
      end loop;
      return Result;
   end Indent;

   function Repeat_Plain (C : Aclida.UTF_8.UTF_8_String; N : Natural) return Terminal_Buffer is
      Result : Terminal_Buffer := Empty_Buffer;
   begin
      for I in 1 .. N loop
         Storage.Append (Result.Content, C);
      end loop;
      return Result;
   end Repeat_Plain;

   ---------------------------------------------------------------------------
   --  Width measurement (v1: code-point count)
   ---------------------------------------------------------------------------

   function Display_Width (B : Terminal_Buffer) return Natural is
   begin
      return Scalar_Count (Storage.Value (B.Content));
   end Display_Width;

   function Display_Width (S : Aclida.UTF_8.UTF_8_String) return Natural is
   begin
      return Scalar_Count (S);
   end Display_Width;

   ---------------------------------------------------------------------------
   --  Sink construction and accessors
   ---------------------------------------------------------------------------

   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal is
      Caps_Snap : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Color_On  : constant Boolean := Resolve_Color_Enabled (Kind, Color, Caps_Snap);
   begin
      case Kind is
         when Stdout  =>
            return
              Terminal'
                (Kind           => Stdout,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' ']);

         when Stderr  =>
            return
              Terminal'
                (Kind           => Stderr,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' ']);

         when Capture =>
            return
              Terminal'
                (Kind           => Capture,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' '],
                 Buffer         => Storage.To_Stored (""));
      end case;
   end Open;

   function Kind_Of (T : Terminal) return Sink_Kind is
   begin
      return T.Kind;
   end Kind_Of;

   function Caps (T : Terminal) return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return T.Caps_Snapshot;
   end Caps;

   function Width (T : Terminal) return Positive is
   begin
      return T.Width_Snapshot;
   end Width;

   function Captured (T : Terminal) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (T.Buffer);
   end Captured;

   ---------------------------------------------------------------------------
   --  Emit -- the encoding boundary
   ---------------------------------------------------------------------------

   --  Shared walker for Emit and Render_To_Text. Iterates the text and the
   --  spans of B in order, invoking Write_Run for each plain run, then the
   --  span's prefix (when colored), span content, and the span's suffix.
   --  The callback shape lets both the I/O sink path (Emit) and the pure
   --  rendering path (Render_To_Text) share the walking logic.
   --
   --  The cursor moves forward over the octets of the text, one code point
   --  at a time, so a span is located from the end of the previous one.
   --  Background is the resolved background mode (Resolve_Background_Mode):
   --  the walk itself never consults the detection cache.
   procedure Walk_Buffer
     (B             : Terminal_Buffer;
      Caps_Snap     : Termicap.Capabilities.Terminal_Capabilities;
      Color_Enabled : Boolean;
      Background    : Aclida.Style.Background_Mode;
      Write_Run     : not null access procedure (Content : Aclida.UTF_8.UTF_8_String))
   is
      Text_Value : constant Aclida.UTF_8.UTF_8_String := Storage.Value (B.Content);
      Span_Total : constant Natural := Natural (Style_Span_Vectors.Length (B.Spans));
      Offset     : Natural := 0;
      Scalars    : Natural := 0;
   begin
      for I in 1 .. Span_Total loop
         declare
            Span       : constant Style_Span := Style_Span_Vectors.Element (B.Spans, I);
            Run_Start  : constant Natural := Offset;
            Span_Start : Natural;
         begin
            Skip_Scalars (Text_Value, Offset, Span.Start_Offset - 1 - Scalars);
            if Run_Start < Offset then
               Write_Run (Text_Value (Text_Value'First + Run_Start .. Text_Value'First + Offset - 1));
            end if;
            Span_Start := Offset;
            Skip_Scalars (Text_Value, Offset, Span.Length);
            Scalars := Span.Start_Offset - 1 + Span.Length;
            if Span.Length > 0 then
               if Color_Enabled then
                  Write_Run (Style_Prefix (Span.Style, Caps_Snap, Background));
               end if;
               Write_Run (Text_Value (Text_Value'First + Span_Start .. Text_Value'First + Offset - 1));
               if Color_Enabled then
                  Write_Run (Style_Suffix (Span.Style, Caps_Snap, Background));
               end if;
            end if;
         end;
      end loop;
      if Offset < Text_Value'Length then
         Write_Run (Text_Value (Text_Value'First + Offset .. Text_Value'Last));
      end if;
   end Walk_Buffer;

   procedure Emit (T : in out Terminal; B : Terminal_Buffer) is

      procedure Write_To_Sink (Content : Aclida.UTF_8.UTF_8_String) is
      begin
         Put_To_Sink (T, Content);
      end Write_To_Sink;

      --  Resolved once per Emit, and only when an adaptive span is emitted
      --  in color (no detection otherwise).
      Background : Aclida.Style.Background_Mode := Aclida.Style.Unknown;
   begin
      if T.Color_Enabled then
         Background := Resolve_Background_Mode (B, T.Caps_Snapshot);
      end if;
      --  ONE flush per Emit, before its first write: the ordering guarantee
      --  is about the boundary between the application's buffers and the
      --  framework's raw writes, which neither chunking nor the styled runs
      --  of Walk_Buffer change. Nothing flushes again until the next Emit.
      if T.Kind /= Capture and then not T.Lost_Reader and then not T.Write_Failure then
         Platform.Flush_Application_Streams;
      end if;
      Walk_Buffer
        (B             => B,
         Caps_Snap     => T.Caps_Snapshot,
         Color_Enabled => T.Color_Enabled,
         Background    => Background,
         Write_Run     => Write_To_Sink'Access);
   end Emit;

   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer) is
   begin
      Emit (T, B);
      New_Line (T, 1);
   end Emit_Line;

   procedure New_Line (T : in out Terminal; Count : Positive := 1) is
   begin
      for I in 1 .. Count loop
         exit when T.Lost_Reader or else T.Write_Failure;
         case T.Kind is
            when Stdout | Stderr =>
               declare
                  Alive : Boolean;
               begin
                  --  New_Line can loop: flush once, on the first iteration.
                  if I = 1 then
                     Platform.Flush_Application_Streams;
                  end if;
                  Alive := Write_Bytes (T, String'(1 => Ada.Characters.Latin_1.LF));
                  exit when not Alive;
               end;

            when Capture         =>
               Storage.Append (T.Buffer, LF_Text);
         end case;
      end loop;
   end New_Line;

   --  Whether a sink write on T hit a closed pipe (llr_39_nfr.8). The run
   --  turns that into a quiet early exit instead of an error.
   function Broken_Pipe (T : Terminal) return Boolean is
   begin
      return T.Lost_Reader;
   end Broken_Pipe;

   --  Whether a sink write on T failed for an OS reason other than EPIPE
   --  (llr_39_nfr.9): the output was not delivered, so the run reports it.
   function Write_Failed (T : Terminal) return Boolean is
   begin
      return T.Write_Failure;
   end Write_Failed;

   --  The OS text of that failure ("No space left on device"), empty when
   --  the OS did not describe it or no failure was recorded. Read it as soon
   --  as Write_Failed is true: it describes the errno of the last failure,
   --  and any further library call may replace it.
   function Buffered_Output_Lost (T : Terminal) return Boolean is
   begin
      return T.Flush_Lost;
   end Buffered_Output_Lost;

   function Write_Failure_Message (T : Terminal) return String is
   begin
      return T.Error_Text (1 .. T.Error_Length);
   end Write_Failure_Message;

   function Write_Failure_Number (T : Terminal) return Integer is
   begin
      return T.Error_Number;
   end Write_Failure_Number;

   procedure Reset_Failures (T : in out Terminal) is
   begin
      T.Lost_Reader := False;
      T.Write_Failure := False;
      T.Flush_Lost := False;
      T.Error_Number := 0;
      T.Error_Length := 0;
   end Reset_Failures;

   procedure Flush (T : in out Terminal) is
      pragma Unreferenced (T);
   begin
      --  This package writes with write(), so it has nothing of its own to
      --  flush. What can still be buffered is the APPLICATION's output
      --  (Ada.Text_IO and its wide variants), so Flush pumps those to the OS:
      --  a caller that wants its own writes on screen before returning gets
      --  exactly that. The same flush runs before every framework write, so
      --  ordering never depends on the caller remembering this call.
      Platform.Flush_Application_Streams;
   end Flush;

   ---------------------------------------------------------------------------
   --  Test-only pure render
   ---------------------------------------------------------------------------

   function Render_To_Text
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String
   is
      Color_Enabled : constant Boolean := Caps.Color /= Termicap.Color.None;
      Result        : Storage.Stored_String := Storage.To_Stored ("");

      procedure Append_To_Result (Content : Aclida.UTF_8.UTF_8_String) is
      begin
         Storage.Append (Result, Content);
      end Append_To_Result;
   begin
      Walk_Buffer
        (B             => B,
         Caps_Snap     => Caps,
         Color_Enabled => Color_Enabled,
         Background    => Background,
         Write_Run     => Append_To_Result'Access);
      return Storage.Value (Result);
   end Render_To_Text;

   function Needs_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
   begin
      for I in 1 .. Natural (Style_Span_Vectors.Length (B.Spans)) loop
         declare
            Span : constant Style_Span := Style_Span_Vectors.Element (B.Spans, I);
         begin
            if Span.Length > 0 and then Aclida.Style.Needs_Background_Mode (Span.Style, Caps) then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Needs_Background_Mode;

   function Resolve_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Aclida.Style.Background_Mode is
   begin
      if Needs_Background_Mode (B, Caps) then
         return Aclida.Style.Current_Background_Mode;
      end if;
      return Aclida.Style.Unknown;
   end Resolve_Background_Mode;

end Aclida.Terminal;
