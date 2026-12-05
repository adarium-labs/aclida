-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Fields
  with SPARK_Mode
is

   function Field_Count (Raw : String) return Positive is
      Count : Positive := 1;
   begin
      for I in Raw'Range loop
         pragma Loop_Invariant (Count - 1 <= I - Raw'First);
         pragma Loop_Invariant (Count <= Raw'Length + 1);
         if Raw (I) = Separator then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Field_Count;

   function Field_Raw (Raw : String; Index : Positive) return String is
      Seen  : Natural := 0;
      Start : Positive := Raw'First;
      Stop  : Natural := Raw'Length + 1;
   begin
      --  Start: the octet after the (Index - 1)th separator (or the first octet).
      for I in Raw'Range loop
         pragma Loop_Invariant (Seen <= Index - 1);
         pragma Loop_Invariant (Start in Raw'First .. Raw'Length + 1);
         exit when Seen = Index - 1;
         if Raw (I) = Separator then
            Seen := Seen + 1;
            Start := I + 1;
         end if;
      end loop;

      --  Stop: the separator that ends the field, or the end of the value.
      for I in Start .. Raw'Last loop
         pragma Loop_Invariant (Stop in Start .. Raw'Length + 1);
         if Raw (I) = Separator then
            Stop := I;
            exit;
         end if;
      end loop;

      declare
         Length : constant Natural := Stop - Start;
         Result : String (1 .. Length);
      begin
         Result := Raw (Start .. Stop - 1);
         return Result;
      end;
   end Field_Raw;

end Aclida.CLI.Env_Fields;
