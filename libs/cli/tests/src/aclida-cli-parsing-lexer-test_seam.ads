-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing.Lexer.Test_Seam - String tokenization entry points
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Parsing.Lexer.Test_Seam
--
--  Purpose:
--    Test-only access to the string tokenization entry points (Tokenize,
--    Tokenize_Args, Tokenize_Args_With_Options).  Track 2 study Q3 moved them
--    out of the public API into the private part of Aclida.CLI.Parsing.Lexer.
--    Production tokenizes argv through Tokenize_Args_Leveled.
--
--  Design Notes:
--    Compiled by the TEST project only (libs/cli/tests/src), never shipped in
--    the library.  A child of Lexer sees the private part of its parent; each
--    entry point forwards to the parent (its body), with the parent's contract.
--    Same convention as Aclida.CLI.Help.Test_Seam.
--
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;

package Aclida.CLI.Parsing.Lexer.Test_Seam
  with SPARK_Mode => Off
is

   --  Aclida.CLI.Parsing.Lexer.Tokenize, same contract.  The body forwards to
   --  the parent: a child's visible part does not see the parent's private
   --  part, so the declarations cannot be renamings.
   function Tokenize (Input : Aclida.UTF_8.UTF_8_String) return Tokenize_Result
   with
     Pre  => Input'Length <= 10_000,
     Post => (if Is_Success (Tokenize'Result) then Tok.Length (Tokenize'Result.Tokens) >= 1);

   --  Aclida.CLI.Parsing.Lexer.Tokenize_Args, same contract (forwarded).
   function Tokenize_Args (Args : Aclida.Containers.String_Vectors.Vector) return Tokenize_Result
   with Post => (if Is_Success (Tokenize_Args'Result) then Tok.Length (Tokenize_Args'Result.Tokens) >= 1);

   --  Aclida.CLI.Parsing.Lexer.Tokenize_Args_With_Options, same contract (forwarded).
   function Tokenize_Args_With_Options
     (Args : Aclida.Containers.String_Vectors.Vector; Option_Defs : Lexer_Option_Def_Array) return Tokenize_Result
   with
     Post =>
       (if Is_Success (Tokenize_Args_With_Options'Result)
        then Tok.Length (Tokenize_Args_With_Options'Result.Tokens) >= 1);

end Aclida.CLI.Parsing.Lexer.Test_Seam;
