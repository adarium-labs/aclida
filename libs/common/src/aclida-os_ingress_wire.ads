-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  A Windows value as the walk of its UTF-16 code units: its raw octets, its text, its number of
--  scalars and its boundaries (private, SPARK, lot utf8-u3w W3).
--
--  @description
--  The code units are stored in a formal vector (Aclida.OS_Ingress_Units). Each function reads the
--  units back as the same Wide_String and walks it with Aclida.UTF_16_Walk: the text decodes the
--  units directly (an unpaired surrogate is one U+FFFD, three raw octets, one scalar), and the raw
--  octets are the WTF-8 form of the units (Aclida.UTF_8.WTF_8.From_UTF_16). The raw octets have
--  exactly the raw length of the walk (Aclida.UTF_16_Walk_Provenance), so every boundary lies
--  inside the value. The contracts are stated on Length and are proved here, in a small context,
--  so that the snapshot (Aclida.OS_Ingress_Value) only relies on them.

with Aclida.OS_Ingress_Units;
with Aclida.UTF_16_Walk;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.OS_Ingress_Wire
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   subtype Bounded_Units is Aclida.OS_Ingress_Units.Unit_Vector
   with Dynamic_Predicate => Aclida.OS_Ingress_Units.Count (Bounded_Units) <= Aclida.UTF_16_Walk.MAX_UNITS;

   --  The number of raw octets of the value: the raw length of the walk of its code units, which is the
   --  length of their WTF-8 form (Raw).
   function Length (Units : Bounded_Units) return Natural
   with
     Global => null,
     Post   =>
       Length'Result = Aclida.UTF_16_Walk.Raw_Length (Aclida.OS_Ingress_Units.To_Wide_String (Units))
       and then Length'Result >= Aclida.OS_Ingress_Units.Count (Units)
       and then Length'Result <= 3 * Aclida.OS_Ingress_Units.Count (Units);

   --  The raw octets of the value: the WTF-8 form of its code units.
   function Raw (Units : Bounded_Units) return String
   with Global => null, Post => Raw'Result'First = 1 and then Raw'Result'Length = Length (Units);

   --  The number of scalars of the text of the value.
   function Scalar_Count (Units : Bounded_Units) return Natural
   with Global => null, Post => Scalar_Count'Result <= Length (Units);

   --  The text of the value: the direct decoding of its code units.
   function Text (Units : Bounded_Units) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Length (Units) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => Text'Result'First = 1 and then Text'Result'Length <= 3 * Length (Units);

   --  The raw octets consumed by the first Scalars scalars of the text of the value.
   function Octets_Before (Units : Bounded_Units; Scalars : Natural) return Natural
   with
     Global => null,
     Post   => Octets_Before'Result <= Length (Units) and then (if Scalars = 0 then Octets_Before'Result = 0);

end Aclida.OS_Ingress_Wire;
