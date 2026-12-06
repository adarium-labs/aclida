-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Boundaries;
with Aclida.UTF_8_Steps;
with Aclida.UTF_8_Walk.Lemmas;

package body Aclida.UTF_8_Decoding
  with SPARK_Mode
is
   --  Put_Step is internal: its precondition states the ghost model only, so
   --  it is not executed either (the precondition of Decode is).
   pragma
     Assertion_Policy
       (Ghost          => Ignore,
        Pre            => Ignore,
        Post           => Ignore,
        Loop_Invariant => Ignore,
        Assert         => Ignore,
        Loop_Variant   => Ignore);

   use Aclida.UTF_8_Boundaries;
   use Aclida.UTF_8_Decoded;
   use Aclida.UTF_8_Steps;
   use Aclida.UTF_8_Walk;
   use Aclida.UTF_8_Walk.Lemmas;

   --  New_T is Old_T with the step at Offset written at Out_At (S, Offset):
   --  the octets before it unchanged, the octets of the step after them.
   function Step_Written (S, Old_T, New_T : String; Offset : Natural) return Boolean
   is ((for all J in 0 .. Out_At (S, Offset) - 1 => New_T (New_T'First + J) = Old_T (Old_T'First + J))
       and then (for all D in 0 .. Emit_Width (S, Offset) - 1 =>
                   New_T (New_T'First + Out_At (S, Offset) + D) = Emit_Octet (S, Offset, D)))
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset < S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Offset + Step_Width (S, Offset))
       and then Out_At (S, Offset + Step_Width (S, Offset)) = Out_At (S, Offset) + Emit_Width (S, Offset)
       and then New_T'First = Old_T'First
       and then New_T'Length = Old_T'Length
       and then Out_At (S, Offset + Step_Width (S, Offset)) <= New_T'Length;

   --  Lemma as a function, for a postcondition that names the value of T
   --  before the step was written: when New_T is Old_T with the step at
   --  Offset written, it decodes S up to the next boundary. The hypotheses
   --  are in the result, so that the postcondition holds wherever the
   --  function is called.
   function Lemma_Step_Written (S, Old_T, New_T : String; Offset : Natural) return Boolean
   with
     Ghost,
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset < S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Offset + Step_Width (S, Offset))
       and then Out_At (S, Offset + Step_Width (S, Offset)) = Out_At (S, Offset) + Emit_Width (S, Offset)
       and then New_T'First = Old_T'First
       and then New_T'Length = Old_T'Length
       and then Out_At (S, Offset + Step_Width (S, Offset)) <= New_T'Length,
     Post   =>
       Lemma_Step_Written'Result
       = (Decodes_Up_To (S, Old_T, Offset) and then Step_Written (S, Old_T, New_T, Offset))
       and then (if Lemma_Step_Written'Result
                 then Decodes_Up_To (S, New_T, Offset + Step_Width (S, Offset)));

   function Lemma_Step_Written (S, Old_T, New_T : String; Offset : Natural) return Boolean is
   begin
      if Decodes_Up_To (S, Old_T, Offset) and then Step_Written (S, Old_T, New_T, Offset) then
         Lemma_Decodes_Frame (S, Old_T, New_T, Offset);
         Lemma_Decodes_Extend (S, New_T, Offset);
         return True;
      end if;
      return False;
   end Lemma_Step_Written;

   --  Writes the octets the step at the boundary Offset emits in T, from
   --  offset Position = Out_At (S, Offset).
   procedure Put_Step (T : in out String; S : String; Offset, Position : Natural)
   with
     Global => null,
     Pre    =>
       S'Length <= MAX_LENGTH
       and then Offset < S'Length
       and then Is_Boundary (S, Offset)
       and then Is_Boundary (S, Offset + Step_Width (S, Offset))
       and then Position = Out_At (S, Offset)
       and then Out_At (S, Offset + Step_Width (S, Offset)) = Position + Emit_Width (S, Offset)
       and then Out_At (S, Offset + Step_Width (S, Offset)) <= T'Length
       and then Decodes_Up_To (S, T, Offset),
     Post   => Lemma_Step_Written (S, T'Old, T, Offset);

   procedure Put_Step (T : in out String; S : String; Offset, Position : Natural) is
   begin
      for D in 0 .. Emit_Width (S, Offset) - 1 loop
         T (T'First + Position + D) := Emit_Octet (S, Offset, D);
         pragma Loop_Invariant (for all E in 0 .. D => T (T'First + Position + E) = Emit_Octet (S, Offset, E));
         pragma Loop_Invariant (for all J in 0 .. Position - 1 => T (T'First + J) = T'Loop_Entry (T'First + J));
      end loop;
   end Put_Step;

   --  The length of the decoding of S: the octets the walk emits.
   function Decoded_Length (S : String) return Natural
   with
     Global => null,
     Pre    => S'Length <= MAX_LENGTH,
     Post   => Is_Boundary (S, S'Length) and then Decoded_Length'Result = Out_At (S, S'Length);

   function Decoded_Length (S : String) return Natural is
      Offset : Natural := 0;
      Total  : Natural := 0;
   begin
      Lemma_Walk_Start (S);
      while Offset < S'Length loop
         pragma Loop_Invariant (Offset <= S'Length);
         pragma Loop_Invariant (Is_Boundary (S, Offset));
         pragma Loop_Invariant (Total = Out_At (S, Offset));
         pragma Loop_Variant (Increases => Offset);

         Lemma_Walk_Next (S, Offset);
         Total := Total + Emit_Width (S, Offset);
         Offset := Offset + Step_Width (S, Offset);
      end loop;
      return Total;
   end Decoded_Length;

   ------------
   -- Decode --
   ------------

   --  A first walk counts the octets of the result (Decoded_Length), a
   --  second one writes them.
   function Decode (S : String) return String is
      Total  : constant Natural := Decoded_Length (S);
      Offset : Natural := 0;
   begin
      Lemma_Walk_Start (S);

      --  Second walk: the octets of the result.
      return Result : String (1 .. Total) := [others => ASCII.NUL] do
         declare
            Position : Natural := 0;
         begin
            Lemma_Decodes_Start (S, Result);
            while Offset < S'Length loop
               pragma Loop_Invariant (Offset <= S'Length);
               pragma Loop_Invariant (Is_Boundary (S, Offset));
               pragma Loop_Invariant (Position = Out_At (S, Offset));
               pragma Loop_Invariant (Decodes_Up_To (S, Result, Offset));
               pragma Loop_Variant (Increases => Offset);

               Lemma_Walk_Next (S, Offset);
               Lemma_Out_Increase (S, Offset + Step_Width (S, Offset), S'Length);
               Put_Step (Result, S, Offset, Position);
               Position := Position + Emit_Width (S, Offset);
               Offset := Offset + Step_Width (S, Offset);
            end loop;
         end;
      end return;
   end Decode;

end Aclida.UTF_8_Decoding;
