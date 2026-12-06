-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Properties of the decoding of octets into well-formed UTF-8 (ghost
--  lemmas over Aclida.UTF_8_Decoded).
--
--  @description
--  The decoding T of S is well-formed UTF-8; it is S itself when S is well
--  formed; and it commutes with a cut at two boundaries: the decoding of the
--  octets of S between the boundaries From and Up_To is the part of T
--  between Out_At (S, From) and Out_At (S, Up_To). The last property is
--  proved by walking the slice and S together, one step at a time: the step
--  at a boundary of the slice consumes and emits the same octets as the step
--  at the same place of S (Aclida.UTF_8_Steps.Lemma_Step_Local), since no
--  step of S runs past Up_To.
--
--  Every entity is ghost and not executed (the assertion policy below);
--  GNATprove proves the lemmas.

with Aclida.UTF_8;

package Aclida.UTF_8_Decoded.Properties
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The decoding is well-formed UTF-8.
   procedure Lemma_Decoded_Well_Formed (S, T : String)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_LENGTH and then Decodes (S, T),
     Post   => Aclida.UTF_8.Is_Well_Formed (T);

   --  The decoding of well-formed octets is the octets themselves.
   procedure Lemma_Decoded_Identity (S, T : String)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_LENGTH and then Decodes (S, T) and then Aclida.UTF_8.Is_Well_Formed (S),
     Post   => T = S;

   --  The decoding Slice_Text of the octets of S between the boundaries From
   --  and Up_To is the part of the decoding Text of S between Out_At (S, From)
   --  and Out_At (S, Up_To).
   procedure Lemma_Decoded_Slice (S, Slice, Text, Slice_Text : String; From, Up_To : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then From <= Up_To
       and then Up_To <= S'Length
       and then Is_Boundary (S, From)
       and then Is_Boundary (S, Up_To)
       and then Slice'Length = Up_To - From
       and then (for all K in 0 .. Slice'Length - 1 => Slice (Slice'First + K) = S (S'First + From + K))
       and then Decodes (S, Text)
       and then Decodes (Slice, Slice_Text),
     Post   =>
       Out_At (S, From) <= Out_At (S, Up_To)
       and then Out_At (S, Up_To) <= Text'Length
       and then Slice_Text'Length = Out_At (S, Up_To) - Out_At (S, From)
       and then (for all J in 0 .. Slice_Text'Length - 1 =>
                   Slice_Text (Slice_Text'First + J) = Text (Text'First + Out_At (S, From) + J));

end Aclida.UTF_8_Decoded.Properties;
