--  Aclida.Terminal - Terminal Output Abstraction (Spec)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Package: Aclida.Terminal
--
--  Purpose:
--    Workspace-wide terminal-output abstraction. Lets help, error, and
--    shell-completion producers (and future prompts / progress
--    consumers) stay in UTF_8_String end-to-end and materialize ANSI
--    escape bytes only at the final Emit boundary. The standard streams
--    are written by Aclida.Terminal.Platform: the buffer text is UTF-8
--    already and written with the OS write primitive, in
--    bounded chunks, so a failed write can report its own errno.
--    Structural fix for the Bucket F bug class (ANSI bytes spliced into
--    text buffers, silently corrupting non-Latin-1 content): the text of a
--    buffer never holds an escape byte.
--
--  Responsibilities:
--    * Provide Terminal_Buffer as the canonical styled-content value:
--      a UTF_8_String text plus a non-nesting, sorted Style_Span vector.
--      USER-COMPOSED UTF_8_String values (Terminal_Buffer.Text and
--      anything passed to Plain / Styled / Concat / Indent /
--      Repeat_Plain) NEVER contain ANSI escape bytes. This is the
--      structural invariant that closes the Bucket F bug class.
--    * Provide pure compositional constructors (Plain, Styled, Concat,
--      Append_Newline, Indent, Repeat_Plain) that return new values.
--    * Provide Display_Width as the v1 width abstraction: the code-point
--      count of the buffer text (an approximation of terminal columns).
--      ANSI bytes are zero-width by construction.  Real column measurement
--      is Aclida.Style.Visible_Width, which the help layout uses.
--    * Snapshot Termicap.Capabilities at Open against the stream that
--      matches the Sink_Kind, honor NO_COLOR, resolve Color_Mode against
--      TTY state once per terminal handle.
--    * Emit Terminal_Buffer values to Stdout, Stderr, or an in-memory
--      Capture sink. The standard streams go through
--      Aclida.Terminal.Platform, which flushes the application's Text_IO
--      buffers, encodes, and writes; the Capture sink stays in memory.
--      ANSI escape sequences produced by Aclida.Style.Prefix_For /
--      Suffix_For are themselves pure-ASCII UTF_8_String values
--      and take the same
--      path as plain content.
--
--  Design Notes:
--    See ADR-0019 (Terminal Output Abstraction with Deferred-Style
--    Buffer) for the rationale and the rejected alternatives. The
--    internal representation is Option A (deferred-style buffer).
--    Options B (Doc tree), C (streaming Put/With_Style), and D (typed
--    event stream) were considered and rejected.
--
--    The package lives as a sibling crate (libs/aclida_terminal/),
--    alongside aclida_style, aclida_reflow, aclida_layout. It is NOT
--    nested inside aclida_cli, so future consumers (aclida_prompts,
--    aclida_progress, downstream user apps) can depend on it without
--    pulling all of aclida_cli.
--
--  External Effects:
--    * Pure (no external effects): Plain, Styled, Concat, "&",
--      Append_Newline, Indent, Repeat_Plain, Display_Width, Kind_Of,
--      Caps, Width, Captured, Render_To_Text.
--    * Reads environment + queries Termicap: Open (reads NO_COLOR,
--      calls Termicap.Capabilities.Get with the stream that matches
--      the Sink_Kind, takes a single snapshot).
--    * Writes via Aclida.Terminal.Platform: Emit, Emit_Line, New_Line,
--      Flush (which flushes the application's Text_IO streams),
--      Flush (writes to stdout, stderr, or an in-memory Capture buffer
--      depending on the handle's Kind). NEVER uses Ada.Text_IO.
--
--  Thread Safety:
--    Terminal_Buffer values are immutable from the caller's view (the
--    pure constructors return new values). Standard-stream I/O through
--    this package (Stdout and Stderr handles) is process-global and NOT
--    task-safe: the last write error (errno and text) and the flush
--    outcome live in package state shared by every handle, so separate
--    handles used from different tasks can overwrite each other's facts.
--    Serialize all standard-stream output externally. A Capture handle
--    touches no such state; only the handle itself is not shareable.
--
--  SPARK Status:
--    Spec: SPARK_Mode => On. Spans are stored in
--    SPARK.Containers.Formal.Unbounded_Vectors (the formal-vector
--    family is SPARK-compatible; Ada.Containers.Vectors is not).
--    Body: implemented, with SPARK_Mode => Off for the whole package body
--    (it is not proved): the I/O subprograms (Emit, Emit_Line, New_Line,
--    Flush), Open (it depends on Termicap, which lacks a SPARK profile in
--    v1) and the buffer operations share that mode.

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.Style;
with Aclida.UTF_8;
with Termicap.Capabilities;

private with Aclida.UTF_8_Storage;

package Aclida.Terminal
  with SPARK_Mode => On
is

   --  ================================================================
   --  1. Styled content value type
   --  ================================================================

   --  A non-nesting, sorted range of styled content within a
   --  Terminal_Buffer.
   --
   --  Start_Offset is a 1-based code-point index into the buffer's Text;
   --  Length is measured in code points; Style names a semantic style
   --  from Aclida.Style.Style_Type (e.g. Section_Header, Literal,
   --  Deprecated_Annotation, Num, ...).
   --
   --  The Start_Offset and Length defaults exist only to satisfy the
   --  SPARK formal-vector element-type contract (every element type
   --  must have default initialization). They are overwritten by the
   --  constructors and never observed by clients.
   --
   --  Invariants enforced by the constructors (proved in T8):
   --    * Spans are sorted by Start_Offset (ascending).
   --    * Spans do not overlap.
   --    * Start_Offset + Length - 1 <= the code-point count of the text.
   --    * Zero-length spans are dropped at construction time.
   type Style_Span is record
      Start_Offset : Positive := 1;
      Length       : Natural := 0;
      Style        : Aclida.Style.Style_Type;
   end record;

   package Style_Span_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Style_Span);

   --  Deferred-style buffer: text plus the set of styled ranges over it.
   --
   --  Designed as the single representation for both small outputs (a
   --  one-line error with three spans) and larger documents (multi-KB
   --  help text with dozens of spans).
   --
   --  Structural invariant: Text NEVER contains ANSI escape bytes.
   --  ANSI escapes are materialized only inside Emit (or
   --  Render_To_Text for tests), pulled from
   --  Aclida.Style.Prefix_For / Suffix_For at write time and pushed
   --  straight to the platform writer.
   --  Terminal_Buffer is private (ADR-0045 section 3, decision B1): its text
   --  is held in Aclida.UTF_8_Storage.Stored_String and its spans are not
   --  reachable except through Span_Count and Span_At.
   type Terminal_Buffer is private;

   --  The text of B, as well-formed UTF-8 with lower bound 1. It never
   --  contains ANSI escape bytes.
   --
   --  @param B The buffer.
   --  @return The text of B.
   function Text (B : Terminal_Buffer) return Aclida.UTF_8.UTF_8_String;

   --  The number of UTF-8 octets of Text (B). O(1): the length of the
   --  stored text, the text itself is not copied.
   --
   --  @param B The buffer.
   --  @return The octet length of Text (B).
   function Byte_Length (B : Terminal_Buffer) return Natural;

   --  The number of lines that Indent prefixes in B: 1 plus the number of
   --  LF octets of B that are not its last octet. 1 for the empty buffer.
   --  O (Byte_Length (B)): the body reads the text through
   --  Aclida.UTF_8_Storage.Value, which copies it once per call, because that
   --  package offers no element or slice access. Byte_Length is O(1). The
   --  Pre and Post of Indent call this function under -gnata only.
   --
   --  @param B The buffer.
   --  @return The number of indent prefixes Indent (B, By) inserts.
   function Indent_Count (B : Terminal_Buffer) return Positive;

   --  @param B The buffer.
   --  @return The number of styled spans of B.
   function Span_Count (B : Terminal_Buffer) return Natural;

   --  The I-th span of B, in ascending Start_Offset order.
   --
   --  @param B The buffer.
   --  @param I The span index, 1 .. Span_Count (B).
   --  @return The span.
   function Span_At (B : Terminal_Buffer; I : Positive) return Style_Span
   with Pre => I <= Span_Count (B);

   --  The empty Terminal_Buffer constant. Used as the seed for fold and
   --  build patterns.
   Empty_Buffer : constant Terminal_Buffer;

   --  ================================================================
   --  2. Pure constructors and combinators
   --  ================================================================

   --  Lift a UTF_8_String to a Terminal_Buffer with no styled spans.
   --
   --  Used for plain text (shell-completion script bodies, error
   --  message body text, separators, etc.).
   --
   --  @param S The text to lift.
   --  @return A Terminal_Buffer whose Text = S and Spans = empty.
   function Plain (S : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer;

   --  Build a single-span Terminal_Buffer carrying Text under Style.
   --
   --  Equivalent to Plain (Text) with one span covering the whole text.
   --
   --  @param Style The semantic style (Aclida.Style.Style_Type).
   --  @param Text  The content to style.
   --  @return A Terminal_Buffer with one span covering the full text.
   function Styled (Style : Aclida.Style.Style_Type; Text : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer;

   --  Compose two buffers in left-to-right order. R's span offsets are
   --  shifted by the code-point count of L's text to remain valid in the
   --  combined buffer.
   --
   --  Time complexity: O (Length (L.Text) + Length (R.Text) + |R.Spans|).
   --  See ADR-0019 "Negative Consequences" for the O(N) discussion.
   --
   --  @param L Left operand.
   --  @param R Right operand.
   --  @return The concatenation L then R.
   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer
   with
     Pre  => Byte_Length (R) <= Natural'Last - Byte_Length (L),
     Post => Byte_Length (Concat'Result) = Byte_Length (L) + Byte_Length (R);

   --  Operator form of Concat.
   function "&" (L, R : Terminal_Buffer) return Terminal_Buffer renames Concat;

   --  Append a single LF code point with no style.
   --
   --  The LF is the single octet ASCII.LF (UTF-8, ADR-0045). The spans
   --  vector is unchanged.
   --
   --  @param B The buffer to extend.
   --  @return B with one trailing LF code point appended.
   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer
   with
     Pre  => Byte_Length (B) < Natural'Last,
     Post => Byte_Length (Append_Newline'Result) = Byte_Length (B) + 1;

   --  Indent every line of B by N space characters. The leading indent
   --  is prepended; an indent is also inserted after every internal LF.
   --
   --  Spans are shifted to account for the inserted spaces. The
   --  inserted spaces themselves carry no style.
   --
   --  @param B  The buffer to indent.
   --  @param By Number of spaces to insert at each line start.
   --  @return The indented buffer.
   function Indent (B : Terminal_Buffer; By : Natural) return Terminal_Buffer
   with
     Pre  => By <= (Natural'Last - Byte_Length (B)) / Indent_Count (B),
     Post => Byte_Length (Indent'Result) = Byte_Length (B) + By * Indent_Count (B);

   --  Build a Terminal_Buffer containing N copies of C with no styled
   --  spans. Useful for separator lines and padding.
   --
   --  @param C The character to repeat.
   --  @param N The number of repetitions (0 yields Empty_Buffer).
   --  @return A buffer with Text = C repeated N times.
   --  @param C The scalar to repeat: exactly one code point, as UTF-8.
   --  @param N  The number of repetitions (0 yields Empty_Buffer).
   --  @return A buffer with Text = C repeated N times.
   function Repeat_Plain (C : Aclida.UTF_8.UTF_8_String; N : Natural) return Terminal_Buffer
   with
     Pre  =>
       C'Length > 0
       and then Aclida.UTF_8.Sequence_Width_At (C, 0) = C'Length
       and then N <= Natural'Last / C'Length,
     Post => Byte_Length (Repeat_Plain'Result) = N * C'Length;

   --  ================================================================
   --  3. Width measurement (consumed by T7 help-layout)
   --  ================================================================

   --  v1 display width of B: a code-point approximation, not a column count.
   --
   --  v1 definition: the number of Unicode code points of B.Text (Length
   --  counts octets, so it is not used here).  It is an approximation of the
   --  column count: a wide or combining character still counts as 1.  The
   --  real terminal-column measurement, which counts wide characters as 2
   --  and ignores ANSI escapes, is Aclida.Style.Visible_Width.  ANSI escape
   --  bytes are zero-width by construction (they never appear in B.Text).
   --  See ADR-0019
   --  "Width / Wrapping Policy" for v1 limitations (CJK fullwidth,
   --  emoji ZWJ sequences, ambiguous-width characters) and the v2 plan
   --  (UAX-11 east-asian-width tables, likely via umwi).
   --
   --  Terminal-column layout (help wrapping and alignment) measures with
   --  Aclida.Style.Visible_Width, not with this function; callers that need
   --  only the code-point count of a buffer use this one.
   --
   --  @param B The buffer to measure.
   --  @return The code-point count of B.Text (v1 approximation of columns).
   function Display_Width (B : Terminal_Buffer) return Natural;

   --  Display width of a bare UTF_8_String (no styled spans).
   --
   --  Same v1 definition as Display_Width (Terminal_Buffer): code-point
   --  count.
   --
   --  @param S The string to measure.
   --  @return The code-point count of S (v1 approximation of columns).
   function Display_Width (S : Aclida.UTF_8.UTF_8_String) return Natural;

   --  ================================================================
   --  4. Sink kind, color mode, terminal handle
   --  ================================================================

   --  Controls when ANSI styling is emitted. See Open below for the full
   --  resolution order (NO_COLOR first, then this knob, then TTY check).
   --
   --    Auto   - emit ANSI iff sink is a TTY and the terminal supports
   --             color (and NO_COLOR is unset). For Capture sinks Auto
   --             resolves to off (Capture is never a TTY).
   --    Always - emit ANSI unconditionally, even on non-TTY sinks and
   --             on Capture sinks. Use for log capture or forced-color
   --             test scenarios. Still overridden by NO_COLOR.
   --    Never  - never emit ANSI, regardless of sink.
   type Color_Mode is (Auto, Always, Never);

   --  Which sink an Open'd Terminal writes to.
   --
   --    Stdout  - standard output, written via Aclida.Terminal.Platform.
   --    Stderr  - standard error, written via Aclida.Terminal.Platform.
   --    Capture - in-memory accumulator on top of UTF_8_String (for
   --              tests; no real I/O). Read the captured UTF_8_String
   --              via Captured. The captured value contains exactly
   --              what would have been written to a Stdout/Stderr sink
   --              with the same Color_Enabled setting, including ANSI
   --              escapes when Color_Enabled is true.
   type Sink_Kind is (Stdout, Stderr, Capture);

   --  An opened terminal handle.
   --
   --  Limited (cannot be copied or assigned) and has an unknown
   --  discriminant in the public view (cannot be declared
   --  uninitialized). Open is the only legitimate constructor.
   type Terminal (<>) is limited private;

   --  Open a terminal handle for the given sink with the given color
   --  policy.
   --
   --  Snapshots Termicap.Capabilities once and resolves the effective
   --  color setting using the following order:
   --
   --    1. NO_COLOR env var non-empty -> color off (overrides everything).
   --    2. Color = Never              -> off.
   --    3. Color = Always             -> on (force, even on non-TTY).
   --    4. Color = Auto               -> on iff sink is a TTY and the
   --                                     terminal supports color.
   --
   --  The Termicap query is made against the stream that matches the
   --  Sink_Kind:
   --
   --    Stdout  -> Termicap.Capabilities.Get (Stream => Stdout)
   --    Stderr  -> Termicap.Capabilities.Get (Stream => Stderr)
   --    Capture -> Termicap.Capabilities.Get (Stream => Stdout) is used
   --               as a benign default (the snapshot does not affect
   --               output -- Capture writes to memory only). TTY_Stdout
   --               will be False in any reasonable test environment, so
   --               Color = Auto resolves to off for Capture.
   --
   --  Mixing sinks (stdout piped, stderr TTY, or vice versa) is
   --  supported by opening separate Terminal handles per sink.
   --
   --  The resolved Color_Enabled flag is stored in the handle and is
   --  NOT re-decided on subsequent Emit calls. Open writes nothing to the
   --  sink, but it is not a pure function: Termicap.Capabilities.Get fills
   --  Termicap's capability cache (running the detection, DA1 probe
   --  included, on the first call), and NO_COLOR is read from the
   --  environment. Hence Side_Effects. SPARK code cannot call it (a function
   --  with side effects may only be called as the right-hand side of an
   --  assignment, and Terminal is limited); open the handle in non-SPARK
   --  code and pass it down.
   --
   --  @param Kind  Which sink to attach to.
   --  @param Color Caller's color preference.
   --  @return A Terminal handle initialized with the snapshot.
   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal
   with Side_Effects;

   --  Pure accessors over the snapshot taken at Open.

   --  @param T The terminal handle.
   --  @return The sink kind selected at Open time.
   function Kind_Of (T : Terminal) return Sink_Kind;

   --  @param T The terminal handle.
   --  @return The Terminal_Capabilities snapshot taken at Open time.
   function Caps (T : Terminal) return Termicap.Capabilities.Terminal_Capabilities;

   --  @param T The terminal handle.
   --  @return The snapshot of Aclida.Defaults.Resolved_Terminal_Width
   --          taken at Open time. Layout consumers should prefer this
   --          over re-querying Defaults so that all width-dependent
   --          rendering inside one Emit campaign uses a coherent value.
   --          See ADR-0019 "Open Questions" for the trade-off against
   --          ADR-0016's per-render resolution.
   function Width (T : Terminal) return Positive;

   --  Read the accumulated UTF_8_String from a Capture sink.
   --
   --  The returned value is exactly the sequence of UTF_8_String chunks
   --  that Emit pushed to the sink during the lifetime
   --  of T. If T was opened with Color_Enabled = True (e.g. Color =>
   --  Always), the returned value contains the pure-ASCII ANSI escape
   --  subsequences produced by Aclida.Style.Prefix_For / Suffix_For,
   --  interleaved with the plain content.
   --
   --  IMPORTANT: do not pass the returned UTF_8_String to Display_Width,
   --  to T7 wrapping primitives, or to any code path that assumes
   --  plain content -- it is the *output* byte stream, not user-
   --  composable text. For tests that want plain text only, open the
   --  capture sink with Color => Never.
   --
   --  Preconditions:
   --    * Kind_Of (T) = Capture.
   --
   --  @param T A Terminal opened with Kind = Capture.
   --  @return The captured UTF_8_String (content interleaved with ANSI
   --          escapes when Color_Enabled was true at Open time).
   function Captured (T : Terminal) return Aclida.UTF_8.UTF_8_String
   with Pre => Kind_Of (T) = Capture;

   --  ================================================================
   --  5. Emit -- the encoding boundary
   --  ================================================================

   --  Emit B to T. For Stdout and Stderr sinks this is the sole point
   --  at which ANSI escape sequences are pushed to the underlying
   --  the platform writer.
   --
   --  Algorithm (T8):
   --    When Color_Enabled in T, Background := Resolve_Background_Mode
   --    (B, T.Caps_Snapshot) once (detection only if an adaptive span
   --    is emitted in color), else Unknown.
   --    For each plain run in B (uncovered range of B.Text), call
   --    Platform.Write_All (Sink, Run_Content) (encoded bytes).
   --    For each styled span in B (only if Color_Enabled in T):
   --      1. Platform.Write_All (Sink,
   --           Aclida.Style.Prefix_For (Span.Style, T.Caps_Snapshot,
   --                                    Background));
   --      2. Platform.Write_All (Sink, Span_Content);
   --      3. Platform.Write_All (Sink,
   --           Aclida.Style.Suffix_For (Span.Style, T.Caps_Snapshot,
   --                                    Background));
   --    When Color_Enabled is False, the styled-span loop reduces to a
   --    single Put of Span_Content (Prefix_For / Suffix_For are not
   --    called).
   --
   --  Invariant: user-composed UTF_8_String values (B.Text, anything
   --  passed to Plain / Styled / Concat / etc.) never contain ANSI
   --  escape bytes. The pure-ASCII ANSI subsequences returned by
   --  Aclida.Style.Prefix_For / Suffix_For are produced and consumed
   --  inside Emit only; they are never measured, wrapped, sliced, or
   --  stored in a Terminal_Buffer.
   --
   --  For Capture sinks the same writes target an in-memory
   --  UTF_8_String accumulator (see the Captured / Capture documentation
   --  above) instead of a real stream. No call to Ada.Text_IO is
   --  made anywhere in this package.
   --
   --  @param T The terminal to write to.
   --  @param B The buffer to emit.
   procedure Emit (T : in out Terminal; B : Terminal_Buffer);

   --  Emit B followed by a single LF.
   --
   --  Equivalent to Emit (T, Append_Newline (B)).
   --
   --  @param T The terminal to write to.
   --  @param B The buffer to emit.
   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer);

   --  Emit Count LF code points with no style.
   --
   --  @param T     The terminal to write to.
   --  @param Count Number of newlines to emit.
   procedure New_Line (T : in out Terminal; Count : Positive := 1);

   --  Flush the application's buffered output to the OS.
   --
   --  Aclida itself writes with write(), so it holds no buffer. Ada.Text_IO,
   --  Ada.Wide_Text_IO and Ada.Wide_Wide_Text_IO do, per stream, and a caller
   --  that writes through them may want those bytes visible now. This
   --  procedure pumps all three flavours on both standard streams, whatever
   --  T is: the sink is a process-wide resource.
   --
   --  @param T The terminal whose output should be flushed (unused: the
   --           flush covers every standard stream).
   procedure Flush (T : in out Terminal);

   --  Whether the consumer of T's stream is gone.
   --
   --  A reader that closes early (`prog | head -1`) is normal Unix usage,
   --  not an error of the program: when the failed write's errno is EPIPE,
   --  T stops writing, no diagnostic is emitted, and this reports True so
   --  the caller can end the run quietly (llr_39_nfr.8). Any other errno is
   --  a real I/O failure and is reported by Write_Failed instead. The state
   --  belongs to the handle: once set, later writes on T return at once.
   --
   --  @param T The terminal handle.
   --  @return True once a write on T has lost its consumer.
   function Broken_Pipe (T : Terminal) return Boolean;

   --  Whether a write on T failed for an OS reason other than a lost reader.
   --
   --  The errno was neither EPIPE nor classifiable: the output was not
   --  delivered (a full disk on a redirected stdout, an I/O error, a closed
   --  descriptor). The run must report it (llr_39_nfr.9) instead of ending
   --  quietly. The state belongs to the handle, like Broken_Pipe; once set,
   --  later writes on T return at once.
   --
   --  @param T The terminal handle.
   --  @return True once a write on T failed on a real OS error.
   function Write_Failed (T : Terminal) return Boolean;

   --  Whether bytes the APPLICATION had buffered were lost on T's stream.
   --
   --  The flush that precedes a framework write can itself fail. If the
   --  stream is gone the following write fails with EPIPE and nothing needs
   --  reporting, but if the write then succeeds the handler's buffered bytes
   --  were dropped while the stream still worked: that must not be silent
   --  (llr_39_nfr.9). This flag is set in exactly that case; the run prints
   --  the "buffered output" diagnostic for it.
   --
   --  @param T The terminal handle.
   --  @return True when a flush lost application bytes on T.
   function Buffered_Output_Lost (T : Terminal) return Boolean;

   --  Clear the recorded failure state of T.
   --
   --  The state is sticky so a broken stream is not hammered, which is what a
   --  one-shot CLI wants. A host that runs several commands in one process
   --  (an embedder, a test suite) starts each run from a clean slate with
   --  this; a real process never needs it. Nothing is written.
   --
   --  @param T The terminal handle.
   procedure Reset_Failures (T : in out Terminal);

   --  The OS description of that failure, as strerror() gave it.
   --
   --  Captured at the failing write (the errno is read there, before any
   --  other library call can overwrite it), so it stays accurate however
   --  long the run goes on. Meaningful only while Write_Failed (T) is true.
   --  Empty when the platform has no errno adapter or the OS has no text.
   --
   --  @param T The terminal handle.
   --  @return The OS message, or "".
   function Write_Failure_Message (T : Terminal) return String;

   --  The numeric errno of that failure, 0 without an errno adapter.
   --
   --  @param T The terminal handle.
   --  @return The errno value, or 0.
   function Write_Failure_Number (T : Terminal) return Integer;

   --  ================================================================
   --  6. Test-only pure render
   --  ================================================================

   --  Render B against a caller-supplied Caps snapshot, returning the
   --  UTF_8_String that Emit would have pushed through
   --  the platform writer to a Stdout / Stderr sink configured under
   --  the same Caps (ANSI escapes interleaved when Caps allows color,
   --  plain content otherwise).
   --
   --  Equivalent in observable result to Open (Capture, Always) +
   --  Emit (..., B) + Captured (...), but with explicit Caps and
   --  Background (no Termicap query, no NO_COLOR consultation, no
   --  background-mode detection) and no Terminal handle. A pure function:
   --  everything it reads is a parameter. Intended for AUnit tests that
   --  want deterministic, environment-independent comparisons, and for
   --  callers that render a buffer to a UTF_8_String.
   --
   --  Background is the terminal background mode used to resolve the
   --  Adaptive_Color channels of the span styles (see
   --  Aclida.Style.Render). Pass Resolve_Background_Mode (B, Caps) to get
   --  the bytes Emit would produce on the live terminal, or a fixed mode
   --  for reproducible output. It is ignored when no span style is
   --  adaptive (Needs_Background_Mode (B, Caps) = False).
   --
   --  Like Captured, the returned UTF_8_String is OUTPUT bytes, not
   --  user-composable text -- do not measure it with Display_Width or
   --  feed it to wrapping primitives.
   --
   --  @param B          The buffer to render.
   --  @param Caps       The terminal capabilities to render against.
   --  @param Background The resolved terminal background mode.
   --  @return The rendered UTF_8_String (interleaved content + ANSI).
   function Render_To_Text
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String;

   --  True iff rendering B under Caps consults the background mode: some
   --  non-empty span has a style for which
   --  Aclida.Style.Needs_Background_Mode (Style, Caps) holds.
   --
   --  @param B    The buffer to render.
   --  @param Caps The terminal capabilities to render against.
   --  @return Whether Render_To_Text depends on its Background.
   function Needs_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean;

   --  Aclida.Style.Current_Background_Mode when Needs_Background_Mode (B,
   --  Caps), else Unknown without touching the detection cache. The one
   --  detecting call of the render path: resolve once, then render with
   --  Render_To_Text. A function with side effects (detection
   --  cache, possible OSC 11 probe): SPARK callers write
   --  Mode := Resolve_Background_Mode (B, Caps);
   --
   --  @param B    The buffer to render.
   --  @param Caps The terminal capabilities to render against.
   --  @return The background mode to pass to Render_To_Text.
   function Resolve_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Aclida.Style.Background_Mode
   with Side_Effects;

private

   type Terminal_Buffer is record
      Content : Aclida.UTF_8_Storage.Stored_String;
      Spans   : Style_Span_Vectors.Vector;
   end record;

   type Terminal (Kind : Sink_Kind) is limited record
      Caps_Snapshot  : Termicap.Capabilities.Terminal_Capabilities;
      Color_Enabled  : Boolean := False;
      Width_Snapshot : Positive := 80;
      --  A write to this handle saw its reader close the pipe (llr_39_nfr.8).
      --  Set once, never cleared: later writes on this handle return at once.
      Lost_Reader    : Boolean := False;
      --  A flush before a successful write dropped application bytes.
      Flush_Lost     : Boolean := False;
      --  A write to this handle failed on an OS error that is not a lost
      --  reader (llr_39_nfr.9): the run reports it instead of continuing.
      --  The errno is copied here at the failure point, because any later
      --  library call may overwrite it: Write_Failure_Message/Number report
      --  these two fields, not a re-read errno.
      Write_Failure  : Boolean := False;
      Error_Number   : Integer := 0;
      Error_Length   : Natural := 0;
      Error_Text     : String (1 .. 256) := [others => ' '];
      case Kind is
         when Stdout | Stderr =>
            null;

         when Capture =>
            Buffer : Aclida.UTF_8_Storage.Stored_String;
      end case;
   end record;

   Empty_Buffer : constant Terminal_Buffer :=
     (Content => Aclida.UTF_8_Storage.To_Stored (""), Spans => Style_Span_Vectors.Empty_Vector);

end Aclida.Terminal;
