-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The crossing of a String_Type value into UTF-8 text (ADR-0045, sub-lot U5e).
--
--  @description
--  Transitional private package: the units that still hold their text as
--  String_Type (Root_Command, Context, Arguments and their callers) convert it
--  to the UTF-8 text of the migrated units here. Each function takes the octets
--  of the String_Type value (the anystrings standard backend) and applies the
--  rule of Aclida.CLI.Text_Seam.Message_Text: a well-formed text comes back
--  unchanged, each ill-formed subpart is replaced by U+FFFD within the
--  conversion limit, and a text above it is kept (well formed) or replaced by
--  Aclida.CLI.Text_Seam.OVERSIZED_MALFORMED_MESSAGE (ill formed).
--
--  The package goes away with the last String_Type holder (sub-lot U7).
--
--  Every caller of To_UTF_8_Text establishes its precondition before the call:
--    - Root_Command.Run, the OS argv: Aclida.CLI.Ingress.First_Oversized over
--      the lengths of the arguments, with Argv_Limit;
--    - Aclida.CLI.Ingress.Cursor_Value, the completion cursor: Length_OK first;
--    - Root_Command (the shortcut rewrite): Aclida.CLI.Shortcuts.Append bounds
--      the tokens by Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;
--    - the typed value seams: Aclida.CLI.Ingress.Length_OK with Argv_Limit.

with String_Types; use String_Types;

with Aclida.Errors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

private package Aclida.CLI.String_Type_Text
  with SPARK_Mode
is

   --  The well-formed UTF-8 text of Item (lower bound 1). A well-formed
   --  Item comes back unchanged.
   function To_UTF_8_Text (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH,
     Post   => To_UTF_8_Text'Result'Length <= 3 * Length (Item);

   --  The UTF-8 text of Item, a String_Type value of any length: Message_Text of
   --  its octets with the limit Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, from
   --  lower bound 1 (the storage rebases it). Total; a well-formed Item comes back
   --  unchanged (A-U5b-23: the only production path from String_Type to UTF-8).
   function Message_Text_Of (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Message_Text_Of'Result'First = 1;

   --  An error whose message is Message, a String_Type value of any length: total,
   --  the message text is Message_Text_Of (Message).
   function Make_Error (Message : String_Type) return Aclida.Errors.String_Error
   with Global => null;

end Aclida.CLI.String_Type_Text;
