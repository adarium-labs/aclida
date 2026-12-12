-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Ghost lemma: a sequence of UTF-16 code units has one WTF-8 form (private,
--  SPARK, lot utf8-u3w W1).
--
--  @description
--  Two strings that satisfy Is_WTF_8 and decode into the same code units are
--  the same string. The proof walks both strings together. At each step the
--  code units that the two steps give are the same; a step of four octets
--  gives a high and a low surrogate, and the other side cannot give them in
--  two steps of three octets, which would be a high-surrogate triplet followed
--  by a low-surrogate triplet, so the two steps have the same width; and a
--  minimal sequence is determined by its width and its code point, so the two
--  steps have the same octets.

with Aclida.UTF_8.WTF_8;
with Aclida.UTF_8_WTF8_Model;

private package Aclida.UTF_8_WTF8_Unique
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The WTF-8 form of code units is unique.
   procedure Lemma_Unique (Left, Right : String; Units : Wide_String)
   with
     Ghost,
     Global => null,
     Pre    =>
       Aclida.UTF_8.WTF_8.Is_WTF_8 (Left)
       and then Aclida.UTF_8.WTF_8.Is_WTF_8 (Right)
       and then Aclida.UTF_8_WTF8_Model.Decodes (Left, Units)
       and then Aclida.UTF_8_WTF8_Model.Decodes (Right, Units),
     Post   => Left = Right;

end Aclida.UTF_8_WTF8_Unique;
