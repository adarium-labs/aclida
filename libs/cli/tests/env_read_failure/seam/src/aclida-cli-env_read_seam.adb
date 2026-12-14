-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Test build only (O-U3w-12): replaces the body of libs/cli/src/aclida-cli-env_read_seam.adb in the
--  project aclida_cli_env_read_failure. The read of a name of Aclida.CLI.Env_Read_Failures fails with
--  the code of that name, as a Windows read that GetEnvironmentVariableW refuses; any other name is
--  the OS read of the delivered body. The contract of the specification holds: the result is a
--  value of the same type, and the OS state is only read.

with Aclida.CLI.Env_Read_Failures;

package body Aclida.CLI.Env_Read_Seam
  with SPARK_Mode
is

   package Names renames Aclida.CLI.Env_Read_Failures;

   function Read (Name : String) return Aclida.OS_Ingress.Environment_Results.Result is
      package Results renames Aclida.OS_Ingress.Environment_Results;
      Outcome : Results.Result;
   begin
      if Name = Names.Option_Name then
         return Results.Failure (Names.Option_Code);
      elsif Name = Names.Argument_Name then
         return Results.Failure (Names.Argument_Code);
      elsif Name = Names.Entity_Name then
         return Results.Failure (Names.Entity_Code);
      elsif Name = Names.Presence_Name then
         return Results.Failure (Names.Presence_Code);
      elsif Name = Names.Secret_Name then
         return Results.Failure (Names.Secret_Code);
      elsif Name = Names.Flag_Name then
         return Results.Failure (Names.Flag_Code);
      elsif Name = Names.Public_Name then
         return Results.Failure (Names.Public_Code);
      end if;
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      return Outcome;
   end Read;

end Aclida.CLI.Env_Read_Seam;
