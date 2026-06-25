--  Aclida.Terminal - Terminal Output Abstraction (Body - STUB)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  XXX(t8): every body in this file is a stub. Functions terminate via
--  return-raise expressions (Ada 2012 form) so they satisfy GNAT's
--  required-return rule without ever producing a real value;
--  procedures raise directly. The package compiles so the spec can be
--  referenced by other code and validated by tooling (lsp_diagnostics,
--  alr build). T8 implements the actual behavior according to ADR-0019.
--
--  Body-level SPARK_Mode is Off because every stub raises. T8 lifts the
--  aspect to On at the package level and adds per-subprogram
--  SPARK_Mode => Off on Emit, Emit_Line, New_Line, Flush (I/O) and on
--  Open (Termicap dependency lacks a SPARK profile in v1).
--
--  IMPORTANT for T8: this body must NEVER `with Ada.Text_IO`. All
--  sink writes go through String_Types.Text_IO (the anystrings backend
--  Text_IO entry point) so that I/O semantics follow the active
--  STRING_TYPE configuration. See ADR-0019 anti-pattern #7.

package body Aclida.Terminal
  with SPARK_Mode => Off
is

   --  ----------------------------------------------------------------
   --  Pure constructors and combinators
   --  ----------------------------------------------------------------

   function Plain (S : String_Types.String_Type) return Terminal_Buffer is
      pragma Unreferenced (S);
   begin
      --  XXX(t8): return Terminal_Buffer'(Text => S, Spans => empty)
      --  per ADR-0019 section "API Surface".
      return raise Program_Error
        with "Aclida.Terminal.Plain not implemented (T8, ADR-0019)";
   end Plain;

   function Styled
     (Style : Aclida.Style.Style_Type;
      Text  : String_Types.String_Type) return Terminal_Buffer
   is
      pragma Unreferenced (Style);
      pragma Unreferenced (Text);
   begin
      --  XXX(t8): build a one-span buffer covering Text under Style.
      --  Drop the span if Length (Text) = 0.
      return raise Program_Error
        with "Aclida.Terminal.Styled not implemented (T8, ADR-0019)";
   end Styled;

   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer is
      pragma Unreferenced (L);
      pragma Unreferenced (R);
   begin
      --  XXX(t8): Text := L.Text & R.Text; copy L.Spans; append R.Spans
      --  with Start_Offset shifted by Length (L.Text). Preserve the
      --  sorted, non-overlapping, in-bounds invariants.
      return raise Program_Error
        with "Aclida.Terminal.Concat not implemented (T8, ADR-0019)";
   end Concat;

   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer is
      pragma Unreferenced (B);
   begin
      --  XXX(t8): append a single LF code point to B.Text; spans
      --  unchanged. Use Character_Type'Val (Character'Pos (ASCII.LF)) --
      --  do not assume ASCII.LF has type Character_Type.
      return raise Program_Error
        with "Aclida.Terminal.Append_Newline not implemented "
             & "(T8, ADR-0019)";
   end Append_Newline;

   function Indent
     (B  : Terminal_Buffer;
      By : Natural) return Terminal_Buffer
   is
      pragma Unreferenced (B);
      pragma Unreferenced (By);
   begin
      --  XXX(t8): prepend By spaces and insert By spaces after every
      --  internal LF. Shift every span's Start_Offset to compensate.
      --  Inserted spaces carry no style.
      return raise Program_Error
        with "Aclida.Terminal.Indent not implemented (T8, ADR-0019)";
   end Indent;

   function Repeat_Plain
     (C : String_Types.Character_Type;
      N : Natural) return Terminal_Buffer
   is
      pragma Unreferenced (C);
      pragma Unreferenced (N);
   begin
      --  XXX(t8): build a Terminal_Buffer whose Text is C repeated N
      --  times, with no styled spans. N = 0 returns Empty_Buffer.
      return raise Program_Error
        with "Aclida.Terminal.Repeat_Plain not implemented "
             & "(T8, ADR-0019)";
   end Repeat_Plain;

   --  ----------------------------------------------------------------
   --  Width measurement
   --  ----------------------------------------------------------------

   function Display_Width (B : Terminal_Buffer) return Natural is
      pragma Unreferenced (B);
   begin
      --  XXX(t8) v1: return String_Types.Length (B.Text).
      --  v2 (separate ADR): UAX-11 east-asian-width via umwi.
      return raise Program_Error
        with "Aclida.Terminal.Display_Width (Buffer) not implemented "
             & "(T8, ADR-0019)";
   end Display_Width;

   function Display_Width (S : String_Types.String_Type) return Natural is
   begin
      --  v1 per ADR-0019 "Width / Wrapping Policy": code-point count.
      --  ANSI escape bytes never appear in user-composed String_Type
      --  values, so Length is the correct measure here. v2 will adopt
      --  UAX-11 east-asian-width via umwi inside this function -- the
      --  change stays internal to this package; T7 call-sites see no
      --  churn (FUNC-HELP-001).
      return String_Types.Length (S);
   end Display_Width;

   --  ----------------------------------------------------------------
   --  Sink construction and accessors
   --  ----------------------------------------------------------------

   function Open
     (Kind  : Sink_Kind;
      Color : Color_Mode := Auto) return Terminal
   is
      pragma Unreferenced (Kind);
      pragma Unreferenced (Color);
   begin
      --  XXX(t8): snapshot Termicap.Capabilities.Get (with Stream
      --  matching Kind: Stdout for Stdout sink, Stderr for Stderr
      --  sink, Stdout-default for Capture); resolve Color_Enabled
      --  using the order documented on the spec; snapshot
      --  Aclida.Defaults.Resolved_Terminal_Width; build the
      --  appropriate Terminal variant. No I/O performed here.
      return raise Program_Error
        with "Aclida.Terminal.Open not implemented (T8, ADR-0019)";
   end Open;

   function Kind_Of (T : Terminal) return Sink_Kind is
      pragma Unreferenced (T);
   begin
      --  XXX(t8): return T.Kind.
      return raise Program_Error
        with "Aclida.Terminal.Kind_Of not implemented (T8, ADR-0019)";
   end Kind_Of;

   function Caps
     (T : Terminal) return Termicap.Capabilities.Terminal_Capabilities
   is
      pragma Unreferenced (T);
   begin
      --  XXX(t8): return T.Caps_Snapshot.
      return raise Program_Error
        with "Aclida.Terminal.Caps not implemented (T8, ADR-0019)";
   end Caps;

   function Width (T : Terminal) return Positive is
      pragma Unreferenced (T);
   begin
      --  XXX(t8): return T.Width_Snapshot.
      return raise Program_Error
        with "Aclida.Terminal.Width not implemented (T8, ADR-0019)";
   end Width;

   function Captured (T : Terminal) return String_Types.String_Type is
      pragma Unreferenced (T);
   begin
      --  XXX(t8): return T.Buffer. Pre-condition guarantees
      --  T.Kind = Capture so the variant field is in scope.
      return raise Program_Error
        with "Aclida.Terminal.Captured not implemented (T8, ADR-0019)";
   end Captured;

   --  ----------------------------------------------------------------
   --  Emit -- the encoding boundary
   --  ----------------------------------------------------------------

   procedure Emit (T : in out Terminal; B : Terminal_Buffer) is
      pragma Unreferenced (T);
      pragma Unreferenced (B);
   begin
      --  XXX(t8): walk B.Text and B.Spans together.
      --    For each plain run:
      --      String_Types.Text_IO.Put (Sink, Run_Content);
      --    For each styled span (only when T.Color_Enabled):
      --      String_Types.Text_IO.Put (Sink,
      --        Aclida.Style.Prefix_For (Span.Style, T.Caps_Snapshot));
      --      String_Types.Text_IO.Put (Sink, Span_Content);
      --      String_Types.Text_IO.Put (Sink,
      --        Aclida.Style.Suffix_For (Span.Style, T.Caps_Snapshot));
      --  Sink = Stdout / Stderr file from String_Types.Text_IO, OR a
      --  String_Type accumulator for Capture sinks (use a Put helper
      --  that appends to T.Buffer instead of writing to a file).
      --  NEVER use Ada.Text_IO. NEVER concatenate ANSI bytes into a
      --  user-composed String_Type (B.Text and arguments to the pure
      --  constructors are forever plain).
      raise Program_Error
        with "Aclida.Terminal.Emit not implemented (T8, ADR-0019)";
   end Emit;

   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer) is
      pragma Unreferenced (T);
      pragma Unreferenced (B);
   begin
      --  XXX(t8): Emit (T, B) followed by New_Line (T, 1).
      raise Program_Error
        with "Aclida.Terminal.Emit_Line not implemented "
             & "(T8, ADR-0019)";
   end Emit_Line;

   procedure New_Line (T : in out Terminal; Count : Positive := 1) is
      pragma Unreferenced (T);
      pragma Unreferenced (Count);
   begin
      --  XXX(t8): write Count LF code points with no style through
      --  String_Types.Text_IO.New_Line (or .Put of an LF sequence) for
      --  Stdout/Stderr; append Count LFs to T.Buffer for Capture.
      raise Program_Error
        with "Aclida.Terminal.New_Line not implemented "
             & "(T8, ADR-0019)";
   end New_Line;

   procedure Flush (T : in out Terminal) is
      pragma Unreferenced (T);
   begin
      --  XXX(t8): no-op for Capture; call String_Types.Text_IO.Flush
      --  on the underlying stream for Stdout and Stderr.
      raise Program_Error
        with "Aclida.Terminal.Flush not implemented (T8, ADR-0019)";
   end Flush;

   --  ----------------------------------------------------------------
   --  Test-only pure render
   --  ----------------------------------------------------------------

   function Render_To_String_Type
     (B    : Terminal_Buffer;
      Caps : Termicap.Capabilities.Terminal_Capabilities)
      return String_Types.String_Type
   is
      pragma Unreferenced (B);
      pragma Unreferenced (Caps);
   begin
      --  XXX(t8): same walk as Emit but with the given Caps and
      --  Color_Enabled derived from Caps directly (no env lookup),
      --  writing into a String_Type accumulator and returning it.
      --  Used by AUnit tests that need deterministic, environment-
      --  independent comparison of the bytes Emit would have written.
      return raise Program_Error
        with "Aclida.Terminal.Render_To_String_Type not implemented "
             & "(T8, ADR-0019)";
   end Render_To_String_Type;

end Aclida.Terminal;
