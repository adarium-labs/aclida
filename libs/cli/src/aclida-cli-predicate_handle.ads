-------------------------------------------------------------------------------
--  Aclida.CLI.Predicate_Handle - Opaque handle of a prerequisite predicate
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Predicate_Handle
--
--  Purpose: Carry a custom prerequisite predicate inside the SPARK records of
--  a command as an opaque value (ADR-0042).
--
--  Design Notes:
--    Handle is a private type whose full view is the access-to-function
--    value itself. The full view sits in the SPARK_Mode Off private part, so
--    the profile of the predicate (which names Execution_Context through a
--    limited with) is never analysed by the proof. SPARK code stores,
--    copies and compares Handle values, and passes them to the Off child
--    Aclida.CLI.Predicate_Handle.Callbacks, which is the only place that
--    calls one.
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

limited with Aclida.CLI.Context;

package Aclida.CLI.Predicate_Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a record that carries no predicate.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   --  Outcome of one predicate call. Raised means the predicate propagated an
   --  exception; the callback child reports its name and message (ADR-0042).
   --  Declared here, in SPARK, so that SPARK callers can name it.
   type Predicate_Status is (Holds, Not_Holds, Raised);

private

   pragma SPARK_Mode (Off);

   type Handle is access function (Context : Aclida.CLI.Context.Execution_Context) return Boolean;

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

end Aclida.CLI.Predicate_Handle;
