-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The length check of the process ingress (A-U2-5, U2-R1-001): the decision
--  and the emission of the rejection, and the cursor outcome, each with the
--  limit as a parameter.
--
--  @description
--  A value from the process (an OS argument, an environment variable), or from
--  a seam, is checked once before Aclida.CLI.String_Type_Text.To_UTF_8_Text: its
--  length must be at most Argv_Limit. The decision functions take the limit as
--  a parameter, so they are tested with a small limit; Run and the completion
--  cursor call them with Argv_Limit.
--
--  Argv_Limit is Aclida.Conversion.MAX_INPUT_LENGTH / 3, not the seam bound
--  Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH: a value of Argv_Limit octets
--  is replaced by at most 3 * Argv_Limit octets (Substitution), which the
--  conversions accept. The seam bound is a second, explicit refusal in
--  Aclida.CLI.Arguments.Store_Ingress: a text longer than the seam bound is a
--  failure, not truncated. The process check above does not cover it, since a
--  value that bypasses the process check (a typed seam value) reaches it.

with Aclida.Conversion;
with String_Types; use String_Types;

private package Aclida.CLI.Ingress
  with SPARK_Mode
is

   --  The longest OS argument, environment value or seam value accepted: a value
   --  of Argv_Limit octets is replaced by at most 3 * Argv_Limit octets, which
   --  the conversions accept (Aclida.Conversion.MAX_INPUT_LENGTH).
   Argv_Limit : constant Natural := Aclida.Conversion.MAX_INPUT_LENGTH / 3;

   --  The U0 message of a value above its limit. It is reported as an untranslated
   --  line, as the nested-run rejection is.
   Oversized_Message : constant String := "argument value exceeds the length limit";

   --  True when a value of Length octets is within Limit.
   function Length_OK (Length : Natural; Limit : Natural) return Boolean
   with Global => null, Post => Length_OK'Result = (Length <= Limit);

   type Length_Array is array (Positive range <>) of Natural;

   --  The index of the first length above Limit, 0 when none is (in Lengths'Range).
   function First_Oversized (Lengths : Length_Array; Limit : Natural) return Natural
   with
     Global => null,
     Post   =>
       (First_Oversized'Result = 0 and then (for all I in Lengths'Range => Lengths (I) <= Limit))
       or else (First_Oversized'Result in Lengths'Range
                and then Lengths (First_Oversized'Result) > Limit
                and then (for all I in Lengths'First .. First_Oversized'Result - 1 => Lengths (I) <= Limit));

   --  The completion cursor outcome of a value: the integer it parses to, or a
   --  failure when the value is above Limit (an oversized value is a rejected
   --  value: the caller keeps the default cursor, ADR-0041).
   function Cursor_Value (Value : String_Type; Limit : Natural) return Aclida.Conversion.Integer_Results.Result
   with Pre => Limit <= Argv_Limit;

end Aclida.CLI.Ingress;
