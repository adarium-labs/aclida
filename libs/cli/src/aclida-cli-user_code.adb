-------------------------------------------------------------------------------
--  Aclida.CLI.User_Code - Abstract state standing for user code (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Why this body exists: GNATprove 16 needs the package to state that it
--  initializes nothing for its External abstract state, so the spec states
--  Initializes => null. The spec also states Elaborate_Body, and that aspect
--  requires a package body, so the body is declared here, empty.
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
