-------------------------------------------------------------------------------
--  Aclida.CLI.User_Code - Abstract state standing for user code
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.User_Code
--
--  Purpose: Name, for the proof, everything that user-supplied code (a
--  predicate, a hook, a middleware, a handler) may read or write.
--
--  Design Notes:
--    The state World is External: the proof does not know what it contains
--    and does not analyse any body that touches it. A SPARK subprogram that
--    invokes user code declares Global => (In_Out => User_Code.World).
--
--    Trusted, not proved (boundary B-CB-1, docs/proof/boundaries.md,
--    ADR-0042): callbacks affect only their parameters and World. World
--    excludes library state; the callback's effects are not checked.
--
--    Boundary B-CB-1 (docs/proof/boundaries.md, ADR-0042): the Off dispatch
--    body of Aclida.CLI.Predicate_Handle.Callbacks is not analysed; it is
--    the only place where user code is called from the prerequisite path.
--
--  External Effects: Whatever user code does; modelled as World.
--  Thread Safety:    Not analysed.
--  SPARK Status:     Abstract state only; no subprograms. Initializes => null
--                    states that the package initializes nothing (World is
--                    External, so no elaboration writes it). The body is
--                    empty and SPARK_Mode Off: World has no SPARK refinement
--                    and nothing executes in it (B-CB-1, docs/proof/boundaries.md).

package Aclida.CLI.User_Code
  with SPARK_Mode, Abstract_State => (World with External), Initializes => null, Elaborate_Body
is

end Aclida.CLI.User_Code;
