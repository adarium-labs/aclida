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
--  The CLI test suites hold their expected text as String_Type. This package
--  calls the text functions of Aclida.Style (Render, Strip_Ansi, Visible_Width)
--  with the String_Type profiles, so the tests compare against the same
--  representation as the CLI output. Text arguments are converted through
--  Aclida_Test_Terminal.To_Text, which states the contract that Render's
--  precondition relies on.
with Aclida.Style;
with Aclida_Test_Terminal;
with String_Types;
with Termicap.Capabilities;
with Umwi;

package Aclida_Test_Style
  with SPARK_Mode => On
is

   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : String_Types.String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities) return String_Types.String_Type
   with
     Side_Effects,
     Pre => Aclida_Test_Terminal.To_Text (Text)'Length <= Natural'Last - Aclida.Style.Max_Render_Overhead;

   function Strip_Ansi (Input_Text : String_Types.String_Type) return String_Types.String_Type;

   function Visible_Width
     (Input_Text : String_Types.String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

end Aclida_Test_Style;
