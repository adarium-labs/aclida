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
--    Every procedure catches an exception the provider raises and reports it as
--    Raised with the exception name and message (ADR-0042 layer 7; human
--    decision 2026-11-06: errors as values). No call propagates an exception.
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
   --  The provider's name, for diagnostics.
   --  The provider's token list.
   --  Dispatch_Lookup with the exception policy of ADR-0042 layer 7: an
   --  exception raised by the provider is caught. Raised is True, the name and
   --  message of the exception are returned, and Result is Make_Absent. Raised
   --  is False and both strings are empty otherwise. The run path (Run) uses
   --  these; the dispatches above are for the callers outside a run.
   procedure Try_Lookup
     (Item              : Handle;
      Token             : String_Types.String_Type;
      Result            : out Aclida.CLI.Shortcuts.Lookup_Result;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Dispatch_Name with the exception policy of Try_Lookup. Result is empty
   --  when the provider raised.
   procedure Try_Name
     (Item              : Handle;
      Result            : out String_Types.String_Type;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Dispatch_List with the exception policy of Try_Lookup. Result is empty
   --  when the provider raised.
   procedure Try_List
     (Item              : Handle;
      Result            : out Aclida.CLI.Shortcuts.Entries;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Shortcuts.Handle.Callbacks;
