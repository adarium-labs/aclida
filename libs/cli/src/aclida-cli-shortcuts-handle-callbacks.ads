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
--  B-CB-1, docs/proof/boundaries.md). The serializer is inside this boundary too: it reads the provider through
--  Try_Name and Try_List (Aclida.CLI.Command.Serialization).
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
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Shortcuts.Handle.Callbacks
  with SPARK_Mode
is

   --  Callback_Text - Text returned by a provider call (ADR-0045 A9). Its full
   --  view is one Stored_String. There is no public constructor: the dispatches
   --  below fill it, and Value reads it.
   type Callback_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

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
      Token             : Aclida.UTF_8.UTF_8_String;
      Result            : out Aclida.CLI.Shortcuts.Lookup_Result;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Dispatch_Name with the exception policy of Try_Lookup. Result is empty
   --  when the provider raised.
   procedure Try_Name
     (Item              : Handle;
      Result            : out Callback_Text;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

   --  Dispatch_List with the exception policy of Try_Lookup. Result is empty
   --  when the provider raised.
   procedure Try_List
     (Item              : Handle;
      Result            : out Aclida.CLI.Shortcuts.Entries;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text)
   with Pre => not Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

private

   type Callback_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

end Aclida.CLI.Shortcuts.Handle.Callbacks;
