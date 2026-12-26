with Ada.Strings.Unbounded;
with String_Types;
with Aclida.Containers.String_Vectors;
with Aclida.Terminal;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida.CLI.Help Pipeline Tests - Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-013)
--    @relation(FUNC-HELP-014)
--    @relation(FUNC-HELP-020)
--    @relation(FUNC-HELP-021)

with Ada.Assertions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Arguments;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Help.Test_Seam;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.Errors;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;

with Aclida_Test_Terminal;

package body Aclida_Help_Pipeline_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Builder renames Aclida.CLI.Help.Builder;
   package Layout renames Aclida.CLI.Help.Layout;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Doc_Seam renames Aclida.CLI.Help.Test_Seam;
   package Term renames Aclida_Test_Terminal;
   package Help renames Aclida.CLI.Help;
   package Ari renames Aclida.CLI.Arity;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   --  Test category constants.  Category_Access references long-lived
   --  Category_Description records carrying their own descriptions.
   Connection_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category
       (Name => "Connection:", Description => "Options that control how the tool connects.");
   Output_Cat     : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category (Name => "Output:", Description => "Options that control output verbosity.");

   --  Make user-defined "=" on Options_Format_Config directly visible for
   --  infix comparisons in roundtrip assertions.
   use type Root.Options_Format_Config;

   use type Help.Section_Kind;
   use type Help.Annotation_Kind;

   --  Helper: create a minimal root command for tests.
   --
   --  The short description appears in the header (line 1: "testapp: ...").
   --  A distinct long description is set so Section_Description has its own
   --  rendered content; tests that need to assert on description content
   --  should reference the long description string.
   function Make_Test_Root return Root.Root_Command_Access is
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "testapp", Description => "A test application for help pipeline tests");
   begin
      Root.Set_Long_Description (R, "Extended help pipeline test description");
      return R;
   end Make_Test_Root;

   --  Helper: build a Command_Path with single element for root command.
   function Root_Path (R : Root.Root_Command_Access) return Cmd.Command_Path is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      return Path;
   end Root_Path;

   --  Helper: check plain String contains a substring.
   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Spec llr_12_help.15: the untrimmed rendered line must fit Width. The
   --  only permitted overrun is a line holding exactly one non-whitespace word
   --  whose own length exceeds Width; leading indentation must not push a
   --  fitting word over the width.
   function Line_Fits_Width (Line : String; Width : Positive) return Boolean is
      Word_Count   : Natural := 0;
      Longest_Word : Natural := 0;
      Current_Word : Natural := 0;
   begin
      if Line'Length <= Width then
         return True;
      end if;
      for C of Line loop
         if C = ' ' or else C = ASCII.HT then
            if Current_Word > 0 then
               Word_Count := Word_Count + 1;
               Longest_Word := Natural'Max (Longest_Word, Current_Word);
               Current_Word := 0;
            end if;
         else
            Current_Word := Current_Word + 1;
         end if;
      end loop;
      if Current_Word > 0 then
         Word_Count := Word_Count + 1;
         Longest_Word := Natural'Max (Longest_Word, Current_Word);
      end if;
      return Word_Count = 1 and then Longest_Word > Width;
   end Line_Fits_Width;

   ---------------------------------------------------------------------------
   --  Package-level renderer functions for tests that install custom renderers.
   --  These MUST be at library level because Help.Renderer_Func is an
   --  access-to-subprogram type with library-level accessibility.
   ---------------------------------------------------------------------------

   Custom_Usage_Sentinel : constant String := "CUSTOM_USAGE_SENTINEL_XYZ";
   Custom_Desc_Sentinel  : constant String := "DESCRIPTION_RENDERER_SENTINEL_ABC";
   Cleared_Desc_Sentinel : constant String := "CLEARED_SENTINEL_ZZZ";

   function Custom_Usage_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida_Test_Terminal.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      return Aclida.Terminal.Plain ((Custom_Usage_Sentinel & ASCII.LF));
   end Custom_Usage_Renderer;

   function Custom_Description_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida_Test_Terminal.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      return Aclida.Terminal.Plain ((Custom_Desc_Sentinel & ASCII.LF));
   end Custom_Description_Renderer;

   function Cleared_Desc_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida_Test_Terminal.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      return Aclida.Terminal.Plain ((Cleared_Desc_Sentinel & ASCII.LF));
   end Cleared_Desc_Renderer;

   --  W2-RL2 R1: a section renderer that raises, to prove the Generate_Help
   --  pipeline releases the heap help IR on the exception path.
   Failure_Renderer_Error : exception;

   function Raising_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida_Test_Terminal.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      raise Failure_Renderer_Error;
      return Term.Empty_Buffer;  --  unreachable: silences the missing-return check
   end Raising_Renderer;

   ---------------------------------------------------------------------------
   --  Suite A: Help IR Construction via Build_Help_Document
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Returns_Document (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
      Doc  : Help.Help_Document;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Assert
        (Help.Section_Count (Doc) > 0,
         "Build_Help_Document should return a valid Help_Document with at least one section");
      Assert (Help.Kind_Of (Doc, 1) = Help.Section_Header, "the first section of a root document is the header");
   end Test_Build_Returns_Document;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Width_Propagated (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
      Doc  : Help.Help_Document;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 100,
         Document   => Doc);
      Assert (Help.Document_Width (Doc) = 100, "Width parameter should be propagated into Help_Document");
   end Test_Build_Width_Propagated;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Usage_Section (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Path  : constant Cmd.Command_Path := Root_Path (R);
      Doc   : Help.Help_Document;
      Found : Boolean := False;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      for Index in 1 .. Help.Section_Count (Doc) loop
         if Help.Kind_Of (Doc, Index) = Help.Section_Usage then
            Found := True;
         end if;
      end loop;
      Assert (Found, "Build_Help_Document result must contain a Section_Usage section");
   end Test_Build_Has_Usage_Section;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Options_Section (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Path  : constant Cmd.Command_Path := Root_Path (R);
      Doc   : Help.Help_Document;
      Found : Boolean := False;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      for Index in 1 .. Help.Section_Count (Doc) loop
         if Help.Kind_Of (Doc, Index) = Help.Section_Options then
            Found := True;
         end if;
      end loop;
      Assert (Found, "Build_Help_Document result should contain Section_Options when command has options");
   end Test_Build_Has_Options_Section;

   --  @relation(FUNC-HELP-004)
   procedure Test_Build_Hidden_Section_Excluded (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      --  Hide the Examples section, then build and verify it is not visible.
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Doc           : Help.Help_Document;
         Found_Visible : Boolean := False;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 80,
            Document   => Doc);
         for Index in 1 .. Help.Section_Count (Doc) loop
            if Help.Kind_Of (Doc, Index) = Help.Section_Examples and then Help.Is_Visible (Doc, Index) then
               Found_Visible := True;
            end if;
         end loop;
         Assert (not Found_Visible, "Section_Examples must not appear as visible after Hide_Section");
      end;
   end Test_Build_Hidden_Section_Excluded;

   --  @relation(FUNC-HELP-004)
   procedure Test_Build_Custom_Section_Order (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Path  : constant Cmd.Command_Path := Root_Path (R);
      Order : constant Root.Section_Order_Array :=
        [Help.Section_Usage,
         Help.Section_Header,
         Help.Section_Description,
         Help.Section_Options,
         Help.Section_Subcommands,
         Help.Section_Positional_Arguments,
         Help.Section_Inherited_Options,
         Help.Section_Environment_Variables,
         Help.Section_Examples,
         Help.Section_See_Also,
         Help.Section_Epilogue,
         Help.Section_Custom];
   begin
      Root.Set_Section_Order (R, Order);
      declare
         Doc : Help.Help_Document;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 80,
            Document   => Doc);
         --  The first visible section should be Section_Usage (placed first in Order).
         Assert (Help.Section_Count (Doc) > 0, "Document must have sections after Set_Section_Order");
         Assert (Help.Kind_Of (Doc, 1) = Help.Section_Usage, "First section should be Section_Usage per custom order");
      end;
   end Test_Build_Custom_Section_Order;

   ---------------------------------------------------------------------------
   --  Suite B: Renderer Output
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Non_Empty_Output (T : in out Help_Pipeline_Test) is
      --@covers none: rendering non-empty help is a smoke check; llr_12_help.1 specifies usage/Arguments/Options
      --  structure
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Output : Text_Access;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
      Assert
        (Output.all'Length > 0, "Render must return non-empty Aclida.UTF_8.UTF_8_String for a populated Help_Document");
   end Test_Render_Non_Empty_Output;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Width_Respected (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      --  Build with width 40 (very narrow) and verify each line fits.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Output : Text_Access;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 40,
         Document   => Doc);
      Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
      --  Walk lines and check none exceed 40 chars (unless it's a single token).
      declare
         Text  : constant String := (Output.all);
         Start : Positive := Text'First;
         Len   : Natural := 0;
      begin
         for Pos in Text'Range loop
            if Text (Pos) = ASCII.LF or else Pos = Text'Last then
               if Text (Pos) /= ASCII.LF then
                  Len := Pos - Start + 1;
               else
                  Len := Pos - Start;
               end if;
               --  Spec check: no line longer than the width, except a single
               --  word wider than 40 emitted unbroken (llr_12_help.15).
               Assert
                 (Len = 0 or else Line_Fits_Width (Text (Start .. Start + Len - 1), 40),
                  "No output line should exceed the width (single-token exception only)");
               Start := Pos + 1;
               Len := 0;
            end if;
         end loop;
      end;
   end Test_Render_Width_Respected;

   --  @relation(FUNC-HELP-004)
   procedure Test_Render_Custom_Renderer_Invoked (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      --  Install a custom renderer for Section_Usage that always emits a
      --  recognizable sentinel string, then check it appears in the output.
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Set_Section_Renderer (R, Help.Section_Usage, Custom_Usage_Renderer'Access);
      declare
         Doc    : Help.Help_Document;
         Output : Text_Access;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 80,
            Document   => Doc);
         Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc, R));
         Assert
           (Contains ((Output.all), Custom_Usage_Sentinel),
            "Custom renderer for Section_Usage must be invoked and produce sentinel output");
      end;
   end Test_Render_Custom_Renderer_Invoked;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Hidden_Section_Absent (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Doc    : Help.Help_Document;
         Output : Text_Access;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 80,
            Document   => Doc);
         Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
         --  "Examples:" should not appear in the rendered output.
         Assert
           (not Contains ((Output.all), "Examples:"),
            "Render must not emit the Examples section header when section is hidden");
      end;
   end Test_Render_Hidden_Section_Absent;

   ---------------------------------------------------------------------------
   --  Suite C: Layout Primitives
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Wraps_Long_Text (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Word_Wrap behaviour is not stated by a test-verified requirement (llr_12_help.15 is
      --  the generated help, not the primitive)
      pragma Unreferenced (T);
      Long_Text : constant Aclida.UTF_8.UTF_8_String :=
        "This is a very long line of text that should be wrapped at the word boundary "
        & "before it exceeds the specified width limit of twenty characters.";
      Wrapped   : constant Aclida.UTF_8.UTF_8_String := Layout.Word_Wrap (Long_Text, 20);
      Has_LF    : Boolean := False;
   begin
      for Ch of Wrapped loop
         if Ch = ASCII.LF then
            Has_LF := True;
         end if;
      end loop;
      Assert (Has_LF, "Word_Wrap must insert line feeds when text exceeds Width");
   end Test_Word_Wrap_Wraps_Long_Text;

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Preserves_Short_Text (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Word_Wrap behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      Short_Text : constant Aclida.UTF_8.UTF_8_String := "Short.";
      Wrapped    : constant Aclida.UTF_8.UTF_8_String := Layout.Word_Wrap (Short_Text, 80);
   begin
      --  Leading/trailing whitespace differences are tolerable; key text must be preserved.
      Assert (Contains (Wrapped, "Short."), "Word_Wrap must preserve short text that fits within Width");
   end Test_Word_Wrap_Preserves_Short_Text;

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Exact_Width (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Pad_Right behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      Text   : constant Aclida.UTF_8.UTF_8_String := "hello";
      Padded : constant Aclida.UTF_8.UTF_8_String := Layout.Pad_Right (Text, 10);
   begin
      Assert
        (Aclida.Terminal.Display_Width (Padded) = 10,
         "Pad_Right must return a UTF_8_String of exactly Width code points");
   end Test_Pad_Right_Exact_Width;

   --  Pad_Right pads to Width code points on every back end (KI-046 H,
   --  2026-11-18).  U+00E9 is 2 bytes on standard and U+1F600 is 4 bytes on
   --  standard and 2 UTF-16 units on wide_string, so a storage-unit count
   --  would pad them short or reject them at a width that fits.
   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Counts_Code_Points (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Pad_Right behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);

      E_Acute : constant Aclida.UTF_8.UTF_8_String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Smile   : constant Aclida.UTF_8.UTF_8_String :=
        [Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#98#), Character'Val (16#80#)];
      Ascii_S : constant Aclida.UTF_8.UTF_8_String := "ab";

      procedure Check (Text : Aclida.UTF_8.UTF_8_String; Width : Positive; Label : String) is
         Padded : constant Aclida.UTF_8.UTF_8_String := Layout.Pad_Right (Text, Width);
         Blanks : constant String (1 .. Width - Aclida.Terminal.Display_Width (Text)) := [others => ' '];
      begin
         Assert
           (Aclida.Terminal.Display_Width (Padded) = Width, Label & ": the result must be exactly Width code points");
         Assert (Padded = Text & Blanks, Label & ": the text is kept and only spaces are added");
      end Check;
   begin
      --  Width equal to the code-point count (below the byte count on standard).
      Check (E_Acute, 1, "U+00E9 at width 1");
      Check (Smile, 1, "U+1F600 at width 1");
      Check (Ascii_S, 2, "'ab' at width 2");
      --  Width above it.
      Check (E_Acute, 2, "U+00E9 at width 2");
      Check (E_Acute, 5, "U+00E9 at width 5");
      Check (Smile, 2, "U+1F600 at width 2");
      Check (Smile, 6, "U+1F600 at width 6");
      Check (Ascii_S, 7, "'ab' at width 7");
      Check (E_Acute & Smile, 4, "U+00E9 U+1F600 at width 4");
   end Test_Pad_Right_Counts_Code_Points;

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Already_Width (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Pad_Right behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      Text   : constant Aclida.UTF_8.UTF_8_String := "hello";
      Padded : constant Aclida.UTF_8.UTF_8_String := Layout.Pad_Right (Text, 5);
   begin
      Assert
        (Aclida.Terminal.Display_Width (Padded) = 5,
         "Pad_Right must not change a string already exactly Width code points");
      Assert (Padded = "hello", "Pad_Right must preserve content when text is already Width characters");
   end Test_Pad_Right_Already_Width;

   --  é is 2 octets and 1 code point: padding it to 3 code points adds two spaces.
   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Multibyte_Exact (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Pad_Right behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      --  U+00E9 as its two octets: a source literal would be re-encoded.
      E_Acute : constant Aclida.UTF_8.UTF_8_String := [Character'Val (16#C3#), Character'Val (16#A9#)];
   begin
      Assert
        (Layout.Pad_Right (E_Acute, 3) = E_Acute & "  ", "Pad_Right must pad a 1-code-point text to Width with spaces");
   end Test_Pad_Right_Multibyte_Exact;

   --  Pad_Right's precondition bounds the result length: padding a 2-octet text
   --  to Positive'Last code points cannot be represented, so the call is
   --  rejected before any allocation.
   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Rejects_Unrepresentable_Width (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout.Pad_Right behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      E_Acute  : constant Aclida.UTF_8.UTF_8_String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Rejected : Boolean := False;
   begin
      begin
         Assert (Layout.Pad_Right (E_Acute, Positive'Last)'Length > 0, "Pad_Right must reject this width");
      exception
         when Ada.Assertions.Assertion_Error =>
            Rejected := True;
      end;
      Assert (Rejected, "Pad_Right precondition must reject a result longer than Natural'Last octets");
   end Test_Pad_Right_Rejects_Unrepresentable_Width;

   --  Word_Wrap, Hanging_Wrap and Wrap_Lines cut only at ASCII space or LF: a
   --  multi-byte word stays whole, and widths are terminal columns.
   --  @relation(FUNC-HELP-016)
   procedure Test_Wrap_Keeps_Multibyte_Words_Whole (T : in out Help_Pipeline_Test) is
      --@covers none: direct Layout wrapping behaviour is not stated by a test-verified requirement
      pragma Unreferenced (T);
      --  "été": U+00E9 as its two octets (a source literal would be re-encoded).
      E_Acute : constant Aclida.UTF_8.UTF_8_String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Word    : constant Aclida.UTF_8.UTF_8_String := E_Acute & "t" & E_Acute;
      Gap     : constant Aclida.UTF_8.UTF_8_String := " ";
      Indent  : constant Aclida.UTF_8.UTF_8_String := "  ";
      LF      : constant Aclida.UTF_8.UTF_8_String := [ASCII.LF];
   begin
      Assert
        (Layout.Word_Wrap (Word & Gap & Word & Gap & Word, 5) = Word & LF & Word & LF & Word,
         "Word_Wrap must keep each multi-byte word whole and break at ASCII spaces");
      Assert
        (Layout.Hanging_Wrap (Word & Gap & Word, 5, 2) = Word & LF & Indent & Word,
         "Hanging_Wrap must indent the continuation line by the cell column");
      Assert
        (Layout.Wrap_Lines (Indent & Word & Gap & Word, 5) = Indent & Word & LF & Indent & Word,
         "Wrap_Lines must keep the line's leading spaces on continuation lines");
   end Test_Wrap_Keeps_Multibyte_Words_Whole;

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Basic (T : in out Help_Pipeline_Test) is
      --@covers none: Measure_Definition_Width is a private list-layout primitive; llr_12_help.15 states the generated
      --  help, not this helper
      pragma Unreferenced (T);
      Entry_1  : Help.Definition_Entry;
      Entry_2  : Help.Definition_Entry;
      Measured : Natural;
   begin
      Entry_1.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("--verbose", "Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Entry_2.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("--config-file-path", "Path to config file");
      Entry_2.Is_Deprecated := False;
      Entry_2.Is_Hidden := False;

      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Entry_1);
      Doc_Seam.Append_Layout_Entry (Entry_2);

      Measured := Doc_Seam.Measure_Layout_Fixture (80);
      Assert (Measured > 0, "Measure_Definition_Width must return a positive value for non-empty list");
      Assert (Measured <= 80, "Measure_Definition_Width result must be <= Width per postcondition");
   end Test_Measure_Definition_Width_Basic;

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Multibyte (T : in out Help_Pipeline_Test) is
      --@covers none: Measure_Definition_Width is a private list-layout primitive; llr_12_help.15 states the generated
      --  help, not this helper
      pragma Unreferenced (T);
      --  U+00E9 "é" as its two octets (a source literal would be re-encoded): one visible column, two octets.
      E_Acute  : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      --  "été": 4 visible columns, 5 octets. A byte-based measure would return 5.
      Entry_1.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns (E_Acute & "tat", "Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Entry_1);

      Measured := Doc_Seam.Measure_Layout_Fixture (80);
      Assert (Measured = 4, "Measure_Definition_Width must count visible columns (4 for U+00E9 + 'tat'), not octets");
   end Test_Measure_Definition_Width_Multibyte;

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Capped (T : in out Help_Pipeline_Test) is
      --@covers none: Measure_Definition_Width is a private list-layout primitive; no test-verified statement specifies
      --  it
      pragma Unreferenced (T);
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      --  Create an entry with a left column wider than 40% of Width=80 (32 chars cap).
      Entry_1.Columns :=
        Aclida.CLI.Help.Entry_Texts.Make_Columns
          ("--this-is-a-very-long-option-name-that-exceeds-forty-percent", "Description");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Entry_1);

      Measured := Doc_Seam.Measure_Layout_Fixture (80);
      Assert (Measured <= 80, "Measure_Definition_Width result must always be <= Width even for very long terms");
   end Test_Measure_Definition_Width_Capped;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Definition_List_Aligned (T : in out Help_Pipeline_Test) is
      --@covers none: Render_Definition_List is a private list-layout primitive; no test-verified statement specifies it
      pragma Unreferenced (T);
      Entry_1    : Help.Definition_Entry;
      Entry_2    : Help.Definition_Entry;
      Left_Width : Natural;
      Output     : Text_Access;
   begin
      Entry_1.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("-v, --verbose", "Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Entry_2.Columns := Aclida.CLI.Help.Entry_Texts.Make_Columns ("-h, --help", "Show help text");
      Entry_2.Is_Deprecated := False;
      Entry_2.Is_Hidden := False;

      Doc_Seam.Reset_Layout_Fixture;
      Doc_Seam.Append_Layout_Entry (Entry_1);
      Doc_Seam.Append_Layout_Entry (Entry_2);

      Left_Width := Doc_Seam.Measure_Layout_Fixture (80);
      Output := new Aclida.UTF_8.UTF_8_String'(Doc_Seam.Render_Layout_Fixture (Left_Width, 80));

      Assert (Output.all'Length > 0, "Render_Definition_List must produce non-empty output for non-empty list");
      Assert (Contains ((Output.all), "--verbose"), "Render_Definition_List output must include the option long name");
      Assert
        (Contains ((Output.all), "Enable verbose output"),
         "Render_Definition_List output must include the option description");
   end Test_Render_Definition_List_Aligned;

   ---------------------------------------------------------------------------
   --  Suite D: Section-Level Customization API
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Section_Excludes_From_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Description);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (not Contains (Output, "Extended help pipeline test description"),
            "After Hide_Section(Description), description text must not appear in output");
      end;
   end Test_Hide_Section_Excludes_From_Output;

   --  @relation(FUNC-HELP-004)
   procedure Test_Show_Section_Restores_Visibility (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Description);
      Root.Show_Section (R, Help.Section_Description);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (Contains (Output, "Extended help pipeline test description"),
            "After Show_Section re-enables Description, description must appear in output");
      end;
   end Test_Show_Section_Restores_Visibility;

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Protected_Usage_Section_Is_Ignored (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Usage);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (Contains (Output, "Usage: testapp"),
            "Hide_Section(Usage) must not remove the root usage section from help output");
      end;
   end Test_Hide_Protected_Usage_Section_Is_Ignored;

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Protected_Header_Section_Is_Ignored (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Authors (R, Words_Of ("Alice", "Bob"));
      Root.Hide_Section (R, Help.Section_Header);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (Contains (Output, "authors: Alice, Bob"),
            "Hide_Section(Header) must not remove the root header section from help output");
      end;
   end Test_Hide_Protected_Header_Section_Is_Ignored;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Section_Order_Honored (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Order : constant Root.Section_Order_Array :=
        [Help.Section_Usage,
         Help.Section_Description,
         Help.Section_Options,
         Help.Section_Header,
         Help.Section_Subcommands,
         Help.Section_Positional_Arguments,
         Help.Section_Inherited_Options,
         Help.Section_Environment_Variables,
         Help.Section_Examples,
         Help.Section_See_Also,
         Help.Section_Epilogue,
         Help.Section_Custom];
   begin
      Root.Set_Section_Order (R, Order);
      declare
         Output          : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
         Pos_Usage       : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Usage:"));
         Pos_Description : constant Natural :=
           Ada.Strings.Fixed.Index (Output, String'("Extended help pipeline test description"));
         Pos_Options     : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Options:"));
      begin
         Assert (Output'Length > 0, "Generate_Help must return non-empty output after Set_Section_Order");
         Assert
           (Pos_Usage > 0 and then Pos_Description > 0 and then Pos_Options > 0,
            "Generate_Help must render the fixture's visible sections after Set_Section_Order");
         Assert
           (Pos_Usage < Pos_Description and then Pos_Description < Pos_Options,
            "Custom Set_Section_Order must keep the fixture's visible sections in the requested order");
      end;
   end Test_Set_Section_Order_Honored;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Section_Renderer_Invoked (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Custom_Description_Renderer'Access);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (Contains (Output, Custom_Desc_Sentinel),
            "Custom section renderer for Description must produce the sentinel string");
      end;
   end Test_Set_Section_Renderer_Invoked;

   --  @relation(FUNC-HELP-004)
   procedure Test_Clear_Section_Renderer_Restores_Default (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Cleared_Desc_Renderer'Access);
      Root.Clear_Section_Renderer (R, Help.Section_Description);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (not Contains (Output, Cleared_Desc_Sentinel),
            "After Clear_Section_Renderer, the sentinel from the custom renderer must not appear");
      end;
   end Test_Clear_Section_Renderer_Restores_Default;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Command_Category_Display_Priority (T : in out Help_Pipeline_Test) is
      --@covers none: category display-priority round-trip is not stated by a test-verified requirement (llr_12_help.11
      --  states category descriptions)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Command_Category_Display_Priority
        (Root => R, Category => (String_Types.To_String_Type ("network")), Priority => 10);
      Assert
        (Root.Get_Command_Category_Display_Priority (R, (String_Types.To_String_Type ("network"))) = 10,
         "Get_Command_Category_Display_Priority must return the value set by Set_Command_Category_Display_Priority");
   end Test_Set_Command_Category_Display_Priority;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Option_Category_Display_Priority (T : in out Help_Pipeline_Test) is
      --@covers none: option category display-priority round-trip is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Option_Category_Display_Priority
        (Root => R, Category => (String_Types.To_String_Type ("output")), Priority => 5);
      Assert
        (Root.Get_Option_Category_Display_Priority (R, (String_Types.To_String_Type ("output"))) = 5,
         "Get_Option_Category_Display_Priority must return the value set by Set_Option_Category_Display_Priority");
   end Test_Set_Option_Category_Display_Priority;

   ---------------------------------------------------------------------------
   --  Suite E: End-to-End Integration via Generate_Help
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Returns_Non_Empty (T : in out Help_Pipeline_Test) is
      --@covers none: rendering non-empty help is a smoke check; no stated behaviour is asserted
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Output : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
   begin
      Assert (Output'Length > 0, "Generate_Help must return non-empty Aclida.UTF_8.UTF_8_String for a root command");
   end Test_Generate_Help_Returns_Non_Empty;

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Width_Applied (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      --  Build with a narrow width and verify the output respects it.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 40)));
      Start  : Positive := Output'First;
      Len    : Natural := 0;
   begin
      Assert (Output'Length > 0, "Generate_Help Width => 40 must return non-empty output");
      for Pos in Output'Range loop
         if Output (Pos) = ASCII.LF or else Pos = Output'Last then
            if Output (Pos) /= ASCII.LF then
               Len := Pos - Start + 1;
            else
               Len := Pos - Start;
            end if;
            Assert
              (Len = 0 or else Line_Fits_Width (Output (Start .. Start + Len - 1), 40),
               "No line in narrow-width output should exceed the width (single-token exception only)");
            Start := Pos + 1;
            Len := 0;
         end if;
      end loop;
   end Test_Generate_Help_Width_Applied;

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Custom_Order_Reflected (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Order : constant Root.Section_Order_Array :=
        [Help.Section_Usage,
         Help.Section_Header,
         Help.Section_Description,
         Help.Section_Options,
         Help.Section_Subcommands,
         Help.Section_Positional_Arguments,
         Help.Section_Inherited_Options,
         Help.Section_Environment_Variables,
         Help.Section_Examples,
         Help.Section_See_Also,
         Help.Section_Epilogue,
         Help.Section_Custom];
   begin
      Root.Set_Section_Order (R, Order);
      declare
         Output          : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
         Pos_Usage       : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Usage: testapp"));
         Pos_Header      : constant Natural :=
           Ada.Strings.Fixed.Index (Output, String'("A test application for help pipeline tests"));
         Pos_Description : constant Natural :=
           Ada.Strings.Fixed.Index (Output, String'("Extended help pipeline test description"));
      begin
         Assert
           (Pos_Usage > 0 and then Pos_Header > 0 and then Pos_Description > 0,
            "Generate_Help after Set_Section_Order must render usage, header and description");
         Assert
           (Pos_Usage < Pos_Header and then Pos_Header < Pos_Description,
            "Set_Section_Order must place the header before the description in the requested order");
      end;
   end Test_Generate_Help_Custom_Order_Reflected;

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Hidden_Section_Absent (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.3
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      begin
         Assert
           (not Contains (Output, "Examples:"),
            "Generate_Help must not include 'Examples:' header when Examples section is hidden");
      end;
   end Test_Generate_Help_Hidden_Section_Absent;

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Subcommand (T : in out Help_Pipeline_Test) is
      --@covers none: subcommand help smoke check; no stated behaviour beyond a non-empty render
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Sub    : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Start the server");
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (Root => R, Cmd => Sub, Child_Id => Sub_Id);
      declare
         Output : constant String :=
           (Ada.Strings.Unbounded.To_String (Root.Generate_Help (Root_Cmd => R, Command_Id => Sub_Id, Width => 80)));
      begin
         Assert (Output'Length > 0, "Generate_Help for subcommand must return non-empty output");
         Assert (Contains (Output, "serve"), "Generate_Help for subcommand must include the subcommand name");
      end;
   end Test_Generate_Help_Subcommand;

   --  @relation(FUNC-HELP-008)
   --  Regression (U5d D3): the sub-command entries composed "(DEPRECATED: ...) description" into a variable whose
   --  bounds came from the plain description, so a deprecated sub-command raised Constraint_Error.
   procedure Test_Deprecated_Subcommand_Help_Changes_Text_Length (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.7
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Test_Root;
      Sub      : Cmd.Command := Cmd.Make_Direct_Command (Name => "checkout", Description => "Switch branches");
      Plain    : Cmd.Command := Cmd.Make_Direct_Command (Name => "status", Description => "Show the state");
      Silent   : Cmd.Command := Cmd.Make_Direct_Command (Name => "quiet", Description => "");
      Sub_Id   : Cmd.Command_Id;
      Plain_Id : Cmd.Command_Id;
      Quiet_Id : Cmd.Command_Id;
   begin
      Cmd.Set_Deprecated (Sub, "use 'branch' or 'switch' instead");
      Cmd.Set_Deprecated (Silent, "gone");
      Root.Add_Subcommand (Root => R, Cmd => Sub, Child_Id => Sub_Id);
      Root.Add_Subcommand (Root => R, Cmd => Plain, Child_Id => Plain_Id);
      Root.Add_Subcommand (Root => R, Cmd => Silent, Child_Id => Quiet_Id);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
      begin
         Assert
           (Contains (Output, "(DEPRECATED: use 'branch' or 'switch' instead) Switch branches"),
            "A deprecated sub-command must show its deprecation text before its description");
         Assert (Contains (Output, "Show the state"), "A plain sub-command keeps its description");
         Assert (Contains (Output, "(DEPRECATED: gone)"), "A deprecated sub-command without description must render");
      end;
   end Test_Deprecated_Subcommand_Help_Changes_Text_Length;

   --  @relation(FUNC-HELP-008)
   --  Regression (U5d D3): same defect in the positional entries of a sub-command page.
   procedure Test_Deprecated_Positional_Help_Changes_Text_Length (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.7
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Sub    : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Start the server");
      Sub_Id : Cmd.Command_Id;
      Index  : constant Aclida.CLI.Arguments.Argument_Access :=
        String_Args.Create_Argument
          (Name                => "index",
           Description         => "File name of the served index",
           Is_Deprecated       => True,
           Deprecation_Message => "use --index-file");
      Bare   : constant Aclida.CLI.Arguments.Argument_Access :=
        String_Args.Create_Argument (Name => "docroot", Description => "Directory to serve", Arity_In => Ari.Optional);
   begin
      Root.Add_Subcommand (Root => R, Cmd => Sub, Child_Id => Sub_Id);
      Root.Add_Argument (R, Sub_Id, Bare);
      Root.Add_Argument (R, Sub_Id, Index);
      declare
         Output : constant String :=
           (Ada.Strings.Unbounded.To_String (Root.Generate_Help (Root_Cmd => R, Command_Id => Sub_Id, Width => 120)));
      begin
         Assert
           (Contains (Output, "(DEPRECATED: use --index-file) File name of the served index"),
            "A deprecated positional must show its deprecation text before its description");
         Assert (Contains (Output, "Directory to serve"), "A plain positional keeps its description");
      end;
   end Test_Deprecated_Positional_Help_Changes_Text_Length;

   ---------------------------------------------------------------------------
   --  Suite F: Pass A — Usage Prefix, Authors Block, and Annotation Regression
   ---------------------------------------------------------------------------

   --  Local integer type for typed-option tests (A5–A8 fixture).
   type Test_Port is range 0 .. 65_535;

   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Test_Port);

   --  Helper: build a root command loaded with the §17.3.1 fixture:
   --    - a typed integer option with default + env
   --    - a deprecated flag
   --  Used by A5–A8 tests.
   function Make_Annotated_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R      : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "options_demo", Description => "Test annotated option fixture");
      Port   : constant Args.Argument_Access :=
        Port_Options.Create_Option
          (Long_Name => "port", Short_Name => 'p', Description => "TCP port to listen on", Default => 8080);
      Legacy : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name           => "legacy-flag",
           Description         => "Old name for --verbose",
           Is_Deprecated       => True,
           Deprecation_Message => "use --verbose");
   begin
      Args.Set_Env_Name (Port.all, "APP_PORT");
      Root.Add_Option (R, Port);
      Root.Add_Flag (R, Legacy);
      return R;
   end Make_Annotated_Root;

   function Make_Positional_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "converter", Description => "Test positional fixture");
      Input   : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input file path");
      Output  : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "output", Description => "Output file path");
      Format  : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "format", Description => "Output format");
      Workers : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "workers", Description => "Number of worker threads", Arity_In => Ari.Optional);
      Sources : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "sources", Description => "Source inputs", Arity_In => Ari.One_Plus);
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Description => "Enable verbose mode");
   begin
      Root.Set_Direct_Mode (R);
      Root.Add_Option (R, Input);
      Root.Add_Option (R, Output);
      Root.Add_Option (R, Format);
      Root.Add_Option (R, Workers);
      Root.Add_Flag (R, Verbose);
      Root.Add_Option (R, Sources);
      return R;
   end Make_Positional_Root;

   ---------------------------------------------------------------------------
   --  Helper: build a root command that has an optional-variadic positional.
   --  "tags" uses Ari.Any_Count (Zero_Or_More) so it is both optional AND
   --  variadic; the expected token is "[tags…]" / "[tags...]".
   ---------------------------------------------------------------------------
   function Make_Optional_Variadic_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "archive", Description => "Test optional-variadic fixture");
      Dest : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "output", Description => "Destination path");
      Tags : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "tags", Description => "Optional tags", Arity_In => Ari.Any_Count);
   begin
      Root.Set_Direct_Mode (R);
      Root.Add_Option (R, Dest);
      Root.Add_Option (R, Tags);
      return R;
   end Make_Optional_Variadic_Root;

   ---------------------------------------------------------------------------
   --  Helper: build a root command that has a required-variadic option.
   --  "files" uses Ari.One_Plus so the expected left-column token is
   --  "--files <FILES…>" / "--files <FILES...>".
   ---------------------------------------------------------------------------
   function Make_Variadic_Option_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R     : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "filetool", Description => "Test variadic option fixture");
      Files : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "files", Short_Name => 'f', Description => "Files to process", Arity_In => Ari.One_Plus);
   begin
      Root.Add_Option (R, Files);
      return R;
   end Make_Variadic_Option_Root;

   ---------------------------------------------------------------------------
   --  Helper: build the expected variadic-token Aclida.UTF_8.UTF_8_String for a given name
   --  and bracket style.  Reproduces the same Get_Value_Or/Decode_UTF_8
   --  recipe that the implementation will use, so the comparison is
   --  backend-safe (works on both UTF-8 and ASCII-fallback backends).
   --
   --  Required => True  → "<name…>"  (or "<name...>" on ASCII backends)
   --  Required => False → "[name…]"  (or "[name...]" on ASCII backends)
   ---------------------------------------------------------------------------
   function Build_Variadic_Token (Name : String; Required : Boolean) return Aclida.UTF_8.UTF_8_String is
      Ellipsis : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
   begin
      if Required then
         return ("<") & (Name) & Ellipsis & (">");
      else
         return ("[") & (Name) & Ellipsis & ("]");
      end if;
   end Build_Variadic_Token;

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_Starts_With_Program_Name (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      --  Build without a path (Use_Path = False) — the usage line must begin
      --  with "Usage: " & Get_Name (Root_Cmd) per §4.2.1 (no double space).
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Output : Text_Access;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => False,
         Width      => 80,
         Document   => Doc);
      Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
      Assert
        (Contains ((Output.all), "Usage: testapp"),
         "Usage line must begin with 'Usage: testapp' when Use_Path=False (no double-space)");
   end Test_Usage_Line_Starts_With_Program_Name;

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_With_Path_Starts_With_Program_Name (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      --  Build with a path (Use_Path = True) — the usage line must still
      --  begin with "Usage: testapp" (program name included in path).
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Output : Text_Access;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
      Assert
        (Contains ((Output.all), "Usage: testapp"), "Usage line must begin with 'Usage: testapp' when Use_Path=True");
   end Test_Usage_Line_With_Path_Starts_With_Program_Name;

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Single_Line_Two_Authors (T : in out Help_Pipeline_Test) is
      --@covers none: the terminal-help authors line is not stated by a test-verified requirement
      --  (llr_21_command_ir_json_dump.14 covers only the JSON facet)
      pragma Unreferenced (T);
      --  §4.2.1 Pass A: two authors → single line "authors: A, B".
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Set_Authors (R, Words_Of ("Alice", "Bob"));
      declare
         Doc    : Help.Help_Document;
         Output : Text_Access;
      begin
         Builder.Build_Help_Document
           (Root_Cmd   => R,
            Command_Id => Root.Get_Command_Id (R),
            Path       => Path,
            Use_Path   => True,
            Width      => 80,
            Document   => Doc);
         Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
         Assert
           (Contains ((Output.all), "authors: Alice, Bob"),
            "Two authors must render as a single line 'authors: Alice, Bob'");
      end;
   end Test_Authors_Single_Line_Two_Authors;

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Empty_No_Authors_Line (T : in out Help_Pipeline_Test) is
      --@covers none: the terminal-help authors line is not stated by a test-verified requirement
      pragma Unreferenced (T);
      --  §4.2.1 Pass A: empty authors list → no "authors:" line at all.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Output : Text_Access;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Output := new Aclida.UTF_8.UTF_8_String'(Renderer.Render (Doc));
      Assert
        (not Contains ((Output.all), "authors:"),
         "No authors set -- 'authors:' line must not appear in rendered output");
   end Test_Authors_Empty_No_Authors_Line;

   --  @relation(FUNC-HELP-007)
   procedure Test_Default_Value_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.6
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Default_Value emitted for options with a default.
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
   begin
      Assert
        (Contains (Output, "[default: 8080]"),
         "Option with default=8080 must render '[default: 8080]' annotation in help output");
   end Test_Default_Value_Annotation_In_Output;

   --  @relation(FUNC-HELP-006)
   procedure Test_Allowed_Values_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.5
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Allowed_Values emitted for typed integer options (range).
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
   begin
      --  The range annotation may appear as "[0 .. 65535]" or "Allowed: [0 .. 65535]".
      Assert
        (Contains (Output, "65535") or else Contains (Output, "65_535"),
         "Integer option with range 0..65535 must render the range in help output");
   end Test_Allowed_Values_Annotation_In_Output;

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.7
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Deprecated emitted for deprecated flags.
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
   begin
      Assert (Contains (Output, "DEPRECATED"), "Deprecated flag must render 'DEPRECATED' annotation in help output");
   end Test_Deprecated_Annotation_In_Output;

   --  @relation(FUNC-HELP-001)
   procedure Test_Negatable_Flag_Syntax_In_Output (T : in out Help_Pipeline_Test) is
      --@covers none: the --[no-]name help spelling is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
   begin
      Assert (Contains (Output, "--[no-]verbose"), "Negatable flags must render the --[no-]name help syntax");
   end Test_Negatable_Flag_Syntax_In_Output;

   --  @relation(FUNC-VAL-007)
   procedure Test_Visible_Flag_Default_In_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_9_val.9
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "flagdemo", Description => "Flag defaults fixture");
      Color_Flag : constant Aclida.CLI.Arguments.Flag_Access :=
        Aclida.CLI.Arguments.New_Flag
          (Long_Name          => "color",
           Description        => "Enable colors",
           Default_Value      => True,
           No_Negation        => False,
           Hide_Default_Value => False);
   begin
      Root.Add_Flag (R, Color_Flag);
      declare
         Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
      begin
         Assert (Contains (Output, "--[no-]color"), "Visible default fixture should also preserve negatable syntax");
         Assert (Contains (Output, "[default: true]"), "Visible flag defaults must render in help output");
      end;
   end Test_Visible_Flag_Default_In_Output;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   procedure Test_Usage_Line_Lists_Positional_Arguments_In_Order (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.1 llr_12_help.12
      pragma Unreferenced (T);
      R                   : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output         : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Src_Token  : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("sources", Required => True);
      --  Non-variadic placeholders are pure ASCII; To_Latin_1 is safe for them.
      Expected_Usage_Head : constant String := "Usage: converter [OPTIONS] <input> <output> <format> [workers] ";
      Output              : constant String := (Full_Output);
   begin
      --  Verify the static ASCII prefix of the usage line is present.
      Assert
        (Contains (Output, Expected_Usage_Head), "Usage line must list positional placeholders in registration order");
      --  Verify the variadic token using a Aclida.UTF_8.UTF_8_String comparison so the test
      --  is correct on both UTF-8 and ASCII-fallback anystrings backends.
      Assert
        (Ada.Strings.Fixed.Index (Full_Output, Expected_Src_Token) > 0,
         "Usage line must end with the variadic token <sources"
         & (Build_Variadic_Token ("", Required => True))
         & String'(" (U+2026 or ASCII fallback '...') self-contained inside the brackets"));
   end Test_Usage_Line_Lists_Positional_Arguments_In_Order;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-014)
   procedure Test_Positional_Arguments_Render_In_Arguments_Section (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.1 llr_12_help.13
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output        : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Src_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("sources", Required => True);
      --  Non-variadic tokens are pure ASCII; Latin-1 String ops are safe for them.
      Output             : constant String := (Full_Output);
      Pos_Hdr            : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Arguments:"));
      Args_Block_Str     : constant String := Output (Pos_Hdr .. Output'Last);
      --  For the variadic token we also search the Aclida.UTF_8.UTF_8_String slice so the
      --  comparison is backend-safe (UTF-8 vs ASCII).
      Hdr_Offset         : constant Natural := Ada.Strings.Fixed.Index (Full_Output, ("Arguments:"));
      Args_Block_ST      : constant Aclida.UTF_8.UTF_8_String := Full_Output (Hdr_Offset .. Full_Output'Last);
      Pos_In             : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<input>"));
      Pos_Out            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<output>"));
      Pos_Fmt            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<format>"));
      Pos_Wrk            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("[workers]"));
      Pos_Src            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_ST, Expected_Src_Token);
      --  Also locate [workers] via Aclida.UTF_8.UTF_8_String for the ordering check.
      Pos_Wrk_ST         : constant Natural := Ada.Strings.Fixed.Index (Args_Block_ST, ("[workers]"));
   begin
      Assert (Pos_Hdr > 0, "Positional arguments must render in an Arguments section");
      Assert (Pos_In > 0, "Input argument must render inside the Arguments section");
      Assert (Pos_Out > Pos_In, "Positional arguments must preserve registration order");
      Assert (Pos_Fmt > Pos_Out, "Positional arguments must preserve registration order");
      Assert (Pos_Wrk > Pos_Fmt, "Optional positional arguments must preserve registration order");
      Assert
        (Pos_Src > 0,
         "Variadic positional argument must render as self-contained token <sources"
         & (Build_Variadic_Token ("", Required => True))
         & String'(" in the Arguments table name column"));
      --  Ordering: both Pos_Src and Pos_Wrk_ST are offsets inside Args_Block_ST,
      --  so they are directly comparable.
      Assert (Pos_Src > Pos_Wrk_ST, "Variadic positional arguments must preserve registration order");
   end Test_Positional_Arguments_Render_In_Arguments_Section;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Options_Section_Excludes_Positional_Arguments (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output        : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Src_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("sources", Required => True);
      Output             : constant String := (Full_Output);
      Pos_Options        : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Options:"));
      Pos_Arguments      : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Arguments:"));
      Options_Block_Str  : constant String := Output (Pos_Options .. Output'Last);
      --  Aclida.UTF_8.UTF_8_String slice of the Options section for the variadic token check.
      Options_Offset     : constant Positive := Ada.Strings.Fixed.Index (Full_Output, ("Options:"));
      Options_Block_ST   : constant Aclida.UTF_8.UTF_8_String := Full_Output (Options_Offset .. Full_Output'Last);
   begin
      Assert (Pos_Options > 0, "Options section must be present");
      Assert (Pos_Arguments > 0, "Arguments section must be present");
      Assert (Pos_Arguments < Pos_Options, "Arguments section must precede Options for this fixture");
      Assert (Contains (Options_Block_Str, "--[no-]verbose"), "Named options remain in the Options section");
      Assert
        (not Contains (Options_Block_Str, "<input>"), "Positional arguments must not appear in the Options section");
      Assert
        (not Contains (Options_Block_Str, "<output>"), "Positional arguments must not appear in the Options section");
      Assert
        (not Contains (Options_Block_Str, "<format>"), "Positional arguments must not appear in the Options section");
      Assert
        (not Contains (Options_Block_Str, "[workers]"),
         "Optional positional arguments must not appear in the Options section");
      --  The variadic token check uses Aclida.UTF_8.UTF_8_String so it is correct on all backends.
      Assert
        (Ada.Strings.Fixed.Index (Options_Block_ST, Expected_Src_Token) = 0,
         "Variadic positional arguments must not appear in the Options section");
   end Test_Options_Section_Excludes_Positional_Arguments;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-013 / FUNC-HELP-014: Variadic Ellipsis Indicator Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_In_Usage_Line (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.12
      pragma Unreferenced (T);
      --  The required-variadic positional "sources" must appear in the usage
      --  line as <sources…> (U+2026) or <sources...> (ASCII fallback).
      --  Build the expected token with the same recipe the implementation uses.
      R              : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output    : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("sources", Required => True);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Full_Output, Expected_Token) > 0,
         "Usage line must render required-variadic positional as <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback, self-contained inside angle brackets"));
   end Test_Required_Variadic_Token_In_Usage_Line;

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.12
      pragma Unreferenced (T);
      --  The old form "<sources>..." (ellipsis outside brackets) must NOT appear.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
   begin
      Assert
        (not Contains (Output, "<sources>..."),
         "Usage line must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line;

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_In_Arguments_Table (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.13
      pragma Unreferenced (T);
      --  The required-variadic positional "sources" must appear in the
      --  Arguments section left column as <sources…> / <sources...>.
      R              : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output    : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("sources", Required => True);
      Hdr_Offset     : constant Positive := Ada.Strings.Fixed.Index (Full_Output, ("Arguments:"));
      Args_Block     : constant Aclida.UTF_8.UTF_8_String := Full_Output (Hdr_Offset .. Full_Output'Last);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Args_Block, Expected_Token) > 0,
         "Arguments table name column must render required-variadic positional as "
         & String'("<name")
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback"));
   end Test_Required_Variadic_Token_In_Arguments_Table;

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.13
      pragma Unreferenced (T);
      --  The old form "<sources>..." must NOT appear anywhere in the output.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
   begin
      Assert
        (not Contains (Output, "<sources>..."),
         "Arguments table must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Optional_Variadic_Token_Shape (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.12
      pragma Unreferenced (T);
      --  An optional-variadic positional (Zero_Or_More / Any_Count) must use
      --  the bracket form [name…] / [name...], NOT <name…>.
      --  This also covers the requirement that non-required variadics keep
      --  square brackets (not angle brackets).
      R                    : constant Root.Root_Command_Access := Make_Optional_Variadic_Root;
      Full_Output          : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Token       : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("tags", Required => False);
      --  The wrong form would be using angle brackets for an optional argument.
      Wrong_Required_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("tags", Required => True);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Full_Output, Expected_Token) > 0,
         "Optional-variadic positional must render as [name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("] (square brackets, U+2026 or '...' fallback)"));
      Assert
        (Ada.Strings.Fixed.Index (Full_Output, Wrong_Required_Token) = 0,
         "Optional-variadic positional must NOT render with angle brackets <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'(">"));
   end Test_Optional_Variadic_Token_Shape;

   --  @relation(FUNC-HELP-013)
   procedure Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.12
      pragma Unreferenced (T);
      --  A non-variadic positional ("input", "output", "format") must NOT
      --  have any ellipsis suffix in the usage line.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
   begin
      Assert
        (not Contains (Output, "<input>...")
         and then not Contains (Output, String'("<input") & Character'Val (16#E2#) & String'(">")),
         "Non-variadic positional <input> must not have an ellipsis suffix");
      Assert
        (not Contains (Output, "<output>...")
         and then not Contains (Output, String'("<output") & Character'Val (16#E2#) & String'(">")),
         "Non-variadic positional <output> must not have an ellipsis suffix");
      Assert
        (not Contains (Output, "<format>...")
         and then not Contains (Output, String'("<format") & Character'Val (16#E2#) & String'(">")),
         "Non-variadic positional <format> must not have an ellipsis suffix");
   end Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Variadic_Option_Ellipsis_In_Options_Table (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      --  A required-variadic option must render its meta placeholder with an
      --  ellipsis inside the angle brackets: --files <FILES…>.
      R              : constant Root.Root_Command_Access := Make_Variadic_Option_Root;
      Full_Output    : constant Aclida.UTF_8.UTF_8_String :=
        Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120));
      Expected_Token : constant Aclida.UTF_8.UTF_8_String := Build_Variadic_Token ("FILES", Required => True);
      --  Search inside the Options section only.
      Opts_Offset    : constant Positive := Ada.Strings.Fixed.Index (Full_Output, ("Options:"));
      Opts_Block     : constant Aclida.UTF_8.UTF_8_String := Full_Output (Opts_Offset .. Full_Output'Last);
   begin
      Assert
        (Ada.Strings.Fixed.Index (Opts_Block, Expected_Token) > 0,
         "Options table left column must render variadic option meta as <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback"));
   end Test_Variadic_Option_Ellipsis_In_Options_Table;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Variadic_Option_No_Old_Form_In_Options_Table (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      --  The old form "<FILES>..." (ellipsis outside brackets) must NOT appear
      --  in the Options section for a variadic option.
      R      : constant Root.Root_Command_Access := Make_Variadic_Option_Root;
      Output : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
   begin
      Assert
        (not Contains (Output, "<FILES>..."),
         "Options table must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Variadic_Option_No_Old_Form_In_Options_Table;

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Text_Precedes_Description_In_Default_Output (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.7
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output   : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
      Line_Pos : constant Natural := Ada.Strings.Fixed.Index (Output, String'("--[no-]legacy-flag"));
      Line_End : Natural := Line_Pos;
   begin
      while Line_End <= Output'Last and then Output (Line_End) /= ASCII.LF loop
         Line_End := Line_End + 1;
      end loop;

      declare
         Legacy_Line : constant String := Output (Line_Pos .. Line_End - 1);
         Pos_Dep     : constant Natural :=
           Ada.Strings.Fixed.Index (Legacy_Line, String'("(DEPRECATED: use --verbose)"));
         Pos_Desc    : constant Natural := Ada.Strings.Fixed.Index (Legacy_Line, String'("Old name for --verbose"));
      begin
         Assert (Pos_Dep > 0, "Deprecated text must be rendered for deprecated options");
         Assert (Pos_Desc > 0, "Deprecated option description must still render");
         Assert (Pos_Dep < Pos_Desc, "Deprecated text must appear before the description in default help output");
      end;
   end Test_Deprecated_Text_Precedes_Description_In_Default_Output;

   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008) @relation(FUNC-SHELL-002-E)
   --  Updated for OPTION-OCCURRENCE-POLICY (ADR-0029): a non-required option
   --  taking exactly one value per occurrence (the new factory default) carries
   --  no arity annotation any more, so "(optional)" disappears from --port
   --  (FUNC-HELP-005 AC4); the remaining annotations keep their order.
   procedure Test_All_Five_Annotations_In_Canonical_Order (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.5 llr_12_help.6 llr_12_help.7 llr_20_shell.5
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output     : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
      Expected_A : constant String := "TCP port to listen on  [default: 8080]  Allowed: [0 .. 65535]  [env: APP_PORT]";
      Expected_B : constant String := "TCP port to listen on  [default: 8080]  Allowed: [0 .. 65_535]  [env: APP_PORT]";
      Pos_Depr   : constant Natural := Ada.Strings.Fixed.Index (Output, String'("(DEPRECATED: use --verbose)"));
   begin
      Assert
        (Contains (Output, Expected_A) or else Contains (Output, Expected_B),
         "Canonical default output must keep description and annotations inline in spec order");
      Assert (Pos_Depr > 0, "DEPRECATED annotation must appear in output");
   end Test_All_Five_Annotations_In_Canonical_Order;

   ---------------------------------------------------------------------------
   --  Suite G: Pass B — Options Format Configuration
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-004)
   procedure Test_Default_Options_Format_Config_Returns_Config (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      --  Default config must be valid per Is_Valid_Options_Format_Config.
      Config : constant Root.Options_Format_Config := Root.Default_Options_Format_Config;
   begin
      Assert
        (Root.Is_Valid_Options_Format_Config (Config),
         "Default_Options_Format_Config must return a valid Options_Format_Config");
   end Test_Default_Options_Format_Config_Returns_Config;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Get_Options_Format_Config_Roundtrip (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Config : constant Root.Options_Format_Config := Root.Default_Options_Format_Config;
   begin
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (R, Config)),
         "Set_Options_Format_Config must store a valid configuration");
      Assert
        (Root.Get_Options_Format_Config (R) = Config,
         "Get_Options_Format_Config must return the config set by Set_Options_Format_Config");
   end Test_Set_Get_Options_Format_Config_Roundtrip;

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Valid_Config (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      --  Construct a minimal valid config: one left-column field (long flag).
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 1;
      Config.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Assert
        (Root.Is_Valid_Options_Format_Config (Config), "Config with at least one left-column flag field must be valid");
   end Test_Is_Valid_Options_Format_Config_Valid_Config;

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      --  Duplicate Field_Long_Flag → invalid per §4.7.4 rule 4.
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 2;
      Config.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Config.Fields (2) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Right,
         Separator => (String_Types.To_String_Type (" ")));
      Assert
        (not Root.Is_Valid_Options_Format_Config (Config), "Config with duplicate Field_Long_Flag must not be valid");
   end Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid;

   --  @relation(FUNC-HELP-004)
   procedure Test_Field_Description_Placement_New_Line_In_Output (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 5;
      Config.Fields (1) :=
        (Field     => Root.Field_Short_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type ("")));
      Config.Fields (2) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (", ")));
      Config.Fields (3) :=
        (Field     => Root.Field_Value_Placeholder,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Config.Fields (4) :=
        (Field     => Root.Field_Description,
         Placement => Root.Placement_New_Line,
         Separator => (String_Types.To_String_Type ("  ")));
      Config.Fields (5) :=
        (Field     => Root.Field_Default,
         Placement => Root.Placement_New_Line,
         Separator => (String_Types.To_String_Type ("  ")));
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (R, Config)),
         "Set_Options_Format_Config must store a valid configuration");
      declare
         Output      : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
         Pos_Option  : constant Natural := Ada.Strings.Fixed.Index (Output, String'("--port"));
         Pos_Desc    : constant Natural := Ada.Strings.Fixed.Index (Output, String'("TCP port to listen on"));
         Pos_Default : constant Natural := Ada.Strings.Fixed.Index (Output, String'("[default: 8080]"));
      begin
         Assert (Output'Length > 0, "Generate_Help with Placement_New_Line config must produce non-empty output");
         Assert (Pos_Option > 0, "Configured output must keep the option identifier line");
         Assert
           (Pos_Desc > Pos_Option
            and then Ada.Strings.Fixed.Index (Output (Pos_Option .. Pos_Desc), String'(1 => ASCII.LF)) > 0,
            "Description must move to its own indented line");
         Assert
           (Pos_Default > Pos_Desc
            and then Ada.Strings.Fixed.Index (Output (Pos_Desc .. Pos_Default), String'(1 => ASCII.LF)) > 0,
            "Annotations configured as new lines must render on new lines");
      end;
   end Test_Field_Description_Placement_New_Line_In_Output;

   --  @relation(FUNC-HELP-004)
   procedure Test_Annotation_Field_Placement_Left_Is_Invalid (T : in out Help_Pipeline_Test) is
      --@covers none: Options_Format_Config behaviour is not governed by a test-verified requirement
      pragma Unreferenced (T);
      --  §4.7.4 rule 5: annotation fields (Field_Description, Field_Arity,
      --  Field_Default, …) must not use Placement_Left.
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 2;
      Config.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Config.Fields (2) :=
        (Field     => Root.Field_Description,
         Placement => Root.Placement_Left,
         --  invalid per §4.7.4 rule 5
         Separator => (String_Types.To_String_Type (" ")));
      Assert
        (not Root.Is_Valid_Options_Format_Config (Config),
         "Config with Field_Description on Placement_Left must not be valid");
   end Test_Annotation_Field_Placement_Left_Is_Invalid;

   --  An invalid configuration is refused with an error naming it, and the
   --  configuration stored before the call stays in effect (llr_12_help.33).
   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Options_Format_Config_Invalid_Config_Is_Refused (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.33
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Make_Test_Root;
      Valid   : Root.Options_Format_Config;
      Invalid : Root.Options_Format_Config;
      Status  : Aclida.CLI.Types.Validation_Result;
   begin
      Valid.Length := 1;
      Valid.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (R, Valid)),
         "a valid configuration is stored");

      Invalid.Length := 2;
      Invalid.Fields (1) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Left,
         Separator => (String_Types.To_String_Type (" ")));
      Invalid.Fields (2) :=
        (Field     => Root.Field_Long_Flag,
         Placement => Root.Placement_Right,
         Separator => (String_Types.To_String_Type (" ")));
      Status := Root.Set_Options_Format_Config (R, Invalid);

      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Err (Status),
         "Set_Options_Format_Config must return an error for an invalid configuration");
      Assert
        (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Status))
         = "invalid Options_Format_Config",
         "the refusal names the configuration");
      Assert
        (Root.Get_Options_Format_Config (R) = Valid,
         "the configuration stored before the refused call stays in effect");
   end Test_Set_Options_Format_Config_Invalid_Config_Is_Refused;

   ---------------------------------------------------------------------------
   --  Suite H: Pass A — Group Description Rendering (§4.3.1)
   ---------------------------------------------------------------------------

   --  Helper: build a root with two categorised options so the renderer
   --  produces a group-list section (needed for §4.3.1 blank-line tests).
   function Make_Grouped_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "grouped_app", Description => "Test grouped options fixture");
      Opt1 : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "host", Short_Name => 'H', Description => "Hostname to connect to");
      Opt2 : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "quiet", Short_Name => 'q', Description => "Suppress output");
   begin
      Args.Set_Category (Opt1.all, Connection_Cat'Access);
      Args.Set_Category (Opt2.all, Output_Cat'Access);
      Root.Add_Option (R, Opt1);
      Root.Add_Option (R, Opt2);
      return R;
   end Make_Grouped_Root;

   --  @relation(FUNC-HELP-012)
   procedure Test_Group_Description_Renders_Between_Title_And_Entries (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.11
      pragma Unreferenced (T);
      --  §4.3.1: description appears after the group title and before entries.
      R         : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output    : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Pos_Title : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Connection:"));
      Pos_Desc  : constant Natural :=
        Ada.Strings.Fixed.Index (Output, String'("Options that control how the tool connects."));
      Pos_Entry : constant Natural := Ada.Strings.Fixed.Index (Output, String'("--host"));
   begin
      Assert (Pos_Title > 0, "Group title 'Connection:' must appear in output");
      Assert (Pos_Desc > 0, "Group description must appear in output");
      Assert (Pos_Entry > 0, "Group entry '--host' must appear in output");
      Assert (Pos_Title < Pos_Desc, "Group title must appear before group description in rendered output");
      Assert (Pos_Desc < Pos_Entry, "Group description must appear before group entries in rendered output");
   end Test_Group_Description_Renders_Between_Title_And_Entries;

   --  @relation(FUNC-HELP-012)
   procedure Test_Group_Description_Blank_Line_Before_Entries (T : in out Help_Pipeline_Test) is
      --@covers none: the blank-line layout around a group description is not stated by llr_12_help.11
      pragma Unreferenced (T);
      --  §4.3.1 step 3: when both title and description are emitted, a blank
      --  line (LF) must separate the description from the definition list.
      R         : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output    : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Pos_Desc  : constant Natural :=
        Ada.Strings.Fixed.Index (Output, String'("Options that control how the tool connects."));
      Pos_Entry : constant Natural := Ada.Strings.Fixed.Index (Output, String'("--host"));
      --  There must be at least one blank line (two consecutive LF chars, or
      --  a LF after the description line before the entry).  We check that the
      --  substring between Pos_Desc and Pos_Entry contains at least one LF LF.
      Between   : constant String := Output (Pos_Desc .. Integer'Min (Pos_Entry + 1, Output'Last));
   begin
      Assert (Pos_Desc > 0, "Group description must appear in output");
      Assert (Pos_Entry > 0, "Group entry '--host' must appear in output");
      Assert
        (Ada.Strings.Fixed.Index (Between, String'("") & ASCII.LF & ASCII.LF) > 0
         or else Ada.Strings.Fixed.Index (Between, String'("") & ASCII.LF & ASCII.LF) > 0,
         "A blank line must separate the group description from the definition-list entries");
   end Test_Group_Description_Blank_Line_Before_Entries;

   --  @relation(FUNC-HELP-012)
   procedure Test_Blank_Line_Between_Groups (T : in out Help_Pipeline_Test) is
      --@covers none: the blank-line layout between option groups is not stated by a test-verified requirement
      pragma Unreferenced (T);
      --  §4.3.1 step 5: a blank line must appear between consecutive groups.
      R        : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output   : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Pos_Conn : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Connection:"));
      Pos_Out  : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Output:"));
      --  Between the two group headers there must be a blank line.
      Between  : constant String := Output (Pos_Conn .. Integer'Min (Pos_Out + 1, Output'Last));
   begin
      Assert (Pos_Conn > 0, "First group title 'Connection:' must appear in output");
      Assert (Pos_Out > 0, "Second group title 'Output:' must appear in output");
      Assert
        (Ada.Strings.Fixed.Index (Between, String'("") & ASCII.LF & ASCII.LF) > 0,
         "A blank line must separate consecutive option groups in rendered output");
   end Test_Blank_Line_Between_Groups;

   ---------------------------------------------------------------------------
   --  Suite I: Option value surface (ADR-0031) -- default hint, optional-value
   --  placeholder, delimiter annotation
   --  @relation(FUNC-HELP-020) @relation(FUNC-HELP-021)
   ---------------------------------------------------------------------------

   --  U+2026 HORIZONTAL ELLIPSIS as UTF-8 bytes.
   ELLIPSIS_UTF_8 : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   HINT_TITLE_VERSION : constant String := "<title> <version>";

   --  Rendered help of App as UTF-8 bytes (backend independent).
   function Help_Bytes (App : Root.Root_Command_Access) return String
   is ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (App, Width => 120))));

   function Pos_Of (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Pattern));

   --  The options-table row that contains Spelling followed by a blank or a
   --  line end, plus its indented continuation lines (not starting with
   --  '-'), so a wrapped annotation tail stays attached to its option.
   function Row_Of (Text : String; Spelling : String) return String is
      Start : constant Natural := Pos_Of (Text, Spelling & " ");
      Alt   : constant Natural := Pos_Of (Text, Spelling & ASCII.LF);
      First : constant Natural := (if Start > 0 then Start elsif Alt > 0 then Alt else 0);
      Last  : Natural;
   begin
      if First = 0 then
         return "";
      end if;
      Last := First;
      while Last <= Text'Last and then Text (Last) /= ASCII.LF loop
         Last := Last + 1;
      end loop;
      loop
         exit when Last >= Text'Last;
         declare
            Next  : Natural := Last + 1;
            Blank : Boolean := False;
         begin
            while Next <= Text'Last and then Text (Next) = ' ' loop
               Next := Next + 1;
               Blank := True;
            end loop;
            exit when not Blank or else Next > Text'Last or else Text (Next) = '-' or else Text (Next) = ASCII.LF;
            Last := Next;
            while Last <= Text'Last and then Text (Last) /= ASCII.LF loop
               Last := Last + 1;
            end loop;
         end;
      end loop;
      return Text (First .. Natural'Min (Last, Text'Last));
   end Row_Of;

   --  The first line of the rendered help (the usage line).
   function Usage_Line_Of (Text : String) return String is
      Usage_End : constant Natural := Pos_Of (Text, [1 => ASCII.LF]);
   begin
      return (if Usage_End > 0 then Text (Text'First .. Usage_End) else Text);
   end Usage_Line_Of;

   --  Options-section entry of the help IR whose left column contains Token.
   type Entry_Lookup is record
      Found : Boolean := False;
      Item  : Help.Definition_Entry;
   end record;

   function Find_Option_Entry (Doc : Help.Help_Document; Token : String) return Entry_Lookup is
      Result : Entry_Lookup;

      procedure Check (E : Help.Definition_Entry) is
      begin
         if not Result.Found and then Ada.Strings.Fixed.Index ((Aclida.CLI.Help.Left_Column_Of (E)), Token) > 0 then
            Result := (Found => True, Item => E);
         end if;
      end Check;
   begin
      for S in 1 .. Help.Section_Count (Doc) loop
         if Help.Kind_Of (Doc, S) = Help.Section_Options then
            for G in 1 .. Help.Group_Count (Doc, S) loop
               for I in 1 .. Help.Entry_Count (Doc, S, G) loop
                  Check (Help.Entry_At (Doc, S, G, I));
               end loop;
            end loop;
         end if;
      end loop;
      return Result;
   end Find_Option_Entry;

   --  1-based index of the first annotation of Kind in E (0 when absent).
   function Annotation_Index (E : Help.Definition_Entry; Kind : Help.Annotation_Kind) return Natural is
   begin
      for I in 1 .. Natural (Help.Annotation_Vectors.Length (E.Annotations)) loop
         if Help.Annotation_Vectors.Element (E.Annotations, I).Kind = Kind then
            return I;
         end if;
      end loop;
      return 0;
   end Annotation_Index;

   procedure Build_Doc (R : Root.Root_Command_Access; Doc : in out Help.Help_Document) is
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Root_Path (R),
         Use_Path   => True,
         Width      => 120,
         Document   => Doc);
   end Build_Doc;

   --  Translation spy for FUNC-HELP-020 "the hint is never passed to the
   --  catalogue": records every msgid and returns the host-substituted
   --  template ({0}, {1} replaced by the parameters), as a real host does.
   Max_Spy_Records : constant := 128;
   Spy_Msgids      : array (1 .. Max_Spy_Records) of String_Types.String_Type;
   Spy_Count       : Natural := 0;

   function Replace_Token (Source : String; Token : String; By : String) return String is
      P : constant Natural := Ada.Strings.Fixed.Index (Source, Token);
   begin
      if P = 0 then
         return Source;
      end if;
      return Source (Source'First .. P - 1) & By & Replace_Token (Source (P + Token'Length .. Source'Last), Token, By);
   end Replace_Token;

   function Substituting_Spy (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Text : constant String := ((Aclida.CLI.I18n.Msgid (Request)));
   begin
      if Spy_Count < Max_Spy_Records then
         Spy_Count := Spy_Count + 1;
         Spy_Msgids (Spy_Count) := String_Types.To_String_Type (Aclida.CLI.I18n.Msgid (Request));
      end if;
      if Aclida.CLI.I18n.Param_Count (Request) >= 2 then
         return
           Replace_Token
             (Replace_Token (Text, "{0}", ((Aclida.CLI.I18n.Param (Request, 1)))),
              "{1}",
              ((Aclida.CLI.I18n.Param (Request, 2))));
      elsif Aclida.CLI.I18n.Param_Count (Request) = 1 then
         return Replace_Token (Text, "{0}", ((Aclida.CLI.I18n.Param (Request, 1))));
      else
         return Aclida.CLI.I18n.Msgid (Request);
      end if;
   end Substituting_Spy;

   --  FUNC-HELP-020 AC1 / AC6: the hint renders exactly like a declared
   --  default, at the default's place in the annotation order (before the
   --  env annotation); no hint and no default -> no default annotation.
   --  @relation(FUNC-HELP-020)
   procedure Test_Default_Hint_Renders_Like_Default (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.19
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name       => "source",
            Description     => "Source field",
            Env_Name        => "APP_SOURCE",
            Env_Is_Explicit => True,
            Default_Hint    => Aclida.CLI.Arguments.Hint (HINT_TITLE_VERSION)));
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "manual", Description => "Manual field", Default => "Manual"));
      Root.Add_Option (App, String_Args.Create_Option (Long_Name => "plain", Description => "Plain field"));
      declare
         Text   : constant String := Help_Bytes (App);
         Source : constant String := Row_Of (Text, "--source");
         Manual : constant String := Row_Of (Text, "--manual");
         Plain  : constant String := Row_Of (Text, "--plain");
      begin
         Assert
           (Contains (Source, "[default: " & HINT_TITLE_VERSION & "]"),
            "020-AC1: --source shows [default: <title> <version>]: " & Source);
         Assert
           (Pos_Of (Source, "[default: ") < Pos_Of (Source, "[env: APP_SOURCE"),
            "020-AC1: the hint sits at the default's place (before [env: ...]): " & Source);
         Assert (Contains (Manual, "[default: Manual]"), "020-AC1: a declared default keeps its spelling: " & Manual);
         Assert (Plain /= "", "020-AC6: --plain row must be rendered");
         Assert (not Contains (Plain, "[default:"), "020-AC6: no hint, no default -> no [default: ...]: " & Plain);
      end;
   end Test_Default_Hint_Renders_Like_Default;

   --  FUNC-HELP-007: several declared defaults all show, in declaration
   --  order, joined by ", " inside one annotation (option and positional).
   --  @relation(FUNC-HELP-007)
   procedure Test_Multi_Value_Default_Renders_Joined (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
      Two : String_Args.Value_Vector;
   begin
      String_Args.Value_Vectors.Append (Two, "alpha");
      String_Args.Value_Vectors.Append (Two, "beta");
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name   => "tag",
            Description => "Tag field",
            Arity_In    => Aclida.CLI.Arguments.One_Plus,
            Defaults    => Two));
      Root.Add_Argument
        (App,
         String_Args.Create_Argument
           (Name => "names", Description => "Names field", Arity_In => Ari.Any_Count, Defaults => Two));
      declare
         Text : constant String := Help_Bytes (App);
         Tag  : constant String := Row_Of (Text, "--tag");
      begin
         Assert (Tag /= "", "the --tag row is rendered");
         Assert
           (Contains (Tag, "[default: alpha, beta]"), "007: the option shows both defaults in one annotation: " & Tag);
         Assert (Contains (Text, "Names field"), "the positional row is rendered");
         Assert
           (Ada.Strings.Fixed.Count (Text, "[default: alpha, beta]") = 2,
            "007: the positional shows both defaults as well: " & Text);
      end;
   end Test_Multi_Value_Default_Renders_Joined;

   --  FUNC-HELP-020 (Rendering, FUNC-ENV-010): a standalone environment
   --  entity declared with a hint shows [default: <hint>] in the
   --  "Environment variables:" section; an empty hint renders nothing.
   --  @relation(FUNC-HELP-020)
   procedure Test_Default_Hint_In_Env_Section (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.19
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      --  Strings generic: Default_Hint precedes Allow_Empty_Env, so the
      --  call uses named associations only.
      Root.Add_Environment_Variable
        (App,
         String_Args.Create_Environment_Variable
           (Name            => "APP_HOME",
            Description     => "Home directory",
            Default_Hint    => "the user home",
            Allow_Empty_Env => False));
      Root.Add_Environment_Variable
        (App, String_Args.Create_Environment_Variable (Name => "APP_CACHE", Description => "Cache directory"));
      Root.Set_Env_Section_In_Help (App, True);
      declare
         Text        : constant String := Help_Bytes (App);
         Section_Pos : constant Natural := Pos_Of (Text, "Environment variables:");
      begin
         Assert (Section_Pos > 0, "020: the Environment variables section must be rendered when enabled");
         if Section_Pos > 0 then
            declare
               Section : constant String := Text (Section_Pos .. Text'Last);
               Home    : constant String := Row_Of (Section, "APP_HOME");
               Cache   : constant String := Row_Of (Section, "APP_CACHE");
            begin
               Assert
                 (Contains (Home, "[default: the user home]"),
                  "020: env entity APP_HOME shows [default: the user home]: " & Home);
               Assert (Cache /= "", "020: env entity APP_CACHE row must be rendered");
               Assert (not Contains (Cache, "[default:"), "020: an empty hint renders nothing: " & Cache);
            end;
         end if;
      end;
   end Test_Default_Hint_In_Env_Section;

   --  FUNC-HELP-020: the hint is application text rendered verbatim; it is
   --  never handed to the translation callback as a msgid.
   --  @relation(FUNC-HELP-020)
   procedure Test_Default_Hint_Not_Translated (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.19
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name    => "source",
            Description  => "Source field",
            Default_Hint => Aclida.CLI.Arguments.Hint (HINT_TITLE_VERSION)));
      Spy_Count := 0;
      Root.Set_Translation_Function (App, Substituting_Spy'Access);
      declare
         Text   : constant String := Help_Bytes (App);
         Source : constant String := Row_Of (Text, "--source");
      begin
         Aclida.CLI.I18n.Deactivate;
         Assert (Spy_Count > 0, "020: the help must consult the installed translation callback");
         for I in 1 .. Spy_Count loop
            Assert
              (Ada.Strings.Fixed.Index ((Ada.Strings.Unbounded.To_String (Spy_Msgids (I))), HINT_TITLE_VERSION) = 0,
               "020: the hint must never be passed as (part of) a msgid, got: "
               & Ada.Strings.Unbounded.To_String (Spy_Msgids (I)));
         end loop;
         Assert
           (Contains (Source, "[default: " & HINT_TITLE_VERSION & "]"),
            "020: the hint is rendered verbatim under a translation callback: " & Source);
      end;
   end Test_Default_Hint_Not_Translated;

   --  FUNC-HELP-020 (Required analogue for environment entities, tech spec
   --  §4.3): Create_Environment_Variable accepts a hint only when the entity
   --  is not mandatory (Minimum_Required (Arity_In) = 0).
   --  @relation(FUNC-HELP-020)
   procedure Test_Env_Default_Hint_Precondition (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.19
      pragma Unreferenced (T);
   begin
      --  Mandatory entity (minimum 1) + non-empty hint: rejected.
      begin
         declare
            H : constant Aclida.CLI.Arguments.Argument_Access :=
              String_Args.Create_Environment_Variable
                (Name         => "APP_KEY",
                 Arity_In     => Aclida.CLI.Arguments.Required_Single_Arity,
                 Default_Hint => "generated");
            pragma Unreferenced (H);
         begin
            Assert (False, "020: a mandatory string env entity with a hint must fail the precondition");
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;

      begin
         declare
            H : constant Aclida.CLI.Arguments.Argument_Access :=
              Port_Options.Create_Environment_Variable
                (Name         => "APP_PORT",
                 Arity_In     => Aclida.CLI.Arguments.Required_Single_Arity,
                 Default_Hint => "a free port");
            pragma Unreferenced (H);
         begin
            Assert (False, "020: a mandatory integer env entity with a hint must fail the precondition");
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;

      --  Mandatory entity with the empty hint, optional entity with a hint:
      --  both accepted.
      declare
         Mandatory : constant Aclida.CLI.Arguments.Argument_Access :=
           String_Args.Create_Environment_Variable
             (Name => "APP_KEY", Arity_In => Aclida.CLI.Arguments.Required_Single_Arity);
         Optional  : constant Aclida.CLI.Arguments.Argument_Access :=
           String_Args.Create_Environment_Variable (Name => "APP_HOME", Default_Hint => "the user home");
      begin
         Assert
           (Aclida.CLI.Arguments.Get_Default_Hint (Mandatory)'Length = 0,
            "020: a mandatory env entity with the empty hint is accepted and has no hint");
         Assert
           (Aclida.CLI.Arguments.Get_Default_Hint (Optional) = "the user home",
            "020: an optional env entity keeps its hint verbatim");
         Assert
           ((Ada.Strings.Unbounded.To_String (Aclida.CLI.Arguments.Get_Default_Display (Optional))) = "the user home",
            "020: Get_Default_Display falls back on the hint when no default is declared");
      end;
   end Test_Env_Default_Hint_Precondition;

   --  FUNC-HELP-021 AC1: optional-value placeholder bracketed after '=',
   --  attached to the long name (or to the short name when there is none);
   --  the META comes from the long name (tech spec §4.8 / Q4: COLOR, not
   --  WHEN); the implicit value is never printed; the usage line is
   --  unaffected.
   --  @relation(FUNC-HELP-021)
   procedure Test_Optional_Value_Placeholder (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      Both  : constant Root.Root_Command_Access := Make_Test_Root;
      Long  : constant Root.Root_Command_Access := Make_Test_Root;
      Short : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (Both,
         String_Args.Create_Optional_Value_Option
           (Long_Name      => "color",
            Short_Name     => 'c',
            Description    => "Colorize the output",
            Implicit_Value => "implicitalways"));
      Root.Add_Option
        (Long,
         String_Args.Create_Optional_Value_Option
           (Long_Name => "color", Description => "Colorize the output", Implicit_Value => "implicitalways"));
      Root.Add_Option
        (Short,
         String_Args.Create_Optional_Value_Option
           (Short_Name => 'c', Description => "Colorize the output", Implicit_Value => "implicitalways"));
      declare
         Both_Text  : constant String := Help_Bytes (Both);
         Long_Text  : constant String := Help_Bytes (Long);
         Short_Text : constant String := Help_Bytes (Short);
      begin
         Assert
           (Contains (Both_Text, "-c, --color[=<COLOR>]"),
            "021-AC1: short + long optional-value option renders -c, --color[=<COLOR>]: " & Both_Text);
         Assert
           (not Contains (Both_Text, "--color <COLOR>"),
            "021-AC1: the value-requiring form --color <COLOR> must not be rendered: " & Both_Text);
         Assert
           (not Contains (Both_Text, "implicitalways"), "021-AC1: the implicit value is never printed: " & Both_Text);
         Assert
           (not Contains (Usage_Line_Of (Both_Text), "--color"),
            "021: the usage line is not affected: " & Usage_Line_Of (Both_Text));

         Assert
           (Contains (Long_Text, "--color[=<COLOR>]"),
            "021-AC1: long-only optional-value option renders --color[=<COLOR>]: " & Long_Text);
         Assert (not Contains (Long_Text, ", --color"), "021-AC1: long-only row has no short name: " & Long_Text);
         Assert
           (not Contains (Long_Text, "implicitalways"), "021-AC1: the implicit value is never printed: " & Long_Text);

         Assert
           (Contains (Short_Text, "-c[=<VALUE>]"),
            "021-AC1: short-only optional-value option renders -c[=<VALUE>] (tech spec Q5): " & Short_Text);
         Assert
           (not Contains (Short_Text, "implicitalways"), "021-AC1: the implicit value is never printed: " & Short_Text);
      end;
   end Test_Optional_Value_Placeholder;

   --  FUNC-HELP-021 AC2: an optional-value option whose values can be
   --  multiple (Repeatable, or a multi-value delimited arity) keeps the
   --  inside-placeholder ellipsis of FUNC-HELP-015 (U+2026, ASCII '...'
   --  fallback).
   --  @relation(FUNC-HELP-021)
   procedure Test_Optional_Value_Multiple_Ellipsis (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Optional_Value_Option
           (Long_Name      => "tags",
            Description    => "Tags to apply",
            Implicit_Value => "all",
            Occurrences    => Aclida.CLI.Occurrences.Repeatable));
      Root.Add_Option
        (App,
         String_Args.Create_Optional_Value_Option
           (Long_Name      => "labels",
            Description    => "Labels to apply",
            Arity_In       => Ari.One_Plus,
            Delimiters     => ",",
            Implicit_Value => "all"));
      declare
         Text : constant String := Help_Bytes (App);
      begin
         Assert
           (Contains (Text, "--tags[=<TAGS" & ELLIPSIS_UTF_8 & ">]") or else Contains (Text, "--tags[=<TAGS...>]"),
            "021-AC2: Repeatable optional-value option renders --tags[=<TAGS" & ELLIPSIS_UTF_8 & ">]: " & Text);
         Assert
           (Contains (Text, "--labels[=<LABELS" & ELLIPSIS_UTF_8 & ">]")
            or else Contains (Text, "--labels[=<LABELS...>]"),
            "021-AC2: multi-value optional-value option renders --labels[=<LABELS" & ELLIPSIS_UTF_8 & ">]: " & Text);
      end;
   end Test_Optional_Value_Multiple_Ellipsis;

   --  FUNC-HELP-021 AC3: the delimiter annotation lists the declared
   --  characters, quoted, in declaration order, joined per tech spec §4.13;
   --  the placeholder itself is unchanged.
   --  @relation(FUNC-HELP-021)
   procedure Test_Delimiter_Annotation (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name => "tag", Description => "Tag", Arity_In => Ari.One_Plus, Delimiters => ","));
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name => "label", Description => "Label", Arity_In => Ari.One_Plus, Delimiters => ",;"));
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name    => "part",
            Description  => "Part",
            Arity_In     => Ari.One_Plus,
            Delimiters   => ",;:",
            Word_Capture => Aclida.CLI.Arguments.Variadic));
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "many", Description => "Many", Arity_In => Ari.One_Plus));
      declare
         Text  : constant String := Help_Bytes (App);
         Tag   : constant String := Row_Of (Text, "--tag");
         Label : constant String := Row_Of (Text, "--label");
         Part  : constant String := Row_Of (Text, "--part");
         Many  : constant String := Row_Of (Text, "--many");
      begin
         Assert
           (Contains (Tag, "(values separated by ',')"),
            "021-AC3: --tag with ',' carries (values separated by ','): " & Tag);
         Assert
           (Contains (Tag, "--tag <TAG" & ELLIPSIS_UTF_8 & ">") or else Contains (Tag, "--tag <TAG...>"),
            "021-AC3: the placeholder of a delimited option is unchanged: " & Tag);
         Assert
           (Contains (Label, "(values separated by ',' or ';')"),
            "021-AC3: --label with ',;' carries (values separated by ',' or ';'): " & Label);
         Assert
           (Contains (Part, "(values separated by ',', ';' or ':')"),
            "021-AC3: --part with ',;:' carries (values separated by ',', ';' or ':'): " & Part);
         Assert (Many /= "", "021-AC5: --many row must be rendered");
         Assert
           (not Contains (Many, "values separated by"),
            "021-AC5: an option without delimiters has no delimiter annotation: " & Many);
      end;
   end Test_Delimiter_Annotation;

   --  A delimiter code point is cut at its UTF-8 sequence boundaries: the
   --  two-octet U+00E9 stays whole in the annotation, and each code point is
   --  quoted once.
   --  @relation(FUNC-HELP-021)
   procedure Test_Delimiter_Annotation_Multibyte (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Make_Test_Root;
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
   begin
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name   => "mb",
            Description => "Mb",
            Arity_In    => Ari.One_Plus,
            Delimiters  => Aclida.CLI.Arguments.Delimiters (E_Acute & ";")));
      declare
         Row : constant String := Row_Of (Help_Bytes (App), "--mb");
      begin
         Assert
           (Contains (Row, "(values separated by '" & E_Acute & "' or ';')"),
            "021: a two-octet delimiter is one quoted code point: " & Row);
      end;
   end Test_Delimiter_Annotation_Multibyte;

   --  FUNC-HELP-021 (tech spec §4.8): Annot_Delimiters carries the raw
   --  declared set, and the canonical build order is Arity, Repeatable,
   --  Delimiters, Default, Allowed, Env, Deprecated.
   --  @relation(FUNC-HELP-021) @relation(FUNC-HELP-020)
   procedure Test_Delimiter_Annotation_IR_And_Order (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.19 llr_12_help.20
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Add_Option
        (App,
         Port_Options.Create_Option
           (Long_Name           => "ports",
            Description         => "Ports to listen on",
            Arity_In            => Ari.At_Least (2),
            Delimiters          => ",;",
            Occurrences         => Aclida.CLI.Occurrences.Repeatable,
            Is_Deprecated       => True,
            Deprecation_Message => "use --listen",
            Env_Name            => "APP_PORTS",
            Env_Is_Explicit     => True,
            Default_Hint        => "<auto>"));
      declare
         Doc    : Help.Help_Document;
         Lookup : Entry_Lookup;
      begin
         Build_Doc (App, Doc);
         Lookup := Find_Option_Entry (Doc, "--ports");
         Assert (Lookup.Found, "021: the --ports entry must be in the Options section of the help IR");
         if not Lookup.Found then
            return;
         end if;
         declare
            E       : constant Help.Definition_Entry := Lookup.Item;
            I_Arity : constant Natural := Annotation_Index (E, Help.Annot_Arity);
            I_Rep   : constant Natural := Annotation_Index (E, Help.Annot_Repeatable);
            I_Delim : constant Natural := Annotation_Index (E, Help.Annot_Delimiters);
            I_Def   : constant Natural := Annotation_Index (E, Help.Annot_Default_Value);
            I_Allow : constant Natural := Annotation_Index (E, Help.Annot_Allowed_Values);
            I_Env   : constant Natural := Annotation_Index (E, Help.Annot_Env);
            I_Depr  : constant Natural := Annotation_Index (E, Help.Annot_Deprecated);
         begin
            Assert (I_Delim > 0, "021: a delimited option carries an Annot_Delimiters annotation");
            if I_Delim > 0 then
               Assert
                 ((Aclida.CLI.Help.Text_Of (Help.Annotation_Vectors.Element (E.Annotations, I_Delim))) = ",;",
                  "021: Annot_Delimiters.Text holds the raw declared set ',;', got '"
                  & (Aclida.CLI.Help.Text_Of (Help.Annotation_Vectors.Element (E.Annotations, I_Delim)))
                  & "'");
            end if;
            Assert (I_Def > 0, "020: the hint yields an Annot_Default_Value annotation");
            if I_Def > 0 then
               Assert
                 ((Aclida.CLI.Help.Text_Of (Help.Annotation_Vectors.Element (E.Annotations, I_Def))) = "<auto>",
                  "020: Annot_Default_Value.Text holds the hint verbatim, got '"
                  & (Aclida.CLI.Help.Text_Of (Help.Annotation_Vectors.Element (E.Annotations, I_Def)))
                  & "'");
            end if;
            Assert
              (I_Arity > 0 and then I_Rep > 0 and then I_Allow > 0 and then I_Env > 0,
               "021: arity, repeatable, allowed and env annotations must all be present");
            Assert
              (I_Arity < I_Rep and then I_Rep < I_Delim and then I_Delim < I_Def,
               "021: canonical order Arity < Repeatable < Delimiters < Default");
            Assert (I_Def < I_Allow and then I_Allow < I_Env, "021: canonical order Default < Allowed < Env");
            Assert (I_Depr = 0 or else I_Env < I_Depr, "021: canonical order Env < Deprecated");
         end;
      end;

      --  Same order in the rendered row (Deprecated renders before the
      --  description by FUNC-HELP-008, so it is not part of this check).
      declare
         Row : constant String := Row_Of (Help_Bytes (App), "--ports");
      begin
         Assert
           (Pos_Of (Row, "(at least 2 values)") > 0
            and then Pos_Of (Row, "(at least 2 values)") < Pos_Of (Row, "(repeatable)")
            and then Pos_Of (Row, "(repeatable)") < Pos_Of (Row, "(values separated by ',' or ';')")
            and then Pos_Of (Row, "(values separated by ',' or ';')") < Pos_Of (Row, "[default: <auto>]")
            and then Pos_Of (Row, "[default: <auto>]") < Pos_Of (Row, "Allowed:")
            and then Pos_Of (Row, "Allowed:") < Pos_Of (Row, "[env: APP_PORTS"),
            "021: rendered annotations follow the canonical order: " & Row);
      end;
   end Test_Delimiter_Annotation_IR_And_Order;

   --  FUNC-HELP-021 AC5: options without these declarations render as
   --  before (no bracketed placeholder, no delimiter annotation, no
   --  Annot_Delimiters in the IR).
   --  @relation(FUNC-HELP-021)
   procedure Test_Value_Surface_Absent_Renders_As_Before (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.20
      pragma Unreferenced (T);
      Annotated : constant Root.Root_Command_Access := Make_Annotated_Root;
      Variadic  : constant Root.Root_Command_Access := Make_Variadic_Option_Root;
      Text_A    : constant String := Help_Bytes (Annotated);
      Text_V    : constant String := Help_Bytes (Variadic);
      Lookup    : Entry_Lookup;
   begin
      declare
         Variadic_Doc : Help.Help_Document;
      begin
         Build_Doc (Variadic, Variadic_Doc);
         Lookup := Find_Option_Entry (Variadic_Doc, "--files");
         Assert
           (not Contains (Text_A, "[=") and then not Contains (Text_V, "[="),
            "021-AC5: no bracketed optional-value placeholder without the declaration");
         Assert
           (not Contains (Text_A, "values separated by") and then not Contains (Text_V, "values separated by"),
            "021-AC5: no delimiter annotation without declared delimiters");
         Assert (Lookup.Found, "021-AC5: --files entry must be in the Options section");
         Assert
           (not Lookup.Found or else Annotation_Index (Lookup.Item, Help.Annot_Delimiters) = 0,
            "021-AC5: no Annot_Delimiters annotation without declared delimiters");
      end;
   end Test_Value_Surface_Absent_Renders_As_Before;

   ---------------------------------------------------------------------------
   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Releases_On_Normal_Path (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.29
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Before : constant Natural := Doc_Seam.Live_Document_Count;
      Output : Text_Access;
   begin
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Assert (Output.all'Length > 0, "normal Generate_Help must produce output");
      Assert (Doc_Seam.Live_Document_Count = Before, "Generate_Help must leave no live help document (normal path)");
   end Test_Generate_Help_Releases_On_Normal_Path;

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Releases_On_Raising_Renderer (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.26
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Before : constant Natural := Doc_Seam.Live_Document_Count;
      Raised : Boolean := False;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Usage, Raising_Renderer'Access);
      begin
         declare
            Output : constant Aclida.UTF_8.UTF_8_String :=
              Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
            pragma Unreferenced (Output);
         begin
            null;
         end;
      exception
         when Failure_Renderer_Error =>
            Raised := True;
      end;
      Assert (Raised, "the section-renderer exception must propagate unchanged");
      Assert
        (Doc_Seam.Live_Document_Count = Before,
         "Generate_Help must release the help IR when a section renderer raises");
   end Test_Generate_Help_Releases_On_Raising_Renderer;

   --  W2-RL3 R3: the renderer builds a temporary merged Definition_List per
   --  entries section; it must be released on the normal path.
   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Releases_Merged_List_On_Normal_Path (T : in out Help_Pipeline_Test) is
      --@covers none: renderer merged-list release is not stated by a test-verified requirement (llr_12_help.29 covers
      --  builder allocations)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Before : constant Natural := Doc_Seam.Live_Merged_List_Count;
      Output : Text_Access;
   begin
      Root.Add_Example (R, Help.Make_Example (("Run it"), ("testapp run")));
      Output := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80)));
      Assert (Output.all'Length > 0, "normal Generate_Help must produce output");
      Assert
        (Doc_Seam.Live_Merged_List_Count = Before,
         "Generate_Help must release the merged definition list (normal path)");
   end Test_Render_Releases_Merged_List_On_Normal_Path;

   --  W2-RL3 R3: the merged list must also be released when a later section's
   --  custom renderer raises, so a rendering that walks several entries
   --  sections leaks nothing.
   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Releases_Merged_List_On_Raising_Renderer (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.26
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Before : constant Natural := Doc_Seam.Live_Merged_List_Count;
      Raised : Boolean := False;
   begin
      Root.Add_Example (R, Help.Make_Example (("Run it"), ("testapp run")));
      Root.Set_Epilogue (R, (String_Types.To_String_Type ("epilogue text")));
      Root.Set_Section_Renderer (R, Help.Section_Epilogue, Raising_Renderer'Access);
      begin
         declare
            Output : constant Aclida.UTF_8.UTF_8_String :=
              Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
            pragma Unreferenced (Output);
         begin
            null;
         end;
      exception
         when Failure_Renderer_Error =>
            Raised := True;
      end;
      Assert (Raised, "the section-renderer exception must propagate unchanged");
      Assert
        (Doc_Seam.Live_Merged_List_Count = Before,
         "Generate_Help must release the merged definition list when a later section renderer raises");
   end Test_Render_Releases_Merged_List_On_Raising_Renderer;

   --  W2-RL3 R6: Render rejects a never-built handle through its Is_Built
   --  precondition (Assertion_Error) instead of dereferencing null.
   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Unbuilt_Handle_Assertion (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      Doc    : Help.Help_Document;
      Raised : Boolean := False;
   begin
      Assert (not Help.Is_Built (Doc), "a default handle must not be built");
      begin
         declare
            Output : constant Aclida.UTF_8.UTF_8_String := Renderer.Render (Doc);
            pragma Unreferenced (Output);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Render must reject a never-built handle with an assertion");
   end Test_Render_Unbuilt_Handle_Assertion;

   --  W2-RL3 R6: Render rejects a freed handle; Free clears Is_Built.
   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Freed_Handle_Assertion (T : in out Help_Pipeline_Test) is
      --@covers llr_12_help.21
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : Help.Help_Document;
      Raised : Boolean := False;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Assert (Help.Is_Built (Doc), "the builder must establish Is_Built");
      Help.Free (Doc);
      Assert (not Help.Is_Built (Doc), "Free must clear Is_Built");
      begin
         declare
            Output : constant Aclida.UTF_8.UTF_8_String := Renderer.Render (Doc);
            pragma Unreferenced (Output);
         begin
            null;
         end;
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Render must reject a freed handle with an assertion");
   end Test_Render_Freed_Handle_Assertion;

   --  Test Suite Registration
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Help_Pipeline_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Suite A: IR Construction
      S.Add_Test (Caller.Create ("Test_Build_Returns_Document", Test_Build_Returns_Document'Access));
      S.Add_Test (Caller.Create ("Test_Build_Width_Propagated", Test_Build_Width_Propagated'Access));
      S.Add_Test (Caller.Create ("Test_Build_Has_Usage_Section", Test_Build_Has_Usage_Section'Access));
      S.Add_Test (Caller.Create ("Test_Build_Has_Options_Section", Test_Build_Has_Options_Section'Access));
      S.Add_Test (Caller.Create ("Test_Build_Hidden_Section_Excluded", Test_Build_Hidden_Section_Excluded'Access));
      S.Add_Test (Caller.Create ("Test_Build_Custom_Section_Order", Test_Build_Custom_Section_Order'Access));

      --  Suite B: Renderer Output
      S.Add_Test (Caller.Create ("Test_Render_Non_Empty_Output", Test_Render_Non_Empty_Output'Access));
      S.Add_Test (Caller.Create ("Test_Render_Width_Respected", Test_Render_Width_Respected'Access));
      S.Add_Test (Caller.Create ("Test_Render_Custom_Renderer_Invoked", Test_Render_Custom_Renderer_Invoked'Access));
      S.Add_Test (Caller.Create ("Test_Render_Hidden_Section_Absent", Test_Render_Hidden_Section_Absent'Access));

      --  Suite C: Layout Primitives
      S.Add_Test (Caller.Create ("Test_Word_Wrap_Wraps_Long_Text", Test_Word_Wrap_Wraps_Long_Text'Access));
      S.Add_Test (Caller.Create ("Test_Word_Wrap_Preserves_Short_Text", Test_Word_Wrap_Preserves_Short_Text'Access));
      S.Add_Test (Caller.Create ("Test_Pad_Right_Exact_Width", Test_Pad_Right_Exact_Width'Access));
      S.Add_Test (Caller.Create ("Test_Pad_Right_Already_Width", Test_Pad_Right_Already_Width'Access));
      S.Add_Test (Caller.Create ("Test_Pad_Right_Multibyte_Exact", Test_Pad_Right_Multibyte_Exact'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Pad_Right_Rejects_Unrepresentable_Width", Test_Pad_Right_Rejects_Unrepresentable_Width'Access));
      S.Add_Test
        (Caller.Create ("Test_Wrap_Keeps_Multibyte_Words_Whole", Test_Wrap_Keeps_Multibyte_Words_Whole'Access));
      S.Add_Test (Caller.Create ("Test_Pad_Right_Counts_Code_Points", Test_Pad_Right_Counts_Code_Points'Access));
      S.Add_Test (Caller.Create ("Test_Measure_Definition_Width_Basic", Test_Measure_Definition_Width_Basic'Access));
      S.Add_Test
        (Caller.Create ("Test_Measure_Definition_Width_Multibyte", Test_Measure_Definition_Width_Multibyte'Access));
      S.Add_Test (Caller.Create ("Test_Measure_Definition_Width_Capped", Test_Measure_Definition_Width_Capped'Access));
      S.Add_Test (Caller.Create ("Test_Render_Definition_List_Aligned", Test_Render_Definition_List_Aligned'Access));

      --  Suite D: Customization API
      S.Add_Test
        (Caller.Create ("Test_Hide_Section_Excludes_From_Output", Test_Hide_Section_Excludes_From_Output'Access));
      S.Add_Test
        (Caller.Create ("Test_Show_Section_Restores_Visibility", Test_Show_Section_Restores_Visibility'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hide_Protected_Usage_Section_Is_Ignored", Test_Hide_Protected_Usage_Section_Is_Ignored'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Hide_Protected_Header_Section_Is_Ignored", Test_Hide_Protected_Header_Section_Is_Ignored'Access));
      S.Add_Test (Caller.Create ("Test_Set_Section_Order_Honored", Test_Set_Section_Order_Honored'Access));
      S.Add_Test (Caller.Create ("Test_Set_Section_Renderer_Invoked", Test_Set_Section_Renderer_Invoked'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Clear_Section_Renderer_Restores_Default", Test_Clear_Section_Renderer_Restores_Default'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Set_Command_Category_Display_Priority", Test_Set_Command_Category_Display_Priority'Access));
      S.Add_Test
        (Caller.Create ("Test_Set_Option_Category_Display_Priority", Test_Set_Option_Category_Display_Priority'Access));

      --  Suite E: End-to-end Integration
      S.Add_Test (Caller.Create ("Test_Generate_Help_Returns_Non_Empty", Test_Generate_Help_Returns_Non_Empty'Access));
      S.Add_Test (Caller.Create ("Test_Generate_Help_Width_Applied", Test_Generate_Help_Width_Applied'Access));
      S.Add_Test
        (Caller.Create ("Test_Generate_Help_Custom_Order_Reflected", Test_Generate_Help_Custom_Order_Reflected'Access));
      S.Add_Test
        (Caller.Create ("Test_Generate_Help_Hidden_Section_Absent", Test_Generate_Help_Hidden_Section_Absent'Access));
      S.Add_Test (Caller.Create ("Test_Generate_Help_Subcommand", Test_Generate_Help_Subcommand'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Deprecated_Subcommand_Help_Changes_Text_Length",
            Test_Deprecated_Subcommand_Help_Changes_Text_Length'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Deprecated_Positional_Help_Changes_Text_Length",
            Test_Deprecated_Positional_Help_Changes_Text_Length'Access));

      --  Suite F: Pass A — Usage Prefix, Authors Block, Annotation Regression
      S.Add_Test
        (Caller.Create ("Test_Usage_Line_Starts_With_Program_Name", Test_Usage_Line_Starts_With_Program_Name'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Usage_Line_With_Path_Starts_With_Program_Name",
            Test_Usage_Line_With_Path_Starts_With_Program_Name'Access));
      S.Add_Test (Caller.Create ("Test_Authors_Single_Line_Two_Authors", Test_Authors_Single_Line_Two_Authors'Access));
      S.Add_Test (Caller.Create ("Test_Authors_Empty_No_Authors_Line", Test_Authors_Empty_No_Authors_Line'Access));
      S.Add_Test
        (Caller.Create ("Test_Default_Value_Annotation_In_Output", Test_Default_Value_Annotation_In_Output'Access));
      S.Add_Test
        (Caller.Create ("Test_Allowed_Values_Annotation_In_Output", Test_Allowed_Values_Annotation_In_Output'Access));
      S.Add_Test (Caller.Create ("Test_Deprecated_Annotation_In_Output", Test_Deprecated_Annotation_In_Output'Access));
      S.Add_Test (Caller.Create ("Test_Negatable_Flag_Syntax_In_Output", Test_Negatable_Flag_Syntax_In_Output'Access));
      S.Add_Test (Caller.Create ("Test_Visible_Flag_Default_In_Output", Test_Visible_Flag_Default_In_Output'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Usage_Line_Lists_Positional_Arguments_In_Order",
            Test_Usage_Line_Lists_Positional_Arguments_In_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Positional_Arguments_Render_In_Arguments_Section",
            Test_Positional_Arguments_Render_In_Arguments_Section'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Options_Section_Excludes_Positional_Arguments",
            Test_Options_Section_Excludes_Positional_Arguments'Access));
      --  FUNC-HELP-013 / FUNC-HELP-014 variadic indicator tests
      S.Add_Test
        (Caller.Create
           ("Test_Required_Variadic_Token_In_Usage_Line", Test_Required_Variadic_Token_In_Usage_Line'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line",
            Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Required_Variadic_Token_In_Arguments_Table", Test_Required_Variadic_Token_In_Arguments_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table",
            Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table'Access));
      S.Add_Test (Caller.Create ("Test_Optional_Variadic_Token_Shape", Test_Optional_Variadic_Token_Shape'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line", Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Variadic_Option_Ellipsis_In_Options_Table", Test_Variadic_Option_Ellipsis_In_Options_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Variadic_Option_No_Old_Form_In_Options_Table",
            Test_Variadic_Option_No_Old_Form_In_Options_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Deprecated_Text_Precedes_Description_In_Default_Output",
            Test_Deprecated_Text_Precedes_Description_In_Default_Output'Access));
      S.Add_Test
        (Caller.Create
           ("Test_All_Five_Annotations_In_Canonical_Order", Test_All_Five_Annotations_In_Canonical_Order'Access));

      --  Suite G: Pass B — Options Format Configuration
      S.Add_Test
        (Caller.Create
           ("Test_Default_Options_Format_Config_Returns_Config",
            Test_Default_Options_Format_Config_Returns_Config'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Set_Get_Options_Format_Config_Roundtrip", Test_Set_Get_Options_Format_Config_Roundtrip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Is_Valid_Options_Format_Config_Valid_Config",
            Test_Is_Valid_Options_Format_Config_Valid_Config'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid",
            Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Field_Description_Placement_New_Line_In_Output",
            Test_Field_Description_Placement_New_Line_In_Output'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Annotation_Field_Placement_Left_Is_Invalid", Test_Annotation_Field_Placement_Left_Is_Invalid'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Set_Options_Format_Config_Invalid_Config_Is_Refused",
            Test_Set_Options_Format_Config_Invalid_Config_Is_Refused'Access));

      --  Suite H: Pass A — Group Description Rendering
      S.Add_Test
        (Caller.Create
           ("Test_Group_Description_Renders_Between_Title_And_Entries",
            Test_Group_Description_Renders_Between_Title_And_Entries'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Group_Description_Blank_Line_Before_Entries",
            Test_Group_Description_Blank_Line_Before_Entries'Access));
      S.Add_Test (Caller.Create ("Test_Blank_Line_Between_Groups", Test_Blank_Line_Between_Groups'Access));

      --  Suite I: Option value surface (FUNC-HELP-020, FUNC-HELP-021)
      S.Add_Test
        (Caller.Create ("Test_Default_Hint_Renders_Like_Default", Test_Default_Hint_Renders_Like_Default'Access));
      S.Add_Test
        (Caller.Create ("Test_Multi_Value_Default_Renders_Joined", Test_Multi_Value_Default_Renders_Joined'Access));
      S.Add_Test (Caller.Create ("Test_Default_Hint_In_Env_Section", Test_Default_Hint_In_Env_Section'Access));
      S.Add_Test (Caller.Create ("Test_Default_Hint_Not_Translated", Test_Default_Hint_Not_Translated'Access));
      S.Add_Test (Caller.Create ("Test_Env_Default_Hint_Precondition", Test_Env_Default_Hint_Precondition'Access));
      S.Add_Test (Caller.Create ("Test_Optional_Value_Placeholder", Test_Optional_Value_Placeholder'Access));
      S.Add_Test
        (Caller.Create ("Test_Optional_Value_Multiple_Ellipsis", Test_Optional_Value_Multiple_Ellipsis'Access));
      S.Add_Test (Caller.Create ("Test_Delimiter_Annotation", Test_Delimiter_Annotation'Access));
      S.Add_Test (Caller.Create ("Test_Delimiter_Annotation_Multibyte", Test_Delimiter_Annotation_Multibyte'Access));
      S.Add_Test
        (Caller.Create ("Test_Delimiter_Annotation_IR_And_Order", Test_Delimiter_Annotation_IR_And_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Value_Surface_Absent_Renders_As_Before", Test_Value_Surface_Absent_Renders_As_Before'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Generate_Help_Releases_On_Normal_Path", Test_Generate_Help_Releases_On_Normal_Path'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Generate_Help_Releases_On_Raising_Renderer", Test_Generate_Help_Releases_On_Raising_Renderer'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Render_Releases_Merged_List_On_Normal_Path", Test_Render_Releases_Merged_List_On_Normal_Path'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Render_Releases_Merged_List_On_Raising_Renderer",
            Test_Render_Releases_Merged_List_On_Raising_Renderer'Access));
      S.Add_Test (Caller.Create ("Test_Render_Unbuilt_Handle_Assertion", Test_Render_Unbuilt_Handle_Assertion'Access));
      S.Add_Test (Caller.Create ("Test_Render_Freed_Handle_Assertion", Test_Render_Freed_Handle_Assertion'Access));

      return S;
   end Suite;

end Aclida_Help_Pipeline_Tests;
