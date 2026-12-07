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
--  The walk is the loop of To_Well_Formed: one step of Aclida.UTF_8_Steps at
--  a time, through the boundaries of Aclida.UTF_8_Boundaries. The boundaries
--  are total: asking for more scalars than the value holds returns the raw
--  length. The postconditions state them on the ghost model of the walk
--  (Aclida.UTF_8_Walk: Steps_To counts the scalars before a boundary).
--
--  Raw_Slice cuts a raw value at two such boundaries: the octets that the
--  scalars [Before, Through) of the text were decoded from. Their decoding
--  (Aclida.UTF_8_Decoding.Decode, the body of To_Well_Formed) is the part of
--  the decoding of the value that these scalars make up: a cut at a
--  boundary keeps, step by step, the octets consumed and the octets emitted.
--
--  The ghost code and the postconditions are not executed (the assertion
--  policy below); GNATprove proves them. The preconditions are checked.

with Aclida.UTF_8.Substitution;
with Aclida.UTF_8_Boundaries;
with Aclida.UTF_8_Decoding;
with Aclida.UTF_8_Steps;
with Aclida.UTF_8_Walk;

private package Aclida.OS_Ingress_Decoding
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   use Aclida.UTF_8_Boundaries;
   use Aclida.UTF_8_Walk;

   --  Consume the octets of the one scalar that starts at Offset (a well-formed
   --  sequence of Sequence_Width_At octets, or the maximal ill-formed subpart
   --  replaced by one U+FFFD). Offset moves forward by at least one octet and
   --  stays within Raw.
   procedure Advance (Raw : String; Offset : in out Natural)
   with
     Global => null,
     Pre    => Offset < Raw'Length,
     Post   =>
       Offset = Offset'Old + Aclida.UTF_8_Steps.Step_Width (Raw, Offset'Old)
       and then Offset > Offset'Old
       and then Offset <= Raw'Length;

   --  The number of scalars of the well-formed text of Raw: To_Well_Formed
   --  (Raw) has exactly this many code points.
   function Scalar_Count (Raw : String) return Natural
   with
     Global => null,
     Pre    => Raw'Length <= MAX_LENGTH,
     Post   =>
       Scalar_Count'Result <= Raw'Length
       and then Is_Boundary (Raw, Raw'Length)
       and then Scalar_Count'Result = Steps_To (Raw, Raw'Length);

   --  The number of raw octets consumed by the first Scalars scalars of the
   --  well-formed text of Raw (B (Scalars)). Zero for Scalars = 0; Raw'Length
   --  when Scalars is at least Scalar_Count (Raw).
   function Octets_Before (Raw : String; Scalars : Natural) return Natural
   with
     Global => null,
     Pre    => Raw'Length <= MAX_LENGTH,
     Post   =>
       Octets_Before'Result <= Raw'Length
       and then (if Scalars = 0 then Octets_Before'Result = 0)
       and then Is_Boundary (Raw, Octets_Before'Result)
       and then (Steps_To (Raw, Octets_Before'Result) = Scalars
                 or else (Octets_Before'Result = Raw'Length and then Steps_To (Raw, Raw'Length) < Scalars));

   --  The number of octets of the well-formed text of the first Scalars
   --  scalars of Raw.
   function Text_Before (Raw : String; Scalars : Natural) return Natural
   is (Out_At (Raw, Octets_Before (Raw, Scalars)))
   with Ghost, Global => null, Pre => Raw'Length <= MAX_LENGTH;

   --  The octets of Raw that the scalars [Before, Through) of its well-formed
   --  text were decoded from: from Octets_Before (Raw, Before) up to
   --  Octets_Before (Raw, Through), with lower bound 1. Before <= Through <=
   --  Scalar_Count (Raw) is the caller's duty (the lexer's locations of a
   --  value within its argv element).
   function Raw_Slice (Raw : String; Before, Through : Natural) return String
   with
     Global => null,
     Pre    =>
       Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
       and then Before <= Through
       and then Through <= Scalar_Count (Raw),
     --@covers llr_8_parse.68
     --@covers llr_8_parse.69
     Post   =>
       Raw_Slice'Result'First = 1
       and then Octets_Before (Raw, Before) <= Octets_Before (Raw, Through)
       and then Raw_Slice'Result'Length = Octets_Before (Raw, Through) - Octets_Before (Raw, Before)
       and then (for all K in 0 .. Raw_Slice'Result'Length - 1 =>
                   Raw_Slice'Result (1 + K) = Raw (Raw'First + Octets_Before (Raw, Before) + K))
       and then Text_Before (Raw, Before) <= Text_Before (Raw, Through)
       and then Text_Before (Raw, Through) <= Aclida.UTF_8_Decoding.Decode (Raw)'Length
       and then Aclida.UTF_8_Decoding.Decode (Raw_Slice'Result)
                = Aclida.UTF_8_Decoding.Decode (Raw) (1 + Text_Before (Raw, Before) .. Text_Before (Raw, Through));

end Aclida.OS_Ingress_Decoding;
