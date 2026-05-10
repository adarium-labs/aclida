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

end Aclida.CLI.Parsing;
