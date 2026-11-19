-------------------------------------------------------------------------------
--  Conversion_Boundary_Negative_With - Negative probe (KI-046 P2-1)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Must not compile: Aclida.CLI.Conversion_Boundary is a private child of
--  Aclida.CLI, and this unit is outside that hierarchy.

with Aclida.CLI.Conversion_Boundary;

procedure Conversion_Boundary_Negative_With is
begin
   null;
end Conversion_Boundary_Negative_With;
