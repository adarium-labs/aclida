-------------------------------------------------------------------------------
--  Aclida_Root_Lifecycle_Tests - Life cycle of a limited root command (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Unchecked_Deallocation;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Identities;

package body Aclida_Root_Lifecycle_Tests is

   package RC renames Aclida.CLI.Commands.Root_Command;
   package Ids renames Aclida.CLI.Identities;

   use type Ids.Root_Identity;

   --  Roots of the tests: library level and aliased (ADR-0044 § 1.5, O-4), so the existing Root_Command_Access
   --  API applies to them through 'Access. Every test leaves them destroyed.
   Root_A : aliased RC.Root_Command;
   Root_B : aliased RC.Root_Command;

   --  A fresh identity from the issuer: the next Initialize delivers the one after it.
   function Fresh_Identity return Ids.Root_Identity is
      Id : Ids.Root_Identity;
   begin
      Ids.Issue (Id);
      return Id;
   end Fresh_Identity;

   procedure Free is new Ada.Unchecked_Deallocation (RC.Root_Command'Class, RC.Root_Command_Access);

   procedure Test_Default_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_1_cmd_backlog.1
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Root : RC.Root_Command;
   begin
      Assert (not RC.Is_Live (Root), "a declared root is not live");
      Assert (RC.Is_Reclaimed (Root), "a declared root is reclaimed");
      Assert (RC.Identity (Root) = Ids.NO_IDENTITY, "a declared root has no identity");
   end Test_Default_Root;

   procedure Test_Initialize (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_1_cmd_backlog.1, llr_4_handler_captured_arg_access_backlog.1
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Before : constant Ids.Root_Identity := Fresh_Identity;
      Main   : RC.Command_Handle;
   begin
      RC.Initialize (Root_A, "lifecycle", Main, "A root for the life cycle tests");
      Assert (RC.Is_Live (Root_A), "an initialized root is live");
      Assert (not RC.Is_Reclaimed (Root_A), "an initialized root is not reclaimed");
      Assert (RC.Identity (Root_A) = Before + 1, "the identity is the one the issuer delivered next");
      Assert (Fresh_Identity = Before + 2, "Initialize issued exactly one identity");
      Assert (RC.Owns (Root_A, Main), "the root owns its main command");
      Assert (RC.Get_Name (Root_A'Access) = "lifecycle", "the main command carries the name");
      Assert
        (RC.Get_Description (Root_A'Access) = "A root for the life cycle tests",
         "the main command carries the description");
      RC.Destroy (Root_A);
   end Test_Initialize;

   procedure Test_Destroy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_1_cmd_backlog.3
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Fresh : RC.Root_Command;
      Main  : RC.Command_Handle;
   begin
      RC.Destroy (Fresh);
      Assert (not RC.Is_Live (Fresh) and then RC.Is_Reclaimed (Fresh), "Destroy of a declared root changes nothing");
      Assert (RC.Identity (Fresh) = Ids.NO_IDENTITY, "Destroy of a declared root leaves no identity");

      RC.Initialize (Root_A, "destroyed", Main);
      RC.Destroy (Root_A);
      Assert (not RC.Is_Live (Root_A), "a destroyed root is not live");
      Assert (RC.Is_Reclaimed (Root_A), "a destroyed root is reclaimed");
      Assert (RC.Identity (Root_A) = Ids.NO_IDENTITY, "a destroyed root has no identity");
      Assert (not RC.Owns (Root_A, Main), "a destroyed root owns no handle");

      RC.Destroy (Root_A);
      Assert (not RC.Is_Live (Root_A) and then RC.Is_Reclaimed (Root_A), "Destroy twice changes nothing");
      Assert (RC.Identity (Root_A) = Ids.NO_IDENTITY, "Destroy twice leaves no identity");
   end Test_Destroy;

   procedure Test_Reinitialization (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_4_handler_captured_arg_access_backlog.1, llr_4_handler_captured_arg_access_backlog.9
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Old_Main : RC.Command_Handle;
      New_Main : RC.Command_Handle;
      Old_Id   : Ids.Root_Identity;
   begin
      RC.Initialize (Root_A, "first", Old_Main);
      Old_Id := RC.Identity (Root_A);
      RC.Destroy (Root_A);

      RC.Initialize (Root_A, "second", New_Main);
      Assert (RC.Is_Live (Root_A), "a destroyed root can be initialized again");
      Assert (RC.Identity (Root_A) = Old_Id + 1, "the new life has the next identity, never a reissued one");
      Assert (RC.Get_Name (Root_A'Access) = "second", "the new life carries the new name");
      Assert (RC.Owns (Root_A, New_Main), "the new life owns its main command");
      Assert (not RC.Owns (Root_A, Old_Main), "the handle of the previous life is not owned");
      RC.Destroy (Root_A);
   end Test_Reinitialization;

   procedure Test_Foreign_And_Default_Handles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_4_handler_captured_arg_access_backlog.9
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Main_A  : RC.Command_Handle;
      Main_B  : RC.Command_Handle;
      Nothing : RC.Command_Handle;
   begin
      RC.Initialize (Root_A, "alpha", Main_A);
      RC.Initialize (Root_B, "beta", Main_B);
      Assert (RC.Identity (Root_A) /= RC.Identity (Root_B), "two live roots have two identities");
      Assert (RC.Owns (Root_A, Main_A), "A owns its own main command");
      Assert (RC.Owns (Root_B, Main_B), "B owns its own main command");
      Assert (not RC.Owns (Root_A, Main_B), "A does not own the main command of B");
      Assert (not RC.Owns (Root_B, Main_A), "B does not own the main command of A");
      Assert (not RC.Owns (Root_A, Nothing), "a handle that designates nothing is not owned");
      RC.Destroy (Root_A);
      RC.Destroy (Root_B);
   end Test_Foreign_And_Default_Handles;

   procedure Test_Initialize_Live_Root_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_4_handler_captured_arg_access_backlog.2 (the precondition; the exhausted issuer cannot be reached
      --  on the framework's issuer without consuming 2 ** 63 identities: the exhaustion itself is tested on a
      --  small issuer in Aclida_Argument_Arena_Tests)
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Main   : RC.Command_Handle;
      Second : RC.Command_Handle;
      Id     : Ids.Root_Identity;
      Raised : Boolean := False;
   begin
      RC.Initialize (Root_A, "live", Main);
      Id := RC.Identity (Root_A);
      begin
         RC.Initialize (Root_A, "again", Second);
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "Initialize of a live root violates its precondition");
      Assert (RC.Identity (Root_A) = Id, "the rejected Initialize issued no identity to the root");
      Assert (RC.Owns (Root_A, Main), "the rejected Initialize left the root as it was");
      Assert (RC.Get_Name (Root_A'Access) = "live", "the rejected Initialize kept the name");
      RC.Destroy (Root_A);
   end Test_Initialize_Live_Root_Rejected;

   procedure Test_Legacy_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_1_cmd_backlog.1 (O-5: a legacy root is live, not reclaimed, Destroy applies)
      --@covers none: K3 S1, promoted in S4
      pragma Unreferenced (T);
      Legacy : RC.Root_Command_Access := RC.New_Root_Command (Name => "legacy", Description => "Legacy root");
      Main   : RC.Command_Handle;
   begin
      Assert (RC.Is_Live (Legacy.all), "a root from New_Root_Command is live");
      Assert (not RC.Is_Reclaimed (Legacy.all), "a root from New_Root_Command is not reclaimed");
      Assert (RC.Identity (Legacy.all) = Ids.NO_IDENTITY, "a root from New_Root_Command has no identity");
      Assert (RC.Get_Name (Legacy) = "legacy", "the legacy root keeps its name");

      RC.Destroy (Legacy.all);
      Assert (not RC.Is_Live (Legacy.all) and then RC.Is_Reclaimed (Legacy.all), "Destroy applies to a legacy root");

      RC.Initialize (Legacy.all, "renewed", Main);
      Assert (RC.Is_Live (Legacy.all), "a destroyed legacy root can be initialized");
      Assert (RC.Owns (Legacy.all, Main), "the re-initialized legacy root owns its main command");
      Assert (RC.Get_Name (Legacy) = "renewed", "the re-initialized legacy root carries the new name");
      RC.Destroy (Legacy.all);
      Free (Legacy);
   end Test_Legacy_Root;

   type Root_Lifecycle_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Root_Lifecycle_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Root_Lifecycle_Test);

   overriding
   function Name (T : Root_Lifecycle_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Root command life cycle (KI-051 K3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Root_Lifecycle_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Default_Root'Access, "declared root is not live and reclaimed");
      Register_Routine (T, Test_Initialize'Access, "Initialize: live, identity, main command");
      Register_Routine (T, Test_Destroy'Access, "Destroy is total and reclaims");
      Register_Routine (T, Test_Reinitialization'Access, "re-initialization: greater identity, old handle rejected");
      Register_Routine (T, Test_Foreign_And_Default_Handles'Access, "foreign and default handles rejected");
      Register_Routine
        (T, Test_Initialize_Live_Root_Rejected'Access, "Initialize of a live root violates its precondition");
      Register_Routine (T, Test_Legacy_Root'Access, "legacy root: live, not reclaimed, destroyable");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Root_Lifecycle_Test));
      return Result;
   end Suite;

end Aclida_Root_Lifecycle_Tests;
