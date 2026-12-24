-------------------------------------------------------------------------------
--  Translator Failure Example - Translation Callback (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Environment_Variables;

package body Translator_Failure_I18n is

   function Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Ada.Environment_Variables.Exists ("TRANSLATOR_FAULT") then
         raise Constraint_Error with "fault injected";
      end if;

      return Aclida.CLI.I18n.Compose_Identity (Request);
   end Translate;

end Translator_Failure_I18n;
