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
--  Not SPARK: the reading is the public Aclida.CLI.Environment.Env_Reading record, whose
--  value is a String_Type (Unbounded_String on the standard backend).

with Aclida.CLI.Environment;
with String_Types;

private package Aclida.CLI.Env_Reader is

   function Read_With_Limit
     (Name : String_Types.String_Type; Limit : Natural) return Aclida.CLI.Environment.Env_Reading;

end Aclida.CLI.Env_Reader;
