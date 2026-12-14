-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Main of the ingress probe (see ingress_probe.gpr): all the work is in Aclida.Ingress_Probe.

with Aclida.Ingress_Probe;

procedure Ingress_Probe_Main is
begin
   Aclida.Ingress_Probe.Run;
end Ingress_Probe_Main;
