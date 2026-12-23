-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Ascii_Text - ASCII-only Octet Helpers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Completion.Shells.Ascii_Text
  with SPARK_Mode
is

   --  ASCII white space: space, and the controls HT, LF, VT, FF, CR (9 .. 13).
   function Is_White (C : Character) return Boolean
   is (C = ' ' or else C in ASCII.HT .. ASCII.CR)
   with Global => null;

   function Lower (Item : String) return String is
      Result : String := Item;
   begin
      pragma Assert (Result'First = Item'First and then Result'Last = Item'Last);
      pragma Assert (for all Other in Item'Range => Result (Other) = Item (Other));
      for Index in Result'Range loop
         pragma Loop_Invariant (Result'Length = Item'Length and then Result'First = Item'First);
         pragma
           Loop_Invariant
             (for all Other in Item'Range =>
                Result (Other) = (if Other < Index then Fold (Item (Other)) else Item (Other)));
         Result (Index) := Fold (Result (Index));
      end loop;
      return Result;
   end Lower;

   --  The width of the sequence at one offset is the same before and after
   --  folding: every octet examined keeps its class (ASCII or not) and every
   --  non-ASCII octet keeps its value.
   procedure Lemma_Lower_Width (Item : String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Offset < Item'Length,
     Post   => Aclida.UTF_8.Sequence_Width_At (Lower (Item), Offset) = Aclida.UTF_8.Sequence_Width_At (Item, Offset)
   is
   begin
      null;
   end Lemma_Lower_Width;

   --  Is_Covered written out for the four offsets it can look at.
   function Covered_By_Width (S : String; Offset : Natural) return Boolean
   is (Aclida.UTF_8.Sequence_Width_At (S, Offset) > 0
       or else (Offset >= 1 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 1) > 1)
       or else (Offset >= 2 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 2) > 2)
       or else (Offset >= 3 and then Aclida.UTF_8.Sequence_Width_At (S, Offset - 3) > 3))
   with Ghost => Static, Global => null, Pre => Offset < S'Length;

   procedure Lemma_Covered_By_Width (S : String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Offset < S'Length,
     Post   => Aclida.UTF_8.Is_Covered (S, Offset) = Covered_By_Width (S, Offset)
   is
   begin
      null;
   end Lemma_Covered_By_Width;

   --  Coverage of one offset: it depends on the widths at the offset and at
   --  the three offsets before it.
   procedure Lemma_Lower_Covered (Item : String; Offset : Natural)
   with
     Ghost  => Static,
     Global => null,
     Pre    => Offset < Item'Length and then Aclida.UTF_8.Is_Covered (Item, Offset),
     Post   => Aclida.UTF_8.Is_Covered (Lower (Item), Offset)
   is
   begin
      Lemma_Covered_By_Width (Item, Offset);
      Lemma_Lower_Width (Item, Offset);
      if Offset >= 1 then
         Lemma_Lower_Width (Item, Offset - 1);
      end if;
      if Offset >= 2 then
         Lemma_Lower_Width (Item, Offset - 2);
      end if;
      if Offset >= 3 then
         Lemma_Lower_Width (Item, Offset - 3);
      end if;
      Lemma_Covered_By_Width (Lower (Item), Offset);
   end Lemma_Lower_Covered;

   procedure Lemma_Lower_Well_Formed (Item : Aclida.UTF_8.UTF_8_String) is
      Folded : constant String := Lower (Item);
      Count  : constant Natural := Item'Length;
   begin
      pragma Assert (Folded'Length = Count);
      for Offset in 0 .. Count loop
         pragma Loop_Invariant (for all Other in 0 .. Offset - 1 => Aclida.UTF_8.Is_Covered (Folded, Other));
         if Offset < Count then
            pragma Assert (Aclida.UTF_8.Is_Covered (Item, Offset));
            Lemma_Lower_Covered (Item, Offset);
            pragma Assert (Aclida.UTF_8.Is_Covered (Folded, Offset));
         end if;
      end loop;
   end Lemma_Lower_Well_Formed;

   function Upper (Item : String) return String is
      Result : String := Item;
   begin
      for Index in Result'Range loop
         pragma Loop_Invariant (Result'Length = Item'Length);
         if Result (Index) in 'a' .. 'z' then
            Result (Index) := Character'Val (Character'Pos (Result (Index)) - Case_Offset);
         end if;
      end loop;
      return Result;
   end Upper;

   function Trim (Item : String) return String is
      First : Integer := Item'First;
      Last  : Integer := Item'Last;
   begin
      if Item'Length = 0 then
         return "";
      end if;

      --  First < Last bounds both increments: no step leaves Item'Range.
      while First < Last and then Is_White (Item (First)) loop
         pragma Loop_Invariant (First >= Item'First and then First <= Last);
         pragma Loop_Invariant (Last = Item'Last);
         pragma Loop_Variant (Increases => First);
         First := First + 1;
      end loop;

      while Last > First and then Is_White (Item (Last)) loop
         pragma Loop_Invariant (Last <= Item'Last and then Last >= First);
         pragma Loop_Invariant (First >= Item'First);
         pragma Loop_Variant (Decreases => Last);
         Last := Last - 1;
      end loop;

      --  A single remaining white octet: nothing is left.
      if First = Last and then Is_White (Item (First)) then
         return "";
      end if;
      return Item (First .. Last);
   end Trim;

end Aclida.CLI.Completion.Shells.Ascii_Text;
