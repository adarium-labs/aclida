-------------------------------------------------------------------------------
--  Aclida.CLI.Code_Point_Slice - Code-point slice of an argv token
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The text of a code-point range of an argv token: the slice that the root
--  command's Loc_Text and Token_Text take for a location (KI-046 L6).
--
--  @description
--  First and Last are code points, 1-based, as the lexer gives them.  First = 0
--  or a First past the end gives the whole token; Last is clamped to the end.
--  Other back ends slice bytes or UTF-16 units, so a byte-indexed slice would
--  cut a multibyte character in the middle: the code points are the only
--  correct index (study section 3.8).
--
--  Private: not part of the library's API.  Only the bodies of Aclida.CLI and
--  its descendants can with it.  The test project reaches it through the test
--  seam Aclida.CLI.Code_Point_Slice_Test_Seam (tests/src, not shipped), the
--  pattern of Aclida.CLI.Help.Builder.Test_Seam.
--
with Aclida.UTF_8;

private package Aclida.CLI.Code_Point_Slice
  with SPARK_Mode => Off
is

   --  The code points First .. Last of Whole, or Whole itself when First is 0
   --  or past the end of Whole.  Last below First gives the empty string.
   function Slice (Whole : Aclida.UTF_8.UTF_8_String; First, Last : Natural) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Code_Point_Slice;
