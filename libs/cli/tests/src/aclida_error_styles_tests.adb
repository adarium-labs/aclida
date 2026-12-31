-------------------------------------------------------------------------------
--  Aclida_Error_Styles_Tests - Standalone error palette (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;
with Aclida_Candidate_Words;

with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida_UTF8_Test_Text;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Errors;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Style;
with Aclida_Test_Style;

with Aclida_Integration_Support;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Dimensions;
with Termicap.Downsampling;
with Termicap.Hyperlinks;
with Termicap.Terminal_Id;
with Termicap.Unicode;

package body Aclida_Error_Styles_Tests is

   package Arg renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Errs renames Aclida.CLI.Errors;
   package I18n renames Aclida.CLI.I18n;
   package Integ renames Aclida_Integration_Support;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Sty renames Aclida.Style;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Error_Styles_Test);

   use type Aclida.Style.Style_Type;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Recording state of the error-msgid spy.
   Seen_Unknown_Command : Boolean := False;
   Seen_Unknown_Option  : Boolean := False;

   --  The sentinel style: underline and a unique true-colour foreground that
   --  no default role uses.
   function Sentinel return Sty.Style_Type
   is (Sty.With_Underline (Sty.With_Foreground (Sty.Default_Style, Termicap.Downsampling.RGB'(1, 2, 3))));

   --  A colour-capable capability snapshot with stdout treated as a TTY.
   function Colour_Caps return Termicap.Capabilities.Terminal_Capabilities is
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
           Color      => Termicap.Color.True_Color,
           Size       => Size,
           Unicode    => Termicap.Unicode.Basic,
           Identity   => Identity,
           DA1        => DA1,
           Hyperlinks => Links);
   end Colour_Caps;

   --  A root with one sub-command and one option.
   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Error styles");
      Sub : Cmd.Command := Cmd.Make_Command ("status", "Status");
      Id  : Cmd.Command_Id;
      Opt : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => "verbose", Description => "Verbose");
   begin
      Root.Add_Subcommand (Root => App, Cmd => Sub, Child_Id => Id);
      Root.Add_Option (App, Opt);
      return App;
   end New_App;

   --  A sample error with a command path, an argument name and suggestions.
   function Sample_Error return Errs.CLI_Error
   is (Errs.With_Argument_Name
         (Errs.With_Command_Path
            (Errs.Unknown_Command_Error ("comit", Aclida_Candidate_Words.Words ("commit checkout")), "app"),
          "file"));

   --  The colour text of an error as UTF-8 text (the octets are unchanged).
   function Color_Text (E : Errs.CLI_Error; S : Errs.Error_Styles) return Aclida.UTF_8.UTF_8_String
   is (Errs.Format_Error_Color (E, S));

   --  The spy records the two unknown-* msgids and delegates composition.
   function Error_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida_UTF8_Test_Text.To_Latin_1 (I18n.Msgid (Request)) = "unknown command '{0}'" then
         Seen_Unknown_Command := True;
      elsif Aclida_UTF8_Test_Text.To_Latin_1 (I18n.Msgid (Request)) = "unknown option '{0}'" then
         Seen_Unknown_Option := True;
      end if;
      return I18n.Compose_Identity (Request);
   end Error_Spy;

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

   --  The renaming callback rewrites the unknown-command msgid.
   function Rename_Error (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Modified : I18n.Translation_Request := Request;
   begin
      if Aclida_UTF8_Test_Text.To_Latin_1 (I18n.Msgid (Request)) = "unknown command '{0}'" then
         Modified := Renamed (Request, "no such command: {0}");
      end if;
      return I18n.Compose_Identity (Modified);
   end Rename_Error;

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   procedure Test_Default_Error_Styles_Values (T : in out Error_Styles_Test) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
      D : constant Errs.Error_Styles := Errs.Default_Error_Styles;
   begin
      Assert
        (D.Error_Message = Sty.With_Bold (Sty.With_Foreground (Sty.Default_Style, Sty.Red)),
         "Error_Message should be red + bold");
      Assert
        (D.Command_Name = Sty.With_Bold (Sty.With_Foreground (Sty.Default_Style, Sty.Bright_Blue)),
         "Command_Name should be bright blue + bold");
      Assert
        (D.Argument_Name = Sty.With_Foreground (Sty.Default_Style, Sty.Bright_Magenta),
         "Argument_Name should be bright magenta");
      Assert (D.Suggestion = Sty.With_Foreground (Sty.Default_Style, Sty.Green), "Suggestion should be green");
   end Test_Default_Error_Styles_Values;

   procedure Test_Error_Styles_Default_Byte_Identical (T : in out Error_Styles_Test) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
      E : constant Errs.CLI_Error := Sample_Error;
   begin
      Assert
        (Errs.Format_Error_Color (E) = Errs.Format_Error_Color (E, Errs.Default_Error_Styles),
         "the default parameter and the explicit default palette agree byte for byte");
      Assert
        (Aclida_UTF8_Test_Text.To_Latin_1 (Aclida_Test_Style.Strip_Ansi (Color_Text (E, Errs.Default_Error_Styles)))
         = Errs.Format_Error (E),
         "stripping the colour yields the plain error text");
   end Test_Error_Styles_Default_Byte_Identical;

   procedure Test_Error_Styles_Parameter (T : in out Error_Styles_Test) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
      E            : constant Errs.CLI_Error := Sample_Error;
      D            : constant Errs.Error_Styles := Errs.Default_Error_Styles;
      Prefix       : constant Aclida.UTF_8.UTF_8_String := Sty.Prefix_For (Sentinel, Colour_Caps);
      Prefix_Image : constant String := Aclida_UTF8_Test_Text.To_Latin_1 (Prefix);
      Plain        : constant String := Aclida_UTF8_Test_Text.To_Latin_1 (Errs.Format_Error_Color (E));
   begin
      Assert (not Has (Plain, Prefix_Image), "the default palette never uses the sentinel");
      declare
         S : Errs.Error_Styles := D;
      begin
         S.Error_Message := Sentinel;
         Assert (Ada.Strings.Fixed.Index (Color_Text (E, S), Prefix) > 0, "Error_Message styles the error header");
      end;
      declare
         S : Errs.Error_Styles := D;
      begin
         S.Command_Name := Sentinel;
         Assert (Ada.Strings.Fixed.Index (Color_Text (E, S), Prefix) > 0, "Command_Name styles the command path");
      end;
      declare
         --  Build_Error_Buffer renders Argument_Name only for these
         --  categories; Unknown_Command (Sample_Error) keeps it out.
         E_Arg : constant Errs.CLI_Error := Errs.With_Command_Path (Errs.Missing_Required_Error ("file"), "app");
         S     : Errs.Error_Styles := D;
      begin
         S.Argument_Name := Sentinel;
         Assert (Ada.Strings.Fixed.Index (Color_Text (E_Arg, S), Prefix) > 0, "Argument_Name styles the argument name");
      end;
      declare
         S : Errs.Error_Styles := D;
      begin
         S.Suggestion := Sentinel;
         Assert (Ada.Strings.Fixed.Index (Color_Text (E, S), Prefix) > 0, "Suggestion styles a suggestion");
      end;
   end Test_Error_Styles_Parameter;

   procedure Test_Format_Suggestions_Styles_Parameter (T : in out Error_Styles_Test) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
      Storage : constant Errs.Suggestion_Storage :=
        [1 => Errs.Make_Suggestion ("commit", 1),
         2 => Errs.Make_Suggestion ("", Natural'Last),
         3 => Errs.Make_Suggestion ("", Natural'Last)];
   begin
      Assert
        (Errs.Format_Suggestions (Storage, 1, Errs.Default_Error_Styles) = Errs.Format_Suggestions (Storage, 1),
         "the default palette produces the default Format_Suggestions text");
   end Test_Format_Suggestions_Styles_Parameter;

   procedure Test_Error_Msgids_Are_Fixed (T : in out Error_Styles_Test) is
      --@covers llr_19_config.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Seen_Unknown_Command := False;
      Seen_Unknown_Option := False;
      Root.Set_Translation_Function (App, Error_Spy'Access);
      declare
         Ignored : constant Integ.Captured_Run := Integ.Run_Captured (App, "statuz");
      begin
         null;
      end;
      declare
         Ignored : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verbos");
      begin
         null;
      end;
      Assert (Seen_Unknown_Command, "the unknown-command msgid must be 'unknown command ''{0}'''");
      Assert (Seen_Unknown_Option, "the unknown-option msgid must be 'unknown option ''{0}'''");
   end Test_Error_Msgids_Are_Fixed;

   procedure Test_Override_Callback_Renames_Error (T : in out Error_Styles_Test) is
      --@covers llr_19_config.7 llr_16_i18n.7
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Translation_Function (App, Rename_Error'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "statuz");
      begin
         Assert
           (Has (Run.Stderr, "no such command: statuz"),
            "the renamed error msgid reaches the diagnostic, got" & Integ.LF & Run.Stderr);
      end;
   end Test_Override_Callback_Renames_Error;

   procedure Test_Error_Styles_Size (T : in out Error_Styles_Test) is
      --@covers llr_19_config.14
      pragma Unreferenced (T);
   begin
      Assert (Errs.Error_Styles'Size / 8 <= 8192, "Error_Styles at most 8 KiB");
   end Test_Error_Styles_Size;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Default_Error_Styles_Values", Test_Default_Error_Styles_Values'Access));
      S.Add_Test
        (Caller.Create ("Test_Error_Styles_Default_Byte_Identical", Test_Error_Styles_Default_Byte_Identical'Access));
      S.Add_Test (Caller.Create ("Test_Error_Styles_Parameter", Test_Error_Styles_Parameter'Access));
      S.Add_Test
        (Caller.Create ("Test_Format_Suggestions_Styles_Parameter", Test_Format_Suggestions_Styles_Parameter'Access));
      S.Add_Test (Caller.Create ("Test_Error_Msgids_Are_Fixed", Test_Error_Msgids_Are_Fixed'Access));
      S.Add_Test (Caller.Create ("Test_Override_Callback_Renames_Error", Test_Override_Callback_Renames_Error'Access));
      S.Add_Test (Caller.Create ("Test_Error_Styles_Size", Test_Error_Styles_Size'Access));
      return S;
   end Suite;

end Aclida_Error_Styles_Tests;
