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
with Aclida.CLI.Env_Read_Seam;
with Aclida.CLI.Env_Reader;
with Aclida.CLI.Env_Text;
with Aclida.CLI.Ingress;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Source;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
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
   package Seam renames Aclida.CLI.Env_Read_Seam;
   package Reader renames Aclida.CLI.Env_Reader;
   package Decisions renames Aclida.CLI.Env_Decisions;

   function "+" (S : String) return String_Types.String_Type renames String_Types.To_String_Type;

   --  A code above Integer'Last (2 ** 31 - 1), and the largest one: the code is unsigned.
   Big_Code   : constant Aclida.OS_Ingress.OS_Error_Code := 3_000_000_000;
   Max_Code   : constant Aclida.OS_Ingress.OS_Error_Code := 4_294_967_295;
   --  ERROR_NOT_ENOUGH_MEMORY.
   Small_Code : constant Aclida.OS_Ingress.OS_Error_Code := 8;

   Secret : constant String := "s3cr3t-token-value";

   Option_Var   : constant String := "ACLIDA_READ_FAILURE_TEST_OPTION";
   Argument_Var : constant String := "ACLIDA_READ_FAILURE_TEST_ARGUMENT";
   Entity_Var   : constant String := "ACLIDA_READ_FAILURE_TEST_ENTITY";
   Presence_Var : constant String := "ACLIDA_READ_FAILURE_TEST_PRESENCE";
   Secret_Var   : constant String := "ACLIDA_READ_FAILURE_TEST_SECRET";
   Other_Var    : constant String := "ACLIDA_READ_FAILURE_TEST_OTHER";
   Prefix       : constant String := "RFT";
   Flag_Var     : constant String := "RFT_VERBOSE";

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
   procedure Test_Message_Names_The_Effective_Variable (T : in out AUnit.Test_Cases.Test_Case'Class);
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
      return AUnit.Format ("OS failure of an environment read (A-U3w-11)");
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
        (T, Test_Argument_Binding_Rejected'Access, "Argument: a failed read rejects the binding, no handler");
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
        (T,
         Test_Message_Names_The_Effective_Variable'Access,
         "Message: the effective variable name, the unsigned code above Integer'Last");
      Register_Routine
        (T,
         Test_Message_Holds_Nothing_Of_A_Sensitive_Value'Access,
         "Message: nothing of a sensitive value of the variable");
      Register_Routine
        (T, Test_Oversized_Rejection_Is_Unchanged'Access, "Oversized rejection: unchanged by a failure elsewhere");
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

      --  Through the production read: the injected failure of one name, and only of that name.
      Occ.Set_Env (Option_Var, "abc");
      Occ.Set_Env (Other_Var, "xyz");
      Seam.Inject_Failure (Option_Var, Small_Code);
      declare
         Failed : constant Reader.Raw_Reading := Reader.Read_Raw (+Option_Var, Limit);
         Other  : constant Reader.Raw_Reading := Reader.Read_Raw (+Other_Var, Limit);
      begin
         Assert (Reader.Is_Failed (Failed) and then Failed.Code = Small_Code, "the injected read fails with its code");
         Assert (not Reader.Is_Failed (Other) and then Other.Raw = "xyz", "another variable is read normally");
      end;
      Seam.Clear_Failure;
      Assert (not Reader.Is_Failed (Reader.Read_Raw (+Option_Var, Limit)), "no failure once the injection is cleared");
      Occ.Clear_Env (Option_Var);
      Occ.Clear_Env (Other_Var);
   end Test_Lookup_Is_Failure_Or_Classified;

   procedure Test_Public_Read_Projects_Failure_On_Unset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.49
      pragma Unreferenced (T);
   begin
      Occ.Set_Env (Option_Var, "abc");
      Assert (Read (+Option_Var).Source = Present, "the variable is read Present before the failure");
      Seam.Inject_Failure (Option_Var, Big_Code);
      declare
         Reading : constant Env_Reading := Read (+Option_Var);
      begin
         Assert (Reading.Source = Unset, "the public Read gives Unset for a failed read");
         Assert (String_Types.Length (Reading.Value) = 0, "the projected reading holds no value");
      end;
      Seam.Clear_Failure;
      Occ.Clear_Env (Option_Var);
   end Test_Public_Read_Projects_Failure_On_Unset;

   procedure Test_Option_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "name", Env_Name => Option_Var, Env_Is_Explicit => True, Default => "dflt");
      P    : aliased Spy_Provider;
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Occ.Reset_Spies;
      Provider_Called := False;
      Occ.Set_Env (Option_Var, "abc");
      Seam.Inject_Failure (Option_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Occ.Clear_Env (Option_Var);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code, as for a rejected value");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Opt) = Aclida.CLI.Value_Source.Unset,
         "no value and no default is bound to the rejected option");
      Assert (not Provider_Called, "no value provider is consulted");
   end Test_Option_Binding_Rejected;

   procedure Test_Argument_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Arg  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Argument
          (Name            => "target",
           Arity_In        => Aclida.CLI.Arguments.Optional_Single_Arity,
           Env_Name        => Argument_Var,
           Env_Is_Explicit => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Arg);
      Occ.Reset_Spies;
      Occ.Set_Env (Argument_Var, "abc");
      Seam.Inject_Failure (Argument_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Occ.Clear_Env (Argument_Var);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run: no default and no handler follow the rejection");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Arg) = Aclida.CLI.Value_Source.Unset,
         "the rejected argument holds no value");
   end Test_Argument_Binding_Rejected;

   procedure Test_Flag_Presence_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Flag : constant Aclida.CLI.Arguments.Flag_Access := Aclida.CLI.Arguments.New_Flag (Long_Name => +"verbose");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Set_Env_Prefix (App, +Prefix);
      Root.Add_Flag (App, Flag);
      Occ.Reset_Spies;
      --  An unset flag is its presence only: the variable would bind by presence, so the failure, which
      --  hides whether it exists, rejects the binding too.
      Seam.Inject_Failure (Flag_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Flag) = Aclida.CLI.Value_Source.Unset,
         "the presence binding of the flag is rejected, not bound");
   end Test_Flag_Presence_Binding_Rejected;

   procedure Test_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Var  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => Entity_Var, Default => "dflt");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Environment_Variable (App, Var);
      Occ.Reset_Spies;
      Occ.Set_Env (Entity_Var, "abc");
      Seam.Inject_Failure (Entity_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Occ.Clear_Env (Entity_Var);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Var) = Aclida.CLI.Value_Source.Unset,
         "no value and no default is bound to the rejected entity");
   end Test_Entity_Binding_Rejected;

   procedure Test_Presence_Entity_Binding_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Var  : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Types.Constrained.Booleans.Create_Presence_Environment_Variable
          (Name => Presence_Var, Presence_Means => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Environment_Variable (App, Var);
      Occ.Reset_Spies;
      Occ.Set_Env (Presence_Var, "1");
      Seam.Inject_Failure (Presence_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Occ.Clear_Env (Presence_Var);
      Assert (Code = Root.Exit_Usage_Error, "the run ends with the usage exit code");
      Assert (Occ.No_Handler_Ran, "the handler does not run");
      Assert
        (Aclida.CLI.Arguments.Get_Value_Source (Var) = Aclida.CLI.Value_Source.Unset,
         "the presence binding is rejected, not bound");
   end Test_Presence_Entity_Binding_Rejected;

   procedure Test_Command_Line_Value_Is_Not_Read (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.50
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Env_Name => Option_Var, Env_Is_Explicit => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Reset_Spies;
      Seam.Inject_Failure (Option_Var, Small_Code);
      Run (App, "--name cli", Err, Code);
      Seam.Clear_Failure;
      Assert (Code = Root.Exit_Success, "a command-line value wins: the failed read is not even attempted");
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
      D : constant Aclida.CLI.Diagnostics.Diagnostic := Aclida.CLI.Env_Diagnostics.Read_Failed (+"APP_X", Small_Code);
   begin
      Assert (Aclida.CLI.Diagnostics.Severity (D) = Aclida.CLI.Diagnostics.Error, "the failure is an error");
      Assert
        (String_Types.To_UTF_8 (Aclida.CLI.Diagnostics.Code (D)) = "env-read-failed",
         "the error code is env-read-failed");
      Assert (Aclida.CLI.Diagnostics.Span_Count (D) = 0, "the error has no span");
      Assert
        (String_Types.To_UTF_8 (Aclida.CLI.Diagnostics.Message (D).Text)
         = "could not read environment variable 'APP_X' (OS error 8)",
         "the message is the catalogue line, exactly");
   end Test_Diagnostic_Shape;

   procedure Test_Message_Names_The_Effective_Variable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Flag : constant Aclida.CLI.Arguments.Flag_Access := Aclida.CLI.Arguments.New_Flag (Long_Name => +"verbose");
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      --  The name is the effective one, derived from the prefix and the long name (RFT_VERBOSE); the code
      --  is above Integer'Last, so it is printed as the unsigned number it is.
      Root.Set_Env_Prefix (App, +Prefix);
      Root.Add_Flag (App, Flag);
      Seam.Inject_Failure (Flag_Var, Big_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Flag_Var, "3000000000"),
         "the line names the derived variable and the unsigned decimal code, once");
      Assert
        (String_Types.To_UTF_8
           (Aclida.CLI.Diagnostics.Message (Aclida.CLI.Env_Diagnostics.Read_Failed (+"APP_X", Max_Code)).Text)
         = "could not read environment variable 'APP_X' (OS error 4294967295)",
         "the largest code is printed in full, without sign");
   end Test_Message_Names_The_Effective_Variable;

   procedure Test_Message_Holds_Nothing_Of_A_Sensitive_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.48
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Occ.New_App;
      Opt  : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "token", Env_Name => Secret_Var, Env_Is_Explicit => True, Sensitive => True);
      Err  : String_Types.String_Type;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Set_Env (Secret_Var, Secret);
      Seam.Inject_Failure (Secret_Var, Small_Code);
      Run (App, "", Err, Code);
      Seam.Clear_Failure;
      Occ.Clear_Env (Secret_Var);
      Assert
        (String_Types.To_UTF_8 (Err) = Line_Of (Secret_Var, "8"),
         "the line is the failure line alone, with no value of the variable");
      Assert (Ada.Strings.Fixed.Index (String_Types.To_UTF_8 (Err), Secret) = 0, "the secret does not leak");
   end Test_Message_Holds_Nothing_Of_A_Sensitive_Value;

   procedure Test_Oversized_Rejection_Is_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: regression guard, the oversized rejection is not changed by the failure of another read
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Opt      : constant Aclida.CLI.Arguments.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Env_Name => Option_Var, Env_Is_Explicit => True);
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Opt);
      Occ.Set_Env (Option_Var, "abcdefghi");
      Seam.Inject_Failure (Other_Var, Small_Code);
      Code := Root.Internal.Run_With_Limit (App, Occ.Argv (""), 4, Out_Sink, Err_Sink);
      Seam.Clear_Failure;
      Occ.Clear_Env (Option_Var);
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
