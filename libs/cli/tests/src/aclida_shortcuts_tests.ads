-------------------------------------------------------------------------------
--  Aclida_Shortcuts_Tests - TDD Tests for Command Shortcuts (Spec)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the Aclida.CLI.Shortcuts package (argv token expansion
--  before parsing) and its integration points on Root_Command.
--
--  @description
--  Written against the public .ads contracts only (no body inspection).
--  Covers:
--    - Token_Vector operations.
--    - Entries operations.
--    - Lookup_Result tristate constructors and inspectors.
--    - Result_Type bistate constructors and inspectors.
--    - Static_Shortcut_Provider.Make + Name.
--    - File_Shortcut_Provider.Create (Load called once, Name formatted).
--    - Stub_Shortcut_Provider dispatch (Name, Lookup, List).
--    - Enable_Shortcuts / Are_Shortcuts_Enabled idempotency.
--    - Register_Shortcut_Provider basic success path.
--    - Static.Add / Static.Remove validation contract (empty Token, empty
--      Expansion, unknown-Token removal) — FUNC-SHELL-011-D.
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-011)   @relation(FUNC-SHELL-011-A)
--    @relation(FUNC-SHELL-011-B) @relation(FUNC-SHELL-011-C)
--    @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-E)
--    @relation(FUNC-SHELL-011-F) @relation(FUNC-SHELL-011-G)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Shortcuts_Tests is

   type Shortcuts_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Token_Vector (FUNC-SHELL-011-A)
   procedure Test_Empty_Tokens_Length_Zero (T : in out Shortcuts_Test);
   procedure Test_Token_Vector_Append_Grows (T : in out Shortcuts_Test);
   procedure Test_Token_Vector_Element_Order (T : in out Shortcuts_Test);

   --  Entries (FUNC-SHELL-011-C)
   procedure Test_Empty_Entries_Length_Zero (T : in out Shortcuts_Test);
   procedure Test_Entries_Append_Round_Trip (T : in out Shortcuts_Test);

   --  Lookup_Result (FUNC-SHELL-011-B)
   procedure Test_Make_Found_Round_Trip (T : in out Shortcuts_Test);
   procedure Test_Make_Absent_Status (T : in out Shortcuts_Test);
   procedure Test_Make_Failed_Error_Round_Trip (T : in out Shortcuts_Test);

   --  Result_Type (mutation currency)
   procedure Test_Result_Success (T : in out Shortcuts_Test);
   procedure Test_Result_Failure_Round_Trip (T : in out Shortcuts_Test);

   --  Concrete providers (FUNC-SHELL-011-D / -E)
   procedure Test_Static_Make_Name (T : in out Shortcuts_Test);
   procedure Test_Static_Lookup_Empty_Absent (T : in out Shortcuts_Test);
   procedure Test_File_Create_Calls_Load (T : in out Shortcuts_Test);
   procedure Test_File_Name_Format (T : in out Shortcuts_Test);
   procedure Test_Stub_Provider_Name_And_Lookup (T : in out Shortcuts_Test);

   --  Callback_Text outputs of the dispatch procedures (llr_20_shell.55)
   procedure Test_Callback_Text_Name_Success (T : in out Shortcuts_Test);
   procedure Test_Callback_Text_Name_Raised (T : in out Shortcuts_Test);
   procedure Test_Callback_Text_Lookup_Raised (T : in out Shortcuts_Test);
   procedure Test_Callback_Text_List_Raised (T : in out Shortcuts_Test);
   procedure Test_Callback_Text_Invalid_Message_Repaired (T : in out Shortcuts_Test);
   procedure Test_Callback_Text_Outputs_Reset_After_Success (T : in out Shortcuts_Test);

   --  Root_Command integration (FUNC-SHELL-011-A / -B)
   procedure Test_Enable_Shortcuts_Idempotent (T : in out Shortcuts_Test);
   procedure Test_Register_Shortcut_Provider_Success (T : in out Shortcuts_Test);

   --  Max_Shortcut_Providers: a refused call changes nothing; a collision adds no provider
   procedure Test_Shortcut_Provider_Capacity (T : in out Shortcuts_Test);

   --  Max_Shortcut_Tokens: the last append is allowed, the next is refused with the length unchanged; a UTF-8 token
   procedure Test_Token_Vector_Capacity (T : in out Shortcuts_Test);

   --  EXPECTED-RED Phase-6 behaviours (FUNC-SHELL-011-D)
   procedure Test_Add_Empty_Token_Failure (T : in out Shortcuts_Test);
   procedure Test_Add_Empty_Expansion_Failure (T : in out Shortcuts_Test);
   procedure Test_Remove_Unknown_Token_Failure (T : in out Shortcuts_Test);

   --  Bind_Shortcuts argv-rewriting (FUNC-SHELL-011-C / -G)
   procedure Test_Bind_Shortcuts_Basic_Expansion (T : in out Shortcuts_Test);
   procedure Test_Bind_Shortcuts_First_Found_Wins (T : in out Shortcuts_Test);
   procedure Test_Bind_Shortcuts_Failed_Provider_Continues (T : in out Shortcuts_Test);

   --  Real sub-command precedence over shortcuts (KI-049, llr_20_shell.23)
   procedure Test_Bind_Subcommand_Name_Takes_Precedence (T : in out Shortcuts_Test);
   procedure Test_Bind_Subcommand_Alias_Takes_Precedence (T : in out Shortcuts_Test);
   procedure Test_Run_Subcommand_Name_Beats_Shortcut (T : in out Shortcuts_Test);
   procedure Test_Run_Subcommand_Alias_Beats_Shortcut (T : in out Shortcuts_Test);

   --  First run: built-in sub-commands installed by Run (KI-049, llr_20_shell.23)
   procedure Test_First_Run_Builtin_Help_Beats_Shortcut (T : in out Shortcuts_Test);
   procedure Test_First_Run_Builtin_Completion_Beats_Shortcut (T : in out Shortcuts_Test);
   procedure Test_First_Run_Builtin_Complete_Beats_Shortcut (T : in out Shortcuts_Test);
   procedure Test_Second_Run_Keeps_One_Builtin_Tree (T : in out Shortcuts_Test);

   --  Register_Shortcut_Provider collision walk (FUNC-SHELL-011-C polish)
   procedure Test_Register_Collides_With_Subcommand_Name (T : in out Shortcuts_Test);
   procedure Test_Register_Collides_With_Alias (T : in out Shortcuts_Test);
   procedure Test_Register_Collides_With_Earlier_Provider (T : in out Shortcuts_Test);

   --  File persistence + rollback (FUNC-SHELL-011-E completion)
   procedure Test_File_Add_Persists_Via_Save (T : in out Shortcuts_Test);
   procedure Test_File_Add_Rollback_On_Save_Failure (T : in out Shortcuts_Test);

   --  Register_Builtin_Shortcut_Command (FUNC-SHELL-011-F)
   procedure Test_Register_Builtin_Adds_Subcommands (T : in out Shortcuts_Test);

   --  Static.Add duplicate replacement (polish)
   procedure Test_Static_Add_Replaces_Duplicate (T : in out Shortcuts_Test);

   --  Capacity of the provider entries (Max_Shortcut_Entries)
   procedure Test_Entries_Append_Capacity (T : in out Shortcuts_Test);
   procedure Test_Minimal_Provider_Entries_Capacity (T : in out Shortcuts_Test);
   procedure Test_Static_Provider_Entries_Capacity (T : in out Shortcuts_Test);
   procedure Test_Register_Builtin_At_Capacity (T : in out Shortcuts_Test);
   procedure Test_Shortcut_Capacity_Per_Counter (T : in out Shortcuts_Test);
   procedure Test_File_Remove_Drops_Loaded_Duplicates (T : in out Shortcuts_Test);
   procedure Test_File_Provider_Entries_Capacity (T : in out Shortcuts_Test);
   procedure Test_File_Add_Rollback_At_Full (T : in out Shortcuts_Test);
   procedure Test_File_Add_Wins_Over_Loaded_Duplicates (T : in out Shortcuts_Test);
   procedure Test_File_Load_At_Raw_Bound_Drops_Duplicates (T : in out Shortcuts_Test);
   procedure Test_Builtin_Add_At_Full_Provider (T : in out Shortcuts_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Shortcuts_Tests;
