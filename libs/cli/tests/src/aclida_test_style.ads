-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  @summary
--  Test-support facade over the text functions of Aclida.Style with the
--  UTF_8_String profiles the CLI uses (ADR-0045, utf8-string-type U4-S).
--
--  @description
--  The CLI test suites hold their expected text as UTF_8_String. This package
--  calls the text functions of Aclida.Style (Render, Strip_Ansi, Visible_Width)
--  with the UTF_8_String profiles, so the tests compare against the same
--  representation as the CLI output. Text arguments are converted through
--  Aclida_Test_Terminal.To_Text, which states the contract that Render's
--  precondition relies on.
with Aclida.Style;
with Aclida.UTF_8;
with Termicap.Capabilities;
with Umwi;

package Aclida_Test_Style
  with SPARK_Mode => On
is

   function Render
     (Style_Value  : Aclida.Style.Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Aclida.UTF_8.UTF_8_String
   with Side_Effects, Pre => Text'Length <= Natural'Last - Aclida.Style.Max_Render_Overhead;

   function Strip_Ansi (Input_Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   function Visible_Width
     (Input_Text : Aclida.UTF_8.UTF_8_String; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

end Aclida_Test_Style;
