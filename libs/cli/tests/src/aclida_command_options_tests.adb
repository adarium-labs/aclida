-------------------------------------------------------------------------------
--  Aclida_Command_Options_Tests - Unit Tests for Extended Options (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Parsing.Parser;

package body Aclida_Command_Options_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Par renames Aclida.CLI.Parsing.Parser;

   use type Opt.Flag_Kind;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Creation
   ---------------------------------------------------------------------------

   procedure Test_Make_Flag (T : in out Options_Test) is
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Enable verbose output");
   begin
      Assert (Opt.Get_Short (Flag) = 'v', "Short name should be 'v'");
      Assert (Opt.Get_Long (Flag) = "verbose", "Long name should be 'verbose'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Standard,
              "Kind should be Flag_Standard");
      Assert (Opt.Is_Flag (Flag), "Should be a flag");
      Assert (not Opt.Is_Negatable (Flag), "Should not be negatable");
      Assert (Opt.Get_Description (Flag) = "Enable verbose output",
              "Description should match");
   end Test_Make_Flag;

   procedure Test_Make_Negatable_Flag (T : in out Options_Test) is
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Enable colors", Default => True);
   begin
      Assert (Opt.Get_Short (Flag) = 'c', "Short name should be 'c'");
      Assert (Opt.Get_Long (Flag) = "color", "Long name should be 'color'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Negatable,
              "Kind should be Flag_Negatable");
      Assert (Opt.Is_Flag (Flag), "Should be a flag");
      Assert (Opt.Is_Negatable (Flag), "Should be negatable");
      Assert (Opt.Get_Default (Flag) = "true", "Default should be 'true'");
   end Test_Make_Negatable_Flag;

   procedure Test_Make_Version_Flag (T : in out Options_Test) is
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Version_Flag;
   begin
      Assert (Opt.Get_Short (Flag) = 'V', "Default short should be 'V'");
      Assert (Opt.Get_Long (Flag) = "version", "Default long should be 'version'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Version,
              "Kind should be Flag_Version");
      Assert (Opt.Is_Global (Flag), "Version flag should be global");
   end Test_Make_Version_Flag;

   procedure Test_Make_Help_Flag (T : in out Options_Test) is
      pragma Unreferenced (T);
      Flag : constant Opt.Extended_Option := Opt.Make_Help_Flag;
   begin
      Assert (Opt.Get_Short (Flag) = 'h', "Default short should be 'h'");
      Assert (Opt.Get_Long (Flag) = "help", "Default long should be 'help'");
      Assert (Opt.Get_Kind (Flag) = Opt.Flag_Help,
              "Kind should be Flag_Help");
      Assert (Opt.Is_Global (Flag), "Help flag should be global");
   end Test_Make_Help_Flag;

   procedure Test_Make_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option ('o', "output", "Output file", Default => "out.txt");
   begin
      Assert (Opt.Get_Short (O) = 'o', "Short name should be 'o'");
      Assert (Opt.Get_Long (O) = "output", "Long name should be 'output'");
      Assert (Opt.Get_Kind (O) = Opt.Option_Single,
              "Kind should be Option_Single");
      Assert (not Opt.Is_Flag (O), "Should not be a flag");
      Assert (Opt.Get_Default (O) = "out.txt", "Default should be 'out.txt'");
   end Test_Make_Option;

   procedure Test_Make_Long_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Long_Option ("config-file", "Configuration file");
   begin
      Assert (Opt.Get_Short (O) = Opt.No_Short, "Should have no short name");
      Assert (not Opt.Has_Short (O), "Has_Short should be False");
      Assert (Opt.Get_Long (O) = "config-file", "Long name should match");
      Assert (Opt.Has_Long (O), "Has_Long should be True");
   end Test_Make_Long_Option;

   procedure Test_Make_Multi_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Multi_Option ('f', "file", "Input files");
   begin
      Assert (Opt.Get_Kind (O) = Opt.Option_Multiple,
              "Kind should be Option_Multiple");
      Assert (Opt.Accepts_Multiple (O), "Should accept multiple values");
   end Test_Make_Multi_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Aliases
   ---------------------------------------------------------------------------

   procedure Test_Add_Long_Alias (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose output");
   begin
      Opt.Add_Long_Alias (O, "debug");
      Opt.Add_Long_Alias (O, "trace");

      --  Verify aliases work for matching
      Assert (Opt.Matches_Long (O, "verbose"), "Should match primary name");
      Assert (Opt.Matches_Long (O, "debug"), "Should match first alias");
      Assert (Opt.Matches_Long (O, "trace"), "Should match second alias");
      Assert (not Opt.Matches_Long (O, "silent"), "Should not match unknown");
   end Test_Add_Long_Alias;

   procedure Test_Add_Short_Alias (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose output");
   begin
      Opt.Add_Short_Alias (O, 'd');

      Assert (Opt.Matches_Short (O, 'v'), "Should match primary short");
      Assert (Opt.Matches_Short (O, 'd'), "Should match alias short");
      Assert (not Opt.Matches_Short (O, 'x'), "Should not match unknown");
   end Test_Add_Short_Alias;

   procedure Test_Matches_Long_Alias (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option :=
        Opt.Make_Option ('o', "output", "Output file");
   begin
      Opt.Add_Long_Alias (O, "out");
      Opt.Add_Long_Alias (O, "destination");

      Assert (Opt.Matches_Any (O, "output"), "Should match primary");
      Assert (Opt.Matches_Any (O, "out"), "Should match 'out' alias");
      Assert (Opt.Matches_Any (O, "destination"), "Should match 'destination' alias");
   end Test_Matches_Long_Alias;

   procedure Test_Matches_Short_Alias (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option :=
        Opt.Make_Flag ('h', "help", "Show help");
   begin
      Opt.Add_Short_Alias (O, '?');

      Assert (Opt.Matches_Any (O, "h"), "Should match 'h'");
      Assert (Opt.Matches_Any (O, "?"), "Should match '?' alias");
   end Test_Matches_Short_Alias;

   ---------------------------------------------------------------------------
   --  Test Cases - Name Matching
   ---------------------------------------------------------------------------

   procedure Test_Matches_Short (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose");
   begin
      Assert (Opt.Matches_Short (O, 'v'), "Should match 'v'");
      Assert (not Opt.Matches_Short (O, 'x'), "Should not match 'x'");
      Assert (not Opt.Matches_Short (O, 'V'),
              "Should not match 'V' (case sensitive for short)");
   end Test_Matches_Short;

   procedure Test_Matches_Long_Case_Insensitive (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose");
   begin
      Assert (Opt.Matches_Long (O, "verbose"), "Should match lowercase");
      Assert (Opt.Matches_Long (O, "VERBOSE"), "Should match uppercase");
      Assert (Opt.Matches_Long (O, "Verbose"), "Should match mixed case");
      Assert (not Opt.Matches_Long (O, "verb"), "Should not match partial");
   end Test_Matches_Long_Case_Insensitive;

   procedure Test_Matches_Negated (T : in out Options_Test) is
      pragma Unreferenced (T);
      Neg : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Colors");
      Std : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose");
   begin
      Assert (Opt.Matches_Negated (Neg, "no-color"),
              "Negatable should match 'no-color'");
      Assert (Opt.Matches_Negated (Neg, "NO-COLOR"),
              "Should match case-insensitive");
      Assert (not Opt.Matches_Negated (Neg, "color"),
              "Should not match non-negated form");
      Assert (not Opt.Matches_Negated (Std, "no-verbose"),
              "Standard flag should not match negated form");
   end Test_Matches_Negated;

   procedure Test_Matches_Any (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Colors");
   begin
      Opt.Add_Long_Alias (O, "colours");

      Assert (Opt.Matches_Any (O, "c"), "Should match short");
      Assert (Opt.Matches_Any (O, "color"), "Should match long");
      Assert (Opt.Matches_Any (O, "colours"), "Should match alias");
      Assert (Opt.Matches_Any (O, "no-color"), "Should match negated");
      Assert (Opt.Matches_Any (O, "no-colours"), "Should match negated alias");
   end Test_Matches_Any;

   ---------------------------------------------------------------------------
   --  Test Cases - Flag Values
   ---------------------------------------------------------------------------

   procedure Test_Standard_Flag_Value (T : in out Options_Test) is
      pragma Unreferenced (T);
      F : Opt.Extended_Option := Opt.Make_Flag ('v', "verbose", "Verbose");
   begin
      Assert (not Opt.Get_Flag_Value (F), "Default should be False");

      Opt.Set_Present (F);
      Assert (Opt.Get_Flag_Value (F), "After Set_Present should be True");
   end Test_Standard_Flag_Value;

   procedure Test_Negatable_Flag_Default (T : in out Options_Test) is
      pragma Unreferenced (T);
      F1 : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Colors", Default => True);
      F2 : constant Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('n', "notify", "Notify", Default => False);
   begin
      Assert (Opt.Get_Flag_Value (F1), "Default True should return True");
      Assert (not Opt.Get_Flag_Value (F2), "Default False should return False");
   end Test_Negatable_Flag_Default;

   procedure Test_Negatable_Flag_Set (T : in out Options_Test) is
      pragma Unreferenced (T);
      F : Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Colors", Default => False);
   begin
      Opt.Set_Present (F);  --  --color used

      Assert (Opt.Was_Provided (F), "Should be marked as provided");
      Assert (not Opt.Was_Negated (F), "Should not be negated");
      Assert (Opt.Get_Flag_Value (F), "--color should be True");
   end Test_Negatable_Flag_Set;

   procedure Test_Negatable_Flag_Negated (T : in out Options_Test) is
      pragma Unreferenced (T);
      F : Opt.Extended_Option :=
        Opt.Make_Negatable_Flag ('c', "color", "Colors", Default => True);
   begin
      Opt.Set_Negated (F);  --  --no-color used

      Assert (Opt.Was_Provided (F), "Should be marked as provided");
      Assert (Opt.Was_Negated (F), "Should be negated");
      Assert (not Opt.Get_Flag_Value (F), "--no-color should be False");
   end Test_Negatable_Flag_Negated;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Values
   ---------------------------------------------------------------------------

   procedure Test_Single_Option_Value (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Option ('o', "output", "Output");
   begin
      Opt.Add_Value (O, "myfile.txt");

      Assert (Opt.Was_Provided (O), "Should be marked as provided");
      Assert (Opt.Value_Count (O) = 1, "Should have 1 value");
      Assert (Opt.Get_Value (O) = "myfile.txt", "Value should match");
      Assert (Opt.Get_Value_At (O, 1) = "myfile.txt", "Value at 1 should match");
   end Test_Single_Option_Value;

   procedure Test_Option_Default_Value (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : constant Opt.Extended_Option :=
        Opt.Make_Option ('o', "output", "Output", Default => "default.txt");
   begin
      Assert (not Opt.Was_Provided (O), "Should not be provided yet");
      Assert (Opt.Value_Count (O) = 0, "Should have 0 values");
      Assert (Opt.Get_Value (O) = "default.txt", "Should return default");
   end Test_Option_Default_Value;

   procedure Test_Multiple_Option_Values (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', "file", "Files");
   begin
      Opt.Add_Value (O, "file1.txt");
      Opt.Add_Value (O, "file2.txt");
      Opt.Add_Value (O, "file3.txt");

      Assert (Opt.Value_Count (O) = 3, "Should have 3 values");
      Assert (Opt.Get_Value (O) = "file1.txt", "First value via Get_Value");
      Assert (Opt.Get_Value_At (O, 1) = "file1.txt", "Value at 1");
      Assert (Opt.Get_Value_At (O, 2) = "file2.txt", "Value at 2");
      Assert (Opt.Get_Value_At (O, 3) = "file3.txt", "Value at 3");
   end Test_Multiple_Option_Values;

   procedure Test_Clear_State (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', "file", "Files");
   begin
      Opt.Add_Value (O, "file1.txt");
      Opt.Add_Value (O, "file2.txt");

      Opt.Clear_State (O);

      Assert (not Opt.Was_Provided (O), "Should not be provided after clear");
      Assert (Opt.Value_Count (O) = 0, "Should have 0 values after clear");
   end Test_Clear_State;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Properties
   ---------------------------------------------------------------------------

   procedure Test_Option_Visibility (T : in out Options_Test) is
      pragma Unreferenced (T);
      Visible_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('v', "verbose", "Verbose", Visibility => Opt.Visible);
      Hidden_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('d', "debug", "Debug", Visibility => Opt.Hidden);
      Internal_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('i', "internal", "Internal", Visibility => Opt.Internal);
   begin
      Assert (not Opt.Is_Hidden (Visible_Opt), "Visible should not be hidden");
      Assert (Opt.Is_Hidden (Hidden_Opt), "Hidden should be hidden");
      Assert (Opt.Is_Hidden (Internal_Opt), "Internal should be hidden");
   end Test_Option_Visibility;

   procedure Test_Option_Scope (T : in out Options_Test) is
      pragma Unreferenced (T);
      Local_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('l', "local", "Local", Scope => Opt.Scope_Local);
      Global_Opt : constant Opt.Extended_Option :=
        Opt.Make_Flag ('g', "global", "Global", Scope => Opt.Scope_Global);
   begin
      Assert (not Opt.Is_Global (Local_Opt), "Local should not be global");
      Assert (Opt.Is_Global (Global_Opt), "Global should be global");
   end Test_Option_Scope;

   procedure Test_Deprecated_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      O : Opt.Extended_Option := Opt.Make_Flag ('o', "old", "Old option");
   begin
      Assert (not Opt.Is_Deprecated (O), "Should not be deprecated initially");

      Opt.Set_Deprecated (O, "Use --new instead");

      Assert (Opt.Is_Deprecated (O), "Should be deprecated after Set_Deprecated");
   end Test_Deprecated_Option;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Collection
   ---------------------------------------------------------------------------

   procedure Test_Find_By_Short (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', "verbose", "Verbose"));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', "quiet", "Quiet"));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Option ('o', "output", "Output"));

      Assert (Opt.Find_By_Short (Opts, 'v') = 1, "Should find 'v' at index 1");
      Assert (Opt.Find_By_Short (Opts, 'q') = 2, "Should find 'q' at index 2");
      Assert (Opt.Find_By_Short (Opts, 'o') = 3, "Should find 'o' at index 3");
      Assert (Opt.Find_By_Short (Opts, 'x') = 0, "Should not find 'x'");
   end Test_Find_By_Short;

   procedure Test_Find_By_Long (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', "verbose", "Verbose"));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', "quiet", "Quiet"));

      Assert (Opt.Find_By_Long (Opts, "verbose") = 1, "Should find 'verbose'");
      Assert (Opt.Find_By_Long (Opts, "QUIET") = 2,
              "Should find 'QUIET' (case-insensitive)");
      Assert (Opt.Find_By_Long (Opts, "unknown") = 0, "Should not find 'unknown'");
   end Test_Find_By_Long;

   procedure Test_Find_By_Name (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      O : Opt.Extended_Option := Opt.Make_Flag ('v', "verbose", "Verbose");
   begin
      Opt.Add_Long_Alias (O, "debug");
      Opt.Extended_Option_Vectors.Append (Opts, O);

      Assert (Opt.Find_By_Name (Opts, "v") = 1, "Should find by short");
      Assert (Opt.Find_By_Name (Opts, "verbose") = 1, "Should find by long");
      Assert (Opt.Find_By_Name (Opts, "debug") = 1, "Should find by alias");
   end Test_Find_By_Name;

   procedure Test_Get_Global_Options (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Globals : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', "verbose", "Verbose", Scope => Opt.Scope_Local));
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Version_Flag);
      Opt.Extended_Option_Vectors.Append (Opts, Opt.Make_Help_Flag);
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('q', "quiet", "Quiet", Scope => Opt.Scope_Local));

      Globals := Opt.Get_Global_Options (Opts);

      Assert (Opt.Option_Count (Globals) = 2,
              "Should have 2 global options (version, help)");
   end Test_Get_Global_Options;

   procedure Test_Get_Visible_Options (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Visible : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', "verbose", "Verbose", Visibility => Opt.Visible));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('d', "debug", "Debug", Visibility => Opt.Hidden));
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('i', "internal", "Int", Visibility => Opt.Internal));

      Visible := Opt.Get_Visible_Options (Opts);

      Assert (Opt.Option_Count (Visible) = 1,
              "Should have 1 visible option");
   end Test_Get_Visible_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Hierarchical Access
   ---------------------------------------------------------------------------

   procedure Test_Get_Local_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Result : Opt.Option_Lookup_Result;
   begin
      Opt.Extended_Option_Vectors.Append
        (Opts, Opt.Make_Flag ('v', "verbose", "Verbose"));

      Result := Opt.Get_Local_Option (Opts, "verbose");

      Assert (Opt.Has_Option (Result), "Should find 'verbose'");
      Assert (Opt.Get_Long (Result.Option) = "verbose",
              "Found option should be 'verbose'");

      Result := Opt.Get_Local_Option (Opts, "unknown");
      Assert (not Opt.Has_Option (Result), "Should not find 'unknown'");
   end Test_Get_Local_Option;

   procedure Test_Get_Option_Chain (T : in out Options_Test) is
      pragma Unreferenced (T);
      Registry : Cmd.Command_Registry := Cmd.Create_Registry;
      Root : constant Cmd.Command := Cmd.Make_Root_Command ("app", "App");
      Root_Id : Cmd.Command_Id;
      Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      O : Opt.Extended_Option := Opt.Make_Multi_Option ('f', "file", "Files");
      Chain : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Cmd.Add_Command (Registry, Root, Root_Id);

      Opt.Add_Value (O, "file1.txt");
      Opt.Add_Value (O, "file2.txt");
      Opt.Extended_Option_Vectors.Append (Opts, O);

      Chain := Opt.Get_Option_Chain (Registry, Root_Id, "file", Opts);

      Assert (Natural (Opt.Value_Vectors.Length (Chain)) = 2,
              "Chain should have 2 values");
   end Test_Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Test Cases - Conversion
   ---------------------------------------------------------------------------

   procedure Test_To_Basic_Option (T : in out Options_Test) is
      pragma Unreferenced (T);
      Ext : constant Opt.Extended_Option :=
        Opt.Make_Option ('o', "output", "Output file");
      Basic : Par.Option_Def;
   begin
      Basic := Opt.To_Basic_Option (Ext);

      Assert (Basic.Short_Name = 'o', "Short name should be 'o'");
      Assert (Basic.Requires_Value, "Should require value");
   end Test_To_Basic_Option;

   procedure Test_To_Basic_Options (T : in out Options_Test) is
      pragma Unreferenced (T);
      Ext_Opts : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
      Basic_Opts : Par.Option_Vector (Par.Max_Options);
   begin
      Opt.Extended_Option_Vectors.Append
        (Ext_Opts, Opt.Make_Flag ('v', "verbose", "Verbose"));
      Opt.Extended_Option_Vectors.Append
        (Ext_Opts, Opt.Make_Option ('o', "output", "Output"));

      Basic_Opts := Opt.To_Basic_Options (Ext_Opts);

      Assert (Par.Option_Length (Basic_Opts) = 2,
              "Should have 2 basic options");
   end Test_To_Basic_Options;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Options_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      --  Option creation tests
      S.Add_Test (Caller.Create ("Test_Make_Flag", Test_Make_Flag'Access));
      S.Add_Test (Caller.Create
        ("Test_Make_Negatable_Flag", Test_Make_Negatable_Flag'Access));
      S.Add_Test (Caller.Create
        ("Test_Make_Version_Flag", Test_Make_Version_Flag'Access));
      S.Add_Test (Caller.Create
        ("Test_Make_Help_Flag", Test_Make_Help_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Make_Option", Test_Make_Option'Access));
      S.Add_Test (Caller.Create
        ("Test_Make_Long_Option", Test_Make_Long_Option'Access));
      S.Add_Test (Caller.Create
        ("Test_Make_Multi_Option", Test_Make_Multi_Option'Access));

      --  Alias tests
      S.Add_Test (Caller.Create
        ("Test_Add_Long_Alias", Test_Add_Long_Alias'Access));
      S.Add_Test (Caller.Create
        ("Test_Add_Short_Alias", Test_Add_Short_Alias'Access));
      S.Add_Test (Caller.Create
        ("Test_Matches_Long_Alias", Test_Matches_Long_Alias'Access));
      S.Add_Test (Caller.Create
        ("Test_Matches_Short_Alias", Test_Matches_Short_Alias'Access));

      --  Name matching tests
      S.Add_Test (Caller.Create
        ("Test_Matches_Short", Test_Matches_Short'Access));
      S.Add_Test (Caller.Create
        ("Test_Matches_Long_Case_Insensitive",
         Test_Matches_Long_Case_Insensitive'Access));
      S.Add_Test (Caller.Create
        ("Test_Matches_Negated", Test_Matches_Negated'Access));
      S.Add_Test (Caller.Create
        ("Test_Matches_Any", Test_Matches_Any'Access));

      --  Flag value tests
      S.Add_Test (Caller.Create
        ("Test_Standard_Flag_Value", Test_Standard_Flag_Value'Access));
      S.Add_Test (Caller.Create
        ("Test_Negatable_Flag_Default", Test_Negatable_Flag_Default'Access));
      S.Add_Test (Caller.Create
        ("Test_Negatable_Flag_Set", Test_Negatable_Flag_Set'Access));
      S.Add_Test (Caller.Create
        ("Test_Negatable_Flag_Negated", Test_Negatable_Flag_Negated'Access));

      --  Option value tests
      S.Add_Test (Caller.Create
        ("Test_Single_Option_Value", Test_Single_Option_Value'Access));
      S.Add_Test (Caller.Create
        ("Test_Option_Default_Value", Test_Option_Default_Value'Access));
      S.Add_Test (Caller.Create
        ("Test_Multiple_Option_Values", Test_Multiple_Option_Values'Access));
      S.Add_Test (Caller.Create
        ("Test_Clear_State", Test_Clear_State'Access));

      --  Property tests
      S.Add_Test (Caller.Create
        ("Test_Option_Visibility", Test_Option_Visibility'Access));
      S.Add_Test (Caller.Create
        ("Test_Option_Scope", Test_Option_Scope'Access));
      S.Add_Test (Caller.Create
        ("Test_Deprecated_Option", Test_Deprecated_Option'Access));

      --  Collection tests
      S.Add_Test (Caller.Create
        ("Test_Find_By_Short", Test_Find_By_Short'Access));
      S.Add_Test (Caller.Create
        ("Test_Find_By_Long", Test_Find_By_Long'Access));
      S.Add_Test (Caller.Create
        ("Test_Find_By_Name", Test_Find_By_Name'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Global_Options", Test_Get_Global_Options'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Visible_Options", Test_Get_Visible_Options'Access));

      --  Hierarchical access tests
      S.Add_Test (Caller.Create
        ("Test_Get_Local_Option", Test_Get_Local_Option'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Option_Chain", Test_Get_Option_Chain'Access));

      --  Conversion tests
      S.Add_Test (Caller.Create
        ("Test_To_Basic_Option", Test_To_Basic_Option'Access));
      S.Add_Test (Caller.Create
        ("Test_To_Basic_Options", Test_To_Basic_Options'Access));

      return S;
   end Suite;

end Aclida_Command_Options_Tests;
