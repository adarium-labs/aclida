-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments.Handle - Opaque handle of a standalone argument
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Arguments.Handle
--
--  Purpose: Carry a standalone environment-variable argument inside the SPARK
--  records of a command (Root_Command.Env_Entity_Handle) as an opaque value
--  (ADR-0042).
--
--  Design Notes:
--    Handle is a private type whose full view is the access value itself. The
--    full view sits in the SPARK_Mode Off private part, so the access type is
--    never analysed by the proof. SPARK code stores, copies and compares
--    Handle values, and converts them with To_Handle and Target.
--
--    No user code is reached through a handle, so there is no Callbacks child
--    and no boundary entry (docs/proof/boundaries.md).
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

package Aclida.CLI.Arguments.Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a record that carries no argument.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   --  Wrap Argument. Not null: a registered argument is never absent.
   function To_Handle (Argument : Aclida.CLI.Arguments.Argument_Access) return Handle;

   --  The argument behind Item (null for No_Handle).
   function Target (Item : Handle) return Aclida.CLI.Arguments.Nullable_Argument_Access;

private

   pragma SPARK_Mode (Off);

   type Handle is new Aclida.CLI.Arguments.Nullable_Argument_Access;

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

   function To_Handle (Argument : Aclida.CLI.Arguments.Argument_Access) return Handle
   is (Handle (Argument));

   function Target (Item : Handle) return Aclida.CLI.Arguments.Nullable_Argument_Access
   is (Aclida.CLI.Arguments.Nullable_Argument_Access (Item));

end Aclida.CLI.Arguments.Handle;
