-------------------------------------------------------------------------------
--  Aclida_Inherited_Help_Tests - Inherited Options section of sub-command
--  help (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-018)
--    @relation(REQ-IRJSON-017)
--
--  KI-022: the help of `app project build` lists what it accepts from
--  `project` and from the root, through the Capture sinks, byte for byte.

with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Inherited_Help_Tests is

   package Args renames Aclida_Occurrence_Test_Support.Args;
   package Cmd renames Aclida_Occurrence_Test_Support.Cmd;
   package Strs renames Aclida_Occurrence_Test_Support.String_Args;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   function Plain_Flag (Long : String; Short : Character; Description : String) return Args.Flag_Access
   is (Args.New_Flag
         (Long_Name          => +Long,
          Short_Name         => Character_Type'Val (Character'Pos (Short)),
          Description        => +Description,
          No_Negation        => True,
          Hide_Default_Value => True));

   --  app                 -v/--verbose (inheritable), --root-only (not
   --                      inheritable), --secret (hidden)
   --    project           --project-dir <PROJECT_DIR>
   --      build           -t/--tag <TAG>
   function New_Tree return Root.Root_Command_Access is
      App        : constant Root.Root_Command_Access := Root.New_Root_Command (+"app", +"Demo");
      Project    : Cmd.Command := Cmd.Make_Command (+"project", +"Project commands");
      Build      : Cmd.Command := Cmd.Make_Command (+"build", +"Build the project");
      Project_Id : Cmd.Command_Id;
      Build_Id   : Cmd.Command_Id;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Flag (App, Plain_Flag ("verbose", 'v', "Verbose"));
      Root.Add_Option
        (App, Strs.Create_Option (Long_Name => +"root-only", Description => +"Root", Inheritable => False));
      Root.Add_Option (App, Strs.Create_Option (Long_Name => +"secret", Description => +"Secret", Hidden => True));
      Root.Add_Subcommand (App, Project, Project_Id);
      Root.Add_Option
        (App, Project_Id, Strs.Create_Option (Long_Name => +"project-dir", Description => +"Project directory"));
      Root.Add_Subcommand (App, Project_Id, Build, Build_Id);
      Root.Add_Option
        (App, Build_Id, Strs.Create_Option (Long_Name => +"tag", Short_Name => 't', Description => +"Tag"));
      return App;
   end New_Tree;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Inherited_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Inherited_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Inherited_Test);
   overriding
   procedure Set_Up (T : in out Inherited_Test);
   overriding
   procedure Tear_Down (T : in out Inherited_Test);

   overriding
   function Name (T : Inherited_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help: inherited options section (KI-022)");
   end Name;

   overriding
   procedure Set_Up (T : in out Inherited_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Inherited_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   --  Options then Inherited Options, one shared left width (27 columns:
   --  "--project-dir <PROJECT_DIR>"), nearest ancestor first.
   LEAF_SECTIONS : constant String :=
     "Options:"
     & LF
     & "  -t, --tag <TAG>              Tag"
     & LF
     & "  -h, --help                   Display this help message and exit"
     & LF
     & LF
     & "Inherited Options:"
     & LF
     & "  --project-dir <PROJECT_DIR>  Project directory"
     & LF
     & "  -v, --verbose                Verbose"
     & LF;

   procedure Test_Leaf_Lists_Ancestor_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Captured (New_Tree, "project build --help");
   begin
      Assert (R.Code = 0, "exit 0");
      Assert
        (Has (R.Stdout, LF & LF & LEAF_SECTIONS),
         "leaf help: expected" & LF & LEAF_SECTIONS & LF & "got" & LF & R.Stdout);
      Assert (not Has (R.Stdout, "--root-only"), "a non-inheritable option is not listed");
      Assert (not Has (R.Stdout, "--secret"), "a hidden option is not listed");
      Assert (not Has (R.Stdout, "--version"), "the built-in version flag is not listed");
   end Test_Leaf_Lists_Ancestor_Options;

   procedure Test_Middle_Lists_Root_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Captured_Run := Run_Captured (New_Tree, "project --help");
      Expected : constant String :=
        "Options:"
        & LF
        & "  --project-dir <PROJECT_DIR>  Project directory"
        & LF
        & "  -h, --help                   Display this help message and exit"
        & LF
        & LF
        & "Inherited Options:"
        & LF
        & "  -v, --verbose                Verbose"
        & LF
        & LF
        & "Commands:"
        & LF;
   begin
      Assert (Has (R.Stdout, Expected), "project help: expected" & LF & Expected & LF & "got" & LF & R.Stdout);
   end Test_Middle_Lists_Root_Options;

   procedure Test_Root_Has_No_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Captured (New_Tree, "--help");
   begin
      Assert (not Has (R.Stdout, "Inherited Options:"), "no section on the root, got" & LF & R.Stdout);
   end Test_Root_Has_No_Section;

   procedure Test_Section_Can_Be_Disabled (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Tree;
   begin
      Root.Set_Show_Inherited_Options (App, False);
      declare
         R : constant Captured_Run := Run_Captured (App, "project build --help");
      begin
         Assert (not Has (R.Stdout, "Inherited Options:"), "Show_Inherited_Options False, got" & LF & R.Stdout);
         Assert
           (Has (R.Stdout, "Options:" & LF & "  -t, --tag <TAG>  Tag" & LF),
            "own width only without the section, got" & LF & R.Stdout);
      end;
   end Test_Section_Can_Be_Disabled;

   --  REQ-IRJSON-017 (KI-038, ADR-0033 §4): the dump marks every
   --  inheritable option with the base "recursive": true and omits it on
   --  --root-only, so the doc tools can leave it out of the inherited
   --  options too.  The other options without it are the built-in root
   --  `--version` flag and the built-in `completion --install` flag.
   procedure Test_Dump_Marks_Non_Inheritable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R     : constant Captured_Run := Run_Captured (New_Tree, "__dump-registry");
      Text  : constant String := R.Stdout;
      Facet : constant String := """recursive"": true";

      --  The object of option Name: from its name up to the next "name".
      function Object_Of (Name : String) return String is
         Start : constant Natural := Ada.Strings.Fixed.Index (Text, """name"": """ & Name & """");
         Next  : Natural;
      begin
         if Start = 0 then
            return "";
         end if;
         Next := Ada.Strings.Fixed.Index (Text, """name""", From => Start + 1);
         return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
      end Object_Of;
   begin
      Assert (R.Code = 0, "exit 0");
      Assert
        (Ada.Strings.Fixed.Count (Text, Facet) = 5,
         "five inheritable options (--verbose, --secret, --help, --project-dir, --tag), got" & LF & Text);
      Assert (Has (Object_Of ("--verbose"), Facet), "--verbose is recursive, got" & LF & Object_Of ("--verbose"));
      Assert
        (Object_Of ("--root-only") /= "" and then not Has (Object_Of ("--root-only"), """recursive"""),
         "--root-only carries no recursive member, got" & LF & Object_Of ("--root-only"));
      Assert
        (Object_Of ("--version") /= "" and then not Has (Object_Of ("--version"), """recursive"""),
         "--version carries no recursive member, got" & LF & Object_Of ("--version"));
      Assert
        (Object_Of ("--install") /= "" and then not Has (Object_Of ("--install"), """recursive"""),
         "completion --install carries no recursive member, got" & LF & Object_Of ("--install"));
      Assert (not Has (Text, """recursive"": false"), "never emitted as false");
      Assert (not Has (Text, "x-aclida-inheritable"), "the aclida-1 facet is retired");
   end Test_Dump_Marks_Non_Inheritable;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Inherited_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Leaf_Lists_Ancestor_Options'Access, "FUNC-HELP-018: leaf lists ancestors' options, nearest first");
      Add (Test_Middle_Lists_Root_Options'Access, "FUNC-HELP-018: middle command lists the root's options");
      Add (Test_Root_Has_No_Section'Access, "FUNC-HELP-018: no section on the root");
      Add (Test_Section_Can_Be_Disabled'Access, "FUNC-HELP-018: Show_Inherited_Options False hides it");
      Add (Test_Dump_Marks_Non_Inheritable'Access, "REQ-IRJSON-017: the dump marks the non-inheritable option");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Inherited_Test);
      return Result;
   end Suite;

end Aclida_Inherited_Help_Tests;
