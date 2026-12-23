-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer.Test_Seam - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Parsing.Lexer.Test_Seam is

   function Tokenize (Input : Aclida.UTF_8.UTF_8_String) return Tokenize_Result is
   begin
      return Aclida.CLI.Parsing.Lexer.Tokenize (Input);
   end Tokenize;

   function Tokenize_Args (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result is
   begin
      return Aclida.CLI.Parsing.Lexer.Tokenize_Args (Args);
   end Tokenize_Args;

   function Tokenize_Args_With_Options
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result is
   begin
      return Aclida.CLI.Parsing.Lexer.Tokenize_Args_With_Options (Args, Option_Defs);
   end Tokenize_Args_With_Options;

end Aclida.CLI.Parsing.Lexer.Test_Seam;
