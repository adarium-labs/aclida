-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_WTF8_Steps
  with SPARK_Mode
is

   ---------
   -- Put --
   ---------

   procedure Put (Value : Natural; Buffer : in out String; Position : in out Natural) is
      First : constant Natural := Position;
   begin
      if Value < 16#80# then
         Buffer (First) := Character'Val (Value);
      elsif Value < 16#800# then
         Buffer (First) := Character'Val (16#C0# + Value / 64);
         Buffer (First + 1) := Character'Val (16#80# + Value mod 64);
      elsif Value < 16#1_0000# then
         Buffer (First) := Character'Val (16#E0# + Value / 4096);
         Buffer (First + 1) := Character'Val (16#80# + (Value / 64) mod 64);
         Buffer (First + 2) := Character'Val (16#80# + Value mod 64);
      else
         Buffer (First) := Character'Val (16#F0# + Value / 262_144);
         Buffer (First + 1) := Character'Val (16#80# + (Value / 4096) mod 64);
         Buffer (First + 2) := Character'Val (16#80# + (Value / 64) mod 64);
         Buffer (First + 3) := Character'Val (16#80# + Value mod 64);
      end if;
      Position := First + Encoded_Length (Value);
   end Put;

end Aclida.UTF_8_WTF8_Steps;
