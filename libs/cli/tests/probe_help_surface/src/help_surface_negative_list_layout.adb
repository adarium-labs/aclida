-------------------------------------------------------------------------------
--  Help_Surface_Negative_List_Layout - Must NOT compile (ADR-0036)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: the definition-list layout primitives
--  live in the private child Aclida.CLI.Help.List_Layout, which only the
--  help subsystem and the test seams may name (llr_12_help.28).

with Aclida.CLI.Help.List_Layout;

procedure Help_Surface_Negative_List_Layout is
begin
   --@covers llr_12_help.28
   null;
end Help_Surface_Negative_List_Layout;
