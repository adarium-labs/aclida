-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Providers.Handle.Callbacks - Value provider dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Value_Providers.Handle.Callbacks
--
--  Purpose: Call a registered value provider behind a Handle. On the registry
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
--    The text outputs are Callback_Text (A-U5e-4, the pattern of
--    Aclida.CLI.Shortcuts.Handle.Callbacks): an unconstrained UTF-8 out
--    parameter cannot take a value of a length the caller did not fix.
--
--  External Effects: Whatever the provider does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the bodies are SPARK_Mode Off.

with Aclida.CLI.User_Code;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Value_Providers.Handle.Callbacks
  with SPARK_Mode
is

   --  Callback_Text - Text returned by a provider call (ADR-0045). Its full view
   --  is one Stored_String. There is no public constructor: the dispatches below
   --  fill it, and Value reads it.
   type Callback_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  Look up Long_Name at Path through the provider behind Item.
   --  Dispatch_Lookup with the exception policy of ADR-0042 layer 7: an
   --  exception raised by the provider is caught. Raised is True, the name and
   --  message of the exception are returned, and Result is Make_Absent. Raised
   --  is False and both texts are empty otherwise. The run path (Run) uses
   --  these; the dispatches above are for the callers outside a run.
   procedure Try_Lookup
     (Item              : Handle;
      Long_Name         : Aclida.UTF_8.UTF_8_String;
      Path              : Aclida.CLI.Value_Providers.Command_Path;
      Result            : out Aclida.CLI.Value_Providers.Lookup_Result;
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

private

   type Callback_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

end Aclida.CLI.Value_Providers.Handle.Callbacks;
