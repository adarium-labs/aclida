-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Auto-generated Help Text System (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;
with Aclida.String_Types;

package body Aclida.CLI.Help with SPARK_Mode is

   use Ada.Strings.Unbounded;

   package ST renames Aclida.String_Types;
   use type Cmd.Command_Id_Extended;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   ---------------------------------------------------------------------------
   --  Example Entry Creation
   ---------------------------------------------------------------------------

   function Make_Example
     (Description : String;
      Command     : String) return Example_Entry is
   begin
      return (Description => Ops.To_Unbounded_String (Description),
              Command     => Ops.To_Unbounded_String (Command));
   end Make_Example;

   ---------------------------------------------------------------------------
   --  Template Creation
   ---------------------------------------------------------------------------

   function Default_Template return Help_Template is
      Result : Help_Template;
   begin
      --  Default section order
      Result.Section_Order := Section_Vectors.Empty_Vector (Max_Sections);
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Name, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Synopsis, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Description, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Usage, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Arguments, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Options, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Subcommands, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_Examples, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));
      Section_Vectors.Append (Result.Section_Order,
        (Kind => Section_See_Also, Title => Ops.Null_Unbounded_String,
         Content => Ops.Null_Unbounded_String, Visible => True));

      --  Display settings
      Result.Show_Name        := True;
      Result.Show_Synopsis    := True;
      Result.Show_Usage       := True;
      Result.Show_Description := True;
      Result.Show_Arguments   := True;
      Result.Show_Options     := True;
      Result.Show_Subcommands := True;
      Result.Show_Examples    := True;
      Result.Show_See_Also    := True;

      --  Formatting settings
      Result.Terminal_Width := Default_Terminal_Width;
      Result.Indent         := Default_Indent;
      Result.Option_Width   := Default_Option_Width;
      Result.Use_Colors     := False;

      return Result;
   end Default_Template;

   function Minimal_Template return Help_Template is
      Result : Help_Template := Default_Template;
   begin
      Result.Show_Synopsis    := False;
      Result.Show_Description := False;
      Result.Show_Arguments   := False;
      Result.Show_Subcommands := False;
      Result.Show_Examples    := False;
      Result.Show_See_Also    := False;
      return Result;
   end Minimal_Template;

   ---------------------------------------------------------------------------
   --  Configuration Creation
   ---------------------------------------------------------------------------

   function Default_Config return Help_Config is
   begin
      return (Format   => Format_Terminal,
              Template => Default_Template);
   end Default_Config;

   function Make_Config
     (Format : Help_Format;
      Width  : Positive := Default_Terminal_Width) return Help_Config
   is
      Template : Help_Template := Default_Template;
   begin
      Template.Terminal_Width := Width;
      if Format = Format_Terminal_Color then
         Template.Use_Colors := True;
      end if;
      return (Format => Format, Template => Template);
   end Make_Config;

   ---------------------------------------------------------------------------
   --  Help Text Operations
   ---------------------------------------------------------------------------

   function Empty_Help return Help_Text is
   begin
      return (Content => Ops.Null_Unbounded_String,
              Length  => 0,
              Format  => Format_Terminal);
   end Empty_Help;

   ---------------------------------------------------------------------------
   --  Command Help Data Operations
   ---------------------------------------------------------------------------

   function Empty_Help_Data return Command_Help_Data is
   begin
      return (Examples   => Example_Vectors.Empty_Vector (Max_Examples),
              See_Also   => Cmd.Alias_Vectors.Empty_Vector (Cmd.Max_Aliases),
              Extra_Desc => Ops.Null_Unbounded_String);
   end Empty_Help_Data;

   procedure Add_Example
     (Data        : in out Command_Help_Data;
      Description : String;
      Command     : String) is
   begin
      Example_Vectors.Append (Data.Examples, Make_Example (Description, Command));
   end Add_Example;

   procedure Add_See_Also
     (Data : in out Command_Help_Data;
      Name : String) is
   begin
      Cmd.Alias_Vectors.Append (Data.See_Also, Ops.To_Unbounded_String (Name));
   end Add_See_Also;

   procedure Set_Extra_Description
     (Data : in out Command_Help_Data;
      Desc : String) is
   begin
      Data.Extra_Desc := Ops.To_Unbounded_String (Desc);
   end Set_Extra_Description;

   ---------------------------------------------------------------------------
   --  Internal Formatting Helpers
   ---------------------------------------------------------------------------

   function Wrap_Text
     (Text   : String;
      Width  : Positive;
      Indent : Natural := 0) return String
   is
      Result       : Unbounded_String := Null_Unbounded_String;
      Line_Length  : Natural := 0;
      Word_Start   : Positive := Text'First;
      In_Word      : Boolean := False;
      Indent_Str   : constant String (1 .. Indent) := [others => ' '];
      Effective_Width : constant Positive :=
        (if Width > Indent then Width - Indent else 1);
   begin
      if Text'Length = 0 then
         return "";
      end if;

      for I in Text'Range loop
         if Text (I) = ' ' or else Text (I) = LF then
            if In_Word then
               --  End of word
               declare
                  Word : constant String := Text (Word_Start .. I - 1);
               begin
                  if Line_Length = 0 then
                     --  First word on line
                     Append (Result, Indent_Str);
                     Append (Result, Word);
                     Line_Length := Word'Length;
                  elsif Line_Length + 1 + Word'Length <= Effective_Width then
                     --  Word fits on current line
                     Append (Result, " ");
                     Append (Result, Word);
                     Line_Length := Line_Length + 1 + Word'Length;
                  else
                     --  Start new line
                     Append (Result, String'(1 => LF));
                     Append (Result, Indent_Str);
                     Append (Result, Word);
                     Line_Length := Word'Length;
                  end if;
               end;
               In_Word := False;
            end if;
            if Text (I) = LF then
               --  Explicit line break
               Append (Result, String'(1 => LF));
               Line_Length := 0;
            end if;
         else
            if not In_Word then
               Word_Start := I;
               In_Word := True;
            end if;
         end if;
      end loop;

      --  Handle final word
      if In_Word then
         declare
            Word : constant String := Text (Word_Start .. Text'Last);
         begin
            if Line_Length = 0 then
               Append (Result, Indent_Str);
               Append (Result, Word);
            elsif Line_Length + 1 + Word'Length <= Effective_Width then
               Append (Result, " ");
               Append (Result, Word);
            else
               Append (Result, String'(1 => LF));
               Append (Result, Indent_Str);
               Append (Result, Word);
            end if;
         end;
      end if;

      return To_String (Result);
   end Wrap_Text;

   function Pad_Right
     (Text  : String;
      Width : Positive) return String
   is
      Result : String (1 .. Width) := [others => ' '];
      Len    : constant Natural := Natural'Min (Text'Length, Width);
   begin
      Result (1 .. Len) := Text (Text'First .. Text'First + Len - 1);
      return Result;
   end Pad_Right;

   ---------------------------------------------------------------------------
   --  Polymorphic Argument Formatting
   ---------------------------------------------------------------------------

   function Get_Arity_Description (Arity : Ari.Arity) return String is
   begin
      case Arity.Kind is
         when Ari.Zero_Or_One =>
            return "(optional)";

         when Ari.Zero_Or_More =>
            return "(optional, multiple values)";

         when Ari.One_Or_More =>
            return "(required, 1 or more values)";

         when Ari.Exactly_N =>
            if Arity.Exact_Count = 1 then
               return "(required)";
            else
               return "(required, exactly" & Natural'Image (Arity.Exact_Count)
                      & " values)";
            end if;

         when Ari.At_Least_N =>
            if Arity.Min_Count = 1 then
               return "(required, 1 or more values)";
            else
               return "(required, at least" & Natural'Image (Arity.Min_Count)
                      & " values)";
            end if;

         when Ari.At_Most_N =>
            if Arity.Max_Count = 0 then
               return "";  --  Flag, no arity display needed
            elsif Arity.Max_Count = 1 then
               return "(optional)";
            else
               return "(optional, up to" & Natural'Image (Arity.Max_Count)
                      & " values)";
            end if;

         when Ari.Range_N_M =>
            if Arity.Range_Min = 0 and then Arity.Range_Max = 1 then
               return "(optional)";
            elsif Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return "(required)";
            else
               return "(required," & Natural'Image (Arity.Range_Min)
                      & " to" & Natural'Image (Arity.Range_Max) & " values)";
            end if;
      end case;
   end Get_Arity_Description;

   function Format_Argument
     (Arg       : Args.Argument_Access;
      Opt_Width : Natural := Default_Option_Width) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      Name   : constant String := ST.To_Latin_1 (Args.Get_Name (Arg));
      Desc   : constant String := ST.To_Latin_1 (Args.Get_Description (Arg));
      Allowed : constant String :=
        ST.To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val : constant String :=
        ST.To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity  : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc : constant String := Get_Arity_Description (Arity);
   begin
      --  Build name column
      Append (Result, "  <");
      Append (Result, Name);
      Append (Result, ">");

      --  Pad and add description
      declare
         Name_Text : constant String := To_String (Result);
      begin
         if Name_Text'Length < Opt_Width then
            Result := To_Unbounded_String (Pad_Right (Name_Text, Opt_Width));
         else
            Append (Result, String'(1 => LF));
            Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;

      --  Add description
      Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String :=
              ST.To_Latin_1 (Args.Get_Deprecation_Message (Arg));
         begin
            if Depr_Msg'Length > 0 then
               Append (Result, " (DEPRECATED: ");
               Append (Result, Depr_Msg);
               Append (Result, ")");
            else
               Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add arity description
      if Arity_Desc'Length > 0 then
         Append (Result, " ");
         Append (Result, Arity_Desc);
      end if;

      --  Add default value
      if Default_Val'Length > 0 then
         Append (Result, " [default: ");
         Append (Result, Default_Val);
         Append (Result, "]");
      end if;

      Append (Result, String'(1 => LF));

      --  Add allowed values on separate line when present
      if Allowed'Length > 0 then
         Append (Result, String'(1 .. Opt_Width => ' '));
         Append (Result, "Allowed: ");
         Append (Result, Allowed);
         Append (Result, String'(1 => LF));
      end if;

      return To_String (Result);
   end Format_Argument;

   function Format_Option_Or_Flag
     (Arg       : Args.Argument_Access;
      Opt_Width : Natural := Default_Option_Width) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      Short  : constant Character := Args.Get_Short_Name (Arg);
      Long   : constant String := ST.To_Latin_1 (Args.Get_Long_Name (Arg));
      Desc   : constant String := ST.To_Latin_1 (Args.Get_Description (Arg));
      Is_Flg : constant Boolean := Args.Is_Flag (Arg);
      Allowed : constant String :=
        ST.To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val : constant String :=
        ST.To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity  : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc : constant String := Get_Arity_Description (Arity);

      --  Check negation suppression for flags
      No_Negation : constant Boolean :=
        (if Is_Flg then Args.Has_Negation_Suppressed (Arg) else True);
      Hide_Default : constant Boolean :=
        (if Is_Flg then Args.Has_Default_Value_Hidden (Arg) else False);
   begin
      --  Build option string: -s, --long or --[no-]long for negatable flags
      Append (Result, "  ");
      if Short /= Character'Val (0) then
         Append (Result, "-");
         Append (Result, String'(1 => Short));
         if Long'Length > 0 then
            Append (Result, ", ");
         end if;
      else
         Append (Result, "    ");
      end if;

      if Long'Length > 0 then
         if Is_Flg and then not No_Negation then
            --  Negatable flag: --[no-]verbose
            Append (Result, "--[no-]");
         else
            Append (Result, "--");
         end if;
         Append (Result, Long);
      end if;

      --  Add value placeholder if not a flag
      if not Is_Flg then
         Append (Result, " <VALUE>");
      end if;

      --  Pad and add description
      declare
         Opt_Text : constant String := To_String (Result);
      begin
         if Opt_Text'Length < Opt_Width then
            Result := To_Unbounded_String (Pad_Right (Opt_Text, Opt_Width));
         else
            Append (Result, String'(1 => LF));
            Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;

      --  Add description
      Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String :=
              ST.To_Latin_1 (Args.Get_Deprecation_Message (Arg));
         begin
            if Depr_Msg'Length > 0 then
               Append (Result, " (DEPRECATED: ");
               Append (Result, Depr_Msg);
               Append (Result, ")");
            else
               Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add arity description (not for flags)
      if not Is_Flg and then Arity_Desc'Length > 0 then
         Append (Result, " ");
         Append (Result, Arity_Desc);
      end if;

      --  Add default value (unless hidden for flags)
      if Default_Val'Length > 0 and then not Hide_Default then
         Append (Result, " [default: ");
         Append (Result, Default_Val);
         Append (Result, "]");
      end if;

      Append (Result, String'(1 => LF));

      --  Add allowed values on separate line (for options only)
      if Allowed'Length > 0 then
         Append (Result, String'(1 .. Opt_Width => ' '));
         Append (Result, "Allowed: ");
         Append (Result, Allowed);
         Append (Result, String'(1 => LF));
      end if;

      return To_String (Result);
   end Format_Option_Or_Flag;

   function Format_Flag
     (Flag_Arg  : Args.Flag_Access;
      Opt_Width : Natural := Default_Option_Width) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      Short  : constant Character := Args.Get_Short_Name (Flag_Arg);
      Long   : constant String := ST.To_Latin_1 (Args.Get_Long_Name (Flag_Arg));
      Desc   : constant String := ST.To_Latin_1 (Args.Get_Description
        (Args.Argument_Access (Flag_Arg)));
      Default_Val : constant Boolean := Args.Get_Default_Value (Flag_Arg);

      --  Check display control fields
      No_Negation : constant Boolean :=
        Args.Has_Negation_Suppressed (Flag_Arg);
      Hide_Default : constant Boolean :=
        Args.Has_Default_Value_Hidden (Flag_Arg);
   begin
      --  Build flag string: -s, --long or --[no-]long for negatable flags
      Append (Result, "  ");
      if Short /= Character'Val (0) then
         Append (Result, "-");
         Append (Result, String'(1 => Short));
         if Long'Length > 0 then
            Append (Result, ", ");
         end if;
      else
         Append (Result, "    ");
      end if;

      if Long'Length > 0 then
         if not No_Negation then
            --  Negatable flag: --[no-]verbose
            Append (Result, "--[no-]");
         else
            Append (Result, "--");
         end if;
         Append (Result, Long);
      end if;

      --  Pad and add description
      declare
         Opt_Text : constant String := To_String (Result);
      begin
         if Opt_Text'Length < Opt_Width then
            Result := To_Unbounded_String (Pad_Right (Opt_Text, Opt_Width));
         else
            Append (Result, String'(1 => LF));
            Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;

      --  Add description
      Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Args.Argument_Access (Flag_Arg)) then
         declare
            Depr_Msg : constant String :=
              ST.To_Latin_1 (Args.Get_Deprecation_Message
                (Args.Argument_Access (Flag_Arg)));
         begin
            if Depr_Msg'Length > 0 then
               Append (Result, " (DEPRECATED: ");
               Append (Result, Depr_Msg);
               Append (Result, ")");
            else
               Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add default value (unless hidden)
      if not Hide_Default then
         if Default_Val then
            Append (Result, " [default: enabled]");
         else
            Append (Result, " [default: disabled]");
         end if;
      end if;

      Append (Result, String'(1 => LF));
      return To_String (Result);
   end Format_Flag;

   ---------------------------------------------------------------------------
   --  Section Extraction
   ---------------------------------------------------------------------------

   function Build_Synopsis
     (Registry : Cmd.Command_Registry;
      Cmd_Id   : Cmd.Command_Id) return String
   is
      C        : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result   : Unbounded_String := Null_Unbounded_String;
   begin
      --  Command name
      Append (Result, Cmd.Get_Name (C));

      --  Show [OPTIONS] if command has options
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, " [OPTIONS]");
      end if;

      --  Show [COMMAND] if has subcommands
      if Cmd.Has_Subcommands (C) then
         Append (Result, " [COMMAND]");
      end if;

      --  Show [ARGS] for hybrid/direct mode
      if Cmd.Is_Hybrid_Mode (C) or else Cmd.Is_Direct_Mode (C) then
         Append (Result, " [ARGS]");
      end if;

      return To_String (Result);
   end Build_Synopsis;

   function Build_Usage
     (Registry : Cmd.Command_Registry;
      Cmd_Id   : Cmd.Command_Id) return String
   is
      C        : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result   : Unbounded_String := Null_Unbounded_String;
      Path     : Unbounded_String := Null_Unbounded_String;
      Current  : Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd_Id);
   begin
      --  Build command path from root
      while Current /= Cmd.No_Command loop
         declare
            Curr_Cmd : constant Cmd.Command := Cmd.Get_Command
              (Registry, Cmd.Command_Id (Current));
         begin
            if Length (Path) = 0 then
               Path := To_Unbounded_String (Cmd.Get_Name (Curr_Cmd));
            else
               Path := To_Unbounded_String
                 (Cmd.Get_Name (Curr_Cmd) & " " & To_String (Path));
            end if;
            Current := Cmd.Get_Parent (Curr_Cmd);
         end;
      end loop;

      Append (Result, "Usage: ");
      Append (Result, To_String (Path));

      --  Options placeholder
      if Cmd.Par.Option_Length (C.Options) > 0 then
         Append (Result, " [OPTIONS]");
      end if;

      --  Subcommands or arguments
      if Cmd.Has_Subcommands (C) then
         if Cmd.Is_Hybrid_Mode (C) then
            Append (Result, " [COMMAND | ARGS...]");
         else
            Append (Result, " <COMMAND>");
         end if;
      elsif Cmd.Is_Direct_Mode (C) then
         Append (Result, " [ARGS...]");
      end if;

      --  Add variadic separator hint when command accepts values
      if Cmd.Par.Option_Length (C.Options) > 0
         or else Cmd.Is_Direct_Mode (C)
         or else Cmd.Is_Hybrid_Mode (C)
      then
         Append (Result, String'(1 => LF));
         Append (Result, String'(1 => LF));
         Append (Result, "  Use ++ to terminate variadic values for arguments ");
         Append (Result, "or options.");
         Append (Result, String'(1 => LF));
         Append (Result, "  Example: command --files a.txt b.txt ++ --output out.txt");
      end if;

      return To_String (Result);
   end Build_Usage;

   function Build_Options_Section
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive;
      Opt_Width : Natural) return String
   is
      pragma Unreferenced (Width);
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : Unbounded_String := Null_Unbounded_String;
      Options : constant Cmd.Par.Option_Vector := C.Options;
      Opt_Col : constant Natural :=
        (if Opt_Width > 0 then Opt_Width else Default_Option_Width);
   begin
      for I in 1 .. Cmd.Par.Option_Length (Options) loop
         declare
            O : constant Cmd.Par.Option_Def :=
              Cmd.Par.Option_Vectors.Element (Options, I);
            Opt_Str : Unbounded_String := Null_Unbounded_String;
         begin
            --  Build option string: -s, --long
            Append (Opt_Str, "  ");
            if O.Short_Name /= ASCII.NUL then
               Append (Opt_Str, "-");
               Append (Opt_Str, String'(1 => O.Short_Name));
               if Length (O.Long_Name) > 0 then
                  Append (Opt_Str, ", ");
               end if;
            else
               Append (Opt_Str, "    ");
            end if;

            if Length (O.Long_Name) > 0 then
               Append (Opt_Str, "--");
               Append (Opt_Str, To_String (O.Long_Name));
            end if;

            --  Add value placeholder if not a flag
            if O.Requires_Value then
               Append (Opt_Str, " <VALUE>");
            end if;

            --  Pad and add description
            declare
               Opt_Text : constant String := To_String (Opt_Str);
               Desc     : constant String := To_String (O.Description);
            begin
               if Opt_Text'Length < Opt_Col then
                  Append (Result, Pad_Right (Opt_Text, Opt_Col));
               else
                  Append (Result, Opt_Text);
                  Append (Result, String'(1 => LF));
                  Append (Result, String'(1 .. Opt_Col => ' '));
               end if;
               Append (Result, Desc);
               Append (Result, String'(1 => LF));
            end;
         end;
      end loop;

      return To_String (Result);
   end Build_Options_Section;

   function Build_Subcommands_Section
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
            Is_Depr : constant Boolean := Cmd.Is_Deprecated (Sub_Cmd);
            Depr_Msg : constant String :=
              (if Is_Depr then Cmd.Get_Deprecation_Message (Sub_Cmd) else "");
         begin
            Append (Result, "  ");
            if Name'Length + 2 < Col_W then
               Append (Result, Pad_Right (Name, Col_W - 2));
            else
               Append (Result, Name);
               Append (Result, String'(1 => LF));
               Append (Result, String'(1 .. Col_W => ' '));
            end if;
            Append (Result, Desc);

            --  Add deprecation marker for commands
            if Is_Depr then
               if Depr_Msg'Length > 0 then
                  Append (Result, " (DEPRECATED: ");
                  Append (Result, Depr_Msg);
                  Append (Result, ")");
               else
                  Append (Result, " (DEPRECATED)");
               end if;
            end if;

            Append (Result, String'(1 => LF));
         end;
      end loop;

      return To_String (Result);
   end Build_Subcommands_Section;

   function Build_Examples_Section
     (Help_Data : Command_Help_Data) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      for I in 1 .. Example_Count (Help_Data.Examples) loop
         declare
            Ex : constant Example_Entry :=
              Example_Vectors.Element (Help_Data.Examples, I);
         begin
            --  Description
            Append (Result, "  ");
            Append (Result, To_String (Ex.Description));
            Append (Result, String'(1 => LF));
            --  Command
            Append (Result, "    $ ");
            Append (Result, To_String (Ex.Command));
            Append (Result, String'(1 => LF));
            Append (Result, String'(1 => LF));
         end;
      end loop;

      return To_String (Result);
   end Build_Examples_Section;

   function Build_See_Also_Section
     (Help_Data : Command_Help_Data) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      Count  : constant Natural :=
        Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also));
   begin
      Append (Result, "  ");
      for I in 1 .. Count loop
         declare
            Name : constant Ops.Unbounded_String :=
              Cmd.Alias_Vectors.Element (Help_Data.See_Also, I);
         begin
            if I > 1 then
               Append (Result, ", ");
            end if;
            Append (Result, To_String (Name));
         end;
      end loop;
      Append (Result, String'(1 => LF));

      return To_String (Result);
   end Build_See_Also_Section;

   function Extract_Section
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Kind      : Section_Kind;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Section
   is
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : Help_Section;
      Content : Unbounded_String := Null_Unbounded_String;
      Visible : Boolean := True;
   begin
      Result.Kind := Kind;
      Result.Title := Ops.Null_Unbounded_String;

      case Kind is
         when Section_Name =>
            Append (Content, Cmd.Get_Name (C));

         when Section_Synopsis =>
            Append (Content, Build_Synopsis (Registry, Cmd_Id));

         when Section_Usage =>
            Append (Content, Build_Usage (Registry, Cmd_Id));

         when Section_Description =>
            declare
               Desc : constant String := Cmd.Get_Description (C);
               Extra : constant String := Ops.To_String (Help_Data.Extra_Desc);
            begin
               if Desc'Length > 0 then
                  Append (Content, Desc);
                  if Extra'Length > 0 then
                     Append (Content, String'(1 => LF));
                     Append (Content, String'(1 => LF));
                  end if;
               end if;
               if Extra'Length > 0 then
                  Append (Content, Extra);
               end if;
               Visible := Desc'Length > 0 or else Extra'Length > 0;
            end;

         when Section_Arguments =>
            --  Arguments would come from parsed context
            --  For now, indicate if direct/hybrid mode accepts args
            if Cmd.Is_Direct_Mode (C) or else Cmd.Is_Hybrid_Mode (C) then
               Append (Content, "  <ARGS>  Command arguments");
            else
               Visible := False;
            end if;

         when Section_Options =>
            if Cmd.Par.Option_Length (C.Options) > 0 then
               Append (Content, Build_Options_Section
                 (Registry, Cmd_Id, Default_Terminal_Width, Default_Option_Width));
            else
               Visible := False;
            end if;

         when Section_Subcommands =>
            if Cmd.Has_Subcommands (C) then
               Append (Content, Build_Subcommands_Section
                 (Registry, Cmd_Id, Default_Option_Width));
            else
               Visible := False;
            end if;

         when Section_Examples =>
            if Example_Count (Help_Data.Examples) > 0 then
               Append (Content, Build_Examples_Section (Help_Data));
            else
               Visible := False;
            end if;

         when Section_See_Also =>
            if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
               Append (Content, Build_See_Also_Section (Help_Data));
            else
               Visible := False;
            end if;

         when Section_Custom =>
            --  Custom sections have no default content
            Visible := False;
      end case;

      Result.Content := Content;
      Result.Visible := Visible;

      return Result;
   end Extract_Section;

   function Extract_Sections
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Section_Vector
   is
      Result : Section_Vector := Section_Vectors.Empty_Vector (Max_Sections);
   begin
      --  Extract all standard sections
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Name, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Synopsis, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Description, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Usage, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Arguments, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Options, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Subcommands, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_Examples, Help_Data));
      Section_Vectors.Append (Result,
        Extract_Section (Registry, Cmd_Id, Section_See_Also, Help_Data));

      return Result;
   end Extract_Sections;

   ---------------------------------------------------------------------------
   --  Help Generation
   ---------------------------------------------------------------------------

   function Format_Sections_Terminal
     (Sections : Section_Vector;
      Template : Help_Template) return Unbounded_String
   is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name =>
                     if Template.Show_Name then
                        Append (Result, "NAME");
                        Append (Result, String'(1 => LF));
                        Append (Result, "  ");
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis =>
                     if Template.Show_Synopsis then
                        Append (Result, "SYNOPSIS");
                        Append (Result, String'(1 => LF));
                        Append (Result, "  ");
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage =>
                     if Template.Show_Usage then
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Description =>
                     if Template.Show_Description then
                        Append (Result, "DESCRIPTION");
                        Append (Result, String'(1 => LF));
                        Append (Result, "  ");
                        Append (Result, Wrap_Text
                          (To_String (S.Content),
                           Template.Terminal_Width, 2));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments =>
                     if Template.Show_Arguments then
                        Append (Result, "ARGUMENTS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options =>
                     if Template.Show_Options then
                        Append (Result, "OPTIONS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        Append (Result, "COMMANDS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Examples =>
                     if Template.Show_Examples then
                        Append (Result, "EXAMPLES");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_See_Also =>
                     if Template.Show_See_Also then
                        Append (Result, "SEE ALSO");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Custom =>
                     --  Use custom title if provided
                     if Ops.Length (S.Title) > 0 then
                        Append (Result, Ops.To_String (S.Title));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Terminal;

   function Format_Sections_Man_Page
     (Sections : Section_Vector;
      C        : Cmd.Command;
      Template : Help_Template) return Unbounded_String
   is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      --  Man page header
      Append (Result, ".TH ");
      Append (Result, Cmd.Get_Name (C));
      Append (Result, " 1");
      Append (Result, String'(1 => LF));

      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name =>
                     if Template.Show_Name then
                        Append (Result, ".SH NAME");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis =>
                     if Template.Show_Synopsis then
                        Append (Result, ".SH SYNOPSIS");
                        Append (Result, String'(1 => LF));
                        Append (Result, ".B ");
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage =>
                     null;  --  Covered by synopsis in man pages

                  when Section_Description =>
                     if Template.Show_Description then
                        Append (Result, ".SH DESCRIPTION");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments =>
                     if Template.Show_Arguments then
                        Append (Result, ".SH ARGUMENTS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options =>
                     if Template.Show_Options then
                        Append (Result, ".SH OPTIONS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        Append (Result, ".SH COMMANDS");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_Examples =>
                     if Template.Show_Examples then
                        Append (Result, ".SH EXAMPLES");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_See_Also =>
                     if Template.Show_See_Also then
                        Append (Result, ".SH SEE ALSO");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_Custom =>
                     if Ops.Length (S.Title) > 0 then
                        Append (Result, ".SH ");
                        Append (Result, Ops.To_String (S.Title));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Man_Page;

   function Format_Sections_Markdown
     (Sections : Section_Vector;
      Template : Help_Template) return Unbounded_String
   is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name =>
                     if Template.Show_Name then
                        Append (Result, "# ");
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis =>
                     if Template.Show_Synopsis then
                        Append (Result, "## Synopsis");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage =>
                     if Template.Show_Usage then
                        Append (Result, "## Usage");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Description =>
                     if Template.Show_Description then
                        Append (Result, "## Description");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments =>
                     if Template.Show_Arguments then
                        Append (Result, "## Arguments");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options =>
                     if Template.Show_Options then
                        Append (Result, "## Options");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, "```");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        Append (Result, "## Commands");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, "| Command | Description |");
                        Append (Result, String'(1 => LF));
                        Append (Result, "|---------|-------------|");
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Examples =>
                     if Template.Show_Examples then
                        Append (Result, "## Examples");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                     end if;

                  when Section_See_Also =>
                     if Template.Show_See_Also then
                        Append (Result, "## See Also");
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                     end if;

                  when Section_Custom =>
                     if Ops.Length (S.Title) > 0 then
                        Append (Result, "## ");
                        Append (Result, Ops.To_String (S.Title));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                        Append (Result, To_String (S.Content));
                        Append (Result, String'(1 => LF));
                        Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Markdown;

   function Generate_Help
     (Registry : Cmd.Command_Registry;
      Cmd_Id   : Cmd.Command_Id) return Help_Text
   is
   begin
      return Generate_Help (Registry, Cmd_Id, Default_Config, Empty_Help_Data);
   end Generate_Help;

   function Generate_Help
     (Registry : Cmd.Command_Registry;
      Cmd_Id   : Cmd.Command_Id;
      Format   : Help_Format) return Help_Text
   is
      Config : constant Help_Config := Make_Config (Format);
   begin
      return Generate_Help (Registry, Cmd_Id, Config, Empty_Help_Data);
   end Generate_Help;

   function Generate_Help
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Format    : Help_Format;
      Help_Data : Command_Help_Data) return Help_Text
   is
      Config : constant Help_Config := Make_Config (Format);
   begin
      return Generate_Help (Registry, Cmd_Id, Config, Help_Data);
   end Generate_Help;

   function Generate_Help
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Config    : Help_Config;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Text
   is
      Sections : constant Section_Vector :=
        Extract_Sections (Registry, Cmd_Id, Help_Data);
      C        : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Content  : Unbounded_String;
   begin
      case Config.Format is
         when Format_Terminal | Format_Terminal_Color =>
            Content := Format_Sections_Terminal (Sections, Config.Template);

         when Format_Man_Page =>
            Content := Format_Sections_Man_Page (Sections, C, Config.Template);

         when Format_Markdown =>
            Content := Format_Sections_Markdown (Sections, Config.Template);
      end case;

      return (Content => Content,
              Length  => Length (Content),
              Format  => Config.Format);
   end Generate_Help;

end Aclida.CLI.Help;
