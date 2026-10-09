-------------------------------------------------------------------------------
--  Aclida_Help_Topic_Tests - Tests for the Help Topics feature (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(REQ-TOPIC-001) through @relation(REQ-TOPIC-009)
--  See package spec for the coverage map and the expected RED/GREEN state
--  of each suite under the phase-4 TDD plan (phase-6 bodies pending).

with Ada.Assertions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Test_Seam;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Hooks;
with Aclida.CLI.Context;
with Aclida.CLI.Completion;
with Aclida.CLI.Completion.Engine;
with Aclida.Containers.String_Vectors;
with Aclida.Defaults;

package body Aclida_Help_Topic_Tests is

   package Cmd renames Aclida.CLI.Command;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Doc_Seam renames Aclida.CLI.Help.Test_Seam;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Hks renames Aclida.CLI.Hooks;
   package Ctx renames Aclida.CLI.Context;
   package Comp renames Aclida.CLI.Completion;
   package Engine renames Aclida.CLI.Completion.Engine;
   package Str_Vec renames Aclida.Containers.String_Vectors;
   package Args renames Aclida.CLI.Arguments;

   use type Cmd.Command_Mode;
   use type Help.Section_Kind;
   use type Help.Section_Content_Kind;
   use type Root.Exit_Code;
   use type Aclida.Defaults.String_Default_Func;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  Helper: check if a plain string contains a substring
   function Contains (Source, Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Helper: return the whole line of Source that contains Pattern
   --  (empty string when no line matches).
   function Line_Containing (Source, Pattern : String) return String is
      Pos  : constant Natural := Ada.Strings.Fixed.Index (Source, Pattern);
      Back : Natural;
      Fwd  : Natural;
   begin
      if Pos = 0 then
         return "";
      end if;
      Back := Pos;
      Fwd := Pos;
      while Back > Source'First and then Source (Back - 1) /= ASCII.LF loop
         Back := Back - 1;
      end loop;
      while Fwd <= Source'Last and then Source (Fwd) /= ASCII.LF loop
         Fwd := Fwd + 1;
      end loop;
      if Fwd > Source'Last then
         return Source (Back .. Source'Last);
      end if;
      return Source (Back .. Fwd - 1);
   end Line_Containing;

   --  Helper: build a single-element command path for the root command
   function Root_Path_Of (R : Root.Root_Command_Access) return Cmd.Command_Path is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      return Path;
   end Root_Path_Of;

   --  Helper: build an argv vector from up to three user tokens
   --  (no program-name slot; trailing empty tokens are dropped).
   function Make_Argv (T1 : String; T2 : String := ""; T3 : String := "") return Str_Vec.Vector is
      V : Str_Vec.Vector := Str_Vec.Empty_Vector;
   begin
      Str_Vec.Append (V, +T1);
      if T2 /= "" then
         Str_Vec.Append (V, +T2);
      end if;
      if T3 /= "" then
         Str_Vec.Append (V, +T3);
      end if;
      return V;
   end Make_Argv;

   --  Helper: canonical topic fixture.  The long description carries unique
   --  marker text so any accidental usage/section rendering downstream is
   --  easy to detect.
   function Make_Topic return Cmd.Command is
   begin
      return
        Cmd.Make_Topic
          (Name             => +"tutorial",
           Description      => +"Guided first steps walkthrough",
           Long_Description => +"RAW-TOPIC-PAYLOAD tutorial long description. Second free-form line.");
   end Make_Topic;

   --  Helper: app with one registered topic ("tutorial").
   function Make_Topic_App return Root.Root_Command_Access is
      R     : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Topic : Cmd.Command := Make_Topic;
   begin
      Root.Add_Subcommand (R, Topic);
      return R;
   end Make_Topic_App;

   --  Helper: find the position (1-based) of a section kind in a built
   --  document; 0 when the section is absent.
   function Find_Section (Doc : Help.Help_Document; Kind : Help.Section_Kind) return Natural is
      Count : constant Natural := Natural (Help.Section_Vectors.Length (Doc_Seam.Sections (Doc).all));
   begin
      for Index in 1 .. Count loop
         if Help.Section_Vectors.Element (Doc_Seam.Sections (Doc).all, Index).Kind = Kind then
            return Index;
         end if;
      end loop;
      return 0;
   end Find_Section;

   --  Helper: build the help document for the ROOT of R at width 80.
   procedure Build_Root_Doc (R : Root.Root_Command_Access; Doc : in out Help.Help_Document) is
   begin
        Builder.Build_Help_Document
          (Root_Cmd   => R,
           Command_Id => Root.Get_Command_Id (R),
           Path       => Root_Path_Of (R),
           Use_Path   => True,
         Width      => 80,
         Document   => Doc);
   end Build_Root_Doc;

   ---------------------------------------------------------------------------
   --  Suite 1: Command unit surface  @relation(REQ-TOPIC-002) @relation(REQ-TOPIC-003)
   --
   --  Expected state: GREEN (phase-3 bodies exist).
   ---------------------------------------------------------------------------

   type Command_Topic_Surface_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Command_Topic_Surface_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Command_Topic_Surface_Test);

   --  @relation(REQ-TOPIC-002)
   procedure Test_Topic_Mode_Is_Distinct_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-002)
   procedure Test_Is_Topic_Mode_Across_Factories (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Make_Topic_Carries_Name_Texts_Mode (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Make_Topic_Default_Parameters_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Command_Topic_Surface_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command Topic Surface (REQ-TOPIC-002/003)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Command_Topic_Surface_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Topic_Mode_Is_Distinct_Literal'Access,
          AUnit.Format ("Mode_Topic is a distinct Command_Mode literal")));  --  @relation(REQ-TOPIC-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Is_Topic_Mode_Across_Factories'Access,
          AUnit.Format ("Is_Topic_Mode True for Make_Topic, False elsewhere")));  --  @relation(REQ-TOPIC-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Make_Topic_Carries_Name_Texts_Mode'Access,
          AUnit.Format ("Make_Topic postconditions: name, both descriptions, mode")));  --  @relation(REQ-TOPIC-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Make_Topic_Default_Parameters_Empty'Access,
          AUnit.Format ("Make_Topic defaults: empty short and long descriptions")));  --  @relation(REQ-TOPIC-003)
   end Register_Tests;

   procedure Test_Topic_Mode_Is_Distinct_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert
        (Cmd.Mode_Topic /= Cmd.Mode_Normal
         and then Cmd.Mode_Topic /= Cmd.Mode_Direct
         and then Cmd.Mode_Topic /= Cmd.Mode_Hybrid,
         "Mode_Topic must be a distinct Command_Mode literal");
   end Test_Topic_Mode_Is_Distinct_Literal;

   procedure Test_Is_Topic_Mode_Across_Factories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Normal : constant Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Direct : constant Cmd.Command := Cmd.Make_Direct_Command (+"ls", +"List");
      Hybrid : constant Cmd.Command := Cmd.Make_Hybrid_Command (+"git", +"VCS");
      Topic  : constant Cmd.Command := Make_Topic;
   begin
      Assert (Cmd.Is_Topic_Mode (Topic), "A topic created by Make_Topic must be a topic (Is_Topic_Mode = True)");
      Assert (not Cmd.Is_Topic_Mode (Normal), "A plain command must NOT be a topic");
      Assert (not Cmd.Is_Topic_Mode (Direct), "A direct command must NOT be a topic");
      Assert (not Cmd.Is_Topic_Mode (Hybrid), "A hybrid command must NOT be a topic");
      Assert (Cmd.Get_Mode (Topic) = Cmd.Mode_Topic, "Get_Mode(Make_Topic) must return Mode_Topic");
      Assert
        (Cmd.Get_Mode (Normal) = Cmd.Mode_Normal
         and then Cmd.Get_Mode (Direct) = Cmd.Mode_Direct
         and then Cmd.Get_Mode (Hybrid) = Cmd.Mode_Hybrid,
         "Adding Mode_Topic must not change the modes of the other factories");
   end Test_Is_Topic_Mode_Across_Factories;

   procedure Test_Make_Topic_Carries_Name_Texts_Mode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Topic : constant Cmd.Command :=
        Cmd.Make_Topic
          (Name             => +"accounts",
           Description      => +"Everything about accounts",
           Long_Description => +"First paragraph of the accounts documentation.");
   begin
      Assert (To_Latin_1 (Cmd.Get_Name (Topic)) = "accounts", "Name postcondition");
      Assert
        (To_Latin_1 (Cmd.Get_Description (Topic)) = "Everything about accounts",
         "Short (listing) description postcondition");
      Assert
        (To_Latin_1 (Cmd.Get_Long_Description (Topic)) = "First paragraph of the accounts documentation.",
         "Long (dispatch) description postcondition");
      Assert (Cmd.Is_Topic_Mode (Topic), "Mode postcondition");
   end Test_Make_Topic_Carries_Name_Texts_Mode;

   procedure Test_Make_Topic_Default_Parameters_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Topic : constant Cmd.Command := Cmd.Make_Topic (Name => +"bare");
   begin
      Assert (To_Latin_1 (Cmd.Get_Name (Topic)) = "bare", "Name-only construction keeps the name");
      Assert (String_Types.Is_Empty (Cmd.Get_Description (Topic)), "Default short description must be empty");
      Assert (String_Types.Is_Empty (Cmd.Get_Long_Description (Topic)), "Default long description must be empty");
      Assert (Cmd.Is_Topic_Mode (Topic), "Default construction is still a topic");
   end Test_Make_Topic_Default_Parameters_Empty;

   ---------------------------------------------------------------------------
   --  Suite 2: Handler attachment prevention  @relation(REQ-TOPIC-003)
   --
   --  Expected state: GREEN (phase-3 preconditions are live).
   ---------------------------------------------------------------------------

   type Handler_Prevention_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Handler_Prevention_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Handler_Prevention_Test);

   --  Minimal no-op handler for rejection tests.
   procedure No_Op_Handler (Context : in out Ctx.Execution_Context);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Add_Subcommand_With_Handler_Rejects_Topic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Add_Subcommand_Null_Handler_Accepts_Topic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Set_Handler_On_Topic_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-003)
   procedure Test_Nested_Handler_Registration_Rejects_Topic (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure No_Op_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end No_Op_Handler;

   function Name (T : Handler_Prevention_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Topic Handler Attachment Prevention (REQ-TOPIC-003)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Handler_Prevention_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Subcommand_With_Handler_Rejects_Topic'Access,
          AUnit.Format ("Add_Subcommand with non-null handler on a topic is rejected")));  --  @relation(REQ-TOPIC-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Subcommand_Null_Handler_Accepts_Topic'Access,
          AUnit.Format ("Add_Subcommand with null handler registers the topic")));  --  @relation(REQ-TOPIC-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Handler_On_Topic_Rejected'Access,
          AUnit.Format ("Set_Handler on a registered topic is rejected")));  --  @relation(REQ-TOPIC-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Nested_Handler_Registration_Rejects_Topic'Access,
          AUnit.Format ("Nested Add_Subcommand with handler on a topic is rejected")));  --  @relation(REQ-TOPIC-003)
   end Register_Tests;

   procedure Test_Add_Subcommand_With_Handler_Rejects_Topic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Topic  : Cmd.Command := Make_Topic;
      Raised : Boolean := False;
   begin
      begin
         Root.Add_Subcommand (R, Topic, No_Op_Handler'Access);
      exception
         when Ada.Assertions.Assertion_Error =>
            --  GNAT precondition failure path
            Raised := True;
         when Constraint_Error =>
            --  defensive: Contract_Error path
            Raised := True;
      end;
      Assert (Raised, "Add_Subcommand with a handler must be rejected for a declared topic");
   end Test_Add_Subcommand_With_Handler_Rejects_Topic;

   procedure Test_Add_Subcommand_Null_Handler_Accepts_Topic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Topic    : Cmd.Command := Make_Topic;
      Topic_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (R, Topic, Topic_Id, null);
      Assert (Topic_Id /= Cmd.No_Command, "A topic registers like any subcommand and gets a Command_Id");
      Assert
        (Root.Find_Subcommand (R, +"tutorial") = Cmd.Command_Id_Extended (Topic_Id),
         "The registered topic must be findable by name through the normal registry");
      Assert
        (Cmd.Is_Topic_Mode (Cmd.Get_Command (Root.Get_Registry (R), Topic_Id)),
         "The registered command keeps its Mode_Topic declaration");
   end Test_Add_Subcommand_Null_Handler_Accepts_Topic;

   procedure Test_Set_Handler_On_Topic_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Topic    : Cmd.Command := Make_Topic;
      Topic_Id : Cmd.Command_Id;
      Raised   : Boolean := False;
   begin
      Root.Add_Subcommand (R, Topic, Topic_Id, null);
      begin
         Root.Set_Handler (R, Topic_Id, No_Op_Handler'Access);
      exception
         when Ada.Assertions.Assertion_Error =>
            --  GNAT precondition failure path
            Raised := True;
         when Constraint_Error =>
            --  defensive: Contract_Error path
            Raised := True;
      end;
      Assert (Raised, "Set_Handler on a registered topic must be rejected (post-registration path)");
   end Test_Set_Handler_On_Topic_Rejected;

   procedure Test_Nested_Handler_Registration_Rejects_Topic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.3
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Group    : Cmd.Command := Cmd.Make_Command (+"docs", +"Documentation");
      Group_Id : Cmd.Command_Id;
      Topic    : Cmd.Command := Make_Topic;
      Raised   : Boolean := False;
   begin
      Root.Add_Subcommand (R, Group, Group_Id, null);
      begin
         Root.Add_Subcommand (R, Group_Id, Topic, No_Op_Handler'Access);
      exception
         when Ada.Assertions.Assertion_Error =>
            --  GNAT precondition failure path
            Raised := True;
         when Constraint_Error =>
            --  defensive: Contract_Error path
            Raised := True;
      end;
      Assert (Raised, "Nested handler-taking Add_Subcommand must be rejected for a declared topic");
   end Test_Nested_Handler_Registration_Rejects_Topic;

   ---------------------------------------------------------------------------
   --  Suite 3: Dispatch bypass via Run(Argv)  @relation(REQ-TOPIC-004) @relation(REQ-TOPIC-009)
   --
   --  Expected state: the Run(Argv) overload currently IGNORES Argv (phase-4
   --  shim delegating to the parameterless Run), so every test here behaves
   --  as against an EMPTY process argv.  Two RED tests pin the phase-6
   --  contract: Test_Handler_Less_Leaf_Command_Diagnostic (today's help +
   --  Exit_Success fallback must become the Exit_Usage_Error diagnostic) and
   --  Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks (today On_Finalize fires
   --  on the no-handler path; a topic bypass must return before ANY hook).
   --  The remaining three are regression guards that must stay green through
   --  phase 6.
   ---------------------------------------------------------------------------

   type Dispatch_Bypass_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Dispatch_Bypass_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Dispatch_Bypass_Test);

   --  Hook procedure used to prove that topic dispatch invokes no hooks.
   Hook_Invocations : Natural := 0;

   procedure Recording_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  @relation(REQ-TOPIC-004)
   procedure Test_Run_Topic_Dispatch_Exits_Success (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-004)
   procedure Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-009)
   procedure Test_Handler_Less_Leaf_Command_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-009)
   procedure Test_Bare_Group_Command_Shows_Help_Success (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-009)
   procedure Test_Topic_Triggers_No_Missing_Handler_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Recording_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Hook_Invocations := Hook_Invocations + 1;
      Result := Hks.Hook_Continue;
   end Recording_Hook;

   function Name (T : Dispatch_Bypass_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Dispatch Bypass via Run(Argv) (REQ-TOPIC-004/009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Dispatch_Bypass_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Run_Topic_Dispatch_Exits_Success'Access,
          AUnit.Format ("Run dispatches a topic and reports Exit_Success")));  --  @relation(REQ-TOPIC-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks'Access,
          AUnit.Format ("Topic dispatch invokes no hooks (pre-handler and finalize)")));  --  @relation(REQ-TOPIC-004)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Handler_Less_Leaf_Command_Diagnostic'Access,
          AUnit.Format ("REQ-TOPIC-009: handler-less leaf yields diagnostic")));  --  @relation(REQ-TOPIC-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Bare_Group_Command_Shows_Help_Success'Access,
          AUnit.Format ("REQ-TOPIC-009: bare group stays help + Exit_Success")));  --  @relation(REQ-TOPIC-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Topic_Triggers_No_Missing_Handler_Diagnostic'Access,
          AUnit.Format ("REQ-TOPIC-009: a topic never triggers that diagnostic")));  --  @relation(REQ-TOPIC-009)
   end Register_Tests;

   procedure Test_Run_Topic_Dispatch_Exits_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Code : Root.Exit_Code;
   begin
      Code := Root.Run (R, Make_Argv ("tutorial"));
      Assert
        (Code = Root.Exit_Success,
         "Dispatching a declared topic must return Exit_Success (raw long-description emission path)");
   --  REQ-TOPIC-004: the emitted text is the long description and nothing
   --  else.  In-process byte capture of Run's stdout is not portable (the
   --  sinks write to the process handles; no Dup/Dup2 exists); the byte
   --  contract is pinned in the Terminal_Topics_Rendering suite via
   --  Renderer/Generate_Help return values, and here via exit code.
   end Test_Run_Topic_Dispatch_Exits_Success;

   procedure Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Topic    : Cmd.Command := Make_Topic;
      Topic_Id : Cmd.Command_Id;
      Code     : Root.Exit_Code;
   begin
      Root.Add_Subcommand (R, Topic, Topic_Id, null);
      --  A per-command pre-handler hook on the topic itself and a global
      --  finalize hook must both stay silent: the bypass runs BEFORE any
      --  hook or middleware stage (REQ-TOPIC-004; On_Finalize conservation
      --  per tech-spec O-1).
      Root.Register_Hook (R, Hks.On_Pre_Handler, Recording_Hook'Access, Topic_Id);
      Root.Register_Global_Hook (R, Hks.On_Finalize, Recording_Hook'Access);
      Hook_Invocations := 0;
      Code := Root.Run (R, Make_Argv ("tutorial"));
      pragma Unreferenced (Code);
      Assert
        (Hook_Invocations = 0,
         "Topic dispatch must not invoke any hook (On_Pre_Handler on the topic, On_Finalize globally)");
      Hook_Invocations := 0;
   end Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks;

   procedure Test_Handler_Less_Leaf_Command_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Serve    : Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Serve_Id : Cmd.Command_Id;
      Code     : Root.Exit_Code;
   begin
      Root.Add_Subcommand (R, Serve, Serve_Id, null);
      --  A handler-less EXECUTION LEAF (Normal mode, no subcommands, no
      --  handler) is a programming error: Run must report it through the
      --  Result/error machinery with Exit_Usage_Error (tech-spec sect.4.7) --
      --  distinctly from the unknown-command error.  RED until phase 6.
      Code := Root.Run (R, Make_Argv ("serve"));
      Assert
        (Code = Root.Exit_Usage_Error,
         "A handler-less leaf Normal command must produce the missing-handler diagnostic (Exit_Usage_Error)");
   end Test_Handler_Less_Leaf_Command_Diagnostic;

   procedure Test_Bare_Group_Command_Shows_Help_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Remote    : Cmd.Command := Cmd.Make_Command (+"remote", +"Remote repositories");
      Remote_Id : Cmd.Command_Id;
      List      : Cmd.Command := Cmd.Make_Command (+"list", +"List remotes");
      List_Id   : Cmd.Command_Id;
      Code      : Root.Exit_Code;
   begin
      Root.Add_Subcommand (R, Remote, Remote_Id, null);
      Root.Add_Subcommand (R, Remote_Id, List, List_Id, null);
      --  REQ-TOPIC-009 scope note: a bare group invocation (subcommands, no
      --  handler) is NOT the forgotten-handler failure; it keeps showing
      --  help and Exit_Success.
      Code := Root.Run (R, Make_Argv ("remote"));
      Assert
        (Code = Root.Exit_Success,
         "A bare group command (has subcommands, no handler) must keep the help + Exit_Success idiom");
   end Test_Bare_Group_Command_Shows_Help_Success;

   procedure Test_Topic_Triggers_No_Missing_Handler_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Code : Root.Exit_Code;
   begin
      --  Pairing test from the REQ-TOPIC-009 comment: the SAME shape of entry
      --  declared via Make_Topic instead of Make_Command is valid -- never a
      --  diagnostic.  Topics are declared explicitly, never inferred.
      Code := Root.Run (R, Make_Argv ("tutorial"));
      Assert
        (Code = Root.Exit_Success,
         "A topic with no handler is NOT an error: no missing-handler diagnostic may fire for Mode_Topic");
   end Test_Topic_Triggers_No_Missing_Handler_Diagnostic;

   ---------------------------------------------------------------------------
   --  Suite 4: Help IR -- Section_Topics builder surface  @relation(REQ-TOPIC-005)
   --
   --  Expected state: RED until the phase-6 builder wiring lands
   --  (the "no topics" guard is already green).
   ---------------------------------------------------------------------------

   type Help_IR_Topic_Section_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_IR_Topic_Section_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Help_IR_Topic_Section_Test);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Populates_Topics_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Topics_Entries_Carry_Name_And_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Topics_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Topics_Follows_Subcommands (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Omits_Topics_Section_Without_Topics (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Builder_Excludes_Hidden_Topics (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-005)
   procedure Test_Section_Machinery_Accepts_Section_Topics (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Help_IR_Topic_Section_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Help IR Topics Section (REQ-TOPIC-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Help_IR_Topic_Section_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Populates_Topics_Section'Access,
          AUnit.Format ("Build_Help_Document: Section_Topics when a topic exists")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Topics_Entries_Carry_Name_And_Description'Access,
          AUnit.Format ("Section_Topics entries: (name, short description) list")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Topics_Registration_Order'Access,
          AUnit.Format ("Section_Topics lists topics in registration order")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Topics_Follows_Subcommands'Access,
          AUnit.Format ("Default order: Topics right after Subcommands")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Omits_Topics_Section_Without_Topics'Access,
          AUnit.Format ("Build_Help_Document: no Section_Topics when no topic exists")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builder_Excludes_Hidden_Topics'Access,
          AUnit.Format ("Hidden topics are excluded from Section_Topics")));  --  @relation(REQ-TOPIC-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Section_Machinery_Accepts_Section_Topics'Access,
          AUnit.Format ("Set_Section_Order / Hide_Section accept Section_Topics")));  --  @relation(REQ-TOPIC-005)
   end Register_Tests;

   procedure Test_Builder_Populates_Topics_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Topic_App;
      Doc : Help.Help_Document;
   begin
      Build_Root_Doc (R, Doc);
      Assert
        (Find_Section (Doc, Help.Section_Topics) > 0,
         "A registered topic must surface as Section_Topics in the Help IR");
   end Test_Builder_Populates_Topics_Section;

   procedure Test_Builder_Topics_Entries_Carry_Name_And_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Make_Topic_App;
      Doc : Help.Help_Document;
      Pos : Natural;
   begin
      Build_Root_Doc (R, Doc);
      Pos := Find_Section (Doc, Help.Section_Topics);
      Assert (Pos > 0, "Section_Topics must be present before content checks");
      declare
         Sec : constant Help.Help_Section := Help.Section_Vectors.Element (Doc_Seam.Sections (Doc).all, Pos);
      begin
         Assert
           (Sec.Content.Kind = Help.Content_Definition_List,
            "Section_Topics must be a definition list (one definition entry per topic)");
         Assert
           (Natural (Help.Definition_Vectors.Length (Sec.Content.Entries)) = 1,
            "One registered topic must yield exactly one definition entry");
         declare
            Entry1 : constant Help.Definition_Entry := Help.Definition_Vectors.Element (Sec.Content.Entries, 1);
         begin
            Assert
              (To_Latin_1 (Entry1.Left_Column) = "tutorial",
               "The topic's name must carry in the definition entry's left column");
            Assert
              (To_Latin_1 (Entry1.Right_Column) = "Guided first steps walkthrough",
               "The topic's short description must carry in the definition entry's right column");
         end;
      end;
   end Test_Builder_Topics_Entries_Carry_Name_And_Description;

   procedure Test_Builder_Topics_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Second : Cmd.Command := Cmd.Make_Topic (+"recipes", +"Task walkthroughs", +"recipes long text");
      First  : Cmd.Command := Make_Topic;
      Doc    : Help.Help_Document;
      Pos    : Natural;
   begin
      --  Registration order deliberately differs from alphabetical order.
      Root.Add_Subcommand (R, Second);
      Root.Add_Subcommand (R, First);
      Build_Root_Doc (R, Doc);
      Pos := Find_Section (Doc, Help.Section_Topics);
      Assert (Pos > 0, "Section_Topics must be present before order checking");
      declare
         Sec    : constant Help.Help_Section := Help.Section_Vectors.Element (Doc_Seam.Sections (Doc).all, Pos);
         Entry1 : Help.Definition_Entry;
         Entry2 : Help.Definition_Entry;
      begin
         Assert
           (Natural (Help.Definition_Vectors.Length (Sec.Content.Entries)) = 2,
            "Both registered topics must be listed");
         Entry1 := Help.Definition_Vectors.Element (Sec.Content.Entries, 1);
         Entry2 := Help.Definition_Vectors.Element (Sec.Content.Entries, 2);
         Assert
           (To_Latin_1 (Entry1.Left_Column) = "recipes",
            "Section_Topics must keep registration order (first registered first, not alphabetical)");
         Assert
           (To_Latin_1 (Entry2.Left_Column) = "tutorial",
            "Section_Topics must keep registration order (second registered second)");
      end;
   end Test_Builder_Topics_Registration_Order;

   procedure Test_Builder_Topics_Follows_Subcommands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Serve   : Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Topic   : Cmd.Command := Make_Topic;
      Doc     : Help.Help_Document;
      Sub_Pos : Natural;
      Top_Pos : Natural;
   begin
      Root.Add_Subcommand (R, Serve);
      Root.Add_Subcommand (R, Topic);
      Build_Root_Doc (R, Doc);
      Sub_Pos := Find_Section (Doc, Help.Section_Subcommands);
      Top_Pos := Find_Section (Doc, Help.Section_Topics);
      Assert (Sub_Pos > 0 and then Top_Pos > 0, "Both sections must be present");
      Assert
        (Top_Pos = Sub_Pos + 1,
         "Default section order must place Topics immediately after Subcommands (adjacent, but separate)");
   end Test_Builder_Topics_Follows_Subcommands;

   procedure Test_Builder_Omits_Topics_Section_Without_Topics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"plain_app", Description => +"No topics");
      Doc : Help.Help_Document;
   begin
      Build_Root_Doc (R, Doc);
      Assert
        (Find_Section (Doc, Help.Section_Topics) = 0,
         "No topics = no Section_Topics (opt-in surface: existing help outputs remain byte-identical)");
   end Test_Builder_Omits_Topics_Section_Without_Topics;

   procedure Test_Builder_Excludes_Hidden_Topics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Visible : Cmd.Command := Make_Topic;
      Secret  : Cmd.Command := Cmd.Make_Topic (+"secret", +"Hidden internals", +"secret long text");
      Doc     : Help.Help_Document;
      Pos     : Natural;
   begin
      Cmd.Set_Hidden (Secret);
      Root.Add_Subcommand (R, Visible);
      Root.Add_Subcommand (R, Secret);
      Build_Root_Doc (R, Doc);
      Pos := Find_Section (Doc, Help.Section_Topics);
      Assert (Pos > 0, "A visible topic must keep the section present");
      declare
         Sec    : constant Help.Help_Section := Help.Section_Vectors.Element (Doc_Seam.Sections (Doc).all, Pos);
         Entry1 : Help.Definition_Entry;
      begin
         Assert
           (Natural (Help.Definition_Vectors.Length (Sec.Content.Entries)) = 1,
            "Hidden topics must be excluded from Section_Topics (matching subcommand behaviour)");
         Entry1 := Help.Definition_Vectors.Element (Sec.Content.Entries, 1);
         Assert (To_Latin_1 (Entry1.Left_Column) = "tutorial", "The remaining entry must be the visible topic");
      end;
   end Test_Builder_Excludes_Hidden_Topics;

   procedure Test_Section_Machinery_Accepts_Section_Topics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.5
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Make_Topic_App;
      Order   : constant Root.Section_Order_Array :=
        [Help.Section_Usage,
         Help.Section_Header,
         Help.Section_Description,
         Help.Section_Options,
         Help.Section_Subcommands,
         Help.Section_Topics,
         Help.Section_Positional_Arguments,
         Help.Section_Inherited_Options,
         Help.Section_Environment_Variables,
         Help.Section_Examples,
         Help.Section_See_Also,
         Help.Section_Epilogue,
         Help.Section_Custom,
         Help.Section_Exit_Codes];
      Doc     : Help.Help_Document;
      Sub_Pos : Natural;
      Top_Pos : Natural;
   begin
      --  The per-section machinery must accept the new kind like any other
      --  section (REQ-TOPIC-005).
      Assert (not Root.Is_Section_Hidden (R, Help.Section_Topics), "A fresh Section_Topics must be visible");
      Root.Set_Section_Order (R, Order);
      Root.Hide_Section (R, Help.Section_Topics);
      Assert (Root.Is_Section_Hidden (R, Help.Section_Topics), "Hide_Section(Section_Topics) must hide it");
      Build_Root_Doc (R, Doc);
      Assert (Find_Section (Doc, Help.Section_Topics) = 0, "A hidden Topics section must not be built");
      Root.Show_Section (R, Help.Section_Topics);
      Assert (not Root.Is_Section_Hidden (R, Help.Section_Topics), "Show_Section(Section_Topics) must reshow it");
      Build_Root_Doc (R, Doc);
      Sub_Pos := Find_Section (Doc, Help.Section_Subcommands);
      Top_Pos := Find_Section (Doc, Help.Section_Topics);
      Assert (Sub_Pos > 0 and then Top_Pos > 0, "Both sections must be present after custom ordering");
      Assert (Top_Pos = Sub_Pos + 1, "The custom order must place Topics right after Subcommands as configured");
   end Test_Section_Machinery_Accepts_Section_Topics;

   ---------------------------------------------------------------------------
   --  Suite 5: Terminal renderer -- "Topics:" section  @relation(REQ-TOPIC-006)
   --
   --  Expected state: RED until the phase-6 renderer literals land (the
   --  no-topics guard and the defaults check are green).
   ---------------------------------------------------------------------------

   type Terminal_Topics_Rendering_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Terminal_Topics_Rendering_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Terminal_Topics_Rendering_Test);

   --  @relation(REQ-TOPIC-006)
   procedure Test_Render_Topics_Heading (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-006)
   procedure Test_Render_Topics_Listed_Separately_After_Commands (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-006)
   procedure Test_Render_No_Topics_Without_Topics (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-006) @relation(REQ-TOPIC-005)
   procedure Test_Render_Topics_No_Marker_Decoration (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-006)
   procedure Test_Topics_Title_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Terminal_Topics_Rendering_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Terminal Renderer Topics Section (REQ-TOPIC-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Terminal_Topics_Rendering_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Topics_Heading'Access,
          AUnit.Format ("Rendered help contains a 'Topics:' heading with entries")));  --  @relation(REQ-TOPIC-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Topics_Listed_Separately_After_Commands'Access,
          AUnit.Format ("Topics listed in their own section after Commands")));  --  @relation(REQ-TOPIC-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_No_Topics_Without_Topics'Access,
          AUnit.Format ("No topics = no 'Topics:' section in rendered help")));  --  @relation(REQ-TOPIC-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Topics_No_Marker_Decoration'Access,
          AUnit.Format ("Terminal rendering carries no '[topic]' marker decoration")));  --  @relation(REQ-TOPIC-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Topics_Title_Default'Access,
          AUnit.Format ("Defaults: Title_Topics_Default / Config.Title_Topics wired")));  --  @relation(REQ-TOPIC-006)
   end Register_Tests;

   procedure Test_Render_Topics_Heading (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.6
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Text : Ada.Strings.Unbounded.Unbounded_String;
   begin
      Text := Ada.Strings.Unbounded.To_Unbounded_String (To_Latin_1 (Root.Generate_Help (R)));
      Assert
        (Contains (Ada.Strings.Unbounded.To_String (Text), "Topics:"),
         "Rendered help must contain the 'Topics:' section heading when topics exist");
   end Test_Render_Topics_Heading;

   procedure Test_Render_Topics_Listed_Separately_After_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.6
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Make_Topic_App;
      Text  : constant String := To_Latin_1 (Root.Generate_Help (R));
      Pos_C : Natural;
      Pos_T : Natural;
      Pos_N : Natural;
      Pos_D : Natural;
      Line  : constant String := Line_Containing (Text, "tutorial");
   begin
      Pos_C := Ada.Strings.Fixed.Index (Text, "Commands:");
      Pos_T := Ada.Strings.Fixed.Index (Text, "Topics:");
      Pos_N := Ada.Strings.Fixed.Index (Text, "tutorial");
      Pos_D := Ada.Strings.Fixed.Index (Text, "Guided first steps walkthrough");
      Assert (Pos_T > 0, "The 'Topics:' heading must be rendered");
      Assert (Pos_C > 0, "The 'Commands:' heading must still be rendered for runnable subcommands");
      Assert (Pos_T > Pos_C, "Topics must be listed SEPARATELY from runnable subcommands: 'Topics:' after 'Commands:'");
      Assert (Pos_N > Pos_T, "The topic name must be listed under the 'Topics:' heading");
      Assert (Pos_D > Pos_T, "The topic's short description must be listed under the 'Topics:' heading");
      Assert
        (Contains (Line, "Guided first steps walkthrough"),
         "Topics must render in definition-list style: name and short description on one line");
   end Test_Render_Topics_Listed_Separately_After_Commands;

   procedure Test_Render_No_Topics_Without_Topics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.6
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"plain_app", Description => +"No topics");
      Text : constant String := To_Latin_1 (Root.Generate_Help (R));
   begin
      Assert
        (not Contains (Text, "Topics:"),
         "An app without topics must render help without any 'Topics:' section (byte-identical pre-change)");
   end Test_Render_No_Topics_Without_Topics;

   procedure Test_Render_Topics_No_Marker_Decoration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.6
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Text : constant String := To_Latin_1 (Root.Generate_Help (R));
   begin
      Assert (Contains (Text, "Topics:"), "Guard: the Topics section must be rendered before decoration checks");
      Assert (not Contains (Text, "[topic]"), "The terminal renderer must NOT add '(topic)'/'[topic]' markers");
   end Test_Render_Topics_No_Marker_Decoration;

   procedure Test_Topics_Title_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.6
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (Aclida.Defaults.Title_Topics_Default) = "Topics:",
         "Title_Topics_Default must return the 'Topics:' heading text");
      Assert
        (Aclida.Defaults.Config.Title_Topics /= null
         and then To_Latin_1 (Aclida.Defaults.Config.Title_Topics.all) = "Topics:",
         "Defaults_Configuration must expose the configurable Title_Topics default function");
   end Test_Topics_Title_Default;

   ---------------------------------------------------------------------------
   --  Suite 6: Built-in help routing  @relation(REQ-TOPIC-007)
   --
   --  Expected state: TEST_BUILT_IN_HELP_UNKNOWN_UNCHANGED is RED under the
   --  phase-4 shim only (Run(Argv) ignores Argv, so the unknown name is
   --  never actually resolved; the diagnostic path exits 0 via the empty-argv
   --  help fallback).  After the phase-6 argv re-threading it must be GREEN
   --  with the current unknown-command diagnostic (exit Exit_Failure).
   --  The other tests are green under the shim and are regression guards for
   --  phase 6.
   ---------------------------------------------------------------------------

   type Built_In_Help_Routing_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Built_In_Help_Routing_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Built_In_Help_Routing_Test);

   --  @relation(REQ-TOPIC-007)
   procedure Test_Built_In_Help_Topic_Routes_Success (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-007)
   procedure Test_Built_In_Help_Command_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-007)
   procedure Test_Built_In_Help_Unknown_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-007)
   procedure Test_Built_In_Help_Item_Does_Not_Trigger_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Built_In_Help_Routing_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Built-in Help Routing (REQ-TOPIC-007)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Built_In_Help_Routing_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Built_In_Help_Topic_Routes_Success'Access,
          AUnit.Format ("app help <topic> routes to the long description (success)")));  --  @relation(REQ-TOPIC-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Built_In_Help_Command_Unchanged'Access,
          AUnit.Format ("app help <normal-command> keeps existing behaviour (success)")));  --  @relation(REQ-TOPIC-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Built_In_Help_Unknown_Unchanged'Access,
          AUnit.Format ("app help <unknown> keeps the unknown diagnostic (failure)")));  --  @relation(REQ-TOPIC-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Built_In_Help_Item_Does_Not_Trigger_Diagnostic'Access,
          AUnit.Format ("app help <topic> raises no missing-handler diagnostic")));  --  @relation(REQ-TOPIC-007)
   end Register_Tests;

   procedure Test_Built_In_Help_Topic_Routes_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Code : Root.Exit_Code;
   begin
      Code := Root.Run (R, Make_Argv ("help", "tutorial"));
      Assert
        (Code = Root.Exit_Success,
         "app help <topic> must resolve the topic against the parent and exit successfully "
         & "(same dispatch-bypass path as direct topic invocation)");
   end Test_Built_In_Help_Topic_Routes_Success;

   procedure Test_Built_In_Help_Command_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => +"Test application");
      Install : Cmd.Command := Cmd.Make_Command (+"install", +"Install something");
      Code    : Root.Exit_Code;
   begin
      Root.Add_Subcommand (R, Install);
      Code := Root.Run (R, Make_Argv ("help", "install"));
      Assert
        (Code = Root.Exit_Success,
         "Resolving a NON-topic name via app help must continue to produce existing help output");
   end Test_Built_In_Help_Command_Unchanged;

   procedure Test_Built_In_Help_Unknown_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Code : Root.Exit_Code;
   begin
      Code := Root.Run (R, Make_Argv ("help", "bogus"));
      Assert
        (Code /= Root.Exit_Success,
         "Resolving an unknown name via app help must produce the existing unknown-command diagnostic");
      Assert
        (Code = Root.Exit_Usage_Error,
         "An unknown name via app help is a usage error, like any unknown command (ADR-0030)");
   end Test_Built_In_Help_Unknown_Unchanged;

   procedure Test_Built_In_Help_Item_Does_Not_Trigger_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.7
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Make_Topic_App;
      Code : Root.Exit_Code;
   begin
      Code := Root.Run (R, Make_Argv ("help", "tutorial"));
      Assert
        (Code /= Root.Exit_Usage_Error,
         "app help <topic> must not surface the missing-handler usage diagnostic (it is a topic, not a leaf)");
   end Test_Built_In_Help_Item_Does_Not_Trigger_Diagnostic;

   --  Helper: find the completion item by value (Found = False when absent).
   procedure Find_Item
     (Result : Comp.Completion_Result; Value : String; Item : out Comp.Completion_Item; Found : out Boolean);

   ---------------------------------------------------------------------------
   --  Suite 7: Completion  @relation(REQ-TOPIC-008)
   --
   --  Expected state: the annotation is RED until the phase-6 engine change;
   --  plain inclusion (engine already returns all children) is green.
   --  Driven through the public Generate_Completions entry point (the
   --  subcommand generator itself is private to the engine package).
   ---------------------------------------------------------------------------

   type Completion_Topic_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Completion_Topic_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Completion_Topic_Test);

   --  @relation(REQ-TOPIC-008)
   procedure Test_Completions_Include_Topic_With_Annotation (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-008)
   procedure Test_Completions_Prefix_Filter_Topics (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-TOPIC-008)
   procedure Test_Completions_Without_Topics_Unannotated (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Find_Item
     (Result : Comp.Completion_Result; Value : String; Item : out Comp.Completion_Item; Found : out Boolean)
   is
      Count : constant Natural := Comp.Item_Count (Result);
   begin
      Found := False;
      for I in 1 .. Count loop
         declare
            Candidate : constant Comp.Completion_Item := Comp.Completion_Item_Vectors.Element (Result.Items, I);
         begin
            if To_Latin_1 (Candidate.Value) = Value then
               Item := Candidate;
               Found := True;
               return;
            end if;
         end;
      end loop;
      --  Placeholder assignment (Found = False flags it): keeps Item always
      --  well-defined for callers that ignore Found.
      Item := Comp.Completion_Item'(Value => +Value, Description => Empty_String);
   end Find_Item;

   function Name (T : Completion_Topic_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion Topics Annotation (REQ-TOPIC-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Completion_Topic_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completions_Include_Topic_With_Annotation'Access,
          AUnit.Format ("Completions include the topic ('(topic)' marker)")));  --  @relation(REQ-TOPIC-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completions_Prefix_Filter_Topics'Access,
          AUnit.Format ("Prefix filtering applies to topics like subcommands")));  --  @relation(REQ-TOPIC-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completions_Without_Topics_Unannotated'Access,
          AUnit.Format ("Completions without topics carry no annotation")));  --  @relation(REQ-TOPIC-008)
   end Register_Tests;

   procedure Test_Completions_Include_Topic_With_Annotation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Registry     : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Id      : Cmd.Command_Id;
      Serve_Id     : Cmd.Command_Id;
      Topic_Id     : Cmd.Command_Id;
      Root_Command : constant Cmd.Command := Cmd.Make_Root_Command (+"app", +"Test application");
      Serve_Cmd    : Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Topic_Cmd    : Cmd.Command := Make_Topic;
      Words        : constant Args.String_Type_Array := [1 => +"app", 2 => +""];
      Result       : Comp.Completion_Result;
      Item         : Comp.Completion_Item;
      Found        : Boolean;
   begin
      Cmd.Add_Command (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Topic_Cmd, Topic_Id);
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);
      Assert
        (Comp.Item_Count (Result) >= 2,
         "Both subcommands and topics must be completion candidates at the command position");
      Find_Item (Result, "serve", Item, Found);
      Assert (Found, "Regular subcommands remain completion targets");
      Assert
        (not Contains (To_Latin_1 (Item.Description), "(topic)"),
         "Regular subcommands must NOT carry the '(topic)' annotation");
      Find_Item (Result, "tutorial", Item, Found);
      Assert (Found, "Topics must be valid TAB completion targets (not filtered out by mode)");
      Assert
        (Contains (To_Latin_1 (Item.Description), "(topic)"),
         "A topic's completion description must carry the '(topic)' marker");
   end Test_Completions_Include_Topic_With_Annotation;

   procedure Test_Completions_Prefix_Filter_Topics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Registry     : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Id      : Cmd.Command_Id;
      Serve_Id     : Cmd.Command_Id;
      Topic_Id     : Cmd.Command_Id;
      Root_Command : constant Cmd.Command := Cmd.Make_Root_Command (+"app", +"Test application");
      Serve_Cmd    : Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Topic_Cmd    : Cmd.Command := Make_Topic;
      Match_Words  : constant Args.String_Type_Array := [1 => +"app", 2 => +"tu"];
      Miss_Words   : constant Args.String_Type_Array := [1 => +"app", 2 => +"zz"];
      Result       : Comp.Completion_Result;
      Found        : Boolean;
      Item         : Comp.Completion_Item;
   begin
      Cmd.Add_Command (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Topic_Cmd, Topic_Id);

      Result := Engine.Generate_Completions (Registry, Root_Id, Match_Words, 2);
      Find_Item (Result, "tutorial", Item, Found);
      Assert (Found, "A topic matching the prefix must be returned (identical prefix filtering)");
      Find_Item (Result, "serve", Item, Found);
      Assert (not Found, "A non-matching subcommand must be filtered out by the prefix");

      Result := Engine.Generate_Completions (Registry, Root_Id, Miss_Words, 2);
      Find_Item (Result, "tutorial", Item, Found);
      Assert (not Found, "A non-matching topic must be filtered out by the prefix");
   end Test_Completions_Prefix_Filter_Topics;

   procedure Test_Completions_Without_Topics_Unannotated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Registry     : Cmd.Command_Registry := Cmd.Create_Registry;
      Root_Id      : Cmd.Command_Id;
      Serve_Id     : Cmd.Command_Id;
      Build_Id     : Cmd.Command_Id;
      Root_Command : constant Cmd.Command := Cmd.Make_Root_Command (+"app", +"Test application");
      Serve_Cmd    : Cmd.Command := Cmd.Make_Command (+"serve", +"Server");
      Build_Cmd    : Cmd.Command := Cmd.Make_Command (+"build", +"Build");
      Words        : constant Args.String_Type_Array := [1 => +"app", 2 => +""];
      Result       : Comp.Completion_Result;
      Item         : Comp.Completion_Item;
      Found        : Boolean;
   begin
      Cmd.Add_Command (Registry, Root_Command, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Build_Cmd, Build_Id);
      Result := Engine.Generate_Completions (Registry, Root_Id, Words, 2);
      Find_Item (Result, "serve", Item, Found);
      Assert (Found, "Existing completion behaviour unchanged for apps without topics");
      Assert (not Contains (To_Latin_1 (Item.Description), "(topic)"), "No annotation without topics");
      Find_Item (Result, "build", Item, Found);
      Assert (Found, "Both regular subcommands are returned");
      Assert (not Contains (To_Latin_1 (Item.Description), "(topic)"), "No annotation without topics");
   end Test_Completions_Without_Topics_Unannotated;

   ---------------------------------------------------------------------------
   --  Suite registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Command_Topic_Surface_Test);
      Result.Add_Test (new Handler_Prevention_Test);
      Result.Add_Test (new Dispatch_Bypass_Test);
      Result.Add_Test (new Help_IR_Topic_Section_Test);
      Result.Add_Test (new Terminal_Topics_Rendering_Test);
      Result.Add_Test (new Built_In_Help_Routing_Test);
      Result.Add_Test (new Completion_Topic_Test);
      return Result;
   end Suite;

end Aclida_Help_Topic_Tests;
