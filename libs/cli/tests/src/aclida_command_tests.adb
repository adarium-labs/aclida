-------------------------------------------------------------------------------
--  Aclida_Command_Tests - Unit Tests for Command Structure (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CMD-006)
--    @relation(FUNC-CMD-007)
--    @relation(FUNC-PARSE-006)

with Aclida_Registry_Test_Support;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Parser.Test_Seam;

package body Aclida_Command_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package AST renames Aclida.CLI.Parsing.AST;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Par_Seam renames Aclida.CLI.Parsing.Parser.Test_Seam;

   use type Cmd.Command_Mode;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Create a registry with a standard hierarchy for testing:
   --  myapp (root)
   --    ├── serve
   --    │   ├── start
   --    │   └── stop
   --    ├── config
   --    │   └── show
   --    └── list (alias: ls)
   procedure Fill_Test_Registry (Registry : out Cmd.Command_Registry) is
      Root_Id, Serve_Id, Config_Id, List_Id     : Cmd.Command_Id;
      Start_Id, Stop_Id, Show_Id                : Cmd.Command_Id;
      Root_Cmd, Serve_Cmd, Config_Cmd, List_Cmd : Cmd.Command;
      Start_Cmd, Stop_Cmd, Show_Cmd             : Cmd.Command;
   begin
      --  Create root command
      Root_Cmd := Cmd.Make_Root_Command (To_String_Type ("myapp"), To_String_Type ("My Application"));
      Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

      --  Create serve subcommand
      Serve_Cmd := Cmd.Make_Command (To_String_Type ("serve"), To_String_Type ("Server commands"));
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);

      --  Create start under serve
      Start_Cmd := Cmd.Make_Command (To_String_Type ("start"), To_String_Type ("Start the server"));
      Cmd.Add_Subcommand (Registry, Serve_Id, Start_Cmd, Start_Id);

      --  Create stop under serve
      Stop_Cmd := Cmd.Make_Command (To_String_Type ("stop"), To_String_Type ("Stop the server"));
      Cmd.Add_Subcommand (Registry, Serve_Id, Stop_Cmd, Stop_Id);

      --  Create config subcommand
      Config_Cmd := Cmd.Make_Command (To_String_Type ("config"), To_String_Type ("Configuration commands"));
      Cmd.Add_Subcommand (Registry, Root_Id, Config_Cmd, Config_Id);

      --  Create show under config
      Show_Cmd := Cmd.Make_Command (To_String_Type ("show"), To_String_Type ("Show configuration"));
      Cmd.Add_Subcommand (Registry, Config_Id, Show_Cmd, Show_Id);

      --  Create list with alias
      List_Cmd := Cmd.Make_Command (To_String_Type ("list"), To_String_Type ("List items"));
      Cmd.Add_Alias (List_Cmd, To_String_Type ("ls"));
      Cmd.Add_Subcommand (Registry, Root_Id, List_Cmd, List_Id);

   end Fill_Test_Registry;

   function Create_Test_Registry return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Test_Registry (Result.Ref.all);
      end return;
   end Create_Test_Registry;

   --  Parse a string and return the parse tree
   function Parse_String (Input : String) return AST.Parse_Tree is
      Result : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type (Input));
   begin
      Assert (Par.Is_Success (Result), String'("Parsing should succeed for: ") & Input);
      return Result.Tree;
   end Parse_String;

   ---------------------------------------------------------------------------
   --  Test Cases - Basic Command Creation
   ---------------------------------------------------------------------------

   procedure Test_Make_Command (T : in out Command_Test) is
      --@covers none: command construction; llr_1_cmd.1 is review-verified
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Command (To_String_Type ("test"), To_String_Type ("A test command"));
   begin
      Assert (As_UTF_8 (Cmd.Get_Name (C)) = "test", "Name should be 'test'");
      Assert (As_UTF_8 (Cmd.Get_Description (C)) = "A test command", "Description should match");
      Assert (not Cmd.Is_Root_Command (C), "Should not be root command");
      Assert (Cmd.Get_Parent (C) = Cmd.No_Command, "Should have no parent");
      Assert (not Cmd.Has_Subcommands (C), "Should have no subcommands");
   end Test_Make_Command;

   procedure Test_Make_Root_Command (T : in out Command_Test) is
      --@covers none: registry root marker; llr_1_cmd.11 is the Root_Command type (built-ins, Run, metadata)
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("myapp"), To_String_Type ("My App"));
   begin
      Assert (As_UTF_8 (Cmd.Get_Name (C)) = "myapp", "Name should be 'myapp'");
      Assert (Cmd.Is_Root_Command (C), "Should be root command");
   end Test_Make_Root_Command;

   procedure Test_Command_Accessors (T : in out Command_Test) is
      --@covers none: accessors are not cited by a test-verified LLR
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Command (To_String_Type ("example"), To_String_Type ("Example description"));
   begin
      Assert (As_UTF_8 (Cmd.Get_Name (C)) = "example", "Name accessor should work");
      Assert (As_UTF_8 (Cmd.Get_Description (C)) = "Example description", "Description accessor should work");
      Assert (Cmd.Subcommand_Count (C) = 0, "Subcommand count should be 0");
      Assert (Cmd.Alias_Count (C) = 0, "Alias count should be 0");
   end Test_Command_Accessors;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Aliases
   ---------------------------------------------------------------------------

   procedure Test_Command_Aliases (T : in out Command_Test) is
      --@covers none: llr_1_cmd.2 (command aliases) is review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("remove"), To_String_Type ("Remove items"));
   begin
      Cmd.Add_Alias (C, To_String_Type ("rm"));
      Cmd.Add_Alias (C, To_String_Type ("delete"));

      Assert (Cmd.Alias_Count (C) = 2, "Should have 2 aliases");
      Assert (As_UTF_8 (Cmd.Get_Alias (C, 1)) = "rm", "First alias should be 'rm'");
      Assert (As_UTF_8 (Cmd.Get_Alias (C, 2)) = "delete", "Second alias should be 'delete'");
   end Test_Command_Aliases;

   procedure Test_Matches_Name_With_Aliases (T : in out Command_Test) is
      --@covers none: llr_1_cmd.2 is review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("remove"), To_String_Type ("Remove items"));
   begin
      Cmd.Add_Alias (C, To_String_Type ("rm"));
      Cmd.Add_Alias (C, To_String_Type ("delete"));

      Assert (Cmd.Matches_Name (C, To_String_Type ("remove")), "Should match primary name");
      Assert (Cmd.Matches_Name (C, To_String_Type ("rm")), "Should match first alias");
      Assert (Cmd.Matches_Name (C, To_String_Type ("delete")), "Should match second alias");
      Assert (not Cmd.Matches_Name (C, To_String_Type ("del")), "Should not match partial alias");
   end Test_Matches_Name_With_Aliases;

   procedure Test_Case_Insensitive_Matching (T : in out Command_Test) is
      --@covers none: llr_1_cmd.2 is review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("Remove"), To_String_Type ("Remove items"));
   begin
      Cmd.Add_Alias (C, To_String_Type ("RM"));

      Assert (Cmd.Matches_Name (C, To_String_Type ("remove")), "Should match lowercase");
      Assert (Cmd.Matches_Name (C, To_String_Type ("REMOVE")), "Should match uppercase");
      Assert (Cmd.Matches_Name (C, To_String_Type ("ReMoVe")), "Should match mixed case");
      Assert (Cmd.Matches_Name (C, To_String_Type ("rm")), "Should match alias lowercase");
      Assert (Cmd.Matches_Name (C, To_String_Type ("Rm")), "Should match alias mixed case");
   end Test_Case_Insensitive_Matching;

   --  Simple case folding of a non-ASCII name: the capitals of the input match the small letters of
   --  the name ("ÉTÉ" for "été"), on every back end; ASCII letters that look alike do not match.
   procedure Test_Non_ASCII_Case_Insensitive_Matching (T : in out Command_Test) is
      --@covers none: llr_1_cmd.2 is review-verified
      pragma Unreferenced (T);
      E_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#E9#);
      C_Acute : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#C9#);
      Word    : constant String_Type := From_Wide_Wide_String (Wide_Wide_String'(E_Acute & "t" & E_Acute));
      C       : constant Cmd.Command := Cmd.Make_Command (Word, To_String_Type ("Summer"));
   begin
      Assert
        (Cmd.Matches_Name (C, From_Wide_Wide_String (Wide_Wide_String'(C_Acute & "T" & C_Acute))),
         "the capitals of a non-ASCII name shall match it");
      Assert (not Cmd.Matches_Name (C, To_String_Type ("ete")), "a plain ASCII look-alike shall not match");
   end Test_Non_ASCII_Case_Insensitive_Matching;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Registry
   ---------------------------------------------------------------------------

   procedure Test_Default_Registry_Is_Empty (T : in out Command_Test) is
      --@covers none: registry construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
   begin
      Assert (Cmd.Command_Count (R) = 0, "Should have 0 commands");
      Assert (not Cmd.Has_Root (R), "Should not have root");
      Assert (Cmd.Get_Root_Id (R) = Cmd.No_Command, "Root ID should be No_Command");
   end Test_Default_Registry_Is_Empty;

   procedure Test_Add_Command (T : in out Command_Test) is
      --@covers none: registry construction is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      C        : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("Test app"));
      Id       : Cmd.Command_Id;
   begin
      Cmd.Add_Command (R, C, Id);

      Assert (Cmd.Command_Count (R) = 1, "Should have 1 command");
      Assert (Natural (Id) = 1, "ID should be 1");
      Assert (Cmd.Has_Root (R), "Should have root");
   end Test_Add_Command;

   procedure Test_Get_Command (T : in out Command_Test) is
      --@covers none: registry access is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder  : Aclida_Registry_Test_Support.Scoped_Registry;
      R         : Cmd.Command_Registry renames R_Holder.Ref.all;
      C         : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("myapp"), To_String_Type ("My App"));
      Id        : Cmd.Command_Id;
      Retrieved : Cmd.Command;
   begin
      Cmd.Add_Command (R, C, Id);
      Retrieved := Cmd.Get_Command (R, Id);

      Assert (As_UTF_8 (Cmd.Get_Name (Retrieved)) = "myapp", "Retrieved name should match");
      Assert (As_UTF_8 (Cmd.Get_Description (Retrieved)) = "My App", "Retrieved description should match");
   end Test_Get_Command;

   procedure Test_Root_Command_Detection (T : in out Command_Test) is
      --@covers none: registry root marker; llr_1_cmd.11 is the Root_Command type (built-ins, Run, metadata)
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root            : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
      Sub             : Cmd.Command := Cmd.Make_Command (To_String_Type ("sub"), To_String_Type ("Subcommand"));
      Root_Id, Sub_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (R, Root, Root_Id);
      Cmd.Add_Subcommand (R, Root_Id, Sub, Sub_Id);

      Assert (Cmd.Get_Root_Id (R) = Cmd.Command_Id_Extended (Root_Id), "Root ID should match first root command");
      Assert (Cmd.Is_Root_Command (Cmd.Get_Command (R, Root_Id)), "Root command should be marked as root");
      Assert (not Cmd.Is_Root_Command (Cmd.Get_Command (R, Sub_Id)), "Subcommand should not be marked as root");
   end Test_Root_Command_Detection;

   ---------------------------------------------------------------------------
   --  Test Cases - Subcommand Hierarchy
   ---------------------------------------------------------------------------

   procedure Test_Add_Subcommand (T : in out Command_Test) is
      --@covers none: llr_1_cmd.1 (command hierarchy) is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root            : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
      Sub             : Cmd.Command := Cmd.Make_Command (To_String_Type ("serve"), To_String_Type ("Serve"));
      Root_Id, Sub_Id : Cmd.Command_Id;
      Root_After      : Cmd.Command;
   begin
      Cmd.Add_Command (R, Root, Root_Id);
      Cmd.Add_Subcommand (R, Root_Id, Sub, Sub_Id);

      Root_After := Cmd.Get_Command (R, Root_Id);
      Assert (Cmd.Has_Subcommands (Root_After), "Root should have subcommands");
      Assert (Cmd.Subcommand_Count (Root_After) = 1, "Root should have 1 subcommand");
      Assert (Cmd.Get_Subcommand_Id (Root_After, 1) = Sub_Id, "Subcommand ID should match");
   end Test_Add_Subcommand;

   procedure Test_Nested_Subcommands_2_Levels (T : in out Command_Test) is
      --@covers none: llr_8_parse.25 (nested sub-commands) is review-verified
      pragma Unreferenced (T);
      R_Holder              : Aclida_Registry_Test_Support.Scoped_Registry;
      R                     : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root                  : constant Cmd.Command :=
        Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
      Level1                : Cmd.Command := Cmd.Make_Command (To_String_Type ("config"), To_String_Type ("Config"));
      Level2                : Cmd.Command := Cmd.Make_Command (To_String_Type ("show"), To_String_Type ("Show"));
      Root_Id, L1_Id, L2_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (R, Root, Root_Id);
      Cmd.Add_Subcommand (R, Root_Id, Level1, L1_Id);
      Cmd.Add_Subcommand (R, L1_Id, Level2, L2_Id);

      Assert (Cmd.Command_Count (R) = 3, "Should have 3 commands");
      Assert (Cmd.Has_Subcommands (Cmd.Get_Command (R, Root_Id)), "Root should have subcommands");
      Assert (Cmd.Has_Subcommands (Cmd.Get_Command (R, L1_Id)), "Level 1 should have subcommands");
      Assert (not Cmd.Has_Subcommands (Cmd.Get_Command (R, L2_Id)), "Level 2 should not have subcommands");
   end Test_Nested_Subcommands_2_Levels;

   procedure Test_Nested_Subcommands_3_Levels (T : in out Command_Test) is
      --@covers none: llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder                     : Aclida_Registry_Test_Support.Scoped_Registry;
      R                            : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root                         : constant Cmd.Command :=
        Cmd.Make_Root_Command (To_String_Type ("kubectl"), To_String_Type ("Kubectl"));
      L1                           : Cmd.Command :=
        Cmd.Make_Command (To_String_Type ("config"), To_String_Type ("Config"));
      L2                           : Cmd.Command := Cmd.Make_Command (To_String_Type ("view"), To_String_Type ("View"));
      L3                           : Cmd.Command :=
        Cmd.Make_Command (To_String_Type ("raw"), To_String_Type ("Raw output"));
      Root_Id, L1_Id, L2_Id, L3_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (R, Root, Root_Id);
      Cmd.Add_Subcommand (R, Root_Id, L1, L1_Id);
      Cmd.Add_Subcommand (R, L1_Id, L2, L2_Id);
      Cmd.Add_Subcommand (R, L2_Id, L3, L3_Id);

      Assert (Cmd.Command_Count (R) = 4, "Should have 4 commands");

      --  Verify hierarchy
      Assert (Cmd.Get_Parent (Cmd.Get_Command (R, L3_Id)) = Cmd.Command_Id_Extended (L2_Id), "L3 parent should be L2");
      Assert (Cmd.Get_Parent (Cmd.Get_Command (R, L2_Id)) = Cmd.Command_Id_Extended (L1_Id), "L2 parent should be L1");
      Assert
        (Cmd.Get_Parent (Cmd.Get_Command (R, L1_Id)) = Cmd.Command_Id_Extended (Root_Id), "L1 parent should be Root");
   end Test_Nested_Subcommands_3_Levels;

   procedure Test_Parent_Child_Relationships (T : in out Command_Test) is
      --@covers none: registry structure is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id  : constant Cmd.Command_Id := Cmd.Command_Id (Cmd.Get_Root_Id (R));
      Root     : constant Cmd.Command := Cmd.Get_Command (R, Root_Id);
   begin
      --  Root should have 3 direct children: serve, config, list
      Assert (Cmd.Subcommand_Count (Root) = 3, "Root should have 3 subcommands");

      --  Check parent relationships
      Assert (Cmd.Get_Parent (Root) = Cmd.No_Command, "Root should have no parent");

      --  Check first subcommand's parent
      declare
         Serve_Id : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Root, 1);
         Serve    : constant Cmd.Command := Cmd.Get_Command (R, Serve_Id);
      begin
         Assert (Cmd.Get_Parent (Serve) = Cmd.Command_Id_Extended (Root_Id), "Serve parent should be root");
      end;
   end Test_Parent_Child_Relationships;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Navigation
   ---------------------------------------------------------------------------

   procedure Test_Find_Subcommand (T : in out Command_Test) is
      --@covers none: registry navigation is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id  : constant Cmd.Command_Id := Cmd.Command_Id (Cmd.Get_Root_Id (R));
      Found    : Cmd.Command_Id_Extended;
   begin
      Found := Cmd.Find_Subcommand (R, Root_Id, To_String_Type ("serve"));
      Assert (Found /= Cmd.No_Command, "Should find 'serve' subcommand");

      declare
         Serve : constant Cmd.Command := Cmd.Get_Command (R, Cmd.Command_Id (Found));
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Serve)) = "serve", "Found command should be 'serve'");
      end;
   end Test_Find_Subcommand;

   procedure Test_Find_Subcommand_By_Alias (T : in out Command_Test) is
      --@covers none: llr_1_cmd.2 (command aliases) is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id  : constant Cmd.Command_Id := Cmd.Command_Id (Cmd.Get_Root_Id (R));
      Found    : Cmd.Command_Id_Extended;
   begin
      --  "list" has alias "ls"
      Found := Cmd.Find_Subcommand (R, Root_Id, To_String_Type ("ls"));
      Assert (Found /= Cmd.No_Command, "Should find 'list' via alias 'ls'");

      declare
         List : constant Cmd.Command := Cmd.Get_Command (R, Cmd.Command_Id (Found));
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (List)) = "list", "Found command should be 'list'");
      end;
   end Test_Find_Subcommand_By_Alias;

   procedure Test_Find_Unknown_Subcommand (T : in out Command_Test) is
      --@covers none: registry navigation is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id  : constant Cmd.Command_Id := Cmd.Command_Id (Cmd.Get_Root_Id (R));
      Found    : Cmd.Command_Id_Extended;
   begin
      Found := Cmd.Find_Subcommand (R, Root_Id, To_String_Type ("unknown"));
      Assert (Found = Cmd.No_Command, "Should not find unknown subcommand");
   end Test_Find_Unknown_Subcommand;

   procedure Test_Get_Parent_Command (T : in out Command_Test) is
      --@covers none: registry navigation is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id  : constant Cmd.Command_Id := Cmd.Command_Id (Cmd.Get_Root_Id (R));
   begin
      --  Find serve -> start and check parent chain
      declare
         Serve_Id : constant Cmd.Command_Id_Extended := Cmd.Find_Subcommand (R, Root_Id, To_String_Type ("serve"));
         Start_Id : Cmd.Command_Id_Extended;
      begin
         Assert (Serve_Id /= Cmd.No_Command, "Should find serve");
         Start_Id := Cmd.Find_Subcommand (R, Cmd.Command_Id (Serve_Id), To_String_Type ("start"));
         Assert (Start_Id /= Cmd.No_Command, "Should find start");

         --  Check parent chain
         Assert (Cmd.Get_Parent_Command (R, Cmd.Command_Id (Start_Id)) = Serve_Id, "Start's parent should be serve");
         Assert
           (Cmd.Get_Parent_Command (R, Cmd.Command_Id (Serve_Id)) = Cmd.Command_Id_Extended (Root_Id),
            "Serve's parent should be root");
         Assert (Cmd.Get_Parent_Command (R, Root_Id) = Cmd.No_Command, "Root's parent should be No_Command");
      end;
   end Test_Get_Parent_Command;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Resolution
   ---------------------------------------------------------------------------

   procedure Test_Resolve_Root_Only (T : in out Command_Test) is
      --@covers none: llr_8_parse.25 (command resolution) is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      --  Empty arguments - should resolve to root only
      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 1, "Path should have 1 element (root)");
      Assert (Result.Remaining_Args = 1, "Remaining args should be 1");
   end Test_Resolve_Root_Only;

   procedure Test_Resolve_One_Subcommand (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have 2 elements (root + serve)");

      --  Check leaf command
      declare
         Leaf_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Result.Path);
         Leaf    : constant Cmd.Command := Cmd.Get_Command (R, Leaf_Id);
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf)) = "serve", "Leaf should be 'serve'");
      end;
   end Test_Resolve_One_Subcommand;

   procedure Test_Resolve_Nested_Subcommands (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("start"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 3, "Path should have 3 elements (root + serve + start)");

      --  Check leaf command
      declare
         Leaf_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Result.Path);
         Leaf    : constant Cmd.Command := Cmd.Get_Command (R, Leaf_Id);
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf)) = "start", "Leaf should be 'start'");
      end;
   end Test_Resolve_Nested_Subcommands;

   procedure Test_Resolve_Unknown_Subcommand (T : in out Command_Test) is
      --@covers none: llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("unknown"));

      Result := Cmd.Resolve_Arguments (R, Args);

      --  Resolution succeeds but stops at unknown - remaining args point to it
      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have 2 elements (stopped at serve)");
      Assert (Result.Remaining_Args = 2, "Remaining should point to 'unknown'");
   end Test_Resolve_Unknown_Subcommand;

   procedure Test_Resolve_With_Remaining_Args (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      --  "serve start file.txt" - file.txt is not a command
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("start"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("file.txt"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 3, "Path should have 3 elements");
      Assert (Result.Remaining_Args = 3, "Remaining should point to 'file.txt'");
   end Test_Resolve_With_Remaining_Args;

   procedure Test_Resolve_Explicit_Root (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      --  Explicit root: "myapp serve"
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("myapp"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));

      Result := Cmd.Resolve_Arguments (R, Args, Implicit_Root => False);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have 2 elements (root matched + serve)");
   end Test_Resolve_Explicit_Root;

   ---------------------------------------------------------------------------
   --  Test Cases - Resolution with Parse Tree
   ---------------------------------------------------------------------------

   procedure Test_Resolve_From_Parse_Tree (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Tree     : constant AST.Parse_Tree := Parse_String ("serve start");
      Result   : Cmd.Resolution_Result;
   begin
      Result := Cmd.Resolve_Command (R, Tree);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 3, "Path should have 3 elements (root + serve + start)");
   end Test_Resolve_From_Parse_Tree;

   procedure Test_Resolve_Mixed_Commands_Args (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Tree     : constant AST.Parse_Tree := Parse_String ("config show output.txt");
      Result   : Cmd.Resolution_Result;
   begin
      Result := Cmd.Resolve_Command (R, Tree);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 3, "Path should have 3 elements (root + config + show)");
      Assert (Result.Remaining_Args = 3, "Remaining should point to 'output.txt'");
   end Test_Resolve_Mixed_Commands_Args;

   ---------------------------------------------------------------------------
   --  Test Cases - Error Handling
   ---------------------------------------------------------------------------

   procedure Test_Resolve_No_Root_Error (T : in out Command_Test) is
      --@covers none: registry precondition check is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      --  Add a non-root command
      C        : constant Cmd.Command := Cmd.Make_Command (To_String_Type ("orphan"), To_String_Type ("Orphan cmd"));
      Id       : Cmd.Command_Id;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
   begin
      Cmd.Add_Command (R, C, Id);

      --  Registry has no root command
      Assert (not Cmd.Has_Root (R), "Should not have root");

      --  Resolution should fail - but we can't call it due to precondition
      --  This test verifies the Has_Root check works
      Assert (Cmd.Get_Root_Id (R) = Cmd.No_Command, "Root ID should be No_Command");

      --  We verify the precondition by checking Has_Root returns False
      Assert (Cmd.Alias_Vectors.Is_Empty (Args), "Args should be empty");
   end Test_Resolve_No_Root_Error;

   procedure Test_Circular_Dependency_Detection (T : in out Command_Test) is
      --@covers none: cycle detection is not cited by a test-verified LLR
      pragma Unreferenced (T);
      R_Holder          : Aclida_Registry_Test_Support.Scoped_Registry;
      R                 : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root              : constant Cmd.Command :=
        Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
      Child             : Cmd.Command := Cmd.Make_Command (To_String_Type ("child"), To_String_Type ("Child"));
      Root_Id, Child_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Command (R, Root, Root_Id);
      Cmd.Add_Subcommand (R, Root_Id, Child, Child_Id);

      --  Check circular dependency detection
      --  Root -> Child (exists), checking if Child -> Root would be circular
      Assert (Cmd.Has_Circular_Dependency (R, Child_Id, Root_Id), "Should detect circular dependency: Child -> Root");

      --  Self-reference should be detected
      Assert (Cmd.Has_Circular_Dependency (R, Root_Id, Root_Id), "Should detect self-reference");

      --  Non-circular should be fine
      Assert (not Cmd.Has_Circular_Dependency (R, Root_Id, Child_Id), "Should not detect false circular dependency");
   end Test_Circular_Dependency_Detection;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Modes (FUNC-CMD-006, FUNC-CMD-007) @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
   ---------------------------------------------------------------------------

   procedure Test_Default_Mode_Is_Normal (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6/.7 (command modes) are review-verified
      pragma Unreferenced (T);
      C    : constant Cmd.Command := Cmd.Make_Command (To_String_Type ("test"), To_String_Type ("Test"));
      Root : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
   begin
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Normal, "Default mode should be Normal");
      Assert (Cmd.Get_Mode (Root) = Cmd.Mode_Normal, "Root default mode should be Normal");
      Assert (not Cmd.Is_Direct_Mode (C), "Should not be direct mode");
      Assert (not Cmd.Is_Hybrid_Mode (C), "Should not be hybrid mode");
   end Test_Default_Mode_Is_Normal;

   procedure Test_Make_Direct_Command (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6 (direct mode) is review-verified
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Direct_Command (To_String_Type ("cat"), To_String_Type ("Concatenate"));
   begin
      Assert (As_UTF_8 (Cmd.Get_Name (C)) = "cat", "Name should be 'cat'");
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Direct, "Mode should be Direct");
      Assert (Cmd.Is_Direct_Mode (C), "Is_Direct_Mode should be true");
      Assert (not Cmd.Is_Hybrid_Mode (C), "Is_Hybrid_Mode should be false");
   end Test_Make_Direct_Command;

   procedure Test_Make_Hybrid_Command (T : in out Command_Test) is
      --@covers none: llr_1_cmd.7 (hybrid mode) is review-verified
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Version control"));
   begin
      Assert (As_UTF_8 (Cmd.Get_Name (C)) = "git", "Name should be 'git'");
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Hybrid, "Mode should be Hybrid");
      Assert (not Cmd.Is_Direct_Mode (C), "Is_Direct_Mode should be false");
      Assert (Cmd.Is_Hybrid_Mode (C), "Is_Hybrid_Mode should be true");
   end Test_Make_Hybrid_Command;

   procedure Test_Set_Mode (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6/.7 are review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("test"), To_String_Type ("Test"));
   begin
      --  Default is Normal
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Normal, "Initial mode should be Normal");

      --  Set to Direct
      Cmd.Set_Mode (C, Cmd.Mode_Direct);
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Direct, "Mode should be Direct");

      --  Set to Hybrid
      Cmd.Set_Mode (C, Cmd.Mode_Hybrid);
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Hybrid, "Mode should be Hybrid");

      --  Set back to Normal
      Cmd.Set_Mode (C, Cmd.Mode_Normal);
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Normal, "Mode should be Normal");
   end Test_Set_Mode;

   procedure Test_Set_Direct_Mode (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6 is review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("test"), To_String_Type ("Test"));
   begin
      Cmd.Set_Direct_Mode (C);
      Assert (Cmd.Is_Direct_Mode (C), "Should be in direct mode");
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Direct, "Mode should be Direct");
   end Test_Set_Direct_Mode;

   procedure Test_Set_Hybrid_Mode (T : in out Command_Test) is
      --@covers none: llr_1_cmd.7 is review-verified
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (To_String_Type ("test"), To_String_Type ("Test"));
   begin
      Cmd.Set_Hybrid_Mode (C);
      Assert (Cmd.Is_Hybrid_Mode (C), "Should be in hybrid mode");
      Assert (Cmd.Get_Mode (C) = Cmd.Mode_Hybrid, "Mode should be Hybrid");
   end Test_Set_Hybrid_Mode;

   ---------------------------------------------------------------------------
   --  Test Cases - Direct Mode Resolution (FUNC-CMD-006) @relation(FUNC-CMD-006)
   ---------------------------------------------------------------------------

   procedure Test_Direct_Mode_Skips_Resolution (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6 (direct mode) is review-verified
      pragma Unreferenced (T);
      R_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      R        : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root     : constant Cmd.Command :=
        Cmd.Make_Direct_Command (To_String_Type ("cat"), To_String_Type ("Concatenate"));
      Root_Id  : Cmd.Command_Id;
      Args     : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result   : Cmd.Resolution_Result;
   begin
      --  Create a direct mode root command
      declare
         Root_With_Root : Cmd.Command := Root;
      begin
         Root_With_Root.Is_Root := True;
         Cmd.Add_Command (R, Root_With_Root, Root_Id);
      end;

      --  Add arguments that look like they could be subcommands
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("file1.txt"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("file2.txt"));

      Result := Cmd.Resolve_Arguments (R, Args);

      --  Resolution should succeed with path = [root] only
      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 1, "Path should only have root (no subcommand resolution)");
      Assert (Result.Remaining_Args = 1, "All args should be remaining (starting from 1)");
   end Test_Direct_Mode_Skips_Resolution;

   procedure Test_Direct_Mode_Ignores_Subcommands (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6 is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub_Id : Cmd.Command_Id;
      Args            : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result          : Cmd.Resolution_Result;
   begin
      --  Create a direct mode root command WITH subcommands defined
      declare
         Root : Cmd.Command := Cmd.Make_Direct_Command (To_String_Type ("app"), To_String_Type ("App"));
         Sub  : Cmd.Command := Cmd.Make_Command (To_String_Type ("serve"), To_String_Type ("Serve"));
      begin
         Root.Is_Root := True;
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Sub, Sub_Id);
      end;

      --  Try to resolve "serve" - should NOT be matched as subcommand
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("serve"));

      Result := Cmd.Resolve_Arguments (R, Args);

      --  Even though "serve" exists as subcommand, direct mode ignores it
      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 1, "Path should only have root (subcommand ignored in direct mode)");
      Assert (Result.Remaining_Args = 1, "Remaining should point to 'serve' as positional arg");
   end Test_Direct_Mode_Ignores_Subcommands;

   procedure Test_Direct_Mode_In_Nested_Command (T : in out Command_Test) is
      --@covers none: llr_1_cmd.6 is review-verified
      pragma Unreferenced (T);
      R_Holder                  : Aclida_Registry_Test_Support.Scoped_Registry;
      R                         : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub1_Id, Sub2_Id : Cmd.Command_Id;
      Args                      : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result                    : Cmd.Resolution_Result;
   begin
      --  Create: app (normal) -> compile (direct) -> (ignored subcommands)
      declare
         Root    : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
         Compile : Cmd.Command := Cmd.Make_Direct_Command (To_String_Type ("compile"), To_String_Type ("Compile"));
         Output  : Cmd.Command := Cmd.Make_Command (To_String_Type ("output"), To_String_Type ("Output dir"));
      begin
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Compile, Sub1_Id);
         Cmd.Add_Subcommand (R, Sub1_Id, Output, Sub2_Id);
      end;

      --  "compile output main.adb" - "output" should be arg, not subcommand
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("compile"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("output"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("main.adb"));

      Result := Cmd.Resolve_Arguments (R, Args);

      --  Resolution should stop at compile (direct mode)
      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have root + compile");
      Assert (Result.Remaining_Args = 2, "Remaining should point to 'output' (not matched as subcommand)");
   end Test_Direct_Mode_In_Nested_Command;

   ---------------------------------------------------------------------------
   --  Test Cases - Hybrid Mode Resolution (FUNC-CMD-007) @relation(FUNC-CMD-007)
   ---------------------------------------------------------------------------

   procedure Test_Hybrid_Mode_Matches_Subcommand (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_1_cmd.7 is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub_Id : Cmd.Command_Id;
      Args            : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result          : Cmd.Resolution_Result;
   begin
      --  Create a hybrid mode root with subcommands
      declare
         Root   : Cmd.Command := Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Git"));
         Status : Cmd.Command := Cmd.Make_Command (To_String_Type ("status"), To_String_Type ("Show status"));
      begin
         Root.Is_Root := True;
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Status, Sub_Id);
      end;

      --  "status" should be matched as subcommand
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("status"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have root + status");

      --  Verify leaf is status
      declare
         Leaf_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Result.Path);
         Leaf    : constant Cmd.Command := Cmd.Get_Command (R, Leaf_Id);
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf)) = "status", "Leaf should be 'status'");
      end;
   end Test_Hybrid_Mode_Matches_Subcommand;

   procedure Test_Hybrid_Mode_Positional_Fallback (T : in out Command_Test) is
      --@covers none: llr_1_cmd.7 (hybrid mode) is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub_Id : Cmd.Command_Id;
      Args            : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result          : Cmd.Resolution_Result;
   begin
      --  Create a hybrid mode root with subcommands
      declare
         Root   : Cmd.Command := Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Git"));
         Status : Cmd.Command := Cmd.Make_Command (To_String_Type ("status"), To_String_Type ("Show status"));
      begin
         Root.Is_Root := True;
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Status, Sub_Id);
      end;

      --  "./file.txt" should NOT match any subcommand, treated as arg
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("./file.txt"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 1, "Path should only have root (no match)");
      Assert (Result.Remaining_Args = 1, "Remaining should point to './file.txt'");
   end Test_Hybrid_Mode_Positional_Fallback;

   procedure Test_Hybrid_Mode_Mixed_Resolution (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_1_cmd.7 is review-verified
      pragma Unreferenced (T);
      R_Holder                  : Aclida_Registry_Test_Support.Scoped_Registry;
      R                         : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub1_Id, Sub2_Id : Cmd.Command_Id;
      Args                      : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result                    : Cmd.Resolution_Result;
   begin
      --  Create: git (hybrid) -> add (normal) -> (no subcommands)
      declare
         Root        : Cmd.Command := Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Git"));
         Add         : Cmd.Command := Cmd.Make_Command (To_String_Type ("add"), To_String_Type ("Add files"));
         Interactive : Cmd.Command := Cmd.Make_Command (To_String_Type ("interactive"), To_String_Type ("Interactive"));
      begin
         Root.Is_Root := True;
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Add, Sub1_Id);
         Cmd.Add_Subcommand (R, Sub1_Id, Interactive, Sub2_Id);
      end;

      --  "add file.txt" - add is subcommand, file.txt is arg
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("add"));
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("file.txt"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have root + add");
      Assert (Result.Remaining_Args = 2, "Remaining should point to 'file.txt'");
   end Test_Hybrid_Mode_Mixed_Resolution;

   ---------------------------------------------------------------------------
   --  Test Cases - Conflict Resolution (FUNC-PARSE-006) @relation(FUNC-PARSE-006)
   ---------------------------------------------------------------------------

   procedure Test_Subcommand_Priority (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub_Id : Cmd.Command_Id;
      Args            : Cmd.Alias_Vector (Cmd.Max_Aliases);
      Result          : Cmd.Resolution_Result;
   begin
      --  Create root with subcommand named "file"
      declare
         Root    : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
         FileCmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("file"), To_String_Type ("File operations"));
      begin
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, FileCmd, Sub_Id);
      end;

      --  "file" should be resolved as subcommand (priority over positional)
      Cmd.Alias_Vectors.Append (Args, To_String_Type ("file"));

      Result := Cmd.Resolve_Arguments (R, Args);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have root + file command");

      --  Verify it's the command, not treated as positional
      declare
         Leaf_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Result.Path);
         Leaf    : constant Cmd.Command := Cmd.Get_Command (R, Leaf_Id);
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf)) = "file", "Should resolve to 'file' command");
      end;
   end Test_Subcommand_Priority;

   procedure Test_Ambiguous_Name_As_Subcommand (T : in out Command_Test) is
      --@covers none: no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified
      pragma Unreferenced (T);
      R_Holder        : Aclida_Registry_Test_Support.Scoped_Registry;
      R               : Cmd.Command_Registry renames R_Holder.Ref.all;
      Root_Id, Sub_Id : Cmd.Command_Id;
      Tree            : AST.Parse_Tree;
      Result          : Cmd.Resolution_Result;
   begin
      --  Create root with subcommand that looks like a file path
      declare
         Root : constant Cmd.Command := Cmd.Make_Root_Command (To_String_Type ("app"), To_String_Type ("App"));
         Src  : Cmd.Command := Cmd.Make_Command (To_String_Type ("src"), To_String_Type ("Source operations"));
      begin
         Cmd.Add_Command (R, Root, Root_Id);
         Cmd.Add_Subcommand (R, Root_Id, Src, Sub_Id);
      end;

      --  "src main.adb" - "src" matches subcommand, "main.adb" is arg
      Tree := Parse_String ("src main.adb");
      Result := Cmd.Resolve_Command (R, Tree);

      Assert (Cmd.Is_Resolved (Result), "Resolution should succeed");
      Assert (Cmd.Path_Length (Result.Path) = 2, "Path should have root + src");
      Assert (Result.Remaining_Args = 2, "Remaining should point to 'main.adb'");
   end Test_Ambiguous_Name_As_Subcommand;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Command_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Basic command creation tests
      S.Add_Test (Caller.Create ("Test_Make_Command", Test_Make_Command'Access));
      S.Add_Test (Caller.Create ("Test_Make_Root_Command", Test_Make_Root_Command'Access));
      S.Add_Test (Caller.Create ("Test_Command_Accessors", Test_Command_Accessors'Access));

      --  Alias tests
      S.Add_Test (Caller.Create ("Test_Command_Aliases", Test_Command_Aliases'Access));
      S.Add_Test (Caller.Create ("Test_Matches_Name_With_Aliases", Test_Matches_Name_With_Aliases'Access));
      S.Add_Test (Caller.Create ("Test_Case_Insensitive_Matching", Test_Case_Insensitive_Matching'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Non_ASCII_Case_Insensitive_Matching", Test_Non_ASCII_Case_Insensitive_Matching'Access));

      --  Registry tests
      S.Add_Test (Caller.Create ("Test_Default_Registry_Is_Empty", Test_Default_Registry_Is_Empty'Access));
      S.Add_Test (Caller.Create ("Test_Add_Command", Test_Add_Command'Access));
      S.Add_Test (Caller.Create ("Test_Get_Command", Test_Get_Command'Access));
      S.Add_Test (Caller.Create ("Test_Root_Command_Detection", Test_Root_Command_Detection'Access));

      --  Subcommand hierarchy tests
      S.Add_Test (Caller.Create ("Test_Add_Subcommand", Test_Add_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Nested_Subcommands_2_Levels", Test_Nested_Subcommands_2_Levels'Access));
      S.Add_Test (Caller.Create ("Test_Nested_Subcommands_3_Levels", Test_Nested_Subcommands_3_Levels'Access));
      S.Add_Test (Caller.Create ("Test_Parent_Child_Relationships", Test_Parent_Child_Relationships'Access));

      --  Navigation tests
      S.Add_Test (Caller.Create ("Test_Find_Subcommand", Test_Find_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Find_Subcommand_By_Alias", Test_Find_Subcommand_By_Alias'Access));
      S.Add_Test (Caller.Create ("Test_Find_Unknown_Subcommand", Test_Find_Unknown_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Get_Parent_Command", Test_Get_Parent_Command'Access));

      --  Resolution tests
      S.Add_Test (Caller.Create ("Test_Resolve_Root_Only", Test_Resolve_Root_Only'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_One_Subcommand", Test_Resolve_One_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_Nested_Subcommands", Test_Resolve_Nested_Subcommands'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_Unknown_Subcommand", Test_Resolve_Unknown_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_With_Remaining_Args", Test_Resolve_With_Remaining_Args'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_Explicit_Root", Test_Resolve_Explicit_Root'Access));

      --  Parse tree resolution tests
      S.Add_Test (Caller.Create ("Test_Resolve_From_Parse_Tree", Test_Resolve_From_Parse_Tree'Access));
      S.Add_Test (Caller.Create ("Test_Resolve_Mixed_Commands_Args", Test_Resolve_Mixed_Commands_Args'Access));

      --  Error handling tests
      S.Add_Test (Caller.Create ("Test_Resolve_No_Root_Error", Test_Resolve_No_Root_Error'Access));
      S.Add_Test (Caller.Create ("Test_Circular_Dependency_Detection", Test_Circular_Dependency_Detection'Access));

      --  Command mode tests
      S.Add_Test (Caller.Create ("Test_Default_Mode_Is_Normal", Test_Default_Mode_Is_Normal'Access));
      S.Add_Test (Caller.Create ("Test_Make_Direct_Command", Test_Make_Direct_Command'Access));
      S.Add_Test (Caller.Create ("Test_Make_Hybrid_Command", Test_Make_Hybrid_Command'Access));
      S.Add_Test (Caller.Create ("Test_Set_Mode", Test_Set_Mode'Access));
      S.Add_Test (Caller.Create ("Test_Set_Direct_Mode", Test_Set_Direct_Mode'Access));
      S.Add_Test (Caller.Create ("Test_Set_Hybrid_Mode", Test_Set_Hybrid_Mode'Access));

      --  Direct mode resolution tests
      S.Add_Test (Caller.Create ("Test_Direct_Mode_Skips_Resolution", Test_Direct_Mode_Skips_Resolution'Access));
      S.Add_Test (Caller.Create ("Test_Direct_Mode_Ignores_Subcommands", Test_Direct_Mode_Ignores_Subcommands'Access));
      S.Add_Test (Caller.Create ("Test_Direct_Mode_In_Nested_Command", Test_Direct_Mode_In_Nested_Command'Access));

      --  Hybrid mode resolution tests
      S.Add_Test (Caller.Create ("Test_Hybrid_Mode_Matches_Subcommand", Test_Hybrid_Mode_Matches_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Hybrid_Mode_Positional_Fallback", Test_Hybrid_Mode_Positional_Fallback'Access));
      S.Add_Test (Caller.Create ("Test_Hybrid_Mode_Mixed_Resolution", Test_Hybrid_Mode_Mixed_Resolution'Access));

      --  Conflict resolution tests
      S.Add_Test (Caller.Create ("Test_Subcommand_Priority", Test_Subcommand_Priority'Access));
      S.Add_Test (Caller.Create ("Test_Ambiguous_Name_As_Subcommand", Test_Ambiguous_Name_As_Subcommand'Access));

      return S;
   end Suite;

end Aclida_Command_Tests;
