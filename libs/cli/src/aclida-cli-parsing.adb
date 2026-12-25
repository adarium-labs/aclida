-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing - Command-Line Parsing Infrastructure (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Diagnostic_Token_Cuts;

package body Aclida.CLI.Parsing
  with SPARK_Mode
is

   --  The cut is made in code points by Diagnostic_Token_Cuts.Bounded; its
   --  postcondition counts them, and the public one keeps what a caller needs.
   function Bounded_Token (Token_Value : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Cut : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.Diagnostic_Token_Cuts.Bounded (Token_Value, MAX_DIAGNOSTIC_TOKEN_LENGTH, TOKEN_TRUNCATION_MARKER);
   begin
      return Cut;
   end Bounded_Token;

   function Dashed (Token_Value : Aclida.UTF_8.UTF_8_String; Is_Long : Boolean) return Aclida.UTF_8.UTF_8_String is
      package Cuts renames Aclida.CLI.Diagnostic_Token_Cuts;

      Dash : constant String := ['-'];
      Name : constant Aclida.UTF_8.UTF_8_String := Bounded_Token (Token_Value);
      One  : constant Aclida.UTF_8.UTF_8_String := Cuts.ASCII_Text (Dash);
   begin
      if Is_Long then
         return Cuts.Join (Cuts.Join (One, One), Name);
      else
         return Cuts.Join (One, Name);
      end if;
   end Dashed;

end Aclida.CLI.Parsing;
