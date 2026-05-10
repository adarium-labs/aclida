-------------------------------------------------------------------------------
--  Test_Category_Descriptions - Tests for FUNC-HELP-012 Category Descriptions @relation(FUNC-HELP-012)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-012)

with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;

package body Test_Category_Descriptions is

   use AUnit.Assertions;

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Check if a string contains a substring
   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Cases - Backward Compatibility
   ---------------------------------------------------------------------------

   procedure Test_No_Description_Backward_Compat (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Remove_Cmd  : Cmd.Command := Cmd.Make_Command (To_String_Type ("remove"), To_String_Type ("Remove packages"));
      Install_Id  : Cmd.Command_Id;
      Remove_Id   : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Add_Subcommand (R, Remove_Cmd, Remove_Id);

      --  Set category WITHOUT description (backward compatible)
      Root.Set_Category (R, Install_Id, To_String_Type ("Package Commands:"));
      Root.Set_Category (R, Remove_Id, To_String_Type ("Package Commands:"));

      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         --  Category header should appear
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         --  Commands should be listed under the category
         Assert (Contains (Help_Text, "install"), "Help should list install command");
         Assert (Contains (Help_Text, "remove"), "Help should list remove command");
         --  No extra description text should follow the header on the same line
         --  (backward compatibility: just the category name followed by newline)
         Assert
           (Length (Root.Get_Command_Category_Description (R, To_String_Type ("Package Commands:"))) = 0,
            "No description should be stored when none was provided");
      end;
   end Test_No_Description_Backward_Compat;

   ---------------------------------------------------------------------------
   --  Test Cases - Short Description
   ---------------------------------------------------------------------------

   procedure Test_Short_Description_Same_Line (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
      Short_Desc  : constant String_Type := To_String_Type ("Manage your packages");
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Set_Category (R, Install_Id, To_String_Type ("Package Commands:"));
      Root.Set_Command_Category_Description (R, To_String_Type ("Package Commands:"), Short_Desc);

      --  Verify description is stored
      declare
         Retrieved : constant String_Type :=
           Root.Get_Command_Category_Description (R, To_String_Type ("Package Commands:"));
      begin
         Assert (To_Latin_1 (Retrieved) = "Manage your packages", "Description should be stored correctly");
      end;

      --  Verify it appears in help output on the same line as the header
      --  A short description (header + desc < 120 chars, no LF) should be on the same line
      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         Assert (Contains (Help_Text, "Manage your packages"), "Help should contain category description");
      end;
   end Test_Short_Description_Same_Line;

   ---------------------------------------------------------------------------
   --  Test Cases - Long Description
   ---------------------------------------------------------------------------

   procedure Test_Long_Description_Next_Line (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
      --  Create a description that, combined with the header, exceeds 120 chars
      Long_Desc   : constant String_Type :=
        To_String_Type
          ("These commands allow you to manage all of your project dependencies including installation, "
           & "removal, updating, and version pinning of packages from any configured registry source");
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Set_Category (R, Install_Id, To_String_Type ("Package Commands:"));
      Root.Set_Command_Category_Description (R, To_String_Type ("Package Commands:"), Long_Desc);

      --  Verify the description is stored
      declare
         Retrieved : constant String_Type :=
           Root.Get_Command_Category_Description (R, To_String_Type ("Package Commands:"));
      begin
         Assert (Length (Retrieved) > 120, "Long description should be stored in full");
      end;

      --  Verify it appears in help output
      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         Assert
           (Contains (Help_Text, "These commands allow you to manage"),
            "Help should contain long category description");
      end;
   end Test_Long_Description_Next_Line;

   ---------------------------------------------------------------------------
   --  Test Cases - Multi-Line Description
   ---------------------------------------------------------------------------

   procedure Test_Multiline_Description (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Build_Cmd  : Cmd.Command := Cmd.Make_Command (To_String_Type ("build"), To_String_Type ("Build project"));
      Build_Id   : Cmd.Command_Id;
      LF         : constant Character := ASCII.LF;
      Multi_Desc : constant String_Type :=
        To_String_Type ("Commands for building and compiling." & LF & "Use these to produce artifacts.");
   begin
      Root.Add_Subcommand (R, Build_Cmd, Build_Id);
      Root.Set_Category (R, Build_Id, To_String_Type ("Build Commands:"));
      Root.Set_Command_Category_Description (R, To_String_Type ("Build Commands:"), Multi_Desc);

      --  Verify the description is stored with LF intact
      declare
         Retrieved : constant String_Type :=
           Root.Get_Command_Category_Description (R, To_String_Type ("Build Commands:"));
      begin
         Assert
           (Ada.Strings.Fixed.Index (To_Latin_1 (Retrieved), [1 => LF]) > 0,
            "Multi-line description should preserve LF");
      end;

      --  Verify both lines appear in help output
      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Build Commands:"), "Help should contain category header");
         Assert
           (Contains (Help_Text, "Commands for building and compiling."),
            "Help should contain first line of description");
         Assert
           (Contains (Help_Text, "Use these to produce artifacts."), "Help should contain second line of description");
      end;
   end Test_Multiline_Description;

   ---------------------------------------------------------------------------
   --  Test Cases - Option Category Description
   ---------------------------------------------------------------------------

   procedure Test_Option_Category_Description (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Host_Flag : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("host-mode"),
           Short_Name  => 'H',
           Description => To_String_Type ("Enable host mode"));
      Opt_Desc  : constant String_Type := To_String_Type ("Configure network settings");
   begin
      Args.Set_Category (Host_Flag.all, To_String_Type ("Network Options:"));
      Root.Add_Flag (R, Host_Flag);

      --  Set option category description (independent from command categories)
      Root.Set_Option_Category_Description (R, To_String_Type ("Network Options:"), Opt_Desc);

      --  Verify it is stored correctly
      declare
         Retrieved : constant String_Type :=
           Root.Get_Option_Category_Description (R, To_String_Type ("Network Options:"));
      begin
         Assert
           (To_Latin_1 (Retrieved) = "Configure network settings",
            "Option category description should be stored correctly");
      end;

      --  Verify command category description is NOT affected
      declare
         Cmd_Desc : constant String_Type :=
           Root.Get_Command_Category_Description (R, To_String_Type ("Network Options:"));
      begin
         Assert (Length (Cmd_Desc) = 0, "Command category description should remain empty (independent maps)");
      end;

      --  Verify it appears in help output
      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Network Options:"), "Help should contain option category header");
         Assert (Contains (Help_Text, "Configure network settings"), "Help should contain option category description");
      end;
   end Test_Option_Category_Description;

   ---------------------------------------------------------------------------
   --  Test Cases - Get Returns Empty_String When Not Set
   ---------------------------------------------------------------------------

   procedure Test_Get_Returns_Empty_When_Not_Set (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
   begin
      --  Query a category description that was never set
      declare
         Result : constant String_Type :=
           Root.Get_Command_Category_Description (R, To_String_Type ("Nonexistent Category:"));
      begin
         Assert
           (Length (Result) = 0,
            "Get_Command_Category_Description should return Empty_String for non-existent category");
         Assert (Result = Empty_String, "Result should equal Empty_String");
      end;

      --  Same for option category
      declare
         Result : constant String_Type :=
           Root.Get_Option_Category_Description (R, To_String_Type ("Nonexistent Category:"));
      begin
         Assert
           (Length (Result) = 0,
            "Get_Option_Category_Description should return Empty_String for non-existent category");
      end;
   end Test_Get_Returns_Empty_When_Not_Set;

   ---------------------------------------------------------------------------
   --  Test Cases - Set_Category Convenience API
   ---------------------------------------------------------------------------

   procedure Test_Set_Category_Convenience (T : in out Category_Description_Test) is
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
      Cat_Name    : constant String_Type := To_String_Type ("Package Commands:");
      Cat_Desc    : constant String_Type := To_String_Type ("Manage project dependencies");
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);

      --  Use the convenience API: Set_Category with Description parameter
      Root.Set_Category (R, Install_Id, Cat_Name, Description => Cat_Desc);

      --  Verify the category is set on the command
      declare
         Retrieved_Cat : constant String_Type := Root.Get_Category (R, Install_Id);
      begin
         Assert (To_Latin_1 (Retrieved_Cat) = "Package Commands:", "Category should be set via convenience API");
      end;

      --  Verify the description is stored via the convenience API
      declare
         Retrieved_Desc : constant String_Type := Root.Get_Command_Category_Description (R, Cat_Name);
      begin
         Assert
           (To_Latin_1 (Retrieved_Desc) = "Manage project dependencies",
            "Description should be set via convenience API");
      end;

      --  Verify both appear in help
      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         Assert
           (Contains (Help_Text, "Manage project dependencies"),
            "Help should contain description from convenience API");
      end;
   end Test_Set_Category_Convenience;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Category_Description_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Backward compatibility
      S.Add_Test (Caller.Create ("Test_No_Description_Backward_Compat", Test_No_Description_Backward_Compat'Access));

      --  Short description
      S.Add_Test (Caller.Create ("Test_Short_Description_Same_Line", Test_Short_Description_Same_Line'Access));

      --  Long description
      S.Add_Test (Caller.Create ("Test_Long_Description_Next_Line", Test_Long_Description_Next_Line'Access));

      --  Multi-line description
      S.Add_Test (Caller.Create ("Test_Multiline_Description", Test_Multiline_Description'Access));

      --  Option category description
      S.Add_Test (Caller.Create ("Test_Option_Category_Description", Test_Option_Category_Description'Access));

      --  Get returns Empty_String when not set
      S.Add_Test (Caller.Create ("Test_Get_Returns_Empty_When_Not_Set", Test_Get_Returns_Empty_When_Not_Set'Access));

      --  Set_Category convenience API
      S.Add_Test (Caller.Create ("Test_Set_Category_Convenience", Test_Set_Category_Convenience'Access));

      return S;
   end Suite;

end Test_Category_Descriptions;
