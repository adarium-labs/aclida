-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Lemmas;
with Aclida.UTF_8_Walk.Lemmas;

package body Aclida.UTF_8_Decoded.Properties
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   use Aclida.UTF_8;
   use Aclida.UTF_8_Walk.Lemmas;

   --  The octets the step at the boundary P emits are covered in T.
   procedure Lemma_Step_Covered (S, T : String; P : Natural)
   with
     Ghost,
     Global => null,
     Pre    => S'Length <= MAX_LENGTH and then Decodes (S, T) and then P < S'Length and then Is_Boundary (S, P),
     Post   =>
       Is_Boundary (S, P + Step_Width (S, P))
       and then Out_At (S, P + Step_Width (S, P)) = Out_At (S, P) + Emit_Width (S, P)
       and then Out_At (S, P + Step_Width (S, P)) <= T'Length
       and then (for all D in 0 .. Emit_Width (S, P) - 1 => Is_Covered (T, Out_At (S, P) + D));

   procedure Lemma_Step_Covered (S, T : String; P : Natural) is
      Start : Natural;
   begin
      Lemma_Walk_Next (S, P);
      Lemma_Decodes_Step (S, T, S'Length, P);
      Lemma_Out_Increase (S, P + Step_Width (S, P), S'Length);
      Lemma_Step_Definition (S, P);
      Start := Out_At (S, P);
      if Is_Sequence (S, P) then
         Aclida.UTF_8_Lemmas.Lemma_Same_Width (S, P, T, Start);
      else
         pragma Assert (Octet_At (T, Start) = 16#EF#);
         pragma Assert (Octet_At (T, Start + 1) = 16#BF#);
         pragma Assert (Octet_At (T, Start + 2) = 16#BD#);
      end if;
      pragma Assert (Sequence_Width_At (T, Start) = Emit_Width (S, P));
      for D in 0 .. Emit_Width (S, P) - 1 loop
         Aclida.UTF_8_Lemmas.Lemma_Covered_Inside (T, Start, Start + D);
         pragma Loop_Invariant (for all E in 0 .. D => Is_Covered (T, Start + E));
      end loop;
   end Lemma_Step_Covered;

   -------------------------------
   -- Lemma_Decoded_Well_Formed --
   -------------------------------

   procedure Lemma_Decoded_Well_Formed (S, T : String) is
      P : Natural := 0;
   begin
      Lemma_Walk_Start (S);
      while P < S'Length loop
         pragma Loop_Invariant (P <= S'Length);
         pragma Loop_Invariant (Is_Boundary (S, P));
         pragma Loop_Invariant (Out_At (S, P) <= T'Length);
         pragma Loop_Invariant (for all J in 0 .. Out_At (S, P) - 1 => Is_Covered (T, J));
         pragma Loop_Variant (Increases => P);

         Lemma_Step_Covered (S, T, P);
         P := P + Step_Width (S, P);
      end loop;
   end Lemma_Decoded_Well_Formed;

   --  At a boundary of well-formed octets, a well-formed sequence starts.
   procedure Lemma_Boundary_Sequence (S : String; P : Natural)
   with
     Ghost,
     Global => null,
     Pre    => P < S'Length and then Is_Well_Formed (S) and then Is_Boundary (S, P),
     Post   => Is_Sequence (S, P);

   procedure Lemma_Boundary_Sequence (S : String; P : Natural) is
   begin
      pragma Assert (Is_Covered (S, P));
      Lemma_Step_Definition (S, P);
      for Back in 1 .. Natural'Min (3, P) loop
         if Sequence_Width_At (S, P - Back) > Back then
            Lemma_Step_Definition (S, P - Back);
            Lemma_Boundary_Back (S, P, Back);
         end if;
         pragma Loop_Invariant (for all B in 1 .. Back => Sequence_Width_At (S, P - B) <= B);
      end loop;
   end Lemma_Boundary_Sequence;

   --  One step of the identity proof: on well-formed octets, the step at the
   --  boundary P emits the octets it consumes, at the same offset.
   procedure Lemma_Identity_Step (S, T : String; P : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Decodes (S, T)
       and then Is_Well_Formed (S)
       and then P < S'Length
       and then Is_Boundary (S, P)
       and then Out_At (S, P) = P,
     Post   =>
       Is_Boundary (S, P + Step_Width (S, P))
       and then Out_At (S, P + Step_Width (S, P)) = P + Step_Width (S, P)
       and then P + Step_Width (S, P) <= T'Length
       and then (for all D in 0 .. Step_Width (S, P) - 1 => T (T'First + P + D) = S (S'First + P + D));

   procedure Lemma_Identity_Step (S, T : String; P : Natural) is
   begin
      Lemma_Walk_Next (S, P);
      Lemma_Decodes_Step (S, T, S'Length, P);
      Lemma_Out_Increase (S, P + Step_Width (S, P), S'Length);
      Lemma_Boundary_Sequence (S, P);
   end Lemma_Identity_Step;

   ----------------------------
   -- Lemma_Decoded_Identity --
   ----------------------------

   procedure Lemma_Decoded_Identity (S, T : String) is
      P : Natural := 0;
   begin
      Lemma_Walk_Start (S);
      while P < S'Length loop
         pragma Loop_Invariant (P <= S'Length);
         pragma Loop_Invariant (Is_Boundary (S, P));
         pragma Loop_Invariant (Out_At (S, P) = P);
         pragma Loop_Invariant (P <= T'Length);
         pragma Loop_Invariant (for all J in 0 .. P - 1 => T (T'First + J) = S (S'First + J));
         pragma Loop_Variant (Increases => P);

         Lemma_Identity_Step (S, T, P);
         P := P + Step_Width (S, P);
      end loop;
      pragma Assert (T'Length = S'Length);
      pragma Assert (for all J in 0 .. S'Length - 1 => T (T'First + J) = S (S'First + J));
   end Lemma_Decoded_Identity;

   --  The slice and S are walked together: Q in the slice, From + Q in S.
   --  The facts that hold at each boundary Q of the walk.
   function Walked_Together (S, Slice, Text, Slice_Text : String; From, Up_To, Q : Natural) return Boolean
   is (Q <= Slice'Length
       and then Is_Boundary (Slice, Q)
       and then Is_Boundary (S, From + Q)
       and then Out_At (S, From) <= Out_At (S, From + Q)
       and then Out_At (Slice, Q) = Out_At (S, From + Q) - Out_At (S, From)
       and then Out_At (Slice, Q) <= Slice_Text'Length
       and then Out_At (S, From + Q) <= Text'Length
       and then (for all J in 0 .. Out_At (Slice, Q) - 1 =>
                   Slice_Text (Slice_Text'First + J) = Text (Text'First + Out_At (S, From) + J)))
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then From <= Up_To
       and then Up_To <= S'Length
       and then Is_Boundary (S, From)
       and then Slice'Length = Up_To - From;

   --  One step of the walk of the slice and S together.
   procedure Lemma_Slice_Step (S, Slice, Text, Slice_Text : String; From, Up_To, Q : Natural)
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
       and then Decodes (Slice, Slice_Text)
       and then Q < Slice'Length
       and then Walked_Together (S, Slice, Text, Slice_Text, From, Up_To, Q),
     Post   =>
       Q + Step_Width (Slice, Q) <= Slice'Length
       and then Walked_Together (S, Slice, Text, Slice_Text, From, Up_To, Q + Step_Width (Slice, Q));

   procedure Lemma_Slice_Step (S, Slice, Text, Slice_Text : String; From, Up_To, Q : Natural) is
   begin
      Lemma_No_Straddle (S, From + Q, Up_To);
      Lemma_Step_Local (S, From + Q, Slice, Q);
      Lemma_Walk_Next (S, From + Q);
      Lemma_Walk_Next (Slice, Q);
      Lemma_Out_Increase (S, From + Q + Step_Width (S, From + Q), S'Length);
      Lemma_Out_Increase (Slice, Q + Step_Width (Slice, Q), Slice'Length);
      Lemma_Decodes_Step (S, Text, S'Length, From + Q);
      Lemma_Decodes_Step (Slice, Slice_Text, Slice'Length, Q);
      declare
         Slice_Base : constant Natural := Out_At (Slice, Q);
         Text_Base  : constant Natural := Out_At (S, From + Q);
         Origin     : constant Natural := Out_At (S, From);
      begin
         pragma Assert (Text_Base = Origin + Slice_Base);
         pragma Assert (Emit_Width (Slice, Q) = Emit_Width (S, From + Q));
         for D in 0 .. Emit_Width (Slice, Q) - 1 loop
            pragma Assert (Slice_Text (Slice_Text'First + Slice_Base + D) = Emit_Octet (Slice, Q, D));
            pragma Assert (Text (Text'First + Text_Base + D) = Emit_Octet (S, From + Q, D));
            pragma Assert (Emit_Octet (Slice, Q, D) = Emit_Octet (S, From + Q, D));
            pragma
              Loop_Invariant
                (for all J in Slice_Base .. Slice_Base + D =>
                   Slice_Text (Slice_Text'First + J) = Text (Text'First + Origin + J));
         end loop;
         pragma Assert (Out_At (Slice, Q + Step_Width (Slice, Q)) = Slice_Base + Emit_Width (Slice, Q));
         pragma
           Assert
             (for all J in 0 .. Slice_Base - 1 => Slice_Text (Slice_Text'First + J) = Text (Text'First + Origin + J));
         pragma
           Assert
             (for all J in 0 .. Slice_Base + Emit_Width (Slice, Q) - 1 =>
                Slice_Text (Slice_Text'First + J) = Text (Text'First + Origin + J));
      end;
   end Lemma_Slice_Step;

   -------------------------
   -- Lemma_Decoded_Slice --
   -------------------------

   procedure Lemma_Decoded_Slice (S, Slice, Text, Slice_Text : String; From, Up_To : Natural) is
      Q : Natural := 0;
   begin
      Lemma_Walk_Start (S);
      Lemma_Walk_Start (Slice);
      Lemma_Out_Increase (S, From, S'Length);
      while Q < Slice'Length loop
         pragma Loop_Invariant (Walked_Together (S, Slice, Text, Slice_Text, From, Up_To, Q));
         pragma Loop_Variant (Increases => Q);

         Lemma_Slice_Step (S, Slice, Text, Slice_Text, From, Up_To, Q);
         Q := Q + Step_Width (Slice, Q);
      end loop;
   end Lemma_Decoded_Slice;

end Aclida.UTF_8_Decoded.Properties;
