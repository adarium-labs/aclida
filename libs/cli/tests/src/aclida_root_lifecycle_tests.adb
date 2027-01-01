-------------------------------------------------------------------------------
--  Aclida_Root_Lifecycle_Tests - Life cycle of a limited root command (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;

with Interfaces.C;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.UTF_8;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Hooks;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.I18n;
with Aclida.CLI.Identities;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Shortcuts;
with Aclida_Test_Heap;
with Aclida_Test_Terminal;

package body Aclida_Root_Lifecycle_Tests is

   package RC renames Aclida.CLI.Commands.Root_Command;
   package Ids renames Aclida.CLI.Identities;

   package Args renames Aclida.CLI.Arguments;
   package Term renames Aclida_Test_Terminal;
   package Diag renames Aclida.CLI.Diagnostics;
   package Shr renames Aclida.CLI.Shortcuts;

   use type Ids.Root_Identity;
   use type Aclida.CLI.Help.Help_Styles;
   use type Args.Flag_Access;
   use type Args.Nullable_Argument_Access;
   use type RC.Exit_Code;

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
      --  K3: llr_1_cmd.80 (a declared root is reclaimed and has no identity)
      --@covers llr_1_cmd.80
      pragma Unreferenced (T);
      Root : RC.Root_Command;
   begin
      Assert (not RC.Is_Live (Root), "a declared root is not live");
      Assert (RC.Is_Reclaimed (Root), "a declared root is reclaimed");
      Assert (RC.Identity (Root) = Ids.NO_IDENTITY, "a declared root has no identity");
   end Test_Default_Root;

   procedure Test_Initialize (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: llr_1_cmd.80, llr_4_handler_captured_arg_access.8. Last_Issued is ghost, so the test brackets
      --  Initialize by two Issue: Before is Last_Issued on entry, the root gets Before + 1 (the Post's
      --  Last_Issued = Last_Issued'Old + 1 and Identity (Root) = Last_Issued), the next Issue gives Before + 2.
      --@covers llr_1_cmd.80, llr_4_handler_captured_arg_access.8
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
      --  K3: llr_4_handler_captured_arg_access.10 (a destroyed root owns no handle of its previous life); the
      --  release done by Destroy is llr_1_cmd_backlog.5, which stays in the backlog (K5: the rule trees)
      --@covers llr_4_handler_captured_arg_access.10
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
      --  K3: llr_4_handler_captured_arg_access.8, llr_4_handler_captured_arg_access.10
      --@covers llr_4_handler_captured_arg_access.8, llr_4_handler_captured_arg_access.10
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
      --  K3: Owns of a handle of another root or of no root: llr_4_handler_captured_arg_access_backlog.4 (K4), which
      --  stays in the backlog
      --@covers none: foreign handle, llr_4_handler_captured_arg_access_backlog.4 stays in the backlog (K4)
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
      --  K3: llr_1_cmd.80 (Pre => Is_Reclaimed: Initialize of a live root is rejected). The exhausted issuer cannot be
      --  reached on the framework issuer without consuming 2 ** 63 identities: llr_4_handler_captured_arg_access.9 is
      --  covered on a small issuer in Aclida_Argument_Arena_Tests
      --@covers llr_1_cmd.80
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
      --  K3: llr_1_cmd.80 (O-5: a legacy root is live, not reclaimed; once destroyed it can be initialized again,
      --  under the next identity of the issuer, exactly one issued, and owns its main command)
      --@covers llr_1_cmd.80
      pragma Unreferenced (T);
      Legacy : RC.Root_Command_Access := RC.New_Root_Command (Name => "legacy", Description => "Legacy root");
      Main   : RC.Command_Handle;
      Before : Ids.Root_Identity;
   begin
      Assert (RC.Is_Live (Legacy.all), "a root from New_Root_Command is live");
      Assert (not RC.Is_Reclaimed (Legacy.all), "a root from New_Root_Command is not reclaimed");
      Assert (RC.Identity (Legacy.all) = Ids.NO_IDENTITY, "a root from New_Root_Command has no identity");
      Assert (RC.Get_Name (Legacy) = "legacy", "the legacy root keeps its name");

      RC.Destroy (Legacy.all);
      Assert (not RC.Is_Live (Legacy.all) and then RC.Is_Reclaimed (Legacy.all), "Destroy applies to a legacy root");

      Before := Fresh_Identity;
      RC.Initialize (Legacy.all, "renewed", Main);
      Assert (RC.Is_Live (Legacy.all), "a destroyed legacy root can be initialized");
      Assert (RC.Identity (Legacy.all) = Before + 1, "the re-initialized legacy root has the next identity");
      Assert (Fresh_Identity = Before + 2, "the re-initialization issued exactly one identity");
      Assert (RC.Owns (Legacy.all, Main), "the re-initialized legacy root owns its main command");
      Assert (RC.Get_Name (Legacy) = "renewed", "the re-initialized legacy root carries the new name");
      RC.Destroy (Legacy.all);
      Free (Legacy);
   end Test_Legacy_Root;

   ---------------------------------------------------------------------------
   --  S2: the complete Destroy (ADR-0044 § 1.3, § 1.4, § 8)
   ---------------------------------------------------------------------------

   --  Runs "--help" on Root with captured sinks: the run installs the built-in flags and the built-in
   --  sub-commands, and sets the current root and the translation seam.
   function Run_Help (Root : RC.Root_Command_Access) return RC.Exit_Code is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Aclida.CLI.Native_Vectors.Vector;
   begin
      Aclida.CLI.Native_Vectors.Append (Argv, "--help");
      return RC.Run (Root, Argv, Out_Sink, Err_Sink);
   end Run_Help;

   --  Runs "--version" on Root: the run installs the built-in flags and sub-commands as "--help" does, and
   --  renders no help. The leak protocol uses it, see One_Life.
   function Run_Version (Root : RC.Root_Command_Access) return RC.Exit_Code is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Aclida.CLI.Native_Vectors.Vector;
   begin
      Aclida.CLI.Native_Vectors.Append (Argv, "--version");
      return RC.Run (Root, Argv, Out_Sink, Err_Sink);
   end Run_Version;

   --  Two translators that count their calls, one per root of the seam tests.
   Calls_A : Natural := 0;
   Calls_B : Natural := 0;

   function Translate_A (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      Calls_A := Calls_A + 1;
      return Aclida.CLI.I18n.Msgid (Request);
   end Translate_A;

   function Translate_B (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      Calls_B := Calls_B + 1;
      return Aclida.CLI.I18n.Msgid (Request);
   end Translate_B;

   --  Consults the active seam once, as the framework does for each message.
   procedure Consult_Seam is
      Ignored : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.CLI.I18n.Translate (Aclida.CLI.I18n.Make_Request (Aclida.CLI.I18n.Message_Simple, "probe"));
      pragma Unreferenced (Ignored);
   begin
      null;
   end Consult_Seam;

   --  Generates the help of Root, which installs the translation seam of Root.
   procedure Install_Seam (Root : RC.Root_Command_Access) is
      Ignored : constant Aclida.UTF_8.UTF_8_String := RC.Generate_Help (Root);
      pragma Unreferenced (Ignored);
   begin
      null;
   end Install_Seam;

   procedure Test_Destroy_Fresh_Root_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (F3: a root that is not live is left as it is)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Fresh   : aliased RC.Root_Command;
      Before  : constant Aclida.CLI.Help.Help_Styles := RC.Get_Help_Styles (Fresh'Unchecked_Access);
      Main    : RC.Command_Handle;
      Default : constant Aclida.CLI.Help.Help_Styles := Aclida.CLI.Help.Default_Help_Styles;
   begin
      Assert (Before /= Default, "a declared root does not carry the default palette (the test can tell)");
      RC.Destroy (Fresh);
      Assert (RC.Get_Help_Styles (Fresh'Unchecked_Access) = Before, "Destroy of a declared root kept its palette");
      Assert (not RC.Is_Live (Fresh) and then RC.Is_Reclaimed (Fresh), "a declared root stays reclaimed");

      --  A life, then its end: the root is the declared root again, palette included.
      RC.Initialize (Fresh, "palette", Main);
      Assert (RC.Get_Help_Styles (Fresh'Unchecked_Access) = Default, "an initialized root has the default palette");
      RC.Destroy (Fresh);
      Assert
        (RC.Get_Help_Styles (Fresh'Unchecked_Access) = Before,
         "a destroyed root is the declared root again: its palette is the declared one");
      RC.Destroy (Fresh);
      Assert (RC.Get_Help_Styles (Fresh'Unchecked_Access) = Before, "the second Destroy changed nothing");
   end Test_Destroy_Fresh_Root_Unchanged;

   procedure Test_Destroy_After_Run_And_Reuse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (Destroy after a run, Destroy twice, Destroy, Initialize, Destroy)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Main : RC.Command_Handle;
      Sub  : Aclida.CLI.Command.Command := Aclida.CLI.Command.Make_Command ("serve", "Start the server");
   begin
      RC.Initialize (Root_A, "reuse", Main);
      RC.Add_Subcommand (Root_A'Access, Sub);
      Assert (RC.Get_Help_Flag (Root_A'Access) = null, "no built-in flag before the first run");
      Assert (Run_Help (Root_A'Access) = RC.Exit_Success, "the first life runs");
      Assert (RC.Get_Help_Flag (Root_A'Access) /= null, "the run created the built-in help flag");
      RC.Destroy (Root_A);
      Assert (not RC.Is_Live (Root_A) and then RC.Is_Reclaimed (Root_A), "Destroy after a run reclaims the root");
      RC.Destroy (Root_A);
      Assert (not RC.Is_Live (Root_A) and then RC.Is_Reclaimed (Root_A), "a second Destroy changes nothing");

      RC.Initialize (Root_A, "reuse-again", Main);
      Assert (RC.Get_Help_Flag (Root_A'Access) = null, "the second life starts without the built-in flags");
      Assert (RC.Get_Name (Root_A'Access) = "reuse-again", "the second life carries its own name");
      Assert (Run_Help (Root_A'Access) = RC.Exit_Success, "the second life runs: its built-ins are installed again");
      Assert (RC.Get_Help_Flag (Root_A'Access) /= null, "the second run created its own built-in help flag");
      RC.Destroy (Root_A);
      Assert (not RC.Is_Live (Root_A) and then RC.Is_Reclaimed (Root_A), "the end of the second life reclaims");
   end Test_Destroy_After_Run_And_Reuse;

   procedure Test_Destroy_Legacy_Keeps_Caller_Objects (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (O-5: Destroy of a legacy root detaches what the application allocated)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      procedure Free_Flag is new Ada.Unchecked_Deallocation (Args.Flag, Args.Flag_Access);

      Legacy   : RC.Root_Command_Access := RC.New_Root_Command (Name => "legacy", Description => "Legacy root");
      App_Flag : Args.Flag_Access := Args.New_Flag (Long_Name => "keep", Description => "owned by the application");
      Provider : aliased Aclida.CLI.Shortcuts.Static_Shortcut_Provider := Aclida.CLI.Shortcuts.Make ("test.static");
      Expand   : Aclida.CLI.Shortcuts.Token_Vector;
      Outcome  : Aclida.CLI.Shortcuts.Result_Type;
   begin
      Aclida.CLI.Shortcuts.Append (Expand, "serve");
      Aclida.CLI.Shortcuts.Add (Provider, "s", Expand, Outcome);
      Assert (Aclida.CLI.Shortcuts.Is_Success (Outcome), "the provider holds a shortcut");

      RC.Add_Flag (Legacy, App_Flag);
      RC.Set_Translation_Function (Legacy, Translate_A'Access);
      RC.Enable_Shortcuts (Legacy);
      RC.Register_Builtin_Shortcut_Command (Legacy, Provider'Unchecked_Access);
      Assert (Run_Help (Legacy) = RC.Exit_Success, "the legacy root runs");

      RC.Destroy (Legacy.all);
      Assert
        (not RC.Is_Live (Legacy.all) and then RC.Is_Reclaimed (Legacy.all), "a destroyed legacy root is reclaimed");
      Assert (Args.Get_Long_Name (App_Flag) = "keep", "the flag of the application is still valid and readable");
      Assert (Aclida.CLI.Shortcuts.Shortcut_Count (Provider) = 1, "the provider of the application is untouched");
      Assert (Aclida.CLI.Shortcuts.Name (Provider) = "test.static", "the provider of the application is usable");
      Assert
        (not Aclida.CLI.I18n.Active_Translation_Installed, "the translator of the root no longer reaches the seam");

      Free_Flag (App_Flag);
      Free (Legacy);
   end Test_Destroy_Legacy_Keeps_Caller_Objects;

   procedure Test_Destroy_Other_Root_Seam_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (F4 scenario A: destroying A keeps the seam B installed)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Main_A : RC.Command_Handle;
      Main_B : RC.Command_Handle;
   begin
      Calls_A := 0;
      Calls_B := 0;
      RC.Initialize (Root_A, "seam-a", Main_A);
      RC.Initialize (Root_B, "seam-b", Main_B);
      RC.Set_Translation_Function (Root_A'Access, Translate_A'Access);
      RC.Set_Translation_Function (Root_B'Access, Translate_B'Access);

      --  A installs its seam, then B installs its own over it.
      Install_Seam (Root_A'Access);
      Install_Seam (Root_B'Access);
      Assert (Aclida.CLI.I18n.Active_Translation_Installed, "the seam of B is active");

      RC.Destroy (Root_A);
      Assert (Aclida.CLI.I18n.Active_Translation_Installed, "destroying A kept the seam of B");
      Calls_A := 0;
      Calls_B := 0;
      Consult_Seam;
      Assert (Calls_B = 1, "the translator of B still answers after A is destroyed");
      Assert (Calls_A = 0, "the translator of A is never called after A is destroyed");

      RC.Destroy (Root_B);
      Assert (not Aclida.CLI.I18n.Active_Translation_Installed, "destroying B removed the seam it installed");
      Calls_B := 0;
      Consult_Seam;
      Assert (Calls_B = 0, "the translator of B is not called after B is destroyed");
   end Test_Destroy_Other_Root_Seam_Kept;

   procedure Test_Destroy_Own_Seam_Detached (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (F4 scenario B: Set_Translation_Function, Generate_Help, Destroy)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Main : RC.Command_Handle;
   begin
      Calls_B := 0;
      RC.Initialize (Root_B, "seam-own", Main);
      RC.Set_Translation_Function (Root_B'Access, Translate_B'Access);
      Install_Seam (Root_B'Access);
      Assert (Calls_B > 0, "Generate_Help consulted the translator of the root");
      Assert (Aclida.CLI.I18n.Active_Translation_Installed, "Generate_Help installed the seam");

      RC.Destroy (Root_B);
      Calls_B := 0;
      Consult_Seam;
      Assert (Calls_B = 0, "no call reaches the translator of a destroyed root");
      Assert (not Aclida.CLI.I18n.Active_Translation_Installed, "the seam is the identity again");

      --  A root that installed nothing removes nothing: the seam of another root survives its destruction.
      RC.Initialize (Root_A, "seam-later", Main);
      RC.Initialize (Root_B, "seam-holder", Main);
      RC.Set_Translation_Function (Root_B'Access, Translate_B'Access);
      Install_Seam (Root_B'Access);
      RC.Destroy (Root_A);
      Assert (Aclida.CLI.I18n.Active_Translation_Installed, "a root that installed no seam removes none");
      RC.Destroy (Root_B);
   end Test_Destroy_Own_Seam_Detached;

   procedure Test_Stores_Are_Separate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (O-3: the private invariant of the separate stores, checked under -gnata)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      procedure Free_Flag is new Ada.Unchecked_Deallocation (Args.Flag, Args.Flag_Access);

      Legacy   : RC.Root_Command_Access := RC.New_Root_Command (Name => "stores");
      App_Flag : Args.Flag_Access := Args.New_Flag (Long_Name => "store", Description => "legacy entry");
      Main     : RC.Command_Handle;
   begin
      --  A legacy root with an argument: the legacy store holds it, the arena is empty. The invariant is
      --  evaluated at the end of each public operation that takes the root by reference (Destroy, Initialize).
      RC.Add_Flag (Legacy, App_Flag);
      Assert (Run_Help (Legacy) = RC.Exit_Success, "a legacy root with an argument runs");
      RC.Destroy (Legacy.all);
      Assert (RC.Is_Reclaimed (Legacy.all), "the invariant held through Destroy of a legacy root");

      --  A new root: the arena takes the entries (none in K3), the legacy store stays empty.
      RC.Initialize (Legacy.all, "arena-mode", Main);
      Assert (RC.Owns (Legacy.all, Main), "the invariant held through Initialize");
      RC.Destroy (Legacy.all);
      Assert (RC.Is_Reclaimed (Legacy.all), "the invariant held through the end of the second life");
      Free_Flag (App_Flag);
      Free (Legacy);
   end Test_Stores_Are_Separate;

   --  The root whose help flag the finalization hook points a diagnostic at.
   Hook_Root : RC.Root_Command_Access := null;

   --  An On_Finalize hook that reports a diagnostic pointing at the built-in help flag of Hook_Root: after the
   --  early return of "--help" the diagnostic stays reported, and its pending point holds the access to the flag.
   procedure Report_At_Help_Flag
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      D : Diag.Diagnostic := Diag.Error ("K3-F1", "finalization diagnostic pointing at the help flag");
   begin
      Diag.Point_At (D, Args.Nullable_Argument_Access (RC.Get_Help_Flag (Hook_Root)));
      Aclida.CLI.Context.Report (Context, D);
      Result := Aclida.CLI.Hooks.Hook_Types.Hook_Continue;
   end Report_At_Help_Flag;

   procedure Test_Destroy_Forgets_Reported_Diagnostics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (S2 r1 F1: a diagnostic reported in finalization points at a built-in
      --  flag that Destroy frees, so Destroy of the current root forgets the reported diagnostics)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Main_A : RC.Command_Handle;
      Main_B : RC.Command_Handle;
      Code   : RC.Exit_Code;
      pragma Unreferenced (Code);
   begin
      Diag.Clear_Reported;
      RC.Initialize (Root_A, "diag-a", Main_A);
      RC.Initialize (Root_B, "diag-b", Main_B);
      Hook_Root := Root_A'Access;
      RC.Register_Global_Hook (Root_A'Access, Aclida.CLI.Hooks.On_Finalize, Report_At_Help_Flag'Access);
      Code := Run_Help (Root_A'Access);

      --  The premise: the run left one reported diagnostic whose pending point is the help flag.
      Assert (Diag.Length (Diag.Reported) = 1, "the finalization hook left one reported diagnostic");
      Assert (Diag.Pending_Count (Diag.Element (Diag.Reported, 1)) = 1, "the diagnostic keeps one pending point");
      Assert
        (Diag.Pending_At (Diag.Element (Diag.Reported, 1), 1).Handle
         = Args.Nullable_Argument_Access (RC.Get_Help_Flag (Root_A'Access)),
         "the pending point is the built-in help flag of A");

      --  B is not the current root: destroying it keeps the diagnostics of the run of A.
      RC.Destroy (Root_B);
      Assert (Diag.Length (Diag.Reported) = 1, "destroying another root keeps the reported diagnostic");

      --  A is the current root: its Destroy removes the diagnostic before it frees the flag.
      RC.Destroy (Root_A);
      Assert (Diag.Length (Diag.Reported) = 0, "destroying the current root forgets the reported diagnostics");
      Hook_Root := null;
   end Test_Destroy_Forgets_Reported_Diagnostics;

   procedure Test_Direct_Activate_Takes_Over_Seam (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (S2 r1 F2: an I18n.Activate made by the application replaces
      --  the seam of the root, so Destroy of the root that installed the previous one leaves it alone)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      Main : RC.Command_Handle;
   begin
      RC.Initialize (Root_A, "seam-direct", Main);
      RC.Set_Translation_Function (Root_A'Access, Translate_A'Access);
      Install_Seam (Root_A'Access);
      Aclida.CLI.I18n.Activate (Translate_B'Access, "fr");

      RC.Destroy (Root_A);
      Assert (Aclida.CLI.I18n.Active_Translation_Installed, "Destroy of A kept the seam the application installed");
      Assert (Aclida.CLI.I18n.Get_Active_Locale = "fr", "the locale of the application seam is kept");
      Calls_A := 0;
      Calls_B := 0;
      Consult_Seam;
      Assert (Calls_B = 1, "the callback of the application is still called once");
      Assert (Calls_A = 0, "the callback of A is never called");

      Aclida.CLI.I18n.Deactivate;
   end Test_Direct_Activate_Takes_Over_Seam;

   --  The provider every life with a run registers, so that a run installs the captured arguments of
   --  "shortcut add" and "shortcut remove" (the eight objects Destroy frees).
   Shortcut_Store : aliased Shr.Static_Shortcut_Provider := Shr.Make ("lifecycle.test");

   --  One life of the root of the leak protocol (SYNTHESIS § 5.3): Initialize, the same declarations (the same
   --  main command, the same sub-commands with stored text, descriptions and an alias, a translator and a
   --  generated help that installs its seam), Destroy. The arena stays empty in K3 (Open allocates nothing before
   --  the first Insert, which comes with K4).
   --
   --  With_Run registers the shortcut provider (so the run also allocates the captured arguments of "shortcut add"
   --  and "shortcut remove") and adds a run of "--version", which installs the built-in flags and sub-commands that
   --  Destroy frees. The provider is kept out of the exact protocol: registering the shortcut tree makes the heap
   --  step up by 320 and then 640 bytes in the first 50 cycles (measured: cycles 2, 5 = 533939424, cycles 10, 20 =
   --  +320, cycles 50 to 499 = +960, flat), a warm-up of the process, not a growth per cycle.
   --  A run is kept out of the exact protocol: the runs of a process grow the heap a little for their first
   --  hundreds of calls and then stay flat (measured with a throw-away program: 1000 runs of "--version" on a root
   --  that is never destroyed, or in a loop of Initialize, Run, Destroy, grow by 2 to 8 KB in steps, while 1000
   --  cycles of Initialize and Destroy alone stay exactly flat). That growth belongs to Run, not to the life
   --  cycle of the root; Test_Builtin_Arguments_Freed bounds it instead.
   procedure One_Life (With_Run : Boolean) is
      Main   : RC.Command_Handle;
      Serve  : Aclida.CLI.Command.Command := Aclida.CLI.Command.Make_Command ("serve", "Start the server");
      Deploy : Aclida.CLI.Command.Command := Aclida.CLI.Command.Make_Command ("deploy", "Deploy the application");
   begin
      RC.Initialize (Root_A, "leak", Main, "Root of the leak protocol");
      Aclida.CLI.Command.Add_Alias (Serve, "start");
      RC.Add_Subcommand (Root_A'Access, Serve);
      RC.Add_Subcommand (Root_A'Access, Deploy);
      RC.Set_Translation_Function (Root_A'Access, Translate_A'Access);
      if With_Run then
         RC.Register_Builtin_Shortcut_Command (Root_A'Access, Shortcut_Store'Access);
         if Run_Version (Root_A'Access) /= RC.Exit_Success then
            raise Program_Error with "the run of the leak test failed";
         end if;
      end if;
      Install_Seam (Root_A'Access);
      RC.Destroy (Root_A);
   end One_Life;

   procedure Test_Leak_Protocol (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (leak protocol, SYNTHESIS § 5.3: the same root reused over 500 cycles)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      use type Interfaces.C.size_t;
      Cycles     : constant := 500;
      Warm_Cycle : constant := 10;
      At_Warm    : Interfaces.C.size_t := 0;
      At_The_End : Interfaces.C.size_t := 0;
   begin
      for Cycle in 1 .. Cycles loop
         One_Life (With_Run => False);
         if Cycle = Warm_Cycle then
            At_Warm := Aclida_Test_Heap.Bytes_In_Use;
         elsif Cycle = Cycles then
            At_The_End := Aclida_Test_Heap.Bytes_In_Use;
         end if;
      end loop;
      Ada.Text_IO.Put_Line
        ("K3 leak protocol: uordblks after cycle"
         & Warm_Cycle'Image
         & " ="
         & At_Warm'Image
         & ", after cycle"
         & Cycles'Image
         & " ="
         & At_The_End'Image);
      if Aclida_Test_Heap.Measurable then
         Assert (At_Warm /= 0, "the heap was measured");
         Assert (At_The_End = At_Warm, "no heap growth between cycle 10 and cycle 500");
      else
         Ada.Text_IO.Put_Line ("K3 leak protocol: NOT MEASURED, the heap cannot be measured on this platform");
      end if;
   end Test_Leak_Protocol;

   procedure Test_Builtin_Arguments_Freed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: Destroy, llr_1_cmd_backlog.5 (the built-in flags and captured arguments a run installs are freed)
      --@covers none: Destroy, llr_1_cmd_backlog.5 stays in the backlog (it also releases the rule trees, K5)
      pragma Unreferenced (T);
      use type Interfaces.C.size_t;
      First_Measured : constant := 50;
      Last_Measured  : constant := 350;
      --  Each life registers the shortcut provider and runs, so the eight argument objects Destroy frees are all
      --  allocated. Measured with Destroy as it is: 0 bytes between life 50 and life 350 (533940544 both times).
      --  Measured with one of the eight frees removed (the captured argument of "shortcut add"): +269616 bytes over
      --  the 300 lives, about 900 bytes per life. The tolerance is 4096 bytes, a little above the 960 bytes of
      --  process warm-up steps seen in the first 50 cycles of the leak protocol and 66 times below that signal.
      Tolerance      : constant := 4_096;
      At_First       : Interfaces.C.size_t := 0;
      At_Last        : Interfaces.C.size_t := 0;
   begin
      for Cycle in 1 .. Last_Measured loop
         One_Life (With_Run => True);
         if Cycle = First_Measured then
            At_First := Aclida_Test_Heap.Bytes_In_Use;
         elsif Cycle = Last_Measured then
            At_Last := Aclida_Test_Heap.Bytes_In_Use;
         end if;
      end loop;
      Ada.Text_IO.Put_Line
        ("K3 built-in arguments: uordblks after life"
         & First_Measured'Image
         & " ="
         & At_First'Image
         & ", after life"
         & Last_Measured'Image
         & " ="
         & At_Last'Image);
      if Aclida_Test_Heap.Measurable then
         Assert (At_First /= 0, "the heap was measured");
         Assert (At_Last < At_First + Tolerance, "the built-in arguments of the root are freed by Destroy");
      else
         Ada.Text_IO.Put_Line ("K3 built-in arguments: NOT MEASURED, the heap cannot be measured on this platform");
      end if;
   end Test_Builtin_Arguments_Freed;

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
      Register_Routine (T, Test_Destroy_Fresh_Root_Unchanged'Access, "Destroy of a root not live changes nothing");
      Register_Routine (T, Test_Destroy_After_Run_And_Reuse'Access, "Destroy after a run, twice, and reuse");
      Register_Routine
        (T, Test_Destroy_Legacy_Keeps_Caller_Objects'Access, "Destroy of a legacy root keeps caller objects");
      Register_Routine
        (T, Test_Destroy_Other_Root_Seam_Kept'Access, "Destroy of A keeps the seam of B, Destroy of B detaches it");
      Register_Routine (T, Test_Destroy_Own_Seam_Detached'Access, "Destroy detaches the seam the root installed");
      Register_Routine (T, Test_Stores_Are_Separate'Access, "the legacy store and the arena are never both occupied");
      Register_Routine
        (T, Test_Destroy_Forgets_Reported_Diagnostics'Access, "Destroy of the current root forgets diagnostics");
      Register_Routine
        (T, Test_Direct_Activate_Takes_Over_Seam'Access, "a direct I18n.Activate takes the seam from the root");
      if Aclida_Test_Heap.Measurable then
         Register_Routine (T, Test_Leak_Protocol'Access, "leak protocol: 500 cycles of the same root");
         Register_Routine (T, Test_Builtin_Arguments_Freed'Access, "Destroy frees the built-in arguments of a run");
      else
         Register_Routine
           (T, Test_Leak_Protocol'Access, "leak protocol: NOT MEASURED (no heap measurement on this platform)");
         Register_Routine
           (T,
            Test_Builtin_Arguments_Freed'Access,
            "built-in arguments freed: NOT MEASURED (no heap measurement on this platform)");
      end if;
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Root_Lifecycle_Test));
      return Result;
   end Suite;

end Aclida_Root_Lifecycle_Tests;
