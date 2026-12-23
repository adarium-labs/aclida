-------------------------------------------------------------------------------
--  Aclida_Completion_Runtime_Tests - __complete context and value
--  candidates (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-019) @relation(FUNC-SHELL-014) @relation(FUNC-SHELL-020)
--
--  KI-027: the hidden `__complete` sub-command run in process through the
--  Capture sinks; its stdout (directive line, then one candidate per line,
--  bash format) is compared byte for byte.
--
--  FUNC-SHELL-020: attached delimited values and bare optional-value
--  options, with ACLIDA_COMPLETE_SHELL=bash (words split on '=') and
--  ACLIDA_COMPLETE_SHELL=zsh (one cursor word, zsh output format).

with Aclida.UTF_8;
with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.Defaults;
with Aclida.CLI.Completion.Shells.Zsh_Backend;
with Aclida.CLI.Types.Constrained.Enumerations;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Completion_Runtime_Tests is

   package Occ renames Aclida_Occurrence_Test_Support;
   package Args renames Occ.Args;
   package Cmd renames Occ.Cmd;
   package Strs renames Occ.String_Args;
   package Comp renames Aclida.CLI.Completion;
   package Zsh_Backend renames Aclida.CLI.Completion.Shells.Zsh_Backend;

   use type Comp.Completion_Directive;

   type Color_Choice is (Always, Never, Auto);

   package Color_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Color_Choice);

   function "+" (S : String) return String_Type renames To_String_Type;

   --  app
   --    project           --project-dir <PROJECT_DIR> (inheritable)
   --      build           -t/--tag (Repeatable; quick, slow, debug)
   --                      -m/--mode (Single; fast, safe)
   function New_Tree return Root.Root_Command_Access is
      App        : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Project    : Cmd.Command := Cmd.Make_Command ("project", "Project commands");
      Build      : Cmd.Command := Cmd.Make_Command ("build", "Build the project");
      Project_Id : Cmd.Command_Id;
      Build_Id   : Cmd.Command_Id;
      Tag        : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name => "tag", Short_Name => 't', Description => "Tag", Occurrences => Args.Repeatable);
      Mode       : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => "mode", Short_Name => 'm', Description => "Mode");
      Tags       : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
      Modes      : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Root.Clear_Translation_Function (App);
      Root.Add_Subcommand (App, Project, Project_Id);
      Root.Add_Option
        (App, Project_Id, Strs.Create_Option (Long_Name => "project-dir", Description => "Project directory"));
      Root.Add_Subcommand (App, Project_Id, Build, Build_Id);
      Strs.Value_Vectors.Append (Tags, "quick");
      Strs.Value_Vectors.Append (Tags, "slow");
      Strs.Value_Vectors.Append (Tags, "debug");
      Strs.Allow_Values (Tag, Tags);
      Strs.Value_Vectors.Append (Modes, "fast");
      Strs.Value_Vectors.Append (Modes, "safe");
      Strs.Allow_Values (Mode, Modes);
      Root.Add_Option (App, Build_Id, Tag);
      Root.Add_Option (App, Build_Id, Mode);
      return App;
   end New_Tree;

   --  `app __complete -- <Line> ''`: Line's words, then an empty cursor word
   --  when Empty_Cursor.
   function Complete (Line : String; Empty_Cursor : Boolean := True) return Captured_Run is
      Argv : Occ.Native.Vector := Occ.Argv ("__complete -- " & Line);
   begin
      if Empty_Cursor then
         Occ.Native.Append (Argv, "");
      end if;
      return Run_Captured (New_Tree, Argv);
   end Complete;

   procedure Assert_Output (Line : String; Expected : String; Empty_Cursor : Boolean := True) is
      R : constant Captured_Run := Complete (Line, Empty_Cursor);
   begin
      Assert
        (R.Stdout = Expected,
         "__complete -- " & Line & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & R.Stdout & "]");
   end Assert_Output;

   --  FUNC-SHELL-020 tree:
   --  app
   --    project           --project-dir <PROJECT_DIR> (inheritable)
   --      build           --tag (delimiters ",;", at least 1; quick, slow, debug)
   --                      --color[=COLOR] (optional value; always, never, auto)
   --                      <target> (alpha, beta)
   function New_Surface_Tree return Root.Root_Command_Access is
      App        : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Project    : Cmd.Command := Cmd.Make_Command ("project", "Project commands");
      Build      : Cmd.Command := Cmd.Make_Command ("build", "Build the project");
      Project_Id : Cmd.Command_Id;
      Build_Id   : Cmd.Command_Id;
      Tag        : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name => "tag", Description => "Tags", Arity_In => Aclida.CLI.Arity.At_Least (1), Delimiters => ",;");
      Color      : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name => "color", Description => "Colour mode", Implicit_Value => Always);
      Target     : constant Args.Argument_Access := Strs.Create_Argument ("target", "Target");
      Tags       : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
      Targets    : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Color_Args.Set_Value_Representation (Always, "always");
      Color_Args.Set_Value_Representation (Never, "never");
      Color_Args.Set_Value_Representation (Auto, "auto");
      Root.Clear_Translation_Function (App);
      Root.Add_Subcommand (App, Project, Project_Id);
      Root.Add_Option
        (App, Project_Id, Strs.Create_Option (Long_Name => "project-dir", Description => "Project directory"));
      Root.Add_Subcommand (App, Project_Id, Build, Build_Id);
      Strs.Value_Vectors.Append (Tags, "quick");
      Strs.Value_Vectors.Append (Tags, "slow");
      Strs.Value_Vectors.Append (Tags, "debug");
      Strs.Allow_Values (Tag, Tags);
      Strs.Value_Vectors.Append (Targets, "alpha");
      Strs.Value_Vectors.Append (Targets, "beta");
      Strs.Allow_Values (Target, Targets);
      Root.Add_Option (App, Build_Id, Tag);
      Root.Add_Option (App, Build_Id, Color);
      Root.Add_Argument (App, Build_Id, Target);
      return App;
   end New_Surface_Tree;

   --  `app __complete -- <Line> ['']` on the FUNC-SHELL-020 tree.
   function Complete_Surface (Line : String; Empty_Cursor : Boolean) return Captured_Run is
      Argv : Occ.Native.Vector := Occ.Argv ("__complete -- " & Line);
   begin
      if Empty_Cursor then
         Occ.Native.Append (Argv, "");
      end if;
      return Run_Captured (New_Surface_Tree, Argv);
   end Complete_Surface;

   procedure Assert_Surface_Output (Line : String; Expected : String; Label : String; Empty_Cursor : Boolean := False)
   is
      R : constant Captured_Run := Complete_Surface (Line, Empty_Cursor);
   begin
      Assert
        (R.Stdout = Expected,
         Label
         & ": __complete -- "
         & Line
         & ": expected"
         & LF
         & "["
         & Expected
         & "]"
         & LF
         & "got"
         & LF
         & "["
         & R.Stdout
         & "]");
   end Assert_Surface_Output;

   --  Value candidates (no description) as the zsh backend prints them, with
   --  the directive of value candidates (no file completion, keep order).
   function Zsh_Values (A : String; B : String := ""; C : String := "") return String is
      Result : Comp.Completion_Result := Comp.Empty_Result;

      procedure Add (S : String) is
      begin
         if S'Length > 0 then
            Comp.Append (Result, +S);
         end if;
      end Add;
   begin
      Result.Directive := Comp.Directive_No_File_Completion or Comp.Directive_Keep_Order;
      Add (A);
      Add (B);
      Add (C);
      return Zsh_Backend.Format_Output (Result);
   end Zsh_Values;

   --  True when Output has a candidate line that starts with Value.
   function Has_Line_Starting (Output : String; Value : String) return Boolean
   is (Ada.Strings.Fixed.Index (Output, LF & Value) > 0);

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Runtime_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Runtime_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Runtime_Test);
   overriding
   procedure Set_Up (T : in out Runtime_Test);
   overriding
   procedure Tear_Down (T : in out Runtime_Test);

   overriding
   function Name (T : Runtime_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Completion: __complete context and value candidates (KI-027)");
   end Name;

   overriding
   procedure Set_Up (T : in out Runtime_Test) is
      pragma Unreferenced (T);
   begin
      Use_No_Color;
      Clear_Env ("ACLIDA_COMP_CWORD");
      Clear_Env ("ACLIDA_COMPLETE_SHELL");
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Runtime_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Leaf_After_Parent_Option_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      --  /x is the value of --project-dir: `build` is still resolved, its
      --  options are offered and the used --project-dir is not.
      Assert_Output
        ("project --project-dir /x build",
         "0" & LF & "--tag" & LF & "-t" & LF & "--mode" & LF & "-m" & LF & "--help" & LF & "-h" & LF);
   end Test_Leaf_After_Parent_Option_Value;

   procedure Test_Used_Single_Option_Not_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      --  Long and short forms both count; the Repeatable --tag stays.
      --  The leaf's options (built-in help included) come first, then the
      --  inherited ones.
      Assert_Output
        ("project build --mode fast --tag quick",
         "0" & LF & "--tag" & LF & "-t" & LF & "--help" & LF & "-h" & LF & "--project-dir" & LF);
      Assert_Output
        ("project build -m fast",
         "0" & LF & "--tag" & LF & "-t" & LF & "--help" & LF & "-h" & LF & "--project-dir" & LF);
   end Test_Used_Single_Option_Not_Offered;

   procedure Test_Allowed_Values_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      Assert_Output ("project build --tag", "6" & LF & "quick" & LF & "slow" & LF & "debug" & LF);
      Assert_Output ("project build --tag q", "6" & LF & "quick" & LF, Empty_Cursor => False);
      Assert_Output ("project build -m", "6" & LF & "fast" & LF & "safe" & LF);
   end Test_Allowed_Values_Offered;

   procedure Test_Positional_Values_Offered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
   begin
      Assert_Output
        ("completion",
         "6"
         & LF
         & "bash"
         & LF
         & "zsh"
         & LF
         & "fish"
         & LF
         & "powershell"
         & LF
         & "--install"
         & LF
         & "--help"
         & LF
         & "-h"
         & LF);
      Assert_Output ("completion z", "6" & LF & "zsh" & LF, Empty_Cursor => False);
   end Test_Positional_Values_Offered;

   --  bash splits `--tag=quick,d` into `--tag`, `=`, `quick,d` and replaces
   --  only the cursor word: the candidates carry no `--tag=` part, and a
   --  cursor on the `=` word gets `=<value>` candidates.
   --  @relation(FUNC-SHELL-020)
   procedure Test_Bash_Attached_Delimited_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  Arrange
      Set_Env ("ACLIDA_COMPLETE_SHELL", "bash");

      --  Act/Assert
      Assert_Surface_Output
        ("project build --tag = quick,d", "6" & LF & "quick,debug" & LF, "020-AC2: bash attached delimited value");
      Assert_Surface_Output
        ("project build --tag =",
         "6" & LF & "=quick" & LF & "=slow" & LF & "=debug" & LF,
         "020-AC2: bash cursor on '='");
      Assert_Surface_Output
        ("project build --tag quick,s", "6" & LF & "quick,slow" & LF, "020-AC1: bash separate delimited value");
      Assert_Surface_Output ("project build --color = n", "6" & LF & "never" & LF, "020-AC4: bash --color=n");
      Assert_Surface_Output
        ("project build --color =",
         "6" & LF & "=always" & LF & "=never" & LF & "=auto" & LF,
         "020-AC4: bash --color= (cursor on '=')");
   end Test_Bash_Attached_Delimited_Value;

   --  U+2192 (E2 86 92) is declared as a delimiter: bash keeps `quick` and the
   --  arrow as the kept part, the candidates carry it, and the prefix filter
   --  uses the whole word.
   procedure Test_Bash_Multibyte_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
      Arrow    : constant String := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#);
      Build    : Cmd.Command := Cmd.Make_Command ("build", "Build the project");
      Build_Id : Cmd.Command_Id;
      App      : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Tag      : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name   => "tag",
           Description => "Tags",
           Arity_In    => Aclida.CLI.Arity.At_Least (1),
           Delimiters  => Args.Delimiters (Arrow));
      Tags     : Strs.Value_Vector := Strs.Value_Vectors.Empty_Vector;
   begin
      Set_Env ("ACLIDA_COMPLETE_SHELL", "bash");
      Root.Clear_Translation_Function (App);
      Root.Add_Subcommand (App, Build, Build_Id);
      Strs.Value_Vectors.Append (Tags, "quick");
      Strs.Value_Vectors.Append (Tags, "slow");
      Strs.Allow_Values (Tag, Tags);
      Root.Add_Option (App, Build_Id, Tag);
      declare
         Argv : constant Occ.Native.Vector := Occ.Argv ("__complete -- build --tag quick" & Arrow & "s");
         R    : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert
           (R.Stdout = "6" & LF & "quick" & Arrow & "slow" & LF,
            "bash multi-byte delimiter: expected the kept prefix and the value, got [" & R.Stdout & "]");
      end;
   end Test_Bash_Multibyte_Delimiter;

   --  zsh keeps `--tag=quick,d` as one word: the candidates are spelled
   --  with the `--tag=` part.
   --  @relation(FUNC-SHELL-020)
   procedure Test_Zsh_Attached_Delimited_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  Arrange
      Set_Env ("ACLIDA_COMPLETE_SHELL", "zsh");

      --  Act/Assert
      Assert_Surface_Output
        ("project build --tag=quick,d", Zsh_Values ("--tag=quick,debug"), "020-AC2: zsh attached delimited value");
      Assert_Surface_Output
        ("project build --tag=slow;",
         Zsh_Values ("--tag=slow;quick", "--tag=slow;slow", "--tag=slow;debug"),
         "020-AC2: zsh attached value after the alternative delimiter");
      Assert_Surface_Output
        ("project build --color=",
         Zsh_Values ("--color=always", "--color=never", "--color=auto"),
         "020-AC4: zsh --color=");
      Assert_Surface_Output ("project build --color=n", Zsh_Values ("--color=never"), "020-AC4: zsh --color=n");
   end Test_Zsh_Attached_Delimited_Value;

   --  A bare optional-value option does not take the next word: the
   --  positional, then the options are offered, never always/never/auto.
   --  @relation(FUNC-SHELL-020)
   procedure Test_Bash_Bare_Optional_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  Arrange
      Set_Env ("ACLIDA_COMPLETE_SHELL", "bash");

      --  Act/Assert: --color is used (Single) and so not offered again.
      Assert_Surface_Output
        ("project build --color",
         "6" & LF & "alpha" & LF & "beta" & LF & "--tag" & LF & "--help" & LF & "-h" & LF & "--project-dir" & LF,
         "020-AC3: bash --color <TAB>",
         Empty_Cursor => True);
   end Test_Bash_Bare_Optional_Value;

   --  @relation(FUNC-SHELL-020)
   procedure Test_Zsh_Bare_Optional_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.29
      pragma Unreferenced (T);
   begin
      --  Arrange
      Set_Env ("ACLIDA_COMPLETE_SHELL", "zsh");

      --  Act
      declare
         Run      : constant Captured_Run := Complete_Surface ("project build --color", Empty_Cursor => True);
         Out_Text : constant String := Run.Stdout;
      begin
         --  Assert
         Assert (Has_Line_Starting (Out_Text, "alpha"), "020-AC3: zsh --color <TAB> must offer the positional alpha");
         Assert (Has_Line_Starting (Out_Text, "--tag"), "020-AC3: zsh --color <TAB> must offer --tag");
         Assert (not Has_Line_Starting (Out_Text, "always"), "020-AC3: zsh --color <TAB> must not offer always");
         Assert (not Has_Line_Starting (Out_Text, "never"), "020-AC3: zsh --color <TAB> must not offer never");
         Assert (not Has_Line_Starting (Out_Text, "auto"), "020-AC3: zsh --color <TAB> must not offer auto");
      end;
   end Test_Zsh_Bare_Optional_Value;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   --  ADR-0041: ACLIDA_COMP_CWORD is parsed without an exception.  A value
   --  that is not a non-negative index inside the word array keeps the
   --  default cursor (the last word); a valid index moves the cursor.
   procedure Test_Cword_Parsed_Without_Exception (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.28
      pragma Unreferenced (T);
      Baseline : constant Captured_Run := Complete ("completion z", Empty_Cursor => False);

      procedure Keeps_Default (Text : String) is
      begin
         Set_Env ("ACLIDA_COMP_CWORD", Text);
         declare
            R : constant Captured_Run := Complete ("completion z", Empty_Cursor => False);
         begin
            Assert (R.Stdout = Baseline.Stdout, "CWORD '" & Text & "' keeps the default cursor: " & R.Stdout);
            Assert (R.Stderr = Baseline.Stderr, "CWORD '" & Text & "' reports nothing: " & R.Stderr);
         end;
      end Keeps_Default;
   begin
      Keeps_Default ("abc");
      Keeps_Default ("-1");
      Keeps_Default ("99");
      Keeps_Default ("");
      Keeps_Default ("2");
      Set_Env ("ACLIDA_COMP_CWORD", "1");
      declare
         R : constant Captured_Run := Complete ("completion z", Empty_Cursor => False);
      begin
         Assert (R.Stdout /= Baseline.Stdout, "CWORD '1' moves the cursor: " & R.Stdout);
      end;
      Restore_Env;
   end Test_Cword_Parsed_Without_Exception;

   --  Layer 2 of llr_17_env.41: a value above the ingress limit: no text is used; fallback
   --  proceeds as for absent/empty (the unit tests of Env_Text and Env_Decisions, with an
   --  injected limit); here an absent and a present-empty variable give the behaviour the
   --  requirement states: the default cursor, the first registered backend, and no diagnostic.
   procedure Test_Absent_Or_Empty_Variables_Keep_Cursor_And_Backend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.41
      pragma Unreferenced (T);
      Line : constant String := "project build --tag = quick,d";
   begin
      Set_Env ("ACLIDA_COMPLETE_SHELL", "bash");
      declare
         Bash_Out : constant String := Complete_Surface (Line, False).Stdout;
      begin
         Set_Env ("ACLIDA_COMPLETE_SHELL", "zsh");
         declare
            Zsh_Out : constant String := Complete_Surface (Line, False).Stdout;
         begin
            Assert (Zsh_Out /= Bash_Out, "the bash and the zsh output differ, so the backend is observable");
         end;
         Assert (Bash_Out = "6" & LF & "quick,debug" & LF, "the bash output is the delimited value candidate");

         Clear_Env ("ACLIDA_COMPLETE_SHELL");
         declare
            Run : constant Captured_Run := Complete_Surface (Line, False);
         begin
            Assert (Run.Stdout = Bash_Out, "an absent ACLIDA_COMPLETE_SHELL formats with the first backend, bash");
            Assert (Run.Stderr = "", "an absent ACLIDA_COMPLETE_SHELL reports nothing: " & Run.Stderr);
         end;

         Set_Env ("ACLIDA_COMPLETE_SHELL", "");
         declare
            Run : constant Captured_Run := Complete_Surface (Line, False);
         begin
            Assert (Run.Stdout = Bash_Out, "an empty ACLIDA_COMPLETE_SHELL formats with the first backend, bash");
            Assert (Run.Stderr = "", "an empty ACLIDA_COMPLETE_SHELL reports nothing: " & Run.Stderr);
         end;
      end;

      --  Cursor: absent and empty keep the default, the word after the last one.
      Clear_Env ("ACLIDA_COMP_CWORD");
      declare
         Absent : constant Captured_Run := Complete ("completion z", Empty_Cursor => False);
      begin
         Set_Env ("ACLIDA_COMP_CWORD", "");
         declare
            Empty : constant Captured_Run := Complete ("completion z", Empty_Cursor => False);
         begin
            Assert (Absent.Stdout = "6" & LF & "zsh" & LF, "an absent ACLIDA_COMP_CWORD completes the last word");
            Assert (Empty.Stdout = Absent.Stdout, "an empty ACLIDA_COMP_CWORD keeps the default cursor");
            Assert (Absent.Stderr = "" and then Empty.Stderr = "", "the default cursor reports nothing");
         end;
      end;
      Restore_Env;
   end Test_Absent_Or_Empty_Variables_Keep_Cursor_And_Backend;

   function Raising_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Comp.Completion_Result;

   function Raising_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Comp.Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return raise Program_Error with "provider defect";
   end Raising_Provider;

   --  ADR-0041, llr_7_exit_codes.17, amended by ADR-0042 § 3 (llr_1_cmd.24): a
   --  defect raised while completing runs inside the built-in __complete
   --  handler, so it is not swallowed: it is caught at the dispatch boundary
   --  and reported as callback-error with exit code 3, and nothing leaves Run.
   procedure Test_Completion_Defect_Not_Swallowed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17 llr_1_cmd.24
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app");
      Argv : Occ.Native.Vector := Occ.Argv ("__complete -- --name");
   begin
      Occ.Native.Append (Argv, "");
      Root.Add_Option
        (App,
         Strs.Create_Option
           (Long_Name => "name", Description => "Name", Completion_Provider => Raising_Provider'Access));
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert
           (Integer (R.Code) = Integer (Aclida.Defaults.Exit_Internal),
            "the provider's Program_Error exits with 3 instead of being swallowed, got" & R.Code'Image);
      end;
   end Test_Completion_Defect_Not_Swallowed;

   overriding
   procedure Register_Tests (T : in out Runtime_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Leaf_After_Parent_Option_Value'Access, "FUNC-SHELL-019: option value skipped, leaf resolved");
      Add (Test_Used_Single_Option_Not_Offered'Access, "FUNC-SHELL-014/019: used option not offered, long or short");
      Add (Test_Allowed_Values_Offered'Access, "FUNC-SHELL-019: Allow_Values offered, prefix filtered");
      Add (Test_Positional_Values_Offered'Access, "FUNC-SHELL-019: positional values offered (completion SHELL)");
      Add (Test_Bash_Attached_Delimited_Value'Access, "FUNC-SHELL-020: bash attached and delimited values");
      Add (Test_Zsh_Attached_Delimited_Value'Access, "FUNC-SHELL-020: zsh attached and delimited values");
      Add (Test_Bash_Multibyte_Delimiter'Access, "FUNC-SHELL-020: a multi-byte declared delimiter splits the value");
      Add (Test_Bash_Bare_Optional_Value'Access, "FUNC-SHELL-020: bash bare optional-value option");
      Add (Test_Zsh_Bare_Optional_Value'Access, "FUNC-SHELL-020: zsh bare optional-value option");
      Add (Test_Completion_Defect_Not_Swallowed'Access, "ADR-0041: a defect during completion is not swallowed");
      Add (Test_Cword_Parsed_Without_Exception'Access, "ADR-0041: ACLIDA_COMP_CWORD parsed without an exception");
      Add
        (Test_Absent_Or_Empty_Variables_Keep_Cursor_And_Backend'Access,
         "llr_17_env.41: absent or empty variables keep the cursor and the first backend");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Runtime_Test));
      return Result;
   end Suite;

end Aclida_Completion_Runtime_Tests;
