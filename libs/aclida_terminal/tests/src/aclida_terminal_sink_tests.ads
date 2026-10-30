-------------------------------------------------------------------------------
--  Aclida.Terminal Standard-Stream Sink Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Drives the real Stdout / Stderr sinks and Aclida.Terminal.Platform through
--  pipes the tests wire onto fd 1 and fd 2: healthy writes, a lost reader
--  (EPIPE), a real write failure (EBADF) and the flush faults. This crate is
--  the one the coverage job counts for aclida_terminal.

with AUnit.Test_Suites;

package Aclida_Terminal_Sink_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Terminal_Sink_Tests;
