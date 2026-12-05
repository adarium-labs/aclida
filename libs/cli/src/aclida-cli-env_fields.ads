-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The raw octets of each field of a multi-value environment value (ADR-0045 section 4,
--  provenance rule: a field's raw value is the octets of its own span).
--
--  @description
--  A multi-value environment value is split on the ASCII separator ':'. The field
--  texts are the split of the well-formed text, and each field's raw octets are the
--  octets between two separator octets of the received value.
--
--  Why octets suffice: an ASCII octet is always a scalar of its own in Algorithm R
--  (Aclida.UTF_8.Substitution.To_Well_Formed): it never belongs to a multi-octet
--  sequence nor to a maximal ill-formed subpart. So the scalar boundary of the text
--  just before (and after) a separator is the octet position of that separator, which
--  is the boundary B (k) of Aclida.OS_Ingress_Decoding, and the field span [I, J) of
--  scalars maps to the octets [B (I), B (J)) of the value. The raw octets of a field
--  therefore never straddle a separator, and the substitution of the field's raw
--  octets is the field's own text.
--
--  Pure SPARK: no state is read (Global => null).

pragma SPARK_Mode (On);

private package Aclida.CLI.Env_Fields
  with Always_Terminates
is

   --  The separator of a multi-value environment value (FUNC-SHELL-002-H).
   Separator : constant Character := ':';

   --  The number of fields of a value: one more than the number of separator octets.
   function Field_Count (Raw : String) return Positive
   with
     Global => null,
     Pre    => Raw'First = 1 and then Raw'Length < Natural'Last,
     Post   => Field_Count'Result <= Raw'Length + 1;

   --  The raw octets of the field Index (1-based, in appearance order): the octets
   --  between the separators around it, empty for an empty field.
   function Field_Raw (Raw : String; Index : Positive) return String
   with
     Global => null,
     Pre    => Raw'First = 1 and then Raw'Length < Natural'Last and then Index <= Field_Count (Raw),
     Post   => Field_Raw'Result'First = 1 and then Field_Raw'Result'Length <= Raw'Length;

end Aclida.CLI.Env_Fields;
