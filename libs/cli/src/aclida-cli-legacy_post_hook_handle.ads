-------------------------------------------------------------------------------
--  Aclida.CLI.Legacy_Post_Hook_Handle - Opaque handle of a legacy post-run hook
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Legacy_Post_Hook_Handle
--
--  Purpose: Carry a legacy Post_Run_Hook inside the SPARK registry records
--  (Hook_Entry) as an opaque value (ADR-0042, layer 2). The legacy profile
--  takes the execution context only, so it has its own handle type.
--
--  Design Notes:
--    Same shape as Aclida.CLI.Legacy_Pre_Hook_Handle. The handle is in its own
--    package (premature-use rule, ADR-0042 § 5).
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

with Aclida.CLI.Context;

package Aclida.CLI.Legacy_Post_Hook_Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a registry entry that carries no legacy post hook.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

private

   pragma SPARK_Mode (Off);

   type Handle is access procedure (Context : in out Aclida.CLI.Context.Execution_Context);

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

end Aclida.CLI.Legacy_Post_Hook_Handle;
