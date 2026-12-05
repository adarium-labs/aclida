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

   --  A lookup with the raw octets of the value it read (ADR-0045 section 4): Raw is the
   --  octets of the received value when Reading.Source is Present, and empty otherwise.
   --  Reading is the one Read_With_Limit returns for the same read.
   type Raw_Reading (Length : Natural) is record
      Reading : Aclida.CLI.Environment.Env_Reading;
      Raw     : String (1 .. Length);
   end record;

   function Read_Raw (Name : String_Types.String_Type; Limit : Natural) return Raw_Reading
   with Volatile_Function, Pre => Limit <= Aclida.CLI.Ingress.Argv_Limit;

end Aclida.CLI.Env_Reader;
