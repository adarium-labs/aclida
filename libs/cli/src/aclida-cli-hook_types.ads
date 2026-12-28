-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Types - Result and context types of the named hooks
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Types
--
--  Purpose: Declare the types that a hook procedure's profile names:
--  Hook_Result and Hook_Context. They live in their own package so that the
--  hook handle packages (ADR-0042, layer 2) can name them without depending
--  on Aclida.CLI.Hooks, which stores those handles in its registry.
--
--  Design Notes:
--    Aclida.CLI.Hooks re-exports nothing from here. Clients name the result
--    literals as Aclida.CLI.Hook_Types.Hook_Continue and so on.
--
--    Hook_Context_Entry is private (ADR-0045 U5e, A-U5e-7.1): its components
--    are Stored_String and are not reached by clients. The full type is
--    declared in the nested package Hook_Context_Entries, completed before the
--    vector instance that needs it (a visible instance needs the full type).
--    Clients build an entry with Make_Entry and read it with Key_Of and
--    Value_Of.
--    Hook_Context_Equal compares entries by key only, for container
--    operations, as before.
--
--  External Effects: None.
--  Thread Safety:    Pure type definitions.
--  SPARK Status:     Compatible (SPARK_Mode On).

with SPARK.Containers.Formal.Vectors;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Hook_Types
  with SPARK_Mode
is

   --  Result returned by each hook invocation, providing explicit control flow
   --  for inter-hook communication.
   --
   --  Hook_Continue:      Proceed to the next hook at this point.
   --  Hook_Short_Circuit: Skip the remaining hooks at this point.  The
   --                      per-point consequence of llr_3_hooks.12 applies:
   --                      at On_Pre_Handler / On_Post_Handler the run proceeds
   --                      to the next phase; at On_Pre_Parse, On_Post_Parse
   --                      and On_Validation_Success the run ends with a
   --                      non-zero exit status and always prints a diagnostic
   --                      (llr_3_hooks.4, llr_3_hooks.14).  For On_Initialize
   --                      / On_Finalize it is treated as Continue.
   --  Hook_Error:         Abort execution with a diagnostic message.
   --  @relation(FUNC-HOOK-004)
   type Hook_Result is
     (Hook_Continue,      --  Proceed to next hook at this point
      Hook_Short_Circuit, --  Skip remaining hooks, per-point consequence
      Hook_Error);        --  Abort execution with a diagnostic

   --  Scope-limited key-value store for intra-hook-point communication.
   --  Automatically cleared between hook points; data that must survive into
   --  subsequent phases should be stored in Execution_Context metadata.
   --  @relation(FUNC-HOOK-004)
   package Hook_Context_Entries is

      --  Scope-limited key-value entry, as stored in a hook context.
      type Entry_Type is private;

      --  The key of Item, a copy of its octets.
      function Key_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
      with Global => null;

      --  The value of Item, a copy of its octets.
      function Value_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
      with Global => null;

      --  The entry of Key and Value. Key_Of and Value_Of return them back.
      function Make_Entry (Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) return Entry_Type
      with Global => null, Post => Key_Of (Make_Entry'Result) = Key and then Value_Of (Make_Entry'Result) = Value;

      --  Equality of entries by key only, for container operations.
      function Entry_Equal (Left, Right : Entry_Type) return Boolean
      with Global => null;

   private

      type Entry_Type is record
         Key   : Aclida.UTF_8_Storage.Stored_String;
         Value : Aclida.UTF_8_Storage.Stored_String;
      end record;

      function Key_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Key));

      function Value_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Value));

      function Make_Entry (Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) return Entry_Type
      is ((Key => Aclida.UTF_8_Storage.To_Stored (Key), Value => Aclida.UTF_8_Storage.To_Stored (Value)));

      --  Same key text: an equivalence by construction, for the formal vector.
      function Entry_Equal (Left, Right : Entry_Type) return Boolean
      is (Aclida.UTF_8_Storage.Value (Left.Key) = Aclida.UTF_8_Storage.Value (Right.Key));

   end Hook_Context_Entries;

   subtype Hook_Context_Entry is Hook_Context_Entries.Entry_Type;

   --  The key of Item, a copy of its octets.
   function Key_Of (Item : Hook_Context_Entry) return Aclida.UTF_8.UTF_8_String renames Hook_Context_Entries.Key_Of;

   --  The value of Item, a copy of its octets.
   function Value_Of (Item : Hook_Context_Entry) return Aclida.UTF_8.UTF_8_String renames Hook_Context_Entries.Value_Of;

   --  The entry of Key and Value. Key_Of and Value_Of return them back.
   function Make_Entry (Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) return Hook_Context_Entry
   renames Hook_Context_Entries.Make_Entry;

   --  Equality for Hook_Context_Entry (by key only, for container operations).
   function Hook_Context_Equal (Left, Right : Hook_Context_Entry) return Boolean
   renames Hook_Context_Entries.Entry_Equal;

   package Hook_Context_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Hook_Context_Entry,
        "="          => Hook_Context_Equal);

   subtype Hook_Context is Hook_Context_Vectors.Vector;

end Aclida.CLI.Hook_Types;
