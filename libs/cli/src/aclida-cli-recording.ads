-------------------------------------------------------------------------------
--  Aclida.CLI.Recording - Run State of the Recorded Failures (Framework Only)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The state a run keeps of its recorded failures: the recording counter, the
--  list of reported diagnostics, and the operations that only the framework
--  may perform on them.
--
--  @description
--  This is a PRIVATE child of Aclida.CLI: only the bodies of the units under
--  Aclida.CLI (Diagnostics, Context, Hooks, Middleware_Chain.Callbacks,
--  Commands.Root_Command) can name it. An application, a hook or a test cannot
--  with it (the compiler rejects the with clause; see
--  tests/scripts/check_framework_only.sh). That is what keeps the recording
--  numbers of Aclida.CLI.Diagnostics out of reach of client code (human
--  decision 2026-11-14, llr_7_exit_codes.19):
--
--    * Start_Run restarts the numbers, once, at the beginning of each Run. A
--      client that could call it would let a later failure take a lower number
--      than an earlier one.
--    * Restore puts back a list saved earlier, as the framework does when a hook
--      or a middleware raised and its effects are discarded. A client that could
--      call it would replay a cleared report with its old number.
--    * Take_Sequence hands out the numbers.
--
--  The public operations of Aclida.CLI.Diagnostics (Record_Reported, Reported,
--  Clear_Reported, Append_New) are built on this state and give a client no way
--  to choose a number.
--
--  External Effects: None (process-wide state, with the same single-threaded
--                    assumption as Run).
--  SPARK Status:     SPARK_Mode Off.
--
--  Requirements Coverage:
--    - FUNC-DIAG-009: application API  @relation(FUNC-DIAG-009)

with Aclida.CLI.Diagnostics;

private package Aclida.CLI.Recording
  with SPARK_Mode => Off
is

   --  The next recording number of the run: the successor of the last one, which
   --  saturates at the largest number (Diagnostics.Successor).
   function Take_Sequence return Aclida.CLI.Diagnostics.Sequence_Number;

   --  The diagnostics reported during the current run (by handlers, hooks, and the
   --  built-in help command), in the order they were recorded.
   function Reported return Aclida.CLI.Diagnostics.Diagnostic_List;

   --  Record D as a new reported failure: it takes the next number.
   procedure Record_Reported (D : Aclida.CLI.Diagnostics.Diagnostic);

   --  Remove every reported diagnostic. The numbers of the run do not restart.
   procedure Clear_Reported;

   --  Replace the reported list by Saved, a value taken earlier with Reported: the
   --  framework's undo of a hook or a middleware that raised. The entries keep
   --  the numbers they had.
   procedure Restore (Saved : Aclida.CLI.Diagnostics.Diagnostic_List);

   --  Start a run: nothing is reported and the numbers start again.
   procedure Start_Run;

   --  Give D the number Number, taken earlier with Take_Sequence, before the text
   --  of the failure was built: a callback that fails while that text is built
   --  (a translator, T3-11) is then numbered after the failure it accompanies.
   --  Appending D keeps the number (Diagnostics.Append); Append_New would replace
   --  it.  Only the framework can name this package, so no client can choose a
   --  number (llr_7_exit_codes.19, human decision 2026-11-14).
   procedure Set_Sequence
     (D : in out Aclida.CLI.Diagnostics.Diagnostic; Number : Aclida.CLI.Diagnostics.Sequence_Number);

   --  The operation behind Set_Sequence.  The private part of Diagnostic is
   --  visible to Aclida.CLI.Diagnostics only, so its body installs the setter
   --  when it is elaborated; nothing else calls this.
   type Sequence_Setter is
     access procedure (D : in out Aclida.CLI.Diagnostics.Diagnostic; Number : Aclida.CLI.Diagnostics.Sequence_Number);

   procedure Install_Sequence_Setter (Setter : Sequence_Setter);

end Aclida.CLI.Recording;
