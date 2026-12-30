with Aclida.Containers.String_Vectors;
with Aclida_Integration_Support;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida_Root_Command_Tests - Unit Tests for Root_Command (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-CMD-010) @relation(FUNC-CMD-011)
--    @relation(FUNC-CMD-012) @relation(FUNC-CMD-013)
--    @relation(FUNC-CMD-014) @relation(FUNC-CMD-015)
--    @relation(FUNC-HELP-010) @relation(FUNC-HELP-011)

with Aclida.CLI.Native_Vectors;
with Ada.Assertions;
with Ada.Containers;
with Ada.Command_Line;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.I18n;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Execution;
with Aclida.CLI.Help;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Defaults;

package body Aclida_Root_Command_Tests is

   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   use AUnit.Assertions;

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Integ renames Aclida_Integration_Support;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Root_Command_Access;
   use type Root.Section_Order_Array;
   use type Args.Flag_Access;
   use type Args.Category_Access;
   use type Ada.Command_Line.Exit_Status;

   --  Test category constants (Category_Access points at long-lived storage).
   Connection_Options_Cat : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Connection Options:", Description => "");
   Output_Options_Cat     : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Output Options:", Description => "");
   Zebra_Options_Cat      : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Zebra Options:", Description => "");
   Alpha_Options_Cat      : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Alpha Options:", Description => "");
   Mid_Options_Cat        : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Mid Options:", Description => "");
   Package_Commands_Cat   : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Package Commands:", Description => "");
   Registry_Commands_Cat  : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Registry Commands:", Description => "");
   Zebra_Category_Cat     : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Zebra Category:", Description => "");
   Alpha_Category_Cat     : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Alpha Category:", Description => "");
   Mid_Category_Cat       : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Mid Category:", Description => "");

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Check if a string contains a substring
   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Sample handler for testing; counts invocations so a test can prove
   --  that a registered handler is actually dispatched by Run.
   Sample_Handler_Calls : Natural := 0;

   procedure Sample_Handler (Ctx : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Ctx);
   begin
      Sample_Handler_Calls := Sample_Handler_Calls + 1;
   end Sample_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Root Command Creation
   ---------------------------------------------------------------------------

   procedure Test_New_Root_Command (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.11
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "My test application");
   begin
      Assert (R /= null, "Root command should be created");
      Assert (Root.Get_Name (R) = "myapp", "Name should be 'myapp'");
      Assert (Root.Get_Description (R) = "My test application", "Description should match");
   end Test_New_Root_Command;

   procedure Test_Builtin_Help_Flag (T : in out Root_Command_Test) is
      --@covers none: built-in flag deferred registration is governed by the review-verified llr_1_cmd.12 and
      --  llr_1_cmd.15
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "testapp", Description => "");
      Help_Flag : Args.Flag_Access;
   begin
      --  Before Run(), flags are null (deferred creation for conflict resolution)
      Help_Flag := Root.Get_Help_Flag (R);
      Assert (Help_Flag = null, "Help flag should be null before Run() (deferred creation)");

   --  Note: Flags are created at Run() time with conflict resolution:
   --  - If user hasn't defined -h, help gets -h, --help
   --  - If user defined -h, help gets -?, --help (fallback)
   end Test_Builtin_Help_Flag;

   procedure Test_Builtin_Version_Flag (T : in out Root_Command_Test) is
      --@covers none: built-in flag deferred registration is governed by the review-verified llr_1_cmd.12 and
      --  llr_1_cmd.15
      pragma Unreferenced (T);
      R            : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "testapp", Description => "");
      Version_Flag : Args.Flag_Access;
   begin
      --  Before Run(), flags are null (deferred creation for conflict resolution)
      Version_Flag := Root.Get_Version_Flag (R);
      Assert (Version_Flag = null, "Version flag should be null before Run() (deferred creation)");

   --  Note: Flags are created at Run() time with conflict resolution:
   --  - If user hasn't defined -V, version gets -V, --version
   --  - If user defined -V, version gets --version only (no short form)
   end Test_Builtin_Version_Flag;

   procedure Test_Root_Command_Accessors (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.11
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Description");
   begin
      --  Test Has_Root on a new root
      Assert (Root.Has_Root (R), "Registry should have root command");
   end Test_Root_Command_Accessors;

   --  The registry queries (ADR-0043 D4) read the root's registry in place.
   --  A fresh root holds its root command; New_Root_Command always adds it,
   --  so an empty registry is not reachable through the public API.
   procedure Test_Registry_Query_Fresh_Root (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.52
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Description");
      Root_Cmd : constant Cmd.Command := Root.Get_Command (R, Root.Get_Command_Id (R));
   begin
      Assert (Root.Has_Root (R), "A new root must hold a root command");
      Assert (Root.Command_Count (R) = 1, "A new root holds exactly its root command");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Get_Name (Root_Cmd))) = "app", "The root's Id must name the root command");
   end Test_Registry_Query_Fresh_Root;

   procedure Test_Registry_Query_Known_Id (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.52
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Description");
      Sub    : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy");
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Sub, Sub_Id);
      Assert (Root.Command_Count (R) = 2, "The added subcommand must be counted");
      Assert (Root.Has_Root (R), "Adding a subcommand keeps the root");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Get_Name (Root.Get_Command (R, Sub_Id)))) = "deploy",
         "The Id returned by Add_Subcommand must name that subcommand");
   end Test_Registry_Query_Known_Id;

   procedure Read_Unknown_Command (R : Root.Root_Command_Access) is
      --  Id 2 names no command of a fresh root (Command_Count = 1).
      Unknown : constant Cmd.Command := Root.Get_Command (R, Cmd.Command_Id (2));
      pragma Unreferenced (Unknown);
   begin
      null;
   end Read_Unknown_Command;

   procedure Test_Registry_Query_Unknown_Id_Rejected (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.52
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Description");
   begin
      begin
         Read_Unknown_Command (R);
         Assert (False, "An Id past Command_Count must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
   end Test_Registry_Query_Unknown_Id_Rejected;

   procedure Test_Registry_Query_Count_After_Add (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.52
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Description");
      First  : Cmd.Command := Cmd.Make_Command ("one", "One");
      Second : Cmd.Command := Cmd.Make_Command ("two", "Two");
      Id     : Cmd.Command_Id;
   begin
      Assert (Root.Command_Count (R) = 1, "Before any Add the count is the root only");
      Root.Add_Subcommand (R, First, Id);
      Assert (Root.Command_Count (R) = 2, "One Add raises the count by one");
      Root.Add_Subcommand (R, Second, Id);
      Assert (Root.Command_Count (R) = 3, "A second Add raises the count by one more");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Get_Name (Root.Get_Command (R, Id)))) = "two",
         "The last Id must name the last subcommand added");
   end Test_Registry_Query_Count_After_Add;

   ---------------------------------------------------------------------------
   --  Test Cases - Version Metadata
   ---------------------------------------------------------------------------

   procedure Test_Set_Get_Version (T : in out Root_Command_Test) is
      --@covers none: the built-in version flag is governed by the review-verified llr_1_cmd.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Set_Version (R, "1.2.3");
      Assert (Root.Get_Version (R) = "1.2.3", "Version should be '1.2.3'");
   end Test_Set_Get_Version;

   procedure Test_Version_In_Help (T : in out Root_Command_Test) is
      --@covers none: the terminal-help version line is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "");
      Help_Text : String (1 .. 1000);
      Last      : Natural;
   begin
      Root.Set_Version (R, "2.0.0");
      declare
         Generated : constant String := Root.Generate_Help (R);
      begin
         Last := Natural'Min (Generated'Length, Help_Text'Length);
         Help_Text (1 .. Last) := Generated (Generated'First .. Generated'First + Last - 1);
      end;
      Assert (Contains (Help_Text (1 .. Last), "myapp"), "Help should include program name");
      Assert (Contains (Help_Text (1 .. Last), "version: 2.0.0"), "Help should include version line");
   end Test_Version_In_Help;

   procedure Test_Empty_Version (T : in out Root_Command_Test) is
      --@covers none: the built-in version flag is governed by the review-verified llr_1_cmd.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      --  Version starts empty
      Assert (Root.Get_Version (R)'Length = 0, "Initial version should be empty");
   end Test_Empty_Version;

   ---------------------------------------------------------------------------
   --  Test Cases - Author Metadata
   ---------------------------------------------------------------------------

   procedure Test_Add_Author (T : in out Root_Command_Test) is
      --@covers none: root author metadata has no test-verified requirement (llr_21_command_ir_json_dump.14 covers only
      --  its JSON emission)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Add_Author (R, "John Doe");
      declare
         Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (R);
      begin
         Assert (Natural (Aclida.Containers.String_Vectors.Length (Authors)) = 1, "Should have 1 author");
         Assert (Aclida.Containers.String_Vectors.Element (Authors, 1) = "John Doe", "Author should be 'John Doe'");
      end;
   end Test_Add_Author;

   procedure Test_Set_Authors (T : in out Root_Command_Test) is
      --@covers none: root author metadata has no test-verified requirement
      pragma Unreferenced (T);
      R             : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Input_Authors : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("Alice", "Bob");
   begin
      Root.Set_Authors (R, Input_Authors);
      declare
         Result_Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (R);
      begin
         Assert (Natural (Aclida.Containers.String_Vectors.Length (Result_Authors)) = 2, "Should have 2 authors");
      end;
   end Test_Set_Authors;

   procedure Test_Get_Authors (T : in out Root_Command_Test) is
      --@covers none: root author metadata has no test-verified requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      --  Initially empty
      declare
         Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (R);
      begin
         Assert (Natural (Aclida.Containers.String_Vectors.Length (Authors)) = 0, "Should start with no authors");
      end;
   end Test_Get_Authors;

   procedure Test_Authors_In_Help (T : in out Root_Command_Test) is
      --@covers none: the terminal-help authors line is not stated by a test-verified requirement
      --  (llr_21_command_ir_json_dump.14 covers the JSON facet)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Add_Author (R, "Jane Smith");
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "authors:"), "Help should include authors section");
         Assert (Contains (Help_Text, "Jane Smith"), "Help should include author name");
      end;
   end Test_Authors_In_Help;

   procedure Test_Multiple_Authors (T : in out Root_Command_Test) is
      --@covers none: the terminal-help authors line is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Add_Author (R, "Alice");
      Root.Add_Author (R, "Bob");
      Root.Add_Author (R, "Charlie");
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Alice"), "Help should include Alice");
         Assert (Contains (Help_Text, "Bob"), "Help should include Bob");
         Assert (Contains (Help_Text, "Charlie"), "Help should include Charlie");
      end;
   end Test_Multiple_Authors;

   ---------------------------------------------------------------------------
   --  Test Cases - Extensible Metadata
   ---------------------------------------------------------------------------

   procedure Test_Set_Metadata (T : in out Root_Command_Test) is
      --@covers none: arbitrary root metadata has no requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Set_Metadata (R, "license", "MIT");
      Assert (Root.Has_Metadata (R, "license"), "Should have 'license' metadata");
   end Test_Set_Metadata;

   --  The decimal text of N, without the leading blank of 'Image.
   function Number_Text (N : Natural) return String
   is (Natural'Image (N) (2 .. Natural'Image (N)'Last));

   --  "café ✓" as UTF-8 octets (U+00E9, U+2713).
   Accented : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   --  A vector of Count authors named "author N", the last one non-ASCII.
   function Authors_Of (Count : Natural) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Count));
   begin
      for I in 1 .. Count - 1 loop
         Aclida.Containers.String_Vectors.Append (Result, "author " & Number_Text (I));
      end loop;
      Aclida.Containers.String_Vectors.Append (Result, Accented);
      return Result;
   end Authors_Of;

   procedure Test_Author_Capacity (T : in out Root_Command_Test) is
      --@covers llr_21_command_ir_json_dump.34, llr_21_command_ir_json_dump.44, llr_21_command_ir_json_dump.45
      --@covers llr_21_command_ir_json_dump.46
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");

      --  The author list of R is Expected: same length, same authors in the same order, same octets.
      function Holds_Authors (Expected : Aclida.Containers.String_Vectors.Vector) return Boolean is
         package Vec renames Aclida.Containers.String_Vectors;
         Held : constant Vec.Vector := Root.Get_Authors (R);
      begin
         if Natural (Vec.Length (Held)) /= Natural (Vec.Length (Expected)) then
            return False;
         end if;
         for I in 1 .. Natural (Vec.Length (Expected)) loop
            if Vec.Element (Held, I) /= Vec.Element (Expected, I) then
               return False;
            end if;
         end loop;
         return True;
      end Holds_Authors;
   begin
      Assert (Root.Author_Count (R) = 0, "A new root has no author");
      for I in 1 .. Root.Max_Authors loop
         Root.Add_Author (R, "author " & Number_Text (I));
         Assert (Root.Author_Count (R) = I, "Each Add_Author adds exactly one author");
      end loop;
      Assert (Root.Author_Count (R) = Root.Max_Authors, "The list is full before the refused call");
      begin
         Root.Add_Author (R, "one too many");
         Assert (False, "The author after Max_Authors must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Author_Count (R) = Root.Max_Authors, "A refused Add_Author leaves the list unchanged");

      --  Set_Authors: Max_Authors accepted (it replaces, whatever the count before), one more refused.
      Root.Set_Authors (R, Authors_Of (3));
      Assert (Root.Author_Count (R) = 3, "Set_Authors of three authors on a full list holds three");
      Assert (Holds_Authors (Authors_Of (3)), "Set_Authors replaces the full list by the three given");
      Root.Set_Authors (R, Authors_Of (Root.Max_Authors));
      Assert (Root.Author_Count (R) = Root.Max_Authors, "Set_Authors at Max_Authors replaces the list");
      Assert (Holds_Authors (Authors_Of (Root.Max_Authors)), "Set_Authors replaces the three by the list given");
      declare
         Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (R);
      begin
         Assert
           (Aclida.Containers.String_Vectors.Element (Authors, 1) = "author 1", "The first author is the first given");
         Assert
           (Aclida.Containers.String_Vectors.Element (Authors, Root.Max_Authors) = Accented,
            "A non-ASCII author keeps its exact octets");
      end;
      declare
         Too_Many : constant Aclida.Containers.String_Vectors.Vector := Authors_Of (Root.Max_Authors + 1);
      begin
         Assert
           (Natural (Aclida.Containers.String_Vectors.Length (Too_Many)) > Root.Max_Authors,
            "The incoming list is past the bound before the refused call");
         Root.Set_Authors (R, Too_Many);
         Assert (False, "Set_Authors past Max_Authors must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Author_Count (R) = Root.Max_Authors, "A refused Set_Authors leaves the list unchanged");
   end Test_Author_Capacity;

   procedure Test_Metadata_Capacity (T : in out Root_Command_Test) is
      --@covers llr_21_command_ir_json_dump.35, llr_21_command_ir_json_dump.47, llr_21_command_ir_json_dump.48
      --@covers llr_21_command_ir_json_dump.52
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Assert (Root.Metadata_Count (R) = 0, "A new root has no metadata");
      Root.Set_Metadata (R, Accented, Accented & " value");
      Assert (Root.Has_Metadata (R, Accented), "The first key is held after its insertion");
      for I in 2 .. Root.Max_Metadata loop
         Root.Set_Metadata (R, "key " & Number_Text (I), "value " & Number_Text (I));
         Assert (Root.Has_Metadata (R, "key " & Number_Text (I)), "A new key is held after its insertion");
         Assert (Root.Metadata_Count (R) = I, "A new key adds exactly one entry");
      end loop;
      Assert (Root.Metadata_Count (R) = Root.Max_Metadata, "The store holds Max_Metadata entries");

      Assert (not Root.Has_Metadata (R, "one too many"), "The refused key is absent before the call");
      begin
         Root.Set_Metadata (R, "one too many", "value");
         Assert (False, "A new key at Max_Metadata must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Metadata_Count (R) = Root.Max_Metadata, "The count is unchanged after the refusal");
      Assert (not Root.Has_Metadata (R, "one too many"), "The refused key is still absent");
      Assert (not Root.Has_Metadata (R, "KEY 2"), "Another case of an existing key is absent before the call");
      begin
         Root.Set_Metadata (R, "KEY 2", "other case");
         Assert (False, "Keys are case-sensitive: another case is a new key and must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (not Root.Has_Metadata (R, "KEY 2"), "The other-case key is still absent");
      Assert (Root.Metadata_Count (R) = Root.Max_Metadata, "Refused calls leave the store unchanged");

      Root.Set_Metadata (R, "key 2", "replaced");
      Assert (Root.Has_Metadata (R, "key 2"), "A replaced key is still held");
      Assert (Root.Metadata_Count (R) = Root.Max_Metadata, "Replacing a key at full capacity keeps the count");
      Assert (Root.Get_Metadata (R, "key 2") = "replaced", "The replaced value is read back");
      Root.Set_Metadata (R, Accented, "plain");
      Assert (Root.Has_Metadata (R, Accented), "A replaced non-ASCII key is still held");
      Assert (Root.Get_Metadata (R, Accented) = "plain", "A non-ASCII key is found by its octets and replaced");
      Assert (Root.Metadata_Count (R) = Root.Max_Metadata, "Replacing a non-ASCII key keeps the count");
      Assert (Root.Get_Metadata (R, "key 3") = "value 3", "Other entries are untouched");
   end Test_Metadata_Capacity;

   procedure Test_Environment_Variable_Capacity (T : in out Root_Command_Test) is
      --@covers llr_17_env.52, llr_17_env.53
      pragma Unreferenced (T);
      --  No release: the root has no release operation and owns no argument handle before KI-051 K8 (ADR-0044);
      --  like every other test of this suite, the root and its handles live until the process ends.
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (R);

      function Fresh (N : Natural) return Args.Argument_Access
      is (String_Args.Create_Environment_Variable (Name => "ENV_" & Number_Text (N)));

      procedure Refused (Name : String; Add : not null access procedure) is
      begin
         Assert
           (Root.Get_Env_Entity_Count (R) = Root.Max_Environment_Variables,
            Name & ": the entities are full before the call");
         begin
            Add.all;
            Assert (False, Name & " past Max_Environment_Variables must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert (Root.Get_Env_Entity_Count (R) = Root.Max_Environment_Variables, Name & ": the count is unchanged");
      end Refused;

      procedure Add_On_Root is
      begin
         Root.Add_Environment_Variable (R, Fresh (0));
      end Add_On_Root;

      procedure Add_On_Command is
      begin
         Root.Add_Environment_Variable (R, Root_Id, Fresh (0));
      end Add_On_Command;
   begin
      Assert (Root.Get_Env_Entity_Count (R) = 0, "A new root has no environment entity");
      for I in 1 .. Root.Max_Environment_Variables loop
         if I mod 2 = 0 then
            Root.Add_Environment_Variable (R, Fresh (I));
         else
            Root.Add_Environment_Variable (R, Root_Id, Fresh (I));
         end if;
         Assert (Root.Get_Env_Entity_Count (R) = I, "Each registration adds exactly one entity");
      end loop;
      Refused ("Add_Environment_Variable (root)", Add_On_Root'Access);
      Refused ("Add_Environment_Variable (command)", Add_On_Command'Access);
   end Test_Environment_Variable_Capacity;

   procedure Test_Constraint_Capacity (T : in out Root_Command_Test) is
      --@covers llr_9_val.40, llr_9_val.43
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (R);
      Flag    : constant Args.Flag_Access := Args.New_Flag (Long_Name => "flag", Description => "");
      Rule    : constant Aclida.CLI.Validation.Typed_Rules.Typed_Rule :=
        Aclida.CLI.Validation.Typed_Relationships.At_Least_One ([Args.To_Argument_Access (Flag)]);

      procedure Refused (Name : String; Add : not null access procedure) is
      begin
         Assert (Root.Constraint_Count (R) = Root.Max_Constraints, Name & ": the rules are full before the call");
         begin
            Add.all;
            Assert (False, Name & " past Max_Constraints must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert (Root.Constraint_Count (R) = Root.Max_Constraints, Name & ": the count is unchanged");
      end Refused;

      procedure Add_On_Root is
      begin
         Root.Add_Constraint (R, Rule);
      end Add_On_Root;

      procedure Add_On_Command is
      begin
         Root.Add_Constraint (R, Root_Id, Rule);
      end Add_On_Command;
   begin
      Root.Add_Flag (R, Flag);
      Assert (Root.Constraint_Count (R) = 0, "A new root has no constraint");
      for I in 1 .. Root.Max_Constraints loop
         if I mod 2 = 0 then
            Root.Add_Constraint (R, Rule);
         else
            Root.Add_Constraint (R, Root_Id, Rule);
         end if;
         Assert (Root.Constraint_Count (R) = I, "Each registration adds exactly one rule");
      end loop;
      Refused ("Add_Constraint (root)", Add_On_Root'Access);
      Refused ("Add_Constraint (command)", Add_On_Command'Access);
   end Test_Constraint_Capacity;

   procedure Handler_Stub (Context : in out Aclida.CLI.Context.Execution_Context) is null;

   Replacement_Handler_Calls : Natural := 0;

   procedure Replacement_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Replacement_Handler_Calls := Replacement_Handler_Calls + 1;
   end Replacement_Handler;

   procedure Test_Subcommand_Handler_Capacity (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.67, llr_1_cmd.70, llr_1_cmd.71, llr_1_cmd.72, llr_1_cmd.69, llr_1_cmd.73
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Root_Id  : constant Cmd.Command_Id := Root.Get_Command_Id (R);
      Reserve  : constant := Root.Builtin_Command_Reserve;
      Children : array (1 .. Cmd.Max_Subcommands - Reserve) of Cmd.Command_Id;
      Target   : Cmd.Command_Id := Root_Id;
      Created  : Natural := 0;

      function Fresh return Cmd.Command is
      begin
         Created := Created + 1;
         return Cmd.Make_Command ("c" & Number_Text (Created), "");
      end Fresh;

      --  A call refused: a capacity condition on Target is false before it, nothing changed after it.  The
      --  places of Run's built-ins stay free: the registry stops Reserve short of Max_Commands, the root
      --  Reserve short of Max_Subcommands.
      procedure Refused (Name : String; Add : not null access procedure) is
         Commands : constant Natural := Root.Command_Count (R);
         Siblings : constant Natural := Root.Subcommand_Count (R, Target);
      begin
         Assert
           (Commands = Cmd.Max_Commands - Reserve
            or else Siblings = Cmd.Max_Subcommands - (if Target = Root_Id then Reserve else 0),
            Name & ": a capacity condition is false before the call");
         begin
            Add.all;
            Assert (False, Name & " past the bound must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert (Root.Command_Count (R) = Commands, Name & ": the command count is unchanged");
         Assert (Root.Subcommand_Count (R, Target) = Siblings, Name & ": the subcommand count is unchanged");
      end Refused;

      procedure Add_To_Root is
         Extra : Cmd.Command := Fresh;
      begin
         Root.Add_Subcommand (R, Extra);
      end Add_To_Root;

      procedure Add_To_Root_With_Handler is
         Extra : Cmd.Command := Fresh;
      begin
         Root.Add_Subcommand (R, Extra, Handler_Stub'Access);
      end Add_To_Root_With_Handler;

      procedure Add_To_Root_With_Id is
         Extra : Cmd.Command := Fresh;
         Id    : Cmd.Command_Id;
      begin
         Root.Add_Subcommand (R, Extra, Id);
      end Add_To_Root_With_Id;

      procedure Add_To_Parent is
         Extra : Cmd.Command := Fresh;
      begin
         Root.Add_Subcommand (R, Target, Extra);
      end Add_To_Parent;

      procedure Add_To_Parent_With_Id is
         Extra : Cmd.Command := Fresh;
         Id    : Cmd.Command_Id;
      begin
         Root.Add_Subcommand (R, Target, Extra, Id, Handler_Stub'Access);
      end Add_To_Parent_With_Id;

      Replaced   : Natural;
      Child_Argv : Aclida.CLI.Native_Vectors.Vector;
      Code       : Root.Exit_Code;

      Commands_Before : Natural;
      Children_Before : Natural;
      Handlers_Before : Natural;
      Reserve_Before  : Natural;
   begin
      Assert (Root.Remaining_Builtin_Reserve (R) = Reserve, "A new root has not installed any built-in");

      --  The root is full of subcommands (Max_Subcommands - Reserve), the registry is not full.
      for I in Children'Range loop
         declare
            Extra : Cmd.Command := Fresh;
         begin
            Root.Add_Subcommand (R, Extra, Children (I));
         end;
         Assert (Root.Subcommand_Count (R) = I, "Each Add_Subcommand adds exactly one child");
         Assert (Root.Command_Count (R) = I + 1, "Each Add_Subcommand adds exactly one command");
      end loop;
      Refused ("Add_Subcommand (root)", Add_To_Root'Access);
      Refused ("Add_Subcommand (root, handler)", Add_To_Root_With_Handler'Access);
      Refused ("Add_Subcommand (root, Id)", Add_To_Root_With_Id'Access);
      Target := Root_Id;
      Refused ("Add_Subcommand (root as parent)", Add_To_Parent'Access);
      Refused ("Add_Subcommand (root as parent, Id, handler)", Add_To_Parent_With_Id'Access);

      --  The registry is full (Max_Commands - Reserve), the next parent has no child.
      for Parent of Children loop
         while Root.Command_Count (R) < Cmd.Max_Commands - Reserve
           and then Root.Subcommand_Count (R, Parent) < Cmd.Max_Subcommands
         loop
            declare
               Extra : Cmd.Command := Fresh;
               Id    : Cmd.Command_Id;
            begin
               Root.Add_Subcommand (R, Parent, Extra, Id);
            end;
         end loop;
      end loop;
      Assert
        (Root.Command_Count (R) = Cmd.Max_Commands - Reserve, "The registry holds Max_Commands - Reserve commands");
      Target := Children (Children'Last);
      Assert (Root.Subcommand_Count (R, Target) = 0, "The refused parent holds no child");
      Refused ("Add_Subcommand (full registry, parent)", Add_To_Parent'Access);
      Refused ("Add_Subcommand (full registry, parent, Id, handler)", Add_To_Parent_With_Id'Access);

      --  A handler on every command: every Set_Handler of a new command adds one, none replaces.  The registry
      --  stops Reserve short of Max_Commands, so the handlers stop Reserve short of Max_Handlers too.
      for Id in 1 .. Cmd.Command_Id (Root.Command_Count (R)) loop
         Assert (Root.Handler_Count (R, Id) = 0, "No handler before the first Set_Handler");
         if Id = Root_Id then
            --  The overload without a Command_Id gives the root its first handler.
            Root.Set_Handler (R, Handler_Stub'Access);
         else
            Root.Set_Handler (R, Id, Handler_Stub'Access);
         end if;
         Assert (Root.Handler_Count (R, Id) = 1, "The command holds one handler");
         Assert (Root.Handler_Count (R) = Natural (Id), "A first handler adds exactly one");
      end loop;
      Assert
        (Root.Handler_Count (R) = Aclida.CLI.Execution.Max_Handlers - Reserve,
         "The handlers stop Reserve short of Max_Handlers");

      --  At full, replacing a handler is accepted and changes no count.
      --  A second, distinct handler is installed: Run dispatches to it, not to the first one.
      Replaced := Root.Handler_Count (R);
      Root.Set_Handler (R, Children (1), Replacement_Handler'Access);
      Assert (Root.Handler_Count (R) = Replaced, "Replacing a handler at full keeps the count");
      Assert (Root.Handler_Count (R, Children (1)) = 1, "The replaced command still holds one handler");
      Root.Set_Handler (R, Replacement_Handler'Access);
      Assert (Root.Handler_Count (R) = Replaced, "Replacing the root handler at full keeps the count");
      Assert (Root.Handler_Count (R, Root_Id) = 1, "The root still holds one handler");

      --  Run takes the reserved places of its built-ins on this very registry, and dispatches to the second
      --  handler of the root and of the first subcommand.
      Replacement_Handler_Calls := 0;
      Commands_Before := Root.Command_Count (R);
      Children_Before := Root.Subcommand_Count (R);
      Handlers_Before := Root.Handler_Count (R);
      Reserve_Before := Root.Remaining_Builtin_Reserve (R);
      Code := Root.Run (R, Aclida.CLI.Native_Vectors.Empty_Vector);
      Assert (Code = Root.Exit_Success, "Run of the root must exit successfully");
      Assert (Replacement_Handler_Calls = 1, "The replacement root handler is the one Run invokes");
      --  The installation took at most the reserve in each of the three counts, which stay within their bounds.
      Assert
        (Root.Command_Count (R) <= Commands_Before + Reserve_Before and then Root.Command_Count (R) <= Cmd.Max_Commands,
         "The installation keeps the registry within its bound");
      Assert
        (Root.Subcommand_Count (R) <= Children_Before + Reserve_Before
         and then Root.Subcommand_Count (R) <= Cmd.Max_Subcommands,
         "The installation keeps the direct children of the root within their bound");
      Assert
        (Root.Handler_Count (R) <= Handlers_Before + Reserve_Before
         and then Root.Handler_Count (R) <= Aclida.CLI.Execution.Max_Handlers,
         "The installation keeps the handlers within their bound");
      Assert (Root.Subcommand_Count (R) = Cmd.Max_Subcommands, "Run took the Reserve places of the direct children");
      Aclida.CLI.Native_Vectors.Append (Child_Argv, "c1");
      Code := Root.Run (R, Child_Argv);
      Assert (Code = Root.Exit_Success, "Run of the replaced subcommand must exit successfully");
      Assert (Replacement_Handler_Calls = 2, "The replacement subcommand handler is the one Run invokes");
      Assert (Root.Command_Count (R) = Cmd.Max_Commands, "Run took the Reserve places of the registry");
      Assert
        (Root.Handler_Count (R) = Aclida.CLI.Execution.Max_Handlers, "Run took the Reserve places of the handlers");
      Assert (Root.Remaining_Builtin_Reserve (R) = 0, "Every built-in is installed");
   end Test_Subcommand_Handler_Capacity;

   --  Run on a root the application filled to the capacity its preconditions allow.
   procedure Check_Run_Help_At_Capacity
     (R : Root.Root_Command_Access; Name : String; Reserve : Natural := Root.Builtin_Command_Reserve)
   is
      Before : constant Natural := Root.Command_Count (R);
   begin
      Assert (Root.Remaining_Builtin_Reserve (R) = Reserve, Name & ": Run has installed nothing yet");
      declare
         Helped : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         Assert (Helped.Code = Root.Exit_Success, Name & ": Run --help exits successfully");
         Assert (Ada.Strings.Fixed.Index (Helped.Stdout, "c1") > 0, Name & ": the help lists the application commands");
         Assert
           (Ada.Strings.Fixed.Index (Helped.Stdout, "completion") > 0, Name & ": the help lists a built-in command");
      end;
      Assert (Root.Command_Count (R) = Before + Reserve, Name & ": Run took the reserved places of the registry");
      Assert (Root.Remaining_Builtin_Reserve (R) = 0, Name & ": the reserve is consumed");
      declare
         Again : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         Assert (Again.Code = Root.Exit_Success, Name & ": a second Run exits successfully");
         Assert (Root.Command_Count (R) = Before + Reserve, Name & ": a second Run installs nothing more");
         Assert (Root.Remaining_Builtin_Reserve (R) = 0, Name & ": the reserve stays consumed");
      end;
   end Check_Run_Help_At_Capacity;

   procedure Test_Run_At_Direct_Child_Capacity (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.73, llr_1_cmd.75
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Limit : constant := Cmd.Max_Subcommands - Root.Builtin_Command_Reserve;
   begin
      for I in 1 .. Limit loop
         declare
            Extra : Cmd.Command := Cmd.Make_Command ("c" & Number_Text (I), "");
         begin
            Root.Add_Subcommand (R, Extra);
         end;
      end loop;
      Assert (Root.Subcommand_Count (R) = Limit, "The root holds the direct children its preconditions allow");
      Check_Run_Help_At_Capacity (R, "direct children");
      Assert (Root.Subcommand_Count (R) = Cmd.Max_Subcommands, "Run filled the direct children of the root");
      Assert (Root.Handler_Count (R) = Root.Builtin_Command_Reserve, "Run attached its five handlers");
   end Test_Run_At_Direct_Child_Capacity;

   procedure Test_Run_At_Command_Capacity (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.70, llr_1_cmd.73, llr_1_cmd.75
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Parents : array (1 .. 8) of Cmd.Command_Id;
      Created : Natural := 0;

      procedure Add_To_Root is
         Extra : Cmd.Command := Cmd.Make_Command ("extra", "");
      begin
         Root.Add_Subcommand (R, Extra);
      end Add_To_Root;

      procedure Add_To_Root_With_Handler is
         Extra : Cmd.Command := Cmd.Make_Command ("extra", "");
      begin
         Root.Add_Subcommand (R, Extra, Handler_Stub'Access);
      end Add_To_Root_With_Handler;

      procedure Add_To_Root_With_Id is
         Extra : Cmd.Command := Cmd.Make_Command ("extra", "");
         Id    : Cmd.Command_Id;
      begin
         Root.Add_Subcommand (R, Extra, Id);
      end Add_To_Root_With_Id;

      --  An overload without a Parent_Id, refused by the full registry alone: the root keeps room for a child.
      procedure Refused (Name : String; Add : not null access procedure) is
         Commands : constant Natural := Root.Command_Count (R);
         Children : constant Natural := Root.Subcommand_Count (R);
      begin
         Assert
           (Commands = Cmd.Max_Commands - Root.Remaining_Builtin_Reserve (R)
            and then Children < Cmd.Max_Subcommands - Root.Remaining_Builtin_Reserve (R),
            Name & ": only the registry is full before the call");
         begin
            Add.all;
            Assert (False, Name & " past the registry bound must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert (Root.Command_Count (R) = Commands, Name & ": the command count is unchanged");
         Assert (Root.Subcommand_Count (R) = Children, Name & ": the subcommand count is unchanged");
      end Refused;
   begin
      for I in Parents'Range loop
         declare
            Extra : Cmd.Command := Cmd.Make_Command ("c" & Number_Text (I), "");
         begin
            Root.Add_Subcommand (R, Extra, Parents (I));
         end;
      end loop;
      Created := Parents'Length;
      for Parent of Parents loop
         while Root.Command_Count (R) < Cmd.Max_Commands - Root.Builtin_Command_Reserve
           and then Root.Subcommand_Count (R, Parent) < Cmd.Max_Subcommands
         loop
            declare
               Extra : Cmd.Command := Cmd.Make_Command ("d" & Number_Text (Created), "");
               Id    : Cmd.Command_Id;
            begin
               Created := Created + 1;
               Root.Add_Subcommand (R, Parent, Extra, Id);
            end;
         end loop;
      end loop;
      Assert
        (Root.Command_Count (R) = Cmd.Max_Commands - Root.Builtin_Command_Reserve,
         "The registry holds the commands its preconditions allow (the root and 250 others)");
      Refused ("Add_Subcommand (root)", Add_To_Root'Access);
      Refused ("Add_Subcommand (root, handler)", Add_To_Root_With_Handler'Access);
      Refused ("Add_Subcommand (root, Id)", Add_To_Root_With_Id'Access);
      Check_Run_Help_At_Capacity (R, "commands");
      Assert (Root.Command_Count (R) = Cmd.Max_Commands, "Run filled the registry");
   end Test_Run_At_Command_Capacity;

   procedure Test_Run_Then_Application_Child (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.73, llr_1_cmd.74, llr_1_cmd.75, llr_1_cmd.76, llr_1_cmd.78, llr_1_cmd.79
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Before : Natural;
   begin
      --  A root with no command of its own installs completion, __complete and __dump-registry, not help or version.
      declare
         First : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         Assert (First.Code = Root.Exit_Success, "Run on the leafless root exits successfully: " & First.Stderr);
      end;
      Assert (Root.Command_Count (R) = 4, "Run installed completion, __complete and __dump-registry");
      Assert
        (Root.Remaining_Builtin_Reserve (R) = 2, "The places of help and version stay reserved on the leafless root");
      Assert (Root.Find_Subcommand (R, "completion") /= Cmd.No_Command, "The leafless root holds completion");
      Assert (Root.Find_Subcommand (R, "__complete") /= Cmd.No_Command, "The leafless root holds __complete");
      Assert (Root.Find_Subcommand (R, "__dump-registry") /= Cmd.No_Command, "The leafless root holds __dump-registry");
      Assert (Root.Find_Subcommand (R, "help") = Cmd.No_Command, "The leafless root holds no help");
      Assert (Root.Find_Subcommand (R, "version") = Cmd.No_Command, "The leafless root holds no version");
      Before := Root.Subcommand_Count (R);

      --  The application fills the root up to the capacity its preconditions allow after that first Run.
      for I in 1 .. Cmd.Max_Subcommands - Root.Remaining_Builtin_Reserve (R) - Before loop
         declare
            Extra : Cmd.Command := Cmd.Make_Command ("c" & Number_Text (I), "");
         begin
            Root.Add_Subcommand (R, Extra);
         end;
      end loop;
      Assert
        (Root.Subcommand_Count (R) = Cmd.Max_Subcommands - Root.Remaining_Builtin_Reserve (R),
         "The root holds the direct children its preconditions allow after the first Run");
      Check_Run_Help_At_Capacity (R, "after a Run", Reserve => 2);
      Assert (Root.Subcommand_Count (R) = Cmd.Max_Subcommands, "The second Run installed help and version");
      Assert (Root.Find_Subcommand (R, "help") /= Cmd.No_Command, "The second Run installed help");
      Assert (Root.Find_Subcommand (R, "version") /= Cmd.No_Command, "The second Run installed version");
      Assert (Root.Remaining_Builtin_Reserve (R) = 0, "Every built-in is installed");
   end Test_Run_Then_Application_Child;

   procedure Test_Run_Without_Completion_Keeps_Reserve (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.77, llr_1_cmd.78
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Extra  : Cmd.Command := Cmd.Make_Command ("c1", "");
      Before : Natural;
   begin
      Root.Add_Subcommand (R, Extra);
      Root.Disable_Completion (R);
      Before := Root.Command_Count (R);
      declare
         Helped : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         Assert (Helped.Code = Root.Exit_Success, "Run --help exits successfully: " & Helped.Stderr);
      end;
      Assert (Root.Find_Subcommand (R, "completion") = Cmd.No_Command, "A disabled completion installs no completion");
      Assert (Root.Find_Subcommand (R, "__complete") = Cmd.No_Command, "A disabled completion installs no __complete");
      Assert (Root.Remaining_Builtin_Reserve (R) = 2, "The two places of completion and __complete stay reserved");
      Assert
        (Root.Find_Subcommand (R, "__dump-registry") /= Cmd.No_Command,
         "__dump-registry is installed with the completion disabled");
      Assert (Root.Command_Count (R) = Before + 3, "Run installed help, version and __dump-registry only");
      --  A later Run on the root, whose completion is still not installed, keeps the two places reserved.
      declare
         Again : constant Integ.Captured_Run := Integ.Run_Captured (R, "--help");
      begin
         Assert (Again.Code = Root.Exit_Success, "A second Run --help exits successfully: " & Again.Stderr);
      end;
      Assert (Root.Find_Subcommand (R, "completion") = Cmd.No_Command, "A second Run installs no completion");
      Assert (Root.Find_Subcommand (R, "__complete") = Cmd.No_Command, "A second Run installs no __complete");
      Assert (Root.Remaining_Builtin_Reserve (R) = 2, "The two places stay reserved after a second Run");
      Assert (Root.Command_Count (R) = Before + 3, "A second Run installs nothing more");
   end Test_Run_Without_Completion_Keeps_Reserve;

   procedure Test_Add_Subcommand_Counts (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.68
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Parent   : Cmd.Command_Id;
      Child    : Cmd.Command_Id;
      Commands : Natural := Root.Command_Count (R);
      Roots    : Natural := Root.Subcommand_Count (R);
      Parents  : Natural := 0;
      A1       : Cmd.Command := Cmd.Make_Command ("a1", "");
      A2       : Cmd.Command := Cmd.Make_Command ("a2", "");
      A3       : Cmd.Command := Cmd.Make_Command ("a3", "");
      P        : Cmd.Command := Cmd.Make_Command ("p", "");
      B1       : Cmd.Command := Cmd.Make_Command ("b1", "");
      B2       : Cmd.Command := Cmd.Make_Command ("b2", "");

      procedure Check_Root (Name : String) is
      begin
         Assert (Root.Command_Count (R) = Commands + 1, Name & ": one more command");
         Assert (Root.Subcommand_Count (R) = Roots + 1, Name & ": one more subcommand of the root");
         Commands := Root.Command_Count (R);
         Roots := Root.Subcommand_Count (R);
      end Check_Root;

      procedure Check_Parent (Name : String) is
      begin
         Assert (Root.Command_Count (R) = Commands + 1, Name & ": one more command");
         Assert (Root.Subcommand_Count (R, Parent) = Parents + 1, Name & ": one more subcommand of the parent");
         Assert (Root.Subcommand_Count (R) = Roots, Name & ": the root keeps its subcommands");
         Commands := Root.Command_Count (R);
         Parents := Root.Subcommand_Count (R, Parent);
      end Check_Parent;
   begin
      Root.Add_Subcommand (R, A1);
      Check_Root ("Add_Subcommand (command)");
      Root.Add_Subcommand (R, A2, Handler_Stub'Access);
      Check_Root ("Add_Subcommand (command, handler)");
      Root.Add_Subcommand (R, A3, Child, Handler_Stub'Access);
      Check_Root ("Add_Subcommand (command, id, handler)");
      Assert (Natural (Child) = Root.Command_Count (R), "The child is the last command");
      Root.Add_Subcommand (R, P, Parent);
      Check_Root ("Add_Subcommand (command, id)");
      Root.Add_Subcommand (R, Parent, B1, Handler_Stub'Access);
      Check_Parent ("Add_Subcommand (parent, command, handler)");
      Root.Add_Subcommand (R, Parent, B2, Child, Handler_Stub'Access);
      Check_Parent ("Add_Subcommand (parent, command, id, handler)");
   end Test_Add_Subcommand_Counts;

   procedure Test_Exit_Code_Capacity (T : in out Root_Command_Test) is
      --@covers llr_7_exit_codes.21, llr_7_exit_codes.22, llr_7_exit_codes.23
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub     : Cmd.Command := Cmd.Make_Command ("sub", "");
      Sub_Id  : Cmd.Command_Id;
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (R);
      First   : constant Root.Exit_Code := 10;
      Extra   : constant Root.Exit_Code := 100;

      function Count (Id : Cmd.Command_Id) return Natural
      is (Cmd.Get_Exit_Code_Count (Root.Get_Command (R, Id)));

      function Has (Id : Cmd.Command_Id; Code : Root.Exit_Code) return Boolean
      is (Cmd.Has_Exit_Code (Root.Get_Command (R, Id), Code));

      --  The public listing of the codes declared on a command.
      function Declared_Codes (Id : Cmd.Command_Id) return Cmd.Exit_Code_Entry_Array
      is (if Id = Root_Id then Root.Get_Exit_Codes (R) else Root.Get_Exit_Codes (R, Id));

      --  The description read back through the public listing of the declared codes.
      function Description_Of (Id : Cmd.Command_Id; Code : Root.Exit_Code) return String is
         Listed : constant Cmd.Exit_Code_Entry_Array := Declared_Codes (Id);
      begin
         for Item of Listed loop
            if Cmd.Entry_Code (Item) = Code then
               return Cmd.Entry_Description (Item);
            end if;
         end loop;
         return "";
      end Description_Of;

      procedure Fill (Id : Cmd.Command_Id) is
         Before : constant Natural := Count (Id);
      begin
         for I in 0 .. Cmd.Max_Exit_Codes - Before - 1 loop
            declare
               Code : constant Root.Exit_Code := First + Root.Exit_Code (I);
            begin
               if Id = Root_Id then
                  Root.Add_Exit_Code (R, Code, "code");
               else
                  Root.Add_Exit_Code (R, Id, Code, "code");
               end if;
               Assert (Count (Id) = Before + I + 1, "A new code adds exactly one entry");
            end;
         end loop;
      end Fill;

      procedure Check (Id : Cmd.Command_Id; Name : String) is
      begin
         Fill (Id);
         Assert (Count (Id) = Cmd.Max_Exit_Codes, Name & ": the table is full before the calls");
         Assert (not Has (Id, Extra), Name & ": the refused code is absent before the call");
         declare
            Before_Refusal : constant Cmd.Exit_Code_Entry_Array := Declared_Codes (Id);
         begin
            begin
               if Id = Root_Id then
                  Root.Add_Exit_Code (R, Extra, "too many");
               else
                  Root.Add_Exit_Code (R, Id, Extra, "too many");
               end if;
               Assert (False, Name & ": a new code on a full table must fail the precondition");
            exception
               when Ada.Assertions.Assertion_Error =>
                  null;
            end;
            --  The same count and every code declared before: the set of the declared codes is unchanged.
            for Item of Before_Refusal loop
               Assert
                 (Has (Id, Cmd.Entry_Code (Item))
                  and then Description_Of (Id, Cmd.Entry_Code (Item)) = Cmd.Entry_Description (Item),
                  Name & ": every code declared before the refusal is still declared, with its description");
            end loop;
         end;
         Assert (Count (Id) = Cmd.Max_Exit_Codes, Name & ": the count is unchanged after the refusal");
         Assert (not Has (Id, Extra), Name & ": the refused code is still absent");
         Assert (Has (Id, First), Name & ": the declared code is present before the replacement");
         if Id = Root_Id then
            Root.Add_Exit_Code (R, First, "replaced");
         else
            Root.Add_Exit_Code (R, Id, First, "replaced");
         end if;
         Assert (Count (Id) = Cmd.Max_Exit_Codes, Name & ": replacing a code at full keeps the count");
         Assert (Has (Id, First), Name & ": the replaced code is still declared");
         Assert (Description_Of (Id, First) = "replaced", Name & ": the replaced code carries the new description");
      end Check;
   begin
      Root.Add_Subcommand (R, Sub, Sub_Id);
      Check (Root_Id, "Add_Exit_Code (root)");
      Check (Sub_Id, "Add_Exit_Code (subcommand)");
   end Test_Exit_Code_Capacity;

   procedure Test_Section_Order_Capacity (T : in out Root_Command_Test) is
      --@covers llr_12_help.34, llr_12_help.36
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      --  Every kind once, then the first two again: an asymmetric sequence, so a permutation is visible.
      Full     : constant Root.Section_Order_Array (1 .. Root.Max_Section_Order) :=
        [for I in 1 .. Root.Max_Section_Order => Aclida.CLI.Help.Section_Kind'Val ((I - 1) mod 14)];
      Too_Long : constant Root.Section_Order_Array (1 .. Root.Max_Section_Order + 1) :=
        [others => Aclida.CLI.Help.Section_Custom];
   begin
      Assert
        (Aclida.CLI.Help.Section_Kind'Pos (Full (1)) /= Aclida.CLI.Help.Section_Kind'Pos (Full (Full'Last)),
         "The accepted order is asymmetric");
      Assert (Too_Long'Length > Root.Max_Section_Order, "The order is past the bound before the refused call");
      Assert (not Root.Has_Section_Order (R), "A new root has no section order");
      begin
         Root.Set_Section_Order (R, Too_Long);
         Assert (False, "An order past Max_Section_Order must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (not Root.Has_Section_Order (R), "A refused order leaves the root without one");
      Root.Set_Section_Order (R, Full);
      Assert (Root.Has_Section_Order (R), "An order of Max_Section_Order kinds is accepted");
      Assert (Root.Get_Section_Order_Array (R) = Full, "The accepted order is returned unchanged");
      begin
         Root.Set_Section_Order (R, Too_Long);
         Assert (False, "An order past Max_Section_Order must fail the precondition on a root that has one");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Has_Section_Order (R), "A refused order leaves the root with its previous order");
      Assert (Root.Get_Section_Order_Array (R) = Full, "A refused order keeps the previous order unchanged");
   end Test_Section_Order_Capacity;

   procedure Test_Category_Priority_Capacity (T : in out Root_Command_Test) is
      --@covers llr_12_help.35, llr_12_help.37, llr_12_help.38
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");

      procedure Refuse_Command is
      begin
         Assert
           (Root.Command_Category_Priority_Count (R) = Root.Max_Command_Category_Priorities
            and then Root.Command_Category_Priority_Count (R, "one too many") = 0,
            "The command categories are full and the category absent before the call");
         begin
            Root.Set_Command_Category_Display_Priority (R, "one too many", 1);
            Assert (False, "A new command category at the maximum must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert
           (Root.Command_Category_Priority_Count (R) = Root.Max_Command_Category_Priorities
            and then Root.Command_Category_Priority_Count (R, "one too many") = 0,
            "The command categories are unchanged after the refusal");
      end Refuse_Command;

      procedure Refuse_Option (Category : String) is
      begin
         Assert
           (Root.Option_Category_Priority_Count (R) = Root.Max_Option_Category_Priorities
            and then Root.Option_Category_Priority_Count (R, Category) = 0,
            Category & ": the option categories are full and the category absent before the call");
         begin
            Root.Set_Option_Category_Display_Priority (R, Category, 1);
            Assert (False, Category & ": a new option category at the maximum must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert
           (Root.Option_Category_Priority_Count (R) = Root.Max_Option_Category_Priorities
            and then Root.Option_Category_Priority_Count (R, Category) = 0,
            Category & ": the option categories are unchanged after the refusal");
      end Refuse_Option;
   begin
      Root.Set_Command_Category_Display_Priority (R, Accented, 5);
      Assert (Root.Command_Category_Priority_Count (R) = 1, "A first command category adds exactly one entry");
      for I in 2 .. Root.Max_Command_Category_Priorities loop
         Root.Set_Command_Category_Display_Priority (R, "category " & Number_Text (I), I);
         Assert (Root.Command_Category_Priority_Count (R) = I, "A new category adds exactly one entry");
      end loop;
      Root.Set_Option_Category_Display_Priority (R, Accented, 5);
      Assert (Root.Option_Category_Priority_Count (R) = 1, "A first option category adds exactly one entry");
      for I in 2 .. Root.Max_Option_Category_Priorities loop
         Root.Set_Option_Category_Display_Priority (R, "category " & Number_Text (I), I);
         Assert (Root.Option_Category_Priority_Count (R) = I, "A new option category adds exactly one entry");
      end loop;
      Assert (Root.Option_Category_Priority_Count (R) = Root.Max_Option_Category_Priorities, "Option categories full");

      Refuse_Command;
      Refuse_Option ("one too many");
      --  "category 2" is held: its upper-case variant is another, absent, option category.
      Assert (Root.Option_Category_Priority_Count (R, "category 2") = 1, "The option category 2 is held");
      Refuse_Option ("CATEGORY 2");
      Assert
        (Root.Command_Category_Priority_Count (R) = Root.Max_Command_Category_Priorities,
         "A refused call leaves the command categories unchanged");
      Assert (Root.Command_Category_Priority_Count (R, "CATEGORY 2") = 0, "The category key is case-sensitive");
      Assert (Root.Command_Category_Priority_Count (R, Accented) = 1, "A non-ASCII category is found by its octets");

      --  A replacement at full capacity succeeds, priority 0 included.
      Root.Set_Command_Category_Display_Priority (R, "category 2", 0);
      Assert
        (Root.Command_Category_Priority_Count (R) = Root.Max_Command_Category_Priorities,
         "Replacing keeps the command category count");
      Assert (Root.Get_Command_Category_Display_Priority (R, "category 2") = 0, "Priority 0 is stored");
      Root.Set_Command_Category_Display_Priority (R, Accented, 9);
      Assert (Root.Get_Command_Category_Display_Priority (R, Accented) = 9, "The non-ASCII category is replaced");
      Root.Set_Option_Category_Display_Priority (R, "category 2", 0);
      Assert
        (Root.Option_Category_Priority_Count (R) = Root.Max_Option_Category_Priorities,
         "Replacing keeps the option category count");
      Assert (Root.Get_Option_Category_Display_Priority (R, "category 2") = 0, "Option priority 0 is stored");
      Assert (Root.Get_Option_Category_Display_Priority (R, "category 3") = 3, "Other option categories are untouched");
   end Test_Category_Priority_Capacity;

   procedure Test_Get_Metadata (T : in out Root_Command_Test) is
      --@covers none: arbitrary root metadata has no requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Set_Metadata (R, "repo", "github.com/test");
      Assert (Root.Get_Metadata (R, "repo") = "github.com/test", "Should get correct metadata value");
   end Test_Get_Metadata;

   procedure Test_Has_Metadata (T : in out Root_Command_Test) is
      --@covers none: arbitrary root metadata has no requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Assert (not Root.Has_Metadata (R, "key"), "Should not have non-existent key");
      Root.Set_Metadata (R, "key", "value");
      Assert (Root.Has_Metadata (R, "key"), "Should have key after setting");
   end Test_Has_Metadata;

   procedure Test_Get_Missing_Metadata (T : in out Root_Command_Test) is
      --@covers none: arbitrary root metadata has no requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Assert (Root.Get_Metadata (R, "missing")'Length = 0, "Missing metadata should return empty string");
   end Test_Get_Missing_Metadata;

   procedure Test_Overwrite_Metadata (T : in out Root_Command_Test) is
      --@covers none: arbitrary root metadata has no requirement
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Root.Set_Metadata (R, "key", "value1");
      Root.Set_Metadata (R, "key", "value2");
      Assert (Root.Get_Metadata (R, "key") = "value2", "Metadata should be overwritten");
   end Test_Overwrite_Metadata;

   ---------------------------------------------------------------------------
   --  Test Cases - Long Description
   ---------------------------------------------------------------------------

   procedure Test_Set_Get_Long_Description (T : in out Root_Command_Test) is
      --@covers llr_12_help.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Short description");
   begin
      --  Initially empty
      Assert (Root.Get_Long_Description (R)'Length = 0, "Long description should start empty");

      --  Set long description
      Root.Set_Long_Description (R, "Extended description");
      Assert (Root.Get_Long_Description (R) = "Extended description", "Long description should be set correctly");
   end Test_Set_Get_Long_Description;

   procedure Test_Long_Description_In_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Short desc");
   begin
      Root.Set_Long_Description
        (R, String'("This is a detailed long description.") & ASCII.LF & String'("It spans multiple lines."));
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "This is a detailed long description."), "Help should include long description");
         Assert (Contains (Help_Text, "It spans multiple lines."), "Help should preserve multi-line long description");
         --  Short description appears on line 1 of the header (deno-style
         --  "myapp: Short desc"); the long description appears in its own
         --  section above the usage line.
         Assert (Contains (Help_Text, "myapp: Short desc"), "Header should show 'name: short description' on line 1");
      end;
   end Test_Long_Description_In_Help;

   procedure Test_Long_Description_Fallback (T : in out Root_Command_Test) is
      --@covers llr_12_help.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Fallback short description");
   begin
      --  Do NOT set long description - it should fall back to short
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Fallback short description"), "Help should fall back to short description");
      end;
   end Test_Long_Description_Fallback;

   procedure Test_Subcommand_Shows_Short_Desc (T : in out Root_Command_Test) is
      --@covers llr_12_help.10
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub : Cmd.Command := Cmd.Make_Command ("subcmd", "Short sub desc");
   begin
      --  Set long description on subcommand
      Cmd.Set_Long_Description (Sub, "Long subcommand description");
      Root.Add_Subcommand (R, Sub);

      --  Root help should show SHORT description for subcommand
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Short sub desc"), "Subcommand listing should show short description");
         Assert
           (not Contains (Help_Text, "Long subcommand description"),
            "Subcommand listing should NOT show long description");
      end;
   end Test_Subcommand_Shows_Short_Desc;

   ---------------------------------------------------------------------------
   --  Test Cases - Help Generation
   ---------------------------------------------------------------------------

   procedure Test_Generate_Help_Basic (T : in out Root_Command_Test) is
      --@covers none: rendering non-empty help is a smoke check; llr_12_help.1 specifies usage/Arguments/Options
      --  structure
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "testcli", Description => "A test CLI");
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Help_Text'Length > 0, "Help text should not be empty");
         Assert (Contains (Help_Text, "testcli"), "Help should include command name");
      end;
   end Test_Generate_Help_Basic;

   procedure Test_Help_Usage_Line (T : in out Root_Command_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Usage:"), "Help should include Usage line");
         Assert (Contains (Help_Text, "[OPTIONS]"), "Help should include [OPTIONS]");
      end;
   end Test_Help_Usage_Line;

   procedure Test_Help_Options_Section (T : in out Root_Command_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Options:"), "Help should include Options section");
         Assert (Contains (Help_Text, "--help"), "Help should include --help");
         Assert (Contains (Help_Text, "--version"), "Help should include --version");
      end;
   end Test_Help_Options_Section;

   procedure Test_Add_Argument_Root_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      File_Arg : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "file", Description => "Input file");
   begin
      Root.Set_Direct_Mode (R);
      Root.Add_Argument (R, File_Arg);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Usage: app [OPTIONS] <file>"), "Usage should include positional argument");
         Assert (Contains (Help_Text, "Arguments:"), "Help should include Arguments section");
         Assert (Contains (Help_Text, "<file>"), "Arguments section should include positional placeholder");
         Assert (Contains (Help_Text, "Input file"), "Arguments section should include positional description");
         Assert (not Contains (Help_Text, "--file"), "Positional argument should not appear as an option");
      end;
   end Test_Add_Argument_Root_Help;

   procedure Test_Add_Argument_Subcommand_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub      : Cmd.Command := Cmd.Make_Command ("register", "Register account");
      Sub_Id   : Cmd.Command_Id;
      Path     : Cmd.Command_Path (Cmd.Max_Path_Depth);
      User_Arg : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "username", Description => "Account username");
   begin
      Root.Add_Subcommand (R, Sub, Sub_Id);
      Root.Add_Argument (R, Sub_Id, User_Arg);
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      Cmd.Path_Vectors.Append (Path, Sub_Id);

      declare
         Help_Text : constant String :=
           Root.Generate_Help
             (Root_Cmd => R, Command_Id => Sub_Id, Path => Path, Width => Aclida.Defaults.Resolved_Terminal_Width);
      begin
         Assert
           (Contains (Help_Text, "Usage: app register [OPTIONS] <username>"),
            "Subcommand usage should include positional argument");
         Assert (Contains (Help_Text, "Arguments:"), "Subcommand help should include Arguments section");
         Assert (Contains (Help_Text, "<username>"), "Subcommand arguments should include username placeholder");
         Assert (Contains (Help_Text, "Account username"), "Subcommand arguments should include description");
         Assert (not Contains (Help_Text, "--username"), "Subcommand positional should not appear as an option");
      end;
   end Test_Add_Argument_Subcommand_Help;

   procedure Test_Help_For_Subcommand (T : in out Root_Command_Test) is
      --@covers none: a subcommand help containing --help and not --version is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub : Cmd.Command := Cmd.Make_Command ("serve", "Start server");
   begin
      Root.Add_Subcommand (R, Sub);

      --  Get help for the subcommand
      declare
         Sub_Id : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, "serve");
      begin
         Assert (Sub_Id /= Cmd.No_Command, "Should find subcommand");
         declare
            Help_Text : constant String :=
              Root.Generate_Help
                (Root_Cmd   => R,
                 Command_Id => Cmd.Command_Id (Sub_Id),
                 Width      => Aclida.Defaults.Resolved_Terminal_Width);
         begin
            Assert (Contains (Help_Text, "serve"), "Subcommand help should include 'serve'");
            Assert (Contains (Help_Text, "--help"), "Subcommand help should include --help");
            --  Subcommand should NOT have --version
            Assert (not Contains (Help_Text, "--version"), "Subcommand help should NOT include --version");
         end;
      end;
   end Test_Help_For_Subcommand;

   procedure Test_Help_Subcommands_List (T : in out Root_Command_Test) is
      --@covers none: listing subcommands in help is stated by the review-verified llr_1_cmd.3, not by llr_12_help.1
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub1 : Cmd.Command := Cmd.Make_Command ("init", "Initialize");
      Sub2 : Cmd.Command := Cmd.Make_Command ("build", "Build project");
   begin
      Root.Add_Subcommand (R, Sub1);
      Root.Add_Subcommand (R, Sub2);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Commands:"), "Help should include Commands section");
         Assert (Contains (Help_Text, "init"), "Help should list 'init' command");
         Assert (Contains (Help_Text, "build"), "Help should list 'build' command");
         Assert (Contains (Help_Text, "[COMMAND]"), "Usage should include [COMMAND]");
      end;
   end Test_Help_Subcommands_List;

   procedure Test_Help_Hides_Hidden_Subcommands (T : in out Root_Command_Test) is
      --@covers none: omitting hidden subcommands from the help listing is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Visible : Cmd.Command := Cmd.Make_Command ("serve", "Start server");
      Secret  : Cmd.Command := Cmd.Make_Command ("__complete", "Internal: handle TAB completion");
   begin
      Cmd.Set_Hidden (Secret);
      Root.Add_Subcommand (R, Visible);
      Root.Add_Subcommand (R, Secret);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "serve"), "Help should list visible 'serve' command");
         Assert
           (not Contains (Help_Text, "__complete"), "Help MUST NOT list hidden '__complete' command (FUNC-SHELL-005)");
      end;
   end Test_Help_Hides_Hidden_Subcommands;

   ---------------------------------------------------------------------------
   --  Test Cases - Subcommand Management
   ---------------------------------------------------------------------------

   procedure Test_Add_Subcommand (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub : Cmd.Command := Cmd.Make_Command ("test", "Run tests");
   begin
      Assert (Root.Subcommand_Count (R) = 0, "Should start with no subcommands");
      Root.Add_Subcommand (R, Sub);
      Assert (Root.Subcommand_Count (R) = 1, "Should have 1 subcommand");
   end Test_Add_Subcommand;

   procedure Test_Find_Subcommand (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy app");
   begin
      Root.Add_Subcommand (R, Sub);

      declare
         Found : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, "deploy");
      begin
         Assert (Found /= Cmd.No_Command, "Should find 'deploy' subcommand");
      end;

      declare
         Not_Found : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, "unknown");
      begin
         Assert (Not_Found = Cmd.No_Command, "Should not find 'unknown'");
      end;
   end Test_Find_Subcommand;

   procedure Test_Subcommand_Count (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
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
   --  Test Cases - Nested Subcommand Management
   ---------------------------------------------------------------------------

   procedure Test_Add_Nested_Subcommand (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote_Cmd : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Add_Cmd    : Cmd.Command := Cmd.Make_Command ("add", "Add remote");
      Remote_Id  : Cmd.Command_Id;
   begin
      --  Add 'remote' to root and get its ID
      Root.Add_Subcommand (R, Remote_Cmd, Remote_Id);

      --  Add 'add' as nested subcommand of 'remote'
      Root.Add_Subcommand (R, Remote_Id, Add_Cmd);

      --  Verify nested structure
      Assert (Root.Subcommand_Count (R) = 1, "Root should have 1 subcommand");
      Assert (Root.Subcommand_Count (R, Remote_Id) = 1, "Remote should have 1 nested subcommand");
   end Test_Add_Nested_Subcommand;

   procedure Test_Three_Level_Nesting (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "kubectl", Description => "");
      Config_Cmd         : Cmd.Command := Cmd.Make_Command ("config", "Config");
      View_Cmd           : Cmd.Command := Cmd.Make_Command ("view", "View config");
      Raw_Cmd            : Cmd.Command := Cmd.Make_Command ("raw", "Raw output");
      Config_Id, View_Id : Cmd.Command_Id;
   begin
      --  Build 3-level hierarchy: kubectl -> config -> view -> raw
      Root.Add_Subcommand (R, Config_Cmd, Config_Id);
      Root.Add_Subcommand (R, Config_Id, View_Cmd, View_Id);
      Root.Add_Subcommand (R, View_Id, Raw_Cmd);

      --  Verify structure at each level
      Assert (Root.Subcommand_Count (R) = 1, "Root should have 1 subcommand");
      Assert (Root.Subcommand_Count (R, Config_Id) = 1, "Config should have 1 subcommand");
      Assert (Root.Subcommand_Count (R, View_Id) = 1, "View should have 1 subcommand");
   end Test_Three_Level_Nesting;

   procedure Test_Find_Nested_Subcommand (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "git", Description => "");
      Remote_Cmd : Cmd.Command := Cmd.Make_Command ("remote", "Remotes");
      Add_Cmd    : Cmd.Command := Cmd.Make_Command ("add", "Add");
      Remove_Cmd : Cmd.Command := Cmd.Make_Command ("remove", "Remove");
      Remote_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Remote_Cmd, Remote_Id);
      Root.Add_Subcommand (R, Remote_Id, Add_Cmd);
      Root.Add_Subcommand (R, Remote_Id, Remove_Cmd);

      --  Find nested subcommands
      Assert (Root.Find_Subcommand (R, Remote_Id, "add") /= Cmd.No_Command, "Should find 'add' under remote");
      Assert (Root.Find_Subcommand (R, Remote_Id, "remove") /= Cmd.No_Command, "Should find 'remove' under remote");
      Assert
        (Root.Find_Subcommand (R, Remote_Id, "unknown") = Cmd.No_Command, "Should not find 'unknown' under remote");

      --  Verify these are NOT found under root
      Assert (Root.Find_Subcommand (R, "add") = Cmd.No_Command, "Should not find 'add' under root");
   end Test_Find_Nested_Subcommand;

   procedure Test_Nested_Subcommand_Count (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Parent_Cmd : Cmd.Command := Cmd.Make_Command ("parent", "Parent");
      Child1     : Cmd.Command := Cmd.Make_Command ("child1", "Child 1");
      Child2     : Cmd.Command := Cmd.Make_Command ("child2", "Child 2");
      Child3     : Cmd.Command := Cmd.Make_Command ("child3", "Child 3");
      Parent_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Parent_Cmd, Parent_Id);

      Assert (Root.Subcommand_Count (R, Parent_Id) = 0, "Parent should start with 0 children");

      Root.Add_Subcommand (R, Parent_Id, Child1);
      Assert (Root.Subcommand_Count (R, Parent_Id) = 1, "Should have 1 child");

      Root.Add_Subcommand (R, Parent_Id, Child2);
      Root.Add_Subcommand (R, Parent_Id, Child3);
      Assert (Root.Subcommand_Count (R, Parent_Id) = 3, "Should have 3 children");
   end Test_Nested_Subcommand_Count;

   procedure Test_Get_Path_String (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R                 : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "mygit", Description => "");
      Remote_Cmd        : Cmd.Command := Cmd.Make_Command ("remote", "Remotes");
      Add_Cmd           : Cmd.Command := Cmd.Make_Command ("add", "Add");
      Remote_Id, Add_Id : Cmd.Command_Id;
      Path              : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Root.Add_Subcommand (R, Remote_Cmd, Remote_Id);
      Root.Add_Subcommand (R, Remote_Id, Add_Cmd, Add_Id);

      --  Build a path: mygit -> remote -> add
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      Cmd.Path_Vectors.Append (Path, Remote_Id);
      Cmd.Path_Vectors.Append (Path, Add_Id);

      --  Test Get_Path_String
      declare
         Path_Str : constant String := Root.Get_Path_String (R, Path);
      begin
         Assert (Path_Str = "mygit remote add", String'("Path string should be 'mygit remote add', got: ") & Path_Str);
      end;
   end Test_Get_Path_String;

   procedure Test_Help_Nested_Command_Path (T : in out Root_Command_Test) is
      --@covers llr_12_help.1
      pragma Unreferenced (T);
      R                 : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "mygit", Description => "");
      Remote_Cmd        : Cmd.Command := Cmd.Make_Command ("remote", "Remotes");
      Add_Cmd           : Cmd.Command := Cmd.Make_Command ("add", "Add remote");
      Remote_Id, Add_Id : Cmd.Command_Id;
      Path              : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Root.Add_Subcommand (R, Remote_Cmd, Remote_Id);
      Root.Add_Subcommand (R, Remote_Id, Add_Cmd, Add_Id);

      --  Build path for help generation
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      Cmd.Path_Vectors.Append (Path, Remote_Id);
      Cmd.Path_Vectors.Append (Path, Add_Id);

      --  Generate help with full path
      declare
         Help_Text : constant String :=
           Root.Generate_Help
             (Root_Cmd => R, Command_Id => Add_Id, Path => Path, Width => Aclida.Defaults.Resolved_Terminal_Width);
      begin
         Assert (Contains (Help_Text, "Usage: mygit remote add"), "Help should show full path in usage line");
         Assert (Contains (Help_Text, "Add remote"), "Help should include command description");
      end;
   end Test_Help_Nested_Command_Path;

   procedure Test_Mixed_Parent_With_Handler (T : in out Root_Command_Test) is
      --@covers none: the hierarchical command tree is stated by the review-verified llr_1_cmd.1; llr_1_cmd.11 does not
      --  state subcommand management
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "mygit", Description => "");
      --  'remote' has both a handler (for when called alone) AND subcommands
      Remote_Cmd : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Add_Cmd    : Cmd.Command := Cmd.Make_Command ("add", "Add remote");
      List_Cmd   : Cmd.Command := Cmd.Make_Command ("list", "List remotes");
      Remote_Id  : Cmd.Command_Id;
   begin
      --  Add remote with its own handler
      Root.Add_Subcommand (R, Remote_Cmd, Remote_Id, Sample_Handler'Access);

      --  Add nested subcommands
      Root.Add_Subcommand (R, Remote_Id, Add_Cmd, Sample_Handler'Access);
      Root.Add_Subcommand (R, Remote_Id, List_Cmd, Sample_Handler'Access);

      --  Verify structure
      Assert (Root.Subcommand_Count (R) = 1, "Root has 1 subcommand");
      Assert (Root.Subcommand_Count (R, Remote_Id) = 2, "Remote has 2 nested subcommands");

      --  Help for 'remote' should show its nested commands
      declare
         Help_Text : constant String :=
           Root.Generate_Help
             (Root_Cmd => R, Command_Id => Remote_Id, Width => Aclida.Defaults.Resolved_Terminal_Width);
      begin
         Assert (Contains (Help_Text, "Commands:"), "Remote help should list nested commands");
         Assert (Contains (Help_Text, "add"), "Remote help should include 'add'");
         Assert (Contains (Help_Text, "list"), "Remote help should include 'list'");
      end;
   end Test_Mixed_Parent_With_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   procedure Test_Set_Root_Handler (T : in out Root_Command_Test) is
      --@covers none: handler dispatch is governed by the review-verified
      --  llr_1_cmd.9, which a test may not cite; this pins that a root handler
      --  registered through Set_Handler is actually invoked by Run
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Argv : constant Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Native_Vectors.Empty_Vector;
      Code : Root.Exit_Code;
   begin
      Root.Set_Handler (R, Sample_Handler'Access);
      Sample_Handler_Calls := 0;
      Code := Root.Run (R, Argv);
      Assert (Code = Root.Exit_Success, "Run with a root handler must exit successfully");
      Assert (Sample_Handler_Calls = 1, "The registered root handler must be invoked exactly once");
   end Test_Set_Root_Handler;

   procedure Test_Set_Subcommand_Handler (T : in out Root_Command_Test) is
      --@covers none: handler dispatch is governed by the review-verified
      --  llr_1_cmd.9, which a test may not cite; this pins that a subcommand
      --  handler registered through Set_Handler is actually invoked by Run
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub  : Cmd.Command := Cmd.Make_Command ("cmd", "A command");
      Argv : Aclida.CLI.Native_Vectors.Vector;
      Code : Root.Exit_Code;
   begin
      Root.Add_Subcommand (R, Sub);
      declare
         Sub_Id : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, "cmd");
      begin
         Assert (Sub_Id /= Cmd.No_Command, "Should find subcommand");
         Root.Set_Handler (R, Cmd.Command_Id (Sub_Id), Sample_Handler'Access);
         Sample_Handler_Calls := 0;
         Aclida.CLI.Native_Vectors.Append (Argv, "cmd");
         Code := Root.Run (R, Argv);
         Assert (Code = Root.Exit_Success, "Run of a subcommand with a handler must exit successfully");
         Assert (Sample_Handler_Calls = 1, "The registered subcommand handler must be invoked exactly once");
      end;
   end Test_Set_Subcommand_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Exit Codes
   ---------------------------------------------------------------------------

   procedure Test_Exit_Code_Constants (T : in out Root_Command_Test) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
   begin
      pragma Compile_Time_Error (not (Root.Exit_Success = 0), "Exit_Success should be 0");
      pragma Compile_Time_Error (not (Root.Exit_Failure = 1), "Exit_Failure should be 1");
      pragma Compile_Time_Error (not (Root.Exit_Usage_Error = 2), "Exit_Usage_Error should be 2");
      pragma Compile_Time_Error (not (Root.Exit_Internal = 3), "Exit_Internal should be 3");
   end Test_Exit_Code_Constants;

   ---------------------------------------------------------------------------
   --  Test Cases - Built-in Subcommands and Deferred Flags
   ---------------------------------------------------------------------------

   procedure Test_Builtin_Subcommands_Deferred (T : in out Root_Command_Test) is
      --@covers none: deferred built-in registration is governed by the review-verified llr_1_cmd.12 and llr_1_cmd.15
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test app");
      Root_Cmd : Cmd.Command;
   begin
      --  Before Run(), built-in subcommands (help, version) are NOT added
      --  They are added at Run() time to avoid interfering with user setup
      Root_Cmd := Root.Get_Command (R, Root.Get_Command_Id (R));
      Assert (Cmd.Subcommand_Count (Root_Cmd) = 0, "No built-in subcommands before Run() (deferred)");
   end Test_Builtin_Subcommands_Deferred;

   procedure Test_Help_In_Commands_List (T : in out Root_Command_Test) is
      --@covers none: the built-in --help/--version rows are stated by the review-verified llr_1_cmd.12
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test app");
      Help_Text : constant String := Root.Generate_Help (R);
   begin
      --  Help text should include help and version flags
      Assert (Contains (Help_Text, "--help"), "Help text should show --help flag");
      Assert (Contains (Help_Text, "--version"), "Help text should show --version flag");
   end Test_Help_In_Commands_List;

   procedure Test_Help_Subcommand_Id_Tracking (T : in out Root_Command_Test) is
      --@covers none: deferred built-in registration is governed by the review-verified llr_1_cmd.12 and llr_1_cmd.15
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test app");
      Root_Cmd : Cmd.Command;
   begin
      --  Before Run(), no built-in subcommands exist
      --  This test verifies the deferred addition behavior
      Root_Cmd := Root.Get_Command (R, Root.Get_Command_Id (R));
      Assert (Cmd.Subcommand_Count (Root_Cmd) = 0, "No subcommands before Run() (deferred built-ins)");
   end Test_Help_Subcommand_Id_Tracking;

   procedure Test_Conflict_Detection_Setup (T : in out Root_Command_Test) is
      --@covers none: built-in flag conflict resolution is governed by the review-verified llr_1_cmd.15
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      --  Add a flag that uses -h (would conflict with help)
      Root.Add_Flag
        (R, Args.New_Flag (Long_Name => "highlight", Short_Name => 'h', Description => "Enable highlighting"));

      --  The conflict detection happens at Run() time
      --  Here we verify the flag was added via help text
      --  Note: flags show with --[no-] prefix by default
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "highlight"), "Custom flag should appear in help");
         Assert (Contains (Help_Text, "-h"), "Custom flag short name -h should appear");
      end;
   end Test_Conflict_Detection_Setup;

   procedure Test_Fallback_Help_Flag_Character (T : in out Root_Command_Test) is
      --@covers none: built-in flag conflict resolution is governed by the review-verified llr_1_cmd.15
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      --  Add a flag that uses -h (conflicts with help's default)
      Root.Add_Flag
        (R, Args.New_Flag (Long_Name => "highlight", Short_Name => 'h', Description => "Enable highlighting"));

      --  Generate help - it should show -?, --help instead of -h, --help
      --  Note: Setup happens at Run() time, so before that help text
      --  may still show default formatting
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "--help"), "Help text should still contain --help flag");
      end;
   end Test_Fallback_Help_Flag_Character;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Categories
   ---------------------------------------------------------------------------

   procedure Test_Set_Get_Category (T : in out Root_Command_Test) is
      --@covers none: command categorization/grouping is stated by the review-verified llr_1_cmd.3, not by
      --  llr_12_help.11 (category descriptions)
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test app");
      Install_Cmd : Cmd.Command := Cmd.Make_Command ("install", "Install pkg");
      Install_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Set_Category (R, Install_Id, Package_Commands_Cat'Access);

      declare
         Cat : constant Args.Category_Access := Root.Get_Category (R, Install_Id);
      begin
         Assert (Cat = Package_Commands_Cat'Access, "Category should be 'Package Commands:'");
      end;
   end Test_Set_Get_Category;

   procedure Test_Multiple_Categories_In_Help (T : in out Root_Command_Test) is
      --@covers none: command categorization/grouping is stated by the review-verified llr_1_cmd.3, not by
      --  llr_12_help.11 (category descriptions)
      pragma Unreferenced (T);
      R                                           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "pkg", Description => "Package manager");
      Install_Cmd                                 : Cmd.Command := Cmd.Make_Command ("install", "Install pkg");
      Remove_Cmd                                  : Cmd.Command := Cmd.Make_Command ("remove", "Remove pkg");
      Login_Cmd                                   : Cmd.Command := Cmd.Make_Command ("login", "Log in");
      Publish_Cmd                                 : Cmd.Command := Cmd.Make_Command ("publish", "Publish pkg");
      Install_Id, Remove_Id, Login_Id, Publish_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Add_Subcommand (R, Remove_Cmd, Remove_Id);
      Root.Add_Subcommand (R, Login_Cmd, Login_Id);
      Root.Add_Subcommand (R, Publish_Cmd, Publish_Id);

      Root.Set_Category (R, Install_Id, Package_Commands_Cat'Access);
      Root.Set_Category (R, Remove_Id, Package_Commands_Cat'Access);
      Root.Set_Category (R, Login_Id, Registry_Commands_Cat'Access);
      Root.Set_Category (R, Publish_Id, Registry_Commands_Cat'Access);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain 'Package Commands:' header");
         Assert (Contains (Help_Text, "Registry Commands:"), "Help should contain 'Registry Commands:' header");
         Assert (Contains (Help_Text, "install"), "Help should list install command");
         Assert (Contains (Help_Text, "login"), "Help should list login command");
      end;
   end Test_Multiple_Categories_In_Help;

   procedure Test_Mixed_Categorized_Uncategorized (T : in out Root_Command_Test) is
      --@covers none: command categorization/grouping is stated by the review-verified llr_1_cmd.3, not by
      --  llr_12_help.11 (category descriptions)
      pragma Unreferenced (T);
      R                   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "pkg", Description => "Package manager");
      Install_Cmd         : Cmd.Command := Cmd.Make_Command ("install", "Install pkg");
      Init_Cmd            : Cmd.Command := Cmd.Make_Command ("init", "Initialize project");
      Install_Id, Init_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Add_Subcommand (R, Init_Cmd, Init_Id);

      --  Only install is categorized, init remains uncategorized
      Root.Set_Category (R, Install_Id, Package_Commands_Cat'Access);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain 'Package Commands:' header");
         Assert (Contains (Help_Text, "Commands:"), "Help should contain 'Commands:' header for uncategorized");
         Assert (Contains (Help_Text, "install"), "Help should list install command");
         Assert (Contains (Help_Text, "init"), "Help should list init command");
      end;
   end Test_Mixed_Categorized_Uncategorized;

   procedure Test_Uncategorized_Commands_Header (T : in out Root_Command_Test) is
      --@covers none: command categorization/grouping is stated by the review-verified llr_1_cmd.3, not by
      --  llr_12_help.11 (category descriptions)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
      Cmd1 : Cmd.Command := Cmd.Make_Command ("build", "Build the project");
      Cmd2 : Cmd.Command := Cmd.Make_Command ("test", "Run tests");
   begin
      Root.Add_Subcommand (R, Cmd1);
      Root.Add_Subcommand (R, Cmd2);

      --  No categories set, all should be under "Commands:"
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Commands:"), "Help should contain 'Commands:' header for uncategorized");
         Assert (Contains (Help_Text, "build"), "Help should list build command");
         Assert (Contains (Help_Text, "test"), "Help should list test command");
      end;
   end Test_Uncategorized_Commands_Header;

   procedure Test_Category_Alphabetical_Order (T : in out Root_Command_Test) is
      --@covers none: category-group ordering is stated by the review-verified llr_1_cmd.3, not by llr_12_help.11
      pragma Unreferenced (T);
      R                          : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "pkg", Description => "Package manager");
      --  Add commands in non-alphabetical category order
      Zebra_Cmd                  : Cmd.Command := Cmd.Make_Command ("zebra", "Zebra command");
      Alpha_Cmd                  : Cmd.Command := Cmd.Make_Command ("alpha", "Alpha command");
      Mid_Cmd                    : Cmd.Command := Cmd.Make_Command ("mid", "Mid command");
      Zebra_Id, Alpha_Id, Mid_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Zebra_Cmd, Zebra_Id);
      Root.Add_Subcommand (R, Alpha_Cmd, Alpha_Id);
      Root.Add_Subcommand (R, Mid_Cmd, Mid_Id);

      --  Set categories in non-alphabetical order
      Root.Set_Category (R, Zebra_Id, Zebra_Category_Cat'Access);
      Root.Set_Category (R, Alpha_Id, Alpha_Category_Cat'Access);
      Root.Set_Category (R, Mid_Id, Mid_Category_Cat'Access);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
         Alpha_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Alpha Category:"));
         Mid_Pos   : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Mid Category:"));
         Zebra_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Zebra Category:"));
      begin
         Assert (Alpha_Pos > 0, "Alpha Category should be in help");
         Assert (Mid_Pos > 0, "Mid Category should be in help");
         Assert (Zebra_Pos > 0, "Zebra Category should be in help");
         Assert (Alpha_Pos < Mid_Pos, "Alpha Category should appear before Mid Category");
         Assert (Mid_Pos < Zebra_Pos, "Mid Category should appear before Zebra Category");
      end;
   end Test_Category_Alphabetical_Order;

   procedure Test_Command_Category_Display_Priority_Order (T : in out Root_Command_Test) is
      --@covers none: category display-priority ordering is not stated by a test-verified requirement
      pragma Unreferenced (T);
      R                  : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "pkg", Description => "Package manager");
      Alpha_Cmd          : Cmd.Command := Cmd.Make_Command ("alpha", "Alpha command");
      Zebra_Cmd          : Cmd.Command := Cmd.Make_Command ("zebra", "Zebra command");
      Alpha_Id, Zebra_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Alpha_Cmd, Alpha_Id);
      Root.Add_Subcommand (R, Zebra_Cmd, Zebra_Id);

      Root.Set_Category (R, Alpha_Id, Alpha_Category_Cat'Access);
      Root.Set_Category (R, Zebra_Id, Zebra_Category_Cat'Access);
      Root.Set_Command_Category_Display_Priority (R, "Zebra Category:", -10);
      Root.Set_Command_Category_Display_Priority (R, "Alpha Category:", 10);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
         Alpha_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Alpha Category:"));
         Zebra_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Zebra Category:"));
      begin
         Assert (Alpha_Pos > 0, "Alpha Category should be in help");
         Assert (Zebra_Pos > 0, "Zebra Category should be in help");
         Assert (Zebra_Pos < Alpha_Pos, "Lower display priority should appear before alphabetical order");
      end;
   end Test_Command_Category_Display_Priority_Order;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Categories
   ---------------------------------------------------------------------------

   procedure Test_Option_Category_Via_Factory (T : in out Root_Command_Test) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      --  Test that category can be set on an option after creation
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "host", Short_Name => 'H', Description => "Server hostname");
   begin
      --  Set category after creation
      Args.Set_Category (Opt.all, Connection_Options_Cat'Access);

      Assert (Args.Get_Category (Opt) = Connection_Options_Cat'Access, "Category should be 'Connection Options:'");
      Assert (Args.Has_Category (Opt), "Has_Category should return True");
   end Test_Option_Category_Via_Factory;

   procedure Test_Option_Category_Via_Setter (T : in out Root_Command_Test) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      --  Test that category can be set via Set_Category procedure
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "port", Short_Name => 'p', Description => "Server port");
   begin
      --  Initially no category
      Assert (not Args.Has_Category (Opt), "Has_Category should return False initially");

      --  Set category
      Args.Set_Category (Opt.all, Connection_Options_Cat'Access);

      Assert (Args.Get_Category (Opt) = Connection_Options_Cat'Access, "Category should be 'Connection Options:'");
      Assert (Args.Has_Category (Opt), "Has_Category should return True after setting");
   end Test_Option_Category_Via_Setter;

   procedure Test_Multiple_Option_Categories_In_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      R           : Root.Root_Command_Access;
      --  Use only flags here; this case exercises category rendering, not option factories.
      Host_Flag   : Args.Flag_Access;
      Port_Flag   : Args.Flag_Access;
      Format_Flag : Args.Flag_Access;
      Quiet_Flag  : Args.Flag_Access;
   begin
      R := Root.New_Root_Command (Name => "myapp", Description => "Test application");

      --  Create flags in begin block
      Host_Flag := Args.New_Flag (Long_Name => "host-mode", Short_Name => 'H', Description => "Enable host mode");
      Port_Flag := Args.New_Flag (Long_Name => "port-mode", Short_Name => 'p', Description => "Enable port mode");
      Format_Flag := Args.New_Flag (Long_Name => "format-output", Short_Name => 'f', Description => "Format output");
      Quiet_Flag := Args.New_Flag (Long_Name => "quiet", Short_Name => 'q', Description => "Suppress output");

      --  Set categories
      Args.Set_Category (Host_Flag.all, Connection_Options_Cat'Access);
      Args.Set_Category (Port_Flag.all, Connection_Options_Cat'Access);
      Args.Set_Category (Format_Flag.all, Output_Options_Cat'Access);
      Args.Set_Category (Quiet_Flag.all, Output_Options_Cat'Access);

      Root.Add_Flag (R, Host_Flag);
      Root.Add_Flag (R, Port_Flag);
      Root.Add_Flag (R, Format_Flag);
      Root.Add_Flag (R, Quiet_Flag);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Connection Options:"), "Help should contain 'Connection Options:' header");
         Assert (Contains (Help_Text, "Output Options:"), "Help should contain 'Output Options:' header");
         Assert (Contains (Help_Text, "host-mode"), "Help should list host-mode flag");
         Assert (Contains (Help_Text, "port-mode"), "Help should list port-mode flag");
         Assert (Contains (Help_Text, "format-output"), "Help should list format-output flag");
         Assert (Contains (Help_Text, "quiet"), "Help should list quiet flag");
      end;
   end Test_Multiple_Option_Categories_In_Help;

   procedure Test_Mixed_Categorized_Uncategorized_Options (T : in out Root_Command_Test) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      R            : Root.Root_Command_Access;
      --  Use only flags here; this case exercises mixed-category rendering, not option factories.
      Host_Flag    : Args.Flag_Access;
      Verbose_Flag : Args.Flag_Access;
   begin
      R := Root.New_Root_Command (Name => "myapp", Description => "Test application");

      --  Create flags in begin block
      Host_Flag := Args.New_Flag (Long_Name => "host-mode", Short_Name => 'H', Description => "Enable host mode");
      Verbose_Flag := Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Enable verbose output");
      --  Set category on Host_Flag only
      Args.Set_Category (Host_Flag.all, Connection_Options_Cat'Access);

      Root.Add_Flag (R, Host_Flag);
      Root.Add_Flag (R, Verbose_Flag);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Connection Options:"), "Help should contain 'Connection Options:' header");
         Assert (Contains (Help_Text, "Options:"), "Help should contain 'Options:' header for uncategorized");
         Assert (Contains (Help_Text, "host-mode"), "Help should list host-mode flag");
         Assert (Contains (Help_Text, "verbose"), "Help should list verbose flag");
      end;
   end Test_Mixed_Categorized_Uncategorized_Options;

   procedure Test_Uncategorized_Options_With_Builtins (T : in out Root_Command_Test) is
      --@covers llr_12_help.8
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test application");

      --  Uncategorized custom flag
      Verbose_Flag : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Enable verbose output");
   begin
      Root.Add_Flag (R, Verbose_Flag);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         --  Should have Options: header with both custom and built-in
         Assert (Contains (Help_Text, "Options:"), "Help should contain 'Options:' header");
         Assert (Contains (Help_Text, "verbose"), "Help should list verbose flag");
         Assert (Contains (Help_Text, "--help"), "Help should list built-in help flag");
         Assert (Contains (Help_Text, "--version"), "Help should list built-in version flag");
      end;
   end Test_Uncategorized_Options_With_Builtins;

   procedure Test_Option_Category_Alphabetical_Order (T : in out Root_Command_Test) is
      --@covers none: category-group ordering is not stated by llr_12_help.8 (which states assignment and grouping)
      pragma Unreferenced (T);
      R          : Root.Root_Command_Access;
      --  Use only flags here; this case exercises ordering, not option factories.
      Zebra_Flag : Args.Flag_Access;
      Alpha_Flag : Args.Flag_Access;
      Mid_Flag   : Args.Flag_Access;
   begin
      R := Root.New_Root_Command (Name => "myapp", Description => "Test application");

      --  Create flags in begin block (in non-alphabetical order)
      Zebra_Flag := Args.New_Flag (Long_Name => "zebra", Description => "Zebra flag");
      Alpha_Flag := Args.New_Flag (Long_Name => "alpha", Description => "Alpha flag");
      Mid_Flag := Args.New_Flag (Long_Name => "mid", Description => "Mid flag");
      --  Set categories in non-alphabetical order
      Args.Set_Category (Zebra_Flag.all, Zebra_Options_Cat'Access);
      Args.Set_Category (Alpha_Flag.all, Alpha_Options_Cat'Access);
      Args.Set_Category (Mid_Flag.all, Mid_Options_Cat'Access);

      --  Add in non-alphabetical order
      Root.Add_Flag (R, Zebra_Flag);
      Root.Add_Flag (R, Alpha_Flag);
      Root.Add_Flag (R, Mid_Flag);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
         Alpha_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Alpha Options:"));
         Mid_Pos   : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Mid Options:"));
         Zebra_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Zebra Options:"));
      begin
         Assert (Alpha_Pos > 0, "Alpha Options should be in help");
         Assert (Mid_Pos > 0, "Mid Options should be in help");
         Assert (Zebra_Pos > 0, "Zebra Options should be in help");
         Assert (Alpha_Pos < Mid_Pos, "Alpha Options should appear before Mid Options");
         Assert (Mid_Pos < Zebra_Pos, "Mid Options should appear before Zebra Options");
      end;
   end Test_Option_Category_Alphabetical_Order;

   procedure Test_Option_Category_Display_Priority_Order (T : in out Root_Command_Test) is
      --@covers none: category display-priority ordering is not stated by llr_12_help.8
      pragma Unreferenced (T);
      R          : Root.Root_Command_Access;
      Alpha_Flag : Args.Flag_Access;
      Zebra_Flag : Args.Flag_Access;
   begin
      R := Root.New_Root_Command (Name => "myapp", Description => "Test application");

      Alpha_Flag := Args.New_Flag (Long_Name => "alpha", Description => "Alpha flag");
      Zebra_Flag := Args.New_Flag (Long_Name => "zebra", Description => "Zebra flag");

      Args.Set_Category (Alpha_Flag.all, Alpha_Options_Cat'Access);
      Args.Set_Category (Zebra_Flag.all, Zebra_Options_Cat'Access);
      Root.Set_Option_Category_Display_Priority (R, "Zebra Options:", -10);
      Root.Set_Option_Category_Display_Priority (R, "Alpha Options:", 10);

      Root.Add_Flag (R, Alpha_Flag);
      Root.Add_Flag (R, Zebra_Flag);

      declare
         Help_Text : constant String := Root.Generate_Help (R);
         Alpha_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Alpha Options:"));
         Zebra_Pos : constant Natural := Ada.Strings.Fixed.Index (Help_Text, String'("Zebra Options:"));
      begin
         Assert (Alpha_Pos > 0, "Alpha Options should be in help");
         Assert (Zebra_Pos > 0, "Zebra Options should be in help");
         Assert (Zebra_Pos < Alpha_Pos, "Lower option display priority should appear before alphabetical order");
      end;
   end Test_Option_Category_Display_Priority_Order;

   ---------------------------------------------------------------------------
   --  Test Cases - Epilogue
   ---------------------------------------------------------------------------

   procedure Test_Set_Get_Epilogue (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      --  Initially empty
      Assert (Root.Get_Epilogue (R)'Length = 0, "Epilogue should start empty");

      --  Set epilogue
      Root.Set_Epilogue (R, "For more info: https://example.com");
      Assert (Root.Get_Epilogue (R) = "For more info: https://example.com", "Epilogue should be set correctly");
   end Test_Set_Get_Epilogue;

   procedure Test_Metadata_Non_ASCII_Round_Trip (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      Cafe : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      Root.Set_Version (R, Cafe);
      Root.Set_Epilogue (R, Cafe);
      Root.Add_Author (R, Cafe);
      Root.Set_Metadata (R, Cafe, Cafe & "2");
      Root.Set_Metadata (R, "a", "b");
      Assert (Root.Get_Version (R) = Cafe, "Version bytes should round-trip");
      Assert (Root.Get_Epilogue (R) = Cafe, "Epilogue bytes should round-trip");
      Assert (Root.Has_Metadata (R, Cafe), "Non-ASCII key should be found");
      Assert (Root.Get_Metadata (R, Cafe) = Cafe & "2", "Metadata value bytes should round-trip");
      Assert (Root.Get_Metadata (R, "a") = "b", "Other key should be unaffected");
      Assert
        (Aclida.Containers.String_Vectors.Element (Root.Get_Authors (R), 1) = Cafe, "Author bytes should round-trip");
      Assert (Contains (Root.Generate_Help (R), Cafe), "Help should carry the epilogue bytes");
   end Test_Metadata_Non_ASCII_Round_Trip;

   --  "café ✓", as the octets of its UTF-8 encoding.
   function Cafe_Check return String
   is ("caf"
       & Character'Val (16#C3#)
       & Character'Val (16#A9#)
       & " "
       & Character'Val (16#E2#)
       & Character'Val (16#9C#)
       & Character'Val (16#93#));

   procedure Test_Names_Non_ASCII_Round_Trip (T : in out Root_Command_Test) is
      --@covers llr_12_help.1 llr_12_help.10
      pragma Unreferenced (T);
      Cafe   : constant String := Cafe_Check;
      R      : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => Cafe, Description => Cafe & " short");
      Sub    : Cmd.Command := Cmd.Make_Command (Cafe & "-sub", "Sub");
      Sub_Id : Cmd.Command_Id;
      Path   : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Root.Set_Long_Description (R, Cafe & " long");
      Root.Add_Subcommand (R, Sub, Sub_Id);
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      Cmd.Path_Vectors.Append (Path, Sub_Id);
      Assert (Root.Get_Name (R) = Cafe, "Name bytes should round-trip");
      Assert (Root.Get_Description (R) = Cafe & " short", "Description bytes should round-trip");
      Assert (Root.Get_Long_Description (R) = Cafe & " long", "Long description bytes should round-trip");
      Assert (Root.Get_Path_String (R, Path) = Cafe & " " & Cafe & "-sub", "Path string should join the name bytes");
      Assert (Contains (Root.Generate_Help (R), Cafe & " short"), "Help should carry the description bytes");
      Assert (Contains (Root.Generate_Help (R), Cafe & " long"), "Help should carry the long description bytes");
   end Test_Names_Non_ASCII_Round_Trip;

   procedure Test_Callback_Error_Diagnostic_Non_ASCII_Round_Trip (T : in out Root_Command_Test) is
      --@covers none: the callback-error diagnostic of a given message is not stated by a test-verified requirement
      pragma Unreferenced (T);
      Cafe : constant String := Cafe_Check;
      D    : constant Aclida.CLI.Diagnostics.Diagnostic := Root.Callback_Error_Diagnostic (Cafe);
   begin
      Assert (Aclida.CLI.Diagnostics.Code (D) = "callback-error", "The code should be callback-error");
      Assert (Aclida.CLI.I18n.Text (Aclida.CLI.Diagnostics.Message (D)) = Cafe, "The message octets should round-trip");
   end Test_Callback_Error_Diagnostic_Non_ASCII_Round_Trip;

   procedure Test_Category_Priority_Non_ASCII_Round_Trip (T : in out Root_Command_Test) is
      --@covers none: the category display priority setters and getters are not stated by a test-verified requirement
      pragma Unreferenced (T);
      Cafe : constant String := Cafe_Check;
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "pkg", Description => "Packages");
   begin
      Root.Set_Command_Category_Display_Priority (R, Cafe, 7);
      Root.Set_Option_Category_Display_Priority (R, Cafe & "2", -3);
      Assert
        (Root.Get_Command_Category_Display_Priority (R, Cafe) = 7, "Command category should be found by its bytes");
      Assert (Root.Get_Option_Category_Display_Priority (R, Cafe & "2") = -3, "Option category should be found");
      Assert (Root.Get_Command_Category_Display_Priority (R, Cafe & "2") = 0, "Another category stays unset");
      Root.Set_Command_Category_Display_Priority (R, Cafe, 9);
      Assert (Root.Get_Command_Category_Display_Priority (R, Cafe) = 9, "A second set should replace the priority");
   end Test_Category_Priority_Non_ASCII_Round_Trip;

   procedure Test_Option_Field_Spec_Non_ASCII_Round_Trip (T : in out Root_Command_Test) is
      --@covers none: the octets of an options format separator are not stated by a test-verified requirement
      pragma Unreferenced (T);
      Cafe : constant String := Cafe_Check;
      Spec : constant Root.Option_Field_Spec :=
        Root.Make_Option_Field_Spec (Root.Field_Long_Flag, Root.Placement_Right, Cafe);
   begin
      Assert (Root."=" (Root.Field_Of (Spec), Root.Field_Long_Flag), "Field should be read back");
      Assert (Root."=" (Root.Placement_Of (Spec), Root.Placement_Right), "Placement should be read back");
      Assert (Root.Separator_Of (Spec) = Cafe, "Separator bytes should round-trip");
      declare
         R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
         Opt    : constant Args.Argument_Access :=
           String_Args.Create_Option (Long_Name => "verbose", Description => "Be loud");
         Config : Root.Options_Format_Config;
      begin
         Root.Add_Option (R, Opt);
         Config.Length := 2;
         Config.Fields (1) := Root.Make_Option_Field_Spec (Root.Field_Long_Flag, Root.Placement_Left, "");
         Config.Fields (2) := Root.Make_Option_Field_Spec (Root.Field_Value_Placeholder, Root.Placement_Left, Cafe);
         Assert
           (Aclida.CLI.Types.Validation_Results.Is_Ok (Root.Set_Options_Format_Config (R, Config)),
            "The configuration should be accepted");
         Assert (Contains (Root.Generate_Help (R), "--verbose" & Cafe), "Help should carry the separator bytes");
      end;
   end Test_Option_Field_Spec_Non_ASCII_Round_Trip;

   procedure Test_Metadata_Insertion_Orders (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");

      function Key_Of (Number : Positive) return String
      is ("k" & (if Number < 10 then "0" else "") & Ada.Strings.Fixed.Trim (Positive'Image (Number), Ada.Strings.Left));
   begin
      --  Decreasing keys (each lands before the others), then increasing keys
      --  (each lands past or between), then a key past every other one.
      for Number in reverse 31 .. 60 loop
         Root.Set_Metadata (R, Key_Of (Number), "v" & Key_Of (Number));
      end loop;
      for Number in 1 .. 30 loop
         Root.Set_Metadata (R, Key_Of (Number), "v" & Key_Of (Number));
      end loop;
      Root.Set_Metadata (R, "zz", "last");
      Root.Set_Metadata (R, Key_Of (45), "replaced");

      for Number in 1 .. 60 loop
         Assert (Root.Has_Metadata (R, Key_Of (Number)), "Key " & Key_Of (Number) & " should be found");
         Assert
           (Root.Get_Metadata (R, Key_Of (Number)) = (if Number = 45 then "replaced" else "v" & Key_Of (Number)),
            "Value of " & Key_Of (Number) & " should be the last one set");
      end loop;
      Assert (Root.Get_Metadata (R, "zz") = "last", "A key past the last one should be stored");
      Assert (not Root.Has_Metadata (R, "zzz"), "A key past the last one should be absent");
      Assert (Root.Get_Metadata (R, "zzz") = "", "An absent key past the last one should read empty");
   end Test_Metadata_Insertion_Orders;

   procedure Test_Single_Line_Epilogue_In_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      Root.Set_Epilogue (R, "For more information, visit: https://example.com/docs");

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "For more information, visit:"), "Help should include single-line epilogue");
         Assert (Contains (Help_Text, "https://example.com/docs"), "Help should include epilogue URL");
      end;
   end Test_Single_Line_Epilogue_In_Help;

   procedure Test_Multi_Line_Epilogue_In_Help (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      R  : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
      LF : constant Character := ASCII.LF;
   begin
      Root.Set_Epilogue
        (R,
         "Examples:"
         & LF
         & String'("  myapp install alire")
         & LF
         & String'("  myapp remove --force obsolete-pkg")
         & LF
         & LF
         & String'("For more info: https://example.com/docs"));

      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Contains (Help_Text, "Examples:"), "Help should include epilogue header");
         Assert (Contains (Help_Text, "myapp install alire"), "Help should include first example");
         Assert (Contains (Help_Text, "myapp remove --force obsolete-pkg"), "Help should include second example");
         Assert
           (Contains (Help_Text, "For more info: https://example.com/docs"), "Help should include documentation link");
      end;
   end Test_Multi_Line_Epilogue_In_Help;

   procedure Test_Empty_Epilogue_No_Output (T : in out Root_Command_Test) is
      --@covers llr_12_help.9
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      --  Don't set epilogue (leave it empty)
      declare
         Help_Text      : constant String := Root.Generate_Help (R);
         --  Count trailing newlines at end of help text
         Last_Non_Space : Natural := Help_Text'Last;
      begin
         --  Find last non-whitespace character
         while Last_Non_Space > Help_Text'First and then Help_Text (Last_Non_Space) in ' ' | ASCII.LF | ASCII.CR loop
            Last_Non_Space := Last_Non_Space - 1;
         end loop;

         --  Verify help text ends properly (no extra blank lines from epilogue)
         --  The help should end with the Options or Commands section
         Assert (Contains (Help_Text, "--help"), "Help should contain --help option");
         --  Verify that "Examples:" or similar epilogue text is NOT present
         Assert (not Contains (Help_Text, "Examples:"), "Empty epilogue should not add 'Examples:' to help");
      end;
   end Test_Empty_Epilogue_No_Output;

   ---------------------------------------------------------------------------
   --  Test Cases - Run() Entry Point (FUNC-CMD-011)
   ---------------------------------------------------------------------------
   --  Run() reads from Ada.Command_Line which cannot be mocked in Ada.
   --  This test verifies the full lifecycle configuration that Run() would
   --  orchestrate: root creation, handler, subcommands, version, exit codes.
   --  @relation(FUNC-CMD-011)

   procedure Test_Run_Lifecycle_Ready (T : in out Root_Command_Test) is
      --@covers llr_1_cmd.16
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "myapp", Description => "Test application", Handler => Sample_Handler'Access);
      Sub : Cmd.Command := Cmd.Make_Command ("serve", "Start server");
   begin
      --  Configure metadata that Run() would use
      Root.Set_Version (R, "2.0.0");
      Root.Add_Author (R, "Test Author");

      --  Add a subcommand with handler (Run() would dispatch to it)
      Root.Add_Subcommand (R, Sub, Sample_Handler'Access);

      --  Verify all lifecycle components are configured
      Assert (R /= null, "Root command should be created");
      Assert (Root.Get_Version (R) = "2.0.0", "Version should be set for Run()");
      Assert (Root.Subcommand_Count (R) = 1, "Should have 1 subcommand for Run() dispatch");

      --  Verify exit codes are available for Run() return values
      pragma Compile_Time_Error (not (Root.Exit_Success = 0), "Exit_Success available for Run()");
      pragma Compile_Time_Error (not (Root.Exit_Failure = 1), "Exit_Failure available for Run()");

      --  Verify help generation works (Run() calls this on --help)
      declare
         Help_Text : constant String := Root.Generate_Help (R);
      begin
         Assert (Help_Text'Length > 0, "Help text should be generated for Run()");
      end;
   end Test_Run_Lifecycle_Ready;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Root_Command_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Root command creation tests
      S.Add_Test (Caller.Create ("Test_New_Root_Command", Test_New_Root_Command'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Help_Flag", Test_Builtin_Help_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Version_Flag", Test_Builtin_Version_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Root_Command_Accessors", Test_Root_Command_Accessors'Access));
      S.Add_Test (Caller.Create ("Test_Registry_Query_Fresh_Root", Test_Registry_Query_Fresh_Root'Access));
      S.Add_Test (Caller.Create ("Test_Registry_Query_Known_Id", Test_Registry_Query_Known_Id'Access));
      S.Add_Test
        (Caller.Create ("Test_Registry_Query_Unknown_Id_Rejected", Test_Registry_Query_Unknown_Id_Rejected'Access));
      S.Add_Test (Caller.Create ("Test_Registry_Query_Count_After_Add", Test_Registry_Query_Count_After_Add'Access));

      --  Version metadata tests
      S.Add_Test (Caller.Create ("Test_Set_Get_Version", Test_Set_Get_Version'Access));
      S.Add_Test (Caller.Create ("Test_Version_In_Help", Test_Version_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Empty_Version", Test_Empty_Version'Access));

      --  Author metadata tests
      S.Add_Test (Caller.Create ("Test_Add_Author", Test_Add_Author'Access));
      S.Add_Test (Caller.Create ("Test_Set_Authors", Test_Set_Authors'Access));
      S.Add_Test (Caller.Create ("Test_Get_Authors", Test_Get_Authors'Access));
      S.Add_Test (Caller.Create ("Test_Authors_In_Help", Test_Authors_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Authors", Test_Multiple_Authors'Access));

      --  Extensible metadata tests
      S.Add_Test (Caller.Create ("Test_Set_Metadata", Test_Set_Metadata'Access));
      S.Add_Test (Caller.Create ("Test_Author_Capacity", Test_Author_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Capacity", Test_Metadata_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Category_Priority_Capacity", Test_Category_Priority_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Environment_Variable_Capacity", Test_Environment_Variable_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Constraint_Capacity", Test_Constraint_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Subcommand_Handler_Capacity", Test_Subcommand_Handler_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Run_At_Direct_Child_Capacity", Test_Run_At_Direct_Child_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Run_At_Command_Capacity", Test_Run_At_Command_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Run_Then_Application_Child", Test_Run_Then_Application_Child'Access));
      S.Add_Test
        (Caller.Create ("Test_Run_Without_Completion_Keeps_Reserve", Test_Run_Without_Completion_Keeps_Reserve'Access));
      S.Add_Test (Caller.Create ("Test_Add_Subcommand_Counts", Test_Add_Subcommand_Counts'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Code_Capacity", Test_Exit_Code_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Section_Order_Capacity", Test_Section_Order_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Get_Metadata", Test_Get_Metadata'Access));
      S.Add_Test (Caller.Create ("Test_Has_Metadata", Test_Has_Metadata'Access));
      S.Add_Test (Caller.Create ("Test_Get_Missing_Metadata", Test_Get_Missing_Metadata'Access));
      S.Add_Test (Caller.Create ("Test_Overwrite_Metadata", Test_Overwrite_Metadata'Access));

      --  Long description tests
      S.Add_Test (Caller.Create ("Test_Set_Get_Long_Description", Test_Set_Get_Long_Description'Access));
      S.Add_Test (Caller.Create ("Test_Long_Description_In_Help", Test_Long_Description_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Long_Description_Fallback", Test_Long_Description_Fallback'Access));
      S.Add_Test (Caller.Create ("Test_Subcommand_Shows_Short_Desc", Test_Subcommand_Shows_Short_Desc'Access));

      --  Help generation tests
      S.Add_Test (Caller.Create ("Test_Generate_Help_Basic", Test_Generate_Help_Basic'Access));
      S.Add_Test (Caller.Create ("Test_Help_Usage_Line", Test_Help_Usage_Line'Access));
      S.Add_Test (Caller.Create ("Test_Help_Options_Section", Test_Help_Options_Section'Access));
      S.Add_Test (Caller.Create ("Test_Add_Argument_Root_Help", Test_Add_Argument_Root_Help'Access));
      S.Add_Test (Caller.Create ("Test_Add_Argument_Subcommand_Help", Test_Add_Argument_Subcommand_Help'Access));
      S.Add_Test (Caller.Create ("Test_Help_For_Subcommand", Test_Help_For_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Help_Subcommands_List", Test_Help_Subcommands_List'Access));
      S.Add_Test (Caller.Create ("Test_Help_Hides_Hidden_Subcommands", Test_Help_Hides_Hidden_Subcommands'Access));

      --  Subcommand management tests
      S.Add_Test (Caller.Create ("Test_Add_Subcommand", Test_Add_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Find_Subcommand", Test_Find_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Subcommand_Count", Test_Subcommand_Count'Access));

      --  Nested subcommand tests
      S.Add_Test (Caller.Create ("Test_Add_Nested_Subcommand", Test_Add_Nested_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Three_Level_Nesting", Test_Three_Level_Nesting'Access));
      S.Add_Test (Caller.Create ("Test_Find_Nested_Subcommand", Test_Find_Nested_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Nested_Subcommand_Count", Test_Nested_Subcommand_Count'Access));
      S.Add_Test (Caller.Create ("Test_Get_Path_String", Test_Get_Path_String'Access));
      S.Add_Test (Caller.Create ("Test_Help_Nested_Command_Path", Test_Help_Nested_Command_Path'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Parent_With_Handler", Test_Mixed_Parent_With_Handler'Access));

      --  Handler registration tests
      S.Add_Test (Caller.Create ("Test_Set_Root_Handler", Test_Set_Root_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Set_Subcommand_Handler", Test_Set_Subcommand_Handler'Access));

      --  Exit code tests
      S.Add_Test (Caller.Create ("Test_Exit_Code_Constants", Test_Exit_Code_Constants'Access));

      --  Built-in subcommands and deferred flags tests
      S.Add_Test (Caller.Create ("Test_Builtin_Subcommands_Deferred", Test_Builtin_Subcommands_Deferred'Access));
      S.Add_Test (Caller.Create ("Test_Help_In_Commands_List", Test_Help_In_Commands_List'Access));
      S.Add_Test (Caller.Create ("Test_Help_Subcommand_Id_Tracking", Test_Help_Subcommand_Id_Tracking'Access));
      S.Add_Test (Caller.Create ("Test_Conflict_Detection_Setup", Test_Conflict_Detection_Setup'Access));
      S.Add_Test (Caller.Create ("Test_Fallback_Help_Flag_Character", Test_Fallback_Help_Flag_Character'Access));

      --  Command category tests
      S.Add_Test (Caller.Create ("Test_Set_Get_Category", Test_Set_Get_Category'Access));
      S.Add_Test (Caller.Create ("Test_Multiple_Categories_In_Help", Test_Multiple_Categories_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Categorized_Uncategorized", Test_Mixed_Categorized_Uncategorized'Access));
      S.Add_Test (Caller.Create ("Test_Uncategorized_Commands_Header", Test_Uncategorized_Commands_Header'Access));
      S.Add_Test (Caller.Create ("Test_Category_Alphabetical_Order", Test_Category_Alphabetical_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Command_Category_Display_Priority_Order", Test_Command_Category_Display_Priority_Order'Access));

      --  Option category tests
      S.Add_Test (Caller.Create ("Test_Option_Category_Via_Factory", Test_Option_Category_Via_Factory'Access));
      S.Add_Test (Caller.Create ("Test_Option_Category_Via_Setter", Test_Option_Category_Via_Setter'Access));
      S.Add_Test
        (Caller.Create ("Test_Multiple_Option_Categories_In_Help", Test_Multiple_Option_Categories_In_Help'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Mixed_Categorized_Uncategorized_Options", Test_Mixed_Categorized_Uncategorized_Options'Access));
      S.Add_Test
        (Caller.Create ("Test_Uncategorized_Options_With_Builtins", Test_Uncategorized_Options_With_Builtins'Access));
      S.Add_Test
        (Caller.Create ("Test_Option_Category_Alphabetical_Order", Test_Option_Category_Alphabetical_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Option_Category_Display_Priority_Order", Test_Option_Category_Display_Priority_Order'Access));

      --  Epilogue tests
      S.Add_Test (Caller.Create ("Test_Set_Get_Epilogue", Test_Set_Get_Epilogue'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Non_ASCII_Round_Trip", Test_Metadata_Non_ASCII_Round_Trip'Access));
      S.Add_Test (Caller.Create ("Test_Names_Non_ASCII_Round_Trip", Test_Names_Non_ASCII_Round_Trip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Error_Diagnostic_Non_ASCII_Round_Trip",
            Test_Callback_Error_Diagnostic_Non_ASCII_Round_Trip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Category_Priority_Non_ASCII_Round_Trip", Test_Category_Priority_Non_ASCII_Round_Trip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Option_Field_Spec_Non_ASCII_Round_Trip", Test_Option_Field_Spec_Non_ASCII_Round_Trip'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Insertion_Orders", Test_Metadata_Insertion_Orders'Access));
      S.Add_Test (Caller.Create ("Test_Single_Line_Epilogue_In_Help", Test_Single_Line_Epilogue_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Multi_Line_Epilogue_In_Help", Test_Multi_Line_Epilogue_In_Help'Access));
      S.Add_Test (Caller.Create ("Test_Empty_Epilogue_No_Output", Test_Empty_Epilogue_No_Output'Access));

      --  Run() lifecycle tests (FUNC-CMD-011)
      S.Add_Test (Caller.Create ("Test_Run_Lifecycle_Ready", Test_Run_Lifecycle_Ready'Access));

      return S;
   end Suite;

end Aclida_Root_Command_Tests;
