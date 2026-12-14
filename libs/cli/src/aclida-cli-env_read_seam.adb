-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Read_Seam is

   --  The injected failure: Active, the name (Failing_Name (1 .. Failing_Length)) and the code.
   Active         : Boolean := False;
   Failing_Length : Natural range 0 .. Max_Name_Length := 0;
   Failing_Name   : String (1 .. Max_Name_Length) := [others => ' '];
   Failing_Code   : Aclida.OS_Ingress.OS_Error_Code := 0;

   function Read (Name : String) return Aclida.OS_Ingress.Environment_Results.Result is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      if Active and then Name = Failing_Name (1 .. Failing_Length) then
         return Aclida.OS_Ingress.Environment_Results.Failure (Failing_Code);
      end if;
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      return Outcome;
   end Read;

   procedure Inject_Failure (Name : String; Code : Aclida.OS_Ingress.OS_Error_Code) is
   begin
      Failing_Length := Name'Length;
      Failing_Name (1 .. Name'Length) := Name;
      Failing_Code := Code;
      Active := True;
   end Inject_Failure;

   procedure Clear_Failure is
   begin
      Active := False;
   end Clear_Failure;

end Aclida.CLI.Env_Read_Seam;
