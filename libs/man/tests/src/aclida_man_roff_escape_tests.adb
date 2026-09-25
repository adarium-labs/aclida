-------------------------------------------------------------------------------
--  Aclida_Man_Roff_Escape_Tests - Unit Tests for Aclida_Man.Roff_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Ada string literals below carry the JSON escape TEXT byte-for-byte:
--  in Ada a backslash is an ordinary character, so "\uD83D\uDE00" is
--  literally the eight-byte sequence the dump would carry (REQ-IRJSON-009
--  lowercase-\uXXXX policy).  Expected model text is likewise literal.

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Man.Roff_Escape;

package body Aclida_Man_Roff_Escape_Tests is

   use AUnit.Test_Cases.Registration;

   --  Named characters for escape inputs (no string-literal glyph doubling).
   chr_backslash : constant Character := Character'Val (16#5C#);
   chr_dquote : constant Character := Character'Val (16#22#);

   ---------------------------------------------------------------------------
   --  Test case group: Protect_String — short escapes and pass-throughs
   ---------------------------------------------------------------------------

   type Protect_Basics_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Protect_Basics_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Protect_Basics_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Protect_Printable_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Protect_Short_Escapes_To_Structural_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-013)
   procedure Test_Protect_Escaped_Literal_Backslash (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Protect_Printable_Unicode_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Protect_Basics_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Protect_String: short escapes and pass-throughs");
   end Name;

   overriding
   procedure Register_Tests (T : in out Protect_Basics_Test_Case) is
   begin
      Register_Routine (T, Test_Protect_Printable_Pass_Through'Access,
                        "Raw printable bytes pass through unchanged");
      Register_Routine (T, Test_Protect_Short_Escapes_To_Structural_Bytes'Access,
                        "Short escapes -> LF/HT; CR normalised to LF");
      Register_Routine (T, Test_Protect_Escaped_Literal_Backslash'Access,
                        "JSON \\ -> the escaped-literal form \\ (FUNC-MAN-013 spelling)");
      Register_Routine (T, Test_Protect_Printable_Unicode_Pass_Through'Access,
                        "\u0041 (A) and \u0020 (space) survive as the literal characters");
   end Register_Tests;

   procedure Test_Protect_Printable_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("hello world 123") = "hello world 123",
              "plain printable text is untouched by the reader pass");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("") = "",
              "the empty raw string protects to the empty string");
   end Test_Protect_Printable_Pass_Through;

   procedure Test_Protect_Short_Escapes_To_Structural_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\tb") = "a" & ASCII.HT & "b",
              "\t becomes the HT byte");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\nb") = "a" & ASCII.LF & "b",
              "\n becomes the LF byte");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\fb") = "a" & ASCII.LF & "b",
              "\f becomes the LF byte (paragraph-level structural break)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\rb") = "a" & ASCII.LF & "b",
              "lone \r normalises to LF");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\r\nb") = "a" & ASCII.LF & "b",
              "CRLF normalises to ONE LF (line-ending normalisation, not content change)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\bb") = "a" & ASCII.LF & "b",
              "\b is a structural short escape (section-3.3 table: short escapes -> LF/HT bytes)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\fb") = "a" & ASCII.LF & "b",
              "\f is a structural short escape (LF byte feeding the paragraph model)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\u0009b") = "a" & ASCII.HT & "b",
              "\u0009 is parsed as the equivalent short escape (HT)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\u000ab") = "a" & ASCII.LF & "b",
              "\u000a is parsed as the equivalent short escape (LF)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\u000db") = "a" & ASCII.LF & "b",
              "\u000d is parsed as the equivalent short escape (CR -> LF)");
   end Test_Protect_Short_Escapes_To_Structural_Bytes;

   procedure Test_Protect_Escaped_Literal_Backslash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\\b") = "a\\b",
              "JSON escaped backslash becomes the escaped-literal two-backslash form"
                & " (never a bare one)");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\/b") = "a/b",
              "JSON slash-escape decodes to the literal slash character"
                & " (which needs no protection)");
      declare
         --  Character-literal construction avoids string-literal glyph
         --  gymnastics: the raw JSON escape is backslash + double-quote.
         Raw_Quote_Escape : constant String := [1 => chr_backslash] & [1 => chr_dquote];
         Quote_Char       : constant String := [1 => '"'];
      begin
         Assert (Aclida_Man.Roff_Escape.Protect_String (Raw_Quote_Escape) = Quote_Char,
                 "JSON quote-escape decodes to the literal quote character");
      end;
   end Test_Protect_Escaped_Literal_Backslash;

   procedure Test_Protect_Printable_Unicode_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u0041") = "A",
              "\u0041 is the printable A: literal pass-through");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u0020") = " ",
              "\u0020 is the printable space: literal pass-through");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u007e") = "~",
              "\u007e is the printable tilde: literal pass-through (range edge)");
   end Test_Protect_Printable_Unicode_Pass_Through;

   ---------------------------------------------------------------------------
   --  Test case group: Protect_String — Unicode transliteration (§3.3)
   ---------------------------------------------------------------------------

   type Protect_Unicode_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Protect_Unicode_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Protect_Unicode_Test_Case);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Non_Printable_Control_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Non_Ascii_Bmp_Transliterated (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Surrogate_Pair_Folds (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-014)
   procedure Test_Protect_Pinned_Golden_Sentence (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Protect_Unicode_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Protect_String: Unicode transliteration (no decode, no loss)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Protect_Unicode_Test_Case) is
   begin
      Register_Routine (T, Test_Protect_Non_Printable_Control_Escaped'Access,
                        "\uXXXX < 0x20 and \u007F become \[uXXXX] (visible, lossless)");
      Register_Routine (T, Test_Protect_Non_Ascii_Bmp_Transliterated'Access,
                        "\u00e9 becomes \[u00e9] with digits preserved");
      Register_Routine (T, Test_Protect_Surrogate_Pair_Folds'Access,
                        "\uD83D\uDE00 folds to one \[u1f600] (six lowercase hex digits)");
      Register_Routine (T, Test_Protect_Pinned_Golden_Sentence'Access,
                        "The pinned golden sentence: one escape in, one escape out");
   end Register_Tests;

   procedure Test_Protect_Non_Printable_Control_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("a\u0007b") = "a\[u0007]b",
              "BEL survives visibly as \[u0007] (not dropped, not replaced by '?')");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u001b") = "\[u001b]",
              "ESC survives visibly as \[u001b]");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u007f") = "\[u007f]",
              "DEL (U+007F) survives visibly as \[u007f]");
   end Test_Protect_Non_Printable_Control_Escaped;

   procedure Test_Protect_Non_Ascii_Bmp_Transliterated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("caf\u00e9") = "caf\[u00e9]",
              "BMP escape transliterates directly: \[u00e9], digits carried over");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\u4e2d\u6587") = "\[u4e2d]\[u6587]",
              "CJK code points transliterate one escape per source escape");
   end Test_Protect_Non_Ascii_Bmp_Transliterated;

   procedure Test_Protect_Surrogate_Pair_Folds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\uD83D\uDE00") = "\[u1f600]",
              "U+1F600 folds by integer math on the hex digits to one \[u1f600]");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\uD83D\uDE00x") = "\[u1f600]x",
              "the fold consumes exactly the pair; trailing text survives");
      Assert (Aclida_Man.Roff_Escape.Protect_String ("\uD834\uDD1E") = "\[u1d11e]",
              "U+1D11E (musical G clef) folds to five lowercase hex digits");
   end Test_Protect_Surrogate_Pair_Folds;

   procedure Test_Protect_Pinned_Golden_Sentence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Roff_Escape.Protect_String ("caf\u00e9 \ud83d\ude00")
                = "caf\[u00e9] \[u1f600]",
              "Golden consequence (tech spec section 3.3): one escape in, one escape out,"
              & " no decode in between");
   end Test_Protect_Pinned_Golden_Sentence;

   ---------------------------------------------------------------------------
   --  Test case group: Has_Well_Formed_Escapes (reader gate predicate)
   ---------------------------------------------------------------------------

   type Wellformed_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Wellformed_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Wellformed_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Wellformed_Accepts_Known_Inventory (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Wellformed_Rejects_Bad_Hex (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Wellformed_Rejects_Lone_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Wellformed_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Has_Well_Formed_Escapes: strict escape inventory gate");
   end Name;

   overriding
   procedure Register_Tests (T : in out Wellformed_Test_Case) is
   begin
      Register_Routine (T, Test_Wellformed_Accepts_Known_Inventory'Access,
                        "Every documented escape form is well-formed on all four backends' inputs");
      Register_Routine (T, Test_Wellformed_Rejects_Bad_Hex'Access,
                        "Unknown escapes and non-lowercase hex are rejected");
      Register_Routine (T, Test_Wellformed_Rejects_Lone_Surrogates'Access,
                        "Lone high and leading low surrogates are rejected");
   end Register_Tests;

   procedure Test_Wellformed_Accepts_Known_Inventory (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Has_Well_Formed_Escapes (""), "the empty raw string is well-formed");
      Assert (Has_Well_Formed_Escapes ("plain text 123"), "plain printables are well-formed");
      Assert (Has_Well_Formed_Escapes
                ("a\b\f\t\n\r\""" & "\/\\b"), "all short escapes are accepted");
      Assert (Has_Well_Formed_Escapes ("\u00e9 \u4e2d \u0007 \u007f"), "BMP + control \u accepted");
      Assert (Has_Well_Formed_Escapes ("\uD83D\uDE00"), "a complete surrogate pair is accepted");
      Assert (Has_Well_Formed_Escapes ("\uD83D\uDE00\uD83D\uDE00"), "adjacent pairs are accepted");
   end Test_Wellformed_Accepts_Known_Inventory;

   procedure Test_Wellformed_Rejects_Bad_Hex (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (not Has_Well_Formed_Escapes ("\u00E9"),
              "uppercase hex digits violate the producer's lowercase-\uXXXX policy");
      Assert (not Has_Well_Formed_Escapes ("\u00G9"), "non-hex digits are rejected");
      Assert (not Has_Well_Formed_Escapes ("\u00e"), "incomplete hex (3 digits) is rejected");
      Assert (not Has_Well_Formed_Escapes ("\u"), "a bare \u is rejected");
      Assert (not Has_Well_Formed_Escapes ("\q"), "unknown escapes are rejected");
      Assert (not Has_Well_Formed_Escapes ("trailing\"), "an escape cut at end-of-input is rejected");
   end Test_Wellformed_Rejects_Bad_Hex;

   procedure Test_Wellformed_Rejects_Lone_Surrogates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (not Has_Well_Formed_Escapes ("a\uD83Db"),
              "a high surrogate with no following low surrogate is rejected");
      Assert (not Has_Well_Formed_Escapes ("\uD83D\u0065"),
              "a high surrogate followed by a non-surrogate escape is rejected");
      Assert (not Has_Well_Formed_Escapes ("\uDE00"),
              "a leading low surrogate is rejected");
      Assert (not Has_Well_Formed_Escapes ("\uDC00\uD83D"),
              "a low surrogate before a high surrogate is rejected (order matters)");
   end Test_Wellformed_Rejects_Lone_Surrogates;

   ---------------------------------------------------------------------------
   --  Test case group: Escape_Line (render side, §3.4)
   ---------------------------------------------------------------------------

   type Escape_Line_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Escape_Line_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Escape_Line_Test_Case);

   --  @relation(FUNC-MAN-013)
   procedure Test_Escape_Line_Hyphens (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Escape_Line_Leaves_Backslashes_Alone (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Escape_Line_Not_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Escape_Line_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Escape_Line: universal hyphen rule");
   end Name;

   overriding
   procedure Register_Tests (T : in out Escape_Line_Test_Case) is
   begin
      Register_Routine (T, Test_Escape_Line_Hyphens'Access,
                        "EVERY hyphen-minus becomes \- (tokens and prose alike)");
      Register_Routine (T, Test_Escape_Line_Leaves_Backslashes_Alone'Access,
                        "Backslashes pass through untouched (composition safety)");
      Register_Routine (T, Test_Escape_Line_Not_Idempotent'Access,
                        "A second application is NOT an identity (never re-applied)");
   end Register_Tests;

   procedure Test_Escape_Line_Hyphens (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Escape_Line ("-v") = "\-v", "a leading hyphen is escaped");
      Assert (Escape_Line ("a-b") = "a\-b", "a mid-line hyphen is escaped");
      Assert (Escape_Line ("--verbose, -v") = "\-\-verbose, \-v",
              "option heads match the workbench token convention");
      Assert (Escape_Line (".BR showcase_app-install (1)") = ".BR showcase_app\-install (1)",
              "cross-reference tokens get the same per-line treatment");
      Assert (Escape_Line ("") = "", "the empty line escapes to the empty line");
      Assert (Escape_Line ("no changes") = "no changes", "text without hyphens is unchanged");
   end Test_Escape_Line_Hyphens;

   procedure Test_Escape_Line_Leaves_Backslashes_Alone (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Escape_Line ("a\\b") = "a\\b",
              "protected literal backslashes are never re-parsed or altered");
      Assert (Escape_Line ("\[u00e9]clair") = "\[u00e9]clair",
              "protected unicode escape heads pass through untouched");
      Assert (Escape_Line ("\[u00e9]-flag") = "\[u00e9]\-flag",
              "hyphens around protected heads ARE escaped (per-line rule applies)");
   end Test_Escape_Line_Leaves_Backslashes_Alone;

   procedure Test_Escape_Line_Not_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
      Once  : constant String := Escape_Line ("a-b");
      Twice : constant String := Escape_Line (Once);
   begin
      Assert (Once = "a\-b", "single application inserts exactly one backslash");
      Assert (Twice /= Once, "re-applying Escape_Line would double the escaping (never done)");
   end Test_Escape_Line_Not_Idempotent;

   ---------------------------------------------------------------------------
   --  Test case group: Guard_Line_Start
   ---------------------------------------------------------------------------

   type Guard_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Guard_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Guard_Test_Case);

   --  @relation(FUNC-MAN-013)
   procedure Test_Guard_Protects_Dot_And_Quote_Starts (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Guard_Skips_Non_Control_Starts (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Guard_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Guard_Line_Start: dot/quote line-start guard");
   end Name;

   overriding
   procedure Register_Tests (T : in out Guard_Test_Case) is
   begin
      Register_Routine (T, Test_Guard_Protects_Dot_And_Quote_Starts'Access,
                        "Lines starting with . or ' are prefixed with \&");
      Register_Routine (T, Test_Guard_Skips_Non_Control_Starts'Access,
                        "Other line starts (letters, backslash escapes, empty) are untouched");
   end Register_Tests;

   procedure Test_Guard_Protects_Dot_And_Quote_Starts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Guard_Line_Start (".foo") = "\&.foo", "a leading period is guarded");
      Assert (Guard_Line_Start ("'single") = "\&'single", "a leading quote is guarded");
      Assert (Guard_Line_Start (".") = "\&.", "a lone period line is guarded");
   end Test_Guard_Protects_Dot_And_Quote_Starts;

   procedure Test_Guard_Skips_Non_Control_Starts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Guard_Line_Start ("hello") = "hello", "a letter start needs no guard");
      Assert (Guard_Line_Start ("\[u00e9]clair") = "\[u00e9]clair",
              "a protected-escape start is a backslash (escape, not control): no guard");
      Assert (Guard_Line_Start ("-flag") = "-flag", "a hyphen start is (per-line) not guarded here");
      Assert (Guard_Line_Start ("") = "", "empty lines are returned as-is");
   end Test_Guard_Skips_Non_Control_Starts;

   ---------------------------------------------------------------------------
   --  Test case group: Is_Pure_ASCII (REQ-MAN-004 byte contract)
   ---------------------------------------------------------------------------

   type Purity_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Purity_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Purity_Test_Case);

   --  @relation(REQ-MAN-004)
   procedure Test_Pure_ASCII_Accept_Printables_LF_HT (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-004)
   procedure Test_Pure_ASCII_Rejects_Controls_And_High_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Purity_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Is_Pure_ASCII: the REQ-MAN-004 byte contract");
   end Name;

   overriding
   procedure Register_Tests (T : in out Purity_Test_Case) is
   begin
      Register_Routine (T, Test_Pure_ASCII_Accept_Printables_LF_HT'Access,
                        "Printables, LF and HT are pure (empty text too)");
      Register_Routine (T, Test_Pure_ASCII_Rejects_Controls_And_High_Bytes'Access,
                        "Other control bytes and high bytes are impure");
   end Register_Tests;

   procedure Test_Pure_ASCII_Accept_Printables_LF_HT (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (Is_Pure_ASCII (""), "the empty string is pure");
      Assert (Is_Pure_ASCII (".TH X 1"), "roff control lines are pure");
      Assert (Is_Pure_ASCII ("text" & ASCII.LF & "more"), "LF is accepted");
      Assert (Is_Pure_ASCII ("col" & ASCII.HT & "umn"), "HT is accepted");
      Assert (Is_Pure_ASCII ("\[u00e9] \[u1f600] \- \\"),
              "protected escapes are pure ASCII by construction");
   end Test_Pure_ASCII_Accept_Printables_LF_HT;

   procedure Test_Pure_ASCII_Rejects_Controls_And_High_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Aclida_Man.Roff_Escape;
   begin
      Assert (not Is_Pure_ASCII ("a" & [1 => Character'Val (16#07#)] & "b"),
              "any 0x00..0x1F byte other than LF/HT is impure");
      Assert (not Is_Pure_ASCII ([1 => Character'Val (16#7F#)]),
              "DEL (0x7F) is impure");
      Assert (not Is_Pure_ASCII ([1 => Character'Val (16#E9#)]),
              "a Latin-1 high byte (raw 'e-acute') is impure — escapes only, REQ-MAN-004");
      Assert (not Is_Pure_ASCII ([1 => Character'Val (16#C3#)] & [1 => Character'Val (16#A9#)]),
              "raw UTF-8 bytes are impure — the tool emits \[uXXXX] instead");
   end Test_Pure_ASCII_Rejects_Controls_And_High_Bytes;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Protect_Basics_Test_Case);
      Result.Add_Test (new Protect_Unicode_Test_Case);
      Result.Add_Test (new Wellformed_Test_Case);
      Result.Add_Test (new Escape_Line_Test_Case);
      Result.Add_Test (new Guard_Test_Case);
      Result.Add_Test (new Purity_Test_Case);
      return Result;
   end Suite;

end Aclida_Man_Roff_Escape_Tests;
