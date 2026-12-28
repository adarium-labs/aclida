--------------------------------------------------------------------------------
--  Aclida - Modern CLI Framework for Ada
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Help_Styles_Demo_Main
--
--  Purpose:
--     Visual demonstration of the per-root help palette and the standalone
--     error palette (config-v2):
--       * 13 help roles from Aclida.CLI.Help.Default_Help_Styles;
--       * 4 error roles from Aclida.CLI.Errors.Default_Error_Styles;
--       * a custom palette applied to one root with Set_Help_Styles;
--       * the "plain palette" recipe (others => Aclida.Style.Default_Style);
--       * Errors.Format_Error_Color (Error, Styles) with a custom palette.
--
--  Responsibilities:
--     * Render every help and error role with a labelled sample.
--     * Show the per-root override and the plain-palette recipe.
--     * Print the detected Background_Mode for adaptive-colour context.
--
--  External Effects: Writes styled text (ANSI sequences on capable terminals)
--     to standard output.  Calls Aclida.Style.Hyperlink_Capabilities once at
--     startup (which may issue one bounded XTVERSION query on a likely TTY).
--  Thread Safety: Not applicable — single-threaded main procedure.
--  SPARK Status: Not applicable.

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Errors;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Help;
with Aclida.Style;
with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;

procedure Help_Styles_Demo_Main is

   package IO renames Ada.Text_IO;
   package Args renames Aclida.CLI.Arguments;
   package Errors renames Aclida.CLI.Errors;
   package Help renames Aclida.CLI.Help;
   package Root renames Aclida.CLI.Commands.Root_Command;

   use type Termicap.Color.Color_Level;

   --  Active detection: stdout capabilities with hyperlink support refined by
   --  one bounded XTVERSION query when the passive result is Likely_Supported.
   Caps : constant Termicap.Capabilities.Terminal_Capabilities := Aclida.Style.Hyperlink_Capabilities;

   --  Render a style against a plain String sample and return a String for Put_Line.
   function Rendered (Style_Value : Aclida.Style.Style_Type; Sample : String) return String is
   begin
      return Aclida.Style.Render (Style_Value, Sample, Caps);
   end Rendered;

   --  Format_Error_Color always emits SGR (its documented contract).
   --  Gate it on the detected capabilities so a piped run stays plain.
   function Error_Text (Err : Errors.CLI_Error; Styles : Errors.Error_Styles) return String is
   begin
      if Caps.Color = Termicap.Color.None then
         return Errors.Format_Error (Err);
      end if;
      return Errors.Format_Error_Color (Err, Styles);
   end Error_Text;

   --  Label column width: "Placeholder_Delimiter:" is 22 chars; pad to 24.
   Label_Width : constant := 24;

   --  Print one palette row: left-aligned label (padded to Label_Width) then the
   --  styled sample.
   procedure Print_Field (Label : String; Style_Value : Aclida.Style.Style_Type; Sample : String) is
      Padded      : String (1 .. Label_Width) := [others => ' '];
      Colon_Label : constant String := Label & ":";
   begin
      if Colon_Label'Length <= Label_Width then
         Padded (1 .. Colon_Label'Length) := Colon_Label;
      end if;
      IO.Put_Line (Padded & Rendered (Style_Value, Sample));
   end Print_Field;

   --  A root with one flag, enough to put the styled roles on screen.
   function New_Probe_Root return Root.Root_Command_Access
   is (Root.New_Root_Command (Name => "myapp", Description => "A demonstration application.", Handler => null));

begin

   ---------------------------------------------------------------------------
   --  1. Default palettes
   ---------------------------------------------------------------------------

   IO.New_Line;
   IO.Put_Line (Rendered (Help.Default_Help_Styles.Section_Header, "1. Default palettes"));

   declare
      HS : constant Help.Help_Styles := Help.Default_Help_Styles;
      ES : constant Errors.Error_Styles := Errors.Default_Error_Styles;
   begin
      IO.Put_Line ("Help roles (13):");
      Print_Field ("Section_Header", HS.Section_Header, "Section Header:");
      Print_Field ("Usage_Prefix", HS.Usage_Prefix, "Usage:");
      Print_Field ("Literal", HS.Literal, "--verbose, -v");
      Print_Field ("Placeholder", HS.Placeholder, "<FILE>");
      Print_Field ("Placeholder_Delimiter", HS.Placeholder_Delimiter, "[");
      Print_Field ("Command_Name", HS.Command_Name, "build");
      Print_Field ("Required_Marker", HS.Required_Marker, "*");
      Print_Field ("Default_Annotation", HS.Default_Annotation, "[default: 8080]");
      Print_Field ("Allowed_Annotation", HS.Allowed_Annotation, "Allowed: trace|debug|info");
      Print_Field ("Env_Annotation", HS.Env_Annotation, "[env: MY_APP_PORT]");
      Print_Field ("Deprecated_Annotation", HS.Deprecated_Annotation, "(DEPRECATED: use --new-flag instead)");
      Print_Field ("Number_Value", HS.Number_Value, "8080");
      Print_Field ("String_Value", HS.String_Value, "info");

      IO.New_Line;
      IO.Put_Line ("Error roles (4):");
      Print_Field ("Error_Message", ES.Error_Message, "Error: missing required argument");
      Print_Field ("Command_Name", ES.Command_Name, "build");
      Print_Field ("Argument_Name", ES.Argument_Name, "--port");
      Print_Field ("Suggestion", ES.Suggestion, "did you mean --verbose?");
   end;

   ---------------------------------------------------------------------------
   --  2. Per-root palette override
   ---------------------------------------------------------------------------

   IO.New_Line;
   IO.Put_Line (Rendered (Help.Default_Help_Styles.Section_Header, "2. Per-root palette override"));

   declare
      Custom : Help.Help_Styles := Help.Default_Help_Styles;
      App    : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      --  Start from the default palette and change three roles.
      Custom.Section_Header := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Bright_Cyan).With_Bold;
      Custom.Literal := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Bright_Green);
      Custom.Placeholder := Aclida.Style.New_Style.With_Underline;

      Root.Set_Help_Styles (App, Custom);

      Root.Add_Flag
        (App, Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Enable verbose output"));

      IO.Put_Line ("Changed roles:");
      Print_Field ("Section_Header", Custom.Section_Header, "Section Header:");
      Print_Field ("Literal", Custom.Literal, "--verbose, -v");
      Print_Field ("Placeholder", Custom.Placeholder, "<FILE>");

      IO.New_Line;
      IO.Put_Line ("Help rendered with the per-root palette:");
      IO.Put_Line ("--- begin styled help ---");
      IO.Put_Line (To_Latin_1 (Root.Generate_Help (App, Width => 60)));
      IO.Put_Line ("--- end styled help ---");
   end;

   ---------------------------------------------------------------------------
   --  3. Plain palette
   ---------------------------------------------------------------------------

   IO.New_Line;
   IO.Put_Line (Rendered (Help.Default_Help_Styles.Section_Header, "3. Plain palette"));

   declare
      Plain : constant Help.Help_Styles := (others => Aclida.Style.Default_Style);
      App   : constant Root.Root_Command_Access := New_Probe_Root;
   begin
      Root.Set_Help_Styles (App, Plain);

      Root.Add_Flag
        (App, Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Enable verbose output"));

      IO.Put_Line ("Section_Header:         " & Rendered (Plain.Section_Header, "Section Header:"));
      IO.Put_Line ("Error_Message:          " & Rendered (Errors.Default_Error_Styles.Error_Message, "Error: sample"));
      IO.Put_Line ("Plain palette recipe: (others => Aclida.Style.Default_Style)");

      IO.New_Line;
      IO.Put_Line ("Help rendered with the plain palette:");
      IO.Put_Line ("--- begin plain help ---");
      IO.Put_Line (To_Latin_1 (Root.Generate_Help (App, Width => 60)));
      IO.Put_Line ("--- end plain help ---");
   end;

   ---------------------------------------------------------------------------
   --  4. Error palette
   ---------------------------------------------------------------------------

   IO.New_Line;
   IO.Put_Line (Rendered (Help.Default_Help_Styles.Section_Header, "4. Error palette"));

   declare
      function Valid_Commands return Aclida.Containers.String_Vectors.Vector is
         Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (3);
      begin
         Aclida.Containers.String_Vectors.Append (Result, "commit");
         Aclida.Containers.String_Vectors.Append (Result, "checkout");
         Aclida.Containers.String_Vectors.Append (Result, "cherry-pick");
         return Result;
      end Valid_Commands;

      Custom : Errors.Error_Styles := Errors.Default_Error_Styles;
      Err    : constant Errors.CLI_Error :=
        Errors.Unknown_Command_Error (Input => "comit", Valid_Commands => Valid_Commands);
   begin
      IO.Put_Line ("Default error palette:");
      IO.Put_Line (Error_Text (Err, Errors.Default_Error_Styles));

      Custom.Error_Message := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Bright_Red).With_Bold;

      IO.New_Line;
      IO.Put_Line ("After override (Error_Message -> Bright_Red + Bold):");
      IO.Put_Line (Error_Text (Err, Custom));
   end;

   ---------------------------------------------------------------------------
   --  5. Background mode
   ---------------------------------------------------------------------------

   IO.New_Line;
   IO.Put_Line (Rendered (Help.Default_Help_Styles.Section_Header, "5. Background mode"));

   declare
      Mode : constant Aclida.Style.Background_Mode := Aclida.Style.Current_Background_Mode;
   begin
      case Mode is
         when Aclida.Style.Unknown =>
            IO.Put_Line ("Detected mode: Unknown (TTY probe failed or not a TTY)");

         when Aclida.Style.Dark    =>
            IO.Put_Line ("Detected mode: Dark");

         when Aclida.Style.Light   =>
            IO.Put_Line ("Detected mode: Light");
      end case;
      IO.Put_Line ("Adaptive styles resolve against this mode.");
   end;

   IO.New_Line;

end Help_Styles_Demo_Main;
