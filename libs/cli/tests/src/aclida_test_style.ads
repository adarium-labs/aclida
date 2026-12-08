-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  @summary
--  Test-support facade over the text functions of Aclida.Style with the
--  String_Type profiles the CLI uses (ADR-0045, utf8-string-type U4-S).
--
--  @description
--  The CLI test suites hold their expected text as String_Type. The CLI's own
--  transitional seam (Aclida.CLI.Style_Seam) is a private child, so the test
--  crate cannot name it; this public copy gives the same profiles and the same
--  To_Text contract (through Aclida_Test_Terminal.To_Text). The package goes
--  away with the seam when U5 moves the CLI to UTF_8_String.
with Aclida.Style;
with String_Types;
with Termicap.Capabilities;
with Umwi;

package Aclida_Test_Style
  with SPARK_Mode => Off
is

   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : String_Types.String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return String_Types.String_Type;

   function Strip_Ansi (Input_Text : String_Types.String_Type) return String_Types.String_Type;

   function Visible_Width
     (Input_Text : String_Types.String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

end Aclida_Test_Style;
