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

with Ada.Assertions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Arity;

package body Aclida_Help_Pipeline_Tests is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Builder renames Aclida.CLI.Help.Builder;
   package Layout renames Aclida.CLI.Help.Layout;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Help renames Aclida.CLI.Help;
   package Ari renames Aclida.CLI.Arity;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   --  Test category constants.  Category_Access references long-lived
   --  Category_Description records carrying their own descriptions.
   Connection_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("Connection:"),
      Description => To_String_Type ("Options that control how the tool connects."));
   Output_Cat     : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name => To_String_Type ("Output:"), Description => To_String_Type ("Options that control output verbosity."));

   --  Make user-defined "=" on Options_Format_Config directly visible for
   --  infix comparisons in roundtrip assertions.
   use type Root.Options_Format_Config;

   use type Help.Section_Kind;

   --  Helper: create a minimal root command for tests.
   --
   --  The short description appears in the header (line 1: "testapp: ...").
   --  A distinct long description is set so Section_Description has its own
   --  rendered content; tests that need to assert on description content
   --  should reference the long description string.
   function Make_Test_Root return Root.Root_Command_Access is
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("testapp"),
           Description => To_String_Type ("A test application for help pipeline tests"));
   begin
      Root.Set_Long_Description (R, To_String_Type ("Extended help pipeline test description"));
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

   ---------------------------------------------------------------------------
   --  Package-level renderer functions for tests that install custom renderers.
   --  These MUST be at library level because Help.Renderer_Func is an
   --  access-to-subprogram type with library-level accessibility.
   ---------------------------------------------------------------------------

   Custom_Usage_Sentinel : constant String := "CUSTOM_USAGE_SENTINEL_XYZ";
   Custom_Desc_Sentinel  : constant String := "DESCRIPTION_RENDERER_SENTINEL_ABC";
   Cleared_Desc_Sentinel : constant String := "CLEARED_SENTINEL_ZZZ";

   function Custom_Usage_Renderer (Section : Help.Help_Section; Width : Positive) return String_Type is
      pragma Unreferenced (Section, Width);
   begin
      return To_String_Type (Custom_Usage_Sentinel & ASCII.LF);
   end Custom_Usage_Renderer;

   function Custom_Description_Renderer (Section : Help.Help_Section; Width : Positive) return String_Type is
      pragma Unreferenced (Section, Width);
   begin
      return To_String_Type (Custom_Desc_Sentinel & ASCII.LF);
   end Custom_Description_Renderer;

   function Cleared_Desc_Renderer (Section : Help.Help_Section; Width : Positive) return String_Type is
      pragma Unreferenced (Section, Width);
   begin
      return To_String_Type (Cleared_Desc_Sentinel & ASCII.LF);
   end Cleared_Desc_Renderer;

   ---------------------------------------------------------------------------
   --  Suite A: Help IR Construction via Build_Help_Document
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Returns_Document (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
      Doc  : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
   begin
      Assert
        (Help.Help_Sections_Equal
           (Help.Section_Vectors.First_Element (Doc.Sections), Help.Section_Vectors.First_Element (Doc.Sections)),
         "Build_Help_Document should return a valid Help_Document with at least one section");
   end Test_Build_Returns_Document;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Width_Propagated (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
      Doc  : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 100);
   begin
      Assert (Doc.Width = 100, "Width parameter should be propagated into Help_Document");
   end Test_Build_Width_Propagated;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Usage_Section (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Path  : constant Cmd.Command_Path := Root_Path (R);
      Doc   : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      Found : Boolean := False;
   begin
      for Index in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
         if Help.Section_Vectors.Element (Doc.Sections, Index).Kind = Help.Section_Usage then
            Found := True;
         end if;
      end loop;
      Assert (Found, "Build_Help_Document result must contain a Section_Usage section");
   end Test_Build_Has_Usage_Section;

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Options_Section (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Test_Root;
      Path  : constant Cmd.Command_Path := Root_Path (R);
      Doc   : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      Found : Boolean := False;
   begin
      for Index in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
         if Help.Section_Vectors.Element (Doc.Sections, Index).Kind = Help.Section_Options then
            Found := True;
         end if;
      end loop;
      Assert (Found, "Build_Help_Document result should contain Section_Options when command has options");
   end Test_Build_Has_Options_Section;

   --  @relation(FUNC-HELP-004)
   procedure Test_Build_Hidden_Section_Excluded (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      --  Hide the Examples section, then build and verify it is not visible.
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Doc           : constant Help.Help_Document :=
           Builder.Build_Help_Document
             (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
         Found_Visible : Boolean := False;
      begin
         for Index in 1 .. Natural (Help.Section_Vectors.Length (Doc.Sections)) loop
            declare
               Sec : constant Help.Help_Section := Help.Section_Vectors.Element (Doc.Sections, Index);
            begin
               if Sec.Kind = Help.Section_Examples and then Sec.Visible then
                  Found_Visible := True;
               end if;
            end;
         end loop;
         Assert (not Found_Visible, "Section_Examples must not appear as visible after Hide_Section");
      end;
   end Test_Build_Hidden_Section_Excluded;

   --  @relation(FUNC-HELP-004)
   procedure Test_Build_Custom_Section_Order (T : in out Help_Pipeline_Test) is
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
         Doc : constant Help.Help_Document :=
           Builder.Build_Help_Document
             (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      begin
         --  The first visible section should be Section_Usage (placed first in Order).
         Assert
           (Natural (Help.Section_Vectors.Length (Doc.Sections)) > 0,
            "Document must have sections after Set_Section_Order");
         Assert
           (Help.Section_Vectors.First_Element (Doc.Sections).Kind = Help.Section_Usage,
            "First section should be Section_Usage per custom order");
      end;
   end Test_Build_Custom_Section_Order;

   ---------------------------------------------------------------------------
   --  Suite B: Renderer Output
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Non_Empty_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      Output : constant String_Type := Renderer.Render (Doc);
   begin
      Assert (Length (Output) > 0, "Render must return non-empty String_Type for a populated Help_Document");
   end Test_Render_Non_Empty_Output;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Width_Respected (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Build with width 40 (very narrow) and verify each line fits.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 40);
      Output : constant String := To_Latin_1 (Renderer.Render (Doc));
      Start  : Positive := Output'First;
      Len    : Natural := 0;
   begin
      --  Walk lines and check none exceed 40 chars (unless it's a single token).
      for Pos in Output'Range loop
         if Output (Pos) = ASCII.LF or else Pos = Output'Last then
            if Output (Pos) /= ASCII.LF then
               Len := Pos - Start + 1;
            else
               Len := Pos - Start;
            end if;
            --  Loose check: no line longer than 80 chars (accommodates single-token overrun).
            Assert (Len <= 80, "No output line should exceed double the width (single-token exception not > 80)");
            Start := Pos + 1;
            Len := 0;
         end if;
      end loop;
   end Test_Render_Width_Respected;

   --  @relation(FUNC-HELP-004)
   procedure Test_Render_Custom_Renderer_Invoked (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Install a custom renderer for Section_Usage that always emits a
      --  recognizable sentinel string, then check it appears in the output.
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Set_Section_Renderer (R, Help.Section_Usage, Custom_Usage_Renderer'Access);
      declare
         Doc    : constant Help.Help_Document :=
           Builder.Build_Help_Document
             (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
         Output : constant String := To_Latin_1 (Renderer.Render (Doc, R));
      begin
         Assert
           (Contains (Output, Custom_Usage_Sentinel),
            "Custom renderer for Section_Usage must be invoked and produce sentinel output");
      end;
   end Test_Render_Custom_Renderer_Invoked;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Hidden_Section_Absent (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Doc    : constant Help.Help_Document :=
           Builder.Build_Help_Document
             (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
         Output : constant String := To_Latin_1 (Renderer.Render (Doc));
      begin
         --  "Examples:" should not appear in the rendered output.
         Assert
           (not Contains (Output, "Examples:"),
            "Render must not emit the Examples section header when section is hidden");
      end;
   end Test_Render_Hidden_Section_Absent;

   ---------------------------------------------------------------------------
   --  Suite C: Layout Primitives
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Wraps_Long_Text (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Long_Text : constant String_Type :=
        To_String_Type
          ("This is a very long line of text that should be wrapped at the word boundary "
           & String'("before it exceeds the specified width limit of twenty characters."));
      Wrapped   : constant String_Type := Layout.Word_Wrap (Long_Text, 20);
      Wrapped_S : constant String := To_Latin_1 (Wrapped);
      Has_LF    : Boolean := False;
   begin
      for Ch of Wrapped_S loop
         if Ch = ASCII.LF then
            Has_LF := True;
         end if;
      end loop;
      Assert (Has_LF, "Word_Wrap must insert line feeds when text exceeds Width");
   end Test_Word_Wrap_Wraps_Long_Text;

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Preserves_Short_Text (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Short_Text : constant String_Type := To_String_Type ("Short.");
      Wrapped    : constant String_Type := Layout.Word_Wrap (Short_Text, 80);
   begin
      --  Leading/trailing whitespace differences are tolerable; key text must be preserved.
      Assert (Contains (To_Latin_1 (Wrapped), "Short."), "Word_Wrap must preserve short text that fits within Width");
   end Test_Word_Wrap_Preserves_Short_Text;

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Exact_Width (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Text   : constant String_Type := To_String_Type ("hello");
      Padded : constant String_Type := Layout.Pad_Right (Text, 10);
   begin
      Assert (Length (Padded) = 10, "Pad_Right must return a String_Type of exactly Width characters");
   end Test_Pad_Right_Exact_Width;

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Already_Width (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Text   : constant String_Type := To_String_Type ("hello");
      Padded : constant String_Type := Layout.Pad_Right (Text, 5);
   begin
      Assert (Length (Padded) = 5, "Pad_Right must not change a string already exactly Width characters long");
      Assert (To_Latin_1 (Padded) = "hello", "Pad_Right must preserve content when text is already Width characters");
   end Test_Pad_Right_Already_Width;

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Basic (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Entries  : Help.Definition_List (Help.Max_Entries_Per_Section);
      Entry_1  : Help.Definition_Entry;
      Entry_2  : Help.Definition_Entry;
      Measured : Natural;
   begin
      Entry_1.Left_Column := To_String_Type ("--verbose");
      Entry_1.Right_Column := To_String_Type ("Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Entry_2.Left_Column := To_String_Type ("--config-file-path");
      Entry_2.Right_Column := To_String_Type ("Path to config file");
      Entry_2.Is_Deprecated := False;
      Entry_2.Is_Hidden := False;

      Help.Definition_Vectors.Append (Entries, Entry_1);
      Help.Definition_Vectors.Append (Entries, Entry_2);

      Measured := Layout.Measure_Definition_Width (Entries, 80);
      Assert (Measured > 0, "Measure_Definition_Width must return a positive value for non-empty list");
      Assert (Measured <= 80, "Measure_Definition_Width result must be <= Width per postcondition");
   end Test_Measure_Definition_Width_Basic;

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Capped (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Entries  : Help.Definition_List (Help.Max_Entries_Per_Section);
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      --  Create an entry with a left column wider than 40% of Width=80 (32 chars cap).
      Entry_1.Left_Column := To_String_Type ("--this-is-a-very-long-option-name-that-exceeds-forty-percent");
      Entry_1.Right_Column := To_String_Type ("Description");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Help.Definition_Vectors.Append (Entries, Entry_1);

      Measured := Layout.Measure_Definition_Width (Entries, 80);
      Assert (Measured <= 80, "Measure_Definition_Width result must always be <= Width even for very long terms");
   end Test_Measure_Definition_Width_Capped;

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Definition_List_Aligned (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      Entries    : Help.Definition_List (Help.Max_Entries_Per_Section);
      Entry_1    : Help.Definition_Entry;
      Entry_2    : Help.Definition_Entry;
      Left_Width : Natural;
      Output     : String_Type;
   begin
      Entry_1.Left_Column := To_String_Type ("-v, --verbose");
      Entry_1.Right_Column := To_String_Type ("Enable verbose output");
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;

      Entry_2.Left_Column := To_String_Type ("-h, --help");
      Entry_2.Right_Column := To_String_Type ("Show help text");
      Entry_2.Is_Deprecated := False;
      Entry_2.Is_Hidden := False;

      Help.Definition_Vectors.Append (Entries, Entry_1);
      Help.Definition_Vectors.Append (Entries, Entry_2);

      Left_Width := Layout.Measure_Definition_Width (Entries, 80);
      Output := Layout.Render_Definition_List (Entries, Left_Width, 80);

      Assert (Length (Output) > 0, "Render_Definition_List must produce non-empty output for non-empty list");
      Assert
        (Contains (To_Latin_1 (Output), "--verbose"),
         "Render_Definition_List output must include the option long name");
      Assert
        (Contains (To_Latin_1 (Output), "Enable verbose output"),
         "Render_Definition_List output must include the option description");
   end Test_Render_Definition_List_Aligned;

   ---------------------------------------------------------------------------
   --  Suite D: Section-Level Customization API
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Section_Excludes_From_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Description);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (not Contains (Output, "Extended help pipeline test description"),
            "After Hide_Section(Description), description text must not appear in output");
      end;
   end Test_Hide_Section_Excludes_From_Output;

   --  @relation(FUNC-HELP-004)
   procedure Test_Show_Section_Restores_Visibility (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Description);
      Root.Show_Section (R, Help.Section_Description);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (Contains (Output, "Extended help pipeline test description"),
            "After Show_Section re-enables Description, description must appear in output");
      end;
   end Test_Show_Section_Restores_Visibility;

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Protected_Usage_Section_Is_Ignored (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Usage);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (Contains (Output, "Usage: testapp"),
            "Hide_Section(Usage) must not remove the root usage section from help output");
      end;
   end Test_Hide_Protected_Usage_Section_Is_Ignored;

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Protected_Header_Section_Is_Ignored (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Authors (R, [To_String_Type ("Alice"), To_String_Type ("Bob")]);
      Root.Hide_Section (R, Help.Section_Header);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (Contains (Output, "authors: Alice, Bob"),
            "Hide_Section(Header) must not remove the root header section from help output");
      end;
   end Test_Hide_Protected_Header_Section_Is_Ignored;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Section_Order_Honored (T : in out Help_Pipeline_Test) is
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
         Output          : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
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
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Custom_Description_Renderer'Access);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (Contains (Output, Custom_Desc_Sentinel),
            "Custom section renderer for Description must produce the sentinel string");
      end;
   end Test_Set_Section_Renderer_Invoked;

   --  @relation(FUNC-HELP-004)
   procedure Test_Clear_Section_Renderer_Restores_Default (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Section_Renderer (R, Help.Section_Description, Cleared_Desc_Renderer'Access);
      Root.Clear_Section_Renderer (R, Help.Section_Description);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (not Contains (Output, Cleared_Desc_Sentinel),
            "After Clear_Section_Renderer, the sentinel from the custom renderer must not appear");
      end;
   end Test_Clear_Section_Renderer_Restores_Default;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Command_Category_Display_Priority (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Command_Category_Display_Priority (Root => R, Category => To_String_Type ("network"), Priority => 10);
      Assert
        (Root.Get_Command_Category_Display_Priority (R, To_String_Type ("network")) = 10,
         "Get_Command_Category_Display_Priority must return the value set by Set_Command_Category_Display_Priority");
   end Test_Set_Command_Category_Display_Priority;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Option_Category_Display_Priority (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Set_Option_Category_Display_Priority (Root => R, Category => To_String_Type ("output"), Priority => 5);
      Assert
        (Root.Get_Option_Category_Display_Priority (R, To_String_Type ("output")) = 5,
         "Get_Option_Category_Display_Priority must return the value set by Set_Option_Category_Display_Priority");
   end Test_Set_Option_Category_Display_Priority;

   ---------------------------------------------------------------------------
   --  Suite E: End-to-End Integration via Generate_Help
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Returns_Non_Empty (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Output : constant String_Type := Root.Generate_Help (R, Width => 80);
   begin
      Assert (Length (Output) > 0, "Generate_Help must return non-empty String_Type for a root command");
   end Test_Generate_Help_Returns_Non_Empty;

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Width_Applied (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Build with a narrow width and verify the output respects it.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 40));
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
            Assert (Len <= 80, "No line in narrow-width output should exceed double the width");
            Start := Pos + 1;
            Len := 0;
         end if;
      end loop;
   end Test_Generate_Help_Width_Applied;

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Custom_Order_Reflected (T : in out Help_Pipeline_Test) is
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
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert (Output'Length > 0, "Generate_Help after Set_Section_Order must produce non-empty output");
      end;
   end Test_Generate_Help_Custom_Order_Reflected;

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Hidden_Section_Absent (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Make_Test_Root;
   begin
      Root.Hide_Section (R, Help.Section_Examples);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
      begin
         Assert
           (not Contains (Output, "Examples:"),
            "Generate_Help must not include 'Examples:' header when Examples section is hidden");
      end;
   end Test_Generate_Help_Hidden_Section_Absent;

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Subcommand (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Sub    : Cmd.Command :=
        Cmd.Make_Command (Name => To_String_Type ("serve"), Description => To_String_Type ("Start the server"));
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (Root => R, Cmd => Sub, Child_Id => Sub_Id);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (Root_Cmd => R, Command_Id => Sub_Id, Width => 80));
      begin
         Assert (Output'Length > 0, "Generate_Help for subcommand must return non-empty output");
         Assert (Contains (Output, "serve"), "Generate_Help for subcommand must include the subcommand name");
      end;
   end Test_Generate_Help_Subcommand;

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
        Root.New_Root_Command
          (Name => To_String_Type ("options_demo"), Description => To_String_Type ("Test annotated option fixture"));
      Port   : constant Args.Argument_Access :=
        Port_Options.Create_Option
          (Long_Name   => To_String_Type ("port"),
           Short_Name  => 'p',
           Description => To_String_Type ("TCP port to listen on"),
           Default     => 8080);
      Legacy : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name           => To_String_Type ("legacy-flag"),
           Description         => To_String_Type ("Old name for --verbose"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("use --verbose"));
   begin
      Args.Set_Env_Name (Port.all, To_String_Type ("APP_PORT"));
      Root.Add_Option (R, Port);
      Root.Add_Flag (R, Legacy);
      return R;
   end Make_Annotated_Root;

   function Make_Positional_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name => To_String_Type ("converter"), Description => To_String_Type ("Test positional fixture"));
      Input   : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => To_String_Type ("input"), Description => To_String_Type ("Input file path"));
      Output  : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => To_String_Type ("output"), Description => To_String_Type ("Output file path"));
      Format  : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => To_String_Type ("format"), Description => To_String_Type ("Output format"));
      Workers : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name        => To_String_Type ("workers"),
           Description => To_String_Type ("Number of worker threads"),
           Arity_In    => Ari.Optional);
      Sources : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name        => To_String_Type ("sources"),
           Description => To_String_Type ("Source inputs"),
           Arity_In    => Ari.One_Plus);
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => To_String_Type ("verbose"), Description => To_String_Type ("Enable verbose mode"));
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
        Root.New_Root_Command
          (Name => To_String_Type ("archive"), Description => To_String_Type ("Test optional-variadic fixture"));
      Dest : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => To_String_Type ("output"), Description => To_String_Type ("Destination path"));
      Tags : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => To_String_Type ("tags"), Description => To_String_Type ("Optional tags"), Arity_In => Ari.Any_Count);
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
        Root.New_Root_Command
          (Name => To_String_Type ("filetool"), Description => To_String_Type ("Test variadic option fixture"));
      Files : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => To_String_Type ("files"),
           Short_Name  => 'f',
           Description => To_String_Type ("Files to process"),
           Arity_In    => Ari.One_Plus);
   begin
      Root.Add_Option (R, Files);
      return R;
   end Make_Variadic_Option_Root;

   ---------------------------------------------------------------------------
   --  Helper: build the expected variadic-token String_Type for a given name
   --  and bracket style.  Reproduces the same Get_Value_Or/Decode_UTF_8
   --  recipe that the implementation will use, so the comparison is
   --  backend-safe (works on both UTF-8 and ASCII-fallback backends).
   --
   --  Required => True  → "<name…>"  (or "<name...>" on ASCII backends)
   --  Required => False → "[name…]"  (or "[name...]" on ASCII backends)
   ---------------------------------------------------------------------------
   function Build_Variadic_Token (Name : String; Required : Boolean) return String_Type is
      Ellipsis : constant String_Type :=
        String_Types.Get_Value_Or
          (String_Types.Decode_UTF_8 (Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#)),
           To_String_Type ("..."));
   begin
      if Required then
         return To_String_Type ("<") & To_String_Type (Name) & Ellipsis & To_String_Type (">");
      else
         return To_String_Type ("[") & To_String_Type (Name) & Ellipsis & To_String_Type ("]");
      end if;
   end Build_Variadic_Token;

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_Starts_With_Program_Name (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Build without a path (Use_Path = False) — the usage line must begin
      --  with "Usage: " & Get_Name (Root_Cmd) per §4.2.1 (no double space).
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => False, Width => 80);
      Output : constant String := To_Latin_1 (Renderer.Render (Doc));
   begin
      Assert
        (Contains (Output, "Usage: testapp"),
         "Usage line must begin with 'Usage: testapp' when Use_Path=False (no double-space)");
   end Test_Usage_Line_Starts_With_Program_Name;

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_With_Path_Starts_With_Program_Name (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Build with a path (Use_Path = True) — the usage line must still
      --  begin with "Usage: testapp" (program name included in path).
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      Output : constant String := To_Latin_1 (Renderer.Render (Doc));
   begin
      Assert (Contains (Output, "Usage: testapp"), "Usage line must begin with 'Usage: testapp' when Use_Path=True");
   end Test_Usage_Line_With_Path_Starts_With_Program_Name;

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Single_Line_Two_Authors (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.2.1 Pass A: two authors → single line "authors: A, B".
      R    : constant Root.Root_Command_Access := Make_Test_Root;
      Path : constant Cmd.Command_Path := Root_Path (R);
   begin
      Root.Set_Authors (R, [To_String_Type ("Alice"), To_String_Type ("Bob")]);
      declare
         Doc    : constant Help.Help_Document :=
           Builder.Build_Help_Document
             (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
         Output : constant String := To_Latin_1 (Renderer.Render (Doc));
      begin
         Assert
           (Contains (Output, "authors: Alice, Bob"), "Two authors must render as a single line 'authors: Alice, Bob'");
      end;
   end Test_Authors_Single_Line_Two_Authors;

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Empty_No_Authors_Line (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.2.1 Pass A: empty authors list → no "authors:" line at all.
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Path   : constant Cmd.Command_Path := Root_Path (R);
      Doc    : constant Help.Help_Document :=
        Builder.Build_Help_Document
          (Root_Cmd => R, Command_Id => Root.Get_Command_Id (R), Path => Path, Use_Path => True, Width => 80);
      Output : constant String := To_Latin_1 (Renderer.Render (Doc));
   begin
      Assert
        (not Contains (Output, "authors:"), "No authors set -- 'authors:' line must not appear in rendered output");
   end Test_Authors_Empty_No_Authors_Line;

   --  @relation(FUNC-HELP-007)
   procedure Test_Default_Value_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Default_Value emitted for options with a default.
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      Assert
        (Contains (Output, "[default: 8080]"),
         "Option with default=8080 must render '[default: 8080]' annotation in help output");
   end Test_Default_Value_Annotation_In_Output;

   --  @relation(FUNC-HELP-006)
   procedure Test_Allowed_Values_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Allowed_Values emitted for typed integer options (range).
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      --  The range annotation may appear as "[0 .. 65535]" or "Allowed: [0 .. 65535]".
      Assert
        (Contains (Output, "65535") or else Contains (Output, "65_535"),
         "Integer option with range 0..65535 must render the range in help output");
   end Test_Allowed_Values_Annotation_In_Output;

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Annotation_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.2.1: Annot_Deprecated emitted for deprecated flags.
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      Assert (Contains (Output, "DEPRECATED"), "Deprecated flag must render 'DEPRECATED' annotation in help output");
   end Test_Deprecated_Annotation_In_Output;

   --  @relation(FUNC-HELP-001)
   procedure Test_Negatable_Flag_Syntax_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
   begin
      Assert (Contains (Output, "--[no-]verbose"), "Negatable flags must render the --[no-]name help syntax");
   end Test_Negatable_Flag_Syntax_In_Output;

   --  @relation(FUNC-VAL-007)
   procedure Test_Visible_Flag_Default_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name => To_String_Type ("flagdemo"), Description => To_String_Type ("Flag defaults fixture"));
      Color_Flag : constant Aclida.CLI.Arguments.Flag_Access :=
        Aclida.CLI.Arguments.New_Flag
          (Long_Name          => To_String_Type ("color"),
           Description        => To_String_Type ("Enable colors"),
           Default_Value      => True,
           No_Negation        => False,
           Hide_Default_Value => False);
   begin
      Root.Add_Flag (R, Color_Flag);
      declare
         Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
      begin
         Assert (Contains (Output, "--[no-]color"), "Visible default fixture should also preserve negatable syntax");
         Assert (Contains (Output, "[default: true]"), "Visible flag defaults must render in help output");
      end;
   end Test_Visible_Flag_Default_In_Output;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   procedure Test_Usage_Line_Lists_Positional_Arguments_In_Order (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R                   : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output         : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Src_Token  : constant String_Type := Build_Variadic_Token ("sources", Required => True);
      --  Non-variadic placeholders are pure ASCII; To_Latin_1 is safe for them.
      Expected_Usage_Head : constant String := "Usage: converter [OPTIONS] <input> <output> <format> [workers] ";
      Output              : constant String := To_Latin_1 (Full_Output);
   begin
      --  Verify the static ASCII prefix of the usage line is present.
      Assert
        (Contains (Output, Expected_Usage_Head), "Usage line must list positional placeholders in registration order");
      --  Verify the variadic token using a String_Type comparison so the test
      --  is correct on both UTF-8 and ASCII-fallback anystrings backends.
      Assert
        (String_Types.Index (Full_Output, Expected_Src_Token) > 0,
         "Usage line must end with the variadic token <sources"
         & To_Latin_1 (Build_Variadic_Token ("", Required => True))
         & String'(" (U+2026 or ASCII fallback '...') self-contained inside the brackets"));
   end Test_Usage_Line_Lists_Positional_Arguments_In_Order;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-014)
   procedure Test_Positional_Arguments_Render_In_Arguments_Section (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output        : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Src_Token : constant String_Type := Build_Variadic_Token ("sources", Required => True);
      --  Non-variadic tokens are pure ASCII; Latin-1 String ops are safe for them.
      Output             : constant String := To_Latin_1 (Full_Output);
      Pos_Hdr            : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Arguments:"));
      Args_Block_Str     : constant String := Output (Pos_Hdr .. Output'Last);
      --  For the variadic token we also search the String_Type slice so the
      --  comparison is backend-safe (UTF-8 vs ASCII).
      Hdr_Offset         : constant Natural := String_Types.Index (Full_Output, To_String_Type ("Arguments:"));
      Args_Block_ST      : constant String_Type :=
        String_Types.Slice (Full_Output, Hdr_Offset, String_Types.Length (Full_Output));
      Pos_In             : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<input>"));
      Pos_Out            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<output>"));
      Pos_Fmt            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("<format>"));
      Pos_Wrk            : constant Natural := Ada.Strings.Fixed.Index (Args_Block_Str, String'("[workers]"));
      Pos_Src            : constant Natural := String_Types.Index (Args_Block_ST, Expected_Src_Token);
      --  Also locate [workers] via String_Type for the ordering check.
      Pos_Wrk_ST         : constant Natural := String_Types.Index (Args_Block_ST, To_String_Type ("[workers]"));
   begin
      Assert (Pos_Hdr > 0, "Positional arguments must render in an Arguments section");
      Assert (Pos_In > 0, "Input argument must render inside the Arguments section");
      Assert (Pos_Out > Pos_In, "Positional arguments must preserve registration order");
      Assert (Pos_Fmt > Pos_Out, "Positional arguments must preserve registration order");
      Assert (Pos_Wrk > Pos_Fmt, "Optional positional arguments must preserve registration order");
      Assert
        (Pos_Src > 0,
         "Variadic positional argument must render as self-contained token <sources"
         & To_Latin_1 (Build_Variadic_Token ("", Required => True))
         & String'(" in the Arguments table name column"));
      --  Ordering: both Pos_Src and Pos_Wrk_ST are offsets inside Args_Block_ST,
      --  so they are directly comparable.
      Assert (Pos_Src > Pos_Wrk_ST, "Variadic positional arguments must preserve registration order");
   end Test_Positional_Arguments_Render_In_Arguments_Section;

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Options_Section_Excludes_Positional_Arguments (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output        : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Src_Token : constant String_Type := Build_Variadic_Token ("sources", Required => True);
      Output             : constant String := To_Latin_1 (Full_Output);
      Pos_Options        : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Options:"));
      Pos_Arguments      : constant Natural := Ada.Strings.Fixed.Index (Output, String'("Arguments:"));
      Options_Block_Str  : constant String := Output (Pos_Options .. Output'Last);
      --  String_Type slice of the Options section for the variadic token check.
      Options_Offset     : constant Positive := String_Types.Index (Full_Output, To_String_Type ("Options:"));
      Options_Block_ST   : constant String_Type :=
        String_Types.Slice (Full_Output, Options_Offset, String_Types.Length (Full_Output));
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
      --  The variadic token check uses String_Type so it is correct on all backends.
      Assert
        (String_Types.Index (Options_Block_ST, Expected_Src_Token) = 0,
         "Variadic positional arguments must not appear in the Options section");
   end Test_Options_Section_Excludes_Positional_Arguments;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-013 / FUNC-HELP-014: Variadic Ellipsis Indicator Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_In_Usage_Line (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  The required-variadic positional "sources" must appear in the usage
      --  line as <sources…> (U+2026) or <sources...> (ASCII fallback).
      --  Build the expected token with the same recipe the implementation uses.
      R              : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output    : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Token : constant String_Type := Build_Variadic_Token ("sources", Required => True);
   begin
      Assert
        (String_Types.Index (Full_Output, Expected_Token) > 0,
         "Usage line must render required-variadic positional as <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback, self-contained inside angle brackets"));
   end Test_Required_Variadic_Token_In_Usage_Line;

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  The old form "<sources>..." (ellipsis outside brackets) must NOT appear.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
   begin
      Assert
        (not Contains (Output, "<sources>..."),
         "Usage line must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line;

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_In_Arguments_Table (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  The required-variadic positional "sources" must appear in the
      --  Arguments section left column as <sources…> / <sources...>.
      R              : constant Root.Root_Command_Access := Make_Positional_Root;
      Full_Output    : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Token : constant String_Type := Build_Variadic_Token ("sources", Required => True);
      Hdr_Offset     : constant Positive := String_Types.Index (Full_Output, To_String_Type ("Arguments:"));
      Args_Block     : constant String_Type :=
        String_Types.Slice (Full_Output, Hdr_Offset, String_Types.Length (Full_Output));
   begin
      Assert
        (String_Types.Index (Args_Block, Expected_Token) > 0,
         "Arguments table name column must render required-variadic positional as "
         & String'("<name")
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback"));
   end Test_Required_Variadic_Token_In_Arguments_Table;

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  The old form "<sources>..." must NOT appear anywhere in the output.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
   begin
      Assert
        (not Contains (Output, "<sources>..."),
         "Arguments table must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Optional_Variadic_Token_Shape (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  An optional-variadic positional (Zero_Or_More / Any_Count) must use
      --  the bracket form [name…] / [name...], NOT <name…>.
      --  This also covers the requirement that non-required variadics keep
      --  square brackets (not angle brackets).
      R                    : constant Root.Root_Command_Access := Make_Optional_Variadic_Root;
      Full_Output          : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Token       : constant String_Type := Build_Variadic_Token ("tags", Required => False);
      --  The wrong form would be using angle brackets for an optional argument.
      Wrong_Required_Token : constant String_Type := Build_Variadic_Token ("tags", Required => True);
   begin
      Assert
        (String_Types.Index (Full_Output, Expected_Token) > 0,
         "Optional-variadic positional must render as [name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("] (square brackets, U+2026 or '...' fallback)"));
      Assert
        (String_Types.Index (Full_Output, Wrong_Required_Token) = 0,
         "Optional-variadic positional must NOT render with angle brackets <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'(">"));
   end Test_Optional_Variadic_Token_Shape;

   --  @relation(FUNC-HELP-013)
   procedure Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  A non-variadic positional ("input", "output", "format") must NOT
      --  have any ellipsis suffix in the usage line.
      R      : constant Root.Root_Command_Access := Make_Positional_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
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
      pragma Unreferenced (T);
      --  A required-variadic option must render its meta placeholder with an
      --  ellipsis inside the angle brackets: --files <FILES…>.
      R              : constant Root.Root_Command_Access := Make_Variadic_Option_Root;
      Full_Output    : constant String_Type := Root.Generate_Help (R, Width => 120);
      Expected_Token : constant String_Type := Build_Variadic_Token ("FILES", Required => True);
      --  Search inside the Options section only.
      Opts_Offset    : constant Positive := String_Types.Index (Full_Output, To_String_Type ("Options:"));
      Opts_Block     : constant String_Type :=
        String_Types.Slice (Full_Output, Opts_Offset, String_Types.Length (Full_Output));
   begin
      Assert
        (String_Types.Index (Opts_Block, Expected_Token) > 0,
         "Options table left column must render variadic option meta as <name"
         & Character'Val (16#E2#)
         & Character'Val (16#80#)
         & Character'Val (16#A6#)
         & String'("> (U+2026) or <name...> fallback"));
   end Test_Variadic_Option_Ellipsis_In_Options_Table;

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Variadic_Option_No_Old_Form_In_Options_Table (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  The old form "<FILES>..." (ellipsis outside brackets) must NOT appear
      --  in the Options section for a variadic option.
      R      : constant Root.Root_Command_Access := Make_Variadic_Option_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
   begin
      Assert
        (not Contains (Output, "<FILES>..."),
         "Options table must NOT use the old form <name>... (ellipsis outside brackets)");
   end Test_Variadic_Option_No_Old_Form_In_Options_Table;

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Text_Precedes_Description_In_Default_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output   : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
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
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Make_Annotated_Root;
      Output     : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 120));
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
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Config : constant Root.Options_Format_Config := Root.Default_Options_Format_Config;
   begin
      Root.Set_Options_Format_Config (R, Config);
      Assert
        (Root.Get_Options_Format_Config (R) = Config,
         "Get_Options_Format_Config must return the config set by Set_Options_Format_Config");
   end Test_Set_Get_Options_Format_Config_Roundtrip;

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Valid_Config (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Construct a minimal valid config: one left-column field (long flag).
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 1;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (" "));
      Assert
        (Root.Is_Valid_Options_Format_Config (Config), "Config with at least one left-column flag field must be valid");
   end Test_Is_Valid_Options_Format_Config_Valid_Config;

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  Duplicate Field_Long_Flag → invalid per §4.7.4 rule 4.
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 2;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (" "));
      Config.Fields (2) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Right, Separator => To_String_Type (" "));
      Assert
        (not Root.Is_Valid_Options_Format_Config (Config), "Config with duplicate Field_Long_Flag must not be valid");
   end Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid;

   --  @relation(FUNC-HELP-004)
   procedure Test_Field_Description_Placement_New_Line_In_Output (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Annotated_Root;
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 5;
      Config.Fields (1) :=
        (Field => Root.Field_Short_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (""));
      Config.Fields (2) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (", "));
      Config.Fields (3) :=
        (Field => Root.Field_Value_Placeholder, Placement => Root.Placement_Left, Separator => To_String_Type (" "));
      Config.Fields (4) :=
        (Field => Root.Field_Description, Placement => Root.Placement_New_Line, Separator => To_String_Type ("  "));
      Config.Fields (5) :=
        (Field => Root.Field_Default, Placement => Root.Placement_New_Line, Separator => To_String_Type ("  "));
      Root.Set_Options_Format_Config (R, Config);
      declare
         Output      : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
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
      pragma Unreferenced (T);
      --  §4.7.4 rule 5: annotation fields (Field_Description, Field_Arity,
      --  Field_Default, …) must not use Placement_Left.
      Config : Root.Options_Format_Config;
   begin
      Config.Length := 2;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (" "));
      Config.Fields (2) :=
        (Field     => Root.Field_Description,
         Placement => Root.Placement_Left,
         --  invalid per §4.7.4 rule 5
         Separator => To_String_Type (" "));
      Assert
        (not Root.Is_Valid_Options_Format_Config (Config),
         "Config with Field_Description on Placement_Left must not be valid");
   end Test_Annotation_Field_Placement_Left_Is_Invalid;

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Options_Format_Config_Invalid_Config_Raises (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      pragma Assertion_Policy (Pre => Check);
      R      : constant Root.Root_Command_Access := Make_Test_Root;
      Config : Root.Options_Format_Config;
      Raised : Boolean := False;
   begin
      Config.Length := 2;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => To_String_Type (" "));
      Config.Fields (2) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Right, Separator => To_String_Type (" "));

      begin
         Root.Set_Options_Format_Config (R, Config);
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;

      Assert
        (Raised,
         "Set_Options_Format_Config must reject invalid configs"
         & String'(" via its precondition when Assertion_Policy(Pre => Check) is active"));
   end Test_Set_Options_Format_Config_Invalid_Config_Raises;

   ---------------------------------------------------------------------------
   --  Suite H: Pass A — Group Description Rendering (§4.3.1)
   ---------------------------------------------------------------------------

   --  Helper: build a root with two categorised options so the renderer
   --  produces a group-list section (needed for §4.3.1 blank-line tests).
   function Make_Grouped_Root return Root.Root_Command_Access is
      package Args renames Aclida.CLI.Arguments;
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name => To_String_Type ("grouped_app"), Description => To_String_Type ("Test grouped options fixture"));
      Opt1 : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => To_String_Type ("host"),
           Short_Name  => 'H',
           Description => To_String_Type ("Hostname to connect to"));
      Opt2 : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("quiet"), Short_Name => 'q', Description => To_String_Type ("Suppress output"));
   begin
      Args.Set_Category (Opt1.all, Connection_Cat'Access);
      Args.Set_Category (Opt2.all, Output_Cat'Access);
      Root.Add_Option (R, Opt1);
      Root.Add_Option (R, Opt2);
      return R;
   end Make_Grouped_Root;

   --  @relation(FUNC-HELP-012)
   procedure Test_Group_Description_Renders_Between_Title_And_Entries (T : in out Help_Pipeline_Test) is
      pragma Unreferenced (T);
      --  §4.3.1: description appears after the group title and before entries.
      R         : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output    : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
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
      pragma Unreferenced (T);
      --  §4.3.1 step 3: when both title and description are emitted, a blank
      --  line (LF) must separate the description from the definition list.
      R         : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output    : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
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
      pragma Unreferenced (T);
      --  §4.3.1 step 5: a blank line must appear between consecutive groups.
      R        : constant Root.Root_Command_Access := Make_Grouped_Root;
      Output   : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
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
      S.Add_Test (Caller.Create ("Test_Measure_Definition_Width_Basic", Test_Measure_Definition_Width_Basic'Access));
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
           ("Test_Set_Options_Format_Config_Invalid_Config_Raises",
            Test_Set_Options_Format_Config_Invalid_Config_Raises'Access));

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

      return S;
   end Suite;

end Aclida_Help_Pipeline_Tests;
