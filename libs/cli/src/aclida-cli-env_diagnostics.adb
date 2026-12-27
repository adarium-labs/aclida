-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with String_Types;
with Ada.Strings.Fixed;
with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Env_Diagnostics is

   function Read_Failed
     (Var_Name : Aclida.UTF_8.UTF_8_String; Code : Aclida.OS_Ingress.OS_Error_Code)
      return Aclida.CLI.Diagnostics.Diagnostic
   is
      Code_Text : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Fixed.Trim (Aclida.OS_Ingress.OS_Error_Code'Image (Code), Ada.Strings.Left);
      Quoted    : constant Aclida.UTF_8.UTF_8_String := "'" & Var_Name & "'";
   begin
      return
        Aclida.CLI.Diagnostics.Error
          ("env-read-failed",
           Aclida.CLI.I18n.Call_Sites.Tr_Text
             (Msgid   => "could not read environment variable '{0}' (OS error {1})",
              Ctxt    => "error",
              Params  =>
                [1 =>
                   Aclida.CLI.I18n.Call_Sites.To_Param
                     (Aclida.CLI.Text_Seam.Message_Text_Of (String_Types.To_String_Type (Var_Name))),
                 2 =>
                   Aclida.CLI.I18n.Call_Sites.To_Param
                     (Aclida.CLI.Text_Seam.Message_Text_Of (String_Types.To_String_Type (Code_Text)))],
              Default =>
                Aclida.CLI.Text_Seam.Message_Text_Of
                  (String_Types.To_String_Type
                     ("could not read environment variable " & Quoted & " (OS error " & Code_Text & ")"))));
   end Read_Failed;

end Aclida.CLI.Env_Diagnostics;
