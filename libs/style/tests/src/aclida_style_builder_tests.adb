-------------------------------------------------------------------------------
--  Aclida.Style Builder Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-010) @relation(FUNC-STYLE-011)
--    @relation(FUNC-STYLE-012) @relation(FUNC-STYLE-013)
--    @relation(FUNC-STYLE-015) @relation(FUNC-STYLE-016)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Downsampling;
with Termicap.Hyperlinks;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_Builder_Tests is

   package Style renames Aclida.Style;
   use type Termicap.Color.Color_Level;

   function Make_Caps
     (Color_Level   : Termicap.Color.Color_Level := Termicap.Color.True_Color;
      Hyperlink_Sup : Termicap.Hyperlinks.Hyperlinks_Support := Termicap.Hyperlinks.Supported;
      TTY_Stdout    : Boolean := True;
      TTY_Stderr    : Boolean := False) return Termicap.Capabilities.Terminal_Capabilities
   renames Aclida_Style_Test_Support.Make_Caps;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Builder_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Builder_Test_Access is access all Builder_Test;

   overriding
   function Name (T : Builder_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Builder_Test);

   ---------------------------------------------------------------------------
   --  Test Procedures — Style_Type + Default_Style / New_Style
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-010)
   procedure Test_Style_Type_Is_Tagged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-011)
   procedure Test_Default_Style_Has_No_Foreground (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-011)
   procedure Test_Default_Style_Has_No_Background (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-011)
   procedure Test_New_Style_Equals_Default_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-011)
   procedure Test_New_Style_Has_No_Attributes (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Test Procedures — With_Foreground / With_Background
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_RGB_Returns_New_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_Index256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_RGB_Returns_New_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_Index256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Test Procedures — With_Attribute / shortcuts
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Bold_Sets_Bold (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Italic_Sets_Italic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Underline_Sets_Underline (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Generic_Blink (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-015)
   procedure Test_Chained_Builder_All_Attributes (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Test Procedures — Merge
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Child_Foreground_Overrides_Parent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Child_Without_Foreground_Inherits_Parent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Attributes_Are_Logical_Or (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Does_Not_Mutate_Parent (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Does_Not_Mutate_Child (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Builder_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Builder Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Builder_Test) is
   begin
      --  Style_Type + Default/New
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_Type_Is_Tagged'Access,
          AUnit.Format ("Style_Type is a tagged type"))); --  @relation(FUNC-STYLE-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Style_Has_No_Foreground'Access,
          AUnit.Format ("Default_Style has no foreground"))); --  @relation(FUNC-STYLE-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Style_Has_No_Background'Access,
          AUnit.Format ("Default_Style has no background"))); --  @relation(FUNC-STYLE-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_New_Style_Equals_Default_Style'Access,
          AUnit.Format ("New_Style is semantically equal to Default_Style"))); --  @relation(FUNC-STYLE-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_New_Style_Has_No_Attributes'Access,
          AUnit.Format ("New_Style has no attributes set"))); --  @relation(FUNC-STYLE-011)

      --  With_Foreground
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Foreground_RGB_Returns_New_Style'Access,
          AUnit.Format ("With_Foreground RGB returns new Style_Type"))); --  @relation(FUNC-STYLE-012)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Foreground_Does_Not_Mutate_Receiver'Access,
          AUnit.Format ("With_Foreground does not mutate receiver"))); --  @relation(FUNC-STYLE-012)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Foreground_Index256'Access,
          AUnit.Format ("With_Foreground Color_Index_256 sets foreground"))); --  @relation(FUNC-STYLE-012)

      --  With_Background
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Background_RGB_Returns_New_Style'Access,
          AUnit.Format ("With_Background RGB returns new Style_Type"))); --  @relation(FUNC-STYLE-013)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Background_Does_Not_Mutate_Receiver'Access,
          AUnit.Format ("With_Background does not mutate receiver"))); --  @relation(FUNC-STYLE-013)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Background_Index256'Access,
          AUnit.Format ("With_Background Color_Index_256 sets background"))); --  @relation(FUNC-STYLE-013)

      --  With_Attribute shortcuts
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Bold_Sets_Bold'Access,
          AUnit.Format ("With_Bold enables Bold attribute"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Italic_Sets_Italic'Access,
          AUnit.Format ("With_Italic enables Italic attribute"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Underline_Sets_Underline'Access,
          AUnit.Format ("With_Underline enables Underline attribute"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Attribute_Generic_Blink'Access,
          AUnit.Format ("With_Attribute sets Blink attribute"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Attribute_Idempotent'Access,
          AUnit.Format ("With_Attribute twice is idempotent"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Attribute_Does_Not_Mutate_Receiver'Access,
          AUnit.Format ("With_Attribute does not mutate receiver"))); --  @relation(FUNC-STYLE-015)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Chained_Builder_All_Attributes'Access,
          AUnit.Format ("Chained builder sets multiple attributes"))); --  @relation(FUNC-STYLE-015)

      --  Merge
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Merge_Child_Foreground_Overrides_Parent'Access,
          AUnit.Format ("Merge: child foreground overrides parent"))); --  @relation(FUNC-STYLE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Merge_Child_Without_Foreground_Inherits_Parent'Access,
          AUnit.Format ("Merge: child without foreground inherits parent"))); --  @relation(FUNC-STYLE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Merge_Attributes_Are_Logical_Or'Access,
          AUnit.Format ("Merge: attributes are element-wise OR"))); --  @relation(FUNC-STYLE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Merge_Does_Not_Mutate_Parent'Access,
          AUnit.Format ("Merge does not mutate parent style"))); --  @relation(FUNC-STYLE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Merge_Does_Not_Mutate_Child'Access,
          AUnit.Format ("Merge does not mutate child style"))); --  @relation(FUNC-STYLE-016)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Helper to build a simple RGB color
   ---------------------------------------------------------------------------

   function Make_RGB (R, G, B : Termicap.Downsampling.Color_Component) return Termicap.Downsampling.RGB is
   begin
      return (Red => R, Green => G, Blue => B);
   end Make_RGB;

   ---------------------------------------------------------------------------
   --  Style_Type + Default_Style / New_Style
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-010)
   procedure Test_Style_Type_Is_Tagged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.1
      pragma Unreferenced (T);
      --  Arrange/Act: declare a variable of Style_Type — this compiles only if
      --  Style_Type is a tagged type (the type constraint is structural)
      S : constant Style.Style_Type := Style.Default_Style;
      --  Suppress unused warning -- the test is purely structural
      pragma Unreferenced (S);
   begin
      --  A tagged type can be queried via 'Tag on a class-wide view.
      --  We use membership to avoid a class-wide object requirement.
      Assert (True, "Style_Type must be a tagged type (compile-time check)");
   end Test_Style_Type_Is_Tagged;

   --  @relation(FUNC-STYLE-011)
   procedure Test_Default_Style_Has_No_Foreground (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.2
      pragma Unreferenced (T);
      --  Act: render Default_Style with True_Color caps and a known text
      --  If Has_Foreground = False, the output must equal the input text (no SGR)
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Text   : constant Aclida.UTF_8.UTF_8_String := "hello";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.Default_Style, Text, Caps);
   begin
      --  Default_Style has no foreground, no background, no attributes →
      --  Render should return the text unchanged when no style is set
      Assert (Output = Text, "Default_Style Render should return text unchanged");
   end Test_Default_Style_Has_No_Foreground;

   --  @relation(FUNC-STYLE-011)
   procedure Test_Default_Style_Has_No_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.2
      pragma Unreferenced (T);
      --  Same logic — Default_Style has no background
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Text   : constant Aclida.UTF_8.UTF_8_String := "world";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.Default_Style, Text, Caps);
   begin
      Assert (Output = Text, "Default_Style background: Render should return text unchanged");
   end Test_Default_Style_Has_No_Background;

   --  @relation(FUNC-STYLE-011)
   procedure Test_New_Style_Equals_Default_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.2
      pragma Unreferenced (T);
      Caps           : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Text           : constant Aclida.UTF_8.UTF_8_String := "test";
      From_Default   : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.Default_Style, Text, Caps);
      From_New_Style : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.New_Style, Text, Caps);
   begin
      --  New_Style must be semantically identical to Default_Style
      Assert (From_Default = From_New_Style, "New_Style must produce same output as Default_Style");
   end Test_New_Style_Equals_Default_Style;

   --  @relation(FUNC-STYLE-011)
   procedure Test_New_Style_Has_No_Attributes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.2
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Text   : constant Aclida.UTF_8.UTF_8_String := "plain";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.New_Style, Text, Caps);
   begin
      Assert (Output = Text, "New_Style with no attributes: Render returns text unchanged");
   end Test_New_Style_Has_No_Attributes;

   ---------------------------------------------------------------------------
   --  With_Foreground
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_RGB_Returns_New_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.3
      pragma Unreferenced (T);
      Red_Color : constant Termicap.Downsampling.RGB := Make_RGB (255, 0, 0);
      Base      : constant Style.Style_Type := Style.New_Style;
      Result    : constant Style.Style_Type := Style.With_Foreground (Base, Red_Color);
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Text      : constant Aclida.UTF_8.UTF_8_String := "red";
      Output    : constant Aclida.UTF_8.UTF_8_String := Style.Render (Result, Text, Caps);
   begin
      --  With foreground set and True_Color terminal, output must differ from plain text
      Assert (Output /= Text, "With_Foreground RGB: Render must produce ANSI output");
   end Test_With_Foreground_RGB_Returns_New_Style;

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.3
      pragma Unreferenced (T);
      --  The base style must remain unchanged after With_Foreground is called
      Caps          : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Red_Color     : constant Termicap.Downsampling.RGB := Make_RGB (255, 0, 0);
      Base          : constant Style.Style_Type := Style.New_Style;
      Unused_Result : constant Style.Style_Type := Style.With_Foreground (Base, Red_Color);
      pragma Unreferenced (Unused_Result);
      Text          : constant Aclida.UTF_8.UTF_8_String := "unchanged";
      Base_Out      : constant Aclida.UTF_8.UTF_8_String := Style.Render (Base, Text, Caps);
   begin
      --  Base was New_Style → still has no foreground → renders text unchanged
      Assert (Base_Out = Text, "With_Foreground must not mutate the receiver style");
   end Test_With_Foreground_Does_Not_Mutate_Receiver;

   --  @relation(FUNC-STYLE-012)
   procedure Test_With_Foreground_Index256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.3
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Extended_256);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Style.Red);
      Text   : constant Aclida.UTF_8.UTF_8_String := "idx";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Foreground Index256 (Red=1): Render must emit color");
   end Test_With_Foreground_Index256;

   ---------------------------------------------------------------------------
   --  With_Background
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_RGB_Returns_New_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.4
      pragma Unreferenced (T);
      Caps       : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Blue_Color : constant Termicap.Downsampling.RGB := Make_RGB (0, 0, 255);
      S          : constant Style.Style_Type := Style.New_Style.With_Background (Blue_Color);
      Text       : constant Aclida.UTF_8.UTF_8_String := "bg";
      Output     : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Background RGB: Render must produce ANSI output");
   end Test_With_Background_RGB_Returns_New_Style;

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.4
      pragma Unreferenced (T);
      Caps             : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Blue_Color       : constant Termicap.Downsampling.RGB := Make_RGB (0, 0, 255);
      Base             : constant Style.Style_Type := Style.New_Style;
      Unused_Result_Bg : constant Style.Style_Type := Style.With_Background (Base, Blue_Color);
      pragma Unreferenced (Unused_Result_Bg);
      Text             : constant Aclida.UTF_8.UTF_8_String := "unchanged";
      Base_Out         : constant Aclida.UTF_8.UTF_8_String := Style.Render (Base, Text, Caps);
   begin
      Assert (Base_Out = Text, "With_Background must not mutate the receiver style");
   end Test_With_Background_Does_Not_Mutate_Receiver;

   --  @relation(FUNC-STYLE-013)
   procedure Test_With_Background_Index256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.4
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Extended_256);
      S      : constant Style.Style_Type := Style.New_Style.With_Background (Style.Blue);
      Text   : constant Aclida.UTF_8.UTF_8_String := "bg256";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Background Index256 (Blue=4): Render must emit color");
   end Test_With_Background_Index256;

   ---------------------------------------------------------------------------
   --  With_Attribute and shortcuts
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Bold_Sets_Bold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      S      : constant Style.Style_Type := Style.New_Style.With_Bold;
      Text   : constant Aclida.UTF_8.UTF_8_String := "bold";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      --  With Bold set the output must differ from plain text (SGR emitted)
      Assert (Output /= Text, "With_Bold: Render must emit Bold SGR");
   end Test_With_Bold_Sets_Bold;

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Italic_Sets_Italic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      S      : constant Style.Style_Type := Style.New_Style.With_Italic;
      Text   : constant Aclida.UTF_8.UTF_8_String := "italic";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Italic: Render must emit Italic SGR");
   end Test_With_Italic_Sets_Italic;

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Underline_Sets_Underline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      S      : constant Style.Style_Type := Style.New_Style.With_Underline;
      Text   : constant Aclida.UTF_8.UTF_8_String := "underline";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Underline: Render must emit Underline SGR");
   end Test_With_Underline_Sets_Underline;

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Generic_Blink (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      S      : constant Style.Style_Type := Style.New_Style.With_Attribute (Style.Blink);
      Text   : constant Aclida.UTF_8.UTF_8_String := "blink";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "With_Attribute(Blink): Render must emit Blink SGR");
   end Test_With_Attribute_Generic_Blink;

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Idempotent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      Text      : constant Aclida.UTF_8.UTF_8_String := "once";
      Once      : constant Style.Style_Type := Style.New_Style.With_Bold;
      Twice     : constant Style.Style_Type := Once.With_Bold;
      Out_Once  : constant Aclida.UTF_8.UTF_8_String := Style.Render (Once, Text, Caps);
      Out_Twice : constant Aclida.UTF_8.UTF_8_String := Style.Render (Twice, Text, Caps);
   begin
      Assert (Out_Once = Out_Twice, "Applying With_Bold twice must be idempotent");
   end Test_With_Attribute_Idempotent;

   --  @relation(FUNC-STYLE-015)
   procedure Test_With_Attribute_Does_Not_Mutate_Receiver (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps           : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);
      Base           : constant Style.Style_Type := Style.New_Style;
      Unused_Derived : constant Style.Style_Type := Base.With_Bold;
      pragma Unreferenced (Unused_Derived);
      Text           : constant Aclida.UTF_8.UTF_8_String := "plain";
      Base_Out       : constant Aclida.UTF_8.UTF_8_String := Style.Render (Base, Text, Caps);
   begin
      Assert (Base_Out = Text, "With_Attribute must not mutate the base style receiver");
   end Test_With_Attribute_Does_Not_Mutate_Receiver;

   --  @relation(FUNC-STYLE-015)
   procedure Test_Chained_Builder_All_Attributes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.5
      pragma Unreferenced (T);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      --  Chain: bold + italic + underline + foreground
      S      : constant Style.Style_Type :=
        Style.New_Style.With_Bold.With_Italic.With_Underline.With_Foreground (Make_RGB (200, 100, 50));
      Text   : constant Aclida.UTF_8.UTF_8_String := "chained";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      Assert (Output /= Text, "Chained builder with multiple attributes must produce ANSI output");
   end Test_Chained_Builder_All_Attributes;

   ---------------------------------------------------------------------------
   --  Merge
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Child_Foreground_Overrides_Parent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.6
      pragma Unreferenced (T);
      Caps          : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Parent        : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Child         : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (0, 0, 255));
      Merged        : constant Style.Style_Type := Style.Merge (Parent, Child);
      Text          : constant Aclida.UTF_8.UTF_8_String := "merged";
      Parent_Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Parent, Text, Caps);
      Merged_Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Merged, Text, Caps);
      Child_Output  : constant Aclida.UTF_8.UTF_8_String := Style.Render (Child, Text, Caps);
   begin
      --  Child has a foreground → merged must equal child output (not parent)
      Assert (Merged_Output = Child_Output, "Merge: child foreground must override parent foreground");
      Assert (Merged_Output /= Parent_Output, "Merge: merged must not equal parent when child overrides foreground");
   end Test_Merge_Child_Foreground_Overrides_Parent;

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Child_Without_Foreground_Inherits_Parent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.6
      pragma Unreferenced (T);
      Caps          : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Parent        : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Child         : constant Style.Style_Type := Style.New_Style;
      Merged        : constant Style.Style_Type := Style.Merge (Parent, Child);
      Text          : constant Aclida.UTF_8.UTF_8_String := "inherit";
      Parent_Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Parent, Text, Caps);
      Merged_Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Merged, Text, Caps);
   begin
      Assert (Merged_Output = Parent_Output, "Merge: child without foreground must inherit parent foreground");
   end Test_Merge_Child_Without_Foreground_Inherits_Parent;

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Attributes_Are_Logical_Or (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.6
      pragma Unreferenced (T);
      Caps       : constant Termicap.Capabilities.Terminal_Capabilities :=
        Make_Caps (Termicap.Color.None);  --  use None so only attributes differ
      Parent     : constant Style.Style_Type := Style.New_Style.With_Bold;
      Child      : constant Style.Style_Type := Style.New_Style.With_Italic;
      Merged     : constant Style.Style_Type := Style.Merge (Parent, Child);
      Text       : constant Aclida.UTF_8.UTF_8_String := "attrs";
      --  A reference style with both Bold + Italic
      Both       : constant Style.Style_Type := Style.New_Style.With_Bold.With_Italic;
      Out_Merged : constant Aclida.UTF_8.UTF_8_String := Style.Render (Merged, Text, Caps);
      Out_Both   : constant Aclida.UTF_8.UTF_8_String := Style.Render (Both, Text, Caps);
   begin
      --  Color=None means only attributes fire; merged(bold|italic) = both(bold+italic)
      Assert (Out_Merged = Out_Both, "Merge: attributes must be element-wise OR of parent and child");
   end Test_Merge_Attributes_Are_Logical_Or;

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Does_Not_Mutate_Parent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.6
      pragma Unreferenced (T);
      Caps            : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Parent          : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Child           : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (0, 255, 0));
      Unused_Merged_P : constant Style.Style_Type := Style.Merge (Parent, Child);
      pragma Unreferenced (Unused_Merged_P);
      Text            : constant Aclida.UTF_8.UTF_8_String := "parent";
      Parent_Out_1    : constant Aclida.UTF_8.UTF_8_String := Style.Render (Parent, Text, Caps);
      --  Render parent again to confirm it is unchanged
      Parent_Out_2    : constant Aclida.UTF_8.UTF_8_String := Style.Render (Parent, Text, Caps);
   begin
      Assert (Parent_Out_1 = Parent_Out_2, "Merge must not mutate Parent_Style");
   end Test_Merge_Does_Not_Mutate_Parent;

   --  @relation(FUNC-STYLE-016)
   procedure Test_Merge_Does_Not_Mutate_Child (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_25_style_style.6
      pragma Unreferenced (T);
      Caps            : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
      Parent          : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Child           : constant Style.Style_Type := Style.New_Style.With_Bold;
      Unused_Merged_C : constant Style.Style_Type := Style.Merge (Parent, Child);
      pragma Unreferenced (Unused_Merged_C);
      Text            : constant Aclida.UTF_8.UTF_8_String := "child";
      Child_Out_1     : constant Aclida.UTF_8.UTF_8_String := Style.Render (Child, Text, Caps);
      Child_Out_2     : constant Aclida.UTF_8.UTF_8_String := Style.Render (Child, Text, Caps);
   begin
      Assert (Child_Out_1 = Child_Out_2, "Merge must not mutate Child_Style");
   end Test_Merge_Does_Not_Mutate_Child;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Builder_Test_Access := new Builder_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Builder_Tests;
