-------------------------------------------------------------------------------
--  Aclida.CLI.User_Code - Abstract state standing for user code (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Why this body exists: the spec states Elaborate_Body, and that aspect
--  requires a package body, so the body is declared here, empty. The spec
--  also states Initializes => null. The combination of Initializes => null,
--  Elaborate_Body and this empty body is the remedy validated for the
--  GNATprove 16 finding on World (the former bodyless package reported it;
--  GNATprove 15 did not).
--
--  Why it is Off: World has no SPARK refinement and nothing executes in it.
--  The body declares nothing and runs nothing, so there is nothing for the
--  proof to analyse. It is part of boundary B-CB-1 (docs/proof/boundaries.md,
--  entry extended 2026-12-01, human decision A1). The trust premise is the
--  same as for B-CB-1: elaboration initializes nothing.

package body Aclida.CLI.User_Code
  with SPARK_Mode => Off
is

end Aclida.CLI.User_Code;
