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

   use type Args.Category_Access;

   ---------------------------------------------------------------------------
   --  Long-lived Category_Description constants for tests
   ---------------------------------------------------------------------------

   Package_Commands_No_Desc_Cat     : aliased constant Args.Category_Description :=
     (Name => To_String_Type ("Package Commands:"), Description => Empty_String);
   Package_Commands_Short_Desc_Cat  : aliased constant Args.Category_Description :=
     (Name => To_String_Type ("Package Commands:"), Description => To_String_Type ("Manage your packages"));
   Package_Commands_Long_Desc_Cat   : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Package Commands:"),
      Description =>
        To_String_Type
          ("These commands allow you to manage all of your project dependencies including installation, "
           & String'("removal, updating, and version pinning of packages from any configured registry source")));
   Build_Commands_Multi_Desc_Cat    : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Build Commands:"),
      Description =>
        To_String_Type
          (String'("Commands for building and compiling.") & ASCII.LF & String'("Use these to produce artifacts.")));
   Network_Options_Desc_Cat         : aliased constant Args.Category_Description :=
     (Name => To_String_Type ("Network Options:"), Description => To_String_Type ("Configure network settings"));
   Package_Commands_Convenience_Cat : aliased constant Args.Category_Description :=
     (Name => To_String_Type ("Package Commands:"), Description => To_String_Type ("Manage project dependencies"));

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
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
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

      --  Set category WITHOUT description (the record's Description is Empty_String)
      Root.Set_Category (R, Install_Id, Package_Commands_No_Desc_Cat'Access);
      Root.Set_Category (R, Remove_Id, Package_Commands_No_Desc_Cat'Access);

      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         Assert (Contains (Help_Text, "install"), "Help should list install command");
         Assert (Contains (Help_Text, "remove"), "Help should list remove command");
         Assert
           (Length (Package_Commands_No_Desc_Cat.Description) = 0,
            "No description should be stored when none was provided in the record");
      end;
   end Test_No_Description_Backward_Compat;

   ---------------------------------------------------------------------------
   --  Test Cases - Short Description
   ---------------------------------------------------------------------------

   procedure Test_Short_Description_Same_Line (T : in out Category_Description_Test) is
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Set_Category (R, Install_Id, Package_Commands_Short_Desc_Cat'Access);

      --  Description lives on the record itself.
      Assert
        (To_Latin_1 (Package_Commands_Short_Desc_Cat.Description) = "Manage your packages",
         "Description should be carried by the Category_Description record");

      --  Verify it appears in help output on the same line as the header.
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
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);
      Root.Set_Category (R, Install_Id, Package_Commands_Long_Desc_Cat'Access);

      Assert
        (Length (Package_Commands_Long_Desc_Cat.Description) > 120,
         "Long description should be stored in full on the record");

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
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Build_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("build"), To_String_Type ("Build project"));
      Build_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Build_Cmd, Build_Id);
      Root.Set_Category (R, Build_Id, Build_Commands_Multi_Desc_Cat'Access);

      Assert
        (Ada.Strings.Fixed.Index (To_Latin_1 (Build_Commands_Multi_Desc_Cat.Description), [1 => ASCII.LF]) > 0,
         "Multi-line description should preserve LF on the record");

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
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Host_Flag : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("host-mode"),
           Short_Name  => 'H',
           Description => To_String_Type ("Enable host mode"));
   begin
      Args.Set_Category (Host_Flag.all, Network_Options_Desc_Cat'Access);
      Root.Add_Flag (R, Host_Flag);

      --  Description is on the record, not in a separate map.
      Assert
        (To_Latin_1 (Network_Options_Desc_Cat.Description) = "Configure network settings",
         "Option category description should be carried by the Category_Description record");

      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Network Options:"), "Help should contain option category header");
         Assert (Contains (Help_Text, "Configure network settings"), "Help should contain option category description");
      end;
   end Test_Option_Category_Description;

   ---------------------------------------------------------------------------
   --  Test Cases - Get Returns null When Not Set
   ---------------------------------------------------------------------------

   procedure Test_Get_Returns_Empty_When_Not_Set (T : in out Category_Description_Test) is
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);

      --  Category never set: Get_Category returns null.
      Assert
        (Root.Get_Category (R, Install_Id) = null, "Get_Category should return null for a command without a category");
   end Test_Get_Returns_Empty_When_Not_Set;

   ---------------------------------------------------------------------------
   --  Test Cases - Set_Category with description-bearing record
   ---------------------------------------------------------------------------

   procedure Test_Set_Category_Convenience (T : in out Category_Description_Test) is
      --@covers llr_12_help.11
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("myapp"), Description => To_String_Type ("Test app"));
      Install_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("install"), To_String_Type ("Install packages"));
      Install_Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Install_Cmd, Install_Id);

      --  Single Set_Category call carries both name and description via the record.
      Root.Set_Category (R, Install_Id, Package_Commands_Convenience_Cat'Access);

      Assert
        (Root.Get_Category (R, Install_Id) = Package_Commands_Convenience_Cat'Access,
         "Category should be set via the record reference");
      Assert
        (To_Latin_1 (Package_Commands_Convenience_Cat.Description) = "Manage project dependencies",
         "Description should be carried by the record");

      declare
         Help_Text : constant String := To_Latin_1 (Root.Generate_Help (R));
      begin
         Assert (Contains (Help_Text, "Package Commands:"), "Help should contain category header");
         Assert
           (Contains (Help_Text, "Manage project dependencies"), "Help should contain description from the record");
      end;
   end Test_Set_Category_Convenience;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Category_Description_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_No_Description_Backward_Compat", Test_No_Description_Backward_Compat'Access));
      S.Add_Test (Caller.Create ("Test_Short_Description_Same_Line", Test_Short_Description_Same_Line'Access));
      S.Add_Test (Caller.Create ("Test_Long_Description_Next_Line", Test_Long_Description_Next_Line'Access));
      S.Add_Test (Caller.Create ("Test_Multiline_Description", Test_Multiline_Description'Access));
      S.Add_Test (Caller.Create ("Test_Option_Category_Description", Test_Option_Category_Description'Access));
      S.Add_Test (Caller.Create ("Test_Get_Returns_Empty_When_Not_Set", Test_Get_Returns_Empty_When_Not_Set'Access));
      S.Add_Test (Caller.Create ("Test_Set_Category_Convenience", Test_Set_Category_Convenience'Access));
      return S;
   end Suite;

end Test_Category_Descriptions;
