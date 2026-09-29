-------------------------------------------------------------------------------
--  Prerequisites Example Support - Simple handlers for login-gated publish
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Prerequisites_Example_Support
--
--  Purpose: Hold the command handlers and session path for the prerequisites
--  example.
--
--  Responsibilities:
--    * Define the session file path used by the login/logout/publish commands.
--    * Implement handlers that create, require, and remove the session file.
--
--  External Effects: Creates and deletes the session file
--                    ($ACLIDA_SESSION_FILE, default /tmp/aclida_session.txt).
--  Thread Safety:    Not thread-safe; example-only.

with Aclida.CLI.Context;
with String_Types; use String_Types;

package Prerequisites_Example_Support is

   package Ctx renames Aclida.CLI.Context;

   --  Path to the session file created by login and checked by publish:
   --  $ACLIDA_SESSION_FILE when set (tests point it at a scratch file),
   --  /tmp/aclida_session.txt otherwise.
   function Session_File_Path return String;

   --  Create a session file so publish can succeed.
   procedure Handle_Login (Context : in out Ctx.Execution_Context);

   --  Publish handler — only runs when the session file prerequisite passes.
   procedure Handle_Publish (Context : in out Ctx.Execution_Context);

   --  Remove the session file.
   procedure Handle_Logout (Context : in out Ctx.Execution_Context);

end Prerequisites_Example_Support;
