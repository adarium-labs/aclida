-------------------------------------------------------------------------------
--  Aclida.Containers.String_Vectors - Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

package body Aclida.Containers.String_Vectors
  with SPARK_Mode
is

   -------------------
   -- Append_String --
   -------------------

   procedure Append_String (Container : in out Vector; Item : String) is
   begin
      Append (Container, Ops.To_Unbounded_String (Item));
   end Append_String;

   ----------------
   -- Get_String --
   ----------------

   function Get_String (Container : Vector; Index : Extended_Index) return String is
   begin
      return Ops.To_String (Element (Container, Index));
   end Get_String;

end Aclida.Containers.String_Vectors;
