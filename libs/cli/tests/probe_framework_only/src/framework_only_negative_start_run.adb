-------------------------------------------------------------------------------
--  Framework_Only_Negative_Start_Run - Must NOT compile (llr_7_exit_codes.19)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  A hook (or any client) tries to restart the recording numbers of the run
--  through the public diagnostics API. Start_Run is not part of it: it belongs to
--  the framework.

with Aclida.CLI.Diagnostics;

procedure Framework_Only_Negative_Start_Run is
begin
   Aclida.CLI.Diagnostics.Start_Run;
end Framework_Only_Negative_Start_Run;
