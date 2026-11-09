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

   --  A full dedupe key does not raise: the text is reported without a key, so
   --  a repeated one is reported again (dedupe is limited to the keyed texts).
   procedure Test_Full_Dedupe_Key_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Record_Failure keeps the same bound for the first failure and its last text.
   procedure Test_Record_Failure_Keeps_The_Bound (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Failure_Text_Bound_Tests;
