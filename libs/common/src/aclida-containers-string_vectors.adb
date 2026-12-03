-------------------------------------------------------------------------------
--  Aclida.Containers.String_Vectors - Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Containers.String_Vectors
  with SPARK_Mode
is

   function Empty_Vector (Capacity : Capacity_Range) return Vector is
   begin
      return (Capacity => Capacity, Items => Vectors.Empty_Vector (Vectors.Capacity_Range (Capacity)));
   end Empty_Vector;

   function Length (Container : Vector) return Capacity_Range is
   begin
      return Capacity_Range (Vectors.Length (Container.Items));
   end Length;

   function Capacity (Container : Vector) return Capacity_Range is
   begin
      return Container.Capacity;
   end Capacity;

   function Is_Empty (Container : Vector) return Boolean is
   begin
      return Vectors.Is_Empty (Container.Items);
   end Is_Empty;

   function First_Index (Container : Vector) return Positive is
   begin
      return Vectors.First_Index (Container.Items);
   end First_Index;

   function Last_Index (Container : Vector) return Extended_Index is
   begin
      return Vectors.Last_Index (Container.Items);
   end Last_Index;

   function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Vectors.Element (Container.Items, Index));
   end Element;

   procedure Append (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Vectors.Append (Container.Items, Aclida.UTF_8_Storage.To_Stored (New_Item));
   end Append;

   procedure Clear (Container : in out Vector) is
   begin
      Vectors.Clear (Container.Items);
   end Clear;

   procedure Replace_Element (Container : in out Vector; Index : Positive; New_Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Vectors.Replace_Element (Container.Items, Index, Aclida.UTF_8_Storage.To_Stored (New_Item));
   end Replace_Element;

   procedure Append_String (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Append (Container, Item);
   end Append_String;

   function Get_String (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Element (Container, Index);
   end Get_String;

end Aclida.Containers.String_Vectors;
