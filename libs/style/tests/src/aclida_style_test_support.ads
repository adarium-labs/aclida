-------------------------------------------------------------------------------
--  Aclida_Style_Test_Support — Shared capability construction helpers
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose:
--    Provides a single Make_Caps helper that builds a Terminal_Capabilities
--    snapshot for use in all style test suites, avoiding repetition of
--    fabricated aggregate literals across test bodies.
--
--  Responsibilities:
--    - Build Terminal_Capabilities via Termicap.Capabilities.Assemble
--    - Use conservative defaults for all fields tests do not care about
--    - Accept Color_Level and Hyperlink support as parameters
--
--  SPARK Status: Not SPARK-annotated (test support package).

with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Hyperlinks;

package Aclida_Style_Test_Support is

   --  Build a Terminal_Capabilities snapshot for tests, parameterised by
   --  the Color level, Hyperlink support, and destination TTY state that
   --  the test cares about.  All other fields take conservative defaults:
   --    - TTY_Stdin, TTY_Stderr = False
   --    - Size: 80x24, pixel dimensions 0
   --    - Unicode: Basic
   --    - Identity: Unknown, no multiplexer, empty strings
   --    - DA1: unsupported (Supported => False)
   --
   --  TTY_Stdout / TTY_Stderr model the destination stream: True means the
   --  styled output is written to a terminal, False means it is piped or
   --  captured.  The hyperlink emission gate requires both the destination
   --  stream's TTY flag and Supported.
   function Make_Caps
     (Color_Level   : Termicap.Color.Color_Level := Termicap.Color.True_Color;
      Hyperlink_Sup : Termicap.Hyperlinks.Hyperlinks_Support := Termicap.Hyperlinks.Supported;
      TTY_Stdout    : Boolean := True;
      TTY_Stderr    : Boolean := False)
      return Termicap.Capabilities.Terminal_Capabilities;

end Aclida_Style_Test_Support;
