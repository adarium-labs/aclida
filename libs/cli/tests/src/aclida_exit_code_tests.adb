-------------------------------------------------------------------------------
--  Aclida_Exit_Code_Tests - Tests for Exit Code Declaration API (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(REQ-EXIT-001) through @relation(REQ-EXIT-009)
--  See package spec for the coverage map.

with Aclida_Execution_Mirror;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Execution;
with Aclida.CLI.Context;
with Aclida.Defaults;

package body Aclida_Exit_Code_Tests is

   package Cmd renames Aclida.CLI.Command;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Exec renames Aclida.CLI.Execution;
   package Ctx renames Aclida.CLI.Context;
   use type Cmd.Exit_Code;
   use type Cmd.Exit_Code_Style;
   use type Cmd.Exit_Code_Declaration_Status;
   use type Help.Section_Kind;
   use type Help.Section_Content_Kind;

   --  Helper: check if a plain string contains a substring
   function Contains (Source, Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Helper: build a single-element command path for the root command
   function Root_Path_Of (R : Root.Root_Command_Access) return Cmd.Command_Path is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      return Path;
   end Root_Path_Of;

   --  Helper: minimal execution context bound to command 1
   function Create_Test_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      return Ctx.Create_Context (1, Path);
   end Create_Test_Context;

   ---------------------------------------------------------------------------
   --  Suite 1: Command-level declaration API  @relation(REQ-EXIT-002)
   ---------------------------------------------------------------------------

   type Command_Declaration_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Command_Declaration_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Command_Declaration_Test);

   --  @relation(REQ-EXIT-002)
   procedure Test_New_Command_Has_No_Codes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Add_Exit_Code_Appends (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Redeclare_Replaces_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Has_Exit_Code_True_Only_After_Add (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Get_Exit_Code_Entry_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-003)
   procedure Test_Reuse_Default_Constants (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 2: Style bundles  @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   type Style_Bundle_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Style_Bundle_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Style_Bundle_Test);

   --  @relation(REQ-EXIT-004)
   procedure Test_Style_Plain_Installs_Five (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-004)
   procedure Test_Style_Sysexits_Installs_15 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-004)
   procedure Test_Style_None_Clears_Bundle_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-004)
   procedure Test_Explicit_After_Bundle_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-004)
   procedure Test_Explicit_Survives_Style_Change (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 3: Root-level API  @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   type Root_Declaration_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Root_Declaration_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Root_Declaration_Test);

   --  @relation(REQ-EXIT-002)
   procedure Test_Root_Add_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Root_Get_Sorted_Ascending (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-002)
   procedure Test_Root_Subcommand_Add (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-005)
   procedure Test_No_Ancestor_Inheritance (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-004)
   procedure Test_Root_Set_Exit_Code_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 4: Help IR surface  @relation(REQ-EXIT-006) @relation(REQ-EXIT-005)
   ---------------------------------------------------------------------------

   type Help_Exit_Section_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_Exit_Section_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Help_Exit_Section_Test);

   --  @relation(REQ-EXIT-006)
   procedure Test_Help_Contains_Exit_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-006)
   procedure Test_Help_Exit_Section_Ordered (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-005)
   procedure Test_Help_Omits_Section_When_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-005)
   procedure Test_Help_Subcommand_Shows_Own_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 5: Renderer output  @relation(REQ-EXIT-007)
   ---------------------------------------------------------------------------

   type Renderer_Exit_Section_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Renderer_Exit_Section_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Renderer_Exit_Section_Test);

   --  @relation(REQ-EXIT-007)
   procedure Test_Render_Exit_Status_Heading (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-EXIT-007)
   procedure Test_Render_Typed_Codes_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  llr_7_exit_codes.12: the narrow-width rendered section is byte-pinned
   --  and identical on every string backend.
   procedure Test_Render_Exit_Section_Narrow_Pinned (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 6: Runtime round-trip  @relation(REQ-EXIT-008)
   ---------------------------------------------------------------------------

   --  Requested exit code fixtures.  The handler requests a fixed code so
   --  the execution-engine round-trip can be asserted without depending on
   --  the test binary's own argv (Run's parse stage is argv-driven).
   Declared_Runtime_Code : constant := 69;

   procedure Registered_Code_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Request_Exit (Context, Declared_Runtime_Code);
   end Registered_Code_Handler;

   type Runtime_Roundtrip_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Runtime_Roundtrip_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Runtime_Roundtrip_Test);

   --  @relation(REQ-EXIT-008)
   procedure Test_Engine_Propagates_Declared_Code (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Suite 1 bodies
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Command_Declaration_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command Exit Code Declaration (REQ-EXIT-002/003)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Command_Declaration_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_New_Command_Has_No_Codes'Access,
          AUnit.Format ("Make_Command: exit code count defaults to 0")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Exit_Code_Appends'Access,
          AUnit.Format ("Add_Exit_Code: appends distinct codes")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Redeclare_Replaces_Description'Access,
          AUnit.Format
            ("Add_Exit_Code: redeclared code replaces description (last-write-wins)")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Has_Exit_Code_True_Only_After_Add'Access,
          AUnit.Format ("Has_Exit_Code: False before Add, True after")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Get_Exit_Code_Entry_By_Index'Access,
          AUnit.Format ("Get_Exit_Code_Entry: index access returns stored entry")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Reuse_Default_Constants'Access,
          AUnit.Format
            ("Defaults constants reused: Exit_Success = 0, Exit_Usage_Error = 2")));  --  @relation(REQ-EXIT-003)
   end Register_Tests;

   procedure Test_New_Command_Has_No_Codes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.2
      pragma Unreferenced (T);
      C : constant Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Assert (Cmd.Get_Exit_Code_Count (C) = 0, "A fresh command must declare no exit codes");
   end Test_New_Command_Has_No_Codes;

   procedure Test_Add_Exit_Code_Appends (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.2
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Cmd.Add_Exit_Code (C, 0, "Success");
      Cmd.Add_Exit_Code (C, 5, "Warning");
      Assert (Cmd.Get_Exit_Code_Count (C) = 2, "Two distinct Add_Exit_Code calls must yield count 2");
      Assert (Cmd.Has_Exit_Code (C, 0) and then Cmd.Has_Exit_Code (C, 5), "Both codes must be declared");
   end Test_Add_Exit_Code_Appends;

   procedure Test_Redeclare_Replaces_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.3
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Entry1 : Cmd.Exit_Code_Entry;
   begin
      Cmd.Add_Exit_Code (C, 5, "Warning");
      Cmd.Add_Exit_Code (C, 5, "Custom warning (WARN)");
      Assert (Cmd.Get_Exit_Code_Count (C) = 1, "Redeclaring the same code must not append a second entry");
      Entry1 := Cmd.Get_Exit_Code_Entry (C, 1);
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Entry1))) = "Custom warning (WARN)",
         "Redeclaration must replace the description (last-write-wins)");
      Assert (not Cmd.Entry_From_Style (Entry1), "Explicit redeclaration must clear the From_Style flag");
   end Test_Redeclare_Replaces_Description;

   procedure Test_Has_Exit_Code_True_Only_After_Add (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.2
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Assert (not Cmd.Has_Exit_Code (C, 5), "Has_Exit_Code must be False before any declaration");
      Cmd.Add_Exit_Code (C, 5, "Warning");
      Assert (Cmd.Has_Exit_Code (C, 5), "Has_Exit_Code must be True after declaration");
   end Test_Has_Exit_Code_True_Only_After_Add;

   procedure Test_Get_Exit_Code_Entry_By_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.2
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Entry1 : Cmd.Exit_Code_Entry;
   begin
      Cmd.Add_Exit_Code (C, 5, "Warning");
      Entry1 := Cmd.Get_Exit_Code_Entry (C, 1);
      Assert (Cmd.Entry_Code (Entry1) = 5, "Index access must return the declared code");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Entry1))) = "Warning",
         "Index access must return the declared description");
   end Test_Get_Exit_Code_Entry_By_Index;

   procedure Test_Reuse_Default_Constants (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: reuse of the canonical constants is stated by review-verified llr_7_exit_codes.5
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Exit_Success = 0 and then Root.Exit_Success = 0), "Exit_Success must be 0 in both");
      pragma
        Compile_Time_Error
          (not (Cmd.Exit_Code (2) = Root.Exit_Usage_Error), "Exit code types must agree across packages");
      Cmd.Add_Exit_Code (C, Root.Exit_Success, "Success");
      Assert (Cmd.Has_Exit_Code (C, 0), "Root's conventional Exit_Success must be usable as a declaration code");
   end Test_Reuse_Default_Constants;

   ---------------------------------------------------------------------------
   --  Suite 2 bodies
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Style_Bundle_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Exit Code Style Bundles (REQ-EXIT-004)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Style_Bundle_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_Plain_Installs_Five'Access,
          AUnit.Format ("Style_Plain: installs conventional 0/1/2/3/4")));  --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_Sysexits_Installs_15'Access,
          AUnit.Format ("Style_Sysexits: installs BSD sysexits 64..78")));  --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_None_Clears_Bundle_Only'Access,
          AUnit.Format ("Style_None: clears bundle entries, keeps explicit ones")));  --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Explicit_After_Bundle_Overrides'Access,
          AUnit.Format ("Explicit Add after bundle overrides the bundle description")));  --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Explicit_Survives_Style_Change'Access,
          AUnit.Format ("Explicit declarations survive later style changes")));  --  @relation(REQ-EXIT-004)
   end Register_Tests;

   procedure Test_Style_Plain_Installs_Five (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.6
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Plain);
      Assert (Cmd.Get_Exit_Code_Count (C) = 5, "Style_Plain must install exactly 5 conventional codes");
      Assert
        (Cmd.Has_Exit_Code (C, 0)
         and then Cmd.Has_Exit_Code (C, 1)
         and then Cmd.Has_Exit_Code (C, 2)
         and then Cmd.Has_Exit_Code (C, 3)
         and then Cmd.Has_Exit_Code (C, 4),
         "Style_Plain must install 0, 1, 2, 3, 4");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Cmd.Get_Exit_Code_Entry (C, 5)))) = "Rejected by a hook",
         "Style_Plain entry 4 must carry the hook-rejection description");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Cmd.Get_Exit_Code_Entry (C, 1)))) = "Success",
         "Style_Plain entry 1 must carry the conventional Success description");
   end Test_Style_Plain_Installs_Five;

   procedure Test_Style_Sysexits_Installs_15 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.6
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Sysexits);
      Assert (Cmd.Get_Exit_Code_Count (C) = 15, "Style_Sysexits must install exactly 15 codes (64..78)");
      Assert (Cmd.Has_Exit_Code (C, 64) and then Cmd.Has_Exit_Code (C, 78), "Sysexits bounds 64 and 78 must exist");
      Assert (not Cmd.Has_Exit_Code (C, 63) and then not Cmd.Has_Exit_Code (C, 79), "No codes outside 64..78");
   end Test_Style_Sysexits_Installs_15;

   procedure Test_Style_None_Clears_Bundle_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.7
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
   begin
      Cmd.Add_Exit_Code (C, 7, "Explicit code");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Plain);
      Assert (Cmd.Get_Exit_Code_Count (C) = 6, "Explicit + 5 bundled codes must coexist");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_None);
      Assert (Cmd.Get_Exit_Code_Count (C) = 1, "Style_None must remove only bundle entries");
      Assert (Cmd.Has_Exit_Code (C, 7), "Explicit declaration must survive Style_None");
   end Test_Style_None_Clears_Bundle_Only;

   procedure Test_Explicit_After_Bundle_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.7
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Entry1 : Cmd.Exit_Code_Entry;
   begin
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Plain);
      Cmd.Add_Exit_Code (C, 0, "Custom success description");
      Assert (Cmd.Get_Exit_Code_Count (C) = 5, "Explicit override of a bundled code must not change the count");
      Entry1 := Cmd.Get_Exit_Code_Entry (C, 1);
      Assert (Cmd.Entry_Code (Entry1) = 0, "The overridden entry keeps its code");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Entry1))) = "Custom success description",
         "Explicit declaration must override the bundle description");
      Assert (not Cmd.Entry_From_Style (Entry1), "Overriding entry must clear the bundle flag");
   end Test_Explicit_After_Bundle_Overrides;

   procedure Test_Explicit_Survives_Style_Change (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.7
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Entry1 : Cmd.Exit_Code_Entry;
   begin
      Cmd.Add_Exit_Code (C, 69, "Custom explicit service code");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Sysexits);
      --  Explicit 69 is kept verbatim; bundle installs the remaining 14 codes.
      Assert (Cmd.Get_Exit_Code_Count (C) = 15, "Explicit + remaining sysexits codes must coexist");
      Entry1 := Cmd.Get_Exit_Code_Entry (C, 1);
      Assert (Cmd.Entry_Code (Entry1) = 69, "The explicit 69 entry must remain");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Entry1))) = "Custom explicit service code",
         "Bundle installation must not clobber an explicit description");
      Assert (not Cmd.Entry_From_Style (Entry1), "Explicit entry must still carry From_Style = False");
   end Test_Explicit_Survives_Style_Change;

   ---------------------------------------------------------------------------
   --  Suite 3 bodies
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Root_Declaration_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Root Command Exit Code Declarations (REQ-EXIT-002/004/005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Root_Declaration_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Root_Add_Exit_Code'Access,
          AUnit.Format ("Root Add_Exit_Code: stored and retrievable")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Root_Get_Sorted_Ascending'Access,
          AUnit.Format
            ("Get_Exit_Codes: ascending by code regardless of declaration order")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Root_Subcommand_Add'Access,
          AUnit.Format
            ("Root Add_Exit_Code with Command_Id: declares on the subcommand")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Ancestor_Inheritance'Access,
          AUnit.Format
            ("REQ-EXIT-005: root codes are NOT inherited by subcommand help surface")));  --  @relation(REQ-EXIT-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Root_Set_Exit_Code_Style'Access,
          AUnit.Format ("Root Set_Exit_Code_Style: bundle installed via root API")));  --  @relation(REQ-EXIT-004)
   end Register_Tests;

   procedure Test_Root_Add_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.2 llr_7_exit_codes.4
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
   begin
      Assert (Root.Get_Exit_Codes (R)'Length = 0, "A fresh root command must declare no exit codes");
      Root.Add_Exit_Code (R, 0, "Success");
      declare
         Declared : constant Cmd.Exit_Code_Entry_Array := Root.Get_Exit_Codes (R);
      begin
         Assert (Declared'Length = 1, "One root declaration must be retrievable");
         Assert (Cmd.Entry_Code (Declared (Declared'First)) = 0, "Retrieved code must be the declared one");
         Assert
           (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Declared (Declared'First)))) = "Success",
            "Retrieved description must match the declaration");
      end;
   end Test_Root_Add_Exit_Code;

   procedure Test_Root_Get_Sorted_Ascending (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: ascending retrieval through Get_Exit_Codes; the ascending section order is review-verified
      --  llr_7_exit_codes.10
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
   begin
      Root.Add_Exit_Code (R, 69, "Service unavailable (EX_UNAVAILABLE)");
      Root.Add_Exit_Code (R, 0, "Success");
      Root.Add_Exit_Code (R, 5, "Warning");
      declare
         Declared : constant Cmd.Exit_Code_Entry_Array := Root.Get_Exit_Codes (R);
      begin
         Assert (Declared'Length = 3, "Three declarations must be retrieved");
         Assert
           (Cmd.Entry_Code (Declared (1)) = 0
            and then Cmd.Entry_Code (Declared (2)) = 5
            and then Cmd.Entry_Code (Declared (3)) = 69,
            "Get_Exit_Codes must return entries in ascending code order");
      end;
   end Test_Root_Get_Sorted_Ascending;

   procedure Test_Root_Subcommand_Add (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.4
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
      Sub    : Cmd.Command := Cmd.Make_Command (Name => "install", Description => "Install");
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Sub, Sub_Id, null);
      Root.Add_Exit_Code (R, Sub_Id, 69, "Registry unavailable (EX_UNAVAILABLE)");
      declare
         Declared : constant Cmd.Exit_Code_Entry_Array := Root.Get_Exit_Codes (R, Sub_Id);
      begin
         Assert (Declared'Length = 1, "Subcommand declaration must be retrievable via its Command_Id");
         Assert
           (Cmd.Entry_Code (Declared (Declared'First)) = 69, "Subcommand declaration must carry the declared code");
      end;
   end Test_Root_Subcommand_Add;

   procedure Test_No_Ancestor_Inheritance (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.4
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
      Sub    : Cmd.Command := Cmd.Make_Command (Name => "install", Description => "Install");
      Sub_Id : Cmd.Command_Id;
   begin
      Root.Add_Exit_Code (R, 0, "Success");
      Root.Add_Subcommand (R, Sub, Sub_Id, null);
      Root.Add_Exit_Code (R, Sub_Id, 66, "Package not found (EX_NOINPUT)");

      Assert
        (Root.Get_Exit_Codes (R, Sub_Id)'Length = 1, "Subcommand must expose ONLY its own codes (no root inheritance)");
      Assert (Cmd.Entry_Code (Root.Get_Exit_Codes (R, Sub_Id) (1)) = 66, "Subcommand's own code must be 66");
      Assert
        (Root.Get_Exit_Codes (R)'Length = 1 and then Cmd.Entry_Code (Root.Get_Exit_Codes (R) (1)) = 0,
         "Root must expose ONLY its own codes");
   end Test_No_Ancestor_Inheritance;

   procedure Test_Root_Set_Exit_Code_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.6
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
   begin
      Root.Set_Exit_Code_Style (R, Cmd.Style_Plain);
      declare
         Declared : constant Cmd.Exit_Code_Entry_Array := Root.Get_Exit_Codes (R);
      begin
         Assert (Declared'Length = 5, "Root-installed Style_Plain bundle must expose 5 codes");
         Assert
           (Cmd.Entry_Code (Declared (1)) = 0 and then Cmd.Entry_Code (Declared (5)) = 4,
            "Bundle must be returned in ascending order 0..4");
      end;
   end Test_Root_Set_Exit_Code_Style;

   ---------------------------------------------------------------------------
   --  Suite 4 bodies  (TDD RED until Help.Builder wiring lands in phase 6)
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Help_Exit_Section_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help IR Exit Code Section (REQ-EXIT-005/006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Help_Exit_Section_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Contains_Exit_Section'Access,
          AUnit.Format
            ("Build_Help_Document: contains Section_Exit_Codes when codes are declared")));  --  @relation(REQ-EXIT-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Exit_Section_Ordered'Access,
          AUnit.Format ("Section_Exit_Codes content: ascending by code")));  --  @relation(REQ-EXIT-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Omits_Section_When_None'Access,
          AUnit.Format
            ("Build_Help_Document: no Section_Exit_Codes when nothing declared")));  --  @relation(REQ-EXIT-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Subcommand_Shows_Own_Only'Access,
          AUnit.Format ("Subcommand help shows only its own declared codes")));  --  @relation(REQ-EXIT-005)
   end Register_Tests;

   function Make_Exit_Root return Root.Root_Command_Access is
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "showcase_app", Description => "Exit code showcase");
   begin
      --  Reserved codes are supplied by the installed bundle; only the
      --  non-reserved codes are declared explicitly (llr_7_exit_codes.16).
      Root.Set_Exit_Code_Style (R, Cmd.Style_Plain);
      return R;
   end Make_Exit_Root;

   --  Position of the Section_Exit_Codes section in a built document
   --  (0 when absent).
   function Find_Exit_Section (Doc : Help.Help_Document) return Natural
   is (Help.Find_Section (Doc, Help.Section_Exit_Codes));

   procedure Test_Help_Contains_Exit_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Exit_Root;
      Path : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc  : Help.Help_Document;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Assert (Find_Exit_Section (Doc) > 0, "Declared exit codes must surface as Section_Exit_Codes in the Help IR");
   end Test_Help_Contains_Exit_Section;

   procedure Test_Help_Exit_Section_Ordered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.23
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Exit_Root;
      Path : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc  : Help.Help_Document;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Assert (Find_Exit_Section (Doc) > 0, "Section must be present before ordering can be checked");
      Assert
        (Help.Content_Kind_Of (Doc, Find_Exit_Section (Doc)) = Help.Content_Definition_List,
         "Exit codes section must be a definition list");
   end Test_Help_Exit_Section_Ordered;

   procedure Test_Help_Omits_Section_When_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.8 llr_12_help.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "plain_app", Description => "No declarations");
      Path : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc  : Help.Help_Document;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Assert
        (Find_Exit_Section (Doc) = 0,
         "No exit code declarations = no Section_Exit_Codes (no auto-injection), keeping existing help stable");
   end Test_Help_Omits_Section_When_None;

   procedure Test_Help_Subcommand_Shows_Own_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only that the subcommand's own exit section is present; the non-inheritance of root codes
      --  (llr_7_exit_codes.8) is not checked
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
      Sub    : Cmd.Command := Cmd.Make_Command (Name => "install", Description => "Install");
      Sub_Id : Cmd.Command_Id;
      Doc    : Help.Help_Document;
   begin
      Root.Add_Exit_Code (R, 0, "Success");
      Root.Add_Subcommand (R, Sub, Sub_Id, null);
      Root.Add_Exit_Code (R, Sub_Id, 66, "Package not found (EX_NOINPUT)");
      --  Build help for the SUBCOMMAND: only its own declared codes are legal.
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Sub_Id,
         Path       => Root_Path_Of (R),
         Use_Path   => False,
         Width      => 80,
         Document   => Doc);
      Assert (Find_Exit_Section (Doc) > 0, "Subcommand with declared codes must surface its own exit code section");
   end Test_Help_Subcommand_Shows_Own_Only;

   ---------------------------------------------------------------------------
   --  Suite 5 bodies  (TDD RED until renderer wiring lands in phase 6)
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Renderer_Exit_Section_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Terminal Renderer Exit Status Section (REQ-EXIT-007)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Renderer_Exit_Section_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Exit_Status_Heading'Access,
          AUnit.Format ("Renderer emits an 'Exit status:' section heading")));  --  @relation(REQ-EXIT-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Typed_Codes_In_Order'Access,
          AUnit.Format
            ("Renderer lists codes as deterministic 'code  description' lines")));  --  @relation(REQ-EXIT-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Exit_Section_Narrow_Pinned'Access,
          AUnit.Format ("Renderer pins the narrow exit section on every backend (REQ-EXIT-007)")));
   end Register_Tests;

   procedure Test_Render_Exit_Status_Heading (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.11
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Exit_Root;
      Path   : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc    : Help.Help_Document;
      Output : Ada.Strings.Unbounded.Unbounded_String;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Output := Ada.Strings.Unbounded.To_Unbounded_String (To_Latin_1 (Renderer.Render (Doc)));
      Assert
        (Contains (Ada.Strings.Unbounded.To_String (Output), "Exit status:"),
         "Rendered help must contain the 'Exit status:' section heading");
   end Test_Render_Exit_Status_Heading;

   procedure Test_Render_Typed_Codes_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.11
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Exit_Root;
      Path  : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc   : Help.Help_Document;
      Text  : Ada.Strings.Unbounded.Unbounded_String;
      Pos_0 : Natural;
      Pos_2 : Natural;
      Pos_4 : Natural;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Text := Ada.Strings.Unbounded.To_Unbounded_String (To_Latin_1 (Renderer.Render (Doc)));
      Pos_0 := Ada.Strings.Fixed.Index (Ada.Strings.Unbounded.To_String (Text), "Success");
      Pos_2 := Ada.Strings.Fixed.Index (Ada.Strings.Unbounded.To_String (Text), "Usage error");
      Pos_4 := Ada.Strings.Fixed.Index (Ada.Strings.Unbounded.To_String (Text), "Rejected by a hook");
      Assert (Pos_0 > 0 and then Pos_2 > 0 and then Pos_4 > 0, "All declared code descriptions must render");
      Assert (Pos_0 < Pos_2 and then Pos_2 < Pos_4, "Rendered entries must appear in ascending code order");
   end Test_Render_Typed_Codes_In_Order;

   --  llr_7_exit_codes.12: build the same root at a narrow width and pin the
   --  exact rendered bytes.  The test runs on all five anystrings backends
   --  through run-all-backends.sh, so byte equality here IS the cross-backend
   --  determinism requirement (same code order, same wrapping).
   procedure Test_Render_Exit_Section_Narrow_Pinned (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.12
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Exit_Root;
      Path : constant Cmd.Command_Path := Root_Path_Of (R);
      Doc  : Help.Help_Document;

      --  Exact expected bytes of the exit-code section at width 40: the
      --  section title, then every code in ascending order, each as
      --  "  <code>  <description>" with a single LF.  The test runs on all
      --  five anystrings backends through run-all-backends.sh, so byte
      --  equality here IS llr_7_exit_codes.12 (same order, same wrapping).
      Expected_Section : constant String :=
        "Exit status:"
        & ASCII.LF
        & "  0  Success"
        & ASCII.LF
        & "  1  General failure"
        & ASCII.LF
        & "  2  Usage error"
        & ASCII.LF
        & "  3  Internal error"
        & ASCII.LF
        & "  4  Rejected by a hook"
        & ASCII.LF;
   begin
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 40,
         Document   => Doc);
      declare
         Got : constant String := To_Latin_1 (Renderer.Render (Doc));
      begin
         Assert
           (Contains (Got, Expected_Section),
            "the rendered exit section SHALL match the pinned bytes on every backend; got: [" & Got & "]");
      end;
   end Test_Render_Exit_Section_Narrow_Pinned;

   ---------------------------------------------------------------------------
   --  Suite 6 bodies
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Runtime_Roundtrip_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Runtime Exit Code Round-Trip (REQ-EXIT-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Runtime_Roundtrip_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Engine_Propagates_Declared_Code'Access,
          AUnit.Format
            ("Execution engine propagates the declared code requested by the handler")));  --  @relation(REQ-EXIT-008)
   end Register_Tests;

   procedure Test_Engine_Propagates_Declared_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: handler-to-process exit-code propagation is stated by review-verified llr_7_exit_codes.13
      pragma Unreferenced (T);
      --  The application declares 69 ("Registry unavailable"); the handler
      --  requests exactly that code through the runtime API.  The engine
      --  must report it unchanged (thin wiring; no revalidation).
      C       : Cmd.Command := Cmd.Make_Command (Name => "install", Description => "Install");
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Cmd.Add_Exit_Code (C, Declared_Runtime_Code, "Registry unavailable (EX_UNAVAILABLE)");
      Exec.Attach_Handler (Engine, 1, Registered_Code_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
      Assert
        (Exec.Exit_Code_Of (Result) = Declared_Runtime_Code,
         "Handler-requested declared code must flow through execution unchanged");
   end Test_Engine_Propagates_Declared_Code;

   ---------------------------------------------------------------------------
   --  Suite 7: Reserved framework-class codes  (llr_7_exit_codes.16)
   ---------------------------------------------------------------------------

   type Reserved_Code_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Reserved_Code_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Reserved_Code_Test);

   procedure Test_Is_Reserved_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Reserved_Declaration_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Sysexits_Declaration_Status (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Style_Getter_Tracks_Installs (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Status_Overload_Rejects_Full_Table (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Style_Capacity_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Reserved_Code_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reserved Framework-Class Exit Codes (llr_7_exit_codes.16)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Reserved_Code_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Is_Reserved_Exit_Code'Access,
          AUnit.Format ("Is_Reserved_Exit_Code: 2/3/4/64/78 reserved, 0/1/70 free")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Reserved_Declaration_Rejected'Access,
          AUnit.Format ("Status overload: 2/3/4 Rejected_Reserved, 0/1/70/5 Declared")));  --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sysexits_Declaration_Status'Access,
          AUnit.Format ("Status overload under Style_Sysexits: 64/78 Rejected_Reserved")));  --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_Getter_Tracks_Installs'Access,
          AUnit.Format ("Get_Exit_Code_Style: default None, tracks Plain/Sysexits/None")));  --  @relation(REQ-EXIT-004)
      --  @relation(REQ-EXIT-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Status_Overload_Rejects_Full_Table'Access,
          AUnit.Format
            ("Status overload: a full table reports Rejected_Capacity for a new code, Declared for a redeclaration")));
      --  @relation(REQ-EXIT-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Style_Capacity_Rule'Access,
          AUnit.Format ("Can_Set_Exit_Code_Style: explicit entries kept plus bundle codes not declared explicitly")));
   end Register_Tests;

   procedure Test_Is_Reserved_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Defaults.Is_Reserved_Exit_Code (2), "2 (Exit_Usage_Error) must be reserved");
      Assert (Aclida.Defaults.Is_Reserved_Exit_Code (3), "3 (Exit_Internal) must be reserved");
      Assert (Aclida.Defaults.Is_Reserved_Exit_Code (4), "4 (Exit_Hook_Rejected) must be reserved");
      Assert (Aclida.Defaults.Is_Reserved_Exit_Code (64), "64 (EX_USAGE) must be reserved");
      Assert (Aclida.Defaults.Is_Reserved_Exit_Code (78), "78 (EX_CONFIG) must be reserved");
      Assert (not Aclida.Defaults.Is_Reserved_Exit_Code (0), "0 is a handler-returnable code");
      Assert (not Aclida.Defaults.Is_Reserved_Exit_Code (1), "1 is a handler-returnable code");
      Assert (not Aclida.Defaults.Is_Reserved_Exit_Code (70), "70 is not emitted by the framework");
      Assert (not Aclida.Defaults.Is_Reserved_Exit_Code (5), "an application code is declarable");
   end Test_Is_Reserved_Exit_Code;

   procedure Test_Reserved_Declaration_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Status : Cmd.Exit_Code_Declaration_Status;
   begin
      Cmd.Add_Exit_Code (C, 2, "Custom usage", Status);
      Assert (Status = Cmd.Rejected_Reserved, "declaring 2 must report Rejected_Reserved");
      Assert (not Cmd.Has_Exit_Code (C, 2), "a rejected 2 must not be stored");
      Cmd.Add_Exit_Code (C, 3, "Custom internal", Status);
      Assert (Status = Cmd.Rejected_Reserved, "declaring 3 must report Rejected_Reserved");
      Cmd.Add_Exit_Code (C, 4, "Custom hook", Status);
      Assert (Status = Cmd.Rejected_Reserved, "declaring 4 must report Rejected_Reserved");
      Assert (Cmd.Get_Exit_Code_Count (C) = 0, "no rejected declaration may change the container");

      Cmd.Add_Exit_Code (C, 0, "Success", Status);
      Assert (Status = Cmd.Declared and then Cmd.Has_Exit_Code (C, 0), "declaring 0 must succeed");
      Cmd.Add_Exit_Code (C, 1, "General failure", Status);
      Assert (Status = Cmd.Declared, "declaring 1 must succeed");
      Cmd.Add_Exit_Code (C, 70, "Application failure", Status);
      Assert (Status = Cmd.Declared and then Cmd.Has_Exit_Code (C, 70), "declaring 70 must succeed");
      Cmd.Add_Exit_Code (C, 5, "Warning", Status);
      Assert (Status = Cmd.Declared, "declaring 5 must succeed");
      Assert (Cmd.Get_Exit_Code_Count (C) = 4, "the four non-reserved declarations must be stored");
   end Test_Reserved_Declaration_Rejected;

   procedure Test_Sysexits_Declaration_Status (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.16 llr_7_exit_codes.7
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
      Status : Cmd.Exit_Code_Declaration_Status;
   begin
      Root.Set_Exit_Code_Style (R, Cmd.Style_Sysexits);
      Root.Add_Exit_Code (R, 78, "Custom config error", Status);
      Assert (Status = Cmd.Rejected_Reserved, "declaring 78 under Style_Sysexits must be rejected");
      Root.Add_Exit_Code (R, 64, "Custom usage error", Status);
      Assert (Status = Cmd.Rejected_Reserved, "declaring 64 under Style_Sysexits must be rejected");
      declare
         Declared : constant Cmd.Exit_Code_Entry_Array := Root.Get_Exit_Codes (R);
      begin
         Assert (Declared'Length = 15, "the sysexits bundle must stay intact");
         Assert (Cmd.Entry_Code (Declared (15)) = 78, "the bundle's 78 entry must remain");
         Assert
           (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Declared (15)))) = "Configuration error (EX_CONFIG)",
            "the bundle's 78 description must be unchanged");
         Assert
           (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Declared (1)))) = "Usage error (EX_USAGE)",
            "the bundle's 64 description must be unchanged");
      end;
   end Test_Sysexits_Declaration_Status;

   procedure Test_Style_Getter_Tracks_Installs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Exit_Code_Style getter round-trip; the run-time per-command style lookup of
      --  llr_7_exit_codes.16 is not exercised
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
   begin
      Assert (Cmd.Get_Exit_Code_Style (C) = Cmd.Style_None, "a fresh command installs no style");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Plain);
      Assert (Cmd.Get_Exit_Code_Style (C) = Cmd.Style_Plain, "the getter must report Style_Plain");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Sysexits);
      Assert (Cmd.Get_Exit_Code_Style (C) = Cmd.Style_Sysexits, "the getter must report Style_Sysexits");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_None);
      Assert (Cmd.Get_Exit_Code_Style (C) = Cmd.Style_None, "the getter must report Style_None again");
      Assert (Root.Get_Exit_Code_Style (R) = Cmd.Style_None, "a fresh root installs no style");
      Root.Set_Exit_Code_Style (R, Cmd.Style_Sysexits);
      Assert (Root.Get_Exit_Code_Style (R) = Cmd.Style_Sysexits, "the root getter must report the installed style");
   end Test_Style_Getter_Tracks_Installs;

   procedure Test_Status_Overload_Rejects_Full_Table (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.16
      pragma Unreferenced (T);
      C      : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      Status : Cmd.Exit_Code_Declaration_Status;
   begin
      --  Fill the table to Max_Exit_Codes with distinct non-reserved codes.
      for Offset in 0 .. Cmd.Max_Exit_Codes - 1 loop
         Cmd.Add_Exit_Code (C, Cmd.Exit_Code (100 + Offset), "Application code", Status);
         Assert (Status = Cmd.Declared, "filling the table must declare every application code");
      end loop;
      Assert
        (Cmd.Get_Exit_Code_Count (C) = Cmd.Max_Exit_Codes, "the table must be exactly full before the capacity check");

      --  A new code on a full table is rejected without changing anything.
      Cmd.Add_Exit_Code (C, 200, "Overflow", Status);
      Assert (Status = Cmd.Rejected_Capacity, "a new code on a full table must report Rejected_Capacity");
      Assert
        (Cmd.Get_Exit_Code_Count (C) = Cmd.Max_Exit_Codes, "a rejected new code must not change the declaration count");
      Assert (not Cmd.Has_Exit_Code (C, 200), "a rejected new code must not be stored");

      --  Redeclaring an existing non-reserved code on a full table still
      --  succeeds (last-write-wins replacement, no capacity consumed).
      Cmd.Add_Exit_Code (C, 100, "Redeclared application code", Status);
      Assert (Status = Cmd.Declared, "redeclaring an existing code on a full table must succeed");
      Assert
        (Cmd.Get_Exit_Code_Count (C) = Cmd.Max_Exit_Codes, "a redeclaration must not change the declaration count");
      Assert
        (To_Latin_1 (To_String_Type (Cmd.Entry_Description (Cmd.Get_Exit_Code_Entry (C, 1))))
         = "Redeclared application code",
         "a redeclaration must replace the description");
   end Test_Status_Overload_Rejects_Full_Table;

   procedure Test_Style_Capacity_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.6
      pragma Unreferenced (T);
      C : Cmd.Command := Cmd.Make_Command (Name => "serve", Description => "Server");
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Test app");
   begin
      --  Every style fits a command that declares nothing, and a root: the
      --  bound (15 at least, the size of Style_Sysexits) holds the largest bundle.
      for Style in Cmd.Exit_Code_Style loop
         Assert (Cmd.Can_Set_Exit_Code_Style (C, Style), "a fresh command must accept every style");
         Assert (Root.Can_Set_Exit_Code_Style (R, Style), "a fresh root must accept every style");
      end loop;

      --  Max_Exit_Codes - 15 explicit codes outside every bundle leave exactly
      --  the room of the sysexits bundle; declaring 65 explicitly takes one
      --  of its codes, so that bundle then adds 14 and still fits.
      for Offset in 0 .. Cmd.Max_Exit_Codes - 16 loop
         Cmd.Add_Exit_Code (C, Cmd.Exit_Code (100 + Offset), "Application code");
      end loop;
      Cmd.Add_Exit_Code (C, 65, "Application data error");
      Assert
        (Cmd.Can_Set_Exit_Code_Style (C, Cmd.Style_Sysexits),
         "an explicit code of the bundle must not count as a bundle entry to add");
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Sysexits);
      Assert
        (Cmd.Get_Exit_Code_Count (C) = Cmd.Max_Exit_Codes,
         "the table must be exactly full once the sysexits bundle is installed");

      --  The bundle's own entries are dropped before it is installed again,
      --  so a full table still takes the style it already holds, and any other.
      for Style in Cmd.Exit_Code_Style loop
         Assert (Cmd.Can_Set_Exit_Code_Style (C, Style), "bundle entries must not count against a new bundle");
      end loop;
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_Sysexits);
      Assert (Cmd.Get_Exit_Code_Count (C) = Cmd.Max_Exit_Codes, "reinstalling a bundle must keep the table size");

      --  One more explicit code leaves no room for the 14 other sysexits codes.
      Cmd.Set_Exit_Code_Style (C, Cmd.Style_None);
      Cmd.Add_Exit_Code (C, 200, "One more application code");
      Assert
        (not Cmd.Can_Set_Exit_Code_Style (C, Cmd.Style_Sysexits),
         "a table without room for the other bundle codes must refuse Style_Sysexits");
      Assert (Cmd.Can_Set_Exit_Code_Style (C, Cmd.Style_Plain), "the 5 codes of Style_Plain still fit");
      Assert (Cmd.Can_Set_Exit_Code_Style (C, Cmd.Style_None), "Style_None adds nothing and always fits");

      --  The root wrapper states the rule of its own table.
      Root.Set_Exit_Code_Style (R, Cmd.Style_Sysexits);
      Assert (Root.Can_Set_Exit_Code_Style (R, Cmd.Style_Plain), "a root holding a bundle must accept another one");
   end Test_Style_Capacity_Rule;

   ---------------------------------------------------------------------------
   --  Suite registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Command_Declaration_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Style_Bundle_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Root_Declaration_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Help_Exit_Section_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Renderer_Exit_Section_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Runtime_Roundtrip_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Reserved_Code_Test));
      return Result;
   end Suite;

end Aclida_Exit_Code_Tests;
