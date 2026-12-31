-------------------------------------------------------------------------------
--  Aclida.Style Hyperlink Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-030) @relation(FUNC-STYLE-031) @relation(FUNC-STYLE-032)
--    @relation(FUNC-STYLE-033) @relation(FUNC-STYLE-034) @relation(FUNC-STYLE-035)
--    @relation(FUNC-STYLE-036) @relation(FUNC-STYLE-037)

with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Hyperlinks;
with Termicap.TTY;
with Termicap.XTVERSION;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_Hyperlink_Tests is

   subtype UTF8 is Aclida.UTF_8.UTF_8_String;

   package Style renames Aclida.Style;
   use type Style.Hyperlink_Fallback;
   use type Termicap.Hyperlinks.Hyperlinks_Support;
   use type Termicap.XTVERSION.XTVERSION_Status;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Hyperlink_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Hyperlink_Test_Access is access all Hyperlink_Test;

   overriding
   function Name (T : Hyperlink_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Hyperlink_Test);

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  Capabilities with Supported hyperlinks and True_Color.
   function Make_Supported_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Supported);
   end Make_Supported_Caps;

   --  Capabilities with Supported hyperlinks but a non-TTY destination
   --  (stdout piped or captured).
   function Make_Supported_Non_TTY_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Color_Level   => Termicap.Color.True_Color,
           Hyperlink_Sup => Termicap.Hyperlinks.Supported,
           TTY_Stdout    => False);
   end Make_Supported_Non_TTY_Caps;

   --  Capabilities with Likely_Supported hyperlinks.
   function Make_Likely_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Likely_Supported);
   end Make_Likely_Caps;

   --  Likely_Supported hyperlinks but a non-TTY stdout destination.
   function Make_Likely_Non_TTY_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Hyperlink_Sup => Termicap.Hyperlinks.Likely_Supported, TTY_Stdout => False);
   end Make_Likely_Non_TTY_Caps;

   --  Likely_Supported hyperlinks, stdout piped, stderr a TTY destination.
   function Make_Likely_Stderr_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Hyperlink_Sup => Termicap.Hyperlinks.Likely_Supported, TTY_Stdout => False, TTY_Stderr => True);
   end Make_Likely_Stderr_Caps;

   --  Capabilities with Unknown hyperlinks.
   function Make_Unknown_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Unknown);
   end Make_Unknown_Caps;

   --  Capabilities with Unsupported hyperlinks.
   function Make_Unsupported_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Aclida_Style_Test_Support.Make_Caps
          (Color_Level => Termicap.Color.True_Color, Hyperlink_Sup => Termicap.Hyperlinks.Unsupported);
   end Make_Unsupported_Caps;

   ---------------------------------------------------------------------------
   --  Synthetic XTVERSION results for the pure destination-plus-detection
   --  decision; no terminal is involved and no state is changed.
   ---------------------------------------------------------------------------

   --  Frames Payload as the DCS XTVERSION response ESC P > | Payload ESC \ (the envelope that
   --  Termicap.XTVERSION.Contains_XTVERSION_Response recognises) and parses it with the public pure parser
   --  Termicap.XTVERSION.Parse_XTVERSION_Response. The frame is indexed from 1, as Termicap.Byte_Array is declared.
   --  The parse must give Success; any other status fails the test here. The name and version values are not
   --  compared: that needs the equality of the unbounded string type, which this test does not name.
   function Parse_XTV_Frame (Payload : String) return Termicap.XTVERSION.XTVERSION_Result is
      ESC_Char : constant Character := Character'Val (16#1B#);
      ST_Char  : constant Character := Character'Val (16#5C#);
      Frame    : constant String := ESC_Char & "P>|" & Payload & ESC_Char & ST_Char;
      Bytes    : Termicap.Byte_Array (1 .. Frame'Length);
      Result   : Termicap.XTVERSION.XTVERSION_Result;
   begin
      for I in Frame'Range loop
         Bytes (I - Frame'First + 1) := Termicap.Byte (Character'Pos (Frame (I)));
      end loop;
      Result := Termicap.XTVERSION.Parse_XTVERSION_Response (Bytes, Bytes'Length);
      Assert
        (Result.Status = Termicap.XTVERSION.Success,
         "XTVERSION frame for """ & Payload & """ did not parse as Success");
      return Result;
   end Parse_XTV_Frame;

   --  Known-good terminal/version (xterm >= 357) -> promote to Supported.
   function Known_Good_XTV return Termicap.XTVERSION.XTVERSION_Result is
   begin
      return Parse_XTV_Frame ("xterm(400)");
   end Known_Good_XTV;

   --  Terminal not in the known-good table -> stay on the passive value.
   function Wrong_Terminal_XTV return Termicap.XTVERSION.XTVERSION_Result is
   begin
      return Parse_XTV_Frame ("NotAKnownTerminal(1)");
   end Wrong_Terminal_XTV;

   --  No response -> stay on the passive Likely_Supported.
   function Timeout_XTV return Termicap.XTVERSION.XTVERSION_Result is
   begin
      return (Status => Termicap.XTVERSION.Timeout);
   end Timeout_XTV;

   --  Malformed response -> stay on the passive Likely_Supported.
   function Parse_Error_XTV return Termicap.XTVERSION.XTVERSION_Result is
   begin
      return (Status => Termicap.XTVERSION.Parse_Error);
   end Parse_Error_XTV;

   --  Returns True when the UTF-8 byte representation of S contains the pattern P.
   function Contains (S : UTF8; P : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (S, P) > 0;
   end Contains;

   --  OSC 8 introducer: ESC ] 8 ; ;
   function OSC_8_Open return String is
      ESC_Char : constant Character := Character'Val (16#1B#);
   begin
      return [ESC_Char, ']', '8', ';', ';'];
   end OSC_8_Open;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-030)
   procedure Test_Fallback_Plain_Text_Exists (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-030)
   procedure Test_Fallback_Text_Then_URL_Exists (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-031)
   procedure Test_Hyperlink_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Supported_Emits_OSC_8 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Likely_Supported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Supported_Non_TTY_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Unknown_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Unsupported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-033)
   procedure Test_Hyperlink_OSC_8_Contains_URL (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-033)
   procedure Test_Hyperlink_OSC_8_Contains_Label (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-034)
   procedure Test_Fallback_Plain_Text_Returns_Label (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-035)
   procedure Test_Fallback_Text_Then_URL_Format (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_Valid_URL_No_Controls (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_URL_With_Control_Char_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_URL_With_ESC_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Valid_URL_Is_Ok (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Control_Char_Returns_Err (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Unsupported_Is_Ok_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Non_TTY_Is_Ok_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Known_Good_Promotes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Timeout_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Parse_Error_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Wrong_Terminal_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Non_TTY_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Unsupported_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Unknown_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Stderr_Destination (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Link_Reserve_Osc8_Is_14 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Link_Reserve_Text_Then_URL_Is_3 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Link_Reserve_Plain_Text_Is_0 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hyperlink_Length_Osc8 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hyperlink_Length_Text_Then_URL (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Try_Hyperlink_Length_Osc8 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Try_Hyperlink_Length_Fallbacks (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Hyperlink_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Hyperlink Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Hyperlink_Test) is
   begin
      --  Fallback enum
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Plain_Text_Exists'Access,
          AUnit.Format ("Hyperlink_Fallback Plain_Text value exists"))); --  @relation(FUNC-STYLE-030)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Text_Then_URL_Exists'Access,
          AUnit.Format ("Hyperlink_Fallback Text_Then_URL value exists"))); --  @relation(FUNC-STYLE-030)

      --  Signature
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Returns_String_Type'Access,
          AUnit.Format ("Hyperlink returns UTF8"))); --  @relation(FUNC-STYLE-031)

      --  Four-state classification
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Supported_Emits_OSC_8'Access,
          AUnit.Format ("Hyperlink: Supported emits OSC 8"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Likely_Supported_Falls_Back'Access,
          AUnit.Format ("Hyperlink: Likely_Supported falls back (no OSC 8)"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Supported_Non_TTY_Falls_Back'Access,
          AUnit.Format ("Hyperlink: Supported on a non-TTY falls back (no OSC 8)"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Unknown_Falls_Back'Access,
          AUnit.Format ("Hyperlink: Unknown falls back (no OSC 8)"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Unsupported_Falls_Back'Access,
          AUnit.Format ("Hyperlink: Unsupported falls back (no OSC 8)"))); --  @relation(FUNC-STYLE-032)

      --  OSC 8 encoding
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_OSC_8_Contains_URL'Access,
          AUnit.Format ("Hyperlink OSC 8 output contains URL text"))); --  @relation(FUNC-STYLE-033)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_OSC_8_Contains_Label'Access,
          AUnit.Format ("Hyperlink OSC 8 output contains label text"))); --  @relation(FUNC-STYLE-033)

      --  Fallback policies
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Plain_Text_Returns_Label'Access,
          AUnit.Format ("Hyperlink Plain_Text fallback returns label unchanged"))); --  @relation(FUNC-STYLE-034)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Text_Then_URL_Format'Access,
          AUnit.Format ("Hyperlink Text_Then_URL fallback returns label (url)"))); --  @relation(FUNC-STYLE-035)

      --  URL validation
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Valid_URL_No_Controls'Access,
          AUnit.Format ("Hyperlink: valid URL with no control chars succeeds"))); --  @relation(FUNC-STYLE-036)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_URL_With_Control_Char_Falls_Back'Access,
          AUnit.Format ("Hyperlink: URL with C0 control char falls back"))); --  @relation(FUNC-STYLE-036)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_URL_With_ESC_Falls_Back'Access,
          AUnit.Format ("Hyperlink: URL with ESC byte falls back"))); --  @relation(FUNC-STYLE-036)

      --  Try_Hyperlink
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Valid_URL_Is_Ok'Access,
          AUnit.Format ("Try_Hyperlink: valid URL returns Ok"))); --  @relation(FUNC-STYLE-037)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Control_Char_Returns_Err'Access,
          AUnit.Format ("Try_Hyperlink: C0 control in URL returns Err"))); --  @relation(FUNC-STYLE-037)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Unsupported_Is_Ok_Fallback'Access,
          AUnit.Format ("Try_Hyperlink: Unsupported returns Ok with fallback text"))); --  @relation(FUNC-STYLE-037)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Non_TTY_Is_Ok_Fallback'Access,
          AUnit.Format ("Try_Hyperlink: Supported on a non-TTY returns Ok fallback"))); --  @relation(FUNC-STYLE-037)

      --  Destination-plus-detection decision (W1-RE3, pure seam)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Known_Good_Promotes'Access,
          AUnit.Format
            ("Refine_For_Destination: known-good terminal promotes to Supported"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Timeout_Stays_Likely'Access,
          AUnit.Format ("Refine_For_Destination: timeout keeps Likely_Supported"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Parse_Error_Stays_Likely'Access,
          AUnit.Format ("Refine_For_Destination: parse error keeps Likely_Supported"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Wrong_Terminal_Stays_Likely'Access,
          AUnit.Format
            ("Refine_For_Destination: unknown terminal keeps Likely_Supported"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Non_TTY_No_Query'Access,
          AUnit.Format
            ("Refine_For_Destination: non-TTY is not confirmed and falls back"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Unsupported_No_Query'Access,
          AUnit.Format ("Refine_For_Destination: Unsupported passive is not confirmed"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Unknown_No_Query'Access,
          AUnit.Format ("Refine_For_Destination: Unknown passive is not confirmed"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refine_Stderr_Destination'Access,
          AUnit.Format ("Refine_For_Destination: confirmed stderr destination emits"))); --  @relation(FUNC-STYLE-032)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Link_Reserve_Osc8_Is_14'Access,
          AUnit.Format ("Link_Reserve is 14 under OSC 8"))); --  @relation(llr_27_style_hyperlink.9)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Link_Reserve_Text_Then_URL_Is_3'Access,
          AUnit.Format ("Link_Reserve is 3 for the Text_Then_URL fallback"))); --  @relation(llr_27_style_hyperlink.9)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Link_Reserve_Plain_Text_Is_0'Access,
          AUnit.Format ("Link_Reserve is 0 for the Plain_Text fallback"))); --  @relation(llr_27_style_hyperlink.9)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Length_Osc8'Access,
          AUnit.Format ("Hyperlink length is label + URL + 14 under OSC 8"))); --  @relation(llr_27_style_hyperlink.10)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hyperlink_Length_Text_Then_URL'Access,
          AUnit.Format ("Hyperlink length under fallbacks"))); --  @relation(llr_27_style_hyperlink.10)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Length_Osc8'Access,
          AUnit.Format ("Try_Hyperlink Ok length under OSC 8"))); --  @relation(llr_27_style_hyperlink.10)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Try_Hyperlink_Length_Fallbacks'Access,
          AUnit.Format ("Try_Hyperlink Ok length under fallbacks"))); --  @relation(llr_27_style_hyperlink.10)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-030)
   procedure Test_Fallback_Plain_Text_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.1
      pragma Unreferenced (T);
      --  Compile-time structural test: Plain_Text is a valid Hyperlink_Fallback value.
      Policy : constant Style.Hyperlink_Fallback := Style.Plain_Text;
   begin
      pragma Compile_Time_Error (Policy /= Style.Plain_Text, "Hyperlink_Fallback must have a Plain_Text value");
   end Test_Fallback_Plain_Text_Exists;

   --  @relation(FUNC-STYLE-030)
   procedure Test_Fallback_Text_Then_URL_Exists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.1
      pragma Unreferenced (T);
      Policy : constant Style.Hyperlink_Fallback := Style.Text_Then_URL;
   begin
      pragma Compile_Time_Error (Policy /= Style.Text_Then_URL, "Hyperlink_Fallback must have a Text_Then_URL value");
      pragma Compile_Time_Error (Policy = Style.Plain_Text, "Text_Then_URL must differ from Plain_Text");
   end Test_Fallback_Text_Then_URL_Exists;

   --  @relation(FUNC-STYLE-031)
   procedure Test_Hyperlink_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.2
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "example";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Unsupported_Caps);
   begin
      --  With Unsupported + default Plain_Text fallback → returns Label
      Assert (Output = Label, "Hyperlink with Unsupported caps must return label text");
   end Test_Hyperlink_Returns_String_Type;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Supported_Emits_OSC_8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "click me";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert (Contains (Output, OSC_8_Open), "Hyperlink with Supported caps must emit OSC 8 introducer");
   end Test_Hyperlink_Supported_Emits_OSC_8;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Likely_Supported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      --  A passive TERM heuristic is not a detected capability: only
      --  Supported (positive detection) may emit OSC 8.
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "click";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Likely_Caps);
   begin
      Assert (not Contains (Output, OSC_8_Open), "Hyperlink with Likely_Supported caps must NOT emit OSC 8");
      Assert (Output = Label, "Hyperlink with Likely_Supported caps must return the plain label");
   end Test_Hyperlink_Likely_Supported_Falls_Back;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Supported_Non_TTY_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      --  Even a positively detected terminal does not receive OSC 8 when the
      --  destination is not a TTY (its bytes would be captured or redirected).
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "click";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Non_TTY_Caps);
   begin
      Assert (not Contains (Output, OSC_8_Open), "Hyperlink with a non-TTY destination must NOT emit OSC 8");
      Assert (Output = Label, "Hyperlink with a non-TTY destination must return the plain label");
   end Test_Hyperlink_Supported_Non_TTY_Falls_Back;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Unknown_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      --  FUNC-STYLE-032(c): Unknown is conservative — treated as Unsupported.
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "label";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Unknown_Caps);
   begin
      Assert (not Contains (Output, OSC_8_Open), "Hyperlink with Unknown caps must NOT emit OSC 8");
   end Test_Hyperlink_Unknown_Falls_Back;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Hyperlink_Unsupported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "label";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Unsupported_Caps);
   begin
      Assert (not Contains (Output, OSC_8_Open), "Hyperlink with Unsupported caps must NOT emit OSC 8");
   end Test_Hyperlink_Unsupported_Falls_Back;

   --  @relation(FUNC-STYLE-033)
   procedure Test_Hyperlink_OSC_8_Contains_URL (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.4
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://ada-lang.io";
      Label  : constant UTF8 := "Ada";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert (Contains (Output, String'("https://ada-lang.io")), "OSC 8 output must embed the URL text");
   end Test_Hyperlink_OSC_8_Contains_URL;

   --  @relation(FUNC-STYLE-033)
   procedure Test_Hyperlink_OSC_8_Contains_Label (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.4
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://ada-lang.io";
      Label  : constant UTF8 := "Ada Language";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert
        (Contains (Output, String'("Ada Language")),
         "OSC 8 output must embed the label text between the open and close sequences");
   end Test_Hyperlink_OSC_8_Contains_Label;

   --  @relation(FUNC-STYLE-034)
   procedure Test_Fallback_Plain_Text_Returns_Label (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.5
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "just the label";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Unsupported_Caps, Style.Plain_Text);
   begin
      Assert (Output = Label, "Plain_Text fallback must return Label unchanged");
   end Test_Fallback_Plain_Text_Returns_Label;

   --  @relation(FUNC-STYLE-035)
   procedure Test_Fallback_Text_Then_URL_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.6
      pragma Unreferenced (T);
      URL      : constant UTF8 := "https://example.com";
      Label    : constant UTF8 := "visit here";
      Output   : constant UTF8 := Style.Hyperlink (URL, Label, Make_Unsupported_Caps, Style.Text_Then_URL);
      Expected : constant UTF8 := "visit here (https://example.com)";
   begin
      Assert (Output = Expected, "Text_Then_URL fallback must return '<Label> (<URL>)'");
   end Test_Fallback_Text_Then_URL_Format;

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_Valid_URL_No_Controls (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.7
      pragma Unreferenced (T);
      --  A URL with only printable characters must succeed on Supported caps.
      URL    : constant UTF8 := "https://example.com/path?q=1&r=2";
      Label  : constant UTF8 := "link";
      Output : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert (Contains (Output, OSC_8_Open), "Valid URL with no control chars must emit OSC 8");
   end Test_Hyperlink_Valid_URL_No_Controls;

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_URL_With_Control_Char_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.7
      pragma Unreferenced (T);
      --  Inject a NUL byte (C0 control) into the URL — must trigger fallback.
      NUL     : constant Character := Character'Val (0);
      Bad_URL : constant UTF8 := "https://exa" & NUL & "mple.com";
      Label   : constant UTF8 := "bad link";
      Output  : constant UTF8 := Style.Hyperlink (Bad_URL, Label, Make_Supported_Caps, Style.Plain_Text);
   begin
      Assert (not Contains (Output, OSC_8_Open), "URL with C0 control char must NOT emit OSC 8");
      --  Plain_Text fallback → must return label
      Assert (Output = Label, "URL with C0 control char must fall back to Plain_Text (return label)");
   end Test_Hyperlink_URL_With_Control_Char_Falls_Back;

   --  @relation(FUNC-STYLE-036)
   procedure Test_Hyperlink_URL_With_ESC_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.7
      pragma Unreferenced (T);
      --  ESC (0x1B) is itself a C0 control character, so it also triggers the
      --  validation rule (a) and falls back.
      ESC_Char : constant Character := Character'Val (16#1B#);
      Bad_URL  : constant UTF8 := "https://ex" & ESC_Char & "ample.com";
      Label    : constant UTF8 := "esc link";
      Output   : constant UTF8 := Style.Hyperlink (Bad_URL, Label, Make_Supported_Caps, Style.Plain_Text);
   begin
      Assert (not Contains (Output, OSC_8_Open), "URL with ESC byte must NOT emit OSC 8");
      Assert (Output = Label, "URL with ESC byte must fall back to Plain_Text (return label)");
   end Test_Hyperlink_URL_With_ESC_Falls_Back;

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Valid_URL_Is_Ok (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.8
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "example";
      Result : constant Style.Hyperlink_Result := Style.Try_Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert (Style.Is_Ok (Result), "Try_Hyperlink with valid URL on Supported caps must return Ok");
      declare
         Output : constant UTF8 := Style.Get_Value (Result);
      begin
         Assert (Contains (Output, OSC_8_Open), "Try_Hyperlink Ok value must contain OSC 8 sequence");
      end;
   end Test_Try_Hyperlink_Valid_URL_Is_Ok;

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Control_Char_Returns_Err (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.8
      pragma Unreferenced (T);
      BEL     : constant Character := Character'Val (16#07#);
      Bad_URL : constant UTF8 := "https://ex" & BEL & "ample.com";
      Label   : constant UTF8 := "bad";
      Result  : constant Style.Hyperlink_Result := Style.Try_Hyperlink (Bad_URL, Label, Make_Supported_Caps);
   begin
      Assert (not Style.Is_Ok (Result), "Try_Hyperlink with BEL in URL must return Err");
   end Test_Try_Hyperlink_Control_Char_Returns_Err;

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Unsupported_Is_Ok_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.8
      pragma Unreferenced (T);
      --  FUNC-STYLE-037(c): Unsupported is not an error — returns Ok(fallback).
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "label";
      Result : constant Style.Hyperlink_Result := Style.Try_Hyperlink (URL, Label, Make_Unsupported_Caps);
   begin
      Assert (Style.Is_Ok (Result), "Try_Hyperlink with Unsupported caps must return Ok (not Err)");
   end Test_Try_Hyperlink_Unsupported_Is_Ok_Fallback;

   --  @relation(FUNC-STYLE-037)
   procedure Test_Try_Hyperlink_Non_TTY_Is_Ok_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.8
      pragma Unreferenced (T);
      --  A non-TTY destination is not a URL fault: the emission gate closes,
      --  the result is Ok with the fallback text (same gate as Hyperlink).
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "label";
      Result : constant Style.Hyperlink_Result := Style.Try_Hyperlink (URL, Label, Make_Supported_Non_TTY_Caps);
   begin
      Assert (Style.Is_Ok (Result), "Try_Hyperlink on a non-TTY must return Ok (not Err)");
      declare
         Output : constant UTF8 := Style.Get_Value (Result);
      begin
         Assert (not Contains (Output, OSC_8_Open), "Try_Hyperlink on a non-TTY must NOT emit OSC 8");
         Assert (Output = Label, "Try_Hyperlink on a non-TTY must return the plain label");
      end;
   end Test_Try_Hyperlink_Non_TTY_Is_Ok_Fallback;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Known_Good_Promotes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Caps, True, Known_Good_XTV);
   begin
      Assert
        (Style.Needs_Confirmation (Make_Likely_Caps.Hyperlinks, True),
         "a Likely_Supported TTY destination warrants a query");
      Assert
        (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Supported, "known-good XTVERSION must promote to Supported");
      Assert (Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open), "promoted support must emit OSC 8");
   end Test_Refine_Known_Good_Promotes;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Timeout_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Caps, True, Timeout_XTV);
   begin
      Assert (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Likely_Supported, "a timeout must keep the passive value");
      Assert
        (not Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open), "an unconfirmed stream must not emit OSC 8");
   end Test_Refine_Timeout_Stays_Likely;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Parse_Error_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Caps, True, Parse_Error_XTV);
   begin
      Assert
        (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Likely_Supported, "a parse error must keep the passive value");
      Assert
        (not Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open), "an unconfirmed stream must not emit OSC 8");
   end Test_Refine_Parse_Error_Stays_Likely;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Wrong_Terminal_Stays_Likely (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Caps, True, Wrong_Terminal_XTV);
   begin
      Assert
        (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Likely_Supported,
         "a terminal outside the known-good table must keep the passive value");
      Assert
        (not Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open), "an unresolved terminal must not emit OSC 8");
   end Test_Refine_Wrong_Terminal_Stays_Likely;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Non_TTY_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Non_TTY_Caps, False, Known_Good_XTV);
   begin
      Assert
        (not Style.Needs_Confirmation (Make_Likely_Non_TTY_Caps.Hyperlinks, False),
         "a non-TTY destination must not warrant a query");
      Assert
        (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Likely_Supported,
         "a non-TTY destination keeps the passive value");
      Assert
        (not Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open), "a non-TTY destination must not emit OSC 8");
   end Test_Refine_Non_TTY_No_Query;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Unsupported_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Unsupported_Caps, True, Known_Good_XTV);
   begin
      Assert
        (not Style.Needs_Confirmation (Make_Unsupported_Caps.Hyperlinks, True),
         "Unsupported passive must not warrant a query");
      Assert (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Unsupported, "Unsupported must be left untouched");
   end Test_Refine_Unsupported_No_Query;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Unknown_No_Query (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Unknown_Caps, True, Known_Good_XTV);
   begin
      Assert
        (not Style.Needs_Confirmation (Make_Unknown_Caps.Hyperlinks, True), "Unknown passive must not warrant a query");
      Assert (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Unknown, "Unknown must be left untouched");
   end Test_Refine_Unknown_No_Query;

   --  @relation(FUNC-STYLE-032)
   procedure Test_Refine_Stderr_Destination (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.3
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "click";
      Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Style.Refine_For_Destination (Make_Likely_Stderr_Caps, True, Known_Good_XTV);
   begin
      Assert (Caps.Hyperlinks.Support = Termicap.Hyperlinks.Supported, "the stderr destination must be confirmed");
      Assert
        (Contains (Style.Hyperlink (URL, Label, Caps, Stream => Termicap.TTY.Stderr), OSC_8_Open),
         "a confirmed stderr TTY destination must emit OSC 8");
      Assert
        (not Contains (Style.Hyperlink (URL, Label, Caps), OSC_8_Open),
         "stdout is not a TTY here, so the default stdout stream must fall back");
   end Test_Refine_Stderr_Destination;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   procedure Test_Link_Reserve_Osc8_Is_14 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.9
      pragma Unreferenced (T);
      URL : constant UTF8 := "https://example.com";
   begin
      Assert
        (Style.Link_Reserve (URL, Make_Supported_Caps, Fallback_Policy => Style.Plain_Text) = 14,
         "Link_Reserve must be 14 when the OSC 8 sequence is emitted");
   end Test_Link_Reserve_Osc8_Is_14;

   procedure Test_Link_Reserve_Text_Then_URL_Is_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.9
      pragma Unreferenced (T);
      URL : constant UTF8 := "https://example.com";
   begin
      Assert
        (Style.Link_Reserve (URL, Make_Likely_Caps, Fallback_Policy => Style.Text_Then_URL) = 3,
         "Link_Reserve must be 3 for the Text_Then_URL fallback on Likely caps");
      Assert
        (Style.Link_Reserve (URL, Make_Supported_Non_TTY_Caps, Fallback_Policy => Style.Text_Then_URL) = 3,
         "Link_Reserve must be 3 when the destination is not a TTY");
   end Test_Link_Reserve_Text_Then_URL_Is_3;

   procedure Test_Link_Reserve_Plain_Text_Is_0 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.9
      pragma Unreferenced (T);
      URL     : constant UTF8 := "https://example.com";
      URL_Bad : constant UTF8 := "https://a" & Character'Val (7) & "b";
   begin
      Assert
        (Style.Link_Reserve (URL, Make_Likely_Caps, Fallback_Policy => Style.Plain_Text) = 0,
         "Link_Reserve must be 0 for the Plain_Text fallback on Likely caps");
      Assert
        (Style.Link_Reserve (URL_Bad, Make_Supported_Caps, Fallback_Policy => Style.Plain_Text) = 0,
         "Link_Reserve must be 0 for an invalid URL with Plain_Text");
   end Test_Link_Reserve_Plain_Text_Is_0;

   procedure Test_Hyperlink_Length_Osc8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.10
      pragma Unreferenced (T);
      URL      : constant UTF8 := "https://example.com";
      Label    : constant UTF8 := "example";
      Out_Text : constant UTF8 := Style.Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert
        (Out_Text'Length = Label'Length + URL'Length + 14, "Hyperlink length must be label + URL + 14 under OSC 8");
   end Test_Hyperlink_Length_Osc8;

   procedure Test_Hyperlink_Length_Text_Then_URL (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.10
      pragma Unreferenced (T);
      URL   : constant UTF8 := "https://example.com";
      Label : constant UTF8 := "example";
   begin
      Assert
        (Style.Hyperlink (URL, Label, Make_Likely_Caps, Style.Text_Then_URL)'Length = Label'Length + URL'Length + 3,
         "Hyperlink length must be label + URL + 3 for Text_Then_URL");
      Assert
        (Style.Hyperlink (URL, Label, Make_Likely_Caps, Style.Plain_Text)'Length = Label'Length,
         "Hyperlink length must be the label length for Plain_Text");
   end Test_Hyperlink_Length_Text_Then_URL;

   procedure Test_Try_Hyperlink_Length_Osc8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.10
      pragma Unreferenced (T);
      URL    : constant UTF8 := "https://example.com";
      Label  : constant UTF8 := "example";
      Result : constant Style.Hyperlink_Result := Style.Try_Hyperlink (URL, Label, Make_Supported_Caps);
   begin
      Assert (Style.Is_Ok (Result), "Try_Hyperlink with a valid URL must return Ok");
      Assert
        (Style.Get_Value (Result)'Length = Label'Length + URL'Length + 14,
         "Try_Hyperlink Ok length must be label + URL + 14 under OSC 8");
   end Test_Try_Hyperlink_Length_Osc8;

   procedure Test_Try_Hyperlink_Length_Fallbacks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_27_style_hyperlink.10
      pragma Unreferenced (T);
      URL        : constant UTF8 := "https://example.com";
      Label      : constant UTF8 := "example";
      Text_Then  : constant Style.Hyperlink_Result :=
        Style.Try_Hyperlink (URL, Label, Make_Likely_Caps, Style.Text_Then_URL);
      Plain_Only : constant Style.Hyperlink_Result :=
        Style.Try_Hyperlink (URL, Label, Make_Likely_Caps, Style.Plain_Text);
   begin
      Assert (Style.Is_Ok (Text_Then), "Try_Hyperlink with Text_Then_URL must return Ok");
      Assert
        (Style.Get_Value (Text_Then)'Length = Label'Length + URL'Length + 3,
         "Try_Hyperlink Ok length must be label + URL + 3 for Text_Then_URL");
      Assert (Style.Is_Ok (Plain_Only), "Try_Hyperlink with Plain_Text must return Ok");
      Assert
        (Style.Get_Value (Plain_Only)'Length = Label'Length,
         "Try_Hyperlink Ok length must be the label length for Plain_Text");
   end Test_Try_Hyperlink_Length_Fallbacks;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Hyperlink_Test_Access := new Hyperlink_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Hyperlink_Tests;
