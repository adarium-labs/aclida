-------------------------------------------------------------------------------
--  Aclida.CLI.Environment.Read_Failure_Tests - Unit Tests for the OS failure of an environment read
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Commands.Root_Command.Internal;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Env_Decisions;
with Aclida.CLI.Env_Diagnostics;
with Aclida.CLI.Env_Reader;
with Aclida.CLI.Env_Text;
with Aclida.CLI.I18n;
with Aclida.CLI.Ingress;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Source;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.CLI.Env_Read_Failures;
with Aclida_Occurrence_Test_Support;
with Aclida_Test_Terminal;
with String_Types;

package body Aclida.CLI.Environment.Read_Failure_Tests is

   use AUnit.Test_Cases.Registration;
   use type Aclida.CLI.Commands.Root_Command.Exit_Code;
   use type Aclida.CLI.Value_Source.Value_Source;
   use type Aclida.OS_Ingress.OS_Error_Code;
   use type String_Types.String_Type;

   package Occ renames Aclida_Occurrence_Test_Support;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Reader renames Aclida.CLI.Env_Reader;
   package Decisions renames Aclida.CLI.Env_Decisions;
   package Names renames Aclida.CLI.Env_Read_Failures;

   function "+" (S : String) return String_Types.String_Type renames String_Types.To_String_Type;

   --  A code above Integer'Last (2 ** 31 - 1), and the largest one: the code is unsigned.
   Big_Code : constant Aclida.OS_Ingress.OS_Error_Code := 3_000_000_000;
   Max_Code : constant Aclida.OS_Ingress.OS_Error_Code := 4_294_967_295;

   Secret : constant String := "s3cr3t-token-value";

   --  A variable that the test build reads from the OS, as the delivered library does.
   Other_Var : constant String := "ACLIDA_RFT_OTHER";

   --  A provider that records its call: it must not be consulted after a rejected binding.
   Provider_Called : Boolean := False;

   type Spy_Provider is new Aclida.CLI.Value_Providers.Value_Provider with null record;

   overriding
   function Name (Self : Spy_Provider) return String_Types.String_Type;

   overriding
   function Lookup
     (Self : Spy_Provider; Long_Name : String_Types.String_Type; Path : Aclida.CLI.Value_Providers.Command_Path)
      return Aclida.CLI.Value_Providers.Lookup_Result;

   overriding
   function Name (Self : Spy_Provider) return String_Types.String_Type is
      pragma Unreferenced (Self);
   begin
      return +"spy-provider";
   end Name;

   overriding
   function Lookup
     (Self : Spy_Provider; Long_Name : String_Types.String_Type; Path : Aclida.CLI.Value_Providers.Command_Path)
      return Aclida.CLI.Value_Providers.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      Provider_Called := True;
      return Aclida.CLI.Value_Providers.Make_Found (+"from-provider");
   end Lookup;

   --  One run of App at the production limit, the standard error and the exit code captured.
   procedure Run
     (App : Root.Root_Command_Access; Line : String; Err : out String_Types.String_Type; Code : out Root.Exit_Code)
   is
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
   begin
      Code := Root.Internal.Run_With_Limit (App, Occ.Argv (Line), Aclida.CLI.Ingress.Argv_Limit, Out_Sink, Err_Sink);
      Err := Aclida_Test_Terminal.Captured (Err_Sink);
   end Run;

   --  The one line of the failure, as the standard error shows it.
   function Line_Of (Var_Name : String; Code : String) return String
   is ("error: could not read environment variable '" & Var_Name & "' (OS error " & Code & ")" & ASCII.LF);

   procedure Test_Lookup_Is_Failure_Or_Classified (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Public_Read_Projects_Failure_On_Unset (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Option_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Flag_Presence_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Presence_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Line_Value_Is_Not_Read (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Binding_Decision_For_A_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Diagnostic_Shape (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Message_Prints_The_Code_Unsigned (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Message_Holds_Nothing_Of_A_Sensitive_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Oversized_Rejection_Is_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   type Read_Failure_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Read_Failure_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Read_Failure_Test_Case);

   overriding
   function Name (T : Read_Failure_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("OS failure of an environment read (A-U3w-11, O-U3w-12)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Read_Failure_Test_Case) is
   begin
      Register_Routine
        (T, Test_Lookup_Is_Failure_Or_Classified'Access, "Lookup: a failure with its code, or a classified reading");
      Register_Routine
        (T, Test_Public_Read_Projects_Failure_On_Unset'Access, "Public Read: a failed read is projected on Unset");
      Register_Routine
        (T, Test_Option_Binding_Rejected'Access, "Option: a failed read rejects the binding, no default, no provider");
      Register_Routine
        (T, Test_Argument_Binding_Rejected'Access, "Argument: a failed read rejects the binding, no default");
      Register_Routine
        (T, Test_Flag_Presence_Binding_Rejected'Access, "Flag: a failed read rejects the presence binding");
      Register_Routine
        (T, Test_Entity_Binding_Rejected'Access, "Environment entity: a failed read rejects the binding");
      Register_Routine
        (T,
         Test_Presence_Entity_Binding_Rejected'Access,
         "Presence environment entity: a failed read rejects the binding");
      Register_Routine
        (T, Test_Command_Line_Value_Is_Not_Read'Access, "A command-line value: its variable is not read");
      Register_Routine
        (T, Test_Binding_Decision_For_A_Failure'Access, "Binding decision: a failure rejects whatever the class");
      Register_Routine (T, Test_Diagnostic_Shape'Access, "Diagnostic: env-read-failed, no span, exact text");
      Register_Routine
        (T, Test_Message_Prints_The_Code_Unsigned'Access, "Message: a code above Integer'Last is printed unsigned");
      Register_Routine
        (T,
         Test_Message_Holds_Nothing_Of_A_Sensitive_Value'Access,
         "Message: nothing of a sensitive value of the variable");
      Register_Routine
        (T, Test_Oversized_Rejection_Is_Unchanged'Access, "Oversized rejection: unchanged by the failing names");
   end Register_Tests;

   procedure Test_Lookup_Is_Failure_Or_Classified (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.46
      pragma Unreferenced (T);
      use Aclida.CLI.Env_Text.Outcomes;
      Limit : constant Natural := Aclida.CLI.Ingress.Argv_Limit;
   begin
      --  A failure keeps its code and carries no class and no octets (the variant has no such component).
      declare
         Failed : constant Reader.Raw_Reading := Reader.Raw_Of_Outcome (Failure (Big_Code), Limit);
      begin
         Assert (Reader.Is_Failed (Failed), "an OS failure is a failure of the lookup");
         Assert (Failed.Code = Big_Code, "the failure keeps its native code");
      end;
      Assert (Reader.Raw_Of_Outcome (Failure (Max_Code), Limit).Code = Max_Code, "the largest code is kept unchanged");

      --  A snapshot is never a failure, whatever its class.
      declare
         Absent : constant Reader.Raw_Reading :=
           Reader.Raw_Of_Outcome (Success (Aclida.OS_Ingress_Value.Of_Octets (Present => False, Raw => "")), Limit);
         Filled : constant Reader.Raw_Reading :=
           Reader.Raw_Of_Outcome (Success (Aclida.OS_Ingress_Value.Of_Octets (Present => True, Raw => "abc")), Limit);
      begin
         Assert (not Reader.Is_Failed (Absent), "an absent variable is not a failure");
         Assert (Absent.Reading.Source = Unset, "an absent variable is Unset");
         Assert (not Reader.Is_Failed (Filled), "a present variable is not a failure");
         Assert (Filled.Reading.Source = Present and then Filled.Raw = "abc", "a present variable keeps its octets");
      end;

      --  Through the production lookup: a failing name fails with its code although it is set, another
      --  name is read from the OS.
      Occ.Set_Env (Names.Option_Name, "abc");
      Occ.Set_Env (Other_Var, "xyz");
      declare
         Failed : constant Reader.Raw_Reading := Reader.Read_Raw (+Names.Option_Name, Limit);
         Other  : constant Reader.Raw_Reading := Reader.Read_Raw (+Other_Var, Limit);
      begin
         Occ.Clear_Env (Names.Option_Name);
         Occ.Clear_Env (Other_Var);
         Assert (Reader.Is_Failed (Failed) and then Failed.Code = 8, "the failed read keeps its code, 8");
         Assert (not Reader.Is_Failed (Other) and then Other.Raw = "xyz", "another variable is read normally");
      end;
   end Test_Lookup_Is_Failure_Or_Classified;

   procedure Test_Public_Read_Projects_Failure_On_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.49
      pragma Unreferenced (T);
   begin
      Occ.Set_Env (Other_Var, "abc");
      Occ.Set_Env (Names.Public_Name, "abc");
      declare
         Read_Other : constant Env_Reading := Read (+Other_Var);
         Reading    : constant Env_Reading := Read (+Names.Public_Name);
      begin
         Occ.Clear_Env (Other_Var);
         Occ.Clear_Env (Names.Public_Name);
         Assert (Read_Other.Source = Present, "a variable read without failure is Present");
         Assert (Reading.Source = Unset, "the public Read gives Unset for a failed read of a set variable");
         Assert (String_Types.Length (Reading.Value) = 0, "the projected reading holds no value");
      end;
   end Test_Public_Read_Projects_Failure_On_Unset;

   procedure Test_Option_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47 llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "name", Env_Name => Names.Option_Name, Env_Is_Explicit => True, Default => "dflt");
      P    : aliased Spy_Provider;
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Occ.Reset_Spies;
      Provider_Called := False;
      Occ.Set_Env (Names.Option_Name, "abc");
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Option_Name);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code, as for a rejected value");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Opt) = Aclida.CLI.Value_Source.Unset,
         "no value and no default is bound to the rejected option");
      Assert (not Provider_Called, "no value provider is consulted");
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Names.Option_Name, "8"),
         "one env-read-failed line, with the explicit name and the code");
   end Test_Option_Binding_Rejected;

   procedure Test_Argument_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47 llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Arg  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Argument
          (Name            => "target",
           Arity_In        => Aclida.CLI.Arguments.Optional_Single_Arity,
           Env_Name        => Names.Argument_Name,
           Env_Is_Explicit => True,
           Default         => "dflt");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Arg);
      Occ.Reset_Spies;
      Occ.Set_Env (Names.Argument_Name, "abc");
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Argument_Name);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Arg) = Aclida.CLI.Value_Source.Unset,
         "no value and no default is bound to the rejected argument");
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Names.Argument_Name, "5"),
         "one env-read-failed line, with the explicit name and the code");
   end Test_Argument_Binding_Rejected;

   procedure Test_Flag_Presence_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47 llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Flag : constant Aclida.CLI.Arguments.Flag_Access := Aclida.CLI.Arguments.New_Flag (Long_Name => "verbose");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      --  An unset flag binds by presence only: the failure, which hides whether the variable exists,
      --  rejects that binding too. The name is the effective one, derived from the prefix and the long
      --  name (RFT_VERBOSE); the code is above Integer'Last, printed as the unsigned number it is.
      Root.Set_Env_Prefix (App, +Names.Flag_Prefix);
      Root.Add_Flag (App, Flag);
      Occ.Reset_Spies;
      Occ.Set_Env (Names.Flag_Name, "1");
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Flag_Name);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Flag) = Aclida.CLI.Value_Source.Unset,
         "the presence binding of the flag is rejected, not bound");
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of ("RFT_VERBOSE", "4294967295"),
         "one env-read-failed line, with the derived name and the unsigned code");
   end Test_Flag_Presence_Binding_Rejected;

   procedure Test_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47 llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Var  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => Names.Entity_Name, Default => "dflt");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Environment_Variable (App, Var);
      Occ.Reset_Spies;
      Occ.Set_Env (Names.Entity_Name, "abc");
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Entity_Name);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Var) = Aclida.CLI.Value_Source.Unset,
         "no value and no default is bound to the rejected entity");
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Names.Entity_Name, "8"),
         "one env-read-failed line, with the name and the code");
   end Test_Entity_Binding_Rejected;

   procedure Test_Presence_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47 llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Var  : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Types.Constrained.Booleans.Create_Presence_Environment_Variable
          (Name => Names.Presence_Name, Presence_Means => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Environment_Variable (App, Var);
      Occ.Reset_Spies;
      Occ.Set_Env (Names.Presence_Name, "1");
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Presence_Name);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Var) = Aclida.CLI.Value_Source.Unset,
         "the presence binding is rejected, not bound");
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Names.Presence_Name, "8"),
         "one env-read-failed line, with the name and the code");
   end Test_Presence_Entity_Binding_Rejected;

   procedure Test_Command_Line_Value_Is_Not_Read (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.50
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Env_Name => Names.Option_Name, Env_Is_Explicit => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Reset_Spies;
      Run (App, "--name cli", Err, Code);
      Assert (Code = Root.Exit_Success, "a command-line value wins: the failing read is not even attempted");
      Assert (String_Types.Length (Err) = 0, "nothing is reported");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Opt) = Aclida.CLI.Value_Source.CLI,
         "the value comes from the command line");
   end Test_Command_Line_Value_Is_Not_Read;

   procedure Test_Binding_Decision_For_A_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the decision unit of llr_17_env.47, observed end to end by the binding tests of that LLR
      pragma Unreferenced (T);
      use Decisions;
   begin
      for Class in Aclida.CLI.Env_Text.Env_Class loop
         for Presence_Only in Boolean loop
            for Allow_Empty in Boolean loop
               Assert
                 (Binding_Of_Read (True, Class, Presence_Only, Allow_Empty) = Reject_Failed,
                  "a failed read is rejected whatever the class and the binding");
               Assert
                 (Binding_Of_Read (False, Class, Presence_Only, Allow_Empty)
                  = Binding (Class, Presence_Only, Allow_Empty),
                  "a read that did not fail keeps the decision of its class");
            end loop;
         end loop;
      end loop;
   end Test_Binding_Decision_For_A_Failure;

   procedure Test_Diagnostic_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.48
      pragma Unreferenced (T);
      use type Aclida.CLI.Diagnostics.Severity_Level;
      D : constant Aclida.CLI.Diagnostics.Diagnostic := Aclida.CLI.Env_Diagnostics.Read_Failed (+"APP_X", 8);
   begin
      Assert (Aclida.CLI.Diagnostics.Severity (D) = Aclida.CLI.Diagnostics.Error, "the failure is an error");
      Assert
        (String_Types.To_UTF_8 (Aclida.CLI.Diagnostics.Code (D)) = "env-read-failed",
         "the error code is env-read-failed");
      Assert (Aclida.CLI.Diagnostics.Span_Count (D) = 0, "the error has no span");
      Assert
        (Aclida.CLI.I18n.Text (Aclida.CLI.Diagnostics.Message (D))
         = "could not read environment variable 'APP_X' (OS error 8)",
         "the message is the catalogue line, exactly");
   end Test_Diagnostic_Shape;

   procedure Test_Message_Prints_The_Code_Unsigned (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.48
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.CLI.I18n.Text
           (Aclida.CLI.Diagnostics.Message (Aclida.CLI.Env_Diagnostics.Read_Failed (+"APP_X", Big_Code)))
         = "could not read environment variable 'APP_X' (OS error 3000000000)",
         "a code above Integer'Last is printed in full, without sign");
      Assert
        (Aclida.CLI.I18n.Text
           (Aclida.CLI.Diagnostics.Message (Aclida.CLI.Env_Diagnostics.Read_Failed (+"APP_X", Max_Code)))
         = "could not read environment variable 'APP_X' (OS error 4294967295)",
         "the largest code is printed in full, without sign");
   end Test_Message_Prints_The_Code_Unsigned;

   procedure Test_Message_Holds_Nothing_Of_A_Sensitive_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "token", Env_Name => Names.Secret_Name, Env_Is_Explicit => True, Sensitive => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Set_Env (Names.Secret_Name, Secret);
      Run (App, "", Err, Code);
      Occ.Clear_Env (Names.Secret_Name);
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Names.Secret_Name, "8"),
         "the line is the failure line alone, with no value of the variable");
      Assert (Ada.Strings.Fixed.Index (String_Types.To_UTF_8 (Err), Secret) = 0, "the secret does not leak");
   end Test_Message_Holds_Nothing_Of_A_Sensitive_Value;

   procedure Test_Oversized_Rejection_Is_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: regression guard, the oversized rejection is not changed by the build that fails other reads
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Opt      : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Env_Name => Other_Var, Env_Is_Explicit => True);
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Set_Env (Other_Var, "abcdefghi");
      Code := Root.Internal.Run_With_Limit (App, Occ.Argv (""), 4, Out_Sink, Err_Sink);
      Occ.Clear_Env (Other_Var);
      Assert (Code = Root.Exit_Usage_Error, "the oversized value ends the run with the usage exit code");
      Assert
        (String_Types.To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink))
         = "error: argument value exceeds the length limit" & ASCII.LF,
         "the oversized line is written once, exactly as before");
   end Test_Oversized_Rejection_Is_Unchanged;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Read_Failure_Test_Case));
      return Result;
   end Suite;

end Aclida.CLI.Environment.Read_Failure_Tests;
