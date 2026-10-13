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

   --  Print "label = value (source: <Source>)".  A sensitive option is
   --  redacted from the framework's own Is_Sensitive metadata (FUNC-SHELL-003-E),
   --  never from a hard-coded per-call flag.
   procedure Report (Label : String; Opt : Args.Argument_Access) is
      Source : constant VS.Value_Source := Args.Get_Value_Source (Opt);
      Shown  : constant String :=
        (if Args.Is_Sensitive (Opt)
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
      Report ("host   ", Host_Opt);
      Report ("port   ", Port_Opt);
      --  SECURITY: the sensitive flag is read back from the framework's own
      --  handle (Args.Is_Sensitive) so the golden fails if the framework stops
      --  honouring it.  @relation(FUNC-SHELL-003-E)
      Report ("db-pass", Db_Pass_Opt);
   end Handle_Show;

end Dotenv_App;
