-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Value_Vectors_Contract_Client
  with SPARK_Mode => On
is

   procedure Deduce_Replace_Keeps_Other
     (Container : in out Vector; Position : Cursor; Other : Positive; New_Item : Aclida.UTF_8.UTF_8_String)
   is
      pragma Unreferenced (Other);
   begin
      --  The Post of Replace_Element (cursor) is the whole statement.
      Replace_Element (Container, Position, New_Item);
   end Deduce_Replace_Keeps_Other;

   procedure Deduce_Concatenation_Element (Left : Vector; Right : Vector) is
      pragma Unreferenced (Left, Right);
   begin
      --  The Post follows from the Posts of "&" and First_Element.
      null;
   end Deduce_Concatenation_Element;

   procedure Deduce_Second_Position (Container : Vector) is
      pragma Unreferenced (Container);
   begin
      --  The Post follows from the Posts of First, Next and Has_Element.
      null;
   end Deduce_Second_Position;

   procedure Deduce_Find_Returns_First (Container : Vector; Item : Aclida.UTF_8.UTF_8_String) is
      pragma Unreferenced (Container, Item);
   begin
      --  The Post follows from the Post of Find: the text at index 1 is Item, so no index before the result is.
      null;
   end Deduce_Find_Returns_First;

end Aclida.CLI.Value_Vectors_Contract_Client;
