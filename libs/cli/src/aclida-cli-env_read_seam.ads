-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The one environment read of the CLI library (A-U3w-11, O-U3w-12).
--
--  @description
--  Read is one call of Aclida.OS_Ingress.Read_Environment, and gives its outcome unchanged: the
--  snapshot of the variable, or the OS failure with its native code. The library holds no other
--  state here.
--
--  Private: no public API. The unit has its own body so that a test build can replace that body
--  alone: the test project libs/cli/tests/env_read_failure extends aclida_cli and substitutes a body
--  that fails the read of a few constant test names, to drive the failure through the readers,
--  the bindings and the diagnostic, as POSIX cannot fail. The delivered library never contains it.
--
--  SPARK: specification and body are SPARK; the contract of Read is the one of the OS read.

with Aclida.OS_Ingress;

private package Aclida.CLI.Env_Read_Seam
  with SPARK_Mode
is

   --  One read of the variable Name: the outcome of Aclida.OS_Ingress.Read_Environment.
   function Read (Name : String) return Aclida.OS_Ingress.Environment_Results.Result
   with Volatile_Function, Global => (Input => Aclida.OS_Ingress.OS_State);

end Aclida.CLI.Env_Read_Seam;
