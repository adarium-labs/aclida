-------------------------------------------------------------------------------
--  Aclida.Containers.String_Vectors - Bounded Vector of UTF-8 Text
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  SPARK-compatible bounded vector of UTF-8 text (ADR-0045).
--
--  @description
--  This package provides a bounded container of text. The capacity is fixed
--  at creation, which makes it suitable for SPARK proof obligations without
--  heap analysis. Each element is stored as Aclida.UTF_8_Storage.Stored_String,
--  so its octets are well-formed UTF-8 by the type invariant. The operations
--  take and return Aclida.UTF_8.UTF_8_String: an element comes back with lower
--  bound 1, and an appended text must be well-formed (the caller proves it or
--  converts with Aclida.UTF_8.Substitution.To_Well_Formed).
--
--  Usage example:
--    V : String_Vectors.Vector := String_Vectors.Empty_Vector (100);
--    String_Vectors.Append (V, "hello");

with Ada.Containers;

with Aclida.UTF_8;

private with SPARK.Containers.Formal.Vectors;
private with Aclida.UTF_8_Storage;

package Aclida.Containers.String_Vectors
  with SPARK_Mode
is

   subtype Capacity_Range is Ada.Containers.Count_Type;

   use type Ada.Containers.Count_Type;

   subtype Extended_Index is Natural;

   No_Index : constant Extended_Index := 0;

   --  A bounded vector of UTF-8 texts, with Capacity as its discriminant.
   type Vector (Capacity : Capacity_Range) is private;

   --  The number of texts; completed in the private part with the
   --  expression of the formal vector, so that proof sees its length.
   function Length (Container : Vector) return Capacity_Range
   with Global => null;

   --  An empty vector of the given capacity.
   function Empty_Vector (Capacity : Capacity_Range) return Vector
   with Global => null, Post => Empty_Vector'Result.Capacity = Capacity and then Length (Empty_Vector'Result) = 0;

   function Capacity (Container : Vector) return Capacity_Range
   with Global => null, Post => Capacity'Result = Container.Capacity;

   function Is_Empty (Container : Vector) return Boolean
   with Global => null, Post => Is_Empty'Result = (Length (Container) = 0);

   function First_Index (Container : Vector) return Positive
   with Global => null, Post => First_Index'Result = 1;

   function Last_Index (Container : Vector) return Extended_Index
   with Global => null, Post => Last_Index'Result = Natural (Length (Container));

   --  The text at Index, with lower bound 1.
   function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Element'Result'First = 1;

   --  Appends New_Item. The vector must not be full.
   procedure Append (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Length (Container) < Container.Capacity,
     Post   => Length (Container) = Length (Container)'Old + 1;

   procedure Clear (Container : in out Vector)
   with Global => null, Post => Length (Container) = 0;

   procedure Replace_Element (Container : in out Vector; Index : Positive; New_Item : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => Index <= Natural (Length (Container));

   --  Append a text to the vector (same as Append).
   procedure Append_String (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => Length (Container) < Container.Capacity;

   --  The text at Index (same as Element).
   function Get_String (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Get_String'Result'First = 1;

private

   --  Equality of the stored texts (octets): an equivalence by construction,
   --  for the formal vector (as Aclida.CLI.Stored_String_Vectors does).
   function Same_Text (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Text);

   type Vector (Capacity : Capacity_Range) is record
      Items : Vectors.Vector (Capacity);
   end record;

   function Length (Container : Vector) return Capacity_Range
   is (Capacity_Range (Vectors.Length (Container.Items)));

end Aclida.Containers.String_Vectors;
