-------------------------------------------------------------------------------
--  Aclida_Shell_Backend_Tests - Extensible shell backend registry (Spec)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-009)
--
--  AUnit suite for Aclida.CLI.Completion.Shells.Backend / .Registry /
--  .Builtins / .Detect and the Root_Command registration surface
--  (llr_20_shell.32, .39, .41-.49).  A toy, Nushell-like backend defined in
--  the body exercises registration, collision, the pre-Run window, listing
--  order, the registry-aware selector and detection order without touching
--  the four byte-identical built-ins.

with AUnit.Test_Suites;

package Aclida_Shell_Backend_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Shell_Backend_Tests;
