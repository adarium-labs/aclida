-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;

package body Aclida.UTF_8_Steps
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8;

   --  Width of the sequence that Lead starts in Table 3-7, or 0 when Lead
   --  cannot start one (80 .. C1, F5 .. FF).
   function Lead_Width (Lead : Natural) return Natural
   is (if Lead in 16#C2# .. 16#DF#
       then 2
       elsif Lead in 16#E0# .. 16#EF#
       then 3
       elsif Lead in 16#F0# .. 16#F4#
       then 4
       else 0)
   with Global => null;

   --  The second octet of a sequence that Lead starts is allowed (Table 3-7
   --  restricts it after E0, ED, F0 and F4).
   function Second_Allowed (Lead, Octet : Natural) return Boolean
   is (case Lead is
         when 16#E0# => Octet in 16#A0# .. 16#BF#,
         when 16#ED# => Octet in 16#80# .. 16#9F#,
         when 16#F0# => Octet in 16#90# .. 16#BF#,
         when 16#F4# => Octet in 16#80# .. 16#8F#,
         when others => Octet in 16#80# .. 16#BF#)
   with Global => null;

   --------------------
   -- Subpart_Length --
   --------------------

   --  Lead and second octet right, then the third missing or wrong: two
   --  octets; a four-octet lead with right second and third octets and the
   --  fourth missing or wrong (no sequence starts at Offset): three octets.
   function Subpart_Length (S : String; Offset : Natural) return Positive
   is (if Lead_Width (Octet_At (S, Offset)) = 0
         or else S'Length - Offset < 2
         or else not Second_Allowed (Octet_At (S, Offset), Octet_At (S, Offset + 1))
       then 1
       elsif Lead_Width (Octet_At (S, Offset)) = 4
         and then S'Length - Offset >= 3
         and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
       then 3
       else 2);

   -----------------
   -- Is_Sequence --
   -----------------

   function Is_Sequence (S : String; Offset : Natural) return Boolean
   is (Sequence_Width_At (S, Offset) > 0);

   ----------------
   -- Step_Width --
   ----------------

   function Step_Width (S : String; Offset : Natural) return Positive
   is (if Sequence_Width_At (S, Offset) > 0 then Sequence_Width_At (S, Offset) else Subpart_Length (S, Offset));

   ---------------------------
   -- Lemma_Step_Definition --
   ---------------------------

   procedure Lemma_Step_Definition (S : String; Offset : Natural) is null;

   --------------------
   -- Lemma_Interior --
   --------------------

   procedure Lemma_Interior (S : String; Offset, Index : Natural) is null;

   ------------------------
   -- Lemma_Continuation --
   ------------------------

   procedure Lemma_Continuation (S : String; Offset : Natural) is null;

   --  The subpart of S at S_Offset is the subpart of T at T_Offset (same
   --  octets up to the end of T, the subpart does not leave T).
   procedure Lemma_Subpart_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S_Offset < S'Length
       and then T_Offset < T'Length
       and then T'Length - T_Offset <= S'Length - S_Offset
       and then (for all D in 0 .. T'Length - T_Offset - 1 =>
                   Octet_At (S, S_Offset + D) = Octet_At (T, T_Offset + D))
       and then Sequence_Width_At (S, S_Offset) = 0
       and then Sequence_Width_At (T, T_Offset) = 0
       and then Subpart_Length (S, S_Offset) <= T'Length - T_Offset,
     Post   => Subpart_Length (T, T_Offset) = Subpart_Length (S, S_Offset);

   procedure Lemma_Subpart_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural) is null;

   ----------------------
   -- Lemma_Step_Local --
   ----------------------

   procedure Lemma_Step_Local (S : String; S_Offset : Natural; T : String; T_Offset : Natural) is
   begin
      if Sequence_Width_At (S, S_Offset) > 0 then
         Aclida.UTF_8_Lemmas.Lemma_Same_Width (S, S_Offset, T, T_Offset);
         pragma Assert (Step_Width (T, T_Offset) = Step_Width (S, S_Offset));
      else
         if Sequence_Width_At (T, T_Offset) > 0 then
            Aclida.UTF_8_Lemmas.Lemma_Same_Width (T, T_Offset, S, S_Offset);
         end if;
         pragma Assert (Sequence_Width_At (T, T_Offset) = 0);
         Lemma_Subpart_Local (S, S_Offset, T, T_Offset);
      end if;
   end Lemma_Step_Local;

end Aclida.UTF_8_Steps;
