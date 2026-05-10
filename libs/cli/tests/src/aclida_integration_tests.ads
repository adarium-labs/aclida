-------------------------------------------------------------------------------
--  Aclida_Integration_Tests - End-to-End Integration Tests for Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive integration tests validating end-to-end CLI functionality.
--
--  @description
--  This package provides integration tests that exercise the complete CLI
--  pipeline from raw command-line input through to execution:
--
--  **Test Coverage**:
--    - Parsing -> Validation -> Execution flow
--    - Command resolution with multi-level subcommands
--    - Option parsing (short/long, values, flags)
--    - Direct/Hybrid mode execution
--    - Help system integration
--    - Error system integration
--    - Hooks and middleware execution order
--
--  **MVP Feature Matrix Coverage**:
--    - Command structure: root, subcommands, aliases
--    - Arguments/Options: positional, required/optional, defaults
--    - Validation: type validation, custom validators, relationships
--    - Flags: boolean, negatable, global/persistent
--    - Arity: value constraints, delimiter parsing
--    - Help: generation triggers, format output
--    - Errors: formatting, suggestion integration
--    - Hooks/Middleware: execution order, chaining
--
--  Requirements Coverage:
--    - FUNC-CMD-001 through FUNC-CMD-009 @relation(FUNC-CMD-001) @relation(FUNC-CMD-009)
--    - FUNC-PARSE-001 through FUNC-PARSE-006 @relation(FUNC-PARSE-001) @relation(FUNC-PARSE-006)
--    - FUNC-VAL-001 through FUNC-VAL-005 @relation(FUNC-VAL-001) @relation(FUNC-VAL-005)
--    - FUNC-HELP-001 through FUNC-HELP-004 @relation(FUNC-HELP-001) @relation(FUNC-HELP-004)

--  Requirements Verification:
--    @relation(FUNC-CMD-001)
--    @relation(FUNC-CMD-002)
--    @relation(FUNC-CMD-003)
--    @relation(FUNC-CMD-004)
--    @relation(FUNC-CMD-005)
--    @relation(FUNC-CMD-006)
--    @relation(FUNC-CMD-007)
--    @relation(FUNC-CMD-008)
--    @relation(FUNC-CMD-009)
--    @relation(FUNC-PARSE-001)
--    @relation(FUNC-PARSE-002)
--    @relation(FUNC-PARSE-003)
--    @relation(FUNC-PARSE-004)
--    @relation(FUNC-PARSE-005)
--    @relation(FUNC-PARSE-006)
--    @relation(FUNC-VAL-001)
--    @relation(FUNC-VAL-002)
--    @relation(FUNC-VAL-003)
--    @relation(FUNC-VAL-004)
--    @relation(FUNC-VAL-005)
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-003)
--    @relation(FUNC-HELP-004)

with AUnit.Test_Suites;

package Aclida_Integration_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Integration_Tests;
