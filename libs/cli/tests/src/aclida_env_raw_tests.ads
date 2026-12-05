-------------------------------------------------------------------------------
--  Aclida_Env_Raw_Tests - environment values keep their raw octets (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Binds an environment variable to a constrained-string option or argument and
--  reads the raw value back: a single value is the value's own octets, and a
--  multi-value binding split on ':' gives each field the octets of its own span
--  (ADR-0045 section 4, provenance rule). An argv value still wins over the
--  environment and keeps its own raw octets.

with AUnit.Test_Suites;

package Aclida_Env_Raw_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Env_Raw_Tests;
