-------------------------------------------------------------------------------
--  Aclida.OS_Ingress_Env_Tests - Tests of the environment mutated in process (POSIX body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Environment_Variables;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.UTF_8;
with Interfaces.C;
with System;

package body Aclida.OS_Ingress_Env_Tests is

   use AUnit.Test_Cases.Registration;

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  Boundaries B (1) .. B (n) of a raw value: the octets consumed by its first k scalars.
   type Bound_List is array (Positive range <>) of Natural;

   --  The String holding the given octets, with lower bound 1.
   function Octets (List : Octet_List) return String;

   function Octets (List : Octet_List) return String is
      Result : String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   --  The number of scalars of S, counted as the octets that are not continuation octets.
   function Scalars_In (S : String) return Natural;

   function Scalars_In (S : String) return Natural is
      Count : Natural := 0;
   begin
      for C of S loop
         if Character'Pos (C) not in 16#80# .. 16#BF# then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Scalars_In;

   --  One read of the environment variable Name: the snapshot the tests query (the tests set
   --  the variables before they query them, so each query sees the same value).
   function Env (Name : String) return Aclida.OS_Ingress.Environment_Value is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      Assert (Aclida.OS_Ingress.Environment_Results.Is_Success (Outcome), "the environment read succeeds");
      return Aclida.OS_Ingress.Environment_Results.Get_Value (Outcome);
   end Env;

   function Environment_Present (Name : String) return Boolean
   is (Aclida.OS_Ingress_Value.Is_Present (Env (Name)));

   function Environment_Raw (Name : String) return String
   is (Aclida.OS_Ingress_Value.Raw (Env (Name)));

   function Environment_Length (Name : String) return Natural
   is (Aclida.OS_Ingress_Value.Length (Env (Name)));

   function Environment_Text (Name : String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.OS_Ingress_Value.Text (Env (Name)));

   function Environment_Scalar_Count (Name : String) return Natural
   is (Aclida.OS_Ingress_Value.Scalar_Count (Env (Name)));

   function Environment_Octets_Before (Name : String; Scalars : Natural) return Natural
   is (Aclida.OS_Ingress_Value.Octets_Before (Env (Name), Scalars));

   Absent_Name : constant String := "ACLIDA_OS_INGRESS_TEST_ABSENT";
   Empty_Name  : constant String := "ACLIDA_OS_INGRESS_TEST_EMPTY";
   Raw_Name    : constant String := "ACLIDA_OS_INGRESS_TEST_RAW";

   Iter_Name_A : constant String := "ACLIDA_OS_INGRESS_TEST_ITER_A";
   Iter_Name_E : constant String := "ACLIDA_OS_INGRESS_TEST_ITER_E";
   Iter_Name_B : constant String := "ACLIDA_OS_INGRESS_TEST_ITER_B";

   --  What the visitor of the iteration test saw.
   Seen_A, Seen_E, Seen_B, Seen_Empty_Name : Natural := 0;
   Seen_A_Raw                              : String (1 .. 3) := "   ";
   Seen_A_Present, Seen_E_Present          : Boolean := False;
   Seen_E_Length                           : Natural := 0;

   procedure Record_Entry (Name : String; Item : Aclida.OS_Ingress.Environment_Value) is
   begin
      if Name'Length = 0 then
         Seen_Empty_Name := Seen_Empty_Name + 1;
      elsif Name = Iter_Name_A then
         Seen_A := Seen_A + 1;
         Seen_A_Present := Aclida.OS_Ingress_Value.Is_Present (Item);
         if Aclida.OS_Ingress_Value.Length (Item) = 3 then
            Seen_A_Raw := Aclida.OS_Ingress_Value.Raw (Item);
         end if;
      elsif Name = Iter_Name_E then
         Seen_E := Seen_E + 1;
         Seen_E_Present := Aclida.OS_Ingress_Value.Is_Present (Item);
         Seen_E_Length := Aclida.OS_Ingress_Value.Length (Item);
      elsif Name = Iter_Name_B then
         Seen_B := Seen_B + 1;
      end if;
   end Record_Entry;

   --  Asserts the text and the boundaries of the environment value Name (set beforehand):
   --  Expected_Text is its well-formed text, Bounds (k) the octets of its first k scalars.
   procedure Check_Environment_Value (Name : String; Expected_Text : String; Bounds : Bound_List; Label : String);

   procedure Check_Environment_Value (Name : String; Expected_Text : String; Bounds : Bound_List; Label : String) is
      Text : constant Aclida.UTF_8.UTF_8_String := Environment_Text (Name);
   begin
      Assert (Environment_Present (Name), Label & ": the value is present");
      Assert (Text = Expected_Text, Label & ": the text octets");
      Assert (Environment_Scalar_Count (Name) = Bounds'Length, Label & ": the scalar count");
      Assert (Scalars_In (Text) = Environment_Scalar_Count (Name), Label & ": the count matches the text");
      Assert (Environment_Octets_Before (Name, 0) = 0, Label & ": B (0) is zero");
      for K in 1 .. Bounds'Length loop
         Assert
           (Environment_Octets_Before (Name, K) = Bounds (Bounds'First + K - 1),
            Label & ": B (k) for k =" & Natural'Image (K));
      end loop;
      Assert
        (Environment_Octets_Before (Name, Bounds'Length) = Environment_Length (Name),
         Label & ": the last boundary is the raw length");
   end Check_Environment_Value;

   type Env_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Test_Case);

   procedure Test_Iterate_Environment (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Nameless_Entry_Skipped (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Absent_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Text_And_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Snapshot_Is_Immutable (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Env_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("OS ingress environment set in process (POSIX)");
   end Name;

   procedure Register_Tests (T : in out Env_Test_Case) is
   begin
      Register_Routine (T, Test_Iterate_Environment'Access, "Iterate_Environment visits each entry once");
      Register_Routine
        (T, Test_Environment_Absent_And_Empty'Access, "Absent and present-empty environment values differ");
      Register_Routine (T, Test_Environment_Raw_Octets'Access, "Environment values keep their raw octets");
      Register_Routine
        (T, Test_Environment_Text_And_Boundaries'Access, "Text and boundaries of environment values from the OS body");
      Register_Routine (T, Test_Snapshot_Is_Immutable'Access, "A snapshot is not changed by a later unset");
      Register_Routine
        (T, Test_Nameless_Entry_Skipped'Access, "An environment entry without a name is skipped, not visited");
   end Register_Tests;

   procedure Test_Iterate_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: internal visitor of the environment (O-U3w-9); no LLR yet
      pragma Unreferenced (T);
      Succeeded : Boolean := False;
   begin
      Ada.Environment_Variables.Set (Iter_Name_A, "a=b");
      Ada.Environment_Variables.Set (Iter_Name_E, "");
      Ada.Environment_Variables.Clear (Iter_Name_B);
      Seen_A := 0;
      Seen_E := 0;
      Seen_B := 0;
      Seen_Empty_Name := 0;
      Aclida.OS_Ingress.Iterate_Environment (Record_Entry'Access, Succeeded);
      Ada.Environment_Variables.Clear (Iter_Name_A);
      Ada.Environment_Variables.Clear (Iter_Name_E);
      Assert (Succeeded, "the iteration of the environment succeeds");
      Assert (Seen_A = 1, "a variable is visited exactly once");
      Assert (Seen_A_Present and then Seen_A_Raw = "a=b", "the value keeps its separator after the first one");
      Assert (Seen_E = 1 and then Seen_E_Present and then Seen_E_Length = 0, "a present-empty variable is visited");
      Assert (Seen_B = 0, "an absent variable is not visited");
      Assert (Seen_Empty_Name = 0, "no entry without a name is visited");
   end Test_Iterate_Environment;

   procedure Test_Nameless_Entry_Skipped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the entry without a name of the POSIX environment is skipped (defensive, not in an LLR)
      pragma Unreferenced (T);
      use type Interfaces.C.int;

      function C_Putenv (Entry_Text : System.Address) return Interfaces.C.int
      with Import, Convention => C, External_Name => "putenv";

      --  An entry "=VALUE" of the environment has an empty name (a separator at its first octet).
      Nameless  : aliased constant String := "=ACLIDA_NAMELESS_PROBE=1" & ASCII.NUL;
      Succeeded : Boolean := False;
   begin
      Assert (C_Putenv (Nameless'Address) = 0, "the nameless entry is put in the environment");
      Seen_Empty_Name := 0;
      Aclida.OS_Ingress.Iterate_Environment (Record_Entry'Access, Succeeded);
      Assert (Succeeded, "the iteration succeeds despite the nameless entry");
      Assert (Seen_Empty_Name = 0, "the nameless entry is not visited");
   end Test_Nameless_Entry_Skipped;

   procedure Test_Environment_Absent_And_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
   begin
      Ada.Environment_Variables.Clear (Absent_Name);
      Ada.Environment_Variables.Clear (Empty_Name);
      Assert (not Environment_Present (Absent_Name), "an unset variable is absent");
      Ada.Environment_Variables.Set (Empty_Name, "");
      Assert (Environment_Present (Empty_Name), "a variable set to the empty string is present");
      Assert (Environment_Raw (Empty_Name)'Length = 0, "a present-empty value has no octets");
      Ada.Environment_Variables.Clear (Empty_Name);
      Assert (not Environment_Present (Empty_Name), "a cleared variable is absent again");
   end Test_Environment_Absent_And_Empty;

   procedure Test_Environment_Raw_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
      Expected : constant String := Octets ([16#C3#, 16#28#, 16#E0#, 16#80#, 16#80#]);
   begin
      Ada.Environment_Variables.Set (Raw_Name, Expected);
      Assert (Environment_Present (Raw_Name), "the value is present");
      Assert (Environment_Raw (Raw_Name)'First = 1, "the raw value starts at 1");
      Assert (Environment_Raw (Raw_Name) = Expected, "the raw octets are kept exactly");
      Ada.Environment_Variables.Clear (Raw_Name);
   end Test_Environment_Raw_Octets;

   procedure Test_Environment_Text_And_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      --@covers llr_17_env.35
      pragma Unreferenced (T);
      Replacement : constant String := Octets ([16#EF#, 16#BF#, 16#BD#]);
   begin
      Ada.Environment_Variables.Set (Empty_Name, "");
      Check_Environment_Value (Empty_Name, "", Bound_List'(1 .. 0 => 0), "empty value");
      Assert (Environment_Length (Empty_Name) = 0, "an empty value has no raw octets");

      Ada.Environment_Variables.Set (Raw_Name, Octets ([16#C3#, 16#28#]));
      Check_Environment_Value (Raw_Name, Replacement & "(", [1, 2], "C3 28");

      Ada.Environment_Variables.Set (Raw_Name, Octets ([16#E0#, 16#80#, 16#80#]));
      Check_Environment_Value (Raw_Name, Replacement & Replacement & Replacement, [1, 2, 3], "E0 80 80");

      Ada.Environment_Variables.Set (Raw_Name, Octets ([16#ED#, 16#A0#, 16#80#]));
      Check_Environment_Value (Raw_Name, Replacement & Replacement & Replacement, [1, 2, 3], "ED A0 80");

      --  A well-formed U+FFFD, then A, then a truncated C3: the edge after the first U+FFFD is boundary 3.
      Ada.Environment_Variables.Set (Raw_Name, Octets ([16#EF#, 16#BF#, 16#BD#, 16#41#, 16#C3#]));
      Check_Environment_Value (Raw_Name, Replacement & "A" & Replacement, [3, 4, 5], "U+FFFD edge");

      Ada.Environment_Variables.Clear (Raw_Name);
      Ada.Environment_Variables.Clear (Empty_Name);
   end Test_Environment_Text_And_Boundaries;

   procedure Test_Snapshot_Is_Immutable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, one read per lookup: an internal snapshot of the private seam (O-U3-11)
      pragma Unreferenced (T);
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Ada.Environment_Variables.Set (Raw_Name, "snapshot");
      Aclida.OS_Ingress.Read_Environment (Raw_Name, Outcome);
      Ada.Environment_Variables.Clear (Raw_Name);
      Assert (Aclida.OS_Ingress.Environment_Results.Is_Success (Outcome), "the environment read succeeds");
      declare
         Item : constant Aclida.OS_Ingress.Environment_Value :=
           Aclida.OS_Ingress.Environment_Results.Get_Value (Outcome);
      begin
         Assert (Aclida.OS_Ingress_Value.Is_Present (Item), "the snapshot still says present after an unset");
         Assert (Aclida.OS_Ingress_Value.Raw (Item) = "snapshot", "the snapshot keeps its octets after an unset");
         Assert (not Environment_Present (Raw_Name), "the variable itself is now absent");
      end;
   end Test_Snapshot_Is_Immutable;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Test_Case));
      return Result;
   end Suite;

end Aclida.OS_Ingress_Env_Tests;
