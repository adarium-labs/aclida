-------------------------------------------------------------------------------
--  Translator Failure Example - Main
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Translator_Failure_Handler;
with Translator_Failure_I18n;

procedure Translator_Failure is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Translator_Failure_Handler;

   use String_Types;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("translator_failure"),
        Description => To_String_Type ("A translation callback that may raise"),
        Handler     => Handler.Handle'Access);

   Exit_Status : Root.Exit_Code;
begin
   Root.Set_Translation_Function (App, Translator_Failure_I18n.Translate'Access);
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));
end Translator_Failure;
