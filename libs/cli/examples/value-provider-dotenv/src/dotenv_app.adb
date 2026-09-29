-------------------------------------------------------------------------------
--  Dotenv_App - body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Aclida.CLI.Value_Source;

package body Dotenv_App is

   package VS renames Aclida.CLI.Value_Source;

   --  Print "label = value (source: <Source>)", redacting sensitive values.
   procedure Report (Label : String; Opt : Args.Argument_Access; Redact : Boolean) is
      Source : constant VS.Value_Source := Args.Get_Value_Source (Opt);
      Shown  : constant String :=
        (if Redact
         then "<redacted>"
         elsif Strings.Has_Value (Opt)
         then To_Latin_1 (Strings.Get_Value (Opt))
         else "<unset>");
   begin
      Ada.Text_IO.Put_Line (Label & " = " & Shown & " (source: " & VS.Value_Source'Image (Source) & ")");
   end Report;

   -----------------
   -- Handle_Show --
   -----------------

   procedure Handle_Show (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ada.Text_IO.Put_Line ("== Resolved values ==");
      Report ("host   ", Host_Opt, Redact => False);
      Report ("port   ", Port_Opt, Redact => False);
      --  SECURITY: the value is sensitive (Sensitive flag of the provider's
      --  Found result): only its source is shown.  @relation(FUNC-SHELL-003-E)
      Report ("db-pass", Db_Pass_Opt, Redact => True);
   end Handle_Show;

end Dotenv_App;
