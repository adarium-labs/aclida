-------------------------------------------------------------------------------
--  Aclida.Style ANSI Stripping Tests -- Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-040) @relation(FUNC-STYLE-041) @relation(FUNC-STYLE-042)
--    @relation(FUNC-STYLE-043) @relation(FUNC-STYLE-044) @relation(FUNC-STYLE-045)
--    @relation(FUNC-STYLE-046)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Aclida.Style;

package body Aclida_Style_Ansi_Tests is

   package Style renames Aclida.Style;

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
   --  Helpers
   ---------------------------------------------------------------------------

   ESC : constant Character := Character'Val (16#1B#);
   BEL : constant Character := Character'Val (16#07#);

   --  Build a Aclida.UTF_8.UTF_8_String from a raw Ada String (may contain control chars).
   function S (Raw : String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Raw;
   end S;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  FUNC-STYLE-040
   procedure Test_Plain_Text_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-041 -- CSI
   procedure Test_Strip_SGR_Bold (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_SGR_Reset (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_CSI_Cursor_Up (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_CSI_With_Intermediates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_CSI_Preserves_Surrounding_Text (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-042 -- OSC
   procedure Test_Strip_OSC_BEL_Terminated (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_OSC_ST_Terminated (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_OSC_Hyperlink (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-043 -- DCS/SOS/PM/APC
   procedure Test_Strip_DCS (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_SOS (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_PM (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_APC (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-044 -- Single-char ESC F
   procedure Test_Strip_ESC_A (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_ESC_M (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Strip_ESC_Does_Not_Consume_CSI (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-045 -- Tolerant / malformed
   procedure Test_Malformed_ESC_Drops_Only_ESC (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Exception_On_Malformed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-046 -- Idempotence
   procedure Test_Idempotent_Plain_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Idempotent_After_Strip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Ansi_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style ANSI Strip Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ansi_Test) is
   begin
      --  FUNC-STYLE-040
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Plain_Text_Unchanged'Access, AUnit.Format ("Strip_Ansi: plain text is unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Returns_String_Type'Access, AUnit.Format ("Strip_Ansi: return type is Aclida.UTF_8.UTF_8_String")));

      --  FUNC-STYLE-041
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_SGR_Bold'Access, AUnit.Format ("Strip_Ansi CSI: strips SGR Bold (ESC[1m)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_SGR_Reset'Access, AUnit.Format ("Strip_Ansi CSI: strips SGR Reset (ESC[0m)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_CSI_Cursor_Up'Access, AUnit.Format ("Strip_Ansi CSI: strips cursor-up sequence (ESC[A)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_CSI_With_Intermediates'Access,
          AUnit.Format ("Strip_Ansi CSI: strips sequence with intermediate bytes")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_CSI_Preserves_Surrounding_Text'Access,
          AUnit.Format ("Strip_Ansi CSI: surrounding text preserved")));

      --  FUNC-STYLE-042
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_OSC_BEL_Terminated'Access, AUnit.Format ("Strip_Ansi OSC: BEL-terminated sequence removed")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_OSC_ST_Terminated'Access, AUnit.Format ("Strip_Ansi OSC: ST-terminated sequence removed")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_OSC_Hyperlink'Access,
          AUnit.Format ("Strip_Ansi OSC: OSC 8 hyperlink sequence stripped to label")));

      --  FUNC-STYLE-043
      AUnit.Test_Cases.Add_Routine (T, (Test_Strip_DCS'Access, AUnit.Format ("Strip_Ansi: DCS sequence removed")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Strip_SOS'Access, AUnit.Format ("Strip_Ansi: SOS sequence removed")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Strip_PM'Access, AUnit.Format ("Strip_Ansi: PM sequence removed")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Strip_APC'Access, AUnit.Format ("Strip_Ansi: APC sequence removed")));

      --  FUNC-STYLE-044
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_ESC_A'Access, AUnit.Format ("Strip_Ansi single-ESC: ESC A (0x41) removed")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Strip_ESC_M'Access, AUnit.Format ("Strip_Ansi single-ESC: ESC M (0x4D) removed")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_ESC_Does_Not_Consume_CSI'Access,
          AUnit.Format ("Strip_Ansi single-ESC: ESC [ is CSI, not consumed as single-char")));

      --  FUNC-STYLE-045
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Malformed_ESC_Drops_Only_ESC'Access,
          AUnit.Format ("Strip_Ansi malformed: lone ESC drops only ESC byte")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Exception_On_Malformed'Access,
          AUnit.Format ("Strip_Ansi malformed: no exception raised on bad input")));

      --  FUNC-STYLE-046
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Idempotent_Plain_Text'Access,
          AUnit.Format ("Strip_Ansi idempotent: plain text unchanged by double-strip")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Idempotent_After_Strip'Access, AUnit.Format ("Strip_Ansi idempotent: strip(strip(S)) = strip(S)")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-040)
   procedure Test_Plain_Text_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.1
      pragma Unreferenced (T);
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("Hello, World!");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = Input, "Strip_Ansi on plain text must return identical value");
   end Test_Plain_Text_Unchanged;

   --  @relation(FUNC-STYLE-040)
   procedure Test_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.1
      pragma Unreferenced (T);
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("abc");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = Input, "Strip_Ansi return type is Aclida.UTF_8.UTF_8_String (compile-time check)");
   end Test_Returns_String_Type;

   --  @relation(FUNC-STYLE-041)
   procedure Test_Strip_SGR_Bold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.2
      pragma Unreferenced (T);
      --  ESC [ 1 m  (SGR Bold)
      Input  : constant Aclida.UTF_8.UTF_8_String := S (ESC & "[1mHello" & ESC & "[0m");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("Hello"), "Strip_Ansi must remove SGR Bold sequence ESC[1m and reset ESC[0m");
   end Test_Strip_SGR_Bold;

   --  @relation(FUNC-STYLE-041)
   procedure Test_Strip_SGR_Reset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.2
      pragma Unreferenced (T);
      Input  : constant Aclida.UTF_8.UTF_8_String := S (ESC & "[0m");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S (""), "Strip_Ansi must remove standalone SGR Reset ESC[0m");
   end Test_Strip_SGR_Reset;

   --  @relation(FUNC-STYLE-041)
   procedure Test_Strip_CSI_Cursor_Up (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.2
      pragma Unreferenced (T);
      --  ESC [ 2 A  (cursor up 2)
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("x" & ESC & "[2Ay");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("xy"), "Strip_Ansi must remove cursor-up CSI sequence ESC[2A");
   end Test_Strip_CSI_Cursor_Up;

   --  @relation(FUNC-STYLE-041)
   procedure Test_Strip_CSI_With_Intermediates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.2
      pragma Unreferenced (T);
      --  ESC [ 0x20 0x72 -- intermediate byte 0x20 (space), final byte 0x72 ('r')
      Inter  : constant Character := Character'Val (16#20#);
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "[" & Inter & "rb");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "Strip_Ansi CSI must consume intermediate bytes before final byte");
   end Test_Strip_CSI_With_Intermediates;

   --  @relation(FUNC-STYLE-041)
   procedure Test_Strip_CSI_Preserves_Surrounding_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.2
      pragma Unreferenced (T);
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("before" & ESC & "[1;32mgreen" & ESC & "[0mafter");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("beforegreenafter"), "Strip_Ansi must preserve text surrounding CSI sequences");
   end Test_Strip_CSI_Preserves_Surrounding_Text;

   --  @relation(FUNC-STYLE-042)
   procedure Test_Strip_OSC_BEL_Terminated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.3
      pragma Unreferenced (T);
      --  ESC ] 2 ; title BEL
      Input  : constant Aclida.UTF_8.UTF_8_String := S (ESC & "]2;My Title" & BEL);
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S (""), "Strip_Ansi must remove BEL-terminated OSC sequence");
   end Test_Strip_OSC_BEL_Terminated;

   --  @relation(FUNC-STYLE-042)
   procedure Test_Strip_OSC_ST_Terminated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.3
      pragma Unreferenced (T);
      --  ESC ] 2 ; title ESC \
      ST     : constant String := [ESC, '\'];
      Input  : constant Aclida.UTF_8.UTF_8_String := S (ESC & "]2;Title" & ST);
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S (""), "Strip_Ansi must remove ST-terminated OSC sequence");
   end Test_Strip_OSC_ST_Terminated;

   --  @relation(FUNC-STYLE-042)
   procedure Test_Strip_OSC_Hyperlink (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.3
      pragma Unreferenced (T);
      --  OSC 8 ; ; https://example.com ST  label  OSC 8 ; ; ST
      ST     : constant String := [ESC, '\'];
      Open   : constant String := ESC & "]8;;https://example.com" & ST;
      Close  : constant String := ESC & "]8;;" & ST;
      Input  : constant Aclida.UTF_8.UTF_8_String := S (Open & "click here" & Close);
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("click here"), "Strip_Ansi must strip OSC 8 sequences and preserve visible label");
   end Test_Strip_OSC_Hyperlink;

   --  @relation(FUNC-STYLE-043)
   procedure Test_Strip_DCS (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.4
      pragma Unreferenced (T);
      --  ESC P data ESC \
      ST     : constant String := [ESC, '\'];
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "Psome data" & ST & "b");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "Strip_Ansi must remove DCS (ESC P ... ESC \) sequence");
   end Test_Strip_DCS;

   --  @relation(FUNC-STYLE-043)
   procedure Test_Strip_SOS (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.4
      pragma Unreferenced (T);
      ST     : constant String := [ESC, '\'];
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "Xsome" & ST & "b");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "Strip_Ansi must remove SOS (ESC X ... ESC \) sequence");
   end Test_Strip_SOS;

   --  @relation(FUNC-STYLE-043)
   procedure Test_Strip_PM (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.4
      pragma Unreferenced (T);
      ST     : constant String := [ESC, '\'];
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "^pm" & ST & "b");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "Strip_Ansi must remove PM (ESC ^ ... ESC \) sequence");
   end Test_Strip_PM;

   --  @relation(FUNC-STYLE-043)
   procedure Test_Strip_APC (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.4
      pragma Unreferenced (T);
      ST     : constant String := [ESC, '\'];
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "_apc" & ST & "b");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "Strip_Ansi must remove APC (ESC _ ... ESC \) sequence");
   end Test_Strip_APC;

   --  @relation(FUNC-STYLE-044)
   procedure Test_Strip_ESC_A (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.5
      pragma Unreferenced (T);
      --  ESC A  (0x41, in range 0x40-0x5F, not a string-introducer)
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("x" & ESC & "Ay");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("xy"), "Strip_Ansi must remove single-char ESC sequence ESC A");
   end Test_Strip_ESC_A;

   --  @relation(FUNC-STYLE-044)
   procedure Test_Strip_ESC_M (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.5
      pragma Unreferenced (T);
      --  ESC M  (0x4D, Reverse Index -- in range, not a string-introducer)
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("x" & ESC & "My");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("xy"), "Strip_Ansi must remove single-char ESC sequence ESC M");
   end Test_Strip_ESC_M;

   --  @relation(FUNC-STYLE-044)
   procedure Test_Strip_ESC_Does_Not_Consume_CSI (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.5
      pragma Unreferenced (T);
      --  ESC [ is the CSI introducer. The full CSI sequence ESC [ 1 m must be
      --  removed, not just ESC [.
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & "[1mb");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      Assert (Output = S ("ab"), "ESC [ must be consumed as CSI introducer, full sequence ESC[1m removed");
   end Test_Strip_ESC_Does_Not_Consume_CSI;

   --  @relation(FUNC-STYLE-045)
   procedure Test_Malformed_ESC_Drops_Only_ESC (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.6
      pragma Unreferenced (T);
      --  ESC followed by a byte not recognized as a valid sequence introducer.
      --  Use 0x60 (backtick) -- above 0x5F so not in the single-char range either.
      Tick   : constant Character := '`';  --  0x60, not a recognized ESC follower
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("a" & ESC & Tick & "b");
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      --  Only the ESC byte is dropped; the tick and surrounding text remain.
      Assert (Output = S ("a" & Tick & "b"), "Malformed ESC: only the ESC byte itself must be dropped");
   end Test_Malformed_ESC_Drops_Only_ESC;

   --  @relation(FUNC-STYLE-045)
   procedure Test_No_Exception_On_Malformed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.6
      pragma Unreferenced (T);
      --  A lone ESC at the very end of the string.
      Input  : constant Aclida.UTF_8.UTF_8_String := S ("text" & ESC);
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
   begin
      --  Must not raise -- result must be "text" (ESC dropped).
      Assert (Output = S ("text"), "Strip_Ansi must not raise on lone trailing ESC");
   end Test_No_Exception_On_Malformed;

   --  @relation(FUNC-STYLE-046)
   procedure Test_Idempotent_Plain_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.7
      pragma Unreferenced (T);
      Input : constant Aclida.UTF_8.UTF_8_String := S ("Hello");
      Once  : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
      Twice : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Once);
   begin
      Assert (Twice = Once, "Strip_Ansi idempotent: plain text double-strip must equal single-strip");
   end Test_Idempotent_Plain_Text;

   --  @relation(FUNC-STYLE-046)
   procedure Test_Idempotent_After_Strip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_28_style_ansi.7
      pragma Unreferenced (T);
      --  Start with styled input; verify strip(strip(S)) = strip(S).
      Input : constant Aclida.UTF_8.UTF_8_String := S (ESC & "[1;32mgreen" & ESC & "[0m");
      Once  : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Input);
      Twice : constant Aclida.UTF_8.UTF_8_String := Style.Strip_Ansi (Once);
   begin
      Assert (Twice = Once, "Strip_Ansi idempotent: strip(strip(styled)) = strip(styled)");
   end Test_Idempotent_After_Strip;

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

end Aclida_Style_Ansi_Tests;
