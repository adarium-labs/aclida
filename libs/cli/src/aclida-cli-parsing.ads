-------------------------------------------------------------------------------
--  Aclida.CLI.Parsing - Command-Line Parsing Infrastructure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Root package for command-line parsing infrastructure.
--
--  @description
--  This package hierarchy provides lexical analysis (tokenization) and parsing
--  for command-line arguments. The design follows a two-phase approach:
--
--    1. Lexer (Aclida.CLI.Parsing.Lexer): Converts raw input strings into
--       a sequence of tokens representing options, flags, and arguments.
--
--    2. Parser (Aclida.CLI.Parsing.Parser - future): Interprets the token
--       sequence according to the command definition and produces structured
--       parse results.
--
--  This separation of concerns allows for cleaner error handling, better
--  testability, and SPARK formal verification at each stage.
--
--  See ADR-0007 for architectural rationale on lexer/parser separation.

package Aclida.CLI.Parsing
  with SPARK_Mode
is

   pragma Pure;

   --  Where a token comes from on the command line (ADR-0030): Arg is the
   --  index of its element in the argv vector given to the lexer (0 when
   --  unknown); First .. Last is a code-point range inside that element,
   --  0 .. 0 when the token is the whole element.  Diagnostics point at
   --  tokens through it.  @relation(FUNC-DIAG-001) @relation(FUNC-PARSE-027)
   type Source_Loc is record
      Arg   : Natural := 0;
      First : Natural := 0;
      Last  : Natural := 0;
   end record;

   No_Loc : constant Source_Loc := (others => <>);

end Aclida.CLI.Parsing;
