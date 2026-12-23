-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Parser.Test_Seam - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;

package body Aclida.CLI.Parsing.Parser.Test_Seam is

   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;

   function Parse (Tokens : Tok.Token_Vector) return Parse_Result is
   begin
      return Aclida.CLI.Parsing.Parser.Parse (Tokens);
   end Parse;

   --  Former body of Aclida.CLI.Parsing.Parser.Parse_String, unchanged.
   function Parse_String (Input : Aclida.UTF_8.UTF_8_String) return Parse_Result is
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize (Input);
   begin
      if not Lex.Is_Success (Lex_Result) then
         return (Status => Parse_Error, Tree => AST.Empty_Tree, Error => Lex.Error_Of (Lex_Result));
      end if;

      return Parse (Lex_Result.Tokens);
   end Parse_String;

end Aclida.CLI.Parsing.Parser.Test_Seam;
