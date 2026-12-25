-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Parse_Messages - Render-Time Text of Parser Diagnostics
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.I18n.Parse_Messages is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  The parser's default text is Get_Message (D); the msgid literals below are
   --  the published inventory rows (msgctxt "error").
   function Localized_Message (D : Aclida.CLI.Parsing.Parse_Diagnostic) return Aclida.UTF_8.UTF_8_String is
      Option : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Parsing.Dashed (Aclida.CLI.Parsing.Get_Token (D), D.Is_Long);
   begin
      case D.Kind is
         when Aclida.CLI.Parsing.Error_Missing_Value      =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the option '{0}' has no value",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Option)],
                 Default => Aclida.CLI.Parsing.Get_Message (D));

         when Aclida.CLI.Parsing.Error_Unexpected_Value   =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "option '{0}' does not take a value",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Option)],
                 Default => Aclida.CLI.Parsing.Get_Message (D));

         when Aclida.CLI.Parsing.Error_Unknown_Option     =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the option '{0}' is not defined",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Option)],
                 Default => Aclida.CLI.Parsing.Get_Message (D));

         when Aclida.CLI.Parsing.Error_Too_Many_Arguments =>
            --  No template: the diagnostic's own text, as UTF-8 (capacity error included).
            return Aclida.CLI.Parsing.Get_Message (D);
      end case;
   end Localized_Message;

end Aclida.CLI.I18n.Parse_Messages;
