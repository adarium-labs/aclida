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
--  To_UTF_8_Text keeps its precondition (Length (Item) at most
--  Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH). Every caller of To_UTF_8_Text
--  establishes that bound before the call:
--    - Root_Command.Run, the OS argv: Aclida.CLI.Ingress.First_Oversized over
--      the lengths of the arguments, with Argv_Limit; an oversized argument
--      rejects the run before parsing (Aclida.CLI.Ingress_Rejection).
--    - Aclida.CLI.Ingress.Cursor_Value, the completion cursor
--      (ACLIDA_COMP_CWORD): it tests Length_OK with its Limit first; an
--      oversized value keeps the default cursor (ADR-0041).
--    - Root_Command (the shortcut rewrite): the tokens of a command shortcut
--      are stored only by Aclida.CLI.Shortcuts.Append, whose precondition is
--      Length (Token) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH; a token is
--      so bounded whenever it is rewritten.
--    - the typed value seams (floats, fixed_point: Add_Value_From_String and
--      its siblings; integers, modular: Try_Value, called only by them): each
--      checks Aclida.CLI.Ingress.Length_OK with Argv_Limit before the conversion
--      and reports the U0 validation failure above it.
--  Argv_Limit is at most Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, so the
--  bound holds for every caller.
--
--  Make_Error (Message : String_Type) has no precondition: it is total. Its
--  callers (Validation.Validation_Failure, Validation.Add_Error,
--  Types.Validation_Failure, Types.Parse_Results.Failure and the message
--  builders) pass text of any length, some of it composed from user data
--  (exception messages, custom messages, rejected values). A message above the
--  conversion limit is not replaced, so the limit is never exceeded
--  (Message_Text): see there for the three cases. The generic value seam
--  Arguments.Add_Value_From_String and the constrained strings do not call
--  To_UTF_8_Text: they test the length of To_UTF_8 (Value) against
--  Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH and report the U0 validation
--  failure. The fixed text below is an untranslated literal, as the U0 messages
--  (Aclida.CLI.Ingress.Oversized_Message) are.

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

   --  The diagnostic that stands for a malformed message above the conversion
   --  limit (an untranslated literal, as the U0 messages are).
   OVERSIZED_MALFORMED_MESSAGE : constant Aclida.UTF_8.UTF_8_String :=
     "Original diagnostic omitted: malformed UTF-8 in a message above the conversion limit.";

   --  The UTF-8 text of the message Octets, for a conversion limit Limit (the
   --  seam uses Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH; a test passes a
   --  small limit). Three cases:
   --    - Octets within Limit: each ill-formed subpart is replaced by U+FFFD
   --      (a well-formed text comes back unchanged);
   --    - above Limit and well formed: the octets, unchanged (no expansion);
   --    - above Limit and ill formed: OVERSIZED_MALFORMED_MESSAGE.
   function Message_Text (Octets : String; Limit : Natural) return Aclida.UTF_8.UTF_8_String
   with
     Global         => null,
     Pre            => Limit <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Contract_Cases =>
       (Octets'Length <= Limit                                                  =>
          (if Aclida.UTF_8.Is_Well_Formed (Octets) then Message_Text'Result = Octets),
        Octets'Length > Limit and then Aclida.UTF_8.Is_Well_Formed (Octets)     => Message_Text'Result = Octets,
        Octets'Length > Limit and then not Aclida.UTF_8.Is_Well_Formed (Octets) =>
          Message_Text'Result = OVERSIZED_MALFORMED_MESSAGE);

   --  The UTF-8 text of Item, a String_Type value of any length: Message_Text of
   --  its octets with the limit Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, from
   --  lower bound 1 (the storage rebases it). Total; a well-formed Item comes back
   --  unchanged (A-U5b-23: the only production path from String_Type to UTF-8).
   function Message_Text_Of (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Message_Text_Of'Result'First = 1;

   --  An error whose message is Message (a UTF-8 text, or a String_Type value).
   --  The String_Type form is total: the message text is Message_Text of its
   --  octets with the limit Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH.
   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return Aclida.Errors.String_Error
   with Global => null;

   function Make_Error (Message : String_Type) return Aclida.Errors.String_Error
   with Global => null;

end Aclida.CLI.Text_Seam;
