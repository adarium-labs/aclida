-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Read_Seam
  with SPARK_Mode => Off
is

   --  The injected failure: Active, the name (Failing_Name (1 .. Failing_Length)) and the code.
   Active         : Boolean := False;
   Failing_Name   : String (1 .. Max_Name_Length);
   Failing_Length : Natural := 0;
   Failing_Code   : Aclida.OS_Ingress.OS_Error_Code := 0;

   procedure Read (Name : String; Outcome : out Aclida.OS_Ingress.Environment_Results.Result) is
   begin
      if Active and then Name = Failing_Name (1 .. Failing_Length) then
         Outcome := Aclida.OS_Ingress.Environment_Results.Failure (Failing_Code);
      else
         Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      end if;
   end Read;

   procedure Inject_Failure (Name : String; Code : Aclida.OS_Ingress.OS_Error_Code) is
   begin
      Failing_Length := Name'Length;
      Failing_Name (1 .. Failing_Length) := Name;
      Failing_Code := Code;
      Active := True;
   end Inject_Failure;

   procedure Clear_Failure is
   begin
      Active := False;
   end Clear_Failure;

end Aclida.CLI.Env_Read_Seam;
