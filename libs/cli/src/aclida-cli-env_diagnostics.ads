-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The diagnostic of an environment variable the OS could not read (A-U3w-11).
--
--  @description
--  The bindings of options, arguments, flags and environment entities reject a variable whose OS read
--  failed (Aclida.CLI.Env_Reader.Raw_Reading, Failed = True). This is the error they report.

with Aclida.CLI.Diagnostics;
with Aclida.OS_Ingress;
with Aclida.UTF_8;

private package Aclida.CLI.Env_Diagnostics is

   --  The usage diagnostic of a failed read: an error with code "env-read-failed", no span, no note,
   --  and the message "could not read environment variable '{0}' (OS error {1})" with the effective
   --  variable name and the native OS error code in unsigned decimal. The value of the variable is
   --  never read, so nothing of it (sensitive or not) can appear. It carries no explicit exit code:
   --  the root maps it to the usage exit code, as for a rejected value.
   function Read_Failed
     (Var_Name : Aclida.UTF_8.UTF_8_String; Code : Aclida.OS_Ingress.OS_Error_Code)
      return Aclida.CLI.Diagnostics.Diagnostic;

end Aclida.CLI.Env_Diagnostics;
