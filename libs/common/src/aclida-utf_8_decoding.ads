-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The decoding of octets into well-formed UTF-8 (ADR-0045 D3 (a), Algorithm
--  R): the one decoder of Aclida, proved.
--
--  @description
--  Decode walks S through its boundaries (Aclida.UTF_8_Boundaries) one step
--  at a time (Aclida.UTF_8_Steps) and emits, for each step, the well-formed
--  sequence it consumes or U+FFFD (EF BF BD) for the maximal ill-formed
--  subpart it consumes. Aclida.UTF_8.Substitution.To_Well_Formed returns
--  Decode (S); the raw slices of Aclida.OS_Ingress_Decoding are stated on it.
--
--  Its postcondition is the ghost model Aclida.UTF_8_Decoded.Decodes. Decode
--  needs no memory beyond its result: a first walk counts the octets of the
--  result, a second one writes them in the result.
--
--  The ghost code and the postconditions are not executed (the assertion
--  policy below); GNATprove proves them. The precondition is checked.

with Aclida.UTF_8_Decoded;
with Aclida.UTF_8_Walk;

private package Aclida.UTF_8_Decoding
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   --  The decoding of S: each well-formed sequence kept, each maximal
   --  ill-formed subpart replaced by U+FFFD.
   function Decode (S : String) return String
   with
     Global => null,
     Pre    => S'Length <= Aclida.UTF_8_Walk.MAX_LENGTH,
     Post   =>
       Decode'Result'First = 1
       and then Decode'Result'Length <= 3 * S'Length
       and then Aclida.UTF_8_Decoded.Decodes (S, Decode'Result);

end Aclida.UTF_8_Decoding;
