-------------------------------------------------------------------------------
--  Aclida.OS_State - Abstract states of the process environment and arguments (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Why this body exists: the spec states Elaborate_Body, which requires a
--  package body. The body declares nothing and runs nothing; it is SPARK_Mode
--  Off because the states have no SPARK refinement (see the specification).

package body Aclida.OS_State
  with SPARK_Mode => Off
is

end Aclida.OS_State;
