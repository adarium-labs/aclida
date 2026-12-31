-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_UTF8_Test_Text is

   function To_Latin_1 (Text : String) return String is

      --  Reads the sequence, or the maximal ill-formed subpart, that starts at Index (Index <= Text'Last).
      --  Scalar is the scalar of a well-formed sequence, else 16#FFFD#; Step is the octets consumed.
      procedure Next (Index : Integer; Scalar : out Natural; Step : out Positive) is
         Lead     : constant Natural := Character'Pos (Text (Index));
         --  Octets after Index: Index + K is inside Text exactly when K <= Room.
         Room     : constant Natural := Text'Last - Index;
         Need     : Natural := 0;  --  continuation octets required
         First_Lo : Natural := 16#80#;
         First_Hi : Natural := 16#BF#;
         CP       : Natural := 0;
         Accepted : Natural := 0;  --  continuation octets accepted so far
      begin
         if Lead <= 16#7F# then
            Scalar := Lead;
            Step := 1;
            return;
         elsif Lead in 16#C2# .. 16#DF# then
            Need := 1;
            CP := Lead mod 16#20#;
         elsif Lead = 16#E0# then
            Need := 2;
            First_Lo := 16#A0#;
            CP := Lead mod 16#10#;
         elsif Lead in 16#E1# .. 16#EC# | 16#EE# .. 16#EF# then
            Need := 2;
            CP := Lead mod 16#10#;
         elsif Lead = 16#ED# then
            Need := 2;
            First_Hi := 16#9F#;
            CP := Lead mod 16#10#;
         elsif Lead = 16#F0# then
            Need := 3;
            First_Lo := 16#90#;
            CP := Lead mod 16#08#;
         elsif Lead in 16#F1# .. 16#F3# then
            Need := 3;
            CP := Lead mod 16#08#;
         elsif Lead = 16#F4# then
            Need := 3;
            First_Hi := 16#8F#;
            CP := Lead mod 16#08#;
         else
            Scalar := 16#FFFD#;
            Step := 1;
            return;
         end if;

         while Accepted < Need and then Accepted + 1 <= Room loop
            declare
               B  : constant Natural := Character'Pos (Text (Index + (Accepted + 1)));
               Lo : constant Natural := (if Accepted = 0 then First_Lo else 16#80#);
               Hi : constant Natural := (if Accepted = 0 then First_Hi else 16#BF#);
            begin
               exit when B < Lo or else B > Hi;
               CP := CP * 64 + B mod 64;
               Accepted := Accepted + 1;
            end;
         end loop;

         if Accepted = Need then
            Scalar := CP;
         else
            Scalar := 16#FFFD#;
         end if;
         Step := Accepted + 1;
      end Next;

      Result : String (1 .. Text'Length);
      Last   : Natural := 0;
      I      : Integer := Text'First;
      Scalar : Natural;
      Step   : Positive;
   begin
      while I <= Text'Last loop
         Next (I, Scalar, Step);
         Last := Last + 1;
         Result (Last) := (if Scalar <= 16#FF# then Character'Val (Scalar) else '?');
         exit when Step > Text'Last - I;
         I := I + Step;
      end loop;
      return Result (1 .. Last);
   end To_Latin_1;

end Aclida_UTF8_Test_Text;
