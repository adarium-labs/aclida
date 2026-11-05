-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Handle.Callbacks - Named hook registration and dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Handle.Callbacks
--
--  Purpose: Turn a user hook procedure (Foo'Access) into a Handle, and call
--  the hook behind a Handle.
--
--  Design Notes:
--    The spec is SPARK_Mode On, so SPARK callers can name Invoke. Only the
--    body of Invoke is SPARK_Mode Off: the dispatch is outside the proof. This
--    is boundary B-CB-1 (docs/proof/boundaries.md, ADR-0042).
--
--    Invoke is a procedure, not a function: a SPARK function cannot have an
--    In_Out global, and the call invokes user code. Its contract declares
--    Global => (In_Out => Aclida.CLI.User_Code.World).
--
--    An exception raised by the hook propagates out of Invoke. That is the
--    documented hook contract (llr_3_hooks.8, llr_7_exit_codes.17): this
--    dispatch does not catch it. Changing that contract is a decision for the
--    maintainer (ADR-0042 § 3 covers callbacks only).
--
--    Trusted, not proved (boundary B-CB-1, docs/proof/boundaries.md,
--    ADR-0042): hooks affect only their parameters and World. World excludes
--    library state; the hook's effects are not checked.
--
--  External Effects: Whatever the registered hook does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the body of Invoke is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.Hook_Types;
with Aclida.CLI.User_Code;

package Aclida.CLI.Hook_Handle.Callbacks
  with SPARK_Mode
is

   --  The hook type users pass as Foo'Access. not null: a null hook is not a
   --  hook, so To_Handle never yields No_Handle.
   type Hook_Procedure is
     not null access procedure
       (Context  : in out Aclida.CLI.Context.Execution_Context;
        Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
        Result   : out Aclida.CLI.Hook_Types.Hook_Result);

   --  Turn a hook into the handle a registry entry stores.
   function To_Handle (Hook : Hook_Procedure) return Hook_Handle.Handle;

   --  Call the hook behind Item. Item must not be No_Handle (the caller checks
   --  it). Result is the hook's Hook_Result.
   procedure Invoke
     (Item     : Hook_Handle.Handle;
      Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
      Result   : out Aclida.CLI.Hook_Types.Hook_Result)
   with Pre => not Hook_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Hook_Handle.Callbacks;
