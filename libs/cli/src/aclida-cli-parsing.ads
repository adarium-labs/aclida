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
--    2. Parser (Aclida.CLI.Parsing.Parser): Interprets the token sequence
--       according to the option definitions and produces the parse tree of
--       Aclida.CLI.Parsing.AST.
--
--  This separation of concerns allows for cleaner error handling, better
--  testability, and SPARK verification of each stage on its own (the
--  verification ladder of ADR-0003; libs/cli does not pass GNATprove yet,
--  KI-039).
--
--  See ADR-0007 for architectural rationale on lexer/parser separation.

with String_Types; use String_Types;

package Aclida.CLI.Parsing
  with SPARK_Mode
is

   --  This package is not Pure: it holds Parse_Diagnostic, whose Message and
   --  Token are String_Type (anystrings is not a pure unit).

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

   ---------------------------------------------------------------------------
   --  One parsing error channel (W1-RD)
   ---------------------------------------------------------------------------

   --  What a parse or lexer error is about.  Every literal has a producer:
   --  the lexer raises Error_Too_Many_Arguments on a capacity overflow; the
   --  parser raises it for its own capacity and collector overflows,
   --  Error_Unknown_Option, Error_Missing_Value and Error_Unexpected_Value.
   --  There is no "no error" literal: a diagnostic exists only when a result
   --  is in its error variant (ADR-0030 amendment, Track 2 W1-RD).
   --  @relation(FUNC-DIAG-001)
   type Parse_Error_Kind is
     (Error_Unknown_Option,     --  an option token that matches no definition
      Error_Missing_Value,      --  a value-taking option without a value
      Error_Too_Many_Arguments, --  token/node/collector capacity exceeded
      Error_Unexpected_Value);  --  an attached value on a value-less flag

   --  Maximum length, in characters, of the token a diagnostic quotes (the
   --  name without its dashes).  A longer token is cut like a FIXED-9 failure
   --  text: its prefix followed by TOKEN_TRUNCATION_MARKER, inside the bound
   --  (llr_8_parse.55, human decision 2026-11-13).
   MAX_DIAGNOSTIC_TOKEN_LENGTH : constant := 4_096;

   --  Appended to a quoted token cut at its bound.  The same text as the
   --  FIXED-9 marker of Aclida.CLI.Context.TRUNCATION_MARKER.
   TOKEN_TRUNCATION_MARKER : constant String := " [truncated]";

   --  The token as a diagnostic quotes it: the token itself when it fits
   --  MAX_DIAGNOSTIC_TOKEN_LENGTH, otherwise its longest prefix that fits
   --  with TOKEN_TRUNCATION_MARKER, so the result is exactly the bound long.
   --  Total: it never raises, and the bound is proved for every caller.
   --  @relation(FUNC-DIAG-001)
   function Bounded_Token (Token_Value : String_Type) return String_Type
   is (if Length (Token_Value) <= MAX_DIAGNOSTIC_TOKEN_LENGTH
       then Token_Value
       else
         Slice (Token_Value, 1, MAX_DIAGNOSTIC_TOKEN_LENGTH - TOKEN_TRUNCATION_MARKER'Length)
         & To_String_Type (TOKEN_TRUNCATION_MARKER))
   with
     Post =>
       Length (Bounded_Token'Result)
       = (if Length (Token_Value) <= MAX_DIAGNOSTIC_TOKEN_LENGTH
          then Length (Token_Value)
          else MAX_DIAGNOSTIC_TOKEN_LENGTH)
       and then (if Length (Token_Value) <= MAX_DIAGNOSTIC_TOKEN_LENGTH then Bounded_Token'Result = Token_Value);

   --  The option as the user typed it: "--name" for a long token, "-n" for a
   --  short one (Token_Value carries the name without its dashes).  The quoted
   --  name is Bounded_Token, so the result is at most two characters longer
   --  than MAX_DIAGNOSTIC_TOKEN_LENGTH.
   function Dashed (Token_Value : String_Type; Is_Long : Boolean) return String_Type
   is ((if Is_Long then To_String_Type ("--") else To_String_Type ("-")) & Bounded_Token (Token_Value))
   with Post => Length (Dashed'Result) <= MAX_DIAGNOSTIC_TOKEN_LENGTH + 2;

   --  The single shape a parsing failure is reported through: it cannot be
   --  built without a kind and a message, and it carries the faulty token
   --  (its text without dashes for an option, in full: only the quoted text
   --  in Message is bounded, by Bounded_Token), its argv location and the
   --  token index.  Message is the UNTRANSLATED default English text; the
   --  parser never consults the translation seam.  The text a user sees is
   --  Aclida.CLI.I18n.Parse_Messages.Localized_Message (Diagnostic), which
   --  translates Message from Kind, Token and Is_Long at render time.
   --  @relation(FUNC-DIAG-001)
   type Parse_Diagnostic is record
      Kind     : Parse_Error_Kind;
      Message  : String_Type;
      Token    : String_Type := Empty_String;
      Is_Long  : Boolean := False;
      Loc      : Source_Loc := No_Loc;
      Position : Natural := 0;
   end record;

end Aclida.CLI.Parsing;
