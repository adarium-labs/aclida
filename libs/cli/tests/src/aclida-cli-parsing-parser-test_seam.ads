-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Parser.Test_Seam - Token and string parse entry points
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Parsing.Parser.Test_Seam
--
--  Purpose:
--    Test-only access to the two parse entry points that Track 2 study Q3
--    moved out of the public API: Parse (a token vector) and Parse_String
--    (a raw command line, tokenized then parsed).  Production parses through
--    Parse_With_Options.
--
--  Design Notes:
--    Compiled by the TEST project only (libs/cli/tests/src), never shipped in
--    the library.  A child of Parser sees the private part of its parent, so
--    Parse forwards to it from the body.  Parse_String is defined here, not in
--    the library, because the library's Parser body (a sibling of Lexer)
--    cannot reach the lexer's private Tokenize.
--    Same convention as Aclida.CLI.Help.Test_Seam.
--
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)

with Aclida.UTF_8;

package Aclida.CLI.Parsing.Parser.Test_Seam
  with SPARK_Mode => Off
is

   --  Aclida.CLI.Parsing.Parser.Parse, same contract (the body forwards to the
   --  parent, whose private part this child's visible part cannot see).
   function Parse (Tokens : Tok.Token_Vector) return Parse_Result
   with
     Pre  => Tok.Length (Tokens) >= 1,
     Post => (if Is_Success (Parse'Result) then Parse'Result.Status = Parse_Success);

   --  Parse a raw command line: tokenize (Lexer.Test_Seam.Tokenize), then
   --  parse.  Same contract and behaviour as the former public Parse_String.
   function Parse_String (Input : Aclida.UTF_8.UTF_8_String) return Parse_Result
   with Pre => Input'Length <= 10_000;

end Aclida.CLI.Parsing.Parser.Test_Seam;
