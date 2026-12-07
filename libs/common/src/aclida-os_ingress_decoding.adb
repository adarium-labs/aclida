-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8_Decoded.Properties;
with Aclida.UTF_8_Walk.Lemmas;

package body Aclida.OS_Ingress_Decoding
  with SPARK_Mode
is
   pragma
     Assertion_Policy
       (Ghost => Ignore, Post => Ignore, Loop_Invariant => Ignore, Assert => Ignore, Loop_Variant => Ignore);

   use Aclida.UTF_8_Walk.Lemmas;

   -------------
   -- Advance --
   -------------

   procedure Advance (Raw : String; Offset : in out Natural) is
   begin
      Offset := Offset + Aclida.UTF_8_Steps.Step_Width (Raw, Offset);
   end Advance;

   --  The walk of the scalars, without the octet count of Aclida.UTF_8_Walk: its
   --  postconditions split on S'Length <= MAX_LENGTH, and the loops need only the
   --  boundaries and the scalar count. Isolated here, the split stays out of the
   --  loop VCs.

   procedure Lemma_Scalar_Start (Raw : String)
   with
     Ghost,
     Global => null,
     Post   => Is_Boundary (Raw, 0) and then Is_Boundary (Raw, Raw'Length) and then Steps_To (Raw, 0) = 0;

   procedure Lemma_Scalar_Start (Raw : String) is
   begin
      Lemma_Walk_Start (Raw);
   end Lemma_Scalar_Start;

   procedure Lemma_Scalar_Next (Raw : String; Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Offset < Raw'Length and then Is_Boundary (Raw, Offset),
     Post   =>
       Is_Boundary (Raw, Offset + Aclida.UTF_8_Steps.Step_Width (Raw, Offset))
       and then Steps_To (Raw, Offset + Aclida.UTF_8_Steps.Step_Width (Raw, Offset)) = Steps_To (Raw, Offset) + 1;

   procedure Lemma_Scalar_Next (Raw : String; Offset : Natural) is
   begin
      Lemma_Walk_Next (Raw, Offset);
   end Lemma_Scalar_Next;

   --  A count of scalars at most the previous offset is below the offset after
   --  one step: the increment of the count cannot overflow.
   procedure Lemma_Count_Below (Count, Previous, Offset : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Count <= Previous and then Previous < Offset,
     Post   => Count < Offset;

   procedure Lemma_Count_Below (Count, Previous, Offset : Natural) is
      pragma Unreferenced (Count, Previous, Offset);
   begin
      null;
   end Lemma_Count_Below;

   ------------------
   -- Scalar_Count --
   ------------------

   function Scalar_Count (Raw : String) return Natural is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      Lemma_Scalar_Start (Raw);
      while Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Is_Boundary (Raw, Offset));
         pragma Loop_Invariant (Count = Steps_To (Raw, Offset));
         pragma Loop_Invariant (Count <= Offset);
         pragma Loop_Variant (Increases => Offset);

         declare
            Previous : constant Natural := Offset with Ghost;
         begin
            Lemma_Scalar_Next (Raw, Offset);
            Advance (Raw, Offset);
            Lemma_Count_Below (Count, Previous, Offset);
            Count := Count + 1;
         end;
      end loop;
      return Count;
   end Scalar_Count;

   -------------------
   -- Octets_Before --
   -------------------

   function Octets_Before (Raw : String; Scalars : Natural) return Natural is
      Offset : Natural := 0;
      Count  : Natural := 0;
   begin
      Lemma_Scalar_Start (Raw);
      while Count < Scalars and then Offset < Raw'Length loop
         pragma Loop_Invariant (Offset <= Raw'Length);
         pragma Loop_Invariant (Is_Boundary (Raw, Offset));
         pragma Loop_Invariant (Count = Steps_To (Raw, Offset));
         pragma Loop_Invariant (Count <= Scalars);
         pragma Loop_Invariant (Count <= Offset);
         pragma Loop_Variant (Increases => Offset);

         declare
            Previous : constant Natural := Offset with Ghost;
         begin
            Lemma_Scalar_Next (Raw, Offset);
            Advance (Raw, Offset);
            Lemma_Count_Below (Count, Previous, Offset);
            Count := Count + 1;
         end;
      end loop;
      return Offset;
   end Octets_Before;

   --  The boundaries of Before and Through scalars are in order.
   procedure Lemma_Ordered (Raw : String; Before, Through, From, Up_To : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       From <= Raw'Length
       and then Up_To <= Raw'Length
       and then Is_Boundary (Raw, Raw'Length)
       and then Before <= Through
       and then Through <= Steps_To (Raw, Raw'Length)
       and then Is_Boundary (Raw, From)
       and then Is_Boundary (Raw, Up_To)
       and then (Steps_To (Raw, From) = Before or else (From = Raw'Length and then Steps_To (Raw, From) < Before))
       and then (Steps_To (Raw, Up_To) = Through or else (Up_To = Raw'Length and then Steps_To (Raw, Up_To) < Through)),
     Post   => From <= Up_To;

   procedure Lemma_Ordered (Raw : String; Before, Through, From, Up_To : Natural) is
      pragma Unreferenced (Before, Through);
   begin
      if Up_To < From then
         Lemma_Steps_Increase (Raw, Up_To, From);
      end if;
   end Lemma_Ordered;

   --  The decoding of the octets of Raw between the boundaries From and Up_To
   --  is the part of the decoding of Raw between the octets emitted before
   --  them.
   procedure Lemma_Slice_Decodes (Raw, Slice : String; From, Up_To : Natural)
   with
     Ghost,
     Global => null,
     Pre    =>
       Raw'Length <= MAX_LENGTH
       and then From <= Up_To
       and then Up_To <= Raw'Length
       and then Is_Boundary (Raw, From)
       and then Is_Boundary (Raw, Up_To)
       and then Slice'First = 1
       and then Slice'Length = Up_To - From
       and then (for all K in 0 .. Slice'Length - 1 => Slice (1 + K) = Raw (Raw'First + From + K)),
     Post   =>
       Out_At (Raw, From) <= Out_At (Raw, Up_To)
       and then Out_At (Raw, Up_To) <= Aclida.UTF_8_Decoding.Decode (Raw)'Length
       and then Aclida.UTF_8_Decoding.Decode (Slice)
                = Aclida.UTF_8_Decoding.Decode (Raw) (1 + Out_At (Raw, From) .. Out_At (Raw, Up_To));

   procedure Lemma_Slice_Decodes (Raw, Slice : String; From, Up_To : Natural) is
   begin
      Aclida.UTF_8_Decoded.Properties.Lemma_Decoded_Slice
        (Raw, Slice, Aclida.UTF_8_Decoding.Decode (Raw), Aclida.UTF_8_Decoding.Decode (Slice), From, Up_To);
   end Lemma_Slice_Decodes;

   ---------------
   -- Raw_Slice --
   ---------------

   function Raw_Slice (Raw : String; Before, Through : Natural) return String is
      From  : constant Natural := Octets_Before (Raw, Before);
      Up_To : constant Natural := Octets_Before (Raw, Through);
   begin
      Lemma_Ordered (Raw, Before, Through, From, Up_To);
      if From = Up_To then
         Lemma_Slice_Decodes (Raw, "", From, Up_To);
         return "";
      end if;
      declare
         Result : constant String (1 .. Up_To - From) := Raw (Raw'First + From .. Raw'First + (Up_To - 1));
      begin
         Lemma_Slice_Decodes (Raw, Result, From, Up_To);
         return Result;
      end;
   end Raw_Slice;

end Aclida.OS_Ingress_Decoding;
