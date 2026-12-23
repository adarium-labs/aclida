-------------------------------------------------------------------------------
--  Aclida.CLI.Shortcuts.Handle - Opaque handle of a shortcut provider
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Shortcuts.Handle
--
--  Purpose: Carry a registered shortcut provider inside the SPARK records of a
--  command (Root_Command.Shortcut_Provider_Handle) as an opaque value
--  (ADR-0042).
--
--  Design Notes:
--    Handle is a private type whose full view is the class-wide access value
--    itself. The full view sits in the SPARK_Mode Off private part, so the
--    access type is never analysed by the proof. SPARK code stores, copies and
--    compares Handle values, and converts them with To_Handle and Target.
--
--    The provider is user code. On the registry path, every call to it goes
--    through the Off child Aclida.CLI.Shortcuts.Handle.Callbacks (boundary
--    B-CB-1, docs/proof/boundaries.md). The serializer goes through the same
--    dispatch (Try_Name, Try_List). The Name, List and Lookup calls of the registry,
--    execution and serialization paths all go through it. The built-in shortcut
--    add and remove handlers call Add and Remove directly (Root_Command
--    Handle_Shortcut_Add, Handle_Shortcut_Remove): those two calls are outside it.
--
--    There is no table, no index and no package-level state.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Legal surface; the full view is Off.

package Aclida.CLI.Shortcuts.Handle
  with SPARK_Mode
is

   type Handle is private;

   --  The handle of a record that carries no provider.
   No_Handle : constant Handle;

   function Is_Null (Item : Handle) return Boolean;

   --  Wrap Provider. Not null: a registered provider is never absent.
   function To_Handle (Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access) return Handle;

   --  The provider behind Item (null for No_Handle).
   function Target (Item : Handle) return Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access;

private

   pragma SPARK_Mode (Off);

   type Handle is new Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access;

   No_Handle : constant Handle := null;

   function Is_Null (Item : Handle) return Boolean
   is (Item = null);

   function To_Handle (Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access) return Handle
   is (Handle (Provider));

   function Target (Item : Handle) return Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access
   is (Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access (Item));

end Aclida.CLI.Shortcuts.Handle;
