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
--     Centralises String_Type construction and assertion utilities so that no
--     raw Ada String literals appear as assertion comparands.
--
--  Responsibilities:
--     * Make_String  — wraps a raw Ada String into a String_Type via To_String_Type.
--     * Assert_Equal — performs an equality assertion between two String_Type values
--                      with a caller-supplied diagnostic message.
--     * Hex_Dump     — converts a String_Type to a hex-digit diagnostic string
--                      (useful in assertion failure messages).
--     * ESC          — String_Type containing a single ESC (0x1B) byte.
--     * LF           — String_Type containing a single LF (0x0A) byte.
--     * RESET_SEQ    — String_Type ESC[0m (SGR reset, three bytes after ESC).
--
--  External Effects: None
--  Thread Safety: N/A — pure test support code
--  SPARK Status: Not Applicable

with String_Types; use String_Types;

package Aclida_Reflow_Test_Support is

   ---------------------------------------------------------------------------
   --  Build a String_Type from a raw Ada String (may contain control chars).
   --
   --  @param Raw  The Ada String to convert.
   --  @return     A String_Type whose byte sequence is identical to Raw.
   ---------------------------------------------------------------------------
   function Make_String (Raw : String) return String_Type;

   ---------------------------------------------------------------------------
   --  Assert that two String_Type values are equal, producing a human-readable
   --  hex-dump diagnostic if they differ.
   --
   --  @param Actual    The actual value produced by the unit under test.
   --  @param Expected  The value asserted to equal Actual.
   --  @param Message   Diagnostic prefix prepended to the failure message.
   ---------------------------------------------------------------------------
   procedure Assert_Equal
     (Actual   : String_Type;
      Expected : String_Type;
      Message  : String);

   ---------------------------------------------------------------------------
   --  Convert a String_Type to a space-separated hex-byte string for use in
   --  assertion failure messages.  Example: "41 42 1B 5B 30 6D" for "AB\e[0m".
   --
   --  @param Value  The String_Type to render.
   --  @return       A plain Ada String suitable for AUnit.Format / Assert messages.
   ---------------------------------------------------------------------------
   function Hex_Dump (Value : String_Type) return String;

   ---------------------------------------------------------------------------
   --  Pre-built String_Type constants for convenience in test bodies.
   ---------------------------------------------------------------------------

   --  Single ESC byte (0x1B).
   ESC : constant String_Type :=
     To_String_Type ([1 => Character'Val (16#1B#)]);

   --  Single LF byte (0x0A).
   LF : constant String_Type :=
     To_String_Type ([1 => Character'Val (16#0A#)]);

   --  SGR reset sequence: ESC [ 0 m  (four bytes).
   RESET_SEQ : constant String_Type :=
     To_String_Type
       ([Character'Val (16#1B#), '[', '0', 'm']);

end Aclida_Reflow_Test_Support;
