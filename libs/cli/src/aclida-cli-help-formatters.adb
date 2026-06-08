-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Formatters - Format-specific Help Renderers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-HELP-002)

with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help.Formatters
  with SPARK_Mode
is

   package UB renames Ada.Strings.Unbounded;

   ESC : constant Character := Ada.Characters.Latin_1.ESC;
   LF  : constant Character := Ada.Characters.Latin_1.LF;

   ---------------------------------------------------------------------------
   --  ANSI Color Codes
   ---------------------------------------------------------------------------

   function ANSI_Code (Color : Terminal_Color) return String is
   begin
      case Color is
         when Color_Default   =>
            return ESC & "[0m";

         when Color_Black     =>
            return ESC & "[30m";

         when Color_Red       =>
            return ESC & "[31m";

         when Color_Green     =>
            return ESC & "[32m";

         when Color_Yellow    =>
            return ESC & "[33m";

         when Color_Blue      =>
            return ESC & "[34m";

         when Color_Magenta   =>
            return ESC & "[35m";

         when Color_Cyan      =>
            return ESC & "[36m";

         when Color_White     =>
            return ESC & "[37m";

         when Color_Bold      =>
            return ESC & "[1m";

         when Color_Dim       =>
            return ESC & "[2m";

         when Color_Underline =>
            return ESC & "[4m";
      end case;
   end ANSI_Code;

   function ANSI_Reset return String is
   begin
      return ESC & "[0m";
   end ANSI_Reset;

   function Colorize (Text : String_Type; Color : Terminal_Color) return String is
   begin
      return ANSI_Code (Color) & To_Latin_1 (Text) & ANSI_Reset;
   end Colorize;

   function Bold (Text : String_Type) return String is
   begin
      return Colorize (Text, Color_Bold);
   end Bold;

   function Dim (Text : String_Type) return String is
   begin
      return Colorize (Text, Color_Dim);
   end Dim;

   ---------------------------------------------------------------------------
   --  Internal Helpers
   ---------------------------------------------------------------------------

   function Build_Option_String_Color (O : Cmd.Par.Option_Def) return String is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      UB.Append (Result, "  ");
      if O.Short_Name /= Character_Type'Val (0) then
         UB.Append
           (Result, To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, To_String_Type ("-"), Caps)));
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Literal,
                  To_String_Type (String'(1 => Character'Val (Character_Type'Pos (O.Short_Name)))),
                  Caps)));
         if Length (O.Long_Name) > 0 then
            UB.Append (Result, ", ");
         end if;
      else
         UB.Append (Result, "    ");
      end if;

      if Length (O.Long_Name) > 0 then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Literal, To_String_Type ("--" & To_Latin_1 (O.Long_Name)), Caps)));
      end if;

      if O.Requires_Value then
         UB.Append (Result, " ");
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("<VALUE>"), Caps)));
      end if;

      return UB.To_String (Result);
   end Build_Option_String_Color;

   function Build_Options_Section_Color
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Width : Positive; Opt_Width : Natural) return String
   is
      pragma Unreferenced (Width);
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : UB.Unbounded_String := UB.Null_Unbounded_String;
      Options : constant Cmd.Par.Option_Vector := C.Options;
      Col_W   : constant Natural := (if Opt_Width > 0 then Opt_Width else Aclida.Defaults.Config.Option_Width);
   begin
      for I in 1 .. Cmd.Par.Option_Length (Options) loop
         declare
            O         : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (Options, I);
            Opt_Str   : constant String := Build_Option_String_Color (O);
            Desc      : constant String := To_Latin_1 (O.Description);
            --  Approximate visible length (without ANSI codes)
            Plain_Len : Natural := 2;  --  Initial indent
         begin
            if O.Short_Name /= Character_Type'Val (0) then
               Plain_Len := Plain_Len + 2;  --  -X
               if Length (O.Long_Name) > 0 then
                  Plain_Len := Plain_Len + 2;  --  ", "

               end if;
            else
               Plain_Len := Plain_Len + 4;
            end if;
            if Length (O.Long_Name) > 0 then
               Plain_Len := Plain_Len + 2 + Length (O.Long_Name);
            end if;
            if O.Requires_Value then
               Plain_Len := Plain_Len + 8;  --  " <VALUE>"

            end if;

            UB.Append (Result, Opt_Str);

            if Plain_Len < Col_W then
               --  Pad to column width
               UB.Append (Result, String'(1 .. Col_W - Plain_Len => ' '));
            else
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 .. Col_W => ' '));
            end if;
            UB.Append (Result, Desc);
            UB.Append (Result, String'(1 => LF));
         end;
      end loop;

      return UB.To_String (Result);
   end Build_Options_Section_Color;

   function Build_Subcommands_Section_Color
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Cmd_Width : Natural) return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Col_W  : constant Natural := (if Cmd_Width > 0 then Cmd_Width else Aclida.Defaults.Config.Option_Width);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      for I in 1 .. Cmd.Subcommand_Count (C) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
         begin
            --  Skip hidden commands (e.g. __complete) @relation(FUNC-SHELL-001)
            if Cmd.Is_Hidden (Sub_Cmd) then
               goto Continue_Subcommand_Color;
            end if;

            declare
               Name : constant String := Cmd.Get_Name (Sub_Cmd);
               Desc : constant String := Cmd.Get_Description (Sub_Cmd);
            begin
               UB.Append (Result, "  ");
               UB.Append
                 (Result,
                  To_Latin_1
                    (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Command_Name, To_String_Type (Name), Caps)));

               if Name'Length + 2 < Col_W then
                  UB.Append (Result, String'(1 .. Col_W - 2 - Name'Length => ' '));
               else
                  UB.Append (Result, String'(1 => LF));
                  UB.Append (Result, String'(1 .. Col_W => ' '));
               end if;
               UB.Append (Result, Desc);
               UB.Append (Result, String'(1 => LF));
            end;

            <<Continue_Subcommand_Color>>
         end;
      end loop;

      return UB.To_String (Result);
   end Build_Subcommands_Section_Color;

   ---------------------------------------------------------------------------
   --  Terminal Formatter
   ---------------------------------------------------------------------------

   function Format_Terminal
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      Config : constant Help_Config := Make_Config (Format_Terminal, Width);
   begin
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Terminal;

   function Format_Terminal_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Desc   : constant String := Cmd.Get_Description (C);
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      --  NAME section
      UB.Append
        (Result,
         To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("NAME"), Caps)));
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "  ");
      UB.Append (Result, Colorize (To_String_Type (Cmd.Get_Name (C)), Color_Bold));
      if Desc'Length > 0 then
         UB.Append (Result, " - ");
         UB.Append (Result, Desc);
      end if;
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  SYNOPSIS section
      UB.Append
        (Result,
         To_Latin_1
           (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("SYNOPSIS"), Caps)));
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "  ");
      UB.Append (Result, Colorize (To_String_Type (Cmd.Get_Name (C)), Color_Bold));
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Colorize (To_String_Type ("[OPTIONS]"), Color_Yellow));
      end if;
      if Cmd.Has_Subcommands (C) then
         if Cmd.Is_Hybrid_Mode (C) then
            UB.Append (Result, " ");
            UB.Append (Result, Colorize (To_String_Type ("[COMMAND | ARGS...]"), Color_Cyan));
         else
            UB.Append (Result, " ");
            UB.Append (Result, Colorize (To_String_Type ("<COMMAND>"), Color_Cyan));
         end if;
      elsif Cmd.Is_Direct_Mode (C) then
         UB.Append (Result, " ");
         UB.Append (Result, Colorize (To_String_Type ("[ARGS...]"), Color_Yellow));
      end if;
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  DESCRIPTION section (if has extra description)
      if not Is_Empty (Help_Data.Extra_Desc) then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("DESCRIPTION"), Caps)));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "  ");
         UB.Append (Result, Wrap_Text (Help_Data.Extra_Desc, Width, 2));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("OPTIONS"), Caps)));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, Build_Options_Section_Color (Registry, Cmd_Id, Width, Aclida.Defaults.Config.Option_Width));
         UB.Append (Result, String'(1 => LF));
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("COMMANDS"), Caps)));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, Build_Subcommands_Section_Color (Registry, Cmd_Id, Aclida.Defaults.Config.Option_Width));
         UB.Append (Result, String'(1 => LF));
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("EXAMPLES"), Caps)));
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               UB.Append (Result, "  ");
               UB.Append (Result, Dim (Ex.Description));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, "    $ ");
               UB.Append
                 (Result,
                  To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Example_Code, Ex.Command, Caps)));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("SEE ALSO"), Caps)));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "  ");
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               UB.Append (Result, ", ");
            end if;
            declare
               URL : constant String_Type := Cmd.Alias_Vectors.Element (Help_Data.See_Also, I);
            begin
               UB.Append
                 (Result,
                  To_Latin_1
                    (Aclida.Style.Hyperlink
                       (Url_Text     => URL,
                        Label_Text   => Aclida.Style.Render (Aclida.Defaults.Help_Styles.Hyperlink, URL, Caps),
                        Capabilities => Caps)));
            end;
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      return UB.To_String (Result);
   end Format_Terminal_Color;

   ---------------------------------------------------------------------------
   --  Man Page Formatter
   ---------------------------------------------------------------------------

   function Format_Man_Page
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Section   : Positive := 1;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Name   : constant String := Cmd.Get_Name (C);
      Desc   : constant String := Cmd.Get_Description (C);
   begin
      --  Header
      UB.Append (Result, ".TH ");
      --  Convert to uppercase for man page title
      for Char of Name loop
         if Char in 'a' .. 'z' then
            UB.Append (Result, String'(1 => Character'Val (Character'Pos (Char) - 32)));
         else
            UB.Append (Result, String'(1 => Char));
         end if;
      end loop;
      UB.Append (Result, " ");
      UB.Append (Result, Positive'Image (Section) (2 .. Positive'Image (Section)'Last));
      UB.Append (Result, String'(1 => LF));

      --  NAME section
      UB.Append (Result, ".SH NAME");
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, Name);
      if Desc'Length > 0 then
         UB.Append (Result, " \- ");
         UB.Append (Result, Desc);
      end if;
      UB.Append (Result, String'(1 => LF));

      --  SYNOPSIS section
      UB.Append (Result, ".SH SYNOPSIS");
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, ".B ");
      UB.Append (Result, Name);
      UB.Append (Result, String'(1 => LF));
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, "[\fIOPTIONS\fR]");
         UB.Append (Result, String'(1 => LF));
      end if;
      if Cmd.Has_Subcommands (C) then
         UB.Append (Result, "[\fICOMMAND\fR]");
         UB.Append (Result, String'(1 => LF));
      end if;

      --  DESCRIPTION section
      if not Is_Empty (Help_Data.Extra_Desc) or else Desc'Length > 0 then
         UB.Append (Result, ".SH DESCRIPTION");
         UB.Append (Result, String'(1 => LF));
         if Desc'Length > 0 then
            UB.Append (Result, Desc);
            UB.Append (Result, String'(1 => LF));
         end if;
         if not Is_Empty (Help_Data.Extra_Desc) then
            UB.Append (Result, ".PP");
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, To_Latin_1 (Help_Data.Extra_Desc));
            UB.Append (Result, String'(1 => LF));
         end if;
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, ".SH OPTIONS");
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               UB.Append (Result, ".TP");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".B ");
               if O.Short_Name /= Character_Type'Val (0) then
                  UB.Append (Result, "\-");
                  UB.Append (Result, String'(1 => Character'Val (Character_Type'Pos (O.Short_Name))));
                  if Length (O.Long_Name) > 0 then
                     UB.Append (Result, ", ");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  UB.Append (Result, "\-\-");
                  UB.Append (Result, To_Latin_1 (O.Long_Name));
               end if;
               if O.Requires_Value then
                  UB.Append (Result, " \fIVALUE\fR");
               end if;
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, To_Latin_1 (O.Description));
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         UB.Append (Result, ".SH COMMANDS");
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               UB.Append (Result, ".TP");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".B ");
               UB.Append (Result, Cmd.Get_Name (Sub_Cmd));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, Cmd.Get_Description (Sub_Cmd));
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         UB.Append (Result, ".SH EXAMPLES");
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               UB.Append (Result, ".PP");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, To_Latin_1 (Ex.Description));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".RS");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".nf");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, "$ ");
               UB.Append (Result, To_Latin_1 (Ex.Command));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".fi");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, ".RE");
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         UB.Append (Result, ".SH SEE ALSO");
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               UB.Append (Result, ", ");
            end if;
            UB.Append (Result, ".BR ");
            UB.Append (Result, To_Latin_1 (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)));
            UB.Append (Result, " (1)");
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      return UB.To_String (Result);
   end Format_Man_Page;

   ---------------------------------------------------------------------------
   --  Markdown Formatter
   ---------------------------------------------------------------------------

   function Format_Markdown
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String
   is
      Config : constant Help_Config := Make_Config (Format_Markdown);
   begin
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Markdown;

   function Format_Markdown_Tables
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Name   : constant String := Cmd.Get_Name (C);
      Desc   : constant String := Cmd.Get_Description (C);
   begin
      --  Title
      UB.Append (Result, "# ");
      UB.Append (Result, Name);
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  Description
      if Desc'Length > 0 then
         UB.Append (Result, Desc);
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
      end if;

      if not Is_Empty (Help_Data.Extra_Desc) then
         UB.Append (Result, To_Latin_1 (Help_Data.Extra_Desc));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
      end if;

      --  Synopsis
      UB.Append (Result, "## Synopsis");
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "```bash");
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, Name);
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, " [OPTIONS]");
      end if;
      if Cmd.Has_Subcommands (C) then
         UB.Append (Result, " <COMMAND>");
      end if;
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "```");
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  Options table
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, "## Options");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "| Option | Description |");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "|--------|-------------|");
         UB.Append (Result, String'(1 => LF));

         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               UB.Append (Result, "| `");
               if O.Short_Name /= Character_Type'Val (0) then
                  UB.Append (Result, "-");
                  UB.Append (Result, String'(1 => Character'Val (Character_Type'Pos (O.Short_Name))));
                  if Length (O.Long_Name) > 0 then
                     UB.Append (Result, "`, `");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  UB.Append (Result, "--");
                  UB.Append (Result, To_Latin_1 (O.Long_Name));
               end if;
               UB.Append (Result, "` | ");
               UB.Append (Result, To_Latin_1 (O.Description));
               UB.Append (Result, " |");
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      --  Commands table
      if Cmd.Has_Subcommands (C) then
         UB.Append (Result, "## Commands");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "| Command | Description |");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "|---------|-------------|");
         UB.Append (Result, String'(1 => LF));

         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               UB.Append (Result, "| `");
               UB.Append (Result, Cmd.Get_Name (Sub_Cmd));
               UB.Append (Result, "` | ");
               UB.Append (Result, Cmd.Get_Description (Sub_Cmd));
               UB.Append (Result, " |");
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      --  Examples
      if Example_Count (Help_Data.Examples) > 0 then
         UB.Append (Result, "## Examples");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));

         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               UB.Append (Result, "**");
               UB.Append (Result, To_Latin_1 (Ex.Description));
               UB.Append (Result, "**");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, "```bash");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, To_Latin_1 (Ex.Command));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, "```");
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  See Also
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         UB.Append (Result, "## See Also");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            UB.Append (Result, "- `");
            UB.Append (Result, To_Latin_1 (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)));
            UB.Append (Result, "`");
            UB.Append (Result, String'(1 => LF));
         end loop;
      end if;

      return UB.To_String (Result);
   end Format_Markdown_Tables;

end Aclida.CLI.Help.Formatters;
