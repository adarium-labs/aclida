-------------------------------------------------------------------------------
--  Aclida.CLI.Environment.Oversized_Tests - Unit Tests for oversized environment values
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the Oversized class of an environment variable (Q-U3-3,
--  answer A3): the classification on the raw octets at a limit and one above,
--  the text of a Present value (Algorithm R), the decisions of the readers, the
--  diagnostic of a rejected binding, and the completion cursor and shell name.
--
--  @description
--  The ingress limit is Aclida.CLI.Ingress.Argv_Limit, far beyond any value a
--  test can set, so every boundary is driven with a small injected limit
--  (Limit and Limit + 1) through the internal seam. The values are real
--  environment variables, with ill-formed octets (C3 28, E0 80 80, EF BF BD 41 C3).

with AUnit.Test_Suites;

package Aclida.CLI.Environment.Oversized_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.CLI.Environment.Oversized_Tests;
