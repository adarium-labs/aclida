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

   --  The parser's default text is D.Message; the msgid literals below are
   --  the published inventory rows (msgctxt "error").
   function Localized_Message (D : Aclida.CLI.Parsing.Parse_Diagnostic) return String_Type is
      Option : constant String_Type := Aclida.CLI.Parsing.Dashed (D.Token, D.Is_Long);
   begin
      case D.Kind is
         when Aclida.CLI.Parsing.Error_Missing_Value      =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the option '{0}' has no value",
                 Ctxt    => "error",
                 Params  => [1 => Option],
                 Default => D.Message);

         when Aclida.CLI.Parsing.Error_Unexpected_Value   =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "option '{0}' does not take a value",
                 Ctxt    => "error",
                 Params  => [1 => Option],
                 Default => D.Message);

         when Aclida.CLI.Parsing.Error_Unknown_Option     =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the option '{0}' is not defined",
                 Ctxt    => "error",
                 Params  => [1 => Option],
                 Default => D.Message);

         when Aclida.CLI.Parsing.Error_Too_Many_Arguments =>
            return D.Message;
      end case;
   end Localized_Message;

end Aclida.CLI.I18n.Parse_Messages;
