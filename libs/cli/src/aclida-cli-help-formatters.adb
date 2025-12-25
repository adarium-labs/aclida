-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Formatters - Format-specific Help Renderers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;

package body Aclida.CLI.Help.Formatters with SPARK_Mode is

   use Ada.Strings.Unbounded;

   ESC : constant Character := Ada.Characters.Latin_1.ESC;
   LF  : constant Character := Ada.Characters.Latin_1.LF;

   ---------------------------------------------------------------------------
   --  ANSI Color Codes
   ---------------------------------------------------------------------------

   function ANSI_Code (Color : Terminal_Color) return String is
   begin
      case Color is
         when Color_Default   => return ESC & "[0m";
         when Color_Black     => return ESC & "[30m";
         when Color_Red       => return ESC & "[31m";
         when Color_Green     => return ESC & "[32m";
         when Color_Yellow    => return ESC & "[33m";
         when Color_Blue      => return ESC & "[34m";
         when Color_Magenta   => return ESC & "[35m";
         when Color_Cyan      => return ESC & "[36m";
         when Color_White     => return ESC & "[37m";
         when Color_Bold      => return ESC & "[1m";
         when Color_Dim       => return ESC & "[2m";
         when Color_Underline => return ESC & "[4m";
      end case;
   end ANSI_Code;

   function ANSI_Reset return String is
   begin
      return ESC & "[0m";
   end ANSI_Reset;

   function Colorize
     (Text  : String;
      Color : Terminal_Color) return String is
   begin
      return ANSI_Code (Color) & Text & ANSI_Reset;
   end Colorize;

   function Bold (Text : String) return String is
   begin
      return Colorize (Text, Color_Bold);
   end Bold;

   function Dim (Text : String) return String is
   begin
      return Colorize (Text, Color_Dim);
   end Dim;

   ---------------------------------------------------------------------------
   --  Internal Helpers
   ---------------------------------------------------------------------------

   function Build_Option_String_Color
     (O : Cmd.Par.Option_Def) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      Append (Result, "  ");
      if O.Short_Name /= ASCII.NUL then
         Append (Result, Colorize ("-", Color_Green));
         Append (Result, Colorize (String'(1 => O.Short_Name), Color_Green));
         if Length (O.Long_Name) > 0 then
            Append (Result, ", ");
         end if;
      else
         Append (Result, "    ");
      end if;

      if Length (O.Long_Name) > 0 then
         Append (Result, Colorize ("--" & To_String (O.Long_Name), Color_Green));
      end if;

      if O.Requires_Value then
         Append (Result, " ");
         Append (Result, Colorize ("<VALUE>", Color_Yellow));
      end if;

      return To_String (Result);
   end Build_Option_String_Color;

   function Build_Options_Section_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive;
      Opt_Width : Natural) return String
   is
      pragma Unreferenced (Width);
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : Unbounded_String := Null_Unbounded_String;
      Options : constant Cmd.Par.Option_Vector := C.Options;
      Col_W   : constant Natural :=
        (if Opt_Width > 0 then Opt_Width else Default_Option_Width);
   begin
      for I in 1 .. Cmd.Par.Option_Length (Options) loop
         declare
            O : constant Cmd.Par.Option_Def :=
              Cmd.Par.Option_Vectors.Element (Options, I);
            Opt_Str : constant String := Build_Option_String_Color (O);
            Desc    : constant String := To_String (O.Description);
            --  Approximate visible length (without ANSI codes)
            Plain_Len : Natural := 2;  --  Initial indent
         begin
            if O.Short_Name /= ASCII.NUL then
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

            Append (Result, Opt_Str);

            if Plain_Len < Col_W then
               --  Pad to column width
               Append (Result, String'(1 .. Col_W - Plain_Len => ' '));
            else
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 .. Col_W => ' '));
            end if;
            Append (Result, Desc);
            Append (Result, String'(1 => LF));
         end;
      end loop;

      return To_String (Result);
   end Build_Options_Section_Color;

   function Build_Subcommands_Section_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Cmd_Width : Natural) return String
   is
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : Unbounded_String := Null_Unbounded_String;
      Col_W   : constant Natural :=
        (if Cmd_Width > 0 then Cmd_Width else Default_Option_Width);
   begin
      for I in 1 .. Cmd.Subcommand_Count (C) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            Name    : constant String := Cmd.Get_Name (Sub_Cmd);
            Desc    : constant String := Cmd.Get_Description (Sub_Cmd);
         begin
            Append (Result, "  ");
            Append (Result, Colorize (Name, Color_Cyan));

            if Name'Length + 2 < Col_W then
               Append (Result, String'(1 .. Col_W - 2 - Name'Length => ' '));
            else
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 .. Col_W => ' '));
            end if;
            Append (Result, Desc);
            Append (Result, String'(1 => LF));
         end;
      end loop;

      return To_String (Result);
   end Build_Subcommands_Section_Color;

   ---------------------------------------------------------------------------
   --  Terminal Formatter
   ---------------------------------------------------------------------------

   function Format_Terminal
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Default_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      Config : Help_Config := Make_Config (Format_Terminal, Width);
   begin
      Config.Template.Use_Colors := False;
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Terminal;

   function Format_Terminal_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Default_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      C        : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result   : Unbounded_String := Null_Unbounded_String;
      Desc     : constant String := Cmd.Get_Description (C);
   begin
      --  NAME section
      Append (Result, Bold ("NAME"));
      Append (Result, String'(1 => LF));
      Append (Result, "  ");
      Append (Result, Colorize (Cmd.Get_Name (C), Color_Bold));
      if Desc'Length > 0 then
         Append (Result, " - ");
         Append (Result, Desc);
      end if;
      Append (Result, String'(1 => LF));
      Append (Result, String'(1 => LF));

      --  SYNOPSIS section
      Append (Result, Bold ("SYNOPSIS"));
      Append (Result, String'(1 => LF));
      Append (Result, "  ");
      Append (Result, Colorize (Cmd.Get_Name (C), Color_Bold));
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, " ");
         Append (Result, Colorize ("[OPTIONS]", Color_Yellow));
      end if;
      if Cmd.Has_Subcommands (C) then
         if Cmd.Is_Hybrid_Mode (C) then
            Append (Result, " ");
            Append (Result, Colorize ("[COMMAND | ARGS...]", Color_Cyan));
         else
            Append (Result, " ");
            Append (Result, Colorize ("<COMMAND>", Color_Cyan));
         end if;
      elsif Cmd.Is_Direct_Mode (C) then
         Append (Result, " ");
         Append (Result, Colorize ("[ARGS...]", Color_Yellow));
      end if;
      Append (Result, String'(1 => LF));
      Append (Result, String'(1 => LF));

      --  DESCRIPTION section (if has extra description)
      if Ops.Length (Help_Data.Extra_Desc) > 0 then
         Append (Result, Bold ("DESCRIPTION"));
         Append (Result, String'(1 => LF));
         Append (Result, "  ");
         Append (Result, Wrap_Text
           (Ops.To_String (Help_Data.Extra_Desc), Width, 2));
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, Bold ("OPTIONS"));
         Append (Result, String'(1 => LF));
         Append (Result, Build_Options_Section_Color
           (Registry, Cmd_Id, Width, Default_Option_Width));
         Append (Result, String'(1 => LF));
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         Append (Result, Bold ("COMMANDS"));
         Append (Result, String'(1 => LF));
         Append (Result, Build_Subcommands_Section_Color
           (Registry, Cmd_Id, Default_Option_Width));
         Append (Result, String'(1 => LF));
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         Append (Result, Bold ("EXAMPLES"));
         Append (Result, String'(1 => LF));
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry :=
                 Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Append (Result, "  ");
               Append (Result, Dim (Ops.To_String (Ex.Description)));
               Append (Result, String'(1 => LF));
               Append (Result, "    $ ");
               Append (Result, Colorize
                 (Ops.To_String (Ex.Command), Color_Green));
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Append (Result, Bold ("SEE ALSO"));
         Append (Result, String'(1 => LF));
         Append (Result, "  ");
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               Append (Result, ", ");
            end if;
            Append (Result, Colorize
              (Ops.To_String (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)),
               Color_Cyan));
         end loop;
         Append (Result, String'(1 => LF));
      end if;

      return To_String (Result);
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
      Result : Unbounded_String := Null_Unbounded_String;
      Name   : constant String := Cmd.Get_Name (C);
      Desc   : constant String := Cmd.Get_Description (C);
   begin
      --  Header
      Append (Result, ".TH ");
      --  Convert to uppercase for man page title
      for Char of Name loop
         if Char in 'a' .. 'z' then
            Append (Result, String'(1 =>
              Character'Val (Character'Pos (Char) - 32)));
         else
            Append (Result, String'(1 => Char));
         end if;
      end loop;
      Append (Result, " ");
      Append (Result, Positive'Image (Section)(2 .. Positive'Image (Section)'Last));
      Append (Result, String'(1 => LF));

      --  NAME section
      Append (Result, ".SH NAME");
      Append (Result, String'(1 => LF));
      Append (Result, Name);
      if Desc'Length > 0 then
         Append (Result, " \- ");
         Append (Result, Desc);
      end if;
      Append (Result, String'(1 => LF));

      --  SYNOPSIS section
      Append (Result, ".SH SYNOPSIS");
      Append (Result, String'(1 => LF));
      Append (Result, ".B ");
      Append (Result, Name);
      Append (Result, String'(1 => LF));
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, "[\fIOPTIONS\fR]");
         Append (Result, String'(1 => LF));
      end if;
      if Cmd.Has_Subcommands (C) then
         Append (Result, "[\fICOMMAND\fR]");
         Append (Result, String'(1 => LF));
      end if;

      --  DESCRIPTION section
      if Ops.Length (Help_Data.Extra_Desc) > 0 or else Desc'Length > 0 then
         Append (Result, ".SH DESCRIPTION");
         Append (Result, String'(1 => LF));
         if Desc'Length > 0 then
            Append (Result, Desc);
            Append (Result, String'(1 => LF));
         end if;
         if Ops.Length (Help_Data.Extra_Desc) > 0 then
            Append (Result, ".PP");
            Append (Result, String'(1 => LF));
            Append (Result, Ops.To_String (Help_Data.Extra_Desc));
            Append (Result, String'(1 => LF));
         end if;
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, ".SH OPTIONS");
         Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def :=
                 Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               Append (Result, ".TP");
               Append (Result, String'(1 => LF));
               Append (Result, ".B ");
               if O.Short_Name /= ASCII.NUL then
                  Append (Result, "\-");
                  Append (Result, String'(1 => O.Short_Name));
                  if Length (O.Long_Name) > 0 then
                     Append (Result, ", ");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  Append (Result, "\-\-");
                  Append (Result, To_String (O.Long_Name));
               end if;
               if O.Requires_Value then
                  Append (Result, " \fIVALUE\fR");
               end if;
               Append (Result, String'(1 => LF));
               Append (Result, To_String (O.Description));
               Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         Append (Result, ".SH COMMANDS");
         Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               Append (Result, ".TP");
               Append (Result, String'(1 => LF));
               Append (Result, ".B ");
               Append (Result, Cmd.Get_Name (Sub_Cmd));
               Append (Result, String'(1 => LF));
               Append (Result, Cmd.Get_Description (Sub_Cmd));
               Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         Append (Result, ".SH EXAMPLES");
         Append (Result, String'(1 => LF));
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry :=
                 Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Append (Result, ".PP");
               Append (Result, String'(1 => LF));
               Append (Result, Ops.To_String (Ex.Description));
               Append (Result, String'(1 => LF));
               Append (Result, ".RS");
               Append (Result, String'(1 => LF));
               Append (Result, ".nf");
               Append (Result, String'(1 => LF));
               Append (Result, "$ ");
               Append (Result, Ops.To_String (Ex.Command));
               Append (Result, String'(1 => LF));
               Append (Result, ".fi");
               Append (Result, String'(1 => LF));
               Append (Result, ".RE");
               Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Append (Result, ".SH SEE ALSO");
         Append (Result, String'(1 => LF));
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               Append (Result, ", ");
            end if;
            Append (Result, ".BR ");
            Append (Result, Ops.To_String
              (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)));
            Append (Result, " (1)");
         end loop;
         Append (Result, String'(1 => LF));
      end if;

      return To_String (Result);
   end Format_Man_Page;

   ---------------------------------------------------------------------------
   --  Markdown Formatter
   ---------------------------------------------------------------------------

   function Format_Markdown
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      Config : constant Help_Config := Make_Config (Format_Markdown);
   begin
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Markdown;

   function Format_Markdown_Tables
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : Unbounded_String := Null_Unbounded_String;
      Name   : constant String := Cmd.Get_Name (C);
      Desc   : constant String := Cmd.Get_Description (C);
   begin
      --  Title
      Append (Result, "# ");
      Append (Result, Name);
      Append (Result, String'(1 => LF));
      Append (Result, String'(1 => LF));

      --  Description
      if Desc'Length > 0 then
         Append (Result, Desc);
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
      end if;

      if Ops.Length (Help_Data.Extra_Desc) > 0 then
         Append (Result, Ops.To_String (Help_Data.Extra_Desc));
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
      end if;

      --  Synopsis
      Append (Result, "## Synopsis");
      Append (Result, String'(1 => LF));
      Append (Result, String'(1 => LF));
      Append (Result, "```bash");
      Append (Result, String'(1 => LF));
      Append (Result, Name);
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, " [OPTIONS]");
      end if;
      if Cmd.Has_Subcommands (C) then
         Append (Result, " <COMMAND>");
      end if;
      Append (Result, String'(1 => LF));
      Append (Result, "```");
      Append (Result, String'(1 => LF));
      Append (Result, String'(1 => LF));

      --  Options table
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, "## Options");
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
         Append (Result, "| Option | Description |");
         Append (Result, String'(1 => LF));
         Append (Result, "|--------|-------------|");
         Append (Result, String'(1 => LF));

         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def :=
                 Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               Append (Result, "| `");
               if O.Short_Name /= ASCII.NUL then
                  Append (Result, "-");
                  Append (Result, String'(1 => O.Short_Name));
                  if Length (O.Long_Name) > 0 then
                     Append (Result, "`, `");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  Append (Result, "--");
                  Append (Result, To_String (O.Long_Name));
               end if;
               Append (Result, "` | ");
               Append (Result, To_String (O.Description));
               Append (Result, " |");
               Append (Result, String'(1 => LF));
            end;
         end loop;
         Append (Result, String'(1 => LF));
      end if;

      --  Commands table
      if Cmd.Has_Subcommands (C) then
         Append (Result, "## Commands");
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
         Append (Result, "| Command | Description |");
         Append (Result, String'(1 => LF));
         Append (Result, "|---------|-------------|");
         Append (Result, String'(1 => LF));

         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               Append (Result, "| `");
               Append (Result, Cmd.Get_Name (Sub_Cmd));
               Append (Result, "` | ");
               Append (Result, Cmd.Get_Description (Sub_Cmd));
               Append (Result, " |");
               Append (Result, String'(1 => LF));
            end;
         end loop;
         Append (Result, String'(1 => LF));
      end if;

      --  Examples
      if Example_Count (Help_Data.Examples) > 0 then
         Append (Result, "## Examples");
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));

         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry :=
                 Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Append (Result, "**");
               Append (Result, Ops.To_String (Ex.Description));
               Append (Result, "**");
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 => LF));
               Append (Result, "```bash");
               Append (Result, String'(1 => LF));
               Append (Result, Ops.To_String (Ex.Command));
               Append (Result, String'(1 => LF));
               Append (Result, "```");
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 => LF));
            end;
         end loop;
      end if;

      --  See Also
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Append (Result, "## See Also");
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            Append (Result, "- `");
            Append (Result, Ops.To_String
              (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)));
            Append (Result, "`");
            Append (Result, String'(1 => LF));
         end loop;
      end if;

      return To_String (Result);
   end Format_Markdown_Tables;

end Aclida.CLI.Help.Formatters;
