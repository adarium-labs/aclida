--------------------------------------------------------------------------------
--  Aclida - Modern CLI Framework for Ada
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Help_Styles_Demo_Main
--
--  Purpose:
--     Visual demonstration of the Aclida.Defaults.Help_Styles palette.
--     Renders all 17 role-specific styles with representative sample text,
--     shows a runtime field override, and reports the detected background mode.
--
--  Responsibilities:
--     * Display all 17 Help_Styles_Configuration fields with labelled samples.
--     * Demonstrate field-level runtime override (Error_Message → Bright_Red+Bold).
--     * Print the detected Background_Mode for adaptive-colour context.
--
--  External Effects: Writes styled text (ANSI sequences on capable terminals)
--     to standard output.  Calls Aclida.Style.Hyperlink_Capabilities once at
--     startup (which may issue one bounded XTVERSION query on a likely TTY).
--  Thread Safety: Not applicable — single-threaded main procedure.
--  SPARK Status: Not applicable.

with Ada.Text_IO;
with Aclida.Defaults;
with Aclida.Style;
with String_Types; use String_Types;
with Termicap.Capabilities;

procedure Help_Styles_Demo_Main is

   --  Active detection: stdout capabilities with hyperlink support refined by
   --  one bounded XTVERSION query when the passive result is Likely_Supported.
   Caps : constant Termicap.Capabilities.Terminal_Capabilities := Aclida.Style.Hyperlink_Capabilities;

   --  Render a style against a plain String sample and return a String for Put_Line.
   function Rendered (Style_Value : Aclida.Style.Style_Type; Sample : String) return String is
   begin
      return To_Latin_1 (Aclida.Style.Render (Style_Value, To_String_Type (Sample), Caps));
   end Rendered;

   --  Label column width: "Deprecated_Annotation:" is 22 chars; pad to 24.
   Label_Width : constant := 24;

   --  Print one palette row: left-aligned label (padded to Label_Width) then the
   --  styled sample.
   procedure Print_Field (Label : String; Style_Value : Aclida.Style.Style_Type; Sample : String) is
      Padded      : String (1 .. Label_Width) := (others => ' ');
      Colon_Label : constant String := Label & ":";
   begin
      if Colon_Label'Length <= Label_Width then
         Padded (1 .. Colon_Label'Length) := Colon_Label;
      end if;
      Ada.Text_IO.Put_Line (Padded & Rendered (Style_Value, Sample));
   end Print_Field;

   --  Variant of Print_Field where the caller has already rendered the sample
   --  (used for Hyperlink whose output is String_Type, not plain String).
   procedure Print_Field_Rendered (Label : String; Rendered_Sample : String) is
      Padded      : String (1 .. Label_Width) := (others => ' ');
      Colon_Label : constant String := Label & ":";
   begin
      if Colon_Label'Length <= Label_Width then
         Padded (1 .. Colon_Label'Length) := Colon_Label;
      end if;
      Ada.Text_IO.Put_Line (Padded & Rendered_Sample);
   end Print_Field_Rendered;

   --  Short alias so field access reads cleanly below.
   HS : Aclida.Defaults.Help_Styles_Configuration renames Aclida.Defaults.Help_Styles;

begin

   ---------------------------------------------------------------------------
   --  1. Default palette
   ---------------------------------------------------------------------------

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line (Rendered (HS.Section_Header, "1. Default palette"));

   Print_Field ("Section_Header", HS.Section_Header, "Section Header:");
   Print_Field ("Usage_Prefix", HS.Usage_Prefix, "Usage:");
   Print_Field ("Literal", HS.Literal, "--verbose, -v");
   Print_Field ("Placeholder", HS.Placeholder, "<FILE>");
   Print_Field ("Command_Name", HS.Command_Name, "build");
   Print_Field ("Argument_Name", HS.Argument_Name, "<input>");
   Print_Field ("Required_Marker", HS.Required_Marker, "*");
   Print_Field ("Default_Annotation", HS.Default_Annotation, "[default: 8080]");
   Print_Field ("Allowed_Annotation", HS.Allowed_Annotation, "Allowed: trace|debug|info");
   Print_Field ("Env_Annotation", HS.Env_Annotation, "[env: MY_APP_PORT]");
   Print_Field ("Deprecated_Annotation", HS.Deprecated_Annotation, "(DEPRECATED: use --new-flag instead)");
   Print_Field ("Error_Message", HS.Error_Message, "Error: missing required argument");
   Print_Field ("Error_Hint", HS.Error_Hint, "Try `myapp --help`.");
   Print_Field ("Suggestion_Valid", HS.Suggestion_Valid, "did you mean `--verbose`?");
   Print_Field ("Suggestion_Invalid", HS.Suggestion_Invalid, "--verboze");
   Print_Field ("Example_Code", HS.Example_Code, "  $ myapp build --release");

   --  Hyperlink: exercises OSC 8 via Aclida.Style.Hyperlink (separate from
   --  rendering the HS.Hyperlink Style_Type — the function itself builds the
   --  escape sequence).
   Print_Field_Rendered
     ("Hyperlink",
      To_Latin_1
        (Aclida.Style.Hyperlink
           (Url_Text     => To_String_Type ("https://github.com/aclida-cli/aclida"),
            Label_Text   => To_String_Type ("aclida"),
            Capabilities => Caps)));

   ---------------------------------------------------------------------------
   --  2. Runtime override
   ---------------------------------------------------------------------------

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line (Rendered (HS.Section_Header, "2. Runtime override"));

   Ada.Text_IO.Put_Line ("Before override:");
   Print_Field ("Error_Message", HS.Error_Message, "Error: missing required argument");

   Aclida.Defaults.Help_Styles.Error_Message :=
     Aclida.Style.New_Style.With_Foreground (Aclida.Style.Bright_Red).With_Bold;

   Ada.Text_IO.Put_Line ("After override (Bright_Red + Bold):");
   Print_Field ("Error_Message", HS.Error_Message, "Error: missing required argument");

   ---------------------------------------------------------------------------
   --  3. Background mode
   ---------------------------------------------------------------------------

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line (Rendered (HS.Section_Header, "3. Background mode"));

   declare
      Mode : constant Aclida.Style.Background_Mode := Aclida.Style.Current_Background_Mode;
   begin
      case Mode is
         when Aclida.Style.Unknown =>
            Ada.Text_IO.Put_Line ("Detected mode: Unknown (TTY probe failed or not a TTY)");

         when Aclida.Style.Dark    =>
            Ada.Text_IO.Put_Line ("Detected mode: Dark");

         when Aclida.Style.Light   =>
            Ada.Text_IO.Put_Line ("Detected mode: Light");
      end case;
      Ada.Text_IO.Put_Line ("Adaptive styles (e.g. Suggestion_Invalid) resolve against this mode.");
   end;

   Ada.Text_IO.New_Line;

end Help_Styles_Demo_Main;
