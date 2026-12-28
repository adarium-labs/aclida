-------------------------------------------------------------------------------
--  Aclida_Failure_Text_Bound_Tests - Tests for the Bounded Failure Text
--  (FIXED-9, human decision 2026-11-09)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Failure_Text_Bound_Tests
--
--  Purpose: Verify that every failure text the execution context stores stays
--           within MAX_FAILURE_TEXT_LENGTH, that a text cut at the bound ends
--           with TRUNCATION_MARKER inside it, and that the dedupe key stays
--           within MAX_REPORTED_TEXTS_LENGTH without raising.
--
--  Requirements Coverage:
--    llr_1_cmd.51 (each test routine carries --@covers llr_1_cmd.51)
--
--  Design Notes:
--    The long texts are built through To_String_Type from a plain String, one
--    loop-free allocation per text, so the tests stay backend-agnostic and no
--    huge string literal is written.

with AUnit;
with AUnit.Test_Cases;
with AUnit.Test_Suites;

package Aclida_Failure_Text_Bound_Tests is

   --  An incoming text longer than the bound is cut to its prefix, which ends
   --  with the marker; the reported message is exactly MAX_FAILURE_TEXT_LENGTH.
   procedure Test_Long_First_Failure_Is_Truncated (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A text of exactly the bound is kept whole, without the marker.
   procedure Test_First_Failure_Of_Exact_Bound_Is_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Later texts fill the message up to the bound: the last one is cut and
   --  ends with the marker; any text after that is ignored.
   procedure Test_Later_Texts_Fill_The_Message_Then_Are_Ignored (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The reported message of two full texts is 2 * bound + 2 characters.
   procedure Test_Joined_Message_Is_At_Most_Twice_The_Bound_Plus_Two (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Below the bound the dedupe still holds: a repeated text is reported once.
   procedure Test_Dedupe_Below_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A long sequence of later texts does not raise: every later text is keyed within the bound of the key
   --  (the invariant of the failure record), and the message is full at the end.
   procedure Test_Long_Append_Sequence_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The dedupe key pushed to its bound through the public API: two texts keyed, then a cut third text. No
   --  exception is raised, and a repeated text is not added again.
   procedure Test_Dedupe_Key_At_Its_Bound_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Record_Failure keeps the same bound for the first failure and its last text.
   procedure Test_Record_Failure_Keeps_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Set_Error, Record_Failure and Append_Failure_Text keep the octets of a non-ASCII text.
   procedure Test_Non_ASCII_Failure_Texts_Keep_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A first later text of exactly the bound is kept whole, with no marker.
   procedure Test_First_Later_Text_Of_Exact_Bound_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A later text that exactly fills the room is kept whole: no marker, not full.
   procedure Test_Later_Text_Of_Exact_Room_Kept_Whole (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A later text one character over the room: its longest prefix that fits with
   --  the marker is stored (total = the bound), and the message is full.
   procedure Test_Later_Text_One_Over_Room_Cut_With_Marker (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Fewer characters left than the marker: a new text overwrites the tail with the marker.
   procedure Test_Room_Below_Marker_Length_Overwritten_By_Marker (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A message of exactly the bound, not full, then a new text: the marker replaces its last 12 characters.
   procedure Test_Exact_Bound_Then_Text_Replaces_Tail (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A later text longer than the bound is cut and makes the message full: a distinct
   --  text after it is ignored, the marker intact. Through Append_Failure_Text.
   procedure Test_Oversized_Later_Text_Is_Full_Append (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The same through Set_Error.
   procedure Test_Oversized_Later_Text_Is_Full_Set_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  The same through Record_Failure; the first exit code is kept.
   procedure Test_Oversized_Later_Text_Is_Full_Record_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

   --  An ASCII text is reported identical, end to end.
   procedure Test_Ascii_Text_Is_Kept_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A 2-octet character that the bound splits is dropped whole; the marker follows.
   procedure Test_Two_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A 3-octet character that the bound splits is dropped whole; the marker follows.
   procedure Test_Three_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A 4-octet character that the bound splits is dropped whole; the marker follows.
   procedure Test_Four_Octet_Character_Cut_At_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A text cut exactly on a character boundary keeps its whole prefix and the marker.
   procedure Test_Cut_On_A_Character_Boundary_Keeps_The_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A non-ASCII message is reported with its exact octets, from Set_Error to Get_Error_Message.
   procedure Test_Non_Ascii_Message_Is_End_To_End (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A later text cut on its own is already marked: the join keeps it as it is (one marker).
   procedure Test_Already_Marked_Later_Text_Is_Not_Cut_Again (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  A text holding a NUL is not keyed: it is matched by exact equality and reported twice.
   procedure Test_Nul_Text_Is_Not_Keyed_Then_Reported_Twice (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Texts of 300 000 octets, far above the bound, are cut exactly (first and later text).
   procedure Test_Real_Size_Texts_Are_Bounded (T : in out AUnit.Test_Cases.Test_Case'Class);

end Aclida_Failure_Text_Bound_Tests;
