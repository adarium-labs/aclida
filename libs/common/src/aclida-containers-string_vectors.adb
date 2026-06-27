-------------------------------------------------------------------------------
--  Aclida.Containers.String_Vectors - Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Containers.String_Vectors
  with SPARK_Mode
is

   procedure Append_String (Container : in out Vector; Item : String_Type) is
   begin
      Append (Container, Item);
   end Append_String;

   function Get_String
     (Container : Vector; Index : Extended_Index) return String_Type
   is
   begin
      return Element (Container, Index);
   end Get_String;

end Aclida.Containers.String_Vectors;
