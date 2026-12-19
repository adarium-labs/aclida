-------------------------------------------------------------------------------
--  Aclida_Value_Vectors_Tests - Unit Tests (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @covers none: support of the UTF-8 description vector (A-U5b-42)

with Ada.Containers;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Value_Vectors;

package body Aclida_Value_Vectors_Tests is

   package VV renames Aclida.CLI.Value_Vectors;

   use type VV.Cursor;
   use type Ada.Containers.Count_Type;

   type Value_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Value_Test);

   ---------------------------------------------------------------------------
   --  UTF-8 texts, spelled as octets: the sources are read as UTF-8 (-gnatW8),
   --  so a literal holding a non-ASCII character is not a byte string.
   ---------------------------------------------------------------------------

   Accent_E  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);  --  e acute
   Ete       : constant String := Accent_E & "t" & Accent_E;                        --  ete with accents
   Debut     : constant String := "d" & Accent_E & "but";                           --  debut, accented
   Nichi_Hon : constant String :=
     Character'Val (16#E6#)
     & Character'Val (16#97#)
     & Character'Val (16#A5#)
     & Character'Val (16#E6#)
     & Character'Val (16#9C#)
     & Character'Val (16#AC#);     --  CJK, two characters

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  alpha, ete (accented), CJK (in this order).
   function Sample return VV.Vector is
      Result : VV.Vector := VV.Empty_Vector;
   begin
      VV.Append (Result, "alpha");
      VV.Append (Result, Ete);
      VV.Append (Result, Nichi_Hon);
      return Result;
   end Sample;

   --  Two texts, un and deux.
   function Pair return VV.Vector is
      Result : VV.Vector := VV.Empty_Vector;
   begin
      VV.Append (Result, "un");
      VV.Append (Result, "deux");
      return Result;
   end Pair;

   --  Every text of Container in order, each followed by a bar.  The length is
   --  computed first: a String initialised with "" has no room to grow.
   function Joined (Container : VV.Vector) return String is
      Total : Natural := 0;
      Next  : Positive := 1;
   begin
      for Item of Container loop
         Total := Total + Item'Length + 1;
      end loop;
      declare
         Result : String (1 .. Total);
      begin
         for Item of Container loop
            Result (Next .. Next + Item'Length) := Item & "|";
            Next := Next + Item'Length + 1;
         end loop;
         return Result;
      end;
   end Joined;

   --  Every text of Container in reverse order, each followed by a bar.
   function Joined_Reversed (Container : VV.Vector) return String is
      Total : Natural := 0;
      Next  : Positive := 1;
   begin
      for Item of Container loop
         Total := Total + Item'Length + 1;
      end loop;
      declare
         Result : String (1 .. Total);
      begin
         for Item of reverse Container loop
            Result (Next .. Next + Item'Length) := Item & "|";
            Next := Next + Item'Length + 1;
         end loop;
         return Result;
      end;
   end Joined_Reversed;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Empty_Baseline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := VV.Empty_Vector;
   begin
      Assert (VV.Length (Container) = 0, "an empty vector has length 0");
      Assert (VV.Is_Empty (Container), "an empty vector is empty");
      Assert (VV.First (Container) = VV.No_Element, "First of an empty vector is No_Element");
      Assert (VV.Last (Container) = VV.No_Element, "Last of an empty vector is No_Element");
      Assert (not VV.Has_Element (Container, VV.First (Container)), "no position in an empty vector");
      Assert (Joined (Container) = "", "iterating an empty vector yields nothing");
      Assert (Joined_Reversed (Container) = "", "reverse iteration of an empty vector yields nothing");
   end Test_Empty_Baseline;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Iterate_Forward (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Joined (Sample) = String'("alpha|" & Ete & "|" & Nichi_Hon & "|"),
         "for V of yields the texts in order, non-ASCII included");
   end Test_Iterate_Forward;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Iterate_Reverse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Joined_Reversed (Sample) = String'(Nichi_Hon & "|" & Ete & "|alpha|"),
         "for V of reverse yields the texts from the last one, non-ASCII included");
   end Test_Iterate_Reverse;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Cursor_Bounds_One_Element (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := VV.Empty_Vector;
      Only      : VV.Cursor;
   begin
      VV.Append (Container, "solo");
      Only := VV.First (Container);
      Assert (Only = VV.Last (Container), "First and Last designate the only element");
      Assert (VV.Has_Element (Container, Only), "the only position holds an element");
      Assert (VV.Element (Container, Only) = "solo", "Element by cursor reads the only text");
      Assert (VV.Next (Container, Only) = VV.No_Element, "Next past the only element is No_Element");
      Assert (VV.Previous (Container, Only) = VV.No_Element, "Previous before the only element is No_Element");
      Assert (VV.Next (Container, VV.No_Element) = VV.No_Element, "Next of No_Element is No_Element");
   end Test_Cursor_Bounds_One_Element;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Cursor_Navigation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := Sample;
      Position  : VV.Cursor := VV.First (Container);
   begin
      Assert (VV.Element (Container, Position) = "alpha", "First designates the first text");
      Position := VV.Next (Container, Position);
      Assert (VV.Element (Container, Position) = Ete, "Next designates the second text");
      Position := VV.Next (Container, Position);
      Assert (VV.Element (Container, Position) = Nichi_Hon, "Next designates the third text");
      Assert (Position = VV.Last (Container), "the third text is the last position");
      Assert (VV.Next (Container, Position) = VV.No_Element, "Next past the last position is No_Element");
      Assert
        (VV.Previous (Container, VV.First (Container)) = VV.No_Element,
         "Previous before the first position is No_Element");
      Assert (VV.Previous (Container, Position) /= VV.No_Element, "Previous of the last position exists");
   end Test_Cursor_Navigation;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Element_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := Sample;
   begin
      Assert (VV.Element (Container, 1) = "alpha", "Element by index 1");
      Assert (VV.Element (Container, 2) = Ete, "Element by index 2, accented");
      Assert (VV.Element (Container, 3) = Nichi_Hon, "Element by index 3, CJK");
   end Test_Element_By_Index;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Replace_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := Sample;
   begin
      VV.Replace_Element (Container, 2, "ete");
      Assert (VV.Length (Container) = 3, "Replace_Element by index keeps the length");
      Assert
        (Joined (Container) = String'("alpha|ete|" & Nichi_Hon & "|"),
         "Replace_Element by index changes only that text");
      Assert
        (VV.Element (Container, VV.Next (Container, VV.First (Container))) = "ete",
         "a cursor taken after Replace_Element reads the new text");
   end Test_Replace_By_Index;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Replace_By_Cursor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := Sample;
   begin
      VV.Replace_Element (Container, VV.Last (Container), "fin");
      Assert (VV.Length (Container) = 3, "Replace_Element by cursor keeps the length");
      Assert
        (Joined (Container) = String'("alpha|" & Ete & "|fin|"), "Replace_Element by cursor changes only that text");
      Assert (VV.Element (Container, VV.Last (Container)) = "fin", "the replaced text is read back by cursor");
   end Test_Replace_By_Cursor;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Concatenation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Two_Texts  : constant VV.Vector := VV."&" (String'("un"), String'("deux"));
      Tail       : constant VV.Vector := VV."&" (Sample, String'("fin"));
      Head       : constant VV.Vector := VV."&" (Debut, Sample);
      Joined_All : constant VV.Vector := VV."&" (Sample, Pair);
   begin
      Assert (Joined (Two_Texts) = "un|deux|", "text & text makes a two-text vector");
      Assert (Joined (Tail) = String'("alpha|" & Ete & "|" & Nichi_Hon & "|fin|"), "vector & text appends the text");
      Assert
        (Joined (Head) = String'(Debut & "|alpha|" & Ete & "|" & Nichi_Hon & "|"), "text & vector prepends the text");
      Assert
        (Joined (Joined_All) = String'("alpha|" & Ete & "|" & Nichi_Hon & "|un|deux|"),
         "vector & vector appends the second vector");
      Assert (VV.Length (Joined_All) = 5, "vector & vector length is the sum of the lengths");
   end Test_Concatenation;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Clear (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := Sample;
   begin
      VV.Clear (Container);
      Assert (VV.Length (Container) = 0, "Clear leaves no text");
      Assert (VV.Is_Empty (Container), "Clear leaves an empty vector");
      Assert (Joined (Container) = "", "a cleared vector iterates to nothing");
   end Test_Clear;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_First_Last_Element (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := Sample;
      Single    : VV.Vector := VV.Empty_Vector;
   begin
      VV.Append (Single, "seul");
      Assert (VV.First_Element (Container) = "alpha", "First_Element is the first text");
      Assert (VV.Last_Element (Container) = Nichi_Hon, "Last_Element is the last text, CJK included");
      Assert (VV.First_Element (Single) = "seul", "First_Element of a one-text vector");
      Assert (VV.Last_Element (Single) = "seul", "Last_Element of a one-text vector");
   end Test_First_Last_Element;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Find_And_Contains (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := Sample;
      Found     : constant VV.Cursor := VV.Find (Container, Ete);
   begin
      Assert (VV.Has_Element (Container, Found), "Find returns a position for a present text");
      Assert (VV.Element (Container, Found) = Ete, "Find designates the text searched for");
      Assert (VV.Contains (Container, Ete), "Contains is true for a present text");
      Assert (VV.Find (Container, "alpha") = VV.First (Container), "Find of the first text is the first position");
      Assert (VV.Find (Container, "absent") = VV.No_Element, "Find of an absent text is No_Element");
      Assert (not VV.Contains (Container, "absent"), "Contains is false for an absent text");
      Assert (not VV.Contains (VV.Empty_Vector, "alpha"), "Contains is false in an empty vector");
   end Test_Find_And_Contains;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Insert (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Start  : VV.Vector := Sample;
      Middle : VV.Vector := Sample;
      Finish : VV.Vector := Sample;
      Repeat : VV.Vector := Sample;
   begin
      VV.Insert (Start, 1, "zero");
      Assert (Joined (Start) = String'("zero|alpha|" & Ete & "|" & Nichi_Hon & "|"), "Insert before the first index");
      VV.Insert (Middle, 2, "mid");
      Assert (Joined (Middle) = String'("alpha|mid|" & Ete & "|" & Nichi_Hon & "|"), "Insert before a middle index");
      VV.Insert (Finish, 4, "end");
      Assert (Joined (Finish) = String'("alpha|" & Ete & "|" & Nichi_Hon & "|end|"), "Insert at Length + 1 appends");
      VV.Insert (Repeat, 2, "k", 2);
      Assert
        (Joined (Repeat) = String'("alpha|k|k|" & Ete & "|" & Nichi_Hon & "|"),
         "Insert with Count inserts Count copies");
   end Test_Insert;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Delete (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Middle  : VV.Vector := Sample;
      Several : VV.Vector := Sample;
      Clipped : VV.Vector := Sample;
   begin
      VV.Delete (Middle, 2);
      Assert (Joined (Middle) = String'("alpha|" & Nichi_Hon & "|"), "Delete one text at an index");
      VV.Delete (Several, 1, 2);
      Assert (Joined (Several) = String'(Nichi_Hon & "|"), "Delete Count texts from an index");
      VV.Delete (Clipped, 2, 5);
      Assert (Joined (Clipped) = "alpha|", "Delete with a Count past the end removes up to the last text");
   end Test_Delete;

   --  @covers none: support of the UTF-8 description vector (A-U5b-42)
   procedure Test_Append_Prepend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := VV.Empty_Vector;
   begin
      VV.Append (Container, "b");
      VV.Prepend (Container, "a");
      Assert (Joined (Container) = "a|b|", "Append then Prepend around the existing text");
      VV.Append (Container, "c", 2);
      Assert (Joined (Container) = "a|b|c|c|", "Append with Count appends Count copies at the end");
      VV.Prepend (Container, "z", 2);
      Assert (Joined (Container) = "z|z|a|b|c|c|", "Prepend with Count prepends Count copies at the start");
      Assert (VV.Length (Container) = 6, "the length follows every append and prepend");
   end Test_Append_Prepend;

   --  @covers none: support of the UTF-8 description vector (A-U5b-44)
   procedure Test_Find_First_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := VV.Empty_Vector;
   begin
      VV.Append (Container, "b");
      VV.Append (Container, "a");
      VV.Append (Container, "b");
      Assert (VV.Find (Container, "b") = VV.First (Container), "Find returns the first of two equal texts");
      Assert (VV.Find (Container, "b") /= VV.Last (Container), "Find does not return the later of two equal texts");
      Assert
        (VV.Next (Container, VV.Find (Container, "a")) = VV.Last (Container),
         "the position after the unique text is the last one");
   end Test_Find_First_Occurrence;

   --  @covers none: support of the UTF-8 description vector (A-U5b-44)
   procedure Test_Next_Previous_At_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : constant VV.Vector := Pair;
      Second    : constant VV.Cursor := VV.Next (Container, VV.First (Container));
   begin
      Assert (VV.Previous (Container, Second) = VV.First (Container), "Previous undoes Next");
      Assert (Second = VV.Last (Container), "Next of the first of two positions is the last one");
      Assert (VV.Next (Container, Second) = VV.No_Element, "Next of the last position is No_Element");
      Assert (VV.Next (Container, VV.No_Element) = VV.No_Element, "Next of No_Element is No_Element");
      Assert (VV.Previous (Container, VV.No_Element) = VV.No_Element, "Previous of No_Element is No_Element");
      Assert (VV.First (VV.Empty_Vector) = VV.No_Element, "First of an empty vector is No_Element");
      Assert (VV.Last (VV.Empty_Vector) = VV.No_Element, "Last of an empty vector is No_Element");
   end Test_Next_Previous_At_Bounds;

   --  @covers none: support of the UTF-8 description vector (A-U5b-44)
   procedure Test_Replace_By_Cursor_Frame (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Container : VV.Vector := Sample;
   begin
      VV.Replace_Element (Container, VV.Next (Container, VV.First (Container)), "mid");
      Assert (VV.Element (Container, 1) = "alpha", "the text before the replaced position is unchanged");
      Assert (VV.Element (Container, 2) = "mid", "the replaced position holds the new text");
      Assert (VV.Element (Container, 3) = Nichi_Hon, "the text after the replaced position is unchanged");
   end Test_Replace_By_Cursor_Frame;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Value_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF-8 Description Vector Tests (A-U5b-42)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Value_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Empty_Baseline'Access, AUnit.Format ("Vector: empty baseline, no position")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Iterate_Forward'Access, AUnit.Format ("Vector: for V of yields the texts in order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Iterate_Reverse'Access, AUnit.Format ("Vector: for V of reverse yields them backwards")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cursor_Bounds_One_Element'Access, AUnit.Format ("Vector: cursors at the bounds of a one-text vector")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Cursor_Navigation'Access, AUnit.Format ("Vector: Next and Previous walk the texts")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Element_By_Index'Access, AUnit.Format ("Vector: Element by index")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Replace_By_Index'Access, AUnit.Format ("Vector: Replace_Element by index, cursor read after")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Replace_By_Cursor'Access, AUnit.Format ("Vector: Replace_Element by cursor")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Concatenation'Access, AUnit.Format ("Vector: the four concatenation forms")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Clear'Access, AUnit.Format ("Vector: Clear removes every text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_First_Last_Element'Access, AUnit.Format ("Vector: First_Element and Last_Element")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Find_And_Contains'Access, AUnit.Format ("Vector: Find and Contains")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Insert'Access, AUnit.Format ("Vector: Insert before an index, with Count")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Delete'Access, AUnit.Format ("Vector: Delete by index and Count")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Append_Prepend'Access, AUnit.Format ("Vector: Append and Prepend with Count")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Find_First_Occurrence'Access, AUnit.Format ("Vector: Find returns the first of equal texts")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Next_Previous_At_Bounds'Access, AUnit.Format ("Vector: Next and Previous at the bounds")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Replace_By_Cursor_Frame'Access, AUnit.Format ("Vector: Replace_Element by cursor keeps the others")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_Test));
      return Result;
   end Suite;

end Aclida_Value_Vectors_Tests;
