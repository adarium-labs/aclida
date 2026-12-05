-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The reading of one environment variable with an injected ingress limit (Q-U3-3, A3).
--
--  @description
--  One OS read (Aclida.OS_Ingress.Read_Environment), then the class and the text from that
--  snapshot (Aclida.CLI.Env_Text). Aclida.CLI.Environment.Read is this function at
--  Aclida.CLI.Ingress.Argv_Limit. The command pipeline passes the limit it was given, so the
--  tests drive the Oversized class with a small limit.
--
--  SPARK (O-U3-2): the OS is read only through the SPARK seam; the reading is the public
--  Aclida.CLI.Environment.Env_Reading record.

with Aclida.CLI.Environment;
with Aclida.CLI.Ingress;
with String_Types;

private package Aclida.CLI.Env_Reader
  with SPARK_Mode
is

   function Read_With_Limit (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading
   with Volatile_Function, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

end Aclida.CLI.Env_Reader;
