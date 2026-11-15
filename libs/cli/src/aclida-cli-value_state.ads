-------------------------------------------------------------------------------
--  Aclida.CLI.Value_State - Command-Line Occurrence State
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Value_State
--
--  Purpose: Defines the per-occurrence state of a captured option, flag or
--           positional argument: whether the command line supplied it, and
--           with which value token (ADR-0043, decisions D1, D9, D15).
--
--  Responsibilities:
--    * Enumerate the four occurrence states, independent of the value source
--      (Aclida.CLI.Value_Source) that says where the bound value came from.
--
--  Design Notes:
--    * Absent: no counted command-line occurrence.
--    * Bare:   an occurrence with no value token (bound from the implicit
--              values, if any; with no implicit value nothing is bound).
--    * Empty:  an occurrence whose value token is the empty string.
--    * Given:  an occurrence whose value token is non-empty (a flag is
--              Given whatever its spelling, --x or --no-x).
--    * The state describes the counted occurrence, never each value: the last
--      occurrence under Last_Wins, the first under Repeatable.
--
--  Requirements Coverage:
--    - llr_4_handler_captured_arg_access.6: value state of a captured handle
--
--  External Effects: None (pure enumeration package)
--  Thread Safety: Not applicable (no state)
--  SPARK Status: Compatible

package Aclida.CLI.Value_State
  with Pure, SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Value State Enumeration
   ---------------------------------------------------------------------------

   --  The occurrence state of a captured handle.  Flags use only Absent and
   --  Given; positionals never use Bare (they have no value-less form).
   type Value_State is
     (Absent,   --  No counted command-line occurrence
      Bare,     --  Occurrence without a value token
      Empty,    --  Occurrence whose value token is ""
      Given);   --  Occurrence whose value token is non-empty (or a flag)

end Aclida.CLI.Value_State;
