-------------------------------------------------------------------------------
--  Aclida_Root_Command_Tests - Unit Tests for Root_Command
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive test suite for the Aclida.CLI.Commands.Root_Command package.
--
--  @description
--  This package provides unit tests covering Root_Command functionality:
--    - Root command creation with automatic flags
--    - Version metadata and flag output
--    - Author metadata
--    - Extensible metadata (key-value store)
--    - Help generation with version/authors at top
--    - Automatic flag addition to subcommands
--    - Error handling
--
--  Requirements Verification:
--    @relation(FUNC-CMD-010) @relation(FUNC-CMD-011)
--    @relation(FUNC-CMD-012) @relation(FUNC-CMD-013)
--    @relation(FUNC-CMD-014) @relation(FUNC-CMD-015)
--    @relation(FUNC-HELP-010) @relation(FUNC-HELP-011)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Root_Command_Tests is

   --  Test fixture for root command tests
   type Root_Command_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Root Command Creation
   ---------------------------------------------------------------------------

   --  Test creating a new root command
   procedure Test_New_Root_Command (T : in out Root_Command_Test);

   --  Test that built-in help flag is created
   procedure Test_Builtin_Help_Flag (T : in out Root_Command_Test);

   --  Test that built-in version flag is created
   procedure Test_Builtin_Version_Flag (T : in out Root_Command_Test);

   --  Test root command name and description accessors
   procedure Test_Root_Command_Accessors (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Version Metadata
   ---------------------------------------------------------------------------

   --  Test setting and getting version
   procedure Test_Set_Get_Version (T : in out Root_Command_Test);

   --  Test version output in help text
   procedure Test_Version_In_Help (T : in out Root_Command_Test);

   --  Test version with empty string
   procedure Test_Empty_Version (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Author Metadata
   ---------------------------------------------------------------------------

   --  Test adding single author
   procedure Test_Add_Author (T : in out Root_Command_Test);

   --  Test setting authors array
   procedure Test_Set_Authors (T : in out Root_Command_Test);

   --  Test getting authors
   procedure Test_Get_Authors (T : in out Root_Command_Test);

   --  Test authors in help text
   procedure Test_Authors_In_Help (T : in out Root_Command_Test);

   --  Test multiple authors display
   procedure Test_Multiple_Authors (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Extensible Metadata
   ---------------------------------------------------------------------------

   --  Test setting metadata
   procedure Test_Set_Metadata (T : in out Root_Command_Test);

   --  Test the author capacity: Add_Author and Set_Authors at Max_Authors and one past
   procedure Test_Author_Capacity (T : in out Root_Command_Test);

   --  Test the metadata capacity: new key refused at Max_Metadata, existing key replaced
   procedure Test_Metadata_Capacity (T : in out Root_Command_Test);

   --  Test the category priority capacity: new category refused at the maximum, existing replaced
   procedure Test_Category_Priority_Capacity (T : in out Root_Command_Test);

   --  Test the environment variable entities: refused at Max_Environment_Variables, count unchanged
   procedure Test_Environment_Variable_Capacity (T : in out Root_Command_Test);

   --  Test the constraint rules: refused at Max_Constraints, count unchanged
   procedure Test_Constraint_Capacity (T : in out Root_Command_Test);

   --  Test the subcommands and the handlers: refused at the command or subcommand bound, handler replaced when full
   procedure Test_Subcommand_Handler_Capacity (T : in out Root_Command_Test);

   --  Test the five Add_Subcommand overloads: the command count and the parent's subcommand count grow by one
   procedure Test_Run_At_Direct_Child_Capacity (T : in out Root_Command_Test);

   procedure Test_Run_At_Command_Capacity (T : in out Root_Command_Test);
   procedure Test_Run_Then_Application_Child (T : in out Root_Command_Test);

   --  Test Run with the completion disabled: completion and __complete keep their places reserved
   procedure Test_Run_Without_Completion_Keeps_Reserve (T : in out Root_Command_Test);

   procedure Test_Add_Subcommand_Counts (T : in out Root_Command_Test);

   --  Test the exit codes of a command: new code refused when full, existing code replaced
   procedure Test_Exit_Code_Capacity (T : in out Root_Command_Test);

   --  Test the section order: 16 kinds accepted, 17 refused
   procedure Test_Section_Order_Capacity (T : in out Root_Command_Test);

   --  Test getting metadata
   procedure Test_Get_Metadata (T : in out Root_Command_Test);

   --  Test has_metadata check
   procedure Test_Has_Metadata (T : in out Root_Command_Test);

   --  Test getting non-existent metadata
   procedure Test_Get_Missing_Metadata (T : in out Root_Command_Test);

   --  Test overwriting metadata
   procedure Test_Overwrite_Metadata (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Long Description
   ---------------------------------------------------------------------------

   --  Test setting and getting long description on root command
   procedure Test_Set_Get_Long_Description (T : in out Root_Command_Test);

   --  Test long description appears in help output
   procedure Test_Long_Description_In_Help (T : in out Root_Command_Test);

   --  Test fallback to short description when no long description is set
   procedure Test_Long_Description_Fallback (T : in out Root_Command_Test);

   --  Test subcommands still show short description in listing
   procedure Test_Subcommand_Shows_Short_Desc (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Help Generation
   ---------------------------------------------------------------------------

   --  Test basic help generation
   procedure Test_Generate_Help_Basic (T : in out Root_Command_Test);

   --  Test help includes usage line
   procedure Test_Help_Usage_Line (T : in out Root_Command_Test);

   --  Test help includes options section
   procedure Test_Help_Options_Section (T : in out Root_Command_Test);

   --  Test root positional argument registration appears in usage/help
   procedure Test_Add_Argument_Root_Help (T : in out Root_Command_Test);

   --  Test subcommand positional argument registration appears in usage/help
   procedure Test_Add_Argument_Subcommand_Help (T : in out Root_Command_Test);

   --  Test help for subcommand
   procedure Test_Help_For_Subcommand (T : in out Root_Command_Test);

   --  Test help shows subcommands list
   procedure Test_Help_Subcommands_List (T : in out Root_Command_Test);

   --  Test help hides subcommands marked Hidden (e.g. __complete) @relation(FUNC-SHELL-005)
   procedure Test_Help_Hides_Hidden_Subcommands (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Subcommand Management
   ---------------------------------------------------------------------------

   --  Test adding subcommand
   procedure Test_Add_Subcommand (T : in out Root_Command_Test);

   --  Test finding subcommand by name
   procedure Test_Find_Subcommand (T : in out Root_Command_Test);

   --  Test subcommand count
   procedure Test_Subcommand_Count (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Nested Subcommand Management
   ---------------------------------------------------------------------------

   --  Test adding nested subcommand (2 levels: root -> parent -> child)
   procedure Test_Add_Nested_Subcommand (T : in out Root_Command_Test);

   --  Test 3-level nesting (root -> L1 -> L2 -> L3)
   procedure Test_Three_Level_Nesting (T : in out Root_Command_Test);

   --  Test finding subcommand within a parent
   procedure Test_Find_Nested_Subcommand (T : in out Root_Command_Test);

   --  Test subcommand count for specific parent
   procedure Test_Nested_Subcommand_Count (T : in out Root_Command_Test);

   --  Test Get_Path_String function
   procedure Test_Get_Path_String (T : in out Root_Command_Test);

   --  Test help for nested command shows full path in usage
   procedure Test_Help_Nested_Command_Path (T : in out Root_Command_Test);

   --  Test mixed: parent with both handler AND nested subcommands
   procedure Test_Mixed_Parent_With_Handler (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   --  Test setting handler on root command @relation(FUNC-CMD-011)
   procedure Test_Set_Root_Handler (T : in out Root_Command_Test);

   --  Test setting handler on subcommand
   procedure Test_Set_Subcommand_Handler (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Exit Codes
   ---------------------------------------------------------------------------

   --  Test exit code constants @relation(FUNC-CMD-011)
   procedure Test_Exit_Code_Constants (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Built-in Subcommands and Deferred Flags
   ---------------------------------------------------------------------------

   --  Test that built-in subcommands are NOT added until Run() time @relation(FUNC-CMD-011)
   procedure Test_Builtin_Subcommands_Deferred (T : in out Root_Command_Test);

   --  Test that help text includes help/version flags
   procedure Test_Help_In_Commands_List (T : in out Root_Command_Test);

   --  Test that built-in subcommand IDs are 0 before Run()
   procedure Test_Help_Subcommand_Id_Tracking (T : in out Root_Command_Test);

   --  Test that custom flag with -h can be added (conflict detected at Run)
   procedure Test_Conflict_Detection_Setup (T : in out Root_Command_Test);

   --  Test that help flag documentation shows -? fallback scenario
   procedure Test_Fallback_Help_Flag_Character (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Command Categories
   ---------------------------------------------------------------------------

   --  Test setting and getting category on a command
   procedure Test_Set_Get_Category (T : in out Root_Command_Test);

   --  Test multiple categories displayed correctly in help
   procedure Test_Multiple_Categories_In_Help (T : in out Root_Command_Test);

   --  Test mixed categorized and uncategorized commands
   procedure Test_Mixed_Categorized_Uncategorized (T : in out Root_Command_Test);

   --  Test uncategorized commands appear under "Commands:" header
   procedure Test_Uncategorized_Commands_Header (T : in out Root_Command_Test);

   --  Test category ordering is alphabetical
   procedure Test_Category_Alphabetical_Order (T : in out Root_Command_Test);

   --  Test command category ordering prefers display priority over title
   procedure Test_Command_Category_Display_Priority_Order (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Option Categories
   ---------------------------------------------------------------------------

   --  Test setting and getting category on an option via factory
   procedure Test_Option_Category_Via_Factory (T : in out Root_Command_Test);

   --  Test setting category on an option via Set_Category procedure
   procedure Test_Option_Category_Via_Setter (T : in out Root_Command_Test);

   --  Test multiple option categories displayed correctly in help
   procedure Test_Multiple_Option_Categories_In_Help (T : in out Root_Command_Test);

   --  Test mixed categorized and uncategorized options
   procedure Test_Mixed_Categorized_Uncategorized_Options (T : in out Root_Command_Test);

   --  Test uncategorized options appear under "Options:" header with built-ins
   procedure Test_Uncategorized_Options_With_Builtins (T : in out Root_Command_Test);

   --  Test option category ordering is alphabetical
   procedure Test_Option_Category_Alphabetical_Order (T : in out Root_Command_Test);

   --  Test option category ordering prefers display priority over title
   procedure Test_Option_Category_Display_Priority_Order (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Epilogue
   ---------------------------------------------------------------------------

   --  Test setting and getting epilogue
   procedure Test_Set_Get_Epilogue (T : in out Root_Command_Test);

   procedure Test_Metadata_Non_ASCII_Round_Trip (T : in out Root_Command_Test);

   --  Test the command texts (name, descriptions, path) round-trip non-ASCII octets
   procedure Test_Names_Non_ASCII_Round_Trip (T : in out Root_Command_Test);

   --  Test the category display priorities are keyed by the octets of a non-ASCII category
   procedure Test_Category_Priority_Non_ASCII_Round_Trip (T : in out Root_Command_Test);

   --  Test an options format separator round-trips non-ASCII octets
   procedure Test_Option_Field_Spec_Non_ASCII_Round_Trip (T : in out Root_Command_Test);

   procedure Test_Metadata_Insertion_Orders (T : in out Root_Command_Test);

   --  Test single-line epilogue appears in help
   procedure Test_Single_Line_Epilogue_In_Help (T : in out Root_Command_Test);

   --  Test multi-line epilogue preserves formatting
   procedure Test_Multi_Line_Epilogue_In_Help (T : in out Root_Command_Test);

   --  Test empty epilogue adds nothing to help output
   procedure Test_Empty_Epilogue_No_Output (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Run() Entry Point (FUNC-CMD-011)
   ---------------------------------------------------------------------------
   --
   --  Note: Run() itself cannot be directly unit tested because it reads from
   --  Ada.Command_Line which cannot be mocked in Ada. The following tests
   --  verify the sub-components that Run() orchestrates (creation, handler
   --  registration, exit codes, built-in flags, subcommand management).
   --  The existing tests above already cover these lifecycle pieces:
   --    - Test_New_Root_Command (creation)
   --    - Test_Set_Root_Handler / Test_Set_Subcommand_Handler (handler reg.)
   --    - Test_Exit_Code_Constants (exit codes)
   --    - Test_Builtin_Help_Flag / Test_Builtin_Version_Flag (built-in flags)
   --    - Test_Builtin_Subcommands_Deferred (deferred setup at Run() time)
   --
   --  The test below verifies that a root command created with a handler
   --  can be fully configured and is ready for Run() dispatch.
   --  @relation(FUNC-CMD-011)

   --  Test that a root command with handler is ready for Run() lifecycle
   procedure Test_Run_Lifecycle_Ready (T : in out Root_Command_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for root command tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Root_Command_Tests;
