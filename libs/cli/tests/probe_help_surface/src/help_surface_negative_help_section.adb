-------------------------------------------------------------------------------
--  Help_Surface_Negative_Help_Section - Must NOT compile (ADR-0036)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: only the shipped aclida_cli library is
--  `with`ed, then the private Help_Section record is named.  The compiler
--  must report it as not visible (llr_12_help.28).

with Aclida.CLI.Help;

procedure Help_Surface_Negative_Help_Section is
   X : access Aclida.CLI.Help.Help_Section;
   pragma Unreferenced (X);
begin
   --@covers llr_12_help.28
   null;
end Help_Surface_Negative_Help_Section;
