-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The total conversion of octets to the UTF-8 text of Aclida.UTF_8 (ADR-0045,
--  utf8-string-type U2).
--
--  @description
--  Aclida.Errors, Aclida.Conversion and Aclida.Containers.String_Vectors take
--  and return Aclida.UTF_8.UTF_8_String. Message_Text turns any octets into such a
--  text: each ill-formed subpart is replaced by U+FFFD
--  (Aclida.UTF_8.Substitution), so a value that holds ill-formed octets is never
--  dropped and never raises. A text above the conversion limit is not replaced
--  (its replacement result would not fit in Natural): see Message_Text for the
--  three cases. The units that still hold their text in the anystrings type cross through
--  Aclida.CLI.String_Type_Text.
--
--  Make_Error (Message) has no precondition: it is total. Its callers
--  (Validation.Validation_Failure, Validation.Add_Error,
--  Types.Validation_Failure, Types.Parse_Results.Failure and the message
--  builders) pass text of any length, some of it composed from user data
--  (exception messages, custom messages, rejected values). The fixed text below
--  is an untranslated literal, as the U0 messages
--  (Aclida.CLI.Ingress.Oversized_Message) are.

with Aclida.Errors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.CLI.Text_Seam
  with SPARK_Mode
is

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

   --  The UTF-8 text of Octets, any length: Message_Text with the limit
   --  Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH. Total; a well-formed text comes back unchanged.
   function Message_Text_Of (Octets : String) return Aclida.UTF_8.UTF_8_String
   is (Message_Text (Octets, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH))
   with Global => null;

   --  An error whose message is Message.
   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return Aclida.Errors.String_Error
   with Global => null;

end Aclida.CLI.Text_Seam;
