-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The seam from String_Type text to the UTF-8 text of Aclida.UTF_8 (ADR-0045,
--  utf8-string-type U2).
--
--  @description
--  Aclida.Errors, Aclida.Conversion and Aclida.Containers.String_Vectors take
--  and return Aclida.UTF_8.UTF_8_String. The CLI still holds its text as
--  String_Type (the anystrings standard backend, UTF-8 octets). A String_Type
--  value crosses into the UTF-8 contract here: its octets, with each
--  ill-formed subpart replaced by U+FFFD (Aclida.UTF_8.Substitution), so a
--  value that holds ill-formed octets is never dropped and never raises.
--  The string-to-String_Type direction needs no function: the octets of a
--  UTF_8_String are the octets of its String_Type (To_String_Type).
--
--  The precondition is stated on Length (Item) (the String_Type length, the
--  octet count of the standard backend, ADR-0045 and A-U2-4), not on
--  To_UTF_8 (Item)'Length: anystrings' To_UTF_8 has no length postcondition.
--  The octets are read with Ada.Strings.Unbounded.To_String, whose length is
--  Length (Item) (GNAT 16 postcondition). A text above
--  Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH octets is not replaced (its
--  replacement result would not fit in Natural).
--
--  Every caller of To_UTF_8_Text establishes that bound before the call:
--    - Root_Command.Run, the OS argv: Aclida.CLI.Ingress.First_Oversized over
--      the lengths of the arguments, with Argv_Limit; an oversized argument
--      rejects the run before parsing (Aclida.CLI.Ingress_Rejection).
--    - Root_Command.Run, the completion cursor (ACLIDA_COMP_CWORD):
--      Aclida.CLI.Ingress.Cursor_Value, with Argv_Limit; an oversized value
--      keeps the default cursor (ADR-0041).
--    - Root_Command (the shortcut rewrite): the tokens of a command shortcut
--      are stored only by Aclida.CLI.Shortcuts.Append, whose precondition is
--      Length (Token) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH; a token is
--      so bounded whenever it is rewritten.
--    - the typed value seams (floats, fixed_point, integers, modular): each
--      checks Aclida.CLI.Ingress.Length_OK with Argv_Limit before the conversion
--      and reports the U0 validation failure above it.
--    - the generic value seam Arguments.Add_Value_From_String
--      (aclida-cli-arguments.adb) and the constrained strings
--      (aclida-cli-types-constrained-strings.adb) test
--      Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH once and report the U0
--      validation failure (U0).
--  Argv_Limit is at most Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, so the
--  bound holds for every caller.

with String_Types; use String_Types;

with Aclida.Containers.String_Vectors;
with Aclida.Errors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.CLI.Text_Seam
  with SPARK_Mode
is

   --  The well-formed UTF-8 text of Item (lower bound 1). A well-formed
   --  Item comes back unchanged.
   function To_UTF_8_Text (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => To_UTF_8_Text'Result'Length <= 3 * Length (Item);

   --  The element at Index as String_Type (the octets are unchanged).
   function Element_Text (Container : Aclida.Containers.String_Vectors.Vector; Index : Positive) return String_Type
   with Global => null, Pre => Index <= Natural (Aclida.Containers.String_Vectors.Length (Container));

   --  The message of an error as String_Type (the octets are unchanged).
   function Error_Text (Error : Aclida.Errors.String_Error) return String_Type
   with Global => null;

   --  An error whose message is Message (a UTF-8 text, or a String_Type value).
   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return Aclida.Errors.String_Error
   with Global => null;

   function Make_Error (Message : String_Type) return Aclida.Errors.String_Error
   with Global => null, Pre => Length (Message) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

end Aclida.CLI.Text_Seam;
