-------------------------------------------------------------------------------
--  Aclida_Integration_Tests - End-to-End Integration Tests for Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CMD-001)
--    @relation(FUNC-CMD-002)
--    @relation(FUNC-CMD-003)
--    @relation(FUNC-CMD-004)
--    @relation(FUNC-CMD-005)
--    @relation(FUNC-CMD-006)
--    @relation(FUNC-CMD-007)
--    @relation(FUNC-CMD-008)
--    @relation(FUNC-CMD-009)
--    @relation(FUNC-PARSE-001)
--    @relation(FUNC-PARSE-002)
--    @relation(FUNC-PARSE-003)
--    @relation(FUNC-PARSE-004)
--    @relation(FUNC-PARSE-005)
--    @relation(FUNC-PARSE-006)
--    @relation(FUNC-VAL-001)
--    @relation(FUNC-VAL-002)
--    @relation(FUNC-VAL-003)
--    @relation(FUNC-VAL-004)
--    @relation(FUNC-VAL-005)
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-003)
--    @relation(FUNC-HELP-004)

with Aclida_Registry_Test_Support;
with Aclida_Execution_Mirror;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Containers;
with Ada.Strings.Fixed;

--  Core CLI packages
with String_Types;         use String_Types;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Parser.Test_Seam;
with Aclida.CLI.Parsing.Tokens;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;   use Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Context;   use Aclida.CLI.Context;
with Aclida.CLI.Value_State;
with Aclida.CLI.Execution; use Aclida.CLI.Execution;
with Aclida.CLI.Validation;
with Aclida.CLI.Types.Constrained.Strings;

--  Phase 6 UX packages
with Aclida.CLI.Errors; use Aclida.CLI.Errors;
with Aclida.CLI.Suggestions;

with Aclida_Value_Support;

package body Aclida_Integration_Tests is

   use type Ada.Containers.Count_Type;

   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Par_Seam renames Aclida.CLI.Parsing.Parser.Test_Seam;
   package Tok renames Aclida.CLI.Parsing.Tokens;
   package AST renames Aclida.CLI.Parsing.AST;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Ctx renames Aclida.CLI.Context;

   --  Test helper: record an option as a given occurrence (a flag has no value;
   --  an option carries its first value, Set_Present and Add_Value precede the call)
   procedure Record_Option (Context : in out Ctx.Execution_Context; Option : Opt.Extended_Option) is
      Added : Boolean;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.Get_Short (Option),
         Long             => Opt.Get_Long (Option),
         Origin_Id        => Option.Origin_Command_Id,
         Is_Flag_Node     => Opt.Is_Flag (Option),
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => not Opt.Is_Flag (Option),
         Value            =>
           (if Opt.Is_Flag (Option)
            then ""
            else Opt.Option_Values.Text (Opt.Stored_Value_Vectors.Element (Option.Values, 1))),
         Raw              => (if Opt.Is_Flag (Option) then "" else Opt.Get_Raw_Value_At (Option, 1)),
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded occurrence fits the context");
   end Record_Option;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package Exe renames Aclida.CLI.Execution;

   use type Args.Argument_Access;
   use type Args.Flag_Access;
   package Val renames Aclida.CLI.Validation;
   package Err renames Aclida.CLI.Errors;
   package Sug renames Aclida.CLI.Suggestions;

   --  Helper for string array creation
   function "+" (S : String) return String_Type renames To_String_Type;

   --  Check if substring exists in text
   function Contains (Text : String; Substring : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Text, Substring) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Fixture: Handler Execution Tracking
   ---------------------------------------------------------------------------

   Handler_Called        : Boolean := False;
   Handler_Context_Valid : Boolean := False;
   Handler_Arg_Value     : String_Type := Empty_String;
   Handler_Option_Value  : String_Type := Empty_String;
   Handler_Flag_Value    : Boolean := False;

   --  Captured argument/flag handles used across handler + test setup pairs
   Shared_File_Arg     : Args.Nullable_Argument_Access := null;
   Shared_Verbose_Flag : Args.Flag_Access := null;

   Pre_Hook_Called         : Boolean := False;
   Post_Hook_Called        : Boolean := False;
   Pre_Hook_Order          : Natural := 0;
   Post_Hook_Order         : Natural := 0;
   Middleware_Called       : Boolean := False;
   Middleware_Order        : Natural := 0;
   Execution_Order_Counter : Natural := 0;

   procedure Reset_Handlers is
   begin
      Handler_Called := False;
      Handler_Context_Valid := False;
      Handler_Arg_Value := Empty_String;
      Handler_Option_Value := Empty_String;
      Handler_Flag_Value := False;
      Shared_File_Arg := null;
      Shared_Verbose_Flag := null;
      Pre_Hook_Called := False;
      Post_Hook_Called := False;
      Pre_Hook_Order := 0;
      Post_Hook_Order := 0;
      Middleware_Called := False;
      Middleware_Order := 0;
      Execution_Order_Counter := 0;
   end Reset_Handlers;

   --  Test handler that records execution
   procedure Test_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Handler_Called := True;
      Handler_Context_Valid := Ctx.Has_Command (Context);
      Execution_Order_Counter := Execution_Order_Counter + 1;
   end Test_Handler;

   --  Handler that checks for specific argument via captured handle
   procedure Arg_Checking_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Called := True;
      if Shared_File_Arg /= null and then Shared_File_Arg.Is_Set then
         Handler_Arg_Value := +String_Args.Get_Value (Shared_File_Arg);
      end if;
   end Arg_Checking_Handler;

   --  Handler that checks for option and flag via retained/captured APIs
   procedure Option_Checking_Handler (Context : in out Ctx.Execution_Context) is
      Opt_Result : constant Ctx.Option_Result :=
        Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Local_Priority);
   begin
      Handler_Called := True;
      if Ctx.On_Command_Line (Opt_Result) then
         Handler_Option_Value := +To_Latin_1 (Ctx.Get_Value (Opt_Result));
      end if;
      if Shared_Verbose_Flag /= null then
         Handler_Flag_Value := Shared_Verbose_Flag.Is_Set;
      end if;
   end Option_Checking_Handler;

   --  Pre-hook that records execution
   procedure Test_Pre_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Pre_Hook_Called := True;
      Execution_Order_Counter := Execution_Order_Counter + 1;
      Pre_Hook_Order := Execution_Order_Counter;
   end Test_Pre_Hook;

   --  Post-hook that records execution
   procedure Test_Post_Hook (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Post_Hook_Called := True;
      Execution_Order_Counter := Execution_Order_Counter + 1;
      Post_Hook_Order := Execution_Order_Counter;
   end Test_Post_Hook;

   --  Middleware that records execution
   procedure Test_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exe.Chain) is
   begin
      Middleware_Called := True;
      Execution_Order_Counter := Execution_Order_Counter + 1;
      Middleware_Order := Execution_Order_Counter;
      --  Call next in chain
      Exe.Proceed (Next, Context);
   end Test_Middleware;

   ---------------------------------------------------------------------------
   --  Test Fixture: Create Test Registry
   ---------------------------------------------------------------------------

   procedure Fill_Integration_Registry (Registry : out Cmd.Command_Registry) is
      Root_Id       : Cmd.Command_Id;
      Serve_Id      : Cmd.Command_Id;
      Config_Id     : Cmd.Command_Id;
      Config_Set_Id : Cmd.Command_Id;
      Root_Cmd      : Cmd.Command :=
        Cmd.Make_Root_Command (To_String_Type ("myapp"), To_String_Type ("Integration test app"));
      Serve         : Cmd.Command := Cmd.Make_Command (To_String_Type ("serve"), To_String_Type ("Start the server"));
      Config        : Cmd.Command :=
        Cmd.Make_Command (To_String_Type ("config"), To_String_Type ("Manage configuration"));
      Config_Set    : Cmd.Command := Cmd.Make_Command (To_String_Type ("set"), To_String_Type ("Set a config value"));
   begin
      --  Add options to root
      Cmd.Add_Option
        (Root_Cmd, Par.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));
      Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', To_String_Type ("help"), To_String_Type ("Show help")));
      Cmd.Add_Option
        (Root_Cmd, Par.Def_Option ('c', To_String_Type ("config"), True, To_String_Type ("Config file path")));

      --  Add alias to root
      Cmd.Add_Alias (Root_Cmd, To_String_Type ("app"));

      --  Add options to serve
      Cmd.Add_Option (Serve, Par.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));
      Cmd.Add_Option (Serve, Par.Def_Flag ('d', To_String_Type ("daemon"), To_String_Type ("Run as daemon")));
      Cmd.Add_Option (Serve, Par.Def_Option ('o', To_String_Type ("output"), True, To_String_Type ("Output file")));

      --  Add alias to serve
      Cmd.Add_Alias (Serve, To_String_Type ("s"));

      --  Add options to config set
      Cmd.Add_Option (Config_Set, Par.Def_Option ('k', To_String_Type ("key"), True, To_String_Type ("Config key")));
      Cmd.Add_Option
        (Config_Set, Par.Def_Option ('V', To_String_Type ("value"), True, To_String_Type ("Config value")));

      --  Build registry with hierarchy
      Cmd.Initialize_Root (Registry, Root_Cmd, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Config, Config_Id);
      Cmd.Add_Subcommand (Registry, Config_Id, Config_Set, Config_Set_Id);

   end Fill_Integration_Registry;

   function Create_Integration_Registry return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Integration_Registry (Result.Ref.all);
      end return;
   end Create_Integration_Registry;

   ---------------------------------------------------------------------------
   --  Test Case 1: End-to-End Workflow Tests
   ---------------------------------------------------------------------------

   type E2E_Workflow_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : E2E_Workflow_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out E2E_Workflow_Test_Case);

   procedure Test_Parse_Resolve_Execute (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Full_Pipeline_With_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Full_Pipeline_With_Args (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pipeline_Error_Propagation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : E2E_Workflow_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("End-to-End Workflow Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out E2E_Workflow_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Resolve_Execute'Access, AUnit.Format ("Parse -> Resolve -> Execute pipeline")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Full_Pipeline_With_Options'Access, AUnit.Format ("Full pipeline with options and flags")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Full_Pipeline_With_Args'Access, AUnit.Format ("Full pipeline with positional arguments")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Pipeline_Error_Propagation'Access, AUnit.Format ("Error propagation through pipeline")));
   end Register_Tests;

   procedure Test_Parse_Resolve_Execute (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: parse-resolve-execute smoke test asserting only success and handler invocation; handler callbacks
      --  are review-verified (llr_1_cmd.9) and the discriminated result of llr_1_cmd.19 is not inspected
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Engine          : Exe.Execution_Engine := Exe.Create_Engine;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
      Exec_Res        : Exe.Execution_Result;
   begin
      Reset_Handlers;

      --  Step 1: Parse command line
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("serve --port 8080"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      --  Step 2: Resolve command
      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Command resolution should succeed");
      Assert (Cmd.Path_Length (Resolve_Res.Path) >= 1, "Should have command path");

      --  Step 3: Create context and attach handler
      declare
         Ctx_Obj : Ctx.Execution_Context := Ctx.Create_Context (Cmd.Path_Leaf (Resolve_Res.Path), Resolve_Res.Path);
      begin
         Exe.Attach_Handler (Engine, Cmd.Path_Leaf (Resolve_Res.Path), Test_Handler'Access);

         --  Step 4: Execute
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Exec_Res);

         Assert (Exe.Is_Success (Exec_Res), "Execution should succeed");
         Assert (Handler_Called, "Handler should have been called");
         Assert (Handler_Context_Valid, "Handler should receive valid context");
      end;
   end Test_Parse_Resolve_Execute;

   procedure Test_Full_Pipeline_With_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: option/flag values are injected into the context by the test, not bound by the parser; handler
      --  callbacks are review-verified (llr_1_cmd.9) and llr_1_cmd.19's result structure is not inspected
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Engine          : Exe.Execution_Engine := Exe.Create_Engine;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      Reset_Handlers;

      --  Parse with options and flags
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("serve --output result.txt --verbose"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      --  Resolve
      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");

      --  Create context with parsed options
      declare
         Ctx_Obj : Ctx.Execution_Context := Ctx.Create_Context (Cmd.Path_Leaf (Resolve_Res.Path), Resolve_Res.Path);
         Ext_Opt : Opt.Extended_Option;
      begin
         --  Add parsed option to context
         Ext_Opt := Opt.Make_Option ('o', To_String_Type ("output"), To_String_Type ("Output file"));
         Opt.Set_Present (Ext_Opt);
         Opt.Add_Value (Ext_Opt, "result.txt");
         Record_Option (Ctx_Obj, Ext_Opt);

         --  Add flag — also populate captured handle so handler can read it
         Shared_Verbose_Flag :=
           Args.New_Flag
             (Long_Name   => To_String_Type ("verbose"),
              Short_Name  => Character_Type'Val (0),
              Description => To_String_Type ("Verbose output"));
         Aclida_Value_Support.Add_Accepted (Shared_Verbose_Flag.all, To_String_Type ("true"));

         Ext_Opt := Opt.Make_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Verbose output"));
         Opt.Set_Present (Ext_Opt);
         Record_Option (Ctx_Obj, Ext_Opt);

         --  Attach handler and execute
         Exe.Attach_Handler (Engine, Cmd.Path_Leaf (Resolve_Res.Path), Option_Checking_Handler'Access);

         declare
            Exec_Res : Exe.Execution_Result;
         begin
            Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Exec_Res);
            Assert (Exe.Is_Success (Exec_Res), "Execution should succeed");
         end;

         Assert (Handler_Called, "Handler should be called");
         Assert (As_UTF_8 (Handler_Option_Value) = "result.txt", "Option value should be 'result.txt'");
         Assert (Handler_Flag_Value, "Verbose flag should be true");
      end;
   end Test_Full_Pipeline_With_Options;

   procedure Test_Full_Pipeline_With_Args (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the positional value is injected into a captured handle by the test, not bound by the parser;
      --  handler callbacks are review-verified (llr_1_cmd.9) and llr_1_cmd.19's result structure is not inspected
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Engine          : Exe.Execution_Engine := Exe.Create_Engine;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      Reset_Handlers;

      --  Parse with positional argument
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("serve input.txt"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      --  Resolve
      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");

      --  Create context and populate captured argument handle
      declare
         Ctx_Obj : Ctx.Execution_Context := Ctx.Create_Context (Cmd.Path_Leaf (Resolve_Res.Path), Resolve_Res.Path);
      begin
         --  Use captured handle to simulate parser writing the argument value
         Shared_File_Arg := String_Args.Create_Argument (Name => "file", Description => "Input file");
         Aclida_Value_Support.Add_Accepted (Shared_File_Arg.all, To_String_Type ("input.txt"));

         Exe.Attach_Handler (Engine, Cmd.Path_Leaf (Resolve_Res.Path), Arg_Checking_Handler'Access);

         declare
            Exec_Res : Exe.Execution_Result;
         begin
            Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Exec_Res);
            Assert (Exe.Is_Success (Exec_Res), "Execution should succeed");
         end;

         Assert (Handler_Called, "Handler should be called");
         Assert (As_UTF_8 (Handler_Arg_Value) = "input.txt", "Argument value should be 'input.txt'");
      end;
   end Test_Full_Pipeline_With_Args;

   procedure Test_Pipeline_Error_Propagation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: resolution status only; the unknown-command diagnostic of llr_8_parse.27 is not exercised here
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      --  Parse input with unknown first argument (interpreted as subcommand)
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("unknowncmd --opt value"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed (parse is lenient)");

      --  Resolution result depends on command mode; verify we get a result
      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      --  The result status tells us about resolution outcome
      Assert (Resolve_Res.Status /= Cmd.Resolution_No_Root, "Should not report no root (registry has root)");
   end Test_Pipeline_Error_Propagation;

   ---------------------------------------------------------------------------
   --  Test Case 2: Subcommand Resolution Tests
   ---------------------------------------------------------------------------

   type Subcommand_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Subcommand_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Subcommand_Test_Case);

   procedure Test_Single_Level_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Two_Level_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Subcommand_With_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Subcommand_Alias_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unknown_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Subcommand_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Subcommand Resolution Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Subcommand_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Level_Subcommand'Access, AUnit.Format ("Single level subcommand resolution")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Two_Level_Subcommand'Access, AUnit.Format ("Two level subcommand (config set)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Subcommand_With_Options'Access, AUnit.Format ("Subcommand with mixed options")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Subcommand_Alias_Resolution'Access, AUnit.Format ("Subcommand alias resolution")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Unknown_Subcommand'Access, AUnit.Format ("Unknown subcommand error")));
   end Register_Tests;

   procedure Test_Single_Level_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: subcommand resolution in a registry whose root declares no positional argument, so llr_8_parse.7's
      --  subcommand-over-positional priority is not discriminated; hierarchy is review-verified (llr_1_cmd.1)
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("serve"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");
      Assert (Cmd.Path_Length (Resolve_Res.Path) = 2, "Path should have root + serve");

      --  Check resolved command is 'serve'
      declare
         Leaf_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd.Path_Leaf (Resolve_Res.Path));
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf_Cmd)) = "serve", "Resolved command should be 'serve'");
      end;
   end Test_Single_Level_Subcommand;

   procedure Test_Two_Level_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: nested subcommand resolution with no competing positional, so llr_8_parse.7's priority is not
      --  discriminated; hierarchy is review-verified (llr_1_cmd.1)
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("config set --key foo --value bar"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");
      Assert (Cmd.Path_Length (Resolve_Res.Path) = 3, "Path should have root + config + set");

      --  Check resolved command is 'set'
      declare
         Leaf_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd.Path_Leaf (Resolve_Res.Path));
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf_Cmd)) = "set", "Resolved command should be 'set'");
      end;
   end Test_Two_Level_Subcommand;

   procedure Test_Subcommand_With_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a root option before the subcommand word resolves, but the option is not declared global and
      --  nothing checks propagation to or binding in the subcommand (llr_8_parse.15)
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      --  Mixed options before and after subcommand
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("--verbose serve --port 8080 --daemon"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");
   end Test_Subcommand_With_Options;

   procedure Test_Subcommand_Alias_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: subcommand alias resolution; no test-verified requirement names command aliases
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      --  Use alias 's' for 'serve'
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("s --port 9000"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      Assert (Cmd.Is_Resolved (Resolve_Res), "Resolution should succeed");

      --  Check resolved command is 'serve' even when using alias
      declare
         Leaf_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Cmd.Path_Leaf (Resolve_Res.Path));
      begin
         Assert (As_UTF_8 (Cmd.Get_Name (Leaf_Cmd)) = "serve", "Alias 's' should resolve to 'serve'");
      end;
   end Test_Subcommand_Alias_Resolution;

   procedure Test_Unknown_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: conditional resolution-status check (either Unknown_Cmd or a tautological Remaining_Args >= 0); no
      --  unknown-command diagnostic or suggestion of llr_8_parse.27 is produced
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : Par.Parse_Result;
      Resolve_Res     : Cmd.Resolution_Result;
   begin
      Parse_Res := Par_Seam.Parse_String (To_String_Type ("unknownsub"));
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      --  Resolution with unknown subcommand
      Resolve_Res := Cmd.Resolve_Command (Registry, Parse_Res.Tree);
      --  If resolution fails, it should set appropriate status
      if not Cmd.Is_Resolved (Resolve_Res) then
         Assert (Resolve_Res.Status = Cmd.Resolution_Unknown_Cmd, "Status should be Resolution_Unknown_Cmd");
      end if;
   end Test_Unknown_Subcommand;

   ---------------------------------------------------------------------------
   --  Test Case 3: Option Parsing Integration Tests
   ---------------------------------------------------------------------------

   type Option_Parsing_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Option_Parsing_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Option_Parsing_Test_Case);

   procedure Test_Short_Option_With_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Option_With_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boolean_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Combined_Short_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_With_Equals_Sign (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Same_Option (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Option_Parsing_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option Parsing Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Option_Parsing_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Short_Option_With_Value'Access, AUnit.Format ("Short option with value (-p 8080)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Long_Option_With_Value'Access, AUnit.Format ("Long option with value (--port 8080)")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Boolean_Flag'Access, AUnit.Format ("Boolean flag parsing")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Combined_Short_Options'Access, AUnit.Format ("Combined short options (-vd)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Option_With_Equals_Sign'Access, AUnit.Format ("Option with equals (--port=8080)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Same_Option'Access, AUnit.Format ("Multiple occurrences of same option")));
   end Register_Tests;

   procedure Test_Short_Option_With_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success and a non-empty tree; the short-option token classification of
      --  llr_8_parse.1 is not inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("-p 8080"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
      Assert (AST.Length (Parse_Res.Tree.Nodes) >= 1, "Should have parsed nodes");
   end Test_Short_Option_With_Value;

   procedure Test_Long_Option_With_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success; the long-option token classification of llr_8_parse.1 is not inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--port 8080"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
   end Test_Long_Option_With_Value;

   procedure Test_Boolean_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success; the long-option token classification of llr_8_parse.1 is not inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--verbose --daemon"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
   end Test_Boolean_Flag;

   procedure Test_Combined_Short_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of -vd; the short-option token classification of llr_8_parse.1 is not
      --  inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("-vd"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
   end Test_Combined_Short_Options;

   procedure Test_Option_With_Equals_Sign (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of --port=8080; the attached value of llr_8_parse.1 is not inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--port=8080"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
   end Test_Option_With_Equals_Sign;

   procedure Test_Multiple_Same_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of a repeated option; no occurrence is counted or bound
      --  (llr_8_parse.35)
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--file a.txt --file b.txt"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
   end Test_Multiple_Same_Option;

   ---------------------------------------------------------------------------
   --  Test Case 4: Direct/Hybrid Mode Tests
   ---------------------------------------------------------------------------

   type Mode_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Mode_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Mode_Test_Case);

   procedure Test_Direct_Mode_No_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hybrid_Mode_Subcommand_Priority (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hybrid_Mode_Arg_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Normal_Mode_Strict_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Mode_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Direct/Hybrid Mode Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Mode_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Direct_Mode_No_Subcommand'Access, AUnit.Format ("Direct mode skips subcommand resolution")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hybrid_Mode_Subcommand_Priority'Access, AUnit.Format ("Hybrid mode checks subcommands first")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hybrid_Mode_Arg_Fallback'Access, AUnit.Format ("Hybrid mode falls back to argument")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Normal_Mode_Strict_Resolution'Access, AUnit.Format ("Normal mode strict subcommand resolution")));
   end Register_Tests;

   procedure Test_Direct_Mode_No_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: direct command mode; no test-verified requirement describes command modes
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Cmd        : constant Cmd.Command :=
        Cmd.Make_Direct_Command (To_String_Type ("cat"), To_String_Type ("Concatenate files"));
   begin
      Cmd.Initialize_Root (Registry, Root_Cmd, Root_Id);

      --  In direct mode, all positional args go to handler
      declare
         Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("file.txt"));
      begin
         Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
         --  Verify direct mode command exists in registry
         Assert (Cmd.Is_Direct_Mode (Cmd.Get_Command (Registry, Root_Id)), "Command should be in direct mode");
      end;
   end Test_Direct_Mode_No_Subcommand;

   procedure Test_Hybrid_Mode_Subcommand_Priority (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: hybrid command mode; no test-verified requirement describes command modes
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Sub_Id          : Cmd.Command_Id;
      Root_Cmd        : constant Cmd.Command :=
        Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Version control"));
      Status          : Cmd.Command := Cmd.Make_Command (To_String_Type ("status"), To_String_Type ("Show status"));
   begin
      Cmd.Initialize_Root (Registry, Root_Cmd, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Status, Sub_Id);

      --  Verify hybrid mode is set
      Assert (Cmd.Is_Hybrid_Mode (Cmd.Get_Command (Registry, Root_Id)), "Root command should be in hybrid mode");

      --  Verify subcommand is added
      Assert (Cmd.Has_Subcommands (Cmd.Get_Command (Registry, Root_Id)), "Root should have subcommands");

      --  Parse and verify subcommand exists
      declare
         Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("status"));
      begin
         Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
         --  Subcommand lookup should work
         Assert
           (Cmd.Find_Subcommand (Registry, Root_Id, To_String_Type ("status")) /= Cmd.No_Command,
            "Should find 'status' subcommand");
      end;
   end Test_Hybrid_Mode_Subcommand_Priority;

   procedure Test_Hybrid_Mode_Arg_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: hybrid command mode; no test-verified requirement describes command modes
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_Id         : Cmd.Command_Id;
      Root_Cmd        : constant Cmd.Command :=
        Cmd.Make_Hybrid_Command (To_String_Type ("git"), To_String_Type ("Version control"));
   begin
      Cmd.Initialize_Root (Registry, Root_Cmd, Root_Id);

      --  Verify hybrid mode is set and no subcommands
      Assert (Cmd.Is_Hybrid_Mode (Cmd.Get_Command (Registry, Root_Id)), "Command should be in hybrid mode");
      Assert (not Cmd.Has_Subcommands (Cmd.Get_Command (Registry, Root_Id)), "Command should have no subcommands");

      --  Parse and verify the input parses correctly
      declare
         Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("./path"));
      begin
         Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");
      end;
   end Test_Hybrid_Mode_Arg_Fallback;

   procedure Test_Normal_Mode_Strict_Resolution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: command modes and unknown-subcommand lookup; no test-verified requirement describes them
      pragma Unreferenced (T);
      Registry_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Integration_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Parse_Res       : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("notacommand"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Parsing should succeed");

      --  Verify normal mode is set on root command
      Assert (Cmd.Get_Mode (Cmd.Get_Command (Registry, 1)) = Cmd.Mode_Normal, "Root should be in normal mode");

      --  Verify subcommand lookup for unknown command fails
      Assert
        (Cmd.Find_Subcommand (Registry, 1, To_String_Type ("notacommand")) = Cmd.No_Command,
         "Unknown subcommand should not be found");
   end Test_Normal_Mode_Strict_Resolution;

   ---------------------------------------------------------------------------
   --  Test Case 6: Error System Integration Tests
   ---------------------------------------------------------------------------

   type Error_Integration_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Error_Integration_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Error_Integration_Test_Case);

   procedure Test_Unknown_Command_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unknown_Option_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Missing_Required_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Validation_Error_Integration (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Error_Color_Output (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Error_Context_Information (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Error_Integration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Error System Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Error_Integration_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unknown_Command_With_Suggestion'Access, AUnit.Format ("Unknown command error with typo suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Unknown_Option_With_Suggestion'Access, AUnit.Format ("Unknown option error with typo suggestion")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Missing_Required_Error'Access, AUnit.Format ("Missing required argument/option error")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Validation_Error_Integration'Access, AUnit.Format ("Validation error integration")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Error_Color_Output'Access, AUnit.Format ("Error message with ANSI colors")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Error_Context_Information'Access, AUnit.Format ("Error with context (command path, arg name)")));
   end Register_Tests;

   procedure Test_Unknown_Command_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: formats a legacy Aclida.CLI.Errors value built directly by the test; the parser's choice of the
      --  unknown-command diagnostic (llr_8_parse.27) is not exercised and suggestions are review-verified (llr_9_val.5)
      pragma Unreferenced (T);
      Valid_Commands : constant Sug.String_Array :=
        [1 => To_String_Type ("serve"), 2 => To_String_Type ("config"), 3 => To_String_Type ("help")];
      Error          : constant Err.CLI_Error := Err.Unknown_Command_Error (To_String_Type ("serv"), Valid_Commands);
      Formatted      : constant String := As_UTF_8 (Err.Format_Error (Error));
   begin
      Assert (Err.Get_Category (Error) = Err.Unknown_Command, "Category should be Unknown_Command");
      Assert (Err.Has_Suggestions (Error), "Error should have suggestions");
      Assert (Contains (Formatted, "a similar name exists: "), "Should suggest similar command");
      Assert (Contains (Formatted, "'serve'"), "Should suggest 'serve'");
   end Test_Unknown_Command_With_Suggestion;

   procedure Test_Unknown_Option_With_Suggestion (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: formats a legacy Aclida.CLI.Errors value built directly by the test; no occurrence is parsed under
      --  an unknown-parameter mode (llr_8_parse.40) and suggestions are review-verified (llr_9_val.5)
      pragma Unreferenced (T);
      Valid_Options : constant Sug.String_Array :=
        [1 => To_String_Type ("--port"), 2 => To_String_Type ("--daemon"), 3 => To_String_Type ("--output")];
      Error         : constant Err.CLI_Error := Err.Unknown_Option_Error (To_String_Type ("--por"), Valid_Options);
      Formatted     : constant String := As_UTF_8 (Err.Format_Error (Error));
   begin
      Assert (Err.Get_Category (Error) = Err.Unknown_Option, "Category should be Unknown_Option");
      Assert (Contains (Formatted, "--port"), "Should suggest '--port'");
   end Test_Unknown_Option_With_Suggestion;

   procedure Test_Missing_Required_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: formats a legacy Aclida.CLI.Errors value built directly by the test; the Validation failed:
      --  header, translated fragment and usage exit code of llr_8_parse.38 are not exercised
      pragma Unreferenced (T);
      Error     : constant Err.CLI_Error := Err.Missing_Required_Error (To_String_Type ("--output"), True);
      Formatted : constant String := As_UTF_8 (Err.Format_Error (Error));
   begin
      Assert (Err.Get_Category (Error) = Err.Missing_Required, "Category should be Missing_Required");
      Assert (Contains (Formatted, "--output"), "Should mention missing option name");
      --  Message may say "missing" or "required"
      Assert
        (Contains (Formatted, "missing")
         or else Contains (Formatted, "required")
         or else Contains (Formatted, "--output"),
         "Should mention missing/required or the option name");
   end Test_Missing_Required_Error;

   procedure Test_Validation_Error_Integration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: converts a hand-built Validation_Result into a legacy Aclida.CLI.Errors value; no built-in
      --  validator of llr_9_val.7 runs (error messages are review-verified, llr_9_val.6)
      pragma Unreferenced (T);
      Val_Result : constant Val.Validation_Result :=
        Val.Validation_Failure (To_String_Type ("Port must be between 1 and 65_535"));
      Error      : constant Err.CLI_Error :=
        Err.From_Validation_Result (Val_Result, To_String_Type ("--port"), To_String_Type ("70000"));
      Formatted  : constant String := As_UTF_8 (Err.Format_Error (Error));
   begin
      Assert (Err.Get_Category (Error) = Err.Validation_Error, "Category should be Validation_Error");
      Assert (Contains (Formatted, "65_535"), "Should contain validation message");
   end Test_Validation_Error_Integration;

   procedure Test_Error_Color_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: ANSI-colored formatting of the legacy Aclida.CLI.Errors value; no test-verified requirement
      pragma Unreferenced (T);
      Error   : constant Err.CLI_Error :=
        Err.Make_Error
          (Err.Invalid_Value,
           To_String_Type ("Invalid value"),
           To_String_Type ("myapp serve"),
           To_String_Type ("--port"));
      Colored : constant String := As_UTF_8 (Err.Format_Error_Color (Error));
      ESC     : constant Character := Character'Val (27);
   begin
      Assert (Ada.Strings.Fixed.Index (Colored, [1 => ESC]) > 0, "Colored output should contain ANSI escape codes");
   end Test_Error_Color_Output;

   procedure Test_Error_Context_Information (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: command-path/argument context of the legacy Aclida.CLI.Errors value; no test-verified requirement
      pragma Unreferenced (T);
      Error     : constant Err.CLI_Error :=
        Err.Make_Error
          (Err.Invalid_Value,
           To_String_Type ("Must be a number"),
           To_String_Type ("myapp serve"),
           To_String_Type ("--port"));
      Formatted : constant String := As_UTF_8 (Err.Format_Error (Error));
   begin
      Assert (Contains (Formatted, "myapp serve"), "Should contain command path context");
      Assert (Contains (Formatted, "--port"), "Should contain argument name context");
   end Test_Error_Context_Information;

   ---------------------------------------------------------------------------
   --  Test Case 7: Validation Integration Tests
   ---------------------------------------------------------------------------

   type Validation_Integration_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validation_Integration_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validation_Integration_Test_Case);

   procedure Test_Validator_Chain_Integration (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Validation_Errors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pattern_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Length_Validation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validation_Integration_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Validation Integration Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validation_Integration_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Validator_Chain_Integration'Access, AUnit.Format ("Validator chain with multiple validators")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Validation_Errors'Access, AUnit.Format ("Collect multiple validation errors")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Pattern_Validation'Access, AUnit.Format ("Pattern-based validation")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Length_Validation'Access, AUnit.Format ("String length validation")));
   end Register_Tests;

   procedure Test_Validator_Chain_Integration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain : Val.Validator_Chain := Val.Create_Chain;
   begin
      Val.Add_String_Validator (Chain, Val.Not_Empty'Access);
      Val.Add_String_Validator (Chain, Val.Alphanumeric_Only'Access);

      Assert (Val.Validator_Count (Chain) = 2, "Chain should have 2 validators");

      --  Test valid input
      declare
         Result : constant Val.Aggregate_Result := Val.Validate_All (Chain, To_String_Type ("valid123"));
      begin
         Assert (Val.Is_Valid (Result), "Valid input should pass");
      end;

      --  Test invalid input (empty)
      declare
         Result : constant Val.Aggregate_Result := Val.Validate_All (Chain, Empty_String);
      begin
         Assert (Val.Has_Errors (Result), "Empty input should fail");
      end;
   end Test_Validator_Chain_Integration;

   procedure Test_Multiple_Validation_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Chain : Val.Validator_Chain := Val.Create_Chain;
   begin
      Val.Add_String_Validator (Chain, Val.Not_Empty'Access);
      Val.Add_String_Validator (Chain, Val.Digits_Only'Access);

      --  Test input that fails multiple validators
      declare
         Result : constant Val.Aggregate_Result := Val.Validate_All (Chain, To_String_Type ("abc"));
      begin
         Assert (Val.Has_Errors (Result), "Should have errors");
         Assert (Val.Error_Count (Result) >= 1, "Should collect at least one error");
      end;
   end Test_Multiple_Validation_Errors;

   procedure Test_Pattern_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      --  Test pattern with wildcard
      declare
         Result : constant Val.Validation_Result :=
           Val.Matches_Pattern (To_String_Type ("hello.txt"), To_String_Type ("*.txt"));
      begin
         Assert (Val.Single_Results.Is_Success (Result), "Pattern *.txt should match hello.txt");
      end;

      --  Test pattern mismatch
      declare
         Result : constant Val.Validation_Result :=
           Val.Matches_Pattern (To_String_Type ("hello.doc"), To_String_Type ("*.txt"));
      begin
         Assert (not Val.Single_Results.Is_Success (Result), "Pattern *.txt should not match hello.doc");
      end;
   end Test_Pattern_Validation;

   procedure Test_Length_Validation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
   begin
      --  Test max length
      declare
         Result : constant Val.Validation_Result := Val.Max_Length (To_String_Type ("abc"), 5);
      begin
         Assert (Val.Single_Results.Is_Success (Result), "3 chars should pass max 5");
      end;

      --  Test max length exceeded
      declare
         Result : constant Val.Validation_Result := Val.Max_Length (To_String_Type ("abcdef"), 5);
      begin
         Assert (not Val.Single_Results.Is_Success (Result), "6 chars should fail max 5");
      end;

      --  Test min length
      declare
         Result : constant Val.Validation_Result := Val.Min_Length (To_String_Type ("abc"), 3);
      begin
         Assert (Val.Single_Results.Is_Success (Result), "3 chars should pass min 3");
      end;
   end Test_Length_Validation;

   ---------------------------------------------------------------------------
   --  Test Case 8: Hooks and Middleware Tests
   ---------------------------------------------------------------------------

   type Hooks_Middleware_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Hooks_Middleware_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Hooks_Middleware_Test_Case);

   procedure Test_Pre_Hook_Execution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Post_Hook_Execution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hook_Execution_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Middleware_Execution (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Global_Hook_Registration (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Hooks_Middleware_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Hooks and Middleware Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Hooks_Middleware_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Pre_Hook_Execution'Access, AUnit.Format ("Pre-hook executes before handler")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Post_Hook_Execution'Access, AUnit.Format ("Post-hook executes after handler")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Hook_Execution_Order'Access, AUnit.Format ("Hooks execute in correct order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Middleware_Execution'Access, AUnit.Format ("Middleware wraps handler execution")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Global_Hook_Registration'Access, AUnit.Format ("Global hooks apply to all commands")));
   end Register_Tests;

   procedure Test_Pre_Hook_Execution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Reset_Handlers;

      --  Setup command path
      Cmd.Path_Vectors.Append (Path, 1);
      Ctx_Obj := Ctx.Create_Context (1, Path);

      --  Register handler and pre-hook
      Exe.Attach_Handler (Engine, 1, Test_Handler'Access);
      Exe.Register_Pre_Hook (Engine, 1, Test_Pre_Hook'Access);

      --  Execute
      declare
         Result : Exe.Execution_Result;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
         Assert (Exe.Is_Success (Result), "Execution should succeed");
      end;

      Assert (Pre_Hook_Called, "Pre-hook should have been called");
      Assert (Handler_Called, "Handler should have been called");
      Assert (Pre_Hook_Order < Execution_Order_Counter, "Pre-hook should execute before handler");
   end Test_Pre_Hook_Execution;

   procedure Test_Post_Hook_Execution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Reset_Handlers;

      --  Setup command path
      Cmd.Path_Vectors.Append (Path, 1);
      Ctx_Obj := Ctx.Create_Context (1, Path);

      --  Register handler and post-hook
      Exe.Attach_Handler (Engine, 1, Test_Handler'Access);
      Exe.Register_Post_Hook (Engine, 1, Test_Post_Hook'Access);

      --  Execute
      declare
         Result : Exe.Execution_Result;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
         Assert (Exe.Is_Success (Result), "Execution should succeed");
      end;

      Assert (Post_Hook_Called, "Post-hook should have been called");
      Assert (Handler_Called, "Handler should have been called");
   end Test_Post_Hook_Execution;

   procedure Test_Hook_Execution_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Reset_Handlers;

      --  Setup command path
      Cmd.Path_Vectors.Append (Path, 1);
      Ctx_Obj := Ctx.Create_Context (1, Path);

      --  Register all hooks and handler
      Exe.Attach_Handler (Engine, 1, Test_Handler'Access);
      Exe.Register_Pre_Hook (Engine, 1, Test_Pre_Hook'Access);
      Exe.Register_Post_Hook (Engine, 1, Test_Post_Hook'Access);

      --  Execute
      declare
         Result : Exe.Execution_Result;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
         Assert (Exe.Is_Success (Result), "Execution should succeed");
      end;

      --  Verify order: pre-hook (1) < handler < post-hook
      Assert (Pre_Hook_Called, "Pre-hook should be called");
      Assert (Handler_Called, "Handler should be called");
      Assert (Post_Hook_Called, "Post-hook should be called");
      Assert (Pre_Hook_Order = 1, "Pre-hook should be first (order 1)");
      Assert (Post_Hook_Order > Pre_Hook_Order, "Post-hook should execute after pre-hook");
   end Test_Hook_Execution_Order;

   procedure Test_Middleware_Execution (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a single middleware runs and calls the handler; the per-invocation chain state, nesting and
      --  single-Next rules of llr_1_cmd.17 are not exercised (middleware support is review-verified, llr_1_cmd.5)
      pragma Unreferenced (T);
      Engine  : Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Reset_Handlers;

      --  Setup command path
      Cmd.Path_Vectors.Append (Path, 1);
      Ctx_Obj := Ctx.Create_Context (1, Path);

      --  Register handler and middleware
      Exe.Attach_Handler (Engine, 1, Test_Handler'Access);
      Exe.Register_Middleware (Engine, 1, Test_Middleware'Access);

      --  Execute
      declare
         Result : Exe.Execution_Result;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
         Assert (Exe.Is_Success (Result), "Execution should succeed");
      end;

      Assert (Middleware_Called, "Middleware should have been called");
      Assert (Middleware_Order > 0, "Middleware should have recorded its position in the chain");
      Assert (Handler_Called, "Handler should have been called");
   end Test_Middleware_Execution;

   procedure Test_Global_Hook_Registration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Reset_Handlers;

      --  Setup for command 2
      Cmd.Path_Vectors.Append (Path, 1);
      Cmd.Path_Vectors.Append (Path, 2);
      Ctx_Obj := Ctx.Create_Context (2, Path);

      --  Register global pre-hook (should apply to all commands)
      Exe.Register_Global_Pre_Hook (Engine, Test_Pre_Hook'Access);
      Exe.Attach_Handler (Engine, 2, Test_Handler'Access);

      --  Execute command 2
      declare
         Result : Exe.Execution_Result;
      begin
         Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
         Assert (Exe.Is_Success (Result), "Execution should succeed");
      end;

      Assert (Pre_Hook_Called, "Global pre-hook should be called for command 2");
      Assert (Handler_Called, "Handler should be called");
   end Test_Global_Hook_Registration;

   ---------------------------------------------------------------------------
   --  Test Case 9: Edge Cases and Regression Tests
   ---------------------------------------------------------------------------

   type Edge_Case_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Edge_Case_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Edge_Case_Test_Case);

   procedure Test_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Only_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Double_Dash_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Very_Long_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Special_Characters_In_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Stdio_Marker (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Quoted_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Edge_Case_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Edge Cases and Regression Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Edge_Case_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Empty_Input'Access, AUnit.Format ("Empty input handling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Only_Options'Access, AUnit.Format ("Input with only options, no command")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Double_Dash_Delimiter'Access, AUnit.Format ("Double dash (--) forces positional args")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Very_Long_Argument'Access, AUnit.Format ("Very long argument value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Special_Characters_In_Value'Access, AUnit.Format ("Special characters in option values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Stdio_Marker'Access, AUnit.Format ("Stdio marker (-) handling")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Quoted_Values'Access, AUnit.Format ("Quoted string values")));
   end Register_Tests;

   procedure Test_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: empty-input parser acceptance; no option word is tokenized, so llr_8_parse.1 does not apply
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (Empty_String);
   begin
      --  Empty input should still parse (produces empty tree)
      Assert (Par.Is_Success (Parse_Res), "Empty input should parse");
   end Test_Empty_Input;

   procedure Test_Only_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of two long options; the token classification of llr_8_parse.1 is not
      --  inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--verbose --debug"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Options only should parse");
   end Test_Only_Options;

   procedure Test_Double_Dash_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success; nothing checks that the words after -- are operands rather than
      --  options (llr_8_parse.8)
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("-- --not-an-option file.txt"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Double dash should parse");
   --  After --, everything should be positional
   end Test_Double_Dash_Delimiter;

   procedure Test_Very_Long_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of a 500-character value; the token classification of llr_8_parse.1 is
      --  not inspected
      pragma Unreferenced (T);
      Long_Str  : constant String (1 .. 500) := [others => 'x'];
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type (String'("--value ") & Long_Str));
   begin
      Assert (Par.Is_Success (Parse_Res), "Long argument should parse");
   end Test_Very_Long_Argument;

   procedure Test_Special_Characters_In_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of a slash-bearing value; the token classification of llr_8_parse.1 is
      --  not inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--path /usr/local/bin"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Path with slashes should parse");
   end Test_Special_Characters_In_Value;

   procedure Test_Stdio_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of a lone dash; the stdio-marker classification is stated by no
      --  test-verified statement and llr_8_parse.1 covers option tokens
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("- file.txt"));
   begin
      Assert (Par.Is_Success (Parse_Res), "Stdio marker should parse as positional");
   end Test_Stdio_Marker;

   procedure Test_Quoted_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only parse success of a quoted value; the token classification of llr_8_parse.1 is not
      --  inspected
      pragma Unreferenced (T);
      Parse_Res : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("--message ""hello world"""));
   begin
      Assert (Par.Is_Success (Parse_Res), "Quoted value should parse");
   end Test_Quoted_Values;

   ---------------------------------------------------------------------------
   --  Test Case 10: Coverage Gap Tests
   ---------------------------------------------------------------------------

   type Coverage_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Coverage_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Coverage_Test_Case);

   procedure Test_Lexer_All_Token_Types (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parser_Error_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Context_All_Accessors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Registry_Edge_Cases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Execution_All_Statuses (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Coverage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Coverage Gap Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Coverage_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Lexer_All_Token_Types'Access, AUnit.Format ("Lexer produces all token types")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parser_Error_Recovery'Access, AUnit.Format ("Parser error recovery paths")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Context_All_Accessors'Access, AUnit.Format ("Context accessor coverage")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Registry_Edge_Cases'Access, AUnit.Format ("Registry edge cases")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Execution_All_Statuses'Access, AUnit.Format ("All execution status types")));
   end Register_Tests;

   procedure Test_Lexer_All_Token_Types (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only tokenize success and a non-empty token list per word; the short/long-option token
      --  kinds of llr_8_parse.1 are never checked
      pragma Unreferenced (T);
      Result : Lex.Tokenize_Result;
   begin
      --  Short option
      Result := Lex_Seam.Tokenize (To_String_Type ("-v"));
      Assert (Lex.Is_Success (Result), "Short option should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");

      --  Long option
      Result := Lex_Seam.Tokenize (To_String_Type ("--verbose"));
      Assert (Lex.Is_Success (Result), "Long option should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");

      --  Option with value
      Result := Lex_Seam.Tokenize (To_String_Type ("--port=8080"));
      Assert (Lex.Is_Success (Result), "Option with value should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");

      --  Positional argument
      Result := Lex_Seam.Tokenize (To_String_Type ("filename.txt"));
      Assert (Lex.Is_Success (Result), "Positional argument should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");

      --  Delimiter
      Result := Lex_Seam.Tokenize (To_String_Type ("--"));
      Assert (Lex.Is_Success (Result), "Delimiter should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");

      --  Stdio marker
      Result := Lex_Seam.Tokenize (To_String_Type ("-"));
      Assert (Lex.Is_Success (Result), "Stdio marker should tokenize");
      Assert (Tok.Length (Result.Tokens) >= 1, "Should have tokens");
   end Test_Lexer_All_Token_Types;

   procedure Test_Parser_Error_Recovery (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: pins the positional classification of a triple-dash word, which no test-verified statement
      --  specifies (llr_8_parse.1 defines short and long option tokens only)
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Par_Seam.Parse_String (To_String_Type ("---invalid"));
   begin
      --  A word whose third character is a dash is not a long-option token
      --  (llr_8_parse.1): the lexer/parser treat it as a positional argument,
      --  preserving the word rather than dropping it or raising.
      Assert (Par.Is_Success (Result), "a triple-dash word must parse as a positional, not an error");
      Assert (Result.Tree.Argument_Count = 1, "the positional must be preserved in the parse tree");
      Assert
        (AST.Get_Argument (Result.Tree, 1) = To_String_Type ("---invalid"),
         "the positional value must be the original word, got: " & As_UTF_8 (AST.Get_Argument (Result.Tree, 1)));
   end Test_Parser_Error_Recovery;

   procedure Test_Context_All_Accessors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: execution-context accessors; no test-verified requirement covers the accessor surface
      pragma Unreferenced (T);
      Ctx_Obj : constant Ctx.Execution_Context := Ctx.Create_Context;
   begin
      --  Test all context accessors
      Assert (Ctx.Get_Command_Id (Ctx_Obj) = Cmd.No_Command, "Empty context should have no command");
      Assert (not Ctx.Has_Command (Ctx_Obj), "Empty context should not have command");
      Assert (Ctx.Get_Phase (Ctx_Obj) = Ctx.Phase_Not_Started, "Initial phase should be Not_Started");
      Assert (not Ctx.Should_Exit (Ctx_Obj), "Should not exit initially");
      Assert (Ctx.Get_Exit_Code (Ctx_Obj) = 0, "Exit code should be 0 initially");
      Assert (not Ctx.Has_Error (Ctx_Obj), "Should not have error initially");
      Assert (Ctx.Option_Count (Ctx_Obj) = 0, "Should have no options initially");
   end Test_Context_All_Accessors;

   procedure Test_Registry_Edge_Cases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: empty-registry invariants; no test-verified requirement
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
   begin
      --  Empty registry
      Assert (Cmd.Command_Count (Registry) = 0, "New registry should be empty");
      Assert (not Cmd.Has_Root (Registry), "New registry should not have root");
      Assert (Cmd.Get_Root_Id (Registry) = Cmd.No_Command, "Root ID should be No_Command");
   end Test_Registry_Edge_Cases;

   procedure Test_Execution_All_Statuses (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only the No_Handler status value; the variant exit-code structure of llr_1_cmd.19 is not
      --  inspected
      pragma Unreferenced (T);
      Engine  : constant Exe.Execution_Engine := Exe.Create_Engine;
      Ctx_Obj : Ctx.Execution_Context;
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Result  : Exe.Execution_Result;
   begin
      --  Test Exec_No_Handler status
      Cmd.Path_Vectors.Append (Path, 1);
      Ctx_Obj := Ctx.Create_Context (1, Path);

      --  No handler registered, should get No_Handler status
      Aclida_Execution_Mirror.Execute_Checked (Engine, Ctx_Obj, Result);
      Assert (Result.Status = Exe.Exec_No_Handler, "Should get No_Handler status when no handler registered");
   end Test_Execution_All_Statuses;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new E2E_Workflow_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Subcommand_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Option_Parsing_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Mode_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Error_Integration_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validation_Integration_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Hooks_Middleware_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Edge_Case_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Coverage_Test_Case));
      return Result;
   end Suite;

end Aclida_Integration_Tests;
