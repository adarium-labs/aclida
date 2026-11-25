-------------------------------------------------------------------------------
--  Aclida_Scoped_Constraints_Tests - Command-scoped constraints (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-017) @relation(FUNC-VAL-003) @relation(REQ-IRJSON-021)

with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.I18n;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Scoped_Constraints_Tests is

   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String; From : Positive := 1) return Natural
   is (if From > Text'Last then 0 else Ada.Strings.Fixed.Index (Text (From .. Text'Last), Pattern));

   function Count (Text : String; Pattern : String) return Natural is
      Result : Natural := 0;
      Scan   : Natural := Pos (Text, Pattern);
   begin
      while Scan > 0 loop
         Result := Result + 1;
         Scan := Pos (Text, Pattern, Scan + 1);
      end loop;
      return Result;
   end Count;

   function Switch (Long : String; Inheritable : Boolean := True) return Args.Argument_Access
   is (Args.Argument_Access
         (Args.New_Flag (Long_Name => +Long, Description => +("flag " & Long), Inheritable => Inheritable)));

   ---------------------------------------------------------------------------
   --  Fixture: app [--verbose] { config [--prod --staging --local] { get }, other }
   --  (--local is not inheritable)
   ---------------------------------------------------------------------------

   type Fixture is record
      App       : Root.Root_Command_Access;
      Config_Id : Cmd.Command_Id;
      Get_Id    : Cmd.Command_Id;
      Other_Id  : Cmd.Command_Id;
      Verbose   : Args.Nullable_Argument_Access;
      Prod      : Args.Nullable_Argument_Access;
      Staging   : Args.Nullable_Argument_Access;
      Local     : Args.Nullable_Argument_Access;
   end record;

   function New_Fixture return Fixture is
      F : Fixture;
   begin
      F.App := New_App;
      F.Config_Id := Add_Sub (F.App, "config", Sub_Handler'Access);
      F.Get_Id := Add_Nested (F.App, F.Config_Id, "get", Sub2_Handler'Access);
      F.Other_Id := Add_Sub (F.App, "other", Other_Handler'Access);
      F.Verbose := Switch ("verbose");
      F.Prod := Switch ("prod");
      F.Staging := Switch ("staging");
      F.Local := Switch ("local", Inheritable => False);
      Root.Add_Flag (F.App, Args.Flag_Access (F.Verbose));
      Root.Add_Flag (F.App, F.Config_Id, Args.Flag_Access (F.Prod));
      Root.Add_Flag (F.App, F.Config_Id, Args.Flag_Access (F.Staging));
      Root.Add_Flag (F.App, F.Config_Id, Args.Flag_Access (F.Local));
      return F;
   end New_Fixture;

   --  At_Least_One (--prod, --staging)
   function Need_Target (F : Fixture) return Rules.Typed_Rule
   is (TR.At_Least_One ([F.Prod, F.Staging]));

   function Code_Of (F : Fixture; Line : String) return Root.Exit_Code is
   begin
      Reset_Spies;
      return Root.Run (F.App, Argv (Line));
   end Code_Of;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Scoped_Constraints_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Scoped_Constraints_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Scoped_Constraints_Test);
   overriding
   procedure Set_Up (T : in out Scoped_Constraints_Test);
   overriding
   procedure Tear_Down (T : in out Scoped_Constraints_Test);

   overriding
   function Name (T : Scoped_Constraints_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command-scoped constraints (FUNC-VAL-017)");
   end Name;

   overriding
   procedure Set_Up (T : in out Scoped_Constraints_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Scoped_Constraints_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Evaluation
   ---------------------------------------------------------------------------

   --  An inheritable At_Least_One declared on `config` binds `config` and
   --  `config get`, and leaves `other` and the root alone.
   --  @relation(FUNC-VAL-017)
   procedure Test_Inheritable_Rule_In_Scope_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.22 llr_9_val.23
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Root.Add_Constraint (F.App, F.Config_Id, Need_Target (F));

      Assert (Code_Of (F, "other") = Root.Exit_Success, "other: out of scope, not evaluated");
      Assert (Other_Ran, "the other handler runs");
      Assert (Code_Of (F, "") = Root.Exit_Success, "root: an ancestor is out of scope");

      Assert (Code_Of (F, "config") = Root.Exit_Usage_Error, "config: in scope, no target is a usage error");
      Assert (No_Handler_Ran, "config: no handler may run");
      Assert (Code_Of (F, "config get") = Root.Exit_Usage_Error, "config get: the inheritable rule applies");

      Assert (Code_Of (F, "config --prod") = Root.Exit_Success, "config --prod satisfies the rule");
      Assert (Code_Of (F, "config get --staging") = Root.Exit_Success, "config get --staging satisfies the rule");
      Assert (Sub2_Ran, "the config get handler runs");
   end Test_Inheritable_Rule_In_Scope_Only;

   --  Inheritable => False keeps the rule on the declaring command.
   --  @relation(FUNC-VAL-017)
   procedure Test_Non_Inheritable_Owner_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.22 llr_9_val.23
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Root.Add_Constraint (F.App, F.Config_Id, TR.Exactly_One ([F.Prod, F.Staging]), Inheritable => False);

      Assert (Code_Of (F, "config") = Root.Exit_Usage_Error, "config: exactly one target is required");
      Assert (Code_Of (F, "config --prod --staging") = Root.Exit_Usage_Error, "config: two targets are rejected");
      Assert (Code_Of (F, "config --staging") = Root.Exit_Success, "config: one target is accepted");
      Assert (Code_Of (F, "config get") = Root.Exit_Success, "config get: a non-inheritable rule is out of scope");
      Assert (Code_Of (F, "config get --prod --staging") = Root.Exit_Success, "config get: not evaluated either");
      Assert (Code_Of (F, "other") = Root.Exit_Success, "other: out of scope");
   end Test_Non_Inheritable_Owner_Only;

   --  The root-level registration stays global (the behaviour this
   --  feature exists to avoid for presence-demanding rules); on the root
   --  Id with Inheritable => False it applies to the root alone.
   --  @relation(FUNC-VAL-017) @relation(FUNC-VAL-003)
   procedure Test_Root_Level_Global (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.24 llr_9_val.26
      pragma Unreferenced (T);
      Global    : constant Fixture := New_Fixture;
      Root_Only : constant Fixture := New_Fixture;
      Root_Id   : constant Cmd.Command_Id := Root.Get_Command_Id (Root_Only.App);
   begin
      Root.Add_Constraint (Global.App, Need_Target (Global));
      Assert (Code_Of (Global, "other") = Root.Exit_Usage_Error, "a root-level At_Least_One applies to other");
      Assert (Root.Get_Constraint_Owner (Global.App, 1) = Root.Get_Command_Id (Global.App), "owned by the root");
      Assert (Root.Is_Constraint_Inheritable (Global.App, 1), "a root-level rule is inheritable");

      Root.Add_Constraint (Root_Only.App, Root_Id, TR.Exactly_One ([Root_Only.Verbose]), Inheritable => False);
      Assert (Code_Of (Root_Only, "") = Root.Exit_Usage_Error, "root: the root-only rule applies");
      Assert (Code_Of (Root_Only, "--verbose") = Root.Exit_Success, "root --verbose satisfies it");
      Assert (Code_Of (Root_Only, "other") = Root.Exit_Success, "other: the root-only rule is out of scope");
   end Test_Root_Level_Global;

   --  @relation(FUNC-VAL-017)
   procedure Test_Scope_Queries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.26
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Root.Add_Constraint (F.App, F.Config_Id, Need_Target (F));
      Root.Add_Constraint (F.App, F.Config_Id, TR.Mutually_Exclusive ([F.Prod, F.Local]), Inheritable => False);
      Root.Add_Constraint (F.App, TR.Requires (F.Verbose, F.Prod));

      Assert (Root.Constraint_Count (F.App) = 3, "three rules registered");
      Assert (Root.Get_Constraint_Owner (F.App, 1) = F.Config_Id, "rule 1 is owned by config");
      Assert (Root.Is_Constraint_Inheritable (F.App, 1), "rule 1 is inheritable by default");
      Assert (not Root.Is_Constraint_Inheritable (F.App, 2), "rule 2 is not inheritable");

      Assert (Root.Is_Constraint_In_Scope (F.App, 1, F.Config_Id), "rule 1 on config");
      Assert (Root.Is_Constraint_In_Scope (F.App, 1, F.Get_Id), "rule 1 on config get");
      Assert (not Root.Is_Constraint_In_Scope (F.App, 1, F.Other_Id), "rule 1 not on other");
      Assert (not Root.Is_Constraint_In_Scope (F.App, 1, Root.Get_Command_Id (F.App)), "rule 1 not on the root");
      Assert (Root.Is_Constraint_In_Scope (F.App, 2, F.Config_Id), "rule 2 on config");
      Assert (not Root.Is_Constraint_In_Scope (F.App, 2, F.Get_Id), "rule 2 not on config get");
      Assert (Root.Is_Constraint_In_Scope (F.App, 3, F.Other_Id), "the root-level rule is everywhere");
      Assert
        (not Root.Is_Constraint_In_Scope (F.App, 3, Cmd.Command_Id'Last), "an unregistered command is in no scope");
   end Test_Scope_Queries;

   ---------------------------------------------------------------------------
   --  Declaration check
   ---------------------------------------------------------------------------

   --  @relation(FUNC-VAL-017)
   procedure Test_Visibility (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.25 llr_9_val.26
      pragma Unreferenced (T);
      F     : constant Fixture := New_Fixture;
      Key   : constant Args.Argument_Access := New_Pos ("key");
      Token : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => +"APP_SC_TOKEN", Description => +"Token");
      Stray : constant Args.Argument_Access := Switch ("stray");
   begin
      Root.Add_Argument (F.App, F.Config_Id, Key);
      Root.Add_Environment_Variable (F.App, F.Config_Id, Token);

      Assert (not Root.Has_Unreachable_Member (F.App, F.Config_Id, Need_Target (F)), "own flags are visible");
      Assert
        (not Root.Has_Unreachable_Member (F.App, F.Get_Id, Need_Target (F)),
         "inheritable flags of an ancestor are visible");
      Assert
        (not Root.Has_Unreachable_Member (F.App, F.Config_Id, TR.Requires (F.Verbose, F.Prod)),
         "an inheritable root flag is visible");
      Assert (Root.Has_Unreachable_Member (F.App, F.Other_Id, Need_Target (F)), "a sibling's flags are not visible");
      Assert
        (Root.Has_Unreachable_Member (F.App, F.Get_Id, TR.Implies (F.Local, F.Prod)),
         "a non-inheritable flag of an ancestor is not visible");
      Assert
        (not Root.Has_Unreachable_Member (F.App, F.Config_Id, TR.Requires (Key, F.Prod)),
         "an own positional is visible");
      Assert
        (Root.Has_Unreachable_Member (F.App, F.Get_Id, TR.Requires (Key, F.Prod)),
         "an ancestor's positional is not visible");
      Assert
        (not Root.Has_Unreachable_Member (F.App, F.Get_Id, TR.Requires (Token, F.Prod)),
         "an environment entity in scope is visible");
      Assert
        (Root.Has_Unreachable_Member (F.App, F.Other_Id, TR.Requires (Token, F.Verbose)),
         "an environment entity out of scope is not visible");
      Assert
        (Root.Has_Unreachable_Member (F.App, F.Config_Id, TR.Requires (Stray, F.Prod)),
         "an unregistered argument is not visible");
      Assert
        (Root.Has_Unreachable_Member
           (F.App, F.Config_Id, Rules.Rule (Conds.Present (F.Prod), Effects.Must_Have ([Stray]))),
         "a generic rule: the effect tree is checked");
      Assert
        (Root.Has_Unreachable_Member
           (F.App, F.Config_Id, Rules.Rule (Conds.Present (Stray), Effects.Must_Have ([F.Prod]))),
         "a generic rule: the condition tree is checked");
      Assert
        (not Root.Has_Unreachable_Member (F.App, F.Get_Id, Rules.Rule (Effects.Must_Have_One ([F.Prod, F.Verbose]))),
         "a generic rule on visible arguments");
      Assert
        (not Root.Has_Unreachable_Member (F.App, Cmd.Command_Id'Last, TR.Requires (Stray, F.Prod)),
         "an unregistered command reports nothing (the other precondition does)");
      --  Key is hidden from a sibling only inside the condition tree: the
      --  visibility of the whole tree is checked, not only the members.
      declare
         Deep : constant Rules.Typed_Rule :=
           Rules.Rule (Conds.Make_And_Condition (Conds.Always, Conds.Present (Key)), Effects.Fail);
      begin
         Assert (not Root.Has_Unreachable_Member (F.App, F.Config_Id, Deep), "own positional is visible in the tree");
         Assert
           (Root.Has_Unreachable_Member (F.App, F.Other_Id, Deep),
            "a handle hidden only inside the condition tree is reported");
      end;
   end Test_Visibility;

   --  Fixture shared with the registration procedures of the precondition
   --  test below.
   Pre_Fixture : Fixture;

   procedure Register_On_Sibling is
   begin
      Root.Add_Constraint (Pre_Fixture.App, Pre_Fixture.Other_Id, Need_Target (Pre_Fixture));
   end Register_On_Sibling;

   procedure Register_On_Unknown is
   begin
      Root.Add_Constraint (Pre_Fixture.App, Cmd.Command_Id'Last, Need_Target (Pre_Fixture));
   end Register_On_Unknown;

   procedure Register_Valid is
   begin
      Root.Add_Constraint (Pre_Fixture.App, Pre_Fixture.Get_Id, Need_Target (Pre_Fixture), Inheritable => False);
   end Register_Valid;

   --  The message of the Assertion_Error raised by Register ("" when none).
   generic
      with procedure Register;
   function Precondition_Message return String;

   function Precondition_Message return String is
   begin
      Register;
      return "";
   exception
      when E : Ada.Assertions.Assertion_Error =>
         return Ada.Exceptions.Exception_Message (E);
   end Precondition_Message;

   function Sibling_Message is new Precondition_Message (Register_On_Sibling);
   function Unknown_Message is new Precondition_Message (Register_On_Unknown);
   function Valid_Message is new Precondition_Message (Register_Valid);

   --  @relation(FUNC-VAL-017)
   procedure Test_Precondition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.25
      pragma Unreferenced (T);
   begin
      Pre_Fixture := New_Fixture;
      declare
         Sibling : constant String := Sibling_Message;
         Unknown : constant String := Unknown_Message;
         Valid   : constant String := Valid_Message;
      begin
         Assert
           (Has (Sibling, "Add_Constraint: the rule names an argument the command cannot see"),
            "unreachable member rejected with its message: " & Sibling);
         Assert (Has (Unknown, "Add_Constraint: unknown Command_Id"), "unknown command rejected: " & Unknown);
         Assert (Valid = "", "a visible rule is accepted: " & Valid);
         Assert (Root.Constraint_Count (Pre_Fixture.App) = 1, "only the accepted rule is registered");
      end;
   end Test_Precondition;

   ---------------------------------------------------------------------------
   --  Diagnostic and help unchanged
   ---------------------------------------------------------------------------

   --  The scope changes where a rule applies, not what it reports nor the
   --  help of the command.
   --  @relation(FUNC-VAL-017) @relation(FUNC-DIAG-007)
   procedure Test_Diagnostic_And_Help_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.23
      pragma Unreferenced (T);
      Global : constant Fixture := New_Fixture;
      Scoped : constant Fixture := New_Fixture;
   begin
      Root.Add_Constraint (Global.App, Need_Target (Global));
      Root.Add_Constraint (Scoped.App, Scoped.Config_Id, Need_Target (Scoped));
      declare
         G : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Global.App, "config");
         S : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (Scoped.App, "config");
      begin
         Assert (S.Code = Root.Exit_Usage_Error, "scoped: config is a usage error");
         --  New_App installs a spy that delegates to Compose_Identity
         --  (llr_16_i18n.4), so the diagnostic carries the substituted list.
         Assert
           (Has (S.Stderr, "one of '--prod', '--staging' is required"), "the At_Least_One diagnostic: " & S.Stderr);
         Assert (S.Stderr = G.Stderr, "same diagnostic as the root-level rule:" & ASCII.LF & S.Stderr & G.Stderr);
      end;
      Assert
        (To_UTF_8 (Root.Generate_Help (Scoped.App, Scoped.Config_Id, Width => 120))
         = To_UTF_8 (Root.Generate_Help (Global.App, Global.Config_Id, Width => 120)),
         "the help of config is unchanged");
   end Test_Diagnostic_And_Help_Unchanged;

   ---------------------------------------------------------------------------
   --  Command IR dump
   ---------------------------------------------------------------------------

   --  Each node carries the rules it declares; an inheritable rule carries
   --  "recursive": true, a non-inheritable one no "recursive" member.
   --  @relation(REQ-IRJSON-021) @relation(FUNC-VAL-017)
   procedure Test_Dump_Owner_Node_And_Recursive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.24 llr_9_val.22
      pragma Unreferenced (T);
      F : constant Fixture := New_Fixture;
   begin
      Root.Add_Constraint (F.App, F.Config_Id, Need_Target (F));
      Root.Add_Constraint (F.App, F.Get_Id, TR.Exactly_One ([F.Prod, F.Staging]), Inheritable => False);
      Root.Add_Constraint (F.App, TR.Requires (F.Verbose, F.Prod));
      declare
         R           : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (F.App, "__dump-registry");
         Text        : constant String := R.Stdout;
         Get_At      : constant Natural := Pos (Text, """name"": ""get""");
         Exactly_At  : constant Natural := Pos (Text, """kind"": ""exactly-one""");
         At_Least_At : constant Natural := Pos (Text, """kind"": ""at-least-one""");
         Requires_At : constant Natural := Pos (Text, """kind"": ""requires""");
         Other_At    : constant Natural := Pos (Text, """name"": ""other""");
      begin
         Assert (R.Code = Root.Exit_Success, "__dump-registry exits 0: " & R.Stderr);
         Assert (Count (Text, """x-aclida-constraints""") = 3, "three nodes carry constraints: " & Text);
         Assert (Get_At > 0 and then Exactly_At > Get_At, "the get rule sits on the get node");
         Assert (At_Least_At > Exactly_At and then At_Least_At < Other_At, "the config rule sits on config");
         Assert (Requires_At > Other_At, "the root rule sits on the root node, after its sub-commands");
         Assert
           (not Has (Text (Exactly_At .. At_Least_At), """recursive"""),
            "a non-inheritable rule carries no recursive member");
         Assert (Has (Text (At_Least_At .. Other_At), """recursive"": true"), "an inheritable rule is recursive");
         Assert (Has (Text (Requires_At .. Text'Last), """recursive"": true"), "a root-level rule is recursive");
         Assert
           (Has (Text (Exactly_At .. At_Least_At), """command"": ""config"""),
            "references keep the {name, command} form");
      end;
   end Test_Dump_Owner_Node_And_Recursive;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Scoped_Constraints_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_Inheritable_Rule_In_Scope_Only'Access,
          AUnit.Format ("Inheritable rule evaluated on its command and descendants only")));
      Add_Routine
        (T, (Test_Non_Inheritable_Owner_Only'Access, AUnit.Format ("Non-inheritable rule on its command only")));
      Add_Routine
        (T, (Test_Root_Level_Global'Access, AUnit.Format ("Root-level rule global, or root-only on the root Id")));
      Add_Routine (T, (Test_Scope_Queries'Access, AUnit.Format ("Scope queries: owner, inheritable, in scope")));
      Add_Routine (T, (Test_Visibility'Access, AUnit.Format ("Has_Unreachable_Member: visibility of the members")));
      Add_Routine (T, (Test_Precondition'Access, AUnit.Format ("Add_Constraint precondition and messages")));
      Add_Routine
        (T, (Test_Diagnostic_And_Help_Unchanged'Access, AUnit.Format ("Diagnostic and help unchanged by the scope")));
      Add_Routine
        (T,
         (Test_Dump_Owner_Node_And_Recursive'Access,
          AUnit.Format ("Dump: rules on their declaring node, recursive marker")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Scoped_Constraints_Test));
      return Result;
   end Suite;

end Aclida_Scoped_Constraints_Tests;
