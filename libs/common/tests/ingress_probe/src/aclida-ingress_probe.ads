-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The ingress probe: prints, one item per line, what the private seam Aclida.OS_Ingress gives
--  for the arguments and the environment, next to Ada.Command_Line.
--
--  @description
--  The launcher of the Windows ingress job (tools/ci/windows_w4) starts the probe with
--  CreateProcessW and compares its output with the expected files. Hex is the octets of the value,
--  "-" for no octet. Line kinds: ARGC, ARG, ENV, NO_COLOR_DISABLED, ENVIRONMENT ITERATED, ITER
--  (sorted by the comparison, as the OS order of the environment is not part of the contract), OPEN.

package Aclida.Ingress_Probe is

   --  Prints the probe report of the process: the arguments, the environment lookups, the
   --  environment iteration and, when ACLIDA_PROBE_OPEN is set, the opening of that file name.
   procedure Run;

end Aclida.Ingress_Probe;
