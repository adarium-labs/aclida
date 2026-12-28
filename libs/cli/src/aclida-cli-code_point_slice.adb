-------------------------------------------------------------------------------
--  Aclida.CLI.Code_Point_Slice - Code-point slice of an argv token (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Code_Point_Slice
  with SPARK_Mode => Off
is

   function Slice (Whole : Aclida.UTF_8.UTF_8_String; First, Last : Natural) return Aclida.UTF_8.UTF_8_String is
      --  Zero-based octet offset of the code point being read.
      Octet       : Natural := 0;
      --  Number of code points read so far (1-based number of the current one).
      Number      : Natural := 0;
      --  Octet offsets of the kept range; the defaults keep the whole token.
      Start_Octet : Natural := 0;
      Stop_Octet  : Natural := Whole'Length;
   begin
      if First = 0 then
         return Whole;
      end if;
      --  Whole is well formed (UTF_8_String), so every Sequence_Width_At is positive.
      while Octet < Whole'Length loop
         Number := Number + 1;
         if Number = First then
            Start_Octet := Octet;
         end if;
         if Number = Last then
            Stop_Octet := Octet + Aclida.UTF_8.Sequence_Width_At (Whole, Octet);
         end if;
         Octet := Octet + Aclida.UTF_8.Sequence_Width_At (Whole, Octet);
      end loop;

      if First > Number then
         return Whole;
      elsif Last < First then
         return "";
      end if;
      return Whole (Whole'First + Start_Octet .. Whole'First + (Stop_Octet - 1));
   end Slice;

end Aclida.CLI.Code_Point_Slice;
