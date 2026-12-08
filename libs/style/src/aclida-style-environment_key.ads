-------------------------------------------------------------------------------
--  Aclida.Style.Environment_Key - Detection-cache key of an environment value
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.Style.Environment_Key (private child of Aclida.Style)
--
--  Purpose:
--     Turns the value of an environment variable (COLORFGBG, TERM) into the
--     UTF-8 text stored in the background-detection cache key (FUNC-STYLE-064).
--
--  Decision O-U4-8 / O-U4-9 (utf8-string-type U4-S): To_Well_Formed requires
--     a value no longer than MAX_INPUT_LENGTH. The limit is a parameter so
--     that the branch above it can be tested with a small Limit; the caller
--     passes Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH. A value longer than
--     Limit is an absurd environment setting and is keyed as the empty text.
--
--  Private: no public API of Aclida.Style refers to this package.
--  SPARK Status: On (decision O-U4-11). Key needs only the substitution
--  contract: the length branch makes its Pre hold.

with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.Style.Environment_Key
  with SPARK_Mode => On
is

   --  The UTF-8 key of Value: Value unchanged when well formed, each ill-formed
   --  subpart replaced by U+FFFD; "" when Value is longer than Limit.
   function Key (Value : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with Pre => Limit <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

end Aclida.Style.Environment_Key;
