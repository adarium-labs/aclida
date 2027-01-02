-------------------------------------------------------------------------------
--  Aclida_Shortcuts_Tests - TDD Tests for Command Shortcuts (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-SHELL-011)   @relation(FUNC-SHELL-011-A)
--    @relation(FUNC-SHELL-011-B) @relation(FUNC-SHELL-011-C)
--    @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-E)
--    @relation(FUNC-SHELL-011-F) @relation(FUNC-SHELL-011-G)

with Aclida.CLI.Native_Vectors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Containers.Indefinite_Holders;
with Aclida.Errors;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Shortcuts.Handle;
with Aclida.CLI.Shortcuts.Handle.Callbacks;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Execution;
with Aclida.CLI.Validation;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Context;

with Aclida_Integration_Support;
with Aclida_Test_Terminal;

package body Aclida_Shortcuts_Tests is

   use AUnit.Assertions;

   package SC renames Aclida.CLI.Shortcuts;
   package SPH renames Aclida.CLI.Shortcuts.Handle;
   package SPC renames Aclida.CLI.Shortcuts.Handle.Callbacks;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Errs renames Aclida.Errors;
   package Val renames Aclida.CLI.Validation;
   package Vec renames Aclida.Containers.String_Vectors;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Term renames Aclida_Test_Terminal;
   package Ctx renames Aclida.CLI.Context;

   use type Root.Exit_Code;

   --  Registration and expansion helpers: the outcome is asserted Ok, so a
   --  provider exception reported as a value fails the test (human decision
   --  2026-11-06, errors as values).
   procedure Register_Shortcut
     (Root_Cmd : Root.Root_Command_Access; Provider : SC.Shortcut_Provider_Access; Result : out SC.Result_Type)
   is
      Outcome : CO.Outcome;
   begin
      Root.Register_Shortcut_Provider (Root_Cmd, Provider, Result, Outcome);
      Assert (CO.Is_Ok (Outcome), "the registration reported a provider exception");
   end Register_Shortcut;

   function Bind_Expansion
     (Root_Cmd : Root.Root_Command_Access; Argv : Vec.Vector; Validation_Errors : in out Val.Aggregate_Result)
      return Root.Shortcut_Binding
   is
      Binding : constant Root.Shortcut_Binding := Root.Bind_Shortcuts (Root_Cmd, Argv, Validation_Errors);
   begin
      Assert (CO.Is_Ok (Root.Outcome_Of (Binding)), "the expansion reported a provider exception");
      return Binding;
   end Bind_Expansion;

   use type SC.Lookup_Status;
   use type SC.Mutation_Status;

   --  File-persistence test toggles.  Existing Test_Save is repurposed
   --  to consult these so File.Add/Remove roll-back paths are testable
   --  without introducing an additional Save callback.
   Save_Call_Count  : Natural := 0;
   Save_Should_Fail : Boolean := False;

   --  The message of the failure Test_Save reports.
   Save_Failure_Message : constant String := "synthetic save failure";

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  Consultation counters observed by Counting_Stub_Shortcut_Provider.
   --  Package-body scope so tests can pass 'Access without accessibility
   --  gymnastics.  Each test resets the counters it cares about.

   Fw_Provider_A_Consults       : aliased Natural := 0;
   Fw_Provider_B_Consults       : aliased Natural := 0;
   Fp_Failed_Provider_Consults  : aliased Natural := 0;
   Fp_Success_Provider_Consults : aliased Natural := 0;

   type Nat_Ptr is access all Natural;

   --  Counting_Stub_Shortcut_Provider - dispatched provider used by the
   --  Bind_Shortcuts tests.  Bumps Consult_Counter.all on every Lookup
   --  invocation so first-Found-wins and failed-provider-continues can
   --  observe which providers the walk actually reached.

   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   type Counting_Stub_Shortcut_Provider is new SC.Shortcut_Provider with record
      Provider_Name   : Text_Holders.Holder := Text_Holders.To_Holder ("");
      Match_Token     : Text_Holders.Holder := Text_Holders.To_Holder ("");
      Canned_Tokens   : SC.Token_Vector := SC.Empty_Tokens;
      Outcome_On_Hit  : SC.Lookup_Status := SC.Found;
      Consult_Counter : Nat_Ptr := null;
   end record;

   overriding
   function Name (Self : Counting_Stub_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Counting_Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Counting_Stub_Shortcut_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Counting_Stub_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Counting_Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Counting_Stub_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      return Self.Provider_Name.Element;
   end Name;

   overriding
   function List (Self : Counting_Stub_Shortcut_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Counting_Stub_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result :=
        SC.Make_Failure
          (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("counting-stub: Add not supported")));
   end Add;

   overriding
   procedure Remove
     (Self : in out Counting_Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result :=
        SC.Make_Failure
          (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("counting-stub: Remove not supported")));
   end Remove;

   overriding
   function Lookup (Self : Counting_Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result
   is
      Matches : constant Boolean := Self.Match_Token.Element'Length = 0 or else Self.Match_Token.Element = Token;
   begin
      if Self.Consult_Counter /= null then
         Self.Consult_Counter.all := Self.Consult_Counter.all + 1;
      end if;
      if not Matches then
         return SC.Make_Absent;
      end if;
      case Self.Outcome_On_Hit is
         when SC.Found  =>
            return SC.Make_Found (Self.Canned_Tokens);

         when SC.Absent =>
            return SC.Make_Absent;

         when SC.Failed =>
            return
              SC.Make_Failed
                (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("counting-stub provider failure")));
      end case;
   end Lookup;

   ---------------------------------------------------------------------------
   --  Stub_Shortcut_Provider - concrete provider used to drive dispatch
   --  tests without depending on Static/File body implementation.
   ---------------------------------------------------------------------------

   type Stub_Shortcut_Provider is new SC.Shortcut_Provider with record
      Provider_Name  : Text_Holders.Holder := Text_Holders.To_Holder ("");
      Match_Token    : Text_Holders.Holder := Text_Holders.To_Holder ("");   --  empty = match any
      Canned_Tokens  : SC.Token_Vector := SC.Empty_Tokens;
      Outcome_On_Hit : SC.Lookup_Status := SC.Found;
   end record;

   overriding
   function Name (Self : Stub_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Stub_Shortcut_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Stub_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Stub_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      return Self.Provider_Name.Element;
   end Name;

   overriding
   function Lookup (Self : Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      Matches : constant Boolean := Self.Match_Token.Element'Length = 0 or else Self.Match_Token.Element = Token;
   begin
      if not Matches then
         return SC.Make_Absent;
      end if;
      case Self.Outcome_On_Hit is
         when SC.Found  =>
            return SC.Make_Found (Self.Canned_Tokens);

         when SC.Absent =>
            return SC.Make_Absent;

         when SC.Failed =>
            return
              SC.Make_Failed
                (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("stub shortcut provider failure")));
      end case;
   end Lookup;

   overriding
   function List (Self : Stub_Shortcut_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Stub_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result :=
        SC.Make_Failure (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("stub: Add not supported")));
   end Add;

   overriding
   procedure Remove
     (Self : in out Stub_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result :=
        SC.Make_Failure (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("stub: Remove not supported")));
   end Remove;

   ---------------------------------------------------------------------------
   --  File_Shortcut_Provider callbacks + observability counter
   ---------------------------------------------------------------------------

   Load_Call_Count : Natural := 0;

   function Test_Load (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type;

   procedure Test_Save (Path : Aclida.UTF_8.UTF_8_String; Values : SC.Entries; Result : out SC.Result_Type);

   function Test_Load (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type is
      pragma Unreferenced (Path);
   begin
      Load_Call_Count := Load_Call_Count + 1;
      Result := SC.Empty_Entries;
      return SC.Make_Success;
   end Test_Load;

   procedure Test_Save (Path : Aclida.UTF_8.UTF_8_String; Values : SC.Entries; Result : out SC.Result_Type) is
      --@covers none: File_Shortcut_Provider save fixture (the Save callback of the Create tests), not a test case
      pragma Unreferenced (Path, Values);
   begin
      Save_Call_Count := Save_Call_Count + 1;
      if Save_Should_Fail then
         Result := SC.Make_Failure (Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed (Save_Failure_Message)));
      else
         Result := SC.Make_Success;
      end if;
   end Test_Save;

   ---------------------------------------------------------------------------
   --  Token_Vector
   ---------------------------------------------------------------------------

   procedure Test_Empty_Tokens_Length_Zero (T : in out Shortcuts_Test) is
      --@covers none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified
      --  (llr_20_shell.18)
      pragma Unreferenced (T);
      V : constant SC.Token_Vector := SC.Empty_Tokens;
   begin
      Assert (SC.Length (V) = 0, "Empty_Tokens must have Length 0");
   end Test_Empty_Tokens_Length_Zero;

   procedure Test_Token_Vector_Append_Grows (T : in out Shortcuts_Test) is
      --@covers none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified
      --  (llr_20_shell.18)
      pragma Unreferenced (T);
      V : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (V, "remote");
      Assert (SC.Length (V) = 1, "Append must grow Length to 1");
      SC.Append (V, "add");
      Assert (SC.Length (V) = 2, "Append must grow Length to 2");
   end Test_Token_Vector_Append_Grows;

   procedure Test_Token_Vector_Element_Order (T : in out Shortcuts_Test) is
      --@covers none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified
      --  (llr_20_shell.18)
      pragma Unreferenced (T);
      V : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (V, "remote");
      SC.Append (V, "add");
      SC.Append (V, "origin");
      Assert (SC.Element (V, 1) = "remote", "Element 1 must be 'remote'");
      Assert (SC.Element (V, 2) = "add", "Element 2 must be 'add'");
      Assert (SC.Element (V, 3) = "origin", "Element 3 must be 'origin'");
   end Test_Token_Vector_Element_Order;

   ---------------------------------------------------------------------------
   --  Entries
   ---------------------------------------------------------------------------

   procedure Test_Empty_Entries_Length_Zero (T : in out Shortcuts_Test) is
      --@covers none: shortcut Entries container round-trip; the provider API it supports is review-verified
      --  (llr_20_shell.18)
      pragma Unreferenced (T);
      E : constant SC.Entries := SC.Empty_Entries;
   begin
      Assert (SC.Length (E) = 0, "Empty_Entries must have Length 0");
   end Test_Empty_Entries_Length_Zero;

   procedure Test_Entries_Append_Round_Trip (T : in out Shortcuts_Test) is
      --@covers none: shortcut Entries container round-trip; the provider API it supports is review-verified
      --  (llr_20_shell.18)
      pragma Unreferenced (T);
      E    : SC.Entries := SC.Empty_Entries;
      Exp1 : SC.Token_Vector := SC.Empty_Tokens;
      Exp2 : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Exp1, "remote");
      SC.Append (Exp1, "add");
      SC.Append (Exp2, "commit");
      SC.Append (Exp2, "-v");

      SC.Append (E, "radd", Exp1);
      SC.Append (E, "ci", Exp2);

      Assert (SC.Length (E) = 2, "Two Appends must yield Length 2");
      Assert (SC.Token (E, 1) = "radd", "Token 1 must round-trip");
      Assert (SC.Token (E, 2) = "ci", "Token 2 must round-trip");
      Assert (SC.Length (SC.Expansion (E, 1)) = 2, "Expansion 1 must have 2 tokens");
      Assert (SC.Element (SC.Expansion (E, 1), 1) = "remote", "Expansion 1[1] must be 'remote'");
      Assert (SC.Element (SC.Expansion (E, 2), 2) = "-v", "Expansion 2[2] must be '-v'");
   end Test_Entries_Append_Round_Trip;

   ---------------------------------------------------------------------------
   --  Lookup_Result
   ---------------------------------------------------------------------------

   procedure Test_Make_Found_Round_Trip (T : in out Shortcuts_Test) is
      --@covers none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18
      pragma Unreferenced (T);
      Toks : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Toks, "remote");
      SC.Append (Toks, "add");
      declare
         --  Lookup_Result is a constrained discriminated type (no default)
         --  so we build it directly instead of assigning across variants.
         R : constant SC.Lookup_Result := SC.Make_Found (Toks);
      begin
         Assert (SC.Status (R) = SC.Found, "Make_Found must set Status = Found");
         Assert (SC.Is_Found (R), "Is_Found must be True");
         Assert (not SC.Is_Absent (R), "Is_Absent must be False");
         Assert (not SC.Is_Failed (R), "Is_Failed must be False");
         Assert (SC.Length (SC.Tokens (R)) = 2, "Tokens must round-trip length");
         Assert (SC.Element (SC.Tokens (R), 1) = "remote", "Tokens[1] must round-trip");
      end;
   end Test_Make_Found_Round_Trip;

   procedure Test_Make_Absent_Status (T : in out Shortcuts_Test) is
      --@covers none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18
      pragma Unreferenced (T);
      R : constant SC.Lookup_Result := SC.Make_Absent;
   begin
      Assert (SC.Status (R) = SC.Absent, "Make_Absent must set Status = Absent");
      Assert (SC.Is_Absent (R), "Is_Absent must be True");
      Assert (not SC.Is_Found (R), "Is_Found must be False");
      Assert (not SC.Is_Failed (R), "Is_Failed must be False");
   end Test_Make_Absent_Status;

   procedure Test_Make_Failed_Error_Round_Trip (T : in out Shortcuts_Test) is
      --@covers none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18
      pragma Unreferenced (T);
      E : constant Errs.String_Error := Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("provider blew up"));
      R : constant SC.Lookup_Result := SC.Make_Failed (E);
   begin
      Assert (SC.Status (R) = SC.Failed, "Make_Failed must set Status = Failed");
      Assert (SC.Is_Failed (R), "Is_Failed must be True");
      Assert (not SC.Is_Found (R), "Is_Found must be False");
      Assert (not SC.Is_Absent (R), "Is_Absent must be False");
      --  Error round-trip: the string_error's payload survives the wrap.
      Assert (Errs.Get_Message (SC.Error (R))'Length > 0, "Error payload must be non-empty after round-trip");
   end Test_Make_Failed_Error_Round_Trip;

   ---------------------------------------------------------------------------
   --  Result_Type
   ---------------------------------------------------------------------------

   procedure Test_Result_Success (T : in out Shortcuts_Test) is
      --@covers none: shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 /
      --  llr_20_shell.21
      pragma Unreferenced (T);
      R : constant SC.Result_Type := SC.Make_Success;
   begin
      Assert (SC.Is_Success (R), "Make_Success must be Is_Success");
      Assert (not SC.Is_Failure (R), "Make_Success must NOT be Is_Failure");
   end Test_Result_Success;

   procedure Test_Result_Failure_Round_Trip (T : in out Shortcuts_Test) is
      --@covers none: shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 /
      --  llr_20_shell.21
      pragma Unreferenced (T);
      E : constant Errs.String_Error :=
        Errs.Make_Error (Aclida.UTF_8.Substitution.To_Well_Formed ("mutation rejected"));
      R : constant SC.Result_Type := SC.Make_Failure (E);
   begin
      Assert (SC.Is_Failure (R), "Make_Failure must be Is_Failure");
      Assert (not SC.Is_Success (R), "Make_Failure must NOT be Is_Success");
      Assert (Errs.Get_Message (SC.Get_Error (R))'Length > 0, "Get_Error payload must be non-empty");
   end Test_Result_Failure_Round_Trip;

   ---------------------------------------------------------------------------
   --  Static_Shortcut_Provider
   ---------------------------------------------------------------------------

   procedure Test_Static_Make_Name (T : in out Shortcuts_Test) is
      --@covers none: Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20
      pragma Unreferenced (T);
      P : constant SC.Static_Shortcut_Provider := SC.Make ("app.static");
   begin
      Assert (SC.Shortcut_Provider'Class (P).Name = "app.static", "Static.Make must set Provider_Name for diagnostics");
   end Test_Static_Make_Name;

   procedure Test_Static_Lookup_Empty_Absent (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P : constant SC.Static_Shortcut_Provider := SC.Make ("app.static");
      R : constant SC.Lookup_Result := SC.Shortcut_Provider'Class (P).Lookup ("radd");
   begin
      Assert (SC.Is_Absent (R), "Fresh Static provider must return Absent for any Token");
   end Test_Static_Lookup_Empty_Absent;

   ---------------------------------------------------------------------------
   --  File_Shortcut_Provider
   ---------------------------------------------------------------------------

   procedure Test_File_Create_Calls_Load (T : in out Shortcuts_Test) is
      --@covers none: File_Shortcut_Provider callback wiring governed by the review-verified llr_20_shell.21
      pragma Unreferenced (T);
      Before : constant Natural := Load_Call_Count;
      FP     : constant SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
      pragma Unreferenced (FP);
   begin
      Assert (Load_Call_Count = Before + 1, "File.Create must call Load exactly once");
   end Test_File_Create_Calls_Load;

   procedure Test_File_Name_Format (T : in out Shortcuts_Test) is
      --@covers none: File_Shortcut_Provider diagnostics name governed by the review-verified llr_20_shell.21
      pragma Unreferenced (T);
      FP : constant SC.File_Shortcut_Provider :=
        SC.Create (Path => ".myapp/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
   begin
      Assert
        (SC.Shortcut_Provider'Class (FP).Name = "file:.myapp/shortcuts.toml",
         "File provider Name must be 'file:' & path for diagnostics");
   end Test_File_Name_Format;

   ---------------------------------------------------------------------------
   --  Stub_Shortcut_Provider dispatch
   ---------------------------------------------------------------------------

   procedure Test_Stub_Provider_Name_And_Lookup (T : in out Shortcuts_Test) is
      --@covers none: Shortcut_Provider dispatch interface governed by the review-verified llr_20_shell.18
      pragma Unreferenced (T);
      Toks : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Toks, "remote");
      SC.Append (Toks, "add");
      declare
         P      : constant Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name  => Text_Holders.To_Holder ("stub-provider"),
              Match_Token    => Text_Holders.To_Holder ("radd"),
              Canned_Tokens  => Toks,
              Outcome_On_Hit => SC.Found);
         R_Hit  : constant SC.Lookup_Result := SC.Shortcut_Provider'Class (P).Lookup ("radd");
         R_Miss : constant SC.Lookup_Result := SC.Shortcut_Provider'Class (P).Lookup ("other");
      begin
         Assert (SC.Shortcut_Provider'Class (P).Name = "stub-provider", "Stub Name must round-trip through dispatch");
         Assert (SC.Is_Found (R_Hit), "Matching Token must yield Found");
         Assert (SC.Length (SC.Tokens (R_Hit)) = 2, "Found tokens must round-trip length");
         Assert (SC.Is_Absent (R_Miss), "Non-matching Token must yield Absent");
      end;
   end Test_Stub_Provider_Name_And_Lookup;

   ---------------------------------------------------------------------------
   --  Callback_Text outputs of the dispatch procedures (ADR-0045 A9, A-U5d-1)
   ---------------------------------------------------------------------------

   --  The exception every Raising_Shortcut_Provider dispatch raises.
   Provider_Failure : exception;

   --  Octet 16#FF# is never UTF-8; the message then carries an invalid subpart.
   Invalid_Message_Text : constant String := [Character'Val (16#FF#), 'x'];

   --  The message of Provider_Failure: with Invalid it holds an octet that is not UTF-8.
   function Failure_Message (Invalid : Boolean) return String
   is (if Invalid then Invalid_Message_Text else "provider failed");

   --  Raising_Shortcut_Provider - every dispatch raises Provider_Failure. With
   --  Invalid_Message the message holds an octet that is not UTF-8.
   type Raising_Shortcut_Provider is new SC.Shortcut_Provider with record
      Invalid_Message : Boolean := False;
   end record;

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
   begin
      raise Provider_Failure with Failure_Message (Self.Invalid_Message);
      return "";
   end Name;

   overriding
   function Lookup (Self : Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Token);
   begin
      raise Provider_Failure with Failure_Message (Self.Invalid_Message);
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Raising_Shortcut_Provider) return SC.Entries is
   begin
      raise Provider_Failure with Failure_Message (Self.Invalid_Message);
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Raising_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Token, Expansion, Result);
   begin
      raise Provider_Failure with Failure_Message (Self.Invalid_Message);
   end Add;

   overriding
   procedure Remove
     (Self : in out Raising_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Token, Result);
   begin
      raise Provider_Failure with Failure_Message (Self.Invalid_Message);
   end Remove;

   --  Library-level providers: a handle is an access value, so the providers the
   --  tests hand to the dispatch must outlive the test procedures.
   Plain_Raising   : aliased Raising_Shortcut_Provider;
   Invalid_Raising : aliased Raising_Shortcut_Provider := (SC.Shortcut_Provider with Invalid_Message => True);
   Named_Stub      : aliased Stub_Shortcut_Provider :=
     (SC.Shortcut_Provider
      with
        Provider_Name  => Text_Holders.To_Holder ("stub-provider"),
        Match_Token    => Text_Holders.To_Holder (""),
        Canned_Tokens  => SC.Empty_Tokens,
        Outcome_On_Hit => SC.Found);

   procedure Test_Callback_Text_Name_Success (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      P           : Stub_Shortcut_Provider renames Named_Stub;
      Name        : SPC.Callback_Text;
      Name_Raised : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_Name (SPH.To_Handle (P'Access), Name, Name_Raised, Exc_Name, Exc_Message);
      Assert (not Name_Raised, "Try_Name must not raise when the provider name succeeds");
      Assert (SPC.Value (Name) = "stub-provider", "Try_Name must return the provider name");
      Assert (SPC.Value (Exc_Name)'Length = 0, "Exception name must be empty when nothing raised");
      Assert (SPC.Value (Exc_Message)'Length = 0, "Exception message must be empty when nothing raised");
   end Test_Callback_Text_Name_Success;

   procedure Test_Callback_Text_Name_Raised (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      P           : Raising_Shortcut_Provider renames Plain_Raising;
      Name        : SPC.Callback_Text;
      Name_Raised : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_Name (SPH.To_Handle (P'Access), Name, Name_Raised, Exc_Name, Exc_Message);
      Assert (Name_Raised, "Try_Name must report the exception of the provider");
      Assert (SPC.Value (Name)'Length = 0, "Try_Name result must be empty when the provider raised");
      Assert
        (SPC.Value (Exc_Name) = Ada.Exceptions.Exception_Name (Provider_Failure'Identity),
         "Try_Name must return the exception name");
      Assert (SPC.Value (Exc_Message) = "provider failed", "Try_Name must return the exception message");
   end Test_Callback_Text_Name_Raised;

   procedure Test_Callback_Text_Lookup_Raised (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      P           : Raising_Shortcut_Provider renames Plain_Raising;
      Result      : SC.Lookup_Result;
      Raised      : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_Lookup (SPH.To_Handle (P'Access), "radd", Result, Raised, Exc_Name, Exc_Message);
      Assert (Raised, "Try_Lookup must report the exception of the provider");
      Assert (SC.Is_Absent (Result), "Try_Lookup result must be Absent when the provider raised");
      Assert
        (SPC.Value (Exc_Name) = Ada.Exceptions.Exception_Name (Provider_Failure'Identity),
         "Try_Lookup must return the exception name");
      Assert (SPC.Value (Exc_Message) = "provider failed", "Try_Lookup must return the exception message");
   end Test_Callback_Text_Lookup_Raised;

   procedure Test_Callback_Text_List_Raised (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      P           : Raising_Shortcut_Provider renames Plain_Raising;
      Listed      : SC.Entries;
      Raised      : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_List (SPH.To_Handle (P'Access), Listed, Raised, Exc_Name, Exc_Message);
      Assert (Raised, "Try_List must report the exception of the provider");
      Assert (SC.Length (Listed) = 0, "Try_List result must be empty when the provider raised");
      Assert
        (SPC.Value (Exc_Name) = Ada.Exceptions.Exception_Name (Provider_Failure'Identity),
         "Try_List must return the exception name");
      Assert (SPC.Value (Exc_Message) = "provider failed", "Try_List must return the exception message");
   end Test_Callback_Text_List_Raised;

   procedure Test_Callback_Text_Invalid_Message_Repaired (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      --  U+FFFD (EF BF BD) then 'x': the octet 16#FF# is one ill-formed subpart.
      Repaired    : constant String := [Character'Val (16#EF#), Character'Val (16#BF#), Character'Val (16#BD#), 'x'];
      P           : Raising_Shortcut_Provider renames Invalid_Raising;
      Name        : SPC.Callback_Text;
      Name_Raised : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_Name (SPH.To_Handle (P'Access), Name, Name_Raised, Exc_Name, Exc_Message);
      Assert (Name_Raised, "Try_Name must report the exception even with an invalid message");
      Assert
        (SPC.Value (Exc_Message) = Repaired,
         "An exception message that is not UTF-8 must be repaired to U+FFFD, without raising");
   end Test_Callback_Text_Invalid_Message_Repaired;

   procedure Test_Callback_Text_Outputs_Reset_After_Success (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.55
      pragma Unreferenced (T);
      Raising     : Raising_Shortcut_Provider renames Plain_Raising;
      P           : Stub_Shortcut_Provider renames Named_Stub;
      Name        : SPC.Callback_Text;
      Name_Raised : Boolean;
      Exc_Name    : SPC.Callback_Text;
      Exc_Message : SPC.Callback_Text;
   begin
      SPC.Try_Name (SPH.To_Handle (Raising'Access), Name, Name_Raised, Exc_Name, Exc_Message);
      Assert (Name_Raised, "The first call must fail so that the outputs carry an exception");

      --  The same variables reused by a call that succeeds: nothing stays behind.
      SPC.Try_Name (SPH.To_Handle (P'Access), Name, Name_Raised, Exc_Name, Exc_Message);
      Assert (not Name_Raised, "The second call must succeed");
      Assert (SPC.Value (Name) = "stub-provider", "The second call must return the provider name");
      Assert (SPC.Value (Exc_Name)'Length = 0, "Exception name must be reset by a successful call");
      Assert (SPC.Value (Exc_Message)'Length = 0, "Exception message must be reset by a successful call");
   end Test_Callback_Text_Outputs_Reset_After_Success;

   ---------------------------------------------------------------------------
   --  Root_Command integration
   ---------------------------------------------------------------------------

   procedure Test_Enable_Shortcuts_Idempotent (T : in out Shortcuts_Test) is
      --@covers none: Enable_Shortcuts activation governed by the review-verified llr_20_shell.17
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Assert (not Root.Are_Shortcuts_Enabled (R), "Fresh Root_Command must have shortcuts disabled");
      Root.Enable_Shortcuts (R);
      Assert (Root.Are_Shortcuts_Enabled (R), "After Enable_Shortcuts, Are_Shortcuts_Enabled must be True");
      Root.Enable_Shortcuts (R);
      Assert (Root.Are_Shortcuts_Enabled (R), "Enable_Shortcuts must be idempotent");
   end Test_Enable_Shortcuts_Idempotent;

   procedure Test_Register_Shortcut_Provider_Success (T : in out Shortcuts_Test) is
      --@covers none: multi-provider registration order governed by the review-verified llr_20_shell.19
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P      : aliased Stub_Shortcut_Provider :=
        (SC.Shortcut_Provider
         with
           Provider_Name  => Text_Holders.To_Holder ("stub"),
           Match_Token    => Text_Holders.To_Holder (""),
           Canned_Tokens  => SC.Empty_Tokens,
           Outcome_On_Hit => SC.Absent);
      Result : SC.Result_Type := SC.Make_Success;
   begin
      Register_Shortcut (R, P'Unchecked_Access, Result);
      Assert (SC.Is_Success (Result), "Register_Shortcut_Provider must accept a valid provider");
   end Test_Register_Shortcut_Provider_Success;

   procedure Test_Shortcut_Provider_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.64, llr_20_shell.73
      pragma Unreferenced (T);
      R         : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub_Cmd   : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Exp       : SC.Token_Vector := SC.Empty_Tokens;
      Colliding : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Add_R     : SC.Result_Type := SC.Make_Success;
      Collision : SC.Result_Type := SC.Make_Success;
      P         : aliased Stub_Shortcut_Provider :=
        (SC.Shortcut_Provider
         with
           Provider_Name  => Text_Holders.To_Holder ("stub"),
           Match_Token    => Text_Holders.To_Holder (""),
           Canned_Tokens  => SC.Empty_Tokens,
           Outcome_On_Hit => SC.Absent);
      Result    : SC.Result_Type := SC.Make_Success;
      Outcome   : CO.Outcome;
   begin
      Root.Add_Subcommand (R, Sub_Cmd);
      SC.Append (Exp, "remote");
      SC.Add (Colliding, "remote", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "The colliding static provider is built");
      Assert (Root.Shortcut_Provider_Count (R) = 0, "A new root has no shortcut provider");
      Register_Shortcut (R, Colliding'Unchecked_Access, Collision);
      Assert (SC.Is_Failure (Collision), "A token that collides with a subcommand name is refused");
      Assert (Root.Shortcut_Provider_Count (R) = 0, "A collision adds no provider");

      for I in 1 .. Root.Max_Shortcut_Providers loop
         Register_Shortcut (R, P'Unchecked_Access, Result);
         Assert (SC.Is_Success (Result), "A provider below the bound is accepted");
         Assert (Root.Shortcut_Provider_Count (R) = I, "A success adds exactly one provider");
      end loop;
      Assert (Root.Shortcut_Provider_Count (R) = Root.Max_Shortcut_Providers, "The registry is full before refusal");
      begin
         Root.Register_Shortcut_Provider (R, P'Unchecked_Access, Result, Outcome);
         Assert (False, "A provider past Max_Shortcut_Providers must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Shortcut_Provider_Count (R) = Root.Max_Shortcut_Providers, "The count is unchanged after refusal");
      begin
         Root.Register_Shortcut_Provider (R.all, P'Unchecked_Access, Result, Outcome);
         Assert (False, "The in-out form is refused at the bound too");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Shortcut_Provider_Count (R.all) = Root.Max_Shortcut_Providers, "The count is still unchanged");
   end Test_Shortcut_Provider_Capacity;

   procedure Test_Token_Vector_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.65, llr_20_shell.74, llr_20_shell.90
      pragma Unreferenced (T);
      E_Acute : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Exp     : SC.Token_Vector := SC.Empty_Tokens;
      Refused : Boolean := False;
   begin
      for I in 1 .. SC.Max_Shortcut_Tokens - 1 loop
         SC.Append (Exp, "t");
         Assert (SC.Length (Exp) = I, "Each append adds exactly one token");
      end loop;
      Assert (SC.Length (Exp) = SC.Max_Shortcut_Tokens - 1, "The vector is one below the bound");

      --  The last append allowed, a non-ASCII token stored without double encoding.
      SC.Append (Exp, E_Acute);
      Assert (SC.Length (Exp) = SC.Max_Shortcut_Tokens, "The vector is full after the last allowed append");
      Assert (SC.Element (Exp, SC.Max_Shortcut_Tokens) = E_Acute, "The UTF-8 token is stored byte for byte");
      Assert (SC.Element (Exp, SC.Max_Shortcut_Tokens)'Length = 2, "The UTF-8 token keeps its two octets");

      begin
         SC.Append (Exp, "t");
      exception
         when Ada.Assertions.Assertion_Error =>
            Refused := True;
      end;
      Assert (Refused, "An append past Max_Shortcut_Tokens must fail the precondition");
      Assert (SC.Length (Exp) = SC.Max_Shortcut_Tokens, "The length is unchanged after refusal");
      for I in 1 .. SC.Max_Shortcut_Tokens - 1 loop
         Assert (SC.Element (Exp, I) = "t", "Every earlier token is unchanged after refusal");
      end loop;
      Assert (SC.Element (Exp, SC.Max_Shortcut_Tokens) = E_Acute, "The last token is unchanged after refusal");
   end Test_Token_Vector_Capacity;

   ---------------------------------------------------------------------------
   --  Static.Add / Static.Remove validation contract (FUNC-SHELL-011-D)
   ---------------------------------------------------------------------------

   procedure Test_Add_Empty_Token_Failure (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (P, "", Exp, Result);
      Assert (SC.Is_Failure (Result), "Add with empty Token must return Failure (FUNC-SHELL-011-D)");
   end Test_Add_Empty_Token_Failure;

   procedure Test_Add_Empty_Expansion_Failure (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Empty  : constant SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Add (P, "radd", Empty, Result);
      Assert (SC.Is_Failure (Result), "Add with empty Expansion must return Failure (FUNC-SHELL-011-D)");
   end Test_Add_Empty_Expansion_Failure;

   procedure Test_Remove_Unknown_Token_Failure (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Remove (P, "never-registered", Result);
      Assert (SC.Is_Failure (Result), "Remove of unknown Token must return Failure (FUNC-SHELL-011-D)");
   end Test_Remove_Unknown_Token_Failure;

   procedure Test_Static_Add_No_Collision_Check (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub_Cmd : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      P       : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp     : SC.Token_Vector := SC.Empty_Tokens;
      Result  : SC.Result_Type := SC.Make_Failure (Errs.Make_Error ("not called"));
   begin
      Root.Add_Subcommand (R, Sub_Cmd);
      SC.Append (Exp, "commit");
      SC.Add (P, "remote", Exp, Result);
      Assert (SC.Is_Success (Result), "Add does not check names: the collision walk and Add_Shortcut do");
      Assert (Root.Shortcut_Provider_Count (R) = 0, "Add does not register a provider on the root");
      Assert (P.Shortcut_Count ("remote") = 1, "Add stores a token that names a subcommand");
   end Test_Static_Add_No_Collision_Check;

   procedure Test_Static_Clear_Removes_All (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "one");
      SC.Add (P, "t1", Exp, Result);
      SC.Add (P, "t2", Exp, Result);
      Assert (P.Shortcut_Count = 2, "two mappings before Clear");
      SC.Clear (P);
      Assert (P.Shortcut_Count = 0, "Clear removes every mapping unconditionally");
   end Test_Static_Clear_Removes_All;

   --  Bind_Shortcuts argv rewriting (FUNC-SHELL-011-C / -G)

   procedure Test_Bind_Shortcuts_Basic_Expansion (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks       : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (4);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Fw_Provider_A_Consults := 0;

      Root.Enable_Shortcuts (R);
      SC.Append (Toks, "commit");
      SC.Append (Toks, "-v");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("--message"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("hello"));

      declare
         P : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Fw_Provider_A_Consults'Access);
      begin
         Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "provider must register");

         declare
            Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
            Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
         begin
            Assert (Root.Expanded_Of (Binding), "Expected expansion applied");
            Assert (Root.Original_Token_Of (Binding) = "ci", "Original_Token must round-trip");
            Assert (Root.Provider_Name_Of (Binding) = "stub", "Provider_Name must round-trip");
            Assert (Natural (Vec.Length (Result)) = 4, "expansion(2) + trailing(2) must yield 4 tokens");
            Assert (Vec.Element (Result, 1) = "commit", "token 1 must be 'commit'");
            Assert (Vec.Element (Result, 2) = "-v", "token 2 must be '-v'");
            Assert (Vec.Element (Result, 3) = "--message", "token 3 must be '--message' (from trailing)");
            Assert (Vec.Element (Result, 4) = "hello", "token 4 must be 'hello' (from trailing)");
            Assert (Val.Error_Count (Errs_Agg) = 0, "clean walk must not aggregate any errors");
         end;
      end;
   end Test_Bind_Shortcuts_Basic_Expansion;

   procedure Test_Bind_Shortcuts_Single_Pass (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P          : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (4);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Root.Enable_Shortcuts (R);
      SC.Append (Exp, "radd");
      SC.Append (Exp, "x");
      SC.Add (P, "ci", Exp, Reg_Result);
      Exp := SC.Empty_Tokens;
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (P, "radd", Exp, Reg_Result);
      Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "provider must register");
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
         Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert (Root.Expanded_Of (Binding), "ci is expanded");
         Assert (Natural (Vec.Length (Result)) = 2, "the expansion is two tokens: radd is not expanded again");
         Assert (Vec.Element (Result, 1) = "radd", "token 1 is radd, not the expansion of radd");
         Assert (Vec.Element (Result, 2) = "x", "token 2 is x");
      end;
   end Test_Bind_Shortcuts_Single_Pass;

   procedure Test_Bind_Shortcuts_Only_First_Positional (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P          : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (4);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Root.Enable_Shortcuts (R);
      SC.Append (Exp, "commit");
      SC.Add (P, "ci", Exp, Reg_Result);
      Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "provider must register");
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("other"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
         Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert (not Root.Expanded_Of (Binding), "only the first positional is a shortcut candidate");
         Assert (Natural (Vec.Length (Result)) = 2, "the argument vector is unchanged");
         Assert (Vec.Element (Result, 2) = "ci", "the second positional is not expanded");
      end;
   end Test_Bind_Shortcuts_Only_First_Positional;

   procedure Test_Bind_Shortcuts_First_Found_Wins (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks_A     : SC.Token_Vector := SC.Empty_Tokens;
      Toks_B     : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (2);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Fw_Provider_A_Consults := 0;
      Fw_Provider_B_Consults := 0;

      Root.Enable_Shortcuts (R);
      SC.Append (Toks_A, "A1");
      SC.Append (Toks_A, "A2");
      SC.Append (Toks_B, "B1");
      SC.Append (Toks_B, "B2");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("extra"));

      declare
         P_A : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("prov-A"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_A,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Fw_Provider_A_Consults'Access);
         P_B : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("prov-B"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_B,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Fw_Provider_B_Consults'Access);
      begin
         Register_Shortcut (R, P_A'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the first provider registers");
         Register_Shortcut (R, P_B'Unchecked_Access, Reg_Result);

         declare
            Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
            Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
         begin
            Assert (Root.Expanded_Of (Binding), "expansion applied via first-registered provider");
            Assert (Root.Provider_Name_Of (Binding) = "prov-A", "first-Found-wins: winning provider must be prov-A");
            Assert (Vec.Element (Result, 1) = "A1", "expansion must come from prov-A, not prov-B");
            Assert (Vec.Element (Result, 2) = "A2", "expansion must come from prov-A, not prov-B");
            Assert (Vec.Element (Result, 3) = "extra", "trailing token preserved");
            Assert (Fw_Provider_A_Consults = 1, "prov-A must be consulted exactly once");
            Assert (Fw_Provider_B_Consults = 0, "prov-B must NEVER be consulted (first-Found-wins short-circuit)");
         end;
      end;
   end Test_Bind_Shortcuts_First_Found_Wins;

   procedure Test_Bind_Shortcuts_Failed_Provider_Continues (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks_OK    : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (2);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Fp_Failed_Provider_Consults := 0;
      Fp_Success_Provider_Consults := 0;

      Root.Enable_Shortcuts (R);
      SC.Append (Toks_OK, "good");
      SC.Append (Toks_OK, "tokens");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("trailing"));

      declare
         P_Fail : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("failing"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => SC.Empty_Tokens,
              Outcome_On_Hit  => SC.Failed,
              Consult_Counter => Fp_Failed_Provider_Consults'Access);
         P_OK   : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("ok"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_OK,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Fp_Success_Provider_Consults'Access);
      begin
         Register_Shortcut (R, P_Fail'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the failing-lookup provider registers");
         Register_Shortcut (R, P_OK'Unchecked_Access, Reg_Result);

         declare
            Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
            Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
         begin
            Assert (Root.Expanded_Of (Binding), "expansion applied via the surviving provider");
            Assert
              (Root.Provider_Name_Of (Binding) = "ok", "failed provider must NOT be recorded as the winning provider");
            Assert (Vec.Element (Result, 1) = "good", "expansion must come from the surviving provider");
            Assert (Vec.Element (Result, 2) = "tokens", "expansion must come from the surviving provider");
            Assert (Vec.Element (Result, 3) = "trailing", "trailing token preserved");
            Assert (Fp_Failed_Provider_Consults = 1, "failing provider must have been consulted");
            Assert (Fp_Success_Provider_Consults = 1, "success provider must have been consulted after failure");
            Assert (Val.Error_Count (Errs_Agg) = 1, "exactly one aggregated error from the failing provider");
         end;
      end;
   end Test_Bind_Shortcuts_Failed_Provider_Continues;

   --  Sub-command precedence (KI-049, llr_20_shell.23): a word that names a real
   --  sub-command of the root, by name or by alias, is never rewritten by a
   --  shortcut provider.  The provider registered for that word would expand it
   --  to "other"; the expansion must not happen.

   Remote_Handler_Ran  : Boolean := False;
   Other_Handler_Ran   : Boolean := False;
   Subcommand_Consults : aliased Natural := 0;

   procedure Remote_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Remote_Handler_Ran := True;
   end Remote_Handler;

   procedure Other_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Other_Handler_Ran := True;
   end Other_Handler;

   --  Argv [Token, "add", "origin"] is bound unchanged: no expansion, the exact
   --  tokens, no aggregated diagnostic.  The caller checks the provider counter.
   procedure Assert_Real_Subcommand_Kept (R : Root.Root_Command_Access; Token : Aclida.UTF_8.UTF_8_String) is
      Argv     : Vec.Vector := Vec.Empty_Vector (3);
      Errs_Agg : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Vec.Append (Argv, Token);
      Vec.Append (Argv, "add");
      Vec.Append (Argv, "origin");

      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
         Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert (not Root.Expanded_Of (Binding), "a real sub-command word must not be expanded");
         Assert
           (Root.Original_Token_Of (Binding) = "", "no Original_Token may be reported for a real sub-command word");
         Assert (Root.Provider_Name_Of (Binding) = "", "no Provider_Name may be reported for a real sub-command word");
         Assert (Natural (Vec.Length (Result)) = 3, "argv must come back unchanged (3 tokens)");
         Assert (Vec.Element (Result, 1) = Token, "token 1 must be the sub-command word, unchanged");
         Assert (Vec.Element (Result, 2) = "add", "token 2 must be 'add'");
         Assert (Vec.Element (Result, 3) = "origin", "token 3 must be 'origin'");
         Assert (Val.Error_Count (Errs_Agg) = 0, "a real sub-command word must not aggregate any note or error");
      end;
   end Assert_Real_Subcommand_Kept;

   --  A token with no real sub-command behind it still expands.
   procedure Assert_Non_Colliding_Still_Expands (R : Root.Root_Command_Access) is
      Argv     : Vec.Vector := Vec.Empty_Vector (3);
      Errs_Agg : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Vec.Append (Argv, "ci");
      Vec.Append (Argv, "--message");
      Vec.Append (Argv, "hello");

      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
         Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
      begin
         Assert (Root.Expanded_Of (Binding), "a non-colliding token must still expand");
         Assert (Root.Original_Token_Of (Binding) = "ci", "Original_Token must be 'ci'");
         Assert (Root.Provider_Name_Of (Binding) = "stub-ci", "Provider_Name must be 'stub-ci'");
         Assert (Natural (Vec.Length (Result)) = 3, "expansion(1) + trailing(2) must yield 3 tokens");
         Assert (Vec.Element (Result, 1) = "commit", "token 1 must be 'commit'");
         Assert (Vec.Element (Result, 2) = "--message", "token 2 must be '--message'");
         Assert (Vec.Element (Result, 3) = "hello", "token 3 must be 'hello'");
      end;
   end Assert_Non_Colliding_Still_Expands;

   procedure Test_Bind_Subcommand_Name_Takes_Precedence (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote      : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Toks_Remote : SC.Token_Vector := SC.Empty_Tokens;
      Toks_Ci     : SC.Token_Vector := SC.Empty_Tokens;
   begin
      Root.Enable_Shortcuts (R);
      SC.Append (Toks_Remote, "other");
      SC.Append (Toks_Ci, "commit");
      Subcommand_Consults := 0;

      declare
         P_Remote : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-remote"),
              Match_Token     => Text_Holders.To_Holder ("remote"),
              Canned_Tokens   => Toks_Remote,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Subcommand_Consults'Access);
         P_Ci     : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-ci"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_Ci,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P_Remote'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'remote' provider must register");
         Register_Shortcut (R, P_Ci'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'ci' provider must register");
         Root.Add_Subcommand (R, Remote);

         Assert_Real_Subcommand_Kept (R, "remote");
         Assert (Subcommand_Consults = 0, "no provider may be consulted for a sub-command name");
         Assert_Non_Colliding_Still_Expands (R);
      end;
   end Test_Bind_Subcommand_Name_Takes_Precedence;

   procedure Test_Bind_Subcommand_Alias_Takes_Precedence (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote      : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Toks_Remote : SC.Token_Vector := SC.Empty_Tokens;
      Toks_Ci     : SC.Token_Vector := SC.Empty_Tokens;
   begin
      Root.Enable_Shortcuts (R);
      SC.Append (Toks_Remote, "other");
      SC.Append (Toks_Ci, "commit");
      Subcommand_Consults := 0;

      declare
         P_Alias : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-alias"),
              Match_Token     => Text_Holders.To_Holder ("r"),
              Canned_Tokens   => Toks_Remote,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Subcommand_Consults'Access);
         P_Ci    : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-ci"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_Ci,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P_Alias'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'r' provider must register");
         Register_Shortcut (R, P_Ci'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'ci' provider must register");
         Cmd.Add_Alias (Remote, "r");
         Root.Add_Subcommand (R, Remote);

         Assert_Real_Subcommand_Kept (R, "r");
         Assert (Subcommand_Consults = 0, "no provider may be consulted for a sub-command alias");
         Assert_Non_Colliding_Still_Expands (R);
      end;
   end Test_Bind_Subcommand_Alias_Takes_Precedence;

   --  Through the run: the real sub-command's handler runs, the handler of the
   --  shortcut target does not.
   procedure Test_Run_Subcommand_Name_Beats_Shortcut (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote      : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Other       : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Remote_Id   : Cmd.Command_Id;
      Other_Id    : Cmd.Command_Id;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Toks_Remote : SC.Token_Vector := SC.Empty_Tokens;
      Code        : Root.Exit_Code;
   begin
      Remote_Handler_Ran := False;
      Other_Handler_Ran := False;
      Root.Enable_Shortcuts (R);
      SC.Append (Toks_Remote, "other");

      declare
         P_Remote : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-remote"),
              Match_Token     => Text_Holders.To_Holder ("remote"),
              Canned_Tokens   => Toks_Remote,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P_Remote'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'remote' provider must register");
         Root.Add_Subcommand (R, Remote, Remote_Id, Handler => Remote_Handler'Access);
         Root.Add_Subcommand (R, Other, Other_Id, Handler => Other_Handler'Access);

         Code := Aclida_Integration_Support.Run_Captured (R, "remote").Code;
         Assert (Code = Root.Exit_Success, "the run must succeed, got" & Code'Image);
         Assert (Remote_Handler_Ran, "the real 'remote' handler must run");
         Assert (not Other_Handler_Ran, "the shortcut target 'other' must not run");
      end;
   end Test_Run_Subcommand_Name_Beats_Shortcut;

   procedure Test_Run_Subcommand_Alias_Beats_Shortcut (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote      : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Other       : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Remote_Id   : Cmd.Command_Id;
      Other_Id    : Cmd.Command_Id;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Toks_Remote : SC.Token_Vector := SC.Empty_Tokens;
      Code        : Root.Exit_Code;
   begin
      Remote_Handler_Ran := False;
      Other_Handler_Ran := False;
      Root.Enable_Shortcuts (R);
      SC.Append (Toks_Remote, "other");

      declare
         P_Alias : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-alias"),
              Match_Token     => Text_Holders.To_Holder ("r"),
              Canned_Tokens   => Toks_Remote,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P_Alias'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'r' provider must register");
         Cmd.Add_Alias (Remote, "r");
         Root.Add_Subcommand (R, Remote, Remote_Id, Handler => Remote_Handler'Access);
         Root.Add_Subcommand (R, Other, Other_Id, Handler => Other_Handler'Access);

         Code := Aclida_Integration_Support.Run_Captured (R, "r").Code;
         Assert (Code = Root.Exit_Success, "the run must succeed, got" & Code'Image);
         Assert (Remote_Handler_Ran, "the real 'remote' handler must run for its alias 'r'");
         Assert (not Other_Handler_Ran, "the shortcut target 'other' must not run");
      end;
   end Test_Run_Subcommand_Alias_Beats_Shortcut;

   --  First run (KI-049, llr_20_shell.23): Run installs the built-in
   --  sub-commands after the argv was bound, so a provider registered for a
   --  built-in word must not rewrite it on the very first run either.

   procedure Test_First_Run_Builtin_Help_Beats_Shortcut (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote     : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Other      : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Other_Id   : Cmd.Command_Id;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks       : SC.Token_Vector := SC.Empty_Tokens;
      Code       : Root.Exit_Code;
   begin
      Other_Handler_Ran := False;
      Root.Enable_Shortcuts (R);
      SC.Append (Toks, "other");

      declare
         P : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-help"),
              Match_Token     => Text_Holders.To_Holder ("help"),
              Canned_Tokens   => Toks,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'help' provider must register");
         Root.Add_Subcommand (R, Remote);
         Root.Add_Subcommand (R, Other, Other_Id, Handler => Other_Handler'Access);

         Code := Aclida_Integration_Support.Run_Captured (R, "help").Code;
         Assert (Code = Root.Exit_Success, "the first run must succeed, got" & Code'Image);
         Assert (not Other_Handler_Ran, "on the first run the built-in 'help' must win over the shortcut to 'other'");
      end;
   end Test_First_Run_Builtin_Help_Beats_Shortcut;

   procedure Test_First_Run_Builtin_Completion_Beats_Shortcut (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Other      : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Other_Id   : Cmd.Command_Id;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks       : SC.Token_Vector := SC.Empty_Tokens;
   begin
      Other_Handler_Ran := False;
      Root.Enable_Shortcuts (R);
      SC.Append (Toks, "other");

      declare
         P : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-completion"),
              Match_Token     => Text_Holders.To_Holder ("completion"),
              Canned_Tokens   => Toks,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the 'completion' provider must register");
         Root.Add_Subcommand (R, Other, Other_Id, Handler => Other_Handler'Access);

         declare
            Run : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (R, "completion bash");
         begin
            Assert (not Other_Handler_Ran, "first run: built-in 'completion' must beat the shortcut");
            Assert
              (Run.Code = Root.Exit_Success,
               "first run: 'completion bash' must succeed, got" & Run.Code'Image & "; stderr: " & Run.Stderr);
            Assert
              (Ada.Strings.Fixed.Index (Run.Stdout, "__complete") > 0,
               "first run: 'completion bash' must emit the Bash script, got [" & Run.Stdout & "]");
         end;
      end;
   end Test_First_Run_Builtin_Completion_Beats_Shortcut;

   procedure Test_First_Run_Builtin_Complete_Beats_Shortcut (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Other      : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Other_Id   : Cmd.Command_Id;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks       : SC.Token_Vector := SC.Empty_Tokens;
   begin
      Other_Handler_Ran := False;
      Root.Enable_Shortcuts (R);
      SC.Append (Toks, "other");

      declare
         P : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("stub-complete"),
              Match_Token     => Text_Holders.To_Holder ("__complete"),
              Canned_Tokens   => Toks,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => null);
      begin
         Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
         Assert (SC.Is_Success (Reg_Result), "the '__complete' provider must register");
         Root.Add_Subcommand (R, Other, Other_Id, Handler => Other_Handler'Access);

         declare
            Run : constant Aclida_Integration_Support.Captured_Run :=
              Aclida_Integration_Support.Run_Captured (R, "__complete -- other");
         begin
            Assert (not Other_Handler_Ran, "first run: built-in '__complete' must beat the shortcut");
            Assert
              (Run.Code = Root.Exit_Success,
               "first run: '__complete -- other' must succeed, got" & Run.Code'Image & "; stderr: " & Run.Stderr);
            Assert
              (Ada.Strings.Fixed.Index (Run.Stdout, "other") > 0,
               "first run: '__complete -- other' must list the sub-command 'other', got [" & Run.Stdout & "]");
         end;
      end;
   end Test_First_Run_Builtin_Complete_Beats_Shortcut;

   --  A second Run on the same root installs no built-in sub-command again
   --  (KI-049): the tree is the same after both runs.
   procedure Test_Second_Run_Keeps_One_Builtin_Tree (T : in out Shortcuts_Test) is
      --@covers none: no requirement states that a second Run installs no built-in sub-command (llr_20_shell.22 is
      --  the shortcut builtin, llr_1_cmd.73 the reserve); the test guards KI-049's install guards
      pragma Unreferenced (T);
      R                 : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Other             : Cmd.Command := Cmd.Make_Command ("other", "Other");
      Code              : Root.Exit_Code;
      Count_After_First : Natural;
   begin
      Root.Add_Subcommand (R, Other);

      Code := Aclida_Integration_Support.Run_Captured (R, "help").Code;
      Assert (Code = Root.Exit_Success, "the first run must succeed, got" & Code'Image);
      Count_After_First := Root.Subcommand_Count (R);

      Code := Aclida_Integration_Support.Run_Captured (R, "help").Code;
      Assert (Code = Root.Exit_Success, "the second run must succeed, got" & Code'Image);
      Assert
        (Root.Subcommand_Count (R) = Count_After_First,
         "a second Run must not install the built-in sub-commands again");
   end Test_Second_Run_Keeps_One_Builtin_Tree;

   --  The readers of a binding hand back the octets of a non ASCII token and provider name, and
   --  empty texts with an Ok outcome when nothing expanded.
   procedure Test_Bind_Shortcuts_Binding_Readers (T : in out Shortcuts_Test) is
      --@covers none: no requirement states the readers of a successful expansion (llr_20_shell.58 covers only the
      --  raising provider)
      pragma Unreferenced (T);
      --  Two distinct non-ASCII texts: "café ✓" (the token) and "naïve ✓" (the provider name).
      Accented   : constant Aclida.UTF_8.UTF_8_String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Provider   : constant Aclida.UTF_8.UTF_8_String :=
        "na"
        & Character'Val (16#C3#)
        & Character'Val (16#AF#)
        & "ve "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P          : aliased SC.Static_Shortcut_Provider := SC.Make (Provider);
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Add_R      : SC.Result_Type;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Argv       : Vec.Vector := Vec.Empty_Vector (2);
      Plain      : Vec.Vector := Vec.Empty_Vector (1);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      Root.Enable_Shortcuts (R);
      SC.Append (Exp, "status");
      SC.Add (P, Accented, Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "the static entry is added");
      Register_Shortcut (R, P'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "provider must register");

      Vec.Append (Argv, Accented);
      Vec.Append (Argv, "-x");
      Vec.Append (Plain, "other");

      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
      begin
         Assert (Root.Expanded_Of (Binding), "the accented token expands");
         Assert (Root.Original_Token_Of (Binding) = Accented, "the original token keeps its octets");
         Assert (Root.Provider_Name_Of (Binding) = Provider, "the provider name keeps its octets");
         Assert (Natural (Vec.Length (Root.Arguments_Of (Binding))) = 2, "expansion(1) + trailing(1)");
      end;

      declare
         Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Plain, Errs_Agg);
      begin
         Assert (not Root.Expanded_Of (Binding), "an unknown token does not expand");
         Assert (Root.Original_Token_Of (Binding) = "", "no original token without expansion");
         Assert (Root.Provider_Name_Of (Binding) = "", "no provider name without expansion");
         Assert (CO.Is_Ok (Root.Outcome_Of (Binding)), "the outcome is Ok");
         Assert (Vec.Element (Root.Arguments_Of (Binding), 1) = "other", "the argv is copied");
      end;
   end Test_Bind_Shortcuts_Binding_Readers;

   --  Beyond the aggregate capacity a failing provider is cut (Mark_Truncated)
   --  and the collection goes on: the winning provider is still retained
   --  (A-U5b-40, A-U5b-45).
   procedure Test_Bind_Shortcuts_Truncated_Failure_Keeps_Winner (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Toks_OK    : SC.Token_Vector := SC.Empty_Tokens;
      Argv       : Vec.Vector := Vec.Empty_Vector (2);
      Errs_Agg   : Val.Aggregate_Result := Val.Create_Aggregate (Max_Errors => 1);
   begin
      Fp_Failed_Provider_Consults := 0;
      Fp_Success_Provider_Consults := 0;

      Root.Enable_Shortcuts (R);
      SC.Append (Toks_OK, "good");

      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("ci"));
      Vec.Append (Argv, Aclida.UTF_8.Substitution.To_Well_Formed ("trailing"));

      declare
         P_Fail_1 : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("failing-1"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => SC.Empty_Tokens,
              Outcome_On_Hit  => SC.Failed,
              Consult_Counter => Fp_Failed_Provider_Consults'Access);
         P_Fail_2 : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("failing-2"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => SC.Empty_Tokens,
              Outcome_On_Hit  => SC.Failed,
              Consult_Counter => Fp_Failed_Provider_Consults'Access);
         P_OK     : aliased Counting_Stub_Shortcut_Provider :=
           (SC.Shortcut_Provider
            with
              Provider_Name   => Text_Holders.To_Holder ("ok"),
              Match_Token     => Text_Holders.To_Holder ("ci"),
              Canned_Tokens   => Toks_OK,
              Outcome_On_Hit  => SC.Found,
              Consult_Counter => Fp_Success_Provider_Consults'Access);
      begin
         Register_Shortcut (R, P_Fail_1'Unchecked_Access, Reg_Result);
         Register_Shortcut (R, P_Fail_2'Unchecked_Access, Reg_Result);
         Register_Shortcut (R, P_OK'Unchecked_Access, Reg_Result);

         declare
            Binding : constant Root.Shortcut_Binding := Bind_Expansion (R, Argv, Errs_Agg);
            Result  : constant Vec.Vector := Root.Arguments_Of (Binding);
         begin
            Assert (Root.Expanded_Of (Binding), "expansion applied via the winning provider");
            Assert (Root.Provider_Name_Of (Binding) = "ok", "the winning provider is retained after the cut");
            Assert (Vec.Element (Result, 1) = "good", "expansion must come from the winning provider");
            Assert (Fp_Success_Provider_Consults = 1, "the winner is consulted after the failures");
            Assert (Val.Error_Count (Errs_Agg) = 1, "the first failure fills the single place");
            Assert (Val.Is_Truncated (Errs_Agg), "the second failure is cut and observable");
         end;
      end;
   end Test_Bind_Shortcuts_Truncated_Failure_Keeps_Winner;

   --  Collision walk (FUNC-SHELL-011-C polish)

   procedure Test_Register_Collides_With_Subcommand_Name (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub_Cmd    : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Prov       : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Add_R      : SC.Result_Type := SC.Make_Success;
   begin
      Root.Add_Subcommand (R, Sub_Cmd);
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (Prov, "remote", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "static add should succeed");
      Register_Shortcut (R, Prov'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Failure (Reg_Result), "registration must fail when shortcut token collides with subcommand name");
      Assert
        (Errs.Get_Message (SC.Get_Error (Reg_Result))
         = "shortcut 'remote' shadows existing subcommand 'remote' (provider 'app.static')",
         "registration name collision must use the section 8.3 shadow shape");
   end Test_Register_Collides_With_Subcommand_Name;

   procedure Test_Register_Collides_With_Alias (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Sub_Cmd    : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Prov       : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Add_R      : SC.Result_Type := SC.Make_Success;
   begin
      Cmd.Add_Alias (Sub_Cmd, "r");
      Root.Add_Subcommand (R, Sub_Cmd);
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (Prov, "r", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "static add should succeed");
      Register_Shortcut (R, Prov'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Failure (Reg_Result), "registration must fail when shortcut token collides with subcommand alias");
      Assert
        (Errs.Get_Message (SC.Get_Error (Reg_Result))
         = "shortcut 'r' shadows existing subcommand 'remote' (provider 'app.static')",
         "registration alias collision must name the owning subcommand in the section 8.3 shadow shape");
   end Test_Register_Collides_With_Alias;

   procedure Test_Register_Collides_With_Earlier_Provider (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      R            : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Exp          : SC.Token_Vector := SC.Empty_Tokens;
      Prov_A       : aliased SC.Static_Shortcut_Provider := SC.Make ("prov-a");
      Prov_B       : aliased SC.Static_Shortcut_Provider := SC.Make ("prov-b");
      Reg_A_Result : SC.Result_Type := SC.Make_Success;
      Reg_B_Result : SC.Result_Type := SC.Make_Success;
      Add_R        : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "commit");
      SC.Add (Prov_A, "ci", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "prov_a add");
      SC.Add (Prov_B, "ci", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "prov_b add");
      Register_Shortcut (R, Prov_A'Unchecked_Access, Reg_A_Result);
      Assert (SC.Is_Success (Reg_A_Result), "first registration should succeed");
      Register_Shortcut (R, Prov_B'Unchecked_Access, Reg_B_Result);
      Assert (SC.Is_Failure (Reg_B_Result), "second registration must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Reg_B_Result))
         = "Register_Shortcut_Provider: shortcut token 'ci' already registered by provider 'prov-a'",
         "the registration refusal must name the token and the provider holding it");
   end Test_Register_Collides_With_Earlier_Provider;

   --  File persistence + rollback (FUNC-SHELL-011-E completion)

   procedure Test_File_Add_Persists_Via_Save (T : in out Shortcuts_Test) is
      --@covers none: File.Add Save-callback persistence governed by the review-verified llr_20_shell.21
      pragma Unreferenced (T);
      Before : constant Natural := Save_Call_Count;
      FP     : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      R      : SC.Result_Type := SC.Make_Success;
   begin
      Save_Should_Fail := False;
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (FP, "radd", Exp, R);
      Assert (SC.Is_Success (R), "File.Add must succeed on happy path");
      Assert (Save_Call_Count = Before + 1, "Save must be invoked exactly once for a successful Add");
      Assert
        (SC.Length (SC.Shortcut_Provider'Class (FP).List) = 1,
         "Cache must contain the new entry after successful Save");
   end Test_File_Add_Persists_Via_Save;

   procedure Test_File_Add_Rollback_On_Save_Failure (T : in out Shortcuts_Test) is
      --@covers none: File.Add rollback on Save failure governed by the review-verified llr_20_shell.21
      pragma Unreferenced (T);
      FP     : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      R      : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := SC.Length (SC.Shortcut_Provider'Class (FP).List);
   begin
      Save_Should_Fail := True;
      SC.Append (Exp, "remote");
      SC.Append (Exp, "add");
      SC.Add (FP, "radd", Exp, R);
      Save_Should_Fail := False;
      Assert (SC.Is_Failure (R), "File.Add must propagate Save failure");
      Assert (SC.Length (SC.Shortcut_Provider'Class (FP).List) = Before, "Cache must be rolled back when Save fails");
   end Test_File_Add_Rollback_On_Save_Failure;

   --  Register_Builtin_Shortcut_Command (FUNC-SHELL-011-F)

   procedure Test_Register_Builtin_Adds_Subcommands (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov        : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Shortcut_Id : Cmd.Command_Id_Extended;
   begin
      Root.Enable_Shortcuts (R);
      Assert
        (Root.Find_Subcommand (R, "shortcut") = Cmd.No_Command,
         "shortcut is opt-in: not installed before Register_Builtin_Shortcut_Command");
      Root.Register_Builtin_Shortcut_Command (R, Prov'Unchecked_Access);
      Shortcut_Id := Root.Find_Subcommand (R, "shortcut");
      Assert (Shortcut_Id /= Cmd.No_Command, "Register_Builtin_Shortcut_Command must add 'shortcut' subcommand");
      declare
         Add_Id    : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, Cmd.Command_Id (Shortcut_Id), "add");
         Remove_Id : constant Cmd.Command_Id_Extended :=
           Root.Find_Subcommand (R, Cmd.Command_Id (Shortcut_Id), "remove");
         List_Id   : constant Cmd.Command_Id_Extended := Root.Find_Subcommand (R, Cmd.Command_Id (Shortcut_Id), "list");
      begin
         Assert (Add_Id /= Cmd.No_Command, "shortcut add subcommand must exist");
         Assert (Remove_Id /= Cmd.No_Command, "shortcut remove subcommand must exist");
         Assert (List_Id /= Cmd.No_Command, "shortcut list subcommand must exist");
      end;
   end Test_Register_Builtin_Adds_Subcommands;

   --  Built-in shortcut tree once per root, provider last-wins (llr_20_shell.22).
   --  The checks go through the public Run with captured sinks.

   function Line (A, B, C, D : String := "") return Aclida.CLI.Native_Vectors.Vector is
      V : Aclida.CLI.Native_Vectors.Vector;
   begin
      if A'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (V, A);
      end if;
      if B'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (V, B);
      end if;
      if C'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (V, C);
      end if;
      if D'Length > 0 then
         Aclida.CLI.Native_Vectors.Append (V, D);
      end if;
      return V;
   end Line;

   function Run_Out
     (App : Root.Root_Command_Access; Argv : Aclida.CLI.Native_Vectors.Vector; Code : out Root.Exit_Code) return String
   is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   begin
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      return Term.Captured (Out_Sink);
   end Run_Out;

   function Count_Occurrences (Text : String; Pattern : String) return Natural is
      Count : Natural := 0;
      From  : Natural := Text'First;
      Hit   : Natural;
   begin
      while From <= Text'Last loop
         Hit := Ada.Strings.Fixed.Index (Text (From .. Text'Last), Pattern);
         exit when Hit = 0;
         Count := Count + 1;
         From := Hit + Pattern'Length;
      end loop;
      return Count;
   end Count_Occurrences;

   function Has_Token (P : in out SC.Static_Shortcut_Provider; Token : String) return Boolean is
      Look : constant SC.Lookup_Result := SC.Shortcut_Provider'Class (P).Lookup (Token);
   begin
      return SC.Is_Found (Look);
   end Has_Token;

   Shortcut_Description : constant String := "Manage argv token expansion shortcuts";

   procedure Test_Builtin_Second_Registration_Keeps_One_Tree (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P1   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.first");
      P2   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.second");
      Id1  : Cmd.Command_Id_Extended;
      Id2  : Cmd.Command_Id_Extended;
      Code : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P1'Unchecked_Access);
      Id1 := Root.Find_Subcommand (R, "shortcut");
      Root.Register_Builtin_Shortcut_Command (R, P2'Unchecked_Access);
      Id2 := Root.Find_Subcommand (R, "shortcut");
      Assert (Id1 /= Cmd.No_Command and then Id1 = Id2, "second call keeps the shortcut tree and its Command_Id");
      declare
         Help      : constant String := Run_Out (R, Line ("--help"), Code);
         Help_Code : constant Root.Exit_Code := Code;
         Dump      : constant String := Run_Out (R, Line ("__dump-registry"), Code);
      begin
         Assert (Help_Code = Root.Exit_Success, "root help runs");
         Assert (Count_Occurrences (Help, Shortcut_Description) = 1, "root help lists one shortcut tree");
         Assert (Code = Root.Exit_Success, "dump runs");
         Assert (Count_Occurrences (Dump, Shortcut_Description) = 1, "dump carries one shortcut tree");
      end;
   end Test_Builtin_Second_Registration_Keeps_One_Tree;

   procedure Test_Builtin_Add_Remove_Target_Last_Provider (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P1   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.first");
      P2   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.second");
      Code : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P1'Unchecked_Access);
      Root.Register_Builtin_Shortcut_Command (R, P2'Unchecked_Access);
      declare
         Added : constant String := Run_Out (R, Line ("shortcut", "add", "t9", "nine"), Code);
         pragma Unreferenced (Added);
      begin
         Assert (Code = Root.Exit_Success, "shortcut add exits 0");
         Assert (Has_Token (P2, "t9"), "add targets the last registered provider");
         Assert (not Has_Token (P1, "t9"), "add leaves the first provider alone");
      end;
      declare
         Removed : constant String := Run_Out (R, Line ("shortcut", "remove", "t9"), Code);
         pragma Unreferenced (Removed);
      begin
         Assert (Code = Root.Exit_Success, "shortcut remove exits 0");
         Assert (not Has_Token (P2, "t9"), "remove targets the last registered provider");
      end;
   end Test_Builtin_Add_Remove_Target_Last_Provider;

   ---------------------------------------------------------------------------
   --  Capacity of the entries of a provider (Max_Shortcut_Entries)
   ---------------------------------------------------------------------------

   E_Acute_Octets : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);

   --  The last token of a full collection is the non-ASCII one.
   Non_ASCII_Token : constant Aclida.UTF_8.UTF_8_String := "caf" & E_Acute_Octets;

   function Fill_Token (I : Positive) return Aclida.UTF_8.UTF_8_String
   is (if I = SC.Max_Shortcut_Entries
       then Non_ASCII_Token
       else "t" & Ada.Strings.Fixed.Trim (Natural'Image (I), Ada.Strings.Left));

   function One_Token_Expansion (Word : String) return SC.Token_Vector is
      Result : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Result, Word);
      return Result;
   end One_Token_Expansion;

   --  Fills a collection with Max_Shortcut_Entries pairs through the public Append.
   procedure Fill_Entries (E : in out SC.Entries) is
   begin
      for I in 1 .. SC.Max_Shortcut_Entries loop
         SC.Append (E, Fill_Token (I), One_Token_Expansion ("first"));
      end loop;
   end Fill_Entries;

   --  A user-defined provider that redefines neither List nor Shortcut_Count: it uses the version of
   --  Shortcut_Count computed from List.  Add_Calls counts the calls of Add.
   Minimal_Add_Calls : Natural := 0;

   type Minimal_Provider is new SC.Shortcut_Provider with record
      Items : SC.Entries := SC.Empty_Entries;
   end record;

   overriding
   function Name (Self : Minimal_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Minimal_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Minimal_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Minimal_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove (Self : in out Minimal_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Minimal_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "minimal";
   end Name;

   overriding
   function Lookup (Self : Minimal_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
   begin
      for I in 1 .. SC.Length (Self.Items) loop
         if SC.Token (Self.Items, I) = Token then
            return SC.Make_Found (SC.Expansion (Self.Items, I));
         end if;
      end loop;
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Minimal_Provider) return SC.Entries
   is (Self.Items);

   overriding
   procedure Add
     (Self      : in out Minimal_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      Old     : constant SC.Entries := Self.Items;
      Present : Boolean := False;
   begin
      Minimal_Add_Calls := Minimal_Add_Calls + 1;
      for I in 1 .. SC.Length (Old) loop
         Present := Present or else SC.Token (Old, I) = Token;
      end loop;
      if Present then
         Self.Items := SC.Empty_Entries;
         for I in 1 .. SC.Length (Old) loop
            if SC.Token (Old, I) /= Token then
               SC.Append (Self.Items, SC.Token (Old, I), SC.Expansion (Old, I));
            end if;
         end loop;
      end if;
      SC.Append (Self.Items, Token, Expansion);
      Result := SC.Make_Success;
   end Add;

   overriding
   procedure Remove (Self : in out Minimal_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type) is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("minimal: Remove not supported"));
   end Remove;

   function Fill_Load (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type is
      pragma Unreferenced (Path);
   begin
      Result := SC.Empty_Entries;
      Fill_Entries (Result);
      return SC.Make_Success;
   end Fill_Load;

   function First_Word (P : SC.Shortcut_Provider'Class; Token : String) return String is
      Look : constant SC.Lookup_Result := P.Lookup (Token);
   begin
      Assert (SC.Is_Found (Look), "The token " & Token & " is held");
      return SC.Element (SC.Tokens (Look), 1);
   end First_Word;

   --  True when V holds Word and nothing else.
   function Is_One_Word (V : SC.Token_Vector; Word : String) return Boolean
   is (SC.Length (V) = 1 and then SC.Element (V, 1) = Word);

   --  True when A and B hold the same pairs in the same order: each token and each word of each expansion.
   function Same_Entries (A, B : SC.Entries) return Boolean is
   begin
      if SC.Length (A) /= SC.Length (B) then
         return False;
      end if;
      for I in 1 .. SC.Length (A) loop
         if SC.Token (A, I) /= SC.Token (B, I)
           or else SC.Length (SC.Expansion (A, I)) /= SC.Length (SC.Expansion (B, I))
         then
            return False;
         end if;
         for J in 1 .. SC.Length (SC.Expansion (A, I)) loop
            if SC.Element (SC.Expansion (A, I), J) /= SC.Element (SC.Expansion (B, I), J) then
               return False;
            end if;
         end loop;
      end loop;
      return True;
   end Same_Entries;

   --  True when Lookup returns, for Token, the whole expansion Word: one token, Word itself.
   function Expands_To (P : SC.Shortcut_Provider'Class; Token : String; Word : String) return Boolean is
      Look : constant SC.Lookup_Result := P.Lookup (Token);
   begin
      return SC.Is_Found (Look) and then Is_One_Word (SC.Tokens (Look), Word);
   end Expands_To;

   --  A provider holding Max_Shortcut_Entries pairs (the last token is non-ASCII): replacing a held token is
   --  accepted and changes no count; a new token is refused by the Pre'Class of Add.
   procedure Check_Full_Provider (P : in out SC.Shortcut_Provider'Class; Label : String) is

      New_Token : constant String := "brand-new";
      Result    : SC.Result_Type;
      Refused   : Boolean := False;
   begin
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, Label & ": the provider is full");
      Assert (P.Shortcut_Count (Fill_Token (1)) = 1, Label & ": the first token is held");
      Assert (P.Shortcut_Count (Non_ASCII_Token) = 1, Label & ": the non-ASCII token is held");
      Assert (P.Shortcut_Count (New_Token) = 0, Label & ": the new token is not held");
      Assert (P.Shortcut_Count ("T1") = 0, Label & ": the token match is case-sensitive");

      P.Add (Fill_Token (1), One_Token_Expansion ("second"), Result);
      Assert (SC.Is_Success (Result), Label & ": replacing a held token at full is accepted");
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, Label & ": the count is unchanged by the replacement");
      Assert (P.Shortcut_Count (Fill_Token (1)) = 1, Label & ": the replaced token is held after the success");
      Assert (Expands_To (P, Fill_Token (1), "second"), Label & ": the whole new expansion is read back");

      P.Add (Non_ASCII_Token, One_Token_Expansion ("accent"), Result);
      Assert (SC.Is_Success (Result), Label & ": replacing the non-ASCII token at full is accepted");
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, Label & ": the count is unchanged by the second replacement");
      Assert (Expands_To (P, Non_ASCII_Token, "accent"), Label & ": the whole non-ASCII expansion is read back");

      --  The Pre'Class condition is false before the call and the count is unchanged after the refusal.
      Assert
        (not (P.Shortcut_Count (New_Token) = 1 or else P.Shortcut_Count < SC.Max_Shortcut_Entries),
         Label & ": the capacity condition is false before the refused call");
      begin
         P.Add (New_Token, One_Token_Expansion ("never"), Result);
      exception
         when Ada.Assertions.Assertion_Error =>
            Refused := True;
      end;
      Assert (Refused, Label & ": a new token at full must fail the precondition");
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, Label & ": the count is unchanged after the refusal");
      Assert (P.Shortcut_Count (New_Token) = 0, Label & ": the refused token is still absent");
   end Check_Full_Provider;

   procedure Test_Minimal_Provider_Entries_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.66, llr_20_shell.75, llr_20_shell.77, llr_20_shell.91, llr_20_shell.92
      pragma Unreferenced (T);
      P : Minimal_Provider;
   begin
      Assert (P.Shortcut_Count = 0, "An empty minimal provider holds no pair");
      Assert (P.Shortcut_Count ("t1") = 0, "An empty minimal provider holds no token");
      Fill_Entries (P.Items);
      Check_Full_Provider (P, "minimal");
   end Test_Minimal_Provider_Entries_Capacity;

   procedure Test_Static_Provider_Entries_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.66, llr_20_shell.75, llr_20_shell.76, llr_20_shell.77, llr_20_shell.91
      --@covers llr_20_shell.92
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Result : SC.Result_Type;
   begin
      for I in 1 .. SC.Max_Shortcut_Entries loop
         SC.Shortcut_Provider'Class (P).Add (Fill_Token (I), One_Token_Expansion ("first"), Result);
         Assert (SC.Is_Success (Result), "Adding a token below the bound succeeds");
         Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = I, "A success for a new token adds one pair");
         Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count (Fill_Token (I)) = 1, "The added token is held");
      end loop;
      Check_Full_Provider (P, "static");
   end Test_Static_Provider_Entries_Capacity;

   function Number (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   --  A root whose registry holds Count commands, the root included.
   function Filled_Root (Count : Positive) return Root.Root_Command_Access is
      R       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Parents : array (1 .. 8) of Cmd.Command_Id;
      Created : Natural := 0;
   begin
      for I in Parents'Range loop
         declare
            Extra : Cmd.Command := Cmd.Make_Command ("p" & Number (I), "");
         begin
            Root.Add_Subcommand (R, Extra, Parents (I));
         end;
      end loop;
      for Parent of Parents loop
         while Root.Command_Count (R) < Count and then Root.Subcommand_Count (R, Parent) < Cmd.Max_Subcommands loop
            declare
               Extra : Cmd.Command := Cmd.Make_Command ("d" & Number (Created), "");
               Id    : Cmd.Command_Id;
            begin
               Created := Created + 1;
               Root.Add_Subcommand (R, Parent, Extra, Id);
            end;
         end loop;
      end loop;
      return R;
   end Filled_Root;

   procedure Test_Register_Builtin_At_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.67, llr_20_shell.80, llr_20_shell.81, llr_20_shell.82, llr_20_shell.94
      --@covers llr_20_shell.95, llr_1_cmd.73
      pragma Unreferenced (T);
      Reserve : constant := Root.Builtin_Command_Reserve;

      Fits   : constant Root.Root_Command_Access :=
        Filled_Root (Cmd.Max_Commands - Reserve - Root.Shortcut_Tree_Command_Count);
      Full   : constant Root.Root_Command_Access :=
        Filled_Root (Cmd.Max_Commands - Reserve - Root.Shortcut_Tree_Command_Count + 1);
      P1     : aliased SC.Static_Shortcut_Provider := SC.Make ("app.one");
      P2     : aliased SC.Static_Shortcut_Provider := SC.Make ("app.two");
      Before : constant Natural := Root.Command_Count (Full);
      Argv   : Aclida.CLI.Native_Vectors.Vector;

      Commands_Before : constant Natural := Root.Command_Count (Fits);
      Handlers_Before : constant Natural := Root.Handler_Count (Fits);
      Reserve_Before  : constant Natural := Root.Remaining_Builtin_Reserve (Fits);
   begin
      --  The tree fits besides the places reserved for Run.
      Root.Register_Builtin_Shortcut_Command (Fits, P1'Unchecked_Access);
      Assert
        (Root.Command_Count (Fits) = Commands_Before + Root.Shortcut_Tree_Command_Count,
         "The tree took its four commands of the registry");
      Assert (Root.Command_Count (Fits) = Cmd.Max_Commands - Reserve, "The registry stops Reserve short of full");
      Assert
        (Root.Handler_Count (Fits) = Handlers_Before + Root.Shortcut_Tree_Handler_Count,
         "The tree took its three handlers");
      Assert (Root.Remaining_Builtin_Reserve (Fits) = Reserve_Before, "The tree did not touch the reserve of Run");
      Assert (Root.Remaining_Builtin_Reserve (Fits) = Reserve, "Run has installed none of its built-ins yet");
      Assert (Root.Has_Shortcut_Command_Capacity (Fits), "A root holding the tree has the capacity to register again");
      Assert (Root.Has_Shortcut_Command_Capacity (Fits.all), "The object form agrees on a root holding the tree");
      Root.Register_Builtin_Shortcut_Command (Fits, P2'Unchecked_Access);
      Assert (Root.Command_Count (Fits) = Cmd.Max_Commands - Reserve, "A second call only replaces the provider");

      Aclida.CLI.Native_Vectors.Append (Argv, "--help");
      Assert (Root.Run (Fits, Argv) = Root.Exit_Success, "Run --help exits successfully after the tree");
      Assert (Root.Command_Count (Fits) = Cmd.Max_Commands, "Run took the Reserve places of the registry");
      Assert (Root.Remaining_Builtin_Reserve (Fits) = 0, "The reserve is consumed");

      --  One command more and the tree does not fit.
      Assert (not Root.Has_Shortcut_Command_Capacity (Full), "The tree does not fit one command later");
      Assert (not Root.Has_Shortcut_Command_Capacity (Full.all), "The object form agrees one command later");
      begin
         Root.Register_Builtin_Shortcut_Command (Full, P1'Unchecked_Access);
         Assert (False, "Register_Builtin_Shortcut_Command past the bound must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Command_Count (Full) = Before, "A refused registration changes nothing");
      begin
         Root.Register_Builtin_Shortcut_Command (Full.all, P1'Unchecked_Access);
         Assert (False, "The in-out form past the bound must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Root.Command_Count (Full) = Before, "A refused registration in the in-out form changes nothing");
   end Test_Register_Builtin_At_Capacity;

   procedure Test_Capacity_Query_Needs_Live_Root (T : in out Shortcuts_Test) is
      --@covers none: Pre Is_Live of the capacity query and of the registration (K3 review S6 F1, O-14), in no LLR
      --  The declared and the destroyed root hold no registry: the queries refuse them by their precondition.
      pragma Unreferenced (T);
      App      : Root.Root_Command;
      Main     : Root.Command_Handle;
      Provider : aliased SC.Static_Shortcut_Provider := SC.Make ("app.live");

      --  True when the query on App violates its precondition.
      function Query_Rejected return Boolean is
         Ignored : Boolean;
      begin
         Ignored := Root.Has_Shortcut_Command_Capacity (App);
         return False;
      exception
         when Ada.Assertions.Assertion_Error =>
            return True;
      end Query_Rejected;

      --  True when the registration on App violates its precondition.
      function Register_Rejected return Boolean is
      begin
         Root.Register_Builtin_Shortcut_Command (App, Provider'Unchecked_Access);
         return False;
      exception
         when Ada.Assertions.Assertion_Error =>
            return True;
      end Register_Rejected;
   begin
      Assert (Query_Rejected, "The query on a declared root violates its precondition");
      Assert (Register_Rejected, "The registration on a declared root violates its precondition");

      Root.Initialize (App, "app", Main);
      Assert (Root.Owns (App, Main), "Initialize made the root live");
      Assert (not Query_Rejected, "The query on a live root is accepted");
      Assert (Root.Has_Shortcut_Command_Capacity (App), "A fresh live root has the capacity");
      Assert (not Register_Rejected, "The registration on a live root is accepted");
      Assert (Root.Has_Shortcut_Command_Capacity (App), "A root holding the tree keeps the capacity");

      Root.Destroy (App);
      Assert (Query_Rejected, "The query on a destroyed root violates its precondition");
      Assert (Register_Rejected, "The registration on a destroyed root violates its precondition");
   end Test_Capacity_Query_Needs_Live_Root;

   procedure Test_Shortcut_Capacity_Per_Counter (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.80
      --  The handlers cannot be the only counter to miss a place: every handler belongs to a command, and
      --  Max_Handlers equals Max_Commands, so the registry misses its place first.
      pragma Unreferenced (T);
      Reserve : constant := Root.Builtin_Command_Reserve;

      function Root_With_Children (Count : Natural) return Root.Root_Command_Access is
         R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      begin
         for I in 1 .. Count loop
            declare
               Extra : Cmd.Command := Cmd.Make_Command ("c" & Number (I), "");
            begin
               Root.Add_Subcommand (R, Extra);
            end;
         end loop;
         return R;
      end Root_With_Children;

      Children_Fit  : constant Root.Root_Command_Access :=
        Root_With_Children (Cmd.Max_Subcommands - Root.Shortcut_Tree_Root_Children - Reserve);
      Children_Miss : constant Root.Root_Command_Access :=
        Root_With_Children (Cmd.Max_Subcommands - Root.Shortcut_Tree_Root_Children - Reserve + 1);
      Commands_Fit  : constant Root.Root_Command_Access :=
        Filled_Root (Cmd.Max_Commands - Reserve - Root.Shortcut_Tree_Command_Count);
      Commands_Miss : constant Root.Root_Command_Access :=
        Filled_Root (Cmd.Max_Commands - Reserve - Root.Shortcut_Tree_Command_Count + 1);
   begin
      --  Direct children: the commands and the handlers are far below their limits.
      Assert
        (Root.Command_Count (Children_Fit) + Root.Shortcut_Tree_Command_Count + Reserve <= Cmd.Max_Commands
         and then Root.Handler_Count (Children_Fit) + Root.Shortcut_Tree_Handler_Count + Reserve
                  <= Aclida.CLI.Execution.Max_Handlers,
         "The other counters of the children case are below their limits");
      Assert
        (Root.Subcommand_Count (Children_Fit) + Root.Shortcut_Tree_Root_Children + Reserve = Cmd.Max_Subcommands,
         "The children fit exactly");
      Assert (Root.Has_Shortcut_Command_Capacity (Children_Fit), "The tree fits when the children fit exactly");
      Assert (Root.Has_Shortcut_Command_Capacity (Children_Fit.all), "The object form: the children fit exactly");
      Assert
        (Root.Subcommand_Count (Children_Miss) + Root.Shortcut_Tree_Root_Children + Reserve = Cmd.Max_Subcommands + 1,
         "The children miss one place");
      Assert
        (not Root.Has_Shortcut_Command_Capacity (Children_Miss),
         "The tree does not fit when the children miss a place");
      Assert
        (not Root.Has_Shortcut_Command_Capacity (Children_Miss.all),
         "The object form: the tree does not fit when the children miss a place");

      --  Commands: the direct children and the handlers are below their limits.
      Assert
        (Root.Subcommand_Count (Commands_Fit) + Root.Shortcut_Tree_Root_Children + Reserve <= Cmd.Max_Subcommands
         and then Root.Handler_Count (Commands_Fit) + Root.Shortcut_Tree_Handler_Count + Reserve
                  <= Aclida.CLI.Execution.Max_Handlers
         and then Root.Subcommand_Count (Commands_Miss) + Root.Shortcut_Tree_Root_Children + Reserve
                  <= Cmd.Max_Subcommands,
         "The other counters of the commands case are below their limits");
      Assert
        (Root.Command_Count (Commands_Fit) + Root.Shortcut_Tree_Command_Count + Reserve = Cmd.Max_Commands,
         "The commands fit exactly");
      Assert (Root.Has_Shortcut_Command_Capacity (Commands_Fit), "The tree fits when the commands fit exactly");
      Assert (Root.Has_Shortcut_Command_Capacity (Commands_Fit.all), "The object form: the commands fit exactly");
      Assert
        (Root.Command_Count (Commands_Miss) + Root.Shortcut_Tree_Command_Count + Reserve = Cmd.Max_Commands + 1,
         "The commands miss one place");
      Assert
        (not Root.Has_Shortcut_Command_Capacity (Commands_Miss),
         "The tree does not fit when the commands miss a place");
      Assert
        (not Root.Has_Shortcut_Command_Capacity (Commands_Miss.all),
         "The object form: the tree does not fit when the commands miss a place");
   end Test_Shortcut_Capacity_Per_Counter;

   function Dup_Load_With_Other (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type is
      pragma Unreferenced (Path);
   begin
      Result := SC.Empty_Entries;
      SC.Append (Result, "dup", One_Token_Expansion ("older"));
      SC.Append (Result, "keep", One_Token_Expansion ("kept"));
      SC.Append (Result, "dup", One_Token_Expansion ("newer"));
      return SC.Make_Success;
   end Dup_Load_With_Other;

   procedure Test_File_Remove_Drops_Loaded_Duplicates (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.69, llr_20_shell.71, llr_20_shell.83, llr_20_shell.86
      pragma Unreferenced (T);
      P        : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Dup_Load_With_Other'Access, Save => Test_Save'Access);
      Result   : SC.Result_Type;
      Before   : Natural;
      Loaded   : SC.Entries;
      Restored : SC.Entries;
   begin
      --  Load supplied "dup" twice: the first entry is kept, the later one is dropped.
      Loaded := SC.Shortcut_Provider'Class (P).List;
      Assert (SC.Length (Loaded) = 2, "The cache holds the duplicated token once, and the other entry");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count ("dup") = 1, "The duplicated token is held once");
      Assert (First_Word (P, "dup") = "older", "The first loaded entry of the token wins");

      Save_Should_Fail := True;
      SC.Shortcut_Provider'Class (P).Remove ("dup", Result);
      Save_Should_Fail := False;
      Assert (SC.Is_Failure (Result), "A Save failure is propagated by Remove");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = Save_Failure_Message,
         "Remove returns the failure that Save reported");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = 2, "The entry and the other one are restored");
      Restored := SC.Shortcut_Provider'Class (P).List;
      Assert (SC.Length (Restored) = 2, "The whole list is held after the rollback");
      Assert
        (SC.Token (Restored, 1) = "dup"
         and then SC.Token (Restored, 2) = "keep"
         and then SC.Element (SC.Expansion (Restored, 1), 1) = "older"
         and then SC.Element (SC.Expansion (Restored, 2), 1) = "kept",
         "The restored list is the cached one, in order");

      Before := Save_Call_Count;
      SC.Shortcut_Provider'Class (P).Remove ("dup", Result);
      Assert (SC.Is_Success (Result), "Remove of a token that Load supplied twice succeeds");
      Assert (Save_Call_Count = Before + 1, "Remove saves once");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count ("dup") = 0, "The token is gone");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = 1, "Only the other entry is left");
      Assert (First_Word (P, "keep") = "kept", "The other entry is untouched");
      SC.Shortcut_Provider'Class (P).Remove ("dup", Result);
      Assert (SC.Is_Failure (Result), "A second Remove finds the token unknown");
   end Test_File_Remove_Drops_Loaded_Duplicates;

   procedure Test_File_Provider_Entries_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.66, llr_20_shell.75, llr_20_shell.76, llr_20_shell.77, llr_20_shell.91
      --@covers llr_20_shell.92
      pragma Unreferenced (T);
      Before : Natural;
      P      : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Fill_Load'Access, Save => Test_Save'Access);
   begin
      Save_Should_Fail := False;
      Before := Save_Call_Count;
      Check_Full_Provider (P, "file");
      --  Two replacements saved, the refusal saved nothing.
      Assert (Save_Call_Count = Before + 2, "Only the two accepted replacements reach Save");
   end Test_File_Provider_Entries_Capacity;

   procedure Test_File_Add_Rollback_At_Full (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.69, llr_20_shell.75, llr_20_shell.86
      pragma Unreferenced (T);
      P      : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Fill_Load'Access, Save => Test_Save'Access);
      Result : SC.Result_Type;
      Held   : SC.Entries;
   begin
      Held := SC.Shortcut_Provider'Class (P).List;
      Assert (SC.Length (Held) = SC.Max_Shortcut_Entries, "The provider holds Max_Shortcut_Entries pairs");
      Save_Should_Fail := True;
      SC.Shortcut_Provider'Class (P).Add (Fill_Token (1), One_Token_Expansion ("second"), Result);
      Save_Should_Fail := False;
      Assert (SC.Is_Failure (Result), "A Save failure at full is propagated");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = Save_Failure_Message, "Add returns the failure that Save reported");
      Assert
        (SC.Shortcut_Provider'Class (P).Shortcut_Count = SC.Max_Shortcut_Entries,
         "A failure leaves the total count at its prior value");
      Assert (First_Word (P, Fill_Token (1)) = "first", "The replaced expansion is restored");
      Assert
        (Same_Entries (SC.Shortcut_Provider'Class (P).List, Held),
         "Every pair held before the call is restored, in its order, expansions included");
   end Test_File_Add_Rollback_At_Full;

   function Duplicate_Load (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type is
      pragma Unreferenced (Path);
   begin
      Result := SC.Empty_Entries;
      SC.Append (Result, "dup", One_Token_Expansion ("older"));
      SC.Append (Result, "dup", One_Token_Expansion ("newer"));
      return SC.Make_Success;
   end Duplicate_Load;

   procedure Test_File_Add_Wins_Over_Loaded_Duplicates (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.68, llr_20_shell.71, llr_20_shell.75, llr_20_shell.83, llr_20_shell.85
      --@covers llr_20_shell.91
      pragma Unreferenced (T);
      P      : SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Duplicate_Load'Access, Save => Test_Save'Access);
      Result : SC.Result_Type;
   begin
      Save_Should_Fail := False;
      Assert
        (SC.Shortcut_Provider'Class (P).Shortcut_Count = 1, "Load supplied the token twice, the cache holds it once");
      Assert (First_Word (P, "dup") = "older", "The first loaded entry of a token wins");
      SC.Shortcut_Provider'Class (P).Add ("dup", One_Token_Expansion ("added"), Result);
      Assert (SC.Is_Success (Result), "Add of a held token succeeds");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = 1, "One entry replaced by one: the count is unchanged");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count ("dup") = 1, "The token is held once after the success");
      Assert (Expands_To (P, "dup", "added"), "The whole expansion given is the one Lookup returns");
      SC.Shortcut_Provider'Class (P).Remove ("dup", Result);
      Assert (SC.Is_Success (Result), "Remove deletes the single entry");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count ("dup") = 0, "The token is gone");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = 0, "No entry is left");
   end Test_File_Add_Wins_Over_Loaded_Duplicates;

   --  Load at the raw bound: Max_Shortcut_Entries entries, the second half repeats the tokens of the first
   --  half with another expansion.
   function Raw_Bound_Load (Path : Aclida.UTF_8.UTF_8_String; Result : out SC.Entries) return SC.Result_Type is
      pragma Unreferenced (Path);
      Half : constant := SC.Max_Shortcut_Entries / 2;
   begin
      Result := SC.Empty_Entries;
      for I in 1 .. Half loop
         SC.Append (Result, Fill_Token (I), One_Token_Expansion ("first"));
      end loop;
      for I in 1 .. Half loop
         SC.Append (Result, Fill_Token (I), One_Token_Expansion ("second"));
      end loop;
      return SC.Make_Success;
   end Raw_Bound_Load;

   procedure Test_File_Load_At_Raw_Bound_Drops_Duplicates (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.71
      pragma Unreferenced (T);
      Half : constant := SC.Max_Shortcut_Entries / 2;
      P    : constant SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Raw_Bound_Load'Access, Save => Test_Save'Access);
   begin
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count = Half, "Each of the tokens is held once");
      Assert (First_Word (P, Fill_Token (1)) = "first", "The first entry of the first token wins");
      Assert (First_Word (P, Fill_Token (Half)) = "first", "The first entry of the last token wins");
      Assert (SC.Shortcut_Provider'Class (P).Shortcut_Count (Fill_Token (Half)) = 1, "The last token is held once");
   end Test_File_Load_At_Raw_Bound_Drops_Duplicates;

   procedure Test_Entries_Append_Capacity (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.78, llr_20_shell.79, llr_20_shell.93
      pragma Unreferenced (T);
      E       : SC.Entries := SC.Empty_Entries;
      Refused : Boolean := False;
   begin
      for I in 1 .. SC.Max_Shortcut_Entries - 1 loop
         SC.Append (E, Fill_Token (I), One_Token_Expansion ("first"));
         Assert (SC.Length (E) = I, "Each append adds exactly one pair");
      end loop;
      SC.Append (E, Non_ASCII_Token, One_Token_Expansion ("last"));
      Assert (SC.Length (E) = SC.Max_Shortcut_Entries, "The collection is full after the last allowed append");
      Assert (SC.Token (E, SC.Max_Shortcut_Entries) = Non_ASCII_Token, "The non-ASCII token is stored byte for byte");
      Assert (Is_One_Word (SC.Expansion (E, SC.Max_Shortcut_Entries), "last"), "The whole expansion given is stored");
      begin
         SC.Append (E, "one too many", One_Token_Expansion ("first"));
      exception
         when Ada.Assertions.Assertion_Error =>
            Refused := True;
      end;
      Assert (Refused, "An append past Max_Shortcut_Entries must fail the precondition");
      Assert (SC.Length (E) = SC.Max_Shortcut_Entries, "The length is unchanged after refusal");
      for I in 1 .. SC.Max_Shortcut_Entries - 1 loop
         Assert
           (SC.Token (E, I) = Fill_Token (I) and then Is_One_Word (SC.Expansion (E, I), "first"),
            "Every earlier pair is unchanged after refusal, in its place");
      end loop;
      Assert
        (SC.Token (E, SC.Max_Shortcut_Entries) = Non_ASCII_Token
         and then Is_One_Word (SC.Expansion (E, SC.Max_Shortcut_Entries), "last"),
         "The last pair is unchanged after refusal");
   end Test_Entries_Append_Capacity;

   --  Runs the line and returns what it wrote on stdout and on stderr.
   procedure Run_Capture
     (App      : Root.Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Out_Text : out Text_Holders.Holder;
      Err_Text : out Text_Holders.Holder;
      Code     : out Root.Exit_Code)
   is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   begin
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Out_Text.Replace_Element (Term.Captured (Out_Sink));
      Err_Text.Replace_Element (Term.Captured (Err_Sink));
   end Run_Capture;

   procedure Test_Builtin_Add_At_Full_Provider (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.70, llr_20_shell.84, llr_20_shell.75, llr_20_shell.87, llr_20_shell.88
      --@covers llr_20_shell.89, llr_20_shell.96
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Fill_Entries (P.Items);
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, "The provider is full before the run");
      Assert (P.Shortcut_Count ("brand-new") = 0, "The new token is absent before the run");

      Minimal_Add_Calls := 0;
      Run_Capture (R, Line ("shortcut", "add", "brand-new", "word"), Out_Text, Err_Text, Code);
      Assert (Code = 1, "A new token at a full provider exits 1");
      Assert (Out_Text.Element'Length = 0, "The refusal writes nothing on stdout");
      Assert
        (Ada.Strings.Fixed.Index (Err_Text.Element, "cannot add the shortcut 'brand-new'") > 0,
         "The diagnostic names the shortcut");
      Assert
        (Ada.Strings.Fixed.Index (Err_Text.Element, "the shortcut provider is full") > 0,
         "The note says the provider is full");
      Assert (Minimal_Add_Calls = 0, "The refusal does not call Add");
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, "The count is unchanged after the refusal");
      Assert (P.Shortcut_Count ("brand-new") = 0, "The refused token is still absent");

      Minimal_Add_Calls := 0;
      Run_Capture (R, Line ("shortcut", "add", Fill_Token (1), "replaced"), Out_Text, Err_Text, Code);
      Assert (Code = Root.Exit_Success, "Replacing a held token at a full provider exits 0");
      Assert (Err_Text.Element'Length = 0, "The replacement writes nothing on stderr");
      Assert (Minimal_Add_Calls = 1, "The replacement calls Add once");
      Assert (P.Shortcut_Count = SC.Max_Shortcut_Entries, "The count is unchanged after the replacement");
      Assert (P.Shortcut_Count (Fill_Token (1)) = 1, "Add received the held token");
      Assert (Expands_To (P, Fill_Token (1), "replaced"), "Add received the whole expansion given");
   end Test_Builtin_Add_At_Full_Provider;

   --  The words of the expansion of Token held by P; an empty vector when P does not hold Token.
   function Expansion_Words (P : SC.Shortcut_Provider'Class; Token : String) return SC.Token_Vector is
      Look : constant SC.Lookup_Result := P.Lookup (Token);
   begin
      if SC.Is_Found (Look) then
         return SC.Tokens (Look);
      end if;
      return SC.Empty_Tokens;
   end Expansion_Words;

   procedure Test_Builtin_Add_Ordinary_Expansion (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22, llr_20_shell.97
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Argv     : Aclida.CLI.Native_Vectors.Vector := Line ("shortcut", "add", "ci", "commit");
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Aclida.CLI.Native_Vectors.Append (Argv, "hello");
      Run_Capture (R, Argv, Out_Text, Err_Text, Code);
      Assert (Code = Root.Exit_Success, "shortcut add with an ordinary expansion exits 0");
      Assert (Err_Text.Element'Length = 0, "shortcut add with an ordinary expansion writes nothing on stderr");
      declare
         Words : constant SC.Token_Vector := Expansion_Words (P, "ci");
      begin
         Assert (SC.Length (Words) = 2, "the expansion has exactly two words");
         if SC.Length (Words) = 2 then
            Assert (SC.Element (Words, 1) = "commit", "word 1 of the expansion is commit");
            Assert (SC.Element (Words, 2) = "hello", "word 2 of the expansion is hello");
         end if;
      end;
   end Test_Builtin_Add_Ordinary_Expansion;

   --  KI-050: after the token, "--" ends the options, so "--amend" and "-x" are expansion words, not options
   --  of shortcut add, and "--" itself is not part of the expansion.
   procedure Test_Builtin_Add_Expansion_After_Separator (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22, llr_20_shell.97
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Argv     : Aclida.CLI.Native_Vectors.Vector := Line ("shortcut", "add", "ci", "--");
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Aclida.CLI.Native_Vectors.Append (Argv, "commit");
      Aclida.CLI.Native_Vectors.Append (Argv, "--amend");
      Aclida.CLI.Native_Vectors.Append (Argv, "-x");
      Run_Capture (R, Argv, Out_Text, Err_Text, Code);
      Assert (Code = Root.Exit_Success, "shortcut add ci -- ... exits 0");
      Assert (Err_Text.Element'Length = 0, "shortcut add ci -- ... writes nothing on stderr");
      declare
         Words : constant SC.Token_Vector := Expansion_Words (P, "ci");
      begin
         Assert (SC.Length (Words) = 3, "the expansion has exactly three words, the separator not among them");
         if SC.Length (Words) = 3 then
            Assert (SC.Element (Words, 1) = "commit", "word 1 of the expansion is commit");
            Assert (SC.Element (Words, 2) = "--amend", "word 2 is --amend, kept as a word");
            Assert (SC.Element (Words, 3) = "-x", "word 3 is -x, kept as a word");
         end if;
      end;
   end Test_Builtin_Add_Expansion_After_Separator;

   --  The usage example of shortcut add, in the help rendered by its --help flag and by the help built-in.
   procedure Check_Add_Example_In_Help (Argv : Aclida.CLI.Native_Vectors.Vector; Label : String) is
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Run_Capture (R, Argv, Out_Text, Err_Text, Code);
      Assert (Code = Root.Exit_Success, Label & ": the help exits 0");
      Assert
        (Ada.Strings.Fixed.Index (Out_Text.Element, "app shortcut add ci -- commit --amend -x") > 0,
         Label & ": the example is rendered with the program's name: [" & Out_Text.Element & "]");
      Assert
        (Ada.Strings.Fixed.Index (Out_Text.Element, "the words that start with '-'") > 0,
         Label & ": the example says what -- does: [" & Out_Text.Element & "]");
   end Check_Add_Example_In_Help;

   procedure Test_Builtin_Add_Help_Flag_Shows_Example (T : in out Shortcuts_Test) is
      --@covers llr_12_help.18
      pragma Unreferenced (T);
   begin
      Check_Add_Example_In_Help (Line ("shortcut", "add", "--help"), "shortcut add --help");
   end Test_Builtin_Add_Help_Flag_Shows_Example;

   procedure Test_Builtin_Help_Builtin_Shows_Example (T : in out Shortcuts_Test) is
      --@covers llr_12_help.18
      pragma Unreferenced (T);
   begin
      Check_Add_Example_In_Help (Line ("help", "shortcut", "add"), "help shortcut add");
   end Test_Builtin_Help_Builtin_Shows_Example;

   --  KI-050: a separator before the token leaves no expansion; the diagnostic names the form of section 8.3.
   procedure Test_Builtin_Add_Separator_Before_Token_Is_Usage_Error (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Argv     : constant Aclida.CLI.Native_Vectors.Vector := Line ("shortcut", "add", "--", "ci");
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Run_Capture (R, Argv, Out_Text, Err_Text, Code);
      Assert (Code /= Root.Exit_Success, "shortcut add -- ci without an expansion fails");
      Assert (P.Shortcut_Count ("ci") = 0, "no shortcut is added by the malformed line");
      Assert
        (Ada.Strings.Fixed.Index (Err_Text.Element, "a token and an expansion are required") > 0,
         "the diagnostic says that an expansion is required: [" & Err_Text.Element & "]");
      Assert
        (Ada.Strings.Fixed.Index (Err_Text.Element, "use the form 'shortcut add <token> [--] <expansion...>'") > 0,
         "the diagnostic gives the form with the separator: [" & Err_Text.Element & "]");
   end Test_Builtin_Add_Separator_Before_Token_Is_Usage_Error;

   --  KI-050: without "--", an option-like word after the token is read as an option of shortcut add. An unknown
   --  one ("--amend") is refused and adds nothing; a recognised one ("--help") shows the help and adds nothing.
   procedure Test_Builtin_Add_Unknown_Option_Without_Separator_Fails (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Run_Capture (R, Line ("shortcut", "add", "ci", "--amend"), Out_Text, Err_Text, Code);
      Assert (Code /= Root.Exit_Success, "an unknown option after the token is refused");
      Assert
        (Ada.Strings.Fixed.Index (Err_Text.Element, "error: unknown option '--amend'" & ASCII.LF) > 0,
         "the refused option is named on stderr: [" & Err_Text.Element & "]");
      Assert (P.Shortcut_Count ("ci") = 0, "the refused line adds no shortcut");
   end Test_Builtin_Add_Unknown_Option_Without_Separator_Fails;

   procedure Test_Builtin_Add_Known_Option_Without_Separator_Shows_Help (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P        : aliased Minimal_Provider;
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P'Unchecked_Access);
      Run_Capture (R, Line ("shortcut", "add", "ci", "--help"), Out_Text, Err_Text, Code);
      Assert (Code = Root.Exit_Success, "a recognised option after the token shows the help and exits 0");
      Assert
        (Ada.Strings.Fixed.Index (Out_Text.Element, "app shortcut add ci -- commit --amend -x") > 0,
         "the help of shortcut add is written on stdout: [" & Out_Text.Element & "]");
      Assert (P.Shortcut_Count ("ci") = 0, "the help adds no shortcut");
   end Test_Builtin_Add_Known_Option_Without_Separator_Shows_Help;

   procedure Test_Builtin_Provider_Retargeted_After_Run (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P1   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.first");
      P2   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.second");
      Code : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, P1'Unchecked_Access);
      declare
         Ran : constant String := Run_Out (R, Line ("shortcut", "list"), Code);
         pragma Unreferenced (Ran);
      begin
         Assert (Code = Root.Exit_Success, "shortcut list runs before the second registration");
      end;
      Root.Register_Builtin_Shortcut_Command (R, P2'Unchecked_Access);
      declare
         Added : constant String := Run_Out (R, Line ("shortcut", "add", "t8", "eight"), Code);
         pragma Unreferenced (Added);
      begin
         Assert (Code = Root.Exit_Success, "shortcut add runs after the second registration");
      end;
      Assert (Has_Token (P2, "t8"), "a provider registered after a Run receives add");
      Assert (not Has_Token (P1, "t8"), "the earlier provider is no longer the add target");
   end Test_Builtin_Provider_Retargeted_After_Run;

   procedure Test_Builtin_List_Enumerates_All_Providers (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      P1   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.first");
      P2   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.second");
      Exp  : SC.Token_Vector := SC.Empty_Tokens;
      Res  : SC.Result_Type := SC.Make_Success;
      Code : Root.Exit_Code;
   begin
      SC.Append (Exp, "one");
      SC.Add (P1, "t1", Exp, Res);
      Exp := SC.Empty_Tokens;
      SC.Append (Exp, "two");
      SC.Add (P2, "t2", Exp, Res);
      Root.Enable_Shortcuts (R);
      declare
         Reg_First  : SC.Result_Type;
         Reg_Second : SC.Result_Type;
      begin
         Register_Shortcut (R, P1'Unchecked_Access, Reg_First);
         Register_Shortcut (R, P2'Unchecked_Access, Reg_Second);
         Assert (SC.Is_Success (Reg_First) and then SC.Is_Success (Reg_Second), "both providers registered");
      end;
      Root.Register_Builtin_Shortcut_Command (R, P1'Unchecked_Access);
      Root.Register_Builtin_Shortcut_Command (R, P2'Unchecked_Access);
      declare
         Listed : constant String := Run_Out (R, Line ("shortcut", "list"), Code);
      begin
         Assert (Code = Root.Exit_Success, "shortcut list exits 0");
         Assert (Count_Occurrences (Listed, "t1") >= 1, "list shows the first provider's token");
         Assert (Count_Occurrences (Listed, "t2") >= 1, "list shows the last provider's token");
      end;
   end Test_Builtin_List_Enumerates_All_Providers;

   procedure Test_Builtin_Two_Roots_Alternate (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.22
      pragma Unreferenced (T);
      R1   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      R2   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "tool", Description => "");
      P1   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.first");
      P2   : aliased SC.Static_Shortcut_Provider := SC.Make ("tool.second");
      Code : Root.Exit_Code;
   begin
      Root.Enable_Shortcuts (R1);
      Root.Enable_Shortcuts (R2);
      Root.Register_Builtin_Shortcut_Command (R1, P1'Unchecked_Access);
      Root.Register_Builtin_Shortcut_Command (R2, P2'Unchecked_Access);

      declare
         Ran : constant String := Run_Out (R1, Line ("shortcut", "add", "a", "alpha"), Code);
         pragma Unreferenced (Ran);
      begin
         Assert (Code = Root.Exit_Success, "first root adds");
      end;
      Assert (Has_Token (P1, "a"), "root one's add reaches root one's provider");
      Assert (not Has_Token (P2, "a"), "root one's add does not reach root two's provider");

      declare
         Ran : constant String := Run_Out (R2, Line ("shortcut", "add", "b", "beta"), Code);
         pragma Unreferenced (Ran);
      begin
         Assert (Code = Root.Exit_Success, "second root adds");
      end;
      Assert (Has_Token (P2, "b"), "root two's add reaches root two's provider");
      Assert (not Has_Token (P1, "b"), "root two's add does not reach root one's provider");

      declare
         Ran : constant String := Run_Out (R1, Line ("shortcut", "add", "c", "gamma"), Code);
         pragma Unreferenced (Ran);
      begin
         Assert (Code = Root.Exit_Success, "first root adds again");
      end;
      Assert (Has_Token (P1, "c"), "root one still targets its own provider after root two ran");
      Assert (not Has_Token (P2, "c"), "root two's provider is not retargeted by root one");
   end Test_Builtin_Two_Roots_Alternate;

   --  Static.Add duplicate replacement (polish)

   procedure Test_Static_Add_Replaces_Duplicate (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.20
      pragma Unreferenced (T);
      P    : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp1 : SC.Token_Vector := SC.Empty_Tokens;
      Exp2 : SC.Token_Vector := SC.Empty_Tokens;
      R    : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp1, "first");
      SC.Append (Exp2, "second");
      SC.Add (P, "tok", Exp1, R);
      Assert (SC.Is_Success (R), "first Add succeeds");
      SC.Add (P, "tok", Exp2, R);
      Assert (SC.Is_Success (R), "second Add succeeds");
      Assert
        (SC.Length (SC.Shortcut_Provider'Class (P).List) = 1,
         "duplicate policy: same-token second Add replaces, not appends");
      declare
         Look : constant SC.Lookup_Result := SC.Shortcut_Provider'Class (P).Lookup ("tok");
      begin
         Assert (SC.Is_Found (Look), "token still resolvable after replace");
         Assert (SC.Element (SC.Tokens (Look), 1) = "second", "duplicate policy: later Expansion wins");
      end;
   end Test_Static_Add_Replaces_Duplicate;

   ---------------------------------------------------------------------------
   --  Root_Command.Add_Shortcut (llr_20_shell.97): the checks run before any
   --  mutation and before any save; a refused Add leaves the provider as it was.
   ---------------------------------------------------------------------------

   --  A provider whose Add raises: Add_Shortcut reports the raise as a failure
   --  Result (the error-as-value boundary), and nothing escapes.
   type Raising_Add_Provider is new SC.Shortcut_Provider with null record;

   overriding
   function Name (Self : Raising_Add_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Raising_Add_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Raising_Add_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Raising_Add_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Raising_Add_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Raising_Add_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "raiser";
   end Name;

   overriding
   function Lookup (Self : Raising_Add_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
   begin
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Raising_Add_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Raising_Add_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion, Result);
   begin
      raise Program_Error with "add refused by provider";
   end Add;

   overriding
   procedure Remove (Self : in out Raising_Add_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("raiser: Remove not supported"));
   end Remove;

   --  A provider whose Name raises: the target's name is read before any check,
   --  so Add_Shortcut refuses with the raise and Add is not reached.
   type Raising_Name_Provider is new SC.Shortcut_Provider with null record;

   overriding
   function Name (Self : Raising_Name_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Raising_Name_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Raising_Name_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Raising_Name_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Raising_Name_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   procedure Refuse_Name (Text : Aclida.UTF_8.UTF_8_String) is
      pragma Unreferenced (Text);
   begin
      raise Program_Error with "name refused by provider";
   end Refuse_Name;

   overriding
   function Name (Self : Raising_Name_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      Refuse_Name ("raiser");
      return "raiser";
   end Name;

   overriding
   function Lookup (Self : Raising_Name_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
   begin
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Raising_Name_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Raising_Name_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion, Result);
   begin
      raise Program_Error with "add must not be reached";
   end Add;

   overriding
   procedure Remove
     (Self : in out Raising_Name_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("raiser: Remove not supported"));
   end Remove;

   --  Asserts that Add_Shortcut refuses Token with exactly Expected, and that
   --  Provider keeps the same number of entries.
   procedure Assert_Add_Refused
     (R        : Root.Root_Command_Access;
      Provider : SC.Shortcut_Provider_Access;
      Token    : Aclida.UTF_8.UTF_8_String;
      Expected : Aclida.UTF_8.UTF_8_String)
   is
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := SC.Length (Provider.all.List);
   begin
      SC.Append (Exp, "expansion");
      Root.Add_Shortcut (R, Provider, Token, Exp, Result);
      Assert (SC.Is_Failure (Result), "Add_Shortcut must refuse the token");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = Expected, "the refusal must carry the exact section 8.3 message");
      Assert (SC.Length (Provider.all.List) = Before, "a refused Add must leave the provider unchanged");
   end Assert_Add_Refused;

   procedure Test_Add_Refuses_Subcommand_Name (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Seed   : SC.Token_Vector := SC.Empty_Tokens;
      Add_R  : SC.Result_Type := SC.Make_Success;
   begin
      Root.Add_Subcommand (R, Remote);
      SC.Append (Seed, "commit");
      SC.Add (Prov, "ci", Seed, Add_R);
      Assert (SC.Is_Success (Add_R), "seed add must succeed");
      Assert_Add_Refused
        (R,
         Prov'Unchecked_Access,
         "remote",
         "shortcut 'remote' shadows existing subcommand 'remote' (provider 'app.static')");
   end Test_Add_Refuses_Subcommand_Name;

   procedure Test_Add_Refuses_Alias_Names_Owner (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97, llr_20_shell.23
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
   begin
      Cmd.Add_Alias (Remote, "r");
      Root.Add_Subcommand (R, Remote);
      Assert_Add_Refused
        (R, Prov'Unchecked_Access, "r", "shortcut 'r' shadows existing subcommand 'remote' (provider 'app.static')");
   end Test_Add_Refuses_Alias_Names_Owner;

   procedure Test_Add_Refuses_Hidden_Subcommand (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Secret : Cmd.Command := Cmd.Make_Command ("secret", "Hidden command");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
   begin
      Cmd.Set_Hidden (Secret, True);
      Root.Add_Subcommand (R, Secret);
      Assert_Add_Refused
        (R,
         Prov'Unchecked_Access,
         "secret",
         "shortcut 'secret' shadows existing subcommand 'secret' (provider 'app.static')");
   end Test_Add_Refuses_Hidden_Subcommand;

   procedure Test_Add_Refuses_Installed_Builtin (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
   begin
      Root.Enable_Shortcuts (R);
      Root.Register_Builtin_Shortcut_Command (R, Prov'Unchecked_Access);
      Assert_Add_Refused
        (R,
         Prov'Unchecked_Access,
         "shortcut",
         "shortcut 'shortcut' shadows existing subcommand 'shortcut' (provider 'app.static')");
   end Test_Add_Refuses_Installed_Builtin;

   procedure Test_Add_Refuses_Other_Provider_Token (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov_A     : aliased SC.Static_Shortcut_Provider := SC.Make ("prov-a");
      Prov_B     : aliased SC.Static_Shortcut_Provider := SC.Make ("prov-b");
      Seed       : SC.Token_Vector := SC.Empty_Tokens;
      Add_R      : SC.Result_Type := SC.Make_Success;
      Reg_Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Seed, "commit");
      SC.Add (Prov_A, "ci", Seed, Add_R);
      Assert (SC.Is_Success (Add_R), "seed add on prov-a must succeed");
      Register_Shortcut (R, Prov_A'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "prov-a must register");
      Assert_Add_Refused
        (R,
         Prov_B'Unchecked_Access,
         "ci",
         "shortcut token 'ci' already registered by provider 'prov-a' (adding to provider 'prov-b')");
   end Test_Add_Refuses_Other_Provider_Token;

   procedure Test_Add_Raising_Provider_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased Raising_Add_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a raising Add must come back as a failure Result");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': add refused by provider",
         "the raise must be reported with the provider-raised shape");
      Assert (SC.Length (Prov.List) = 0, "a raising Add must leave the provider without entries");
   end Test_Add_Raising_Provider_Is_Refused;

   procedure Test_Add_Raising_Name_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased Raising_Name_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a raising Name must come back as a failure Result");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': name refused by provider",
         "the raise of the target's name must be reported, and Add must not be reached");
      Assert (SC.Length (Prov.List) = 0, "a refused Add must leave the provider without entries");
   end Test_Add_Raising_Name_Is_Refused;

   --  A registered provider whose Name raises: the Add of another provider reads it in its walk.
   --  Registration does not read the Name of a provider without a collision.
   --  A provider listing the subcommand 'remote' whose Name raises: its registration refuses the collision
   --  by reading the Name (llr_20_shell.59).
   type Raising_Name_Listing_Provider is new Raising_Name_Provider with null record;

   overriding
   function List (Self : Raising_Name_Listing_Provider) return SC.Entries;

   overriding
   function List (Self : Raising_Name_Listing_Provider) return SC.Entries is
      pragma Unreferenced (Self);
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Listed : SC.Entries := SC.Empty_Entries;
   begin
      SC.Append (Exp, "status");
      SC.Append (Listed, "remote", Exp);
      return Listed;
   end List;

   --  A provider whose List raises once Armed is set: registration reads List while it is not armed.
   type Arming_List_Provider is new SC.Shortcut_Provider with record
      Armed : Boolean := False;
   end record;

   overriding
   function Name (Self : Arming_List_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup (Self : Arming_List_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;

   overriding
   function List (Self : Arming_List_Provider) return SC.Entries;

   overriding
   procedure Add
     (Self      : in out Arming_List_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);

   overriding
   procedure Remove
     (Self : in out Arming_List_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Arming_List_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "arming.static";
   end Name;

   overriding
   function Lookup (Self : Arming_List_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
   begin
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Arming_List_Provider) return SC.Entries is
   begin
      if Self.Armed then
         raise Program_Error with "list refused by provider";
      end if;
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Arming_List_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("arming: Add not supported"));
   end Add;

   overriding
   procedure Remove (Self : in out Arming_List_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Errs.Make_Error ("arming: Remove not supported"));
   end Remove;

   --  A provider whose Shortcut_Count (without Token) raises; its List is the one of Minimal_Provider.
   type Raising_Count_Provider is new Minimal_Provider with null record;

   overriding
   function Shortcut_Count (Self : Raising_Count_Provider) return Natural;

   overriding
   function Shortcut_Count (Self : Raising_Count_Provider) return Natural is
      pragma Unreferenced (Self);
   begin
      raise Program_Error with "count refused by provider";
      return 0;
   end Shortcut_Count;

   procedure Test_Add_Raising_List_Of_Target_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Target : aliased Arming_List_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      Target.Armed := True;
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Target'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a target whose List raises must refuse the Add");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': list refused by provider",
         "the raise of the target's List must be reported, and the Add of the target must not be reached");
   end Test_Add_Raising_List_Of_Target_Is_Refused;

   procedure Test_Add_Raising_Count_Of_Target_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Target : aliased Raising_Count_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := Minimal_Add_Calls;
   begin
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Target'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a target whose Shortcut_Count raises must refuse the Add");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': count refused by provider",
         "the raise of the target's Shortcut_Count must be reported");
      Assert (Minimal_Add_Calls = Before, "Add must not be called");
      Assert (SC.Length (Target.Items) = 0, "the target must stay empty");
   end Test_Add_Raising_Count_Of_Target_Is_Refused;

   procedure Test_Add_Full_Reports_Full_Before_Collision (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov   : aliased Minimal_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := Minimal_Add_Calls;
   begin
      Cmd.Add_Alias (Remote, "rm");
      Root.Add_Subcommand (R, Remote);
      Fill_Entries (Prov.Items);
      SC.Append (Exp, "never");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "rm", Exp, Result);
      Assert (SC.Is_Failure (Result), "a new token on a full provider must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = "the shortcut provider is full",
         "the capacity is reported before the alias collision");
      Assert (Minimal_Add_Calls = Before, "Add must not be called");
      Assert (SC.Length (Prov.Items) = SC.Max_Shortcut_Entries, "the full provider must stay unchanged");
   end Test_Add_Full_Reports_Full_Before_Collision;

   procedure Test_Add_Not_Full_Reports_Alias_Collision (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov   : aliased Minimal_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := Minimal_Add_Calls;
   begin
      Cmd.Add_Alias (Remote, "rm");
      Root.Add_Subcommand (R, Remote);
      SC.Append (Exp, "never");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "rm", Exp, Result);
      Assert (SC.Is_Failure (Result), "an alias of a sub-command must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "shortcut 'rm' shadows existing subcommand 'remote' (provider 'minimal')",
         "the collision message of section 8.3 must be reported on a provider with room");
      Assert (Minimal_Add_Calls = Before, "Add must not be called");
   end Test_Add_Not_Full_Reports_Alias_Collision;

   procedure Test_Add_Full_Refuses_New_Token (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased Minimal_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
      Before : constant Natural := Minimal_Add_Calls;
   begin
      Fill_Entries (Prov.Items);
      SC.Append (Exp, "never");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "brand-new", Exp, Result);
      Assert (SC.Is_Failure (Result), "a new token at full capacity must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = "the shortcut provider is full",
         "the refusal must carry the full-provider diagnostic, not a provider raise");
      Assert (Minimal_Add_Calls = Before, "Add must not be called for a new token at full capacity");
      Assert (SC.Length (Prov.Items) = SC.Max_Shortcut_Entries, "a refused Add must leave the full provider unchanged");
   end Test_Add_Full_Refuses_New_Token;

   procedure Test_Add_Full_Accepts_Held_Token (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased Minimal_Provider;
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Failure (Errs.Make_Error ("not called"));
      Before : constant Natural := Minimal_Add_Calls;
   begin
      Fill_Entries (Prov.Items);
      SC.Append (Exp, "second");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, Fill_Token (1), Exp, Result);
      Assert (SC.Is_Success (Result), "a held token at full capacity must be accepted");
      Assert (Minimal_Add_Calls = Before + 1, "an accepted Add must call the provider's Add exactly once");
      Assert (SC.Length (Prov.Items) = SC.Max_Shortcut_Entries, "the replacement must not change the count of entries");
      Assert (Expands_To (Prov, Fill_Token (1), "second"), "the replacement expansion must be stored");
   end Test_Add_Full_Accepts_Held_Token;

   procedure Test_Add_Refuses_Empty_Token_By_Provider (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "", Exp, Result);
      Assert (SC.Is_Failure (Result), "an empty token must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = "the shortcut token is empty",
         "the refusal must be the message of the provider's Add");
      Assert (SC.Length (Prov.List) = 0, "a refused Add must leave the provider without entries");
   end Test_Add_Refuses_Empty_Token_By_Provider;

   procedure Test_Add_Refuses_Empty_Expansion_By_Provider (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Result : SC.Result_Type := SC.Make_Success;
   begin
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "fresh", SC.Empty_Tokens, Result);
      Assert (SC.Is_Failure (Result), "an empty expansion must be refused");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result)) = "the shortcut expansion is empty",
         "the refusal must be the message of the provider's Add");
      Assert (SC.Length (Prov.List) = 0, "a refused Add must leave the provider without entries");
   end Test_Add_Refuses_Empty_Expansion_By_Provider;

   procedure Test_Add_Raising_Name_Of_Registered_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Raiser     : aliased Raising_Name_Provider;
      Target     : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Result     : SC.Result_Type := SC.Make_Success;
   begin
      Register_Shortcut (R, Raiser'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "the provider registers: its Name is read only by a collision walk");
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Target'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a registered provider whose Name raises must refuse the Add");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': name refused by provider",
         "the raise of the registered provider's Name must be reported");
      Assert (SC.Length (Target.List) = 0, "the target must stay empty: its Add is not reached");
   end Test_Add_Raising_Name_Of_Registered_Is_Refused;

   procedure Test_Add_Raising_List_Of_Registered_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Armed      : aliased Arming_List_Provider;
      Target     : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp        : SC.Token_Vector := SC.Empty_Tokens;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Result     : SC.Result_Type := SC.Make_Success;
   begin
      Register_Shortcut (R, Armed'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "the provider registers while its List does not raise");
      Armed.Armed := True;
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Target'Unchecked_Access, "ci", Exp, Result);
      Assert (SC.Is_Failure (Result), "a registered provider whose List raises must refuse the Add");
      Assert
        (Errs.Get_Message (SC.Get_Error (Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': list refused by provider",
         "the raise of the registered provider's List must be reported");
      Assert (SC.Length (Target.List) = 0, "the target must stay empty: its Add is not reached");
   end Test_Add_Raising_List_Of_Registered_Is_Refused;

   procedure Test_Register_Raising_Name_On_Collision_Is_Refused (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.59
      pragma Unreferenced (T);
      use type CO.Status_Type;
      R           : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote      : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov        : aliased Raising_Name_Listing_Provider;
      Reg_Result  : SC.Result_Type := SC.Make_Success;
      Reg_Outcome : CO.Outcome;
   begin
      Root.Add_Subcommand (R, Remote);
      Root.Enable_Shortcuts (R);
      Root.Register_Shortcut_Provider (R.all, Prov'Unchecked_Access, Reg_Result, Reg_Outcome);
      Assert (SC.Is_Failure (Reg_Result), "a collision whose walk raises on the incoming Name must refuse");
      Assert
        (Errs.Get_Message (SC.Get_Error (Reg_Result))
         = "the shortcut provider raised the exception 'PROGRAM_ERROR': name refused by provider",
         "the raise of the incoming Name must be reported");
      Assert (CO.Status_Of (Reg_Outcome) = CO.Callback_Raised, "the refusal is the raised outcome");
      Assert (Root.Shortcut_Provider_Count (R) = 0, "the refused provider must not be registered");
   end Test_Register_Raising_Name_On_Collision_Is_Refused;

   procedure Test_Add_File_Refusal_Skips_Save (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote     : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov_A     : aliased SC.Static_Shortcut_Provider := SC.Make ("prov-a");
      FP         : aliased SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
      Seed       : SC.Token_Vector := SC.Empty_Tokens;
      Add_R      : SC.Result_Type := SC.Make_Success;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Before     : constant Natural := Save_Call_Count;
   begin
      Save_Should_Fail := False;
      Root.Add_Subcommand (R, Remote);
      SC.Append (Seed, "commit");
      SC.Add (Prov_A, "ci", Seed, Add_R);
      Assert (SC.Is_Success (Add_R), "seed add on prov-a must succeed");
      Register_Shortcut (R, Prov_A'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "prov-a must register");
      Assert_Add_Refused
        (R,
         FP'Unchecked_Access,
         "remote",
         "shortcut 'remote' shadows existing subcommand 'remote' (provider 'file:config/shortcuts.toml')");
      Assert_Add_Refused
        (R,
         FP'Unchecked_Access,
         "ci",
         "shortcut token 'ci' already registered by provider 'prov-a' "
         & "(adding to provider 'file:config/shortcuts.toml')");
      Assert (Save_Call_Count = Before, "a refused Add must not call Save");
   end Test_Add_File_Refusal_Skips_Save;

   procedure Test_Add_Accepts_Fresh_Token (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Remote : Cmd.Command := Cmd.Make_Command ("remote", "Manage remotes");
      Prov   : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Failure (Errs.Make_Error ("not called"));
   begin
      Root.Add_Subcommand (R, Remote);
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "fresh", Exp, Result);
      Assert (SC.Is_Success (Result), "a fresh token must be accepted");
      Assert (Has_Token (Prov, "fresh"), "the accepted token must be stored on the target provider");
   end Test_Add_Accepts_Fresh_Token;

   procedure Test_Add_Accepts_Replacement_Of_Target_Token (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Prov       : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Old        : SC.Token_Vector := SC.Empty_Tokens;
      New_E      : SC.Token_Vector := SC.Empty_Tokens;
      Add_R      : SC.Result_Type := SC.Make_Success;
      Reg_Result : SC.Result_Type := SC.Make_Success;
      Result     : SC.Result_Type := SC.Make_Failure (Errs.Make_Error ("not called"));
   begin
      SC.Append (Old, "commit");
      SC.Add (Prov, "ci", Old, Add_R);
      Assert (SC.Is_Success (Add_R), "seed add must succeed");
      --  The target is registered first, so that its own entry is walked: the exclusion of the target is
      --  what lets the replacement through.
      Register_Shortcut (R, Prov'Unchecked_Access, Reg_Result);
      Assert (SC.Is_Success (Reg_Result), "the target must register");
      SC.Append (New_E, "amend");
      Root.Add_Shortcut (R, Prov'Unchecked_Access, "ci", New_E, Result);
      Assert (SC.Is_Success (Result), "re-adding a token of the target provider must replace it");
      Assert (SC.Length (Prov.List) = 1, "replacement must not append a second entry");
      Assert (Expands_To (Prov, "ci", "amend"), "the replacement expansion must be stored");
   end Test_Add_Accepts_Replacement_Of_Target_Token;

   procedure Test_Add_File_Success_Saves_Once (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      FP     : aliased SC.File_Shortcut_Provider :=
        SC.Create (Path => "config/shortcuts.toml", Load => Test_Load'Access, Save => Test_Save'Access);
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Failure (Errs.Make_Error ("not called"));
      Before : constant Natural := Save_Call_Count;
   begin
      Save_Should_Fail := False;
      SC.Append (Exp, "commit");
      Root.Add_Shortcut (R, FP'Unchecked_Access, "fresh", Exp, Result);
      Assert (SC.Is_Success (Result), "a fresh token on a file provider must be accepted");
      Assert (Save_Call_Count = Before + 1, "an accepted Add must save exactly once");
   end Test_Add_File_Success_Saves_Once;

   procedure Test_Builtin_Add_Refuses_Subcommand_Install (T : in out Shortcuts_Test) is
      --@covers llr_20_shell.97
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Install  : Cmd.Command := Cmd.Make_Command ("install", "Install things");
      Prov     : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Out_Text : Text_Holders.Holder;
      Err_Text : Text_Holders.Holder;
      Code     : Root.Exit_Code;
      --  The argv is five words long: the four of Line, then one more (an expansion word).
      Argv     : Aclida.CLI.Native_Vectors.Vector := Line ("shortcut", "add", "install", "config");
   begin
      Root.Enable_Shortcuts (R);
      Root.Add_Subcommand (R, Install);
      Root.Register_Builtin_Shortcut_Command (R, Prov'Unchecked_Access);
      Aclida.CLI.Native_Vectors.Append (Argv, "get");
      Run_Capture (R, Argv, Out_Text, Err_Text, Code);
      Assert (Code /= Root.Exit_Success, "shortcut add install config get must exit non-zero");
      Assert
        (Ada.Strings.Fixed.Index
           (Err_Text.Element, "shortcut 'install' shadows existing subcommand 'install' (provider 'app.static')")
         > 0,
         "the built-in add must print the section 8.3 refusal");
      Assert (Prov.Shortcut_Count ("install") = 0, "a refused built-in add must leave the provider unchanged");
   end Test_Builtin_Add_Refuses_Subcommand_Install;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Shortcuts_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Token_Vector (GREEN)
      S.Add_Test (Caller.Create ("Test_Empty_Tokens_Length_Zero", Test_Empty_Tokens_Length_Zero'Access));
      S.Add_Test (Caller.Create ("Test_Token_Vector_Append_Grows", Test_Token_Vector_Append_Grows'Access));
      S.Add_Test (Caller.Create ("Test_Token_Vector_Element_Order", Test_Token_Vector_Element_Order'Access));

      --  Entries (GREEN)
      S.Add_Test (Caller.Create ("Test_Empty_Entries_Length_Zero", Test_Empty_Entries_Length_Zero'Access));
      S.Add_Test (Caller.Create ("Test_Entries_Append_Round_Trip", Test_Entries_Append_Round_Trip'Access));

      --  Lookup_Result (GREEN)
      S.Add_Test (Caller.Create ("Test_Make_Found_Round_Trip", Test_Make_Found_Round_Trip'Access));
      S.Add_Test (Caller.Create ("Test_Make_Absent_Status", Test_Make_Absent_Status'Access));
      S.Add_Test (Caller.Create ("Test_Make_Failed_Error_Round_Trip", Test_Make_Failed_Error_Round_Trip'Access));

      --  Result_Type (GREEN)
      S.Add_Test (Caller.Create ("Test_Result_Success", Test_Result_Success'Access));
      S.Add_Test (Caller.Create ("Test_Result_Failure_Round_Trip", Test_Result_Failure_Round_Trip'Access));

      --  Concrete providers (GREEN)
      S.Add_Test (Caller.Create ("Test_Static_Make_Name", Test_Static_Make_Name'Access));
      S.Add_Test (Caller.Create ("Test_Static_Lookup_Empty_Absent", Test_Static_Lookup_Empty_Absent'Access));
      S.Add_Test (Caller.Create ("Test_File_Create_Calls_Load", Test_File_Create_Calls_Load'Access));
      S.Add_Test (Caller.Create ("Test_File_Name_Format", Test_File_Name_Format'Access));
      S.Add_Test (Caller.Create ("Test_Stub_Provider_Name_And_Lookup", Test_Stub_Provider_Name_And_Lookup'Access));
      S.Add_Test (Caller.Create ("Test_Callback_Text_Name_Success", Test_Callback_Text_Name_Success'Access));
      S.Add_Test (Caller.Create ("Test_Callback_Text_Name_Raised", Test_Callback_Text_Name_Raised'Access));
      S.Add_Test (Caller.Create ("Test_Callback_Text_Lookup_Raised", Test_Callback_Text_Lookup_Raised'Access));
      S.Add_Test (Caller.Create ("Test_Callback_Text_List_Raised", Test_Callback_Text_List_Raised'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Text_Invalid_Message_Repaired", Test_Callback_Text_Invalid_Message_Repaired'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Text_Outputs_Reset_After_Success", Test_Callback_Text_Outputs_Reset_After_Success'Access));

      --  Root_Command integration (GREEN)
      S.Add_Test (Caller.Create ("Test_Enable_Shortcuts_Idempotent", Test_Enable_Shortcuts_Idempotent'Access));
      S.Add_Test
        (Caller.Create ("Test_Register_Shortcut_Provider_Success", Test_Register_Shortcut_Provider_Success'Access));
      S.Add_Test (Caller.Create ("Test_Shortcut_Provider_Capacity", Test_Shortcut_Provider_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Token_Vector_Capacity", Test_Token_Vector_Capacity'Access));

      --  Static.Add / Static.Remove validation contract (FUNC-SHELL-011-D)
      S.Add_Test (Caller.Create ("Test_Add_Empty_Token_Failure", Test_Add_Empty_Token_Failure'Access));
      S.Add_Test (Caller.Create ("Test_Add_Empty_Expansion_Failure", Test_Add_Empty_Expansion_Failure'Access));
      S.Add_Test (Caller.Create ("Test_Remove_Unknown_Token_Failure", Test_Remove_Unknown_Token_Failure'Access));

      --  Bind_Shortcuts argv rewriting (FUNC-SHELL-011-C / -G)
      S.Add_Test (Caller.Create ("Test_Bind_Shortcuts_Basic_Expansion", Test_Bind_Shortcuts_Basic_Expansion'Access));
      S.Add_Test (Caller.Create ("Test_Bind_Shortcuts_First_Found_Wins", Test_Bind_Shortcuts_First_Found_Wins'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Shortcuts_Failed_Provider_Continues", Test_Bind_Shortcuts_Failed_Provider_Continues'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Subcommand_Name_Takes_Precedence", Test_Bind_Subcommand_Name_Takes_Precedence'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Subcommand_Alias_Takes_Precedence", Test_Bind_Subcommand_Alias_Takes_Precedence'Access));
      S.Add_Test
        (Caller.Create ("Test_Run_Subcommand_Name_Beats_Shortcut", Test_Run_Subcommand_Name_Beats_Shortcut'Access));
      S.Add_Test
        (Caller.Create ("Test_Run_Subcommand_Alias_Beats_Shortcut", Test_Run_Subcommand_Alias_Beats_Shortcut'Access));
      S.Add_Test
        (Caller.Create
           ("Test_First_Run_Builtin_Help_Beats_Shortcut", Test_First_Run_Builtin_Help_Beats_Shortcut'Access));
      S.Add_Test
        (Caller.Create
           ("Test_First_Run_Builtin_Completion_Beats_Shortcut",
            Test_First_Run_Builtin_Completion_Beats_Shortcut'Access));
      S.Add_Test
        (Caller.Create
           ("Test_First_Run_Builtin_Complete_Beats_Shortcut", Test_First_Run_Builtin_Complete_Beats_Shortcut'Access));
      S.Add_Test
        (Caller.Create ("Test_Second_Run_Keeps_One_Builtin_Tree", Test_Second_Run_Keeps_One_Builtin_Tree'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Bind_Shortcuts_Truncated_Failure_Keeps_Winner",
            Test_Bind_Shortcuts_Truncated_Failure_Keeps_Winner'Access));
      S.Add_Test (Caller.Create ("Test_Bind_Shortcuts_Binding_Readers", Test_Bind_Shortcuts_Binding_Readers'Access));

      --  Collision walk (FUNC-SHELL-011-C polish)
      S.Add_Test
        (Caller.Create
           ("Test_Register_Collides_With_Subcommand_Name", Test_Register_Collides_With_Subcommand_Name'Access));
      S.Add_Test (Caller.Create ("Test_Register_Collides_With_Alias", Test_Register_Collides_With_Alias'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Register_Collides_With_Earlier_Provider", Test_Register_Collides_With_Earlier_Provider'Access));

      --  File persistence + rollback (FUNC-SHELL-011-E completion)
      S.Add_Test (Caller.Create ("Test_File_Add_Persists_Via_Save", Test_File_Add_Persists_Via_Save'Access));
      S.Add_Test
        (Caller.Create ("Test_File_Add_Rollback_On_Save_Failure", Test_File_Add_Rollback_On_Save_Failure'Access));

      --  Register_Builtin_Shortcut_Command (FUNC-SHELL-011-F)
      S.Add_Test
        (Caller.Create ("Test_Register_Builtin_Adds_Subcommands", Test_Register_Builtin_Adds_Subcommands'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Second_Registration_Keeps_One_Tree", Test_Builtin_Second_Registration_Keeps_One_Tree'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Remove_Target_Last_Provider", Test_Builtin_Add_Remove_Target_Last_Provider'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Provider_Retargeted_After_Run", Test_Builtin_Provider_Retargeted_After_Run'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_List_Enumerates_All_Providers", Test_Builtin_List_Enumerates_All_Providers'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Two_Roots_Alternate", Test_Builtin_Two_Roots_Alternate'Access));

      --  Static.Add duplicate replacement (polish)
      S.Add_Test (Caller.Create ("Test_Static_Add_Replaces_Duplicate", Test_Static_Add_Replaces_Duplicate'Access));

      --  Root_Command.Add_Shortcut (llr_20_shell.97) and the built-in shortcut add
      S.Add_Test (Caller.Create ("Test_Add_Refuses_Subcommand_Name", Test_Add_Refuses_Subcommand_Name'Access));
      S.Add_Test (Caller.Create ("Test_Add_Refuses_Alias_Names_Owner", Test_Add_Refuses_Alias_Names_Owner'Access));
      S.Add_Test (Caller.Create ("Test_Add_Refuses_Hidden_Subcommand", Test_Add_Refuses_Hidden_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Add_Refuses_Installed_Builtin", Test_Add_Refuses_Installed_Builtin'Access));
      S.Add_Test
        (Caller.Create ("Test_Add_Refuses_Other_Provider_Token", Test_Add_Refuses_Other_Provider_Token'Access));
      S.Add_Test (Caller.Create ("Test_Add_Raising_Provider_Is_Refused", Test_Add_Raising_Provider_Is_Refused'Access));
      S.Add_Test (Caller.Create ("Test_Add_Raising_Name_Is_Refused", Test_Add_Raising_Name_Is_Refused'Access));
      S.Add_Test (Caller.Create ("Test_Add_Full_Refuses_New_Token", Test_Add_Full_Refuses_New_Token'Access));
      S.Add_Test (Caller.Create ("Test_Add_Full_Accepts_Held_Token", Test_Add_Full_Accepts_Held_Token'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Raising_List_Of_Target_Is_Refused", Test_Add_Raising_List_Of_Target_Is_Refused'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Raising_Count_Of_Target_Is_Refused", Test_Add_Raising_Count_Of_Target_Is_Refused'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Full_Reports_Full_Before_Collision", Test_Add_Full_Reports_Full_Before_Collision'Access));
      S.Add_Test
        (Caller.Create ("Test_Add_Not_Full_Reports_Alias_Collision", Test_Add_Not_Full_Reports_Alias_Collision'Access));
      S.Add_Test
        (Caller.Create ("Test_Add_Refuses_Empty_Token_By_Provider", Test_Add_Refuses_Empty_Token_By_Provider'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Refuses_Empty_Expansion_By_Provider", Test_Add_Refuses_Empty_Expansion_By_Provider'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Raising_Name_Of_Registered_Is_Refused", Test_Add_Raising_Name_Of_Registered_Is_Refused'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Raising_List_Of_Registered_Is_Refused", Test_Add_Raising_List_Of_Registered_Is_Refused'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Register_Raising_Name_On_Collision_Is_Refused",
            Test_Register_Raising_Name_On_Collision_Is_Refused'Access));
      S.Add_Test (Caller.Create ("Test_Add_File_Refusal_Skips_Save", Test_Add_File_Refusal_Skips_Save'Access));
      S.Add_Test (Caller.Create ("Test_Add_Accepts_Fresh_Token", Test_Add_Accepts_Fresh_Token'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Add_Accepts_Replacement_Of_Target_Token", Test_Add_Accepts_Replacement_Of_Target_Token'Access));
      S.Add_Test (Caller.Create ("Test_Add_File_Success_Saves_Once", Test_Add_File_Success_Saves_Once'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Refuses_Subcommand_Install", Test_Builtin_Add_Refuses_Subcommand_Install'Access));

      --  Capacity of the provider entries (Max_Shortcut_Entries)
      S.Add_Test (Caller.Create ("Test_Entries_Append_Capacity", Test_Entries_Append_Capacity'Access));
      S.Add_Test
        (Caller.Create ("Test_Minimal_Provider_Entries_Capacity", Test_Minimal_Provider_Entries_Capacity'Access));
      S.Add_Test
        (Caller.Create ("Test_Static_Provider_Entries_Capacity", Test_Static_Provider_Entries_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_Register_Builtin_At_Capacity", Test_Register_Builtin_At_Capacity'Access));
      S.Add_Test
        (Caller.Create ("Test_Capacity_Query_Needs_Live_Root", Test_Capacity_Query_Needs_Live_Root'Access));
      S.Add_Test (Caller.Create ("Test_Shortcut_Capacity_Per_Counter", Test_Shortcut_Capacity_Per_Counter'Access));
      S.Add_Test
        (Caller.Create ("Test_File_Remove_Drops_Loaded_Duplicates", Test_File_Remove_Drops_Loaded_Duplicates'Access));
      S.Add_Test (Caller.Create ("Test_File_Provider_Entries_Capacity", Test_File_Provider_Entries_Capacity'Access));
      S.Add_Test (Caller.Create ("Test_File_Add_Rollback_At_Full", Test_File_Add_Rollback_At_Full'Access));
      S.Add_Test
        (Caller.Create ("Test_File_Add_Wins_Over_Loaded_Duplicates", Test_File_Add_Wins_Over_Loaded_Duplicates'Access));
      S.Add_Test
        (Caller.Create
           ("Test_File_Load_At_Raw_Bound_Drops_Duplicates", Test_File_Load_At_Raw_Bound_Drops_Duplicates'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Add_At_Full_Provider", Test_Builtin_Add_At_Full_Provider'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Add_Ordinary_Expansion", Test_Builtin_Add_Ordinary_Expansion'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Expansion_After_Separator", Test_Builtin_Add_Expansion_After_Separator'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Separator_Before_Token_Is_Usage_Error",
            Test_Builtin_Add_Separator_Before_Token_Is_Usage_Error'Access));
      S.Add_Test
        (Caller.Create ("Test_Builtin_Add_Help_Flag_Shows_Example", Test_Builtin_Add_Help_Flag_Shows_Example'Access));
      S.Add_Test
        (Caller.Create ("Test_Builtin_Help_Builtin_Shows_Example", Test_Builtin_Help_Builtin_Shows_Example'Access));
      S.Add_Test (Caller.Create ("Test_Static_Add_No_Collision_Check", Test_Static_Add_No_Collision_Check'Access));
      S.Add_Test (Caller.Create ("Test_Static_Clear_Removes_All", Test_Static_Clear_Removes_All'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Unknown_Option_Without_Separator_Fails",
            Test_Builtin_Add_Unknown_Option_Without_Separator_Fails'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Builtin_Add_Known_Option_Without_Separator_Shows_Help",
            Test_Builtin_Add_Known_Option_Without_Separator_Shows_Help'Access));

      S.Add_Test (Caller.Create ("Test_Bind_Shortcuts_Single_Pass", Test_Bind_Shortcuts_Single_Pass'Access));
      S.Add_Test
        (Caller.Create ("Test_Bind_Shortcuts_Only_First_Positional", Test_Bind_Shortcuts_Only_First_Positional'Access));

      return S;
   end Suite;

end Aclida_Shortcuts_Tests;
