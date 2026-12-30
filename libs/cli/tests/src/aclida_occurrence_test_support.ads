-------------------------------------------------------------------------------
--  Aclida_Occurrence_Test_Support - Shared fixtures for the
--  OPTION-OCCURRENCE-POLICY suites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Occurrence_Test_Support
--
--  Purpose: Test-only helpers shared by the end-to-end suites of the
--           OPTION-OCCURRENCE-POLICY lot (ADR-0029): argv builder, root and
--           sub-command fixtures, handler spies, and a translation-callback
--           spy that records the (msgid, ctxt, params) of every diagnostic.
--
--  Responsibilities:
--    * Build Root_Command fixtures with the translation spy installed.
--    * Record which command handler ran and what the handler saw
--      (unknown parameters, the level-aware context view of "x").
--    * Record the diagnostics emitted by Run through the i18n seam: Run's
--      stderr is not capturable in-process, but every user-facing message
--      (usage errors, validation fragments) is routed through the seam
--      (FUNC-I18N-003), so the spy observes the exact msgid, context and
--      parameters of each one.  The literal "Validation failed:" header is
--      not routed through the seam; the fragments printed under it are.
--    * Environment-variable helpers (set / clear) for the env scenarios.
--
--  Requirements Coverage: support package (no requirement of its own).
--
--  External Effects: Mutates process environment variables (helpers) and
--                    the process-wide translation seam (via the fixtures).
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with Aclida.UTF_8;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.I18n;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Native_Vectors;

package Aclida_Occurrence_Test_Support is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;
   package Str_Vec renames Aclida.Containers.String_Vectors;
   package Native renames Aclida.CLI.Native_Vectors;

   --  Typed string option / argument factories used by every fixture.
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Msgids observed by the translation spy
   ---------------------------------------------------------------------------

   REPEAT_MSGID         : constant String := "option {0} cannot be used more than once";
   UNEXPECTED_MSGID     : constant String := "unexpected argument '{0}'";
   UNKNOWN_OPTION_MSGID : constant String := "unknown option '{0}'";
   REQUIRED_MSGID       : constant String := "the option '{0}' is required";
   REWRITTEN_TEXT       : constant String := "REWRITTEN BY CATALOG";

   ---------------------------------------------------------------------------
   --  Spy state (reset by Reset_Spies)
   ---------------------------------------------------------------------------

   --  Handlers
   Root_Ran  : Boolean := False;
   Sub_Ran   : Boolean := False;
   Sub2_Ran  : Boolean := False;
   Other_Ran : Boolean := False;

   --  Unknown parameters seen by the last handler that ran
   Handler_Unknown_Count : Natural := Natural'Last;
   function Handler_Unknown_Name return Aclida.UTF_8.UTF_8_String;
   function Handler_Unknown_Value return Aclida.UTF_8.UTF_8_String;

   --  Level-aware context view of option "x" seen by the last handler
   --  (FUNC-PARSE-005 / FUNC-PARSE-027 AC9)
   View_X_Found       : Boolean := False;
   function View_X_Value return Aclida.UTF_8.UTF_8_String;
   Local_X_Found      : Boolean := False;
   function Local_X_Value return Aclida.UTF_8.UTF_8_String;
   Root_Level_X_Found : Boolean := False;
   function Root_Level_X_Value return Aclida.UTF_8.UTF_8_String;

   --  "Error: Option '{0}' cannot be used more than once."
   Repeat_Calls       : Natural := 0;
   function Repeat_Param return Aclida.UTF_8.UTF_8_String;
   function Repeat_Ctxt return Aclida.UTF_8.UTF_8_String;
   Repeat_Param_Count : Natural := 0;

   --  "Error: Unexpected argument '{0}'."
   Unexpected_Calls : Natural := 0;
   function Unexpected_Param return Aclida.UTF_8.UTF_8_String;

   --  "Error: Unknown option '{0}'."
   Unknown_Option_Calls : Natural := 0;
   function Unknown_Option_Param return Aclida.UTF_8.UTF_8_String;
   function Unknown_Option_Ctxt return Aclida.UTF_8.UTF_8_String;

   --  "required option is missing"
   Required_Calls       : Natural := 0;
   function Required_Ctxt return Aclida.UTF_8.UTF_8_String;
   Required_Param_Count : Natural := 0;

   --  Arity-mismatch fragments ("expected exactly ...", "requires at
   --  least ...", "accepts at most ...", "accepts no values ...")
   Arity_Calls       : Natural := 0;
   function Arity_Msgid return Aclida.UTF_8.UTF_8_String;
   Arity_Param_Count : Natural := 0;
   function Arity_Param_1 return Aclida.UTF_8.UTF_8_String;
   function Arity_Param_2 return Aclida.UTF_8.UTF_8_String;

   --  When True, the spy returns REWRITTEN_TEXT for the repeat msgid /
   --  the required fragment msgid.
   Rewrite_Repeat   : Boolean := False;
   Rewrite_Required : Boolean := False;

   --  Reset every spy variable above.
   procedure Reset_Spies;

   --  Translation-callback spy (records the requests listed above and
   --  returns the msgid unchanged unless a rewrite is requested).
   function Spy_Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Handler spies (library level: stored access-to-subprogram values must
   --  denote library-level procedures)
   ---------------------------------------------------------------------------

   procedure Root_Handler (Context : in out Ctx.Execution_Context);
   procedure Sub_Handler (Context : in out Ctx.Execution_Context);
   procedure Sub2_Handler (Context : in out Ctx.Execution_Context);
   procedure Other_Handler (Context : in out Ctx.Execution_Context);

   --  True when no handler ran.
   function No_Handler_Ran return Boolean;

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  A command-mode root named "app" with Root_Handler and the translation
   --  spy installed.
   function New_App return Root.Root_Command_Access;

   --  Add a direct sub-command of the root and return its id.
   function Add_Sub
     (App : Root.Root_Command_Access; Name : String; Handler : Aclida.CLI.Execution.Command_Handler := null)
      return Cmd.Command_Id;

   --  Add a sub-command under Parent_Id and return its id.
   function Add_Nested
     (App       : Root.Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Name      : String;
      Handler   : Aclida.CLI.Execution.Command_Handler := null) return Cmd.Command_Id;

   --  Split a space-separated command line into user argv tokens, as native octets.
   function Argv (Line : String) return Native.Vector;

   --  The same tokens as text, the input of the lexer and parser tests.
   function Text_Argv (Line : String) return Str_Vec.Vector;

   --  A single-value (default arity) positional argument.
   function New_Pos (Name : String) return Args.Argument_Access;

   --  An unbounded (Zero_Or_More) positional argument.
   function New_Variadic_Pos (Name : String) return Args.Argument_Access;

   --  The string values bound to a typed string handle, joined with ", "
   --  ("" when none).
   function Values_Image (Arg : Args.Argument_Access) return String;

   ---------------------------------------------------------------------------
   --  Parse-tree reads
   ---------------------------------------------------------------------------

   --  The value of the first option node named Name in Tree, or the empty
   --  string when no option node has that name.  A test that needs the
   --  presence of a value reads the node's Has_Value directly.
   function First_Option_Value
     (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Environment helpers
   ---------------------------------------------------------------------------

   --  Application prefix used by the env scenarios: --pair -> APP_PAIR.
   ENV_PREFIX : constant String := "APP";

   procedure Set_Env (Name : String; Value : String);
   procedure Clear_Env (Name : String);

end Aclida_Occurrence_Test_Support;
