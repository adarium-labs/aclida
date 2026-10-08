-------------------------------------------------------------------------------
--  Aclida_Help_Layout_Tests - Help wrapping, display width and annotation
--  spelling (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-016) @relation(FUNC-HELP-017) @relation(REQ-IRJSON-015)
--
--  KI-020: every expected text is compared byte for byte.  Widths are
--  passed explicitly to Generate_Help so the tests do not depend on the
--  terminal the suite runs in.

with Ada.Strings;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Layout;
with Aclida.CLI.Parsing.Parser;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Help_Layout_Tests is

   package Args renames Aclida_Occurrence_Test_Support.Args;
   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Strs renames Aclida_Occurrence_Test_Support.String_Args;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Help renames Aclida.CLI.Help;
   package Lay renames Aclida.CLI.Help.Layout;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  U+2026 HORIZONTAL ELLIPSIS as UTF-8 bytes.
   ELLIPSIS : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Decimal image of I without the leading space Image adds.
   function Image_Of (I : Positive) return String
   is (Ada.Strings.Fixed.Trim (Positive'Image (I), Ada.Strings.Both));

   --  Number of non-overlapping occurrences of Pattern in S.
   function Occurrences (S : String; Pattern : String) return Natural is
      Result : Natural := 0;
      From   : Positive := S'First;
      Pos    : Natural;
   begin
      if S'Length = 0 or else Pattern'Length = 0 then
         return 0;
      end if;
      loop
         Pos := Ada.Strings.Fixed.Index (S, Pattern, From);
         exit when Pos = 0;
         Result := Result + 1;
         exit when Pos >= S'Last;
         From := Pos + 1;
      end loop;
      return Result;
   end Occurrences;

   --  Nine distinct categories, carried by long-lived aliased constants
   --  (Category_Access must point at constants).  More than the pre-fix
   --  Max_Groups_Per_Section default (8) to reproduce C12.
   Cat_1 : aliased constant Args.Category_Description :=
     (Name => +"Category 1:", Description => Empty_String);
   Cat_2 : aliased constant Args.Category_Description :=
     (Name => +"Category 2:", Description => Empty_String);
   Cat_3 : aliased constant Args.Category_Description :=
     (Name => +"Category 3:", Description => Empty_String);
   Cat_4 : aliased constant Args.Category_Description :=
     (Name => +"Category 4:", Description => Empty_String);
   Cat_5 : aliased constant Args.Category_Description :=
     (Name => +"Category 5:", Description => Empty_String);
   Cat_6 : aliased constant Args.Category_Description :=
     (Name => +"Category 6:", Description => Empty_String);
   Cat_7 : aliased constant Args.Category_Description :=
     (Name => +"Category 7:", Description => Empty_String);
   Cat_8 : aliased constant Args.Category_Description :=
     (Name => +"Category 8:", Description => Empty_String);
   Cat_9 : aliased constant Args.Category_Description :=
     (Name => +"Category 9:", Description => Empty_String);

   Category_Of : constant array (1 .. 9) of Args.Category_Access :=
     [1 => Cat_1'Access,
      2 => Cat_2'Access,
      3 => Cat_3'Access,
      4 => Cat_4'Access,
      5 => Cat_5'Access,
      6 => Cat_6'Access,
      7 => Cat_7'Access,
      8 => Cat_8'Access,
      9 => Cat_9'Access];

   --  Byte-exact comparison with both texts in the failure message.
   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   --  The text of Help between the line equal to Title and the next blank
   --  line (the section body, each line ending with LF).
   function Section (Help : String; Title : String) return String is
      Start : constant Natural := Ada.Strings.Fixed.Index (Help, Title & LF);
   begin
      if Start = 0 then
         return "<no " & Title & " section>";
      end if;
      declare
         Body_First : constant Positive := Start + Title'Length + 1;
         Stop       : constant Natural := Ada.Strings.Fixed.Index (Help (Body_First .. Help'Last), LF & LF);
      begin
         return (if Stop = 0 then Help (Body_First .. Help'Last) else Help (Body_First .. Stop));
      end;
   end Section;

   function Help_Of (App : Root.Root_Command_Access; Width : Positive) return String
   is (To_UTF_8 (Root.Generate_Help (App, Width => Width)));

   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_App;

   function Plain_Flag (Long : String; Short : Character; Description : String) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name          => +Long,
          Short_Name         => Character_Type'Val (Character'Pos (Short)),
          Description        => +Description,
          No_Negation        => True,
          Hide_Default_Value => True));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Layout_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Layout_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Layout_Test);
   overriding
   procedure Set_Up (T : in out Layout_Test);
   overriding
   procedure Tear_Down (T : in out Layout_Test);

   overriding
   function Name (T : Layout_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help layout: wrapping, display width, annotations (KI-020)");
   end Name;

   overriding
   procedure Set_Up (T : in out Layout_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Layout_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-016: hanging indent
   ---------------------------------------------------------------------------

   procedure Test_Continuation_At_Description_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag (App, Plain_Flag ("all", 'a', "Include entries whose names begin with a dot"));
      Assert_Text
        (Section (Help_Of (App, 40), "Options:"),
         "  -a, --all      Include entries whose"
         & LF
         & "                 names begin with a dot"
         & LF
         & "  -h, --help     Display this help"
         & LF
         & "                 message and exit"
         & LF
         & "  -V, --version  Display version"
         & LF
         & "                 information and exit"
         & LF,
         "width 40");
   end Test_Continuation_At_Description_Column;

   procedure Test_Annotations_Wrap_At_Description_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Format  : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => +"format", Short_Name => 'f', Description => +"Output format");
      Allowed : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (Allowed, +"json");
      Strs.Value_Vectors.Append (Allowed, +"yaml");
      Strs.Value_Vectors.Append (Allowed, +"text");
      Strs.Value_Vectors.Append (Allowed, +"markdown");
      Strs.Value_Vectors.Append (Allowed, +"html");
      Strs.Allow_Values (Format, Allowed);
      Root.Add_Option (App, Format);
      Assert_Text
        (Section (Help_Of (App, 60), "Options:"),
         "  -f, --format <FORMAT>  Output format"
         & LF
         & "                         Allowed: ['json', 'yaml', 'text',"
         & LF
         & "                         'markdown', 'html']"
         & LF
         & "  -h, --help             Display this help message and exit"
         & LF
         & "  -V, --version          Display version information and"
         & LF
         & "                         exit"
         & LF,
         "width 60");
   end Test_Annotations_Wrap_At_Description_Column;

   procedure Test_Epilogue_Wrapped_Line_By_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Epilogue
        (App,
         +("Examples:"
           & LF
           & "  app --all /very/long/path/that/goes/beyond the limit"
           & LF
           & "See the manual for more details about every option."));
      declare
         Text     : constant String := Help_Of (App, 40);
         Expected : constant String :=
           LF
           & "Examples:"
           & LF
           & "  app --all"
           & LF
           & "  /very/long/path/that/goes/beyond the"
           & LF
           & "  limit"
           & LF
           & "See the manual for more details about"
           & LF
           & "every option."
           & LF;
      begin
         Assert
           (Has (Text, Expected), "epilogue wrapped at width 40: expected" & LF & Expected & LF & "got" & LF & Text);
      end;
   end Test_Epilogue_Wrapped_Line_By_Line;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-016: display columns, not bytes
   ---------------------------------------------------------------------------

   procedure Test_Ellipsis_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option
        (App,
         Strs.Create_Option
           (Long_Name => +"tag", Short_Name => 't', Description => +"Tag", Occurrences => Args.Repeatable));
      Root.Add_Option (App, Strs.Create_Option (Long_Name => +"output", Short_Name => 'o', Description => +"Output"));
      Assert_Text
        (Section (Help_Of (App, 80), "Options:"),
         "  -t, --tag <TAG"
         & ELLIPSIS
         & ">       Tag  (repeatable)"
         & LF
         & "  -o, --output <OUTPUT>  Output"
         & LF
         & "  -h, --help             Display this help message and exit"
         & LF
         & "  -V, --version          Display version information and exit"
         & LF,
         "ellipsis aligned");
   end Test_Ellipsis_Counts_One_Column;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-017: constrained-string allowed text
   ---------------------------------------------------------------------------

   procedure Test_Constrained_String_Allowed_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);

      function Text (Arg : Args.Argument_Access) return String
      is (To_UTF_8 (Args.Get_Allowed_Values_Description (Arg.all)));

      Values : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"speed");
      Both   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"user");
      Min    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"name");
      List   : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Strs.Value_Vectors.Append (List, +"quick");
      Strs.Value_Vectors.Append (List, +"slow");
      Strs.Value_Vectors.Append (List, +"debug");
      Strs.Allow_Values (Values, List);
      Assert_Text (Text (Values), "['quick', 'slow', 'debug']", "value list");

      Strs.Length_In_Range (Both, Min => 3, Max => 32);
      Assert_Text (Text (Both), "[length 3 .. 32]", "length range");

      Strs.Require_Non_Empty (Min);
      Strs.Length_At_Least (Min, 2);
      Assert_Text (Text (Min), "[non-empty; length >= 2]", "non-empty and minimum");
   end Test_Constrained_String_Allowed_Text;

   ---------------------------------------------------------------------------
   --  FUNC-HELP-017: counters and built-in flags (through the Capture sinks)
   ---------------------------------------------------------------------------

   procedure Test_Counter_Shows_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => +"debug",
            Short_Name  => 'd',
            Description => +"Debug",
            No_Negation => True,
            Occurrences => Args.Repeatable));
      declare
         R : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert
           (Has (R.Stdout, LF & "  -d, --debug    Debug  (repeatable)" & LF),
            "counter row without [default: false], got" & LF & R.Stdout);
      end;
   end Test_Counter_Shows_No_Default;

   procedure Test_Builtin_Rows_Follow_Conflicts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : Cmd.Command := Cmd.Make_Command (+"run", +"Run it");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Sub, Id);
      --  -V and -h are taken by a sub-command only: the run-time check
      --  covers the whole tree, so the root rows change too.
      Root.Add_Flag (App, Id, Plain_Flag ("verbose", 'V', "Verbose"));
      Root.Add_Flag (App, Id, Plain_Flag ("human", 'h', "Human sizes"));
      Assert_Text
        (Section (Help_Of (App, 80), "Options:"),
         "  -?, --help  Display this help message and exit"
         & LF
         & "  --version   Display version information and exit"
         & LF,
         "root rows");
      declare
         R : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Has (R.Stdout, LF & "  --version   Display version information and exit" & LF), "run: " & R.Stdout);
      end;
   end Test_Builtin_Rows_Follow_Conflicts;

   ---------------------------------------------------------------------------
   --  REQ-IRJSON-015: flag facets
   ---------------------------------------------------------------------------

   --  Dump of Root_C, with Arg as its one feed entry when With_Arg.
   function Dump_Root (Root_C : Cmd.Command; Arg : Args.Argument_Access; With_Arg : Boolean) return String is
      Reg     : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (Reg, Root_C, Root_Id);
      declare
         Input : Ser.Dump_Input :=
           Ser.Make_Dump_Input (Reg, Root_Id, App_Version => Empty_String, Env_Prefix => Empty_String);
      begin
         if With_Arg then
            Ser.Add_Dump_Arg (Input, Root_Id, Arg);
         end if;
         return To_UTF_8 (Ser.Serialize_To_JSON (Input));
      end;
   end Dump_Root;

   function Dump (Root_C : Cmd.Command; Arg : Args.Argument_Access) return String
   is (Dump_Root (Root_C, Arg, With_Arg => True));

   function Dump (Root_C : Cmd.Command) return String
   is (Dump_Root (Root_C, Args.To_Argument_Access (Args.New_Flag (Long_Name => +"unused")), With_Arg => False));

   procedure Test_IR_Builtin_Help_Has_No_Negation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root_C : Cmd.Command := Cmd.Make_Root_Command (+"irapp", +"IR fixture");
   begin
      Cmd.Add_Option (Root_C, Par.Def_Flag ('h', +"help", +"Display this help message and exit"));
      declare
         Json : constant String := Dump (Root_C);
      begin
         Assert (Has (Json, """x-aclida-no-negation"": true"), "registry-only flag: " & Json);
      end;
   end Test_IR_Builtin_Help_Has_No_Negation;

   procedure Test_IR_Counter_Has_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Counter : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"debug", Description => +"Debug", Occurrences => Args.Repeatable);
      Plain   : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"quiet", Description => +"Quiet");
   begin
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command (+"irapp", +"IR fixture"), Args.To_Argument_Access (Counter));
      begin
         Assert (not Has (Json, """x-aclida-default"""), "counter carries no default: " & Json);
      end;
      declare
         Json : constant String :=
           Dump (Cmd.Make_Root_Command (+"irapp", +"IR fixture"), Args.To_Argument_Access (Plain));
      begin
         Assert (Has (Json, """x-aclida-default"": ""false"""), "plain flag keeps its default: " & Json);
      end;
   end Test_IR_Counter_Has_No_Default;

   ---------------------------------------------------------------------------
   --  C5: width arithmetic is overflow-safe at every legal width
   ---------------------------------------------------------------------------

   procedure Test_Measure_Definition_Width_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      Entries  : Help.Definition_List (Help.Max_Entries_Per_Section);
      Entry_1  : Help.Definition_Entry;
      Measured : Natural;
   begin
      Entry_1.Left_Column := +"--verbose";
      Entry_1.Right_Column := +"Enable verbose output";
      Entry_1.Is_Deprecated := False;
      Entry_1.Is_Hidden := False;
      Help.Definition_Vectors.Append (Entries, Entry_1);

      --  Pre-fix the measurement overflows at Width * 40 / 100 and raises
      --  Constraint_Error before any assertion runs.
      Measured := Lay.Measure_Definition_Width (Entries, Positive'Last);
      Assert
        (Measured = Length (Entry_1.Left_Column),
         "measurement at Positive'Last must stay the natural column width");
   end Test_Measure_Definition_Width_At_Positive_Last;

   procedure Test_Configured_Renderer_At_Positive_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.15
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Config : Root.Options_Format_Config;
   begin
      --  A non-default config routes Options rendering through the configured
      --  path (Measure_Configured_Left_Width), the renderer's C5 site.
      Config.Length := 1;
      Config.Fields (1) :=
        (Field => Root.Field_Long_Flag, Placement => Root.Placement_Left, Separator => +" ");
      Root.Set_Options_Format_Config (App, Config);
      Root.Add_Option (App, Strs.Create_Option (Long_Name => +"alpha", Description => +"Alpha option"));

      declare
         Output : constant String := Help_Of (App, Positive'Last);
      begin
         Assert (Output'Length > 0, "configured help at Positive'Last must render");
         Assert (Has (Output, "--alpha"), "configured help must list the option");
      end;
   end Test_Configured_Renderer_At_Positive_Last;

   ---------------------------------------------------------------------------
   --  C12: a command at the declaration maximum with more than 8 categories
   ---------------------------------------------------------------------------

   procedure Test_Max_Options_And_Many_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.8 llr_12_help.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      --  MAX_DECLARATIONS is the largest number of options a command can
      --  legally declare (Root_Command enforces it); Max_Options only
      --  sizes the parser storage.  The first MAX_DECLARATIONS - 8 options
      --  share one category (so a single group must hold almost every
      --  option); the last 8 spread over the remaining categories, giving
      --  9 groups.
      for I in 1 .. Root.MAX_DECLARATIONS loop
         declare
            Category : constant Args.Category_Access :=
              (if I <= Root.MAX_DECLARATIONS - 8
               then Category_Of (1)
               else Category_Of (1 + (I - (Root.MAX_DECLARATIONS - 8))));
            Option   : constant Args.Argument_Access :=
              Strs.Create_Option (Long_Name => +("opt" & Image_Of (I)), Description => +"An option");
         begin
            Args.Set_Category (Option.all, Category);
            Root.Add_Option (App, Option);
         end;
      end loop;

      declare
         Run : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert
           (Run.Code = Root.Exit_Success,
            "help with MAX_DECLARATIONS options and 9 categories must exit 0");
         Assert (Run.Stdout'Length > 0, "help must render");
         Assert
           (Occurrences (Run.Stdout, "--opt") = Root.MAX_DECLARATIONS,
            "every option must be listed, got" & Natural'Image (Occurrences (Run.Stdout, "--opt")));
      end;
   end Test_Max_Options_And_Many_Categories;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Layout_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Continuation_At_Description_Column'Access, "FUNC-HELP-016: continuation at description column");
      Add (Test_Annotations_Wrap_At_Description_Column'Access, "FUNC-HELP-016: Allowed list wraps like the text");
      Add (Test_Epilogue_Wrapped_Line_By_Line'Access, "FUNC-HELP-016: epilogue wrapped line by line");
      Add (Test_Ellipsis_Counts_One_Column'Access, "FUNC-HELP-016: ellipsis is one display column");
      Add (Test_Constrained_String_Allowed_Text'Access, "FUNC-HELP-017: constrained-string allowed text");
      Add (Test_Counter_Shows_No_Default'Access, "FUNC-HELP-017: counter shows no default");
      Add (Test_Builtin_Rows_Follow_Conflicts'Access, "FUNC-HELP-017: built-in rows follow the tree-wide conflicts");
      Add (Test_IR_Builtin_Help_Has_No_Negation'Access, "REQ-IRJSON-015: registry-only flag has no negation");
      Add (Test_IR_Counter_Has_No_Default'Access, "REQ-IRJSON-015: counter has no default");
      Add
        (Test_Measure_Definition_Width_At_Positive_Last'Access,
         "C5: Measure_Definition_Width at Positive'Last");
      Add
        (Test_Configured_Renderer_At_Positive_Last'Access,
         "C5: configured renderer measurement at Positive'Last");
      Add
        (Test_Max_Options_And_Many_Categories'Access,
         "C12: MAX_DECLARATIONS options in one group with 9 categories");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Layout_Test);
      return Result;
   end Suite;

end Aclida_Help_Layout_Tests;
