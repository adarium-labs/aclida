-------------------------------------------------------------------------------
--  Aclida.CLI.Env_Read_Failures - The environment reads that fail in the test build
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The variable names whose read fails in the test build of aclida_cli, and the code of each failure.
--
--  @description
--  Test only, private (O-U3w-12): the substituted body of Aclida.CLI.Env_Read_Seam gives, for each name below,
--  a failure with the code next to it, whatever the environment holds; any other name is read from
--  the OS. The tests read the same constants, so the name and the code are written once.

with Aclida.OS_Ingress;

private package Aclida.CLI.Env_Read_Failures
  with SPARK_Mode
is

   --  The variable of an option, with an explicit name. 8 is ERROR_NOT_ENOUGH_MEMORY.
   Option_Name : constant String := "ACLIDA_RFT_OPTION";
   Option_Code : constant Aclida.OS_Ingress.OS_Error_Code := 8;

   --  The variable of a positional argument. 5 is ERROR_ACCESS_DENIED.
   Argument_Name : constant String := "ACLIDA_RFT_ARGUMENT";
   Argument_Code : constant Aclida.OS_Ingress.OS_Error_Code := 5;

   --  The variable of a standalone environment-variable entity with a default.
   Entity_Name : constant String := "ACLIDA_RFT_ENTITY";
   Entity_Code : constant Aclida.OS_Ingress.OS_Error_Code := 8;

   --  The variable of a presence environment-variable entity.
   Presence_Name : constant String := "ACLIDA_RFT_PRESENCE";
   Presence_Code : constant Aclida.OS_Ingress.OS_Error_Code := 8;

   --  The variable of a sensitive option.
   Secret_Name : constant String := "ACLIDA_RFT_SECRET";
   Secret_Code : constant Aclida.OS_Ingress.OS_Error_Code := 8;

   --  The derived variable of the flag --verbose under the prefix RFT; the largest code, above
   --  Integer'Last.
   Flag_Prefix : constant String := "RFT";
   Flag_Name   : constant String := "RFT_VERBOSE";
   Flag_Code   : constant Aclida.OS_Ingress.OS_Error_Code := 4_294_967_295;

   --  A variable read through the public Aclida.CLI.Environment.Read; a code above Integer'Last.
   Public_Name : constant String := "ACLIDA_RFT_PUBLIC";
   Public_Code : constant Aclida.OS_Ingress.OS_Error_Code := 3_000_000_000;

end Aclida.CLI.Env_Read_Failures;
