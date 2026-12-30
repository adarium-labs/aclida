-------------------------------------------------------------------------------
--  Aclida_Diagnostics_Rendering_Tests - Terminal rendering of diagnostics (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-DIAG-001) @relation(FUNC-DIAG-002) @relation(FUNC-DIAG-003)
--    @relation(FUNC-DIAG-004) @relation(FUNC-DIAG-006)

with Ada.Strings.Unbounded;
with Aclida_Parse_Support;
with Ada.Characters.Latin_1;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Diagnostics;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.I18n.Call_Sites;
with Termicap.Capabilities;
with Termicap.Color;

with Aclida_Test_Terminal;

package body Aclida_Diagnostics_Rendering_Tests is

   package Diag renames Aclida.CLI.Diagnostics;
   package Render renames Aclida.CLI.Diagnostics.Rendering;
   package Calls renames Aclida.CLI.I18n.Call_Sites;
   package Term renames Aclida_Test_Terminal;

   LF  : constant Character := Ada.Characters.Latin_1.LF;
   ESC : constant Character := Ada.Characters.Latin_1.ESC;

   --  U+2026 in UTF-8
   ELLIPSIS : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   function "+" (S : String) return String_Type renames To_String_Type;

   function Text (S : String) return Diag.Translated_Text
   is (Calls.App_Text (Aclida_Parse_Support.To_UTF (+S)));

   function Argv (Words : String) return Diag.String_List is
      Result : Diag.String_List;
      Start  : Positive := Words'First;
   begin
      for K in Words'Range loop
         if Words (K) = ' ' then
            Result.Append (Ada.Strings.Unbounded.To_String (+Words (Start .. K - 1)));
            Start := K + 1;
         end if;
      end loop;
      Result.Append (Ada.Strings.Unbounded.To_String (+Words (Start .. Words'Last)));
      return Result;
   end Argv;

   function Caps (Color : Termicap.Color.Color_Level) return Termicap.Capabilities.Terminal_Capabilities is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => False,
           TTY_Stderr => False,
           Color      => Color,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Caps;

   function Plain_Text (B : Term.Terminal_Buffer) return String
   is (To_UTF_8
         (String_Types.To_String_Type
            (Term.Render_To_String_Type
               (B, Caps (Termicap.Color.None), Term.Resolve_Background_Mode (B, Caps (Termicap.Color.None))))));

   function Color_Text (B : Term.Terminal_Buffer) return String
   is (To_UTF_8
         (String_Types.To_String_Type
            (Term.Render_To_String_Type
               (B,
                Caps (Termicap.Color.True_Color),
                Term.Resolve_Background_Mode (B, Caps (Termicap.Color.True_Color))))));

   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   --  The ADR-0030 example: a repeated option.
   function Repeat_Diagnostic return Diag.Diagnostic is
      D : Diag.Diagnostic := Diag.Error ("repeated-option", Text ("option '--section' cannot be used more than once"));
   begin
      Diag.Set_Argv (D, Argv ("aclida-doc --output-dir out --section 3 --section 5"));
      Diag.Add_Span (D, Diag.Token_Span (3, Diag.Secondary, Text ("first occurrence")));
      Diag.Add_Span (D, Diag.Token_Span (5, Diag.Primary, Text ("second occurrence")));
      Diag.Add_Help (D, Text ("remove one of them"));
      return D;
   end Repeat_Diagnostic;

   REPEAT_BLOCK : constant String :=
     "error: option '--section' cannot be used more than once"
     & LF
     & "  |"
     & LF
     & "  | aclida-doc --output-dir out --section 3 --section 5"
     & LF
     & "  |                             ---------   ^^^^^^^^^ second occurrence"
     & LF
     & "  |                             |"
     & LF
     & "  |                             first occurrence"
     & LF
     & "  = help: remove one of them"
     & LF;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Rendering_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Rendering_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Rendering_Test);

   overriding
   function Name (T : Rendering_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostics: terminal rendering (FUNC-DIAG-002..004)");
   end Name;

   --  FUNC-DIAG-003 AC1-3
   procedure Test_Quote_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Quote_Token's minimal POSIX quoting is stated by review-verified llr_15_diagnostics.3
      pragma Unreferenced (T);
      TAB : constant Character := Ada.Characters.Latin_1.HT;
   begin
      Assert_Text (Render.Quote_Token ("--port=8080"), "--port=8080", "safe token");
      Assert_Text (Render.Quote_Token ("a b"), "'a b'", "space");
      Assert_Text (Render.Quote_Token ("it's"), "'it'\''s'", "single quote");
      Assert_Text (Render.Quote_Token (""), "''", "empty");
      Assert_Text (Render.Quote_Token (("a" & TAB & "b")), "'a\x09b'", "control");
      Assert_Text (Render.Quote_Token ("$HOME"), "'$HOME'", "shell metacharacter");
   end Test_Quote_Token;

   --  FUNC-DIAG-002 AC1
   procedure Test_Repeat_Block (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the miette block layout is stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
   begin
      Assert_Text (Plain_Text (Render.Render (Repeat_Diagnostic)), REPEAT_BLOCK, "repeat block");
   end Test_Repeat_Block;

   --  FUNC-DIAG-002 AC2: the same characters with SGR sequences
   procedure Test_Repeat_Block_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: colour follows the sink, stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
      Red_Bold    : constant String := ESC & "[1;31m";
      Dim         : constant String := ESC & "[2m";
      Bold        : constant String := ESC & "[1m";
      Reset       : constant String := ESC & "[0m";
      --  The rejected token, in the message (FUNC-DIAG-002, clap styles)
      Yellow_Bold : constant String := ESC & "[1;33m";
      Expected    : constant String :=
        Red_Bold
        & "error"
        & Reset
        & Bold
        & ": option '"
        & Reset
        & Yellow_Bold
        & "--section"
        & Reset
        & Bold
        & "' cannot be used more than once"
        & Reset
        & LF
        & "  |"
        & LF
        & "  | aclida-doc --output-dir out --section 3 --section 5"
        & LF
        & "  |                             "
        & Dim
        & "---------"
        & Reset
        & "   "
        & Red_Bold
        & "^^^^^^^^^"
        & Reset
        & " "
        & Red_Bold
        & "second occurrence"
        & Reset
        & LF
        & "  |                             "
        & Dim
        & "|"
        & Reset
        & LF
        & "  |                             "
        & Dim
        & "first occurrence"
        & Reset
        & LF
        & "  = "
        & Bold
        & "help"
        & Reset
        & ": remove one of them"
        & LF;
   begin
      Assert_Text (Color_Text (Render.Render (Repeat_Diagnostic)), Expected, "colored repeat block");
      Assert_Text (Plain_Text (Render.Render (Repeat_Diagnostic)), REPEAT_BLOCK, "same characters without color");
   end Test_Repeat_Block_Color;

   --  FUNC-DIAG-002 (clap styles): the rejected value yellow, the allowed
   --  and suggested values green, a quoted name bold; the quotes plain
   procedure Test_Highlight_Roles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: highlight-role styling is stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
      Red_Bold    : constant String := ESC & "[1;31m";
      Dim         : constant String := ESC & "[2m";
      Bold        : constant String := ESC & "[1m";
      Reset       : constant String := ESC & "[0m";
      Yellow_Bold : constant String := ESC & "[1;33m";
      Green_Bold  : constant String := ESC & "[1;32m";
      Green       : constant String := ESC & "[32m";
      D           : Diag.Diagnostic :=
        Diag.Error ("invalid-value", Text ("value 'pdf' is not one of the allowed values: 'man', 'markdown'"));
   begin
      Diag.Set_Argv (D, Argv ("app --format pdf"));
      Diag.Add_Span (D, Diag.Token_Span (1, Diag.Secondary));
      Diag.Add_Span (D, Diag.Token_Span (2, Diag.Primary));
      Diag.Add_Highlight (D, Ada.Strings.Unbounded.To_String (+"man"), Diag.Highlight_Valid);
      Diag.Add_Highlight (D, Ada.Strings.Unbounded.To_String (+"markdown"), Diag.Highlight_Valid);
      Diag.Add_Help (D, Text ("a similar value exists: 'man'"));
      Diag.Add_Note (D, Text ("the option '--format' has a closed set of values"));
      Assert_Text
        (Color_Text (Render.Render (D)),
         Red_Bold
         & "error"
         & Reset
         & Bold
         & ": value '"
         & Reset
         & Yellow_Bold
         & "pdf"
         & Reset
         & Bold
         & "' is not one of the allowed values: '"
         & Reset
         & Green_Bold
         & "man"
         & Reset
         & Bold
         & "', '"
         & Reset
         & Green_Bold
         & "markdown"
         & Reset
         & Bold
         & "'"
         & Reset
         & LF
         & "  |"
         & LF
         & "  | app --format pdf"
         & LF
         & "  |     "
         & Dim
         & "--------"
         & Reset
         & " "
         & Red_Bold
         & "^^^"
         & Reset
         & LF
         & "  = "
         & Bold
         & "help"
         & Reset
         & ": a similar value exists: '"
         & Green
         & "man"
         & Reset
         & "'"
         & LF
         & "  = "
         & Bold
         & "note"
         & Reset
         & ": the option '"
         & Bold
         & "--format"
         & Reset
         & "' has a closed set of values"
         & LF,
         "highlight roles");
   end Test_Highlight_Roles;

   --  FUNC-DIAG-002 AC3: no span, no command line
   procedure Test_No_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: span-less block and help/note order are stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
      D : Diag.Diagnostic := Diag.Error ("invalid-env-value", Text ("value 'bogus' is not allowed"));
   begin
      Diag.Set_Argv (D, Argv ("app"));
      Diag.Add_Note (D, Text ("the value comes from environment variable 'APP_LEVEL'"));
      Diag.Add_Help (D, Text ("use one of: debug, info"));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: value 'bogus' is not allowed"
         & LF
         & "  = help: use one of: debug, info"
         & LF
         & "  = note: the value comes from environment variable 'APP_LEVEL'"
         & LF,
         "span-less block");
   end Test_No_Span;

   --  FUNC-DIAG-005: an insertion point after the command path
   procedure Test_Insertion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: insertion-span placement is stated by review-verified llr_15_diagnostics.5
      pragma Unreferenced (T);
      D : Diag.Diagnostic := Diag.Error ("missing-required-option", Text ("the option '--age' is required"));
   begin
      Diag.Set_Argv (D, Argv ("validation_app --port 80"));
      Diag.Add_Span (D, Diag.Insertion_Span (0, Diag.Primary, Text ("add '--age <n>' here")));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: the option '--age' is required"
         & LF
         & "  |"
         & LF
         & "  | validation_app --port 80"
         & LF
         & "  |               ^ add '--age <n>' here"
         & LF,
         "insertion block");
   end Test_Insertion;

   --  A character range inside one token (--port=abc: the value only)
   procedure Test_Range_In_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: in-token character-range marker is stated by review-verified llr_15_diagnostics.3
      pragma Unreferenced (T);
      D : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value 'abc' is not an integer"));
   begin
      Diag.Set_Argv (D, Argv ("app --port=abc"));
      Diag.Add_Span
        (D,
         (Kind      => Diag.Primary,
          Token     => 1,
          First     => 8,
          Last      => 10,
          Insertion => False,
          Label     => Text ("not an integer")));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: value 'abc' is not an integer"
         & LF
         & "  |"
         & LF
         & "  | app --port=abc"
         & LF
         & "  |            ^^^ not an integer"
         & LF,
         "range block");
   end Test_Range_In_Token;

   --  FUNC-DIAG-003 AC1: a span covers the quoted form
   procedure Test_Quoted_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: span over the quoted token form is stated by review-verified llr_15_diagnostics.3
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value 'a b' is not an integer"));
      Args : Diag.String_List := Argv ("app --count");
   begin
      Args.Append (Ada.Strings.Unbounded.To_String (+"a b"));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span (D, Diag.Token_Span (2));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: value 'a b' is not an integer"
         & LF
         & "  |"
         & LF
         & "  | app --count 'a b'"
         & LF
         & "  |             ^^^^^"
         & LF,
         "quoted span");
   end Test_Quoted_Span;

   --  Three labels: one inline, two hanging (rustc order)
   procedure Test_Three_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: inline and hanging label layout is stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
      D : Diag.Diagnostic := Diag.Error ("constraint-exclusive", Text ("options cannot be used together"));
   begin
      Diag.Set_Argv (D, Argv ("app --json --yaml --toml"));
      Diag.Add_Span (D, Diag.Token_Span (1, Diag.Secondary, Text ("first")));
      Diag.Add_Span (D, Diag.Token_Span (2, Diag.Secondary, Text ("second")));
      Diag.Add_Span (D, Diag.Token_Span (3, Diag.Primary, Text ("third")));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: options cannot be used together"
         & LF
         & "  |"
         & LF
         & "  | app --json --yaml --toml"
         & LF
         & "  |     ------ ------ ^^^^^^ third"
         & LF
         & "  |     |      |"
         & LF
         & "  |     |      second"
         & LF
         & "  |     |"
         & LF
         & "  |     first"
         & LF,
         "three labels");
   end Test_Three_Labels;

   --  FUNC-DIAG-004 AC1: gaps between far spans become an ellipsis
   procedure Test_Long_Line_Gaps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.4
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("repeated-option", Text ("option '--x' cannot be used more than once"));
      Args : Diag.String_List := Argv ("app --x 1");
   begin
      for K in 1 .. 20 loop
         Args.Append (Ada.Strings.Unbounded.To_String (+"--flag"));
      end loop;
      Args.Append (Ada.Strings.Unbounded.To_String (+"--x"));
      Args.Append (Ada.Strings.Unbounded.To_String (+"2"));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span (D, Diag.Token_Span (1, Diag.Secondary, Text ("first occurrence")));
      Diag.Add_Span (D, Diag.Token_Span (23, Diag.Primary, Text ("second occurrence")));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: option '--x' cannot be used more than once"
         & LF
         & "  |"
         & LF
         & "  | app --x 1 "
         & ELLIPSIS
         & " --flag --x 2"
         & LF
         & "  |     ---            ^^^ second occurrence"
         & LF
         & "  |     |"
         & LF
         & "  |     first occurrence"
         & LF,
         "elided gaps");
   end Test_Long_Line_Gaps;

   --  FUNC-DIAG-004 AC2-3: one long token, a window centred on the span
   procedure Test_Long_Token_Window (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.4
      pragma Unreferenced (T);
      D      : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value is too long"));
      Args   : Diag.String_List := Argv ("app --name");
      Long   : constant String := [1 .. 300 => 'a'];
      Lines  : Natural := 0;
      Widest : Natural := 0;
      Col    : Natural := 0;
   begin
      Args.Append (Ada.Strings.Unbounded.To_String (+Long));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span (D, Diag.Token_Span (1, Diag.Secondary, Text ("this option")));
      Diag.Add_Span
        (D, (Kind => Diag.Primary, Token => 2, First => 150, Last => 152, Insertion => False, Label => Diag.No_Text));
      declare
         Output : constant String := Plain_Text (Render.Render (D));
         Row    : constant String := "  | " & ELLIPSIS & [1 .. 74 => 'a'] & ELLIPSIS & LF;
         Note   : constant String := "  = note: this option: --name" & LF;
      begin
         --  Code-point width of every line (the ellipsis is 3 bytes)
         for K in Output'Range loop
            if Output (K) = LF then
               Lines := Lines + 1;
               Widest := Natural'Max (Widest, Col);
               Col := 0;
            elsif Character'Pos (Output (K)) < 16#80# or else Character'Pos (Output (K)) >= 16#C0# then
               Col := Col + 1;
            end if;
         end loop;
         Assert (Widest <= 80, "no line wider than 80 columns, got" & Widest'Image & LF & Output);
         Assert (Lines = 5, "message, gutter, line, markers, note; got" & Lines'Image & LF & Output);
         Assert (Ada.Strings.Fixed.Index (Output, Row) > 0, "window row with an ellipsis at each cut:" & LF & Output);
         Assert
           (Output'Length > Note'Length and then Output (Output'Last - Note'Length + 1 .. Output'Last) = Note,
            "the far secondary span becomes a note:" & LF & Output);
      end;
   end Test_Long_Token_Window;

   --  FUNC-DIAG-006: blocks separated by one empty line
   procedure Test_Render_All (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the one-empty-line block separator is stated by review-verified llr_15_diagnostics.2
      pragma Unreferenced (T);
      List : Diag.Diagnostic_List;
      A    : Diag.Diagnostic := Diag.Error ("a", Text ("first problem"));
      B    : constant Diag.Diagnostic := Diag.Warning ("b", Text ("second problem"));
   begin
      Diag.Add_Help (A, Text ("fix it"));
      Diag.Append (List, A);
      Diag.Append (List, B);
      Assert_Text
        (Plain_Text (Render.Render_All (List)),
         "error: first problem" & LF & "  = help: fix it" & LF & LF & "warning: second problem" & LF,
         "two blocks");
   end Test_Render_All;

   --  FUNC-DIAG-006: sort by primary token, span-less last, stable
   procedure Test_Sort_By_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.6
      pragma Unreferenced (T);
      List : Diag.Diagnostic_List;

      function Item (Code : String; Token : Natural) return Diag.Diagnostic is
         D : Diag.Diagnostic := Diag.Error (Code, Text (Code));
      begin
         if Token > 0 then
            Diag.Add_Span (D, Diag.Token_Span (Token));
         end if;
         return D;
      end Item;

      function Code_At (I : Positive) return String
      is (Diag.Code (Diag.Element (List, I)));
   begin
      Diag.Append (List, Item ("none-1", 0));
      Diag.Append (List, Item ("three", 3));
      Diag.Append (List, Item ("one", 1));
      Diag.Append (List, Item ("none-2", 0));
      Diag.Append (List, Item ("three-b", 3));
      Diag.Sort_By_Position (List);
      Assert
        (Code_At (1) = "one"
         and then Code_At (2) = "three"
         and then Code_At (3) = "three-b"
         and then Code_At (4) = "none-1"
         and then Code_At (5) = "none-2",
         "stable sort by position");
   end Test_Sort_By_Position;

   --  FUNC-DIAG-001 AC2: the value keeps msgid, context and parameters
   procedure Test_Translated_Text_Data (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.1
      pragma Unreferenced (T);
      M : constant Diag.Translated_Text :=
        Calls.Tr_Text
          (Msgid   => "unknown option '{0}'",
           Ctxt    => "error",
           Params  => [1 => Calls.To_Param ("--jsn")],
           Default => "unknown option '--jsn'");
   begin
      Assert (Aclida.CLI.I18n.Msgid (M) = "unknown option '{0}'", "msgid kept");
      Assert (Aclida.CLI.I18n.Msgctxt (M) = "error", "msgctxt kept");
      Assert (Aclida.CLI.I18n.Param_Count (M) = 1 and then Aclida.CLI.I18n.Param (M, 1) = "--jsn", "parameter kept");
      Assert (Aclida.CLI.I18n.Text (M) = "unknown option '--jsn'", "identity text");
   end Test_Translated_Text_Data;

   --  llr_15_diagnostics.14 / A89+A86: a character-range span inside a token
   --  that needs quoting (so the excerpt shows its quoted form) computes the
   --  span geometry in quoted columns, and an escaped quote occupies its full
   --  four-column image rather than one column of raw text.
   procedure Test_Quoted_Range_Span (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value 'a'b' is not valid"));
      Args : Diag.String_List := Argv ("app --name");
   begin
      Args.Append (Ada.Strings.Unbounded.To_String (+"a'b"));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span
        (D, (Kind => Diag.Primary, Token => 2, First => 2, Last => 2, Insertion => False, Label => Diag.No_Text));
      Assert_Text
        (Plain_Text (Render.Render (D)),
         "error: value 'a'b' is not valid"
         & LF
         & "  |"
         & LF
         & "  | app --name 'a'\''b'"
         & LF
         & "  |              ^^^^"
         & LF,
         "quoted character-range span");
      --  A control character is escaped to its four-column `\xHH` image; the
      --  range over it must underline that whole image (A89).
      declare
         Ctl      : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value is not valid"));
         Ctl_Args : Diag.String_List := Argv ("app --name");
      begin
         Ctl_Args.Append (Ada.Strings.Unbounded.To_String (+("a" & Ada.Characters.Latin_1.HT & "b")));
         Diag.Set_Argv (Ctl, Ctl_Args);
         Diag.Add_Span
           (Ctl, (Kind => Diag.Primary, Token => 2, First => 2, Last => 2, Insertion => False, Label => Diag.No_Text));
         Assert_Text
           (Plain_Text (Render.Render (Ctl)),
            "error: value is not valid"
            & LF
            & "  |"
            & LF
            & "  | app --name 'a\x09b'"
            & LF
            & "  |              ^^^^"
            & LF,
            "quoted control-character range span");
      end;
   end Test_Quoted_Range_Span;

   --  llr_15_diagnostics.14 / A89+A91: a primary span wider than the window's
   --  inner region is clamped to it (the `elsif` partial-primary branch), so
   --  the carets cover exactly the visible columns and the line is cut at both
   --  ends.
   procedure Test_Window_Partial_Primary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value is too long"));
      Args : Diag.String_List := Argv ("app --name");
      Long : constant String := [1 .. 300 => 'a'];
   begin
      Args.Append (Ada.Strings.Unbounded.To_String (+Long));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span
        (D, (Kind => Diag.Primary, Token => 2, First => 1, Last => 300, Insertion => False, Label => Diag.No_Text));
      declare
         Output : constant String := Plain_Text (Render.Render (D));
      begin
         Assert (Ada.Strings.Fixed.Index (Output, ELLIPSIS) > 0, "the window must be cut:" & LF & Output);
         Assert (Ada.Strings.Fixed.Index (Output, "^") > 0, "the partial primary span must be marked:" & LF & Output);
      end;
   end Test_Window_Partial_Primary;

   --  llr_15_diagnostics.14 / A89+A91: a primary span centred near the end of a
   --  long line makes the computed window stop past the end of the line; it is
   --  clamped to the line, which drops the right cut, and the span is still
   --  marked inside the visible region.
   procedure Test_Window_Clamp_At_End (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      D    : Diag.Diagnostic := Diag.Error ("invalid-value", Text ("value is too long"));
      Args : Diag.String_List := Argv ("app --name");
      Long : constant String := [1 .. 300 => 'a'];
   begin
      Args.Append (Ada.Strings.Unbounded.To_String (+Long));
      Diag.Set_Argv (D, Args);
      Diag.Add_Span
        (D, (Kind => Diag.Primary, Token => 2, First => 280, Last => 300, Insertion => False, Label => Diag.No_Text));
      declare
         Output : constant String := Plain_Text (Render.Render (D));
      begin
         Assert (Ada.Strings.Fixed.Index (Output, ELLIPSIS) > 0, "the window must be cut on the left:" & LF & Output);
         Assert (Ada.Strings.Fixed.Index (Output, "^") > 0, "the end-anchored span must be marked:" & LF & Output);
      end;
   end Test_Window_Clamp_At_End;

   --  A89: a wide character (CJK_TOKEN) takes two cells and a combining mark none;
   --  the carets are drawn under the cells of the token, not under its code points.
   procedure Test_Wide_And_Combining_Cells (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: display-width carets (A89) and the redacted excerpt (A86) are in llr_15_diagnostics.14
      pragma Unreferenced (T);
      --  U+65E5 U+672C (two wide characters, two cells each)
      CJK_TOKEN       : constant String :=
        Character'Val (16#E6#)
        & Character'Val (16#97#)
        & Character'Val (16#A5#)
        & Character'Val (16#E6#)
        & Character'Val (16#9C#)
        & Character'Val (16#AC#);
      --  e, U+0301 (combining acute, no cell), x
      COMBINING_TOKEN : constant String := "e" & Character'Val (16#CC#) & Character'Val (16#81#) & "x";
      Wide            : Diag.Diagnostic := Diag.Error ("unexpected-value", Text ("value rejected"));
      Combined        : Diag.Diagnostic := Diag.Error ("unexpected-value", Text ("value rejected"));
      Redacted        : Diag.Diagnostic := Diag.Error ("unexpected-value", Text ("value rejected"));
      Wide_Argv       : Diag.String_List;
      Combined_Argv   : Diag.String_List;
      Redacted_Argv   : Diag.String_List;
   begin
      Wide_Argv.Append ("app");
      Wide_Argv.Append (CJK_TOKEN);
      Wide_Argv.Append ("-x");
      Diag.Set_Argv (Wide, Wide_Argv);
      Diag.Add_Span (Wide, Diag.Token_Span (1, Diag.Primary, Text ("bad")));
      Assert_Text
        (Plain_Text (Render.Render (Wide)),
         "error: value rejected" & LF & "  |" & LF & "  | app " & CJK_TOKEN & " -x" & LF & "  |     ^^ bad" & LF,
         "wide characters take two cells");

      Combined_Argv.Append ("app");
      Combined_Argv.Append (COMBINING_TOKEN);
      Combined_Argv.Append ("-y");
      Diag.Set_Argv (Combined, Combined_Argv);
      Diag.Add_Span (Combined, Diag.Token_Span (1, Diag.Primary, Text ("bad")));
      Assert_Text
        (Plain_Text (Render.Render (Combined)),
         "error: value rejected" & LF & "  |" & LF & "  | app " & COMBINING_TOKEN & " -y" & LF & "  |     ^^^ bad" & LF,
         "a combining mark takes no cell");

      --  A secret token shows the fixed marker, and the carets follow the marker.
      Redacted_Argv.Append ("app");
      Redacted_Argv.Append ("hunter2");
      Redacted_Argv.Append ("-y");
      Diag.Set_Argv (Redacted, Redacted_Argv);
      Diag.Add_Redacted_Token (Redacted, 1);
      Diag.Add_Span (Redacted, Diag.Token_Span (1, Diag.Primary, Text ("bad")));
      Assert_Text
        (Plain_Text (Render.Render (Redacted)),
         "error: value rejected" & LF & "  |" & LF & "  | app *** -y" & LF & "  |     ^^^ bad" & LF,
         "redacted token shows the marker");
   end Test_Wide_And_Combining_Cells;

   overriding
   procedure Register_Tests (T : in out Rendering_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Quote_Token'Access, "Quote_Token: minimal POSIX quoting (FUNC-DIAG-003)");
      Register_Routine (T, Test_Repeat_Block'Access, "Repeat block without color (FUNC-DIAG-002 AC1)");
      Register_Routine (T, Test_Repeat_Block_Color'Access, "Repeat block with color (FUNC-DIAG-002 AC2)");
      Register_Routine (T, Test_Highlight_Roles'Access, "Highlight roles, clap styles (FUNC-DIAG-002)");
      Register_Routine (T, Test_No_Span'Access, "Block without span (FUNC-DIAG-002 AC3)");
      Register_Routine (T, Test_Insertion'Access, "Insertion point (FUNC-DIAG-005)");
      Register_Routine (T, Test_Range_In_Token'Access, "Character range inside a token");
      Register_Routine (T, Test_Quoted_Span'Access, "Span over a quoted token (FUNC-DIAG-003 AC1)");
      Register_Routine (T, Test_Three_Labels'Access, "Inline and hanging labels");
      Register_Routine (T, Test_Long_Line_Gaps'Access, "Long line: elided gaps (FUNC-DIAG-004 AC1)");
      Register_Routine (T, Test_Long_Token_Window'Access, "Long token: centred window (FUNC-DIAG-004 AC2-3)");
      Register_Routine (T, Test_Render_All'Access, "Render_All: blocks and empty line (FUNC-DIAG-006)");
      Register_Routine (T, Test_Sort_By_Position'Access, "Sort_By_Position is stable (FUNC-DIAG-006)");
      Register_Routine (T, Test_Translated_Text_Data'Access, "Translated_Text keeps the data (FUNC-DIAG-001)");
      Register_Routine (T, Test_Quoted_Range_Span'Access, "A89/A86: quoted character-range span geometry");
      Register_Routine (T, Test_Window_Partial_Primary'Access, "A89/A91: partial primary span clipped to the window");
      Register_Routine (T, Test_Window_Clamp_At_End'Access, "A89/A91: window clamp at the end of a long line");
      Register_Routine
        (T, Test_Wide_And_Combining_Cells'Access, "A89: wide and combining cells, redacted token (byte output)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Rendering_Test));
      return Result;
   end Suite;

end Aclida_Diagnostics_Rendering_Tests;
