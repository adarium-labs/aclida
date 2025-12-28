-------------------------------------------------------------------------------
--  Aclida_Root_Command_Tests - Unit Tests for Root_Command (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Commands.Root_Command;

package body Aclida_Root_Command_Tests is

   use AUnit.Assertions;

   package ST renames Aclida.String_Types;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;

   use type Cmd.Command_Id_Extended;
   use type Root.Root_Command_Access;
   use type Args.Flag_Access;
   use type Ada.Command_Line.Exit_Status;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Check if a string contains a substring
   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Sample handler for testing
   procedure Sample_Handler (Ctx : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Ctx);
   begin
      null;
   end Sample_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Root Command Creation
   ---------------------------------------------------------------------------

   procedure Test_New_Root_Command (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name        => ST.To_String_Type ("myapp"),
         Description => ST.To_String_Type ("My test application"));
   begin
      Assert (R /= null, "Root command should be created");
      Assert (ST.To_Latin_1 (Root.Get_Name (R)) = "myapp",
              "Name should be 'myapp'");
      Assert (ST.To_Latin_1 (Root.Get_Description (R)) = "My test application",
              "Description should match");
   end Test_New_Root_Command;

   procedure Test_Builtin_Help_Flag (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("testapp"),
         Description => ST.Empty_String);
      Help_Flag : Args.Flag_Access;
   begin
      Help_Flag := Root.Get_Help_Flag (R);
      Assert (Help_Flag /= null, "Help flag should be created");
      Assert (ST.To_Latin_1 (Args.Get_Long_Name (Help_Flag)) = "help",
              "Help flag long name should be 'help'");
      Assert (Args.Get_Short_Name (Help_Flag) = 'h',
              "Help flag short name should be 'h'");
   end Test_Builtin_Help_Flag;

   procedure Test_Builtin_Version_Flag (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("testapp"),
         Description => ST.Empty_String);
      Version_Flag : Args.Flag_Access;
   begin
      Version_Flag := Root.Get_Version_Flag (R);
      Assert (Version_Flag /= null, "Version flag should be created");
      Assert (ST.To_Latin_1 (Args.Get_Long_Name (Version_Flag)) = "version",
              "Version flag long name should be 'version'");
      Assert (Args.Get_Short_Name (Version_Flag) = 'V',
              "Version flag short name should be 'V'");
   end Test_Builtin_Version_Flag;

   procedure Test_Root_Command_Accessors (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name        => ST.To_String_Type ("app"),
         Description => ST.To_String_Type ("Description"));
   begin
      --  Test Get_Command_Id returns valid ID
      Assert (Cmd.Command_Id_Extended (Root.Get_Command_Id (R)) /= Cmd.No_Command,
              "Command ID should be valid");

      --  Test Get_Registry returns valid registry
      Assert (Cmd.Has_Root (Root.Get_Registry (R)),
              "Registry should have root command");
   end Test_Root_Command_Accessors;

   ---------------------------------------------------------------------------
   --  Test Cases - Version Metadata
   ---------------------------------------------------------------------------

   procedure Test_Set_Get_Version (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Set_Version (R, ST.To_String_Type ("1.2.3"));
      Assert (ST.To_Latin_1 (Root.Get_Version (R)) = "1.2.3",
              "Version should be '1.2.3'");
   end Test_Set_Get_Version;

   procedure Test_Version_In_Help (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("myapp"),
         Description => ST.Empty_String);
      Help_Text : String (1 .. 1000);
      Last : Natural;
   begin
      Root.Set_Version (R, ST.To_String_Type ("2.0.0"));
      declare
         Generated : constant String := Root.Generate_Help (R);
      begin
         Last := Natural'Min (Generated'Length, Help_Text'Length);
         Help_Text (1 .. Last) := Generated (Generated'First .. Generated'First + Last - 1);
      end;
      Assert (Contains (Help_Text (1 .. Last), "myapp 2.0.0"),
              "Help should include version header");
   end Test_Version_In_Help;

   procedure Test_Empty_Version (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      --  Version starts empty
      Assert (ST.Length (Root.Get_Version (R)) = 0,
              "Initial version should be empty");
   end Test_Empty_Version;

   ---------------------------------------------------------------------------
   --  Test Cases - Author Metadata
   ---------------------------------------------------------------------------

   procedure Test_Add_Author (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Add_Author (R, ST.To_String_Type ("John Doe"));
      declare
         Authors : constant Args.String_Type_Array := Root.Get_Authors (R);
      begin
         Assert (Authors'Length = 1, "Should have 1 author");
         Assert (ST.To_Latin_1 (Authors (Authors'First)) = "John Doe",
                 "Author should be 'John Doe'");
      end;
   end Test_Add_Author;

   procedure Test_Set_Authors (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Input_Authors : constant Args.String_Type_Array (1 .. 2) :=
        [ST.To_String_Type ("Alice"),
         ST.To_String_Type ("Bob")];
   begin
      Root.Set_Authors (R, Input_Authors);
      declare
         Result_Authors : constant Args.String_Type_Array := Root.Get_Authors (R);
      begin
         Assert (Result_Authors'Length = 2, "Should have 2 authors");
      end;
   end Test_Set_Authors;

   procedure Test_Get_Authors (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      --  Initially empty
      declare
         Authors : constant Args.String_Type_Array := Root.Get_Authors (R);
      begin
         Assert (Authors'Length = 0, "Should start with no authors");
      end;
   end Test_Get_Authors;

   procedure Test_Authors_In_Help (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Add_Author (R, ST.To_String_Type ("Jane Smith"));
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Authors:"),
                 "Help should include Authors section");
         Assert (Contains (Help_Text, "Jane Smith"),
                 "Help should include author name");
      end;
   end Test_Authors_In_Help;

   procedure Test_Multiple_Authors (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Add_Author (R, ST.To_String_Type ("Alice"));
      Root.Add_Author (R, ST.To_String_Type ("Bob"));
      Root.Add_Author (R, ST.To_String_Type ("Charlie"));
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Alice"),
                 "Help should include Alice");
         Assert (Contains (Help_Text, "Bob"),
                 "Help should include Bob");
         Assert (Contains (Help_Text, "Charlie"),
                 "Help should include Charlie");
      end;
   end Test_Multiple_Authors;

   ---------------------------------------------------------------------------
   --  Test Cases - Extensible Metadata
   ---------------------------------------------------------------------------

   procedure Test_Set_Metadata (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Set_Metadata (R, ST.To_String_Type ("license"), ST.To_String_Type ("MIT"));
      Assert (Root.Has_Metadata (R, ST.To_String_Type ("license")),
              "Should have 'license' metadata");
   end Test_Set_Metadata;

   procedure Test_Get_Metadata (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Set_Metadata (R, ST.To_String_Type ("repo"), ST.To_String_Type ("github.com/test"));
      Assert (ST.To_Latin_1 (Root.Get_Metadata (R, ST.To_String_Type ("repo"))) =
              "github.com/test",
              "Should get correct metadata value");
   end Test_Get_Metadata;

   procedure Test_Has_Metadata (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Assert (not Root.Has_Metadata (R, ST.To_String_Type ("key")),
              "Should not have non-existent key");
      Root.Set_Metadata (R, ST.To_String_Type ("key"), ST.To_String_Type ("value"));
      Assert (Root.Has_Metadata (R, ST.To_String_Type ("key")),
              "Should have key after setting");
   end Test_Has_Metadata;

   procedure Test_Get_Missing_Metadata (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Assert (ST.Length (Root.Get_Metadata (R, ST.To_String_Type ("missing"))) = 0,
              "Missing metadata should return empty string");
   end Test_Get_Missing_Metadata;

   procedure Test_Overwrite_Metadata (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      Root.Set_Metadata (R, ST.To_String_Type ("key"), ST.To_String_Type ("value1"));
      Root.Set_Metadata (R, ST.To_String_Type ("key"), ST.To_String_Type ("value2"));
      Assert (ST.To_Latin_1 (Root.Get_Metadata (R, ST.To_String_Type ("key"))) = "value2",
              "Metadata should be overwritten");
   end Test_Overwrite_Metadata;

   ---------------------------------------------------------------------------
   --  Test Cases - Help Generation
   ---------------------------------------------------------------------------

   procedure Test_Generate_Help_Basic (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("testcli"),
         Description => ST.To_String_Type ("A test CLI"));
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Help_Text'Length > 0, "Help text should not be empty");
         Assert (Contains (Help_Text, "testcli"),
                 "Help should include command name");
      end;
   end Test_Generate_Help_Basic;

   procedure Test_Help_Usage_Line (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Usage:"),
                 "Help should include Usage line");
         Assert (Contains (Help_Text, "[OPTIONS]"),
                 "Help should include [OPTIONS]");
      end;
   end Test_Help_Usage_Line;

   procedure Test_Help_Options_Section (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Options:"),
                 "Help should include Options section");
         Assert (Contains (Help_Text, "--help"),
                 "Help should include --help");
         Assert (Contains (Help_Text, "--version"),
                 "Help should include --version");
      end;
   end Test_Help_Options_Section;

   procedure Test_Help_For_Subcommand (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub : Cmd.Command := Cmd.Make_Command ("serve", "Start server");
   begin
      Root.Add_Subcommand (R, Sub);

      --  Get help for the subcommand
      declare
         Sub_Id : constant Cmd.Command_Id_Extended :=
           Root.Find_Subcommand (R, ST.To_String_Type ("serve"));
      begin
         Assert (Sub_Id /= Cmd.No_Command, "Should find subcommand");
         declare
            Help_Text : constant String := Root.Generate_Help (R, Cmd.Command_Id (Sub_Id));
         begin
            Assert (Contains (Help_Text, "serve"),
                    "Subcommand help should include 'serve'");
            Assert (Contains (Help_Text, "--help"),
                    "Subcommand help should include --help");
            --  Subcommand should NOT have --version
            Assert (not Contains (Help_Text, "--version"),
                    "Subcommand help should NOT include --version");
         end;
      end;
   end Test_Help_For_Subcommand;

   procedure Test_Help_Subcommands_List (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub1 : Cmd.Command := Cmd.Make_Command ("init", "Initialize");
      Sub2 : Cmd.Command := Cmd.Make_Command ("build", "Build project");
   begin
      Root.Add_Subcommand (R, Sub1);
      Root.Add_Subcommand (R, Sub2);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Commands:"),
                 "Help should include Commands section");
         Assert (Contains (Help_Text, "init"),
                 "Help should list 'init' command");
         Assert (Contains (Help_Text, "build"),
                 "Help should list 'build' command");
         Assert (Contains (Help_Text, "[COMMAND]"),
                 "Usage should include [COMMAND]");
      end;
   end Test_Help_Subcommands_List;

   ---------------------------------------------------------------------------
   --  Test Cases - Subcommand Management
   ---------------------------------------------------------------------------

   procedure Test_Add_Subcommand (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub : Cmd.Command := Cmd.Make_Command ("test", "Run tests");
   begin
      Assert (Root.Subcommand_Count (R) = 0, "Should start with no subcommands");
      Root.Add_Subcommand (R, Sub);
      Assert (Root.Subcommand_Count (R) = 1, "Should have 1 subcommand");
   end Test_Add_Subcommand;

   procedure Test_Find_Subcommand (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy app");
   begin
      Root.Add_Subcommand (R, Sub);

      declare
         Found : constant Cmd.Command_Id_Extended :=
           Root.Find_Subcommand (R, ST.To_String_Type ("deploy"));
      begin
         Assert (Found /= Cmd.No_Command, "Should find 'deploy' subcommand");
      end;

      declare
         Not_Found : constant Cmd.Command_Id_Extended :=
           Root.Find_Subcommand (R, ST.To_String_Type ("unknown"));
      begin
         Assert (Not_Found = Cmd.No_Command, "Should not find 'unknown'");
      end;
   end Test_Find_Subcommand;

   procedure Test_Subcommand_Count (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub1 : Cmd.Command := Cmd.Make_Command ("cmd1", "Command 1");
      Sub2 : Cmd.Command := Cmd.Make_Command ("cmd2", "Command 2");
      Sub3 : Cmd.Command := Cmd.Make_Command ("cmd3", "Command 3");
   begin
      Assert (Root.Subcommand_Count (R) = 0, "Should start at 0");
      Root.Add_Subcommand (R, Sub1);
      Assert (Root.Subcommand_Count (R) = 1, "Should be 1 after first add");
      Root.Add_Subcommand (R, Sub2);
      Assert (Root.Subcommand_Count (R) = 2, "Should be 2 after second add");
      Root.Add_Subcommand (R, Sub3);
      Assert (Root.Subcommand_Count (R) = 3, "Should be 3 after third add");
   end Test_Subcommand_Count;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   procedure Test_Set_Root_Handler (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
   begin
      --  Just test that it doesn't raise an exception
      Root.Set_Handler (R, Sample_Handler'Access);
      Assert (True, "Setting root handler should succeed");
   end Test_Set_Root_Handler;

   procedure Test_Set_Subcommand_Handler (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command
        (Name => ST.To_String_Type ("app"),
         Description => ST.Empty_String);
      Sub : Cmd.Command := Cmd.Make_Command ("cmd", "A command");
   begin
      Root.Add_Subcommand (R, Sub);
      declare
         Sub_Id : constant Cmd.Command_Id_Extended :=
           Root.Find_Subcommand (R, ST.To_String_Type ("cmd"));
      begin
         Assert (Sub_Id /= Cmd.No_Command, "Should find subcommand");
         Root.Set_Handler (R, Cmd.Command_Id (Sub_Id), Sample_Handler'Access);
         Assert (True, "Setting subcommand handler should succeed");
      end;
   end Test_Set_Subcommand_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Exit Codes
   ---------------------------------------------------------------------------

   procedure Test_Exit_Code_Constants (T : in out Root_Command_Test) is
      pragma Unreferenced (T);
   begin
      Assert (Root.Exit_Success = 0, "Exit_Success should be 0");
      Assert (Root.Exit_Failure = 1, "Exit_Failure should be 1");
      Assert (Root.Exit_Usage_Error = 2, "Exit_Usage_Error should be 2");
      Assert (Root.Exit_Internal = 3, "Exit_Internal should be 3");
   end Test_Exit_Code_Constants;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Root_Command_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      --  Root command creation tests
      S.Add_Test (Caller.Create
        ("Test_New_Root_Command", Test_New_Root_Command'Access));
      S.Add_Test (Caller.Create
        ("Test_Builtin_Help_Flag", Test_Builtin_Help_Flag'Access));
      S.Add_Test (Caller.Create
        ("Test_Builtin_Version_Flag", Test_Builtin_Version_Flag'Access));
      S.Add_Test (Caller.Create
        ("Test_Root_Command_Accessors", Test_Root_Command_Accessors'Access));

      --  Version metadata tests
      S.Add_Test (Caller.Create
        ("Test_Set_Get_Version", Test_Set_Get_Version'Access));
      S.Add_Test (Caller.Create
        ("Test_Version_In_Help", Test_Version_In_Help'Access));
      S.Add_Test (Caller.Create
        ("Test_Empty_Version", Test_Empty_Version'Access));

      --  Author metadata tests
      S.Add_Test (Caller.Create
        ("Test_Add_Author", Test_Add_Author'Access));
      S.Add_Test (Caller.Create
        ("Test_Set_Authors", Test_Set_Authors'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Authors", Test_Get_Authors'Access));
      S.Add_Test (Caller.Create
        ("Test_Authors_In_Help", Test_Authors_In_Help'Access));
      S.Add_Test (Caller.Create
        ("Test_Multiple_Authors", Test_Multiple_Authors'Access));

      --  Extensible metadata tests
      S.Add_Test (Caller.Create
        ("Test_Set_Metadata", Test_Set_Metadata'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Metadata", Test_Get_Metadata'Access));
      S.Add_Test (Caller.Create
        ("Test_Has_Metadata", Test_Has_Metadata'Access));
      S.Add_Test (Caller.Create
        ("Test_Get_Missing_Metadata", Test_Get_Missing_Metadata'Access));
      S.Add_Test (Caller.Create
        ("Test_Overwrite_Metadata", Test_Overwrite_Metadata'Access));

      --  Help generation tests
      S.Add_Test (Caller.Create
        ("Test_Generate_Help_Basic", Test_Generate_Help_Basic'Access));
      S.Add_Test (Caller.Create
        ("Test_Help_Usage_Line", Test_Help_Usage_Line'Access));
      S.Add_Test (Caller.Create
        ("Test_Help_Options_Section", Test_Help_Options_Section'Access));
      S.Add_Test (Caller.Create
        ("Test_Help_For_Subcommand", Test_Help_For_Subcommand'Access));
      S.Add_Test (Caller.Create
        ("Test_Help_Subcommands_List", Test_Help_Subcommands_List'Access));

      --  Subcommand management tests
      S.Add_Test (Caller.Create
        ("Test_Add_Subcommand", Test_Add_Subcommand'Access));
      S.Add_Test (Caller.Create
        ("Test_Find_Subcommand", Test_Find_Subcommand'Access));
      S.Add_Test (Caller.Create
        ("Test_Subcommand_Count", Test_Subcommand_Count'Access));

      --  Handler registration tests
      S.Add_Test (Caller.Create
        ("Test_Set_Root_Handler", Test_Set_Root_Handler'Access));
      S.Add_Test (Caller.Create
        ("Test_Set_Subcommand_Handler", Test_Set_Subcommand_Handler'Access));

      --  Exit code tests
      S.Add_Test (Caller.Create
        ("Test_Exit_Code_Constants", Test_Exit_Code_Constants'Access));

      return S;
   end Suite;

end Aclida_Root_Command_Tests;
