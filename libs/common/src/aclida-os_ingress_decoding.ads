-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The scalar-to-octet boundaries of the well-formed text of a raw OS value
--  (pure SPARK, ADR-0045 section 4).
--
--  @description
--  The well-formed text of a raw value is Aclida.UTF_8.Substitution.To_Well_Formed
--  (Algorithm R: one U+FFFD per maximal ill-formed subpart). This package walks
--  the raw octets in the same steps, one step per scalar of that text, so that
--  the octets consumed by the first k scalars are known: B (k) is that count,
--  B (0) = 0. A text span [I, J) of scalars therefore maps to the raw octets
--  [B (I), B (J)) of the value that was received.
--
--  The walk is the loop of To_Well_Formed, shared through Advance. The
--  boundaries are total: asking for more scalars than the value holds returns
--  the raw length.

private package Aclida.OS_Ingress_Decoding
  with SPARK_Mode, Always_Terminates
is

   --  Consume the octets of the one scalar that starts at Offset (a well-formed
   --  sequence of Sequence_Width_At octets, or the maximal ill-formed subpart
   --  replaced by one U+FFFD). Offset moves forward by at least one octet and
   --  stays within Raw.
   procedure Advance (Raw : String; Offset : in out Natural)
   with
     Global => null,
     Pre    => Offset < Raw'Length,
     Post   => Offset > Offset'Old and then Offset <= Raw'Length;

   --  The number of scalars of the well-formed text of Raw: To_Well_Formed
   --  (Raw) has exactly this many code points.
   function Scalar_Count (Raw : String) return Natural
   with Global => null, Post => Scalar_Count'Result <= Raw'Length;

   --  The number of raw octets consumed by the first Scalars scalars of the
   --  well-formed text of Raw (B (Scalars)). Zero for Scalars = 0; Raw'Length
   --  when Scalars is at least Scalar_Count (Raw).
   function Octets_Before (Raw : String; Scalars : Natural) return Natural
   with
     Global => null,
     Post   =>
       Octets_Before'Result <= Raw'Length
       and then (if Scalars = 0 then Octets_Before'Result = 0);

end Aclida.OS_Ingress_Decoding;
