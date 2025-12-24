-------------------------------------------------------------------------------
--  Aclida.Containers.String_Vectors - Bounded Vector of Unbounded_String
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  SPARK-compatible bounded vector instantiation for Unbounded_String elements.
--
--  @description
--  This package provides a pre-instantiated formal vector container for
--  Unbounded_String values. The container is bounded with a fixed capacity,
--  making it suitable for SPARK proof obligations without heap analysis.
--
--  Usage example:
--    V : String_Vectors.Vector (Capacity => 100);
--    String_Vectors.Append (V, To_Unbounded_String ("hello"));

with SPARK.Containers.Formal.Vectors;
with Aclida.Standard_String_Operations;

package Aclida.Containers.String_Vectors with SPARK_Mode is

   package Ops renames Aclida.Standard_String_Operations;

   package Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Ops.Unbounded_String,
      "="          => Ops."=");

   subtype Vector is Vectors.Vector;
   subtype Extended_Index is Vectors.Extended_Index;
   subtype Capacity_Range is Vectors.Capacity_Range;

   No_Index : Extended_Index renames Vectors.No_Index;

   --  Core operations (re-exported for convenience)
   function Length (Container : Vector) return Capacity_Range
     renames Vectors.Length;

   function Is_Empty (Container : Vector) return Boolean
     renames Vectors.Is_Empty;

   function Capacity (Container : Vector) return Capacity_Range
     renames Vectors.Capacity;

   function Element
     (Container : Vector;
      Index     : Extended_Index) return Ops.Unbounded_String
     renames Vectors.Element;

   function First_Index (Container : Vector) return Positive
     renames Vectors.First_Index;

   function Last_Index (Container : Vector) return Extended_Index
     renames Vectors.Last_Index;

   procedure Append (Container : in Out Vector; New_Item : Ops.Unbounded_String)
     renames Vectors.Append;

   procedure Clear (Container : in out Vector)
     renames Vectors.Clear;

   procedure Replace_Element
     (Container : in out Vector;
      Index     : Positive;
      New_Item  : Ops.Unbounded_String)
     renames Vectors.Replace_Element;

   function Empty_Vector (Capacity : Capacity_Range := 10) return Vector
     renames Vectors.Empty_Vector;

   --  Convenience function: Create with default capacity
   function Create (Capacity : Capacity_Range := Default_Capacity) return Vector
     renames Vectors.Empty_Vector;

   --  String convenience operations
   procedure Append_String (Container : in out Vector; Item : String);
   --  Append a standard String to the vector (converts to Unbounded_String)

   function Get_String (Container : Vector; Index : Extended_Index) return String;
   --  Get element at Index as a standard String

end Aclida.Containers.String_Vectors;
