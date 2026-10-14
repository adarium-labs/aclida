-------------------------------------------------------------------------------
--  Help_Surface_Negative_Example_Vector - Must NOT compile (A8)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: only the shipped aclida_cli library is
--  `with`ed, then the private Example_Vector is named.  Examples are read
--  one at a time through Root_Command.Example_Count / Example_At (A8); the
--  compiler must report the collection as not visible (llr_12_help.18/.27).

with Aclida.CLI.Help;

procedure Help_Surface_Negative_Example_Vector is
   X : access Aclida.CLI.Help.Example_Vector;
   pragma Unreferenced (X);
begin
   --@covers llr_12_help.27
   null;
end Help_Surface_Negative_Example_Vector;
