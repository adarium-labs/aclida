-------------------------------------------------------------------------------
--  Aclida_Scoped_Env_Tests - Command-scoped standalone environment variables
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-ENV-014) @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017)
--    @relation(FUNC-ENV-010)

with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.I18n;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Value_Source;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Scoped_Env_Tests is

   package VS renames Aclida.CLI.Value_Source;

   use type Root.Exit_Code;
   use type VS.Value_Source;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Small is range 1 .. 10;
   package Small_Ints is new Aclida.CLI.Types.Constrained.Integers (T => Small);

   ENV_GLOBAL  : constant String := "APP_SCOPED_GLOBAL";
   ENV_PROFILE : constant String := "APP_SCOPED_PROFILE";
   ENV_HOME    : constant String := "APP_SCOPED_HOME";
   ENV_LEVEL   : constant String := "APP_SCOPED_LEVEL";

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String; From : Positive := 1) return Natural
   is (if From > Text'Last then 0 else Ada.Strings.Fixed.Index (Text (From .. Text'Last), Pattern));

   procedure Clear_All is
   begin
      Clear_Env (ENV_GLOBAL);
      Clear_Env (ENV_PROFILE);
      Clear_Env (ENV_HOME);
      Clear_Env (ENV_LEVEL);
   end Clear_All;

   ---------------------------------------------------------------------------
   --  Fixture: app { config { get }, other }
   ---------------------------------------------------------------------------

   type Fixture is record
      App       : Root.Root_Command_Access;
      Config_Id : Cmd.Command_Id;
      Get_Id    : Cmd.Command_Id;
      Other_Id  : Cmd.Command_Id;
   end record;

   function New_Fixture return Fixture is
      F : Fixture;
   begin
      F.App := New_App;
      F.Config_Id := Add_Sub (F.App, "config", Sub_Handler'Access);
      F.Get_Id := Add_Nested (F.App, F.Config_Id, "get", Sub2_Handler'Access);
      F.Other_Id := Add_Sub (F.App, "other", Other_Handler'Access);
      return F;
   end New_Fixture;

   function Str_Env (Name : String; Default : String := "") return Args.Argument_Access
   is (if Default = ""
       then String_Args.Create_Environment_Variable (Name => +Name, Description => +("Variable " & Name))
       else
         String_Args.Create_Environment_Variable
           (Name => +Name, Description => +("Variable " & Name), Default => +Default));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Scoped_Env_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Scoped_Env_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Scoped_Env_Test);
   overriding
   procedure Set_Up (T : in out Scoped_Env_Test);
   overriding
   procedure Tear_Down (T : in out Scoped_Env_Test);

   overriding
   function Name (T : Scoped_Env_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command-scoped standalone environment variables (FUNC-ENV-014)");
   end Name;

   overriding
   procedure Set_Up (T : in out Scoped_Env_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_All;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Scoped_Env_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_All;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Binding
   ---------------------------------------------------------------------------

   --  An inheritable entity declared on `config` is read on `config` and on
   --  its descendant `config get`.
   --  @relation(FUNC-ENV-014)
   procedure Test_Inheritable_Bound_On_Owner_And_Descendant (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F       : constant Fixture := New_Fixture;
      Profile : constant Args.Argument_Access := Str_Env (ENV_PROFILE);
   begin
      Root.Add_Environment_Variable (F.App, F.Config_Id, Profile);
      Set_Env (ENV_PROFILE, "staging");

      Assert (Root.Run (F.App, Argv ("config get")) = Root.Exit_Success, "config get must succeed");
      Assert (Sub2_Ran, "the config get handler runs");
      Assert (Values_Image (Profile) = "staging", "config get: bound from the environment: " & Values_Image (Profile));
      Assert (Args.Get_Value_Source (Profile) = VS.Environment, "config get: the source is Environment");

      Assert (Root.Run (F.App, Argv ("config")) = Root.Exit_Success, "config must succeed");
      Assert (Values_Image (Profile) = "staging", "config: bound on the declaring command too");
   end Test_Inheritable_Bound_On_Owner_And_Descendant;

   --  Out of scope (a sibling, the root) the entity is neither read nor
   --  defaulted: it stays Unset.
   --  @relation(FUNC-ENV-014) @relation(FUNC-ENV-004)
   procedure Test_Out_Of_Scope_Not_Read_Nor_Defaulted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.3 llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37 llr_17_env.4 llr_17_env.5 llr_17_env.6
      pragma Unreferenced (T);
      F       : constant Fixture := New_Fixture;
      Profile : constant Args.Argument_Access := Str_Env (ENV_PROFILE, Default => "dflt");
   begin
      Root.Add_Environment_Variable (F.App, F.Config_Id, Profile);
      Set_Env (ENV_PROFILE, "staging");

      Assert (Root.Run (F.App, Argv ("other")) = Root.Exit_Success, "other must succeed");
      Assert (Other_Ran, "the other handler runs");
      Assert (not Profile.Is_Set, "other: out of scope, not bound: " & Values_Image (Profile));
      Assert (Args.Get_Value_Source (Profile) = VS.Unset, "other: the source stays Unset (no default either)");

      Assert (Root.Run (F.App, Argv ("")) = Root.Exit_Success, "the root must succeed");
      Assert (Args.Get_Value_Source (Profile) = VS.Unset, "root: an ancestor is out of scope too");

      Clear_Env (ENV_PROFILE);
      Assert (Root.Run (F.App, Argv ("config get")) = Root.Exit_Success, "config get must succeed");
      Assert (Args.Get_Value_Source (Profile) = VS.Default, "config get: in scope, the default applies");
      Assert (Values_Image (Profile) = "dflt", "config get: the default value is bound");
   end Test_Out_Of_Scope_Not_Read_Nor_Defaulted;

   --  An invalid value is reported only where the entity is in scope.
   --  @relation(FUNC-ENV-014) @relation(FUNC-ENV-008)
   procedure Test_Out_Of_Scope_Not_Validated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.14 llr_17_env.15 llr_17_env.16 llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F     : constant Fixture := New_Fixture;
      Level : constant Args.Argument_Access := Small_Ints.Create_Environment_Variable (Name => +ENV_LEVEL);
   begin
      Root.Add_Environment_Variable (F.App, F.Config_Id, Level);
      Set_Env (ENV_LEVEL, "not-a-number");

      Assert
        (Root.Run (F.App, Argv ("other")) = Root.Exit_Success, "other: an out-of-scope invalid value is not reported");
      Assert (Other_Ran, "the other handler runs");

      Reset_Spies;
      Assert
        (Root.Run (F.App, Argv ("config get")) = Root.Exit_Usage_Error,
         "config get: the invalid value is a usage error in scope");
      Assert (No_Handler_Ran, "config get: no handler may run");
   end Test_Out_Of_Scope_Not_Validated;

   --  Inheritable => False keeps the entity on the declaring command only.
   --  @relation(FUNC-ENV-014)
   procedure Test_Non_Inheritable_Owner_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F    : constant Fixture := New_Fixture;
      Home : constant Args.Argument_Access := Str_Env (ENV_HOME);
   begin
      Root.Add_Environment_Variable (F.App, F.Config_Id, Home, Inheritable => False);
      Set_Env (ENV_HOME, "/etc/app");

      Assert (Root.Run (F.App, Argv ("config")) = Root.Exit_Success, "config must succeed");
      Assert (Values_Image (Home) = "/etc/app", "config: the owner reads it: " & Values_Image (Home));

      Assert (Root.Run (F.App, Argv ("config get")) = Root.Exit_Success, "config get must succeed");
      Assert (not Home.Is_Set, "config get: a non-inheritable entity is out of scope on a descendant");
      Assert (Args.Get_Value_Source (Home) = VS.Unset, "config get: the source is Unset");
   end Test_Non_Inheritable_Owner_Only;

   --  The root-level registration keeps its global scope; with
   --  Inheritable => False it is read on the root alone.
   --  @relation(FUNC-ENV-014) @relation(FUNC-ENV-002)
   procedure Test_Root_Scope_Global_Or_Root_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.2 llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F      : constant Fixture := New_Fixture;
      Global : constant Args.Argument_Access := Str_Env (ENV_GLOBAL);
      Home   : constant Args.Argument_Access := Str_Env (ENV_HOME);
   begin
      Root.Add_Environment_Variable (F.App, Global);
      Root.Add_Environment_Variable (F.App, Home, Inheritable => False);
      Set_Env (ENV_GLOBAL, "g");
      Set_Env (ENV_HOME, "h");

      Assert (Root.Run (F.App, Argv ("config get")) = Root.Exit_Success, "config get must succeed");
      Assert (Values_Image (Global) = "g", "config get: the root entity is global");
      Assert (not Home.Is_Set, "config get: the root-only entity is out of scope");

      Assert (Root.Run (F.App, Argv ("")) = Root.Exit_Success, "the root must succeed");
      Assert (Values_Image (Home) = "h", "root: the root-only entity is read on the root");
      Assert
        (Root.Get_Env_Entity_Owner (F.App, 2) = Root.Get_Env_Entity_Owner (F.App, 1),
         "both root-level entities are owned by the root");
      Assert (not Root.Is_Env_Entity_Inheritable (F.App, 2), "the second one is not inheritable");
   end Test_Root_Scope_Global_Or_Root_Only;

   ---------------------------------------------------------------------------
   --  Declaration checks
   ---------------------------------------------------------------------------

   --  @relation(FUNC-ENV-014)
   procedure Test_Conflicting_Declarations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Assert (Root.Is_Registered_Command (F.App, F.Get_Id), "a sub-command Id is registered");
      Assert (not Root.Is_Registered_Command (F.App, Cmd.Command_Id'Last), "an unknown Id is not registered");

      Root.Add_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_PROFILE));
      Assert
        (Root.Has_Conflicting_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_PROFILE)),
         "same name on the same command conflicts");
      Assert
        (Root.Has_Conflicting_Environment_Variable (F.App, F.Get_Id, Str_Env (ENV_PROFILE)),
         "same name on a descendant of an inheritable owner conflicts");
      Assert
        (Root.Has_Conflicting_Environment_Variable (F.App, Str_Env (ENV_PROFILE)),
         "same name declared global on the root conflicts (the root scope covers config)");
      Assert
        (not Root.Has_Conflicting_Environment_Variable (F.App, Str_Env (ENV_PROFILE), Inheritable => False),
         "same name, root only: disjoint scopes");
      Assert
        (not Root.Has_Conflicting_Environment_Variable (F.App, F.Other_Id, Str_Env (ENV_PROFILE)),
         "same name on a sibling: disjoint scopes");
      Assert
        (not Root.Has_Conflicting_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_HOME)),
         "another name never conflicts");

      Root.Add_Environment_Variable (F.App, F.Other_Id, Str_Env (ENV_HOME), Inheritable => False);
      Assert
        (not Root.Has_Conflicting_Environment_Variable (F.App, Str_Env (ENV_HOME), Inheritable => False),
         "a non-inheritable root entity and a sub-command entity are disjoint");
      Assert
        (Root.Has_Conflicting_Environment_Variable (F.App, Str_Env (ENV_HOME)),
         "a global root entity overlaps the sub-command one");
   end Test_Conflicting_Declarations;

   ---------------------------------------------------------------------------
   --  Help
   ---------------------------------------------------------------------------

   function Help_Of (F : Fixture; Id : Cmd.Command_Id) return String
   is (To_UTF_8 (Root.Generate_Help (F.App, Id, Width => 120)));

   --  @relation(FUNC-ENV-014) @relation(FUNC-ENV-010)
   procedure Test_Help_Lists_Entities_In_Scope (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.20 llr_17_env.21 llr_17_env.22 llr_17_env.23 llr_17_env.24 llr_17_env.25 llr_17_env.26 llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      --  Declared sub-command first: the help still lists the ancestor's
      --  entity before the command's own.
      Root.Add_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_PROFILE));
      Root.Add_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_HOME), Inheritable => False);
      Root.Add_Environment_Variable (F.App, Str_Env (ENV_GLOBAL));
      Root.Set_Env_Section_In_Help (F.App, True);
      declare
         Get_Help    : constant String := Help_Of (F, F.Get_Id);
         Config_Help : constant String := Help_Of (F, F.Config_Id);
         Other_Help  : constant String := Help_Of (F, F.Other_Id);
         Root_Help   : constant String := To_UTF_8 (Root.Generate_Help (F.App, Width => 120));
      begin
         Assert (Has (Get_Help, ENV_GLOBAL), "config get help lists the global entity: " & Get_Help);
         Assert (Has (Get_Help, ENV_PROFILE), "config get help lists the inherited config entity");
         Assert (not Has (Get_Help, ENV_HOME), "config get help omits the non-inheritable config entity");
         Assert
           (Pos (Get_Help, ENV_GLOBAL) < Pos (Get_Help, ENV_PROFILE),
            "config get help: the root entity comes before the config one");

         Assert (Has (Config_Help, ENV_PROFILE), "config help lists its own entity");
         Assert (Has (Config_Help, ENV_HOME), "config help lists its non-inheritable entity");
         Assert (Has (Config_Help, ENV_GLOBAL), "config help lists the global entity");

         Assert (Has (Other_Help, ENV_GLOBAL), "other help lists the global entity");
         Assert (not Has (Other_Help, ENV_PROFILE), "other help omits the config entity: " & Other_Help);
         Assert (not Has (Root_Help, ENV_PROFILE), "the root help omits the config entity");
         Assert (Has (Root_Help, ENV_GLOBAL), "the root help lists the global entity");
      end;
   end Test_Help_Lists_Entities_In_Scope;

   ---------------------------------------------------------------------------
   --  Command IR dump
   ---------------------------------------------------------------------------

   function Dump_Of (App : Root.Root_Command_Access) return String is
      R : constant Aclida_Integration_Support.Captured_Run :=
        Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
   begin
      Assert (R.Code = Root.Exit_Success, "__dump-registry exits 0: " & R.Stderr);
      return R.Stdout;
   end Dump_Of;

   --  Each node carries the entities it owns; a non-inheritable one carries
   --  no "recursive" member, an inheritable one carries "recursive": true.
   --  @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017) @relation(FUNC-ENV-014)
   procedure Test_Dump_Owner_Node_And_Inheritable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.32 llr_17_env.33 llr_17_env.34 llr_17_env.35 llr_17_env.36 llr_17_env.37 llr_21_command_ir_json_dump.16 llr_21_command_ir_json_dump.20
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Root.Add_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_PROFILE));
      Root.Add_Environment_Variable (F.App, F.Config_Id, Str_Env (ENV_HOME), Inheritable => False);
      Root.Add_Environment_Variable (F.App, Str_Env (ENV_GLOBAL));
      declare
         Text        : constant String := Dump_Of (F.App);
         Config_At   : constant Natural := Pos (Text, """name"": ""config""");
         Other_At    : constant Natural := Pos (Text, """name"": ""other""");
         Profile_At  : constant Natural := Pos (Text, """name"": """ & ENV_PROFILE & """");
         Home_At     : constant Natural := Pos (Text, """name"": """ & ENV_HOME & """");
         Global_At   : constant Natural := Pos (Text, """name"": """ & ENV_GLOBAL & """");
         --  An entry spans up to the next entry (its "type" object closes
         --  before its "recursive" member).
         Profile_End : constant Natural := (if Profile_At > 0 then Home_At else 0);
         Home_End    : constant Natural := (if Home_At > 0 then Other_At else 0);
         Count       : Natural := 0;
         Scan        : Natural := Pos (Text, """x-aclida-environments""");
      begin
         Assert (Config_At > 0 and then Other_At > Config_At, "config is dumped before other: " & Text);
         Assert (Profile_At > Config_At and then Profile_At < Other_At, "the config entity sits on the config node");
         Assert (Home_At > Config_At and then Home_At < Other_At, "the non-inheritable entity sits on config too");
         Assert (Global_At > Other_At, "the root entity sits on the root node, after its sub-commands");
         Assert
           (Home_End > Home_At and then not Has (Text (Home_At .. Home_End), """recursive"""),
            "the non-inheritable entity carries no recursive member (base default false)");
         Assert
           (Profile_End > Profile_At and then Has (Text (Profile_At .. Profile_End), """recursive"": true"),
            "an inheritable entity carries ""recursive"": true");
         while Scan > 0 loop
            Count := Count + 1;
            Scan := Pos (Text, """x-aclida-environments""", Scan + 1);
         end loop;
         Assert (Count = 2, "two nodes carry x-aclida-environments (config, root), got" & Count'Image);
      end;
   end Test_Dump_Owner_Node_And_Inheritable;

   --  More than 64 entities: every one reaches the dump (no silent drop).
   --  @relation(REQ-IRJSON-013)
   procedure Test_Dump_Keeps_Every_Entity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.16
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;

      function Var_Name (I : Positive) return String
      is ("APP_MANY_" & I'Image (2 .. I'Image'Last));
   begin
      for I in 1 .. 70 loop
         Root.Add_Environment_Variable (F.App, (if I mod 2 = 0 then F.Config_Id else F.Get_Id), Str_Env (Var_Name (I)));
      end loop;
      declare
         Text : constant String := Dump_Of (F.App);
      begin
         Assert (Has (Text, """" & Var_Name (1) & """"), "the first entity is dumped");
         Assert (Has (Text, """" & Var_Name (65) & """"), "the 65th entity is dumped");
         Assert (Has (Text, """" & Var_Name (70) & """"), "the 70th entity is dumped");
      end;
   end Test_Dump_Keeps_Every_Entity;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Scoped_Env_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_Inheritable_Bound_On_Owner_And_Descendant'Access,
          AUnit.Format ("Inheritable entity bound on its command and descendants")));
      Add_Routine
        (T,
         (Test_Out_Of_Scope_Not_Read_Nor_Defaulted'Access,
          AUnit.Format ("Out-of-scope entity neither read nor defaulted")));
      Add_Routine
        (T, (Test_Out_Of_Scope_Not_Validated'Access, AUnit.Format ("Out-of-scope invalid value not reported")));
      Add_Routine
        (T, (Test_Non_Inheritable_Owner_Only'Access, AUnit.Format ("Non-inheritable entity on its command only")));
      Add_Routine
        (T,
         (Test_Root_Scope_Global_Or_Root_Only'Access,
          AUnit.Format ("Root-level entity global, or root-only when non-inheritable")));
      Add_Routine
        (T, (Test_Conflicting_Declarations'Access, AUnit.Format ("Same variable in overlapping scopes conflicts")));
      Add_Routine (T, (Test_Help_Lists_Entities_In_Scope'Access, AUnit.Format ("Help lists the entities in scope")));
      Add_Routine
        (T,
         (Test_Dump_Owner_Node_And_Inheritable'Access,
          AUnit.Format ("Dump: entities on their declaring node, inheritable marker")));
      Add_Routine
        (T, (Test_Dump_Keeps_Every_Entity'Access, AUnit.Format ("Dump: more than 64 entities, none dropped")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Scoped_Env_Test);
      return Result;
   end Suite;

end Aclida_Scoped_Env_Tests;
