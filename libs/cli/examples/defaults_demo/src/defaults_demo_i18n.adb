-------------------------------------------------------------------------------
--  Defaults Demo Example - Translation Callback (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Defaults_Demo_I18n is

   use type Aclida.CLI.I18n.Translation_Kind;

   function Rename_Options (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
   begin
      if Request.Kind = Aclida.CLI.I18n.Message_Contextual
        and then Request.Msgctxt = To_String_Type ("section-title")
        and then Request.Msgid = To_String_Type ("Options:")
      then
         return To_String_Type ("Flags:");
      end if;

      return Aclida.CLI.I18n.Compose_Identity (Request);
   end Rename_Options;

end Defaults_Demo_I18n;
