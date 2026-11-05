-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Handle - Opaque handle of a named hook procedure
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Handle
--
--  Purpose: Carry a named hook procedure inside the SPARK registry records
--  (Hook_Entry) as an opaque value (ADR-0042, layer 2).
--
--  Design Notes:
--    Handle is a private type whose full view is the access-to-procedure
--    value itself. The full view sits in the SPARK_Mode Off private part, so
--    the profile of the hook (which names Execution_Context) is never analysed
--    by the proof. SPARK code stores, copies and compares Handle values, and
--    passes them to the Off child Aclida.CLI.Hook_Handle.Callbacks, which is
--    the only place that calls one.
--
--    Handle equality is the predefined equality of the private type. It is the
--    first choice for hook registration (ADR-0042, amendment 2026-11-05).
--
--    The handle lives in its own package, not in Aclida.CLI.Hooks: the
--    registry instantiates a vector of Hook_Entry, which names Handle, and a
--    type used in an instance must be complete in its own package
--    (premature-use rule, ADR-0042 § 5).
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

with Aclida.CLI.Context;
with Aclida.CLI.Hook_Types;

package Aclida.CLI.Hook_Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a registry entry that carries no hook.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   --  Outcome of one hook call. Returned means the hook returned its
   --  Hook_Result; Raised means it propagated an exception, which the callback
   --  child reports by name and message (ADR-0042, § 3).
   type Invocation_Status is (Returned, Raised);

private

   pragma SPARK_Mode (Off);

   type Handle is
     access procedure
       (Context  : in out Aclida.CLI.Context.Execution_Context;
        Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
        Result   : out Aclida.CLI.Hook_Types.Hook_Result);

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

end Aclida.CLI.Hook_Handle;
