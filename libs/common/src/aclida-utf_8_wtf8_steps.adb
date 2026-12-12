-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_WTF8_Steps
  with SPARK_Mode
is

   --  Put comes before the body of Atom, so that its proof sees the contract
   --  of Atom only, not its definition.

   ---------
   -- Put --
   ---------

   procedure Put (Value : Natural; Buffer : in out String; Written : in out Natural) is
      Length : constant Positive := Encoded_Length (Value);
      Octets : constant String := Atom (Value);
   begin
      pragma Assert (Octets'First = 1 and then Octets'Last = Length);
      pragma Assert (Length <= Buffer'Last - Written);
      Buffer (Written + 1 .. Written + Length) := Octets;
      Written := Written + Length;
   end Put;

   ----------
   -- Atom --
   ----------

   function Atom (Value : Natural) return String
   is (if Value < 16#80#
       then [Character'Val (Value)]
       elsif Value < 16#800#
       then [Character'Val (16#C0# + Value / 64), Character'Val (16#80# + Value mod 64)]
       elsif Value < 16#1_0000#
       then
         [Character'Val (16#E0# + Value / 4096),
          Character'Val (16#80# + (Value / 64) mod 64),
          Character'Val (16#80# + Value mod 64)]
       else
         [Character'Val (16#F0# + Value / 262_144),
          Character'Val (16#80# + (Value / 4096) mod 64),
          Character'Val (16#80# + (Value / 64) mod 64),
          Character'Val (16#80# + Value mod 64)]);

   -----------------
   -- Lemma_Atom --
   -----------------

   --  Each lemma is proved apart for each of the four lengths of an atom.

   procedure Lemma_Atom (Value : Natural) is
   begin
      if Value < 16#80# then
         null;
      elsif Value < 16#800# then
         null;
      elsif Value < 16#1_0000# then
         null;
      else
         null;
      end if;
   end Lemma_Atom;

   procedure Lemma_Atom_Well_Formed (Value : Natural) is
   begin
      if Value < 16#80# then
         null;
      elsif Value < 16#800# then
         null;
      elsif Value < 16#1_0000# then
         null;
      else
         null;
      end if;
   end Lemma_Atom_Well_Formed;

   procedure Lemma_Atom_Value (Value : Natural) is
   begin
      if Value < 16#80# then
         null;
      elsif Value < 16#800# then
         null;
      elsif Value < 16#1_0000# then
         null;
      else
         null;
      end if;
   end Lemma_Atom_Value;

   procedure Lemma_Atom_Bytes (Value : Natural) is
   begin
      if Value < 16#80# then
         null;
      elsif Value < 16#800# then
         null;
      elsif Value < 16#1_0000# then
         null;
      else
         null;
      end if;
   end Lemma_Atom_Bytes;

end Aclida.UTF_8_WTF8_Steps;
