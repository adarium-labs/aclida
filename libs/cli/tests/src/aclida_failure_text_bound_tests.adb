-------------------------------------------------------------------------------
--  Aclida_Failure_Text_Bound_Tests - Tests for the Bounded Failure Text
--  (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Context;

package body Aclida_Failure_Text_Bound_Tests is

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
   function Filler_Text (Count : Natural; C : Character := 'x') return String_Type is
      Chars : constant String (1 .. Count) := (others => C);
   begin
      return To_String_Type (Chars);
   end Filler_Text;

   function Marker_Text return String_Type is
   begin
      return To_String_Type (Ctx.TRUNCATION_MARKER);
   end Marker_Text;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Long_First_Failure_Is_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 100));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = Ctx.MAX_FAILURE_TEXT_LENGTH, "a text longer than the bound is cut to exactly the bound");
         Assert (Ends_With (Message, Marker_Text), "a cut text ends with the truncation marker");
         Assert (Slice (Message, 1, 3) = To_String_Type ("xxx"), "a cut text keeps its prefix");
      end;
   end Test_Long_First_Failure_Is_Truncated;

   procedure Test_First_Failure_Of_Exact_Bound_Is_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Text    : constant String_Type := Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH);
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
      Before  : String_Type;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));

      --  The later texts: 65000 + "; abcdef" (8) = 65008, then 516 characters of
      --  "; " & the long text fit before the marker: 65008 + 516 + 12 = the bound.
      Ctx.Append_Failure_Text (Context, Filler_Text (65_000));
      Ctx.Append_Failure_Text (Context, To_String_Type ("abcdef"));
      Ctx.Append_Failure_Text (Context, Filler_Text (1_000, 'y'));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the later texts fill the message to the bound, after ""first; """);
         Assert
           (Ends_With (Message, To_String_Type ("y" & Ctx.TRUNCATION_MARKER)),
            "the last later text is cut and ends with the marker");
         Before := Message;
      end;

      Ctx.Append_Failure_Text (Context, To_String_Type ("ignored"));
      Assert (Ctx.Get_Error_Message (Context) = Before, "once the message is full, a later text is ignored");
   end Test_Later_Texts_Fill_The_Message_Then_Are_Ignored;

   procedure Test_Joined_Message_Is_At_Most_Twice_The_Bound_Plus_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 5));
      Ctx.Append_Failure_Text (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 5, 'y'));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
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
      Ctx.Set_Error (Context, To_String_Type ("first"));
      Ctx.Append_Failure_Text (Context, To_String_Type ("alpha"));
      Ctx.Append_Failure_Text (Context, To_String_Type ("alpha"));
      Ctx.Append_Failure_Text (Context, To_String_Type ("first"));
      Ctx.Append_Failure_Text (Context, Empty_String);

      Assert
        (Ctx.Get_Error_Message (Context) = To_String_Type ("first; alpha"),
         "a repeated text below the bound is reported once");
   end Test_Dedupe_Below_The_Bound;

   procedure Test_Full_Dedupe_Key_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Key_Len : Natural;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));

      --  A key that leaves no room for "alpha" (its entry is 7 characters).
      Context.State.Reported_Texts := Ctx.Reported_Key (Filler_Text (Ctx.MAX_REPORTED_TEXTS_LENGTH - 2));
      Key_Len := Length (Context.State.Reported_Texts);

      Ctx.Append_Failure_Text (Context, To_String_Type ("alpha"));
      Assert
        (Ctx.Get_Error_Message (Context) = To_String_Type ("first; alpha"),
         "a text whose key does not fit is still reported");
      Assert (Length (Context.State.Reported_Texts) = Key_Len, "a key that does not fit is not added");

      --  Without a key the repeated text is reported again: the documented limit.
      Ctx.Append_Failure_Text (Context, To_String_Type ("alpha"));
      Assert
        (Ctx.Get_Error_Message (Context) = To_String_Type ("first; alpha; alpha"),
         "a text without a key may be reported again");
   end Test_Full_Dedupe_Key_Does_Not_Raise;

   procedure Test_Record_Failure_Keeps_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Record_Failure (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 1), 4);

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
      Ctx.Set_Error (Context, To_String_Type ("first"));
      Ctx.Append_Failure_Text (Context, Filler_Text (65_000));
      Ctx.Append_Failure_Text (Context, To_String_Type ("abcdef"));
   end Fill_Later_To_65008;

   procedure Test_First_Later_Text_Of_Exact_Bound_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));
      Ctx.Append_Failure_Text (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "a first later text of exactly the bound is kept whole");
         Assert (not Ends_With (Message, Marker_Text), "an exact fit has no marker");
         Assert (not Context.State.Later_Truncated, "an exact fit is not full");
      end;
   end Test_First_Later_Text_Of_Exact_Bound_Kept_Whole;

   procedure Test_Later_Text_Of_Exact_Room_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      --  "; " and 526 characters: 65 008 + 528 is exactly the bound.
      Ctx.Append_Failure_Text (Context, Filler_Text (526, 'y'));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "a later text of exactly the remaining room is kept whole");
         Assert (not Ends_With (Message, Marker_Text), "an exact fit has no marker");
         Assert (Ends_With (Message, To_String_Type ("yy")), "the text is kept in full");
         Assert (not Context.State.Later_Truncated, "an exact fit is not full");
      end;
   end Test_Later_Text_Of_Exact_Room_Kept_Whole;

   procedure Test_Later_Text_One_Over_Room_Cut_With_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : String_Type;
   begin
      Fill_Later_To_65008 (Context);
      --  One character over the room: the joined message is 65 537 characters.
      Ctx.Append_Failure_Text (Context, Filler_Text (527, 'y'));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH, "the cut message is exactly the bound");
         Assert
           (Ends_With (Message, To_String_Type ("y" & Ctx.TRUNCATION_MARKER)),
            "the longest prefix that fits is followed by the marker");
         Assert (Context.State.Later_Truncated, "a cut message is full");
         Before := Message;
      end;

      Ctx.Append_Failure_Text (Context, To_String_Type ("ignored"));
      Assert (Ctx.Get_Error_Message (Context) = Before, "after the marker, a later text is ignored");
   end Test_Later_Text_One_Over_Room_Cut_With_Marker;

   procedure Test_Room_Below_Marker_Length_Overwritten_By_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      --  Joined: 65 526 characters, which fit whole: 10 characters are left, fewer than the marker.
      Ctx.Append_Failure_Text (Context, Filler_Text (516, 'y'));
      Assert (Length (Ctx.Get_Error_Message (Context)) = 5 + 2 + 65_526, "a text that fits whole is stored whole");
      Assert (not Context.State.Later_Truncated, "fewer characters than the marker is not yet full");

      --  "; " and ten characters do not fit in the 10 left: the longest prefix that fits with
      --  the marker overwrites the tail.
      Ctx.Append_Failure_Text (Context, To_String_Type ("zzzzzzzzzz"));
      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the marker overwrites the tail: the message is exactly the bound");
         Assert
           (Ends_With (Message, To_String_Type ("y" & Ctx.TRUNCATION_MARKER)), "the tail is replaced by the marker");
         Assert (Index (Message, To_String_Type ("zz")) = 0, "the new text is not appended after the marker");
         Assert (Context.State.Later_Truncated, "the message is full");
      end;
   end Test_Room_Below_Marker_Length_Overwritten_By_Marker;

   procedure Test_Exact_Bound_Then_Text_Replaces_Tail (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
   begin
      Fill_Later_To_65008 (Context);
      Ctx.Append_Failure_Text (Context, Filler_Text (526, 'y'));
      Assert
        (Length (Ctx.Get_Error_Message (Context)) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
         "the message is exactly the bound");
      Assert (not Context.State.Later_Truncated, "an exact bound is not full");

      Ctx.Append_Failure_Text (Context, To_String_Type ("zz"));
      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH, "the message stays exactly the bound");
         Assert (Ends_With (Message, Marker_Text), "the marker replaces the last 12 characters");
         Assert (Index (Message, To_String_Type ("zz")) = 0, "the new text is not appended");
         Assert (Context.State.Later_Truncated, "the message is full");
      end;
   end Test_Exact_Bound_Then_Text_Replaces_Tail;

   procedure Test_Oversized_Later_Text_Is_Full_Append (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : String_Type;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));
      --  A first later text longer than the bound: stored cut, with the marker, and the message is full.
      Ctx.Append_Failure_Text (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'));

      declare
         Message : constant String_Type := Ctx.Get_Error_Message (Context);
      begin
         Assert
           (Length (Message) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH,
            "the oversized later text is stored cut to the bound");
         Assert (Ends_With (Message, Marker_Text), "the cut later text ends with the marker");
         Assert (Context.State.Later_Truncated, "a cut later text makes the message full");
         Before := Message;
      end;

      Ctx.Append_Failure_Text (Context, To_String_Type ("zz"));
      Assert
        (Ctx.Get_Error_Message (Context) = Before,
         "after a cut later text, a distinct text is ignored and the marker stays intact");
   end Test_Oversized_Later_Text_Is_Full_Append;

   procedure Test_Oversized_Later_Text_Is_Full_Set_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : String_Type;
   begin
      Ctx.Set_Error (Context, To_String_Type ("first"));
      Ctx.Set_Error (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'));

      Before := Ctx.Get_Error_Message (Context);
      Assert
        (Length (Before) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH
         and then Ends_With (Before, Marker_Text)
         and then Context.State.Later_Truncated,
         "Set_Error with an oversized later text stores it cut, and the message is full");

      Ctx.Set_Error (Context, To_String_Type ("zz"));
      Assert
        (Ctx.Get_Error_Message (Context) = Before,
         "after a cut later text, a distinct Set_Error text is ignored and the marker stays intact");
   end Test_Oversized_Later_Text_Is_Full_Set_Error;

   procedure Test_Oversized_Later_Text_Is_Full_Record_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.51
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Make_Context;
      Before  : String_Type;
   begin
      Ctx.Record_Failure (Context, To_String_Type ("first"), 3);
      Ctx.Record_Failure (Context, Filler_Text (Ctx.MAX_FAILURE_TEXT_LENGTH + 100, 'y'), 4);

      Before := Ctx.Get_Error_Message (Context);
      Assert
        (Length (Before) = 5 + 2 + Ctx.MAX_FAILURE_TEXT_LENGTH
         and then Ends_With (Before, Marker_Text)
         and then Context.State.Later_Truncated,
         "Record_Failure with an oversized later text stores it cut, and the message is full");

      Ctx.Record_Failure (Context, To_String_Type ("zz"), 5);
      Assert
        (Ctx.Get_Error_Message (Context) = Before,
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
        (T, (Test_Full_Dedupe_Key_Does_Not_Raise'Access, AUnit.Format ("A full dedupe key does not raise")));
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
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      TC  : constant Bound_Test_Case_Access := new Bound_Test_Case;
   begin
      Ret.Add_Test (TC);
      return Ret;
   end Suite;

end Aclida_Failure_Text_Bound_Tests;
