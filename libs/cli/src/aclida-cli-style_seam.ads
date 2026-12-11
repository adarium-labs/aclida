-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  @summary
--  Transitional seam from the CLI's String_Type text to the UTF-8 text of
--  Aclida.Style (ADR-0045, utf8-string-type U4-S).
--
--  @description
--  Aclida.Style takes and returns Aclida.UTF_8.UTF_8_String (sub-lot U4-S).
--  The CLI still holds its text as String_Type until sub-lot U5. This private
--  package re-exports the text functions of Aclida.Style with the String_Type
--  profiles the CLI uses. Every text argument crosses with
--  Aclida.CLI.Terminal_Seam.To_Text, so an ill-formed octet sequence (for
--  example an option description read from the command line) becomes U+FFFD
--  before it reaches Aclida.Style, and no predicate of the UTF-8 contract is
--  violated. The package goes away when U5 moves the CLI to UTF_8_String.
--
--  The functions that take no text (Prefix_For, Suffix_For,
--  Hyperlink_Capabilities) are called on Aclida.Style directly: their results
--  are UTF-8 values, which the CLI reads as String_Type unchanged.
--
--  SPARK status: SPARK_Mode => On (decision O-U4-11). Capabilities has no
--  default: Termicap.Capabilities.Get has side effects, and a default is
--  evaluated at the call site, so each caller passes its snapshot.
with Aclida.CLI.Terminal_Seam;
with Aclida.Style;
with String_Types;
with Termicap.Capabilities;
with Umwi;

private package Aclida.CLI.Style_Seam
  with SPARK_Mode => On
is

   --  Aclida.Style.Render with the text converted by To_Text.  The precondition
   --  is stated on the length after the conversion: To_Text may turn an ill
   --  formed octet into the 3 octets of U+FFFD, so the length of the text
   --  Aclida.Style.Render receives is not Text'Length.
   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : String_Types.String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities) return String_Types.String_Type
   with
     Side_Effects,
     Pre =>
       Aclida.CLI.Terminal_Seam.To_Text (Text)'Length <= Natural'Last - Aclida.Style.Max_Render_Overhead;

   --  Aclida.Style.Strip_Ansi with the text converted by To_Text.
   function Strip_Ansi (Input_Text : String_Types.String_Type) return String_Types.String_Type;

   --  Aclida.Style.Visible_Width with the text converted by To_Text.
   function Visible_Width
     (Input_Text : String_Types.String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

end Aclida.CLI.Style_Seam;
