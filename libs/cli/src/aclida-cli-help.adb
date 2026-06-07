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
with Ada.Strings.Unbounded;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Help
  with SPARK_Mode
is

   package UB renames Ada.Strings.Unbounded;

   LF    : constant Character      := Ada.Characters.Latin_1.LF;
   LF_CT : constant Character_Type := Character_Type'Val (Character'Pos (LF));

   ---------------------------------------------------------------------------
   --  Internal Formatting Helpers (private bodies)
   ---------------------------------------------------------------------------

   function Wrap_Text (Text : String_Type; Width : Positive; Indent : Natural := 0) return String is
      Result          : UB.Unbounded_String := UB.Null_Unbounded_String;
      Line_Length     : Natural := 0;
      Word_Start      : Positive := 1;
      In_Word         : Boolean := False;
      Indent_Str      : constant String (1 .. Indent) := [others => ' '];
      Effective_Width : constant Positive := (if Width > Indent then Width - Indent else 1);
   begin
      if Is_Empty (Text) then
         return "";
      end if;

      for I in 1 .. Length (Text) loop
         if Element (Text, I) = ' ' or else Element (Text, I) = LF_CT then
            if In_Word then
               declare
                  Word : constant String := To_Latin_1 (Slice (Text, Word_Start, I - 1));
               begin
                  if Line_Length = 0 then
                     UB.Append (Result, Indent_Str);
                     UB.Append (Result, Word);
                     Line_Length := Word'Length;
                  elsif Line_Length + 1 + Word'Length <= Effective_Width then
                     UB.Append (Result, " ");
                     UB.Append (Result, Word);
                     Line_Length := Line_Length + 1 + Word'Length;
                  else
                     UB.Append (Result, String'(1 => LF));
                     UB.Append (Result, Indent_Str);
                     UB.Append (Result, Word);
                     Line_Length := Word'Length;
                  end if;
               end;
               In_Word := False;
            end if;
            if Element (Text, I) = LF_CT then
               UB.Append (Result, String'(1 => LF));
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
            Word : constant String := To_Latin_1 (Slice (Text, Word_Start, Length (Text)));
         begin
            if Line_Length = 0 then
               UB.Append (Result, Indent_Str);
               UB.Append (Result, Word);
            elsif Line_Length + 1 + Word'Length <= Effective_Width then
               UB.Append (Result, " ");
               UB.Append (Result, Word);
            else
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, Indent_Str);
               UB.Append (Result, Word);
            end if;
         end;
      end if;

      return UB.To_String (Result);
   end Wrap_Text;

   function Pad_Right (Text : String; Width : Positive) return String is
      Result : String (1 .. Width) := [others => ' '];
      Len    : constant Natural := Natural'Min (Text'Length, Width);
   begin
      if Len > 0 then
         Result (Result'First .. Result'First + Len - 1) := Text (Text'First .. Text'First + Len - 1);
      end if;
      return Result;
   end Pad_Right;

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
        (Format   => Format_Terminal,
         Width    => Aclida.Defaults.Resolved_Terminal_Width,
         Template => Default_Template);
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
      pragma SPARK_Mode (Off);  --  uses Ada.Strings.Unbounded indirectly

      The_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : UB.Unbounded_String := UB.Null_Unbounded_String;
      Name    : constant String_Type := To_String_Type (Cmd.Get_Name (The_Cmd));
      Desc    : constant String_Type := To_String_Type (Cmd.Get_Description (The_Cmd));
      Width   : constant Positive := Config.Width;
      Opt_W   : constant Positive := Aclida.Defaults.Config.Option_Width;
      Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;

   begin
      --  Markdown format: delegate to markdown-specific layout
      if Config.Format = Format_Markdown then
         --  Title heading
         UB.Append (Result, "# ");
         UB.Append (Result, To_Latin_1 (Name));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
         if Length (Desc) > 0 then
            UB.Append (Result, To_Latin_1 (Desc));
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 => LF));
         end if;
         if not Is_Empty (Help_Data.Extra_Desc) then
            UB.Append (Result, To_Latin_1 (Help_Data.Extra_Desc));
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 => LF));
         end if;
         if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
            UB.Append (Result, "## Options");
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 => LF));
            for I in 1 .. Cmd.Par.Option_Length (The_Cmd.Options) loop
               declare
                  O : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (The_Cmd.Options, I);
               begin
                  UB.Append (Result, "* `");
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
                  UB.Append (Result, "`");
                  if O.Requires_Value then
                     UB.Append (Result, " `<VALUE>`");
                  end if;
                  if Length (O.Description) > 0 then
                     UB.Append (Result, " - ");
                     UB.Append (Result, To_Latin_1 (O.Description));
                  end if;
                  UB.Append (Result, String'(1 => LF));
               end;
            end loop;
            UB.Append (Result, String'(1 => LF));
         end if;
         if Cmd.Has_Subcommands (The_Cmd) then
            UB.Append (Result, "## Commands");
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 => LF));
            for I in 1 .. Cmd.Subcommand_Count (The_Cmd) loop
               declare
                  Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, I);
                  Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
               begin
                  if not Cmd.Is_Hidden (Sub_Cmd) then
                     UB.Append (Result, "* `");
                     UB.Append (Result, Cmd.Get_Name (Sub_Cmd));
                     UB.Append (Result, "`");
                     declare
                        S : constant String_Type := To_String_Type (Cmd.Get_Description (Sub_Cmd));
                     begin
                        if Length (S) > 0 then
                           UB.Append (Result, " - ");
                           UB.Append (Result, To_Latin_1 (S));
                        end if;
                     end;
                     UB.Append (Result, String'(1 => LF));
                  end if;
               end;
            end loop;
            UB.Append (Result, String'(1 => LF));
         end if;
         declare
            Content : constant String_Type := To_String_Type (UB.To_String (Result));
         begin
            return (Content => Content, Length => Length (Content), Format => Config.Format);
         end;
      end if;

      --  NAME section (terminal / plain-text formats)
      UB.Append
        (Result,
         To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("NAME"), Caps)));
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "  ");
      UB.Append (Result, To_Latin_1 (Name));
      if Length (Desc) > 0 then
         UB.Append (Result, " - ");
         UB.Append (Result, To_Latin_1 (Desc));
      end if;
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  USAGE / SYNOPSIS section
      UB.Append
        (Result,
         To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("USAGE"), Caps)));
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, "  ");
      UB.Append (Result, To_Latin_1 (Name));
      if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
         UB.Append (Result, " [OPTIONS]");
      end if;
      if Cmd.Has_Subcommands (The_Cmd) then
         if Cmd.Is_Hybrid_Mode (The_Cmd) then
            UB.Append (Result, " [COMMAND | ARGS...]");
         else
            UB.Append (Result, " <COMMAND>");
         end if;
      elsif Cmd.Is_Direct_Mode (The_Cmd) then
         UB.Append (Result, " [ARGS...]");
      end if;
      UB.Append (Result, String'(1 => LF));
      UB.Append (Result, String'(1 => LF));

      --  DESCRIPTION section (extra description when present)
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
      if Cmd.Par.Option_Length (The_Cmd.Options) > 0 then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("OPTIONS"), Caps)));
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Par.Option_Length (The_Cmd.Options) loop
            declare
               O       : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (The_Cmd.Options, I);
               Opt_Str : UB.Unbounded_String := UB.Null_Unbounded_String;
               Col     : Natural := 2;
            begin
               UB.Append (Opt_Str, "  ");
               if O.Short_Name /= Character_Type'Val (0) then
                  UB.Append (Opt_Str, "-");
                  UB.Append (Opt_Str, String'(1 => Character'Val (Character_Type'Pos (O.Short_Name))));
                  Col := Col + 2;
                  if Length (O.Long_Name) > 0 then
                     UB.Append (Opt_Str, ", ");
                     Col := Col + 2;
                  end if;
               else
                  UB.Append (Opt_Str, "    ");
                  Col := Col + 4;
               end if;
               if Length (O.Long_Name) > 0 then
                  UB.Append (Opt_Str, "--");
                  UB.Append (Opt_Str, To_Latin_1 (O.Long_Name));
                  Col := Col + 2 + Length (O.Long_Name);
               end if;
               if O.Requires_Value then
                  UB.Append (Opt_Str, " <VALUE>");
                  Col := Col + 8;
               end if;
               if Col < Opt_W then
                  UB.Append (Opt_Str, String'(1 .. Opt_W - Col => ' '));
               else
                  UB.Append (Opt_Str, String'(1 => LF));
                  UB.Append (Opt_Str, String'(1 .. Opt_W => ' '));
               end if;
               UB.Append (Opt_Str, To_Latin_1 (O.Description));
               UB.Append (Result, UB.To_String (Opt_Str));
               UB.Append (Result, String'(1 => LF));
            end;
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      --  COMMANDS section
      if Cmd.Has_Subcommands (The_Cmd) then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Section_Header, To_String_Type ("COMMANDS"), Caps)));
         UB.Append (Result, String'(1 => LF));
         for I in 1 .. Cmd.Subcommand_Count (The_Cmd) loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Cmd, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               if not Cmd.Is_Hidden (Sub_Cmd) then
                  declare
                     Sub_Name : constant String_Type := To_String_Type (Cmd.Get_Name (Sub_Cmd));
                     Sub_Desc : constant String_Type := To_String_Type (Cmd.Get_Description (Sub_Cmd));
                  begin
                     UB.Append (Result, "  ");
                     UB.Append (Result, To_Latin_1 (Sub_Name));
                     if Length (Sub_Name) + 2 < Opt_W then
                        UB.Append (Result, String'(1 .. Opt_W - 2 - Length (Sub_Name) => ' '));
                     else
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 .. Opt_W => ' '));
                     end if;
                     UB.Append (Result, To_Latin_1 (Sub_Desc));
                     if Cmd.Is_Deprecated (Sub_Cmd) then
                        declare
                           Depr_Msg : constant String_Type := To_String_Type (Cmd.Get_Deprecation_Message (Sub_Cmd));
                           Label    : constant String_Type := Aclida.Defaults.Config.Deprecated_Label.all;
                           Inner    : constant String_Type :=
                             (if Length (Depr_Msg) > 0
                              then Label & To_String_Type (": ") & Depr_Msg
                              else Label);
                        begin
                           UB.Append
                             (Result,
                              "  ("
                              & To_Latin_1
                                  (Aclida.Style.Render
                                     (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps))
                              & ")");
                        end;
                     end if;
                     UB.Append (Result, String'(1 => LF));
                  end;
               end if;
            end;
         end loop;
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
               UB.Append (Result, To_Latin_1 (Ex.Description));
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, "    $ ");
               UB.Append (Result, To_Latin_1 (Ex.Command));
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
            UB.Append (Result, To_Latin_1 (Cmd.Alias_Vectors.Element (Help_Data.See_Also, I)));
         end loop;
         UB.Append (Result, String'(1 => LF));
      end if;

      declare
         Content : constant String_Type := To_String_Type (UB.To_String (Result));
      begin
         return (Content => Content, Length => Length (Content), Format => Config.Format);
      end;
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
   function Get_Arity_Description (Arity : Ari.Arity) return String is
      pragma SPARK_Mode (Off);
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      case Arity.Kind is
         when Ari.Zero_Or_One  =>
            return "(optional)";

         when Ari.Zero_Or_More =>
            return "(optional, multiple values)";

         when Ari.One_Or_More  =>
            return "(required, 1 or more values)";

         when Ari.Exactly_N    =>
            if Arity.Exact_Count = 1 then
               return
                 To_Latin_1
                   (Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Required_Marker, To_String_Type ("(required)"), Caps));
            else
               return "(required, exactly" & Natural'Image (Arity.Exact_Count) & " values)";
            end if;

         when Ari.At_Least_N   =>
            if Arity.Min_Count = 1 then
               return "(required, 1 or more values)";
            else
               return "(required, at least" & Natural'Image (Arity.Min_Count) & " values)";
            end if;

         when Ari.At_Most_N    =>
            if Arity.Max_Count = 0 then
               return "";
            elsif Arity.Max_Count = 1 then
               return "(optional)";
            else
               return "(optional, up to" & Natural'Image (Arity.Max_Count) & " values)";
            end if;

         when Ari.Range_N_M    =>
            if Arity.Range_Min = 0 and then Arity.Range_Max = 1 then
               return "(optional)";
            elsif Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return
                 To_Latin_1
                   (Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Required_Marker, To_String_Type ("(required)"), Caps));
            else
               return
                 "(required," & Natural'Image (Arity.Range_Min) & " to" & Natural'Image (Arity.Range_Max) & " values)";
            end if;
      end case;
   end Get_Arity_Description;

   ---------------------------------------------------------------------------
   --  Polymorphic Argument Formatting (stubs — used by Generate_Help_Internal
   --  which is deleted in Slice 5; retained for backward compatibility)
   ---------------------------------------------------------------------------

   function Get_Env_Modifier_Text (Arg : Args.Argument_Access) return String is
      Result    : UB.Unbounded_String := UB.Null_Unbounded_String;
      Has_Entry : Boolean := False;

      procedure Append_Modifier (Item : String) is
      begin
         if Has_Entry then
            UB.Append (Result, ", ");
         end if;
         UB.Append (Result, Item);
         Has_Entry := True;
      end Append_Modifier;
   begin
      if Args.Is_Sensitive (Arg) then
         Append_Modifier ("sensitive");
      end if;
      if Args.Has_Allow_Empty_Env (Arg) then
         Append_Modifier ("empty value accepted");
      end if;
      return UB.To_String (Result);
   end Get_Env_Modifier_Text;

   procedure Append_Env_Annotation (Result : in out UB.Unbounded_String; Arg : Args.Argument_Access) is
      pragma SPARK_Mode (Off);
      Env_Name  : constant String_Type := Args.Get_Env_Name (Arg);
      Env_N     : constant String := To_Latin_1 (Env_Name);
      Modifiers : constant String := Get_Env_Modifier_Text (Arg);
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if Env_N'Length > 0 then
         declare
            Ann_Text : constant String_Type :=
              To_String_Type ("[env: " & Env_N & (if Modifiers'Length > 0 then ", " & Modifiers else "") & "]");
         begin
            UB.Append
              (Result,
               " " & To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Env_Annotation, Ann_Text, Caps)));
         end;
      end if;
   end Append_Env_Annotation;

   function Format_Argument
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String
   is
      pragma SPARK_Mode (Off);
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Name        : constant String := To_Latin_1 (Args.Get_Name (Arg));
      Desc        : constant String := To_Latin_1 (Args.Get_Description (Arg));
      Allowed     : constant String := To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val : constant String := To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity       : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc  : constant String := Get_Arity_Description (Arity);
   begin
      UB.Append (Result, "  <");
      UB.Append
        (Result,
         To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Argument_Name, To_String_Type (Name), Caps)));
      UB.Append (Result, ">");
      declare
         Name_Text : constant String := UB.To_String (Result);
      begin
         if Name_Text'Length < Opt_Width then
            Result := UB.To_Unbounded_String (Pad_Right (Name_Text, Opt_Width));
         else
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;
      UB.Append (Result, Desc);
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Arg));
            Label    : constant String := To_Latin_1 (Aclida.Defaults.Config.Deprecated_Label.all);
            Inner    : constant String_Type :=
              To_String_Type (if Depr_Msg'Length > 0 then Label & ": " & Depr_Msg else Label);
         begin
            UB.Append
              (Result,
               " ("
               & To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps))
               & ")");
         end;
      end if;
      if Arity_Desc'Length > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Arity_Desc);
      end if;
      if Default_Val'Length > 0 then
         UB.Append
           (Result,
            " "
            & To_Latin_1
                (Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Default_Annotation,
                    To_String_Type ("[default: " & Default_Val & "]"),
                    Caps)));
      end if;
      UB.Append (Result, String'(1 => LF));
      if Allowed'Length > 0 then
         UB.Append (Result, String'(1 .. Opt_Width => ' '));
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Allowed_Annotation, To_String_Type ("Allowed: " & Allowed), Caps)));
         UB.Append (Result, String'(1 => LF));
      end if;
      return UB.To_String (Result);
   end Format_Argument;

   function Format_Option_Or_Flag
     (Arg : Args.Argument_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String
   is
      pragma SPARK_Mode (Off);
      Caps         : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result       : UB.Unbounded_String := UB.Null_Unbounded_String;
      Short        : constant Character :=
        Character'Val (Character_Type'Pos (Args.Get_Short_Name (Arg)));
      Long         : constant String := To_Latin_1 (Args.Get_Long_Name (Arg));
      Desc         : constant String := To_Latin_1 (Args.Get_Description (Arg));
      Is_Flg       : constant Boolean := Args.Is_Flag (Arg);
      Allowed      : constant String := To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val  : constant String := To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity        : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc   : constant String := Get_Arity_Description (Arity);
      No_Negation  : constant Boolean := (if Is_Flg then Args.Has_Negation_Suppressed (Arg) else True);
      Hide_Default : constant Boolean := (if Is_Flg then Args.Has_Default_Value_Hidden (Arg) else False);
   begin
      declare
         Name_Buf  : UB.Unbounded_String := UB.Null_Unbounded_String;
         Short_Pad : constant Natural     := (if Short = ASCII.NUL then 4 else 0);
         Value_Len : constant Natural     := (if not Is_Flg then 8 else 0);
      begin
         if Short /= ASCII.NUL then
            UB.Append (Name_Buf, "-");
            UB.Append (Name_Buf, String'(1 => Short));
            if Long'Length > 0 then
               UB.Append (Name_Buf, ", ");
            end if;
         end if;
         if Long'Length > 0 then
            if Is_Flg and then not No_Negation then
               UB.Append (Name_Buf, "--[no-]");
            else
               UB.Append (Name_Buf, "--");
            end if;
            UB.Append (Name_Buf, Long);
         end if;
         UB.Append (Result, "  ");
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Literal, To_String_Type (UB.To_String (Name_Buf)), Caps)));
         if Short = ASCII.NUL then
            UB.Append (Result, "    ");
         end if;
         if not Is_Flg then
            UB.Append (Result, " ");
            UB.Append
              (Result,
               To_Latin_1
                 (Aclida.Style.Render
                    (Aclida.Defaults.Help_Styles.Placeholder, To_String_Type ("<VALUE>"), Caps)));
         end if;
         declare
            Unstyled_Len : constant Natural := 2 + UB.Length (Name_Buf) + Short_Pad + Value_Len;
         begin
            if Unstyled_Len < Opt_Width then
               UB.Append (Result, String'(1 .. Opt_Width - Unstyled_Len => ' '));
            else
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 .. Opt_Width => ' '));
            end if;
         end;
      end;
      UB.Append (Result, Desc);
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Arg));
            Label    : constant String := To_Latin_1 (Aclida.Defaults.Config.Deprecated_Label.all);
            Inner    : constant String_Type :=
              To_String_Type (if Depr_Msg'Length > 0 then Label & ": " & Depr_Msg else Label);
         begin
            UB.Append
              (Result,
               " ("
               & To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps))
               & ")");
         end;
      end if;
      if not Is_Flg and then Arity_Desc'Length > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Arity_Desc);
      end if;
      if Default_Val'Length > 0 and then not Hide_Default then
         UB.Append
           (Result,
            " "
            & To_Latin_1
                (Aclida.Style.Render
                   (Aclida.Defaults.Help_Styles.Default_Annotation,
                    To_String_Type ("[default: " & Default_Val & "]"),
                    Caps)));
      end if;
      --  @relation(FUNC-SHELL-002-E)
      Append_Env_Annotation (Result, Arg);
      UB.Append (Result, String'(1 => LF));
      if Allowed'Length > 0 then
         UB.Append (Result, String'(1 .. Opt_Width => ' '));
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Allowed_Annotation, To_String_Type ("Allowed: " & Allowed), Caps)));
         UB.Append (Result, String'(1 => LF));
      end if;
      return UB.To_String (Result);
   end Format_Option_Or_Flag;

   function Format_Flag
     (Flag_Arg : Args.Flag_Access; Opt_Width : Natural := Aclida.Defaults.Config.Option_Width) return String
   is
      pragma SPARK_Mode (Off);
      Caps         : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result       : UB.Unbounded_String := UB.Null_Unbounded_String;
      Short        : constant Character :=
        Character'Val (Character_Type'Pos (Args.Get_Short_Name (Flag_Arg)));
      Long         : constant String := To_Latin_1 (Args.Get_Long_Name (Flag_Arg));
      Desc         : constant String := To_Latin_1 (Args.Get_Description (Args.Argument_Access (Flag_Arg)));
      Default_Val  : constant Boolean := Args.Get_Default_Value (Flag_Arg);
      No_Negation  : constant Boolean := Args.Has_Negation_Suppressed (Flag_Arg);
      Hide_Default : constant Boolean := Args.Has_Default_Value_Hidden (Flag_Arg);
   begin
      declare
         Name_Buf  : UB.Unbounded_String := UB.Null_Unbounded_String;
         Short_Pad : constant Natural     := (if Short = ASCII.NUL then 4 else 0);
      begin
         if Short /= ASCII.NUL then
            UB.Append (Name_Buf, "-");
            UB.Append (Name_Buf, String'(1 => Short));
            if Long'Length > 0 then
               UB.Append (Name_Buf, ", ");
            end if;
         end if;
         if Long'Length > 0 then
            if not No_Negation then
               UB.Append (Name_Buf, "--[no-]");
            else
               UB.Append (Name_Buf, "--");
            end if;
            UB.Append (Name_Buf, Long);
         end if;
         UB.Append (Result, "  ");
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Literal, To_String_Type (UB.To_String (Name_Buf)), Caps)));
         if Short = ASCII.NUL then
            UB.Append (Result, "    ");
         end if;
         declare
            Unstyled_Len : constant Natural := 2 + UB.Length (Name_Buf) + Short_Pad;
         begin
            if Unstyled_Len < Opt_Width then
               UB.Append (Result, String'(1 .. Opt_Width - Unstyled_Len => ' '));
            else
               UB.Append (Result, String'(1 => LF));
               UB.Append (Result, String'(1 .. Opt_Width => ' '));
            end if;
         end;
      end;
      UB.Append (Result, Desc);
      if Args.Is_Deprecated (Args.Argument_Access (Flag_Arg)) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Args.Argument_Access (Flag_Arg)));
            Label    : constant String := To_Latin_1 (Aclida.Defaults.Config.Deprecated_Label.all);
            Inner    : constant String_Type :=
              To_String_Type (if Depr_Msg'Length > 0 then Label & ": " & Depr_Msg else Label);
         begin
            UB.Append
              (Result,
               " ("
               & To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Deprecated_Annotation, Inner, Caps))
               & ")");
         end;
      end if;
      if not Hide_Default then
         if Default_Val then
            UB.Append
              (Result,
               " "
               & To_Latin_1
                   (Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Default_Annotation, To_String_Type ("[default: enabled]"), Caps)));
         else
            UB.Append
              (Result,
               " "
               & To_Latin_1
                   (Aclida.Style.Render
                      (Aclida.Defaults.Help_Styles.Default_Annotation, To_String_Type ("[default: disabled]"), Caps)));
         end if;
      end if;
      UB.Append (Result, String'(1 => LF));
      return UB.To_String (Result);
   end Format_Flag;

end Aclida.CLI.Help;
