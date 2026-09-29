--  Shortcut_App - Command handlers of the command-shortcuts example.
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

with Ada.Text_IO; use Ada.Text_IO;

package body Shortcut_App is

   procedure Handle_Remote_Add (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Put_Line
        ("Added remote '"
         & To_Latin_1 (Strings.Get_Value (Remote_Name_Arg))
         & "' -> "
         & To_Latin_1 (Strings.Get_Value (Remote_URL_Arg)));
   end Handle_Remote_Add;

   procedure Handle_Status (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Put_Line ("On branch main, nothing to commit");
   end Handle_Status;

end Shortcut_App;
