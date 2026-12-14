-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The formal vector of UTF-16 code units that stores a Windows environment value, with its
--  length stated as the last index.
--
--  @description
--  The same shape as Aclida.OS_Ingress_Octets, for code units: the length of a vector is its
--  last index (First = 1), and the units come back exactly as they were given (same units,
--  same order). A Windows value is kept as its code units, so that its text and boundaries
--  are those of the walk of the units and its WTF-8 octets are the encoding of the same
--  units: the same function of the same vector, so the facts proved for one hold for the
--  other.

with SPARK.Containers.Formal.Unbounded_Vectors;

private package Aclida.OS_Ingress_Units
  with SPARK_Mode, Always_Terminates
is
   --  The postconditions that compare the units one by one are proved, not evaluated.
   pragma Assertion_Policy (Post => Ignore);
   pragma Unevaluated_Use_Of_Old (Allow);

   package Unit_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Wide_Character);

   subtype Unit_Vector is Unit_Vectors.Vector;

   --  The number of units of the vector: its last index, the first index being 1.
   function Count (Units : Unit_Vector) return Natural
   with Global => null;

   --  The vector of no unit.
   function Empty return Unit_Vector
   with Global => null, Post => Count (Empty'Result) = 0;

   --  The unit at Index.
   function Unit (Units : Unit_Vector; Index : Positive) return Wide_Character
   with Global => null, Pre => Index <= Count (Units);

   --  The units of the vector as a string of lower bound 1.
   function To_Wide_String (Units : Unit_Vector) return Wide_String
   with
     Global => null,
     Post   =>
       To_Wide_String'Result'First = 1
       and then To_Wide_String'Result'Length = Count (Units)
       and then (for all Index in 1 .. Count (Units) => To_Wide_String'Result (Index) = Unit (Units, Index));

   --  The vector holding the given units, exactly: the same units in the same order.
   function From_Wide_String (Units : Wide_String) return Unit_Vector
   with
     Global => null,
     Pre    => Units'Length < Positive'Last,
     Post   =>
       Count (From_Wide_String'Result) = Units'Length
       and then (for all Index in 1 .. Units'Length =>
                   Unit (From_Wide_String'Result, Index) = Units (Units'First + (Index - 1)));

   --  Appends one unit.
   procedure Append_Unit (Units : in out Unit_Vector; Item : Wide_Character)
   with
     Global => null,
     Pre    => Count (Units) < Positive'Last,
     Post   =>
       Count (Units) = Count (Units)'Old + 1
       and then (for all Index in 1 .. Count (Units)'Old => Unit (Units, Index) = Unit (Units'Old, Index))
       and then Unit (Units, Count (Units)) = Item;

end Aclida.OS_Ingress_Units;
