-------------------------------------------------------------------------------
--  Help_Surface_Negative_Seam - Must NOT compile (W2-RL3 R5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: the test-project-only Help.Test_Seam is
--  not part of the shipped library, so this `with` must be reported as a
--  missing unit (Track 2 / A23, W2-RL-005).

with Aclida.CLI.Help.Test_Seam;

procedure Help_Surface_Negative_Seam is
   Live : constant Natural := Aclida.CLI.Help.Test_Seam.Live_Document_Count;
   pragma Unreferenced (Live);
begin
   --@covers llr_12_help.28
   null;
end Help_Surface_Negative_Seam;
