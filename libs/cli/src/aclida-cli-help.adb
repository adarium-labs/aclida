-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Auto-generated Help Text System (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-003)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)

with Ada.Characters.Latin_1;
with Ada.Strings.Unbounded;

package body Aclida.CLI.Help
  with SPARK_Mode
is

   package UB renames Ada.Strings.Unbounded;

   use type Cmd.Command_Id_Extended;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   function Get_Env_Modifier_Text (Arg : Args.Argument_Access; Env_Name : String_Type) return String is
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

   --  @relation(FUNC-SHELL-002-E)
   procedure Append_Env_Annotation (Result : in out UB.Unbounded_String; Arg : Args.Argument_Access) is
      Env_Name  : constant String_Type := Args.Get_Env_Name (Arg);
      Env_N     : constant String := To_Latin_1 (Env_Name);
      Modifiers : constant String := Get_Env_Modifier_Text (Arg, Env_Name);
   begin
      if Env_N'Length > 0 then
         UB.Append (Result, " [env: ");
         UB.Append (Result, Env_N);
         if Modifiers'Length > 0 then
            UB.Append (Result, ", ");
            UB.Append (Result, Modifiers);
         end if;
         UB.Append (Result, "]");
      end if;
   end Append_Env_Annotation;

   ---------------------------------------------------------------------------
   --  Example Entry Creation
   ---------------------------------------------------------------------------

   function Make_Example (Description : String_Type; Command : String_Type) return Example_Entry is
   begin
      return (Description => Description, Command => Command);
   end Make_Example;

   ---------------------------------------------------------------------------
   --  Template Creation
   ---------------------------------------------------------------------------

   function Default_Template return Help_Template is
      Result : Help_Template;
   begin
      --  Default section order
      Result.Section_Order := Section_Vectors.Empty_Vector (Max_Sections);
      Section_Vectors.Append
        (Result.Section_Order, (Kind => Section_Name, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Synopsis, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Description, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Usage, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Arguments, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Options, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Subcommands, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_Examples, Title => Empty_String, Content => Empty_String, Visible => True));
      Section_Vectors.Append
        (Result.Section_Order,
         (Kind => Section_See_Also, Title => Empty_String, Content => Empty_String, Visible => True));

      --  Display settings
      Result.Show_Name := True;
      Result.Show_Synopsis := True;
      Result.Show_Usage := True;
      Result.Show_Description := True;
      Result.Show_Arguments := True;
      Result.Show_Options := True;
      Result.Show_Subcommands := True;
      Result.Show_Examples := True;
      Result.Show_See_Also := True;

      --  Formatting settings
      Result.Terminal_Width := Default_Terminal_Width;
      Result.Indent := Default_Indent;
      Result.Option_Width := Default_Option_Width;
      Result.Use_Colors := False;

      return Result;
   end Default_Template;

   function Minimal_Template return Help_Template is
      Result : Help_Template := Default_Template;
   begin
      Result.Show_Synopsis := False;
      Result.Show_Description := False;
      Result.Show_Arguments := False;
      Result.Show_Subcommands := False;
      Result.Show_Examples := False;
      Result.Show_See_Also := False;
      return Result;
   end Minimal_Template;

   ---------------------------------------------------------------------------
   --  Configuration Creation
   ---------------------------------------------------------------------------

   function Default_Config return Help_Config is
   begin
      return (Format => Format_Terminal, Template => Default_Template);
   end Default_Config;

   function Make_Config (Format : Help_Format; Width : Positive := Default_Terminal_Width) return Help_Config is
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
      return (Content => Empty_String, Length => 0, Format => Format_Terminal);
   end Empty_Help;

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
   --  Internal Formatting Helpers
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
         if Element (Text, I) = ' ' or else Element (Text, I) = LF then
            if In_Word then
               --  End of word
               declare
                  Word : constant String := To_Latin_1 (Slice (Text, Word_Start, I - 1));
               begin
                  if Line_Length = 0 then
                     --  First word on line
                     UB.Append (Result, Indent_Str);
                     UB.Append (Result, Word);
                     Line_Length := Word'Length;
                  elsif Line_Length + 1 + Word'Length <= Effective_Width then
                     --  Word fits on current line
                     UB.Append (Result, " ");
                     UB.Append (Result, Word);
                     Line_Length := Line_Length + 1 + Word'Length;
                  else
                     --  Start new line
                     UB.Append (Result, String'(1 => LF));
                     UB.Append (Result, Indent_Str);
                     UB.Append (Result, Word);
                     Line_Length := Word'Length;
                  end if;
               end;
               In_Word := False;
            end if;
            if Element (Text, I) = LF then
               --  Explicit line break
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

      --  Handle final word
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
      Result (1 .. Len) := Text (1 .. Len);
      return Result;
   end Pad_Right;

   ---------------------------------------------------------------------------
   --  Polymorphic Argument Formatting
   ---------------------------------------------------------------------------

   function Get_Arity_Description (Arity : Ari.Arity) return String is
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
               return "(required)";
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
               return "";  --  Flag, no arity display needed
            elsif Arity.Max_Count = 1 then
               return "(optional)";
            else
               return "(optional, up to" & Natural'Image (Arity.Max_Count) & " values)";
            end if;

         when Ari.Range_N_M    =>
            if Arity.Range_Min = 0 and then Arity.Range_Max = 1 then
               return "(optional)";
            elsif Arity.Range_Min = 1 and then Arity.Range_Max = 1 then
               return "(required)";
            else
               return
                 "(required," & Natural'Image (Arity.Range_Min) & " to" & Natural'Image (Arity.Range_Max) & " values)";
            end if;
      end case;
   end Get_Arity_Description;

   function Format_Argument (Arg : Args.Argument_Access; Opt_Width : Natural := Default_Option_Width) return String is
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Name        : constant String := To_Latin_1 (Args.Get_Name (Arg));
      Desc        : constant String := To_Latin_1 (Args.Get_Description (Arg));
      Allowed     : constant String := To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val : constant String := To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity       : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc  : constant String := Get_Arity_Description (Arity);
   begin
      --  Build name column
      UB.Append (Result, "  <");
      UB.Append (Result, Name);
      UB.Append (Result, ">");

      --  Pad and add description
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

      --  Add description
      UB.Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Arg));
         begin
            if Depr_Msg'Length > 0 then
               UB.Append (Result, " (DEPRECATED: ");
               UB.Append (Result, Depr_Msg);
               UB.Append (Result, ")");
            else
               UB.Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add arity description
      if Arity_Desc'Length > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Arity_Desc);
      end if;

      --  Add default value
      if Default_Val'Length > 0 then
         UB.Append (Result, " [default: ");
         UB.Append (Result, Default_Val);
         UB.Append (Result, "]");
      end if;

      UB.Append (Result, String'(1 => LF));

      --  Add allowed values on separate line when present
      if Allowed'Length > 0 then
         UB.Append (Result, String'(1 .. Opt_Width => ' '));
         UB.Append (Result, "Allowed: ");
         UB.Append (Result, Allowed);
         UB.Append (Result, String'(1 => LF));
      end if;

      return UB.To_String (Result);
   end Format_Argument;

   function Format_Option_Or_Flag
     (Arg : Args.Argument_Access; Opt_Width : Natural := Default_Option_Width) return String
   is
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Short       : constant Character := Args.Get_Short_Name (Arg);
      Long        : constant String := To_Latin_1 (Args.Get_Long_Name (Arg));
      Desc        : constant String := To_Latin_1 (Args.Get_Description (Arg));
      Is_Flg      : constant Boolean := Args.Is_Flag (Arg);
      Allowed     : constant String := To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all));
      Default_Val : constant String := To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
      Arity       : constant Ari.Arity := Args.Get_Arity (Arg);
      Arity_Desc  : constant String := Get_Arity_Description (Arity);

      --  Check negation suppression for flags
      No_Negation  : constant Boolean := (if Is_Flg then Args.Has_Negation_Suppressed (Arg) else True);
      Hide_Default : constant Boolean := (if Is_Flg then Args.Has_Default_Value_Hidden (Arg) else False);
   begin
      --  Build option string: -s, --long or --[no-]long for negatable flags
      UB.Append (Result, "  ");
      if Short /= Character'Val (0) then
         UB.Append (Result, "-");
         UB.Append (Result, String'(1 => Short));
         if Long'Length > 0 then
            UB.Append (Result, ", ");
         end if;
      else
         UB.Append (Result, "    ");
      end if;

      if Long'Length > 0 then
         if Is_Flg and then not No_Negation then
            --  Negatable flag: --[no-]verbose
            UB.Append (Result, "--[no-]");
         else
            UB.Append (Result, "--");
         end if;
         UB.Append (Result, Long);
      end if;

      --  Add value placeholder if not a flag
      if not Is_Flg then
         UB.Append (Result, " <VALUE>");
      end if;

      --  Pad and add description
      declare
         Opt_Text : constant String := UB.To_String (Result);
      begin
         if Opt_Text'Length < Opt_Width then
            Result := UB.To_Unbounded_String (Pad_Right (Opt_Text, Opt_Width));
         else
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;

      --  Add description
      UB.Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Arg) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Arg));
         begin
            if Depr_Msg'Length > 0 then
               UB.Append (Result, " (DEPRECATED: ");
               UB.Append (Result, Depr_Msg);
               UB.Append (Result, ")");
            else
               UB.Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add arity description (not for flags)
      if not Is_Flg and then Arity_Desc'Length > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Arity_Desc);
      end if;

      --  Add default value (unless hidden for flags)
      if Default_Val'Length > 0 and then not Hide_Default then
         UB.Append (Result, " [default: ");
         UB.Append (Result, Default_Val);
         UB.Append (Result, "]");
      end if;

      --  Add env annotation when an environment variable name is stored
      --  (FUNC-SHELL-002-E).  For sensitive options the name is shown but
      --  the runtime value is never embedded here.
      --  @relation(FUNC-SHELL-002-E)
      Append_Env_Annotation (Result, Arg);

      UB.Append (Result, String'(1 => LF));

      --  Add allowed values on separate line (for options only)
      if Allowed'Length > 0 then
         UB.Append (Result, String'(1 .. Opt_Width => ' '));
         UB.Append (Result, "Allowed: ");
         UB.Append (Result, Allowed);
         UB.Append (Result, String'(1 => LF));
      end if;

      return UB.To_String (Result);
   end Format_Option_Or_Flag;

   function Format_Flag (Flag_Arg : Args.Flag_Access; Opt_Width : Natural := Default_Option_Width) return String is
      Result      : UB.Unbounded_String := UB.Null_Unbounded_String;
      Short       : constant Character := Args.Get_Short_Name (Flag_Arg);
      Long        : constant String := To_Latin_1 (Args.Get_Long_Name (Flag_Arg));
      Desc        : constant String := To_Latin_1 (Args.Get_Description (Args.Argument_Access (Flag_Arg)));
      Default_Val : constant Boolean := Args.Get_Default_Value (Flag_Arg);

      --  Check display control fields
      No_Negation  : constant Boolean := Args.Has_Negation_Suppressed (Flag_Arg);
      Hide_Default : constant Boolean := Args.Has_Default_Value_Hidden (Flag_Arg);
   begin
      --  Build flag string: -s, --long or --[no-]long for negatable flags
      UB.Append (Result, "  ");
      if Short /= Character'Val (0) then
         UB.Append (Result, "-");
         UB.Append (Result, String'(1 => Short));
         if Long'Length > 0 then
            UB.Append (Result, ", ");
         end if;
      else
         UB.Append (Result, "    ");
      end if;

      if Long'Length > 0 then
         if not No_Negation then
            --  Negatable flag: --[no-]verbose
            UB.Append (Result, "--[no-]");
         else
            UB.Append (Result, "--");
         end if;
         UB.Append (Result, Long);
      end if;

      --  Pad and add description
      declare
         Opt_Text : constant String := UB.To_String (Result);
      begin
         if Opt_Text'Length < Opt_Width then
            Result := UB.To_Unbounded_String (Pad_Right (Opt_Text, Opt_Width));
         else
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 .. Opt_Width => ' '));
         end if;
      end;

      --  Add description
      UB.Append (Result, Desc);

      --  Add deprecation marker (inline with message)
      if Args.Is_Deprecated (Args.Argument_Access (Flag_Arg)) then
         declare
            Depr_Msg : constant String := To_Latin_1 (Args.Get_Deprecation_Message (Args.Argument_Access (Flag_Arg)));
         begin
            if Depr_Msg'Length > 0 then
               UB.Append (Result, " (DEPRECATED: ");
               UB.Append (Result, Depr_Msg);
               UB.Append (Result, ")");
            else
               UB.Append (Result, " (DEPRECATED)");
            end if;
         end;
      end if;

      --  Add default value (unless hidden)
      if not Hide_Default then
         if Default_Val then
            UB.Append (Result, " [default: enabled]");
         else
            UB.Append (Result, " [default: disabled]");
         end if;
      end if;

      UB.Append (Result, String'(1 => LF));
      return UB.To_String (Result);
   end Format_Flag;

   ---------------------------------------------------------------------------
   --  Section Extraction
   ---------------------------------------------------------------------------

   function Build_Synopsis (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return String is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      --  Command name
      UB.Append (Result, Cmd.Get_Name (C));

      --  Show [OPTIONS] if command has options
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, " [OPTIONS]");
      end if;

      --  Show [COMMAND] if has subcommands
      if Cmd.Has_Subcommands (C) then
         UB.Append (Result, " [COMMAND]");
      end if;

      --  Show [ARGS] for hybrid/direct mode
      if Cmd.Is_Hybrid_Mode (C) or else Cmd.Is_Direct_Mode (C) then
         UB.Append (Result, " [ARGS]");
      end if;

      return UB.To_String (Result);
   end Build_Synopsis;

   function Build_Usage (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return String is
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : UB.Unbounded_String := UB.Null_Unbounded_String;
      Path    : UB.Unbounded_String := UB.Null_Unbounded_String;
      Current : Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd_Id);
   begin
      --  Build command path from root
      while Current /= Cmd.No_Command loop
         declare
            Curr_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd.Command_Id (Current));
         begin
            if UB.Length (Path) = 0 then
               Path := UB.To_Unbounded_String (Cmd.Get_Name (Curr_Cmd));
            else
               Path := UB.To_Unbounded_String (Cmd.Get_Name (Curr_Cmd) & " " & UB.To_String (Path));
            end if;
            Current := Cmd.Get_Parent (Curr_Cmd);
         end;
      end loop;

      UB.Append (Result, "Usage: ");
      UB.Append (Result, UB.To_String (Path));

      --  Options placeholder
      if Cmd.Par.Option_Length (C.Options) > 0 then
         UB.Append (Result, " [OPTIONS]");
      end if;

      --  Subcommands or arguments
      if Cmd.Has_Subcommands (C) then
         if Cmd.Is_Hybrid_Mode (C) then
            UB.Append (Result, " [COMMAND | ARGS...]");
         else
            UB.Append (Result, " <COMMAND>");
         end if;
      elsif Cmd.Is_Direct_Mode (C) then
         UB.Append (Result, " [ARGS...]");
      end if;

      --  Add variadic separator hint when command accepts values
      if Cmd.Par.Option_Length (C.Options) > 0 or else Cmd.Is_Direct_Mode (C) or else Cmd.Is_Hybrid_Mode (C) then
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "  Use ++ to terminate variadic values for arguments ");
         UB.Append (Result, "or options.");
         UB.Append (Result, String'(1 => LF));
         UB.Append (Result, "  Example: command --files a.txt b.txt ++ --output out.txt");
      end if;

      return UB.To_String (Result);
   end Build_Usage;

   function Build_Options_Section
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Width : Positive; Opt_Width : Natural) return String
   is
      pragma Unreferenced (Width);
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : UB.Unbounded_String := UB.Null_Unbounded_String;
      Options : constant Cmd.Par.Option_Vector := C.Options;
      Opt_Col : constant Natural := (if Opt_Width > 0 then Opt_Width else Default_Option_Width);
   begin
      for I in 1 .. Cmd.Par.Option_Length (Options) loop
         declare
            O       : constant Cmd.Par.Option_Def := Cmd.Par.Option_Vectors.Element (Options, I);
            Opt_Str : UB.Unbounded_String := UB.Null_Unbounded_String;
         begin
            --  Build option string: -s, --long
            UB.Append (Opt_Str, "  ");
            if O.Short_Name /= ASCII.NUL then
               UB.Append (Opt_Str, "-");
               UB.Append (Opt_Str, String'(1 => O.Short_Name));
               if Length (O.Long_Name) > 0 then
                  UB.Append (Opt_Str, ", ");
               end if;
            else
               UB.Append (Opt_Str, "    ");
            end if;

            if Length (O.Long_Name) > 0 then
               UB.Append (Opt_Str, "--");
               UB.Append (Opt_Str, To_Latin_1 (O.Long_Name));
            end if;

            --  Add value placeholder if not a flag
            if O.Requires_Value then
               UB.Append (Opt_Str, " <VALUE>");
            end if;

            --  Pad and add description
            declare
               Opt_Text : constant String := UB.To_String (Opt_Str);
               Desc     : constant String := To_Latin_1 (O.Description);
            begin
               if Opt_Text'Length < Opt_Col then
                  UB.Append (Result, Pad_Right (Opt_Text, Opt_Col));
               else
                  UB.Append (Result, Opt_Text);
                  UB.Append (Result, String'(1 => LF));
                  UB.Append (Result, String'(1 .. Opt_Col => ' '));
               end if;
               UB.Append (Result, Desc);
               UB.Append (Result, String'(1 => LF));
            end;
         end;
      end loop;

      return UB.To_String (Result);
   end Build_Options_Section;

   function Build_Subcommands_Section
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Cmd_Width : Natural) return String
   is
      C      : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Col_W  : constant Natural := (if Cmd_Width > 0 then Cmd_Width else Default_Option_Width);
   begin
      for I in 1 .. Cmd.Subcommand_Count (C) loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (C, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
         begin
            --  Skip hidden commands (e.g. __complete) @relation(FUNC-SHELL-001)
            if Cmd.Is_Hidden (Sub_Cmd) then
               goto Continue_Subcommand;
            end if;

            declare
               Name     : constant String := Cmd.Get_Name (Sub_Cmd);
               Desc     : constant String := Cmd.Get_Description (Sub_Cmd);
               Is_Depr  : constant Boolean := Cmd.Is_Deprecated (Sub_Cmd);
               Depr_Msg : constant String := (if Is_Depr then Cmd.Get_Deprecation_Message (Sub_Cmd) else "");
            begin
               UB.Append (Result, "  ");
               if Name'Length + 2 < Col_W then
                  UB.Append (Result, Pad_Right (Name, Col_W - 2));
               else
                  UB.Append (Result, Name);
                  UB.Append (Result, String'(1 => LF));
                  UB.Append (Result, String'(1 .. Col_W => ' '));
               end if;
               UB.Append (Result, Desc);

               --  Add deprecation marker for commands
               if Is_Depr then
                  if Depr_Msg'Length > 0 then
                     UB.Append (Result, " (DEPRECATED: ");
                     UB.Append (Result, Depr_Msg);
                     UB.Append (Result, ")");
                  else
                     UB.Append (Result, " (DEPRECATED)");
                  end if;
               end if;

               UB.Append (Result, String'(1 => LF));
            end;

            <<Continue_Subcommand>>
         end;
      end loop;

      return UB.To_String (Result);
   end Build_Subcommands_Section;

   function Build_Examples_Section (Help_Data : Command_Help_Data) return String is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      for I in 1 .. Example_Count (Help_Data.Examples) loop
         declare
            Ex : constant Example_Entry := Example_Vectors.Element (Help_Data.Examples, I);
         begin
            --  Description
            UB.Append (Result, "  ");
            UB.Append (Result, To_Latin_1 (Ex.Description));
            UB.Append (Result, String'(1 => LF));
            --  Command
            UB.Append (Result, "    $ ");
            UB.Append (Result, To_Latin_1 (Ex.Command));
            UB.Append (Result, String'(1 => LF));
            UB.Append (Result, String'(1 => LF));
         end;
      end loop;

      return UB.To_String (Result);
   end Build_Examples_Section;

   function Build_See_Also_Section (Help_Data : Command_Help_Data) return String is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
      Count  : constant Natural := Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also));
   begin
      UB.Append (Result, "  ");
      for I in 1 .. Count loop
         declare
            Name : constant String_Type := Cmd.Alias_Vectors.Element (Help_Data.See_Also, I);
         begin
            if I > 1 then
               UB.Append (Result, ", ");
            end if;
            UB.Append (Result, To_Latin_1 (Name));
         end;
      end loop;
      UB.Append (Result, String'(1 => LF));

      return UB.To_String (Result);
   end Build_See_Also_Section;

   function Extract_Section
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Kind      : Section_Kind;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Section
   is
      C       : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Result  : Help_Section;
      Content : UB.Unbounded_String := UB.Null_Unbounded_String;
      Visible : Boolean := True;
   begin
      Result.Kind := Kind;
      Result.Title := Empty_String;

      case Kind is
         when Section_Name        =>
            UB.Append (Content, Cmd.Get_Name (C));

         when Section_Synopsis    =>
            UB.Append (Content, Build_Synopsis (Registry, Cmd_Id));

         when Section_Usage       =>
            UB.Append (Content, Build_Usage (Registry, Cmd_Id));

         when Section_Description =>
            declare
               Desc  : constant String := Cmd.Get_Description (C);
               Extra : constant String := To_Latin_1 (Help_Data.Extra_Desc);
            begin
               if Desc'Length > 0 then
                  UB.Append (Content, Desc);
                  if Extra'Length > 0 then
                     UB.Append (Content, String'(1 => LF));
                     UB.Append (Content, String'(1 => LF));
                  end if;
               end if;
               if Extra'Length > 0 then
                  UB.Append (Content, Extra);
               end if;
               Visible := Desc'Length > 0 or else Extra'Length > 0;
            end;

         when Section_Arguments   =>
            --  Arguments would come from parsed context
            --  For now, indicate if direct/hybrid mode accepts args
            if Cmd.Is_Direct_Mode (C) or else Cmd.Is_Hybrid_Mode (C) then
               UB.Append (Content, "  <ARGS>  Command arguments");
            else
               Visible := False;
            end if;

         when Section_Options     =>
            if Cmd.Par.Option_Length (C.Options) > 0 then
               UB.Append
                 (Content, Build_Options_Section (Registry, Cmd_Id, Default_Terminal_Width, Default_Option_Width));
            else
               Visible := False;
            end if;

         when Section_Subcommands =>
            if Cmd.Has_Subcommands (C) then
               UB.Append (Content, Build_Subcommands_Section (Registry, Cmd_Id, Default_Option_Width));
            else
               Visible := False;
            end if;

         when Section_Examples    =>
            if Example_Count (Help_Data.Examples) > 0 then
               UB.Append (Content, Build_Examples_Section (Help_Data));
            else
               Visible := False;
            end if;

         when Section_See_Also    =>
            if Natural (Cmd.Alias_Vectors.Length (Help_Data.See_Also)) > 0 then
               UB.Append (Content, Build_See_Also_Section (Help_Data));
            else
               Visible := False;
            end if;

         when Section_Custom      =>
            --  Custom sections have no default content
            Visible := False;
      end case;

      Result.Content := To_String_Type (UB.To_String (Content));
      Result.Visible := Visible;

      return Result;
   end Extract_Section;

   function Extract_Sections
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return Section_Vector
   is
      Result : Section_Vector := Section_Vectors.Empty_Vector (Max_Sections);
   begin
      --  Extract all standard sections
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Name, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Synopsis, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Description, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Usage, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Arguments, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Options, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Subcommands, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_Examples, Help_Data));
      Section_Vectors.Append (Result, Extract_Section (Registry, Cmd_Id, Section_See_Also, Help_Data));

      return Result;
   end Extract_Sections;

   ---------------------------------------------------------------------------
   --  Help Generation
   ---------------------------------------------------------------------------

   function Format_Sections_Terminal (Sections : Section_Vector; Template : Help_Template) return UB.Unbounded_String is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name        =>
                     if Template.Show_Name then
                        UB.Append (Result, "NAME");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "  ");
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis    =>
                     if Template.Show_Synopsis then
                        UB.Append (Result, "SYNOPSIS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "  ");
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage       =>
                     if Template.Show_Usage then
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Description =>
                     if Template.Show_Description then
                        UB.Append (Result, "DESCRIPTION");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "  ");
                        UB.Append (Result, Wrap_Text (S.Content, Template.Terminal_Width, 2));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments   =>
                     if Template.Show_Arguments then
                        UB.Append (Result, "ARGUMENTS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options     =>
                     if Template.Show_Options then
                        UB.Append (Result, "OPTIONS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        UB.Append (Result, "COMMANDS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Examples    =>
                     if Template.Show_Examples then
                        UB.Append (Result, "EXAMPLES");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_See_Also    =>
                     if Template.Show_See_Also then
                        UB.Append (Result, "SEE ALSO");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Custom      =>
                     --  Use custom title if provided
                     if not Is_Empty (S.Title) then
                        UB.Append (Result, To_Latin_1 (S.Title));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Terminal;

   function Format_Sections_Man_Page
     (Sections : Section_Vector; C : Cmd.Command; Template : Help_Template) return UB.Unbounded_String
   is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      --  Man page header
      UB.Append (Result, ".TH ");
      UB.Append (Result, Cmd.Get_Name (C));
      UB.Append (Result, " 1");
      UB.Append (Result, String'(1 => LF));

      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name        =>
                     if Template.Show_Name then
                        UB.Append (Result, ".SH NAME");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis    =>
                     if Template.Show_Synopsis then
                        UB.Append (Result, ".SH SYNOPSIS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, ".B ");
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage       =>
                     null;  --  Covered by synopsis in man pages

                  when Section_Description =>
                     if Template.Show_Description then
                        UB.Append (Result, ".SH DESCRIPTION");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments   =>
                     if Template.Show_Arguments then
                        UB.Append (Result, ".SH ARGUMENTS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options     =>
                     if Template.Show_Options then
                        UB.Append (Result, ".SH OPTIONS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        UB.Append (Result, ".SH COMMANDS");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_Examples    =>
                     if Template.Show_Examples then
                        UB.Append (Result, ".SH EXAMPLES");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_See_Also    =>
                     if Template.Show_See_Also then
                        UB.Append (Result, ".SH SEE ALSO");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_Custom      =>
                     if not Is_Empty (S.Title) then
                        UB.Append (Result, ".SH ");
                        UB.Append (Result, To_Latin_1 (S.Title));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Man_Page;

   function Format_Sections_Markdown (Sections : Section_Vector; Template : Help_Template) return UB.Unbounded_String is
      Result : UB.Unbounded_String := UB.Null_Unbounded_String;
   begin
      for I in 1 .. Section_Count (Sections) loop
         declare
            S : constant Help_Section := Section_Vectors.Element (Sections, I);
         begin
            if S.Visible then
               case S.Kind is
                  when Section_Name        =>
                     if Template.Show_Name then
                        UB.Append (Result, "# ");
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Synopsis    =>
                     if Template.Show_Synopsis then
                        UB.Append (Result, "## Synopsis");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Usage       =>
                     if Template.Show_Usage then
                        UB.Append (Result, "## Usage");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Description =>
                     if Template.Show_Description then
                        UB.Append (Result, "## Description");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Arguments   =>
                     if Template.Show_Arguments then
                        UB.Append (Result, "## Arguments");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Options     =>
                     if Template.Show_Options then
                        UB.Append (Result, "## Options");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, "```");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Subcommands =>
                     if Template.Show_Subcommands then
                        UB.Append (Result, "## Commands");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "| Command | Description |");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, "|---------|-------------|");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Examples    =>
                     if Template.Show_Examples then
                        UB.Append (Result, "## Examples");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                     end if;

                  when Section_See_Also    =>
                     if Template.Show_See_Also then
                        UB.Append (Result, "## See Also");
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                     end if;

                  when Section_Custom      =>
                     if not Is_Empty (S.Title) then
                        UB.Append (Result, "## ");
                        UB.Append (Result, To_Latin_1 (S.Title));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, To_Latin_1 (S.Content));
                        UB.Append (Result, String'(1 => LF));
                        UB.Append (Result, String'(1 => LF));
                     end if;
               end case;
            end if;
         end;
      end loop;

      return Result;
   end Format_Sections_Markdown;

   function Generate_Help (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return Help_Text is
   begin
      return Generate_Help (Registry, Cmd_Id, Default_Config, Empty_Help_Data);
   end Generate_Help;

   function Generate_Help
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Format : Help_Format) return Help_Text
   is
      Config : constant Help_Config := Make_Config (Format);
   begin
      return Generate_Help (Registry, Cmd_Id, Config, Empty_Help_Data);
   end Generate_Help;

   function Generate_Help
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Format : Help_Format; Help_Data : Command_Help_Data)
      return Help_Text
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
      Sections : constant Section_Vector := Extract_Sections (Registry, Cmd_Id, Help_Data);
      C        : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd_Id);
      Raw      : UB.Unbounded_String;
      Content  : String_Type;
   begin
      case Config.Format is
         when Format_Terminal | Format_Terminal_Color =>
            Raw := Format_Sections_Terminal (Sections, Config.Template);

         when Format_Man_Page                         =>
            Raw := Format_Sections_Man_Page (Sections, C, Config.Template);

         when Format_Markdown                         =>
            Raw := Format_Sections_Markdown (Sections, Config.Template);
      end case;

      Content := To_String_Type (UB.To_String (Raw));
      return (Content => Content, Length => Length (Content), Format => Config.Format);
   end Generate_Help;

end Aclida.CLI.Help;
