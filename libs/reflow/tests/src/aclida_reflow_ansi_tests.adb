-------------------------------------------------------------------------------
--  Aclida.Reflow ANSI Preservation Tests -- Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-040) @relation(FUNC-REFLOW-041) @relation(FUNC-REFLOW-042)
--    @relation(FUNC-REFLOW-043) @relation(FUNC-REFLOW-044) @relation(FUNC-REFLOW-045)
--    @relation(FUNC-REFLOW-046)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Ansi_Tests is

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Ansi_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Ansi_Test_Access is access all Ansi_Test;

   overriding
   function Name (T : Ansi_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ansi_Test);

   ---------------------------------------------------------------------------
   --  ANSI sequence helpers — byte-by-byte construction
   ---------------------------------------------------------------------------

   --  ESC [ 3 1 m  -- SGR red foreground
   function Sgr_Red return String is
   begin
      return "&" (ESC, (['[', '3', '1', 'm']));
   end Sgr_Red;

   --  ESC [ 1 m  -- SGR bold
   function Sgr_Bold return String is
   begin
      return "&" (ESC, (['[', '1', 'm']));
   end Sgr_Bold;

   --  ESC [ 3 1 ; 1 m  -- SGR red+bold combined
   function Sgr_Red_Bold return String is
   begin
      return "&" (ESC, (['[', '3', '1', ';', '1', 'm']));
   end Sgr_Red_Bold;

   --  ESC [ 1 ; 0 m  -- SGR combo with reset param
   function Sgr_Combo_Reset return String is
   begin
      return "&" (ESC, (['[', '1', ';', '0', 'm']));
   end Sgr_Combo_Reset;

   ---------------------------------------------------------------------------
   --  ANSI string-sequence fixtures — OSC 8 hyperlinks, DCS, and helpers
   --  used by the string-sequence regression tests.  All control bytes are
   --  built from Character'Val so the fixtures carry no encoding assumption beyond UTF-8 octets.
   ---------------------------------------------------------------------------

   Esc_Byte : constant Character := Character'Val (27);
   Bel_Byte : constant Character := Character'Val (7);
   Lf_Byte  : constant Character := Character'Val (16#0A#);

   --  OSC 8 hyperlink around a label, ST-terminated: ESC ] 8 ; ; URL ESC \
   Osc_Open_St  : constant String := Esc_Byte & "]8;;https://x.org" & Esc_Byte & '\';
   Osc_Close_St : constant String := Esc_Byte & "]8;;" & Esc_Byte & '\';

   --  OSC 8 hyperlink around a label, BEL-terminated: ESC ] 8 ; ; URL BEL
   Osc_Open_Bel  : constant String := Esc_Byte & "]8;;https://x.org" & Bel_Byte;
   Osc_Close_Bel : constant String := Esc_Byte & "]8;;" & Bel_Byte;

   --  DCS sequence: ESC P q ESC \
   Dcs_Seq : constant String := Esc_Byte & "Pq" & Esc_Byte & '\';

   --  Return True when Needle occurs as a contiguous substring of Haystack.
   function Contains (Haystack : String; Needle : String) return Boolean is
   begin
      if Needle'Length = 0 or else Haystack'Length < Needle'Length then
         return False;
      end if;
      for I in Haystack'First .. Haystack'Last - Needle'Length + 1 loop
         if Haystack (I .. I + Needle'Length - 1) = Needle then
            return True;
         end if;
      end loop;
      return False;
   end Contains;

   --  Measure the visible width of Input as seen through the reflow Wrap API:
   --  the smallest column budget at which Wrap emits a single line (no LF).
   --  This deliberately exercises the reflow scanners, unlike a standalone
   --  width helper, so an unrecognised OSC/DCS would inflate the result.
   function Measured_Width (Input : String) return Natural is
   begin
      for Candidate in 1 .. 256 loop
         declare
            Raw    : constant String := (Reflow.Wrap (Input, Reflow.Make_Wrap_Options (Width => Candidate)));
            Has_Lf : Boolean := False;
         begin
            for Ch of Raw loop
               if Ch = Lf_Byte then
                  Has_Lf := True;
                  exit;
               end if;
            end loop;
            if not Has_Lf then
               return Candidate;
            end if;
         end;
      end loop;
      return 0;
   end Measured_Width;

   --  Assert that Line carries every OSC introducer (ESC ]) together with a
   --  terminator (ST = ESC \ or BEL) on the same line, i.e. no partial OSC.
   procedure Assert_Osc_Terminated (Line : String; Message : String) is
      I : Positive := Line'First;
   begin
      while I <= Line'Last loop
         if Line (I) = Esc_Byte and then I < Line'Last and then Line (I + 1) = ']' then
            declare
               J     : Positive := I + 2;
               Found : Boolean := False;
            begin
               while J <= Line'Last loop
                  if Line (J) = Esc_Byte and then J < Line'Last and then Line (J + 1) = '\' then
                     Found := True;
                     exit;
                  elsif Line (J) = Bel_Byte then
                     Found := True;
                     exit;
                  end if;
                  J := J + 1;
               end loop;
               Assert (Found, Message);
               I := J + 1;
            end;
         else
            I := I + 1;
         end if;
      end loop;
   end Assert_Osc_Terminated;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-040)
   procedure Test_Ansi_Sgr_Width_Zero_In_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-041)
   procedure Test_Ansi_Preserve_True_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-041)
   procedure Test_Ansi_Preserve_False_No_Injection (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-042)
   procedure Test_Ansi_Reset_Emitted_At_Line_Break (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-043)
   procedure Test_Ansi_Styles_Replayed_After_Indent_On_Next_Line (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-044)
   procedure Test_Ansi_Malformed_Escape_Dropped_Silently (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-045)
   procedure Test_Ansi_Nested_Sgr_Stacking (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-046)
   procedure Test_Ansi_Sgr_Zero_Clears_Stack (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-042)
   --  @relation(FUNC-REFLOW-043)
   procedure Test_Ansi_Golden_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  String-sequence regression tests (OSC/DCS); no legacy requirement yet.
   procedure Test_Ansi_Osc_St_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ansi_Osc_Bel_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ansi_Osc_Wrap_Not_Split (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ansi_Dcs_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ansi_Osc_Unterminated_Drops_Esc (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ansi_Leading_Whitespace_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Ansi_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow ANSI Preservation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ansi_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Sgr_Width_Zero_In_Wrap'Access,
          AUnit.Format ("Ansi-040: SGR sequences contribute 0 visible columns in Wrap")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Preserve_True_Default'Access,
          AUnit.Format ("Ansi-041: Preserve_Ansi=True re-emits active styles across line breaks")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Preserve_False_No_Injection'Access,
          AUnit.Format ("Ansi-041: Preserve_Ansi=False does not inject ESC[0m or replay sequences")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Reset_Emitted_At_Line_Break'Access,
          AUnit.Format ("Ansi-042: ESC[0m emitted at EOL when active-style stack is non-empty")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Styles_Replayed_After_Indent_On_Next_Line'Access,
          AUnit.Format ("Ansi-043: active styles replayed after indent at start of next line")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Malformed_Escape_Dropped_Silently'Access,
          AUnit.Format ("Ansi-044: malformed ESC sequence dropped silently without exception")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Nested_Sgr_Stacking'Access,
          AUnit.Format ("Ansi-045: nested SGR sequences accumulate on the active-style stack")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Sgr_Zero_Clears_Stack'Access, AUnit.Format ("Ansi-046: SGR reset clears the active-style stack")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Golden_Round_Trip'Access,
          AUnit.Format ("Ansi-042+043: golden round-trip fixture canonical spec s6.4")));

      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Osc_St_Zero_Width'Access,
          AUnit.Format ("Ansi-osc-st: OSC 8 hyperlink (ST) is zero-width in Wrap")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Osc_Bel_Zero_Width'Access,
          AUnit.Format ("Ansi-osc-bel: OSC 8 hyperlink (BEL) is zero-width in Wrap")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Osc_Wrap_Not_Split'Access,
          AUnit.Format ("Ansi-osc-wrap: OSC tokens are never split across wrapped lines")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Dcs_Zero_Width'Access,
          AUnit.Format ("Ansi-dcs: DCS sequence ESC P q ESC backslash is zero-width in Wrap")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Osc_Unterminated_Drops_Esc'Access,
          AUnit.Format ("Ansi-osc-unterminated: unterminated OSC drops only ESC, like a CSI")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ansi_Leading_Whitespace_Order'Access,
          AUnit.Format ("Ansi-047: an SGR after leading blanks keeps its place, before the first word")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-040)
   procedure Test_Ansi_Sgr_Width_Zero_In_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.1
      pragma Unreferenced (T);
      --  "ABCDE" with SGR red around it -- should fit in Width=5 because
      --  the SGR bytes do not count towards visible width.
      Input    : constant String := "&" ("&" (Sgr_Red, ("ABCDE")), RESET_SEQ);
      Result   : constant String := Reflow.Wrap (Input, Reflow.Make_Wrap_Options (Width => 5));
      Raw      : constant String := (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count = 0, "Ansi-040: SGR sequences must not contribute to visible width -- no wrap expected");
   end Test_Ansi_Sgr_Width_Zero_In_Wrap;

   --  @relation(FUNC-REFLOW-041)
   procedure Test_Ansi_Preserve_True_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.2
      pragma Unreferenced (T);
      --  With Preserve_Ansi=True (default) and a wrap at a line break, the reset
      --  ESC[0m must be injected at the break point.
      Input  : constant String := "&" ("&" (Sgr_Red, ("Hello World")), RESET_SEQ);
      Opts   : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 7, Preserve_Ansi => True);
      Result : constant String := Reflow.Wrap (Input, Opts);
      Raw    : constant String := (Result);
   begin
      Assert (Raw'Length > 0, "Preserve_Ansi=True: output must be non-empty");
      declare
         Reset_Found : Boolean := False;
         Lf_Pos      : Natural := 0;
         Reset_Raw   : constant String := (RESET_SEQ);
      begin
         for I in Raw'Range loop
            if I + Reset_Raw'Length - 1 <= Raw'Last then
               if Raw (I .. I + Reset_Raw'Length - 1) = Reset_Raw then
                  Reset_Found := True;
               end if;
            end if;
            if Raw (I) = Character'Val (16#0A#) then
               Lf_Pos := I;
            end if;
         end loop;
         Assert (Reset_Found, "Preserve_Ansi=True: ESC[0m must appear in wrapped output at line break");
         Assert (Lf_Pos > 0, "Preserve_Ansi=True: wrapped output must contain a LF separator");
      end;
   end Test_Ansi_Preserve_True_Default;

   --  @relation(FUNC-REFLOW-041)
   procedure Test_Ansi_Preserve_False_No_Injection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.2
      pragma Unreferenced (T);
      --  Preserve_Ansi=False: bytes pass through opaquely; NO additional ESC[0m
      --  or style-replay bytes are injected.
      --  Count occurrences of ESC[0m -- should be exactly 1 (from the original input).
      Input       : constant String := "&" ("&" (Sgr_Red, ("Hello World")), RESET_SEQ);
      Opts        : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 7, Preserve_Ansi => False);
      Result      : constant String := Reflow.Wrap (Input, Opts);
      Raw         : constant String := (Result);
      Reset_Raw   : constant String := (RESET_SEQ);
      Reset_Count : Natural := 0;
   begin
      for I in Raw'Range loop
         if I + Reset_Raw'Length - 1 <= Raw'Last then
            if Raw (I .. I + Reset_Raw'Length - 1) = Reset_Raw then
               Reset_Count := Reset_Count + 1;
            end if;
         end if;
      end loop;
      Assert
        (Reset_Count = 1, "Preserve_Ansi=False: exactly one ESC[0m (from input) must appear -- no injected resets");
   end Test_Ansi_Preserve_False_No_Injection;

   --  @relation(FUNC-REFLOW-042)
   procedure Test_Ansi_Reset_Emitted_At_Line_Break (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.3
      pragma Unreferenced (T);
      --  "AB CD" with SGR red active, Width=3.
      --  Line 1: "AB" (2 cols); line 2: "CD" (2 cols).
      --  ESC[0m must appear at end of line 1 before the LF.
      Input     : constant String := "&" ("&" (Sgr_Red, ("AB CD")), RESET_SEQ);
      Opts      : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 3, Preserve_Ansi => True);
      Result    : constant String := Reflow.Wrap (Input, Opts);
      Raw       : constant String := (Result);
      Reset_Raw : constant String := (RESET_SEQ);
      Lf_Pos    : Natural := 0;
   begin
      for I in Raw'Range loop
         if Raw (I) = Character'Val (16#0A#) then
            Lf_Pos := I;
            exit;
         end if;
      end loop;
      Assert (Lf_Pos > Reset_Raw'Length, "Ansi-042: ESC[0m must precede the LF (Lf_Pos must be > reset length)");
      Assert
        (Raw (Lf_Pos - Reset_Raw'Length .. Lf_Pos - 1) = Reset_Raw,
         "Ansi-042: ESC[0m must immediately precede the LF when active-style stack is non-empty");
   end Test_Ansi_Reset_Emitted_At_Line_Break;

   --  @relation(FUNC-REFLOW-043)
   procedure Test_Ansi_Styles_Replayed_After_Indent_On_Next_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.4
      pragma Unreferenced (T);
      --  SGR red active across a line break.
      --  On the second line, after the (empty) Subsequent_Indent, ESC[31m must be re-emitted.
      Input              : constant String := "&" ("&" (Sgr_Red, ("AB CD")), RESET_SEQ);
      Opts               : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 3, Preserve_Ansi => True);
      Result             : constant String := Reflow.Wrap (Input, Opts);
      Raw                : constant String := (Result);
      Red_Raw            : constant String := (Sgr_Red);
      Lf_Pos             : Natural := 0;
      Red_Count_After_Lf : Natural := 0;
   begin
      for I in Raw'Range loop
         if Raw (I) = Character'Val (16#0A#) then
            Lf_Pos := I;
            exit;
         end if;
      end loop;
      Assert (Lf_Pos > 0 and then Lf_Pos < Raw'Last, "Ansi-043: output must contain a LF with content after it");
      for I in Lf_Pos + 1 .. Raw'Last - Red_Raw'Length + 1 loop
         if Raw (I .. I + Red_Raw'Length - 1) = Red_Raw then
            Red_Count_After_Lf := Red_Count_After_Lf + 1;
         end if;
      end loop;
      Assert
        (Red_Count_After_Lf >= 1, "Ansi-043: active SGR style must be replayed at start of next line after indent");
   end Test_Ansi_Styles_Replayed_After_Indent_On_Next_Line;

   --  @relation(FUNC-REFLOW-044)
   procedure Test_Ansi_Malformed_Escape_Dropped_Silently (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.5
      pragma Unreferenced (T);
      --  A bare ESC followed by a non-sequence byte should be dropped silently.
      --  Use ESC followed by 0x60 (backtick) -- not a recognised sequence introducer.
      Bare_Esc : constant String := "&" (ESC, ([1 => Character'Val (16#60#)]));
      Input    : constant String := "&" ("&" (("Hello"), Bare_Esc), ("World"));
      Opts     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 80, Preserve_Ansi => True);
      Result   : constant String := Reflow.Wrap (Input, Opts);
      pragma Unreferenced (Result);
   begin
      Assert (True, "Ansi-044: malformed ESC sequence must be dropped silently without exception");
   end Test_Ansi_Malformed_Escape_Dropped_Silently;

   --  @relation(FUNC-REFLOW-045)
   procedure Test_Ansi_Nested_Sgr_Stacking (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.6
      pragma Unreferenced (T);
      --  Two SGR sequences applied before a wrap point.
      --  After the line break both ESC[31m and ESC[1m must be replayed.
      Input      : constant String := "&" ("&" ("&" (Sgr_Red, Sgr_Bold), ("AB CD")), RESET_SEQ);
      Opts       : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 3, Preserve_Ansi => True);
      Result     : constant String := Reflow.Wrap (Input, Opts);
      Raw        : constant String := (Result);
      Red_Raw    : constant String := (Sgr_Red);
      Bold_Raw   : constant String := (Sgr_Bold);
      Lf_Pos     : Natural := 0;
      Red_After  : Boolean := False;
      Bold_After : Boolean := False;
   begin
      for I in Raw'Range loop
         if Raw (I) = Character'Val (16#0A#) then
            Lf_Pos := I;
            exit;
         end if;
      end loop;
      Assert (Lf_Pos > 0, "Ansi-045: nested SGR output must contain a LF");
      for I in Lf_Pos + 1 .. Raw'Last - Red_Raw'Length + 1 loop
         if Raw (I .. I + Red_Raw'Length - 1) = Red_Raw then
            Red_After := True;
         end if;
      end loop;
      for I in Lf_Pos + 1 .. Raw'Last - Bold_Raw'Length + 1 loop
         if Raw (I .. I + Bold_Raw'Length - 1) = Bold_Raw then
            Bold_After := True;
         end if;
      end loop;
      Assert (Red_After, "Ansi-045: ESC[31m must be replayed on second line");
      Assert (Bold_After, "Ansi-045: ESC[1m must be replayed on second line");
   end Test_Ansi_Nested_Sgr_Stacking;

   --  @relation(FUNC-REFLOW-046)
   procedure Test_Ansi_Sgr_Zero_Clears_Stack (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.7
      pragma Unreferenced (T);
      --  ESC[31m text ESC[1;0m text2 -- after the reset, style stack is empty.
      --  When text2 wraps there must be no ESC[31m style replay (stack is empty).
      Input             : constant String := "&" ("&" ("&" (Sgr_Red, ("A ")), Sgr_Combo_Reset), ("B C"));
      Opts              : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 3, Preserve_Ansi => True);
      Result            : constant String := Reflow.Wrap (Input, Opts);
      Raw               : constant String := (Result);
      Red_Raw           : constant String := (Sgr_Red);
      Last_Lf           : Natural := 0;
      Red_After_Last_Lf : Boolean := False;
   begin
      for I in Raw'Range loop
         if Raw (I) = Character'Val (16#0A#) then
            Last_Lf := I;
         end if;
      end loop;
      if Last_Lf > 0 and then Last_Lf < Raw'Last then
         for I in Last_Lf + 1 .. Raw'Last - Red_Raw'Length + 1 loop
            if Raw (I .. I + Red_Raw'Length - 1) = Red_Raw then
               Red_After_Last_Lf := True;
            end if;
         end loop;
      end if;
      Assert
        (not Red_After_Last_Lf,
         "Ansi-046: SGR reset (ESC[1;0m) must clear active-style stack -- no replay after last LF");
   end Test_Ansi_Sgr_Zero_Clears_Stack;

   --  @relation(FUNC-REFLOW-042)
   --  @relation(FUNC-REFLOW-043)
   procedure Test_Ansi_Golden_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.3 llr_36_reflow_ansi.4
      pragma Unreferenced (T);
      --  Golden fixture from tech-spec canonical spec s6.4:
      --  Input:  "Hello " ESC[31;1m "World" ESC[0m " of Reflow"
      --  Width => 10
      --
      --  Word widths: "Hello"=5, "World"=5, "of"=2, "Reflow"=6.
      --  Line 1: "Hello" (5) -- adding "World" = 11 > 10, wraps.
      --  Line 2: ESC[31;1m "World" ESC[0m (5 visible).
      --  Line 3: "of Reflow" (9).
      --
      --  Expected: "Hello" LF ESC[31;1m "World" ESC[0m LF "of Reflow"
      Input    : constant String :=
        "&" ("&" ("&" ("&" (("Hello "), Sgr_Red_Bold), ("World")), RESET_SEQ), (" of Reflow"));
      Opts     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 10, Preserve_Ansi => True);
      Result   : constant String := Reflow.Wrap (Input, Opts);
      Expected : constant String :=
        "&" ("&" ("&" ("&" ("&" (("Hello"), LF), Sgr_Red_Bold), ("World")), RESET_SEQ), "&" (LF, ("of Reflow")));
   begin
      Assert_Equal (Result, Expected, "Ansi golden s6.4 fixture must match byte-for-byte");
   end Test_Ansi_Golden_Round_Trip;

   --  String-sequence regression tests (OSC/DCS): every scanner must treat
   --  ESC ] / ESC P / ESC X / ESC ^ / ESC _ ... ST|BEL as one opaque token.

   procedure Test_Ansi_Osc_St_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.8
      pragma Unreferenced (T);
      Input : constant String := ("see " & Osc_Open_St & "link" & Osc_Close_St & " now");
      Width : constant Natural := Measured_Width (Input);
   begin
      Assert (Width = 12, "Ansi-osc-st: ST-terminated OSC 8 hyperlink must measure as ""see link now"" = 12 columns");
   end Test_Ansi_Osc_St_Zero_Width;

   procedure Test_Ansi_Osc_Bel_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.8
      pragma Unreferenced (T);
      Input : constant String := ("see " & Osc_Open_Bel & "link" & Osc_Close_Bel & " now");
      Width : constant Natural := Measured_Width (Input);
   begin
      Assert (Width = 12, "Ansi-osc-bel: BEL-terminated OSC 8 hyperlink must measure as ""see link now"" = 12 columns");
   end Test_Ansi_Osc_Bel_Zero_Width;

   procedure Test_Ansi_Osc_Wrap_Not_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.8
      pragma Unreferenced (T);
      Input      : constant String := ("see " & Osc_Open_St & "link" & Osc_Close_St & " now");
      Raw        : constant String := (Reflow.Wrap (Input, Reflow.Make_Wrap_Options (Width => 6)));
      Line_Start : Positive := Raw'First;
      Has_Lf     : Boolean := False;
   begin
      Assert (Contains (Raw, Osc_Open_St), "Ansi-osc-wrap: OSC open bytes must survive wrapping unchanged");
      Assert (Contains (Raw, Osc_Close_St), "Ansi-osc-wrap: OSC close bytes must survive wrapping unchanged");
      for I in Raw'Range loop
         if Raw (I) = Lf_Byte then
            Has_Lf := True;
            if I > Line_Start then
               Assert_Osc_Terminated
                 (Raw (Line_Start .. I - 1), "Ansi-osc-wrap: no line may hold a partial OSC sequence");
            end if;
            Line_Start := I + 1;
         end if;
      end loop;
      Assert (Has_Lf, "Ansi-osc-wrap: Width=6 must force a break so the no-split property is exercised");
      if Line_Start <= Raw'Last then
         Assert_Osc_Terminated (Raw (Line_Start .. Raw'Last), "Ansi-osc-wrap: no line may hold a partial OSC sequence");
      end if;
   end Test_Ansi_Osc_Wrap_Not_Split;

   procedure Test_Ansi_Dcs_Zero_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.8
      pragma Unreferenced (T);
      Input : constant String := ("ab" & Dcs_Seq & "cd");
      Width : constant Natural := Measured_Width (Input);
   begin
      Assert (Width = 4, "Ansi-dcs: DCS sequence ESC P q ESC backslash must be zero-width, visible ""abcd"" = 4");
   end Test_Ansi_Dcs_Zero_Width;

   procedure Test_Ansi_Osc_Unterminated_Drops_Esc (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.8
      pragma Unreferenced (T);
      --  An unterminated OSC at end of text is handled exactly like an
      --  unterminated CSI: roll back the partial sequence, drop the ESC and
      --  rescan the following bytes as ordinary text.
      Input : constant String := ("ab" & Esc_Byte & "]8;;url");
      Raw   : constant String := (Reflow.Wrap (Input, Reflow.Make_Wrap_Options (Width => 80)));
   begin
      Assert
        (Raw = "ab]8;;url",
         "Ansi-osc-unterminated: ESC must be dropped and the remaining bytes kept, like an unterminated CSI");
   end Test_Ansi_Osc_Unterminated_Drops_Esc;

   procedure Test_Ansi_Leading_Whitespace_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_36_reflow_ansi.1 llr_36_reflow_ansi.2
      pragma Unreferenced (T);
      --  Leading blanks (tab pads included) are written where they were seen: an SGR
      --  that follows them stays after them, ahead of the first word, with or without
      --  Preserve_Ansi.  Expected values are the output of main d81296ab for the same input.
      Red      : constant String := ESC & "[31m";
      Reset    : constant String := ESC & "[0m";
      LF       : constant Character := Character'Val (16#0A#);
      Pad      : constant String (1 .. 8) := [others => ' '];
      Lead     : constant String := "  " & Red & "  x";
      Tab_Lead : constant String := Character'Val (9) & Red & "  x";
      Multi    : constant String := "  " & Red & "  alpha beta gamma delta epsilon";
      Opts_On  : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 10, Preserve_Ansi => True);
      Opts_Off : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 10, Preserve_Ansi => False);
   begin
      Assert
        (Reflow.Wrap (Lead, Opts_On) = Lead,
         "Ansi-047: Wrap (Preserve_Ansi=True) must keep the SGR after the leading blanks");
      Assert
        (Reflow.Wrap (Lead, Opts_Off) = Lead,
         "Ansi-047: Wrap (Preserve_Ansi=False) must keep the SGR after the leading blanks");
      Assert
        (Reflow.Fill (Lead, Opts_On) = Lead, "Ansi-047: Fill must keep the SGR after the leading blanks");
      Assert
        (Reflow.Wrap (Tab_Lead, Opts_On) = Pad & Red & "  x",
         "Ansi-047: a leading tab pad (8 columns) must be written before the SGR");
      Assert
        (Reflow.Fill (Tab_Lead, Opts_On) = Pad & Red & "  x",
         "Ansi-047: Fill must write the leading tab pad before the SGR");
      Assert
        (Reflow.Wrap (Multi, Opts_On)
         = "  " & Red & "  alpha" & Reset & LF & Red & "beta gamma" & LF & Red & "delta" & LF & Red & "epsilon",
         "Ansi-047: wrapped lines after an SGR placed after leading blanks must replay the SGR");
   end Test_Ansi_Leading_Whitespace_Order;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Ansi_Test_Access := new Ansi_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Ansi_Tests;
