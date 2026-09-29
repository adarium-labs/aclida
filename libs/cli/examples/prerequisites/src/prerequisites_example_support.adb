-------------------------------------------------------------------------------
--  Prerequisites Example Support - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Directories;
with Ada.Environment_Variables;

package body Prerequisites_Example_Support is

   function Session_File_Path return String
   is (if Ada.Environment_Variables.Exists ("ACLIDA_SESSION_FILE")
       then Ada.Environment_Variables.Value ("ACLIDA_SESSION_FILE")
       else "/tmp/aclida_session.txt");

   procedure Handle_Login (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Session_File_Path);
      Ada.Text_IO.Put_Line (File, "logged_in=true");
      Ada.Text_IO.Close (File);
      Ada.Text_IO.Put_Line ("Created session at " & Session_File_Path);
   end Handle_Login;

   procedure Handle_Publish (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ada.Text_IO.Put_Line ("Publishing artifact...");
   end Handle_Publish;

   procedure Handle_Logout (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      if Ada.Directories.Exists (Session_File_Path) then
         Ada.Directories.Delete_File (Session_File_Path);
         Ada.Text_IO.Put_Line ("Removed session");
      else
         Ada.Text_IO.Put_Line ("No session to remove");
      end if;
   end Handle_Logout;

end Prerequisites_Example_Support;
