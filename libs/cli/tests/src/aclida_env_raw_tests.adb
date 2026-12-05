-------------------------------------------------------------------------------
--  Aclida_Env_Raw_Tests - environment values keep their raw octets (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Commands.Root_Command;
with Aclida.Terminal;
with Aclida.UTF_8.Substitution;
with String_Types;     use String_Types;

with Aclida_Occurrence_Test_Support;

package body Aclida_Env_Raw_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Term renames Aclida.Terminal;
   package Native renames Aclida.CLI.Native_Vectors;

   use type Root.Exit_Code;

   Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);

   C3_28 : constant String := Character'Val (16#C3#) & "(";
   E2_82 : constant String := Character'Val (16#E2#) & Character'Val (16#82#);
   FF    : constant String := String'(1 => Character'Val (16#FF#));
   C3_A9 : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);

   Env_Single : constant String := "ACLIDA_RAW_SINGLE";
   Env_Text   : constant String := "ACLIDA_RAW_TEXT";
   Env_Multi  : constant String := "ACLIDA_RAW_MULTI";
   Env_Arg    : constant String := "ACLIDA_RAW_ARG";
   Env_Prec   : constant String := "ACLIDA_RAW_PREC";

   --  Runs App with an empty argv while Env_Name holds Value; the run must succeed.
   procedure Run_With_Env (App : Root.Root_Command_Access; Env_Name : String; Value : String) is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Occ.Set_Env (Env_Name, Value);
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Occ.Clear_Env (Env_Name);
      Assert
        (Code = Root.Exit_Success,
         "the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Run_With_Env;

   --  A string option bound to Env_Name, repeatable when Repeatable is True.
   function Make_Option
     (App : Root.Root_Command_Access; Env_Name : String; Repeatable : Boolean) return Args.Argument_Access
   is
      Handle : constant Args.Argument_Access :=
        (if Repeatable
         then
           Occ.String_Args.Create_Option
             (Long_Name       => To_String_Type ("name"),
              Env_Name        => To_String_Type (Env_Name),
              Env_Is_Explicit => True,
              Arity_In        => Args.One_Plus,
              Occurrences     => Args.Repeatable)
         else
           Occ.String_Args.Create_Option
             (Long_Name => To_String_Type ("name"), Env_Name => To_String_Type (Env_Name), Env_Is_Explicit => True));
   begin
      Root.Add_Option (App, Handle);
      return Handle;
   end Make_Option;

   ---------------------------------------------------------------------------
   --  Single value: the raw value is the value's own octets
   ---------------------------------------------------------------------------

   procedure Test_Single_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (env single value C3 28: raw C3 28, text U+FFFD 28)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Handle : constant Args.Argument_Access := Make_Option (App, Env_Single, Repeatable => False);
   begin
      Run_With_Env (App, Env_Single, C3_28);
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "the text is the substitution of the raw value");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "the raw value is the env value's octets C3 28");
      Assert (Occ.String_Args.Get_Raw_Value (Handle)'First = 1, "the raw value has lower bound 1");
   end Test_Single_Ill_Formed;

   procedure Test_Single_Well_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (env single well-formed non-ASCII value: raw = text)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Value  : constant String := "caf" & C3_A9;
      Handle : constant Args.Argument_Access := Make_Option (App, Env_Text, Repeatable => False);
   begin
      Run_With_Env (App, Env_Text, Value);
      Assert (Occ.String_Args.Get_Value (Handle) = Value, "the text is the well-formed value");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = Value, "the raw value is the same octets");
      Assert
        (Aclida.UTF_8.Substitution.To_Well_Formed (Occ.String_Args.Get_Raw_Value (Handle))
         = Occ.String_Args.Get_Value (Handle),
         "the raw value produces the text");
   end Test_Single_Well_Formed;

   ---------------------------------------------------------------------------
   --  Multi-value (':' separated): each field keeps the octets of its own span
   ---------------------------------------------------------------------------

   --  Fields: FF | x | E2 82 | (empty) | C3 28. Every ill-formed subpart sits at a field
   --  edge or in the middle field, and an empty field lies between two separators.
   procedure Test_Multi_Ill_Formed_At_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog hlr_6_cli_env_config_backlog.1 (env ':' split: each field keeps its raw)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Value  : constant String := FF & ":x:" & E2_82 & "::" & C3_28;
      Handle : constant Args.Argument_Access := Make_Option (App, Env_Multi, Repeatable => True);
   begin
      Run_With_Env (App, Env_Multi, Value);
      Assert (Occ.String_Args.Value_Count (Handle) = 5, "five fields, empty field included");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = FF, "field 1 raw: FF");
      Assert (Occ.String_Args.Get_Value_At (Handle, 1) = Replacement, "field 1 text: U+FFFD");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "x", "field 2 raw: x");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = E2_82, "field 3 raw: E2 82");
      Assert (Occ.String_Args.Get_Value_At (Handle, 3) = Replacement, "field 3 text: one U+FFFD");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 4) = "", "field 4 raw: empty");
      Assert (Occ.String_Args.Get_Value_At (Handle, 4) = "", "field 4 text: empty");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 5) = C3_28, "field 5 raw: C3 28");
      Assert (Occ.String_Args.Get_Value_At (Handle, 5) = Replacement & "(", "field 5 text: U+FFFD (");
   end Test_Multi_Ill_Formed_At_Edges;

   --  A leading empty field, a field of U+FFFD at the start and a trailing ill-formed field,
   --  bound to a positional (standalone) argument.
   procedure Test_Argument_Multi_Leading_And_Trailing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (env ':' split on a positional: raw per field)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Handle : constant Args.Argument_Access :=
        Occ.String_Args.Create_Argument
          (Name            => To_String_Type ("target"),
           Env_Name        => To_String_Type (Env_Arg),
           Env_Is_Explicit => True,
           Arity_In        => Aclida.CLI.Arity.One_Plus);
      Value  : constant String := ":" & FF & ":" & E2_82 & ":";
   begin
      Root.Add_Argument (App, Handle);
      Run_With_Env (App, Env_Arg, Value);
      Assert (Occ.String_Args.Value_Count (Handle) = 4, "four fields: leading and trailing empty included");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = "", "field 1 raw: empty");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = FF, "field 2 raw: FF");
      Assert (Occ.String_Args.Get_Value_At (Handle, 2) = Replacement, "field 2 text: U+FFFD");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = E2_82, "field 3 raw: truncated E2 82 at the end");
      Assert (Occ.String_Args.Get_Value_At (Handle, 3) = Replacement, "field 3 text: one U+FFFD");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 4) = "", "field 4 raw: empty, trailing");
   end Test_Argument_Multi_Leading_And_Trailing;

   --  A single (non-variadic) positional bound to an environment value keeps the value's octets.
   procedure Test_Argument_Single_Ill_Formed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (env single value on a positional: raw C3 28, text U+FFFD 28)
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Handle : constant Args.Argument_Access :=
        Occ.String_Args.Create_Argument
          (Name => To_String_Type ("target"), Env_Name => To_String_Type (Env_Text), Env_Is_Explicit => True);
   begin
      Root.Add_Argument (App, Handle);
      Run_With_Env (App, Env_Text, C3_28);
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "the text is the substitution of the raw value");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "the raw value is the env value's octets C3 28");
   end Test_Argument_Single_Ill_Formed;

   ---------------------------------------------------------------------------
   --  Precedence: an argv value wins over the environment and keeps its own octets
   ---------------------------------------------------------------------------

   procedure Test_Argv_Wins_Over_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (argv value wins over env; the raw value is the argv octets)
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
      Handle   : constant Args.Argument_Access := Make_Option (App, Env_Prec, Repeatable => False);
   begin
      Native.Append (Argv, "--name=" & FF & "x");
      Occ.Set_Env (Env_Prec, C3_28);
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Occ.Clear_Env (Env_Prec);
      Assert (Code = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = FF & "x", "the raw value is the argv octets");
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "x", "the text is the argv substitution");
   end Test_Argv_Wins_Over_Env;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   type Env_Raw_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Raw_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Raw_Test);

   overriding
   function Name (T : Env_Raw_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Aclida_Env_Raw_Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Raw_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Ill_Formed'Access, AUnit.Format ("env single C3 28 keeps raw C3 28, text U+FFFD (")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Single_Well_Formed'Access, AUnit.Format ("env single well-formed non-ASCII has raw = text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multi_Ill_Formed_At_Edges'Access,
          AUnit.Format ("env multi-value: each field keeps its own raw, incl. empty and edge fields")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Multi_Leading_And_Trailing'Access,
          AUnit.Format ("env multi-value on a positional: leading empty and trailing fields")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Single_Ill_Formed'Access,
          AUnit.Format ("env single value on a positional: raw C3 28, text U+FFFD (")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Argv_Wins_Over_Env'Access, AUnit.Format ("argv wins over env, raw is the argv octets")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Raw_Test));
      return Result;
   end Suite;

end Aclida_Env_Raw_Tests;
