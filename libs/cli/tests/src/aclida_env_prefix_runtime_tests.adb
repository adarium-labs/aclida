-------------------------------------------------------------------------------
--  Aclida_Env_Prefix_Runtime_Tests - Environment Prefix Runtime Binding (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification: see package spec for the coverage map.

with Aclida.UTF_8;
with Ada.Containers.Indefinite_Holders;
with Aclida.CLI.Native_Vectors;
with Aclida.Errors;
with Aclida_Integration_Support;
with Aclida_Registry_Test_Support;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida_Dump_Feed_Support;
with Aclida.CLI.Context;
with Aclida.CLI.Environment;
with Aclida.CLI.Errors;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Env_Prefix_Runtime_Tests is
   --  Record components that hold text assigned after the declaration: holders.
   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   function To_Latin_1 (Text : String) return String
   is (Text);

   package Args renames Aclida.CLI.Arguments;
   package Ar renames Aclida.CLI.Arity;
   package Env renames Aclida.CLI.Environment;
   package VS renames Aclida.CLI.Value_Source;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Errs renames Aclida.CLI.Errors;
   package Ctx renames Aclida.CLI.Context;
   package VP renames Aclida.CLI.Value_Providers;
   package Cmd renames Aclida.CLI.Command;
   package Ser renames Aclida.CLI.Command.Serialization;

   function Prefix_Options (Prefix : String) return Ser.Dump_Options is
      Options : Ser.Dump_Options;
   begin
      Ser.Set_Env_Prefix (Options, Prefix);
      return Options;
   end Prefix_Options;

   --  The document of a dump that must not report a provider exception.
   function Dump_Document (Input : Ser.Dump_Input) return Aclida.UTF_8.UTF_8_String is
      Doc     : Ser.Dump_Document;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      if not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome) then
         raise Program_Error with "the dump reported a provider exception";
      end if;
      return Ser.Value (Doc);
   end Dump_Document;

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   type Port_Number is range 0 .. 65_535;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   use type VS.Value_Source;
   use type Root.Exit_Code;

   --  Configured application prefix for every fixture in this suite (matches
   --  the prefix used by the example app and the other env suites).
   App_Prefix : constant String := "MYAPP";

   --  Test seam: the effective name as Aclida.UTF_8.UTF_8_String.
   function Resolve_Name
     (Long_Name, Prefix, Env_Name : String; Env_Is_Explicit : Boolean) return Aclida.UTF_8.UTF_8_String
   is (Env.Resolve_Effective_Name (Long_Name, Prefix, Env_Name, Env_Is_Explicit));

   ---------------------------------------------------------------------------
   --  Shared helpers (fixture + environment handling)
   ---------------------------------------------------------------------------

   --  1-based position of Pattern in a plain String (0 when absent).
   function Position_In (Text : String; Pattern : String) return Natural is
   begin
      return Ada.Strings.Fixed.Index (Text, Pattern);
   end Position_In;

   --  "Value" wrapped in JSON double quotes (dump-facet comparison helper).
   function Quoted (Value : String) return String is
   begin
      return '"' & Value & '"';
   end Quoted;

   --  Ensure an environment variable is absent (defensive: also clears any
   --  stale value left by an aborted earlier routine).
   procedure Ensure_Env_Absent (Name : String) is
   begin
      if Ada.Environment_Variables.Exists (Name) then
         Ada.Environment_Variables.Clear (Name);
      end if;
   end Ensure_Env_Absent;

   --  Teardown alias: every test removes the variables it touched so the
   --  process environment is restored to its pre-test state.
   procedure Clear_Env_Var (Name : String) is
   begin
      Ensure_Env_Absent (Name);
   end Clear_Env_Var;

   --  Build an argv vector from user tokens (no program-name slot).  All
   --  parameters default to empty, so Make_Argv with no arguments is the
   --  canonical "option absent from argv" input for the Run dispatch seam.
   function Make_Argv (T1 : String := ""; T2 : String := ""; T3 : String := "") return Aclida.CLI.Native_Vectors.Vector
   is
      V : Aclida.CLI.Native_Vectors.Vector;
   begin
      if T1 /= "" then
         Aclida.CLI.Native_Vectors.Append (V, T1);
      end if;
      if T2 /= "" then
         Aclida.CLI.Native_Vectors.Append (V, T2);
      end if;
      if T3 /= "" then
         Aclida.CLI.Native_Vectors.Append (V, T3);
      end if;
      return V;
   end Make_Argv;

   --  Recording handler used to prove that an env-attributed aggregate error
   --  aborts Run before command dispatch (the handler must never run).
   Handler_Invocations : Natural := 0;

   procedure Recording_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Invocations := Handler_Invocations + 1;
   end Recording_Handler;

   procedure Reset_Handler_Counter is
   begin
      Handler_Invocations := 0;
   end Reset_Handler_Counter;

   --  Root fixture with the recording handler attached.
   function Make_Recording_Root (Name_Str : String) return Root.Root_Command_Access is
   begin
      return
        Root.New_Root_Command
          (Name => Name_Str, Description => "Test application", Handler => Recording_Handler'Access);
   end Make_Recording_Root;

   --  Root fixture without a handler (help / dump / unit fixtures).
   function Make_Plain_Root (Name_Str : String) return Root.Root_Command_Access is
   begin
      return Root.New_Root_Command (Name => Name_Str, Description => "Test application", Handler => null);
   end Make_Plain_Root;

   ---------------------------------------------------------------------------
   --  Stub value provider (in-test, mirrors Aclida_Value_Providers_Tests)
   ---------------------------------------------------------------------------

   type Stub_Provider is new VP.Value_Provider with record
      Match_Name   : Text_Holders.Holder := Text_Holders.To_Holder ("");    --  empty = match any
      Canned_Value : Text_Holders.Holder := Text_Holders.To_Holder ("");
   end record;

   overriding
   function Name (Self : Stub_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Stub_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : Stub_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "env-prefix-stub";
   end Name;

   overriding
   function Lookup
     (Self : Stub_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
      Matches : constant Boolean := Self.Match_Name.Element = "" or else Self.Match_Name.Element = Long_Name;
   begin
      if not Matches then
         return VP.Make_Skipped;
      end if;
      return VP.Make_Found (Self.Canned_Value.Element);
   end Lookup;

   --  A provider that supplies a fixed non-ASCII text under a non-ASCII name (ADR-0045, U5e R5).
   Non_ASCII_Text : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   type Non_ASCII_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Non_ASCII_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Non_ASCII_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : Non_ASCII_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "pr" & Character'Val (16#C3#) & Character'Val (16#A9#);
   end Name;

   overriding
   function Lookup
     (Self : Non_ASCII_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Found (Non_ASCII_Text);
   end Lookup;

   --  The same non-ASCII-named provider, whose lookup fails: the failure diagnostic names it.
   type Failing_Non_ASCII_Provider is new Non_ASCII_Provider with null record;

   overriding
   function Lookup
     (Self : Failing_Non_ASCII_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Lookup
     (Self : Failing_Non_ASCII_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Failed (Aclida.Errors.Make_Error ("backend unreachable"));
   end Lookup;

   ---------------------------------------------------------------------------
   --  Suite 1: Runtime env binding — values and precedence (REQ-ENVPREF-001)
   ---------------------------------------------------------------------------

   type Runtime_Value_Binding_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Runtime_Value_Binding_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Runtime_Value_Binding_Test);

   --  @relation(REQ-ENVPREF-001)
   procedure Test_Env_Binds_Option_Absent_From_Argv (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Test_Cli_Value_Wins_Over_Env (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Test_Env_Value_Beats_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Test_No_Env_Variable_Falls_Through_To_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-B)
   procedure Test_Empty_Prefix_Disables_Env_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-F)
   procedure Test_Unset_Env_Leaves_Option_Unset (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Test_Provider_Skipped_After_Env_Binding (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Env_Binds_Non_ASCII_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Env_Binds_Malformed_Value_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Provider_Binds_Non_ASCII_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Provider_Non_ASCII_Name_In_Failure_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Runtime_Value_Binding_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env Prefix Runtime Binding: Values and Precedence (REQ-ENVPREF-001)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Runtime_Value_Binding_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Binds_Option_Absent_From_Argv'Access,
          AUnit.Format ("Prefix + env var present + option absent from argv: binds, Value_Source = Environment")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cli_Value_Wins_Over_Env'Access,
          AUnit.Format ("CLI value wins over env value; Value_Source = CLI")));  --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Value_Beats_Declared_Default'Access,
          AUnit.Format ("Env value beats the declared default; Value_Source = Environment")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Env_Variable_Falls_Through_To_Default'Access,
          AUnit.Format ("No env variable: default-count entity is stamped Default")));  --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Prefix_Disables_Env_Binding'Access,
          AUnit.Format ("Empty prefix: env never read, entity falls through to the Default slot")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unset_Env_Leaves_Option_Unset'Access,
          AUnit.Format ("Env variable unset: option remains Unset after the environment phase")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Skipped_After_Env_Binding'Access,
          AUnit.Format ("Env-filled entity is not consulted by registered value providers")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Binds_Non_ASCII_Value'Access,
          AUnit.Format ("A non-ASCII environment value is bound octet for octet")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Binds_Malformed_Value_Repaired'Access,
          AUnit.Format ("A malformed environment value is bound repaired (U+FFFD)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Binds_Non_ASCII_Value'Access,
          AUnit.Format ("A non-ASCII provider value is bound octet for octet")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Non_ASCII_Name_In_Failure_Diagnostic'Access,
          AUnit.Format ("A non-ASCII provider name is rendered octet for octet in its failure diagnostic")));
   --  @relation(REQ-ENVPREF-001)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Binds_Option_Absent_From_Argv (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3
      --@covers llr_18_env_prefix_binding.5
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "report-origin", Description => "Origin of the report");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "env-value-wins");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "Option absent from argv must be bound from the derived env var with Value_Source = Environment");
      Assert (String_Args.Has_Value (Opt), "Env-bound option must expose a typed value through the captured handle");
      Assert
        (String_Args.Get_Value (Opt) = "env-value-wins",
         "Env-bound option must carry the env var value 'env-value-wins'");

      Clear_Env_Var (Env_Var);
   end Test_Env_Binds_Option_Absent_From_Argv;

   --  -------------------------------------------------------------------------

   procedure Test_Cli_Value_Wins_Over_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.1 llr_20_shell.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "report-origin", Description => "Origin of the report");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv ("--report-origin", "cli-wins");
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "env-should-lose");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.CLI,
         "A CLI-supplied value must record Value_Source = CLI even when the env var is set");
      Assert (String_Args.Has_Value (Opt), "The CLI-bound option must expose its value through the typed accessors");
      Assert
        (String_Args.Get_Value (Opt) = "cli-wins",
         "The CLI value must win over the environment variable (FUNC-SHELL-002-C point 1)");

      Clear_Env_Var (Env_Var);
   end Test_Cli_Value_Wins_Over_Env;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Value_Beats_Declared_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3 llr_20_shell.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "report-origin", Description => "Origin of the report", Default => "default-origin");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "env-beats-default");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "Env-present entity must be stamped Environment, not left for the Default slot");
      Assert (String_Args.Has_Value (Opt), "The env-bound option must expose its value through the typed accessors");
      Assert (String_Args.Get_Value (Opt) = "env-beats-default", "Env value must beat the declared default value");

      Clear_Env_Var (Env_Var);
   end Test_Env_Value_Beats_Declared_Default;

   --  -------------------------------------------------------------------------

   procedure Test_No_Env_Variable_Falls_Through_To_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "report-origin", Description => "Origin of the report", Default => "default-origin");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Default, "Entity left Unset by CLI and environment must be stamped Default");
      Assert
        (String_Args.Has_Value (Opt),
         "The default-stamped entity must expose its declared default through the typed accessors");
      Assert
        (String_Args.Get_Value (Opt) = "default-origin",
         "Value must come from the declared default when no env variable exists");
   end Test_No_Env_Variable_Falls_Through_To_Default;

   --  -------------------------------------------------------------------------

   procedure Test_Empty_Prefix_Disables_Env_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      --  The variable below is exactly what a (wrong) derivation from the
      --  long name would produce; with the prefix left empty it must never
      --  be read.
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "report-origin", Description => "Origin of the report", Default => "fallback-origin");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "env-should-be-invisible");

      --  No Set_Env_Prefix call: derivation is disabled.
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Default,
         "With an empty prefix the environment phase must be a no-op: entity falls through to Default");
      Assert
        (String_Args.Has_Value (Opt),
         "The default-stamped entity must expose its declared default through the typed accessors");
      Assert
        (String_Args.Get_Value (Opt) = "fallback-origin",
         "With an empty prefix the env variable must never be read (derivation disabled)");

      Clear_Env_Var (Env_Var);
   end Test_Empty_Prefix_Disables_Env_Binding;

   --  -------------------------------------------------------------------------

   procedure Test_Unset_Env_Leaves_Option_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "report-origin", Description => "Origin of the report");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Unset,
         "An unset (absent) env variable must leave the entity Unset (FUNC-SHELL-002-F treated as not provided)");
      Assert (not Args.Is_Set (Opt), "Is_Set must be False when neither CLI nor env supplied the value");
   end Test_Unset_Env_Leaves_Option_Unset;

   --  -------------------------------------------------------------------------

   procedure Test_Provider_Skipped_After_Env_Binding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3 llr_20_shell.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_PROVIDER_CHECK";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "provider-check", Description => "Provider gating probe");
      P       : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Match_Name   => Text_Holders.To_Holder ("provider-check"),
           Canned_Value => Text_Holders.To_Holder ("from-provider"));
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "from-environment");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, P'Unchecked_Access);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      --  The environment phase fills the entity first; the Unset gate must
      --  keep the Configuration_Provider slot from touching it.
      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "Env-filled entity must keep Value_Source = Environment (provider slot skipped)");
      Assert
        (String_Args.Has_Value (Opt), "The environment-bound option must expose its value through the typed accessors");
      Assert
        (String_Args.Get_Value (Opt) = "from-environment",
         "Provider must not overwrite the environment-bound value ('from-environment' is expected)");

      Clear_Env_Var (Env_Var);
   end Test_Provider_Skipped_After_Env_Binding;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Binds_Non_ASCII_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_REPORT_ORIGIN";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "report-origin", Description => "Origin of the report");
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, Non_ASCII_Text);
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);
      Code := Root.Run (App, Make_Argv);
      pragma Unreferenced (Code);
      Assert (Args.Get_Value_Source (Opt) = VS.Environment, "the option is bound from the environment");
      Assert (String_Args.Get_Value (Opt) = Non_ASCII_Text, "the non-ASCII value is bound octet for octet");
      Clear_Env_Var (Env_Var);
   end Test_Env_Binds_Non_ASCII_Value;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Binds_Malformed_Value_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the repair of a malformed environment value is not stated by a requirement
      pragma Unreferenced (T);
      Env_Var  : constant String := "MYAPP_REPORT_ORIGIN";
      App      : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt      : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "report-origin", Description => "Origin of the report");
      Repaired : constant String :=
        "ab" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "c";
      Code     : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "ab" & Character'Val (16#FF#) & "c");
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);
      Code := Root.Run (App, Make_Argv);
      pragma Unreferenced (Code);
      Assert (Args.Get_Value_Source (Opt) = VS.Environment, "the option is bound from the environment");
      Assert (String_Args.Get_Value (Opt) = Repaired, "the ill-formed byte is bound as U+FFFD");
      Clear_Env_Var (Env_Var);
   end Test_Env_Binds_Malformed_Value_Repaired;

   --  -------------------------------------------------------------------------

   procedure Test_Provider_Binds_Non_ASCII_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "provider-text", Description => "Provider text probe");
      P    : aliased Non_ASCII_Provider;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Make_Argv);
      pragma Unreferenced (Code);
      Assert (Args.Get_Value_Source (Opt) = VS.Configuration_Provider, "the option is bound from the provider");
      Assert (String_Args.Get_Value (Opt) = Non_ASCII_Text, "the non-ASCII provider value is bound octet for octet");
   end Test_Provider_Binds_Non_ASCII_Value;

   --  -------------------------------------------------------------------------

   procedure Test_Provider_Non_ASCII_Name_In_Failure_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.15
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "provider-text", Description => "Provider text probe");
      P   : aliased Failing_Non_ASCII_Provider;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      declare
         Run      : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "");
         Expected : constant String :=
           "the configuration provider 'pr"
           & Character'Val (16#C3#)
           & Character'Val (16#A9#)
           & "' failed for '--provider-text'";
      begin
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, Expected) > 0,
            "the failure diagnostic names the provider octet for octet: " & Run.Stderr);
      end;
   end Test_Provider_Non_ASCII_Name_In_Failure_Diagnostic;

   ---------------------------------------------------------------------------
   --  Suite 2: Runtime env binding — entity classes and value edges
   --           (REQ-ENVPREF-001; functional subset tags on procedures)
   ---------------------------------------------------------------------------

   type Runtime_Entity_Binding_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Runtime_Entity_Binding_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Runtime_Entity_Binding_Test);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-A) @relation(FUNC-SHELL-002-B)
   procedure Test_Explicit_Env_Name_Wins_Over_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-F)
   procedure Test_Empty_Env_Skipped_Without_Allow_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-F)
   procedure Test_Empty_Env_Bound_With_Allow_Empty_Env (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-D)
   procedure Test_Malformed_Env_Value_Yields_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-D) @relation(FUNC-SHELL-002-G)
   procedure Test_Sensitive_Malformed_Env_Redacts_Value (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-H)
   procedure Test_Variadic_Env_Value_Splits_On_Colon (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_Shell_002H_AC4_Repeatable_Delimited_Elements (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-030)
   procedure Test_Shell_002H_AC5_Declared_Delimiters_Split (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-SHELL-002-H) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_Shell_002H_AC6_Single_Delimited_Arity_Violation (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001)
   procedure Test_Env_Presence_Sets_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001)
   procedure Test_Unset_Env_Leaves_Flag_Unset (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-B)
   procedure Test_Named_Positional_Binds_From_Env (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-001) @relation(FUNC-ENV-004)
   procedure Test_Standalone_Env_Entity_Explicit_Name_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Runtime_Entity_Binding_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env Prefix Runtime Binding: Entity Classes and Value Edges (REQ-ENVPREF-001)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Runtime_Entity_Binding_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Explicit_Env_Name_Wins_Over_Derivation'Access,
          AUnit.Format ("Explicit Set_Env_Name wins over prefix derivation at runtime")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Env_Skipped_Without_Allow_Empty'Access,
          AUnit.Format ("Env set to empty string: entity treated as unset without Allow_Empty_Env")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Env_Bound_With_Allow_Empty_Env'Access,
          AUnit.Format ("Env set to empty string: binds '' with Allow_Empty_Env opt-in, Value_Source = Environment")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Malformed_Env_Value_Yields_Usage_Error'Access,
          AUnit.Format ("Malformed env value: aggregate error, Exit_Usage_Error, handler not dispatched")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Sensitive_Malformed_Env_Redacts_Value'Access,
          AUnit.Format ("Sensitive option with malformed env value: env name reported, raw value never revealed")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Variadic_Env_Value_Splits_On_Colon'Access,
          AUnit.Format ("Variadic option: env value 'a:b:c' decodes to three values in order")));
      --  @relation(FUNC-SHELL-002-H)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shell_002H_AC4_Repeatable_Delimited_Elements'Access,
          AUnit.Format ("002-H AC4: APP_TAGS=a,b:c Repeatable delimited: occurrences [a, b] and [c]")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shell_002H_AC5_Declared_Delimiters_Split'Access,
          AUnit.Format ("002-H AC5: APP_TAGS=a;b and a,,b split on the declared ',;'")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shell_002H_AC6_Single_Delimited_Arity_Violation'Access,
          AUnit.Format ("002-H AC6: APP_PAIR=a,b:c Single exactly 2: three values, arity violation")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Presence_Sets_Flag'Access,
          AUnit.Format ("Flag with env var present: Is_Set = True, Value_Source = Environment")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unset_Env_Leaves_Flag_Unset'Access,
          AUnit.Format ("Flag with env var absent: stays unset")));  --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Named_Positional_Binds_From_Env'Access,
          AUnit.Format ("Named positional Argument: bound from the prefix-derived env name")));
      --  @relation(REQ-ENVPREF-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Standalone_Env_Entity_Explicit_Name_Only'Access,
          AUnit.Format ("Standalone env entities: explicit-name-only binding preserved under a configured prefix")));
   --  @relation(REQ-ENVPREF-001)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Explicit_Env_Name_Wins_Over_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Env_Var_Explicit : constant String := "APP_TOKEN";
      Env_Var_Derived  : constant String := "MYAPP_ACLIDA_TOKEN";
      App              : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt              : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "aclida-token", Description => "Authentication token");
      Argv             : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code             : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var_Explicit);
      Ensure_Env_Absent (Env_Var_Derived);
      Ada.Environment_Variables.Set (Env_Var_Explicit, "explicit-binding");
      Ada.Environment_Variables.Set (Env_Var_Derived, "derived-should-lose");

      Args.Set_Env_Name (Opt.all, Env_Var_Explicit);
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert (Args.Is_Env_Explicit (Opt), "Set_Env_Name must mark the mapping explicit (derivation skipped)");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "Runtime must bind through the explicit env var and stamp Value_Source = Environment");
      Assert
        (String_Args.Get_Value (Opt) = "explicit-binding",
         "Runtime must read APP_TOKEN ('explicit-binding'), not the derived MYAPP_ACLIDA_TOKEN");

      Clear_Env_Var (Env_Var_Explicit);
      Clear_Env_Var (Env_Var_Derived);
   end Test_Explicit_Env_Name_Wins_Over_Derivation;

   --  -------------------------------------------------------------------------

   procedure Test_Empty_Env_Skipped_Without_Allow_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_SKIP_ME";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "skip-me", Description => "Empty-env entity without opt-in", Default => "default-kept");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "");   --  set, but to the empty string

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Default,
         "An empty env value without Allow_Empty_Env must be treated as unset (falls through to Default)");
      Assert
        (String_Args.Has_Value (Opt),
         "The default-stamped entity must expose its declared default through the typed accessors");
      Assert
        (String_Args.Get_Value (Opt) = "default-kept",
         "The declared default must survive an empty env value (FUNC-SHELL-002-F)");

      Clear_Env_Var (Env_Var);
   end Test_Empty_Env_Skipped_Without_Allow_Empty;

   --  -------------------------------------------------------------------------

   procedure Test_Empty_Env_Bound_With_Allow_Empty_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_KEEP_ME";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "keep-me", Description => "Empty-env entity with opt-in");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "");

      Args.Set_Allow_Empty_Env (Opt.all, True);
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment,
         "With Allow_Empty_Env the empty env value must bind and stamp Value_Source = Environment");
      Assert (String_Args.Has_Value (Opt), "The empty-string value must be stored (a String option accepts it)");
      Assert
        (String_Args.Get_Value (Opt) = "",
         "The bound value must be the empty string (FUNC-ENV-004-mirrored behaviour)");

      Clear_Env_Var (Env_Var);
   end Test_Empty_Env_Bound_With_Allow_Empty_Env;

   --  -------------------------------------------------------------------------

   procedure Test_Malformed_Env_Value_Yields_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_ACLIDA_PORT";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "aclida-port", Description => "Port to listen on");
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Reset_Handler_Counter;
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "abc");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);

      Assert
        (Code = Root.Exit_Usage_Error,
         "A malformed env value must reach the aggregate exit path and report Exit_Usage_Error");
      Assert
        (Handler_Invocations = 0, "The aggregated env error must abort Run before the command handler is dispatched");
      Assert (not Args.Is_Set (Opt), "A malformed env value must never be bound to the entity (no silent acceptance)");
      Assert (Args.Get_Value_Source (Opt) = VS.Unset, "After a failed env binding the entity must remain Unset");

      Clear_Env_Var (Env_Var);
   end Test_Malformed_Env_Value_Yields_Usage_Error;

   --  -------------------------------------------------------------------------

   procedure Test_Sensitive_Malformed_Env_Redacts_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3 llr_20_shell.7
      pragma Unreferenced (T);
      Env_Var   : constant String := "MYAPP_ACLIDA_SECRET";
      Raw_Bad   : constant String := "abc";
      App       : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt       : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "aclida-secret", Description => "Sensitive numeric secret");
      Argv      : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code      : Root.Exit_Code;
      --  Single-point-of-truth effective name for the message contract check
      --  below (the same name the runtime binder resolves and reports).
      Effective : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "aclida-secret", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
   begin
      Reset_Handler_Counter;
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, Raw_Bad);

      Args.Set_Sensitive (Opt.all, True);
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);

      --  Run-level behaviour: the invalid sensitive value must fail the run
      --  before dispatch, exactly like the non-sensitive case.
      Assert
        (Code = Root.Exit_Usage_Error, "Malformed env value on a SENSITIVE option must still report Exit_Usage_Error");
      Assert
        (Handler_Invocations = 0, "The redacted env error must abort Run before the command handler is dispatched");

      --  Message contract (FUNC-SHELL-002-G / REQ-ENVPREF-001 "Sensitive
      --  entities follow the redaction rules of FUNC-SHELL-002-G"): the
      --  env-attributed diagnostic names the variable, never the raw value.
      --  Run's stderr sink is not byte-capturable in-process (see
      --  Aclida_Help_Tests dispatch-bypass suite), so the redaction rule is
      --  pinned through the public error surface the binder routes into the
      --  aggregate — mirroring Aclida_Env_Mapping_Tests redaction assertions.
      declare
         Reported  : constant Errs.CLI_Error :=
           Errs.Invalid_Env_Value_Error
             (Argument_Name => "aclida-secret",
              Env_Name      => Effective,
              Value         => Raw_Bad,
              Expected_Type => "integer",
              Sensitive     => True);
         Formatted : constant String := Errs.Format_Error (Reported);
      begin
         Assert
           (Position_In (Formatted, Env_Var) > 0,
            "The env-attributed error must name the environment variable " & Env_Var);
         Assert
           (Position_In (Formatted, Raw_Bad) = 0,
            "The env-attributed error must NOT contain the raw sensitive value 'abc'");
      end;

      Clear_Env_Var (Env_Var);
   end Test_Sensitive_Malformed_Env_Redacts_Value;

   --  -------------------------------------------------------------------------

   procedure Test_Variadic_Env_Value_Splits_On_Colon (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3 llr_20_shell.8
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_POST_TAGS";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "post-tags", Description => "Tags for the post", Arity_In => Ar.One_Plus);
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "alpha:beta:gamma");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Environment, "Variadic env binding must stamp Value_Source = Environment");
      Assert
        (String_Args.Value_Count (Opt) = 3,
         "Env value 'alpha:beta:gamma' must decode to exactly three logical values (':' delimiter)");
      Assert (String_Args.Get_Value_At (Opt, 1) = "alpha", "Decoded value 1 must preserve source order: 'alpha'");
      Assert (String_Args.Get_Value_At (Opt, 2) = "beta", "Decoded value 2 must preserve source order: 'beta'");
      Assert (String_Args.Get_Value_At (Opt, 3) = "gamma", "Decoded value 3 must preserve source order: 'gamma'");

      Clear_Env_Var (Env_Var);
   end Test_Variadic_Env_Value_Splits_On_Colon;

   --  -------------------------------------------------------------------------
   --  FUNC-SHELL-002-H amendment (ADR-0031): declared delimiters run AFTER
   --  the ':' decoding, on each decoded element, empty fields kept.

   --  The values bound to a string handle joined with ", " (tags image).
   function Joined_From (Opt : Args.Argument_Access; I : Positive) return Aclida.UTF_8.UTF_8_String
   is (String_Args.Get_Value_At (Opt, I)
       & (if I < String_Args.Value_Count (Opt) then ", " & Joined_From (Opt, I + 1) else ""))
   with Pre => I <= String_Args.Value_Count (Opt);

   --  No accumulator: a recursive expression, so no variable is constrained by a
   --  previous step's length (the former Result & ... loop).
   function Joined_Values (Opt : Args.Argument_Access) return String
   is (To_Latin_1 (if String_Args.Value_Count (Opt) = 0 then "" else Joined_From (Opt, 1)));

   --  AC4: APP_TAGS=a,b:c on a Repeatable option with delimiter ',' and
   --  arity 1 or more: occurrences [a, b] and [c]; the handler sees a, b, c.
   procedure Test_Shell_002H_AC4_Repeatable_Delimited_Elements (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_TAGS";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "tags",
           Description => "Tags",
           Arity_In    => Ar.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
      Code    : Root.Exit_Code;
   begin
      Reset_Handler_Counter;
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "a,b:c");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Make_Argv);

      Assert (Code = Root.Exit_Success, "002-H AC4: the run succeeds (each element is one valid occurrence)");
      Assert (Handler_Invocations = 1, "002-H AC4: the handler runs");
      Assert
        (Joined_Values (Opt) = "a, b, c",
         "002-H AC4: ':' decoding then ',' splitting gives 'a, b, c', got '" & Joined_Values (Opt) & "'");
      Assert (Args.Get_Value_Source (Opt) = VS.Environment, "002-H AC4: the values come from the environment");

      Clear_Env_Var (Env_Var);
   end Test_Shell_002H_AC4_Repeatable_Delimited_Elements;

   --  AC5: APP_TAGS=a;b on an option declaring ',;': two values a, b;
   --  APP_TAGS=a,,b: three values a, "", b.
   procedure Test_Shell_002H_AC5_Declared_Delimiters_Split (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_TAGS";

      function New_Tags return Args.Argument_Access
      is (String_Args.Create_Option
            (Long_Name => "tags", Description => "Tags", Arity_In => Ar.One_Plus, Delimiters => ",;"));
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "a;b");
      declare
         App  : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
         Opt  : constant Args.Argument_Access := New_Tags;
         Code : Root.Exit_Code;
      begin
         Reset_Handler_Counter;
         Root.Set_Env_Prefix (App, App_Prefix);
         Root.Add_Option (App, Opt);
         Code := Root.Run (App, Make_Argv);
         Assert (Code = Root.Exit_Success, "002-H AC5 a;b: the run succeeds");
         Assert (String_Args.Value_Count (Opt) = 2, "002-H AC5 a;b: two values");
         Assert (Joined_Values (Opt) = "a, b", "002-H AC5 a;b: values 'a, b', got '" & Joined_Values (Opt) & "'");
         Assert (Args.Get_Value_Source (Opt) = VS.Environment, "002-H AC5: the values come from the environment");
      end;

      Ada.Environment_Variables.Set (Env_Var, "a,,b");
      declare
         App  : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
         Opt  : constant Args.Argument_Access := New_Tags;
         Code : Root.Exit_Code;
      begin
         Reset_Handler_Counter;
         Root.Set_Env_Prefix (App, App_Prefix);
         Root.Add_Option (App, Opt);
         Code := Root.Run (App, Make_Argv);
         Assert (Code = Root.Exit_Success, "002-H AC5 a,,b: the run succeeds");
         Assert (String_Args.Value_Count (Opt) = 3, "002-H AC5 a,,b: three values (empty field kept)");
         Assert (String_Args.Get_Value_At (Opt, 1) = "a", "002-H AC5 a,,b: value 1 is 'a'");
         Assert (String_Args.Get_Value_At (Opt, 2) = "", "002-H AC5 a,,b: value 2 is ''");
         Assert (String_Args.Get_Value_At (Opt, 3) = "b", "002-H AC5 a,,b: value 3 is 'b'");
      end;

      Clear_Env_Var (Env_Var);
   end Test_Shell_002H_AC5_Declared_Delimiters_Split;

   --  AC6: APP_PAIR=a,b:c on a Single option with delimiter ',' and arity
   --  exactly 2: three values in one occurrence, arity violation (usage
   --  error, no handler, nothing bound).
   procedure Test_Shell_002H_AC6_Single_Delimited_Arity_Violation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.8
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_PAIR";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "pair",
           Description => "Pair",
           Arity_In    => Ar.Exactly (2),
           Delimiters  => ",",
           Occurrences => Args.Single);
      Code    : Root.Exit_Code;
   begin
      Reset_Handler_Counter;
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "a,b:c");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Opt);

      Code := Root.Run (App, Make_Argv);

      Assert (Code = Root.Exit_Usage_Error, "002-H AC6: three values in the one occurrence is a usage error");
      Assert (Handler_Invocations = 0, "002-H AC6: the arity violation aborts Run before the handler");

      Clear_Env_Var (Env_Var);
   end Test_Shell_002H_AC6_Single_Delimited_Arity_Violation;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Presence_Sets_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var  : constant String := "MYAPP_WEBHOOK";
      App      : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Flag_Hdl : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "webhook", Description => "Enable the webhook");
      Argv     : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code     : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "true");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Flag (App, Flag_Hdl);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert
        (Args.Is_Set (Flag_Hdl), "A present env variable must switch the flag on (presence semantics, value ignored)");
      Assert (Args.Get_Flag (Flag_Hdl), "The flag value must be True after the env presence binding");
      Assert
        (Args.Get_Value_Source (Args.To_Argument_Access (Flag_Hdl)) = VS.Environment,
         "Env-bound flag must record Value_Source = Environment");

      Clear_Env_Var (Env_Var);
   end Test_Env_Presence_Sets_Flag;

   --  -------------------------------------------------------------------------

   procedure Test_Unset_Env_Leaves_Flag_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.3
      pragma Unreferenced (T);
      Env_Var  : constant String := "MYAPP_QUIET_MODE";
      App      : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Flag_Hdl : constant Args.Flag_Access := Args.New_Flag (Long_Name => "quiet-mode", Description => "Reduce output");
      Argv     : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code     : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Flag (App, Flag_Hdl);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      Assert (not Args.Is_Set (Flag_Hdl), "With the env variable absent the flag must stay unset");
      --  ADR-0043 D17: a flag carries a declared default, so an env-absent
      --  flag reports Value_Source = Default and stays unset.
      Assert
        (Args.Get_Value_Source (Args.To_Argument_Access (Flag_Hdl)) = VS.Default,
         "An env-absent flag takes the Default source (ADR-0043 D17)");
   end Test_Unset_Env_Leaves_Flag_Unset;

   --  -------------------------------------------------------------------------

   procedure Test_Named_Positional_Binds_From_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2
      pragma Unreferenced (T);
      Env_Var : constant String := "MYAPP_LOG_DIR";
      App     : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      Pos     : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "log-dir", Description => "Directory for logs", Arity_In => Args.Optional_Single_Arity);
      Argv    : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code    : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var);
      Ada.Environment_Variables.Set (Env_Var, "/var/log/aclida");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Argument (App, Pos);

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      --  REQ-ENVPREF-001: the environment phase processes "every Option,
      --  Argument, and Flag entity still Unset after command-line binding".
      --  A NAMED positional resolves its effective env name from its name.
      Assert
        (Args.Get_Value_Source (Pos) = VS.Environment,
         "Named positional arguments must participate in the env binding phase");
      Assert
        (String_Args.Has_Value (Pos), "Env-bound positional must expose a typed value through the captured handle");
      Assert
        (String_Args.Get_Value (Pos) = "/var/log/aclida", "Env-bound positional must carry the derived env var value");

      Clear_Env_Var (Env_Var);
   end Test_Named_Positional_Binds_From_Env;

   --  -------------------------------------------------------------------------

   procedure Test_Standalone_Env_Entity_Explicit_Name_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.5
      pragma Unreferenced (T);
      --  Entity-class exclusion (REQ-ENVPREF-001 closure bullet): standalone
      --  Environment_Variable entities keep their explicit-name-only binding;
      --  prefix derivation SHALL NOT apply to them.
      Env_Var_Standalone   : constant String := "ACLIDA_STANDALONE_VAR";
      Env_Var_Shared       : constant String := "MYAPP_WEBHOOK_URL";
      App                  : constant Root.Root_Command_Access := Make_Recording_Root ("myapp");
      --  An option whose prefix-derivation WOULD collide with the standalone
      --  entity registered below.
      Webhook_Opt          : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "webhook-url", Description => "Webhook endpoint");
      --  Standalone with a name NO derivation from this fixture can produce.
      Standalone_Simple    : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => Env_Var_Standalone, Arity_In => Args.Optional_Single_Arity);
      --  Standalone whose explicit name EQUALS the option's derived name.
      Standalone_Collision : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => Env_Var_Shared, Arity_In => Args.Optional_Single_Arity);
      Argv                 : constant Aclida.CLI.Native_Vectors.Vector := Make_Argv;
      Code                 : Root.Exit_Code;
   begin
      Ensure_Env_Absent (Env_Var_Standalone);
      Ensure_Env_Absent (Env_Var_Shared);
      Ada.Environment_Variables.Set (Env_Var_Standalone, "standalone-value");
      Ada.Environment_Variables.Set (Env_Var_Shared, "shared-value");

      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Webhook_Opt);
      Root.Add_Environment_Variable (App, Standalone_Simple);
      Root.Add_Environment_Variable (App, Standalone_Collision);

      Assert (Root.Get_Env_Entity_Count (App) = 2, "Both standalone entities must be registered");

      Code := Root.Run (App, Argv);
      pragma Unreferenced (Code);

      --  Standalone A: bound from its explicit name, which no derivation
      --  from this fixture could produce — proof that the explicit-name-only
      --  binding path is unchanged under a configured prefix (the entity-
      --  class exclusion of REQ-ENVPREF-001).  Typed value availability is
      --  the FUNC-ENV-013 handler-context contract.
      Assert
        (Args.Is_Set (Standalone_Simple),
         "Standalone entity must be bound (Is_Set = True) from its explicit environment variable");
      Assert
        (String_Args.Has_Value (Standalone_Simple),
         "Bound standalone entity must expose its value through the typed accessors (FUNC-ENV-013)");
      Assert
        (String_Args.Get_Value (Standalone_Simple) = "standalone-value",
         "Standalone entity value must come from its explicit variable");
      --  Standalone B: same variable as the option's derived name; the
      --  standalone still binds through ITS explicit registration.
      Assert
        (Args.Is_Set (Standalone_Collision),
         "Colliding standalone entity must keep binding from its explicit name under the prefix");
      Assert
        (String_Args.Has_Value (Standalone_Collision),
         "Colliding standalone entity must expose its value through the typed accessors");
      Assert
        (String_Args.Get_Value (Standalone_Collision) = "shared-value",
         "Colliding standalone entity value must come from the shared variable");
      --  The option, by contrast, resolves its name through derivation and
      --  is bound by the option-bound phase (the two surfaces coexist).
      Assert
        (Args.Get_Value_Source (Webhook_Opt) = VS.Environment,
         "The option must bind through the derived name while the standalone keeps its explicit path");
      Assert
        (String_Args.Has_Value (Webhook_Opt),
         "The derived-bound option must expose its value through the typed accessors");
      Assert
        (String_Args.Get_Value (Webhook_Opt) = "shared-value",
         "The option's derived binding must read the same variable's value");

      --  Value-source stamps (asserted after the value chain so an aborted
      --  earlier assert keeps the typed reads unreachable).
      Assert
        (Args.Get_Value_Source (Standalone_Simple) = VS.Environment,
         "Standalone entity bound from a present variable must record Value_Source = Environment");
      Assert
        (Args.Get_Value_Source (Standalone_Collision) = VS.Environment,
         "Colliding standalone entity must record Value_Source = Environment");

      Clear_Env_Var (Env_Var_Standalone);
      Clear_Env_Var (Env_Var_Shared);
   end Test_Standalone_Env_Entity_Explicit_Name_Only;

   ---------------------------------------------------------------------------
   --  Suite 3: Single source of truth (REQ-ENVPREF-002)
   ---------------------------------------------------------------------------

   type Single_Source_Of_Truth_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Single_Source_Of_Truth_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Single_Source_Of_Truth_Test);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-E)
   procedure Test_Help_Annotation_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-E)
   procedure Test_Env_Section_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Non_ASCII_Prefix_Derives_Variable_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(REQ-IRJSON-006)
   procedure Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Explicit_Wins_Unit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Empty_Prefix_Disabled_Unit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Empty_Long_Name_Disabled_Unit (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-ENVPREF-002) @relation(FUNC-SHELL-002-B)
   procedure Test_Resolve_Derivation_Rules_Unit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Single_Source_Of_Truth_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env Prefix Single Source of Truth (REQ-ENVPREF-002)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Single_Source_Of_Truth_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Annotation_Matches_Resolve_Effective_Name'Access,
          AUnit.Format ("Help [env: NAME] annotation equals Resolve_Effective_Name output")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Section_Matches_Resolve_Effective_Name'Access,
          AUnit.Format ("Environment Variables section lists the effective names for explicit + derived mappings")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Prefix_Derives_Variable_Name'Access,
          AUnit.Format ("A non-ASCII prefix round-trips and derives the displayed variable name")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name'Access,
          AUnit.Format ("IR dump x-aclida-env facets equal Resolve_Effective_Name results (explicit + derived)")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Explicit_Wins_Unit'Access,
          AUnit.Format ("Resolve_Effective_Name: explicit name wins (also with an empty prefix)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Empty_Prefix_Disabled_Unit'Access,
          AUnit.Format ("Resolve_Effective_Name: empty prefix yields "" when not explicit")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Empty_Long_Name_Disabled_Unit'Access,
          AUnit.Format ("Resolve_Effective_Name: empty long name yields "" when not explicit")));
      --  @relation(REQ-ENVPREF-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Derivation_Rules_Unit'Access,
          AUnit.Format ("Resolve_Effective_Name: derivation upper-cases and replaces '-' with '_' under the prefix")));
   --  @relation(REQ-ENVPREF-002)
   end Register_Tests;

   --  -------------------------------------------------------------------------

   procedure Test_Help_Annotation_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7
      pragma Unreferenced (T);
      App               : constant Root.Root_Command_Access := Make_Plain_Root ("myapp");
      Derived_Opt       : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output-dir", Description => "Output directory");
      Explicit_Opt      : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "aclida-token",
           Description     => "Authentication token",
           Env_Name        => "APP_TOKEN",
           Env_Is_Explicit => True);
      --  Expected annotations computed through the shared resolution function
      --  itself (REQ-ENVPREF-002 surface (b): help renders what it resolves).
      Effective_Derived : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "output-dir", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
   begin
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Derived_Opt);
      Root.Add_Option (App, Explicit_Opt);

      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         --  Pin the derivation shape once, then require the annotation to
         --  show exactly the function's result.
         Assert
           (To_Latin_1 (Effective_Derived) = "MYAPP_OUTPUT_DIR",
            "Resolve_Effective_Name must derive PREFIX_UPPER_LONG from 'output-dir' plus 'MYAPP'");
         Assert
           (Position_In (Help_Text, "[env: MYAPP_OUTPUT_DIR]") > 0,
            "Help annotation for the derived mapping must show [env: MYAPP_OUTPUT_DIR]");
         Assert
           (Position_In (Help_Text, "[env: APP_TOKEN]") > 0,
            "Help annotation for the explicit mapping must show the explicit name [env: APP_TOKEN]");
      end;
   end Test_Help_Annotation_Matches_Resolve_Effective_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Env_Section_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Make_Plain_Root ("myapp");
      Derived_Opt        : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output-dir", Description => "Output directory");
      Explicit_Opt       : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "aclida-token",
           Description     => "Authentication token",
           Env_Name        => "APP_TOKEN",
           Env_Is_Explicit => True);
      --  The names the section pass must display, through the shared
      --  resolution function (REQ-ENVPREF-002 surface (b), FUNC-HELP-010).
      Effective_Derived  : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "output-dir", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
      Effective_Explicit : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name
          (Long_Name => "aclida-token", Prefix => App_Prefix, Env_Name => "APP_TOKEN", Env_Is_Explicit => True);
   begin
      Root.Set_Env_Prefix (App, App_Prefix);
      Root.Add_Option (App, Derived_Opt);
      Root.Add_Option (App, Explicit_Opt);
      Root.Set_Env_Section_In_Help (App, True);
      Root.Set_Show_Option_Env_In_Env_Section (App, True);

      declare
         Help_Text   : constant String := Root.Generate_Help (App);
         Section_Pos : constant Natural := Position_In (Help_Text, "Environment variables:");
      begin
         Assert (Section_Pos > 0, "The Environment variables section must be rendered when enabled");
         --  Slice from the section header onward: option-linked names
         --  appearing HERE are produced by the section's option pass (the
         --  [env: ...] annotations live in the earlier Options section).
         declare
            Section_Tail : constant String := Help_Text (Section_Pos .. Help_Text'Last);
         begin
            Assert
              (Position_In (Section_Tail, To_Latin_1 (Effective_Derived)) > 0,
               "The option pass must list the Resolve_Effective_Name result for --output-dir (MYAPP_OUTPUT_DIR)");
            Assert
              (Position_In (Section_Tail, To_Latin_1 (Effective_Explicit)) > 0,
               "The option pass must list the Resolve_Effective_Name result for --aclida-token (APP_TOKEN)");
            Assert
              (Position_In (Section_Tail, "--output-dir") > 0,
               "The section entry must reference the option target --output-dir");
         end;
      end;
   end Test_Env_Section_Matches_Resolve_Effective_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Non_ASCII_Prefix_Derives_Variable_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.6
      pragma Unreferenced (T);
      --  "café ✓", as the octets of its UTF-8 encoding.
      Prefix : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      App    : constant Root.Root_Command_Access := Make_Plain_Root ("myapp");
      Opt    : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output-dir", Description => "Output directory");
   begin
      Root.Set_Env_Prefix (App, Prefix);
      Root.Add_Option (App, Opt);
      Assert (Root.Get_Env_Prefix (App) = Prefix, "The prefix octets must round-trip");
      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         Assert
           (Position_In (Help_Text, "[env: " & Prefix & "_OUTPUT_DIR]") > 0,
            "The help annotation must show the variable derived from the non-ASCII prefix");
      end;
   end Test_Non_ASCII_Prefix_Derives_Variable_Name;

   --  -------------------------------------------------------------------------

   procedure Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.8
      pragma Unreferenced (T);
      Reg_Holder      : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg             : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C          : constant Cmd.Command := Cmd.Make_Root_Command ("svc", "Service application");
      Root_Id         : Cmd.Command_Id;
      Explicit_Opt    : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "aclida-token",
           Description     => "Authentication token",
           Env_Name        => "APP_TOKEN",
           Env_Is_Explicit => True);
      Derived_Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "database-url", Description => "Database URL");
      --  Expected facets computed through the shared function (never golden
      --  bytes — the guard is cross-surface agreement, REQ-ENVPREF-002 (c)).
      Expect_Explicit : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name
          (Long_Name => "aclida-token", Prefix => App_Prefix, Env_Name => "APP_TOKEN", Env_Is_Explicit => True);
      Expect_Derived  : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "database-url", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);

      declare
         Input : Ser.Dump_Input;
         Doc   : Text_Holders.Holder;
      begin
         Input := Ser.Make_Dump_Input (Reg, Root_Id, Prefix_Options (App_Prefix));
         Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, Explicit_Opt);
         Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, Derived_Opt);
         Doc := Text_Holders.To_Holder (Dump_Document (Input));

         --  Explicit mappings are emitted unchanged through the dump too.
         Assert
           (To_Latin_1 (Expect_Explicit) = "APP_TOKEN",
            "Resolve_Effective_Name must return the explicit name APP_TOKEN unchanged");
         Assert
           (Position_In (To_Latin_1 (Doc.Element), Quoted ("APP_TOKEN")) > 0,
            "The dump's x-aclida-env facet for an explicit mapping must keep the explicit name");
         --  Prefix-derived mappings are the concrete PREFIX_UPPER_LONG form.
         Assert
           (To_Latin_1 (Expect_Derived) = "MYAPP_DATABASE_URL",
            "Resolve_Effective_Name must derive MYAPP_DATABASE_URL from 'database-url' plus 'MYAPP'");
         Assert
           (Position_In (To_Latin_1 (Doc.Element), Quoted ("MYAPP_DATABASE_URL")) > 0,
            "The dump's x-aclida-env facet for a derived mapping must show PREFIX_UPPER_LONG");
      end;
   end Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Explicit_Wins_Unit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result_With_Prefix : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name
          (Long_Name => "aclida-token", Prefix => App_Prefix, Env_Name => "APP_TOKEN", Env_Is_Explicit => True);
      Result_No_Prefix   : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "aclida-token", Prefix => "", Env_Name => "APP_TOKEN", Env_Is_Explicit => True);
   begin
      Assert
        (To_Latin_1 (Result_With_Prefix) = "APP_TOKEN",
         "An explicit env name must win over prefix derivation (FUNC-SHELL-002-B)");
      Assert
        (To_Latin_1 (Result_No_Prefix) = "APP_TOKEN", "The explicit mapping must win even when the prefix is empty");
   end Test_Resolve_Explicit_Wins_Unit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Empty_Prefix_Disabled_Unit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "output-dir", Prefix => "", Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert (Result = "", "With an empty prefix and no explicit mapping the effective name must be """);
   end Test_Resolve_Empty_Prefix_Disabled_Unit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Empty_Long_Name_Disabled_Unit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Result : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert (Result = "", "An entity without a long name cannot be derived: effective name must be """);
   end Test_Resolve_Empty_Long_Name_Disabled_Unit;

   --  -------------------------------------------------------------------------

   procedure Test_Resolve_Derivation_Rules_Unit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_18_env_prefix_binding.4
      pragma Unreferenced (T);
      Hyphenated : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "database-url", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
      Mixed_Case : constant Aclida.UTF_8.UTF_8_String :=
        Resolve_Name (Long_Name => "Output-Dir", Prefix => App_Prefix, Env_Name => "", Env_Is_Explicit => False);
   begin
      Assert
        (To_Latin_1 (Hyphenated) = "MYAPP_DATABASE_URL",
         "Derivation must upper-case and replace '-' with '_' under the prefix: got '"
         & To_Latin_1 (Hyphenated)
         & String'("'"));
      Assert
        (To_Latin_1 (Mixed_Case) = "MYAPP_OUTPUT_DIR",
         "Derivation must fold mixed-case long names to upper-case: got '" & To_Latin_1 (Mixed_Case) & String'("'"));
   end Test_Resolve_Derivation_Rules_Unit;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Runtime_Value_Binding_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Runtime_Entity_Binding_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Single_Source_Of_Truth_Test));
      return Result;
   end Suite;

end Aclida_Env_Prefix_Runtime_Tests;
