-------------------------------------------------------------------------------
--  Aclida.CLI.Handler_Handle - Opaque handle of a command handler
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Handler_Handle
--
--  Purpose: Carry a command handler inside the middleware chain record
--  (Middleware_Chain.Chain) as an opaque value (ADR-0042, layer 3). The chain
--  calls the handler as its terminal step, after the last middleware.
--
--  Design Notes:
--    Handle is a private type whose full view is the access-to-procedure
--    value itself. The full view sits in the SPARK_Mode Off private part, so
--    the profile is never analysed by the proof. SPARK code stores and copies
--    Handle values; the Off child Aclida.CLI.Handler_Handle.Callbacks is the
--    only place that calls one.
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

with Aclida.CLI.Context;

package Aclida.CLI.Handler_Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a chain that carries no handler.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

private

   pragma SPARK_Mode (Off);

   type Handle is access procedure (Context : in out Aclida.CLI.Context.Execution_Context);

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

end Aclida.CLI.Handler_Handle;
