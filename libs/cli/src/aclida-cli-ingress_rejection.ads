-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The emission of the rejection of an oversized ingress value (A-U2-5,
--  U2-R1-001): the U0 message on the stderr, and the usage exit code.
--
--  @description
--  This unit writes to a terminal, so it is not SPARK-analysed (as the root
--  command is not). The decision that selects the rejection is
--  Aclida.CLI.Ingress.First_Oversized, which is proved.

with Aclida.Defaults;
with Aclida.Terminal;

private package Aclida.CLI.Ingress_Rejection is

   --  Writes the U0 message (Aclida.CLI.Ingress.Oversized_Message) on Stderr, then
   --  sets Code to Usage (the usage exit code of the root command, computed by the
   --  caller).
   procedure Reject_Oversized
     (Stderr : in out Aclida.Terminal.Terminal;
      Usage  : Aclida.Defaults.Exit_Code;
      Code   : out Aclida.Defaults.Exit_Code);

end Aclida.CLI.Ingress_Rejection;
