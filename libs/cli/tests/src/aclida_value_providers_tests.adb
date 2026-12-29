-------------------------------------------------------------------------------
--  Aclida_Value_Providers_Tests - TDD Tests for Pluggable Value Providers (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-SHELL-003)   @relation(FUNC-SHELL-003-A)
--    @relation(FUNC-SHELL-003-B) @relation(FUNC-SHELL-003-C)
--    @relation(FUNC-SHELL-003-D) @relation(FUNC-SHELL-003-E)
--    @relation(FUNC-SHELL-003-F) @relation(FUNC-SHELL-002-C)

with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with Aclida_Registry_Test_Support;
with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.Errors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Arity;
with Aclida.CLI.Context;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Hooks;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Validation;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Providers.Handle;
with Aclida.CLI.Value_Providers.Handle.Callbacks;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Commands.Root_Command.Internal;
with Aclida.CLI.Native_Vectors;
with Aclida_Test_Terminal;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;

with Aclida_Integration_Support;

package body Aclida_Value_Providers_Tests is

   use AUnit.Assertions;

   package Args renames Aclida.CLI.Arguments;
   package VP renames Aclida.CLI.Value_Providers;
   package VS renames Aclida.CLI.Value_Source;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Errs renames Aclida.Errors;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Cmd renames Aclida.CLI.Command;
   package Hks renames Aclida.CLI.Hooks;
   package SC renames Aclida.CLI.Shortcuts;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Val renames Aclida.CLI.Validation;
   package Vec renames Aclida.Containers.String_Vectors;

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   type Port_Range is range 0 .. 65_535;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Range);

   --  Rejects one otherwise-valid port: the conversion of "12345" succeeds,
   --  only the registered validator rejects it (llr_20_shell.15).
   function Reject_Port_12345 (Value : Port_Range) return Aclida.CLI.Types.Validation_Result;

   function Reject_Port_12345 (Value : Port_Range) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = 12_345 then
         return Aclida.CLI.Types.Validation_Failure ("port 12345 is not allowed");
      end if;

      return Aclida.CLI.Types.Validation_Success;
   end Reject_Port_12345;

   --  Handler spy: the provider-validation scenarios check whether a handler ran.
   Port_Handler_Runs : Natural := 0;

   procedure Port_Handler (Context : in out Aclida.CLI.Context.Execution_Context);

   procedure Port_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Port_Handler_Runs := Port_Handler_Runs + 1;
   end Port_Handler;

   type Log_Level is (Trace, Debug, Info, Warn, Err);
   pragma Unreferenced (Trace, Debug, Warn, Err);
   package Enum_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);

   use type VP.Lookup_Status;
   use type CO.Status_Type;
   use type VS.Value_Source;
   use type Root.Exit_Code;

   ---------------------------------------------------------------------------
   --  In-Test Stub Provider
   ---------------------------------------------------------------------------
   --
   --  Stub_Provider is the concrete Value_Provider used throughout these
   --  tests (and reusable by Phase-6 implementation work and examples).  It
   --  returns a configurable canned outcome from Lookup; by default it returns
   --  a single canned Found value for any long name, but it can be configured
   --  to Absent / Skipped / Failed, or to match only a specific long name.

   type Stub_Provider is new VP.Value_Provider with record
      Id             : Natural := 0;
      Outcome        : VP.Lookup_Status := VP.Found;
      Match_Name     : String_Type := To_String_Type ("");     --  empty = match any
      Canned_Value   : String_Type := To_String_Type ("from-provider");
      Sensitive      : Boolean := False;
      --  A provider is allowed to return an empty public Name (no
      --  non-empty contract); Name_Empty exercises that supported case.
      Name_Empty     : Boolean := False;
      --  A80: the Failed outcome's error text and its sensitivity flag.
      Failed_Message : String_Type := To_String_Type ("stub provider failure");
   end record;

   overriding
   function Name (Self : Stub_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Stub_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : Stub_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      if Self.Name_Empty then
         return "";
      end if;
      return "stub-" & Self.Id'Image;
   end Name;

   overriding
   function Lookup
     (Self : Stub_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
      Matches : constant Boolean :=
        Length (Self.Match_Name) = 0 or else String_Types.To_UTF_8 (Self.Match_Name) = Long_Name;
   begin
      if not Matches then
         return VP.Make_Skipped;
      end if;

      case Self.Outcome is
         when VP.Found   =>
            declare
               Values : VP.Value_Vector := VP.Empty_Values;
            begin
               VP.Append (Values, String_Types.To_UTF_8 (Self.Canned_Value));
               return VP.Make_Found (Values, Self.Sensitive);
            end;

         when VP.Absent  =>
            return VP.Make_Absent;

         when VP.Skipped =>
            return VP.Make_Skipped;

         when VP.Failed  =>
            return
              VP.Make_Failed
                (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Self.Failed_Message))),
                 Self.Sensitive);
      end case;
   end Lookup;

   ---------------------------------------------------------------------------
   --  Local Helpers
   ---------------------------------------------------------------------------

   function Contains (Source, Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Lookup_Result Constructors & Inspectors (FUNC-SHELL-003-A/-D/-E)
   ---------------------------------------------------------------------------

   procedure Test_Make_Found_Empty_Values (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      R : constant VP.Lookup_Result := VP.Make_Found (VP.Empty_Values);
   begin
      Assert (VP.Status (R) = VP.Found, "Status must be Found");
      Assert (VP.Is_Found (R), "Is_Found must be True");
      Assert (VP.Length (VP.Values (R)) = 0, "Values of empty-Found must be length 0");
      Assert (not VP.Is_Sensitive (R), "Default Sensitive must be False");
   end Test_Make_Found_Empty_Values;

   procedure Test_Make_Found_Multi_Value (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (V, "alpha");
      VP.Append (V, "beta");
      VP.Append (V, "gamma");
      declare
         R    : constant VP.Lookup_Result := VP.Make_Found (V);
         Vals : constant VP.Value_Vector := VP.Values (R);
      begin
         Assert (VP.Is_Found (R), "Multi-value result must be Found");
         Assert (VP.Length (Vals) = 3, "Found result must carry 3 values");
         Assert (To_Latin_1 (To_String_Type (VP.Element (Vals, 1))) = "alpha", "Element 1 round-trip");
         Assert (To_Latin_1 (To_String_Type (VP.Element (Vals, 2))) = "beta", "Element 2 round-trip");
         Assert (To_Latin_1 (To_String_Type (VP.Element (Vals, 3))) = "gamma", "Element 3 round-trip");
      end;
   end Test_Make_Found_Multi_Value;

   procedure Test_Make_Found_Sensitive_True (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Sensitive flag is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (V, "secret");
      declare
         R : constant VP.Lookup_Result := VP.Make_Found (V, Sensitive => True);
      begin
         Assert (VP.Is_Found (R), "Result must be Found");
         Assert (VP.Is_Sensitive (R), "Is_Sensitive must be True when flagged");
      end;
   end Test_Make_Found_Sensitive_True;

   procedure Test_Make_Found_Sensitive_False (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Sensitive flag is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (V, "public");
      declare
         R : constant VP.Lookup_Result := VP.Make_Found (V, Sensitive => False);
      begin
         Assert (not VP.Is_Sensitive (R), "Is_Sensitive must be False when not flagged");
      end;
   end Test_Make_Found_Sensitive_False;

   --  Single-value Make_Found overload (FUNC-SHELL-003-A): one value, no
   --  hand-built Value_Vector; Sensitive flag is honoured.
   procedure Test_Make_Found_Single_Value (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      R : constant VP.Lookup_Result := VP.Make_Found ("localhost");
      S : constant VP.Lookup_Result := VP.Make_Found ("hunter2", Sensitive => True);
   begin
      Assert (VP.Is_Found (R), "Single-value overload must produce Found");
      Assert (VP.Length (VP.Values (R)) = 1, "Single-value overload must hold exactly one value");
      Assert (VP.Element (VP.Values (R), 1) = "localhost", "Value must round-trip");
      Assert (not VP.Is_Sensitive (R), "Default Sensitive must be False");
      Assert (VP.Is_Sensitive (S), "Sensitive => True must be honoured");
   end Test_Make_Found_Single_Value;

   procedure Test_Make_Absent_Status (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Absent state is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      R : constant VP.Lookup_Result := VP.Make_Absent;
   begin
      Assert (VP.Status (R) = VP.Absent, "Status must be Absent");
      Assert (VP.Is_Absent (R), "Is_Absent must be True");
      Assert (not VP.Is_Found (R), "Absent is not Found");
   end Test_Make_Absent_Status;

   procedure Test_Make_Skipped_Status (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Skipped state is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      R : constant VP.Lookup_Result := VP.Make_Skipped;
   begin
      Assert (VP.Status (R) = VP.Skipped, "Status must be Skipped");
      Assert (VP.Is_Skipped (R), "Is_Skipped must be True");
      Assert (not VP.Is_Found (R), "Skipped is not Found");
   end Test_Make_Skipped_Status;

   procedure Test_Inspectors_Mutually_Exclusive (T : in out Value_Providers_Test) is
      --@covers none: the four Lookup_Result states are stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      F : constant VP.Lookup_Result := VP.Make_Found (VP.Empty_Values);
      A : constant VP.Lookup_Result := VP.Make_Absent;
      S : constant VP.Lookup_Result := VP.Make_Skipped;
   begin
      --  Each result satisfies exactly one Is_* inspector.
      Assert
        (VP.Is_Found (F) and then not VP.Is_Absent (F) and then not VP.Is_Skipped (F) and then not VP.Is_Failed (F),
         "Found result must satisfy only Is_Found");
      Assert
        (VP.Is_Absent (A) and then not VP.Is_Found (A) and then not VP.Is_Skipped (A) and then not VP.Is_Failed (A),
         "Absent result must satisfy only Is_Absent");
      Assert
        (VP.Is_Skipped (S) and then not VP.Is_Found (S) and then not VP.Is_Absent (S) and then not VP.Is_Failed (S),
         "Skipped result must satisfy only Is_Skipped");
   end Test_Inspectors_Mutually_Exclusive;

   procedure Test_Make_Failed_Error_Round_Trip (T : in out Value_Providers_Test) is
      --@covers none: the Lookup_Result Failed payload is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      Err : constant Errs.String_Error := Errs.Make_Error ("disk on fire");
      R   : constant VP.Lookup_Result := VP.Make_Failed (Err);
   begin
      Assert (VP.Status (R) = VP.Failed, "Status must be Failed");
      Assert (VP.Is_Failed (R), "Is_Failed must be True");
      Assert (not VP.Is_Found (R), "Failed is not Found");
      Assert (Errs.Get_Message (VP.Error (R)) = "disk on fire", "Error payload must round-trip the message");
   end Test_Make_Failed_Error_Round_Trip;

   ---------------------------------------------------------------------------
   --  Command_Path (FUNC-SHELL-003-A)
   ---------------------------------------------------------------------------

   procedure Test_Empty_Path_Length_Zero (T : in out Value_Providers_Test) is
      --@covers none: Command_Path is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      P : constant VP.Command_Path := VP.Empty_Path;
   begin
      Assert (VP.Length (P) = 0, "Empty_Path must have Length 0");
   end Test_Empty_Path_Length_Zero;

   procedure Test_Append_Segment_Grows_Length (T : in out Value_Providers_Test) is
      --@covers none: Command_Path is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      P0 : constant VP.Command_Path := VP.Empty_Path;
      P1 : constant VP.Command_Path := VP.Append_Segment (P0, "remote");
      P2 : constant VP.Command_Path := VP.Append_Segment (P1, "add");
   begin
      Assert (VP.Length (P1) = 1, "Append_Segment must grow length by 1 (to 1)");
      Assert (VP.Length (P2) = 2, "Append_Segment must grow length by 1 (to 2)");
   end Test_Append_Segment_Grows_Length;

   procedure Test_Segment_Preserves_Order (T : in out Value_Providers_Test) is
      --@covers none: Command_Path is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      P : VP.Command_Path := VP.Empty_Path;
   begin
      P := VP.Append_Segment (P, "remote");
      P := VP.Append_Segment (P, "add");
      Assert (VP.Length (P) = 2, "Path must have 2 segments");
      Assert (To_Latin_1 (To_String_Type (VP.Segment (P, 1))) = "remote", "Segment 1 (outermost) must be 'remote'");
      Assert (To_Latin_1 (To_String_Type (VP.Segment (P, 2))) = "add", "Segment 2 (innermost) must be 'add'");
   end Test_Segment_Preserves_Order;

   ---------------------------------------------------------------------------
   --  Value_Vector (FUNC-SHELL-003-A)
   ---------------------------------------------------------------------------

   procedure Test_Empty_Values_Length_Zero (T : in out Value_Providers_Test) is
      --@covers none: Value_Vector is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : constant VP.Value_Vector := VP.Empty_Values;
   begin
      Assert (VP.Length (V) = 0, "Empty_Values must have Length 0");
   end Test_Empty_Values_Length_Zero;

   procedure Test_Append_Grows_Length (T : in out Value_Providers_Test) is
      --@covers none: Value_Vector is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (V, "one");
      Assert (VP.Length (V) = 1, "Append must grow length to 1");
      VP.Append (V, "two");
      Assert (VP.Length (V) = 2, "Append must grow length to 2");
   end Test_Append_Grows_Length;

   procedure Test_Element_Preserves_Order (T : in out Value_Providers_Test) is
      --@covers none: Value_Vector is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      V : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (V, "first");
      VP.Append (V, "second");
      VP.Append (V, "third");
      Assert (To_Latin_1 (To_String_Type (VP.Element (V, 1))) = "first", "Element 1 preserves order");
      Assert (To_Latin_1 (To_String_Type (VP.Element (V, 2))) = "second", "Element 2 preserves order");
      Assert (To_Latin_1 (To_String_Type (VP.Element (V, 3))) = "third", "Element 3 preserves order");
   end Test_Element_Preserves_Order;

   --  The equality of two Value_Vector compares their texts element by element (Same_Text).
   procedure Test_Value_Vector_Equality_Compares_Texts (T : in out Value_Providers_Test) is
      --@covers none: Value_Vector is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      use type VP.Value_Vector;
      Left  : VP.Value_Vector := VP.Empty_Values;
      Same  : VP.Value_Vector := VP.Empty_Values;
      Other : VP.Value_Vector := VP.Empty_Values;
   begin
      VP.Append (Left, "alpha");
      VP.Append (Left, "beta");
      VP.Append (Same, "alpha");
      VP.Append (Same, "beta");
      VP.Append (Other, "alpha");
      VP.Append (Other, "gamma");

      Assert (Left = Same, "vectors with the same texts in the same order shall be equal");
      Assert (not (Left = Other), "vectors that differ in one text shall not be equal");
   end Test_Value_Vector_Equality_Compares_Texts;

   ---------------------------------------------------------------------------
   --  Register_Value_Provider Ordering (FUNC-SHELL-003-B)
   ---------------------------------------------------------------------------

   procedure Test_Value_Provider_Capacity (T : in out Value_Providers_Test) is
      --@covers none: the capacity of the value providers has no requirement (proposed: llr_20_shell clause on
      --  Max_Value_Providers, see the U5e R-CAP-B report)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P : aliased Stub_Provider := (VP.Value_Provider with Id => 1, others => <>);
   begin
      Assert (Root.Value_Provider_Count (R) = 0, "A new root has no value provider");
      for I in 1 .. Root.Max_Value_Providers loop
         Root.Register_Value_Provider (R, P'Unchecked_Access);
         Assert (Root.Value_Provider_Count (R) = I, "Each registration adds exactly one provider");
      end loop;
      Assert (Root.Value_Provider_Count (R) = Root.Max_Value_Providers, "The registry is full before the refusal");
      begin
         Root.Register_Value_Provider (R, P'Unchecked_Access);
         Assert (False, "A provider past Max_Value_Providers must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Value_Provider_Count (R) = Root.Max_Value_Providers, "The count is unchanged after the refusal");
      begin
         Root.Register_Value_Provider (R.all, P'Unchecked_Access);
         Assert (False, "The in-out form is refused at the bound too");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Value_Provider_Count (R.all) = Root.Max_Value_Providers, "The count is still unchanged");
   end Test_Value_Provider_Capacity;

   procedure Test_Register_Three_Providers (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name", Default => "declared-default");
      P1   : aliased Stub_Provider :=
        (VP.Value_Provider
         with Id => 1, Match_Name => To_String_Type ("name"), Canned_Value => To_String_Type ("first"), others => <>);
      P2   : aliased Stub_Provider :=
        (VP.Value_Provider
         with Id => 2, Match_Name => To_String_Type ("name"), Canned_Value => To_String_Type ("second"), others => <>);
      P3   : aliased Stub_Provider :=
        (VP.Value_Provider
         with Id => 3, Match_Name => To_String_Type ("name"), Canned_Value => To_String_Type ("third"), others => <>);
      Code : Root.Exit_Code;
   begin
      --  Registration is observable through the binding phase: three providers
      --  register successfully, and the registration order is the consultation
      --  order, so the first registered provider's Found value beats the
      --  declared default (llr_20_shell.3 provider > default).
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P1'Unchecked_Access);
      Root.Register_Value_Provider (R.all, P2'Unchecked_Access);
      Root.Register_Value_Provider (R.all, P3'Unchecked_Access);
      Code := Root.Run (R);

      Assert (Code = Root.Exit_Success, "the run succeeds");
      Assert
        (Args.Get_Value (Opt) = "first",
         "Registration order is consultation order: the first registered provider must win");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "A provider-supplied value must record Value_Source = Configuration_Provider");
   end Test_Register_Three_Providers;

   procedure Test_Stub_Provider_Name (T : in out Value_Providers_Test) is
      --@covers none: the provider Name primitive is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      P : constant Stub_Provider := (VP.Value_Provider with Id => 7, others => <>);
   begin
      Assert
        (Contains (To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name)), "stub-"),
         "Stub provider Name must carry the 'stub-' prefix");
   end Test_Stub_Provider_Name;

   procedure Test_Stub_Provider_Lookup_Found (T : in out Value_Providers_Test) is
      --@covers none: the provider Lookup primitive is stated by review-verified llr_20_shell.10
      pragma Unreferenced (T);
      P : constant Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type ("hello"), others => <>);
      R : constant VP.Lookup_Result := VP.Value_Provider'Class (P).Lookup ("anything", VP.Empty_Path);
   begin
      Assert (VP.Is_Found (R), "Default stub Lookup must return Found");
      Assert (VP.Length (VP.Values (R)) = 1, "Found result must carry one canned value");
      Assert
        (To_Latin_1 (To_String_Type (VP.Element (VP.Values (R), 1))) = "hello",
         "Canned value must round-trip through Lookup");
   end Test_Stub_Provider_Lookup_Found;

   ---------------------------------------------------------------------------
   --  Multi-Value Default Accessors (FUNC-SHELL-002-C / FUNC-SHELL-003)
   ---------------------------------------------------------------------------

   procedure Test_String_Default_Count_And_Value (T : in out Value_Providers_Test) is
      --@covers none: Default_Count/Get_Default_Value accessors on a bare option; no Command IR is serialized (not
      --  llr_21_command_ir_json_dump.22)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name", Default => "anonymous");
   begin
      Assert (Args.Default_Count (Opt) = 1, "String option with a default must report Default_Count = 1");
      Assert
        (Args.Get_Default_Value (Opt, 1) = "anonymous", "Get_Default_Value must return the declared string default");
   end Test_String_Default_Count_And_Value;

   procedure Test_Integer_Default_Count_And_Value (T : in out Value_Providers_Test) is
      --@covers none: Default_Count/Get_Default_Value accessors on a bare option; no Command IR is serialized (not
      --  llr_21_command_ir_json_dump.22)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Default => Port_Range (8080));
   begin
      Assert (Args.Default_Count (Opt) = 1, "Integer option with a default must report Default_Count = 1");
      Assert
        (Contains (Args.Get_Default_Value (Opt, 1), "8080"),
         "Get_Default_Value must render the declared integer default");
   end Test_Integer_Default_Count_And_Value;

   procedure Test_Enumeration_Default_Count_And_Value (T : in out Value_Providers_Test) is
      --@covers none: Default_Count/Get_Default_Value accessors on a bare option; no Command IR is serialized (not
      --  llr_21_command_ir_json_dump.22)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        Enum_Args.Create_Option (Long_Name => "level", Description => "Log level", Default => Info);
   begin
      Assert (Args.Default_Count (Opt) = 1, "Enumeration option with a default must report Default_Count = 1");
      Assert
        (Args.Get_Default_Value (Opt, 1)'Length > 0,
         "Get_Default_Value must render the declared enumeration default as a non-empty string");
   end Test_Enumeration_Default_Count_And_Value;

   procedure Test_No_Default_Count_Zero (T : in out Value_Providers_Test) is
      --@covers none: Default_Count accessor on a bare option; no Command IR is serialized (not
      --  llr_21_command_ir_json_dump.22)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "flagless", Description => "No default here");
   begin
      Assert (Args.Default_Count (Opt) = 0, "Option declared without a default must report Default_Count = 0");
   end Test_No_Default_Count_Zero;

   ---------------------------------------------------------------------------
   --  Precedence / Binding Behaviour
   --
   --  These tests encode the FUNC-SHELL-003-C/-D precedence contract: Run must
   --  consult registered providers for arguments left Unset after the CLI and
   --  environment phases, set Value_Source = Configuration_Provider on a
   --  provider hit, honour first-Found-wins (no merge), let Skipped/Absent fall
   --  through, and never abort on a Failed provider.
   ---------------------------------------------------------------------------

   procedure Test_Provider_Value_When_Otherwise_Unset (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P    : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type ("from-provider"), others => <>);
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "Provider-sourced value must record Value_Source = Configuration_Provider");
      Assert
        (Args.Get_Value (Opt) = "from-provider", "Provider value must be bound when nothing higher-priority is set");
   end Test_Provider_Value_When_Otherwise_Unset;

   procedure Test_Provider_Beats_Default (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name", Default => "default-name");
      P    : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type ("provider-name"), others => <>);
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "Provider must take precedence over the declared default");
      Assert (Args.Get_Value (Opt) = "provider-name", "Provider value must beat the default value");
   end Test_Provider_Beats_Default;

   procedure Test_Skipped_And_Absent_Fall_Through (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt    : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name", Default => "the-default");
      P_Skip : aliased Stub_Provider := (VP.Value_Provider with Id => 1, Outcome => VP.Skipped, others => <>);
      P_Abs  : aliased Stub_Provider := (VP.Value_Provider with Id => 2, Outcome => VP.Absent, others => <>);
      Code   : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P_Skip'Unchecked_Access);
      Root.Register_Value_Provider (R.all, P_Abs'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      --  Both providers decline; resolution must fall through to the default.
      Assert
        (Args.Get_Value_Source (Opt) = VS.Default, "Skipped/Absent providers must fall through to the Default source");
      Assert (Args.Get_Value (Opt) = "the-default", "Value must come from the default when all providers decline");
   end Test_Skipped_And_Absent_Fall_Through;

   procedure Test_First_Found_Wins_No_Merge (T : in out Value_Providers_Test) is
      --@covers none: first-Found-wins and no-merge are stated by review-verified llr_20_shell.12
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt      : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name");
      P_First  : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type ("winner"), others => <>);
      P_Second : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 2, Canned_Value => To_String_Type ("loser"), others => <>);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P_First'Unchecked_Access);
      Root.Register_Value_Provider (R.all, P_Second'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      --  First provider that returns Found wins; no cross-provider merging.
      Assert (Args.Get_Value (Opt) = "winner", "First Found provider must win (registration order)");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Args.Get_Values (Opt))) = 1,
         "Values must not be merged across providers (first-Found-wins)");
   end Test_First_Found_Wins_No_Merge;

   procedure Test_Failed_Provider_Does_Not_Abort (T : in out Value_Providers_Test) is
      --@covers none: Failed-provider continuation is stated by review-verified llr_20_shell.13
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "name", Description => "A name");
      P_Fail  : aliased Stub_Provider := (VP.Value_Provider with Id => 1, Outcome => VP.Failed, others => <>);
      P_Found : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 2, Canned_Value => To_String_Type ("recovered"), others => <>);
      Code    : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P_Fail'Unchecked_Access);
      Root.Register_Value_Provider (R.all, P_Found'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      --  A Failed provider must not abort resolution; the next provider that
      --  returns Found still supplies the value.
      Assert
        (Args.Get_Value (Opt) = "recovered",
         "A Failed provider must not abort; the next provider must still be consulted");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "Value must still be sourced from a later provider after a Failed one");
   end Test_Failed_Provider_Does_Not_Abort;

   --  llr_20_shell.3: CLI > Environment > Configuration_Provider > Default.
   --  A command-line value must prevent the provider from being consulted.
   procedure Test_CLI_Value_Beats_Provider (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("token"),
           Canned_Value => To_String_Type ("from-provider"),
           others       => <>);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--token from-cli");
      begin
         Assert (Run.Code = Root.Exit_Success, "the run succeeds");
         Assert (Args.Get_Value (Opt) = "from-cli", "a command-line value must win over a registered provider");
         Assert (Args.Get_Value_Source (Opt) = VS.CLI, "the source is CLI, never Configuration_Provider");
      end;
   end Test_CLI_Value_Beats_Provider;

   --  llr_20_shell.3: an environment value must win over the provider and
   --  prevent the provider from being consulted.
   procedure Test_Environment_Value_Beats_Provider (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.3
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P    : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("token"),
           Canned_Value => To_String_Type ("from-provider"),
           others       => <>);
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Args.Set_Env_Name (Opt.all, "ACLIDA_W3RG_TOKEN");
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Aclida_Integration_Support.Set_Env ("ACLIDA_W3RG_TOKEN", "from-env");
      begin
         Code := Root.Run (R);

         Assert (Code = Root.Exit_Success, "the run succeeds");
         Assert (Args.Get_Value (Opt) = "from-env", "an environment value must win over a registered provider");
         Assert
           (Args.Get_Value_Source (Opt) = VS.Environment, "the source is Environment, never Configuration_Provider");
      exception
         when others =>
            --  Restore the process environment before propagating the failure.
            Aclida_Integration_Support.Restore_Env;
            raise;
      end;
      Aclida_Integration_Support.Restore_Env;
   end Test_Environment_Value_Beats_Provider;

   --  llr_20_shell.15: provider values flow through the same coercion pipeline
   --  as CLI/env values, and a conversion failure is a usage error whose
   --  diagnostic names the provider as the value source.
   procedure Test_Provider_Value_Conversion_Failure_Named (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("not-a-number"),
           others       => <>);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error, "a provider value that fails integer coercion must be a usage error");
         Assert
           (Contains (Run.Stderr, "configuration provider '" & P_Name & "'"),
            "the diagnostic must name the provider as the value source: " & Run.Stderr);
      end;
   end Test_Provider_Value_Conversion_Failure_Named;

   --  llr_20_shell.15: a provider value that coerces successfully but is then
   --  rejected by a registered validator is a usage error, the handler does
   --  not run, and the diagnostic names both the provider and the argument.
   procedure Test_Provider_Value_Validator_Rejection_Named (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "", Handler => Port_Handler'Access);
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with Id => 1, Match_Name => To_String_Type ("port"), Canned_Value => To_String_Type ("12345"), others => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Port_Handler_Runs := 0;
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a provider value rejected by a registered validator must be a usage error");
         Assert (Port_Handler_Runs = 0, "no handler must run after a provider-value validation failure");
         Assert (Contains (Run.Stderr, P_Name), "the diagnostic must name the provider: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '--port' comes from the configuration provider '" & P_Name & "'"),
            "the source note must name the argument and the provider: " & Run.Stderr);
      end;
   end Test_Provider_Value_Validator_Rejection_Named;

   --  Positive counterpart of llr_20_shell.15: a valid typed provider value
   --  passes the validator, binds, and the run succeeds with the handler once.
   procedure Test_Provider_Value_Validator_Acceptance (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "", Handler => Port_Handler'Access);
      Opt  : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P    : aliased Stub_Provider :=
        (VP.Value_Provider
         with Id => 1, Match_Name => To_String_Type ("port"), Canned_Value => To_String_Type ("8080"), others => <>);
      Code : Root.Exit_Code;
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Port_Handler_Runs := 0;
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);

      Assert (Code = Root.Exit_Success, "a valid typed provider value must bind and succeed");
      Assert (Port_Handler_Runs = 1, "the handler must run once for a valid provider value");
      Assert (Int_Args.Get_Value (Opt) = Port_Range (8080), "the typed provider value must be bound");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "the source of a provider-bound value must be Configuration_Provider");
   end Test_Provider_Value_Validator_Acceptance;

   --  The octets of "é→😀", well-formed UTF-8.
   function Utf8_Sample return String
   is (Character'Val (16#C3#)
       & Character'Val (16#A9#)
       & Character'Val (16#E2#)
       & Character'Val (16#86#)
       & Character'Val (16#92#)
       & Character'Val (16#F0#)
       & Character'Val (16#9F#)
       & Character'Val (16#98#)
       & Character'Val (16#80#));

   procedure Test_Provider_Utf8_Value_Kept_Exact (T : in out Value_Providers_Test) is
      --@covers none: A-U5b-6.2 provider binding (ADR-0045 section 4); no LLR clause names the provider text
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt  : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => "text", Description => "Text");
      P    : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type (Utf8_Sample), others => <>);
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);
      pragma Unreferenced (Code);

      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "a provider value is bound with the Configuration_Provider source");
      Assert (Args.Get_Value (Opt) = Utf8_Sample, "the well-formed text is kept exactly");
      Assert (Args.Get_Raw_Value (Opt) = Utf8_Sample, "the raw octets are the provider octets, exactly");
   end Test_Provider_Utf8_Value_Kept_Exact;

   package VPH renames Aclida.CLI.Value_Providers.Handle;
   package VPC renames Aclida.CLI.Value_Providers.Handle.Callbacks;

   --  A provider whose name is non-ASCII UTF-8 (U+00E9, octets C3 A9).
   type Utf8_Name_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Utf8_Name_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Utf8_Name_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Lookup
     (Self : Utf8_Name_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   overriding
   function Name (Self : Utf8_Name_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "fournisseur-" & Character'Val (16#C3#) & Character'Val (16#A9#);
   end Name;

   procedure Test_Provider_Name_UTF_8_Value (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.10
      pragma Unreferenced (T);
      P                                : aliased Utf8_Name_Provider;
      Name_Text, Exc_Name, Exc_Message : VPC.Callback_Text;
      Raised                           : Boolean;
   begin
      VPC.Try_Name
        (VPH.To_Handle (VP.Value_Provider_Access'(P'Unchecked_Access)), Name_Text, Raised, Exc_Name, Exc_Message);
      Assert (not Raised, "Try_Name must not raise for a UTF-8 provider name");
      Assert
        (VPC.Value (Name_Text) = "fournisseur-" & Character'Val (16#C3#) & Character'Val (16#A9#),
         "Value must return the non-ASCII provider name as UTF-8 text");
   end Test_Provider_Name_UTF_8_Value;

   procedure Test_Provider_Oversized_Value_Rejected (T : in out Value_Providers_Test) is
      --@covers none: A-U5b-6.2 provider binding; the limit is injected small through Run_With_Limit
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt      : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "text", Description => "Text");
      P        : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Canned_Value => To_String_Type ("abcdefghi"), others => <>);
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Out_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Err_Sink : aliased Aclida_Test_Terminal.Terminal :=
        Aclida_Test_Terminal.Open (Aclida_Test_Terminal.Capture, Aclida_Test_Terminal.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Internal.Run_With_Limit (R, Argv, 4, Out_Sink, Err_Sink);

      Assert (Code = Root.Exit_Usage_Error, "an oversized provider value ends the run with the usage exit code");
      Assert (Args.Get_Value_Source (Opt) = VS.Unset, "no value of the oversized provider result is bound");
      Assert
        (String_Types.To_UTF_8 (Aclida_Test_Terminal.Captured (Err_Sink))
         = "error: argument value exceeds the length limit" & ASCII.LF,
         "the rejection line is written once, exactly");
   end Test_Provider_Oversized_Value_Rejected;

   --  llr_20_shell.14: a Found result marked Sensitive that fails coercion
   --  must not leak the raw value, even though the application did NOT declare
   --  the argument sensitive.  A generic line names the argument and the
   --  provider source note is kept.
   procedure Test_Provider_Sensitive_Conversion_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("s3cr3t-not-a-number"),
           Sensitive    => True,
           others       => <>);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error, "a sensitive provider value that fails coercion must be a usage error");
         Assert
           (not Contains (Run.Stderr, "s3cr3t-not-a-number"), "the raw sensitive value must not leak: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '" & P_Name & "' is not valid"),
            "the generic masked line must name the provider: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "configuration provider '" & P_Name & "'"),
            "the source note must still name the provider: " & Run.Stderr);
         Assert (Args.Is_Sensitive (Opt), "the provider's Sensitive flag must mark the argument sensitive");
      end;
   end Test_Provider_Sensitive_Conversion_Masked;

   --  llr_20_shell.14: a Found result marked Sensitive that coerces but is
   --  rejected by a validator must emit the A48 generic rejection naming the
   --  argument, never the validator's text nor the raw value, without the
   --  application declaring the argument sensitive.
   procedure Test_Provider_Sensitive_Validator_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => True,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a sensitive provider value rejected by a validator must be a usage error");
         Assert
           (not Contains (Run.Stderr, "port 12345 is not allowed"), "the validator text must not leak: " & Run.Stderr);
         Assert (not Contains (Run.Stderr, "12345"), "the raw provider value must not leak: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '" & P_Name & "' does not pass validation"),
            "the A48 generic rejection must name the provider: " & Run.Stderr);
         Assert (Args.Is_Sensitive (Opt), "the provider's Sensitive flag must mark the argument sensitive");
      end;
   end Test_Provider_Sensitive_Validator_Masked;

   --  llr_20_shell.14: a value provider is allowed to return an empty public
   --  Name.  A sensitive provider value rejected by a validator must fall back
   --  to the option display name in the generic rejection, never render an
   --  empty/misleading label, and never leak the raw value.
   procedure Test_Provider_Empty_Name_Validator_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => True,
           Name_Empty   => True,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error, "a sensitive provider value rejected by a validator is a usage error");
         Assert (not Contains (Run.Stderr, "12345"), "the raw provider value must not leak: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '--port' does not pass validation"),
            "an empty provider name must fall back to the option display name: " & Run.Stderr);
         Assert (not Contains (Run.Stderr, "value of  rejected"), "no empty label: " & Run.Stderr);
         Assert (Args.Is_Sensitive (Opt), "the provider's Sensitive flag marks the argument sensitive");
      end;
   end Test_Provider_Empty_Name_Validator_Masked;

   --  llr_20_shell.14 / P1: provider sensitivity is RUN-SCOPED.  The first Run
   --  binds a provider-marked sensitive value and masks it; a second Run on the
   --  SAME root receives a non-sensitive CLI value and must show it, i.e.
   --  Reset_Run_State dropped the run-scoped provider flag and the declared
   --  sensitivity was never overwritten.
   procedure Test_Provider_Sensitivity_Is_Run_Scoped (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => True,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);

      --  Run 1: the provider supplies the sensitive value; the validator
      --  rejects it and the framework masks both the value and the text.
      declare
         First : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert (First.Code = Root.Exit_Usage_Error, "run 1: the provider-sensitive value is a usage error");
         Assert
           (not Contains (First.Stderr, "12345"), "run 1: the provider-sensitive value is masked: " & First.Stderr);
         Assert (Args.Is_Sensitive (Opt), "run 1: the provider flag marks the argument sensitive for the run");
      end;

      --  Run 2: a CLI value bypasses the provider; without a sensitive value
      --  the argument is not sensitive and the ordinary rejection is shown.
      declare
         Second : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--port 12345");
      begin
         Assert (Second.Code = Root.Exit_Usage_Error, "run 2: the CLI value is rejected by the same validator");
         Assert (not Args.Is_Sensitive (Opt), "run 2: provider sensitivity must not outlive its Run");
         Assert
           (Contains (Second.Stderr, "port 12345 is not allowed"),
            "run 2: a non-sensitive CLI value is shown (normal behaviour): " & Second.Stderr);
      end;
   end Test_Provider_Sensitivity_Is_Run_Scoped;

   --  llr_20_shell.14 / F1: a DECLARED Sensitive argument must stay masked
   --  across runs — Reset_Run_State clears only the run-scoped provider half,
   --  never the application's declaration.  Run 1 binds a provider value that
   --  the provider does NOT flag; run 2 binds a non-provider (CLI) value; both
   --  must stay masked because of the declaration alone.
   procedure Test_Declared_Sensitivity_Survives_Reset (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Sensitive => True);
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => False,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Args.Set_Env_Name (Opt.all, "ACLIDA_A83_PORT");
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);

      --  Run 1: provider value, not flagged by the provider; masked by the
      --  application declaration alone.
      declare
         First : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert (First.Code = Root.Exit_Usage_Error, "run 1: the declared-sensitive value is a usage error");
         Assert
           (not Contains (First.Stderr, "12345"), "run 1: the declared-sensitive value is masked: " & First.Stderr);
         Assert (Args.Is_Sensitive (Opt), "run 1: the declared flag is in effect");
      end;

      --  Run 2: an environment value (no provider is consulted); the declared
      --  flag must survive Reset_Run_State and keep masking the rejection.
      --  A CLI-sourced validator failure is not masked today (the A48 path is
      --  Environment/Provider only), so the run-2 value is environment-bound.
      Aclida_Integration_Support.Set_Env ("ACLIDA_A83_PORT", "12345");
      begin
         declare
            Second : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (R, "");
         begin
            Assert (Second.Code = Root.Exit_Usage_Error, "run 2: the environment value is rejected by the validator");
            Assert (Args.Is_Sensitive (Opt), "run 2: a declared Sensitive argument must survive Reset_Run_State");
            Assert
              (not Contains (Second.Stderr, "12345"),
               "run 2: the declared-sensitive value stays masked: " & Second.Stderr);
            Assert
              (Contains (Second.Stderr, "the value of 'ACLIDA_A83_PORT' does not pass validation"),
               "run 2: the generic rejection names the source: " & Second.Stderr);
         end;
      exception
         when others =>
            Aclida_Integration_Support.Restore_Env;
            raise;
      end;
      Aclida_Integration_Support.Restore_Env;
   end Test_Declared_Sensitivity_Survives_Reset;

   --  llr_20_shell.14 / A80: the Sensitive flag is defined for every status —
   --  True on a flagged Found/Failed result, False otherwise (Absent and
   --  Skipped are never sensitive).
   procedure Test_Is_Sensitive_Every_Status (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      Found_Sensitive  : constant VP.Lookup_Result := VP.Make_Found ("v", Sensitive => True);
      Found_Plain      : constant VP.Lookup_Result := VP.Make_Found ("v");
      Failed_Sensitive : constant VP.Lookup_Result :=
        VP.Make_Failed
          (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (To_String_Type ("boom")))),
           Sensitive => True);
      Failed_Plain     : constant VP.Lookup_Result :=
        VP.Make_Failed (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("boom")));
      Absent_Result    : constant VP.Lookup_Result := VP.Make_Absent;
      Skipped_Result   : constant VP.Lookup_Result := VP.Make_Skipped;
   begin
      Assert (VP.Is_Sensitive (Found_Sensitive), "a Found result flagged Sensitive is sensitive");
      Assert (not VP.Is_Sensitive (Found_Plain), "a Found result without the flag is not sensitive");
      Assert (VP.Is_Sensitive (Failed_Sensitive), "a Failed result flagged Sensitive is sensitive (A80)");
      Assert (not VP.Is_Sensitive (Failed_Plain), "a Failed result without the flag is not sensitive");
      Assert (not VP.Is_Sensitive (Absent_Result), "Absent is never sensitive");
      Assert (not VP.Is_Sensitive (Skipped_Result), "Skipped is never sensitive");
   end Test_Is_Sensitive_Every_Status;

   --  llr_20_shell.14 / A80: a Sensitive Failed result whose message embeds the
   --  raw value must not leak it.  The generic provider-failure line (provider
   --  name + argument) stays; the note carrying the provider's text is
   --  suppressed.
   procedure Test_Provider_Sensitive_Failed_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id             => 1,
           Match_Name     => To_String_Type ("token"),
           Outcome        => VP.Failed,
           Failed_Message => To_String_Type ("secret s3cr3t-failed-value rejected"),
           Sensitive      => True,
           others         => <>);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (Contains (Run.Stderr, "the configuration provider '" & P_Name & "' failed for '--token'"),
            "the generic provider-failure line names the provider and the argument: " & Run.Stderr);
         Assert
           (not Contains (Run.Stderr, "s3cr3t-failed-value"),
            "the sensitive Failed payload must not leak: " & Run.Stderr);
      end;
   end Test_Provider_Sensitive_Failed_Masked;

   --  llr_20_shell.13: a non-sensitive Failed result keeps the provider's error
   --  text verbatim as the note on the generic line (unchanged behaviour).
   procedure Test_Provider_Failed_Note_Verbatim (T : in out Value_Providers_Test) is
      --@covers none: the non-sensitive Failed note is stated by review-verified llr_20_shell.13
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id             => 1,
           Match_Name     => To_String_Type ("token"),
           Outcome        => VP.Failed,
           Failed_Message => To_String_Type ("provider backend unreachable"),
           Sensitive      => False,
           others         => <>);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run         : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "");
         P_Name      : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
         --  The F2 finding: assert the promised unchanged rendering is the
         --  generic provider-failure line followed by the payload as a note,
         --  in that order — not merely the payload substring.
         Generic_Pos : constant Natural :=
           Ada.Strings.Fixed.Index
             (Run.Stderr, "error: the configuration provider '" & P_Name & "' failed for '--token'");
         Note_Pos    : constant Natural := Ada.Strings.Fixed.Index (Run.Stderr, "= note: provider backend unreachable");
      begin
         Assert (Generic_Pos > 0, "the generic provider-failure line is rendered: " & Run.Stderr);
         Assert (Note_Pos > 0, "the provider payload is rendered as a note verbatim: " & Run.Stderr);
         Assert (Generic_Pos < Note_Pos, "the generic line precedes its note: " & Run.Stderr);
      end;
   end Test_Provider_Failed_Note_Verbatim;

   ---------------------------------------------------------------------------
   --  Call-order pin (T3-5, review P1). Each provider call appends one letter
   --  to Call_Trace: L for Lookup, N for Name.  The binding must call Name in
   --  the same count and order as before the handle refactor, so that a
   --  stateful or raising provider sees the same call pattern.
   ---------------------------------------------------------------------------

   Call_Trace       : String (1 .. 16) := [others => ' '];
   Call_Trace_Count : Natural := 0;

   procedure Record_Call (Letter : Character) is
   begin
      if Call_Trace_Count < Call_Trace'Last then
         Call_Trace_Count := Call_Trace_Count + 1;
         Call_Trace (Call_Trace_Count) := Letter;
      end if;
   end Record_Call;

   function Recorded_Calls return String
   is (Call_Trace (1 .. Call_Trace_Count));

   type Counting_Provider is new VP.Value_Provider with record
      Outcome : VP.Lookup_Status := VP.Found;
   end record;

   overriding
   function Name (Self : Counting_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Counting_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : Counting_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      Record_Call ('N');
      return "counting";
   end Name;

   overriding
   function Lookup
     (Self : Counting_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
   begin
      --  Only the token option is traced: the built-in shell option is also
      --  bound from the providers, and its lookups must not show in the trace.
      if Long_Name /= "token" then
         return VP.Make_Absent;
      end if;

      Record_Call ('L');
      if Self.Outcome = VP.Failed then
         return VP.Make_Failed (Errs.Make_Error ("counting failure"), False);
      end if;

      declare
         Values : VP.Value_Vector := VP.Empty_Values;
      begin
         VP.Append (Values, "counted-value");
         return VP.Make_Found (Values, False);
      end;
   end Lookup;

   --  A found provider: Name runs four times in the binding (note Params,
   --  note Default, source label, run provider name), after one Lookup.
   procedure Test_Found_Provider_Name_Call_Order (T : in out Value_Providers_Test) is
      --@covers none: call-order pin of the binding (T3-5 review P1); no LLR states the Name call count
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Counting_Provider := (VP.Value_Provider with Outcome => VP.Found);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Call_Trace_Count := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert
           (Recorded_Calls = "LNNNN",
            "found provider: one Lookup then four Name calls, got " & Recorded_Calls & " stderr: " & Run.Stderr);
      end;
   end Test_Found_Provider_Name_Call_Order;

   --  A failed provider: Name runs twice, for the diagnostic's Params and Default.
   procedure Test_Failed_Provider_Name_Call_Order (T : in out Value_Providers_Test) is
      --@covers none: call-order pin of the binding (T3-5 review P1); no LLR states the Name call count
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Counting_Provider := (VP.Value_Provider with Outcome => VP.Failed);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Call_Trace_Count := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert
           (Recorded_Calls = "LNN",
            "failed provider: one Lookup then two Name calls, got " & Recorded_Calls & " stderr: " & Run.Stderr);
      end;
   end Test_Failed_Provider_Name_Call_Order;

   ---------------------------------------------------------------------------
   --  Raising providers (llr_20_shell.54 to .57, ADR-0042 layer 7)
   ---------------------------------------------------------------------------

   Provider_Failure : exception;

   --  Lookup raises for "token" and is Absent for every other argument.
   type Raising_Lookup_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Raising_Lookup_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Raising_Lookup_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Raising_Lookup_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "raising-lookup";
   end Name;

   overriding
   function Lookup
     (Self : Raising_Lookup_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Path);
   begin
      if Long_Name = "token" then
         raise Provider_Failure with "lookup boom";
      end if;

      return VP.Make_Absent;
   end Lookup;

   --  Name raises. Found_On_Token makes the provider resolve "token", so the
   --  Found path of the binding reaches Name; without it, Name is reached only
   --  by the serializer of the __dump-registry handler.
   type Name_Raising_Provider is new VP.Value_Provider with record
      Found_On_Token : Boolean := False;
   end record;

   overriding
   function Name (Self : Name_Raising_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Name_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Name_Raising_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return (raise Provider_Failure with "name boom");
   end Name;

   overriding
   function Lookup
     (Self : Name_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
   begin
      if Self.Found_On_Token and then Long_Name = "token" then
         declare
            Values : VP.Value_Vector := VP.Empty_Values;
         begin
            VP.Append (Values, "raised-name-value");
            return VP.Make_Found (Values, False);
         end;
      end if;

      return VP.Make_Absent;
   end Lookup;

   --  Shortcut provider whose Lookup raises for every token.
   type Raising_Shortcut_Provider is new SC.Shortcut_Provider with null record;

   overriding
   function Name (Self : Raising_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Raising_Shortcut_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Raising_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Raising_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "raising-shortcut";
   end Name;

   overriding
   function Lookup (Self : Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
   begin
      return (raise Provider_Failure with "shortcut boom");
   end Lookup;

   overriding
   function List (Self : Raising_Shortcut_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Raising_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("raising-shortcut: Add not supported"));
   end Add;

   overriding
   procedure Remove
     (Self : in out Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("raising-shortcut: Remove not supported"));
   end Remove;

   --  What an On_Finalize hook observes of the run (llr_20_shell.57).
   Finalize_Error_Seen : Boolean := False;
   Finalize_Exit       : Integer := 0;
   Finalize_Message    : String_Type := To_String_Type ("");

   procedure Observe_Finalize
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Finalize_Error_Seen := Aclida.CLI.Context.Has_Error (Context);
      Finalize_Exit := Aclida.CLI.Context.Get_Exit_Code (Context);
      Finalize_Message := To_String_Type (Aclida.CLI.Context.Get_Error_Message (Context));
      Result := Hks.Hook_Types.Hook_Continue;
   end Observe_Finalize;

   function Mentions (Text : String; Fragment : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Fragment) > 0);

   --  A Lookup that raises while the binding consults it exits with 3, names
   --  the exception and its message on stderr, and the On_Finalize hook
   --  observes the callback-error outcome (llr_20_shell.54, .57).
   procedure Test_Raising_Lookup_Exits_3 (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.54 llr_20_shell.57
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Raising_Lookup_Provider;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Root.Register_Global_Hook (R, Hks.On_Finalize, Observe_Finalize'Access);
      Finalize_Error_Seen := False;
      Finalize_Exit := 0;
      Finalize_Message := To_String_Type ("");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert (Run.Code = Root.Exit_Internal, "a raising lookup exits with 3, got" & Run.Code'Image);
         Assert
           (Mentions (Run.Stderr, "the value provider raised the exception"),
            "stderr names the raised provider: " & Run.Stderr);
         Assert
           (Mentions (Run.Stderr, Ada.Exceptions.Exception_Name (Provider_Failure'Identity)),
            "stderr names the exception: " & Run.Stderr);
         Assert (Mentions (Run.Stderr, "lookup boom"), "stderr carries the exception message: " & Run.Stderr);
         Assert (Finalize_Error_Seen, "the finalizer observes the callback error");
         Assert (Finalize_Exit = Integer (Root.Exit_Internal), "the finalizer observes exit code 3");
         Assert (Mentions (As_UTF_8 (Finalize_Message), "lookup boom"), "the finalizer observes the message");
      end;
   end Test_Raising_Lookup_Exits_3;

   --  A Name that raises on the Found path of the binding exits with 3 and
   --  names the exception and its message (llr_20_shell.54).
   procedure Test_Raising_Name_On_Found_Path_Exits_3 (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.54
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      P   : aliased Name_Raising_Provider := (VP.Value_Provider with Found_On_Token => True);
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert (Run.Code = Root.Exit_Internal, "a raising name on the found path exits with 3, got" & Run.Code'Image);
         Assert
           (Mentions (Run.Stderr, "the value provider raised the exception"),
            "stderr names the raised provider: " & Run.Stderr);
         Assert (Mentions (Run.Stderr, "name boom"), "stderr carries the Name exception message: " & Run.Stderr);
      end;
   end Test_Raising_Name_On_Found_Path_Exits_3;

   --  A found provider whose Name raises from its Raise_From-th call on (the binding calls Name four times).
   Later_Name_Calls : Natural := 0;

   type Later_Name_Raising_Provider is new VP.Value_Provider with record
      Raise_From : Positive := 1;
   end record;

   overriding
   function Name (Self : Later_Name_Raising_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Later_Name_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Later_Name_Raising_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      Later_Name_Calls := Later_Name_Calls + 1;
      if Later_Name_Calls >= Self.Raise_From then
         return (raise Provider_Failure with "name boom");
      end if;
      return "later-raising";
   end Name;

   overriding
   function Lookup
     (Self : Later_Name_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Path);
   begin
      if Long_Name = "token" then
         declare
            Values : VP.Value_Vector := VP.Empty_Values;
         begin
            VP.Append (Values, "later-name-value");
            return VP.Make_Found (Values, False);
         end;
      end if;

      return VP.Make_Absent;
   end Lookup;

   --  A Name that raises on its second, third or fourth call on the Found path (the note, the source label, the
   --  run provider name) exits with 3 as the first call does, and the binding reads no further name
   --  (llr_20_shell.54).
   procedure Test_Raising_Later_Name_Exits_3 (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.54
      pragma Unreferenced (T);
   begin
      for Call in 2 .. 4 loop
         declare
            R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
            Opt : constant Args.Argument_Access :=
              String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
            P   : aliased Later_Name_Raising_Provider := (VP.Value_Provider with Raise_From => Call);
         begin
            Root.Add_Option (R, Opt);
            Root.Register_Value_Provider (R.all, P'Unchecked_Access);
            Later_Name_Calls := 0;
            declare
               Run : constant Aclida_Integration_Support.Captured_Run :=
                 Aclida_Integration_Support.Run_Captured (R, "");
            begin
               Assert
                 (Run.Code = Root.Exit_Internal,
                  "a Name raising from call" & Call'Image & " exits with 3, got" & Run.Code'Image);
               Assert (Mentions (Run.Stderr, "name boom"), "stderr carries the Name exception message: " & Run.Stderr);
               Assert
                 (Later_Name_Calls = Call,
                  "no name is read after the raise: calls" & Later_Name_Calls'Image & " for call" & Call'Image);
            end;
         end;
      end loop;
   end Test_Raising_Later_Name_Exits_3;

   --  A shortcut provider whose Lookup raises exits with 3 (llr_20_shell.55).
   procedure Test_Raising_Shortcut_Provider_Exits_3 (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.55 llr_20_shell.57
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P           : aliased Raising_Shortcut_Provider;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, P'Unchecked_Access, Reg_Result, Reg_Outcome);
      Assert (SC.Is_Success (Reg_Result), "the raising shortcut provider registers");
      Assert (CO.Is_Ok (Reg_Outcome), "the registration of a provider whose Lookup raises is not a List raise");
      Root.Register_Global_Hook (R, Hks.On_Finalize, Observe_Finalize'Access);
      Finalize_Error_Seen := False;
      Finalize_Exit := 0;
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "ci");
      begin
         Assert (Run.Code = Root.Exit_Internal, "a raising shortcut provider exits with 3, got" & Run.Code'Image);
         Assert
           (Mentions (Run.Stderr, "the shortcut provider raised the exception"),
            "stderr names the raised shortcut provider: " & Run.Stderr);
         Assert
           (Mentions (Run.Stderr, "shortcut boom"), "stderr carries the shortcut exception message: " & Run.Stderr);
         Assert (Finalize_Error_Seen, "the finalizer observes the shortcut callback error");
         Assert
           (Finalize_Exit = Integer (Root.Exit_Internal), "the finalizer observes exit code 3 for a shortcut raise");
      end;
   end Test_Raising_Shortcut_Provider_Exits_3;

   --  The __dump-registry serializer calls Name of a registered provider. The
   --  raise is reported as callback-error with exit 3 and nothing leaves Run
   --  (llr_20_shell.54: the serializer inside Run, covered by the handler frame).

   --  First failure wins: a Failed provider result fixes the usage exit code,
   --  and a later provider that raises keeps it while the raise is still
   --  reported as callback-error (llr_20_shell.56).
   procedure Test_Earlier_Failure_Kept_On_Raising_Provider (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.56
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "token", Description => "Auth token");
      Failing : aliased Counting_Provider := (VP.Value_Provider with Outcome => VP.Failed);
      Raiser  : aliased Raising_Lookup_Provider;
   begin
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, Failing'Unchecked_Access);
      Root.Register_Value_Provider (R.all, Raiser'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "the earlier provider failure keeps its usage exit code, got" & Run.Code'Image & " stderr: " & Run.Stderr);
         Assert (Mentions (Run.Stderr, "failed for '--token'"), "stderr keeps the earlier failure: " & Run.Stderr);
         Assert
           (Mentions (Run.Stderr, "the value provider raised the exception"),
            "stderr still reports the raise: " & Run.Stderr);
         Assert (Mentions (Run.Stderr, "lookup boom"), "stderr carries the raised message: " & Run.Stderr);
      end;
   end Test_Earlier_Failure_Kept_On_Raising_Provider;

   --  The __dump-registry early-exit path serializes the registry in the run.
   --  A Name that raises during the dump is reported as callback-error with
   --  exit 3, and nothing leaves Run (llr_20_shell.60).
   procedure Test_Raising_Name_During_Dump_Exits_3 (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.60
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P : aliased Name_Raising_Provider;
   begin
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "__dump-registry");
      begin
         Assert (Run.Code = Root.Exit_Internal, "a raising Name during the dump exits with 3, got" & Run.Code'Image);
         Assert
           (Mentions (Run.Stderr, "a provider raised the exception"),
            "stderr names the raised provider: " & Run.Stderr);
         Assert (Mentions (Run.Stderr, "name boom"), "stderr carries the Name exception message: " & Run.Stderr);
      end;
   end Test_Raising_Name_During_Dump_Exits_3;

   ---------------------------------------------------------------------------
   --  Outcomes as values (human decision 2026-11-06; ADR-0042 layer 7):
   --  Serialize_To_JSON, Bind_Shortcuts and Register_Shortcut_Provider report a
   --  provider exception through their outcome and do not propagate it.
   ---------------------------------------------------------------------------

   --  A static shortcut provider whose Name raises.
   type Name_Raising_Static is new SC.Static_Shortcut_Provider with null record;

   overriding
   function Name (Self : Name_Raising_Static) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Name (Self : Name_Raising_Static) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return (raise Provider_Failure with "name boom");
   end Name;

   --  A static shortcut provider whose token list raises.
   type List_Raising_Static is new SC.Static_Shortcut_Provider with null record;

   overriding
   function List (Self : List_Raising_Static) return SC.Entries;

   overriding
   function List (Self : List_Raising_Static) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return (raise Provider_Failure with "list boom");
   end List;

   --  The outcome of a serialization whose value provider Name raises is
   --  Callback_Raised with the exception name and message, no document, and
   --  no exception leaves the call (llr_21_command_ir_json_dump.26).
   procedure Test_Serialize_Raising_Name_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      P          : aliased Name_Raising_Provider;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, P'Unchecked_Access);

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising Name is reported as Callback_Raised");
      Assert
        (Mentions
           (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome),
            Ada.Exceptions.Exception_Name (Provider_Failure'Identity)),
         "the outcome names the exception");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "name boom"),
         "the outcome carries the message");
      Assert (Ser.Value (Doc) = "", "no document is returned with a raised outcome");
   end Test_Serialize_Raising_Name_Reports_Outcome;

   --  The text is "caf" + U+00E9 (C3 A9) + " " + U+2713 (E2 9C 93).
   Non_ASCII_Message : constant Aclida.UTF_8.UTF_8_String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   --  A value provider whose Name raises with a non-ASCII message.
   type Non_ASCII_Raising_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Non_ASCII_Raising_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Non_ASCII_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Non_ASCII_Raising_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return (raise Provider_Failure with Non_ASCII_Message);
   end Name;

   overriding
   function Lookup
     (Self : Non_ASCII_Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   --  The exception message of a raised outcome keeps non-ASCII octets
   --  (Exception_Message_Of), end to end through the serializer boundary.
   procedure Test_Serialize_Raising_Name_Keeps_Non_ASCII_Message (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      P          : aliased Non_ASCII_Raising_Provider;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, P'Unchecked_Access);

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising Name is reported as Callback_Raised");
      Assert
        (CO.Exception_Name_Of (Outcome) = Ada.Exceptions.Exception_Name (Provider_Failure'Identity),
         "the outcome names the exception");
      Assert
        (CO.Exception_Message_Of (Outcome) = Non_ASCII_Message,
         "the outcome carries the non-ASCII message octet for octet");
   end Test_Serialize_Raising_Name_Keeps_Non_ASCII_Message;

   --  Same for a static shortcut provider whose token list raises.
   procedure Test_Serialize_Raising_List_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      P          : aliased List_Raising_Static := (SC.Make ("list.static") with null record);
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, (Shortcuts_Enabled => True, others => <>));
      Ser.Add_Dump_Shortcut_Provider (Input, P'Unchecked_Access);

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising token list is reported as Callback_Raised");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "list boom"),
         "the outcome carries the message");
      Assert (Ser.Value (Doc) = "", "no document is returned with a raised outcome");
   end Test_Serialize_Raising_List_Reports_Outcome;

   --  Two serializations in sequence: the first raises, the second does not.
   --  The second outcome is Ok with its document: nothing of the first call
   --  leaks into the second (llr_21_command_ir_json_dump.26).
   procedure Test_Serialize_Raising_Then_Ok_Is_Independent (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      Raiser     : aliased Name_Raising_Provider;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, Raiser'Unchecked_Access);
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "the first serialization raises");

      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the second serialization is Ok after a raised one");
      Assert (Ser.Value (Doc) /= "", "the second serialization returns its document");
   end Test_Serialize_Raising_Then_Ok_Is_Independent;

   --  Counts the Name calls it receives: after a raise the serializer must not
   --  ask a later provider for its name (llr_21_command_ir_json_dump.26).
   Counted_Name_Calls : Natural := 0;

   type Name_Counting_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Name_Counting_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Name_Counting_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Name_Counting_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      Counted_Name_Calls := Counted_Name_Calls + 1;
      return "counting";
   end Name;

   overriding
   function Lookup
     (Self : Name_Counting_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   --  A value provider whose Name raises, followed by a provider that is only
   --  asked for its name while nothing has been raised: after the raise the
   --  second name is never read and the outcome names the first exception.
   procedure Test_Serialize_Raise_Skips_Later_Value_Name (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      Raiser     : aliased Name_Raising_Provider;
      Counter    : aliased Name_Counting_Provider;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, Raiser'Unchecked_Access);
      Ser.Add_Dump_Value_Provider (Input, Counter'Unchecked_Access);
      Counted_Name_Calls := 0;

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "the first provider's raise is reported");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "name boom"),
         "the outcome carries the first provider's message");
      Assert (Counted_Name_Calls = 0, "no later provider is asked for its name after a raise");
      Assert (Ser.Value (Doc) = "", "no document is returned with a raised outcome");
      Assert
        (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome)
         = Ada.Exceptions.Exception_Name (Provider_Failure'Identity),
         "the outcome names the first exception");
   end Test_Serialize_Raise_Skips_Later_Value_Name;

   --  A static shortcut provider whose Name raises is reported through the
   --  outcome (the shortcut branch of the name read, not the value branch).
   procedure Test_Serialize_Raising_Shortcut_Name_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      P          : aliased Name_Raising_Static := (SC.Make ("name.static") with null record);
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, (Shortcuts_Enabled => True, others => <>));
      Ser.Add_Dump_Shortcut_Provider (Input, P'Unchecked_Access);

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising shortcut Name is reported as Callback_Raised");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "name boom"),
         "the outcome carries the shortcut Name message");
      Assert (Ser.Value (Doc) = "", "no document is returned with a raised outcome");
   end Test_Serialize_Raising_Shortcut_Name_Reports_Outcome;

   --  Counts the Name and token-list reads it receives: after a raise the
   --  serializer must read neither from a later static shortcut
   --  (llr_21_command_ir_json_dump.26).
   Static_Name_Calls : Natural := 0;
   Static_List_Calls : Natural := 0;

   type Shortcut_Counting_Static is new SC.Static_Shortcut_Provider with null record;

   overriding
   function Name (Self : Shortcut_Counting_Static) return Aclida.UTF_8.UTF_8_String;

   overriding
   function List (Self : Shortcut_Counting_Static) return SC.Entries;

   overriding
   function Name (Self : Shortcut_Counting_Static) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      Static_Name_Calls := Static_Name_Calls + 1;
      return "counting.static";
   end Name;

   overriding
   function List (Self : Shortcut_Counting_Static) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      Static_List_Calls := Static_List_Calls + 1;
      return SC.Empty_Entries;
   end List;

   --  After a shortcut Name raised, the next static provider is read neither
   --  for its name nor for its token list: the first raise is the one reported
   --  (llr_21_command_ir_json_dump.26).
   procedure Test_Serialize_Raise_Skips_Later_Shortcut_Reads (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder  : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg         : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C      : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id     : Cmd.Command_Id;
      Name_Raiser : aliased Name_Raising_Static := (SC.Make ("name.static") with null record);
      Counted     : aliased Shortcut_Counting_Static := (SC.Make ("counting.static") with null record);
      Input       : Ser.Dump_Input;
      Doc         : Ser.Dump_Document;
      Outcome     : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, (Shortcuts_Enabled => True, others => <>));
      Ser.Add_Dump_Shortcut_Provider (Input, Name_Raiser'Unchecked_Access);
      Ser.Add_Dump_Shortcut_Provider (Input, Counted'Unchecked_Access);

      Static_Name_Calls := 0;
      Static_List_Calls := 0;

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "the first shortcut raise is reported");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "name boom"),
         "the outcome names the first raise, not the later token list: "
         & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome));
      Assert (Ser.Value (Doc) = "", "no document is returned with a raised outcome");
      Assert (Static_Name_Calls = 0, "no later static shortcut is asked for its name after a raise");
      Assert (Static_List_Calls = 0, "no later static shortcut is asked for its token list after a raise");
   end Test_Serialize_Raise_Skips_Later_Shortcut_Reads;

   --  A dynamic shortcut provider (not static) is emitted by its name only:
   --  its token list is never read, so the outcome is Ok.
   procedure Test_Serialize_Dynamic_Shortcut_Is_Name_Only (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      P          : aliased Raising_Shortcut_Provider;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, (Shortcuts_Enabled => True, others => <>));
      Ser.Add_Dump_Shortcut_Provider (Input, P'Unchecked_Access);

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "a dynamic shortcut provider reads only its name: no raise");
      Assert (Mentions (Ser.Value (Doc), """raising-shortcut"""), "the dynamic provider is emitted by its name");
   end Test_Serialize_Dynamic_Shortcut_Is_Name_Only;

   --  The dump that a Name runs while an outer dump is in progress. The outer
   --  document must equal the document of the same dump with a provider of the
   --  same name that does not dump: the serializer keeps no state shared between
   --  calls (ADR-0042 P-CB; llr_21_command_ir_json_dump.26).
   Inner_Input : Ser.Dump_Input;

   type Nested_Dumping_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Nested_Dumping_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Nested_Dumping_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Nested_Dumping_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
      Inner_Doc     : Ser.Dump_Document;
      Inner_Outcome : CO.Outcome;
   begin
      Ser.Serialize_To_JSON (Inner_Input, Inner_Doc, Inner_Outcome);
      return "nested";
   end Name;

   overriding
   function Lookup
     (Self : Nested_Dumping_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   type Plain_Named_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Plain_Named_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Plain_Named_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Plain_Named_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "nested";
   end Name;

   overriding
   function Lookup
     (Self : Plain_Named_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   procedure Test_Serialize_Reentrant_Name_Keeps_Outer_Document (T : in out Value_Providers_Test) is
      --@covers llr_21_command_ir_json_dump.26
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id    : Cmd.Command_Id;
      Plain      : aliased Plain_Named_Provider;
      Nested     : aliased Nested_Dumping_Provider;
      Input      : Ser.Dump_Input;
      Plain_Doc  : Ser.Dump_Document;
      Outer_Doc  : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, Plain'Unchecked_Access);
      Ser.Serialize_To_JSON (Input, Plain_Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the reference dump is Ok");

      Inner_Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Dump_Value_Provider (Input, Nested'Unchecked_Access);
      Ser.Serialize_To_JSON (Input, Outer_Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the outer dump is Ok");
      Assert
        (Ser.Value (Outer_Doc) = Ser.Value (Plain_Doc), "a dump nested in a Name leaves the outer document unchanged");
   end Test_Serialize_Reentrant_Name_Keeps_Outer_Document;

   --  Bind_Shortcuts reports a raising Lookup as the outcome, returns the argv
   --  unexpanded, and does not propagate (llr_20_shell.58).
   procedure Test_Bind_Shortcuts_Raising_Lookup_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.58
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P           : aliased Raising_Shortcut_Provider;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
      Argv        : Vec.Vector := Vec.Empty_Vector (4);
      Errs        : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, P'Unchecked_Access, Reg_Result, Reg_Outcome);
      Assert (CO.Is_Ok (Reg_Outcome), "the Lookup-raising provider registers without a raise");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (To_String_Type ("ci"))));
      declare
         Binding   : constant Root.Shortcut_Binding := Root.Bind_Shortcuts (R, Argv, Errs);
         Outcome   : constant CO.Outcome := Root.Outcome_Of (Binding);
         Rewritten : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising Lookup is reported as Callback_Raised");
         Assert
           (Mentions
              (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome),
               Ada.Exceptions.Exception_Name (Provider_Failure'Identity)),
            "the outcome names the exception");
         Assert
           (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "shortcut boom"),
            "the outcome carries the message");
         Assert (not Root.Expanded_Of (Binding), "a raised expansion is not applied");
         Assert (Natural (Vec.Length (Rewritten)) = 1, "the argv is returned unexpanded");
      end;
   end Test_Bind_Shortcuts_Raising_Lookup_Reports_Outcome;

   --  Bind_Shortcuts reports a raising Name of the winning provider the same way.
   procedure Test_Bind_Shortcuts_Raising_Name_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.58
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P           : aliased Name_Raising_Static := (SC.Make ("name.static") with null record);
      Expansion   : SC.Token_Vector := SC.Empty_Tokens;
      Add_Result  : SC.Result_Type;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
      Argv        : Vec.Vector := Vec.Empty_Vector (4);
      Errs        : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      SC.Append (Expansion, "status");
      SC.Add (SC.Static_Shortcut_Provider (P), "ci", Expansion, Add_Result);
      Assert (SC.Is_Success (Add_Result), "the static entry is added");

      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, P'Unchecked_Access, Reg_Result, Reg_Outcome);
      Assert (CO.Is_Ok (Reg_Outcome), "the static provider registers without a raise");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (To_String_Type ("ci"))));
      declare
         Binding   : constant Root.Shortcut_Binding := Root.Bind_Shortcuts (R, Argv, Errs);
         Outcome   : constant CO.Outcome := Root.Outcome_Of (Binding);
         Rewritten : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert
           (CO.Status_Of (Outcome) = CO.Callback_Raised, "a raising Name of the winner is reported as Callback_Raised");
         Assert
           (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome), "name boom"),
            "the outcome carries the message");
         Assert (not Root.Expanded_Of (Binding), "a raised expansion is not applied");
         Assert (Natural (Vec.Length (Rewritten)) = 1, "the argv is returned unexpanded");
      end;
   end Test_Bind_Shortcuts_Raising_Name_Reports_Outcome;

   --  A provider whose token list raises is refused at registration: the
   --  result is a failure, the outcome is the raise, and nothing is registered
   --  (llr_20_shell.59).
   procedure Test_Register_Raising_List_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.59
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P           : aliased List_Raising_Static := (SC.Make ("list.static") with null record);
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, P'Unchecked_Access, Reg_Result, Reg_Outcome);

      Assert (SC.Is_Failure (Reg_Result), "a provider whose tokens raise is refused");
      Assert (CO.Status_Of (Reg_Outcome) = CO.Callback_Raised, "the refusal is the raised outcome");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Reg_Outcome), "list boom"),
         "the outcome carries the message");
   end Test_Register_Raising_List_Reports_Outcome;

   --  A provider already registered whose Name raises is consulted by the
   --  collision walk of a later registration: that registration is refused
   --  with the raised outcome (llr_20_shell.59).
   procedure Test_Register_Raising_Name_Of_Existing_Reports_Outcome (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.59
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      First       : aliased Name_Raising_Static := (SC.Make ("name.static") with null record);
      Second      : aliased SC.Static_Shortcut_Provider := SC.Make ("plain.static");
      Expansion   : SC.Token_Vector := SC.Empty_Tokens;
      Add_Result  : SC.Result_Type;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
   begin
      SC.Append (Expansion, "status");
      SC.Add (SC.Static_Shortcut_Provider (First), "a", Expansion, Add_Result);
      SC.Add (Second, "b", Expansion, Add_Result);

      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, First'Unchecked_Access, Reg_Result, Reg_Outcome);
      Assert (CO.Is_Ok (Reg_Outcome), "the first provider registers without a raise");

      Root.Register_Shortcut_Provider (R.all, Second'Unchecked_Access, Reg_Result, Reg_Outcome);

      Assert (SC.Is_Failure (Reg_Result), "the second registration is refused");
      Assert (CO.Status_Of (Reg_Outcome) = CO.Callback_Raised, "the collision walk reports the raise");
      Assert
        (Mentions (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Reg_Outcome), "name boom"),
         "the outcome carries the message");
   end Test_Register_Raising_Name_Of_Existing_Reports_Outcome;

   --  llr_20_shell.14: the "or the target argument is itself marked sensitive"
   --  clause.  The provider value is NOT flagged, but the application declared
   --  the option sensitive, so the rejection is masked all the same.
   procedure Test_Provider_Value_Masked_When_Argument_Declared_Sensitive (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Sensitive => True);
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => False,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (To_String_Type (VP.Value_Provider'Class (P).Name));
      begin
         Assert
           (not Contains (Run.Stderr, "port 12345 is not allowed"),
            "the validator text must not leak for a declared-sensitive argument: " & Run.Stderr);
         Assert (not Contains (Run.Stderr, "12345"), "the raw value must not leak for a declared-sensitive argument");
         Assert
           (Contains (Run.Stderr, "the value of '" & P_Name & "' does not pass validation"),
            "the generic rejection names the provider: " & Run.Stderr);
      end;
   end Test_Provider_Value_Masked_When_Argument_Declared_Sensitive;

   --  llr_20_shell.14 / A84: a declared-Sensitive option whose value comes
   --  from the CLI and is rejected by a validator must not leak the raw value
   --  nor the validator's text; the generic A48 rejection names the option and
   --  no snippet echoes the command line.
   procedure Test_Declared_Sensitive_CLI_Validator_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Sensitive => True);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--port 12345");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "a declared-sensitive CLI validator failure is a usage error");
         Assert (not Contains (Run.Stderr, "12345"), "the raw CLI value must not leak: " & Run.Stderr);
         Assert
           (not Contains (Run.Stderr, "port 12345 is not allowed"), "the validator text must not leak: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '--port' does not pass validation"),
            "the generic rejection names the option: " & Run.Stderr);
      end;
   end Test_Declared_Sensitive_CLI_Validator_Masked;

   --  llr_20_shell.14 / A84: a declared-Sensitive option whose CLI value fails
   --  coercion must use the value-free generic; the raw value and the rich
   --  conversion message are absent.
   procedure Test_Declared_Sensitive_CLI_Conversion_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Sensitive => True);
   begin
      Root.Add_Option (R, Opt);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--port not-a-number");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "a declared-sensitive CLI conversion failure is a usage error");
         Assert (not Contains (Run.Stderr, "not-a-number"), "the raw CLI value must not leak: " & Run.Stderr);
         Assert
           (not Contains (Run.Stderr, "is not an integer"), "the rich conversion message must not leak: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "the value of '--port' is not valid"),
            "the generic conversion line names the option: " & Run.Stderr);
      end;
   end Test_Declared_Sensitive_CLI_Conversion_Masked;

   --  llr_20_shell.14 / A84: a declared-Sensitive option with a wrong value
   --  count must not echo the raw value through the arity snippet; the arity
   --  reason names the option only.
   procedure Test_Declared_Sensitive_CLI_Arity_Masked (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option
          (Long_Name => "pair", Description => "A pair", Arity_In => Aclida.CLI.Arity.Exactly (2), Sensitive => True);
   begin
      Root.Add_Option (R, Opt);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--pair 12345");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "the sensitive arity failure is a usage error");
         Assert (not Contains (Run.Stderr, "12345"), "the arity snippet must not echo the value: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "wrong number of values for '--pair'"),
            "the arity reason names the option: " & Run.Stderr);
      end;
   end Test_Declared_Sensitive_CLI_Arity_Masked;

   --  llr_20_shell.14 / A79: a provider that marks its Found result Sensitive
   --  for an argument the application ALSO declared sensitive must not clear
   --  the declaration; the run-scoped provider flag only ever adds sensitivity.
   procedure Test_Provider_Sensitive_Declared_Already (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.14
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "A port", Sensitive => True);
      P   : aliased Stub_Provider :=
        (VP.Value_Provider
         with
           Id           => 1,
           Match_Name   => To_String_Type ("port"),
           Canned_Value => To_String_Type ("12345"),
           Sensitive    => True,
           others       => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a provider-sensitive value on a declared-sensitive argument is a usage error");
         Assert (not Contains (Run.Stderr, "12345"), "the raw provider value must not leak: " & Run.Stderr);
         Assert (Args.Is_Sensitive (Opt), "the application's declaration must survive the provider run");
      end;
   end Test_Provider_Sensitive_Declared_Already;

   --  llr_20_shell.14 / A84 counterexample: without the declaration the CLI
   --  messages stay verbatim — the rich conversion text and the validator
   --  text are shown, raw value included.  This proves the masking is
   --  sensitivity-driven, not source-driven.
   procedure Test_Non_Sensitive_CLI_Messages_Verbatim (T : in out Value_Providers_Test) is
      --@covers none: the non-sensitive verbatim branch is a regression guard, not a sensitive clause
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Port  : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "port", Description => "A port");
      Count : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => "count", Description => "A count");
   begin
      Int_Args.Add_Validator (Port, Reject_Port_12345'Access);
      Root.Add_Option (R, Port);
      Root.Add_Option (R, Count);
      --  Full rendered diagnostic, byte for byte (P2 / A86): the message,
      --  the excerpt, the carets and the labels, with no redaction.
      declare
         Validator : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--port 12345");
         Expected  : constant String :=
           "error: port 12345 is not allowed"
           & ASCII.LF
           & "  |"
           & ASCII.LF
           & "  | app --port 12345"
           & ASCII.LF
           & "  |     ------ ^^^^^"
           & ASCII.LF;
      begin
         Assert (Validator.Code = Root.Exit_Usage_Error, "the non-sensitive validator failure is a usage error");
         Assert
           (Validator.Stderr = Expected,
            "a non-sensitive CLI validator failure is byte-identical, got: " & Validator.Stderr);
      end;
      declare
         Conversion : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (R, "--count not-a-number");
         Expected   : constant String :=
           "error: value 'not-a-number' is not an integer in the range 0 .. 65535"
           & ASCII.LF
           & "  |"
           & ASCII.LF
           & "  | app --count not-a-number"
           & ASCII.LF
           & "  |     ------- ^^^^^^^^^^^^"
           & ASCII.LF;
      begin
         Assert (Conversion.Code = Root.Exit_Usage_Error, "the non-sensitive conversion failure is a usage error");
         Assert
           (Conversion.Stderr = Expected,
            "a non-sensitive CLI conversion failure is byte-identical, got: " & Conversion.Stderr);
      end;
   end Test_Non_Sensitive_CLI_Messages_Verbatim;

   ---------------------------------------------------------------------------
   --  Declared delimiters on provider elements (FUNC-SHELL-003-F amended,
   --  ADR-0031): each element returned by a provider is split on the
   --  declared delimiters, like an element of a decoded environment value.
   ---------------------------------------------------------------------------

   --  A provider returning a canned list of elements for one long name.
   type List_Provider is new VP.Value_Provider with record
      Match_Name : String_Type := To_String_Type ("");
      Elements   : VP.Value_Vector := VP.Empty_Values;
   end record;

   overriding
   function Name (Self : List_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : List_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : List_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "list-stub";
   end Name;

   overriding
   function Lookup
     (Self : List_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
   begin
      if String_Types.To_UTF_8 (Self.Match_Name) /= Long_Name then
         return VP.Make_Skipped;
      end if;
      return VP.Make_Found (Self.Elements);
   end Lookup;

   --  Handler spy: the provider scenarios check whether a handler ran.
   Delimited_Handler_Runs : Natural := 0;

   procedure Delimited_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Delimited_Handler_Runs := Delimited_Handler_Runs + 1;
   end Delimited_Handler;

   function New_Delimited_Root return Root.Root_Command_Access is
   begin
      Delimited_Handler_Runs := 0;
      return Root.New_Root_Command (Name => "app", Description => "app", Handler => Delimited_Handler'Access);
   end New_Delimited_Root;

   --  The values bound to a string handle joined with ", ".
   function Joined_Values (Opt : Args.Argument_Access) return String is
      Result : String_Type := To_String_Type ("");
   begin
      for I in 1 .. String_Args.Value_Count (Opt) loop
         if I > 1 then
            Result := Result & String'(", ");
         end if;
         Result := Result & String_Args.Get_Value_At (Opt, I);
      end loop;
      return To_Latin_1 (Result);
   end Joined_Values;

   --  FUNC-SHELL-003-F AC1: elements 'a,b' and 'c' for a Repeatable option
   --  with delimiter ',' and arity 1 or more: occurrences [a, b] and [c];
   --  the handler sees a, b, c.
   --  @relation(FUNC-SHELL-003-F) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_003F_AC1_Repeatable_Elements_Split (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15 llr_8_parse.18
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := New_Delimited_Root;
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "tags",
           Description => "Tags",
           Arity_In    => Aclida.CLI.Arity.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
      P    : aliased List_Provider;
      Code : Root.Exit_Code;
   begin
      P.Match_Name := To_String_Type ("tags");
      VP.Append (P.Elements, "a,b");
      VP.Append (P.Elements, "c");
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);

      Assert (Code = Root.Exit_Success, "003-F AC1: the run succeeds (each element is one valid occurrence)");
      Assert (Delimited_Handler_Runs = 1, "003-F AC1: the handler runs");
      Assert
        (Joined_Values (Opt) = "a, b, c", "003-F AC1: the handler sees 'a, b, c', got '" & Joined_Values (Opt) & "'");
      Assert
        (Args.Get_Value_Source (Opt) = VS.Configuration_Provider,
         "003-F AC1: the values come from the configuration provider");
   end Test_003F_AC1_Repeatable_Elements_Split;

   --  FUNC-SHELL-003-F AC2: 'a,b,c' for a Single option with delimiter ','
   --  and arity exactly 2: arity violation (three values), reported with
   --  the provider as source.
   --  @relation(FUNC-SHELL-003-F) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-024)
   procedure Test_003F_AC2_Single_Arity_Violation_Names_Provider (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15 llr_8_parse.18 llr_8_parse.32
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := New_Delimited_Root;
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "pair",
           Description => "Pair",
           Arity_In    => Aclida.CLI.Arity.Exactly (2),
           Delimiters  => ",",
           Occurrences => Args.Single);
      P   : aliased List_Provider;
   begin
      P.Match_Name := To_String_Type ("pair");
      VP.Append (P.Elements, "a,b,c");
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "003-F AC2: the arity violation is a usage error");
         Assert (Delimited_Handler_Runs = 0, "003-F AC2: no handler runs");
         Assert
           (Contains (Run.Stderr, "expected exactly 2 values, got 3"),
            "003-F AC2: three values after splitting, the existing arity fragment: " & Run.Stderr);
         Assert
           (Contains (Run.Stderr, "configuration provider 'list-stub'"),
            "003-F AC2: the error names the provider as the source: " & Run.Stderr);
      end;
   end Test_003F_AC2_Single_Arity_Violation_Names_Provider;

   --  FUNC-SHELL-003-F AC3: 'a,b' for an option WITHOUT delimiters: one
   --  value 'a,b'.
   --  @relation(FUNC-SHELL-003-F) @relation(FUNC-PARSE-015)
   procedure Test_003F_AC3_No_Delimiter_No_Split (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15 llr_8_parse.17
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := New_Delimited_Root;
      Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "tags", Description => "Tags", Arity_In => Aclida.CLI.Arity.One_Plus);
      P    : aliased List_Provider;
      Code : Root.Exit_Code;
   begin
      P.Match_Name := To_String_Type ("tags");
      VP.Append (P.Elements, "a,b");
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      Code := Root.Run (R);

      Assert (Code = Root.Exit_Success, "003-F AC3: the run succeeds");
      Assert (String_Args.Value_Count (Opt) = 1, "003-F AC3: one value");
      Assert (Joined_Values (Opt) = "a,b", "003-F AC3: the value 'a,b', got '" & Joined_Values (Opt) & "'");
   end Test_003F_AC3_No_Delimiter_No_Split;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Value_Providers_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Lookup_Result constructors & inspectors (GREEN)
      S.Add_Test (Caller.Create ("Test_Make_Found_Empty_Values", Test_Make_Found_Empty_Values'Access));
      S.Add_Test (Caller.Create ("Test_Make_Found_Multi_Value", Test_Make_Found_Multi_Value'Access));
      S.Add_Test (Caller.Create ("Test_Make_Found_Sensitive_True", Test_Make_Found_Sensitive_True'Access));
      S.Add_Test (Caller.Create ("Test_Make_Found_Sensitive_False", Test_Make_Found_Sensitive_False'Access));
      S.Add_Test (Caller.Create ("Test_Make_Found_Single_Value", Test_Make_Found_Single_Value'Access));
      S.Add_Test (Caller.Create ("Test_Make_Absent_Status", Test_Make_Absent_Status'Access));
      S.Add_Test (Caller.Create ("Test_Make_Skipped_Status", Test_Make_Skipped_Status'Access));
      S.Add_Test (Caller.Create ("Test_Inspectors_Mutually_Exclusive", Test_Inspectors_Mutually_Exclusive'Access));
      S.Add_Test (Caller.Create ("Test_Make_Failed_Error_Round_Trip", Test_Make_Failed_Error_Round_Trip'Access));

      --  Command_Path (GREEN)
      S.Add_Test (Caller.Create ("Test_Empty_Path_Length_Zero", Test_Empty_Path_Length_Zero'Access));
      S.Add_Test (Caller.Create ("Test_Append_Segment_Grows_Length", Test_Append_Segment_Grows_Length'Access));
      S.Add_Test (Caller.Create ("Test_Segment_Preserves_Order", Test_Segment_Preserves_Order'Access));

      --  Value_Vector (GREEN)
      S.Add_Test (Caller.Create ("Test_Empty_Values_Length_Zero", Test_Empty_Values_Length_Zero'Access));
      S.Add_Test (Caller.Create ("Test_Append_Grows_Length", Test_Append_Grows_Length'Access));
      S.Add_Test (Caller.Create ("Test_Element_Preserves_Order", Test_Element_Preserves_Order'Access));
      S.Add_Test
        (Caller.Create ("Test_Value_Vector_Equality_Compares_Texts", Test_Value_Vector_Equality_Compares_Texts'Access));

      --  Register_Value_Provider ordering (GREEN)
      S.Add_Test (Caller.Create ("Test_Register_Three_Providers", Test_Register_Three_Providers'Access));
      S.Add_Test (Caller.Create ("Test_Stub_Provider_Name", Test_Stub_Provider_Name'Access));
      S.Add_Test (Caller.Create ("Test_Stub_Provider_Lookup_Found", Test_Stub_Provider_Lookup_Found'Access));

      --  Multi-value default accessors (GREEN)
      S.Add_Test (Caller.Create ("Test_String_Default_Count_And_Value", Test_String_Default_Count_And_Value'Access));
      S.Add_Test (Caller.Create ("Test_Integer_Default_Count_And_Value", Test_Integer_Default_Count_And_Value'Access));
      S.Add_Test
        (Caller.Create ("Test_Enumeration_Default_Count_And_Value", Test_Enumeration_Default_Count_And_Value'Access));
      S.Add_Test (Caller.Create ("Test_No_Default_Count_Zero", Test_No_Default_Count_Zero'Access));

      --  Precedence / binding behaviour (EXPECTED-RED until Phase 6)
      S.Add_Test
        (Caller.Create ("Test_Provider_Value_When_Otherwise_Unset", Test_Provider_Value_When_Otherwise_Unset'Access));
      S.Add_Test (Caller.Create ("Test_Provider_Beats_Default", Test_Provider_Beats_Default'Access));
      S.Add_Test (Caller.Create ("Test_Skipped_And_Absent_Fall_Through", Test_Skipped_And_Absent_Fall_Through'Access));
      S.Add_Test (Caller.Create ("Test_First_Found_Wins_No_Merge", Test_First_Found_Wins_No_Merge'Access));
      S.Add_Test (Caller.Create ("Test_Failed_Provider_Does_Not_Abort", Test_Failed_Provider_Does_Not_Abort'Access));
      S.Add_Test (Caller.Create ("Test_CLI_Value_Beats_Provider", Test_CLI_Value_Beats_Provider'Access));
      S.Add_Test
        (Caller.Create ("Test_Environment_Value_Beats_Provider", Test_Environment_Value_Beats_Provider'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Provider_Value_Conversion_Failure_Named", Test_Provider_Value_Conversion_Failure_Named'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Provider_Value_Validator_Rejection_Named", Test_Provider_Value_Validator_Rejection_Named'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Value_Validator_Acceptance", Test_Provider_Value_Validator_Acceptance'Access));
      S.Add_Test (Caller.Create ("Test_Provider_Utf8_Value_Kept_Exact", Test_Provider_Utf8_Value_Kept_Exact'Access));
      S.Add_Test (Caller.Create ("Test_Provider_Name_UTF_8_Value", Test_Provider_Name_UTF_8_Value'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Oversized_Value_Rejected", Test_Provider_Oversized_Value_Rejected'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Sensitive_Conversion_Masked", Test_Provider_Sensitive_Conversion_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Sensitive_Validator_Masked", Test_Provider_Sensitive_Validator_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Empty_Name_Validator_Masked", Test_Provider_Empty_Name_Validator_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Sensitivity_Is_Run_Scoped", Test_Provider_Sensitivity_Is_Run_Scoped'Access));
      S.Add_Test
        (Caller.Create ("Test_Declared_Sensitivity_Survives_Reset", Test_Declared_Sensitivity_Survives_Reset'Access));
      S.Add_Test (Caller.Create ("Test_Is_Sensitive_Every_Status", Test_Is_Sensitive_Every_Status'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Sensitive_Failed_Masked", Test_Provider_Sensitive_Failed_Masked'Access));
      S.Add_Test (Caller.Create ("Test_Provider_Failed_Note_Verbatim", Test_Provider_Failed_Note_Verbatim'Access));
      S.Add_Test (Caller.Create ("Test_Found_Provider_Name_Call_Order", Test_Found_Provider_Name_Call_Order'Access));
      S.Add_Test (Caller.Create ("Test_Failed_Provider_Name_Call_Order", Test_Failed_Provider_Name_Call_Order'Access));

      --  Raising providers (llr_20_shell.54 to .57, ADR-0042 layer 7)
      S.Add_Test (Caller.Create ("Test_Raising_Lookup_Exits_3", Test_Raising_Lookup_Exits_3'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Name_On_Found_Path_Exits_3", Test_Raising_Name_On_Found_Path_Exits_3'Access));
      S.Add_Test (Caller.Create ("Test_Raising_Later_Name_Exits_3", Test_Raising_Later_Name_Exits_3'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Shortcut_Provider_Exits_3", Test_Raising_Shortcut_Provider_Exits_3'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Earlier_Failure_Kept_On_Raising_Provider", Test_Earlier_Failure_Kept_On_Raising_Provider'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Name_During_Dump_Exits_3", Test_Raising_Name_During_Dump_Exits_3'Access));

      --  Per-call serializer state (llr_21_command_ir_json_dump.26)
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raising_Then_Ok_Is_Independent", Test_Serialize_Raising_Then_Ok_Is_Independent'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Reentrant_Name_Keeps_Outer_Document",
            Test_Serialize_Reentrant_Name_Keeps_Outer_Document'Access));

      --  Outcomes as values (llr_21_command_ir_json_dump.26, llr_20_shell.58, .59)
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raising_Name_Reports_Outcome", Test_Serialize_Raising_Name_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raising_Name_Keeps_Non_ASCII_Message",
            Test_Serialize_Raising_Name_Keeps_Non_ASCII_Message'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raising_List_Reports_Outcome", Test_Serialize_Raising_List_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raise_Skips_Later_Value_Name", Test_Serialize_Raise_Skips_Later_Value_Name'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raising_Shortcut_Name_Reports_Outcome",
            Test_Serialize_Raising_Shortcut_Name_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Raise_Skips_Later_Shortcut_Reads", Test_Serialize_Raise_Skips_Later_Shortcut_Reads'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Serialize_Dynamic_Shortcut_Is_Name_Only", Test_Serialize_Dynamic_Shortcut_Is_Name_Only'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Shortcuts_Raising_Lookup_Reports_Outcome",
            Test_Bind_Shortcuts_Raising_Lookup_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Shortcuts_Raising_Name_Reports_Outcome",
            Test_Bind_Shortcuts_Raising_Name_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Register_Raising_List_Reports_Outcome", Test_Register_Raising_List_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Register_Raising_Name_Of_Existing_Reports_Outcome",
            Test_Register_Raising_Name_Of_Existing_Reports_Outcome'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Provider_Value_Masked_When_Argument_Declared_Sensitive",
            Test_Provider_Value_Masked_When_Argument_Declared_Sensitive'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Declared_Sensitive_CLI_Validator_Masked", Test_Declared_Sensitive_CLI_Validator_Masked'Access));
      S.Add_Test (Caller.Create ("Test_Value_Provider_Capacity", Test_Value_Provider_Capacity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Declared_Sensitive_CLI_Conversion_Masked", Test_Declared_Sensitive_CLI_Conversion_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Declared_Sensitive_CLI_Arity_Masked", Test_Declared_Sensitive_CLI_Arity_Masked'Access));
      S.Add_Test
        (Caller.Create ("Test_Provider_Sensitive_Declared_Already", Test_Provider_Sensitive_Declared_Already'Access));
      S.Add_Test
        (Caller.Create ("Test_Non_Sensitive_CLI_Messages_Verbatim", Test_Non_Sensitive_CLI_Messages_Verbatim'Access));

      --  Declared delimiters on provider elements (FUNC-SHELL-003-F, ADR-0031)
      S.Add_Test
        (Caller.Create
           ("003-F AC1: Repeatable delimited elements split", Test_003F_AC1_Repeatable_Elements_Split'Access));
      S.Add_Test
        (Caller.Create
           ("003-F AC2: Single exactly 2, 'a,b,c' arity error names the provider",
            Test_003F_AC2_Single_Arity_Violation_Names_Provider'Access));
      S.Add_Test
        (Caller.Create ("003-F AC3: no delimiter, one value 'a,b'", Test_003F_AC3_No_Delimiter_No_Split'Access));

      return S;
   end Suite;

end Aclida_Value_Providers_Tests;
