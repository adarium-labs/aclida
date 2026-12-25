-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Parse_Messages - Render-Time Text of Parser Diagnostics
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.I18n.Parse_Messages
--
--  Purpose: The user-facing text of a parser diagnostic.  The parser stores
--  the untranslated default English text in Parse_Diagnostic text (Get_Message) and
--  never consults the translation seam (it stays provable, SPARK); this
--  package translates that text where the diagnostic becomes output.
--
--  Responsibilities:
--    * Localized_Message — route the option diagnostics (missing value,
--      unexpected value, unknown option) through Call_Sites.Tr_Template with
--      the msgid, msgctxt and parameter of each published template.
--
--  Design Notes:
--    * The msgid literals live here, not in Call_Sites: the .pot extractor
--      skips the Call_Sites body, and the parser no longer carries them.
--    * The default passed to Tr_Template is the diagnostic's own Message, so
--      without a callback the rendered text is byte-identical.
--
--  SPARK Status:    SPARK_Mode Off (consults the Off-island seam through
--                   Call_Sites; no proof obligations).
--
--  Architecture:
--    - ADR-0027: Framework-Agnostic Translation Seam (primary)
--    - Human decision 2026-11-13 (T3-6a): parser diagnostics translated at
--      render time

with Aclida.CLI.Parsing;
with Aclida.UTF_8;

package Aclida.CLI.I18n.Parse_Messages
  with SPARK_Mode => Off
is

   --  The text a user sees for D.  Kind, Token and Is_Long select the
   --  template and its parameter (Parsing.Dashed); a kind with no published
   --  template (the capacity diagnostics) returns D.Message as is.
   --
   --  @param D A parse or lexer diagnostic
   --  @return The UTF-8 text the caller must render verbatim
   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-004)
   function Localized_Message (D : Aclida.CLI.Parsing.Parse_Diagnostic) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.I18n.Parse_Messages;
