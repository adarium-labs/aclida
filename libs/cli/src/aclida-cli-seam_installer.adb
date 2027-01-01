-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Seam_Installer
  with SPARK_Mode, Refined_State => (Installer_State => Current_Installer)
is

   --  The installer of the active seam (process-wide, single task: see the package header of Root_Command).
   Current_Installer : System.Address := System.Null_Address;

   function Installer return System.Address
   is (Current_Installer);

   procedure Set_Installer (Root_Address : System.Address) is
   begin
      Current_Installer := Root_Address;
   end Set_Installer;

   procedure Clear is
   begin
      Current_Installer := System.Null_Address;
   end Clear;

end Aclida.CLI.Seam_Installer;
