-------------------------------------------------------------------------------
--  Aclida_Reflow_Test_Support — Shared helpers for reflow test suites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Test_Support
--
--  Purpose:
--     Provides shared helper subprograms used by all aclida_reflow test suites.
--     Centralises assertion utilities and the byte constants that test bodies
--     compose into UTF-8 text.
--
--  Responsibilities:
--     * Assert_Equal — performs an equality assertion between two String values
--                      with a caller-supplied diagnostic message.
--     * Hex_Dump     — converts a String to a hex-digit diagnostic string
--                      (useful in assertion failure messages).
--     * ESC          — String containing a single ESC (0x1B) byte.
--     * LF           — String containing a single LF (0x0A) byte.
--     * RESET_SEQ    — String ESC[0m (SGR reset, three bytes after ESC).
--
--  Text under test is UTF-8 octets held in plain String values (ADR-0045,
--  U4): a non-ASCII character is written as its octets, for example
--  [Character'Val (16#C3#), Character'Val (16#A9#)] for U+00E9.
--
--  External Effects: None
--  Thread Safety: N/A — pure test support code
--  SPARK Status: Not Applicable

with String_Types;

package Aclida_Reflow_Test_Support is

   ---------------------------------------------------------------------------
   --  Wrap_Options.Initial_Indent and Subsequent_Indent keep the
   --  String_Types.String_Type shape until question Q-U4-1 is decided. These
   --  two helpers are the only test code that names that type.
   ---------------------------------------------------------------------------

   --  The indent value for Text (UTF-8 octets).
   function To_Indent (Text : String) return String_Types.String_Type;

   --  The UTF-8 octets of an indent value.
   function Indent_Octets (Value : String_Types.String_Type) return String;

   ---------------------------------------------------------------------------
   --  Assert that two String values are equal, producing a human-readable
   --  hex-dump diagnostic if they differ.
   --
   --  @param Actual    The actual value produced by the unit under test.
   --  @param Expected  The value asserted to equal Actual.
   --  @param Message   Diagnostic prefix prepended to the failure message.
   ---------------------------------------------------------------------------
   procedure Assert_Equal (Actual : String; Expected : String; Message : String);

   ---------------------------------------------------------------------------
   --  Convert a String to a space-separated hex-byte string for use in
   --  assertion failure messages.  Example: "41 42 1B 5B 30 6D" for "AB\e[0m".
   --
   --  @param Value  The String to render.
   --  @return       A plain Ada String suitable for AUnit.Format / Assert messages.
   ---------------------------------------------------------------------------
   function Hex_Dump (Value : String) return String;

   ---------------------------------------------------------------------------
   --  Pre-built String constants for convenience in test bodies.
   ---------------------------------------------------------------------------

   --  Single ESC byte (0x1B).
   ESC : constant String := ([1 => Character'Val (16#1B#)]);

   --  Single LF byte (0x0A).
   LF : constant String := ([1 => Character'Val (16#0A#)]);

   --  SGR reset sequence: ESC [ 0 m  (four bytes).
   RESET_SEQ : constant String := ([Character'Val (16#1B#), '[', '0', 'm']);

end Aclida_Reflow_Test_Support;
