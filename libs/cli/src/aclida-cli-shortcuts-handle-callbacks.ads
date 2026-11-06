-------------------------------------------------------------------------------
--  Aclida.CLI.Shortcuts.Handle.Callbacks - Shortcut provider dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Shortcuts.Handle.Callbacks
--
--  Purpose: Call a registered shortcut provider behind a Handle. On the registry
--  path, every call to the provider's user code goes through here (boundary
--  B-CB-1, docs/proof/boundaries.md). The serializer is outside this boundary.
--
--  Design Notes:
--    The spec is SPARK_Mode On, so SPARK callers can name the procedures. Only
--    the bodies are SPARK_Mode Off: the dispatch is outside the proof.
--
--    The dispatches are procedures, not functions: a SPARK function cannot
--    have an In_Out global, and each call invokes user code. Their contracts
--    declare Global => (In_Out => Aclida.CLI.User_Code.World).
--
--    Exceptions propagate unchanged. ADR-0042 defines the exception policy
--    for predicates, hooks, middleware and handlers; providers keep the
--    behaviour they had before this carrier (no catch here).
--
--  External Effects: Whatever the provider does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the bodies are SPARK_Mode Off.

with Aclida.CLI.User_Code;
with String_Types;

package Aclida.CLI.Shortcuts.Handle.Callbacks
  with SPARK_Mode
is

   --  Look up Token through the provider behind Item.
   procedure Dispatch_Lookup
     (Item : Handle; Token : String_Types.String_Type; Result : out Aclida.CLI.Shortcuts.Lookup_Result)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  The provider's name, for diagnostics.
   procedure Dispatch_Name (Item : Handle; Result : out String_Types.String_Type)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  The provider's token list.
   procedure Dispatch_List (Item : Handle; Result : out Aclida.CLI.Shortcuts.Entries)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Shortcuts.Handle.Callbacks;
