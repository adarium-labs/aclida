-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The formal vector of raw octets that stores an environment value, with its length
--  stated as the last index.
--
--  @description
--  The SPARKlib vector relates its length to its last index only through big-integer
--  model functions, which exhaust the proof step budget when they are part of a larger
--  proof context. This unit states that relation once, in a small context: the length of
--  an octet vector is its last index (First = 1), and Append_Octet raises it by one. The
--  users (Aclida.OS_Ingress_Value) reason over the last index only.

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress_Octets
  with SPARK_Mode, Always_Terminates
is

   package Octet_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors
     (Index_Type => Positive, Element_Type => Character);

   subtype Octet_Vector is Octet_Vectors.Vector;

   --  The number of octets of the vector: its last index, the first index being 1.
   function Count (Octets : Octet_Vector) return Natural
   with Global => null;

   --  The vector of no octet.
   function Empty return Octet_Vector
   with Global => null, Post => Count (Empty'Result) = 0;

   --  The octet at Index.
   function Octet (Octets : Octet_Vector; Index : Positive) return Character
   with Global => null, Pre => Index <= Count (Octets);

   --  The octets of the vector as a string of lower bound 1.
   function To_String (Octets : Octet_Vector) return String
   with Global => null, Post => To_String'Result'First = 1 and then To_String'Result'Length = Count (Octets);

   --  The vector holding the given octets.
   function From_String (Raw : String) return Octet_Vector
   with Global => null, Pre => Raw'Length < Positive'Last, Post => Count (From_String'Result) = Raw'Length;

   --  The number of scalars of the well-formed text of the octets (Algorithm R).
   function Scalar_Count (Octets : Octet_Vector) return Natural
   with
     Global => null,
     Pre    => Count (Octets) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Scalar_Count'Result <= Count (Octets);

   --  The well-formed text of the octets (Algorithm R).
   function Text (Octets : Octet_Vector) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Count (Octets) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Text'Result'First = 1 and then Text'Result'Length <= 3 * Count (Octets);

   --  The octets consumed by the first Scalars scalars of the text.
   function Octets_Before (Octets : Octet_Vector; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => Count (Octets) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Octets_Before'Result <= Count (Octets) and then (if Scalars = 0 then Octets_Before'Result = 0);

   --  Appends one octet.
   procedure Append_Octet (Octets : in out Octet_Vector; Item : Character)
   with Global => null, Pre => Count (Octets) < Positive'Last, Post => Count (Octets) = Count (Octets)'Old + 1;

end Aclida.OS_Ingress_Octets;
