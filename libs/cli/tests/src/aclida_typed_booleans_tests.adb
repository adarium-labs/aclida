-------------------------------------------------------------------------------
--  Aclida_Typed_Booleans_Tests - Typed Boolean positionals and options (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(llr_40_typed_booleans.1) .. @relation(llr_40_typed_booleans.9)

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Ada.Containers;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Value_Source;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

package body Aclida_Typed_Booleans_Tests is

   use type Ada.Containers.Count_Type;

   package Args renames Aclida.CLI.Arguments;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;
   package Bool_Enums renames Aclida.CLI.Types.Constrained.Booleans.Bool_Enums;
   package Ctx renames Aclida.CLI.Context;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Integ renames Aclida_Integration_Support;
   package Occ renames Aclida_Occurrence_Test_Support;

   use type Root.Exit_Code;
   use type Args.Nullable_Argument_Access;

   LF : constant String := Integ.LF;

   --  A spelling registered nowhere else in the suite: the alias store of the
   --  Boolean instantiation is process-wide, so a shared spelling (such as the
   --  single letters t and f) would make the by-default rejection depend on
   --  test order.
   Probe : constant String := "unregistered-probe";

   type Shape is (Positional_Shape, Option_Shape);

   ---------------------------------------------------------------------------
   --  Text helpers (the dump is pure ASCII)
   ---------------------------------------------------------------------------

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   --  A JSON string literal of Token, e.g. "true" with its quotes.
   function Json_Str (Token : String) return String
   is ('"' & Token & '"');

   --  A diagnostic quotation of Token, e.g. 'true'.
   function Sq (Token : String) return String
   is ("'" & Token & "'");

   --  The entry object of the option Name: from its "name" member up to the
   --  next option's "name" member (a value holder's "name" never starts with
   --  a dash), so the holder under "arguments" stays inside the entry.
   function Option_Text (Text : String; Name : String) return String is
      Anchor : constant String := """name"": """ & Name & """";
      Start  : constant Natural := Ada.Strings.Fixed.Index (Text, Anchor);
      Next   : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Ada.Strings.Fixed.Index (Text (Start + 1 .. Text'Last), """name"": ""-");
      return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
   end Option_Text;

   --  The entry object of the dump named Name: from its "name" member up to
   --  the next "name" member (or the end of the text).
   function Entry_Text (Text : String; Name : String) return String is
      Anchor : constant String := """name"": """ & Name & """";
      Start  : constant Natural := Ada.Strings.Fixed.Index (Text, Anchor);
      Next   : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Ada.Strings.Fixed.Index (Text (Start + 1 .. Text'Last), """name"": """);
      return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
   end Entry_Text;

   --  From Anchor (inclusive) to the first Until_Pattern after it (inclusive).
   function Between (Text : String; Anchor : String; Until_Pattern : String) return String is
      Start : constant Natural := Ada.Strings.Fixed.Index (Text, Anchor);
      Stop  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Stop := Ada.Strings.Fixed.Index (Text (Start + Anchor'Length .. Text'Last), Until_Pattern);
      return Text (Start .. (if Stop = 0 then Text'Last else Stop));
   end Between;

   ---------------------------------------------------------------------------
   --  Captured state, written by the handler of the app under test
   ---------------------------------------------------------------------------

   Watched       : Args.Nullable_Argument_Access := null;
   Watched_Two   : Args.Nullable_Argument_Access := null;
   Handler_Calls : Natural := 0;
   Seen_One_Set  : Boolean := False;
   Seen_One      : Boolean := False;
   Seen_Two_Set  : Boolean := False;
   Seen_Two      : Boolean := False;
   Seen_Source   : Aclida.CLI.Value_Source.Value_Source := Aclida.CLI.Value_Source.Unset;

   procedure Reset_Seen is
   begin
      Handler_Calls := 0;
      Seen_One_Set := False;
      Seen_One := False;
      Seen_Two_Set := False;
      Seen_Two := False;
      Seen_Source := Aclida.CLI.Value_Source.Unset;
   end Reset_Seen;

   procedure Capture (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Calls := Handler_Calls + 1;
      if Watched /= null then
         Seen_Source := Args.Get_Value_Source (Watched);
      end if;
      if Watched /= null and then Bool_Enums.Has_Typed_Value (Watched) then
         Seen_One_Set := True;
         Seen_One := Bool_Enums.Get_Typed_Value (Watched);
      end if;
      if Watched_Two /= null and then Bool_Enums.Has_Typed_Value (Watched_Two) then
         Seen_Two_Set := True;
         Seen_Two := Bool_Enums.Get_Typed_Value (Watched_Two);
      end if;
   end Capture;

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  A fresh root command whose only declaration is Watched: a positional
   --  "level" or an option "--mode", with the given built-in pair toggles.
   function Build_App
     (S : Shape; Numeric : Boolean := True; Yes_No : Boolean := True; On_Off : Boolean := True)
      return Root.Root_Command_Access
   is
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Watched := null;
      Watched_Two := null;
      Reset_Seen;
      case S is
         when Positional_Shape =>
            Watched :=
              Bools.Create_Argument
                (Name           => "level",
                 Description    => "Level",
                 Enable_Numeric => Numeric,
                 Enable_Yes_No  => Yes_No,
                 Enable_On_Off  => On_Off);
            Root.Add_Argument (App, Watched);

         when Option_Shape     =>
            Watched :=
              Bools.Create_Option
                (Long_Name      => "mode",
                 Description    => "Mode",
                 Enable_Numeric => Numeric,
                 Enable_Yes_No  => Yes_No,
                 Enable_On_Off  => On_Off);
            Root.Add_Option (App, Watched);
      end case;
      Root.Set_Handler (App, Capture'Access);
      return App;
   end Build_App;

   function Line_For (S : Shape; Value : String) return String
   is (case S is
         when Positional_Shape => Value,
         when Option_Shape     => "--mode " & Value);

   procedure Assert_Accepted
     (S        : Shape;
      Value    : String;
      Expected : Boolean;
      Label    : String;
      Numeric  : Boolean := True;
      Yes_No   : Boolean := True;
      On_Off   : Boolean := True)
   is
      App : constant Root.Root_Command_Access := Build_App (S, Numeric, Yes_No, On_Off);
      Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line_For (S, Value));
   begin
      Assert
        (Run.Code = Root.Exit_Success,
         Label & ": must be accepted, got" & Run.Code'Image & " stderr [" & Run.Stderr & "]");
      Assert (Handler_Calls = 1, Label & ": the handler must run once");
      Assert
        (Seen_One_Set and then Seen_One = Expected,
         Label & ": expected " & Boolean'Image (Expected) & " through the handle");
   end Assert_Accepted;

   procedure Assert_Rejected
     (S       : Shape;
      Value   : String;
      Label   : String;
      Numeric : Boolean := True;
      Yes_No  : Boolean := True;
      On_Off  : Boolean := True)
   is
      App : constant Root.Root_Command_Access := Build_App (S, Numeric, Yes_No, On_Off);
      Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line_For (S, Value));
   begin
      --  The value-conversion failure is a usage error (llr_7_exit_codes.17),
      --  reported as the translated diagnostic (llr_9_val.32), never as an
      --  internal error; no handler runs and nothing reaches stdout.
      Assert (Run.Code = Root.Exit_Usage_Error, Label & ": exit code 2, got" & Run.Code'Image);
      Assert
        (Has (Run.Stderr, "value '" & Value & "' is not one of the allowed values"),
         Label & ": the translated diagnostic is printed; stderr: " & Run.Stderr);
      Assert (not Has (Run.Stderr, "internal-error"), Label & ": a rejection is not a defect");
      Assert (Run.Stdout = "", Label & ": stdout must be empty");
      Assert (Handler_Calls = 0, Label & ": the handler must not run");
   end Assert_Rejected;

   --  The Boolean environment variables of the env tests; Integ.Clear_Env and
   --  Restore_Env keep them from leaking into other tests.
   Env_Probe    : constant String := "ACLIDA_TYPED_BOOL_PROBE";
   Presence_Env : constant String := "ACLIDA_TYPED_PRESENCE_PROBE";

   package Src renames Aclida.CLI.Value_Source;
   use type Src.Value_Source;

   --  A fresh root command whose only declaration is Watched: the Boolean
   --  environment variable Env_Probe, with the given built-in pair toggles.
   function Build_Env_App
     (Numeric : Boolean := True; Yes_No : Boolean := True; On_Off : Boolean := True) return Root.Root_Command_Access
   is
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Integ.Clear_Env (Env_Probe);
      Watched := null;
      Watched_Two := null;
      Watched :=
        Bools.Create_Environment_Variable
          (Name => Env_Probe, Enable_Numeric => Numeric, Enable_Yes_No => Yes_No, Enable_On_Off => On_Off);
      Root.Add_Environment_Variable (App, Watched);
      Root.Set_Handler (App, Capture'Access);
      Reset_Seen;
      return App;
   end Build_Env_App;

   procedure Assert_Env_Accepted
     (Value    : String;
      Expected : Boolean;
      Label    : String;
      Numeric  : Boolean := True;
      Yes_No   : Boolean := True;
      On_Off   : Boolean := True)
   is
      App : constant Root.Root_Command_Access := Build_Env_App (Numeric, Yes_No, On_Off);
   begin
      Integ.Set_Env (Env_Probe, Value);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Success,
            Label & ": must be accepted, got" & Run.Code'Image & " stderr [" & Run.Stderr & "]");
         Assert (Handler_Calls = 1, Label & ": the handler must run once");
         Assert
           (Seen_One_Set and then Seen_One = Expected,
            Label & ": expected " & Boolean'Image (Expected) & " through the handle");
      end;
   end Assert_Env_Accepted;

   procedure Assert_Env_Rejected
     (Value : String; Label : String; Numeric : Boolean := True; Yes_No : Boolean := True; On_Off : Boolean := True)
   is
      App : constant Root.Root_Command_Access := Build_Env_App (Numeric, Yes_No, On_Off);
   begin
      Integ.Set_Env (Env_Probe, Value);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, Label & ": exit code 2, got" & Run.Code'Image);
         Assert
           (Has (Run.Stderr, "value '" & Value & "' is not one of the allowed values"),
            Label & ": the translated diagnostic is printed; stderr: " & Run.Stderr);
         Assert (Handler_Calls = 0, Label & ": the handler must not run");
      end;
   end Assert_Env_Rejected;

   --  The dump of a root command holding one presence-based Boolean variable.
   function Dump_Presence (Presence_Means : Boolean; Allow_Empty : Boolean) return String is
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Integ.Clear_Env (Presence_Env);
      Root.Add_Environment_Variable
        (App,
         Bools.Create_Presence_Environment_Variable
           (Name => Presence_Env, Presence_Means => Presence_Means, Allow_Empty_Env => Allow_Empty));
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Ser.Dump_Command_Name);
      begin
         Assert (Run.Code = Root.Exit_Success, "__dump-registry must exit 0: " & Run.Stderr);
         return Run.Stdout;
      end;
   end Dump_Presence;

   --  A fresh root command whose only declaration is Watched: the presence-based
   --  Boolean environment variable Presence_Env, with the given presence mode.
   function Build_Presence_App (Presence_Means : Boolean; Allow_Empty : Boolean) return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Integ.Clear_Env (Presence_Env);
      Watched := null;
      Watched_Two := null;
      Watched :=
        Bools.Create_Presence_Environment_Variable
          (Name => Presence_Env, Presence_Means => Presence_Means, Allow_Empty_Env => Allow_Empty);
      Root.Add_Environment_Variable (App, Watched);
      Root.Set_Handler (App, Capture'Access);
      Reset_Seen;
      return App;
   end Build_Presence_App;

   --  Binds the presence variable (set to Value when Set, left unset otherwise)
   --  and asserts what the handler captured: the value source, and whether a
   --  Boolean is bound and which one (llr_17_env.13).
   procedure Assert_Presence_Binding
     (Presence_Means  : Boolean;
      Allow_Empty     : Boolean;
      Set             : Boolean;
      Value           : String;
      Expect_Bound    : Boolean;
      Expected        : Boolean;
      Expected_Source : Src.Value_Source;
      Label           : String)
   is
      App : constant Root.Root_Command_Access := Build_Presence_App (Presence_Means, Allow_Empty);
   begin
      if Set then
         Integ.Set_Env (Presence_Env, Value);
      end if;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Success, Label & ": must run, got" & Run.Code'Image & " stderr [" & Run.Stderr & "]");
         Assert (Handler_Calls = 1, Label & ": the handler must run once");
         Assert
           (Seen_Source = Expected_Source,
            Label
            & ": value source must be "
            & Src.Value_Source'Image (Expected_Source)
            & ", got "
            & Src.Value_Source'Image (Seen_Source));
         if Expect_Bound then
            Assert
              (Seen_One_Set and then Seen_One = Expected,
               Label & ": expected " & Boolean'Image (Expected) & " through the handle");
         else
            Assert (not Seen_One_Set, Label & ": no Boolean must be bound");
         end if;
      end;
   end Assert_Presence_Binding;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Typed_Boolean_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Typed_Boolean_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Typed_Boolean_Test);
   overriding
   procedure Set_Up (T : in out Typed_Boolean_Test);
   overriding
   procedure Tear_Down (T : in out Typed_Boolean_Test);

   procedure Test_Literals_Bind_Through_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mixed_Case_And_Pairs_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Disabled_Pair_Rejected_Others_Work (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rejection_Lists_Effective_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Unregistered_Spelling_Needs_Registration (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arbitrary_Alias_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Lists_Builtin_Pairs_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Completion_Offers_Builtin_Pairs_Only (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Dump_Positional_And_Option (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Two_Declarations_Share_Alias (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Overloads_Used_When_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Boolean_Pairs_Translate (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Boolean_Rejects_Unknown_Token (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rejected_Token_Leaves_Argument_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Large_Description_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Equals_Form_Translates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Attached_Env_Yes_No_Translates (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Factories_Bind_Defaults_Vector (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Defaults_Vector_Overloads_Bind_When_Absent (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Alias_Pairs_Bind_Through_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Disabled_Alias_Pair_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Rejection_Lists_Effective_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Presence_Env_Allowed_Description (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Presence_Env_Binding_Semantics (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Typed_Boolean_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Typed Boolean positionals and options (llr_40_typed_booleans.1 to .9)");
   end Name;

   overriding
   procedure Set_Up (T : in out Typed_Boolean_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Use_No_Color;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Typed_Boolean_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   overriding
   procedure Register_Tests (T : in out Typed_Boolean_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Literals_Bind_Through_Handle'Access,
          AUnit.Format ("Typed Boolean: true/false bind through the handle")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Mixed_Case_And_Pairs_Accepted'Access,
          AUnit.Format ("Typed Boolean: TRUE, Yes, ON and the pairs are accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Disabled_Pair_Rejected_Others_Work'Access,
          AUnit.Format ("Typed Boolean: a disabled pair is rejected, the others accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Rejection_Lists_Effective_Set'Access,
          AUnit.Format ("Typed Boolean: rejection diagnostic lists the effective set with aliases")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unregistered_Spelling_Needs_Registration'Access,
          AUnit.Format ("Typed Boolean: an unregistered spelling is rejected until registered")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Arbitrary_Alias_Accepted'Access,
          AUnit.Format ("Typed Boolean: an arbitrary registered alias is accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Help_Lists_Builtin_Pairs_Only'Access,
          AUnit.Format ("Typed Boolean: help lists true/false and enabled pairs only")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Completion_Offers_Builtin_Pairs_Only'Access,
          AUnit.Format ("Typed Boolean: completion offers true/false and enabled pairs only")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Positional_And_Option'Access,
          AUnit.Format ("Typed Boolean: dump kind boolean, acceptedValues, alias in x-aclida-type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Two_Declarations_Share_Alias'Access,
          AUnit.Format ("Typed Boolean: an alias registered once serves two declarations")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Overloads_Used_When_Absent'Access,
          AUnit.Format ("Typed Boolean: Default => True used when absent")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Boolean_Pairs_Translate'Access,
          AUnit.Format ("Typed Boolean env: 1/0, yes/no, on/off translate to their literal")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Boolean_Rejects_Unknown_Token'Access,
          AUnit.Format ("Typed Boolean env: an unknown or disabled-pair token is a failure")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Rejected_Token_Leaves_Argument_Unchanged'Access,
          AUnit.Format ("Typed Boolean: a rejected token leaves the argument unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Equals_Form_Translates'Access,
          AUnit.Format ("Typed Boolean: --opt=yes, --opt=NO, --opt=1 translate to their literal")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Large_Description_Round_Trips'Access, AUnit.Format ("Boolean description above 100 000 octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Attached_Env_Yes_No_Translates'Access,
          AUnit.Format ("Typed Boolean: an attached env variable APP_FLAG=yes translates to true")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Factories_Bind_Defaults_Vector'Access,
          AUnit.Format ("Typed Boolean: argument and option factories bind their default vector")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Defaults_Vector_Overloads_Bind_When_Absent'Access,
          AUnit.Format ("Typed Boolean: Defaults vector overloads bind when absent")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Alias_Pairs_Bind_Through_Handle'Access,
          AUnit.Format ("Typed Boolean env: yes/no and on/off pairs bind through the handle")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Disabled_Alias_Pair_Rejected'Access,
          AUnit.Format ("Typed Boolean env: a disabled alias pair is rejected, the other accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Rejection_Lists_Effective_Set'Access,
          AUnit.Format ("Typed Boolean env: rejection lists the effective set of the variable")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Env_Allowed_Description'Access,
          AUnit.Format ("Typed Boolean presence env: allowed description per presence mode")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Presence_Env_Binding_Semantics'Access,
          AUnit.Format ("Typed Boolean presence env: binding semantics and value source")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Literals_Bind_Through_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.1 llr_40_typed_booleans.2 llr_40_typed_booleans.3
      pragma Unreferenced (T);
   begin
      Assert_Accepted (Positional_Shape, "true", True, "positional true");
      Assert_Accepted (Positional_Shape, "false", False, "positional false");
      Assert_Accepted (Option_Shape, "true", True, "option true");
      Assert_Accepted (Option_Shape, "false", False, "option false");
   end Test_Literals_Bind_Through_Handle;

   procedure Test_Mixed_Case_And_Pairs_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.4
      pragma Unreferenced (T);
   begin
      for S in Shape loop
         Assert_Accepted (S, "TRUE", True, Shape'Image (S) & " TRUE");
         Assert_Accepted (S, "Yes", True, Shape'Image (S) & " Yes");
         Assert_Accepted (S, "ON", True, Shape'Image (S) & " ON");
         Assert_Accepted (S, "OFF", False, Shape'Image (S) & " OFF");
         Assert_Accepted (S, "No", False, Shape'Image (S) & " No");
         Assert_Accepted (S, "1", True, Shape'Image (S) & " 1");
         Assert_Accepted (S, "0", False, Shape'Image (S) & " 0");
      end loop;
   end Test_Mixed_Case_And_Pairs_Accepted;

   procedure Test_Disabled_Pair_Rejected_Others_Work (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.3
      pragma Unreferenced (T);
   begin
      for S in Shape loop
         --  Numeric pair disabled: 1/0 rejected, yes/no and on/off still work.
         Assert_Rejected (S, "1", Shape'Image (S) & " 1 with numeric off", Numeric => False);
         Assert_Rejected (S, "0", Shape'Image (S) & " 0 with numeric off", Numeric => False);
         Assert_Accepted (S, "yes", True, Shape'Image (S) & " yes with numeric off", Numeric => False);
         Assert_Accepted (S, "off", False, Shape'Image (S) & " off with numeric off", Numeric => False);

         --  Yes/no pair disabled.
         Assert_Rejected (S, "yes", Shape'Image (S) & " yes with yes/no off", Yes_No => False);
         Assert_Rejected (S, "no", Shape'Image (S) & " no with yes/no off", Yes_No => False);
         Assert_Accepted (S, "1", True, Shape'Image (S) & " 1 with yes/no off", Yes_No => False);
         Assert_Accepted (S, "on", True, Shape'Image (S) & " on with yes/no off", Yes_No => False);

         --  On/off pair disabled.
         Assert_Rejected (S, "on", Shape'Image (S) & " on with on/off off", On_Off => False);
         Assert_Rejected (S, "off", Shape'Image (S) & " off with on/off off", On_Off => False);
         Assert_Accepted (S, "0", False, Shape'Image (S) & " 0 with on/off off", On_Off => False);
         Assert_Accepted (S, "no", False, Shape'Image (S) & " no with on/off off", On_Off => False);
      end loop;
   end Test_Disabled_Pair_Rejected_Others_Work;

   procedure Test_Rejection_Lists_Effective_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.5
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Build_App (Positional_Shape);
   begin
      --  An alias registered on the declaration joins the effective set.
      Bool_Enums.Add_Alias_For (Watched, True, "enabled");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "maybe");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "an unregistered spelling is a usage error, got" & Run.Code'Image);
         Assert
           (Has (Run.Stderr, "value 'maybe' is not one of the allowed values"),
            "the translated diagnostic is printed; stderr: " & Run.Stderr);
         Assert (Handler_Calls = 0, "the handler must not run on a rejected value");
         Assert
           (Has (Run.Stderr, "allowed values")
            and then Has (Run.Stderr, Sq ("enabled"))
            and then Has (Run.Stderr, Sq ("true"))
            and then Has (Run.Stderr, Sq ("false"))
            and then Has (Run.Stderr, Sq ("1"))
            and then Has (Run.Stderr, Sq ("0"))
            and then Has (Run.Stderr, Sq ("yes"))
            and then Has (Run.Stderr, Sq ("no"))
            and then Has (Run.Stderr, Sq ("on"))
            and then Has (Run.Stderr, Sq ("off")),
            "the diagnostic must list the effective set, aliases included, got [" & Run.Stderr & "]");
      end;

      --  A disabled pair is not part of the effective set, so not listed.
      declare
         Off_App : constant Root.Root_Command_Access := Build_App (Positional_Shape, On_Off => False);
         Run     : constant Integ.Captured_Run := Integ.Run_Captured (Off_App, "maybe");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "an unregistered spelling is a usage error (on/off off), got" & Run.Code'Image);
         Assert
           (not Has (Run.Stderr, Sq ("on")) and then Has (Run.Stderr, Sq ("yes")),
            "with on/off disabled the diagnostic must not list 'on', got [" & Run.Stderr & "]");
      end;
   end Test_Rejection_Lists_Effective_Set;

   procedure Test_Unregistered_Spelling_Needs_Registration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.3
      pragma Unreferenced (T);
   begin
      --  Before any registration the single letters are not spellings.
      Assert_Rejected (Positional_Shape, Probe, "unregistered probe");
      Assert_Rejected (Option_Shape, Probe, "unregistered probe on an option");

      --  Registered on the declaration, they become accepted spellings.
      declare
         App : constant Root.Root_Command_Access := Build_App (Positional_Shape);
      begin
         Bool_Enums.Add_Alias_For (Watched, True, Probe);
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Probe);
         begin
            Assert (Run.Code = Root.Exit_Success, "the probe after registration must be accepted: " & Run.Stderr);
            Assert (Seen_One_Set and then Seen_One, "the probe after registration must bind True");
         end;
      end;
      Assert_Accepted (Positional_Shape, Probe, True, "probe after registration");
   end Test_Unregistered_Spelling_Needs_Registration;

   procedure Test_Arbitrary_Alias_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Build_App (Option_Shape);
   begin
      Bool_Enums.Add_Alias_For (Watched, False, "reversed-probe");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--mode reversed-probe");
      begin
         Assert (Run.Code = Root.Exit_Success, "a registered arbitrary alias must be accepted: " & Run.Stderr);
         Assert (Handler_Calls = 1, "the handler must run once");
         Assert (Seen_One_Set and then not Seen_One, "disabled must bind False through the handle");
      end;
   end Test_Arbitrary_Alias_Accepted;

   procedure Test_Help_Lists_Builtin_Pairs_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Build_App (Positional_Shape);
   begin
      --  The alias is registered, yet must stay out of the help.
      Bool_Enums.Add_Alias_For (Watched, True, "enabled");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
      begin
         Assert
           (Has (Run.Stdout, "Allowed: true/yes/1/on, false/no/0/off"),
            "help must list true, false and the enabled pairs, got [" & Run.Stdout & "]");
         Assert (not Has (Run.Stdout, "enabled"), "help must not list a registered alias, got [" & Run.Stdout & "]");
      end;

      --  A disabled pair is not listed.
      declare
         Off_App : constant Root.Root_Command_Access := Build_App (Option_Shape, On_Off => False);
         Run     : constant Integ.Captured_Run := Integ.Run_Captured (Off_App, "--help");
      begin
         Assert
           (Has (Run.Stdout, "Allowed: true/yes/1, false/no/0"),
            "help must list the enabled pairs, got [" & Run.Stdout & "]");
         Assert
           (not Has (Run.Stdout, "/on") and then not Has (Run.Stdout, "/off"),
            "help must not list the disabled on/off pair, got [" & Run.Stdout & "]");
      end;
   end Test_Help_Lists_Builtin_Pairs_Only;

   procedure Test_Completion_Offers_Builtin_Pairs_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.7
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Build_App (Option_Shape, On_Off => False);
      Argv : Occ.Native.Vector := Occ.Argv ("__complete -- --mode");
   begin
      Bool_Enums.Add_Alias_For (Watched, True, "enabled");
      Occ.Native.Append (Argv, "");
      declare
         Run      : constant Integ.Captured_Run := Integ.Run_Captured (App, Argv);
         Out_Text : constant String := Run.Stdout;
      begin
         Assert
           (Has (Out_Text, LF & "true" & LF)
            and then Has (Out_Text, LF & "false" & LF)
            and then Has (Out_Text, LF & "1" & LF)
            and then Has (Out_Text, LF & "0" & LF)
            and then Has (Out_Text, LF & "yes" & LF)
            and then Has (Out_Text, LF & "no" & LF),
            "completion must offer true, false and the enabled pairs, got [" & Out_Text & "]");
         Assert
           (not Has (Out_Text, LF & "on" & LF)
            and then not Has (Out_Text, LF & "off" & LF)
            and then not Has (Out_Text, LF & "enabled" & LF),
            "completion must not offer the disabled pair or a registered alias, got [" & Out_Text & "]");
      end;
      --  The positional case: with the cursor on the expected positional, its
      --  candidates (here the Boolean's allowed values) are offered
      --  (llr_20_shell: the positional candidates; the protocol reaches them only
      --  after a "--" token; this app has no options, so only value lines are checked).
      declare
         P_App  : constant Root.Root_Command_Access := Build_App (Positional_Shape, On_Off => False);
         P_Argv : Occ.Native.Vector := Occ.Argv ("__complete -- --");
      begin
         Occ.Native.Append (P_Argv, "");
         declare
            Run      : constant Integ.Captured_Run := Integ.Run_Captured (P_App, P_Argv);
            Out_Text : constant String := Run.Stdout;
         begin
            Assert
              (Has (Out_Text, LF & "true" & LF)
               and then Has (Out_Text, LF & "false" & LF)
               and then Has (Out_Text, LF & "1" & LF)
               and then Has (Out_Text, LF & "0" & LF)
               and then Has (Out_Text, LF & "yes" & LF)
               and then Has (Out_Text, LF & "no" & LF),
               "positional completion must offer true, false and the enabled pairs, got [" & Out_Text & "]");
            Assert
              (not Has (Out_Text, LF & "on" & LF)
               and then not Has (Out_Text, LF & "off" & LF)
               and then not Has (Out_Text, LF & "enabled" & LF),
               "positional completion must not offer the disabled pair or a registered alias, got [" & Out_Text & "]");
         end;
      end;
   end Test_Completion_Offers_Builtin_Pairs_Only;

   procedure Test_Dump_Positional_And_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      declare
         Level : constant Args.Argument_Access := Bools.Create_Argument (Name => "level", Description => "Level");
         Mode  : constant Args.Argument_Access :=
           Bools.Create_Option (Long_Name => "mode", Description => "Mode", Enable_Yes_No => False);
      begin
         Root.Add_Argument (App, Level);
         Root.Add_Option (App, Mode);
         Bool_Enums.Add_Alias_For (Level, True, "enabled");

         declare
            Run          : constant Integ.Captured_Run := Integ.Run_Captured (App, Ser.Dump_Command_Name);
            Text         : constant String := Run.Stdout;
            Lvl          : constant String := Entry_Text (Text, "level");
            Mde          : constant String := Option_Text (Text, "--mode");
            Lvl_Accepted : constant String := Between (Lvl, """acceptedValues"": [", "]");
            Mde_Accepted : constant String := Between (Mde, """acceptedValues"": [", "]");
         begin
            Assert (Run.Code = Root.Exit_Success, "__dump-registry must exit 0: " & Run.Stderr);

            Assert
              (Has (Lvl, """kind"": ""boolean""") and then Has (Lvl_Accepted, """acceptedValues"": ["),
               "a Boolean positional dumps kind boolean and acceptedValues: " & Lvl);
            Assert
              (Has (Lvl_Accepted, Json_Str ("true"))
               and then Has (Lvl_Accepted, Json_Str ("false"))
               and then Has (Lvl_Accepted, Json_Str ("1"))
               and then Has (Lvl_Accepted, Json_Str ("0"))
               and then Has (Lvl_Accepted, Json_Str ("yes"))
               and then Has (Lvl_Accepted, Json_Str ("no"))
               and then Has (Lvl_Accepted, Json_Str ("on"))
               and then Has (Lvl_Accepted, Json_Str ("off")),
               "acceptedValues lists true, false and the enabled pairs: " & Lvl_Accepted);
            Assert
              (not Has (Lvl_Accepted, Json_Str ("enabled")),
               "a registered alias must not be in acceptedValues: " & Lvl_Accepted);
            Assert
              (Has (Lvl, Json_Str ("enabled")), "a registered alias must be carried in x-aclida-type.values: " & Lvl);

            Assert
              (Has (Mde, """kind"": ""boolean""") and then Has (Mde_Accepted, """acceptedValues"": ["),
               "a Boolean option dumps kind boolean and acceptedValues: " & Mde);
            Assert
              (Has (Mde_Accepted, Json_Str ("true"))
               and then Has (Mde_Accepted, Json_Str ("on"))
               and then Has (Mde_Accepted, Json_Str ("off"))
               and then not Has (Mde_Accepted, Json_Str ("yes"))
               and then not Has (Mde_Accepted, Json_Str ("no")),
               "the option's acceptedValues drop the disabled yes/no pair: " & Mde_Accepted);
         end;
      end;
   end Test_Dump_Positional_And_Option;

   procedure Test_Two_Declarations_Share_Alias (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Watched := Bools.Create_Argument (Name => "level", Description => "Level");
      Watched_Two := Bools.Create_Option (Long_Name => "mode", Description => "Mode");
      Root.Add_Argument (App, Watched);
      Root.Add_Option (App, Watched_Two);
      Root.Set_Handler (App, Capture'Access);
      Reset_Seen;

      --  Registered once, on the first declaration of the instantiation.
      Bool_Enums.Add_Alias_For (Watched, True, "affirmative");

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "affirmative --mode affirmative");
      begin
         Assert (Run.Code = Root.Exit_Success, "the shared alias must be accepted by both: " & Run.Stderr);
         Assert (Handler_Calls = 1, "the handler must run once");
         Assert (Seen_One_Set and then Seen_One, "the positional must bind True from the shared alias");
         Assert (Seen_Two_Set and then Seen_Two, "the option must bind True from the shared alias");
      end;
   end Test_Two_Declarations_Share_Alias;

   procedure Test_Default_Overloads_Used_When_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.1
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Root.Clear_Translation_Function (App);
      Watched :=
        Bools.Create_Argument
          (Name => "level", Description => "Level", Arity_In => Args.Optional_Single_Arity, Default => True);
      Watched_Two := Bools.Create_Option (Long_Name => "mode", Description => "Mode", Default => True);
      Root.Add_Argument (App, Watched);
      Root.Add_Option (App, Watched_Two);
      Root.Set_Handler (App, Capture'Access);
      Reset_Seen;

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "absent Boolean declarations with defaults must run: " & Run.Stderr);
         Assert (Handler_Calls = 1, "the handler must run once");
         Assert (Seen_One_Set and then Seen_One, "the positional must bind its default True");
         Assert (Seen_Two_Set and then Seen_Two, "the option must bind its default True");
      end;
   end Test_Default_Overloads_Used_When_Absent;

   --  The environment ingress of a Boolean translates each pair (1/0, yes/no, on/off) to its literal and keeps the
   --  received text as its raw value (llr_17_env.35).
   procedure Test_Env_Boolean_Pairs_Translate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.3 llr_17_env.35
      pragma Unreferenced (T);

      procedure Check_Env (Token : String; Expected : Boolean; Label : String) is
         Env     : constant Args.Argument_Access := Bools.Create_Environment_Variable (Name => "FLAG");
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Args.Add_Value_From_Ingress (Env.all, Token, Token, Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), Label & ": must be accepted");
         Assert (Bool_Enums.Get_Value (Env) = Expected, Label & ": typed value");
         Assert (Bool_Enums.Get_Raw_Value (Env) = Token, Label & ": raw value keeps the received text");
      end Check_Env;
   begin
      Check_Env ("1", True, "1");
      Check_Env ("0", False, "0");
      Check_Env ("yes", True, "yes");
      Check_Env ("no", False, "no");
      Check_Env ("on", True, "on");
      Check_Env ("off", False, "off");
   end Test_Env_Boolean_Pairs_Translate;

   --  An environment token that matches no effective spelling is a failure and stores no value; "1" is no spelling
   --  when the numeric pair is disabled (llr_40_typed_booleans.5).
   procedure Test_Env_Boolean_Rejects_Unknown_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.5
      pragma Unreferenced (T);

      procedure Check_Env_Rejected
        (Token : String; Numeric : Boolean; Yes_No : Boolean; On_Off : Boolean; Label : String)
      is
         Env     : constant Args.Argument_Access :=
           Bools.Create_Environment_Variable
             (Name => "FLAG", Enable_Numeric => Numeric, Enable_Yes_No => Yes_No, Enable_On_Off => On_Off);
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Args.Add_Value_From_Ingress (Env.all, Token, Token, Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), Label & ": must be a failure");
         Assert (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Env)) = 0, Label & ": no value must be stored");
      end Check_Env_Rejected;
   begin
      Check_Env_Rejected ("maybe", True, True, True, "maybe");
      Check_Env_Rejected ("1", False, True, True, "1 with numeric off");
      --  Each pair toggle independently decides its own spelling (MC/DC of the translation guards).
      Check_Env_Rejected ("yes", True, False, True, "yes with yes/no off");
      Check_Env_Rejected ("on", True, True, False, "on with on/off off");
   end Test_Env_Boolean_Rejects_Unknown_Token;

   --  A rejected token leaves a Boolean argument or option without value, on both the string and the ingress paths
   --  (ADR-0041); a later accepted token is then the only stored value (llr_40_typed_booleans.5).
   procedure Test_Rejected_Token_Leaves_Argument_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.5
      pragma Unreferenced (T);

      procedure Check_Argument (Arg : Args.Argument_Access; Label : String) is
         Outcome : Aclida.CLI.Types.Validation_Result;
      begin
         Args.Add_Value_From_String (Arg.all, "maybe", Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), Label & ": string path must fail");
         Args.Add_Value_From_Ingress (Arg.all, "maybe", "maybe", Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), Label & ": ingress path must fail");
         Assert
           (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Arg)) = 0,
            Label & ": no value must be stored after the rejections");

         Args.Add_Value_From_String (Arg.all, "yes", Outcome);
         Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), Label & ": yes must be accepted");
         Assert
           (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Arg)) = 1,
            Label & ": exactly one value must be stored");
         Assert (Args.Get_Raw_Value (Arg) = "yes", Label & ": raw value must be yes");
      end Check_Argument;
   begin
      Check_Argument (Bools.Create_Argument (Name => "level"), "positional");
      Check_Argument (Bools.Create_Option (Long_Name => "mode"), "option");
   end Test_Rejected_Token_Leaves_Argument_Unchanged;

   --  The argv "--opt=VALUE" form of a Boolean option translates its aliases like the separate-word form:
   --  the framework dispatches the text primitives, which must reach Boolean_Option's translation.
   --  A description above the 100 000-octet threshold is stored and returned byte for byte.
   procedure Test_Large_Description_Round_Trips (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Boolean description storage is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Big : String (1 .. 120_000);
   begin
      for I in 1 .. 60_000 loop
         Big (2 * I - 1) := Character'Val (16#C3#);
         Big (2 * I) := Character'Val (16#A9#);
      end loop;
      Bool_Enums.Set_Value_Description (True, Big);
      Assert
        (Bool_Enums.Description_Of (True) = Big,
         "a Boolean description above 100 000 octets must come back byte for byte");
      Bool_Enums.Clear_Value_Description (True);
   end Test_Large_Description_Round_Trips;

   procedure Test_Equals_Form_Translates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: equals-form regression of a subset of the literals (llr_40_typed_booleans.3 subset)
      pragma Unreferenced (T);

      procedure Check (Line : String; Expected : Boolean) is
         App : constant Root.Root_Command_Access := Build_App (Option_Shape);
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Line);
      begin
         Assert
           (Run.Code = Root.Exit_Success,
            Line & ": must be accepted, got" & Run.Code'Image & " stderr [" & Run.Stderr & "]");
         Assert (Handler_Calls = 1, Line & ": the handler must run once");
         Assert
           (Seen_One_Set and then Seen_One = Expected,
            Line & ": expected " & Boolean'Image (Expected) & " through the handle");
      end Check;
   begin
      Check ("--mode=yes", True);
      Check ("--mode=NO", False);
      Check ("--mode=1", True);
      Check ("--mode=0", False);
      Check ("--mode=on", True);
   end Test_Equals_Form_Translates;

   --  An environment variable attached to a Boolean option ("APP_FLAG=yes") is an ingress of the framework:
   --  the Enum_Option text ingress must not bypass the yes/no translation.
   procedure Test_Attached_Env_Yes_No_Translates (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: attached-environment regression of the yes and off literals (llr_40_typed_booleans.3 subset)
      pragma Unreferenced (T);

      procedure Check (Value : String; Expected : Boolean) is
         App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      begin
         Root.Clear_Translation_Function (App);
         Watched :=
           Bools.Create_Option
             (Long_Name       => "mode",
              Description     => "Mode",
              Env_Name        => "APP_FLAG",
              Env_Is_Explicit => True,
              Default         => not Expected);
         Root.Add_Option (App, Watched);
         Root.Set_Handler (App, Capture'Access);
         Reset_Seen;
         Integ.Set_Env ("APP_FLAG", Value);
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
         begin
            Assert
              (Run.Code = Root.Exit_Success,
               "APP_FLAG=" & Value & " must be accepted, got" & Run.Code'Image & " stderr [" & Run.Stderr & "]");
            Assert (Handler_Calls = 1, "APP_FLAG=" & Value & ": the handler must run once");
            Assert
              (Seen_One_Set and then Seen_One = Expected,
               "APP_FLAG=" & Value & ": expected " & Boolean'Image (Expected) & " through the handle");
         end;
      end Check;
   begin
      Check ("yes", True);
      Check ("off", False);
   end Test_Attached_Env_Yes_No_Translates;

   procedure Test_Factories_Bind_Defaults_Vector (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.1 llr_40_typed_booleans.3
      pragma Unreferenced (T);
      Yes : Bool_Enums.Value_Vector := Bool_Enums.No_Implicit_Values;
      No  : Bool_Enums.Value_Vector := Bool_Enums.No_Implicit_Values;
   begin
      Bool_Enums.Value_Vectors.Append (Yes, True);
      Bool_Enums.Value_Vectors.Append (No, False);
      declare
         Arg : constant Args.Argument_Access := Bools.Create_Argument (Name => "level", Defaults => Yes);
         Opt : constant Args.Argument_Access := Bools.Create_Option (Long_Name => "mode", Defaults => No);
      begin
         Assert (Bool_Enums.Get_Value (Arg), "an argument created with the default True binds True when absent");
         Assert (not Bool_Enums.Get_Value (Opt), "an option created with the default False binds False when absent");
      end;
   end Test_Factories_Bind_Defaults_Vector;

   procedure Test_Defaults_Vector_Overloads_Bind_When_Absent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_40_typed_booleans.1
      pragma Unreferenced (T);
      App           : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Level_Default : Bool_Enums.Value_Vector := Bool_Enums.Value_Vectors.Empty_Vector;
      Mode_Default  : Bool_Enums.Value_Vector := Bool_Enums.Value_Vectors.Empty_Vector;
   begin
      Root.Clear_Translation_Function (App);
      Bool_Enums.Value_Vectors.Append (Level_Default, False);
      Bool_Enums.Value_Vectors.Append (Mode_Default, True);
      Watched :=
        Bools.Create_Argument
          (Name => "level", Description => "Level", Arity_In => Args.Optional_Single_Arity, Defaults => Level_Default);
      Watched_Two := Bools.Create_Option (Long_Name => "mode", Description => "Mode", Defaults => Mode_Default);
      Root.Add_Argument (App, Watched);
      Root.Add_Option (App, Watched_Two);
      Root.Set_Handler (App, Capture'Access);
      Reset_Seen;

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "absent Boolean declarations with Defaults must run: " & Run.Stderr);
         Assert (Handler_Calls = 1, "the handler must run once");
         Assert (Seen_One_Set and then not Seen_One, "the positional must bind its default False");
         Assert (Seen_Two_Set and then Seen_Two, "the option must bind its default True");
      end;
   end Test_Defaults_Vector_Overloads_Bind_When_Absent;

   procedure Test_Env_Alias_Pairs_Bind_Through_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
   begin
      Assert_Env_Accepted ("yes", True, "env yes");
      Assert_Env_Accepted ("NO", False, "env NO");
      Assert_Env_Accepted ("On", True, "env On");
      Assert_Env_Accepted ("off", False, "env off");
   end Test_Env_Alias_Pairs_Bind_Through_Handle;

   procedure Test_Env_Disabled_Alias_Pair_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
   begin
      Assert_Env_Rejected ("yes", "env yes with yes/no off", Yes_No => False);
      Assert_Env_Rejected ("no", "env no with yes/no off", Yes_No => False);
      Assert_Env_Rejected ("on", "env on with on/off off", On_Off => False);
      Assert_Env_Rejected ("off", "env off with on/off off", On_Off => False);
      Assert_Env_Accepted ("on", True, "env on with yes/no off", Yes_No => False);
      Assert_Env_Accepted ("no", False, "env no with on/off off", On_Off => False);
   end Test_Env_Disabled_Alias_Pair_Rejected;

   procedure Test_Env_Rejection_Lists_Effective_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.11
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Build_Env_App;
   begin
      Integ.Set_Env (Env_Probe, "yess");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "a near miss is a usage error, got" & Run.Code'Image);
         Assert
           (Has
              (Run.Stderr,
               "error: value 'yess' is not one of the allowed values: "
               & "'true'/'yes'/'1'/'on', 'false'/'no'/'0'/'off'"),
            "the diagnostic must list the effective set of the environment variable; stderr: " & Run.Stderr);
         Assert
           (Has (Run.Stderr, "the value comes from the environment variable 'ACLIDA_TYPED_BOOL_PROBE'"),
            "the diagnostic must name the environment variable; stderr: " & Run.Stderr);
         Assert (Handler_Calls = 0, "the handler must not run on a rejected value");
      end;

      --  With the numeric pair disabled, the effective set has no 1/0.
      declare
         Off_App : constant Root.Root_Command_Access := Build_Env_App (Numeric => False);
      begin
         Integ.Set_Env (Env_Probe, "yess");
         declare
            Run : constant Integ.Captured_Run := Integ.Run_Captured (Off_App, "");
         begin
            Assert
              (Run.Code = Root.Exit_Usage_Error, "a near miss is a usage error (numeric off), got" & Run.Code'Image);
            Assert
              (Has
                 (Run.Stderr,
                  "error: value 'yess' is not one of the allowed values: 'true'/'yes'/'on', 'false'/'no'/'off'"),
               "with numeric off the diagnostic must not list 1/0; stderr: " & Run.Stderr);
            Assert (Handler_Calls = 0, "the handler must not run on a rejected value (numeric off)");
         end;
      end;
   end Test_Env_Rejection_Lists_Effective_Set;

   procedure Test_Presence_Env_Allowed_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.16
      pragma Unreferenced (T);
   begin
      Assert
        (Has (Dump_Presence (True, True), "present => true, unset => false"),
         "Presence_Means True with Allow_Empty: present => true, unset => false");
      Assert
        (Has (Dump_Presence (False, True), "present => false, unset => true"),
         "Presence_Means False with Allow_Empty: present => false, unset => true");
      Assert
        (Has (Dump_Presence (True, False), "non-empty => true, empty/unset => false"),
         "Presence_Means True without Allow_Empty: non-empty => true, empty/unset => false");
      Assert
        (Has (Dump_Presence (False, False), "non-empty => false, empty/unset => true"),
         "Presence_Means False without Allow_Empty: non-empty => false, empty/unset => true");
   end Test_Presence_Env_Allowed_Description;

   procedure Test_Presence_Env_Binding_Semantics (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.13
      pragma Unreferenced (T);
   begin
      --  Present and non-empty: the value is synthesised from Presence_Means.
      Assert_Presence_Binding (True, False, True, "x", True, True, Src.Environment, "present, Presence_Means True");
      Assert_Presence_Binding (False, False, True, "x", True, False, Src.Environment, "present, Presence_Means False");

      --  Empty without Allow_Empty_Env: not present, so nothing is synthesised.
      Assert_Presence_Binding (True, False, True, "", False, False, Src.Unset, "empty, Allow_Empty off, Presence True");
      Assert_Presence_Binding
        (False, False, True, "", False, False, Src.Unset, "empty, Allow_Empty off, Presence False");

      --  Empty with Allow_Empty_Env: present, so the value is synthesised.
      Assert_Presence_Binding
        (True, True, True, "", True, True, Src.Environment, "empty, Allow_Empty on, Presence True");
      Assert_Presence_Binding
        (False, True, True, "", True, False, Src.Environment, "empty, Allow_Empty on, Presence False");

      --  Unset: nothing is synthesised, whatever the mode.
      Assert_Presence_Binding (True, False, False, "", False, False, Src.Unset, "unset, Presence True");
      Assert_Presence_Binding
        (False, True, False, "", False, False, Src.Unset, "unset, Presence False, Allow_Empty on");
   end Test_Presence_Env_Binding_Semantics;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Typed_Boolean_Test));
      return Result;
   end Suite;

end Aclida_Typed_Booleans_Tests;
