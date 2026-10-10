-------------------------------------------------------------------------------
--  Help_Surface_Negative_Section - Must NOT compile (W2-RL3 R5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: only the shipped aclida_cli library is
--  `with`ed, then the private Section_Vector is named.  The compiler must
--  report it as not visible (Track 2 / A23, W2-RL-005).

with Aclida.CLI.Help;

procedure Help_Surface_Negative_Section is
   Document_Sized : Aclida.CLI.Help.Section_Vector (Aclida.CLI.Help.Max_Sections);
   pragma Unreferenced (Document_Sized);
begin
   --@covers llr_12_help.28
   null;
end Help_Surface_Negative_Section;
