-------------------------------------------------------------------------------
--  Aclida_Delimiter_Dispatch_Tests - "--" ends command processing; surplus
--  positional tokens are usage errors
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Delimiter_Dispatch_Tests
--
--  Purpose: AUnit TDD suite for DELIMITER-OPERAND-DISPATCH (KI-002).
--
--  Responsibilities:
--    * Unit tests for the AST delimiter position (Delimiter_Index,
--      Command_Word_Limit, Mark_Delimiter first-call semantics).
--    * Unit tests for Command.Resolve_Command bounded by the delimiter.
--    * Unit tests for Root_Command.Should_Early_Exit stopping at "--".
--    * End-to-end tests through Root_Command.Run (explicit argv): handler
--      spies, captured handles, exit codes, and a translation-callback spy
--      that records the (msgid, ctxt, params) of every emitted message
--      (Run's stderr is not capturable in-process).
--
--  Requirements Coverage:
--    * FUNC-PARSE-006 - Ambiguity Resolution ("--" ends option AND command
--      processing), AC1..AC8.
--      @relation(FUNC-PARSE-006)
--    * FUNC-PARSE-023 - Unexpected Positional Arguments, AC1..AC12.
--      @relation(FUNC-PARSE-023)
--
--  External Effects: Run prints help / diagnostics to stdout / stderr.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Delimiter_Dispatch_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Delimiter_Dispatch_Tests;
