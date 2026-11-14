-------------------------------------------------------------------------------
--  Framework_Only_Negative_Restore - Must NOT compile (llr_7_exit_codes.19)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  A hook (or any client) tries to put a reported list back with the numbers its
--  entries had, to replay what was cleared. Restore_Reported is not part of the
--  public diagnostics API: the framework undoes a raising hook with its own.

with Aclida.CLI.Diagnostics;

procedure Framework_Only_Negative_Restore is
   List : constant Aclida.CLI.Diagnostics.Diagnostic_List := Aclida.CLI.Diagnostics.Reported;
begin
   Aclida.CLI.Diagnostics.Restore_Reported (List);
end Framework_Only_Negative_Restore;
