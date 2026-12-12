-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Prefix_Lemmas
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);

   use Aclida.UTF_8_WTF8_Steps;

   ---------------------------
   -- Is_Well_Formed_Prefix --
   ---------------------------

   function Is_Well_Formed_Prefix (Buffer : String; Length : Natural) return Boolean
   is (Aclida.UTF_8.Is_Well_Formed (Buffer (Buffer'First .. Buffer'First + (Length - 1))));

   -----------------
   -- Lemma_Empty --
   -----------------

   procedure Lemma_Empty (Buffer : String) is null;

   ------------------
   -- Lemma_Append --
   ------------------

   procedure Lemma_Append (Before, After : String; Kept, Written, Value : Natural) is
      Old_Part : constant String := Before (Before'First .. Before'First + (Kept - 1));
      New_Part : constant String := After (After'First .. After'First + (Written - 1));
      Octets   : constant String := Atom (Value);
   begin
      Lemma_Atom (Value);
      Lemma_Atom_Well_Formed (Value);
      Aclida.UTF_8.Lemma_Concatenation (Old_Part, Octets);
      pragma Assert (New_Part = Old_Part & Octets);
      Aclida.UTF_8.Lemma_Equal_Content (New_Part, Old_Part & Octets);
   end Lemma_Append;

   ----------------
   -- Lemma_Full --
   ----------------

   procedure Lemma_Full (Buffer : String) is
   begin
      pragma Assert (Buffer (Buffer'First .. Buffer'First + (Buffer'Length - 1)) = Buffer);
      Aclida.UTF_8.Lemma_Equal_Content (Buffer (Buffer'First .. Buffer'First + (Buffer'Length - 1)), Buffer);
   end Lemma_Full;

end Aclida.UTF_8_Prefix_Lemmas;
