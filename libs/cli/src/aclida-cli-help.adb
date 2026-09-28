-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Help Pipeline IR Types (Body / Stub)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  NOTE: This body is a STUB for the HELP-PIPELINE-REDESIGN Phase 3.
--
--  Retained helpers (Get_Arity_Description, Format_Argument,
--  Format_Option_Or_Flag, Format_Flag, Wrap_Text, Pad_Right) have real
--  implementations preserved from the pre-redesign body for backward
--  compatibility.
--
--  The legacy registry-based Generate_Help, Default_Config, Make_Config, and
--  the Command_Help_Data constructors are also retained with real bodies so
--  that Help.Formatters (aclida-cli-help-formatters.adb) continues to compile.
--
--  All implementations are delegated to the new pipeline (Help.Builder +
--  Help.Renderer) in Slice 5.
--
--  @relation(FUNC-HELP-001)
--  @relation(FUNC-HELP-002)
--  @relation(FUNC-HELP-005)
--  @relation(FUNC-HELP-006)
--  @relation(FUNC-HELP-007)
--  @relation(FUNC-HELP-008)
--  @relation(FUNC-HELP-009)

with Ada.Characters.Latin_1;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help
  with SPARK_Mode
is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   LF       : constant Character := Ada.Characters.Latin_1.LF;
   LF_CT    : constant Character_Type := Character_Type'Val (Character'Pos (LF));
   Space_CT : constant Character_Type := Character_Type'Val (Character'Pos (' '));
   LF_S     : constant String_Type := From_Character (LF_CT);
   Space_S  : constant String_Type := From_Character (Space_CT);

   function Spaces (Count : Natural) return String_Type is
      Result : String_Type := Empty_String;
   begin
      for I in 1 .. Count loop
         Result := Result & Space_S;
      end loop;
      return Result;
   end Spaces;

   --  Element-by-element equality of two Allowed_Value_Details vectors:
   --  same length, and matching Label + Description at every index.
   --  @relation(FUNC-CE-002)
   function Details_Equal
     (Left, Right : Aclida.CLI.Arguments.Allowed_Value_Details) return Boolean
   is
      package AVD renames Aclida.CLI.Arguments.Allowed_Value_Detail_Vectors;
      L_Count : constant Natural := Natural (AVD.Length (Left));
      R_Count : constant Natural := Natural (AVD.Length (Right));
   begin
      if L_Count /= R_Count then
         return False;
      end if;
      for I in 1 .. L_Count loop
         declare
            L : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Left, I);
            R : constant Aclida.CLI.Arguments.Allowed_Value_Detail := AVD.Element (Right, I);
         begin
            if L.Label /= R.Label or else L.Description /= R.Description then
               return False;
            end if;
         end;
      end loop;
      return True;
   end Details_Equal;

   --  Renders the "Allowed values" help block, shared by Format_Argument and
   --  Format_Option_Or_Flag.  When Details is non-empty, emits the aligned
   --  per-value list (FUNC-CE-002 clause 1): an "Allowed:" header followed by
   --  one indented line per value, its label padded to the longest label plus a
   --  three-space gutter and (when present) its description.  When Details is
   --  empty, falls back to the legacy single-line "Allowed: a, b, c" form using
   --  Allowed (FUNC-CE-002 clause 2).  Emits nothing when there is no allowed
   --  information at all.  @relation(FUNC-CE-002)
   function Render_Allowed_Block
     (Details   : Args.Allowed_Value_Details;
      Allowed   : String_Type;
      Opt_Width : Natural) return String_Type
   is
      pragma SPARK_Mode (Off);
      package AVD renames Args.Allowed_Value_Detail_Vectors;
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Count     : constant Natural := Natural (AVD.Length (Details));
      Result    : String_Type := Empty_String;
      Label_Col : Natural := 0;
   begin
      if Count > 0 then
         --  Detailed per-value form.
         Result :=
           Spaces (Opt_Width)
           & Aclida.Style.Render
               (Aclida.Defaults.Help_Styles.Allowed_Annotation, To_String_Type ("Allowed:"), Caps)
           & LF_S;

         for I in 1 .. Count loop
            declare
               Detail : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
               Lbl_Len : constant Natural := Length (Detail.Label);
            begin
               if Lbl_Len > Label_Col then
                  Label_Col := Lbl_Len;
               end if;
            end;
         end loop;

         for I in 1 .. Count loop
            declare
               Detail  : constant Args.Allowed_Value_Detail := AVD.Element (Details, I);
               Lbl_Len : constant Natural := Length (Detail.Label);
            begin
               Result :=
                 Result
                 & Spaces (Opt_Width + 2)
                 & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, Detail.Label, Caps);
               if Length (Detail.Description) > 0 then
                  Result :=
                    Result
                    & Spaces (Label_Col - Lbl_Len + 3)
                    & Aclida.Style.Render
                        (Aclida.Defaults.Help_Styles.Allowed_Annotation, Detail.Description, Caps);
               end if;
               Result := Result & LF_S;
            end;
         end loop;
      elsif Length (Allowed) > 0 then
         --  Legacy single-line fallback (unchanged).
         Result :=
           Spaces (Opt_Width)
           & Aclida.Style.Render
               (Aclida.Defaults.Help_Styles.Allowed_Annotation,
                To_String_Type ("Allowed: ") & Allowed,
                Caps)
           & LF_S;
      end if;

      return Result;
   end Render_Allowed_Block;

   ---------------------------------------------------------------------------
   --  Internal Formatting Helpers (private bodies)
   ---------------------------------------------------------------------------

   function Wrap_Text
     (Text : String_Type; Width : Positive; Indent : Natural := 0)
      return String_Type
   is
      Result          : String_Type := Empty_String;
      Indent_Str      : constant String_Type := Spaces (Indent);
      Line_Length     : Natural := 0;
      Word_Start      : Positive := 1;
      In_Word         : Boolean := False;
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);
   begin
      if Is_Empty (Text) then
         return Empty_String;
      end if;

      for I in 1 .. Length (Text) loop
         if Element (Text, I) = ' ' or else Element (Text, I) = LF_CT then
            if In_Word then
               declare
                  Word     : constant String_Type := Slice (Text, Word_Start, I - 1);
                  Word_Len : constant Natural := Length (Word);
               begin
                  if Line_Length = 0 then
                     Result := Result & Indent_Str & Word;
                     Line_Length := Word_Len;
                  elsif Line_Length + 1 + Word_Len <= Effective_Width then
                     Result := Result & Space_S & Word;
                     Line_Length := Line_Length + 1 + Word_Len;
                  else
                     Result := Result & LF_S & Indent_Str & Word;
                     Line_Length := Word_Len;
                  end if;
               end;
               In_Word := False;
            end if;
            if Element (Text, I) = LF_CT then
               Result := Result & LF_S;
               Line_Length := 0;
            end if;
         else
            if not In_Word then
               Word_Start := I;
               In_Word := True;
            end if;
         end if;
      end loop;

      if In_Word then
         declare
            Word     : constant String_Type := Slice (Text, Word_Start, Length (Text));
            Word_Len : constant Natural := Length (Word);
         begin
            if Line_Length = 0 then
               Result := Result & Indent_Str & Word;
            elsif Line_Length + 1 + Word_Len <= Effective_Width then
               Result := Result & Space_S & Word;
            else
               Result := Result & LF_S & Indent_Str & Word;
            end if;
         end;
      end if;

      return Result;
   end Wrap_Text;

   ---------------------------------------------------------------------------
   --  Example Entry Creation
   ---------------------------------------------------------------------------

   function Make_Example (Description : String_Type; Command : String_Type) return Example_Entry is
   begin
      return (Description => Description, Command => Command);
   end Make_Example;

   ---------------------------------------------------------------------------
   --  Command Help Data Operations
   ---------------------------------------------------------------------------

   function Empty_Help_Data return Command_Help_Data is
   begin
      return
        (Examples   => Example_Vectors.Empty_Vector (Max_Examples),
         See_Also   => Cmd.Alias_Vectors.Empty_Vector (Cmd.Max_Aliases),
         Extra_Desc => Empty_String);
   end Empty_Help_Data;

   procedure Add_Example (Data : in out Command_Help_Data; Description : String_Type; Command : String_Type) is
   begin
      Example_Vectors.Append (Data.Examples, Make_Example (Description, Command));
   end Add_Example;

   procedure Add_See_Also (Data : in out Command_Help_Data; Name : String_Type) is
   begin
      Cmd.Alias_Vectors.Append (Data.See_Also, Name);
   end Add_See_Also;

   procedure Set_Extra_Description (Data : in out Command_Help_Data; Desc : String_Type) is
   begin
      Data.Extra_Desc := Desc;
   end Set_Extra_Description;

   ---------------------------------------------------------------------------
   --  Legacy Configuration
   ---------------------------------------------------------------------------

   function Default_Template return Help_Template is
   begin
      return
        (Section_Order    => Section_Vectors.Empty_Vector (Max_Sections),
         Show_Name        => True,
         Show_Synopsis    => True,
         Show_Usage       => True,
         Show_Description => True,
         Show_Arguments   => True,
         Show_Options     => True,
         Show_Subcommands => True,
         Show_Examples    => True,
         Show_See_Also    => True,
         Terminal_Width   => Aclida.Defaults.Resolved_Terminal_Width,
         Indent           => Aclida.Defaults.Config.Indent,
         Option_Width     => Aclida.Defaults.Config.Option_Width,
         Use_Colors       => False);
   end Default_Template;

   function Minimal_Template return Help_Template is
      T : Help_Template := Default_Template;
   begin
      T.Show_Examples := False;
      T.Show_See_Also := False;
      T.Show_Synopsis := False;
      T.Show_Description := False;
      return T;
   end Minimal_Template;

   function Default_Config return Help_Config is
   begin
      return
        (Format => Format_Terminal, Width => Aclida.Defaults.Resolved_Terminal_Width, Template => Default_Template);
   end Default_Config;

   function Make_Config
     (Format : Help_Format; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Help_Config
   is
      T : Help_Template := Default_Template;
   begin
      T.Terminal_Width := Width;
      return (Format => Format, Width => Width, Template => T);
   end Make_Config;

   ---------------------------------------------------------------------------
   --  Help Text Operations
   ---------------------------------------------------------------------------

   function Empty_Help return Help_Text is
   begin
      return (Content => Empty_String, Length => 0, Format => Format_Terminal);
   end Empty_Help;

   ---------------------------------------------------------------------------
   --  Legacy Registry-Based Generate_Help
   --  Implemented via direct registry walk (plain-text format).
   --  The full pipeline (Builder + Renderer) requires a Root_Command_Access
   --  which is not available from a raw Command_Registry; this implementation
   --  replicates the same section structure as Format_Terminal_Color without
   --  ANSI escapes so that all registry-based callers (Formatters, tests)
   --  receive real content.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   function Generate_Help
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Config    : Help_Config;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Text
   is
      pragma SPARK_Mode (Off);

      The_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : String_Type := Empty_String;
      Name    : constant String_Type := Cmd.Get_Name (The_Cmd);
      Desc    : constant String_Type := Cmd.Get_Description (The_Cmd);
      Width   : constant Positive := Config.Width;
      Opt_W   : constant Positive := Aclida.Defaults.Config.Option_Width;
      Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;

   begin
      --  Markdown format: delegate to markdown-specific layout
      if Config.Format = Format_Markdown then
         --  Title heading
         Result := Result & To_String_Type ("# ") & Name & LF_S & LF_S;
         if Length (Desc) > 0 then
            Result := Result & Desc & LF_S & LF_S;
         end if;
         if not Is_Empty (Help_Data.Extra_Desc) then
            Result := Result & Help_Data.Extra_Desc & LF_S & LF_S;
         end if;
         if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
            Result := Result & To_String_Type ("## Options") & LF_S & LF_S;
            for I in 1 .. Cmd.Par.Option_Length (The_Cmd.Options) loop
               declare
                  O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (The_Cmd.Options, I);
               begin
                  Result := Result & To_String_Type ("* `");
                  if O.Short_Name /= Character_Type'Val (0) then
                     Result := Result & To_String_Type ("-") & From_Character (O.Short_Name);
                     if Length (O.Long_Name) > 0 then
                        Result := Result & To_String_Type ("`, `");
                     end if;
                  end if;
                  if Length (O.Long_Name) > 0 then
                     Result := Result & To_String_Type ("--") & O.Long_Name;
                  end if;
                  Result := Result & To_String_Type ("`");
                  if O.Requires_Value then
                     Result := Result & To_String_Type (" `<VALUE>`");
                  end if;
                  if Length (O.Description) > 0 then
                     Result := Result & To_String_Type (" - ") & O.Description;
                  end if;
                  Result := Result & LF_S;
               end;
            end loop;
            Result := Result & LF_S;
         end if;
         if Cmd.Has_Subcommands (The_Cmd) then
            Result := Result & To_String_Type ("## Commands") & LF_S & LF_S;
            for I in 1 .. Cmd.Subcommand_Count (The_Cmd) loop
               declare
                  Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, I);
                  Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
               begin
                  if not Cmd.Is_Hidden (Sub_Cmd) then
                     Result := Result & To_String_Type ("* `") & Cmd.Get_Name (Sub_Cmd) & To_String_Type ("`");
                     declare
                        S : constant String_Type := Cmd.Get_Description (Sub_Cmd);
                     begin
                        if Length (S) > 0 then
                           Result := Result & To_String_Type (" - ") & S;
                        end if;
                     end;
                     Result := Result & LF_S;
                  end if;
               end;
            end loop;
            Result := Result & LF_S;
         end if;
         return (Content => Result, Length => Length (Result), Format => Config.Format);
      end if;

      --  NAME section (terminal / plain-text formats)
      Result :=
        Result
        & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("NAME"), Caps)
        & LF_S
        & To_String_Type ("  ")
        & Name;
      if Length (Desc) > 0 then
         Result := Result & To_String_Type (" - ") & Desc;
      end if;
      Result := Result & LF_S & LF_S;

      --  USAGE / SYNOPSIS section
      Result :=
        Result
        & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("USAGE"), Caps)
        & LF_S
        & To_String_Type ("  ")
        & Name;
      if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
         Result := Result & To_String_Type (" [OPTIONS]");
      end if;
      if Cmd.Has_Subcommands (The_Cmd) then
         if Cmd.Is_Hybrid_Mode (The_Cmd) then
            Result := Result & To_String_Type (" [COMMAND | ARGS...]");
         else
            Result := Result & To_String_Type (" <COMMAND>");
         end if;
      elsif Cmd.Is_Direct_Mode (The_Cmd) then
         Result := Result & To_String_Type (" [ARGS...]");
      end if;
      Result := Result & LF_S & LF_S;

      --  DESCRIPTION section (extra description when present)
      if not Is_Empty (Help_Data.Extra_Desc) then
         Result :=
           Result
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("DESCRIPTION"), Caps)
           & LF_S
           & To_String_Type ("  ")
           & Wrap_Text (Help_Data.Extra_Desc, Width, 2)
           & LF_S
           & LF_S;
      end if;

      --  OPTIONS section
      if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
         Result :=
           Result
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("OPTIONS"), Caps)
           & LF_S;
         for I in 1 .. Cmd.Par.Option_Length (The_Cmd.Options) loop
            declare
               O       : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (The_Cmd.Options, I);
               Opt_Str : String_Type := To_String_Type ("  ");
               Col     : Natural := 2;
            begin
               if O.Short_Name /= Character_Type'Val (0) then
                  Opt_Str := Opt_Str & To_String_Type ("-") & From_Character (O.Short_Name);
                  Col := Col + 2;
                  if Length (O.Long_Name) > 0 then
                     Opt_Str := Opt_Str & To_String_Type (", ");
                     Col := Col + 2;
                  end if;
               else
                  Opt_Str := Opt_Str & To_String_Type ("    ");
                  Col := Col + 4;
               end if;
               if Length (O.Long_Name) > 0 then
                  Opt_Str := Opt_Str & To_String_Type ("--") & O.Long_Name;
                  Col := Col + 2 + Length (O.Long_Name);
               end if;
               if O.Requires_Value then
                  Opt_Str := Opt_Str & To_String_Type (" <VALUE>");
                  Col := Col + 8;
               end if;
               if Col < Opt_W then
                  Opt_Str := Opt_Str & Spaces (Opt_W - Col);
               else
                  Opt_Str := Opt_Str & LF_S & Spaces (Opt_W);
               end if;
               Opt_Str := Opt_Str & O.Description;
               Result := Result & Opt_Str & LF_S;
            end;
         end loop;
         Result := Result & LF_S;
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (The_Cmd) then
         Result :=
           Result
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("COMMANDS"), Caps)
           & LF_S;
         for I in 1 .. Cmd.Subcommand_Count (The_Cmd) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               if not Cmd.Is_Hidden (Sub_Cmd) then
                  declare
                     Sub_Name : constant String_Type := Cmd.Get_Name (Sub_Cmd);
                     Sub_Desc : constant String_Type := Cmd.Get_Description (Sub_Cmd);
                  begin
                     Result := Result & To_String_Type ("  ") & Sub_Name;
                     if Length (Sub_Name) + 2 < Opt_W then
                        Result := Result & Spaces (Opt_W - 2 - Length (Sub_Name));
                     else
                        Result := Result & LF_S & Spaces (Opt_W);
                     end if;
                     Result := Result & Sub_Desc;
                     if Cmd.Is_Deprecated (Sub_Cmd) then
                        declare
                           Depr_Msg : constant String_Type := Cmd.Get_Deprecation_Message (Sub_Cmd);
                           Label    : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
                           Inner    : constant String_Type :=
                             (if Length (Depr_Msg) > 0 then Label & To_String_Type (": ") & Depr_Msg else Label);
                        begin
                           Result :=
                             Result
                             & To_String_Type ("  (")
                             & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
                             & To_String_Type (")");
                        end;
                     end if;
                     Result := Result & LF_S;
                  end;
               end if;
            end;
         end loop;
         Result := Result & LF_S;
      end if;

      --  EXAMPLES section
      if Example_Count (Help_Data.Examples) > 0 then
         Result :=
           Result
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("EXAMPLES"), Caps)
           & LF_S;
         for I in 1 .. Example_Count (Help_Data.Examples) loop
            declare
               Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
            begin
               Result := Result & To_String_Type ("  ") & Ex.Description & LF_S;
               Result := Result & To_String_Type ("    $ ") & Ex.Command & LF_S & LF_S;
            end;
         end loop;
      end if;

      --  SEE ALSO section
      if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
         Result :=
           Result
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("SEE ALSO"), Caps)
           & LF_S
           & To_String_Type ("  ");
         for I in 1 .. Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) loop
            if I > 1 then
               Result := Result & To_String_Type (", ");
            end if;
            Result := Result & Cmd.Alias_Vectors.Element (Help_Data.See_Also, I);
         end loop;
         Result := Result & LF_S;
      end if;

      return (Content => Result, Length => Length (Result), Format => Config.Format);
   end Generate_Help;

   --  @relation(FUNC-HELP-001)
   function Generate_Help (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return Help_Text is
   begin
      return Generate_Help (Registry, Cmd_Id, Default_Config, Empty_Help_Data);
   end Generate_Help;

   ---------------------------------------------------------------------------
   --  Arity Description
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-005)
   --  §4.6.D (FUNC-I18N-003/FUNC-I18N-004): arity annotations route through
   --  the translation seam (ctxt "annotation").  Simple literals consult
   --  the seam directly (identity returns them unchanged); the three
   --  parameterized literals follow the D4 canonical-template rule —
   --  identity keeps today's 'Image composition byte-for-byte (leading
   --  space), while the callback receives trimmed decimal params
   --  (documented asymmetry, tech-spec §4.6.D).
   function Get_Arity_Description (Arity : Ari.Arity) return String_Type is
      pragma SPARK_Mode (Off);
      Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
        Termicap.Capabilities.Get;

      --  Decimal image without the leading space 'Image adds (the callback
      --  path receives trimmed decimals, tech-spec §4.6.D).
      function Decimal (N : Natural) return String_Type is
         Img : constant String := Natural'Image (N);
      begin
         if Img'Length > 0 and then Img (Img'First) = ' ' then
            return To_String_Type (Img (Img'First + 1 .. Img'Last));
         end if;
         return To_String_Type (Img);
      end Decimal;
   begin
      case Arity.Kind is
         when Ari.Zero_Or_One  =>
            return I18n_Calls.Tr (To_String_Type ("(optional)"), "annotation");

         when Ari.Zero_Or_More =>
            return I18n_Calls.Tr (To_String_Type ("(optional, multiple values)"), "annotation");

         when Ari.One_Or_More  =>
            return I18n_Calls.Tr (To_String_Type ("(required, 1 or more values)"), "annotation");

         when Ari.Exactly_N    =>
            if Arity.Exact_Count = 1 then
               return
                 Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Required_Marker,
                    I18n_Calls.Tr (To_String_Type ("(required)"), "annotation"),
                    Caps);
            else
               return
                 I18n_Calls.Tr_Template
                   (Msgid   => "(required, exactly {0} values)",
                    Ctxt    => "annotation",
                    Params  => [1 => Decimal (Arity.Exact_Count)],
                    Default => To_String_Type ("(required, exactly")
                               & To_String_Type (Natural'Image (Arity.Exact_Count))
                               & To_String_Type (" values)"));
            end if;

         when Ari.At_Least_N   =>
            if Arity.Min_Count = 1 then
               return I18n_Calls.Tr (To_String_Type ("(required, 1 or more values)"), "annotation");
            else
               return
                 I18n_Calls.Tr_Template
                   (Msgid   => "(required, at least {0} values)",
                    Ctxt    => "annotation",
                    Params  => [1 => Decimal (Arity.Min_Count)],
                    Default => To_String_Type ("(required, at least")
                               & To_String_Type (Natural'Image (Arity.Min_Count))
                               & To_String_Type (" values)"));
            end if;

         when Ari.At_Most_N    =>
            if Arity.Max_Count = 0 then
               return Empty_String;
            elsif Arity.Max_Count = 1 then
               return I18n_Calls.Tr (To_String_Type ("(optional)"), "annotation");
            else
               return
                 I18n_Calls.Tr_Template
                   (Msgid   => "(optional, up to {0} values)",
                    Ctxt    => "annotation",
                    Params  => [1 => Decimal (Arity.Max_Count)],
                    Default => To_String_Type ("(optional, up to")
                               & To_String_Type (Natural'Image (Arity.Max_Count))
                               & To_String_Type (" values)"));
            end if;

         when Ari.Range_N_M    =>
            if Arity.Range_Min = 0 and then Arity.Range_Max = 1 then
               return I18n_Calls.Tr (To_String_Type ("(optional)"), "annotation");
            elsif Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return
                 Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Required_Marker,
                    I18n_Calls.Tr (To_String_Type ("(required)"), "annotation"),
                    Caps);
            else
               return
                 I18n_Calls.Tr_Template
                   (Msgid   => "(required, {0} to {1} values)",
                    Ctxt    => "annotation",
                    Params  => [1 => Decimal (Arity.Range_Min), 2 => Decimal (Arity.Range_Max)],
                    Default => To_String_Type ("(required,")
                               & To_String_Type (Natural'Image (Arity.Range_Min))
                               & To_String_Type (" to")
                               & To_String_Type (Natural'Image (Arity.Range_Max))
                               & To_String_Type (" values)"));
            end if;
      end case;
   end Get_Arity_Description;

   --  @relation(FUNC-HELP-005) @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-026)
   --  Option arity annotation: the arity is the value count of ONE
   --  occurrence and presence is the separate Required declaration.
   --  Required cases reuse the positional (required, ...) wordings of
   --  Get_Arity_Description; non-required cases use the per-occurrence
   --  msgids (ctxt "annotation", D4 canonical-template rule).
   function Get_Option_Arity_Description (Arity : Ari.Arity; Required : Boolean) return String_Type is
      pragma SPARK_Mode (Off);

      --  Decimal image without the leading space 'Image adds.
      function Decimal (N : Natural) return String_Type is
         Img : constant String := Natural'Image (N);
      begin
         if Img'Length > 0 and then Img (Img'First) = ' ' then
            return To_String_Type (Img (Img'First + 1 .. Img'Last));
         end if;
         return To_String_Type (Img);
      end Decimal;

      function Exactly_Values (N : Natural) return String_Type
      is (I18n_Calls.Tr_Template
            (Msgid   => "(exactly {0} values)",
             Ctxt    => "annotation",
             Params  => [1 => Decimal (N)],
             Default =>
               To_String_Type ("(exactly") & To_String_Type (Natural'Image (N)) & To_String_Type (" values)")));

      function One_Or_More_Values return String_Type
      is (I18n_Calls.Tr (To_String_Type ("(1 or more values)"), "annotation"));

      function At_Least_Values (N : Natural) return String_Type
      is (I18n_Calls.Tr_Template
            (Msgid   => "(at least {0} values)",
             Ctxt    => "annotation",
             Params  => [1 => Decimal (N)],
             Default =>
               To_String_Type ("(at least") & To_String_Type (Natural'Image (N)) & To_String_Type (" values)")));

      function Range_Values (Low, High : Natural) return String_Type
      is (I18n_Calls.Tr_Template
            (Msgid   => "({0} to {1} values)",
             Ctxt    => "annotation",
             Params  => [1 => Decimal (Low), 2 => Decimal (High)],
             Default =>
               To_String_Type ("(")
               & Decimal (Low)
               & To_String_Type (" to")
               & To_String_Type (Natural'Image (High))
               & To_String_Type (" values)")));
   begin
      --  Minimum-0 arities are unreachable for options (factory
      --  precondition): fall back to the positional wording for totality.
      if Ari.Minimum_Required (Arity) = 0 then
         return Get_Arity_Description (Arity);
      end if;

      if Required then
         return Get_Arity_Description (Arity);
      end if;

      case Arity.Kind is
         when Ari.Exactly_N                                  =>
            if Arity.Exact_Count = 1 then
               return Empty_String;
            else
               return Exactly_Values (Arity.Exact_Count);
            end if;

         when Ari.One_Or_More                                =>
            return One_Or_More_Values;

         when Ari.At_Least_N                                 =>
            if Arity.Min_Count = 1 then
               return One_Or_More_Values;
            else
               return At_Least_Values (Arity.Min_Count);
            end if;

         when Ari.Range_N_M                                  =>
            if Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return Empty_String;
            else
               return Range_Values (Arity.Range_Min, Arity.Range_Max);
            end if;

         when Ari.Zero_Or_One | Ari.Zero_Or_More | Ari.At_Most_N =>
            --  Minimum 0: handled above
            return Get_Arity_Description (Arity);
      end case;
   end Get_Option_Arity_Description;

   ---------------------------------------------------------------------------
   --  Polymorphic Argument Formatting (stubs — used by Generate_Help_Internal
   --  which is deleted in Slice 5; retained for backward compatibility)
   --
   --  EXCLUSION (I18N-LOCALIZATION): the annotation composers below
   --  (Get_Env_Modifier_Text, Env_Annotation, Format_Option_Or_Flag,
   --  Format_Flag) are LEGACY — no live renderer path calls them (the
   --  Help.Renderer composes and routes the §4.6.E envelopes itself), so
   --  their literals are not routed; routing here would never be consulted.
   ---------------------------------------------------------------------------

   function Get_Env_Modifier_Text (Arg : Args.Argument_Access) return String_Type is
      Result    : String_Type := Empty_String;
      Has_Entry : Boolean := False;

      procedure Append_Modifier (Item : String_Type) is
      begin
         if Has_Entry then
            Result := Result & To_String_Type (", ");
         end if;
         Result := Result & Item;
         Has_Entry := True;
      end Append_Modifier;
   begin
      if Args.Is_Sensitive (Arg) then
         Append_Modifier (To_String_Type ("sensitive"));
      end if;
      if Args.Has_Allow_Empty_Env (Arg) then
         Append_Modifier (To_String_Type ("empty value accepted"));
      end if;
      return Result;
   end Get_Env_Modifier_Text;

   function Env_Annotation (Arg : Args.Argument_Access) return String_Type is
      pragma SPARK_Mode (Off);
      Env_Name  : constant String_Type := Args.Get_Env_Name (Arg);
      Modifiers : constant String_Type := Get_Env_Modifier_Text (Arg);
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if Length (Env_Name) > 0 then
         declare
            Ann_Text : constant String_Type :=
              To_String_Type ("[env: ")
              & Env_Name
              & (if Length (Modifiers) > 0 then To_String_Type (", ") & Modifiers else Empty_String)
              & To_String_Type ("]");
         begin
            return
              Space_S
              & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Env_Annotation, Ann_Text, Caps);
         end;
      end if;
      return Empty_String;
   end Env_Annotation;

   function Format_Argument
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type
   is
      pragma SPARK_Mode (Off);
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result      : String_Type := Empty_String;
      Name        : constant String_Type := Args.Get_Name (Arg);
      Desc        : constant String_Type := Args.Get_Description (Arg);
      Allowed     : constant String_Type := Args.Get_Allowed_Values_Description (Arg.all);
      Details     : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Arg.all);
      Default_Val : constant String_Type := Args.Get_Default_Value_As_String (Arg);
      Arity       : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc  : constant String_Type := Get_Arity_Description (Arity);
   begin
      Result :=
        To_String_Type ("  <")
        & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Argument_Name, Name, Caps)
        & To_String_Type (">");
      declare
         Name_Len : constant Natural := Length (Result);
      begin
         if Name_Len < Opt_Width then
            Result := Result & Spaces (Opt_Width - Name_Len);
         else
            Result := Result & LF_S & Spaces (Opt_Width);
         end if;
      end;
      Result := Result & Desc;
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String_Type := Args.Get_Deprecation_Message (Arg);
            Label    : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
            Inner    : constant String_Type :=
              (if Length (Depr_Msg) > 0 then Label & To_String_Type (": ") & Depr_Msg else Label);
         begin
            Result :=
              Result
              & To_String_Type (" (")
              & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
              & To_String_Type (")");
         end;
      end if;
      if Length (Arity_Desc) > 0 then
         Result := Result & Space_S & Arity_Desc;
      end if;
      if Length (Default_Val) > 0 then
         Result :=
           Result
           & Space_S
           & Aclida.Style.Render
               (Aclida.Defaults.Help_Styles.Default_Annotation,
                To_String_Type ("[default: ") & Default_Val & To_String_Type ("]"),
                Caps);
      end if;
      Result := Result & LF_S;
      Result := Result & Render_Allowed_Block (Details, Allowed, Opt_Width);
      return Result;
   end Format_Argument;

   function Format_Option_Or_Flag
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type
   is
      pragma SPARK_Mode (Off);
      Caps         : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result       : String_Type := Empty_String;
      NUL_CT       : constant Character_Type := Character_Type'Val (0);
      Short        : constant Character_Type := Args.Get_Short_Name (Arg);
      Long         : constant String_Type := Args.Get_Long_Name (Arg);
      Desc         : constant String_Type := Args.Get_Description (Arg);
      Is_Flg       : constant Boolean := Args.Is_Flag (Arg);
      Allowed      : constant String_Type := Args.Get_Allowed_Values_Description (Arg.all);
      Details      : constant Args.Allowed_Value_Details := Args.Get_Allowed_Values_Detailed (Arg.all);
      Default_Val  : constant String_Type := Args.Get_Default_Value_As_String (Arg);
      Arity        : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc   : constant String_Type := Get_Arity_Description (Arity);
      No_Negation  : constant Boolean := (if Is_Flg then Args.Has_Negation_Suppressed (Arg) else True);
      Hide_Default : constant Boolean := (if Is_Flg then Args.Has_Default_Value_Hidden (Arg) else False);
   begin
      declare
         Name_Buf  : String_Type := Empty_String;
         Short_Pad : constant Natural := (if Short = NUL_CT then 4 else 0);
         Value_Len : constant Natural := (if not Is_Flg then 8 else 0);
      begin
         if Short /= NUL_CT then
            Name_Buf := Name_Buf & To_String_Type ("-") & From_Character (Short);
            if Length (Long) > 0 then
               Name_Buf := Name_Buf & To_String_Type (", ");
            end if;
         end if;
         if Length (Long) > 0 then
            if Is_Flg and then not No_Negation then
               Name_Buf := Name_Buf & To_String_Type ("--[no-]");
            else
               Name_Buf := Name_Buf & To_String_Type ("--");
            end if;
            Name_Buf := Name_Buf & Long;
         end if;
         Result :=
           Result
           & To_String_Type ("  ")
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, Name_Buf, Caps);
         if Short = NUL_CT then
            Result := Result & To_String_Type ("    ");
         end if;
         if not Is_Flg then
            Result :=
              Result
              & Space_S
              & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("<VALUE>"), Caps);
         end if;
         declare
            Unstyled_Len : constant Natural := 2 + Length (Name_Buf) + Short_Pad + Value_Len;
         begin
            if Unstyled_Len < Opt_Width then
               Result := Result & Spaces (Opt_Width - Unstyled_Len);
            else
               Result := Result & LF_S & Spaces (Opt_Width);
            end if;
         end;
      end;
      Result := Result & Desc;
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String_Type := Args.Get_Deprecation_Message (Arg);
            Label    : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
            Inner    : constant String_Type :=
              (if Length (Depr_Msg) > 0 then Label & To_String_Type (": ") & Depr_Msg else Label);
         begin
            Result :=
              Result
              & To_String_Type (" (")
              & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
              & To_String_Type (")");
         end;
      end if;
      if not Is_Flg and then Length (Arity_Desc) > 0 then
         Result := Result & Space_S & Arity_Desc;
      end if;
      if Length (Default_Val) > 0 and then not Hide_Default then
         Result :=
           Result
           & Space_S
           & Aclida.Style.Render
               (Aclida.Defaults.Help_Styles.Default_Annotation,
                To_String_Type ("[default: ") & Default_Val & To_String_Type ("]"),
                Caps);
      end if;
      --  @relation(FUNC-SHELL-002-E)
      Result := Result & Env_Annotation (Arg);
      Result := Result & LF_S;
      Result := Result & Render_Allowed_Block (Details, Allowed, Opt_Width);
      return Result;
   end Format_Option_Or_Flag;

   function Format_Flag
     (Flag_Arg : Args.Flag_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String_Type
   is
      pragma SPARK_Mode (Off);
      Caps         : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result       : String_Type := Empty_String;
      NUL_CT       : constant Character_Type := Character_Type'Val (0);
      Short        : constant Character_Type := Args.Get_Short_Name (Flag_Arg);
      Long         : constant String_Type := Args.Get_Long_Name (Flag_Arg);
      Desc         : constant String_Type := Args.Get_Description (Args.Argument_Access (Flag_Arg));
      Default_Val  : constant Boolean := Args.Get_Default_Value (Flag_Arg);
      No_Negation  : constant Boolean := Args.Has_Negation_Suppressed (Flag_Arg);
      Hide_Default : constant Boolean := Args.Has_Default_Value_Hidden (Flag_Arg);
   begin
      declare
         Name_Buf  : String_Type := Empty_String;
         Short_Pad : constant Natural := (if Short = NUL_CT then 4 else 0);
      begin
         if Short /= NUL_CT then
            Name_Buf := Name_Buf & To_String_Type ("-") & From_Character (Short);
            if Length (Long) > 0 then
               Name_Buf := Name_Buf & To_String_Type (", ");
            end if;
         end if;
         if Length (Long) > 0 then
            if not No_Negation then
               Name_Buf := Name_Buf & To_String_Type ("--[no-]");
            else
               Name_Buf := Name_Buf & To_String_Type ("--");
            end if;
            Name_Buf := Name_Buf & Long;
         end if;
         Result :=
           Result
           & To_String_Type ("  ")
           & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Literal, Name_Buf, Caps);
         if Short = NUL_CT then
            Result := Result & To_String_Type ("    ");
         end if;
         declare
            Unstyled_Len : constant Natural := 2 + Length (Name_Buf) + Short_Pad;
         begin
            if Unstyled_Len < Opt_Width then
               Result := Result & Spaces (Opt_Width - Unstyled_Len);
            else
               Result := Result & LF_S & Spaces (Opt_Width);
            end if;
         end;
      end;
      Result := Result & Desc;
      if Args.Is_Deprecated (Args.Argument_Access (Flag_Arg)) then
         declare
            Depr_Msg : constant String_Type := Args.Get_Deprecation_Message (Args.Argument_Access (Flag_Arg));
            Label    : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
            Inner    : constant String_Type :=
              (if Length (Depr_Msg) > 0 then Label & To_String_Type (": ") & Depr_Msg else Label);
         begin
            Result :=
              Result
              & To_String_Type (" (")
              & Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps)
              & To_String_Type (")");
         end;
      end if;
      if not Hide_Default then
         if Default_Val then
            Result :=
              Result
              & Space_S
              & Aclida.Style.Render
                  (Aclida.Defaults.Help_Styles.Default_Annotation,
                   To_String_Type ("[default: enabled]"),
                   Caps);
         else
            Result :=
              Result
              & Space_S
              & Aclida.Style.Render
                  (Aclida.Defaults.Help_Styles.Default_Annotation,
                   To_String_Type ("[default: disabled]"),
                   Caps);
         end if;
      end if;
      Result := Result & LF_S;
      return Result;
   end Format_Flag;

end Aclida.CLI.Help;
