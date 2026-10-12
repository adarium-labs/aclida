-------------------------------------------------------------------------------
--  Aclida_Docgen_Roff_Escape_Tests - Unit Tests for Aclida_Docgen.Roff_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Inputs are decoded UTF-8 model text (format-neutral, section 3.2):
--  non-ASCII scalars are carried as their UTF-8 byte sequences built from
--  Character'Val so this source stays ASCII.

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Roff_Escape;

package body Aclida_Docgen_Roff_Escape_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida_Docgen.Roff_Escape;

   --  U+00E9 LATIN SMALL LETTER E WITH ACUTE: C3 A9.
   E_ACUTE : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   --  U+4E2D CJK UNIFIED IDEOGRAPH-4E2D: E4 B8 AD.
   CJK : constant String := Character'Val (16#E4#) & Character'Val (16#B8#) & Character'Val (16#AD#);

   --  U+6587 CJK UNIFIED IDEOGRAPH-6587: E6 96 87.
   CJK_2 : constant String := Character'Val (16#E6#) & Character'Val (16#96#) & Character'Val (16#87#);

   --  U+1F600 GRINNING FACE: F0 9F 98 80.
   GRINNING : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);

   --  U+1D11E MUSICAL SYMBOL G CLEF: F0 9D 84 9E.
   G_CLEF : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9D#) & Character'Val (16#84#) & Character'Val (16#9E#);

   ---------------------------------------------------------------------------
   --  Test case group: Protect_Output_Line — ASCII, backslash, hyphen
   ---------------------------------------------------------------------------

   type Protect_Ascii_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Protect_Ascii_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Protect_Ascii_Test_Case);

   --  @relation(FUNC-MAN-013)
   procedure Test_Protect_Printable_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Protect_Backslash_Doubled (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Protect_Hyphen_Universal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013) @relation(REQ-MAN-012)
   procedure Test_Protect_Inline_Has_No_Line_Start_Guard (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Protect_No_Re_Scan (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Protect_Ascii_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Protect_Output_Line: ASCII, backslash, hyphen");
   end Name;

   overriding
   procedure Register_Tests (T : in out Protect_Ascii_Test_Case) is
   begin
      Register_Routine
        (T, Test_Protect_Printable_Pass_Through'Access, "Plain printables and HT/LF pass through unchanged");
      Register_Routine
        (T, Test_Protect_Backslash_Doubled'Access, "Every literal backslash becomes \\ (FUNC-MAN-013 spelling)");
      Register_Routine (T, Test_Protect_Hyphen_Universal'Access, "Every hyphen-minus becomes \\- (universal rule)");
      Register_Routine (T, Test_Protect_No_Re_Scan'Access, "Inserted escapes are never re-scanned (exactly-once)");
      Register_Routine
        (T,
         Test_Protect_Inline_Has_No_Line_Start_Guard'Access,
         "Protect_Inline translates like Protect_Output_Line without the line-start guard");
   end Register_Tests;

   procedure Test_Protect_Printable_Pass_Through (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Protect_Output_Line ("hello world 123") = "hello world 123", "plain printable text is untouched");
      Assert (Protect_Output_Line ("") = "", "the empty line protects to the empty line");
      Assert
        (Protect_Output_Line ("col" & ASCII.HT & "umn") = "col" & ASCII.HT & "umn",
         "HT is a structural byte and passes through");
      Assert (Protect_Output_Line ("a.b,c!") = "a.b,c!", "punctuation other than -/\\ is literal");
   end Test_Protect_Printable_Pass_Through;

   procedure Test_Protect_Backslash_Doubled (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Protect_Output_Line ("a\b") = "a\\b", "a literal backslash becomes the escaped-literal two-backslash form");
      Assert (Protect_Output_Line ("\") = "\\", "a lone backslash becomes two");
      Assert (Protect_Output_Line ("a\\b") = "a\\\\b", "each source backslash is doubled exactly once");
   end Test_Protect_Backslash_Doubled;

   procedure Test_Protect_Hyphen_Universal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Protect_Output_Line ("-v") = "\-v", "a leading hyphen is escaped");
      Assert (Protect_Output_Line ("a-b") = "a\-b", "a mid-line hyphen is escaped");
      Assert
        (Protect_Output_Line ("--verbose, -v") = "\-\-verbose, \-v", "option heads get the same universal treatment");
      Assert (Protect_Output_Line ("") = "", "the empty line stays empty");
   end Test_Protect_Hyphen_Universal;

   procedure Test_Protect_Inline_Has_No_Line_Start_Guard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Protect_Inline (".x") = ".x", "a leading period is not guarded inside an assembled line");
      Assert (Protect_Output_Line (".x") = "\&.x", "the line form guards it");
      Assert (Protect_Inline ("a-b\c") = "a\-b\\c", "the byte translation is the same");
      Assert (Protect_Inline ("") = "", "the empty text stays empty");
   end Test_Protect_Inline_Has_No_Line_Start_Guard;

   procedure Test_Protect_No_Re_Scan (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      --  Model text never carries roff escapes (decode-to-UTF-8 core), but
      --  the pass must not mistake a literal backslash-bracket sequence for
      --  its own output: the source backslash is doubled, nothing more.
      Assert
        (Protect_Output_Line ("\[u00e9]") = "\\[u00e9]", "a literal backslash-bracket sequence is not re-interpreted");
      Assert
        (Protect_Output_Line ("x-\[u00e9]") = "x\-\\[u00e9]",
         "hyphen and backslash rules compose without re-scanning the inserted escape");
   end Test_Protect_No_Re_Scan;

   ---------------------------------------------------------------------------
   --  Test case group: Protect_Output_Line — Unicode/control transliteration
   ---------------------------------------------------------------------------

   type Protect_Unicode_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Protect_Unicode_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Protect_Unicode_Test_Case);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Control_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Bmp_Zero_Padded (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   --  @relation(REQ-MAN-004)
   procedure Test_Protect_Astral_Minimal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-014)
   procedure Test_Protect_Result_Is_Pure_Ascii (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Protect_Unicode_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Protect_Output_Line: UTF-8 -> \[uXXXX] (no loss)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Protect_Unicode_Test_Case) is
   begin
      Register_Routine (T, Test_Protect_Control_Escaped'Access, "0x7F and other C0 controls become \[uXXXX] (4-digit)");
      Register_Routine
        (T, Test_Protect_Bmp_Zero_Padded'Access, "Non-ASCII BMP scalars become \[uXXXX] zero-padded to four digits");
      Register_Routine
        (T, Test_Protect_Astral_Minimal'Access, "Astral scalars become \[uXXXXX] with minimal-width hex");
      Register_Routine (T, Test_Protect_Result_Is_Pure_Ascii'Access, "The Post: every protected line is pure ASCII");
   end Register_Tests;

   procedure Test_Protect_Control_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Protect_Output_Line ("a" & Character'Val (16#07#) & "b") = "a\[u0007]b", "BEL survives visibly as \[u0007]");
      Assert (Protect_Output_Line ([1 => Character'Val (16#1B#)]) = "\[u001b]", "ESC survives visibly as \[u001b]");
      Assert (Protect_Output_Line ([1 => Character'Val (16#7F#)]) = "\[u007f]", "DEL survives visibly as \[u007f]");
   end Test_Protect_Control_Escaped;

   procedure Test_Protect_Bmp_Zero_Padded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Protect_Output_Line ("caf" & E_ACUTE) = "caf\[u00e9]", "U+00E9 renders as \[u00e9] (the pinned golden form)");
      Assert (Protect_Output_Line (CJK & CJK_2) = "\[u4e2d]\[u6587]", "each BMP scalar renders one \[uXXXX]");
      Assert
        (Protect_Output_Line ([1 => Character'Val (16#C2#)] & [1 => Character'Val (16#80#)]) = "\[u0080]",
         "U+0080 renders as \[u0080] (4-digit zero-pad)");
   end Test_Protect_Bmp_Zero_Padded;

   procedure Test_Protect_Astral_Minimal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Protect_Output_Line (GRINNING) = "\[u1f600]", "U+1F600 renders as \[u1f600] (minimal-width)");
      Assert
        (Protect_Output_Line (GRINNING & "x") = "\[u1f600]x",
         "the astral scalar consumes exactly its four bytes; trailing text survives");
      Assert (Protect_Output_Line (G_CLEF) = "\[u1d11e]", "U+1D11E renders as \[u1d11e]");
   end Test_Protect_Astral_Minimal;

   procedure Test_Protect_Result_Is_Pure_Ascii (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Is_Pure_ASCII (Protect_Output_Line ("caf" & E_ACUTE & " " & GRINNING)),
         "the protected output of mixed UTF-8 text is pure ASCII (Post)");
      Assert
        (Is_Pure_ASCII (Protect_Output_Line ([1 => Character'Val (16#7F#)])), "a protected control byte is pure ASCII");
   end Test_Protect_Result_Is_Pure_Ascii;

   ---------------------------------------------------------------------------
   --  Test case group: Guard_Line_Start + composed order
   ---------------------------------------------------------------------------

   type Guard_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Guard_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Guard_Test_Case);

   --  @relation(FUNC-MAN-013)
   procedure Test_Guard_Dot_And_Quote_Starts (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Guard_Skips_Non_Control_Starts (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-013)
   procedure Test_Composed_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Guard_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Guard_Line_Start and the composed escape order");
   end Name;

   overriding
   procedure Register_Tests (T : in out Guard_Test_Case) is
   begin
      Register_Routine
        (T, Test_Guard_Dot_And_Quote_Starts'Access, "Lines starting with '.' or ''' are prefixed with \\&");
      Register_Routine (T, Test_Guard_Skips_Non_Control_Starts'Access, "Other line starts are untouched by the guard");
      Register_Routine (T, Test_Composed_Order'Access, "The byte translation runs first; the guard runs last");
   end Register_Tests;

   procedure Test_Guard_Dot_And_Quote_Starts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Guard_Line_Start (".foo") = "\&.foo", "a leading period is guarded");
      Assert (Guard_Line_Start ("'single") = "\&'single", "a leading quote is guarded");
      Assert (Guard_Line_Start (".") = "\&.", "a lone period line is guarded");
   end Test_Guard_Dot_And_Quote_Starts;

   procedure Test_Guard_Skips_Non_Control_Starts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Guard_Line_Start ("hello") = "hello", "a letter start needs no guard");
      Assert (Guard_Line_Start ("-flag") = "-flag", "a hyphen start is not a groff control char");
      Assert (Guard_Line_Start ("") = "", "empty lines are returned as-is");
      Assert
        (Guard_Line_Start ("\\[u00e9]") = "\\[u00e9]",
         "a protected-escape start begins with backslash, not a control char");
   end Test_Guard_Skips_Non_Control_Starts;

   procedure Test_Composed_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Protect_Output_Line (".foo") = "\&.foo", "Protect_Output_Line applies the line-start guard");
      Assert (Protect_Output_Line ("'single") = "\&'single", "the quote guard too");
      Assert
        (Protect_Output_Line (".-hyphen after dot") = "\&.\-hyphen after dot",
         "escape-then-guard order: the guard sees the translated line");
      Assert (Protect_Output_Line ("-a -b") = "\-a \-b", "a line starting '-' is escaped but not dot/quote-guarded");
   end Test_Composed_Order;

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
      Register_Routine
        (T, Test_Pure_ASCII_Accept_Printables_LF_HT'Access, "Printables, LF and HT are pure (empty text too)");
      Register_Routine
        (T, Test_Pure_ASCII_Rejects_Controls_And_High_Bytes'Access, "Other control bytes and high bytes are impure");
   end Register_Tests;

   procedure Test_Pure_ASCII_Accept_Printables_LF_HT (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Is_Pure_ASCII (""), "the empty string is pure");
      Assert (Is_Pure_ASCII (".TH X 1"), "roff control lines are pure");
      Assert (Is_Pure_ASCII ("text" & ASCII.LF & "more"), "LF is accepted");
      Assert (Is_Pure_ASCII ("col" & ASCII.HT & "umn"), "HT is accepted");
      Assert (Is_Pure_ASCII ("\[u00e9] \[u1f600] \- \\"), "protected escapes are pure ASCII by construction");
   end Test_Pure_ASCII_Accept_Printables_LF_HT;

   procedure Test_Pure_ASCII_Rejects_Controls_And_High_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (not Is_Pure_ASCII ("a" & Character'Val (16#07#) & "b"), "any 0x00..0x1F byte other than LF/HT is impure");
      Assert (not Is_Pure_ASCII ([1 => Character'Val (16#7F#)]), "DEL (0x7F) is impure");
      Assert
        (not Is_Pure_ASCII ([1 => Character'Val (16#E9#)]),
         "a Latin-1 high byte is impure — escapes only, REQ-MAN-004");
      Assert (not Is_Pure_ASCII (E_ACUTE), "raw UTF-8 bytes are impure — the tool emits \[uXXXX]");
   end Test_Pure_ASCII_Rejects_Controls_And_High_Bytes;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Protect_Ascii_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Protect_Unicode_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Guard_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Purity_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Roff_Escape_Tests;
