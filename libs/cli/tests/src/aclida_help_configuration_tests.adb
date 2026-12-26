-------------------------------------------------------------------------------
--  Aclida_Help_Configuration_Tests - Per-root help layout and palette (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.Terminal;
with String_Types;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder.Test_Seam;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Style;

with Aclida_Integration_Support;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Dimensions;
with Termicap.Downsampling;
with Termicap.Hyperlinks;
with Termicap.Terminal_Id;
with Termicap.Unicode;

with Aclida_Test_Terminal;

package body Aclida_Help_Configuration_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   package Arg renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package Cmd renames Aclida.CLI.Command;
   package Builder_Seam renames Aclida.CLI.Help.Builder.Test_Seam;
   package Help renames Aclida.CLI.Help;
   package I18n renames Aclida.CLI.I18n;
   package Integ renames Aclida_Integration_Support;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Sty renames Aclida.Style;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package Term renames Aclida_Test_Terminal;

   package Caller is new AUnit.Test_Caller (Help_Configuration_Test);

   use type Ada.Containers.Count_Type;
   use type Aclida.Style.Style_Type;
   use type Help.Help_Layout;
   use type Help.Help_Styles;
   use type Root.Exit_Code;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Recording state of the section-renderer probes.
   Seen_Layout        : Help.Help_Layout := Help.Default_Help_Layout;
   Seen_Styles        : Help.Help_Styles;
   Seen_Layout_Called : Boolean := False;
   Seen_Styles_Called : Boolean := False;

   --  Recording state of the annotation-template spy.
   Saw_Default_Template : Boolean := False;
   Saw_Allowed_Template : Boolean := False;
   Saw_Env_Template     : Boolean := False;

   --  A sentinel style no default role uses.
   function Sentinel (Index : Natural := 201) return Sty.Style_Type
   is (Sty.With_Underline (Sty.With_Foreground (Sty.Default_Style, Termicap.Downsampling.Color_Index_256 (Index))));

   function Makcaps (Colour : Termicap.Color.Color_Level) return Termicap.Capabilities.Terminal_Capabilities is
      Identity : constant Termicap.Terminal_Id.Terminal_Identity :=
        (Kind            => Termicap.Terminal_Id.Unknown,
         Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
         Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
         Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
         Is_Multiplexer  => False);
      DA1      : constant Termicap.DA1.DA1_Capabilities :=
        (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]);
      Size     : constant Termicap.Dimensions.Terminal_Size :=
        (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0);
      Links    : constant Termicap.Hyperlinks.Hyperlinks_Result :=
        (Support                => Termicap.Hyperlinks.Supported,
         Provenance             => Termicap.Hyperlinks.Default,
         Terminal_Version_Known => False);
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => True,
           TTY_Stderr => False,
           Color      => Colour,
           Size       => Size,
           Unicode    => Termicap.Unicode.Basic,
           Identity   => Identity,
           DA1        => DA1,
           Hyperlinks => Links);
   end Makcaps;

   function Colour_Caps return Termicap.Capabilities.Terminal_Capabilities
   is (Makcaps (Termicap.Color.True_Color));

   function Plain_Caps return Termicap.Capabilities.Terminal_Capabilities
   is (Makcaps (Termicap.Color.None));

   --  A fixture rich enough to put every help role on screen.
   function New_Probe_Root return Root.Root_Command_Access is
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "probe", Description => "Probe application");
      File    : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "file", Short_Name => 'f', Description => "Input FILE to read", Default_Hint => "stdin");
      Colour  : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => "colour", Description => "Colour mode", Default_Hint => "auto");
      Secret  : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "secret",
           Description     => "Secret token",
           Env_Name        => "APP_SECRET",
           Env_Is_Explicit => True,
           Sensitive       => True,
           Allow_Empty_Env => True);
      Legacy  : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => "legacy", Description => "Legacy flag", Is_Deprecated => True);
      --  A 30-column flag (no value placeholder): --the-thirty-column-option-name
      --  is 31 columns with the -- prefix, so a 60 % cap keeps it on one line.
      Longopt : constant Arg.Flag_Access :=
        Arg.New_Flag (Long_Name => "the-thirty-column-option-name", Description => "ZDESCRIPTION", No_Negation => True);
      Input   : constant Arg.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input file", Arity_In => Ari.Exactly (1));
      Cat     : constant Arg.Category_Access :=
        new Arg.Category_Description'(Arg.Make_Category (Name => "Group:", Description => ""));
      Sub     : Cmd.Command := Cmd.Make_Command ("run", "Run it");
      Sub_Id  : Cmd.Command_Id;
      Values  : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
   begin
      Root.Set_Version (R, String_Types.To_String_Type ("1.0.0"));
      Root.Set_Long_Description (R, "Probe application with a long description");
      String_Args.Value_Vectors.Append (Values, "always");
      String_Args.Value_Vectors.Append (Values, "never");
      String_Args.Allow_Values (Colour, Values);
      Arg.Set_Category (Colour.all, Cat);
      Root.Add_Option (R, File);
      Root.Add_Option (R, Colour);
      Root.Add_Option (R, Secret);
      Root.Add_Option (R, Legacy);
      Root.Add_Flag (R, Longopt);
      Root.Add_Argument (R, Input);
      Root.Set_Env_Section_In_Help (R, True);
      Root.Set_Show_Option_Env_In_Env_Section (R, True);
      Root.Add_Subcommand (Root => R, Cmd => Sub, Child_Id => Sub_Id);
      Root.Add_Example (R, Help.Make_Example ("Run the probe", "probe run"));
      return R;
   end New_Probe_Root;

   --  First line of Text containing Sub (empty when absent).
   function Line_With (Text : String; Sub : String) return String is
      Pos : constant Natural := Ada.Strings.Fixed.Index (Text, Sub);
   begin
      if Pos = 0 then
         return "";
      end if;
      declare
         Start : Positive := Text'First;
         Stop  : Natural;
      begin
         for I in reverse Text'First .. Pos loop
            if Text (I) = ASCII.LF then
               Start := I + 1;
               exit;
            end if;
         end loop;
         Stop := Text'Last;
         for I in Pos .. Text'Last loop
            if Text (I) = ASCII.LF then
               Stop := I - 1;
               exit;
            end if;
         end loop;
         if Stop < Start then
            return "";
         end if;
         return Text (Start .. Stop);
      end;
   end Line_With;

   --  1-based column of the first occurrence of Sub.
   function Column_Of (Text : String; Sub : String) return Natural is
      Pos : constant Natural := Ada.Strings.Fixed.Index (Text, Sub);
   begin
      if Pos = 0 then
         return 0;
      end if;
      for I in reverse Text'First .. Pos loop
         if Text (I) = ASCII.LF then
            return Pos - I;
         end if;
      end loop;
      return Pos - Text'First + 1;
   end Column_Of;

   --  Render the root with explicit capabilities (builder seam).
   function Render_Caps
     (R : Root.Root_Command_Access; Width : Positive; Caps : Termicap.Capabilities.Terminal_Capabilities)
      return Aclida.UTF_8.UTF_8_String
   is (Builder_Seam.Generate_Help_With_Capabilities (R, Width, Caps));

   function Has_Prefix (Output : Aclida.UTF_8.UTF_8_String; Style : Sty.Style_Type) return Boolean
   is (Ada.Strings.Fixed.Index (Output, (Sty.Prefix_For (Style, Colour_Caps))) > 0);

   --  Section-renderer probes recording the document's snapshot.
   function Record_Layout_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Section);
   begin
      Seen_Layout := Help.Layout_Of (Document);
      Seen_Layout_Called := True;
      return Aclida.Terminal.Plain (("REC" & String'(1 => ASCII.LF)));
   end Record_Layout_Renderer;

   function Record_Styles_Renderer
     (Document : Help.Help_Document; Section : Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Section);
   begin
      Seen_Styles := Help.Styles_Of (Document);
      Seen_Styles_Called := True;
      return Aclida.Terminal.Plain (("REC" & String'(1 => ASCII.LF)));
   end Record_Styles_Renderer;

   --  Spy callback for the annotation templates.
   function Template_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Msgid : constant String := (I18n.Msgid (Request));
   begin
      if I18n.Msgctxt (Request) = "annotation" then
         if Msgid = "[default: {0}]" then
            Saw_Default_Template := True;
         elsif Msgid = "Allowed: {0}" then
            Saw_Allowed_Template := True;
         elsif Msgid = "[env: {0}{1}]" then
            Saw_Env_Template := True;
         end if;
      end if;
      return I18n.Compose_Identity (Request);
   end Template_Spy;

   --  Request with the msgid replaced by New_Msgid: same kind, msgctxt, count and parameters.
   function Renamed (Request : I18n.Translation_Request; New_Msgid : String) return I18n.Translation_Request is
      Result : I18n.Translation_Request :=
        I18n.Make_Request
          (Kind              => Request.Kind,
           Msgid_Text        => New_Msgid,
           Msgctxt_Text      => I18n.Msgctxt (Request),
           Msgid_Plural_Text => I18n.Msgid_Plural (Request),
           Count             => Request.N);
   begin
      for I in 1 .. I18n.Param_Count (Request) loop
         I18n.Add_Param (Result, I18n.Param (Request, I));
      end loop;
      return Result;
   end Renamed;

   --  Renaming callback for the help texts.
   function Rename_Help (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Modified : I18n.Translation_Request := Request;
   begin
      if (I18n.Msgid (Request)) = "Options:" and then (I18n.Msgctxt (Request)) = "section-title" then
         Modified := Renamed (Request, "Flags:");
      elsif (I18n.Msgid (Request)) = "Usage:" and then (I18n.Msgctxt (Request)) = "usage-prefix" then
         Modified := Renamed (Request, "Use:");
      elsif I18n.Msgid (Request) = "[default: {0}]" then
         Modified := Renamed (Request, "(default {0})");
      end if;
      return I18n.Compose_Identity (Modified);
   end Rename_Help;

   ---------------------------------------------------------------------------
   --  Layout
   ---------------------------------------------------------------------------

   procedure Test_Help_Layout_Indent_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3 llr_12_help.15
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Root.Set_Help_Layout (R, (Indent => 7, others => <>));
      declare
         Row : constant String :=
           Line_With ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80))), "-f");
      begin
         Assert
           (Row'Length >= 9 and then Row (Row'First .. Row'First + 6) = "       ",
            "indent 7 must prefix the option row, got '" & Row & "'");
      end;
      declare
         R2  : constant Root.Root_Command_Access := New_Probe_Root;
         Row : constant String :=
           Line_With ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (R2, Width => 80))), "-f");
      begin
         Assert
           (Row'Length >= 4 and then Row (Row'First .. Row'First + 1) = "  ",
            "a fresh root must indent the option row by 2, got '" & Row & "'");
         Assert (Row (Row'First + 2) = '-', "the option row starts with the option after the indent");
      end;
   end Test_Help_Layout_Indent_Reaches_Help;

   procedure Test_Help_Layout_Gap_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
      R2 : constant Root.Root_Command_Access := New_Probe_Root;
      R5 : constant Root.Root_Command_Access := New_Probe_Root;
      T2 : Text_Access;
      T5 : Text_Access;
   begin
      Root.Set_Help_Layout (R2, (Column_Gap => 2, others => <>));
      Root.Set_Help_Layout (R5, (Column_Gap => 5, others => <>));
      T2 := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R2, Width => 120)));
      T5 := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R5, Width => 120)));
      Assert
        (Column_Of ((T5.all), "ZDESCRIPTION") = Column_Of ((T2.all), "ZDESCRIPTION") + 3,
         "raising the column gap by 3 moves the description column right by 3");
   end Test_Help_Layout_Gap_Reaches_Help;

   procedure Test_Help_Layout_Cap_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3 llr_12_help.15
      pragma Unreferenced (T);
      R60 : constant Root.Root_Command_Access := New_Probe_Root;
      R20 : constant Root.Root_Command_Access := New_Probe_Root;
      T60 : Text_Access;
      T20 : Text_Access;
   begin
      Root.Set_Help_Layout (R60, (Left_Column_Cap_Percent => 60, others => <>));
      Root.Set_Help_Layout (R20, (Left_Column_Cap_Percent => 20, others => <>));
      T60 := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R60, Width => 80)));
      T20 := new Aclida.UTF_8.UTF_8_String'(Ada.Strings.Unbounded.To_String (Root.Generate_Help (R20, Width => 80)));
      Assert
        (Has (Line_With ((T60.all), "the-thirty"), "ZDESCRIPTION"),
         "at a 60 % cap the description stays on the option line");
      Assert
        (not Has (Line_With ((T20.all), "the-thirty"), "ZDESCRIPTION"),
         "at a 20 % cap the left column wraps and the description moves to the next line");
   end Test_Help_Layout_Cap_Reaches_Help;

   procedure Test_Help_Layout_Snapshot (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := New_Probe_Root;
      Doc : Help.Help_Document;
   begin
      Builder_Seam.Build_With_Capabilities (R, 80, Plain_Caps, Doc);
      Root.Set_Help_Layout (R, (Indent => 7, others => <>));
      declare
         Output : constant String := (Renderer.Render (Doc, R));
         Row    : constant String := Line_With (Output, "-f");
      begin
         Assert
           (Row'Length >= 3 and then Row (Row'First .. Row'First + 1) = "  " and then Row (Row'First + 2) = '-',
            "the built document keeps its layout snapshot, got '" & Row & "'");
      end;
      Help.Free (Doc);
   end Test_Help_Layout_Snapshot;

   procedure Test_Help_Layout_Extremes_Render (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3 llr_12_help.15
      pragma Unreferenced (T);
      Indents : constant array (1 .. 2) of Help.Help_Indent := [0, 16];
      Gaps    : constant array (1 .. 2) of Help.Help_Column_Gap := [1, 8];
      Caps    : constant array (1 .. 2) of Help.Help_Cap_Percent := [10, 90];
      Widths  : constant array (1 .. 3) of Positive := [20, 40, 80];
   begin
      for I in Indents'Range loop
         for G in Gaps'Range loop
            for C in Caps'Range loop
               for W in Widths'Range loop
                  declare
                     R : constant Root.Root_Command_Access := New_Probe_Root;
                  begin
                     Root.Set_Help_Layout
                       (R, (Indent => Indents (I), Column_Gap => Gaps (G), Left_Column_Cap_Percent => Caps (C)));
                     declare
                        Output : constant String :=
                          Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => Widths (W)));
                     begin
                        for Line of Output loop
                           null;
                        end loop;
                     exception
                        when others =>
                           Assert
                             (False,
                              "rendering at indent"
                              & Indents (I)'Image
                              & " gap"
                              & Gaps (G)'Image
                              & " cap"
                              & Caps (C)'Image
                              & " width"
                              & Widths (W)'Image
                              & " must not raise");
                     end;
                  end;
               end loop;
            end loop;
         end loop;
      end loop;
   end Test_Help_Layout_Extremes_Render;

   procedure Test_Help_Layout_Roots_Isolated (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
      R7 : constant Root.Root_Command_Access := New_Probe_Root;
      R3 : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Root.Set_Help_Layout (R7, (Indent => 7, others => <>));
      Root.Set_Help_Layout (R3, (Indent => 3, others => <>));
      declare
         Row7 : constant String :=
           Line_With ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (R7, Width => 80))), "-f");
         Row3 : constant String :=
           Line_With ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (R3, Width => 80))), "-f");
      begin
         Assert (Row7 (Row7'First .. Row7'First + 6) = "       ", "the first root keeps indent 7, got '" & Row7 & "'");
         Assert (Row3 (Row3'First .. Row3'First + 2) = "   ", "the second root keeps indent 3, got '" & Row3 & "'");
      end;
   end Test_Help_Layout_Roots_Isolated;

   procedure Test_Layout_Of_Returns_Snapshot (T : in out Help_Configuration_Test) is
      --@covers llr_12_help.22 llr_19_config.3
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := New_Probe_Root;
      Doc : Help.Help_Document;
   begin
      Root.Set_Help_Layout (R, (Indent => 9, Column_Gap => 4, Left_Column_Cap_Percent => 33));
      Builder_Seam.Build_With_Capabilities (R, 80, Plain_Caps, Doc);
      Assert (Help.Layout_Of (Doc) = Root.Get_Help_Layout (R), "Layout_Of returns the root's layout at build time");
      Help.Free (Doc);
   end Test_Layout_Of_Returns_Snapshot;

   procedure Test_Section_Renderer_Sees_Layout (T : in out Help_Configuration_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Seen_Layout_Called := False;
      Root.Set_Help_Layout (R, (Indent => 6, others => <>));
      Root.Set_Section_Renderer (R, Help.Section_Description, Record_Layout_Renderer'Access);
      declare
         Ignored : constant Aclida.UTF_8.UTF_8_String :=
           Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
      begin
         Assert (Seen_Layout_Called, "the section renderer must be called");
         Assert (Seen_Layout.Indent = 6, "Styles/Layout seen by the renderer is the root's snapshot");
      end;
   end Test_Section_Renderer_Sees_Layout;

   ---------------------------------------------------------------------------
   --  Styles
   ---------------------------------------------------------------------------

   procedure Test_Default_Help_Styles_Values (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      D         : constant Help.Help_Styles := Help.Default_Help_Styles;
      Bold_Blue : constant Sty.Style_Type := Sty.With_Bold (Sty.With_Foreground (Sty.Default_Style, Sty.Bright_Blue));
   begin
      Assert (D.Section_Header = Sty.With_Bold (Sty.Default_Style), "Section_Header is bold");
      Assert (D.Usage_Prefix = Sty.With_Bold (Sty.Default_Style), "Usage_Prefix is bold");
      Assert (D.Literal = Bold_Blue, "Literal is bright blue + bold");
      Assert
        (D.Placeholder = Sty.With_Foreground (Sty.Default_Style, Sty.Bright_Magenta), "Placeholder is bright magenta");
      Assert
        (D.Placeholder_Delimiter = Sty.With_Foreground (Sty.Default_Style, Sty.Bright_Yellow),
         "Placeholder_Delimiter is bright yellow");
      Assert (D.Command_Name = Bold_Blue, "Command_Name is bright blue + bold");
      Assert
        (D.Required_Marker = Sty.With_Bold (Sty.With_Foreground (Sty.Default_Style, Sty.Yellow)),
         "Required_Marker is yellow + bold");
      Assert (D.Default_Annotation = Sty.With_Attribute (Sty.Default_Style, Sty.Dim), "Default_Annotation is dim");
      Assert (D.Allowed_Annotation = Sty.With_Attribute (Sty.Default_Style, Sty.Dim), "Allowed_Annotation is dim");
      Assert (D.Env_Annotation = Sty.With_Attribute (Sty.Default_Style, Sty.Dim), "Env_Annotation is dim");
      Assert
        (D.Deprecated_Annotation = Sty.With_Bold (Sty.With_Foreground (Sty.Default_Style, Sty.Yellow)),
         "Deprecated_Annotation is yellow + bold");
      Assert (D.Number_Value = Sty.With_Foreground (Sty.Default_Style, Sty.Yellow), "Number_Value is yellow");
      Assert (D.String_Value = Sty.With_Foreground (Sty.Default_Style, Sty.Green), "String_Value is green");
   end Test_Default_Help_Styles_Values;

   procedure Test_New_Root_Has_Default_Help_Styles (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Assert (Root.Get_Help_Styles (R) = Help.Default_Help_Styles, "a new root's palette equals Default_Help_Styles");
   end Test_New_Root_Has_Default_Help_Styles;

   procedure Test_Help_Styles_Section_Header_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      S      : Help.Help_Styles := Help.Default_Help_Styles;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      S.Section_Header := Marker;
      Root.Set_Help_Styles (R, S);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), Marker), "a Section_Header sentinel reaches the help");
   end Test_Help_Styles_Section_Header_Reaches_Help;

   procedure Test_Help_Styles_Usage_Prefix_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      S      : Help.Help_Styles := Help.Default_Help_Styles;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      S.Usage_Prefix := Marker;
      Root.Set_Help_Styles (R, S);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), Marker), "a Usage_Prefix sentinel reaches the help");
   end Test_Help_Styles_Usage_Prefix_Reaches_Help;

   procedure Test_Help_Styles_Literal_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      S      : Help.Help_Styles := Help.Default_Help_Styles;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      S.Literal := Marker;
      Root.Set_Help_Styles (R, S);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), Marker), "a Literal sentinel reaches the help");
   end Test_Help_Styles_Literal_Reaches_Help;

   procedure Test_Help_Styles_Placeholder_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R  : constant Root.Root_Command_Access := New_Probe_Root;
      S1 : Help.Help_Styles := Help.Default_Help_Styles;
      S2 : Help.Help_Styles := Help.Default_Help_Styles;
   begin
      S1.Placeholder := Sentinel (201);
      S2.Placeholder_Delimiter := Sentinel (202);
      Root.Set_Help_Styles (R, S1);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), S1.Placeholder), "a Placeholder sentinel reaches the help");
      Root.Set_Help_Styles (R, S2);
      Assert
        (Has_Prefix (Render_Caps (R, 80, Colour_Caps), S2.Placeholder_Delimiter),
         "a Placeholder_Delimiter sentinel reaches the help");
   end Test_Help_Styles_Placeholder_Reaches_Help;

   procedure Test_Help_Styles_Command_Name_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      S      : Help.Help_Styles := Help.Default_Help_Styles;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      S.Command_Name := Marker;
      Root.Set_Help_Styles (R, S);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), Marker), "a Command_Name sentinel reaches the help");
   end Test_Help_Styles_Command_Name_Reaches_Help;

   --  llr_17_env.21: the Environment-variables left column follows the
   --  option/argument placeholder convention -- the variable name keeps the
   --  Command_Name role, the brackets take Placeholder_Delimiter and the type
   --  token takes Placeholder (llr_19_config.13).
   procedure Test_Env_Line_Style_Roles (T : in out Help_Configuration_Test) is
      --@covers llr_17_env.21
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := New_Probe_Root;
      S           : Help.Help_Styles := Help.Default_Help_Styles;
      Name_Marker : constant Sty.Style_Type := Sentinel (201);
      Br_Marker   : constant Sty.Style_Type := Sentinel (202);
      Type_Marker : constant Sty.Style_Type := Sentinel (203);
   begin
      S.Command_Name := Name_Marker;
      S.Placeholder_Delimiter := Br_Marker;
      S.Placeholder := Type_Marker;
      Root.Set_Help_Styles (R, S);
      declare
         Output   : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Colour_Caps);
         Expected : constant Aclida.UTF_8.UTF_8_String :=
           Aclida.Style.Render (Name_Marker, "APP_SECRET", Colour_Caps)
           & (" ")
           & Aclida.Style.Render (Br_Marker, "[", Colour_Caps)
           & Aclida.Style.Render (Type_Marker, "STRING", Colour_Caps)
           & Aclida.Style.Render (Br_Marker, "]", Colour_Caps);
      begin
         Assert
           (Ada.Strings.Fixed.Index (Output, Expected) > 0,
            "llr_17_env.21: the env left column SHALL keep Command_Name on the name and use "
            & "Placeholder_Delimiter/Placeholder for the [TYPE] marker");
      end;
   end Test_Env_Line_Style_Roles;

   --  llr_17_env.21: a REQUIRED environment entity renders "NAME <NAME>", so
   --  the left column always carries its placeholder. The name keeps the
   --  Command_Name role and the <NAME> placeholder takes Placeholder_Delimiter
   --  around Placeholder content, exactly like an optional [TYPE] marker
   --  (llr_19_config.13).
   procedure Test_Env_Required_Line_Style_Roles (T : in out Help_Configuration_Test) is
      --@covers llr_17_env.21
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := New_Probe_Root;
      S           : Help.Help_Styles := Help.Default_Help_Styles;
      Name_Marker : constant Sty.Style_Type := Sentinel (201);
      Br_Marker   : constant Sty.Style_Type := Sentinel (202);
      Type_Marker : constant Sty.Style_Type := Sentinel (203);
   begin
      --  A required standalone entity, alongside the optional APP_SECRET the
      --  probe root already declares.
      Root.Add_Environment_Variable
        (R,
         String_Args.Create_Environment_Variable
           (Name => "APP_TOKEN", Description => "Token", Arity_In => Ari.Exactly (1)));
      S.Command_Name := Name_Marker;
      S.Placeholder_Delimiter := Br_Marker;
      S.Placeholder := Type_Marker;
      Root.Set_Help_Styles (R, S);
      declare
         Output   : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Colour_Caps);
         Expected : constant Aclida.UTF_8.UTF_8_String :=
           Aclida.Style.Render (Name_Marker, "APP_TOKEN", Colour_Caps)
           & (" ")
           & Aclida.Style.Render (Br_Marker, "<", Colour_Caps)
           & Aclida.Style.Render (Type_Marker, "APP_TOKEN", Colour_Caps)
           & Aclida.Style.Render (Br_Marker, ">", Colour_Caps);
      begin
         Assert
           (Ada.Strings.Fixed.Index (Output, Expected) > 0,
            "llr_17_env.21: a required env entity SHALL render NAME <NAME>, keeping "
            & "Command_Name on the name and Placeholder_Delimiter/Placeholder on the placeholder");
      end;
   end Test_Env_Required_Line_Style_Roles;

   procedure Test_Help_Styles_Required_Marker_Reaches_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      S      : Help.Help_Styles := Help.Default_Help_Styles;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      S.Required_Marker := Marker;
      Root.Set_Help_Styles (R, S);
      Assert (Has_Prefix (Render_Caps (R, 80, Colour_Caps), Marker), "a Required_Marker sentinel reaches the help");
   end Test_Help_Styles_Required_Marker_Reaches_Help;

   procedure Test_Help_Styles_Annotations_Reach_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
      S : Help.Help_Styles := Help.Default_Help_Styles;
   begin
      S.Default_Annotation := Sentinel (201);
      S.Allowed_Annotation := Sentinel (202);
      S.Env_Annotation := Sentinel (203);
      S.Deprecated_Annotation := Sentinel (204);
      Root.Set_Help_Styles (R, S);
      declare
         Output : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Colour_Caps);
      begin
         Assert (Has_Prefix (Output, S.Default_Annotation), "Default_Annotation reaches the help");
         Assert (Has_Prefix (Output, S.Allowed_Annotation), "Allowed_Annotation reaches the help");
         Assert (Has_Prefix (Output, S.Env_Annotation), "Env_Annotation reaches the help");
         Assert (Has_Prefix (Output, S.Deprecated_Annotation), "Deprecated_Annotation reaches the help");
      end;
   end Test_Help_Styles_Annotations_Reach_Help;

   procedure Test_Help_Styles_Value_Styles_Reach_Help (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
      S : Help.Help_Styles := Help.Default_Help_Styles;
   begin
      S.Number_Value := Sentinel (201);
      S.String_Value := Sentinel (202);
      Root.Set_Help_Styles (R, S);
      declare
         Output : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Colour_Caps);
      begin
         Assert (Has_Prefix (Output, S.Number_Value), "Number_Value reaches the help");
         Assert (Has_Prefix (Output, S.String_Value), "String_Value reaches the help");
      end;
   end Test_Help_Styles_Value_Styles_Reach_Help;

   procedure Test_Help_Styles_Snapshot (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := New_Probe_Root;
      Doc    : Help.Help_Document;
      Marker : constant Sty.Style_Type := Sentinel;
   begin
      Builder_Seam.Build_With_Capabilities (R, 80, Colour_Caps, Doc);
      declare
         S : Help.Help_Styles := Help.Default_Help_Styles;
      begin
         S.Section_Header := Marker;
         Root.Set_Help_Styles (R, S);
      end;
      Assert
        (not Has_Prefix (Renderer.Render (Doc, R), Marker),
         "a palette set after the build does not affect the document");
      Help.Free (Doc);
   end Test_Help_Styles_Snapshot;

   procedure Test_Help_Styles_Plain_Palette (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
      S : constant Help.Help_Styles := (others => Sty.Default_Style);
   begin
      Root.Set_Help_Styles (R, S);
      declare
         Colour_Out : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Colour_Caps);
         Plain_Out  : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R, 80, Plain_Caps);
      begin
         Assert (Colour_Out = Plain_Out, "a plain palette renders the same bytes with and without colour");
      end;
   end Test_Help_Styles_Plain_Palette;

   procedure Test_Help_Styles_Roots_Isolated (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      R1 : constant Root.Root_Command_Access := New_Probe_Root;
      R2 : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      declare
         S : Help.Help_Styles := Help.Default_Help_Styles;
      begin
         S.Section_Header := Sentinel (201);
         Root.Set_Help_Styles (R1, S);
      end;
      declare
         S : Help.Help_Styles := Help.Default_Help_Styles;
      begin
         S.Section_Header := Sentinel (202);
         Root.Set_Help_Styles (R2, S);
      end;
      declare
         O1 : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R1, 80, Colour_Caps);
         O2 : constant Aclida.UTF_8.UTF_8_String := Render_Caps (R2, 80, Colour_Caps);
      begin
         Assert
           (Has_Prefix (O1, Sentinel (201)) and then not Has_Prefix (O1, Sentinel (202)),
            "the first root keeps only its own palette");
         Assert
           (Has_Prefix (O2, Sentinel (202)) and then not Has_Prefix (O2, Sentinel (201)),
            "the second root keeps only its own palette");
      end;
   end Test_Help_Styles_Roots_Isolated;

   procedure Test_Styles_Of_Returns_Snapshot (T : in out Help_Configuration_Test) is
      --@covers llr_12_help.22 llr_19_config.13
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := New_Probe_Root;
      Doc : Help.Help_Document;
      S   : Help.Help_Styles := Help.Default_Help_Styles;
   begin
      S.Command_Name := Sentinel (202);
      Root.Set_Help_Styles (R, S);
      Builder_Seam.Build_With_Capabilities (R, 80, Plain_Caps, Doc);
      Assert (Help.Styles_Of (Doc) = Root.Get_Help_Styles (R), "Styles_Of returns the root's palette at build time");
      Help.Free (Doc);
   end Test_Styles_Of_Returns_Snapshot;

   procedure Test_Section_Renderer_Sees_Styles (T : in out Help_Configuration_Test) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
      S : Help.Help_Styles := Help.Default_Help_Styles;
   begin
      Seen_Styles_Called := False;
      S.Command_Name := Sentinel (203);
      Root.Set_Help_Styles (R, S);
      Root.Set_Section_Renderer (R, Help.Section_Description, Record_Styles_Renderer'Access);
      declare
         Ignored : constant Aclida.UTF_8.UTF_8_String :=
           Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 80));
      begin
         Assert (Seen_Styles_Called, "the section renderer must be called");
         Assert (Seen_Styles.Command_Name = S.Command_Name, "Styles_Of seen by the renderer is the root's snapshot");
      end;
   end Test_Section_Renderer_Sees_Styles;

   procedure Test_Arity_Description_Required_Marker_Parameter (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
      Plain        : constant Aclida.UTF_8.UTF_8_String :=
        Help.Get_Arity_Description (Ari.Exactly (1), Required_Marker => Sty.Default_Style);
      With_Default : constant Aclida.UTF_8.UTF_8_String := Help.Get_Arity_Description (Ari.Exactly (1));
   begin
      Assert (Aclida.Style.Strip_Ansi (Plain) = Plain, "the default style renders the marker unstyled");
      Assert
        (With_Default = Help.Get_Arity_Description (Ari.Exactly (1), Help.Default_Help_Styles.Required_Marker),
         "the default Required_Marker parameter is the default palette's role");
   end Test_Arity_Description_Required_Marker_Parameter;

   ---------------------------------------------------------------------------
   --  Msgids
   ---------------------------------------------------------------------------

   procedure Test_Fixed_Help_Msgids_Without_Translator (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.5
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Root.Clear_Translation_Function (R);
      declare
         Text : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 100)));
      begin
         Assert (Has (Text, "Usage:"), "Usage: is a fixed literal");
         Assert (Has (Text, "[OPTIONS]"), "[OPTIONS] is a fixed literal");
         Assert (Has (Text, "[COMMAND]"), "[COMMAND] is a fixed literal");
         Assert (Has (Text, "Options:"), "Options: is a fixed literal");
         Assert (Has (Text, "Arguments:"), "Arguments: is a fixed literal");
         Assert (Has (Text, "Commands:"), "Commands: is a fixed literal");
         Assert (Has (Text, "Examples:"), "Examples: is a fixed literal");
         Assert (Has (Text, "Environment variables:"), "Environment variables: is a fixed literal");
         Assert (Has (Text, "DEPRECATED"), "DEPRECATED is a fixed literal");
         Assert (Has (Text, "Display this help message and exit"), "the help description is a fixed literal");
         Assert (Has (Text, "Display version information and exit"), "the version description is a fixed literal");
      end;
   end Test_Fixed_Help_Msgids_Without_Translator;

   procedure Test_Annotation_Templates_Are_Fixed_Msgids (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.6
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Saw_Default_Template := False;
      Saw_Allowed_Template := False;
      Saw_Env_Template := False;
      Root.Set_Translation_Function (R, Template_Spy'Access);
      declare
         Text : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 120)));
      begin
         Assert (Saw_Default_Template, "the [default: {0}] template is consulted with ctxt annotation");
         Assert (Saw_Allowed_Template, "the Allowed: {0} template is consulted with ctxt annotation");
         Assert (Saw_Env_Template, "the [env: {0}{1}] template is consulted with ctxt annotation");
         Assert (Has (Text, ", sensitive"), "the sensitive env fragment appears");
         Assert (Has (Text, ", empty value accepted"), "the empty-value-accepted env fragment appears");
      end;
   end Test_Annotation_Templates_Are_Fixed_Msgids;

   procedure Test_Override_Callback_Renames_Help_Texts (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.5 llr_19_config.6 llr_16_i18n.7
      pragma Unreferenced (T);
      R_Plain : constant Root.Root_Command_Access := New_Probe_Root;
      R_Cb    : constant Root.Root_Command_Access := New_Probe_Root;

      --  True when the line carries one of the renamed texts.
      function Renamed (Line : String) return Boolean
      is (Has (Line, "Options:")
          or else Has (Line, "Flags:")
          or else Has (Line, "Usage:")
          or else Has (Line, "Use:")
          or else Has (Line, "[default: ")
          or else Has (Line, "(default "));
   begin
      Root.Clear_Translation_Function (R_Plain);
      Root.Set_Translation_Function (R_Cb, Rename_Help'Access);
      declare
         Plain_Text : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R_Plain, Width => 100)));
         Cb_Text    : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R_Cb, Width => 100)));
      begin
         Assert (Has (Cb_Text, "Flags:"), "Options: is renamed to Flags:");
         Assert (Has (Cb_Text, "Use:"), "Usage: is renamed to Use:");
         Assert (Has (Cb_Text, "(default "), "the default annotation template is renamed");
         --  Every other line stays byte-identical.
         declare
            package Line_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, String);
            A     : Line_Vectors.Vector;
            B     : Line_Vectors.Vector;
            Start : Positive := Plain_Text'First;
         begin
            for I in Plain_Text'Range loop
               if Plain_Text (I) = ASCII.LF then
                  A.Append (Plain_Text (Start .. I - 1));
                  Start := I + 1;
               end if;
            end loop;
            if Start <= Plain_Text'Last then
               A.Append (Plain_Text (Start .. Plain_Text'Last));
            end if;
            Start := Cb_Text'First;
            for I in Cb_Text'Range loop
               if Cb_Text (I) = ASCII.LF then
                  B.Append (Cb_Text (Start .. I - 1));
                  Start := I + 1;
               end if;
            end loop;
            if Start <= Cb_Text'Last then
               B.Append (Cb_Text (Start .. Cb_Text'Last));
            end if;
            if A.Length = B.Length then
               for K in 1 .. Natural (A.Length) loop
                  if not Renamed (A (K)) and then not Renamed (B (K)) then
                     Assert (A (K) = B (K), "line " & K'Image & " must be byte-identical: '" & A (K) & "'");
                  end if;
               end loop;
            end if;
         end;
      end;
   end Test_Override_Callback_Renames_Help_Texts;

   ---------------------------------------------------------------------------
   --  Built-in long names
   ---------------------------------------------------------------------------

   procedure Test_Builtin_Long_Names_Match_Parser (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.11
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      declare
         Ignored : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         null;
      end;
      declare
         Help_Name    : constant String := Arg.Get_Long_Name (Root.Get_Help_Flag (R));
         Version_Name : constant String := Arg.Get_Long_Name (Root.Get_Version_Flag (R));
         Text         : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R, Width => 100)));
      begin
         Assert (Has (Text, "--" & Help_Name), "the help shows the parser's help long name");
         Assert (Has (Text, "--" & Version_Name), "the help shows the parser's version long name");
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (R, "--" & Help_Name);
         begin
            Assert (Run.Code = Root.Exit_Success, "the rendered help long name is accepted by the parser");
         end;
      end;
   end Test_Builtin_Long_Names_Match_Parser;

   procedure Test_Builtin_Long_Names_Before_Run (T : in out Help_Configuration_Test) is
      --@covers llr_19_config.11
      pragma Unreferenced (T);
      R1 : constant Root.Root_Command_Access := New_Probe_Root;
      R2 : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      declare
         Text : constant String := (Ada.Strings.Unbounded.To_String (Root.Generate_Help (R1, Width => 100)));
      begin
         Assert
           (Has (Text, "--" & (Ada.Strings.Unbounded.To_String (Root.Builtin_Help_Long_Name (R1)))),
            "before Run the help shows the future help long name");
         Assert
           (Has (Text, "--" & (Ada.Strings.Unbounded.To_String (Root.Builtin_Version_Long_Name (R1)))),
            "before Run the help shows the future version long name");
      end;
      declare
         Ignored : constant Integ.Captured_Run := Integ.Run_Captured (R2, "--help");
      begin
         Assert
           (Ada.Strings.Unbounded.To_String (Root.Builtin_Help_Long_Name (R2))
            = Aclida.CLI.Arguments.Get_Long_Name (Root.Get_Help_Flag (R2)),
            "after Run the pre-Run name equals the flag object's long name");
         Assert
           (Ada.Strings.Unbounded.To_String (Root.Builtin_Version_Long_Name (R2))
            = Aclida.CLI.Arguments.Get_Long_Name (Root.Get_Version_Flag (R2)),
            "after Run the pre-Run version name equals the flag object's long name");
      end;
   end Test_Builtin_Long_Names_Before_Run;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Help_Layout_Indent_Reaches_Help", Test_Help_Layout_Indent_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Help_Layout_Gap_Reaches_Help", Test_Help_Layout_Gap_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Help_Layout_Cap_Reaches_Help", Test_Help_Layout_Cap_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Help_Layout_Snapshot", Test_Help_Layout_Snapshot'Access));
      S.Add_Test (Caller.Create ("Test_Help_Layout_Extremes_Render", Test_Help_Layout_Extremes_Render'Access));
      S.Add_Test (Caller.Create ("Test_Help_Layout_Roots_Isolated", Test_Help_Layout_Roots_Isolated'Access));
      S.Add_Test (Caller.Create ("Test_Layout_Of_Returns_Snapshot", Test_Layout_Of_Returns_Snapshot'Access));
      S.Add_Test (Caller.Create ("Test_Section_Renderer_Sees_Layout", Test_Section_Renderer_Sees_Layout'Access));
      S.Add_Test (Caller.Create ("Test_Default_Help_Styles_Values", Test_Default_Help_Styles_Values'Access));
      S.Add_Test
        (Caller.Create ("Test_New_Root_Has_Default_Help_Styles", Test_New_Root_Has_Default_Help_Styles'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Help_Styles_Section_Header_Reaches_Help", Test_Help_Styles_Section_Header_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Help_Styles_Usage_Prefix_Reaches_Help", Test_Help_Styles_Usage_Prefix_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_Help_Styles_Literal_Reaches_Help", Test_Help_Styles_Literal_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_Help_Styles_Placeholder_Reaches_Help", Test_Help_Styles_Placeholder_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Help_Styles_Command_Name_Reaches_Help", Test_Help_Styles_Command_Name_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Env_Line_Style_Roles", Test_Env_Line_Style_Roles'Access));
      S.Add_Test (Caller.Create ("Test_Env_Required_Line_Style_Roles", Test_Env_Required_Line_Style_Roles'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Help_Styles_Required_Marker_Reaches_Help", Test_Help_Styles_Required_Marker_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_Help_Styles_Annotations_Reach_Help", Test_Help_Styles_Annotations_Reach_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_Help_Styles_Value_Styles_Reach_Help", Test_Help_Styles_Value_Styles_Reach_Help'Access));
      S.Add_Test (Caller.Create ("Test_Help_Styles_Snapshot", Test_Help_Styles_Snapshot'Access));
      S.Add_Test (Caller.Create ("Test_Help_Styles_Plain_Palette", Test_Help_Styles_Plain_Palette'Access));
      S.Add_Test (Caller.Create ("Test_Help_Styles_Roots_Isolated", Test_Help_Styles_Roots_Isolated'Access));
      S.Add_Test (Caller.Create ("Test_Styles_Of_Returns_Snapshot", Test_Styles_Of_Returns_Snapshot'Access));
      S.Add_Test (Caller.Create ("Test_Section_Renderer_Sees_Styles", Test_Section_Renderer_Sees_Styles'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Arity_Description_Required_Marker_Parameter",
            Test_Arity_Description_Required_Marker_Parameter'Access));
      S.Add_Test
        (Caller.Create ("Test_Fixed_Help_Msgids_Without_Translator", Test_Fixed_Help_Msgids_Without_Translator'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Annotation_Templates_Are_Fixed_Msgids", Test_Annotation_Templates_Are_Fixed_Msgids'Access));
      S.Add_Test
        (Caller.Create ("Test_Override_Callback_Renames_Help_Texts", Test_Override_Callback_Renames_Help_Texts'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Long_Names_Match_Parser", Test_Builtin_Long_Names_Match_Parser'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Long_Names_Before_Run", Test_Builtin_Long_Names_Before_Run'Access));
      return S;
   end Suite;

end Aclida_Help_Configuration_Tests;
