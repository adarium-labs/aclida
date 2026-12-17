-------------------------------------------------------------------------------
--  Aclida_Value_Support - Test helper that feeds accepted values to arguments
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.Errors;

package body Aclida_Value_Support is

   procedure Add_Accepted
     (Argument_Instance : in out Aclida.CLI.Arguments.Abstract_Argument'Class; Value : Aclida.UTF_8.UTF_8_String)
   is
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Argument_Instance, Value, Outcome);
      if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
         Assert
           (False,
            "value rejected: " & (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome))));
      end if;
   end Add_Accepted;

   function Rejection_Message
     (Argument_Instance : access Aclida.CLI.Arguments.Abstract_Argument'Class; Value : Aclida.UTF_8.UTF_8_String)
      return String
   is
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Argument_Instance.all, Value, Outcome);
      if Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome) then
         return "";
      end if;
      return (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome)));
   end Rejection_Message;

end Aclida_Value_Support;
