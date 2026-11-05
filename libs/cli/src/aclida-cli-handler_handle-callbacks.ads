-------------------------------------------------------------------------------
--  Aclida.CLI.Handler_Handle.Callbacks - Command handler dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Handler_Handle.Callbacks
--
--  Purpose: Turn a command handler (Foo'Access) into a Handle, and call the
--  handler behind a Handle. The middleware chain is the only caller.
--
--  Design Notes:
--    The spec is SPARK_Mode On, so SPARK callers can name Invoke. Only the
--    body of Invoke is SPARK_Mode Off: the dispatch is outside the proof. This
--    is boundary B-CB-1 (docs/proof/boundaries.md, ADR-0042).
--
--    An exception the handler propagates is not caught here. The chain
--    records it and re-raises it, so it reaches the root command unchanged
--    (Middleware_Chain.Callbacks.Proceed).
--
--  External Effects: Whatever the handler does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the body of Invoke is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.User_Code;

package Aclida.CLI.Handler_Handle.Callbacks
  with SPARK_Mode
is

   --  The handler type the command registry stores. May be null: a command
   --  with no handler carries No_Handle.
   type Handler_Callback is access procedure (Context : in out Aclida.CLI.Context.Execution_Context);

   --  Turn a handler into the handle the chain stores.
   function To_Handle (Handler : Handler_Callback) return Handler_Handle.Handle;

   --  Call the handler behind Item. Item must not be No_Handle (the caller
   --  checks it). The call invokes user code.
   procedure Invoke (Item : Handler_Handle.Handle; Context : in out Aclida.CLI.Context.Execution_Context)
   with Pre => not Handler_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Handler_Handle.Callbacks;
