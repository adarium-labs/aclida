-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The length check of the process ingress (A-U2-5, U2-R1-001).
--
--  @description
--  A value that comes from the process (an OS argument, an environment
--  variable) is a String_Type of unknown length. Aclida.CLI.Text_Seam.To_UTF_8_Text
--  requires its length to be at most Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
--  (the U0 design, row "Seams": the seam tests the length once and reports a
--  length limit above it). The ingress establishes that bound here, before the
--  seam is called: Length_OK is the decision, and Argv_Limit is the bound it uses.
--
--  The decision is a pure function of the length, so the boundary is proved
--  (Post) and tested with lengths alone, without allocating a value of that size.

with Aclida.UTF_8.Substitution;

package Aclida.CLI.Ingress
  with SPARK_Mode
is

   --  The longest OS argument or environment value the ingress accepts: the
   --  bound of the value seams (Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH).
   Argv_Limit : constant Natural := Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   --  The message of a value above its limit: the U0 text. It is reported as an
   --  untranslated line, as the nested-run rejection is.
   Oversized_Message : constant String := "argument value exceeds the length limit";

   --  True when a value of Length octets is within Limit.
   function Length_OK (Length : Natural; Limit : Natural) return Boolean
   with Global => null, Post => Length_OK'Result = (Length <= Limit);

end Aclida.CLI.Ingress;
