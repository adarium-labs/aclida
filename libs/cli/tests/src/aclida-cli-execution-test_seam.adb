-------------------------------------------------------------------------------
--  Aclida.CLI.Execution.Test_Seam - Builder of execution results for the tests (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Execution.Test_Seam
  with SPARK_Mode => Off
is

   function Make_Result
     (Status : Execution_Status; Exit_Code : Integer; Message : Aclida.UTF_8.UTF_8_String) return Execution_Result
   is
      Text : constant Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Message);
   begin
      case Status is
         when Exec_Success            =>
            return (Status => Exec_Success, Success_Exit_Code => Exit_Code, others => <>);

         when Exec_No_Handler         =>
            return (Status => Exec_No_Handler, Error_Msg => Text, others => <>);

         when Exec_Pre_Hook_Rejected  =>
            return (Status => Exec_Pre_Hook_Rejected, Error_Msg => Text, others => <>);

         when Exec_Post_Hook_Rejected =>
            return (Status => Exec_Post_Hook_Rejected, Error_Msg => Text, others => <>);

         when Exec_Prerequisite_Error =>
            return (Status => Exec_Prerequisite_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);

         when Exec_Callback_Error     =>
            return (Status => Exec_Callback_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);

         when Exec_Pre_Hook_Error     =>
            return (Status => Exec_Pre_Hook_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);

         when Exec_Handler_Error      =>
            return (Status => Exec_Handler_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);

         when Exec_Middleware_Error   =>
            return (Status => Exec_Middleware_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);

         when Exec_Post_Hook_Error    =>
            return (Status => Exec_Post_Hook_Error, Error_Exit_Code => Exit_Code, Error_Msg => Text, others => <>);
      end case;
   end Make_Result;

end Aclida.CLI.Execution.Test_Seam;
