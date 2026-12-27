-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Context_Impl - Type of a hook context entry
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Context_Impl
--
--  Purpose: Declare the type of a hook context entry. Its full view (two
--  Stored_String) is in the private part. Aclida.CLI.Hook_Types exposes the
--  type as a subtype, so the components are not reached by clients
--  (ADR-0045 U5e, A-U5e-7.1).
--
--  Design Notes:
--    The formal vector over the entry is instantiated in the child unit
--    Aclida.CLI.Hook_Context_Impl.Vectors. A visible instance needs the full
--    type, and a child unit sees the private part of its parent.
--
--  External Effects: None.
--  Thread Safety:    Pure type definitions and functions.
--  SPARK Status:     Compatible (SPARK_Mode On).

with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Hook_Context_Impl
  with SPARK_Mode
is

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

end Aclida.CLI.Hook_Context_Impl;
