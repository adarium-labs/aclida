-------------------------------------------------------------------------------
--  S1 main: runs the ported middleware tests (S1_Tests)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with S1_Tests;

procedure S1_Middleware_Next is
begin
   S1_Tests.Run_All;
end S1_Middleware_Next;
