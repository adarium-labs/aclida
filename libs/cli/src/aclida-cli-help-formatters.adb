-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Formatters - Format-specific Help Renderers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  T8c migration (ADR-0019):
--    Format_Terminal_Color no longer splices raw ANSI byte sequences via
--    the deleted Colorize / Bold / Dim helpers. It builds a
--    Terminal_Buffer using semantic Help_Styles spans and renders it
--    through Aclida.Terminal.Render_To_String_Type under forced
--    True_Color caps (preserves the historical "force ANSI" behaviour
--    of this entry point, independent of TTY detection).
--
--    The Format_Man_Page, Format_Markdown, and Format_Markdown_Tables
--    formatters intentionally retain Ada.Strings.Unbounded byte
--    buffers: they emit ROFF / Markdown, both of which are non-terminal
--    formats with no ANSI escapes to worry about. ADR-0019 explicitly
--    scopes Aclida.Terminal to terminal output only.
--
--  Requirements Implementation:
--    @relation(FUNC-HELP-002)

with Ada.Characters.Latin_1;
with Aclida.Style;
with Aclida.Terminal;
with Termicap.Capabilities;
with Termicap.Color;

package body Aclida.CLI.Help.Formatters
  with SPARK_Mode
is

   LF       : constant Character := Ada.Characters.Latin_1.LF;
   LF_CT    : constant Character_Type := Character_Type'Val (Character'Pos (LF));
   Space_CT : constant Character_Type := Character_Type'Val (Character'Pos (' '));
   LF_S     : constant String_Type := From_Character (LF_CT);
   Space_S  : constant String_Type := From_Character (Space_CT);

   ---------------------------------------------------------------------------
   --  Terminal_Buffer helpers (T8c)
   ---------------------------------------------------------------------------

   --  Live Termicap snapshot for stdout with Color forced to True_Color so
   --  the _Color entry point always emits ANSI escapes, matching the
   --  historical behaviour of Format_Terminal_Color (which ignored TTY
   --  detection).  Capabilities come from Aclida.Style.Hyperlink_Capabilities
   --  so a passively Likely_Supported TTY stdout is actively confirmed with
   --  one bounded XTVERSION query before OSC 8 may be emitted.
   --  Side_Effects: fills Termicap's capability cache and may write one
   --  XTVERSION query on the first run for a likely TTY stdout.
   function Forced_Color_Caps return Termicap.Capabilities.Terminal_Capabilities with Side_Effects is
      Live : Termicap.Capabilities.Terminal_Capabilities;
   begin
      Live := Aclida.Style.Hyperlink_Capabilities;
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => Live.TTY_Stdin,
           TTY_Stdout => Live.TTY_Stdout,
           TTY_Stderr => Live.TTY_Stderr,
           Color      => Termicap.Color.True_Color,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Forced_Color_Caps;

   --  Build a String_Type containing Count ASCII spaces.
   function Spaces (Count : Natural) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Count loop
         Result := Result & Space_S;
      end loop;
      return Result;
   end Spaces;

   --  ASCII LF as a single-character String_Type.
   function LF_ST return String_Type is
   begin
      return LF_S;
   end LF_ST;

   ---------------------------------------------------------------------------
   --  Internal Terminal_Buffer builders
   ---------------------------------------------------------------------------

   --  Build the styled "  -x, --long [<VALUE>]" left column for one option.
   --  Returns a Terminal_Buffer plus the visible (ANSI-free) column width so
   --  the caller can pad the description column.
   procedure Build_Option_Column
     (O : Cmd.Par.Option_Def; Buf : out Aclida.Terminal.Terminal_Buffer; Plain_Len : out Natural)
   is
      use type Aclida.Terminal.Terminal_Buffer;
      Result : Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Empty_Buffer;
   begin
      Plain_Len := 2;  --  Initial indent
      Result := Aclida.Terminal.Plain (To_String_Type ("  "));

      if O.Short_Name /= Character_Type'Val (0) then
         Result :=
           Result
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Literal, To_String_Type ("-"))
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Literal, From_Character (O.Short_Name));
         Plain_Len := Plain_Len + 2;  --  -X
         if Length (O.Long_Name) > 0 then
            Result := Result & Aclida.Terminal.Plain (To_String_Type (", "));
            Plain_Len := Plain_Len + 2;
         end if;
      else
         Result := Result & Aclida.Terminal.Plain (To_String_Type ("    "));
         Plain_Len := Plain_Len + 4;
      end if;

      if Length (O.Long_Name) > 0 then
         Result :=
           Result & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Literal, To_String_Type ("--") & O.Long_Name);
         Plain_Len := Plain_Len + 2 + Aclida.Style.Visible_Width (O.Long_Name);
      end if;

      if O.Requires_Value then
         Result :=
           Result
           & Aclida.Terminal.Plain (To_String_Type (" "))
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("<VALUE>"));
         Plain_Len := Plain_Len + 8;  --  " <VALUE>"

      end if;

      Buf := Result;
   end Build_Option_Column;

   function Build_Options_Section_Buffer
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Opt_Width : Natural)
      return Aclida.Terminal.Terminal_Buffer
   is
      use type Aclida.Terminal.Terminal_Buffer;
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Options : constant Cmd.Par.Option_Vector := C.Options;
      Col_W   : constant Natural := (if Opt_Width > 0 then Opt_Width else Aclida.Defaults.Config.Option_Width);
      Result  : Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Empty_Buffer;
   begin
      for I in 1 .. Cmd.Par.Option_Length (Options) loop
         declare
            O         : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (Options, I);
            Opt_Buf   : Aclida.Terminal.Terminal_Buffer;
            Plain_Len : Natural;
         begin
            Build_Option_Column (O, Opt_Buf, Plain_Len);
            Result := Result & Opt_Buf;

            if Plain_Len < Col_W then
               Result := Result & Aclida.Terminal.Plain (Spaces (Col_W - Plain_Len));
            else
               Result := Result & Aclida.Terminal.Plain (LF_ST) & Aclida.Terminal.Plain (Spaces (Col_W));
            end if;
            Result := Result & Aclida.Terminal.Plain (O.Description);
            Result := Result & Aclida.Terminal.Plain (LF_ST);
         end;
      end loop;

      return Result;
   end Build_Options_Section_Buffer;

   function Build_Subcommands_Section_Buffer
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Cmd_Width : Natural)
      return Aclida.Terminal.Terminal_Buffer
   is
      use type Aclida.Terminal.Terminal_Buffer;
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Col_W  : constant Natural := (if Cmd_Width > 0 then Cmd_Width else Aclida.Defaults.Config.Option_Width);
      Result : Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Empty_Buffer;
   begin
      for I in 1 .. Cmd.Subcommand_Count (C) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
         begin
            --  Skip hidden commands (e.g. __complete) @relation(FUNC-SHELL-001)
            if not Cmd.Is_Hidden (Sub_Cmd) then
               declare
                  Name : constant String := As_UTF_8 (Cmd.Get_Name (Sub_Cmd));
                  Name_W : constant Natural := Aclida.Style.Visible_Width (Cmd.Get_Name (Sub_Cmd));
                  Desc : constant String := As_UTF_8 (Cmd.Get_Description (Sub_Cmd));
               begin
                  Result :=
                    Result
                    & Aclida.Terminal.Plain (To_String_Type ("  "))
                    & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Command_Name, To_String_Type (Name));

                  if Name_W + 2 < Col_W then
                     Result := Result & Aclida.Terminal.Plain (Spaces (Col_W - 2 - Name_W));
                  else
                     Result := Result & Aclida.Terminal.Plain (LF_ST) & Aclida.Terminal.Plain (Spaces (Col_W));
                  end if;
                  Result := Result & Aclida.Terminal.Plain (To_String_Type (Desc)) & Aclida.Terminal.Plain (LF_ST);
               end;
            end if;
         end;
      end loop;

      return Result;
   end Build_Subcommands_Section_Buffer;

   ---------------------------------------------------------------------------
   --  Terminal Formatter
   ---------------------------------------------------------------------------

   function Format_Terminal
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   is
      Config : constant Help_Config := Make_Config (Format_Terminal, Width);
   begin
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Terminal;

   function Format_Terminal_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   is
      use type Aclida.Terminal.Terminal_Buffer;
      C    : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Desc : constant String_Type := Cmd.Get_Description (C);
      Caps : Termicap.Capabilities.Terminal_Capabilities;
      Buf  : Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Empty_Buffer;

      --  Background mode for the adaptive styles, resolved (detected) at
      --  most once, and only when a style that needs it is rendered.
      Background          : Aclida.Style.Background_Mode := Aclida.Style.Unknown;
      Background_Resolved : Boolean := False;
   begin
      Caps := Forced_Color_Caps;

      --  NAME section
      Buf :=
        Buf
        & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("NAME"))
        & Aclida.Terminal.Plain (LF_ST)
        & Aclida.Terminal.Plain (To_String_Type ("  "))
        & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Literal, Cmd.Get_Name (C));
      if Length (Desc) > 0 then
         Buf := Buf & Aclida.Terminal.Plain (To_String_Type (" - ") & Desc);
      end if;
      Buf := Buf & Aclida.Terminal.Plain (LF_ST) & Aclida.Terminal.Plain (LF_ST);

      --  SYNOPSIS section
      Buf :=
        Buf
        & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("SYNOPSIS"))
        & Aclida.Terminal.Plain (LF_ST)
        & Aclida.Terminal.Plain (To_String_Type ("  "))
        & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Literal, Cmd.Get_Name (C));
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Buf :=
           Buf
           & Aclida.Terminal.Plain (To_String_Type (" "))
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("[OPTIONS]"));
      end if;
      if Cmd.Has_Subcommands (C) then
         if Cmd.Is_Hybrid_Mode (C) then
            Buf :=
              Buf
              & Aclida.Terminal.Plain (To_String_Type (" "))
              & Aclida.Terminal.Styled
                  (Aclida.Defaults.Help_Styles.Command_Name, To_String_Type ("[COMMAND | ARGS...]"));
         else
            Buf :=
              Buf
              & Aclida.Terminal.Plain (To_String_Type (" "))
              & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Command_Name, To_String_Type ("<COMMAND>"));
         end if;
      elsif Cmd.Is_Direct_Mode (C) then
         Buf :=
           Buf
           & Aclida.Terminal.Plain (To_String_Type (" "))
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("[ARGS...]"));
      end if;
      Buf := Buf & Aclida.Terminal.Plain (LF_ST) & Aclida.Terminal.Plain (LF_ST);

      --  DESCRIPTION section
      if not Is_Empty (Help_Data.Extra_Desc) then
         Buf :=
           Buf
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("DESCRIPTION"))
           & Aclida.Terminal.Plain (LF_ST)
           & Aclida.Terminal.Plain (To_String_Type ("  "))
           & Aclida.Terminal.Plain (Wrap_Text (Help_Data.Extra_Desc, Width, 2))
           & Aclida.Terminal.Plain (LF_ST)
           & Aclida.Terminal.Plain (LF_ST);
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Buf :=
           Buf
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("OPTIONS"))
           & Aclida.Terminal.Plain (LF_ST)
           & Build_Options_Section_Buffer (Registry, Cmd_Id, Aclida.Defaults.Config.Option_Width)
           & Aclida.Terminal.Plain (LF_ST);
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         Buf :=
           Buf
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("COMMANDS"))
           & Aclida.Terminal.Plain (LF_ST)
           & Build_Subcommands_Section_Buffer (Registry, Cmd_Id, Aclida.Defaults.Config.Option_Width)
           & Aclida.Terminal.Plain (LF_ST);
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         Buf :=
           Buf
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("EXAMPLES"))
           & Aclida.Terminal.Plain (LF_ST);
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Buf :=
                 Buf
                 & Aclida.Terminal.Plain (To_String_Type ("  "))
                 & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Default_Annotation, Ex.Description)
                 & Aclida.Terminal.Plain (LF_ST)
                 & Aclida.Terminal.Plain (To_String_Type ("    $ "))
                 & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Example_Code, Ex.Command)
                 & Aclida.Terminal.Plain (LF_ST)
                 & Aclida.Terminal.Plain (LF_ST);
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Buf :=
           Buf
           & Aclida.Terminal.Styled (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("SEE ALSO"))
           & Aclida.Terminal.Plain (LF_ST)
           & Aclida.Terminal.Plain (To_String_Type ("  "));
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               Buf := Buf & Aclida.Terminal.Plain (To_String_Type (", "));
            end if;
            declare
               URL : constant String_Type := Cmd.Alias_Vectors.Element (Help_Data.See_Also, I);
            begin
               --  Hyperlink wraps Style.Render output for the label and
               --  emits OSC 8 sequences when supported by the terminal.
               --  We splice the result via Plain because the OSC 8 bytes
               --  are pure ASCII and bypass user-content invariants.
               if not Background_Resolved
                 and then Aclida.Style.Needs_Background_Mode (Aclida.Defaults.Help_Styles.Hyperlink, Caps)
               then
                  Background := Aclida.Style.Current_Background_Mode;
                  Background_Resolved := True;
               end if;
               Buf :=
                 Buf
                 & Aclida.Terminal.Plain
                     (Aclida.Style.Hyperlink
                        (Url_Text     => URL,
                         Label_Text   =>
                           Aclida.Style.Render (Aclida.Defaults.Help_Styles.Hyperlink, URL, Caps, Background),
                         Capabilities => Caps));
            end;
         end loop;
         Buf := Buf & Aclida.Terminal.Plain (LF_ST);
      end if;

      if not Background_Resolved then
         Background := Aclida.Terminal.Resolve_Background_Mode (Buf, Caps);
      end if;
      return Aclida.Terminal.Render_To_String_Type (Buf, Caps, Background);
   end Format_Terminal_Color;

   ---------------------------------------------------------------------------
   --  Man Page Formatter
   --
   --  ADR-0019 scopes Aclida.Terminal to terminal output; ROFF is a
   --  non-terminal format with no ANSI escapes, so this body keeps its
   --  Ada.Strings.Unbounded byte buffer.
   ---------------------------------------------------------------------------

   function Format_Man_Page
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Section   : Positive := 1;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   is
      C             : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result        : String_Type := Empty_String;
      Name          : constant String_Type := Cmd.Get_Name (C);
      Desc          : constant String_Type := Cmd.Get_Description (C);
      Section_Image : constant String := Positive'Image (Section);
   begin
      --  Header (title in uppercase per man-page convention)
      Result :=
        Result
        & To_String_Type (".TH ")
        & To_Upper (Name)
        & Space_S
        & To_String_Type (Section_Image (Section_Image'First + 1 .. Section_Image'Last))
        & LF_S;

      --  NAME section
      Result := Result & To_String_Type (".SH NAME") & LF_S & Name;
      if Length (Desc) > 0 then
         Result := Result & To_String_Type (" \- ") & Desc;
      end if;
      Result := Result & LF_S;

      --  SYNOPSIS section
      Result := Result & To_String_Type (".SH SYNOPSIS") & LF_S & To_String_Type (".B ") & Name & LF_S;
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Result := Result & To_String_Type ("[\fIOPTIONS\fR]") & LF_S;
      end if;
      if Cmd.Has_Subcommands (C) then
         Result := Result & To_String_Type ("[\fICOMMAND\fR]") & LF_S;
      end if;

      --  DESCRIPTION section
      if not Is_Empty (Help_Data.Extra_Desc) or else Length (Desc) > 0 then
         Result := Result & To_String_Type (".SH DESCRIPTION") & LF_S;
         if Length (Desc) > 0 then
            Result := Result & Desc & LF_S;
         end if;
         if not Is_Empty (Help_Data.Extra_Desc) then
            Result := Result & To_String_Type (".PP") & LF_S & Help_Data.Extra_Desc & LF_S;
         end if;
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Result := Result & To_String_Type (".SH OPTIONS") & LF_S;
         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               Result := Result & To_String_Type (".TP") & LF_S & To_String_Type (".B ");
               if O.Short_Name /= Character_Type'Val (0) then
                  Result := Result & To_String_Type ("\-") & From_Character (O.Short_Name);
                  if Length (O.Long_Name) > 0 then
                     Result := Result & To_String_Type (", ");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  Result := Result & To_String_Type ("\-\-") & O.Long_Name;
               end if;
               if O.Requires_Value then
                  Result := Result & To_String_Type (" \fIVALUE\fR");
               end if;
               Result := Result & LF_S & O.Description & LF_S;
            end;
         end loop;
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (C) then
         Result := Result & To_String_Type (".SH COMMANDS") & LF_S;
         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               Result :=
                 Result
                 & To_String_Type (".TP")
                 & LF_S
                 & To_String_Type (".B ")
                 & Cmd.Get_Name (Sub_Cmd)
                 & LF_S
                 & Cmd.Get_Description (Sub_Cmd)
                 & LF_S;
            end;
         end loop;
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         Result := Result & To_String_Type (".SH EXAMPLES") & LF_S;
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Result :=
                 Result
                 & To_String_Type (".PP")
                 & LF_S
                 & Ex.Description
                 & LF_S
                 & To_String_Type (".RS")
                 & LF_S
                 & To_String_Type (".nf")
                 & LF_S
                 & To_String_Type ("$ ")
                 & Ex.Command
                 & LF_S
                 & To_String_Type (".fi")
                 & LF_S
                 & To_String_Type (".RE")
                 & LF_S;
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Result := Result & To_String_Type (".SH SEE ALSO") & LF_S;
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               Result := Result & To_String_Type (", ");
            end if;
            Result :=
              Result
              & To_String_Type (".BR ")
              & Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)
              & To_String_Type (" (1)");
         end loop;
         Result := Result & LF_S;
      end if;

      return Result;
   end Format_Man_Page;

   ---------------------------------------------------------------------------
   --  Markdown Formatter
   --
   --  ADR-0019 scopes Aclida.Terminal to terminal output; Markdown is a
   --  non-terminal format with no ANSI escapes, so this body keeps its
   --  Ada.Strings.Unbounded byte buffer.
   ---------------------------------------------------------------------------

   function Format_Markdown
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String_Type
   is
      Config : constant Help_Config := Make_Config (Format_Markdown);
   begin
      return To_String (Generate_Help (Registry, Cmd_Id, Config, Help_Data));
   end Format_Markdown;

   function Format_Markdown_Tables
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String_Type
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : String_Type := Empty_String;
      Name   : constant String_Type := Cmd.Get_Name (C);
      Desc   : constant String_Type := Cmd.Get_Description (C);
   begin
      --  Title
      Result := Result & To_String_Type ("# ") & Name & LF_S & LF_S;

      --  Description
      if Length (Desc) > 0 then
         Result := Result & Desc & LF_S & LF_S;
      end if;

      if not Is_Empty (Help_Data.Extra_Desc) then
         Result := Result & Help_Data.Extra_Desc & LF_S & LF_S;
      end if;

      --  Synopsis
      Result := Result & To_String_Type ("## Synopsis") & LF_S & LF_S & To_String_Type ("```bash") & LF_S & Name;
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Result := Result & To_String_Type (" [OPTIONS]");
      end if;
      if Cmd.Has_Subcommands (C) then
         Result := Result & To_String_Type (" <COMMAND>");
      end if;
      Result := Result & LF_S & To_String_Type ("```") & LF_S & LF_S;

      --  Options table
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Result :=
           Result
           & To_String_Type ("## Options")
           & LF_S
           & LF_S
           & To_String_Type ("| Option | Description |")
           & LF_S
           & To_String_Type ("|--------|-------------|")
           & LF_S;

         for I in 1 .. Cmd.Par.Option_Length (C.Options) loop
            declare
               O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (C.Options, I);
            begin
               Result := Result & To_String_Type ("| `");
               if O.Short_Name /= Character_Type'Val (0) then
                  Result := Result & To_String_Type ("-") & From_Character (O.Short_Name);
                  if Length (O.Long_Name) > 0 then
                     Result := Result & To_String_Type ("`, `");
                  end if;
               end if;
               if Length (O.Long_Name) > 0 then
                  Result := Result & To_String_Type ("--") & O.Long_Name;
               end if;
               Result := Result & To_String_Type ("` | ") & O.Description & To_String_Type (" |") & LF_S;
            end;
         end loop;
         Result := Result & LF_S;
      end if;

      --  Commands table
      if Cmd.Has_Subcommands (C) then
         Result :=
           Result
           & To_String_Type ("## Commands")
           & LF_S
           & LF_S
           & To_String_Type ("| Command | Description |")
           & LF_S
           & To_String_Type ("|---------|-------------|")
           & LF_S;

         for I in 1 .. Cmd.Subcommand_Count (C) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               Result :=
                 Result
                 & To_String_Type ("| `")
                 & Cmd.Get_Name (Sub_Cmd)
                 & To_String_Type ("` | ")
                 & Cmd.Get_Description (Sub_Cmd)
                 & To_String_Type (" |")
                 & LF_S;
            end;
         end loop;
         Result := Result & LF_S;
      end if;

      --  Examples
      if Example_Count (Help_Data.Examples) > 0 then
         Result := Result & To_String_Type ("## Examples") & LF_S & LF_S;

         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Result :=
                 Result
                 & To_String_Type ("**")
                 & Ex.Description
                 & To_String_Type ("**")
                 & LF_S
                 & LF_S
                 & To_String_Type ("```bash")
                 & LF_S
                 & Ex.Command
                 & LF_S
                 & To_String_Type ("```")
                 & LF_S
                 & LF_S;
            end;
         end loop;
      end if;

      --  See Also
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Result := Result & To_String_Type ("## See Also") & LF_S & LF_S;
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            Result :=
              Result
              & To_String_Type ("- `")
              & Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)
              & To_String_Type ("`")
              & LF_S;
         end loop;
      end if;

      return Result;
   end Format_Markdown_Tables;

end Aclida.CLI.Help.Formatters;
