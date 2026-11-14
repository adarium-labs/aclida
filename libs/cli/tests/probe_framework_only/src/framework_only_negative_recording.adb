-------------------------------------------------------------------------------
--  Framework_Only_Negative_Recording - Must NOT compile (llr_7_exit_codes.19)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  A client names the private package that holds the recording state. It is a
--  private child of Aclida.CLI: only the units under Aclida.CLI can with it.

with Aclida.CLI.Recording;

procedure Framework_Only_Negative_Recording is
begin
   Aclida.CLI.Recording.Start_Run;
end Framework_Only_Negative_Recording;
