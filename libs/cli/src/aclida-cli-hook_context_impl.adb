-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Context_Impl - Full type of a hook context entry (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Hook_Context_Impl
  with SPARK_Mode
is

   function Key_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Key));

   function Value_Of (Item : Entry_Type) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Value));

   function Make_Entry (Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String) return Entry_Type
   is ((Key => Aclida.UTF_8_Storage.To_Stored (Key), Value => Aclida.UTF_8_Storage.To_Stored (Value)));

   function Entry_Equal (Left, Right : Entry_Type) return Boolean
   is (Aclida.UTF_8_Storage."=" (Left.Key, Right.Key));

end Aclida.CLI.Hook_Context_Impl;
