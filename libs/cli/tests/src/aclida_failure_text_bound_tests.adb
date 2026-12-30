-------------------------------------------------------------------------------
--  Aclida_Failure_Text_Bound_Tests - Tests for the Bounded Failure Text
--  (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;

with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Fixed;

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.UTF_8;

package body Aclida_Failure_Text_Bound_Tests is

   package Text_Holders is new Ada.Containers.Indefinite_Vectors (Positive, Aclida.UTF_8.UTF_8_String);

   procedure Save (Holder : in out Text_Holders.Vector; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Holder.Clear;
      Holder.Append (Item);
   end Save;

   function Saved (Holder : Text_Holders.Vector) return Aclida.UTF_8.UTF_8_String
   is (Holder.First_Element);

   function Length (Text : Aclida.UTF_8.UTF_8_String) return Natural
   is (Text'Length);

   function Ends_With (Text, Suffix : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Text'Length >= Suffix'Length and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Make_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Cmd.Command_Id'First);
      return Ctx.Create_Context (Cmd.Command_Id'First, Path);
   end Make_Context;

   --  A text of Count copies of C, built from one plain String (backend-agnostic).
   function Filler_Text (Count : Natural; C : Character := 'x') return Aclida.UTF_8.UTF_8_String is
      Chars : constant String (1 .. Count) := (others => C);
   begin
      return Chars;
   end Filler_Text;

   --  The same filler as UTF-8 text, for the failure texts of the context.
   function Filler_UTF_8 (Count : Natural; C : Character := 'x') return Aclida.UTF_8.UTF_8_String is
      Chars : constant String (1 .. Count) := (others => C);
   begin
      return Chars;
   end Filler_UTF_8;

   --  A UTF-8 text of Count copies of C (an ASCII letter): distinct texts for the dedupe.
   function Letter_Text (Count : Natural; C : Character) return Aclida.UTF_8.UTF_8_String is
      Chars : constant String (1 .. Count) := (others => C);
   begin
      return Chars;
   end Letter_Text;

   function Marker_Text return Aclida.UTF_8.UTF_8_String is
   begin
      return Ctx.TRUNCATION_MARKER;
   end Marker_Text;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Long_First_Failure_Is_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 100));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = Ctx.MAX_FAILURE_TEXT_LENGTH, "a text longer than the bound is cut to exactly the bound");
         Assert (Ends_With (Message, Marker_Text), "a cut text ends with the truncation marker");
         Assert (Message (1 .. 3) = "xxx", "a cut text keeps its prefix");
      end;
   end Test_Long_First_Failure_Is_Truncated;

   procedure Test_First_Failure_Of_Exact_Bound_Is_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Text    : constant Aclida.UTF_8.UTF_8_String := Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH);
   begin
      Ctx.Set_Error (Context, Text);

      Assert (Ctx.Get_Error_Message (Context) = Text, "a text of exactly the bound is kept whole");
      Assert
        (not Ends_With (Ctx.Get_Error_Message (Context), Marker_Text),
         "a text of exactly the bound is not marked as truncated");
   end Test_First_Failure_Of_Exact_Bound_Is_Kept_Whole;

   procedure Test_Later_Texts_Fill_The_Message_Then_Are_Ignored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : Text_Holders.Vector;
   begin
      Ctx.Set_Error (Context, "first");

      --  The later texts: 65000 + "; abcdef" (8) = 65008, then 516 characters of
      --  "; " & the long text fit before the marker: 65008 + 516 + 12 = the bound.
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (65_000));
      Ctx.Append_Failure_Text (Context, "abcdef");
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (1_000, 'y'));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the later texts fill the message to the bound, after ""first; """);
         Assert
           (Ends_With (Message, "y" & Ctx.TRUNCATION_MARKER), "the last later text is cut and ends with the marker");
         Save (Before, Message);
      end;

      Ctx.Append_Failure_Text (Context, "ignored");
      Assert (Ctx.Get_Error_Message (Context) = Saved (Before), "once the message is full, a later text is ignored");
   end Test_Later_Texts_Fill_The_Message_Then_Are_Ignored;

   procedure Test_Joined_Message_Is_At_Most_Twice_The_Bound_Plus_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 5));
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 5, 'y'));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) <= 2 * Ctx.MAX_FAILURE_TEXT_LENGTH + 2,
            "the joined message is at most twice the bound plus two");
         Assert
           (Length (Message) = 2 * Ctx.MAX_FAILURE_TEXT_LENGTH + 2,
            "two full texts join to exactly twice the bound plus two");
      end;
   end Test_Joined_Message_Is_At_Most_Twice_The_Bound_Plus_Two;

   procedure Test_Dedupe_Below_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, "first");
      Ctx.Append_Failure_Text (Context, "alpha");
      Ctx.Append_Failure_Text (Context, "alpha");
      Ctx.Append_Failure_Text (Context, "first");
      Ctx.Append_Failure_Text (Context, "");

      Assert (Ctx.Get_Error_Message (Context) = "first; alpha", "a repeated text below the bound is reported once");
   end Test_Dedupe_Below_The_Bound;

   procedure Test_Long_Append_Sequence_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      --  Each later text is added with its two NUL marks to the dedupe key, which stays within its bound by the
      --  type invariant of Failure_Record. Here 40 distinct texts of 2 000 octets fill the message; the message
      --  is then full and the later texts are ignored, and no text raises.
      Ctx.Set_Error (Context, "first");
      for Index in 1 .. 40 loop
         Ctx.Append_Failure_Text (Context, Letter_Text (2_000, Character'Val (64 + Index)));
      end loop;
      Assert
        (Ctx.Get_Error_Message (Context)'Length <= 2 * Ctx.MAX_FAILURE_TEXT_LENGTH + 2,
         "the joined message stays within twice the bound plus two");
   end Test_Long_Append_Sequence_Does_Not_Raise;

   procedure Test_Dedupe_Key_At_Its_Bound_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context     : Ctx.Execution_Context := Make_Context;
      First_Text  : constant Aclida.UTF_8.UTF_8_String := Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH, 'a');
      Second_Text : constant Aclida.UTF_8.UTF_8_String := Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH, 'b');
      Third_Text  : constant Aclida.UTF_8.UTF_8_String := Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH, 'c');
   begin
      --  The first text is keyed by its append, then the second one: the key holds both entries, so it is
      --  2 * 65 536 + 4 octets. A repeat of either text is not added again: the dedupe is exact.
      Ctx.Append_Failure_Text (Context, First_Text);
      Ctx.Append_Failure_Text (Context, First_Text);
      Ctx.Append_Failure_Text (Context, Second_Text);
      Ctx.Append_Failure_Text (Context, Second_Text);
      Assert
        (Ctx.Get_Error_Message (Context)'Length = 2 * Ctx.MAX_FAILURE_TEXT_LENGTH + 2,
         "each text is reported once: the first text, the separator, the second text");
      Assert (not Ctx.Is_Later_Truncated (Context.State.Failure), "the message is not yet full");

      --  The third text does not fit: its entry is added to the key (at most 65 538 octets, so the key stays
      --  within its bound), the later text is cut with the marker, and the message is full.
      Ctx.Append_Failure_Text (Context, Third_Text);
      Ctx.Append_Failure_Text (Context, Third_Text);
      Assert (Ctx.Is_Later_Truncated (Context.State.Failure), "the third text cuts the message");
      Assert
        (Ctx.Get_Error_Message (Context)'Length = 2 * Ctx.MAX_FAILURE_TEXT_LENGTH + 2,
         "the cut message stays within the bound");
      Assert (Ends_With (Ctx.Get_Error_Message (Context), Marker_Text), "the cut later text ends with the marker");
   end Test_Dedupe_Key_At_Its_Bound_Does_Not_Raise;

   procedure Test_Non_ASCII_Failure_Texts_Keep_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      CAFE_CHECK : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & ' '
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Context    : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Record_Failure (Context, CAFE_CHECK, 4);
      Assert (Ctx.Get_Error_Message (Context) = CAFE_CHECK, "Record_Failure keeps the octets");
      Ctx.Append_Failure_Text (Context, "z" & CAFE_CHECK);
      Assert
        (Ctx.Get_Error_Message (Context) = CAFE_CHECK & "; z" & CAFE_CHECK, "Append_Failure_Text keeps the octets");
      Context := Make_Context;
      Ctx.Set_Error (Context, CAFE_CHECK);
      Assert (Ctx.Get_Error_Message (Context) = CAFE_CHECK, "Set_Error keeps the octets");
   end Test_Non_ASCII_Failure_Texts_Keep_Octets;

   procedure Test_Record_Failure_Keeps_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Record_Failure (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 1), 4);

      Assert (Ctx.Get_Exit_Code (Context) = 4, "Record_Failure keeps its exit code");
      Assert
        (Length (Ctx.Get_Error_Message (Context)) = Ctx.MAX_FAILURE_TEXT_LENGTH,
         "Record_Failure cuts its first text to the bound");
      Assert
        (Length (Ctx.Get_Last_Error_Message (Context)) = Ctx.MAX_FAILURE_TEXT_LENGTH,
         "the last error text is kept within the bound");
   end Test_Record_Failure_Keeps_The_Bound;

   --  Set_Error "first", then later texts that leave the stored message at 65 008 characters:
   --  "first" (5), "; " (2), 65 000 characters, "; abcdef" (8).
   procedure Fill_Later_To_65008 (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, "first");
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (65_000));
      Ctx.Append_Failure_Text (Context, "abcdef");
   end Fill_Later_To_65008;

   procedure Test_First_Later_Text_Of_Exact_Bound_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, "first");
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "a first later text of exactly the bound is kept whole");
         Assert (not Ends_With (Message, Marker_Text), "an exact fit has no marker");
         Assert (not Ctx.Is_Later_Truncated (Context.State.Failure), "an exact fit is not full");
      end;
   end Test_First_Later_Text_Of_Exact_Bound_Kept_Whole;

   procedure Test_Later_Text_Of_Exact_Room_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      --  "; " and 526 characters: 65 008 + 528 is exactly the bound.
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (526, 'y'));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "a later text of exactly the remaining room is kept whole");
         Assert (not Ends_With (Message, Marker_Text), "an exact fit has no marker");
         Assert (Ends_With (Message, "yy"), "the text is kept in full");
         Assert (not Ctx.Is_Later_Truncated (Context.State.Failure), "an exact fit is not full");
      end;
   end Test_Later_Text_Of_Exact_Room_Kept_Whole;

   procedure Test_Later_Text_One_Over_Room_Cut_With_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : Text_Holders.Vector;
   begin
      Fill_Later_To_65008 (Context);
      --  One character over the room: the joined message is 65 537 characters.
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (527, 'y'));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH, "the cut message is exactly the bound");
         Assert
           (Ends_With (Message, "y" & Ctx.TRUNCATION_MARKER), "the longest prefix that fits is followed by the marker");
         Assert (Ctx.Is_Later_Truncated (Context.State.Failure), "a cut message is full");
         Save (Before, Message);
      end;

      Ctx.Append_Failure_Text (Context, "ignored");
      Assert (Ctx.Get_Error_Message (Context) = Saved (Before), "after the marker, a later text is ignored");
   end Test_Later_Text_One_Over_Room_Cut_With_Marker;

   procedure Test_Room_Below_Marker_Length_Overwritten_By_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      --  Joined: 65 526 characters, which fit whole: 10 characters are left, fewer than the marker.
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (516, 'y'));
      Assert (Length (Ctx.Get_Error_Message (Context)) = 5 + 2 + 65_526, "a text that fits whole is stored whole");
      Assert (not Ctx.Is_Later_Truncated (Context.State.Failure), "fewer characters than the marker is not yet full");

      --  "; " and ten characters do not fit in the 10 left: the longest prefix that fits with
      --  the marker overwrites the tail.
      Ctx.Append_Failure_Text (Context, "zzzzzzzzzz");
      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the marker overwrites the tail: the message is exactly the bound");
         Assert (Ends_With (Message, "y" & Ctx.TRUNCATION_MARKER), "the tail is replaced by the marker");
         Assert (Ada.Strings.Fixed.Index (Message, "zz") = 0, "the new text is not appended after the marker");
         Assert (Ctx.Is_Later_Truncated (Context.State.Failure), "the message is full");
      end;
   end Test_Room_Below_Marker_Length_Overwritten_By_Marker;

   procedure Test_Exact_Bound_Then_Text_Replaces_Tail (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (526, 'y'));
      Assert
        (Length (Ctx.Get_Error_Message (Context)) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
         "the message is exactly the bound");
      Assert (not Ctx.Is_Later_Truncated (Context.State.Failure), "an exact bound is not full");

      Ctx.Append_Failure_Text (Context, "zz");
      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH, "the message stays exactly the bound");
         Assert (Ends_With (Message, Marker_Text), "the marker replaces the last 12 characters");
         Assert (Ada.Strings.Fixed.Index (Message, "zz") = 0, "the new text is not appended");
         Assert (Ctx.Is_Later_Truncated (Context.State.Failure), "the message is full");
      end;
   end Test_Exact_Bound_Then_Text_Replaces_Tail;

   procedure Test_Oversized_Later_Text_Is_Full_Append (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : Text_Holders.Vector;
   begin
      Ctx.Set_Error (Context, "first");
      --  A first later text longer than the bound: stored cut, with the marker, and the message is full.
      Ctx.Append_Failure_Text (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'));

      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the oversized later text is stored cut to the bound");
         Assert (Ends_With (Message, Marker_Text), "the cut later text ends with the marker");
         Assert (Ctx.Is_Later_Truncated (Context.State.Failure), "a cut later text makes the message full");
         Save (Before, Message);
      end;

      Ctx.Append_Failure_Text (Context, "zz");
      Assert
        (Ctx.Get_Error_Message (Context) = Saved (Before),
         "after a cut later text, a distinct text is ignored and the marker stays intact");
   end Test_Oversized_Later_Text_Is_Full_Append;

   procedure Test_Oversized_Later_Text_Is_Full_Set_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : Text_Holders.Vector;
   begin
      Ctx.Set_Error (Context, "first");
      Ctx.Set_Error (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'));

      Save (Before, Ctx.Get_Error_Message (Context));
      Assert
        (Length (Saved (Before)) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH
         and then Ends_With (Saved (Before), Marker_Text)
         and then Ctx.Is_Later_Truncated (Context.State.Failure),
         "Set_Error with an oversized later text stores it cut, and the message is full");

      Ctx.Set_Error (Context, "zz");
      Assert
        (Ctx.Get_Error_Message (Context) = Saved (Before),
         "after a cut later text, a distinct Set_Error text is ignored and the marker stays intact");
   end Test_Oversized_Later_Text_Is_Full_Set_Error;

   procedure Test_Oversized_Later_Text_Is_Full_Record_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : Text_Holders.Vector;
   begin
      Ctx.Record_Failure (Context, "first", 3);
      Ctx.Record_Failure (Context, Filler_UTF_8 (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'), 4);

      Save (Before, Ctx.Get_Error_Message (Context));
      Assert
        (Length (Saved (Before)) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH
         and then Ends_With (Saved (Before), Marker_Text)
         and then Ctx.Is_Later_Truncated (Context.State.Failure),
         "Record_Failure with an oversized later text stores it cut, and the message is full");

      Ctx.Record_Failure (Context, "zz", 5);
      Assert
        (Ctx.Get_Error_Message (Context) = Saved (Before),
         "after a cut later text, a distinct Record_Failure text is ignored and the marker stays intact");
      Assert (Ctx.Get_Exit_Code (Context) = 3, "the first exit code is kept");
   end Test_Oversized_Later_Text_Is_Full_Record_Failure;

   ---------------------------------------------------------------------------
   --  AUnit Test Case registration
   ---------------------------------------------------------------------------

   type Bound_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Bound_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Bound_Test_Case);

   type Bound_Test_Case_Access is access all Bound_Test_Case;

   overriding
   function Name (T : Bound_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Bounded Failure Text (FIXED-9, llr_1_cmd.51)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Bound_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Long_First_Failure_Is_Truncated'Access, AUnit.Format ("A long first failure is cut to the bound")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_First_Failure_Of_Exact_Bound_Is_Kept_Whole'Access,
          AUnit.Format ("A first failure of exactly the bound is kept whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Later_Texts_Fill_The_Message_Then_Are_Ignored'Access,
          AUnit.Format ("Later texts fill the message to the bound, then are ignored")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Joined_Message_Is_At_Most_Twice_The_Bound_Plus_Two'Access,
          AUnit.Format ("The joined message is at most twice the bound plus two")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Dedupe_Below_The_Bound'Access, AUnit.Format ("Dedupe holds below the bound")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Append_Sequence_Does_Not_Raise'Access,
          AUnit.Format ("A long sequence of later texts does not raise")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dedupe_Key_At_Its_Bound_Does_Not_Raise'Access,
          AUnit.Format ("The dedupe key at its bound does not raise, and dedupe is exact")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Record_Failure_Keeps_The_Bound'Access, AUnit.Format ("Record_Failure keeps the bound")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_First_Later_Text_Of_Exact_Bound_Kept_Whole'Access,
          AUnit.Format ("A first later text of exactly the bound is kept whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Later_Text_Of_Exact_Room_Kept_Whole'Access,
          AUnit.Format ("A later text of exactly the remaining room is kept whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Later_Text_One_Over_Room_Cut_With_Marker'Access,
          AUnit.Format ("A later text one over the room is cut with the marker")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Room_Below_Marker_Length_Overwritten_By_Marker'Access,
          AUnit.Format ("Fewer characters than the marker: the marker overwrites the tail")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Exact_Bound_Then_Text_Replaces_Tail'Access,
          AUnit.Format ("A message of exactly the bound: a new text replaces the last 12 characters")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Oversized_Later_Text_Is_Full_Append'Access,
          AUnit.Format ("An oversized later text makes the message full (Append_Failure_Text)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Oversized_Later_Text_Is_Full_Set_Error'Access,
          AUnit.Format ("An oversized later text makes the message full (Set_Error)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Oversized_Later_Text_Is_Full_Record_Failure'Access,
          AUnit.Format ("An oversized later text makes the message full (Record_Failure)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Failure_Texts_Keep_Octets'Access, AUnit.Format ("A non-ASCII failure text keeps its octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Ascii_Text_Is_Kept_Identical'Access, AUnit.Format ("An ASCII text is kept identical")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Two_Octet_Character_Cut_At_The_Bound'Access,
          AUnit.Format ("A 2-octet character split by the bound is dropped whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Three_Octet_Character_Cut_At_The_Bound'Access,
          AUnit.Format ("A 3-octet character split by the bound is dropped whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Four_Octet_Character_Cut_At_The_Bound'Access,
          AUnit.Format ("A 4-octet character split by the bound is dropped whole")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cut_On_A_Character_Boundary_Keeps_The_Prefix'Access,
          AUnit.Format ("A cut on a character boundary keeps the prefix")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_Ascii_Message_Is_End_To_End'Access,
          AUnit.Format ("A non-ASCII message is reported with its exact octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Already_Marked_Later_Text_Is_Not_Cut_Again'Access,
          AUnit.Format ("A marked later text is not cut again")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Nul_Text_Is_Not_Keyed_Then_Reported_Twice'Access, AUnit.Format ("A text holding a NUL is not keyed")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Real_Size_Texts_Are_Bounded'Access, AUnit.Format ("Texts of real size (300 000 octets) are bounded")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   --  A UTF-8 text of Count copies of C (C is ASCII, or a byte of a multibyte character in a literal).
   function Repeated (Count : Natural; C : Character) return Aclida.UTF_8.UTF_8_String is
      Chars : constant String (1 .. Count) := (others => C);
   begin
      return Chars;
   end Repeated;

   function Octet (Value : Natural) return Character is
   begin
      return Character'Val (Value);
   end Octet;

   procedure Test_Ascii_Text_Is_Kept_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, "plain ASCII failure");
      Assert (Ctx.Get_Error_Message (Context) = "plain ASCII failure", "an ASCII text is kept identical end to end");
   end Test_Ascii_Text_Is_Kept_Identical;

   procedure Test_Two_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      --  "é" (C3 A9) takes octets 65524 and 65525. The prefix may keep 65524 octets (the bound less the
      --  12 of the marker), so the bound falls inside "é", which is dropped whole.
      Text    : constant Aclida.UTF_8.UTF_8_String :=
        Repeated (65_523, 'x') & Octet (16#C3#) & Octet (16#A9#) & Repeated (20, 'y');
      Expect  : constant Aclida.UTF_8.UTF_8_String := Repeated (65_523, 'x') & Ctx.TRUNCATION_MARKER;
   begin
      Ctx.Set_Error (Context, Text);
      Assert
        (Ctx.Get_Error_Message (Context) = Expect,
         "a 2-octet character split by the bound is dropped whole, then the marker");
      Assert (Expect'Length = 65_535, "the cut text is 65535 octets");
   end Test_Two_Octet_Character_Cut_At_The_Bound;

   procedure Test_Three_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      --  "€" (E2 82 AC) starts at octet 65523: its middle octet is the bound position.
      Text    : constant Aclida.UTF_8.UTF_8_String :=
        Repeated (65_522, 'x') & Octet (16#E2#) & Octet (16#82#) & Octet (16#AC#) & Repeated (20, 'y');
      Expect  : constant Aclida.UTF_8.UTF_8_String := Repeated (65_522, 'x') & Ctx.TRUNCATION_MARKER;
   begin
      Ctx.Set_Error (Context, Text);
      Assert
        (Ctx.Get_Error_Message (Context) = Expect,
         "a 3-octet character split by the bound is dropped whole, then the marker");
   end Test_Three_Octet_Character_Cut_At_The_Bound;

   procedure Test_Four_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      --  "😀" (F0 9F 98 80) starts at octet 65522: three of its four octets lie past the bound.
      Text    : constant Aclida.UTF_8.UTF_8_String :=
        Repeated (65_521, 'x') & Octet (16#F0#) & Octet (16#9F#) & Octet (16#98#) & Octet (16#80#) & Repeated (20, 'y');
      Expect  : constant Aclida.UTF_8.UTF_8_String := Repeated (65_521, 'x') & Ctx.TRUNCATION_MARKER;
   begin
      Ctx.Set_Error (Context, Text);
      Assert
        (Ctx.Get_Error_Message (Context) = Expect,
         "a 4-octet character split by the bound is dropped whole, then the marker");
   end Test_Four_Octet_Character_Cut_At_The_Bound;

   procedure Test_Cut_On_A_Character_Boundary_Keeps_The_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      --  65 524 characters, then 20 more: the text is 65 544 octets, above the bound.
      Text    : constant Aclida.UTF_8.UTF_8_String := Repeated (65_524, 'x') & Repeated (20, 'y');
      Expect  : constant Aclida.UTF_8.UTF_8_String := Repeated (65_524, 'x') & Ctx.TRUNCATION_MARKER;
   begin
      Ctx.Set_Error (Context, Text);
      Assert (Ctx.Get_Error_Message (Context) = Expect, "a cut on a character boundary keeps the whole prefix");
      Assert (Expect'Length = 65_536, "the cut text is exactly the bound");
   end Test_Cut_On_A_Character_Boundary_Keeps_The_Prefix;

   procedure Test_Non_Ascii_Message_Is_End_To_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      --  "café 😀": C3 A9 for é, F0 9F 98 80 for the emoji.
      Text    : constant Aclida.UTF_8.UTF_8_String :=
        "caf"
        & Octet (16#C3#)
        & Octet (16#A9#)
        & " "
        & Octet (16#F0#)
        & Octet (16#9F#)
        & Octet (16#98#)
        & Octet (16#80#);
   begin
      Ctx.Set_Error (Context, Text);
      Assert (Ctx.Get_Error_Message (Context) = Text, "a non-ASCII message is reported with its exact octets");
      Assert (Ctx.Get_Last_Error_Message (Context) = Text, "the last error keeps the exact octets");
   end Test_Non_Ascii_Message_Is_End_To_End;

   procedure Test_Already_Marked_Later_Text_Is_Not_Cut_Again (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      First   : constant Aclida.UTF_8.UTF_8_String := Repeated (65_524, 'x') & Ctx.TRUNCATION_MARKER;
      Later   : constant Aclida.UTF_8.UTF_8_String := Repeated (65_524, 'y') & Ctx.TRUNCATION_MARKER;
   begin
      Ctx.Set_Error (Context, Repeated (65_540, 'x'));
      --  The later text is cut on its own to the bound, and the joined message is not cut again.
      Ctx.Append_Failure_Text (Context, Repeated (65_540, 'y'));
      Assert
        (Ctx.Get_Error_Message (Context) = First & "; " & Later,
         "a later text already marked is kept as it is, with one marker");
      Assert (First'Length + 2 + Later'Length = 2 * 65_536 + 2, "two marked texts join to 2 * bound + 2");
      Assert (Ctx.Has_Error (Context) and then Ctx.Get_Exit_Code (Context) = 1, "the first failure keeps its code");
   end Test_Already_Marked_Later_Text_Is_Not_Cut_Again;

   procedure Test_Nul_Text_Is_Not_Keyed_Then_Reported_Twice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Make_Context;
      Nul_Text : constant Aclida.UTF_8.UTF_8_String := "a" & Octet (0) & "b";
   begin
      Ctx.Set_Error (Context, "first");
      Ctx.Append_Failure_Text (Context, Nul_Text);
      Ctx.Append_Failure_Text (Context, Nul_Text);
      Assert
        (Ctx.Get_Error_Message (Context) = "first; " & Nul_Text & "; " & Nul_Text,
         "a text holding a NUL is matched by exact equality only: reported twice");
   end Test_Nul_Text_Is_Not_Keyed_Then_Reported_Twice;

   procedure Test_Real_Size_Texts_Are_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      --  A first text of 300 000 octets (above 65 536) is cut to the bound.
      Ctx.Set_Error (Context, Repeated (300_000, 'x'));
      Assert
        (Ctx.Get_Error_Message (Context) = Repeated (65_524, 'x') & Ctx.TRUNCATION_MARKER,
         "a 300 000-octet first text is cut to the bound");

      --  A later text of 300 000 octets: its cut joins the message, which is then full.
      Ctx.Append_Failure_Text (Context, Repeated (300_000, 'y'));
      Assert
        (Ctx.Get_Error_Message (Context)
         = Repeated (65_524, 'x') & Ctx.TRUNCATION_MARKER & "; " & Repeated (65_524, 'y') & Ctx.TRUNCATION_MARKER,
         "a 300 000-octet later text is cut and the message is full");
      declare
         Message : constant Aclida.UTF_8.UTF_8_String := Ctx.Get_Error_Message (Context);
      begin
         Assert (Message'Length = 2 * 65_536 + 2, "the message is exactly 2 * bound + 2 octets");
      end;
   end Test_Real_Size_Texts_Are_Bounded;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      TC  : constant Bound_Test_Case_Access := new Bound_Test_Case;
   begin
      Ret.Add_Test (TC);
      return Ret;
   end Suite;

end Aclida_Failure_Text_Bound_Tests;
